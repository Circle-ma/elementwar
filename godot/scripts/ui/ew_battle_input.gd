class_name EWBattleInput
extends RefCounted

## ELEMENT WARS v5 - Pure Battle Input & Targeting State Machine
## Extracted from MainController so targeting modes, smart-move, aim-dir locking,
## double-tap Empower, and tile->command construction are isolated and unit-testable.

const MODES: Array[String] = ["IDLE", "MOVE", "FLUX_SHIFT", "SKILL", "OVERWATCH", "REWRITE_LAW"]

var selected_hero_id: String = ""
var active_mode: String = "IDLE"
var active_skill_id: String = ""
var empower_on: bool = false
var chosen_dir: int = EWTypes.Dir.E
var manual_dir_locked: bool = false
var chosen_law_kind: int = EWTypes.LawKind.CONDUCTIVE
var magnet_push_mode: bool = false


func reset_for_state(state: EWState) -> void:
	chosen_dir = EWTypes.Dir.E
	manual_dir_locked = false
	chosen_law_kind = EWTypes.LawKind.CONDUCTIVE
	magnet_push_mode = false
	empower_on = false
	active_mode = "IDLE"
	active_skill_id = ""
	if state != null:
		var heroes := state.get_heroes()
		selected_hero_id = heroes[0].id if not heroes.is_empty() else ""
	else:
		selected_hero_id = ""


func ensure_valid_hero(state: EWState) -> void:
	if state == null:
		selected_hero_id = ""
		return
	var heroes := state.get_heroes()
	if not heroes.is_empty() and not state.bodies.has(selected_hero_id):
		selected_hero_id = heroes[0].id


func set_mode(mode: String, skill_id: String = "") -> void:
	active_mode = mode if mode in MODES else "IDLE"
	active_skill_id = skill_id if active_mode == "SKILL" else ""
	manual_dir_locked = false
	if active_mode != "SKILL":
		empower_on = false


func drag_aim_enabled() -> bool:
	return active_mode == "SKILL" and active_skill_id != "" and EWQueries.skill_needs_dir(active_skill_id, empower_on)


func toggle_empower(state: EWState) -> bool:
	if state == null or active_mode != "SKILL" or not EWTypes.SKILLS.has(active_skill_id):
		return false
	var can_emp: bool = bool(EWTypes.SKILLS[active_skill_id].get("can_empower", false))
	if not can_emp or state.sequence_rank > 8 or state.flux < 1:
		return false
	empower_on = not empower_on
	return true


func resolve_skill_hotkey(state: EWState, keycode: int) -> Dictionary:
	## Returns {handled, mode, skill_id, empower_toggled} without touching any UI node.
	if state == null or selected_hero_id == "" or not state.bodies.has(selected_hero_id):
		return {"handled": false}
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	var non_cat: Array[String] = []
	var cat_id := ""
	for s in h.skills:
		if EWTypes.SKILLS[s]["is_catalyst"]:
			cat_id = s
		else:
			non_cat.append(s)
	var picked := ""
	match keycode:
		KEY_Q:
			if non_cat.size() >= 1 and not h.acted_this_turn:
				picked = non_cat[0]
		KEY_W:
			if non_cat.size() >= 2 and not h.acted_this_turn:
				picked = non_cat[1]
		KEY_E:
			if not h.acted_this_turn:
				picked = "SHOVE"
		KEY_C:
			if cat_id != "" and h.catalysts_left > 0 and not h.catalyst_used_this_turn and state.flux >= 1:
				picked = cat_id
	if picked == "":
		return {"handled": false}
	if active_mode == "SKILL" and active_skill_id == picked:
		if toggle_empower(state):
			return {"handled": true, "mode": "SKILL", "skill_id": picked, "empower_toggled": true}
	return {"handled": true, "mode": "SKILL", "skill_id": picked, "empower_toggled": false}


func cycle_aim(step: int) -> bool:
	if active_mode != "SKILL":
		return false
	var dmode := EWQueries.skill_dir_mode(active_skill_id, empower_on)
	if dmode == "AXIS_SIGN":
		magnet_push_mode = not magnet_push_mode
		manual_dir_locked = true
		return true
	if dmode == "CARDINAL":
		chosen_dir = posmod(chosen_dir + (1 if step >= 0 else -1), 4)
		manual_dir_locked = true
		return true
	return false


func apply_natural_auto_aim(state: EWState, coord: Vector2i, valid_targets: Array[Vector2i]) -> bool:
	if (
		manual_dir_locked or state == null or active_mode != "SKILL" or
		EWQueries.skill_dir_mode(active_skill_id, empower_on) != "CARDINAL" or
		not valid_targets.has(coord) or not state.bodies.has(selected_hero_id)
	):
		return false
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	var natural_d := EWTypes.vec_to_dir(coord - h.pos)
	if natural_d != EWTypes.Dir.NONE and natural_d != chosen_dir:
		chosen_dir = natural_d
		return true
	return false


func apply_drag_aim(state: EWState, coord: Vector2i, dir: int) -> bool:
	if dir == EWTypes.Dir.NONE:
		return false
	chosen_dir = dir
	manual_dir_locked = true
	if state != null and EWQueries.skill_dir_mode(active_skill_id, empower_on) == "AXIS_SIGN" and state.bodies.has(selected_hero_id):
		var h: EWState.BodyEntity = state.bodies[selected_hero_id]
		var toward := EWTypes.vec_to_dir(h.pos - coord)
		magnet_push_mode = (dir != toward)
	return true


func compute_highlights(state: EWState, is_animating: bool = false) -> Dictionary:
	var reachable: Dictionary = {}
	var smart_reach: Dictionary = {}
	var smart_flux: Array[Vector2i] = []
	var valid_targets: Array[Vector2i] = []
	if state == null:
		return {
			"reachable_tiles": reachable,
			"smart_reachable_tiles": smart_reach,
			"smart_flux_tiles": smart_flux,
			"valid_targets": valid_targets,
		}
	if active_mode == "REWRITE_LAW" and state.flux >= 1:
		valid_targets = EWQueries.get_law_rewrite_valid_targets(state, chosen_law_kind, "")
	elif selected_hero_id != "" and state.bodies.has(selected_hero_id):
		var h: EWState.BodyEntity = state.bodies[selected_hero_id]
		if active_mode == "IDLE" and state.beat == EWTypes.Beat.PLAYER and state.game_status == "PLAYING" and not is_animating:
			if not h.moved_this_turn:
				smart_reach = EWQueries.get_reachable_tiles(state, h.id)
			elif state.flux >= 1 and not h.frozen and not h.stunned and not h.rooted:
				smart_flux = _adjacent_open_tiles(state, h.pos)
		elif active_mode == "MOVE" and not h.moved_this_turn:
			reachable = EWQueries.get_reachable_tiles(state, h.id)
		elif active_mode == "FLUX_SHIFT" and state.flux >= 1:
			valid_targets = _adjacent_open_tiles(state, h.pos)
		elif active_mode == "OVERWATCH" and state.sequence_rank <= 7 and state.flux >= 1 and not state.overwatch_used_this_turn:
			valid_targets = EWQueries.get_overwatch_valid_targets(state, h.id)
		elif active_mode == "SKILL" and active_skill_id != "":
			valid_targets = EWQueries.get_skill_valid_targets(state, h.id, active_skill_id)
	return {
		"reachable_tiles": reachable,
		"smart_reachable_tiles": smart_reach,
		"smart_flux_tiles": smart_flux,
		"valid_targets": valid_targets,
	}


func build_command_for_tile(
	state: EWState,
	coord: Vector2i,
	reachable_tiles: Dictionary,
	smart_reachable_tiles: Dictionary,
	smart_flux_tiles: Array[Vector2i],
	valid_targets: Array[Vector2i]
) -> Dictionary:
	var cmd: Dictionary = {}
	if state == null or not state.in_bounds(coord):
		return cmd
	if active_mode == "REWRITE_LAW" and valid_targets.has(coord):
		return {"type": "REWRITE_LAW", "law_kind": chosen_law_kind, "target": coord, "body_id": ""}
	if selected_hero_id == "" or not state.bodies.has(selected_hero_id):
		return cmd
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	if active_mode == "IDLE":
		if smart_reachable_tiles.has(coord):
			cmd = {"type": "MOVE", "body_id": selected_hero_id, "target": coord}
		elif smart_flux_tiles.has(coord):
			cmd = {"type": "FLUX_SHIFT", "body_id": selected_hero_id, "target": coord}
	elif active_mode == "MOVE" and reachable_tiles.has(coord):
		cmd = {"type": "MOVE", "body_id": selected_hero_id, "target": coord}
	elif active_mode == "FLUX_SHIFT" and valid_targets.has(coord):
		cmd = {"type": "FLUX_SHIFT", "body_id": selected_hero_id, "target": coord}
	elif active_mode == "OVERWATCH" and valid_targets.has(coord):
		cmd = {"type": "OVERWATCH", "body_id": selected_hero_id, "target": coord}
	elif active_mode == "SKILL" and valid_targets.has(coord):
		var dir_arg := chosen_dir
		if EWQueries.skill_dir_mode(active_skill_id, empower_on) == "AXIS_SIGN":
			var toward := EWTypes.vec_to_dir(h.pos - coord)
			dir_arg = EWTypes.opposite_dir(toward) if magnet_push_mode else toward
		cmd = {
			"type": "SKILL",
			"body_id": selected_hero_id,
			"skill_id": active_skill_id,
			"target": coord,
			"dir": dir_arg,
			"empowered": empower_on,
		}
	return cmd


static func _adjacent_open_tiles(state: EWState, origin: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		var p := origin + EWTypes.dir_vec(d)
		if state.in_bounds(p):
			var c := state.cell_at(p)
			if c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT and c.body_id == "":
				out.append(p)
	return out
