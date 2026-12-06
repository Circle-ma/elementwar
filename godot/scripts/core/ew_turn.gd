class_name EWTurn
extends RefCounted

## ELEMENT WARS v5 - Beat 3 World Pulse, Beat 4 Enemy Execution, Spawn Portals & Biome Cleanup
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
			nc.surface.fuel = EWState.get_effective_blaze_fuel(state)
		if nc.terrain.material == EWTypes.TerrainMaterial.WOOD:
			nc.terrain.burning_fuel = EWState.get_effective_blaze_fuel(state)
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
				ctx.emit("AIR_FADE", {"pos": old_p, "text": "雲霧吹散"})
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
				if surf.substance == EWTypes.Substance.WATER:
					var active_w := state.cell_at(tp).surface
					EWKinetics.apply_water_contact(ctx, tb, active_w if active_w != null else surf, tp)
				else:
					EWMatter.set_body_coating(tb, EWTypes.Coating.OILED, state.config.coating_duration)
		ctx.emit("FLOW", {"from": fp, "to": tp})
	EWKinetics.drain_queue(ctx)

	# --- 3.4 BLIGHT PULSE DOT, CHALICE CURSE & ACTIVE BIOME PULSE ---
	# NOTE: Blight, Brittle, Coating, Chill & Enemy Root are preserved for Beat 4 / next Beat 1!
	bkeys = state.bodies.keys()
	bkeys.sort()
	for k in bkeys:
		if not state.bodies.has(k):
			continue
		var b: EWState.BodyEntity = state.bodies[k]
		if b.blight > 0 and EWState.get_body_traits(b).has("ORGANIC"):
			var bl_dmg := b.blight * state.config.blight_pulse_damage
			if bl_dmg > 0:
				EWMatter.apply_damage(ctx, b, bl_dmg, true, "BLIGHT_DOT")
		if b.hp <= 0:
			continue
		if EWState.has_relic_hook(b, "WET_SELF_CORRODE") and EWState.get_effective_coating(b) == EWTypes.Coating.WET:
			EWMatter.apply_damage(ctx, b, 1, true, "CHALICE_CURSE")

	# Active Biome Pulse (Snapshot existing liquid water BEFORE melting ice!)
	var standing_water: Array[Vector2i] = []
	if state.ambient_temp == EWTypes.AmbientTemp.FROST or state.ambient_temp == EWTypes.AmbientTemp.ARID:
		for y in range(state.height):
			for x in range(state.width):
				var wp := Vector2i(x, y)
				var wc := state.cell_at(wp)
				if wc.surface != null and wc.surface.substance == EWTypes.Substance.WATER and wc.surface.phase == 0 and wc.terrain.burning_fuel == 0:
					standing_water.append(wp)

	if state.ambient_temp == EWTypes.AmbientTemp.FROST:
		for wp in standing_water:
			var ws := state.cell_at(wp).surface
			if ws != null and ws.substance == EWTypes.Substance.WATER and ws.phase == 0:
				ws.phase = -1
				ws.ice_decay_pulses = EWState.get_effective_ice_decay(state)
				ctx.emit("PHASE_SHIFT", {"pos": wp, "sfx_key": "frost", "substance": "WATER", "text": "寒潮結冰"})
	elif state.ambient_temp == EWTypes.AmbientTemp.ARID:
		for wp in standing_water:
			var wc := state.cell_at(wp)
			if wc.terrain.is_water_source:
				continue
			if wc.surface != null and wc.surface.substance == EWTypes.Substance.WATER and wc.surface.phase == 0:
				var sp_w := wc.surface.spark
				var bl_w := wc.surface.blight
				wc.surface = null
				EWMatter.emit_vapor(ctx, wp, sp_w, bl_w)
				ctx.emit("PHASE_SHIFT", {"pos": wp, "sfx_key": "water", "substance": "WATER", "text": "燥熱蒸發成霧"})

	if state.ambient_temp != EWTypes.AmbientTemp.FROST:
		var melt_step := 2 if state.ambient_temp == EWTypes.AmbientTemp.ARID else 1
		for y in range(state.height):
			for x in range(state.width):
				var p := Vector2i(x, y)
				var s := state.cell_at(p).surface
				if s != null and EWState.is_sealed_surface(s):
					s.ice_decay_pulses -= melt_step
					if s.ice_decay_pulses <= 0:
						var sp := s.spark
						s.phase = 0
						s.spark = 0
						var mtxt := "燥熱融冰" if melt_step > 1 else "冰面自然融解"
						ctx.emit("PHASE_SHIFT", {"pos": p, "sfx_key": "water", "substance": "WATER", "text": mtxt})
						if sp == 1:
							EWMatter.trigger_overload(ctx, p, true)
	EWKinetics.drain_queue(ctx)


static func exec_enemy_intents(ctx: EWSimCtx, step_frames: Array = [], record_steps: bool = false) -> void:
	var state := ctx.state
	state.beat = EWTypes.Beat.ENEMY_EXEC
	ctx.emit("BEAT", {"beat": EWTypes.Beat.ENEMY_EXEC, "text": "Beat 4：敵勢結算"})

	var ordered := state.intents.duplicate()
	ordered.sort_custom(func(a: EWState.EnemyIntent, b: EWState.EnemyIntent) -> bool:
		return a.order < b.order
	)

	for intent in ordered:
		var ev_start := ctx.events.size()
		var acted := exec_single_enemy_intent(ctx, intent)
		if record_steps and ctx.events.size() > ev_start:
			step_frames.append({
				"order": intent.order,
				"enemy_id": intent.enemy_id,
				"acted": acted,
				"state": ctx.state.clone(),
				"events": ctx.events.slice(ev_start),
			})

	end_of_round_cleanup(ctx)


static func exec_single_enemy_intent(ctx: EWSimCtx, intent: EWState.EnemyIntent) -> bool:
	var state := ctx.state
	if state.bodies.has(intent.enemy_id):
		var en: EWState.BodyEntity = state.bodies[intent.enemy_id]
		EWKinetics.check_overwatch_trigger(ctx, en, en.pos)
		EWKinetics.drain_queue(ctx)

	var prev := EWQueries.compute_intent_preview(state, intent)
	var boss_partial_pull: bool = bool(prev.get("partial_pull", false))
	var boss_partial_vent: bool = bool(prev.get("partial_vent", false))
	if not prev["active"] and not boss_partial_pull and not boss_partial_vent:
		if state.bodies.has(intent.enemy_id):
			ctx.emit("INTENT_SKIPPED", {"body_id": intent.enemy_id, "pos": state.bodies[intent.enemy_id].pos, "text": prev["reason"]})
		return false

	var enemy: EWState.BodyEntity = state.bodies[intent.enemy_id]
	var weak_penalty := enemy.blight if (enemy.blight > 0 and EWState.get_body_traits(enemy).has("ORGANIC")) else 0
	if weak_penalty > 0 and intent.damage > 0:
		ctx.major_tags["BLIGHT_WEAKEN"] = true
	var eff_dmg := maxi(0, intent.damage - weak_penalty)
	var eff_force := maxi(0, intent.force - weak_penalty)
	var tiles: Array = prev["tiles"]

	ctx.emit("ENEMY_ACT", {"body_id": enemy.id, "order": intent.order, "pos": enemy.pos, "tiles": tiles, "desc": intent.desc})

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
				var cur_elev := state.cell_at(enemy.pos).terrain.elevation
				var nxt := enemy.pos + dv
				if not state.in_bounds(nxt) or state.cell_at(nxt).terrain.kind == EWTypes.TerrainKind.WALL:
					break
				if state.cell_at(nxt).terrain.elevation > cur_elev:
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
				if state.cell_at(nxt).terrain.elevation < cur_elev:
					EWKinetics.resolve_drop_slam(ctx, enemy, nxt)
					if enemy.hp <= 0:
						break
				if EWKinetics.check_overwatch_trigger(ctx, enemy, nxt):
					EWKinetics.drain_queue(ctx)
					if not state.bodies.has(enemy.id) or enemy.hp <= 0 or enemy.frozen or enemy.rooted or enemy.stunned or enemy.pos != nxt:
						break
				EWKinetics.apply_step_on_tile(ctx, enemy, nxt)
				if enemy.hp <= 0:
					break
				var n_traits := EWState.get_surface_traits(state.cell_at(nxt).surface)
				if n_traits.has("STICKY"):
					ctx.emit("STATUS", {"pos": nxt, "body_id": enemy.id, "text": "黏脂煞停"})
					break
				var is_slip := n_traits.has("SLIPPERY")
				var is_oiled := EWState.get_effective_coating(enemy) == EWTypes.Coating.OILED
				if is_slip or is_oiled:
					var pset: Dictionary = {}
					EWKinetics.push_body(ctx, enemy, intent.dir, 1, EWTypes.ImpulseMedium.STRIKE, pset)
					break

		EWTypes.IntentKind.RANGED_SNIPE:
			for tpos in tiles:
				var victim := state.body_at(tpos)
				if victim != null:
					if victim.faction == EWTypes.Faction.ENEMY:
						ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
					if EWState.is_shatterable_prop(victim):
						EWKinetics.shatter_prop(ctx, victim, intent.dir)
					elif eff_dmg > 0:
						EWMatter.apply_damage(ctx, victim, eff_dmg, false, "SNIPE")
					break

		EWTypes.IntentKind.FIREBOMB:
			for tpos in tiles:
				var victim := state.body_at(tpos)
				if victim != null and eff_dmg > 0:
					if victim.faction == EWTypes.Faction.ENEMY:
						ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
					EWMatter.apply_damage(ctx, victim, eff_dmg, false, "FIREBOMB")
				EWMatter.apply_thermal(ctx, tpos, +1)

		EWTypes.IntentKind.CHANNEL_ARC:
			# Discharge stored Beat-1 charge along conductive network (never self-overloads!)
			var arc_edges := EWQueries.collect_conductive_edges(state, enemy.pos, state.config.conductive_range)
			enemy.spark = 0
			ctx.emit("SPARK_CHARGE", {"pos": enemy.pos, "tiles": tiles, "edges": arc_edges, "sfx_key": "spark", "text": "蓄雷放電！"})
			for tpos in tiles:
				var tc := state.cell_at(tpos)
				if tc.surface != null and EWState.get_surface_traits(tc.surface).has("CONDUCTIVE"):
					tc.surface.spark = 1
				if tc.air != null and tc.air.kind == EWTypes.AirKind.VAPOR:
					tc.air.spark = 1
				var victim := state.body_at(tpos)
				if victim != null and victim.id != enemy.id:
					if EWState.is_immune_spark(victim):
						ctx.emit("STATUS", {"pos": tpos, "body_id": victim.id, "text": "絕緣免疫"})
						continue
					if EWState.has_relic_hook(victim, "ABSORB_OVERLOAD_TO_FLUX"):
						ctx.award_reaction_flux("OVERLOAD", tpos, true)
						ctx.emit("STATUS", {"pos": tpos, "body_id": victim.id, "text": "避雷鎧吸收！"})
						continue
					if victim.faction == EWTypes.Faction.ENEMY:
						ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
					if eff_dmg > 0:
						EWMatter.apply_damage(ctx, victim, eff_dmg, true, "CHANNEL_ARC")
					if victim.hp > 0 and EWState.get_body_traits(victim).has("CONDUCTIVE"):
						victim.spark = 1

		EWTypes.IntentKind.BOSS_MAGNET_SLAM:
			var axial_metals: Array[EWState.BodyEntity] = []
			for k in state.bodies.keys():
				if k == enemy.id:
					continue
				var mb: EWState.BodyEntity = state.bodies[k]
				if EWState.get_body_traits(mb).has("METALLIC") and (mb.pos.x == enemy.pos.x or mb.pos.y == enemy.pos.y):
					axial_metals.append(mb)
			axial_metals.sort_custom(func(a: EWState.BodyEntity, b: EWState.BodyEntity) -> bool:
				var da := EWTypes.manhattan(enemy.pos, a.pos)
				var db := EWTypes.manhattan(enemy.pos, b.pos)
				return da < db if da != db else a.id < b.id
			)
			for mb in axial_metals:
				if not state.bodies.has(mb.id) or mb.hp <= 0:
					continue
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
							if v.faction == EWTypes.Faction.ENEMY:
								ctx.award_reaction_flux("FRIENDLY_FIRE", p)
							EWMatter.apply_damage(ctx, v, eff_dmg, false, "BOSS_SLAM")

		EWTypes.IntentKind.BOSS_VENT_ERUPTION:
			# Phase A: Always spills Oil on 4 adjacent cardinal tiles
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var op := enemy.pos + EWTypes.dir_vec(d)
				if state.in_bounds(op) and state.cell_at(op).terrain.kind != EWTypes.TerrainKind.WALL:
					EWMatter.splash_liquid(ctx, op, EWTypes.Substance.OIL, d)
			if enemy.staggered:
				ctx.emit("INTENT_SKIPPED", {"body_id": enemy.id, "pos": enemy.pos, "text": "首領踉蹌：烈焰破招(僅噴油)！"})
			else:
				for tpos in tiles:
					var v := state.body_at(tpos)
					if v != null and eff_dmg > 0:
						if v.faction == EWTypes.Faction.ENEMY:
							ctx.award_reaction_flux("FRIENDLY_FIRE", tpos)
						EWMatter.apply_damage(ctx, v, eff_dmg, false, "BOSS_VENT")
					EWMatter.apply_thermal(ctx, tpos, +1)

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
						state.cell_at(bp).air = null
						state.overwatch_traps.erase(bp)
						ctx.emit("TERRAIN_BUILD", {"pos": bp, "text": "築起木柵"})

	EWKinetics.drain_queue(ctx)
	return true


static func end_of_round_cleanup(ctx: EWSimCtx) -> void:
	var state := ctx.state
	for b: EWState.BodyEntity in state.bodies.values():
		var c := state.cell_at(b.pos)
		b.stunned = false
		# Keep enemy.rooted & enemy.chilled_rounds alive into next Beat 1; clear non-enemy!
		if b.faction != EWTypes.Faction.ENEMY:
			b.rooted = false
			if b.chilled_rounds > 0:
				b.chilled_rounds = maxi(0, b.chilled_rounds - 1)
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
			b.catalyst_used_this_turn = false
			b.free_wind_used = false

	for y in range(state.height):
		for x in range(state.width):
			var ter := state.cell_at(Vector2i(x, y)).terrain
			if ter.temp_conductive_rounds > 0:
				ter.temp_conductive_rounds -= 1
			if ter.temp_brittle_rounds > 0:
				ter.temp_brittle_rounds -= 1

	state.law_rewrite_used = false
	state.overwatch_used_this_turn = false
	# Persistent Overwatch traps decay TTL instead of expiring immediately!
	var expired_traps: Array[Vector2i] = []
	for tp: Vector2i in state.overwatch_traps.keys():
		var td: Dictionary = state.overwatch_traps[tp]
		var ttl := int(td.get("ttl", 1)) - 1
		if ttl <= 0:
			expired_traps.append(tp)
		else:
			td["ttl"] = ttl
	for tp in expired_traps:
		state.overwatch_traps.erase(tp)


static func resolve_pending_spawns(ctx: EWSimCtx) -> void:
	var state := ctx.state
	var remaining: Array[EWState.SpawnTelegraph] = []
	for sp in state.pending_spawns:
		if sp.rounds_until > 1:
			var nxt_sp := sp.clone()
			nxt_sp.rounds_until -= 1
			remaining.append(nxt_sp)
			continue
		if not state.in_bounds(sp.pos):
			continue
		var c := state.cell_at(sp.pos)
		if c.terrain.kind == EWTypes.TerrainKind.PIT:
			ctx.award_reaction_flux("PIT_KILL", sp.pos)
			ctx.emit("PIT_KILL", {"pos": sp.pos, "text": "增援墜入深淵！"})
			continue
		if c.terrain.kind == EWTypes.TerrainKind.WALL:
			if c.terrain.durability > 0:
				c.terrain.durability -= 1
				if c.terrain.durability <= 0:
					EWMatter.destroy_terrain(ctx, sp.pos)
				var d_sp := sp.clone()
				d_sp.rounds_until = 1
				remaining.append(d_sp)
				ctx.award_reaction_flux("SPAWN_BLOCK", sp.pos, false)
				ctx.emit("SPAWN_BLOCK", {"pos": sp.pos, "text": "牆垣封堵增援！"})
				continue
			var spill := _find_valid_spawn_tile(state, sp.pos)
			if spill == Vector2i(-1, -1):
				ctx.emit("SPAWN_BLOCK", {"pos": sp.pos, "text": "裂隙無落點消散！"})
				continue
			sp.pos = spill
			c = state.cell_at(sp.pos)
		var blocker := state.body_at(sp.pos)
		if blocker != null:
			var b_sp := sp.clone()
			b_sp.rounds_until = 1
			remaining.append(b_sp)
			var living_block := blocker.faction == EWTypes.Faction.HERO or blocker.faction == EWTypes.Faction.ENEMY
			ctx.award_reaction_flux("SPAWN_BLOCK", sp.pos, living_block)
			ctx.emit("SPAWN_BLOCK", {"pos": sp.pos, "body_id": blocker.id, "text": "堵門鎮壓！" if living_block else "物件堵門(無靈能)"})
			if EWState.is_shatterable_prop(blocker):
				EWKinetics.shatter_prop(ctx, blocker, EWTypes.Dir.NONE)
			else:
				if state.config.spawn_block_damage > 0:
					EWMatter.apply_damage(ctx, blocker, state.config.spawn_block_damage, true, "SPAWN_BLOCK", false)
				if blocker.hp > 0 and EWState.is_collision_brittle(blocker):
					EWMatter.trigger_brittle_burst(ctx, blocker)
			EWKinetics.drain_queue(ctx)
			continue

		var eid := sp.id if (sp.id != "" and not state.bodies.has(sp.id)) else "wave_%s_r%d_%d_%d" % [sp.archetype.to_lower(), state.round, sp.pos.x, sp.pos.y]
		var new_e := EWMatter.create_enemy_from_def(sp.archetype, eid, sp.pos, sp.hp_override)
		state.add_body(new_e)
		ctx.emit("SPAWN", {"pos": sp.pos, "body_id": new_e.id, "text": "增援現身：" + new_e.display_name})
		EWKinetics.apply_step_on_tile(ctx, new_e, sp.pos)
		if state.bodies.has(new_e.id) and new_e.hp > 0:
			EWKinetics.check_overwatch_trigger(ctx, new_e, sp.pos)
		EWKinetics.drain_queue(ctx)

	state.pending_spawns = remaining

	# Schedule new telegraphed waves for this round (or pull earliest wave forward if board is empty!)
	var no_enemies_or_portals := state.get_enemies().is_empty() and state.pending_spawns.is_empty()
	var pulled_early := false
	var kept_waves: Array[Dictionary] = []
	for w in state.wave_schedule:
		var due := int(w.get("round", 99)) <= state.round
		if not due and no_enemies_or_portals and not pulled_early:
			due = true
			pulled_early = true
		if due:
			for raw_s in w.get("spawns", []):
				var spos: Vector2i = raw_s["pos"]
				var safe_pos := _find_valid_spawn_tile(state, spos)
				if safe_pos != Vector2i(-1, -1):
					var nsp := EWState.SpawnTelegraph.new()
					nsp.pos = safe_pos
					nsp.archetype = String(raw_s.get("archetype", "ARSONIST"))
					nsp.id = String(raw_s.get("id", ""))
					nsp.hp_override = int(raw_s.get("hp", -1))
					nsp.rounds_until = 1
					state.pending_spawns.append(nsp)
					var edef: Dictionary = EWTypes.ENEMIES.get(nsp.archetype, {})
					ctx.emit("SPAWN_TELEGRAPH", {
						"pos": safe_pos, "archetype": nsp.archetype,
						"text": "裂隙預警：%s 下輪現身！" % String(edef.get("display_name", nsp.archetype))
					})
		else:
			kept_waves.append(w)
	state.wave_schedule = kept_waves


static func _find_valid_spawn_tile(state: EWState, preferred: Vector2i) -> Vector2i:
	if state.in_bounds(preferred):
		var c := state.cell_at(preferred)
		if c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT and state.find_pending_spawn_at(preferred) == null:
			return preferred
	for r in range(1, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := preferred + Vector2i(dx, dy)
				if state.in_bounds(p):
					var c := state.cell_at(p)
					if c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT and state.find_pending_spawn_at(p) == null:
						return p
	return Vector2i(-1, -1)
