class_name EWMatter
extends RefCounted

## ELEMENT WARS v5 - Symmetric 2x3 Matter Engine, Coatings, Concussive Flashover, Capacitance & Blight
## Zero circular dependencies: emits kinetic knockbacks via ctx.enqueue().


static func set_body_coating(b: EWState.BodyEntity, new_coat: int, duration: int) -> void:
	if new_coat == EWTypes.Coating.WET and EWState.is_immune_wet(b):
		return
	if EWState.get_effective_coating(b) == EWTypes.Coating.OILED and new_coat != EWTypes.Coating.OILED:
		# CINDER_WICK keeps permanent OILED curse; otherwise water washes oil off
		for rid in b.relic_ids:
			if EWTypes.RELICS.has(rid) and int(EWTypes.RELICS[rid].get("force_coating", 0)) == EWTypes.Coating.OILED:
				return
	b.coating = new_coat
	b.coating_rounds = duration if new_coat != EWTypes.Coating.NONE else 0


static func apply_damage(
	ctx: EWSimCtx, body: EWState.BodyEntity, raw: int, pierce: bool, source: String, shatter_frozen: bool = true
) -> void:
	if body.hp <= 0:
		return
	var dmg := raw if pierce else maxi(0, raw - body.armor)
	if dmg <= 0:
		ctx.emit("BLOCKED", {"pos": body.pos, "body_id": body.id, "text": "護甲格擋"})
		return
	body.hp = maxi(0, body.hp - dmg)
	ctx.emit("DAMAGE", {
		"pos": body.pos, "body_id": body.id, "amount": dmg, "pierce": pierce, "source": source,
		"text": "-%d%s" % [dmg, "⚡" if pierce else ""]
	})
	# Living Ice Sculpture: taking actual damage shatters frozen encasement for +Brittle Burst!
	if body.hp > 0 and body.frozen and shatter_frozen and not (source in ["BRITTLE_BURST", "BLIGHT_DOT", "CHALICE_CURSE"]):
		trigger_brittle_burst(ctx, body)
	if body.hp <= 0:
		handle_death(ctx, body, source)


static func trigger_brittle_burst(ctx: EWSimCtx, target: EWState.BodyEntity) -> void:
	if target.hp <= 0:
		return
	target.brittle_rounds = 0
	target.frozen = false
	var bdmg := ctx.state.config.brittle_burst_damage
	ctx.award_reaction_flux("BRITTLE_BURST", target.pos, target.faction == EWTypes.Faction.ENEMY)
	ctx.emit("BRITTLE_BURST", {"pos": target.pos, "body_id": target.id, "text": "碎甲爆發 -%d！" % bdmg})
	if bdmg > 0:
		apply_damage(ctx, target, bdmg, true, "BRITTLE_BURST", false)


static func handle_death(ctx: EWSimCtx, body: EWState.BodyEntity, source: String) -> void:
	var pos := body.pos
	var tr := EWState.get_body_traits(body)
	var sp := body.spark
	var bl := body.blight
	var dp := body.death_payload
	var sh_payload := body.shatter_payload
	var sh_rad := body.shatter_radius
	if dp == "" and body.faction == EWTypes.Faction.ENEMY and tr.has("METALLIC"):
		dp = "METAL_HUSK"
	ctx.state.remove_body(body.id)
	ctx.emit("DEATH", {
		"pos": pos, "body_id": body.id, "name": body.display_name,
		"short_code": body.short_code, "faction": body.faction, "archetype": body.archetype,
		"is_objective": body.is_objective, "source": source,
		"text": body.display_name + "擊破！"
	})
	if not ctx.state.in_bounds(pos) or ctx.state.cell_at(pos).terrain.kind == EWTypes.TerrainKind.PIT:
		return
	var fiery_kill := source in ["HEAT", "BLAZE", "BLAZE_FLARE", "PULSE_BURN", "FLASHOVER", "OIL_FLARE"]
	if sh_payload != "":
		_release_shatter_payload(ctx, pos, pos, sp, bl, sh_payload, sh_rad, EWTypes.Dir.NONE, fiery_kill)
		return
	if dp == "METAL_HUSK":
		var husk := create_prop_from_def("METAL_HUSK", "husk_%s_%d" % [body.id, ctx.state.round], pos)
		husk.spark = sp
		ctx.state.add_body(husk)
	elif dp == "OIL":
		var oil := EWState.SurfaceLayer.new()
		oil.substance = EWTypes.Substance.OIL
		oil.phase = 1 if fiery_kill else 0
		oil.fuel = EWState.get_effective_blaze_fuel(ctx.state)
		place_surface(ctx, pos, oil, EWTypes.Dir.NONE)


static func shatter_prop(ctx: EWSimCtx, prop: EWState.BodyEntity, dir: int, impact_pos: Vector2i = Vector2i(-1, -1)) -> void:
	if not ctx.state.bodies.has(prop.id):
		return
	var pos := prop.pos
	var burst_pos := impact_pos if ctx.state.in_bounds(impact_pos) else pos
	var sp := prop.spark
	var bl := prop.blight
	var payload := prop.shatter_payload
	var rad := prop.shatter_radius
	prop.hp = 0
	ctx.state.remove_body(prop.id)
	ctx.major_tags["SHATTER"] = true
	ctx.emit("SHATTER", {
		"pos": burst_pos, "body_id": prop.id, "short_code": prop.short_code,
		"faction": prop.faction, "archetype": prop.archetype, "element": EWEvents.ELEM_FROST,
		"text": prop.display_name + "碎裂！"
	})
	_release_shatter_payload(ctx, pos, burst_pos, sp, bl, payload, rad, dir, false)


static func _release_shatter_payload(
	ctx: EWSimCtx, pos: Vector2i, burst_pos: Vector2i,
	sp: int, bl: int, payload: String, rad: int, dir: int, fiery: bool
) -> void:
	if payload == "OIL" or payload == "WATER":
		var sub := EWTypes.Substance.OIL if payload == "OIL" else EWTypes.Substance.WATER
		var offsets: Array[Vector2i] = [Vector2i.ZERO]
		if rad >= 1:
			offsets = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for off: Vector2i in offsets:
			var np := pos + off
			if ctx.state.in_bounds(np):
				splash_liquid(ctx, np, sub, dir)
		if payload == "OIL" and fiery and ctx.state.in_bounds(pos):
			var c_oil := ctx.state.cell_at(pos)
			if c_oil.terrain.kind != EWTypes.TerrainKind.WALL and c_oil.terrain.kind != EWTypes.TerrainKind.PIT:
				var blz := EWState.SurfaceLayer.new()
				blz.substance = EWTypes.Substance.OIL
				blz.phase = 1
				blz.fuel = EWState.get_effective_blaze_fuel(ctx.state)
				place_surface(ctx, pos, blz, EWTypes.Dir.NONE)
				emit_smoke(ctx, pos)
				ctx.major_tags["BLAZE_FLARE"] = true
				ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FIRE, "substance": "OIL", "text": "油桶爆燃！"})
	elif payload == "ICE_UNSEAL":
		if sp == 1:
			ctx.major_tags["SHARD_UNSEAL_SPARK"] = true
			trigger_overload(ctx, burst_pos, true)
		if bl == 1:
			var vap := EWState.AirLayer.new()
			vap.kind = EWTypes.AirKind.VAPOR
			vap.blight = 1
			vap.lifespan = ctx.state.config.vapor_lifespan
			place_air(ctx, burst_pos, vap)


static func create_hero_from_def(arch: String, pos: Vector2i, relics: Array[String] = [], spark: int = 0) -> EWState.BodyEntity:
	var hdef: Dictionary = EWTypes.HEROES[arch]
	var h := EWState.BodyEntity.new()
	h.id = String(hdef["id"])
	h.display_name = String(hdef["display_name"])
	h.short_code = String(hdef["short_code"])
	h.faction = EWTypes.Faction.HERO
	h.archetype = arch
	h.pos = pos
	h.hp = int(hdef["hp"])
	h.max_hp = int(hdef["hp"])
	h.armor = int(hdef["armor"])
	h.weight = int(hdef["weight"])
	h.move_points = int(hdef["move_points"])
	h.spark = spark
	h.base_traits = (hdef["traits"] as Dictionary).duplicate()
	for sk in hdef["skills"]:
		h.skills.append(String(sk))
	for rid in relics:
		h.relic_ids.append(rid)
		if EWTypes.RELICS.has(rid):
			h.armor = mini(EWTypes.MAX_ARMOR, h.armor + int(EWTypes.RELICS[rid].get("armor_bonus", 0)))
	return h


static func morph_prop_to_def(body: EWState.BodyEntity, prop_key: String) -> void:
	var pdef: Dictionary = EWTypes.PROPS[prop_key]
	body.archetype = prop_key
	body.display_name = String(pdef["display_name"])
	body.short_code = String(pdef["short_code"])
	body.weight = int(pdef["weight"])
	body.hp = int(pdef["hp"])
	body.max_hp = int(pdef["hp"])
	body.armor = int(pdef["armor"])
	body.base_traits = (pdef["traits"] as Dictionary).duplicate()
	body.shatter_payload = String(pdef["shatter_payload"])
	body.shatter_radius = int(pdef["shatter_radius"])
	body.solidifies_to_ice = bool(pdef["solidifies_to_ice"])
	body.melts_to_water = bool(pdef["melts_to_water"])
	body.is_objective = bool(pdef["is_objective"])


static func create_prop_from_def(prop_key: String, id: String, pos: Vector2i) -> EWState.BodyEntity:
	var p := EWState.BodyEntity.new()
	p.id = id
	p.faction = EWTypes.Faction.PROP
	p.pos = pos
	morph_prop_to_def(p, prop_key)
	return p


static func create_enemy_from_def(arch: String, id: String, pos: Vector2i, hp_override: int = -1) -> EWState.BodyEntity:
	var edef: Dictionary = EWTypes.ENEMIES[arch]
	var e := EWState.BodyEntity.new()
	e.id = id
	e.display_name = edef["display_name"]
	e.short_code = edef["short_code"]
	e.faction = EWTypes.Faction.ENEMY
	e.archetype = arch
	e.pos = pos
	e.hp = hp_override if hp_override > 0 else int(edef["hp"])
	e.max_hp = e.hp
	e.armor = int(edef["armor"])
	e.weight = int(edef["weight"])
	e.move_points = int(edef["move_points"])
	e.base_traits = (edef["traits"] as Dictionary).duplicate()
	e.death_payload = String(edef["death_payload"])
	return e


static func destroy_terrain(ctx: EWSimCtx, pos: Vector2i) -> void:
	if not ctx.state.in_bounds(pos):
		return
	var ter := ctx.state.cell_at(pos).terrain
	if ter.kind == EWTypes.TerrainKind.BRIDGE:
		ter.kind = EWTypes.TerrainKind.PIT
		ter.elevation = 0
		ter.durability = -1
		ter.burning_fuel = 0
		ctx.state.cell_at(pos).surface = null
		ctx.state.overwatch_traps.erase(pos)
		ctx.emit("TERRAIN_BREAK", {"pos": pos, "text": "橋樑坍塌為深淵！"})
		var b := ctx.state.body_at(pos)
		if b != null:
			ctx.enqueue({"op": "PIT_FALL", "body_id": b.id, "fallback": pos})
	elif ter.kind == EWTypes.TerrainKind.WALL:
		ter.kind = EWTypes.TerrainKind.FLOOR
		ter.elevation = 1
		ter.material = EWTypes.TerrainMaterial.STONE
		ter.durability = -1
		ter.burning_fuel = 0
		ter.temp_brittle_rounds = 0
		ctx.emit("TERRAIN_BREAK", {"pos": pos, "text": "牆垣崩毀！"})
	elif ter.kind == EWTypes.TerrainKind.FLOOR and ter.elevation >= 2:
		ter.elevation = 1
		ter.material = EWTypes.TerrainMaterial.STONE
		ter.durability = -1
		ter.burning_fuel = 0
		ctx.emit("TERRAIN_BREAK", {"pos": pos, "text": "木台燒毀坍落！"})
		var b := ctx.state.body_at(pos)
		if b != null:
			if ctx.state.config.drop_slam_damage > 0:
				apply_damage(ctx, b, ctx.state.config.drop_slam_damage, true, "DROP_SLAM", false)
			if b.hp > 0 and EWState.is_collision_brittle(b):
				trigger_brittle_burst(ctx, b)


static func apply_thermal(ctx: EWSimCtx, pos: Vector2i, delta: int) -> void:
	if ctx.cascade_depth >= EWTypes.MAX_CASCADE_DEPTH or not ctx.state.in_bounds(pos):
		return
	ctx.cascade_depth += 1
	var state := ctx.state
	var cell := state.cell_at(pos)

	# 1. AIR LAYER (Checked BEFORE Surface/Terrain create new Smoke!)
	if cell.air != null:
		var a := cell.air
		if delta == +1 and a.kind == EWTypes.AirKind.SMOKE:
			trigger_flashover(ctx, pos)
			ctx.cascade_depth -= 1
			return
		if delta == +1 and a.kind == EWTypes.AirKind.VAPOR:
			a.lifespan = mini(state.config.vapor_lifespan, a.lifespan + 1)
		elif delta == -1 and a.kind == EWTypes.AirKind.VAPOR:
			cell.air = null
			ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "WATER", "text": "凝結降雨"})
			var rain_blight: int = a.blight
			var b := state.body_at(pos)
			if b != null:
				set_body_coating(b, EWTypes.Coating.WET, state.config.coating_duration)
				if b.burning_rounds > 0 or b.temp == 1:
					b.burning_rounds = 0
					b.temp = 0
					b.brittle_rounds = state.config.brittle_duration
					ctx.award_reaction_flux("THERMAL_SHOCK", pos, b.faction == EWTypes.Faction.ENEMY)
					ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "element": EWEvents.ELEM_FROST, "text": "冷雨滅火·熱震易碎！"})
				if a.blight == 1 and not EWState.is_immune_blight(b) and EWState.get_body_traits(b).has("ORGANIC"):
					b.blight = mini(EWTypes.MAX_BLIGHT, b.blight + 1)
					ctx.award_reaction_flux("CONDENSE_BLIGHT", pos, b.faction == EWTypes.Faction.ENEMY)
					ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "element": EWEvents.ELEM_BLIGHT, "text": "毒雨侵蝕"})
				elif a.blight == 0 and b.blight > 0:
					b.blight -= 1
					rain_blight = 1
					ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "element": EWEvents.ELEM_WATER, "text": "淨雨沖洗蝕印"})
			if a.spark == 1:
				ctx.major_tags["CONDENSE_SPARK"] = true
				trigger_overload(ctx, pos, true)
			var rain_surf := EWState.SurfaceLayer.new()
			rain_surf.substance = EWTypes.Substance.WATER
			rain_surf.phase = 0
			rain_surf.blight = rain_blight
			rain_surf.spark = 0
			place_surface(ctx, pos, rain_surf, EWTypes.Dir.NONE)
			ctx.cascade_depth -= 1
			return
		elif delta == -1 and a.kind == EWTypes.AirKind.SMOKE:
			cell.air = null
			var wax := EWState.SurfaceLayer.new()
			wax.substance = EWTypes.Substance.OIL
			wax.phase = -1
			place_surface(ctx, pos, wax, EWTypes.Dir.NONE)
			ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "OIL", "text": "炭煙凝脂"})
			# Continue through to Body layer so smoke never shields units from Frost!

	# 2. BODY LAYER
	var body := state.body_at(pos)
	var prop_morphed := false
	if body != null:
		prop_morphed = _apply_thermal_to_body(ctx, pos, body, delta)

	# 3. SURFACE LAYER (includes Thin Frost 1-pulse ICE patch on dry non-burning ground!)
	if cell.surface != null:
		_apply_thermal_to_surface(ctx, pos, cell, delta)
	elif (
		delta == -1 and not prop_morphed and cell.terrain.burning_fuel == 0 and
		cell.terrain.kind in [EWTypes.TerrainKind.FLOOR, EWTypes.TerrainKind.BRIDGE]
	):
		var thin_ice := EWState.SurfaceLayer.new()
		thin_ice.substance = EWTypes.Substance.WATER
		thin_ice.phase = -1
		thin_ice.ice_decay_pulses = 1
		cell.surface = thin_ice
		ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "WATER", "text": "凝結薄冰"})

	# 4. TERRAIN LAYER (WOOD burning / extinguishing)
	if cell.terrain.material == EWTypes.TerrainMaterial.WOOD and cell.terrain.kind != EWTypes.TerrainKind.PIT:
		if delta == +1:
			cell.terrain.burning_fuel = EWState.get_effective_blaze_fuel(state)
			emit_smoke(ctx, pos)
			ctx.major_tags["BLAZE_FLARE"] = true
			ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FIRE, "text": "木質著火"})
		elif delta == -1 and cell.terrain.burning_fuel > 0:
			cell.terrain.burning_fuel = 0
			emit_smoke(ctx, pos)
			ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "text": "熄火生煙"})

	# Relic Hook: CINDER_WICK extra smoke plume on adjacent tile (via EWRelics pipeline)
	if delta == +1 and ctx.active_actor_id != "" and state.bodies.has(ctx.active_actor_id):
		var caster: EWState.BodyEntity = state.bodies[ctx.active_actor_id]
		var extra_smoke_pos := EWRelics.find_heat_smoke_tile(state, caster, pos)
		if extra_smoke_pos != Vector2i(-1, -1):
			emit_smoke(ctx, extra_smoke_pos)

	ctx.cascade_depth -= 1


static func _apply_coating_thermal_reaction(
	ctx: EWSimCtx, pos: Vector2i, body: EWState.BodyEntity, b_traits: Dictionary,
	eff_coat: int, delta: int, on_ice: bool, prefix: String
) -> bool:
	var state := ctx.state
	if eff_coat == EWTypes.Coating.OILED:
		if delta == +1:
			set_body_coating(body, EWTypes.Coating.NONE, 0)
			var burn_immune := EWState.has_relic_immunity(body, "BURN")
			if not burn_immune:
				body.burning_rounds = EWState.get_effective_blaze_fuel(state)
				if state.config.oil_flare_damage > 0:
					apply_damage(ctx, body, state.config.oil_flare_damage, true, "OIL_FLARE")
			emit_smoke(ctx, pos)
			var label := "油煙蒸騰(免燃)" if burn_immune else (prefix + "油爆！" if prefix != "" else "油火爆燃！")
			ctx.award_reaction_flux("OIL_FLARE", pos, body.faction == EWTypes.Faction.ENEMY and not burn_immune)
			ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "element": EWEvents.ELEM_FIRE, "text": label})
			return true
		if delta == -1:
			set_body_coating(body, EWTypes.Coating.NONE, 0)
			body.rooted = true
			var wax := EWState.SurfaceLayer.new()
			wax.substance = EWTypes.Substance.OIL
			wax.phase = -1
			place_surface(ctx, pos, wax, EWTypes.Dir.NONE)
			ctx.award_reaction_flux("WAX_ROOT", pos, body.faction == EWTypes.Faction.ENEMY)
			var wlabel := (prefix + "凝脂定身！") if prefix != "" else "凝脂纏足定身！"
			ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "element": EWEvents.ELEM_FROST, "text": wlabel})
			return true
	elif eff_coat == EWTypes.Coating.WET or (delta == -1 and on_ice):
		if delta == +1 and eff_coat == EWTypes.Coating.WET:
			set_body_coating(body, EWTypes.Coating.NONE, 0)
			emit_vapor(ctx, pos, 0, 0)
			var vlabel := (prefix + "蒸霧！") if prefix != "" else "蒸乾起霧！"
			ctx.emit("PHASE_SHIFT", {"pos": pos, "body_id": body.id, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": vlabel})
			return true
		if delta == -1:
			_apply_freeze_to_body(ctx, pos, body, b_traits)
			return true
	return false


static func _apply_thermal_to_body(ctx: EWSimCtx, pos: Vector2i, body: EWState.BodyEntity, delta: int) -> bool:
	var state := ctx.state
	var cell := state.cell_at(pos)
	var b_traits := EWState.get_body_traits(body)

	# Data-driven prop phase morphs & immediate Oil Barrel fiery detonation
	if delta == +1 and body.faction == EWTypes.Faction.PROP and body.shatter_payload == "OIL":
		apply_damage(ctx, body, body.hp, true, "HEAT", false)
		return true
	if delta == +1 and body.melts_to_water:
		var sp := body.spark
		var bl := body.blight
		body.hp = 0
		state.remove_body(body.id)
		var w := EWState.SurfaceLayer.new()
		w.substance = EWTypes.Substance.WATER
		w.phase = 0
		w.blight = bl
		place_surface(ctx, pos, w, EWTypes.Dir.NONE)
		if sp == 1:
			trigger_overload(ctx, pos, true)
		ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": "冰塊融解"})
		return true
	if delta == -1 and body.solidifies_to_ice:
		morph_prop_to_def(body, "ICE_BLOCK")
		ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "WATER", "text": "水缸凍為冰塊"})
		return true

	# Composable Thermal Shock (single shared coating reaction helper — zero branch duplication!)
	var eff_coat := EWState.get_effective_coating(body)
	var was_frozen := body.frozen
	var on_ice := EWState.is_sealed_surface(cell.surface)
	var is_cold := body.temp == -1 or body.chilled_rounds > 0 or body.frozen
	var is_hot := body.temp == 1 or body.burning_rounds > 0
	if (delta == +1 and is_cold) or (delta == -1 and is_hot):
		body.brittle_rounds = state.config.brittle_duration
		ctx.award_reaction_flux("THERMAL_SHOCK", pos, body.faction == EWTypes.Faction.ENEMY)
		ctx.emit("STATUS", {
			"pos": pos, "body_id": body.id,
			"element": EWEvents.ELEM_FROST if delta == -1 else EWEvents.ELEM_FIRE,
			"text": "熱震·易碎！",
		})
		if delta == +1 and was_frozen:
			body.frozen = false
			set_body_coating(body, EWTypes.Coating.WET, 1)
			emit_vapor(ctx, pos, 0, 0)
		elif delta == -1 and body.burning_rounds > 0:
			body.burning_rounds = 0
			emit_smoke(ctx, pos)
		body.temp = 0
		body.chilled_rounds = 0
		if delta == +1:
			body.rooted = false
		if not was_frozen and body.hp > 0:
			_apply_coating_thermal_reaction(ctx, pos, body, b_traits, eff_coat, delta, on_ice, "熱震")
		return false

	if delta == +1:
		body.temp = 1
		body.chilled_rounds = 0
		body.rooted = false
		if not _apply_coating_thermal_reaction(ctx, pos, body, b_traits, eff_coat, +1, on_ice, ""):
			if b_traits.has("ORGANIC") and state.config.heat_direct_damage > 0:
				apply_damage(ctx, body, state.config.heat_direct_damage, false, "HEAT")
			var surf_is_oil := cell.surface != null and cell.surface.substance == EWTypes.Substance.OIL
			if (b_traits.has("FLAMMABLE") or surf_is_oil) and not EWState.has_relic_immunity(body, "BURN"):
				body.burning_rounds = EWState.get_effective_blaze_fuel(state)
				ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "element": EWEvents.ELEM_FIRE, "text": "燃燒！"})
	elif delta == -1:
		body.temp = -1
		body.chilled_rounds = 1
		if not _apply_coating_thermal_reaction(ctx, pos, body, b_traits, eff_coat, -1, on_ice, ""):
			ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "element": EWEvents.ELEM_FROST, "text": "霜寒(-2移)"})
	return false


static func _apply_freeze_to_body(ctx: EWSimCtx, pos: Vector2i, body: EWState.BodyEntity, b_traits: Dictionary) -> void:
	if b_traits.has("UNSTOPPABLE"):
		body.brittle_rounds = ctx.state.config.brittle_duration
		if body.stagger_immune_rounds <= 0:
			body.staggered = true
			ctx.award_reaction_flux("FREEZE", pos, body.faction == EWTypes.Faction.ENEMY)
			ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "text": "首領踉蹌·易碎！"})
		else:
			ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "text": "霸體抗踉蹌·易碎"})
	else:
		body.frozen = true
		ctx.award_reaction_flux("FREEZE", pos, body.faction == EWTypes.Faction.ENEMY)
		ctx.emit("STATUS", {"pos": pos, "body_id": body.id, "text": "活體冰雕凍結！"})


static func _apply_thermal_to_surface(ctx: EWSimCtx, pos: Vector2i, cell: EWState.Cell, delta: int) -> void:
	var state := ctx.state
	var s := cell.surface
	if delta == +1:
		if s.substance == EWTypes.Substance.WATER:
			if s.phase == -1:
				var sealed_spark := s.spark
				s.phase = 0
				s.spark = 0
				ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": "融冰"})
				if sealed_spark == 1:
					trigger_overload(ctx, pos, true)
			elif s.phase == 0:
				var sp := s.spark
				var bl := s.blight
				cell.surface = null
				emit_vapor(ctx, pos, sp, bl)
				ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": "沸騰成霧"})
		elif s.substance == EWTypes.Substance.OIL:
			if s.phase < 1:
				s.phase = 1
				s.fuel = EWState.get_effective_blaze_fuel(state)
				emit_smoke(ctx, pos)
				ctx.major_tags["BLAZE_FLARE"] = true
				ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FIRE, "substance": "OIL", "text": "烈焰點燃！"})
			else:
				s.fuel = EWState.get_effective_blaze_fuel(state)
	elif delta == -1:
		if s.substance == EWTypes.Substance.WATER and s.phase == 0:
			s.phase = -1
			s.ice_decay_pulses = EWState.get_effective_ice_decay(state)
			var seal_txt := "封雷結冰！" if s.spark == 1 else ("封毒結冰" if s.blight == 1 else "結冰")
			ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "WATER", "text": seal_txt})
		elif s.substance == EWTypes.Substance.OIL:
			if s.phase == 0:
				s.phase = -1
				ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "OIL", "text": "凝結黏脂"})
			elif s.phase == 1:
				cell.surface = null
				emit_smoke(ctx, pos)
				ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FROST, "substance": "OIL", "text": "霜熄生煙"})


static func trigger_flashover(ctx: EWSimCtx, origin: Vector2i) -> void:
	if ctx.cascade_depth >= EWTypes.MAX_CASCADE_DEPTH or not ctx.state.in_bounds(origin):
		return
	var okey := "%d,%d" % [origin.x, origin.y]
	if ctx.flashover_tiles.has(okey):
		return
	var state := ctx.state
	var smoke_net := EWQueries.collect_smoke_network(state, origin, state.config.flashover_range)
	if smoke_net.is_empty():
		return
	ctx.cascade_depth += 1

	var has_enemy := false
	for p in smoke_net:
		ctx.flashover_tiles["%d,%d" % [p.x, p.y]] = true
		state.cell_at(p).air = null
		var chk_b := state.body_at(p)
		if chk_b != null and chk_b.faction == EWTypes.Faction.ENEMY and not EWState.has_relic_immunity(chk_b, "FLASHOVER"):
			has_enemy = true

	ctx.award_reaction_flux("FLASHOVER", origin, has_enemy)
	ctx.emit("FLASHOVER", {"pos": origin, "tiles": smoke_net, "text": "炭煙閃爆！"})

	for p in smoke_net:
		var c := state.cell_at(p)
		if c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase < 1:
			c.surface.phase = 1
			c.surface.fuel = EWState.get_effective_blaze_fuel(state)
		if c.terrain.material == EWTypes.TerrainMaterial.WOOD and c.terrain.kind != EWTypes.TerrainKind.PIT:
			c.terrain.burning_fuel = EWState.get_effective_blaze_fuel(state)
		var tb := state.body_at(p)
		if tb != null and not EWState.has_relic_immunity(tb, "FLASHOVER"):
			if state.config.flashover_damage > 0:
				apply_damage(ctx, tb, state.config.flashover_damage, true, "FLASHOVER")
			if tb.hp > 0 and not EWState.has_relic_immunity(tb, "BURN"):
				tb.burning_rounds = maxi(tb.burning_rounds, 1)
			if tb.hp > 0:
				if p == origin:
					tb.brittle_rounds = maxi(tb.brittle_rounds, state.config.brittle_duration)
					ctx.emit("STATUS", {"pos": p, "body_id": tb.id, "text": "閃爆震脆！"})
				else:
					var blast_dir := EWTypes.vec_to_dir(p - origin)
					if blast_dir != EWTypes.Dir.NONE:
						ctx.enqueue({
							"op": "PUSH_BODY", "body_id": tb.id, "dir": blast_dir,
							"force": state.config.flashover_force, "medium": EWTypes.ImpulseMedium.STRIKE
						})

	ctx.cascade_depth -= 1


static func splash_liquid(ctx: EWSimCtx, pos: Vector2i, substance: int, push_dir: int) -> void:
	var state := ctx.state
	if not state.in_bounds(pos) or state.cell_at(pos).terrain.kind == EWTypes.TerrainKind.WALL:
		return
	var surf := EWState.SurfaceLayer.new()
	surf.substance = substance
	surf.phase = 0
	var b := state.body_at(pos)
	if b != null:
		if substance == EWTypes.Substance.WATER:
			set_body_coating(b, EWTypes.Coating.WET, state.config.coating_duration)
			if b.burning_rounds > 0:
				b.burning_rounds = 0
				ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "text": "滅火"})
			if b.blight > 0:
				b.blight -= 1
				surf.blight = 1
				ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "text": "清水沖洗蝕印"})
		elif substance == EWTypes.Substance.OIL:
			set_body_coating(b, EWTypes.Coating.OILED, state.config.coating_duration)
	if state.cell_at(pos).terrain.kind != EWTypes.TerrainKind.PIT:
		place_surface(ctx, pos, surf, push_dir)


static func place_surface(ctx: EWSimCtx, pos: Vector2i, incoming: EWState.SurfaceLayer, push_dir: int) -> void:
	var state := ctx.state
	if not state.in_bounds(pos):
		return
	var cell := state.cell_at(pos)
	if cell.terrain.kind == EWTypes.TerrainKind.WALL or cell.terrain.kind == EWTypes.TerrainKind.PIT:
		return

	if incoming.substance == EWTypes.Substance.WATER and incoming.phase == 0 and cell.terrain.burning_fuel > 0:
		cell.terrain.burning_fuel = 0
		emit_vapor(ctx, pos, incoming.spark, incoming.blight)
		ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": "水滅木火成霧"})
		return

	var existing := cell.surface
	if existing == null:
		cell.surface = incoming
		return

	var is_water_blaze := (
		(existing.substance == EWTypes.Substance.WATER and existing.phase == 0 and incoming.substance == EWTypes.Substance.OIL and incoming.phase == 1) or
		(incoming.substance == EWTypes.Substance.WATER and incoming.phase == 0 and existing.substance == EWTypes.Substance.OIL and existing.phase == 1)
	)
	if is_water_blaze:
		var sp := existing.spark | incoming.spark
		var bl := existing.blight | incoming.blight
		cell.surface = null
		emit_vapor(ctx, pos, sp, bl)
		ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": "水火瞬沸成霧"})
		return

	if existing.substance == EWTypes.Substance.OIL and incoming.substance == EWTypes.Substance.OIL and (existing.phase == 1 or incoming.phase == 1):
		existing.phase = 1
		existing.fuel = EWState.get_effective_blaze_fuel(state)
		var b := state.body_at(pos)
		if b != null and state.config.blaze_flare_damage > 0 and not EWState.has_relic_immunity(b, "BURN"):
			apply_damage(ctx, b, state.config.blaze_flare_damage, true, "BLAZE_FLARE")
		ctx.award_reaction_flux("OIL_FLARE", pos, b != null and b.faction == EWTypes.Faction.ENEMY)
		ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_FIRE, "substance": "OIL", "text": "油火爆燃！"})
		return

	if existing.substance == incoming.substance and existing.phase == incoming.phase:
		if existing.spark == 1 and incoming.spark == 1 and not EWState.is_sealed_surface(existing):
			trigger_overload(ctx, pos, false)
		else:
			existing.spark = existing.spark | incoming.spark
		existing.blight = existing.blight | incoming.blight
		return

	if EWState.is_sealed_surface(existing):
		if incoming.substance == EWTypes.Substance.OIL and incoming.phase == 1:
			var sp_ice := existing.spark
			var bl_ice := existing.blight
			cell.surface = null
			emit_vapor(ctx, pos, sp_ice, bl_ice)
			ctx.emit("PHASE_SHIFT", {"pos": pos, "element": EWEvents.ELEM_WATER, "substance": "WATER", "text": "烈焰融冰成霧"})
			if sp_ice == 1:
				trigger_overload(ctx, pos, true)
			return
		# Solid Ice resists being overwritten or slid sideways by liquid puddles
		existing.blight = existing.blight | incoming.blight
		return

	if existing.phase == 0 and push_dir != EWTypes.Dir.NONE:
		var nxt := pos + EWTypes.dir_vec(push_dir)
		if state.in_bounds(nxt) and state.cell_at(nxt).terrain.kind != EWTypes.TerrainKind.WALL and state.cell_at(nxt).terrain.kind != EWTypes.TerrainKind.PIT:
			var displaced := existing
			cell.surface = incoming
			place_surface(ctx, nxt, displaced, EWTypes.Dir.NONE)
			var d_sub := "OIL" if displaced.substance == EWTypes.Substance.OIL else "WATER"
			ctx.emit("SURFACE", {"pos": nxt, "substance": d_sub, "element": EWEvents.ELEM_WATER, "text": "液體推擠"})
			return

	cell.surface = incoming


static func place_air(ctx: EWSimCtx, pos: Vector2i, incoming: EWState.AirLayer) -> void:
	var state := ctx.state
	if not state.in_bounds(pos) or state.cell_at(pos).terrain.kind == EWTypes.TerrainKind.WALL:
		return
	var cell := state.cell_at(pos)
	var existing := cell.air
	if existing == null:
		cell.air = incoming
		return

	if existing.kind == EWTypes.AirKind.VAPOR and incoming.kind == EWTypes.AirKind.VAPOR:
		existing.blight = existing.blight | incoming.blight
		existing.lifespan = state.config.vapor_lifespan
		if existing.spark == 1 and incoming.spark == 1:
			existing.spark = 0
			trigger_overload(ctx, pos, true)
		else:
			existing.spark = existing.spark | incoming.spark
	elif existing.kind == EWTypes.AirKind.VAPOR or incoming.kind == EWTypes.AirKind.VAPOR:
		var merged := existing if existing.kind == EWTypes.AirKind.VAPOR else incoming
		merged.lifespan = state.config.vapor_lifespan
		cell.air = merged
		ctx.emit("PHASE_SHIFT", {"pos": pos, "text": "水霧潤煙"})
	else:
		existing.lifespan = state.config.smoke_lifespan


static func apply_spark(ctx: EWSimCtx, origin: Vector2i) -> void:
	if ctx.cascade_depth >= EWTypes.MAX_CASCADE_DEPTH or not ctx.state.in_bounds(origin):
		return
	ctx.cascade_depth += 1
	var state := ctx.state
	var body := state.body_at(origin)

	# 1. MAGNETIC SNAP CHECK (requires non-immune target & at least one non-ANCHORED mover!)
	if body != null and EWState.get_body_traits(body).has("METALLIC") and not EWState.is_immune_spark(body):
		var partner := EWQueries.find_magnetized_partner_on_axis(state, origin, body.id)
		if partner != null:
			var score_body := _snap_anchor_score(body)
			var score_partner := _snap_anchor_score(partner)
			var mover: EWState.BodyEntity = body if score_body <= score_partner else partner
			var anchor: EWState.BodyEntity = partner if mover.id == body.id else body
			if EWState.get_effective_weight(mover) != EWTypes.WeightClass.ANCHORED:
				body.spark = 1
				var snap_dir := EWTypes.vec_to_dir(anchor.pos - mover.pos)
				var involves_enemy := (body.faction == EWTypes.Faction.ENEMY or partner.faction == EWTypes.Faction.ENEMY)
				ctx.award_reaction_flux("MAGNET_SNAP", anchor.pos, involves_enemy)
				ctx.emit("MAGNET_SNAP", {"from": mover.pos, "to": anchor.pos, "body_id": mover.id, "text": "磁極相吸！"})
				ctx.enqueue({
					"op": "IMPULSE", "pos": mover.pos, "dir": snap_dir,
					"force": state.config.magnet_snap_range, "medium": EWTypes.ImpulseMedium.MAGNET
				})
				ctx.cascade_depth -= 1
				return

	# 2. VOLATILE SMOKE IGNITION
	var cell := state.cell_at(origin)
	if cell.air != null and cell.air.kind == EWTypes.AirKind.SMOKE:
		trigger_flashover(ctx, origin)
		ctx.cascade_depth -= 1
		return

	# 3. CONDUCTIVE NETWORK CHECK (v5: No-Self-Overload on tiles freshly primed in THIS cast!)
	var eff_cond_range := state.config.conductive_range + ctx.conductive_range_bonus
	var network := EWQueries.collect_conductive_network(state, origin, eff_cond_range)
	if network.is_empty():
		ctx.emit("SPARK_FIZZLE", {"pos": origin, "text": "不導電"})
		ctx.cascade_depth -= 1
		return

	var already_charged := false
	for p in network:
		var pkey := "%d,%d" % [p.x, p.y]
		if state.tile_has_active_spark(p) and not ctx.primed_spark_tiles.has(pkey):
			already_charged = true
			break

	if already_charged:
		trigger_overload(ctx, origin, false)
	else:
		var edges := EWQueries.collect_conductive_edges(state, origin, eff_cond_range)
		ctx.emit("SPARK_CHARGE", {"pos": origin, "tiles": network, "edges": edges, "element": EWEvents.ELEM_SPARK, "text": "導電蓄能"})
		for p in network:
			ctx.primed_spark_tiles["%d,%d" % [p.x, p.y]] = true
			var c := state.cell_at(p)
			if c.surface != null and EWState.get_surface_traits(c.surface).has("CONDUCTIVE"):
				c.surface.spark = 1
			if c.air != null and c.air.kind == EWTypes.AirKind.VAPOR:
				c.air.spark = 1
			var tb := state.body_at(p)
			if tb != null and EWState.get_body_traits(tb).has("CONDUCTIVE") and not EWState.is_immune_spark(tb):
				tb.spark = 1
				cancel_channeling(ctx, tb.id)
				if EWState.get_body_traits(tb).has("METALLIC"):
					ctx.emit("STATUS", {"pos": p, "body_id": tb.id, "text": "磁化！"})
				if tb.id != ctx.active_actor_id and tb.faction != EWTypes.Faction.PROP:
					if not EWRelics.blocks_spark_jolt(tb) and state.config.jolt_damage > 0:
						apply_damage(ctx, tb, state.config.jolt_damage, true, "SPARK_JOLT")

	ctx.cascade_depth -= 1


static func trigger_overload(ctx: EWSimCtx, origin: Vector2i, force_origin: bool) -> void:
	if ctx.cascade_depth >= EWTypes.MAX_CASCADE_DEPTH:
		return
	var okey := "%d,%d" % [origin.x, origin.y]
	if ctx.overloaded_tiles.has(okey):
		return
	ctx.overloaded_tiles[okey] = true
	ctx.cascade_depth += 1

	var state := ctx.state
	var network := EWQueries.collect_conductive_network(state, origin, state.config.conductive_range + ctx.conductive_range_bonus)
	if force_origin and not network.has(origin):
		network.push_front(origin)

	var has_enemy := false
	for p in network:
		var chk_b := state.body_at(p)
		if chk_b != null and chk_b.faction == EWTypes.Faction.ENEMY and not EWState.is_immune_spark(chk_b):
			has_enemy = true
			break

	var ov_edges := EWQueries.collect_conductive_edges(state, origin, state.config.conductive_range + ctx.conductive_range_bonus)
	ctx.award_reaction_flux("OVERLOAD", origin, has_enemy)
	ctx.emit("OVERLOAD", {"pos": origin, "tiles": network, "edges": ov_edges, "element": EWEvents.ELEM_SPARK, "text": "雷網過載！"})

	for p in network:
		ctx.overloaded_tiles["%d,%d" % [p.x, p.y]] = true
		var c := state.cell_at(p)
		if c.surface != null and not EWState.is_sealed_surface(c.surface):
			c.surface.spark = 0
		if c.air != null and c.air.kind == EWTypes.AirKind.VAPOR:
			c.air.spark = 0
		var tb := state.body_at(p)
		if tb != null:
			tb.spark = 0

	# Sort closest-to-origin first for predictable outward blasts
	network.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return EWTypes.manhattan(origin, a) < EWTypes.manhattan(origin, b)
	)

	for p in network:
		var tb := state.body_at(p)
		if tb == null or EWState.is_immune_spark(tb):
			continue
		if EWRelics.try_absorb_spark(ctx, tb, p, has_enemy or state.beat == EWTypes.Beat.ENEMY_EXEC):
			continue
		cancel_channeling(ctx, tb.id)
		if state.config.overload_damage > 0:
			apply_damage(ctx, tb, state.config.overload_damage, true, "OVERLOAD")
		if tb.hp > 0:
			if p == origin:
				if EWState.get_body_traits(tb).has("UNSTOPPABLE"):
					if tb.stagger_immune_rounds <= 0:
						tb.staggered = true
						ctx.emit("STATUS", {"pos": p, "body_id": tb.id, "text": "首領踉蹌！"})
					else:
						ctx.emit("STATUS", {"pos": p, "body_id": tb.id, "text": "霸體抗踉蹌"})
				elif tb.faction != EWTypes.Faction.PROP:
					tb.stunned = true
					ctx.emit("STATUS", {"pos": p, "body_id": tb.id, "text": "麻痺！"})
			else:
				var out_dir := EWTypes.vec_to_dir(p - origin)
				if out_dir != EWTypes.Dir.NONE:
					var med := EWTypes.ImpulseMedium.MAGNET if EWState.get_body_traits(tb).has("METALLIC") else EWTypes.ImpulseMedium.STRIKE
					ctx.enqueue({
						"op": "PUSH_BODY", "body_id": tb.id, "dir": out_dir,
						"force": 1, "medium": med
					})

	ctx.cascade_depth -= 1


static func apply_blight(ctx: EWSimCtx, pos: Vector2i, caster: EWState.BodyEntity) -> void:
	if ctx.cascade_depth >= EWTypes.MAX_CASCADE_DEPTH or not ctx.state.in_bounds(pos):
		return
	ctx.cascade_depth += 1
	var state := ctx.state
	var cell := state.cell_at(pos)

	if cell.surface != null and cell.surface.substance == EWTypes.Substance.WATER:
		cell.surface.blight = 1
		ctx.emit("SURFACE", {"pos": pos, "substance": "WATER", "element": EWEvents.ELEM_BLIGHT, "text": "水體染蝕"})
	if cell.air != null and cell.air.kind == EWTypes.AirKind.VAPOR:
		cell.air.blight = 1
		ctx.emit("SURFACE", {"pos": pos, "substance": "WATER", "element": EWEvents.ELEM_BLIGHT, "text": "水霧染蝕"})

	if cell.terrain.durability > 0:
		cell.terrain.durability -= 1
		cell.terrain.temp_brittle_rounds = state.config.brittle_duration
		ctx.emit("TERRAIN_DMG", {"pos": pos, "text": "結構腐蝕"})
		if cell.terrain.durability <= 0:
			destroy_terrain(ctx, pos)

	var b := state.body_at(pos)
	if b != null and not EWState.is_immune_blight(b):
		var tr := EWState.get_body_traits(b)
		if b.armor > 0:
			b.armor -= 1
			ctx.major_tags["CORRODE_BREAK"] = true
			b.brittle_rounds = state.config.brittle_duration
			ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "text": "剝甲-1·易碎！"})
		else:
			b.brittle_rounds = state.config.brittle_duration
			ctx.major_tags["CORRODE_BREAK"] = true
			ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "text": "腐蝕易碎！"})
		if tr.has("ORGANIC"):
			var prev_bl := b.blight
			b.blight = mini(EWTypes.MAX_BLIGHT, b.blight + 1)
			if b.blight >= EWTypes.MAX_BLIGHT and prev_bl < EWTypes.MAX_BLIGHT:
				ctx.award_reaction_flux("BLIGHT_OVERDOSE", pos, b.faction == EWTypes.Faction.ENEMY)
				ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "text": "劇毒蝕衰(層2)！"})
			else:
				ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "text": "蝕毒虛弱(層%d)" % b.blight})
		if EWRelics.should_galvanic_on_blight(caster, tr):
			ctx.emit("STATUS", {"pos": pos, "body_id": b.id, "element": EWEvents.ELEM_SPARK, "text": "銹雷聖杯·原電池充雷！"})
			apply_spark(ctx, pos)

	ctx.cascade_depth -= 1


static func cancel_channeling(ctx: EWSimCtx, enemy_id: String) -> void:
	for it in ctx.state.intents:
		var is_chan := it.kind == EWTypes.IntentKind.CHANNEL_ARC or it.kind == EWTypes.IntentKind.WIND_SHIFT
		if it.enemy_id == enemy_id and is_chan and not it.cancelled:
			it.cancelled = true
			it.cancel_reason = "電震打斷蓄力"
			ctx.major_tags["CHANNEL_BREAK"] = true
			ctx.emit("INTENT_CANCEL", {"body_id": enemy_id, "text": "打斷蓄力！"})


static func _snap_anchor_score(b: EWState.BodyEntity) -> int:
	var w := EWState.get_effective_weight(b)
	var tr := EWState.get_body_traits(b)
	if w == EWTypes.WeightClass.ANCHORED or tr.has("UNSTOPPABLE"):
		return 3
	if w == EWTypes.WeightClass.HEAVY:
		return 2
	return 1


static func emit_vapor(ctx: EWSimCtx, pos: Vector2i, spark: int, blight: int) -> void:
	var vap := EWState.AirLayer.new()
	vap.kind = EWTypes.AirKind.VAPOR
	vap.spark = spark
	vap.blight = blight
	vap.lifespan = ctx.state.config.vapor_lifespan
	place_air(ctx, pos, vap)


static func emit_smoke(ctx: EWSimCtx, pos: Vector2i) -> void:
	var smk := EWState.AirLayer.new()
	smk.kind = EWTypes.AirKind.SMOKE
	smk.lifespan = ctx.state.config.smoke_lifespan
	place_air(ctx, pos, smk)
