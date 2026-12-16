extends SceneTree

## ELEMENT WARS v5 - Modular 4-Tier Headless Verification Orchestrator
## Supports targeted AI-agent workflows:
##   ./tools/ew_dev.sh test [--list] [--tier=<id>] [--filter=<substr>] [--fuzz-steps=<N>] [--json]

func _get_suites() -> Array[Dictionary]:
	return [
		{"id": "tier1_fsm", "title": "TIER 1: FSM 狀態機契約、負向拒絕與序列化", "cls": EWTestTier1},
		{"id": "tier2_mechanics", "title": "TIER 2A: v3回歸、對稱物質矩陣、高度、序列6/7、六封印物與遠征", "cls": EWTestTier2Mechanics},
		{"id": "tier2_regressions", "title": "TIER 2B: v5 第一性原理升級、對抗回歸與深層規則硬化", "cls": EWTestTier2Regressions},
		{"id": "tier3_scenarios", "title": "TIER 3 & 3.5: 六大招牌湧現劇本與新手學院 6 堂互動課", "cls": EWTestTier3Scenarios},
		{"id": "tier3_toolchain", "title": "TIER 3.6: Agent-Native 工具鏈、錯誤碼、Diff、會話與格式化驗證", "cls": EWTestTier3Toolchain},
		{"id": "tier3_hygiene", "title": "TIER 3.7: 查詢BFS、3D批處理與地形建構、主題與設定單元驗證", "cls": EWTestTier3Hygiene},
		{"id": "tier4_fuzz", "title": "TIER 4: 2,000 步全關卡確定性 Fuzz 與 18 條不變量壓測", "cls": EWTestTier4Fuzz},
	]


func _init() -> void:
	EWStorage.install_scenario_loader()
	var args := _parse_args(OS.get_cmdline_user_args())
	var json_mode := args.has("json")
	var tier_filter := String(args.get("tier", "")).to_lower()
	var name_filter := String(args.get("filter", "")).to_lower()
	var fuzz_steps := int(args.get("fuzz-steps", 2000))

	if args.has("list"):
		_emit_list(json_mode)
		quit(0)
		return

	var t := EWTestCtx.new()
	t.json_mode = json_mode
	var t0 := Time.get_ticks_msec()

	if not json_mode:
		print("==============================================================")
		print("  ELEMENT WARS v5 — 4-TIER VERIFICATION & 18-INVARIANT SUITE")
		print("==============================================================")

	var total_tests_run := 0
	for sdef in _get_suites():
		var sid: String = String(sdef["id"])
		var title: String = String(sdef["title"])
		var cls: Variant = sdef["cls"]
		if tier_filter != "" and not sid.contains(tier_filter):
			continue
		var all_tests: Array[String] = cls.get_test_names()
		var selected: Array[String] = []
		for tname in all_tests:
			if name_filter == "" or tname.to_lower().contains(name_filter) or sid.contains(name_filter):
				selected.append(tname)
		if selected.is_empty():
			continue

		var st0 := Time.get_ticks_msec()
		t.begin_section(sid, title)
		for tname in selected:
			t.current_test = tname
			total_tests_run += 1
			if sid == "tier4_fuzz" and tname == "test_fuzz_18_invariants":
				cls.call(tname, t, fuzz_steps)
			else:
				cls.call(tname, t)
		t.end_section(title, selected.size(), Time.get_ticks_msec() - st0)

	var total_ms := Time.get_ticks_msec() - t0
	var ok := t.failed == 0 and total_tests_run > 0

	if json_mode:
		print(JSON.stringify({
			"ok": ok,
			"tests_run": total_tests_run,
			"total_passed": t.passed,
			"total_failed": t.failed,
			"duration_ms": total_ms,
			"suites": t.suite_reports,
			"failures": t.failures,
		}, "  "))
	else:
		print("\n==============================================================")
		if total_tests_run == 0:
			print("  [FAIL] No tests matched filter (tier='%s', filter='%s')" % [tier_filter, name_filter])
		else:
			print("  TOTAL: %d PASSED, %d FAILED (%d tests in %d ms)" % [t.passed, t.failed, total_tests_run, total_ms])
		print("==============================================================")
	quit(0 if ok else 1)


func _emit_list(json_mode: bool) -> void:
	var out: Array = []
	for sdef in _get_suites():
		var cls: Variant = sdef["cls"]
		out.append({
			"suite": sdef["id"],
			"title": sdef["title"],
			"tests": cls.get_test_names(),
		})
	if json_mode:
		print(JSON.stringify({"ok": true, "suites": out}, "  "))
	else:
		for item in out:
			print("[%s] %s" % [item["suite"], item["title"]])
			for tn in item["tests"]:
				print("  - %s" % tn)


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
