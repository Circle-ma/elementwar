@tool
class_name EWMCPTools
extends RefCounted

## Project-specific Godot Editor MCP Tools for ELEMENT WARS v5.
## Discovered automatically by godot-editor-mcp (project_tools) when the editor addon is active.
## Thin MCP facade over EWAgentTools (shared with headless CLI).


## Dump the complete v5 authoring schema (heroes, enemies, props, relics, skills, biomes, config specs).
## @mcp_tool safety=read_only
func ew_get_schema() -> Dictionary:
	return EWAgentTools.get_schema()


## List all built-in Element Wars scenarios, custom JSON levels in res://levels/, and EWConfig parameters.
## @mcp_tool safety=read_only
func ew_list_levels() -> Dictionary:
	var builtin: Array = []
	for sc in EWScenarios.get_scenario_list():
		builtin.append(sc)
	var custom: Array = []
	for cl in EWSerializer.list_custom_levels():
		custom.append(cl)
	return {
		"builtin": builtin,
		"custom": custom,
		"config_params": EWConfig.PARAM_SPECS,
	}


## Inspect any built-in scenario ID or res://levels/*.json file (ASCII board + JSON state + legal actions).
## @mcp_tool safety=read_only
func ew_inspect_level(level: String = "aqueduct_trial", include_legal: bool = true) -> Dictionary:
	return EWAgentTools.inspect_level(level, "{}", include_legal)


## Validate a JSON level file under res://levels/ without mutating state.
## @mcp_tool safety=read_only
func ew_validate_level(level_path: String) -> Dictionary:
	return EWAgentTools.validate_level_file(level_path)


## Run automated EWBot Naive vs Systemic comparison benchmark (pass level="all" for full 6-axis campaign report).
## @mcp_tool safety=read_only
func ew_bench_level(level: String = "aqueduct_trial", config_json: String = "{}", max_rounds: int = 10) -> Dictionary:
	return EWAgentTools.bench_level(level, config_json, max_rounds)


## Sweep an EWConfig integer parameter across comma-separated values and measure balance impact.
## @mcp_tool safety=read_only
func ew_sweep_param(level: String = "bridge_ambush", param: String = "overload_damage", values_csv: String = "1,2,3", max_rounds: int = 10) -> Dictionary:
	return EWAgentTools.sweep_param(level, param, values_csv, max_rounds)


## Deterministically replay a JSON array of commands on any level and return trace + ASCII board.
## @mcp_tool safety=read_only
func ew_replay_commands(level: String = "puzzle_thunder_ice", commands_json: String = "[]", config_json: String = "{}") -> Dictionary:
	var cmds: Variant = JSON.parse_string(commands_json)
	if not (cmds is Array):
		return {"ok": false, "error": "commands_json must be a JSON array"}
	return EWAgentTools.replay_commands(level, cmds as Array, config_json)


## Validate and save a custom JSON level into res://levels/<level_id>.json for immediate playtesting.
## @mcp_tool safety=mutating
func ew_create_level(level_id: String, level_json: String) -> Dictionary:
	return EWAgentTools.create_level(level_id, level_json)


## Run core scenario & v5 serializer sanity checks inside the live Godot Editor process.
## @mcp_tool safety=read_only
func ew_run_smoke_check() -> Dictionary:
	return EWAgentTools.run_smoke_check()
