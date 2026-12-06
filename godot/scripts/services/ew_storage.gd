class_name EWStorage
extends RefCounted

## ELEMENT WARS v5 - Clean Persistence, Filesystem & Scenario Loader Service
## Isolates ALL FileAccess / DirAccess / ProjectSettings / DisplayServer calls outside scripts/core/.
## Provides built-in scenario loader injection (with in-memory caching), custom level CRUD,
## Expedition auto-save/resume, tutorial progress, campaign meta counter, and replay I/O.

const CAMPAIGN_META_PATH: String = "user://ew_campaign_meta.json"
const ACTIVE_RUN_PATH: String = "user://ew_active_run.json"
const TUTORIAL_PROGRESS_PATH: String = "user://ew_tutorial_progress.json"
const REPLAYS_DIR: String = "user://ew_replays"

static var _loader_installed: bool = false


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func install_scenario_loader(force: bool = false) -> void:
	## Registers the res://levels/builtin/*.json loader into pure EWScenarios (idempotent).
	if _loader_installed and not force and EWScenarios.has_json_provider():
		return
	EWScenarios.set_json_provider(Callable(EWStorage, "_read_builtin_scenario_dict"))
	_loader_installed = true


static func _read_builtin_scenario_dict(scenario_id: String) -> Dictionary:
	var path := EWScenarios.get_builtin_path(scenario_id)
	var loaded := read_json_file(path)
	if not bool(loaded.get("ok", false)):
		return {}
	return loaded.get("data", {}) as Dictionary


# ==============================================================================
# GENERIC JSON FILE HELPERS
# ==============================================================================

static func ensure_dir(dir_path: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)


static func remove_file(path: String) -> int:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func write_json_file(path: String, data: Variant, indent: String = "  ") -> Dictionary:
	ensure_dir(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write file: " + path, "path": path}
	f.store_string(JSON.stringify(data, indent))
	f.close()
	return {"ok": true, "path": path}


static func read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "File not found: " + path, "path": path}
	var txt := FileAccess.get_file_as_string(path)
	if txt.strip_edges().is_empty():
		return {"ok": false, "error": "Empty JSON file: " + path, "path": path}
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "Invalid JSON object in: " + path, "path": path}
	return {"ok": true, "data": parsed as Dictionary, "path": path}


# ==============================================================================
# LEVEL JSON CRUD
# ==============================================================================

static func save_level(st: EWState, path: String, include_runtime_state: bool = false) -> Dictionary:
	ensure_dir(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write file: " + path}
	f.store_string(EWSerializer.to_json_string(st, include_runtime_state))
	f.close()
	return {"ok": true, "path": path}


static func load_level(path: String, auto_telegraph_if_missing: bool = true) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"valid": false, "state": null, "errors": ["File not found: " + path]}
	var txt := FileAccess.get_file_as_string(path)
	return EWSerializer.from_json_string(txt, auto_telegraph_if_missing)


static func list_custom_levels(dir_path: String = EWSerializer.LEVELS_DIR) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return res
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		if not d.current_is_dir() and fname.ends_with(".json"):
			var full := dir_path.path_join(fname)
			var title := fname.get_basename()
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(full))
			if parsed is Dictionary and (parsed as Dictionary).has("meta"):
				title = String((parsed as Dictionary)["meta"].get("title", title))
			res.append({"path": full, "filename": fname, "title": title})
		fname = d.get_next()
	d.list_dir_end()
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["filename"]) < String(b["filename"])
	)
	return res


# ==============================================================================
# CAMPAIGN META & MID-RUN EXPEDITION AUTO-SAVE / RESUME
# ==============================================================================

static func load_campaign_run_counter(path: String = CAMPAIGN_META_PATH) -> int:
	if is_headless() and path == CAMPAIGN_META_PATH:
		return 0
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return 0
	return int((r["data"] as Dictionary).get("run_counter", 0))


static func next_campaign_run_counter(path: String = CAMPAIGN_META_PATH) -> int:
	var nxt := load_campaign_run_counter(path) + 1
	if not is_headless() or path != CAMPAIGN_META_PATH:
		write_json_file(path, {"run_counter": nxt}, "")
	return nxt


static func has_active_run(path: String = ACTIVE_RUN_PATH) -> bool:
	if is_headless() and path == ACTIVE_RUN_PATH:
		return false
	return FileAccess.file_exists(path)


static func save_active_run(run_dict: Dictionary, path: String = ACTIVE_RUN_PATH, allow_headless: bool = false) -> Dictionary:
	if is_headless() and not allow_headless and path == ACTIVE_RUN_PATH:
		return {"ok": true, "skipped_headless": true, "path": path}
	return write_json_file(path, run_dict)


static func load_active_run(path: String = ACTIVE_RUN_PATH, allow_headless: bool = false) -> Dictionary:
	if is_headless() and not allow_headless and path == ACTIVE_RUN_PATH:
		return {"valid": false, "errors": ["No saved run in headless mode"]}
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return {"valid": false, "errors": [String(r.get("error", "Read failed"))]}
	return EWSerializer.run_save_from_dict(r["data"] as Dictionary)


static func clear_active_run(path: String = ACTIVE_RUN_PATH, allow_headless: bool = false) -> void:
	if is_headless() and not allow_headless and path == ACTIVE_RUN_PATH:
		return
	if FileAccess.file_exists(path):
		remove_file(path)


# ==============================================================================
# COMMAND REPLAY PERSISTENCE
# ==============================================================================

static func save_replay(replay_dict: Dictionary, path: String) -> Dictionary:
	return write_json_file(path, replay_dict)


static func load_replay(path: String) -> Dictionary:
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return {"ok": false, "valid": false, "errors": [String(r.get("error", "Read failed"))]}
	return {"ok": true, "valid": true, "data": r["data"] as Dictionary, "path": path}


# ==============================================================================
# TUTORIAL PROGRESS PERSISTENCE
# ==============================================================================

static func load_tutorial_progress(path: String = TUTORIAL_PROGRESS_PATH) -> Dictionary:
	if is_headless() and path == TUTORIAL_PROGRESS_PATH:
		return {}
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return {}
	return r["data"] as Dictionary


static func save_tutorial_progress(done: Dictionary, path: String = TUTORIAL_PROGRESS_PATH) -> void:
	if is_headless() and path == TUTORIAL_PROGRESS_PATH:
		return
	write_json_file(path, done, "")
