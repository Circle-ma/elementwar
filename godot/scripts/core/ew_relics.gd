class_name EWRelics
extends RefCounted

## ELEMENT WARS v5 - Centralized Declarative Relic Trigger & Hook Pipeline (Tier 4)
## Single source of truth for EVERY relic lifecycle hook across the simulation engine.
## Adding a new relic using existing hooks requires ZERO code changes outside EWTypes.RELICS;
## adding a new hook requires registering it in HOOK_REGISTRY and adding one focused handler here.
## repo_check.py enforces that EWState.has_relic_hook() is never scattered outside EWState/EWRelics.

const HOOK_REGISTRY: Dictionary = {
	"ABSORB_OVERLOAD_TO_FLUX": {
		"trigger": "ON_SPARK_HIT",
		"polarity": "blessing",
		"summary": "Negates spark jolt, Overload, and Channel Arc damage/control and grants +1 Flux when enemy-involved.",
	},
	"FREEZE_VACATED_WATER": {
		"trigger": "ON_VACATE_TILE",
		"polarity": "blessing",
		"summary": "Freezes liquid water into sealed ice behind the mover when stepping away.",
	},
	"COLLISION_BRITTLE": {
		"trigger": "QUERY_COLLISION_TRAITS",
		"polarity": "curse",
		"summary": "Treats bearer as BRITTLE during wall/body collision and Drop Slam checks (+2 pierce burst).",
	},
	"GALVANIC_CORROSION": {
		"trigger": "ON_BLIGHT_OR_SHOVE_METAL",
		"polarity": "blessing",
		"summary": "Injects Spark charge when blighting metallic bodies; on non-ally SHOVE strips 1 armor and injects Spark.",
	},
	"WET_SELF_CORRODE": {
		"trigger": "ON_PULSE_END",
		"polarity": "curse",
		"summary": "Deals 1 piercing self-corrosion damage during Beat 3 pulse when effectively WET.",
	},
	"FREE_FLIP_WIND": {
		"trigger": "COMMAND_FLIP_WIND",
		"polarity": "blessing",
		"summary": "Unlocks once-per-round zero-action, zero-Flux arena wind reversal.",
	},
	"HEAT_EMITS_SMOKE": {
		"trigger": "ON_HEAT_APPLIED",
		"polarity": "blessing",
		"summary": "Emits an extra adjacent volatile SMOKE cloud on the first open cardinal tile when applying HEAT.",
	},
}


static func validate_registry() -> Array[String]:
	## Verifies every hook declared in EWTypes.RELICS is registered in HOOK_REGISTRY.
	var errors: Array[String] = []
	for rid_raw in EWTypes.RELICS.keys():
		var rid := String(rid_raw)
		var rdef: Dictionary = EWTypes.RELICS[rid]
		var hooks: Array = rdef.get("hooks", [])
		for h_raw in hooks:
			var h := String(h_raw)
			if not HOOK_REGISTRY.has(h):
				errors.append("Relic '%s' references unregistered hook '%s'" % [rid, h])
	return errors


static func blocks_spark_jolt(victim: EWState.BodyEntity) -> bool:
	return EWState.has_relic_hook(victim, "ABSORB_OVERLOAD_TO_FLUX")


static func try_absorb_spark(
	ctx: EWSimCtx,
	victim: EWState.BodyEntity,
	pos: Vector2i,
	can_award_flux: bool
) -> bool:
	## Unified ON_SPARK_HIT handler shared by EWMatter.trigger_overload and EWTurn CHANNEL_ARC.
	if not EWState.has_relic_hook(victim, "ABSORB_OVERLOAD_TO_FLUX"):
		return false
	if can_award_flux:
		ctx.award_reaction_flux("OVERLOAD", pos, true)
		ctx.emit("STATUS", {
			"pos": pos, "body_id": victim.id, "element": EWEvents.ELEM_SPARK,
			"code": "RELIC_ABSORB_SPARK", "text": "避雷鎧吸收！",
		})
	else:
		ctx.emit("STATUS", {
			"pos": pos, "body_id": victim.id, "element": EWEvents.ELEM_SPARK,
			"code": "RELIC_INSULATE_SPARK", "text": "避雷鎧絕緣",
		})
	return true


static func find_heat_smoke_tile(state: EWState, caster: EWState.BodyEntity, origin: Vector2i) -> Vector2i:
	## ON_HEAT_APPLIED handler: returns first open cardinal tile for extra smoke plume, or (-1, -1).
	if caster == null or not EWState.has_relic_hook(caster, "HEAT_EMITS_SMOKE"):
		return Vector2i(-1, -1)
	for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		var np := origin + EWTypes.dir_vec(d)
		if state.in_bounds(np) and state.cell_at(np).terrain.kind != EWTypes.TerrainKind.WALL and state.cell_at(np).air == null:
			return np
	return Vector2i(-1, -1)


static func should_galvanic_on_blight(caster: EWState.BodyEntity, target_traits: Dictionary) -> bool:
	return caster != null and EWState.has_relic_hook(caster, "GALVANIC_CORROSION") and target_traits.has("METALLIC")


static func try_galvanic_shove_prep(
	ctx: EWSimCtx,
	caster: EWState.BodyEntity,
	target_body: EWState.BodyEntity,
	target_pos: Vector2i
) -> bool:
	## ON_SHOVE_HIT handler: strips 1 armor and signals caller to inject Spark on non-ally metal.
	if target_body == null or target_body.faction == EWTypes.Faction.HERO:
		return false
	if not EWState.has_relic_hook(caster, "GALVANIC_CORROSION"):
		return false
	if not EWState.get_body_traits(target_body).has("METALLIC") or EWState.is_immune_blight(target_body):
		return false
	if target_body.armor > 0:
		target_body.armor -= 1
	ctx.emit("STATUS", {
		"pos": target_pos, "body_id": target_body.id, "element": EWEvents.ELEM_BLIGHT,
		"code": "RELIC_GALVANIC_SHOVE", "text": "銹雷聖杯·推蝕剝甲充雷！",
	})
	return true


static func on_tile_vacated(ctx: EWSimCtx, mover: EWState.BodyEntity, prev_pos: Vector2i) -> bool:
	## ON_VACATE_TILE handler shared by MOVE and FLUX_SHIFT (eliminates duplicated water-freeze blocks).
	if mover == null or not EWState.has_relic_hook(mover, "FREEZE_VACATED_WATER"):
		return false
	var prev_cell := ctx.state.cell_at(prev_pos)
	if prev_cell.surface != null and prev_cell.surface.substance == EWTypes.Substance.WATER and prev_cell.surface.phase == 0:
		prev_cell.surface.phase = -1
		prev_cell.surface.ice_decay_pulses = EWState.get_effective_ice_decay(ctx.state)
		ctx.emit("PHASE_SHIFT", {
			"pos": prev_pos, "element": EWEvents.ELEM_FROST, "substance": "WATER",
			"code": "RELIC_GREAVES_FREEZE", "text": "晶靴結冰",
		})
		return true
	return false


static func should_wet_self_corrode(body: EWState.BodyEntity) -> bool:
	return EWState.has_relic_hook(body, "WET_SELF_CORRODE") and EWState.get_effective_coating(body) == EWTypes.Coating.WET


static func has_free_flip_wind(body: EWState.BodyEntity) -> bool:
	return EWState.has_relic_hook(body, "FREE_FLIP_WIND")


static func can_free_flip_wind(body: EWState.BodyEntity) -> bool:
	return body != null and has_free_flip_wind(body) and not body.free_wind_used and not body.frozen and not body.stunned


static func find_free_flip_wind_hero(state: EWState) -> EWState.BodyEntity:
	if state == null:
		return null
	for h in state.get_heroes():
		if has_free_flip_wind(h):
			return h
	return null


static func is_collision_brittle(body: EWState.BodyEntity) -> bool:
	return EWState.is_collision_brittle(body)
