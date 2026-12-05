class_name EWTestCtx
extends RefCounted

## Shared headless test runner context with structured failure records,
## per-test timing, filtering, JSON reporting, and 18-invariant verification.

var passed: int = 0
var failed: int = 0
var section_passed: int = 0
var section_failed: int = 0
var json_mode: bool = false
var current_suite: String = ""
var current_test: String = ""
var failures: Array[Dictionary] = []
var suite_reports: Array[Dictionary] = []


func begin_section(suite_id: String, title: String) -> void:
	current_suite = suite_id
	section_passed = 0
	section_failed = 0
	if not json_mode:
		print("\n--- %s ---" % title)


func end_section(title: String, tests_run: int, duration_ms: int) -> void:
	suite_reports.append({
		"suite": current_suite,
		"title": title,
		"tests_run": tests_run,
		"passed": section_passed,
		"failed": section_failed,
		"duration_ms": duration_ms,
	})
	if not json_mode:
		print("  >> Section Result: %d passed, %d failed" % [section_passed, section_failed])


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		section_passed += 1
	else:
		failed += 1
		section_failed += 1
		failures.append({
			"suite": current_suite,
			"test": current_test,
			"message": msg,
		})
		if not json_mode:
			printerr("  [FAIL] ", msg)


func mk_st(w: int = 6, h: int = 5) -> EWState:
	var st := EWState.new()
	st.init_empty(w, h)
	return st


func add_intent(st: EWState, eid: String, kind: int, dir: int, dmg: int = 0, force: int = 0, rng: int = 1) -> EWState.EnemyIntent:
	var it := EWState.EnemyIntent.new()
	it.order = st.intents.size() + 1
	it.enemy_id = eid
	it.kind = kind
	it.dir = dir
	it.damage = dmg
	it.force = force
	it.range_tiles = rng
	st.intents.append(it)
	return it


func put_vapor(st: EWState, p: Vector2i, life: int = 3, spk: int = 0) -> void:
	var v := EWState.AirLayer.new()
	v.kind = EWTypes.AirKind.VAPOR
	v.lifespan = life
	v.spark = spk
	st.cell_at(p).air = v


func check_invariants(st: EWState, label: String) -> void:
	var grid_body_ids: Dictionary = {}
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			if c.surface != null:
				check(not (c.surface.substance == EWTypes.Substance.WATER and c.surface.phase == 1),
					"%s: Inv1 WATER(+1) illegal in surface at %s" % [label, Vector2i(x, y)])
				if EWState.is_sealed_surface(c.surface):
					check(not EWState.get_surface_traits(c.surface).has("CONDUCTIVE"),
						"%s: Inv3 Sealed ice reports CONDUCTIVE" % label)
			if c.air != null and c.air.kind == EWTypes.AirKind.SMOKE:
				check(c.air.spark == 0 and c.air.blight == 0,
					"%s: Inv2 SMOKE carries spark/blight at %s" % [label, Vector2i(x, y)])
			if c.terrain.kind == EWTypes.TerrainKind.WALL:
				check(c.air == null and c.surface == null and c.body_id == "",
					"%s: Inv18 WALL cell must be clean (air/surface/body_id) at %s" % [label, Vector2i(x, y)])
			elif c.terrain.kind == EWTypes.TerrainKind.PIT:
				check(c.surface == null and c.body_id == "",
					"%s: Inv18 PIT cell must not retain surface or body at %s" % [label, Vector2i(x, y)])
			if c.body_id != "":
				check(st.bodies.has(c.body_id), "%s: Inv4 orphan body_id %s" % [label, c.body_id])
				grid_body_ids[c.body_id] = Vector2i(x, y)

	check(st.flux >= 0 and st.flux <= st.config.max_flux, "%s: Inv6 flux OOB: %d" % [label, st.flux])
	check(st.beat in [EWTypes.Beat.TELEGRAPH, EWTypes.Beat.PLAYER, EWTypes.Beat.PULSE, EWTypes.Beat.ENEMY_EXEC],
		"%s: Inv11 invalid beat enum" % label)
	check(st.sequence_rank >= 5 and st.sequence_rank <= 9, "%s: Inv14 sequence_rank OOB: %d" % [label, st.sequence_rank])

	for tp: Vector2i in st.overwatch_traps.keys():
		check(st.in_bounds(tp), "%s: Inv13 trap OOB %s" % [label, tp])
		var tc := st.cell_at(tp)
		check(tc.terrain.kind != EWTypes.TerrainKind.WALL and tc.terrain.kind != EWTypes.TerrainKind.PIT,
			"%s: Inv13 trap inside WALL/PIT at %s" % [label, tp])
		var td: Dictionary = st.overwatch_traps[tp]
		check(int(td.get("ttl", 1)) >= 1, "%s: Inv16 trap TTL invalid at %s" % [label, tp])

	for sp in st.pending_spawns:
		check(st.in_bounds(sp.pos), "%s: Inv17 spawn portal OOB %s" % [label, sp.pos])
		check(sp.rounds_until >= 1 and EWTypes.ENEMIES.has(sp.archetype),
			"%s: Inv17 spawn portal invalid (%s, r=%d)" % [label, sp.archetype, sp.rounds_until])

	for bid in st.bodies.keys():
		var b: EWState.BodyEntity = st.bodies[bid]
		check(st.in_bounds(b.pos), "%s: Inv4 body %s OOB" % [label, bid])
		check(grid_body_ids.get(bid, Vector2i(-1, -1)) == b.pos, "%s: Inv4 grid/body mismatch %s" % [label, bid])
		check(st.cell_at(b.pos).terrain.kind != EWTypes.TerrainKind.WALL, "%s: Inv5 body %s inside WALL" % [label, bid])
		check(b.armor >= 0 and b.armor <= EWTypes.MAX_ARMOR, "%s: Inv6 armor OOB %s" % [label, bid])
		check(b.spark >= 0 and b.spark <= EWTypes.MAX_SPARK, "%s: Inv6 spark OOB %s" % [label, bid])
		check(b.blight >= 0 and b.blight <= EWTypes.MAX_BLIGHT, "%s: Inv6 blight OOB %s" % [label, bid])
		check(b.hp >= 0 and b.hp <= b.max_hp, "%s: Inv6 hp OOB %s" % [label, bid])
		check(b.catalysts_left >= 0, "%s: Inv6 negative catalysts on %s" % [label, bid])
		check(b.coating in [EWTypes.Coating.NONE, EWTypes.Coating.WET, EWTypes.Coating.OILED], "%s: Inv12 invalid coating on %s" % [label, bid])
		check(b.chilled_rounds >= 0, "%s: Inv12 negative chilled_rounds on %s" % [label, bid])
