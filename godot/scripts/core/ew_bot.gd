class_name EWBot
extends RefCounted

## ELEMENT WARS v5 - Tactical Bot & Honest 6-Axis Anti-Monoculture Playability Telemetry
## Shared by: Developer Sandbox UI, playability_bench.gd, and agent_cli.gd.

const ENVIRONMENTAL_SOURCES: Dictionary = {
	"OVERLOAD": true,
	"FLASHOVER": true,
	"OIL_FLARE": true,
	"BRITTLE_BURST": true,
	"COLLISION": true,
	"DROP_SLAM": true,
	"PIT_FALL": true,
	"PIT_KILL": true,
	"PULSE_BURN": true,
	"BLAZE": true,
	"BLAZE_FLARE": true,
	"BLIGHT_DOT": true,
	"SHARD_WAVE": true,
	"CLOUD_SPARK": true,
	"SPARK_JOLT": true,
	"SPAWN_BLOCK": true,
}

const REACTION_TO_FAMILY: Dictionary = {
	"OVERLOAD": "OVERLOAD",
	"CONDENSE_SPARK": "OVERLOAD",
	"SHARD_UNSEAL_SPARK": "OVERLOAD",
	"MAGNET_SNAP": "KINETIC_SLIDE",
	"DROP_SLAM": "KINETIC_SLIDE",
	"BRITTLE_BURST": "KINETIC_SLIDE",
	"PIT_KILL": "KINETIC_SLIDE",
	"FLASHOVER": "FLASHOVER_FIRE",
	"OIL_FLARE": "FLASHOVER_FIRE",
	"WIND_FIRE_KILL": "FLASHOVER_FIRE",
	"FREEZE": "FROST_WAX",
	"WAX_ROOT": "FROST_WAX",
	"THERMAL_SHOCK": "FROST_WAX",
	"CONDENSE_BLIGHT": "BLIGHT_CORRODE",
	"CORRODE_BREAK": "BLIGHT_CORRODE",
	"BLIGHT_WEAKEN": "BLIGHT_CORRODE",
	"BLIGHT_OVERDOSE": "BLIGHT_CORRODE",
	"FRIENDLY_FIRE": "HIJACK_CONTROL",
	"OVERWATCH_HIT": "HIJACK_CONTROL",
	"SPAWN_BLOCK": "HIJACK_CONTROL",
	"CHANNEL_BREAK": "HIJACK_CONTROL",
}


static func compare_policies(initial_state: EWState, max_rounds: int = 10) -> Dictionary:
	var naive := run_match(initial_state, "NAIVE", max_rounds)
	var strat := run_match(initial_state, "SYSTEMIC", max_rounds)
	var strat_better: bool = (
		(strat["status"] == "VICTORY" and naive["status"] != "VICTORY") or
		(strat["status"] == naive["status"] and (int(strat["hero_hp_left"]) > int(naive["hero_hp_left"]) or int(strat["rounds"]) < int(naive["rounds"])))
	)
	var tot: int = int(strat["env_dmg"]) + int(strat["raw_dmg"])
	var env_pct: float = (100.0 * float(strat["env_dmg"]) / float(tot)) if tot > 0 else 0.0
	return {
		"naive": naive,
		"systemic": strat,
		"anti_rube_goldberg_pass": strat_better,
		"env_damage_pct": snappedf(env_pct, 0.1),
		"dominant_family": strat["dominant_family"],
		"dominant_pct": strat["dominant_pct"],
		"distinct_families": strat["distinct_families"],
	}


static func run_match(initial_state: EWState, policy: String = "SYSTEMIC", max_rounds: int = 10) -> Dictionary:
	return run_match_detailed(initial_state, policy, max_rounds)["metrics"]


static func run_match_detailed(initial_state: EWState, policy: String = "SYSTEMIC", max_rounds: int = 10) -> Dictionary:
	var st := initial_state.clone()
	if st.intents.is_empty() and not st.get_enemies().is_empty():
		EWAI.generate_telegraphs(st)
	st.beat = EWTypes.Beat.PLAYER

	var metrics := {
		"policy": policy,
		"status": "PLAYING",
		"reason": "",
		"rounds": 0,
		"hero_hp_left": 0,
		"enemies_left": 0,
		"env_dmg": 0,
		"raw_dmg": 0,
		"pit_kills": 0,
		"reactions": 0,
		"flux_earned": 0,
		"intents_cancelled": 0,
		"chains": [],
		"reaction_families": {},
		"dominant_family": "NONE",
		"dominant_pct": 0.0,
		"distinct_families": 0,
	}

	while st.game_status == "PLAYING" and st.round <= max_rounds:
		# Free Tactical Prep Phase (SYSTEMIC only: Free Catalysts, Seq 7 Overwatch on Spawn Portals, Seq 6 Law Rewrite)
		if policy == "SYSTEMIC":
			st = _run_systemic_free_prep(st, metrics)

		for _pass in range(2):
			if st.game_status != "PLAYING":
				break
			var heroes := st.get_heroes()
			var acted_any := false
			for h in heroes:
				if st.game_status != "PLAYING" or not st.bodies.has(h.id):
					continue
				if h.acted_this_turn and h.moved_this_turn:
					continue
				var pair := pick_hero_turn(st, h.id, policy)
				var mv_cmd: Dictionary = pair["move"]
				var act_cmd: Dictionary = pair["action"]
				if not mv_cmd.is_empty():
					var rm := EWSim.simulate(st, mv_cmd)
					if rm["valid"]:
						_record_events(metrics, st, rm)
						st = rm["state"]
						acted_any = true
				if st.game_status == "PLAYING" and not act_cmd.is_empty():
					var ra := EWSim.simulate(st, act_cmd)
					if ra["valid"]:
						_record_events(metrics, st, ra)
						st = ra["state"]
						acted_any = true
			if not acted_any:
				break

		if st.game_status == "PLAYING" and policy == "SYSTEMIC":
			st = _run_systemic_overwatch(st, metrics)

		if st.game_status != "PLAYING":
			break
		var r_end := EWSim.simulate(st, {"type": "END_TURN"})
		if r_end["valid"]:
			_record_events(metrics, st, r_end)
			st = r_end["state"]
		else:
			break

	metrics["status"] = st.game_status
	metrics["reason"] = st.status_reason
	metrics["rounds"] = st.round
	var hp_sum := 0
	for h in st.get_heroes():
		hp_sum += h.hp
	metrics["hero_hp_left"] = hp_sum
	metrics["enemies_left"] = st.get_enemies().size()

	var fam_counts: Dictionary = metrics["reaction_families"]
	var fam_total := 0
	var dom_name := "NONE"
	var dom_cnt := 0
	for fk in fam_counts.keys():
		var cnt: int = int(fam_counts[fk])
		fam_total += cnt
		if cnt > dom_cnt:
			dom_cnt = cnt
			dom_name = String(fk)
	metrics["distinct_families"] = fam_counts.size()
	metrics["dominant_family"] = dom_name
	metrics["dominant_pct"] = snappedf((100.0 * float(dom_cnt) / float(fam_total)) if fam_total > 0 else 0.0, 0.1)
	return {"metrics": metrics, "final_state": st}


static func _run_systemic_free_prep(st: EWState, metrics: Dictionary) -> EWState:
	# 1. Sequence 6 Law Rewrite (BRITTLE on Boss/high-HP enemy within range 4)
	if st.sequence_rank <= 6 and not st.law_rewrite_used and st.flux >= 1:
		for h in st.get_heroes():
			var valid_br := EWQueries.get_law_rewrite_valid_targets(st, EWTypes.LawKind.BRITTLE, h.id)
			for p in valid_br:
				var tb := st.body_at(p)
				if tb != null and tb.faction == EWTypes.Faction.ENEMY and tb.hp >= 6 and tb.brittle_rounds == 0:
					var rl := EWSim.simulate(st, {"type": "REWRITE_LAW", "law_kind": EWTypes.LawKind.BRITTLE, "target": p, "body_id": h.id})
					if rl["valid"]:
						_record_events(metrics, st, rl)
						st = rl["state"]
						break
			if st.law_rewrite_used:
				break

	# 2. Quick-Prep Catalysts (0 Action, 1 Flux: only spend Flux when creating strong immediate tactical leverage!)
	for h in st.get_heroes():
		if st.game_status != "PLAYING" or st.flux < 1 or not st.bodies.has(h.id):
			continue
		var hb: EWState.BodyEntity = st.bodies[h.id]
		if hb.catalysts_left <= 0 or hb.catalyst_used_this_turn or hb.frozen or hb.stunned:
			continue
		var cat_id := ""
		for s in hb.skills:
			if EWTypes.SKILLS[s]["is_catalyst"]:
				cat_id = s
				break
		if cat_id == "":
			continue
		var best_cmd: Dictionary = {}
		var best_sc := 18.0
		var tgts := EWQueries.get_skill_valid_targets(st, hb.id, cat_id)
		for tp in tgts:
			var tb := st.body_at(tp)
			var is_sp := st.find_pending_spawn_at(tp) != null
			if cat_id == "IRON_SPIKE":
				var should_block_sp := st.max_rounds > 0 or not st.get_enemies().is_empty()
				if should_block_sp and is_sp and tb == null and st.flux >= 2:
					best_cmd = {"type": "SKILL", "body_id": hb.id, "skill_id": cat_id, "target": tp, "dir": EWTypes.Dir.E}
					best_sc = 32.0
					break
				continue
			if tb == null or tb.faction != EWTypes.Faction.ENEMY:
				continue
			var cmd := {"type": "SKILL", "body_id": hb.id, "skill_id": cat_id, "target": tp, "dir": EWTypes.Dir.E}
			var r := EWSim.simulate(st, cmd)
			if r["valid"]:
				var sc := _evaluate_tactical_delta(st, r["state"], r)
				if sc > best_sc:
					best_sc = sc
					best_cmd = cmd
		if not best_cmd.is_empty():
			var rc := EWSim.simulate(st, best_cmd)
			if rc["valid"]:
				_record_events(metrics, st, rc)
				st = rc["state"]
	return st


static func _run_systemic_overwatch(st: EWState, metrics: Dictionary) -> EWState:
	if st.sequence_rank > 7 or st.overwatch_used_this_turn or st.flux < 1:
		return st
	# High-value Overwatch placements: (1) Empty Spawn Portal! (2) Enemy CHARGE path!
	for h in st.get_heroes():
		if not st.bodies.has(h.id) or h.frozen or h.stunned:
			continue
		var valid := EWQueries.get_overwatch_valid_targets(st, h.id)
		for sp in st.pending_spawns:
			if valid.has(sp.pos) and st.body_at(sp.pos) == null:
				var ro := EWSim.simulate(st, {"type": "OVERWATCH", "body_id": h.id, "target": sp.pos})
				if ro["valid"]:
					_record_events(metrics, st, ro)
					return ro["state"]
		for it in st.intents:
			if it.kind == EWTypes.IntentKind.CHARGE and not it.cancelled:
				var pv := EWQueries.compute_intent_preview(st, it)
				if pv["active"]:
					for tp: Vector2i in pv["tiles"]:
						if valid.has(tp):
							var ro2 := EWSim.simulate(st, {"type": "OVERWATCH", "body_id": h.id, "target": tp})
							if ro2["valid"]:
								_record_events(metrics, st, ro2)
								return ro2["state"]
	return st


static func pick_hero_turn(st: EWState, hero_id: String, policy: String) -> Dictionary:
	var h: EWState.BodyEntity = st.bodies[hero_id]
	var move_options: Array[Dictionary] = [{}]
	if not h.moved_this_turn:
		var reach := EWQueries.get_reachable_tiles(st, hero_id)
		var rkeys := reach.keys()
		rkeys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return _dist_to_nearest_enemy(st, a) < _dist_to_nearest_enemy(st, b)
		)
		for i in range(mini(5, rkeys.size())):
			move_options.append({"type": "MOVE", "body_id": hero_id, "target": rkeys[i]})

	if policy == "NAIVE":
		var mv: Dictionary = move_options[1] if move_options.size() > 1 else {}
		var st_m := st
		if not mv.is_empty():
			var rm := EWSim.simulate(st, mv)
			if rm["valid"]:
				st_m = rm["state"]
		if not st_m.bodies.has(hero_id) or st_m.bodies[hero_id].acted_this_turn:
			return {"move": mv, "action": {}}
		var hm: EWState.BodyEntity = st_m.bodies[hero_id]
		var skills: Array[String] = ["SHOVE"]
		for s in hm.skills:
			if not EWTypes.SKILLS[s]["is_catalyst"]:
				skills.append(s)
		for sid in skills:
			var tgts := EWQueries.get_skill_valid_targets(st_m, hero_id, sid)
			for tp in tgts:
				var tb := st_m.body_at(tp)
				if tb != null and tb.faction == EWTypes.Faction.ENEMY:
					return {
						"move": mv,
						"action": {"type": "SKILL", "body_id": hero_id, "skill_id": sid, "target": tp, "dir": EWTypes.Dir.E, "empowered": false}
					}
		return {"move": mv, "action": {}}

	var best_score := -999999.0
	var best_mv: Dictionary = {}
	var best_act: Dictionary = {}

	for mv in move_options:
		var st_m := st
		if not mv.is_empty():
			var rm := EWSim.simulate(st, mv)
			if not rm["valid"]:
				continue
			st_m = rm["state"]
		if not st_m.bodies.has(hero_id):
			continue

		var hm: EWState.BodyEntity = st_m.bodies[hero_id]
		var act_cands: Array[Dictionary] = [{}]
		if not hm.acted_this_turn:
			var pool: Array[String] = ["SHOVE"]
			for s in hm.skills:
				if not EWTypes.SKILLS[s]["is_catalyst"]:
					pool.append(s)
			for sid in pool:
				var sk: Dictionary = EWTypes.SKILLS[sid]
				var tgts := EWQueries.get_skill_valid_targets(st_m, hero_id, sid)
				for tp in tgts:
					var cell := st_m.cell_at(tp)
					var tb := st_m.body_at(tp)
					if tb == null and cell.surface == null and cell.air == null:
						continue
					var dirs := [EWTypes.Dir.E]
					if sid == "RAIL_IMPULSE" and tb != null and EWState.is_magnetized(tb):
						var toward := EWTypes.vec_to_dir(hm.pos - tp)
						dirs = [toward, EWTypes.opposite_dir(toward)]
					elif sid == "GALE_SHIFT":
						dirs = [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]
					for d in dirs:
						act_cands.append({"type": "SKILL", "body_id": hero_id, "skill_id": sid, "target": tp, "dir": d, "empowered": false})
						if sk["can_empower"] and st_m.sequence_rank <= 8 and st_m.flux >= 1:
							if sid in ["VITRIOL_VIAL", "CINDER_SURGE", "RIME_SNAP"]:
								for ed in [EWTypes.Dir.N, EWTypes.Dir.E]:
									act_cands.append({"type": "SKILL", "body_id": hero_id, "skill_id": sid, "target": tp, "dir": ed, "empowered": true})
							else:
								act_cands.append({"type": "SKILL", "body_id": hero_id, "skill_id": sid, "target": tp, "dir": d, "empowered": true})

		for ac in act_cands:
			var after_st := st_m
			var res: Dictionary = {"events": [], "flux_earned": 0, "chain_name": "", "major_tags": {}}
			if not ac.is_empty():
				res = EWSim.simulate(st_m, ac)
				if not res["valid"]:
					continue
				after_st = res["state"]
			var sc := _evaluate_tactical_delta(st, after_st, res)
			if sc > best_score:
				best_score = sc
				best_mv = mv
				best_act = ac

	return {"move": best_mv, "action": best_act}


static func _evaluate_tactical_delta(before: EWState, after: EWState, res: Dictionary) -> float:
	if after.game_status == "VICTORY":
		return 100000.0
	if after.game_status == "DEFEAT":
		return -100000.0

	var score := 0.0
	for bid in before.bodies.keys():
		var ob: EWState.BodyEntity = before.bodies[bid]
		var nb: EWState.BodyEntity = after.bodies.get(bid, null)
		if ob.faction == EWTypes.Faction.ENEMY:
			if nb == null:
				score += 95.0
			else:
				score += float(ob.hp - nb.hp) * 26.0
				score += float(ob.armor - nb.armor) * 18.0
				if nb.stunned and not ob.stunned: score += 32.0
				if nb.frozen and not ob.frozen: score += 36.0
				if nb.rooted and not ob.rooted: score += 34.0
				if nb.staggered and not ob.staggered: score += 45.0
				if nb.brittle_rounds > ob.brittle_rounds: score += 16.0
				if nb.burning_rounds > ob.burning_rounds: score += 15.0
				if EWState.is_magnetized(nb) and not EWState.is_magnetized(ob): score += 14.0
				if nb.blight > ob.blight: score += 14.0
				if EWState.get_effective_coating(nb) != EWTypes.Coating.NONE and EWState.get_effective_coating(ob) == EWTypes.Coating.NONE:
					score += 8.0
		elif ob.faction == EWTypes.Faction.HERO:
			if nb == null:
				score -= 200.0
			else:
				score -= float(ob.hp - nb.hp) * 32.0
		elif ob.is_objective:
			if nb == null:
				score -= 500.0
			else:
				score -= float(ob.hp - nb.hp) * 60.0
				score -= float(ob.armor - nb.armor) * 45.0
				if nb.brittle_rounds > ob.brittle_rounds: score -= 40.0

	for it in before.intents:
		var pb := EWQueries.compute_intent_preview(before, it)
		var pa := EWQueries.compute_intent_preview(after, it)
		if pb["active"] and not pa["active"]:
			score += 55.0
		elif pa["active"]:
			for tp in pa["tiles"]:
				var tb := after.body_at(tp)
				if tb != null:
					if tb.is_objective: score -= 45.0
					elif tb.faction == EWTypes.Faction.HERO: score -= 22.0
					elif tb.faction == EWTypes.Faction.ENEMY: score += 35.0

	score += float(res.get("flux_earned", 0)) * 16.0
	if res.get("chain_name", "") != "":
		score += 12.0

	var want_spawn_block := after.max_rounds > 0 or not after.get_enemies().is_empty()
	for sp in after.pending_spawns:
		if after.in_bounds(sp.pos):
			if after.cell_at(sp.pos).terrain.kind == EWTypes.TerrainKind.PIT and before.cell_at(sp.pos).terrain.kind != EWTypes.TerrainKind.PIT:
				score += 55.0
			elif after.body_at(sp.pos) != null and before.body_at(sp.pos) == null:
				var blk := after.body_at(sp.pos)
				if want_spawn_block:
					score += 36.0 if blk.faction == EWTypes.Faction.ENEMY else (24.0 if blk.faction == EWTypes.Faction.PROP else 14.0)
				else:
					score -= 18.0

	for h in after.get_heroes():
		var c := after.cell_at(h.pos)
		if (c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 1) or c.terrain.burning_fuel > 0:
			score -= 25.0
	return score


static func _dist_to_nearest_enemy(st: EWState, p: Vector2i) -> int:
	var best := 99
	for e in st.get_enemies():
		best = mini(best, EWTypes.manhattan(p, e.pos))
	return best


static func _record_events(metrics: Dictionary, before: EWState, res: Dictionary) -> void:
	metrics["flux_earned"] += res.get("flux_earned", 0)
	if res.get("chain_name", "") != "":
		metrics["chains"].append(res["chain_name"])
	var tags: Dictionary = res.get("major_tags", {})
	metrics["reactions"] += tags.size()

	var fams: Dictionary = metrics["reaction_families"]
	for tkey in tags.keys():
		var fam: String = String(REACTION_TO_FAMILY.get(String(tkey), ""))
		if fam != "":
			fams[fam] = int(fams.get(fam, 0)) + 1

	for ev in res.get("events", []):
		var et: String = ev.get("type", "")
		if et == "DAMAGE":
			var bid: String = ev.get("body_id", "")
			if before.bodies.has(bid) and before.bodies[bid].faction == EWTypes.Faction.ENEMY:
				var amt: int = ev.get("amount", 0)
				var src: String = ev.get("source", "")
				if ENVIRONMENTAL_SOURCES.has(src):
					metrics["env_dmg"] += amt
				else:
					metrics["raw_dmg"] += amt
				if src == "PULSE_BURN":
					fams["FLASHOVER_FIRE"] = int(fams.get("FLASHOVER_FIRE", 0)) + 1
				elif src == "BLIGHT_DOT":
					fams["BLIGHT_CORRODE"] = int(fams.get("BLIGHT_CORRODE", 0)) + 1
		elif et == "PIT_KILL":
			metrics["pit_kills"] += 1
			metrics["env_dmg"] += 5

	var after: EWState = res["state"]
	for it in before.intents:
		var pb := EWQueries.compute_intent_preview(before, it)
		var pa := EWQueries.compute_intent_preview(after, it)
		if pb["active"] and not pa["active"]:
			metrics["intents_cancelled"] += 1


static func recommend_actions(st: EWState, top_k: int = 5) -> Array[Dictionary]:
	## Tactical Oracle for AI Agents: ranks immediate single-step legal actions with projected score,
	## chain callouts, flux delta, kills, and compact state diff.
	if st == null or st.game_status != "PLAYING":
		return []
	if st.beat == EWTypes.Beat.PULSE:
		return [{"rank": 1, "cmd": {"type": "ENEMY_EXEC"}, "score": 0.0, "chain_name": "", "flux_earned": 0, "major_tags": [], "diff": {}}]
	if st.beat == EWTypes.Beat.ENEMY_EXEC:
		return [{"rank": 1, "cmd": {"type": "ADVANCE_ROUND"}, "score": 0.0, "chain_name": "", "flux_earned": 0, "major_tags": [], "diff": {}}]

	var candidates: Array[Dictionary] = []
	for h in st.get_heroes():
		if h.frozen or h.stunned:
			continue
		if not h.moved_this_turn:
			var reach := EWQueries.get_reachable_tiles(st, h.id)
			var rkeys := reach.keys()
			rkeys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return _dist_to_nearest_enemy(st, a) < _dist_to_nearest_enemy(st, b)
			)
			for i in range(mini(4, rkeys.size())):
				candidates.append({"type": "MOVE", "body_id": h.id, "target": rkeys[i]})

		var pool: Array[String] = ["SHOVE"]
		for s in h.skills:
			pool.append(s)
		for sid in pool:
			var sk: Dictionary = EWTypes.SKILLS[sid]
			var is_cat: bool = bool(sk["is_catalyst"])
			if is_cat and (h.catalysts_left <= 0 or h.catalyst_used_this_turn or st.flux < 1):
				continue
			if not is_cat and h.acted_this_turn:
				continue
			for tp in EWQueries.get_skill_valid_targets(st, h.id, sid):
				var cell := st.cell_at(tp)
				var tb := st.body_at(tp)
				var is_sp := st.find_pending_spawn_at(tp) != null
				if not is_cat and tb == null and cell.surface == null and cell.air == null and not is_sp:
					continue
				if is_cat and sid == "IRON_SPIKE" and not is_sp:
					continue
				if is_cat and sid != "IRON_SPIKE" and tb == null and cell.surface == null and cell.air == null:
					continue
				var dirs := [EWTypes.Dir.E]
				if sid == "RAIL_IMPULSE" and tb != null and EWState.is_magnetized(tb):
					var toward := EWTypes.vec_to_dir(h.pos - tp)
					dirs = [toward, EWTypes.opposite_dir(toward)]
				elif sid == "GALE_SHIFT":
					dirs = [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]
				elif is_cat and sid in ["WATER_FLASK", "OIL_CASK"]:
					dirs = [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]
				for d in dirs:
					candidates.append({"type": "SKILL", "body_id": h.id, "skill_id": sid, "target": tp, "dir": d, "empowered": false})
					if not is_cat and bool(sk["can_empower"]) and st.sequence_rank <= 8 and st.flux >= 1:
						if sid in ["VITRIOL_VIAL", "CINDER_SURGE", "RIME_SNAP"]:
							for ed in [EWTypes.Dir.N, EWTypes.Dir.E]:
								candidates.append({"type": "SKILL", "body_id": h.id, "skill_id": sid, "target": tp, "dir": ed, "empowered": true})
						else:
							candidates.append({"type": "SKILL", "body_id": h.id, "skill_id": sid, "target": tp, "dir": d, "empowered": true})

		if st.sequence_rank <= 7 and not st.overwatch_used_this_turn and st.flux >= 1:
			var ow_valid := EWQueries.get_overwatch_valid_targets(st, h.id)
			for sp in st.pending_spawns:
				if ow_valid.has(sp.pos):
					candidates.append({"type": "OVERWATCH", "body_id": h.id, "target": sp.pos})
			for it in st.intents:
				if it.kind == EWTypes.IntentKind.CHARGE and not it.cancelled:
					var pv := EWQueries.compute_intent_preview(st, it)
					if pv["active"]:
						for tp: Vector2i in pv["tiles"]:
							if ow_valid.has(tp):
								candidates.append({"type": "OVERWATCH", "body_id": h.id, "target": tp})

		if EWState.has_relic_hook(h, "FREE_FLIP_WIND") and not h.free_wind_used:
			candidates.append({"type": "FLIP_WIND", "body_id": h.id})

	if st.sequence_rank <= 6 and not st.law_rewrite_used and st.flux >= 1:
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			for tp in EWQueries.get_law_rewrite_valid_targets(st, lk):
				var tb := st.body_at(tp)
				if lk == EWTypes.LawKind.CONDUCTIVE or (tb != null and tb.faction == EWTypes.Faction.ENEMY):
					candidates.append({"type": "REWRITE_LAW", "law_kind": lk, "target": tp})

	candidates.append({"type": "END_TURN"})

	var scored: Array[Dictionary] = []
	var seen_sigs: Dictionary = {}
	for cmd in candidates:
		var sig := JSON.stringify(EWSerializer.serialize_cmd(cmd))
		if seen_sigs.has(sig):
			continue
		seen_sigs[sig] = true
		var res := EWSim.simulate(st, cmd)
		if not res["valid"]:
			continue
		var after_st: EWState = res["state"]
		var sc := _evaluate_tactical_delta(st, after_st, res)
		if String(cmd.get("type", "")) == "OVERWATCH":
			sc += 28.0
		elif String(cmd.get("type", "")) == "REWRITE_LAW" and int(cmd.get("law_kind", 0)) == EWTypes.LawKind.BRITTLE:
			sc += 22.0
		elif String(cmd.get("type", "")) == "END_TURN":
			sc -= 5.0
		var diff := EWSerializer.compute_state_diff(st, after_st)
		var tag_keys: Array[String] = []
		for tk in (res["major_tags"] as Dictionary).keys():
			tag_keys.append(String(tk))
		tag_keys.sort()
		scored.append({
			"cmd": EWSerializer.serialize_cmd(cmd),
			"score": snappedf(sc, 0.1),
			"chain_name": String(res["chain_name"]),
			"flux_earned": int(res["flux_earned"]),
			"major_tags": tag_keys,
			"kills": (diff["bodies_killed"] as Array).size(),
			"intents_cancelled": (diff["intents_cancelled"] as Array).size(),
			"diff": diff,
		})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a["score"]) != float(b["score"]):
			return float(a["score"]) > float(b["score"])
		return JSON.stringify(a["cmd"]) < JSON.stringify(b["cmd"])
	)

	var out: Array[Dictionary] = []
	for i in range(mini(maxi(1, top_k), scored.size())):
		var item := scored[i]
		item["rank"] = i + 1
		out.append(item)
	return out
