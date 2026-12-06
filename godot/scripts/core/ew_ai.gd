class_name EWAI
extends RefCounted

## ELEMENT WARS v5 - Beat 1 Shared-World Utility AI
## Terrain/Pit/Overwatch-aware positioning, Cardinal Sniper Ray, Charging Storm Hound,
## Smart Timber Warden & 2-Phase Boss Furnace cycle.


static func generate_telegraphs(state: EWState, ctx: EWSimCtx = null) -> void:
	state.intents.clear()
	var enemies := state.get_enemies()
	enemies.sort_custom(func(a: EWState.BodyEntity, b: EWState.BodyEntity) -> bool:
		var pa := _ai_priority(a.archetype)
		var pb := _ai_priority(b.archetype)
		if pa != pb:
			return pa < pb
		return a.id < b.id
	)

	var local_ctx := ctx
	if local_ctx == null:
		local_ctx = EWSimCtx.new()
		local_ctx.state = state

	var order_idx := 1
	for enemy in enemies:
		if not state.bodies.has(enemy.id) or enemy.hp <= 0:
			continue
		var had_rooted := enemy.rooted
		var had_chill := enemy.chilled_rounds > 0
		var reach := EWQueries.get_reachable_tiles(state, enemy.id)
		var best := _choose_move_and_intent(state, enemy, reach)
		var dst: Vector2i = best["pos"]
		if dst != enemy.pos:
			if reach.has(dst):
				var path: Array = reach[dst]
				for step_pos: Vector2i in path:
					state.move_body_coord(enemy, step_pos)
					if EWKinetics.check_overwatch_trigger(local_ctx, enemy, step_pos):
						EWKinetics.drain_queue(local_ctx)
						if not state.bodies.has(enemy.id) or enemy.hp <= 0 or enemy.frozen or enemy.stunned or enemy.rooted or enemy.pos != step_pos:
							break
					EWKinetics.apply_step_on_tile(local_ctx, enemy, step_pos)
					EWKinetics.drain_queue(local_ctx)
					if not state.bodies.has(enemy.id) or enemy.hp <= 0 or enemy.frozen or enemy.stunned or enemy.rooted or enemy.pos != step_pos:
						break
			else:
				state.move_body_coord(enemy, dst)
				EWKinetics.apply_step_on_tile(local_ctx, enemy, dst)
				EWKinetics.drain_queue(local_ctx)
		elif state.round == 1:
			# Ensure enemies starting directly on Water/Oil receive honest Round 1 coating
			var start_surf := state.cell_at(enemy.pos).surface
			if start_surf != null and start_surf.phase == 0:
				if start_surf.substance == EWTypes.Substance.WATER:
					EWMatter.set_body_coating(enemy, EWTypes.Coating.WET, state.config.coating_duration)
				elif start_surf.substance == EWTypes.Substance.OIL:
					EWMatter.set_body_coating(enemy, EWTypes.Coating.OILED, state.config.coating_duration)

		# Clear only pre-existing Beat 1 Chill/Root (preserve fresh debuffs applied by Beat 1 Overwatch!)
		if state.bodies.has(enemy.id) and enemy.hp > 0:
			if had_rooted:
				enemy.rooted = false
			if had_chill and enemy.chilled_rounds > 0:
				enemy.chilled_rounds = maxi(0, enemy.chilled_rounds - 1)
				if enemy.chilled_rounds == 0 and enemy.temp == -1:
					enemy.temp = 0
			var intent: EWState.EnemyIntent = best["intent"]
			if enemy.pos != dst:
				var re_best := _choose_move_and_intent(state, enemy, {})
				intent = re_best["intent"]
			if intent != null:
				intent.order = order_idx
				order_idx += 1
				state.intents.append(intent)
				# Storm Hound actively charges itself when locking CHANNEL_ARC (hijackable by 1 Spark!)
				if intent.kind == EWTypes.IntentKind.CHANNEL_ARC and not EWState.is_immune_spark(enemy) and not enemy.frozen and not enemy.stunned:
					enemy.spark = 1


static func _ai_priority(arch: String) -> int:
	if EWTypes.ENEMIES.has(arch):
		return int(EWTypes.ENEMIES[arch].get("ai_priority", 3))
	return 3


static func _choose_move_and_intent(state: EWState, enemy: EWState.BodyEntity, reach: Dictionary) -> Dictionary:
	var candidate_positions: Array[Vector2i] = [enemy.pos]
	for p in reach.keys():
		candidate_positions.append(p)

	var targets: Array[EWState.BodyEntity] = []
	for b in state.bodies.values():
		if (b.faction == EWTypes.Faction.HERO or b.is_objective) and b.hp > 0:
			targets.append(b)

	var best_score := -999999
	var best_pos := enemy.pos
	var best_intent: EWState.EnemyIntent = null

	for pos in candidate_positions:
		var base_pos_score := _score_position(state, enemy, pos, targets)
		var intents := _candidate_intents_for(state, enemy, pos, targets)
		if intents.is_empty():
			if base_pos_score > best_score:
				best_score = base_pos_score
				best_pos = pos
				best_intent = null
			continue

		for it in intents:
			var sc := base_pos_score + _score_intent(state, enemy, pos, it)
			if sc > best_score:
				best_score = sc
				best_pos = pos
				best_intent = it

	return {"pos": best_pos, "intent": best_intent}


static func _score_position(state: EWState, enemy: EWState.BodyEntity, pos: Vector2i, targets: Array[EWState.BodyEntity]) -> int:
	var score := 0
	var c := state.cell_at(pos)
	if c.surface != null:
		if c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 1:
			score -= 32
		elif c.surface.spark == 1 and not EWState.is_sealed_surface(c.surface):
			score -= 22
		elif c.surface.blight == 1 and EWState.get_body_traits(enemy).has("ORGANIC"):
			score -= 15
	if c.terrain.burning_fuel > 0:
		score -= 48 if c.terrain.kind == EWTypes.TerrainKind.BRIDGE else 32
	if state.overwatch_traps.has(pos):
		score -= 8
	if c.air != null:
		if c.air.kind == EWTypes.AirKind.SMOKE:
			score -= 10
		elif c.air.blight == 1 and EWState.get_body_traits(enemy).has("ORGANIC"):
			score -= 12
	if c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 0:
		if EWState.get_body_traits(enemy).has("FLAMMABLE"):
			score -= 8
	if not EWState.get_body_traits(enemy).has("UNSTOPPABLE"):
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var np := pos + EWTypes.dir_vec(d)
			if state.in_bounds(np) and state.cell_at(np).terrain.kind == EWTypes.TerrainKind.PIT:
				var pit_pen := 3 if (enemy.archetype == "SNIPER" and c.terrain.elevation >= 2) else 9
				score -= pit_pen

	var min_d := 99
	var obj_d := 99
	var clear_snipe_aligned := false
	for t in targets:
		var md := EWTypes.manhattan(pos, t.pos)
		min_d = mini(min_d, md)
		if t.is_objective:
			obj_d = mini(obj_d, md)
		if enemy.archetype == "SNIPER" and _has_clear_snipe_ray(state, pos, t.pos, enemy.id):
			clear_snipe_aligned = true
	if enemy.archetype == "SNIPER":
		if clear_snipe_aligned:
			score += 24
			if c.terrain.elevation >= 2:
				score += 14
		else:
			if c.terrain.elevation >= 2:
				score += 6
			score -= min_d * 3
		if min_d >= 3 and min_d <= 6:
			score += 6
		elif min_d <= 1:
			score -= 18
		if obj_d < 99:
			score -= obj_d * 2
	elif enemy.archetype == "GALE_PRIEST":
		if c.terrain.elevation >= 2:
			score += 8
		if min_d >= 2 and min_d <= 4:
			score += 10
	else:
		score -= min_d * 5
		if obj_d < 99:
			score -= obj_d * 3
	return score


static func _candidate_intents_for(state: EWState, enemy: EWState.BodyEntity, pos: Vector2i, targets: Array[EWState.BodyEntity]) -> Array[EWState.EnemyIntent]:
	var res: Array[EWState.EnemyIntent] = []
	var edef: Dictionary = EWTypes.ENEMIES.get(enemy.archetype, {})
	var base_dmg: int = int(edef.get("intent_damage", 2))
	var base_force: int = int(edef.get("intent_force", 0))
	var base_range: int = int(edef.get("intent_range", 1))
	match enemy.archetype:
		"IRON_KNIGHT":
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.CHARGE
				it.dir = d
				it.damage = base_dmg
				it.force = base_force
				it.range_tiles = base_range
				it.desc = "重盾衝鋒 (%s %d格, %d傷+力%d推)" % [EWTypes.DIR_ARROWS[d], base_range, base_dmg, base_force]
				res.append(it)

		"SNIPER":
			var s_range := EWQueries.get_sniper_range(state, pos)
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.RANGED_SNIPE
				it.dir = d
				it.range_tiles = s_range
				it.damage = base_dmg
				it.force = base_force
				it.desc = "直線狙擊 (%s %d傷·推位改道/雲霧遮蔽)" % [EWTypes.DIR_ARROWS[d], base_dmg]
				res.append(it)

		"ARSONIST":
			for t in targets:
				var d := EWTypes.manhattan(pos, t.pos)
				if d >= 1 and d <= base_range:
					var it := EWState.EnemyIntent.new()
					it.enemy_id = enemy.id
					it.kind = EWTypes.IntentKind.FIREBOMB
					it.rel_offset = t.pos - pos
					it.target_pos = t.pos
					it.dir = EWTypes.vec_to_dir(it.rel_offset)
					it.damage = base_dmg
					it.force = base_force
					it.desc = "投擲火球 (%d傷+加熱點燃/引爆炭煙)" % base_dmg
					res.append(it)

		"STORM_HOUND":
			var it := EWState.EnemyIntent.new()
			it.enemy_id = enemy.id
			it.kind = EWTypes.IntentKind.CHANNEL_ARC
			it.damage = base_dmg
			it.force = base_force
			it.desc = "蓄力放電 (導電%d格%d穿甲·電震可打斷)" % [state.config.conductive_range, base_dmg]
			res.append(it)

		"GALE_PRIEST":
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.WIND_SHIFT
				it.dir = d
				it.damage = base_dmg
				it.force = base_force
				it.desc = "蓄力改風 (%s 吹動全場雲火與輕目標·電震可斷)" % EWTypes.DIR_NAMES[d]
				res.append(it)

		"TIMBER_WARDEN":
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var np := pos + EWTypes.dir_vec(d)
				if state.in_bounds(np) and state.cell_at(np).terrain.kind != EWTypes.TerrainKind.WALL and state.cell_at(np).terrain.kind != EWTypes.TerrainKind.PIT:
					var tb := state.body_at(np)
					if tb == null:
						var it_w := EWState.EnemyIntent.new()
						it_w.enemy_id = enemy.id
						it_w.kind = EWTypes.IntentKind.BUILD_WALL
						it_w.dir = d
						it_w.damage = base_dmg
						it_w.force = base_force
						it_w.desc = "築起木柵 (%s 空地建牆/有人%d傷+推)" % [EWTypes.DIR_ARROWS[d], base_dmg]
						res.append(it_w)
					elif tb.faction == EWTypes.Faction.HERO or tb.is_objective:
						var it_m := EWState.EnemyIntent.new()
						it_m.enemy_id = enemy.id
						it_m.kind = EWTypes.IntentKind.MELEE_LINE
						it_m.dir = d
						it_m.damage = base_dmg
						it_m.force = base_force
						it_m.range_tiles = base_range
						it_m.desc = "木盾猛擊 (%s, %d傷+力%d推)" % [EWTypes.DIR_ARROWS[d], base_dmg, base_force]
						res.append(it_m)

		"BOSS_FURNACE":
			var it := EWState.EnemyIntent.new()
			it.enemy_id = enemy.id
			if state.round % 2 == 1:
				it.kind = EWTypes.IntentKind.BOSS_MAGNET_SLAM
				it.damage = base_dmg
				it.force = base_force
				it.desc = "磁爐吸聚＋周身3×3重錘 (%d傷·踉蹌可破)" % base_dmg
			else:
				var vdmg: int = int(edef.get("vent_damage", 2))
				it.kind = EWTypes.IntentKind.BOSS_VENT_ERUPTION
				it.damage = vdmg
				it.force = 0
				it.desc = "熔爐噴油＋四向烈焰衝擊 (%d傷+點燃/閃爆)" % vdmg
			res.append(it)

		_:
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.MELEE_LINE
				it.dir = d
				it.damage = base_dmg
				it.force = maxi(1, base_force)
				it.range_tiles = base_range
				it.desc = "猛擊 (%s, %d傷+力%d推)" % [EWTypes.DIR_ARROWS[d], base_dmg, maxi(1, base_force)]
				res.append(it)
	return res


static func _score_intent(state: EWState, enemy: EWState.BodyEntity, cand_pos: Vector2i, intent: EWState.EnemyIntent) -> int:
	# Pure read-only evaluation via origin_override (zero in-place mutation of state!)
	var use_virt := (cand_pos != enemy.pos and state.cell_at(cand_pos).body_id == "")
	var prev := EWQueries.compute_intent_preview(state, intent, cand_pos if use_virt else enemy.pos)
	var score := 0
	if prev["active"]:
		var tiles: Array = prev["tiles"]
		for p in tiles:
			var b := state.body_at(p)
			if b != null and b.id != enemy.id:
				if b.is_objective:
					score += 45
				elif b.faction == EWTypes.Faction.HERO:
					score += 28 + intent.damage * 4
					if intent.force > 0 and intent.dir != EWTypes.Dir.NONE:
						var behind: Vector2i = p + EWTypes.dir_vec(intent.dir)
						if not state.in_bounds(behind) or state.cell_at(behind).terrain.kind in [EWTypes.TerrainKind.WALL, EWTypes.TerrainKind.PIT]:
							score += 15
						elif state.cell_at(behind).terrain.elevation < state.cell_at(p).terrain.elevation:
							score += 12
				elif b.faction == EWTypes.Faction.ENEMY:
					score -= 35
			if intent.kind == EWTypes.IntentKind.FIREBOMB:
				var c := state.cell_at(p)
				if c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase < 1:
					score += 14
				if c.air != null and c.air.kind == EWTypes.AirKind.SMOKE:
					score += 18
			elif intent.kind == EWTypes.IntentKind.WIND_SHIFT:
				var np: Vector2i = p + EWTypes.dir_vec(intent.dir)
				var raw_tb := state.body_at(p)
				var tb_here: EWState.BodyEntity = enemy if (use_virt and p == cand_pos) else (null if (use_virt and raw_tb == enemy) else raw_tb)
				var is_light_or_oil := tb_here != null and (
					EWState.get_effective_weight(tb_here) == EWTypes.WeightClass.LIGHT or
					EWState.get_effective_coating(tb_here) == EWTypes.Coating.OILED
				)
				if state.in_bounds(np):
					var nc := state.cell_at(np)
					if is_light_or_oil and tb_here.faction == EWTypes.Faction.HERO:
						if nc.terrain.kind == EWTypes.TerrainKind.PIT or nc.terrain.kind == EWTypes.TerrainKind.WALL:
							score += 22
						elif nc.surface != null and nc.surface.substance == EWTypes.Substance.OIL and nc.surface.phase == 1:
							score += 18
					elif is_light_or_oil and tb_here.faction == EWTypes.Faction.ENEMY:
						if nc.terrain.kind == EWTypes.TerrainKind.PIT:
							score -= 35
					var raw_nb := state.body_at(np)
					var nb: EWState.BodyEntity = enemy if (use_virt and np == cand_pos) else (null if (use_virt and raw_nb == enemy) else raw_nb)
					if is_light_or_oil and tb_here.faction == EWTypes.Faction.HERO and nb != null:
						score += 16
					if nb != null and (nb.faction == EWTypes.Faction.HERO or nb.is_objective):
						var pc := state.cell_at(p)
						if (pc.surface != null and pc.surface.substance == EWTypes.Substance.OIL and pc.surface.phase == 1) or pc.air != null:
							score += 14
			elif intent.kind == EWTypes.IntentKind.BUILD_WALL:
				score += 16
				for d2 in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
					var adj: Vector2i = p + EWTypes.dir_vec(d2)
					if state.in_bounds(adj):
						var ab := state.body_at(adj)
						if ab != null:
							if ab.faction == EWTypes.Faction.HERO:
								score += 20
							elif ab.is_objective:
								score += 14
							elif ab.faction == EWTypes.Faction.ENEMY and ab.id != enemy.id and ab.archetype != "SNIPER":
								score -= 10
		if intent.kind == EWTypes.IntentKind.BOSS_MAGNET_SLAM:
			var pulls: Array = prev.get("pull_targets", [])
			for pl in pulls:
				var pbid: String = String(pl.get("body_id", ""))
				if state.bodies.has(pbid) and state.bodies[pbid].faction == EWTypes.Faction.HERO:
					score += 16

	# Directional tie-breaker: prevent blind Dir.N void shots & backwards Knight charges!
	var nearest_t: EWState.BodyEntity = null
	var nearest_d := 999
	var sum_to_t := Vector2i.ZERO
	for b in state.bodies.values():
		if (b.faction == EWTypes.Faction.HERO or b.is_objective) and b.hp > 0:
			sum_to_t += (b.pos - cand_pos)
			var md := EWTypes.manhattan(cand_pos, b.pos)
			if md < nearest_d:
				nearest_d = md
				nearest_t = b
	if nearest_t != null and intent.dir != EWTypes.Dir.NONE:
		var dv := EWTypes.dir_vec(intent.dir)
		var to_t := nearest_t.pos - cand_pos
		var dot := to_t.x * dv.x + to_t.y * dv.y
		var grp_dot := sum_to_t.x * dv.x + sum_to_t.y * dv.y
		if intent.kind == EWTypes.IntentKind.CHARGE:
			var c_tiles: Array = prev["tiles"]
			if c_tiles.is_empty():
				score -= 25
			else:
				var end_p: Vector2i = c_tiles[c_tiles.size() - 1]
				if state.cell_at(end_p).terrain.kind == EWTypes.TerrainKind.PIT:
					score -= 65
				elif score <= 0:
					score += (nearest_d - EWTypes.manhattan(end_p, nearest_t.pos)) * 4
		elif intent.kind == EWTypes.IntentKind.RANGED_SNIPE:
			var s_tiles: Array = prev["tiles"]
			if s_tiles.is_empty():
				score -= 24
			elif score <= 0:
				score -= 10
				score += (6 if grp_dot > 0 else (-6 if grp_dot < 0 else 0)) + mini(3, s_tiles.size())
		elif intent.kind == EWTypes.IntentKind.MELEE_LINE and score <= 0:
			score += 3 if dot > 0 else -3
		elif intent.kind == EWTypes.IntentKind.WIND_SHIFT and score == 0:
			score += 2 if grp_dot > 0 else -1

	return score


static func _has_clear_snipe_ray(state: EWState, from: Vector2i, to: Vector2i, self_id: String) -> bool:
	if from == to or (from.x != to.x and from.y != to.y):
		return false
	var max_r := EWQueries.get_sniper_range(state, from)
	var dist := EWTypes.manhattan(from, to)
	if dist > max_r:
		return false
	if dist > 1 and state.tile_is_obscured(from):
		return false
	var dv := EWTypes.dir_vec(EWTypes.vec_to_dir(to - from))
	for i in range(1, dist + 1):
		var p := from + dv * i
		if not state.in_bounds(p) or state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
			return false
		if i > 1 and state.tile_is_obscured(p):
			return false
		if i < dist:
			var b := state.body_at(p)
			if b != null and b.id != self_id:
				return false
			if i == 1 and state.tile_is_obscured(p):
				return false
	return true
