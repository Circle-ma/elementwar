extends SceneTree

## ELEMENT WARS v5 - Headless AI Agent CLI & Persistent JSONL REPL Server
## Delegates all inspection, validation, step, preview, recommend, campaign, replay,
## session, bench, and parameter-sweep logic to EWAgentTools.
##
## Usage:
##   ./tools/ew_dev.sh cli --mode=<mode> [flags]
##   ./tools/ew_dev.sh repl   (persistent newline-delimited JSON stdin/stdout server)
##
## Modes:
##   schema    : Dump full v5 schema (entities, command grammar, error_codes, EWConfig specs)
##   list      : List all built-in scenarios, tutorial lessons, custom levels, and EWConfig specs
##   inspect   : --level=<id|path|@file|-> [--config='<json>'] [--ascii] [--no-legal]
##   step      : --level=<id|path|@file|-> --cmd='<json|@file|->' [--config='<json>'] [--ascii] [--no-legal]
##   preview   : --level=<id|path|@file|-> [--cmd='<json|@file|->'] [--config='<json>'] [--ascii]
##   recommend : --level=<id|path|@file|-> [--top_k=5] [--config='<json>']
##   replay    : --level=<id|path|@file|-> --commands='<json_array|@file|->' [--config='<json>'] [--ascii] [--with-state] [--with-legal]
##   campaign  : [--config='<json>'] [--draft='<json_array>'] [--max_rounds=10] [--seed=0]
##   validate  : --level=<path> [--bench]
##   create    : --id=<level_id> --json='<json|@file|->' [--dry-run]
##   patch     : --level=<path> --patch='<json|@file|->' [--dry-run]
##   delete    : --id=<level_id> [--dry-run]
##   export    : --level=<id|path> --out=<res://levels/foo.json> [--runtime]
##   bench     : --level=<id|path|all> [--config='<json>'] [--max_rounds=10]
##   sweep     : --level=<id|path|all> --param=<ew_config_key> --values=1,2,3,4 [--max_rounds=10]
##   session   : --action=<start|inspect|step|preview|recommend|undo|reset|list|delete> [--id=default] [--level=...] [--cmd=...]
##   smoke     : Run roundtrip serializer & schema smoke checks across all scenarios, tutorials & custom levels
##   repl      : Persistent JSONL server (reads 1 JSON request per stdin line, emits 1 compact JSON per stdout line)


var _compact_json: bool = false


func _init() -> void:
	EWStorage.install_scenario_loader()
	var args := EWAgentTools.parse_cli_args(OS.get_cmdline_user_args())
	_compact_json = args.has("compact")
	var mode: String = String(args.get("mode", "schema")).to_lower()
	var exit_code := 0

	match mode:
		"repl":
			_run_repl()
			quit(0)
			return
		"schema":
			_emit_json(EWAgentTools.get_schema())
		"list":
			_emit_json(EWAgentTools.list_levels())
		"inspect":
			var res := EWAgentTools.inspect_level(
				_resolve_input(String(args.get("level", "aqueduct_trial"))),
				_resolve_input(String(args.get("config", "{}"))),
				not args.has("no-legal")
			)
			if not res["ok"]:
				_emit_json(res)
				exit_code = 1
			elif args.has("ascii"):
				print(String(res["ascii"]))
			else:
				_emit_json(res)
		"step":
			var cmd_txt := _resolve_input(String(args.get("cmd", "{}")))
			var cmd_raw: Variant = JSON.parse_string(cmd_txt)
			if not (cmd_raw is Dictionary):
				_emit_json({"ok": false, "error": "--cmd must be a JSON object"})
				exit_code = 1
			else:
				var res := EWAgentTools.step_state(
					_resolve_input(String(args.get("level", "aqueduct_trial"))),
					cmd_raw as Dictionary,
					_resolve_input(String(args.get("config", "{}"))),
					args.has("ascii"),
					not args.has("no-legal")
				)
				_emit_json(res)
				exit_code = 0 if res.get("ok", false) else 1
		"preview":
			var cmd_dict: Dictionary = {}
			if args.has("cmd"):
				var cmd_raw: Variant = JSON.parse_string(_resolve_input(String(args["cmd"])))
				if not (cmd_raw is Dictionary):
					_emit_json({"ok": false, "error": "--cmd must be a JSON object"})
					quit(1)
					return
				cmd_dict = cmd_raw as Dictionary
			var res := EWAgentTools.preview_action(
				_resolve_input(String(args.get("level", "aqueduct_trial"))),
				cmd_dict,
				_resolve_input(String(args.get("config", "{}"))),
				args.has("ascii")
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"recommend":
			var res := EWAgentTools.recommend_actions(
				_resolve_input(String(args.get("level", "aqueduct_trial"))),
				int(args.get("top_k", 5)),
				_resolve_input(String(args.get("config", "{}")))
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"campaign":
			var res := EWAgentTools.simulate_campaign(
				_resolve_input(String(args.get("config", "{}"))),
				_resolve_input(String(args.get("draft", "[]"))),
				int(args.get("max_rounds", 10)),
				int(args.get("seed", 0))
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"validate":
			var res := EWAgentTools.validate_level_file(String(args.get("level", "")), args.has("bench"))
			_emit_json(res)
			exit_code = 0 if res.get("valid", false) else 1
		"create":
			var res := EWAgentTools.create_level(
				String(args.get("id", "")),
				_resolve_input(String(args.get("json", ""))),
				args.has("dry-run")
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"patch":
			var res := EWAgentTools.patch_level(
				String(args.get("level", "")),
				_resolve_input(String(args.get("patch", "{}"))),
				args.has("dry-run")
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"delete":
			var res := EWAgentTools.delete_level(String(args.get("id", "")), args.has("dry-run"))
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"export":
			var res := EWAgentTools.export_level(
				String(args.get("level", "aqueduct_trial")),
				String(args.get("out", "")),
				args.has("runtime")
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"replay":
			var cmds_raw: Variant = JSON.parse_string(_resolve_input(String(args.get("commands", "[]"))))
			if not (cmds_raw is Array):
				_emit_json({"ok": false, "error": "--commands must be a JSON array"})
				exit_code = 1
			else:
				var res := EWAgentTools.replay_commands(
					_resolve_input(String(args.get("level", "puzzle_thunder_ice"))),
					cmds_raw as Array,
					_resolve_input(String(args.get("config", "{}"))),
					args.has("with-state"),
					args.has("with-legal")
				)
				if not args.has("ascii"):
					res.erase("ascii")
				_emit_json(res)
				exit_code = 0 if res.get("ok", false) else 1
		"bench":
			var res := EWAgentTools.bench_level(
				String(args.get("level", "aqueduct_trial")),
				_resolve_input(String(args.get("config", "{}"))),
				int(args.get("max_rounds", 10))
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"sweep":
			var res := EWAgentTools.sweep_param(
				String(args.get("level", "bridge_ambush")),
				String(args.get("param", "overload_damage")),
				String(args.get("values", "1,2,3")),
				int(args.get("max_rounds", 10))
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"session":
			var payload: Dictionary = {
				"level": String(args.get("level", "aqueduct_trial")),
				"config": _resolve_input(String(args.get("config", "{}"))),
				"top_k": int(args.get("top_k", 5)),
				"ascii": not args.has("no-ascii"),
				"include_legal": not args.has("no-legal"),
			}
			if args.has("cmd"):
				var c_raw: Variant = JSON.parse_string(_resolve_input(String(args["cmd"])))
				if not (c_raw is Dictionary):
					_emit_json({"ok": false, "error": "--cmd must be a JSON object"})
					quit(1)
					return
				payload["cmd"] = c_raw as Dictionary
			var res := EWAgentTools.session_cmd(
				String(args.get("action", "inspect")),
				String(args.get("id", "default")),
				payload
			)
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"smoke":
			var res := EWAgentTools.run_smoke_check()
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"verify-replay", "verify_replay":
			var res := EWAgentTools.verify_replay(_resolve_input(String(args.get("replay", ""))))
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"inspect-save", "inspect_save":
			var raw_sv := _resolve_input(String(args.get("save", EWStorage.ACTIVE_RUN_PATH)))
			var res := EWAgentTools.inspect_save(raw_sv, args.has("verify"))
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"audit-contracts", "audit_contracts":
			var res := EWAgentTools.audit_contracts()
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		_:
			_emit_json({
				"ok": false,
				"error": "Unknown mode: " + mode,
				"supported_modes": [
					"schema", "list", "inspect", "step", "preview", "recommend", "replay",
					"verify-replay", "inspect-save", "audit-contracts",
					"campaign", "validate", "create", "patch", "delete", "export",
					"bench", "sweep", "session", "smoke", "repl"
				],
			})
			exit_code = 1

	quit(exit_code)


func _run_repl() -> void:
	while true:
		var chunk := OS.read_string_from_stdin(1048576)
		if chunk.is_empty():
			break
		var should_quit := false
		for line in chunk.split("\n"):
			var trimmed := line.strip_edges()
			if trimmed.is_empty():
				continue
			var parsed: Variant = JSON.parse_string(trimmed)
			if not (parsed is Dictionary):
				print(JSON.stringify({"ok": false, "error": "Invalid JSONL request object"}))
				continue
			var req: Dictionary = parsed
			var req_id: Variant = req.get("id", null)
			var op := String(req.get("op", "")).strip_edges().to_lower()
			if op == "quit" or op == "exit":
				var bye: Dictionary = {"ok": true, "bye": true}
				if req_id != null:
					bye["id"] = req_id
				print(JSON.stringify(bye))
				should_quit = true
				break
			var resp := EWAgentTools.dispatch_rpc(req)
			if req_id != null:
				resp["id"] = req_id
			print(JSON.stringify(resp))
		if should_quit:
			break


func _resolve_input(raw: String) -> String:
	if raw == "-":
		var lines: PackedStringArray = PackedStringArray()
		while true:
			var chunk := OS.read_string_from_stdin(1048576)
			if chunk.is_empty():
				break
			lines.append(chunk)
		return "\n".join(lines).strip_edges()
	if raw.begins_with("@") and raw.length() > 1:
		var fpath := raw.substr(1)
		if EWStorage.file_exists(fpath):
			return EWStorage.read_text_file(fpath)
	return raw


func _emit_json(obj: Dictionary) -> void:
	print(JSON.stringify(obj) if _compact_json else JSON.stringify(obj, "  "))
