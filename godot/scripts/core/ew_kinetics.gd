class_name EWKinetics
extends RefCounted

## ELEMENT WARS v5 - Unified Impulse, Elevation Collision/Drop-Slam, Sliding, Shatter & Overwatch
## Also hosts drain_queue() so all queued kinetic/matter/pit events execute in strict FIFO order.


static func drain_queue(ctx: EWSimCtx) -> void:
	while not ctx.queue.is_empty() and ctx.queue_ops_run < EWTypes.MAX_QUEUE_OPS:
		ctx.queue_ops_run += 1
		var op: Dictionary = ctx.queue.pop_front()
		var kind: String = String(op.get("op", ""))
		match kind:
			"IMPULSE":
				apply_impulse(
					ctx,
					op.get("pos", Vector2i(-1, -1)),
					int(op.get("dir", EWTypes.Dir.NONE)),
					int(op.get("force", 1)),
					int(op.get("medium", EWTypes.ImpulseMedium.STRIKE))
				)
			"PUSH_BODY":
				var bid: String = String(op.get("body_id", ""))
				if ctx.state.bodies.has(bid):
					var b: EWState.BodyEntity = ctx.state.bodies[bid]
					var pushed: Dictionary = {}
					push_body(
						ctx, b,
						int(op.get("dir", EWTypes.Dir.NONE)),
						int(op.get("force", 1)),
						int(op.get("medium", EWTypes.ImpulseMedium.STRIKE)),
						pushed
					)
			"FLASHOVER":
				EWMatter.trigger_flashover(ctx, op.get("pos", Vector2i(-1, -1)))
			"OVERLOAD":
				EWMatter.trigger_overload(ctx, op.get("pos", Vector2i(-1, -1)), bool(op.get("force_origin", true)))
			"PIT_FALL":
				var pid: String = String(op.get("body_id", ""))
				if ctx.state.bodies.has(pid):
					resolve_pit_fall(ctx, ctx.state.bodies[pid], op.get("fallback", Vector2i.ZERO))


static func apply_impulse(ctx: EWSimCtx, pos: Vector2i, dir: int, force: int, medium: int) -> void:
	if ctx.cascade_depth >= EWTypes.MAX_CASCADE_DEPTH or not ctx.state.in_bounds(pos) or dir == EWTypes.Dir.NONE:
		return
	ctx.cascade_depth += 1
	var state := ctx.state
	var cell := state.cell_at(pos)

	match medium:
		EWTypes.ImpulseMedium.GUST:
			if cell.air != null:
				var cloud := cell.air
				cell.air = null
				var cur := pos
				for _i in range(2):
					var nxt := cur + EWTypes.dir_vec(dir)
					if not state.in_bounds(nxt) or state.cell_at(nxt).terrain.kind == EWTypes.TerrainKind.WALL:
						break
					cur = nxt
				EWMatter.place_air(ctx, cur, cloud)
				ctx.emit("AIR_MOVE", {"from": pos, "to": cur, "text": "疾風吹霧"})
			if cell.surface != null and cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 1:
				var nxt := pos + EWTypes.dir_vec(dir)
				if state.in_bounds(nxt):
					var nc := state.cell_at(nxt)
					if nc.surface != null and nc.surface.substance == EWTypes.Substance.OIL and nc.surface.phase < 1:
						nc.surface.phase = 1
						nc.surface.fuel = EWState.get_effective_blaze_fuel(state)
						ctx.emit("PHASE_SHIFT", {"pos": nxt, "text": "風助火勢"})
					elif nc.terrain.material == EWTypes.TerrainMaterial.WOOD and nc.terrain.kind != EWTypes.TerrainKind.PIT:
						nc.terrain.burning_fuel = EWState.get_effective_blaze_fuel(state)
						ctx.emit("PHASE_SHIFT", {"pos": nxt, "text": "風燃木構"})
			var b := state.body_at(pos)
			if b != null:
				var is_light := EWState.get_effective_weight(b) == EWTypes.WeightClass.LIGHT
				var is_oiled := EWState.get_effective_coating(b) == EWTypes.Coating.OILED
				if is_light or is_oiled:
					var pushed: Dictionary = {}
					push_body(ctx, b, dir, force, medium, pushed)

		EWTypes.ImpulseMedium.MAGNET:
			var b := state.body_at(pos)
			if b != null and EWState.is_magnetized(b):
				var pushed: Dictionary = {}
				push_body(ctx, b, dir, force, medium, pushed)

		EWTypes.ImpulseMedium.STRIKE:
			var b := state.body_at(pos)
			if b == null and cell.surface != null and EWState.is_sealed_surface(cell.surface):
				_shatter_ice_surface(ctx, pos, dir)
			elif b == null and cell.surface != null and cell.surface.substance == EWTypes.Substance.WATER and cell.surface.phase == 0:
				# Strict Conservation: move water 1 tile & clear origin (unless spring source!)
				var nxt := pos + EWTypes.dir_vec(dir)
				if state.in_bounds(nxt):
					var nter := state.cell_at(nxt).terrain
					if nter.kind != EWTypes.TerrainKind.WALL and nter.elevation <= cell.terrain.elevation:
						var w_copy := cell.surface.clone()
						if not cell.terrain.is_water_source:
							cell.surface = null
						if nter.kind != EWTypes.TerrainKind.PIT:
							EWMatter.place_surface(ctx, nxt, w_copy, dir)
							var nb := state.body_at(nxt)
							var nsurf := state.cell_at(nxt).surface
							if nb != null and nsurf != null and nsurf.substance == EWTypes.Substance.WATER and nsurf.phase == 0:
								apply_water_contact(ctx, nb, nsurf, nxt)
						ctx.emit("SURFACE", {"from": pos, "to": nxt, "text": "水浪推移"})
			if (cell.terrain.durability > 0 or cell.terrain.temp_brittle_rounds > 0) and EWState.get_terrain_traits(cell.terrain).has("BRITTLE"):
				EWMatter.destroy_terrain(ctx, pos)
			if b != null:
				var pushed: Dictionary = {}
				push_body(ctx, b, dir, force, medium, pushed)

	ctx.cascade_depth -= 1


static func _shatter_ice_surface(ctx: EWSimCtx, pos: Vector2i, dir: int) -> void:
	var state := ctx.state
	var ice := state.cell_at(pos).surface
	if ice == null:
		return
	var sp := ice.spark
	var bl := ice.blight
	state.cell_at(pos).surface = null
	ctx.major_tags["SHATTER"] = true

	var dv := EWTypes.dir_vec(dir)
	var hit_pos := pos
	var path_tiles: Array[Vector2i] = []
	for step_i in range(1, state.config.shard_wave_range + 1):
		var np := pos + dv * step_i
		if not state.in_bounds(np) or state.cell_at(np).terrain.kind == EWTypes.TerrainKind.WALL:
			break
		path_tiles.append(np)
		hit_pos = np
		var tb := state.body_at(np)
		if tb != null:
			if state.config.shard_wave_damage > 0:
				EWMatter.apply_damage(ctx, tb, state.config.shard_wave_damage, false, "SHARD_WAVE")
			if EWState.get_body_traits(tb).has("BRITTLE") and tb.hp > 0:
				EWMatter.trigger_brittle_burst(ctx, tb)
			break

	ctx.emit("SHARD_WAVE", {"from": pos, "to": hit_pos, "tiles": path_tiles, "spark": sp, "blight": bl, "text": "冰晶飛濺！"})

	if sp == 1:
		ctx.major_tags["SHARD_UNSEAL_SPARK"] = true
		EWMatter.trigger_overload(ctx, hit_pos, true)
	if bl == 1:
		var hb := state.body_at(hit_pos)
		if hb != null and not EWState.is_immune_blight(hb) and EWState.get_body_traits(hb).has("ORGANIC"):
			hb.blight = mini(EWTypes.MAX_BLIGHT, hb.blight + 1)
		var vap := EWState.AirLayer.new()
		vap.kind = EWTypes.AirKind.VAPOR
		vap.blight = 1
		vap.lifespan = state.config.smoke_lifespan
		EWMatter.place_air(ctx, hit_pos, vap)


static func push_body(ctx: EWSimCtx, body: EWState.BodyEntity, dir: int, force: int, medium: int, pushed_set: Dictionary) -> void:
	if pushed_set.has(body.id) or force <= 0 or body.hp <= 0 or dir == EWTypes.Dir.NONE:
		return
	var state := ctx.state
	var eff_w := EWState.get_effective_weight(body)
	if eff_w == EWTypes.WeightClass.ANCHORED:
		if EWState.is_shatterable_prop(body):
			shatter_prop(ctx, body, dir)
		elif EWState.is_collision_brittle(body):
			EWMatter.trigger_brittle_burst(ctx, body)
		return

	var on_slip := EWState.get_surface_traits(state.cell_at(body.pos).surface).has("SLIPPERY")
	var oiled_slip := EWState.get_effective_coating(body) == EWTypes.Coating.OILED
	var treat_light := (medium == EWTypes.ImpulseMedium.MAGNET) or on_slip or body.frozen or oiled_slip
	var adj_force := force + EWState.extra_push_distance(body)

	if eff_w == EWTypes.WeightClass.HEAVY and not treat_light:
		if adj_force < 2:
			if EWState.is_shatterable_prop(body):
				shatter_prop(ctx, body, dir)
			else:
				ctx.emit("RESIST", {"pos": body.pos, "body_id": body.id, "text": "重型穩住"})
			return

	pushed_set[body.id] = true
	var steps_left := (adj_force - 1) if (eff_w == EWTypes.WeightClass.HEAVY and not treat_light) else adj_force
	if oiled_slip and not EWState.is_immune_slip(body):
		steps_left += 1
		ctx.major_tags["SLIDE"] = true
	var sliding := (on_slip and not EWState.is_immune_slip(body)) or body.frozen
	var origin := body.pos
	var trail: Array[Vector2i] = [origin]
	var max_iters := maxi(state.width, state.height)

	for _i in range(max_iters):
		if steps_left <= 0 and not sliding:
			break
		var cur_elev := state.cell_at(body.pos).terrain.elevation
		var next_pos := body.pos + EWTypes.dir_vec(dir)

		# 1. Out of bounds, WALL, or Higher Ledge -> Wall/Ledge Collision!
		var oob := not state.in_bounds(next_pos)
		var is_wall := not oob and state.cell_at(next_pos).terrain.kind == EWTypes.TerrainKind.WALL
		var is_ledge := not oob and not is_wall and state.cell_at(next_pos).terrain.elevation > cur_elev
		if oob or is_wall or is_ledge:
			ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": body.pos, "trail": trail})
			_resolve_wall_collision(ctx, body, next_pos, dir, is_ledge)
			return

		# 2. Blocker Body -> Body Collision + Domino!
		var blocker := state.body_at(next_pos)
		if blocker != null:
			ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": body.pos, "trail": trail})
			_resolve_body_collision(ctx, body, blocker, dir, pushed_set)
			return

		# 3. Move cleanly into next_pos
		state.move_body_coord(body, next_pos)
		trail.append(next_pos)
		if steps_left > 0:
			steps_left -= 1

		# 4. Pit Fall!
		var ncell := state.cell_at(next_pos)
		if ncell.terrain.kind == EWTypes.TerrainKind.PIT:
			ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": next_pos, "trail": trail})
			resolve_pit_fall(ctx, body, origin)
			return

		# 5. Elevation Drop Slam (falling from High Ground 2 -> Low Ground 1!)
		if ncell.terrain.elevation < cur_elev:
			_resolve_drop_slam(ctx, body, next_pos)
			if body.hp <= 0:
				ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": next_pos, "trail": trail})
				return

		# 6. Overwatch Trap Interception!
		if check_overwatch_trigger(ctx, body, next_pos):
			if body.hp <= 0 or body.frozen or body.rooted:
				ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": next_pos, "trail": trail})
				return

		# 7. Surface Contact (Sticky brake / Slippery slide / Hazards)
		apply_step_on_tile(ctx, body, next_pos)
		if body.hp <= 0:
			ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": next_pos, "trail": trail})
			return

		var s_traits := EWState.get_surface_traits(ncell.surface)
		if s_traits.has("STICKY"):
			sliding = false
			steps_left = 0
			ctx.emit("STATUS", {"pos": next_pos, "body_id": body.id, "text": "黏脂煞停"})
		elif (s_traits.has("SLIPPERY") and not EWState.is_immune_slip(body)) or body.frozen:
			sliding = true
			ctx.major_tags["SLIDE"] = true
		else:
			sliding = false

	ctx.emit("PUSH", {"body_id": body.id, "from": origin, "to": body.pos, "trail": trail})


static func _resolve_drop_slam(ctx: EWSimCtx, body: EWState.BodyEntity, pos: Vector2i) -> void:
	ctx.award_reaction_flux("DROP_SLAM", pos, body.faction == EWTypes.Faction.ENEMY)
	ctx.emit("DROP_SLAM", {"pos": pos, "body_id": body.id, "text": "高台墜撞！"})
	if ctx.state.config.drop_slam_damage > 0:
		EWMatter.apply_damage(ctx, body, ctx.state.config.drop_slam_damage, false, "DROP_SLAM", false)
	if body.hp > 0 and EWState.is_collision_brittle(body):
		EWMatter.trigger_brittle_burst(ctx, body)


static func _resolve_wall_collision(ctx: EWSimCtx, body: EWState.BodyEntity, wall_pos: Vector2i, dir: int, is_ledge: bool = false) -> void:
	ctx.emit("COLLISION", {"pos": body.pos, "hit_pos": wall_pos, "body_id": body.id, "text": "撞上高台！" if is_ledge else "撞牆！"})
	if EWState.is_shatterable_prop(body):
		shatter_prop(ctx, body, dir)
		return
	if ctx.state.config.collision_damage > 0:
		EWMatter.apply_damage(ctx, body, ctx.state.config.collision_damage, false, "COLLISION", false)
	if body.hp > 0 and EWState.is_collision_brittle(body):
		EWMatter.trigger_brittle_burst(ctx, body)
	if not is_ledge and ctx.state.in_bounds(wall_pos):
		var wt := ctx.state.cell_at(wall_pos).terrain
		if wt.durability > 0 or wt.temp_brittle_rounds > 0:
			if EWState.get_terrain_traits(wt).has("BRITTLE"):
				EWMatter.destroy_terrain(ctx, wall_pos)
			elif wt.durability > 0:
				wt.durability -= 1
				if wt.durability <= 0:
					EWMatter.destroy_terrain(ctx, wall_pos)


static func _resolve_body_collision(ctx: EWSimCtx, mover: EWState.BodyEntity, blocker: EWState.BodyEntity, dir: int, pushed_set: Dictionary) -> void:
	ctx.emit("COLLISION", {"pos": blocker.pos, "body_id": blocker.id, "mover_id": mover.id, "text": "猛烈對撞！"})
	var dual_mag := EWState.is_magnetized(mover) and EWState.is_magnetized(blocker)
	var impact_pos := blocker.pos

	if EWState.is_shatterable_prop(mover):
		shatter_prop(ctx, mover, dir, impact_pos)
	else:
		if ctx.state.config.collision_damage > 0:
			EWMatter.apply_damage(ctx, mover, ctx.state.config.collision_damage, false, "COLLISION", false)
		if mover.hp > 0 and EWState.is_collision_brittle(mover):
			EWMatter.trigger_brittle_burst(ctx, mover)

	if EWState.is_shatterable_prop(blocker):
		shatter_prop(ctx, blocker, dir, impact_pos)
	else:
		if ctx.state.config.collision_damage > 0:
			EWMatter.apply_damage(ctx, blocker, ctx.state.config.collision_damage, false, "COLLISION", false)
		if blocker.hp > 0 and EWState.is_collision_brittle(blocker):
			EWMatter.trigger_brittle_burst(ctx, blocker)

	if dual_mag:
		EWMatter.trigger_overload(ctx, impact_pos, true)

	if blocker.hp > 0 and not pushed_set.has(blocker.id):
		var b_slip := EWState.get_surface_traits(ctx.state.cell_at(blocker.pos).surface).has("SLIPPERY")
		var b_oil := EWState.get_effective_coating(blocker) == EWTypes.Coating.OILED
		if EWState.get_effective_weight(blocker) == EWTypes.WeightClass.LIGHT or b_slip or blocker.frozen or b_oil:
			push_body(ctx, blocker, dir, 1, EWTypes.ImpulseMedium.STRIKE, pushed_set)


static func shatter_prop(ctx: EWSimCtx, prop: EWState.BodyEntity, dir: int, impact_pos: Vector2i = Vector2i(-1, -1)) -> void:
	var pos := prop.pos
	var burst_pos := impact_pos if ctx.state.in_bounds(impact_pos) else pos
	var sp := prop.spark
	var bl := prop.blight
	var payload := prop.shatter_payload
	var rad := prop.shatter_radius
	ctx.state.remove_body(prop.id)
	ctx.major_tags["SHATTER"] = true
	ctx.emit("SHATTER", {"pos": burst_pos, "text": prop.display_name + "碎裂！"})

	if payload == "OIL" or payload == "WATER":
		var sub := EWTypes.Substance.OIL if payload == "OIL" else EWTypes.Substance.WATER
		var offsets: Array[Vector2i] = [Vector2i.ZERO]
		if rad >= 1:
			offsets = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for off: Vector2i in offsets:
			var np := pos + off
			if ctx.state.in_bounds(np):
				EWMatter.splash_liquid(ctx, np, sub, dir)
	elif payload == "ICE_UNSEAL":
		if sp == 1:
			ctx.major_tags["SHARD_UNSEAL_SPARK"] = true
			EWMatter.trigger_overload(ctx, burst_pos, true)
		if bl == 1:
			var vap := EWState.AirLayer.new()
			vap.kind = EWTypes.AirKind.VAPOR
			vap.blight = 1
			vap.lifespan = ctx.state.config.vapor_lifespan
			EWMatter.place_air(ctx, burst_pos, vap)


static func resolve_pit_fall(ctx: EWSimCtx, body: EWState.BodyEntity, safe_fallback: Vector2i) -> void:
	var pit_pos := body.pos
	var tr := EWState.get_body_traits(body)
	if body.faction == EWTypes.Faction.HERO or tr.has("UNSTOPPABLE"):
		var fdmg := ctx.state.config.pit_fall_damage
		ctx.emit("PIT_FALL", {"pos": pit_pos, "body_id": body.id, "text": "墜淵重創 -%d！" % fdmg})
		EWMatter.apply_damage(ctx, body, fdmg, true, "PIT_FALL", false)
		if body.hp > 0:
			var rescue := _find_nearest_safe_tile(ctx.state, pit_pos, safe_fallback)
			if rescue == Vector2i(-1, -1):
				ctx.emit("DEATH", {
					"pos": pit_pos, "body_id": body.id,
					"name": body.display_name, "source": "PIT_FALL",
					"text": body.display_name + "無處落腳墜亡！",
				})
				body.hp = 0
				ctx.state.remove_body(body.id)
			else:
				ctx.state.move_body_coord(body, rescue)
	else:
		var is_enemy := body.faction == EWTypes.Faction.ENEMY
		if is_enemy:
			ctx.award_reaction_flux("PIT_KILL", pit_pos, true)
			ctx.emit("PIT_KILL", {"pos": pit_pos, "body_id": body.id, "text": "墜入深淵！"})
		else:
			ctx.emit("DEATH", {"pos": pit_pos, "body_id": body.id, "name": body.display_name, "source": "PIT_FALL", "text": body.display_name + "墜淵！"})
		body.hp = 0
		ctx.state.remove_body(body.id)


static func _find_nearest_safe_tile(state: EWState, from: Vector2i, fallback: Vector2i) -> Vector2i:
	if state.in_bounds(fallback):
		var fc := state.cell_at(fallback)
		if fc.terrain.kind != EWTypes.TerrainKind.WALL and fc.terrain.kind != EWTypes.TerrainKind.PIT and fc.body_id == "":
			return fallback
	var max_r := maxi(state.width, state.height)
	for r in range(1, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := from + Vector2i(dx, dy)
				if state.in_bounds(p):
					var c := state.cell_at(p)
					if c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT and c.body_id == "":
						return p
	return Vector2i(-1, -1)


static func apply_water_contact(ctx: EWSimCtx, body: EWState.BodyEntity, water_surf: EWState.SurfaceLayer, pos: Vector2i) -> void:
	EWMatter.set_body_coating(body, EWTypes.Coating.WET, ctx.state.config.coating_duration)
	if body.burning_rounds > 0:
		body.burning_rounds = 0
		ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "text": "滅火"})
	if water_surf.blight == 1 and not EWState.is_immune_blight(body) and EWState.get_body_traits(body).has("ORGANIC"):
		body.blight = maxi(body.blight, 1)
	elif water_surf.blight == 0 and body.blight > 0:
		body.blight -= 1
		water_surf.blight = 1
	if water_surf.spark == 1 and not EWState.is_immune_spark(body) and EWState.get_body_traits(body).has("CONDUCTIVE"):
		if body.spark == 1:
			EWMatter.trigger_overload(ctx, pos, true)
		else:
			body.spark = 1
			EWMatter.cancel_channeling(ctx, body.id)


static func apply_step_on_tile(ctx: EWSimCtx, body: EWState.BodyEntity, pos: Vector2i) -> void:
	var cell := ctx.state.cell_at(pos)
	if cell.surface != null:
		var s := cell.surface
		if s.substance == EWTypes.Substance.WATER and s.phase == 0:
			apply_water_contact(ctx, body, s, pos)
		elif s.substance == EWTypes.Substance.OIL and s.phase == 0:
			EWMatter.set_body_coating(body, EWTypes.Coating.OILED, ctx.state.config.coating_duration)
		elif s.substance == EWTypes.Substance.OIL and s.phase == 1:
			if not EWState.has_relic_immunity(body, "BURN"):
				EWMatter.apply_damage(ctx, body, ctx.state.config.burn_pulse_damage, true, "BLAZE")
	if cell.terrain.burning_fuel > 0 and not EWState.has_relic_immunity(body, "BURN"):
		EWMatter.apply_damage(ctx, body, ctx.state.config.burn_pulse_damage, true, "BLAZE")
	if cell.air != null and cell.air.kind == EWTypes.AirKind.VAPOR and cell.air.blight == 1:
		if not EWState.is_immune_blight(body) and EWState.get_body_traits(body).has("ORGANIC"):
			body.blight = maxi(body.blight, 1)


static func check_overwatch_trigger(ctx: EWSimCtx, body: EWState.BodyEntity, pos: Vector2i) -> bool:
	if body.faction != EWTypes.Faction.ENEMY or not ctx.state.overwatch_traps.has(pos):
		return false
	var trap: Dictionary = ctx.state.overwatch_traps[pos]
	ctx.state.overwatch_traps.erase(pos)
	var verb := int(trap.get("verb", EWTypes.Verb.SPARK))
	var caster_id: String = String(trap.get("caster_id", ""))
	var caster: EWState.BodyEntity = ctx.state.bodies.get(caster_id, null)
	ctx.major_tags["OVERWATCH_HIT"] = true
	ctx.emit("OVERWATCH_TRIGGER", {
		"pos": pos, "body_id": body.id, "verb": verb,
		"text": "延時符觸發[%s]！" % EWTypes.VERB_NAMES[verb]
	})
	match verb:
		EWTypes.Verb.HEAT:
			EWMatter.apply_thermal(ctx, pos, +1)
		EWTypes.Verb.FROST:
			EWMatter.apply_thermal(ctx, pos, -1)
		EWTypes.Verb.SPARK:
			EWMatter.apply_spark(ctx, pos)
		EWTypes.Verb.BLIGHT:
			EWMatter.apply_blight(ctx, pos, caster)
	return true
