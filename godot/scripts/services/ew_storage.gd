class_name EWStorage
extends RefCounted

## ELEMENT WARS v5 - Clean Persistence, Filesystem & Scenario Loader Service
## Isolates ALL FileAccess / DirAccess / ProjectSettings / DisplayServer calls outside scripts/core/.
## Provides built-in scenario loader injection (with in-memory caching), custom level CRUD,
## Expedition auto-save/resume, tutorial progress, campaign meta counter, and replay I/O.

const CAMPAIGN_META_PATH: String = "user://ew_campaign_meta.json"
const ACTIVE_RUN_PATH: String = "user://ew_active_run.json"
const TUTORIAL_PROGRESS_PATH: String = "user://ew_tutorial_progress.json"

static var _loader_installed: bool = false


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func file_exists(path: String) -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


static func read_text_file(path: String) -> String:
	return FileAccess.get_file_as_string(path) if file_exists(path) else ""


static func set_clipboard(text: String) -> void:
	if not is_headless():
		DisplayServer.clipboard_set(text)


static func get_clipboard() -> String:
	return "" if is_headless() else DisplayServer.clipboard_get()


static func list_json_basenames(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not d.current_is_dir() and fn.ends_with(".json"):
			out.append(fn.get_basename())
		fn = d.get_next()
	d.list_dir_end()
	out.sort()
	return out


static func load_config_dict(path: String, schema: Dictionary) -> Dictionary:
	## Loads a Godot ConfigFile into a flat {key: value} dictionary using schema {key: [section, cfg_key, default]}.
	var out: Dictionary = {}
	for k in schema.keys():
		var spec: Array = schema[k]
		out[k] = spec[2]
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return out
	for k in schema.keys():
		var spec: Array = schema[k]
		out[k] = cfg.get_value(String(spec[0]), String(spec[1]), spec[2])
	return out


static func _skip_default_in_headless(path: String, default_path: String, allow_headless: bool = false) -> bool:
	return is_headless() and not allow_headless and path == default_path


static func _write_text_atomic(path: String, content: String) -> Dictionary:
	ensure_dir(path.get_base_dir())
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write file: " + path, "path": path}
	f.store_string(content)
	var write_err := f.get_error()
	f.flush()
	f.close()
	if write_err != OK:
		remove_file(tmp_path)
		return {"ok": false, "error": "Write failed (%d): %s" % [write_err, path], "path": path}
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_dst)
	var ren_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if ren_err != OK:
		remove_file(tmp_path)
		return {"ok": false, "error": "Atomic commit failed (%d): %s" % [ren_err, path], "path": path}
	return {"ok": true, "path": path}


static func save_config_dict(path: String, schema: Dictionary, values: Dictionary, allow_headless: bool = false) -> int:
	if is_headless() and not allow_headless:
		return OK
	ensure_dir(path.get_base_dir())
	var cfg := ConfigFile.new()
	for k in schema.keys():
		var spec: Array = schema[k]
		cfg.set_value(String(spec[0]), String(spec[1]), values.get(k, spec[2]))
	return cfg.save(path)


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
	return _write_text_atomic(path, JSON.stringify(data, indent))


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
	return _write_text_atomic(path, EWSerializer.to_json_string(st, include_runtime_state))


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
			var rj := read_json_file(full)
			if bool(rj.get("ok", false)):
				var d_obj: Dictionary = rj["data"] as Dictionary
				if d_obj.has("meta") and d_obj["meta"] is Dictionary:
					title = String((d_obj["meta"] as Dictionary).get("title", title))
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
	if _skip_default_in_headless(path, CAMPAIGN_META_PATH):
		return 0
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return 0
	return int((r["data"] as Dictionary).get("run_counter", 0))


static func next_campaign_run_counter(path: String = CAMPAIGN_META_PATH) -> int:
	var nxt := load_campaign_run_counter(path) + 1
	if not _skip_default_in_headless(path, CAMPAIGN_META_PATH):
		write_json_file(path, {"run_counter": nxt}, "")
	return nxt


static func has_active_run(path: String = ACTIVE_RUN_PATH) -> bool:
	if _skip_default_in_headless(path, ACTIVE_RUN_PATH):
		return false
	return FileAccess.file_exists(path)


static func save_active_run(run_dict: Dictionary, path: String = ACTIVE_RUN_PATH, allow_headless: bool = false) -> Dictionary:
	if _skip_default_in_headless(path, ACTIVE_RUN_PATH, allow_headless):
		return {"ok": true, "skipped_headless": true, "path": path}
	return write_json_file(path, run_dict)


static func load_active_run(path: String = ACTIVE_RUN_PATH, allow_headless: bool = false) -> Dictionary:
	if _skip_default_in_headless(path, ACTIVE_RUN_PATH, allow_headless):
		return {"valid": false, "errors": ["No saved run in headless mode"]}
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return {"valid": false, "errors": [String(r.get("error", "Read failed"))]}
	return EWSerializer.run_save_from_dict(r["data"] as Dictionary)


static func clear_active_run(path: String = ACTIVE_RUN_PATH, allow_headless: bool = false) -> void:
	if _skip_default_in_headless(path, ACTIVE_RUN_PATH, allow_headless):
		return
	if FileAccess.file_exists(path):
		remove_file(path)


# ==============================================================================
# COMMAND REPLAY PERSISTENCE
# ==============================================================================

static func save_replay(replay_dict: Dictionary, path: String) -> Dictionary:
	return write_json_file(path, replay_dict)


# ==============================================================================
# TUTORIAL PROGRESS PERSISTENCE
# ==============================================================================

static func load_tutorial_progress(path: String = TUTORIAL_PROGRESS_PATH) -> Dictionary:
	if _skip_default_in_headless(path, TUTORIAL_PROGRESS_PATH):
		return {}
	var r := read_json_file(path)
	if not bool(r.get("ok", false)):
		return {}
	return r["data"] as Dictionary


static func save_tutorial_progress(done: Dictionary, path: String = TUTORIAL_PROGRESS_PATH) -> void:
	if _skip_default_in_headless(path, TUTORIAL_PROGRESS_PATH):
		return
	write_json_file(path, done, "")
