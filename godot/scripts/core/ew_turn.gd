class_name EWTurn
extends RefCounted

## ELEMENT WARS v4 - Beat 3 World Pulse, Beat 4 Enemy Execution & End-of-Round Cleanup
## Preserves Blight weaken through Beat 4 and Chill (-2 MP) into next round Beat 1!


static func exec_world_pulse(ctx: EWSimCtx) -> void:
	var state := ctx.state
	state.beat = EWTypes.Beat.PULSE
	ctx.emit("BEAT", {"beat": EWTypes.Beat.PULSE, "text": "Beat 3：世界脈搏"})

	# --- 3.1 BLAZE SPREAD & BURN (Snapshot) ---
	var fire_sources: Array[Vector2i] = []
	for y in range(state.height):
		for x in range(state.width):
			var c := state.cell_at(Vector2i(x, y))
			var is_blaze := c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 1
			if is_blaze or c.terrain.burning_fuel > 0:
				fire_sources.append(Vector2i(x, y))

	var new_ignitions: Array[Vector2i] = []
	if state.wind != EWTypes.Dir.NONE:
		var wv := EWTypes.dir_vec(state.wind)
		for fpos in fire_sources:
			var np := fpos + wv
			if not state.in_bounds(np):
				continue
			var nc := state.cell_at(np)
			var can_burn_surf := nc.surface != null and nc.surface.substance == EWTypes.Substance.OIL and nc.surface.phase < 1
			var can_burn_wood := nc.terrain.material == EWTypes.TerrainMaterial.WOOD and nc.terrain.kind != EWTypes.TerrainKind.PIT and nc.terrain.burning_fuel == 0
			if can_burn_surf or can_burn_wood:
				new_ignitions.append(np)

	for np in new_ignitions:
		var nc := state.cell_at(np)
		if nc.surface != null and nc.surface.substance == EWTypes.Substance.OIL:
			nc.surface.phase = 1
			nc.surface.fuel = state.config.blaze_fuel
		if nc.terrain.material == EWTypes.TerrainMaterial.WOOD:
			nc.terrain.burning_fuel = state.config.blaze_fuel
		ctx.emit("FIRE_SPREAD", {"pos": np, "text": "順風延燒"})

	for fpos in fire_sources:
		var c := state.cell_at(fpos)
		var smk := EWState.AirLayer.new()
		smk.kind = EWTypes.AirKind.SMOKE
		smk.lifespan = state.config.smoke_lifespan
		EWMatter.place_air(ctx, fpos, smk)
		if c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 1:
			c.surface.fuel -= 1
			if c.surface.fuel <= 0:
				c.surface = null
		if c.terrain.burning_fuel > 0:
			c.terrain.burning_fuel -= 1
			if c.terrain.durability > 0:
				c.terrain.durability -= 1
				if c.terrain.durability <= 0:
					EWMatter.destroy_terrain(ctx, fpos)
	EWKinetics.drain_queue(ctx)

	var all_burning_tiles: Dictionary = {}
	for p in fire_sources:
		all_burning_tiles[p] = true
	for p in new_ignitions:
		all_burning_tiles[p] = true

	var bkeys := state.bodies.keys()
	bkeys.sort()
	for k in bkeys:
		if not state.bodies.has(k):
			continue
		var b: EWState.BodyEntity = state.bodies[k]
		if (all_burning_tiles.has(b.pos) or b.burning_rounds > 0) and not EWState.has_relic_immunity(b, "BURN"):
			var was_enemy := b.faction == EWTypes.Faction.ENEMY
			if state.config.burn_pulse_damage > 0:
				EWMatter.apply_damage(ctx, b, state.config.burn_pulse_damage, true, "PULSE_BURN")
			if was_enemy and b.hp <= 0 and new_ignitions.has(b.pos):
				ctx.major_tags["WIND_FIRE_KILL"] = true

	# --- 3.2 AIR DRIFT ALONG ARENA WIND (Snapshot, stops at WALL Wind Shadow) ---
	var air_snap: Array = []
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			if state.cell_at(p).air != null:
				air_snap.append([p, state.cell_at(p).air])
				state.cell_at(p).air = null

	for item in air_snap:
		var old_p: Vector2i = item[0]
		var cloud: EWState.AirLayer = item[1]
		var dst := old_p
		if state.wind != EWTypes.Dir.NONE:
			var cand := old_p + EWTypes.dir_vec(state.wind)
			if not state.in_bounds(cand):
				continue
			elif state.cell_at(cand).terrain.kind == EWTypes.TerrainKind.WALL:
				dst = old_p
			else:
				dst = cand
		cloud.lifespan -= 1
		if cloud.lifespan <= 0:
			var tb := state.body_at(dst)
			if tb != null and cloud.kind == EWTypes.AirKind.VAPOR:
				if cloud.spark == 1 and not EWState.is_immune_spark(tb):
					EWMatter.apply_damage(ctx, tb, 1, true, "CLOUD_SPARK")
				if cloud.blight == 1 and not EWState.is_immune_blight(tb) and EWState.get_body_traits(tb).has("ORGANIC"):
					tb.blight = mini(EWTypes.MAX_BLIGHT, tb.blight + 1)
			ctx.emit("AIR_FADE", {"pos": dst, "text": "雲霧消散"})
		else:
			EWMatter.place_air(ctx, dst, cloud)
			if dst != old_p:
				ctx.emit("AIR_MOVE", {"from": old_p, "to": dst})
	EWKinetics.drain_queue(ctx)

	# --- 3.3 STRICTLY DOWNHILL LIQUID FLOW (Snapshot, coats bodies below!) ---
	var flow_moves: Array = []
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var c := state.cell_at(p)
			if c.surface == null:
				continue
			var is_water_liq := c.surface.substance == EWTypes.Substance.WATER and c.surface.phase == 0
			var is_oil_liq := c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 0
			if not (is_water_liq or is_oil_liq):
				continue
			var my_elev := c.terrain.elevation
			var best_n := Vector2i(-1, -1)
			var best_elev := my_elev
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var n := p + EWTypes.dir_vec(d)
				if not state.in_bounds(n):
					continue
				var nc := state.cell_at(n)
				if nc.terrain.kind == EWTypes.TerrainKind.WALL:
					continue
				if nc.terrain.elevation < best_elev:
					best_elev = nc.terrain.elevation
					best_n = n
			if best_n != Vector2i(-1, -1):
				flow_moves.append([p, best_n, c.surface.clone()])

	for fm in flow_moves:
		var fp: Vector2i = fm[0]
		var tp: Vector2i = fm[1]
		var surf: EWState.SurfaceLayer = fm[2]
		if not state.cell_at(fp).terrain.is_water_source:
			state.cell_at(fp).surface = null
		if state.cell_at(tp).terrain.kind != EWTypes.TerrainKind.PIT:
			EWMatter.place_surface(ctx, tp, surf, EWTypes.vec_to_dir(tp - fp))
			var tb := state.body_at(tp)
			if tb != null:
				var coat := EWTypes.Coating.WET if surf.substance == EWTypes.Substance.WATER else EWTypes.Coating.OILED
				EWMatter.set_body_coating(tb, coat, state.config.coating_duration)
		ctx.emit("FLOW", {"from": fp, "to": tp})
	EWKinetics.drain_queue(ctx)

	# --- 3.4 BLIGHT PULSE DOT, CHALICE CURSE & TEMPERATE ICE MELT ---
	# NOTE: Blight, Brittle, Coating, and Chill are NOT decremented here so Beat 4 & Beat 1 feel full impact!
	bkeys = state.bodies.keys()
	bkeys.sort()
	for k in bkeys:
		if not state.bodies.has(k):
			continue
		var b: EWState.BodyEntity = state.bodies[k]
		if b.blight > 0 and EWState.get_body_traits(b).has("ORGANIC"):
			if state.config.blight_pulse_damage > 0:
				EWMatter.apply_damage(ctx, b, state.config.blight_pulse_damage, true, "BLIGHT_DOT")
		if b.hp <= 0:
			continue
		if EWState.has_relic_hook(b, "WET_SELF_CORRODE") and EWState.get_effective_coating(b) == EWTypes.Coating.WET:
			EWMatter.apply_damage(ctx, b, 1, true, "CHALICE_CURSE")

	if state.ambient_temp == EWTypes.AmbientTemp.TEMPERATE:
		for y in range(state.height):
			for x in range(state.width):
				var p := Vector2i(x, y)
				var s := state.cell_at(p).surface
				if s != null and EWState.is_sealed_surface(s):
					s.ice_decay_pulses -= 1
					if s.ice_decay_pulses <= 0:
						var sp := s.spark
						s.phase = 0
						s.spark = 0
						ctx.emit("PHASE_SHIFT", {"pos": p, "text": "冰面自然融解"})
						if sp == 1:
							EWMatter.trigger_overload(ctx, p, true)
	EWKinetics.drain_queue(ctx)


static func exec_enemy_intents(ctx: EWSimCtx) -> void:
	var state := ctx.state
	state.beat = EWTypes.Beat.ENEMY_EXEC
	ctx.emit("BEAT", {"beat": EWTypes.Beat.ENEMY_EXEC, "text": "Beat 4：敵勢結算"})

	var ordered := state.intents.duplicate()
	ordered.sort_custom(func(a: EWState.EnemyIntent, b: EWState.EnemyIntent) -> bool:
		return a.order < b.order
	)

	for intent in ordered:
		if state.bodies.has(intent.enemy_id):
			var en: EWState.BodyEntity = state.bodies[intent.enemy_id]
			EWKinetics.check_overwatch_trigger(ctx, en, en.pos)
			EWKinetics.drain_queue(ctx)

		var prev := EWQueries.compute_intent_preview(state, intent)
		var boss_partial_pull: bool = bool(prev.get("partial_pull", false))
		if not prev["active"] and not boss_partial_pull:
			if state.bodies.has(intent.enemy_id):
				ctx.emit("INTENT_SKIPPED", {"body_id": intent.enemy_id, "pos": state.bodies[intent.enemy_id].pos, "text": prev["reason"]})
			continue

		var enemy: EWState.BodyEntity = state.bodies[intent.enemy_id]
		var weak_penalty := 1 if (enemy.blight > 0 and EWState.get_body_traits(enemy).has("ORGANIC")) else 0
		var eff_dmg := maxi(0, intent.damage - weak_penalty)
		var eff_force := maxi(0, intent.force - weak_penalty)
		var tiles: Array = prev["tiles"]

		ctx.emit("ENEMY_ACT", {"body_id": enemy.id, "pos": enemy.pos, "tiles": tiles, "desc": intent.desc})

		match intent.kind:
			EWTypes.IntentKind.MELEE_LINE:
				for tpos in tiles:
					var victim := state.body_at(tpos)
					if victim != null:
						if victim.faction == EWTypes.Faction.ENEMY:
							ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
						if eff_dmg > 0:
							EWMatter.apply_damage(ctx, victim, eff_dmg, false, "ENEMY_MELEE")
						if victim.hp > 0 and eff_force > 0:
							EWKinetics.apply_impulse(ctx, victim.pos, intent.dir, eff_force, EWTypes.ImpulseMedium.STRIKE)

			EWTypes.IntentKind.CHARGE:
				var dv := EWTypes.dir_vec(intent.dir)
				for _step in range(intent.range_tiles):
					var nxt := enemy.pos + dv
					if not state.in_bounds(nxt) or state.cell_at(nxt).terrain.kind == EWTypes.TerrainKind.WALL:
						break
					var victim := state.body_at(nxt)
					if victim != null:
						if victim.faction == EWTypes.Faction.ENEMY:
							ctx.award_reaction_flux("FRIENDLY_FIRE", nxt)
						if eff_dmg > 0:
							EWMatter.apply_damage(ctx, victim, eff_dmg, false, "ENEMY_CHARGE")
						if victim.hp > 0 and eff_force > 0:
							EWKinetics.apply_impulse(ctx, victim.pos, intent.dir, eff_force, EWTypes.ImpulseMedium.STRIKE)
						break
					state.move_body_coord(enemy, nxt)
					if state.cell_at(nxt).terrain.kind == EWTypes.TerrainKind.PIT:
						EWKinetics.resolve_pit_fall(ctx, enemy, nxt - dv)
						break
					if EWKinetics.check_overwatch_trigger(ctx, enemy, nxt):
						EWKinetics.drain_queue(ctx)
						if not state.bodies.has(enemy.id) or enemy.hp <= 0 or enemy.frozen or enemy.rooted or enemy.stunned or enemy.pos != nxt:
							break
					EWKinetics.apply_step_on_tile(ctx, enemy, nxt)
					if enemy.hp <= 0:
						break
					var is_slip := EWState.get_surface_traits(state.cell_at(nxt).surface).has("SLIPPERY")
					var is_oiled := EWState.get_effective_coating(enemy) == EWTypes.Coating.OILED
					if is_slip or is_oiled:
						var pset: Dictionary = {}
						EWKinetics.push_body(ctx, enemy, intent.dir, 1, EWTypes.ImpulseMedium.STRIKE, pset)
						break

			EWTypes.IntentKind.RANGED_SNIPE:
				for tpos in tiles:
					var victim := state.body_at(tpos)
					if victim != null and eff_dmg > 0:
						if victim.faction == EWTypes.Faction.ENEMY:
							ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
						EWMatter.apply_damage(ctx, victim, eff_dmg, false, "SNIPE")

			EWTypes.IntentKind.FIREBOMB:
				for tpos in tiles:
					var victim := state.body_at(tpos)
					if victim != null and eff_dmg > 0:
						if victim.faction == EWTypes.Faction.ENEMY:
							ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
						EWMatter.apply_damage(ctx, victim, eff_dmg, false, "FIREBOMB")
					EWMatter.apply_thermal(ctx, tpos, +1)

			EWTypes.IntentKind.CHANNEL_ARC:
				EWMatter.apply_spark(ctx, enemy.pos)
				for tpos in tiles:
					var victim := state.body_at(tpos)
					if victim != null and victim.id != enemy.id and eff_dmg > 0:
						EWMatter.apply_damage(ctx, victim, eff_dmg, true, "CHANNEL_ARC")

			EWTypes.IntentKind.BOSS_MAGNET_SLAM:
				var bkeys := state.bodies.keys()
				bkeys.sort()
				for k in bkeys:
					if not state.bodies.has(k) or k == enemy.id:
						continue
					var mb: EWState.BodyEntity = state.bodies[k]
					if EWState.get_body_traits(mb).has("METALLIC") and (mb.pos.x == enemy.pos.x or mb.pos.y == enemy.pos.y):
						var pull_d := EWTypes.vec_to_dir(enemy.pos - mb.pos)
						var pset: Dictionary = {}
						EWKinetics.push_body(ctx, mb, pull_d, 2, EWTypes.ImpulseMedium.MAGNET, pset)
				if enemy.staggered:
					ctx.emit("INTENT_SKIPPED", {"body_id": enemy.id, "pos": enemy.pos, "text": "首領踉蹌：重錘破招！"})
				else:
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							if dx == 0 and dy == 0:
								continue
							var p := enemy.pos + Vector2i(dx, dy)
							if not state.in_bounds(p):
								continue
							var v := state.body_at(p)
							if v != null and eff_dmg > 0:
								EWMatter.apply_damage(ctx, v, eff_dmg, false, "BOSS_SLAM")

			EWTypes.IntentKind.WIND_SHIFT:
				state.wind = intent.dir
				ctx.emit("WIND_CHANGE", {"wind": state.wind, "pos": enemy.pos, "text": "敵方改風：" + EWTypes.DIR_NAMES[state.wind]})
				var gtiles: Array = tiles.duplicate()
				var dv := EWTypes.dir_vec(intent.dir)
				gtiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
					return (a.x * dv.x + a.y * dv.y) > (b.x * dv.x + b.y * dv.y)
				)
				for gp in gtiles:
					EWKinetics.apply_impulse(ctx, gp, intent.dir, 1, EWTypes.ImpulseMedium.GUST)

			EWTypes.IntentKind.BUILD_WALL:
				for bp in tiles:
					var occ := state.body_at(bp)
					if occ != null:
						if eff_dmg > 0:
							EWMatter.apply_damage(ctx, occ, eff_dmg, false, "ENEMY_MELEE")
						if occ.hp > 0:
							EWKinetics.apply_impulse(ctx, bp, intent.dir, 1, EWTypes.ImpulseMedium.STRIKE)
					else:
						var ter := state.cell_at(bp).terrain
						if ter.kind != EWTypes.TerrainKind.WALL and ter.kind != EWTypes.TerrainKind.PIT:
							ter.kind = EWTypes.TerrainKind.WALL
							ter.elevation = 2
							ter.material = EWTypes.TerrainMaterial.WOOD
							ter.durability = 2
							state.cell_at(bp).surface = null
							ctx.emit("TERRAIN_BUILD", {"pos": bp, "text": "築起木柵"})

		EWKinetics.drain_queue(ctx)

	end_of_round_cleanup(ctx)


static func end_of_round_cleanup(ctx: EWSimCtx) -> void:
	var state := ctx.state
	for b: EWState.BodyEntity in state.bodies.values():
		var c := state.cell_at(b.pos)
		b.stunned = false
		b.rooted = false
		if b.staggered:
			b.staggered = false
			b.stagger_immune_rounds = state.config.boss_stagger_immunity
		elif b.stagger_immune_rounds > 0:
			b.stagger_immune_rounds -= 1
		if b.frozen:
			b.frozen = false
			b.coating = EWTypes.Coating.NONE
			b.coating_rounds = 0
			b.temp = 0
			b.chilled_rounds = 0
		# Blight decays AFTER Beat 4 weakening was active!
		if b.blight > 0:
			var in_blight_env: bool = (
				(c.surface != null and c.surface.blight == 1 and not EWState.is_sealed_surface(c.surface)) or
				(c.air != null and c.air.blight == 1)
			)
			if not in_blight_env:
				b.blight = maxi(0, b.blight - 1)
		if b.burning_rounds > 0:
			b.burning_rounds -= 1
		if b.brittle_rounds > 0:
			b.brittle_rounds -= 1
		if b.temp_metallic_rounds > 0:
			b.temp_metallic_rounds -= 1
		if b.coating_rounds > 0:
			var in_water: bool = b.coating == EWTypes.Coating.WET and c.surface != null and c.surface.substance == EWTypes.Substance.WATER and c.surface.phase == 0
			var in_oil: bool = b.coating == EWTypes.Coating.OILED and c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 0
			if not in_water and not in_oil:
				b.coating_rounds -= 1
				if b.coating_rounds <= 0:
					b.coating = EWTypes.Coating.NONE
		# Keep temp = -1 while chilled_rounds > 0 so next Beat 1 applies -2 MP!
		if b.temp != 0 and b.chilled_rounds == 0 and b.burning_rounds == 0:
			b.temp = 0
		if b.faction == EWTypes.Faction.HERO:
			b.moved_this_turn = false
			b.acted_this_turn = false
			b.free_wind_used = false

	for y in range(state.height):
		for x in range(state.width):
			var ter := state.cell_at(Vector2i(x, y)).terrain
			if ter.temp_conductive_rounds > 0:
				ter.temp_conductive_rounds -= 1
			if ter.temp_brittle_rounds > 0:
				ter.temp_brittle_rounds -= 1
			var air := state.cell_at(Vector2i(x, y)).air
			if air != null and air.temp_brittle_rounds > 0:
				air.temp_brittle_rounds -= 1

	state.law_rewrite_used = false
	state.overwatch_traps.clear()
