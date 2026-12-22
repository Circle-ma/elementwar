extends SceneTree

## ELEMENT WARS v5 - Multimodal Agent Visual Screenshot & UI Layout Telemetry Runner
## Captures real rendered PNG frames + emits pure-JSON UI bounding rects, board tile pixel map,
## and automated layout defect detection (overflow, zero-size visible controls, blank frame check).
##
## Usage via ./tools/ew_dev.sh snap:
##   ./tools/ew_dev.sh snap --level=aqueduct_trial --out=/tmp/shot.png
##   ./tools/ew_dev.sh snap --level=boss_furnace --size=1280x720 --pulse-preview --hover=3,4 --out=/tmp/boss.png
##   ./tools/ew_dev.sh snap --level=aqueduct_trial --headless-audit [--dump-state] [--with-legal]

var _started: bool = false


func _initialize() -> void:
	EWStorage.install_scenario_loader()
	call_deferred("_run")


func _run() -> void:
	if _started:
		return
	_started = true

	var args := EWAgentTools.parse_cli_args(OS.get_cmdline_user_args())
	var level := String(args.get("level", "aqueduct_trial"))
	var tutorial_id := String(args.get("tutorial", ""))
	var out_png := String(args.get("out", ""))
	var size_str := String(args.get("size", "1600x900"))
	var target_size := _parse_size(size_str)

	var ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if ps == null:
		print(JSON.stringify({"ok": false, "error": "Failed to load res://scenes/Main.tscn"}))
		quit(1)
		return

	var main: Control = ps.instantiate() as Control
	root.add_child(main)
	await process_frame
	await process_frame

	if DisplayServer.get_name() == "headless":
		main.set_anchors_preset(Control.PRESET_TOP_LEFT)
		main.size = target_size
	else:
		root.size = Vector2i(int(target_size.x), int(target_size.y))
		main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var tut_ui: TutorialUI = main.get("tutorial_ui") as TutorialUI
	if tut_ui != null and not args.has("welcome"):
		tut_ui.hide_welcome()

	if args.has("skin"):
		var sk_req := String(args["skin"]).to_lower()
		var sk_id := "schematic_2d" if (sk_req == "schematic" or sk_req == "schematic_2d") else "diorama_3d"
		var ew_set: EWSettings = main.get("settings") as EWSettings
		if ew_set != null:
			ew_set.board_skin = sk_id
			main.call("on_settings_changed")

	if tutorial_id != "":
		main.call("start_tutorial_lesson", tutorial_id)
	elif args.has("expedition"):
		main.call("start_expedition")
	else:
		var ok_load := bool(main.call("load_level_for_agent", level, String(args.get("config", "{}"))))
		if not ok_load:
			print(JSON.stringify({"ok": false, "error": "Failed to load level: " + level}))
			quit(1)
			return

	await process_frame

	# Optional command replay before snapshot (fail loudly on malformed or rejected commands)
	if args.has("commands"):
		var cmds_raw: Variant = JSON.parse_string(String(args["commands"]))
		if not (cmds_raw is Array):
			print(JSON.stringify({"ok": false, "error": "--commands must be a JSON array"}))
			quit(1)
			return
		var cmd_idx := 0
		for raw_c in (cmds_raw as Array):
			cmd_idx += 1
			if not (raw_c is Dictionary):
				print(JSON.stringify({"ok": false, "error": "Command %d must be a JSON object" % cmd_idx}))
				quit(1)
				return
			var norm := EWAgentTools.normalize_cmd(raw_c as Dictionary)
			var pre_st: EWState = main.get("state") as EWState
			var check_res := EWSim.simulate(pre_st, norm)
			if not bool(check_res.get("valid", false)):
				print(JSON.stringify({
					"ok": false,
					"error": "Snapshot command %d rejected: %s" % [cmd_idx, String(check_res.get("error", ""))],
					"error_code": String(check_res.get("error_code", "")),
				}))
				quit(1)
				return
			main.call("commit_command", norm)
			await process_frame

	# Optional UI modes / overlays
	if args.has("sandbox"):
		var btn_sb: Button = main.get("btn_sandbox") as Button
		if btn_sb != null:
			btn_sb.button_pressed = true
	if args.has("codex") and tut_ui != null:
		tut_ui.toggle_codex()
	if args.has("pulse-preview"):
		var btn_pp: Button = main.get("btn_pulse_preview") as Button
		if btn_pp != null:
			btn_pp.button_pressed = true
	if args.has("mode"):
		main.call("set_mode", String(args["mode"]).to_upper(), String(args.get("skill", "")).to_upper())
	if args.has("hover"):
		var hpos := _parse_coord(String(args["hover"]))
		if hpos.x >= 0:
			var bv: BoardView = main.get("board_view") as BoardView
			if bv != null:
				bv.hovered_tile = hpos
				main.call("on_tile_hovered", hpos)

	if args.has("welcome") and tut_ui != null:
		tut_ui.show_welcome()
		var af: EWAppFlow = main.get("app_flow") as EWAppFlow
		if af != null:
			af.set_screen(EWAppFlow.Screen.WELCOME)

	if args.has("draft"):
		var st_d: EWState = main.get("state") as EWState
		var camp: EWCampaign = main.get("campaign") as EWCampaign
		if st_d != null and camp != null:
			camp.start_new(1)
			st_d.game_status = "VICTORY"
			main.call("refresh_ui")

	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		for _sf in range(16):
			await RenderingServer.frame_post_draw

	var snap: Dictionary = main.call("get_agent_ui_snapshot")
	snap["display_driver"] = DisplayServer.get_name()
	snap["requested_size"] = [int(target_size.x), int(target_size.y)]
	var bv_snap: BoardView = main.get("board_view") as BoardView
	if bv_snap != null and bv_snap.visual_pack != null:
		snap["pack_id"] = bv_snap.visual_pack.pack_id
		snap["loaded_texture_count"] = bv_snap.visual_pack.get_loaded_count()
	if args.has("dump-state") or args.has("with-legal"):
		var st_dump: EWState = main.get("state") as EWState
		if st_dump != null:
			if args.has("dump-state"):
				snap["battle_state"] = EWSerializer.to_dict(st_dump, true)
				snap["ascii"] = EWSerializer.to_ascii(st_dump)
			if args.has("with-legal"):
				snap["legal_actions"] = EWAgentTools.list_legal_actions(st_dump)

	var exit_ok: bool = bool(snap.get("ok", false))
	if out_png != "":
		if DisplayServer.get_name() == "headless":
			snap["screenshot_saved"] = false
			snap["screenshot_note"] = "Headless dummy display cannot render pixels; omit --headless-audit to capture PNG."
		else:
			var tex := root.get_texture()
			var img: Image = tex.get_image() if tex != null else null
			if img == null or img.is_empty():
				snap["screenshot_saved"] = false
				snap["ok"] = false
				exit_ok = false
				snap["screenshot_error"] = "Viewport texture returned empty image"
			else:
				var abs_out := out_png
				if out_png.begins_with("res://") or out_png.begins_with("user://"):
					abs_out = ProjectSettings.globalize_path(out_png)
				DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
				var err := img.save_png(abs_out)
				var non_blank := _verify_non_blank(img)
				snap["screenshot_saved"] = (err == OK)
				snap["screenshot_path"] = abs_out
				snap["image_size"] = [img.get_width(), img.get_height()]
				snap["non_blank_verified"] = non_blank
				if err != OK or not non_blank:
					snap["ok"] = false
					exit_ok = false
					if not non_blank:
						(snap["defects"] as Array).append("Captured PNG appears blank/solid color")

	print(JSON.stringify(snap, "  "))
	main.queue_free()
	await process_frame
	quit(0 if exit_ok else 1)


func _verify_non_blank(img: Image) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return false
	var first := img.get_pixel(w / 4, h / 4)
	var distinct := 0
	for gy in range(1, 5):
		for gx in range(1, 5):
			var c := img.get_pixel(clampi(w * gx / 5, 0, w - 1), clampi(h * gy / 5, 0, h - 1))
			if not c.is_equal_approx(first):
				distinct += 1
				if distinct >= 3:
					return true
	return false


func _parse_size(raw: String) -> Vector2:
	var parts := raw.to_lower().split("x")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return Vector2(float(clampi(parts[0].to_int(), 800, 3840)), float(clampi(parts[1].to_int(), 600, 2160)))
	return Vector2(1600.0, 900.0)


func _parse_coord(raw: String) -> Vector2i:
	var parts := raw.split(",")
	if parts.size() == 2 and parts[0].strip_edges().is_valid_int() and parts[1].strip_edges().is_valid_int():
		return Vector2i(parts[0].strip_edges().to_int(), parts[1].strip_edges().to_int())
	return Vector2i(-1, -1)
