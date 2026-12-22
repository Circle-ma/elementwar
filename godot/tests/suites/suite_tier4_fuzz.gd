class_name EWTestTier4Fuzz
extends RefCounted

## Tier 4: 2,000-Step Multi-Scenario Deterministic Fuzz & 18 Invariants


static func get_test_names() -> Array[String]:
	return [
		"test_fuzz_18_invariants",
	]


static func test_fuzz_18_invariants(t: EWTestCtx, steps: int = 2000) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	var scenarios: Array[String] = []
	for sc in EWScenarios.get_scenario_list():
		scenarios.append(sc["id"])
	var st := EWScenarios.build(scenarios[0])

	for i in range(steps):
		if st.game_status != "PLAYING" or i % 70 == 0:
			st = EWScenarios.build(scenarios[(i / 70) % scenarios.size()])

		var heroes := st.get_heroes()
		if heroes.is_empty():
			st = EWScenarios.build(scenarios[0])
			continue

		var cmd: Dictionary
		var roll := rng.randf()
		var h: EWState.BodyEntity = heroes[rng.randi() % heroes.size()]
		if roll < 0.20 and not h.moved_this_turn:
			var reach := EWQueries.get_reachable_tiles(st, h.id)
			var keys := reach.keys()
			cmd = {"type": "MOVE", "body_id": h.id, "target": keys[rng.randi() % keys.size()]} if not keys.is_empty() else {"type": "END_TURN"}
		elif roll < 0.28 and st.flux >= 1:
			var d := rng.randi() % 4
			cmd = {"type": "FLUX_SHIFT", "body_id": h.id, "target": h.pos + EWTypes.dir_vec(d)}
		elif roll < 0.31 and EWRelics.can_free_flip_wind(h):
			cmd = {"type": "FLIP_WIND", "body_id": h.id}
		elif roll < 0.34 and st.sequence_rank <= 7 and st.flux >= 1 and not h.acted_this_turn:
			var ows := EWQueries.get_overwatch_valid_targets(st, h.id)
			cmd = {"type": "OVERWATCH", "body_id": h.id, "target": ows[rng.randi() % ows.size()]} if not ows.is_empty() else {"type": "END_TURN"}
		elif roll < 0.39 and st.sequence_rank <= 6 and st.flux >= 1 and not st.law_rewrite_used:
			var lk := rng.randi() % 3
			var lws := EWQueries.get_law_rewrite_valid_targets(st, lk)
			cmd = {"type": "REWRITE_LAW", "law_kind": lk, "target": lws[rng.randi() % lws.size()]} if not lws.is_empty() else {"type": "END_TURN"}
		elif roll < 0.82 and not h.acted_this_turn:
			var sk_pool: Array[String] = h.skills.duplicate()
			sk_pool.append("SHOVE")
			var sk_id: String = sk_pool[rng.randi() % sk_pool.size()]
			var tgts := EWQueries.get_skill_valid_targets(st, h.id, sk_id)
			if not tgts.is_empty():
				cmd = {
					"type": "SKILL",
					"body_id": h.id,
					"skill_id": sk_id,
					"target": tgts[rng.randi() % tgts.size()],
					"dir": rng.randi() % 4,
					"empowered": (st.sequence_rank <= 8 and st.flux >= 1 and rng.randf() < 0.35),
				}
			else:
				cmd = {"type": "END_TURN"}
		else:
			cmd = {"type": "END_TURN"}

		var pre_hash := st.compute_hash()
		var res1 := EWSim.simulate(st, cmd)
		if i % 30 == 0:
			t.check(st.compute_hash() == pre_hash, "Fuzz#%d: Inv8 input state mutated!" % i)
			var res2 := EWSim.simulate(st, cmd)
			t.check(res1["state"].compute_hash() == res2["state"].compute_hash(), "Fuzz#%d: Inv8 Determinism mismatch!" % i)

		if res1["valid"]:
			if cmd["type"] == "END_TURN" and st.beat == EWTypes.Beat.PLAYER:
				var rp := EWSim.simulate(st, {"type": "WORLD_PULSE"})
				if rp["valid"] and rp["state"].game_status == "PLAYING":
					var re := EWSim.simulate(rp["state"], {"type": "ENEMY_EXEC"})
					if re["valid"]:
						for b: EWState.BodyEntity in re["state"].bodies.values():
							var root_leak := b.rooted and b.faction != EWTypes.Faction.ENEMY
							var chill_leak := b.chilled_rounds > 0 and b.faction != EWTypes.Faction.ENEMY
							t.check(not b.frozen and not b.stunned and not root_leak and not chill_leak,
								"Fuzz#%d: Inv9 Frozen/Stunned/Hero-Rooted/Hero-Chilled leaked past Beat 4 ENEMY_EXEC!" % i)
			st = res1["state"]
			if cmd["type"] == "END_TURN" and st.game_status == "PLAYING":
				for b2: EWState.BodyEntity in st.bodies.values():
					var leaked := b2.rooted and not (b2.faction == EWTypes.Faction.ENEMY and b2.chilled_rounds > 0)
					t.check(not leaked, "Fuzz#%d: Inv9 Stale Rooted leaked past Beat 1!" % i)
			t.check_invariants(st, "Fuzz#%d" % i)
