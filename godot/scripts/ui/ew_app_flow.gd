class_name EWAppFlow
extends RefCounted

## ELEMENT WARS v5 - Top-Level Screen State Machine & Run Lifecycle Coordinator
## Extracted from MainController to own explicit App Screen routing (WELCOME / BATTLE /
## TUTORIAL / DRAFT / RESULT), undo/reset history, lockstep deterministic command-log
## replay recording, and Expedition mid-run auto-save / resume via EWStorage.

enum Screen {
	WELCOME,
	BATTLE,
	TUTORIAL,
	DRAFT,
	RESULT,
}

const SCREEN_NAMES: Dictionary = {
	Screen.WELCOME: "WELCOME",
	Screen.BATTLE: "BATTLE",
	Screen.TUTORIAL: "TUTORIAL",
	Screen.DRAFT: "DRAFT",
	Screen.RESULT: "RESULT",
}

var current_screen: int = Screen.WELCOME
var undo_stack: Array[EWState] = []
var round_start_state: EWState = null
var stage_initial_dict: Dictionary = {}
var command_log: Array[Dictionary] = []
var _round_start_cmd_len: int = 0


func get_screen_name() -> String:
	return String(SCREEN_NAMES.get(current_screen, "BATTLE"))


func set_screen(scr: int) -> void:
	current_screen = scr


func begin_stage(initial_state: EWState, is_tutorial: bool = false) -> void:
	undo_stack.clear()
	command_log.clear()
	_round_start_cmd_len = 0
	if initial_state != null:
		round_start_state = initial_state.clone()
		stage_initial_dict = EWSerializer.to_dict(initial_state, true)
	else:
		round_start_state = null
		stage_initial_dict = {}
	current_screen = Screen.TUTORIAL if is_tutorial else Screen.BATTLE


func record_player_command(state_before: EWState, cmd: Dictionary) -> void:
	undo_stack.append(state_before.clone())
	command_log.append(EWSerializer.serialize_cmd(cmd))


func record_end_turn_committed(new_round_state: EWState) -> void:
	command_log.append({"type": "END_TURN"})
	undo_stack.clear()
	_round_start_cmd_len = command_log.size()
	round_start_state = new_round_state.clone() if new_round_state != null else null


func can_undo() -> bool:
	return not undo_stack.is_empty()


func pop_undo() -> EWState:
	if undo_stack.is_empty():
		return null
	if command_log.size() > _round_start_cmd_len:
		command_log.pop_back()
	return undo_stack.pop_back()


func reset_turn() -> EWState:
	if round_start_state == null:
		return null
	undo_stack.clear()
	while command_log.size() > _round_start_cmd_len:
		command_log.pop_back()
	return round_start_state.clone()


func build_replay_envelope(final_state: EWState, extra_meta: Dictionary = {}) -> Dictionary:
	var meta := extra_meta.duplicate(true)
	if final_state != null:
		meta["scenario_id"] = final_state.scenario_id
		meta["scenario_title"] = final_state.scenario_title
	return EWSerializer.replay_to_dict(stage_initial_dict, command_log, final_state, meta)


func build_run_save(campaign: EWCampaign, state: EWState) -> Dictionary:
	return EWSerializer.run_save_to_dict(campaign.to_dict(), state, stage_initial_dict, command_log)


func auto_save_expedition(
	campaign: EWCampaign,
	state: EWState,
	path: String = EWStorage.ACTIVE_RUN_PATH,
	allow_headless: bool = false
) -> Dictionary:
	if campaign == null or not campaign.active or state == null:
		return {"ok": false, "skipped": true}
	if state.game_status == "VICTORY" and campaign.is_final_stage():
		EWStorage.clear_active_run(path, allow_headless)
		return {"ok": true, "cleared_on_victory": true}
	return EWStorage.save_active_run(build_run_save(campaign, state), path, allow_headless)


func load_saved_expedition(
	path: String = EWStorage.ACTIVE_RUN_PATH,
	allow_headless: bool = false
) -> Dictionary:
	var loaded := EWStorage.load_active_run(path, allow_headless)
	if not bool(loaded.get("valid", false)):
		return loaded
	var camp := EWCampaign.from_dict(loaded["campaign_dict"] as Dictionary)
	var st: EWState = loaded["state"] as EWState
	undo_stack.clear()
	round_start_state = st.clone()
	stage_initial_dict = (loaded.get("stage_initial", {}) as Dictionary).duplicate(true)
	if stage_initial_dict.is_empty():
		stage_initial_dict = EWSerializer.to_dict(st, true)
	command_log.clear()
	for raw_c in loaded.get("command_log", []):
		if raw_c is Dictionary:
			command_log.append((raw_c as Dictionary).duplicate(true))
	_round_start_cmd_len = command_log.size()
	current_screen = Screen.BATTLE
	return {
		"valid": true,
		"campaign": camp,
		"state": st,
		"state_hash_hex": String(loaded.get("state_hash_hex", "")),
	}
