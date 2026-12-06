class_name EWSim
extends RefCounted

## ELEMENT WARS v5 - Pure Deterministic Simulation Facade
## Single entry point: simulate(state, cmd) -> Dictionary { state, events, flux_earned, chain_name, major_tags, valid, error, error_code }
## Zero UI dependencies, zero RNG, strictly acyclic delegation to EWQueries/EWMatter/EWKinetics/EWTurn/EWAI.

const ERROR_CODES: Array[String] = [
	"GAME_OVER",
	"INVALID_BEAT",
	"UNKNOWN_COMMAND",
	"BODY_NOT_FOUND",
	"NOT_HERO",
	"ALREADY_MOVED",
	"UNREACHABLE_TILE",
	"INSUFFICIENT_FLUX",
	"BODY_INCAPACITATED",
	"OUT_OF_RANGE",
	"TILE_BLOCKED",
	"MISSING_RELIC",
	"ALREADY_USED",
	"SEQUENCE_LOCKED",
	"INVALID_TARGET",
	"INVALID_CASTER",
	"UNKNOWN_SKILL",
	"SKILL_NOT_OWNED",
	"CATALYST_EXHAUSTED",
	"ALREADY_ACTED",
]


static func simulate(orig_state: EWState, cmd: Dictionary) -> Dictionary:
	var ctx := EWSimCtx.new()
	ctx.state = orig_state.clone()
	var cmd_type: String = String(cmd.get("type", ""))

	if ctx.state.game_status != "PLAYING":
		return _make_result(ctx, false, "戰鬥已結束", "GAME_OVER")

	var ok := true
	var err := ""
	var err_code := ""

	match cmd_type:
		"MOVE", "FLUX_SHIFT", "FLIP_WIND", "SKILL", "OVERWATCH", "REWRITE_LAW", "WORLD_PULSE", "END_TURN":
			if ctx.state.beat != EWTypes.Beat.PLAYER:
				return _make_result(ctx, false, "非法狀態機轉換：僅可在 Beat 2 (PLAYER) 執行 " + cmd_type, "INVALID_BEAT")
		"ENEMY_EXEC":
			if ctx.state.beat != EWTypes.Beat.PULSE:
				return _make_result(ctx, false, "非法狀態機轉換：僅可在 Beat 3 (PULSE) 之後執行 ENEMY_EXEC", "INVALID_BEAT")
		"ADVANCE_ROUND":
			if ctx.state.beat != EWTypes.Beat.ENEMY_EXEC:
				return _make_result(ctx, false, "非法狀態機轉換：僅可在 Beat 4 (ENEMY_EXEC) 之後執行 ADVANCE_ROUND", "INVALID_BEAT")
		_:
			return _make_result(ctx, false, "未知指令: " + cmd_type, "UNKNOWN_COMMAND")

	match cmd_type:
		"MOVE":
			var res := _exec_move(ctx, String(cmd.get("body_id", "")), cmd.get("target", Vector2i(-1, -1)))
			ok = res[0]; err = res[1]; err_code = res[2]
		"FLUX_SHIFT":
			var res := _exec_flux_shift(ctx, String(cmd.get("body_id", "")), cmd.get("target", Vector2i(-1, -1)))
			ok = res[0]; err = res[1]; err_code = res[2]
		"FLIP_WIND":
			var res := _exec_flip_wind(ctx, String(cmd.get("body_id", "")))
			ok = res[0]; err = res[1]; err_code = res[2]
		"SKILL":
			var res := _exec_skill(
				ctx,
				String(cmd.get("body_id", "")),
				String(cmd.get("skill_id", "")),
				cmd.get("target", Vector2i(-1, -1)),
				int(cmd.get("dir", EWTypes.Dir.NONE)),
				bool(cmd.get("empowered", false))
			)
			ok = res[0]; err = res[1]; err_code = res[2]
		"OVERWATCH":
			var res := _exec_overwatch(ctx, String(cmd.get("body_id", "")), cmd.get("target", Vector2i(-1, -1)))
			ok = res[0]; err = res[1]; err_code = res[2]
		"REWRITE_LAW":
			var res := _exec_rewrite_law(
				ctx, int(cmd.get("law_kind", EWTypes.LawKind.CONDUCTIVE)),
				cmd.get("target", Vector2i(-1, -1)), String(cmd.get("body_id", ""))
			)
			ok = res[0]; err = res[1]; err_code = res[2]
		"WORLD_PULSE":
			EWTurn.exec_world_pulse(ctx)
		"ENEMY_EXEC":
			EWTurn.exec_enemy_intents(ctx)
		"ADVANCE_ROUND":
			_advance_to_next_round(ctx)
		"END_TURN":
			EWTurn.exec_world_pulse(ctx)
			_refresh_intent_cancellations(ctx.state)
			_check_victory_defeat(ctx)
			if ctx.state.game_status == "PLAYING":
				ctx.reset_beat_throttle()
				EWTurn.exec_enemy_intents(ctx)
				_refresh_intent_cancellations(ctx.state)
				_check_victory_defeat(ctx)
			if ctx.state.game_status == "PLAYING":
				ctx.reset_beat_throttle()
				_advance_to_next_round(ctx)

	if ok:
		EWKinetics.drain_queue(ctx)
		_refresh_intent_cancellations(ctx.state)
		_check_victory_defeat(ctx)

	return _make_result(ctx, ok, err, err_code)


static func _make_result(ctx: EWSimCtx, valid: bool, error: String, error_code: String = "") -> Dictionary:
	var primary_chain := _detect_chain_name(ctx.major_tags)
	var parts := _collect_chain_parts(ctx.major_tags)
	var axes: Array[String] = []
	for fk in ctx.resonance_axes.keys():
		axes.append(String(fk))
	axes.sort()
	var summary := primary_chain
	if axes.size() >= 2 and primary_chain != "":
		summary = "%s · %dx 共鳴" % [primary_chain.trim_suffix("！"), axes.size()]
	elif parts.size() >= 3 and primary_chain != "":
		summary = "%s × %s" % [primary_chain.trim_suffix("！"), parts[parts.size() - 1]]
	return {
		"state": ctx.state,
		"events": ctx.events,
		"flux_earned": ctx.flux_earned,
		"chain_name": primary_chain,
		"chain_parts": parts,
		"chain_summary": summary,
		"resonance_axes": axes,
		"flux_overcharged": ctx.flux_overcharged,
		"major_tags": ctx.major_tags.duplicate(),
		"valid": valid,
		"error": error,
		"error_code": "" if valid else error_code,
	}


static func _collect_chain_parts(tags: Dictionary) -> Array[String]:
	const TAG_LABELS: Array = [
		["SHARD_UNSEAL_SPARK", "封雷碎晶"],
		["MAGNET_SNAP", "磁極相吸"],
		["FLASHOVER", "炭煙閃爆"],
		["OVERLOAD", "雷網過載"],
		["DROP_SLAM", "高台墜撞"],
		["BRITTLE_BURST", "碎甲爆發"],
		["PIT_KILL", "墜淵秒殺"],
		["FRIENDLY_FIRE", "借刀殺人"],
		["CHANNEL_BREAK", "逆電斷招"],
		["OVERWATCH_HIT", "延時斷陣"],
		["SPAWN_BLOCK", "堵門鎮壓"],
		["CONDENSE_SPARK", "落雷驟雨"],
		["CONDENSE_BLIGHT", "天降瘴雨"],
		["WAX_ROOT", "凝脂鎖敵"],
		["OIL_FLARE", "油火爆燃"],
		["THERMAL_SHOCK", "急冷熱震"],
		["BLIGHT_OVERDOSE", "劇毒蝕衰"],
		["FREEZE", "活體冰雕"],
	]
	var out: Array[String] = []
	for pair: Array in TAG_LABELS:
		if tags.has(pair[0]):
			out.append(String(pair[1]))
	return out


static func simulate_stepped_enemy_exec(orig_state: EWState) -> Dictionary:
	## Pure deterministic Beat 4 resolution returning bit-exact final state + per-enemy
	## intermediate state/event snapshots (steps: Array[Dictionary]) for true #1 -> #N playback.
	var ctx := EWSimCtx.new()
	ctx.state = orig_state.clone()
	if ctx.state.game_status != "PLAYING":
		return _make_result(ctx, false, "戰鬥已結束", "GAME_OVER")
	if ctx.state.beat != EWTypes.Beat.PULSE:
		return _make_result(ctx, false, "非法狀態機轉換：僅可在 Beat 3 (PULSE) 之後執行 ENEMY_EXEC", "INVALID_BEAT")
	var steps: Array = []
	EWTurn.exec_enemy_intents(ctx, steps, true)
	EWKinetics.drain_queue(ctx)
	_refresh_intent_cancellations(ctx.state)
	_check_victory_defeat(ctx)
	var out := _make_result(ctx, true, "")
	out["steps"] = steps
	return out


static func preview_end_turn(orig_state: EWState) -> Dictionary:
	## Pure deterministic preview of Beat 3 World Pulse + Beat 4 Enemy Exec + Spawn Portal Resolution
	## (without advancing into next round's Beat 1 AI movement so board positions stay readable).
	var ctx := EWSimCtx.new()
	ctx.state = orig_state.clone()
	if ctx.state.game_status != "PLAYING":
		return _make_result(ctx, false, "戰鬥已結束", "GAME_OVER")
	if ctx.state.beat != EWTypes.Beat.PLAYER:
		return _make_result(ctx, false, "非 Beat 2 狀態", "INVALID_BEAT")
	EWTurn.exec_world_pulse(ctx)
	_refresh_intent_cancellations(ctx.state)
	_check_victory_defeat(ctx)
	if ctx.state.game_status == "PLAYING":
		ctx.reset_beat_throttle()
		EWTurn.exec_enemy_intents(ctx)
		_refresh_intent_cancellations(ctx.state)
		_check_victory_defeat(ctx)
	if ctx.state.game_status == "PLAYING":
		ctx.reset_beat_throttle()
		ctx.state.round += 1
		if ctx.state.max_rounds > 0 and ctx.state.round > ctx.state.max_rounds:
			ctx.state.game_status = "VICTORY"
			ctx.state.status_reason = "成功堅守 %d 回合！" % ctx.state.max_rounds
		else:
			EWTurn.resolve_pending_spawns(ctx)
			_check_victory_defeat(ctx)
	return _make_result(ctx, true, "")


static func _detect_chain_name(tags: Dictionary) -> String:
	if tags.has("SHARD_UNSEAL_SPARK") or (tags.has("SHATTER") and tags.has("OVERLOAD")):
		return "封雷碎晶！"
	if tags.has("MAGNET_SNAP") and (tags.has("BRITTLE_BURST") or tags.has("OVERLOAD")):
		return "磁軌轟鳴！"
	if tags.has("MAGNET_SNAP"):
		return "磁極轟撞！"
	if tags.has("FLASHOVER") and tags.has("PIT_KILL"):
		return "閃爆墜淵！"
	if tags.has("SPAWN_BLOCK") and (tags.has("BRITTLE_BURST") or tags.has("PIT_KILL")):
		return "裂隙鎮殺！"
	if tags.has("OVERLOAD") and tags.has("CHANNEL_BREAK"):
		return "逆電反噬！"
	if tags.has("FLASHOVER"):
		return "炭煙閃爆！"
	if tags.has("DROP_SLAM") and tags.has("BRITTLE_BURST"):
		return "高台墜碎！"
	if tags.has("CONDENSE_BLIGHT"):
		return "天降瘴雨！"
	if tags.has("CONDENSE_SPARK"):
		return "落雷驟雨！"
	if tags.has("FRIENDLY_FIRE") and tags.has("PIT_KILL"):
		return "冰滑借刀斬！"
	if tags.has("FRIENDLY_FIRE"):
		return "借刀殺人！"
	if tags.has("WIND_FIRE_KILL"):
		return "借風焚城！"
	if tags.has("OVERWATCH_HIT"):
		return "延時斷陣！"
	if tags.has("SPAWN_BLOCK"):
		return "堵門鎮壓！"
	if tags.has("WAX_ROOT"):
		return "凝脂鎖敵！"
	if tags.has("OIL_FLARE"):
		return "油火爆燃！"
	if tags.has("PIT_KILL") and tags.has("SLIDE"):
		return "冰滑墜淵！"
	if tags.has("THERMAL_SHOCK") and tags.has("BRITTLE_BURST"):
		return "熱震碎甲！"
	if tags.has("OVERLOAD"):
		return "電網震爆！"
	if tags.has("BRITTLE_BURST"):
		return "碎甲爆發！"
	if tags.has("THERMAL_SHOCK"):
		return "急冷熱震！"
	if tags.has("BLIGHT_OVERDOSE"):
		return "劇毒蝕衰！"
	if tags.has("DROP_SLAM"):
		return "高台墜撞！"
	return ""


# ==============================================================================
# BEAT 2 HERO COMMANDS
# ==============================================================================

static func _exec_move(ctx: EWSimCtx, body_id: String, target: Vector2i) -> Array:
	var state := ctx.state
	if not state.bodies.has(body_id):
		return [false, "單位不存在", "BODY_NOT_FOUND"]
	var b: EWState.BodyEntity = state.bodies[body_id]
	if b.faction != EWTypes.Faction.HERO:
		return [false, "僅能操作我方英雄", "NOT_HERO"]
	if b.moved_this_turn:
		return [false, "本輪已移動過", "ALREADY_MOVED"]
	var reach := EWQueries.get_reachable_tiles(state, body_id)
	if not reach.has(target):
		return [false, "目標格不可達", "UNREACHABLE_TILE"]

	var path: Array = reach[target]
	var origin := b.pos
	for step_pos in path:
		var prev_pos := b.pos
		state.move_body_coord(b, step_pos)
		if EWState.has_relic_hook(b, "FREEZE_VACATED_WATER"):
			var prev_cell := state.cell_at(prev_pos)
			if prev_cell.surface != null and prev_cell.surface.substance == EWTypes.Substance.WATER and prev_cell.surface.phase == 0:
				prev_cell.surface.phase = -1
				prev_cell.surface.ice_decay_pulses = EWState.get_effective_ice_decay(state)
				ctx.emit("PHASE_SHIFT", {"pos": prev_pos, "sfx_key": "frost", "substance": "WATER", "text": "晶靴結冰"})
		EWKinetics.apply_step_on_tile(ctx, b, step_pos)
		EWKinetics.drain_queue(ctx)
		if not state.bodies.has(b.id) or b.hp <= 0 or b.stunned or b.frozen or b.rooted:
			break
	b.moved_this_turn = true
	ctx.emit("MOVE", {"body_id": b.id, "from": origin, "to": b.pos, "path": path})
	return [true, "", ""]


static func _exec_flux_shift(ctx: EWSimCtx, body_id: String, target: Vector2i) -> Array:
	var state := ctx.state
	if state.flux < 1:
		return [false, "靈能不足", "INSUFFICIENT_FLUX"]
	if not state.bodies.has(body_id):
		return [false, "單位不存在", "BODY_NOT_FOUND"]
	var b: EWState.BodyEntity = state.bodies[body_id]
	if b.faction != EWTypes.Faction.HERO:
		return [false, "僅能操作我方英雄", "NOT_HERO"]
	if b.frozen or b.stunned or b.rooted:
		return [false, "無法靈步", "BODY_INCAPACITATED"]
	if EWTypes.manhattan(b.pos, target) != 1 or not state.in_bounds(target):
		return [false, "靈步僅能移動相鄰1格", "OUT_OF_RANGE"]
	var cell := state.cell_at(target)
	if cell.terrain.kind == EWTypes.TerrainKind.WALL or cell.terrain.kind == EWTypes.TerrainKind.PIT or cell.body_id != "":
		return [false, "目標格受阻", "TILE_BLOCKED"]

	state.flux -= 1
	var origin := b.pos
	state.move_body_coord(b, target)
	if EWState.has_relic_hook(b, "FREEZE_VACATED_WATER"):
		var prev_cell := state.cell_at(origin)
		if prev_cell.surface != null and prev_cell.surface.substance == EWTypes.Substance.WATER and prev_cell.surface.phase == 0:
			prev_cell.surface.phase = -1
			prev_cell.surface.ice_decay_pulses = EWState.get_effective_ice_decay(state)
			ctx.emit("PHASE_SHIFT", {"pos": origin, "sfx_key": "frost", "substance": "WATER", "text": "晶靴結冰"})
	EWKinetics.apply_step_on_tile(ctx, b, target)
	EWKinetics.drain_queue(ctx)
	ctx.emit("MOVE", {"body_id": b.id, "from": origin, "to": b.pos, "text": "靈步"})
	return [true, "", ""]


static func _exec_flip_wind(ctx: EWSimCtx, body_id: String) -> Array:
	var state := ctx.state
	if not state.bodies.has(body_id):
		return [false, "單位不存在", "BODY_NOT_FOUND"]
	var b: EWState.BodyEntity = state.bodies[body_id]
	if b.faction != EWTypes.Faction.HERO:
		return [false, "僅能操作我方英雄", "NOT_HERO"]
	if b.frozen or b.stunned:
		return [false, "該英雄目前無法啟動逆風風鈴", "BODY_INCAPACITATED"]
	if not EWState.has_relic_hook(b, "FREE_FLIP_WIND"):
		return [false, "未裝備《2-54 逆風風鈴》", "MISSING_RELIC"]
	if b.free_wind_used:
		return [false, "本輪已使用過逆風風鈴", "ALREADY_USED"]
	b.free_wind_used = true
	if state.wind == EWTypes.Dir.NONE:
		state.wind = EWTypes.Dir.E
	else:
		state.wind = EWTypes.opposite_dir(state.wind)
	ctx.emit("WIND_CHANGE", {"wind": state.wind, "pos": b.pos, "text": "逆風：" + EWTypes.DIR_NAMES[state.wind]})
	return [true, "", ""]


static func _exec_overwatch(ctx: EWSimCtx, body_id: String, target: Vector2i) -> Array:
	var state := ctx.state
	if state.sequence_rank > 7:
		return [false, "需晉升序列 7 才可使用延時符", "SEQUENCE_LOCKED"]
	if state.overwatch_used_this_turn:
		return [false, "本輪已埋設過延時符", "ALREADY_USED"]
	if state.flux < 1:
		return [false, "延時符需要 1 靈能", "INSUFFICIENT_FLUX"]
	if not state.bodies.has(body_id):
		return [false, "單位不存在", "BODY_NOT_FOUND"]
	var b: EWState.BodyEntity = state.bodies[body_id]
	if b.faction != EWTypes.Faction.HERO:
		return [false, "僅能操作我方英雄", "NOT_HERO"]
	if b.frozen or b.stunned:
		return [false, "該英雄無法設置延時符", "BODY_INCAPACITATED"]
	var valid := EWQueries.get_overwatch_valid_targets(state, body_id)
	if not valid.has(target):
		return [false, "無效延時符目標格", "INVALID_TARGET"]

	state.flux -= 1
	state.overwatch_used_this_turn = true
	var verb: int = int(EWTypes.HERO_OVERWATCH_VERB.get(b.archetype, EWTypes.Verb.SPARK))
	state.overwatch_traps[target] = {"caster_id": b.id, "verb": verb, "ttl": state.config.overwatch_duration}
	ctx.emit("OVERWATCH_SET", {
		"pos": target, "body_id": b.id, "verb": verb,
		"text": "埋設延時符[%s](駐留%d輪)" % [EWTypes.VERB_NAMES[verb], state.config.overwatch_duration]
	})
	return [true, "", ""]


static func _exec_rewrite_law(ctx: EWSimCtx, law_kind: int, target: Vector2i, caster_id: String = "") -> Array:
	var state := ctx.state
	if state.sequence_rank > 6:
		return [false, "需晉升序列 6 才可使用轉律", "SEQUENCE_LOCKED"]
	if state.law_rewrite_used:
		return [false, "本輪已使用過轉律", "ALREADY_USED"]
	if state.flux < 1:
		return [false, "轉律需要 1 靈能", "INSUFFICIENT_FLUX"]
	if caster_id != "":
		if not state.bodies.has(caster_id):
			return [false, "施法者不存在", "INVALID_CASTER"]
		var caster: EWState.BodyEntity = state.bodies[caster_id]
		if caster.stunned or caster.frozen:
			return [false, "英雄暈眩或凍結中，無法使用轉律", "BODY_INCAPACITATED"]
	var valid := EWQueries.get_law_rewrite_valid_targets(state, law_kind, caster_id)
	if not valid.has(target):
		return [false, "轉律目標不合法或超出 4 格施法範圍", "INVALID_TARGET"]

	state.flux -= 1
	state.law_rewrite_used = true
	var c := state.cell_at(target)
	match law_kind:
		EWTypes.LawKind.CONDUCTIVE:
			c.terrain.temp_conductive_rounds = 1
			ctx.emit("LAW_REWRITE", {"pos": target, "law": law_kind, "text": "轉律：臨時導電"})
		EWTypes.LawKind.BRITTLE:
			var b := state.body_at(target)
			if b != null:
				b.brittle_rounds = state.config.brittle_duration
			if c.terrain.kind == EWTypes.TerrainKind.WALL or c.terrain.durability > 0:
				c.terrain.temp_brittle_rounds = 1
			ctx.emit("LAW_REWRITE", {"pos": target, "law": law_kind, "text": "轉律：賦予易碎"})
		EWTypes.LawKind.METALLIC:
			var b := state.body_at(target)
			if b != null:
				b.temp_metallic_rounds = 1
				ctx.emit("LAW_REWRITE", {"pos": target, "body_id": b.id, "law": law_kind, "text": "轉律：鍍金化！"})
	return [true, "", ""]


static func _exec_skill(
	ctx: EWSimCtx,
	body_id: String,
	skill_id: String,
	target: Vector2i,
	dir: int,
	empowered: bool
) -> Array:
	var state := ctx.state
	if not state.bodies.has(body_id):
		return [false, "單位不存在", "BODY_NOT_FOUND"]
	var b: EWState.BodyEntity = state.bodies[body_id]
	if b.faction != EWTypes.Faction.HERO:
		return [false, "僅能操作我方英雄", "NOT_HERO"]
	if b.frozen or b.stunned:
		return [false, "單位無法行動", "BODY_INCAPACITATED"]
	if not EWTypes.SKILLS.has(skill_id):
		return [false, "未知技能", "UNKNOWN_SKILL"]
	var sk: Dictionary = EWTypes.SKILLS[skill_id]
	if skill_id != "SHOVE" and not b.skills.has(skill_id):
		return [false, "該英雄未習得此技能", "SKILL_NOT_OWNED"]

	var is_cat: bool = sk["is_catalyst"]
	if is_cat:
		if b.catalysts_left <= 0:
			return [false, "速投觸媒已用盡", "CATALYST_EXHAUSTED"]
		if b.catalyst_used_this_turn:
			return [false, "該英雄本輪已使用過速投觸媒", "ALREADY_USED"]
		if state.flux < 1:
			return [false, "速投觸媒需要 1 靈能（透過環境湧現賺取靈能！）", "INSUFFICIENT_FLUX"]
	else:
		if b.acted_this_turn:
			return [false, "本輪已行動過", "ALREADY_ACTED"]
		if empowered:
			if state.sequence_rank > 8:
				return [false, "需序列 8 方可施放靈能增幅", "SEQUENCE_LOCKED"]
			if state.flux < 1:
				return [false, "靈能不足，無法增幅", "INSUFFICIENT_FLUX"]

	var valid_targets := EWQueries.get_skill_valid_targets(state, body_id, skill_id)
	if not valid_targets.has(target):
		return [false, "目標格不合法", "INVALID_TARGET"]

	if is_cat:
		state.flux -= 1
		b.catalysts_left -= 1
		b.catalyst_used_this_turn = true
	else:
		b.acted_this_turn = true
		if empowered:
			state.flux -= 1

	ctx.active_actor_id = body_id
	ctx.emit("CAST", {
		"body_id": body_id, "skill_id": skill_id, "visual_key": String(sk.get("visual_key", "")),
		"from": b.pos, "to": target, "empowered": empowered,
	})

	_dispatch_skill_op(ctx, b, sk, target, dir, empowered)
	EWKinetics.drain_queue(ctx)
	ctx.active_actor_id = ""
	return [true, "", ""]


static func _dispatch_skill_op(
	ctx: EWSimCtx, b: EWState.BodyEntity, sk: Dictionary, target: Vector2i, dir: int, empowered: bool
) -> void:
	var state := ctx.state
	var op_kind: String = String(sk.get("op_kind", ""))
	match op_kind:
		"SHOVE":
			var push_dir := EWTypes.vec_to_dir(target - b.pos)
			var f := 2 if empowered else 1
			var shoved_b := state.body_at(target)
			if (
				shoved_b != null and shoved_b.faction != EWTypes.Faction.HERO and
				EWState.has_relic_hook(b, "GALVANIC_CORROSION") and
				EWState.get_body_traits(shoved_b).has("METALLIC") and
				not EWState.is_immune_blight(shoved_b)
			):
				if shoved_b.armor > 0:
					shoved_b.armor -= 1
				ctx.emit("STATUS", {"pos": target, "body_id": shoved_b.id, "sfx_key": "blight", "text": "銹雷聖杯·推蝕剝甲充雷！"})
				EWMatter.apply_spark(ctx, target)
				EWKinetics.drain_queue(ctx)
			EWKinetics.apply_impulse(ctx, target, push_dir, f, EWTypes.ImpulseMedium.STRIKE)

		"SPARK":
			if empowered:
				ctx.conductive_range_bonus = 2
			EWMatter.apply_spark(ctx, target)
			if empowered:
				var ext_dir := EWTypes.vec_to_dir(target - b.pos)
				if ext_dir != EWTypes.Dir.NONE:
					var p2 := target + EWTypes.dir_vec(ext_dir)
					if state.in_bounds(p2):
						EWKinetics.drain_queue(ctx)
						EWMatter.apply_spark(ctx, p2)
				ctx.conductive_range_bonus = 0

		"RAIL_IMPULSE":
			var dist := EWTypes.manhattan(b.pos, target)
			var tb := state.body_at(target)
			if tb != null and EWState.is_magnetized(tb) and (target.x == b.pos.x or target.y == b.pos.y):
				var toward_hero := EWTypes.vec_to_dir(b.pos - target)
				var away_hero := EWTypes.opposite_dir(toward_hero)
				var m_dir := away_hero if dir == away_hero else toward_hero
				EWKinetics.apply_impulse(ctx, target, m_dir, 4 if empowered else 3, EWTypes.ImpulseMedium.MAGNET)
			elif dist == 1:
				var s_dir := EWTypes.vec_to_dir(target - b.pos)
				EWMatter.apply_spark(ctx, target)
				EWKinetics.drain_queue(ctx)
				if state.bodies.has(b.id) and b.hp > 0 and not b.stunned and not b.frozen and state.body_at(target) != null:
					EWKinetics.apply_impulse(ctx, target, s_dir, 3 if empowered else 2, EWTypes.ImpulseMedium.STRIKE)

		"SPAWN_PROP":
			var pkey: String = String(sk.get("prop_key", "IRON_SPIKE"))
			var pid := "%s_%d_%d_%d" % [pkey.to_lower(), state.round, target.x, target.y]
			var prop := EWMatter.create_prop_from_def(pkey, pid, target)
			state.add_body(prop)
			ctx.emit("SPAWN", {"pos": target, "body_id": prop.id, "sfx_key": "push", "text": String(sk.get("spawn_text", "放置物件"))})

		"THERMAL":
			var delta := int(sk.get("thermal_delta", 1))
			var emp_shape: String = String(sk.get("empower_shape", "PAIR"))
			if empowered and emp_shape == "LINE_3":
				var axis_d := EWTypes.Dir.N if dir in [EWTypes.Dir.N, EWTypes.Dir.S] else EWTypes.Dir.E
				var dv := EWTypes.dir_vec(axis_d)
				var line_tiles: Array[Vector2i] = [target]
				for off: int in [-1, 1]:
					var np: Vector2i = target + dv * off
					if state.in_bounds(np):
						line_tiles.append(np)
				for tpos in line_tiles:
					EWMatter.apply_thermal(ctx, tpos, delta)
			else:
				EWMatter.apply_thermal(ctx, target, delta)
				if empowered:
					var sp_dir := dir if dir != EWTypes.Dir.NONE else EWTypes.Dir.E
					var p2 := target + EWTypes.dir_vec(sp_dir)
					if state.in_bounds(p2):
						EWKinetics.drain_queue(ctx)
						EWMatter.apply_thermal(ctx, p2, delta)

		"BLIGHT":
			EWMatter.apply_blight(ctx, target, b)
			if empowered:
				var sp_dir := dir if dir != EWTypes.Dir.NONE else EWTypes.Dir.E
				var p2 := target + EWTypes.dir_vec(sp_dir)
				if state.in_bounds(p2):
					EWKinetics.drain_queue(ctx)
					EWMatter.apply_blight(ctx, p2, b)

		"SPLASH_LIQUID":
			var spread_dir := dir if dir != EWTypes.Dir.NONE else EWTypes.Dir.E
			var sub := int(sk.get("substance", EWTypes.Substance.WATER))
			var sub_name: String = String(sk.get("substance_name", "WATER"))
			var s_txt: String = String(sk.get("splash_text", "潑灑"))
			var tiles: Array[Vector2i] = [target]
			var p2 := target + EWTypes.dir_vec(spread_dir)
			if state.in_bounds(p2) and state.cell_at(p2).terrain.kind != EWTypes.TerrainKind.WALL:
				tiles.append(p2)
			for tpos in tiles:
				EWMatter.splash_liquid(ctx, tpos, sub, spread_dir)
				ctx.emit("SURFACE", {"pos": tpos, "substance": sub_name, "sfx_key": "water", "text": s_txt})

		"GALE_SHIFT":
			var gdir := dir if dir != EWTypes.Dir.NONE else EWTypes.vec_to_dir(target - b.pos)
			if gdir == EWTypes.Dir.NONE:
				gdir = EWTypes.Dir.E
			var area: Array[Vector2i] = [target]
			if empowered:
				for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
					var np := target + EWTypes.dir_vec(d)
					if state.in_bounds(np):
						area.append(np)
			else:
				var np := target + EWTypes.dir_vec(gdir)
				if state.in_bounds(np):
					area.append(np)
			var dv := EWTypes.dir_vec(gdir)
			area.sort_custom(func(a: Vector2i, c: Vector2i) -> bool:
				return (a.x * dv.x + a.y * dv.y) > (c.x * dv.x + c.y * dv.y)
			)
			for tpos in area:
				EWKinetics.apply_impulse(ctx, tpos, gdir, 2 if empowered else 1, EWTypes.ImpulseMedium.GUST)
			state.wind = gdir
			ctx.emit("WIND_CHANGE", {"wind": gdir, "pos": target, "text": "風向：" + EWTypes.DIR_NAMES[gdir]})


static func _advance_to_next_round(ctx: EWSimCtx) -> void:
	ctx.state.round += 1
	if ctx.state.max_rounds > 0 and ctx.state.round > ctx.state.max_rounds:
		ctx.state.game_status = "VICTORY"
		ctx.state.status_reason = "成功堅守 %d 回合！" % ctx.state.max_rounds
		return
	ctx.state.beat = EWTypes.Beat.TELEGRAPH
	EWTurn.resolve_pending_spawns(ctx)
	_check_victory_defeat(ctx)
	if ctx.state.game_status != "PLAYING":
		return
	EWAI.generate_telegraphs(ctx.state, ctx)
	ctx.state.beat = EWTypes.Beat.PLAYER
	ctx.emit("BEAT", {"beat": EWTypes.Beat.PLAYER, "text": "第 %d 回合：敵勢已鎖定" % ctx.state.round})


static func _refresh_intent_cancellations(state: EWState) -> void:
	for it in state.intents:
		if not state.bodies.has(it.enemy_id):
			it.cancelled = true
			it.cancel_reason = "已陣亡"


static func _check_victory_defeat(ctx: EWSimCtx) -> void:
	var state := ctx.state
	if state.game_status != "PLAYING":
		return
	var heroes_alive := 0
	var enemies_alive := 0
	var objective_missing := false
	var has_objective_prop := false

	for b in state.bodies.values():
		if b.faction == EWTypes.Faction.HERO and b.hp > 0:
			heroes_alive += 1
		elif b.faction == EWTypes.Faction.ENEMY and b.hp > 0:
			enemies_alive += 1
		if b.is_objective:
			has_objective_prop = true
			if b.hp <= 0:
				objective_missing = true

	if state.require_objective_alive and not has_objective_prop:
		objective_missing = true

	if heroes_alive == 0:
		state.game_status = "DEFEAT"
		state.status_reason = "我方小隊全滅"
	elif objective_missing:
		state.game_status = "DEFEAT"
		state.status_reason = "守護導管被摧毀"
	elif enemies_alive == 0 and state.pending_spawns.is_empty() and state.wave_schedule.is_empty():
		state.game_status = "VICTORY"
		state.status_reason = "敵軍全數殲滅！"
