extends SceneTree

## ELEMENT WARS v5 - Tier 5 Playability, Anti-Rube-Goldberg & Strict 6-Axis Anti-Monoculture Benchmark
## Evaluates all 4 Expedition stages (with Biomes, Waves & 2-Phase Boss) via EWBot.compare_policies().

func _init() -> void:
	EWStorage.install_scenario_loader()
	var json_mode := "--json" in OS.get_cmdline_user_args()
	if not json_mode:
		print("===================================================================")
		print("  ELEMENT WARS v5 — TIER 5 PLAYABILITY & 6-AXIS DIVERSITY BENCH")
		print("===================================================================")

	var bench := EWAgentTools.bench_level("all", "{}", 10)
	var all_pass: bool = bool(bench.get("all_pass", false))
	var stages_d: Dictionary = bench.get("stages", {}) as Dictionary

	if not json_mode:
		for sc_id in EWCampaign.STAGES:
			print("\n>>> SCENARIO: %s <<<" % sc_id)
			var cmp: Dictionary = stages_d[sc_id]
			_print_report("Bot A (無腦直打流)", cmp["naive"])
			_print_report("Bot B (系統戰術流)", cmp["systemic"])
			print("  [VERDICT] 反魯布·戈德堡驗證: %s | 環境槓桿佔比: %.1f%% (>=65%%) | 主軸 %s: %.1f%%" % [
				"PASS ✓" if bool(cmp["anti_rube_goldberg_pass"]) else "FAIL ✗",
				float(cmp["env_damage_pct"]), String(cmp["dominant_family"]), float(cmp["dominant_pct"])
			])
		print("\n-------------------------------------------------------------------")
		print("  [CAMPAIGN DIVERSITY] 活躍反應軸數: %d/6 (門檻>=5) | 分佈: %s | 最高佔比(%s): %.1f%% (嚴格門檻 <=55%%)" % [
			int(bench["active_axes"]), str(bench["reaction_families"]),
			String(bench["dominant_family"]), float(bench["dominant_pct"])
		])
		print("\n>>> REAL EXPEDITION PROGRESSION (Seq 9 -> 8 -> 7 -> 6, Honest Carry-Over & Adaptive Draft) <<<")

	# Single-source Expedition progression via EWAgentTools.simulate_campaign()
	var exp_rep := EWAgentTools.simulate_campaign("{}", "[]", 10, 0)
	var exp_wins: int = int(exp_rep.get("wins", 0))
	var relics_drafted: int = int(exp_rep.get("relics_drafted", 0))
	if exp_wins < 4 or relics_drafted < 1:
		all_pass = false

	if json_mode:
		print(JSON.stringify({
			"ok": all_pass,
			"benchmark": bench,
			"expedition": exp_rep,
		}, "  "))
	else:
		for st_row: Dictionary in (exp_rep.get("stages", []) as Array):
			var dt := String(st_row.get("draft_taken", "NONE"))
			var draft_note := ""
			if dt == "REST_AND_REFORGE":
				draft_note = " | Draft: REST(+3HP,+1Flux)"
			elif dt.begins_with("RELIC:"):
				draft_note = " | Draft: RELIC(%s, +2HP)" % dt.substr(6).split("->")[0]
			print("  Stage %d (%s, Seq %d): %-8s | %dR | HP %d | Flux %d | Fams %s%s" % [
				int(st_row["stage"]), String(st_row["scenario_id"]), int(st_row["sequence_rank"]),
				String(st_row["status"]), int(st_row["rounds"]), int(st_row["hero_hp_left"]),
				int(st_row["flux_earned"]), str(st_row["reaction_families"]), draft_note
			])
		print("  [EXPEDITION VERDICT] Real Seq 9->6 Progression Wins: %d/4 | Relics Drafted: %d" % [exp_wins, relics_drafted])
		print("===================================================================")
	quit(0 if all_pass else 1)


func _print_report(label: String, m: Dictionary) -> void:
	var tot: int = int(m["env_dmg"]) + int(m["raw_dmg"])
	var env_pct := (100.0 * float(m["env_dmg"]) / float(tot)) if tot > 0 else 0.0
	print("  [%s]" % label)
	print("    結果: %-8s (%s) | 回合: %d | 剩餘英雄總HP: %d | 剩餘敵數: %d" % [
		m["status"], m["reason"], m["rounds"], m["hero_hp_left"], m["enemies_left"]
	])
	print("    環境槓桿傷害: %d (%.1f%%) vs 直接傷害: %d | 地形殺: %d | 化解預告: %d | 反應: %d | 靈能: %d" % [
		m["env_dmg"], env_pct, m["raw_dmg"], m["pit_kills"], m["intents_cancelled"], m["reactions"], m["flux_earned"]
	])
	if not m["chains"].is_empty():
		print("    觸發湧現招式: %s" % ", ".join(m["chains"].slice(0, 8)))
