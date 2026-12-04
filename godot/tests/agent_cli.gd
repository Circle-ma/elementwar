extends SceneTree

## ELEMENT WARS v5 - Headless AI Agent & Developer CLI
## Delegates all inspection, validation, replay, bench, and parameter-sweep logic to EWAgentTools.
##
## Usage:
##   ./tools/ew_dev.sh cli --mode=<mode> [flags]
##
## Modes:
##   schema   : Dump complete v5 JSON authoring schema (heroes, enemies, props, relics, skills, biomes, config)
##   list     : List all built-in scenarios, tutorial lessons, custom levels, and EWConfig specs
##   inspect  : --level=<id|path> [--config='<json>'] [--ascii] [--no-legal]
##   validate : --level=<path>
##   create   : --id=<level_id> --json='<json>'
##   export   : --level=<id|path> --out=<res://levels/foo.json>
##   replay   : --level=<id|path> --commands='<json_array>' [--config='<json>'] [--ascii]
##   bench    : --level=<id|path|all> [--config='<json>'] [--max_rounds=10]
##   sweep    : --level=<id|path> --param=<ew_config_key> --values=1,2,3,4 [--max_rounds=10]
##   smoke    : Run roundtrip serializer & schema smoke checks across all scenarios, tutorials, and custom levels


func _init() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var mode: String = args.get("mode", "schema")
	var exit_code := 0

	match mode:
		"schema":
			_emit_json(EWAgentTools.get_schema())
		"list":
			_emit_json(EWAgentTools.list_levels())
		"inspect":
			var res := EWAgentTools.inspect_level(
				String(args.get("level", "aqueduct_trial")),
				String(args.get("config", "{}")),
				not args.has("no-legal")
			)
			if not res["ok"]:
				_emit_json(res)
				exit_code = 1
			elif args.has("ascii"):
				print(String(res["ascii"]))
			else:
				_emit_json(res)
		"validate":
			var res := EWAgentTools.validate_level_file(String(args.get("level", "")))
			_emit_json(res)
			exit_code = 0 if res.get("valid", false) else 1
		"create":
			var res := EWAgentTools.create_level(String(args.get("id", "")), String(args.get("json", "")))
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		"export":
			var loaded := EWAgentTools.load_level(String(args.get("level", "aqueduct_trial")), String(args.get("config", "{}")))
			var out_path := String(args.get("out", ""))
			if not loaded["ok"]:
				_emit_json(loaded)
				exit_code = 1
			elif out_path.is_empty():
				_emit_json({"ok": false, "error": "Missing --out=<path>"})
				exit_code = 1
			else:
				var sv := EWSerializer.save_json(loaded["state"], out_path, false)
				_emit_json(sv)
				exit_code = 0 if sv.get("ok", false) else 1
		"replay":
			var cmds_raw: Variant = JSON.parse_string(String(args.get("commands", "[]")))
			if not (cmds_raw is Array):
				_emit_json({"ok": false, "error": "--commands must be a JSON array"})
				exit_code = 1
			else:
				var res := EWAgentTools.replay_commands(
					String(args.get("level", "puzzle_thunder_ice")),
					cmds_raw as Array,
					String(args.get("config", "{}"))
				)
				if not args.has("ascii"):
					res.erase("ascii")
				_emit_json(res)
				exit_code = 0 if res.get("ok", false) else 1
		"bench":
			var res := EWAgentTools.bench_level(
				String(args.get("level", "aqueduct_trial")),
				String(args.get("config", "{}")),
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
		"smoke":
			var res := EWAgentTools.run_smoke_check()
			_emit_json(res)
			exit_code = 0 if res.get("ok", false) else 1
		_:
			_emit_json({
				"ok": false,
				"error": "Unknown mode: " + mode,
				"supported_modes": ["schema", "list", "inspect", "validate", "create", "export", "replay", "bench", "sweep", "smoke"],
			})
			exit_code = 1

	quit(exit_code)


func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for tok in raw:
		if tok.begins_with("--"):
			var body := tok.substr(2)
			var eq := body.find("=")
			if eq >= 0:
				out[body.substr(0, eq)] = body.substr(eq + 1)
			elif not body.is_empty():
				out[body] = "true"
	return out


func _emit_json(obj: Dictionary) -> void:
	print(JSON.stringify(obj, "  "))
