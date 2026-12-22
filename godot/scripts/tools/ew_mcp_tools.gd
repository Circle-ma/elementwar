@tool
class_name EWMCPTools
extends RefCounted

## Project-specific Godot Editor MCP Tools for ELEMENT WARS v5.
## Discovered automatically by godot-editor-mcp (project_tools) when the editor addon is active.
## 100% parity thin MCP facade over EWAgentTools (shared with headless CLI and JSONL REPL).


## Dump complete v5 authoring schema (entities, command grammar, error codes, EWConfig specs).
## @mcp_tool safety=read_only
func ew_get_schema() -> Dictionary:
	return EWAgentTools.get_schema()


## List all built-in Element Wars scenarios, tutorials, res://levels/*.json, and EWConfig specs.
## @mcp_tool safety=read_only
func ew_list_levels() -> Dictionary:
	return EWAgentTools.list_levels()


## Inspect any scenario ID, tutorial ID, serialized state JSON, or res://levels/*.json file.
## @mcp_tool safety=read_only
func ew_inspect_level(level: String = "aqueduct_trial", config_json: String = "{}", include_legal: bool = true) -> Dictionary:
	return EWAgentTools.inspect_level(level, config_json, include_legal)


## Execute a single command on a level or state JSON, returning structured events, diff, next state & legal actions.
## @mcp_tool safety=read_only
func ew_step_state(level: String = "", cmd_json: String = "", config_json: String = "", include_ascii: bool = true, include_legal: bool = true) -> Dictionary:
	var target_level := "aqueduct_trial" if level.strip_edges().is_empty() else level
	var raw_cmd := "{}" if cmd_json.strip_edges().is_empty() else cmd_json
	var raw_cfg := "{}" if config_json.strip_edges().is_empty() else config_json
	var cmd_raw: Variant = JSON.parse_string(raw_cmd)
	if not (cmd_raw is Dictionary):
		return {"ok": false, "error": "cmd_json must be a JSON object"}
	return EWAgentTools.step_state(target_level, cmd_raw as Dictionary, raw_cfg, include_ascii, include_legal)


## Pure dry-run preview of a hero command or Beat 3+4 END_TURN (pass empty cmd_json for END_TURN preview).
## @mcp_tool safety=read_only
func ew_preview_turn(level: String = "aqueduct_trial", cmd_json: String = "", config_json: String = "{}", include_ascii: bool = true) -> Dictionary:
	var cmd_dict: Dictionary = {}
	if not cmd_json.strip_edges().is_empty():
		var parsed: Variant = JSON.parse_string(cmd_json)
		if not (parsed is Dictionary):
			return {"ok": false, "error": "cmd_json must be a JSON object"}
		cmd_dict = parsed as Dictionary
	return EWAgentTools.preview_action(level, cmd_dict, config_json, include_ascii)


## Rank the top-K immediate tactical actions on any level or state using EWBot's evaluation oracle.
## @mcp_tool safety=read_only
func ew_recommend_actions(level_or_state: String = "aqueduct_trial", top_k: int = 5, config_json: String = "{}") -> Dictionary:
	return EWAgentTools.recommend_actions(level_or_state, top_k, config_json)


## Validate a JSON level file under res://levels/ (optionally running a quick EWBot playability bench).
## @mcp_tool safety=read_only
func ew_validate_level(level_path: String, run_bench: bool = false) -> Dictionary:
	return EWAgentTools.validate_level_file(level_path, run_bench)


## Run automated EWBot Naive vs Systemic comparison benchmark (pass level="all" for full 6-axis campaign report).
## @mcp_tool safety=read_only
func ew_bench_level(level: String = "aqueduct_trial", config_json: String = "{}", max_rounds: int = 10) -> Dictionary:
	return EWAgentTools.bench_level(level, config_json, max_rounds)


## Simulate the full 4-stage Expedition campaign (Seq 9->6, HP carry-over, Relic Draft / Rest) with optional config/draft plan.
## @mcp_tool safety=read_only
func ew_simulate_campaign(config_json: String = "{}", draft_json: String = "[]", max_rounds: int = 10, seed_offset: int = 0) -> Dictionary:
	return EWAgentTools.simulate_campaign(config_json, draft_json, max_rounds, seed_offset)


## Sweep an EWConfig integer parameter across comma-separated values on a level or level="all".
## @mcp_tool safety=read_only
func ew_sweep_param(level: String = "bridge_ambush", param: String = "overload_damage", values_csv: String = "1,2,3", max_rounds: int = 10) -> Dictionary:
	return EWAgentTools.sweep_param(level, param, values_csv, max_rounds)


## Deterministically replay a JSON array of commands on any level and return structured events, diff, trace & ASCII board.
## @mcp_tool safety=read_only
func ew_replay_commands(level: String = "puzzle_thunder_ice", commands_json: String = "[]", config_json: String = "{}", full: bool = false) -> Dictionary:
	var cmds: Variant = JSON.parse_string(commands_json)
	if not (cmds is Array):
		return {"ok": false, "error": "commands_json must be a JSON array"}
	return EWAgentTools.replay_commands(level, cmds as Array, config_json, full, full)


## Validate and save a custom JSON level into res://levels/<level_id>.json (supports dry_run preview).
## @mcp_tool safety=mutating
func ew_create_level(level_id: String, level_json: String, dry_run: bool = false) -> Dictionary:
	return EWAgentTools.create_level(level_id, level_json, dry_run)


## Apply a JSON merge-patch to an existing level file with strict Schema v5 validation (supports dry_run preview).
## @mcp_tool safety=mutating
func ew_patch_level(level_path: String, patch_json: String, dry_run: bool = false) -> Dictionary:
	return EWAgentTools.patch_level(level_path, patch_json, dry_run)


## Export any built-in scenario, tutorial, or custom level to a Schema v5 JSON file path.
## @mcp_tool safety=mutating
func ew_export_level(level: String = "aqueduct_trial", out_path: String = "res://levels/exported.json", include_runtime: bool = false) -> Dictionary:
	return EWAgentTools.export_level(level, out_path, include_runtime)


## Delete a custom level file under res://levels/<level_id>.json (supports dry_run preview).
## @mcp_tool safety=destructive
func ew_delete_level(level_id: String, dry_run: bool = false) -> Dictionary:
	return EWAgentTools.delete_level(level_id, dry_run)


## Drive a persistent stateful play session (start|inspect|step|preview|recommend|undo|reset|list|delete).
## @mcp_tool safety=mutating
func ew_session_cmd(action: String = "inspect", session_id: String = "default", payload_json: String = "{}") -> Dictionary:
	var parsed: Variant = JSON.parse_string(payload_json)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "payload_json must be a JSON object"}
	return EWAgentTools.session_cmd(action, session_id, parsed as Dictionary)


## Run core scenario, tutorial & custom level v5 serializer sanity checks inside the live Godot Editor process.
## @mcp_tool safety=read_only
func ew_run_smoke_check() -> Dictionary:
	return EWAgentTools.run_smoke_check()


## Deterministically verify an ew_replay or ew_run_save JSON file/string and confirm 64-bit hash parity.
## @mcp_tool safety=read_only
func ew_verify_replay(replay_path_or_json: String) -> Dictionary:
	return EWAgentTools.verify_replay(replay_path_or_json)


## Validate and summarize an Expedition ew_run_save file or inline JSON payload (optionally replaying command_log).
## @mcp_tool safety=read_only
func ew_inspect_save(save_path_or_json: String = "user://ew_active_run.json", check_replay: bool = false) -> Dictionary:
	return EWAgentTools.inspect_save(save_path_or_json, check_replay)


## Run live architecture contract audit (registries, relic hooks, 64-bit hash sensitivity, EWEvents, EWLocale, EWTimeline).
## @mcp_tool safety=read_only
func ew_audit_contracts() -> Dictionary:
	return EWAgentTools.audit_contracts()
