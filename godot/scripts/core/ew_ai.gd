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

	var order_idx := 1
	for enemy in enemies:
		if not state.bodies.has(enemy.id) or enemy.hp <= 0:
			continue
		var reach := EWQueries.get_reachable_tiles(state, enemy.id)
		var best := _choose_move_and_intent(state, enemy, reach)
		var dst: Vector2i = best["pos"]
		if dst != enemy.pos:
			if ctx != null and reach.has(dst):
				var path: Array = reach[dst]
				for step_pos: Vector2i in path:
					state.move_body_coord(enemy, step_pos)
					EWKinetics.apply_step_on_tile(ctx, enemy, step_pos)
					EWKinetics.drain_queue(ctx)
					if enemy.hp <= 0:
						break
			else:
				state.move_body_coord(enemy, dst)

		# Chill (-2 MP) has now taken effect during Beat 1 movement; clear it cleanly
		if state.bodies.has(enemy.id) and enemy.hp > 0:
			if enemy.chilled_rounds > 0:
				enemy.chilled_rounds = maxi(0, enemy.chilled_rounds - 1)
				if enemy.chilled_rounds == 0 and enemy.temp == -1:
					enemy.temp = 0
			var intent: EWState.EnemyIntent = best["intent"]
			if intent != null:
				intent.order = order_idx
				order_idx += 1
				state.intents.append(intent)
				# Storm Hound actively charges itself when locking CHANNEL_ARC (hijackable by 1 Spark!)
				if intent.kind == EWTypes.IntentKind.CHANNEL_ARC and not EWState.is_immune_spark(enemy):
					enemy.spark = 1


static func _ai_priority(arch: String) -> int:
	match arch:
		"SNIPER": return 1
		"GALE_PRIEST": return 2
		"ARSONIST": return 2
		"STORM_HOUND": return 3
		"TIMBER_WARDEN": return 4
		"IRON_KNIGHT": return 4
		"BOSS_FURNACE": return 5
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
		score -= 24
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
				score -= 9

	var min_d := 99
	for t in targets:
		min_d = mini(min_d, EWTypes.manhattan(pos, t.pos))
	if enemy.archetype == "SNIPER":
		if c.terrain.elevation >= 2:
			score += 14
		if min_d >= 3 and min_d <= 5:
			score += 12
		elif min_d <= 1:
			score -= 15
	elif enemy.archetype == "GALE_PRIEST":
		if c.terrain.elevation >= 2:
			score += 8
		if min_d >= 2 and min_d <= 4:
			score += 10
	else:
		score -= min_d * 5
	return score


static func _candidate_intents_for(state: EWState, enemy: EWState.BodyEntity, pos: Vector2i, targets: Array[EWState.BodyEntity]) -> Array[EWState.EnemyIntent]:
	var res: Array[EWState.EnemyIntent] = []
	match enemy.archetype:
		"IRON_KNIGHT":
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.CHARGE
				it.dir = d
				it.damage = 3
				it.force = 2
				it.range_tiles = 2
				it.desc = "重盾衝鋒 (%s 2格, 3傷+力2推)" % EWTypes.DIR_ARROWS[d]
				res.append(it)

		"SNIPER":
			var s_range := 7 if state.cell_at(pos).terrain.elevation >= 2 else 6
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.RANGED_SNIPE
				it.dir = d
				it.range_tiles = s_range
				it.damage = 3
				it.force = 0
				it.desc = "直線狙擊 (%s 3傷·推位改道/雲霧遮蔽)" % EWTypes.DIR_ARROWS[d]
				res.append(it)

		"ARSONIST":
			for t in targets:
				var d := EWTypes.manhattan(pos, t.pos)
				if d >= 1 and d <= 3:
					var it := EWState.EnemyIntent.new()
					it.enemy_id = enemy.id
					it.kind = EWTypes.IntentKind.FIREBOMB
					it.rel_offset = t.pos - pos
					it.target_pos = t.pos
					it.dir = EWTypes.vec_to_dir(it.rel_offset)
					it.damage = 2
					it.force = 0
					it.desc = "投擲火球 (2傷+加熱點燃/引爆炭煙)"
					res.append(it)

		"STORM_HOUND":
			var it := EWState.EnemyIntent.new()
			it.enemy_id = enemy.id
			it.kind = EWTypes.IntentKind.CHANNEL_ARC
			it.damage = 2
			it.force = 0
			it.desc = "蓄力放電 (導電4格2穿甲·電震可打斷)"
			res.append(it)

		"GALE_PRIEST":
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.WIND_SHIFT
				it.dir = d
				it.damage = 0
				it.force = 1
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
						it_w.damage = 2
						it_w.force = 1
						it_w.desc = "築起木柵 (%s 設可燃木牆擋路)" % EWTypes.DIR_ARROWS[d]
						res.append(it_w)
					elif tb.faction == EWTypes.Faction.HERO or tb.is_objective:
						var it_m := EWState.EnemyIntent.new()
						it_m.enemy_id = enemy.id
						it_m.kind = EWTypes.IntentKind.MELEE_LINE
						it_m.dir = d
						it_m.damage = 2
						it_m.force = 1
						it_m.range_tiles = 1
						it_m.desc = "木盾猛擊 (%s, 2傷+力1推)" % EWTypes.DIR_ARROWS[d]
						res.append(it_m)

		"BOSS_FURNACE":
			var it := EWState.EnemyIntent.new()
			it.enemy_id = enemy.id
			if state.round % 2 == 1:
				it.kind = EWTypes.IntentKind.BOSS_MAGNET_SLAM
				it.damage = 3
				it.force = 1
				it.desc = "磁爐吸聚＋周身3×3重錘 (3傷·踉蹌可破)"
			else:
				it.kind = EWTypes.IntentKind.BOSS_VENT_ERUPTION
				it.damage = 2
				it.force = 0
				it.desc = "熔爐噴油＋四向烈焰衝擊 (2傷+點燃/閃爆)"
			res.append(it)

		_:
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var it := EWState.EnemyIntent.new()
				it.enemy_id = enemy.id
				it.kind = EWTypes.IntentKind.MELEE_LINE
				it.dir = d
				it.damage = 2
				it.force = 1
				it.range_tiles = 1
				it.desc = "猛擊 (%s, 2傷+力1推)" % EWTypes.DIR_ARROWS[d]
				res.append(it)
	return res


static func _score_intent(state: EWState, enemy: EWState.BodyEntity, cand_pos: Vector2i, intent: EWState.EnemyIntent) -> int:
	var orig_pos := enemy.pos
	var swapped := false
	if cand_pos != orig_pos and state.cell_at(cand_pos).body_id == "":
		state.move_body_coord(enemy, cand_pos)
		swapped = true

	var prev := EWQueries.compute_intent_preview(state, intent)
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
				var tb_here := state.body_at(p)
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
					var nb := state.body_at(np)
					if nb != null and (nb.faction == EWTypes.Faction.HERO or nb.is_objective):
						var pc := state.cell_at(p)
						if (pc.surface != null and pc.surface.substance == EWTypes.Substance.OIL and pc.surface.phase == 1) or pc.air != null:
							score += 14
			elif intent.kind == EWTypes.IntentKind.BUILD_WALL:
				score += 6
				for d2 in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
					var adj: Vector2i = p + EWTypes.dir_vec(d2)
					if state.in_bounds(adj):
						var ab := state.body_at(adj)
						if ab != null:
							if ab.faction == EWTypes.Faction.HERO:
								score += 16
							elif ab.faction == EWTypes.Faction.ENEMY and ab.id != enemy.id and ab.archetype != "SNIPER":
								score -= 12

	if swapped:
		state.move_body_coord(enemy, orig_pos)
	return score
