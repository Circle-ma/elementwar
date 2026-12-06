extends SceneTree

## ELEMENT WARS v5 - Tier 5 Playability, Anti-Rube-Goldberg & Strict 6-Axis Anti-Monoculture Benchmark
## Evaluates all 4 Expedition stages (with Biomes, Waves & 2-Phase Boss) via EWBot.compare_policies().

func _init() -> void:
	EWStorage.install_scenario_loader()
	print("===================================================================")
	print("  ELEMENT WARS v5 — TIER 5 PLAYABILITY & 6-AXIS DIVERSITY BENCH")
	print("===================================================================")

	var all_pass := true
	var campaign_families: Dictionary = {}

	for sc_id in EWCampaign.STAGES:
		print("\n>>> SCENARIO: %s <<<" % sc_id)
		var st := EWScenarios.build(sc_id)
		var cmp := EWBot.compare_policies(st, 10)
		_print_report("Bot A (無腦直打流)", cmp["naive"])
		_print_report("Bot B (系統戰術流)", cmp["systemic"])
		var arg_ok: bool = bool(cmp["anti_rube_goldberg_pass"])
		var env_pct: float = float(cmp["env_damage_pct"])
		var dom_pct: float = float(cmp["dominant_pct"])
		var dom_fam: String = String(cmp["dominant_family"])
		if not arg_ok or env_pct < 65.0:
			all_pass = false
		var fams: Dictionary = cmp["systemic"]["reaction_families"]
		for fk in fams.keys():
			campaign_families[fk] = int(campaign_families.get(fk, 0)) + int(fams[fk])
		print("  [VERDICT] 反魯布·戈德堡驗證: %s | 環境槓桿佔比: %.1f%% (>=65%%) | 主軸 %s: %.1f%%" % [
			"PASS ✓" if arg_ok else "FAIL ✗", env_pct, dom_fam, dom_pct
		])

	var tot_c := 0
	var max_c := 0
	var max_fam := "NONE"
	for fk in campaign_families.keys():
		var v := int(campaign_families[fk])
		tot_c += v
		if v > max_c:
			max_c = v
			max_fam = String(fk)
	var camp_dom := (100.0 * float(max_c) / float(tot_c)) if tot_c > 0 else 0.0
	if camp_dom > 55.0 or campaign_families.size() < 5:
		all_pass = false

	print("\n-------------------------------------------------------------------")
	print("  [CAMPAIGN DIVERSITY] 活躍反應軸數: %d/6 (門檻>=5) | 分佈: %s | 最高佔比(%s): %.1f%% (嚴格門檻 <=55%%)" % [
		campaign_families.size(), str(campaign_families), max_fam, camp_dom
	])

	# Also benchmark a REAL 4-Stage Expedition Progression (starts Seq 9, 0 Relics, honest post-battle HP carry-over!)
	print("\n>>> REAL EXPEDITION PROGRESSION (Seq 9 -> 8 -> 7 -> 6, Honest Carry-Over & Adaptive Draft) <<<")
	var camp := EWCampaign.new()
	var exp_st := camp.start_new(0)
	var exp_drafts := [
		["LIGHTNING_PLATE", "hero_kael"],
		["CINDER_WICK", "hero_sol"],
		["GALVANIC_CHALICE", "hero_vela"],
	]
	var exp_wins := 0
	var relics_drafted := 0
	for s_idx in range(EWCampaign.STAGES.size()):
		var det := EWBot.run_match_detailed(exp_st, "SYSTEMIC", 10)
		var em: Dictionary = det["metrics"]
		var end_st: EWState = det["final_state"]
		if String(em["status"]) == "VICTORY":
			exp_wins += 1
		var draft_note := ""
		if s_idx < exp_drafts.size() and String(em["status"]) == "VICTORY":
			var rest_instead := int(em["hero_hp_left"]) <= 5
			var rid: String = "" if rest_instead else String(exp_drafts[s_idx][0])
			var hid: String = "" if rest_instead else String(exp_drafts[s_idx][1])
			if not rest_instead:
				relics_drafted += 1
			draft_note = " | Draft: " + ("REST(+3HP,+1Flux)" if rest_instead else "RELIC(" + rid + ", +2HP)")
			exp_st = camp.advance_after_victory(end_st, rid, hid)
		print("  Stage %d (%s, Seq %d): %-8s | %dR | HP %d | Flux %d | Fams %s%s" % [
			s_idx + 1, end_st.scenario_id, end_st.sequence_rank, String(em["status"]),
			int(em["rounds"]), int(em["hero_hp_left"]), int(em["flux_earned"]), str(em["reaction_families"]), draft_note
		])
	print("  [EXPEDITION VERDICT] Real Seq 9->6 Progression Wins: %d/4 | Relics Drafted: %d" % [exp_wins, relics_drafted])
	if exp_wins < 4 or relics_drafted < 1:
		all_pass = false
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
