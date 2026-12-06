class_name EWQueries
extends RefCounted

## ELEMENT WARS v5 - Pure Read-Only Simulation Queries
## Pathfinding (elevation climb cost + relic move delta), high-ground range, LOS, BFS networks, & intent geometry.


static func get_body_move_budget(b: EWState.BodyEntity) -> int:
	if b.frozen or b.stunned or b.rooted:
		return 0
	var mp: int = b.move_points + EWState.get_relic_move_delta(b)
	if b.chilled_rounds > 0:
		mp -= 2
	return maxi(1, mp)


static func get_reachable_tiles(state: EWState, body_id: String) -> Dictionary:
	var result: Dictionary = {}
	if not state.bodies.has(body_id):
		return result
	var b: EWState.BodyEntity = state.bodies[body_id]
	var max_mp := get_body_move_budget(b)
	if max_mp <= 0:
		return result

	var best_cost: Dictionary = {b.pos: 0}
	var parent: Dictionary = {}
	var queue: Array[Vector2i] = [b.pos]

	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var cur_cost: int = best_cost[cur]
		var cur_elev: int = state.cell_at(cur).terrain.elevation
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var nxt: Vector2i = cur + EWTypes.dir_vec(d)
			if not state.in_bounds(nxt):
				continue
			var cell := state.cell_at(nxt)
			if cell.terrain.kind == EWTypes.TerrainKind.WALL or cell.terrain.kind == EWTypes.TerrainKind.PIT:
				continue
			if cell.body_id != "" and cell.body_id != body_id:
				continue
			var step_cost := 1
			if cell.terrain.elevation > cur_elev:
				step_cost += 1
			var s_traits := EWState.get_surface_traits(cell.surface)
			if s_traits.has("STICKY"):
				step_cost += 1
			var next_cost := cur_cost + step_cost
			if next_cost > max_mp:
				continue
			if not best_cost.has(nxt) or next_cost < best_cost[nxt]:
				best_cost[nxt] = next_cost
				parent[nxt] = cur
				queue.append(nxt)

	for tile in best_cost.keys():
		if tile == b.pos:
			continue
		var path: Array[Vector2i] = []
		var curr: Vector2i = tile
		while curr != b.pos:
			path.push_front(curr)
			curr = parent[curr]
		result[tile] = path
	return result


static func has_los(state: EWState, from: Vector2i, to: Vector2i, check_obscure: bool) -> bool:
	if from == to:
		return true
	var dist := EWTypes.manhattan(from, to)
	if check_obscure and dist > 1:
		if state.tile_is_obscured(from) or state.tile_is_obscured(to):
			return false

	var x0 := from.x
	var y0 := from.y
	var x1 := to.x
	var y1 := to.y
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy

	while true:
		if not (x0 == from.x and y0 == from.y) and not (x0 == to.x and y0 == to.y):
			var p := Vector2i(x0, y0)
			if not state.in_bounds(p):
				return false
			if state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
				return false
			if check_obscure and state.tile_is_obscured(p):
				return false
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return true


static func get_effective_range(state: EWState, caster: EWState.BodyEntity, base_range: int) -> int:
	if base_range >= 2 and state.in_bounds(caster.pos):
		if state.cell_at(caster.pos).terrain.elevation >= 2:
			return base_range + 1
	return base_range


static func get_sniper_range(state: EWState, pos: Vector2i) -> int:
	var sdef: Dictionary = EWTypes.ENEMIES.get("SNIPER", {})
	var base_r: int = int(sdef.get("intent_range", 6))
	var high_r: int = int(sdef.get("intent_high_ground_range", base_r + 1))
	if state.in_bounds(pos) and state.cell_at(pos).terrain.elevation >= 2:
		return high_r
	return base_r


static func get_skill_valid_targets(state: EWState, body_id: String, skill_id: String) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	if not state.bodies.has(body_id) or not EWTypes.SKILLS.has(skill_id):
		return res
	var b: EWState.BodyEntity = state.bodies[body_id]
	var sk: Dictionary = EWTypes.SKILLS[skill_id]
	var max_r := get_effective_range(state, b, int(sk["range"]))
	var tmode: String = String(sk.get("target_mode", "LOS"))
	var allow_wall: bool = bool(sk.get("allow_wall", false))
	var allow_pit: bool = bool(sk.get("allow_pit", true))
	var allow_self: bool = bool(sk.get("allow_self", false))
	var req_empty: bool = bool(sk.get("require_empty", false))

	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var dist := EWTypes.manhattan(b.pos, p)
			match tmode:
				"ADJACENT":
					if dist == 1:
						res.append(p)
				"MELEE_OR_AXIAL_MAGNET":
					if dist == 1:
						res.append(p)
					elif dist >= 2 and dist <= max_r and (p.x == b.pos.x or p.y == b.pos.y):
						var tb := state.body_at(p)
						if tb != null and EWState.is_magnetized(tb) and has_los(state, b.pos, p, false):
							res.append(p)
				_:
					var min_d := 0 if allow_self else 1
					if dist < min_d or dist > max_r or not has_los(state, b.pos, p, false):
						continue
					var cell := state.cell_at(p)
					var tk := cell.terrain.kind
					if not allow_wall and tk == EWTypes.TerrainKind.WALL:
						continue
					if not allow_pit and tk == EWTypes.TerrainKind.PIT:
						continue
					if req_empty and cell.body_id != "":
						continue
					res.append(p)
	return res


static func skill_dir_mode(skill_id: String, empowered: bool) -> String:
	if not EWTypes.SKILLS.has(skill_id):
		return "NONE"
	var sk: Dictionary = EWTypes.SKILLS[skill_id]
	var dm: String = String(sk.get("dir_mode", "NONE"))
	if dm == "AXIS_SIGN" or dm == "CARDINAL":
		return dm
	if dm == "CARDINAL_EMP" and empowered:
		return "CARDINAL"
	return "NONE"


static func skill_needs_dir(skill_id: String, empowered: bool) -> bool:
	return skill_dir_mode(skill_id, empowered) != "NONE"


static func get_overwatch_valid_targets(state: EWState, body_id: String) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	if not state.bodies.has(body_id) or state.sequence_rank > 7:
		return res
	var b: EWState.BodyEntity = state.bodies[body_id]
	var max_r := get_effective_range(state, b, 3)
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var dist := EWTypes.manhattan(b.pos, p)
			if dist < 1 or dist > max_r or not has_los(state, b.pos, p, false):
				continue
			var cell := state.cell_at(p)
			if cell.terrain.kind == EWTypes.TerrainKind.WALL or cell.terrain.kind == EWTypes.TerrainKind.PIT:
				continue
			if cell.body_id != "":
				continue
			if not state.overwatch_traps.has(p):
				res.append(p)
	return res


static func get_law_rewrite_valid_targets(state: EWState, law_kind: int, caster_id: String = "") -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	if state.sequence_rank > 6 or state.law_rewrite_used:
		return res
	var casters: Array[EWState.BodyEntity] = []
	if caster_id != "":
		if not state.bodies.has(caster_id):
			return res
		var c_body: EWState.BodyEntity = state.bodies[caster_id]
		if c_body.faction != EWTypes.Faction.HERO or c_body.hp <= 0 or c_body.stunned or c_body.frozen:
			return res
		casters.append(c_body)
	else:
		for h in state.get_heroes():
			if not h.stunned and not h.frozen:
				casters.append(h)
	if casters.is_empty():
		return res

	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var in_range := false
			for hc in casters:
				if EWTypes.manhattan(hc.pos, p) <= get_effective_range(state, hc, 4):
					in_range = true
					break
			if not in_range:
				continue
			var c := state.cell_at(p)
			match law_kind:
				EWTypes.LawKind.CONDUCTIVE:
					if c.terrain.kind != EWTypes.TerrainKind.PIT:
						res.append(p)
				EWTypes.LawKind.BRITTLE:
					var b := state.body_at(p)
					if c.terrain.kind == EWTypes.TerrainKind.WALL or c.terrain.durability > 0 or b != null:
						res.append(p)
				EWTypes.LawKind.METALLIC:
					var b := state.body_at(p)
					if b != null and not EWState.get_body_traits(b).has("METALLIC"):
						res.append(p)
	return res


static func collect_conductive_network(state: EWState, origin: Vector2i, max_dist: int = EWTypes.CONDUCTIVE_RANGE) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not state.is_tile_conductive(origin):
		return result
	var visited: Dictionary = {origin: true}
	result.append(origin)
	var queue: Array = [[origin, 0]]
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var p: Vector2i = item[0]
		var dist: int = item[1]
		if dist >= max_dist:
			continue
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var n := p + EWTypes.dir_vec(d)
			if not visited.has(n) and state.is_tile_conductive(n):
				visited[n] = true
				result.append(n)
				queue.append([n, dist + 1])
	return result


static func collect_conductive_edges(state: EWState, origin: Vector2i, max_dist: int = EWTypes.CONDUCTIVE_RANGE) -> Array[Array]:
	## Returns orthogonal BFS parent->child edges so BoardView draws authentic conductive arcs (never wall-piercing diagonals).
	var edges: Array[Array] = []
	if not state.is_tile_conductive(origin):
		return edges
	var visited: Dictionary = {origin: true}
	var queue: Array = [[origin, 0]]
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var p: Vector2i = item[0]
		var dist: int = item[1]
		if dist >= max_dist:
			continue
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var n := p + EWTypes.dir_vec(d)
			if not visited.has(n) and state.is_tile_conductive(n):
				visited[n] = true
				edges.append([p, n])
				queue.append([n, dist + 1])
	return edges


static func _body_at_ignoring(state: EWState, pos: Vector2i, ignore_id: String) -> EWState.BodyEntity:
	var b := state.body_at(pos)
	if b != null and b.id == ignore_id:
		return null
	return b


static func _is_tile_conductive_virtual(state: EWState, pos: Vector2i, actor: EWState.BodyEntity, actor_pos: Vector2i) -> bool:
	if not state.in_bounds(pos):
		return false
	if pos == actor_pos and EWState.get_body_traits(actor).has("CONDUCTIVE"):
		return true
	var c := state.cell_at(pos)
	if EWState.get_terrain_traits(c.terrain).has("CONDUCTIVE"):
		return true
	if EWState.get_surface_traits(c.surface).has("CONDUCTIVE"):
		return true
	if EWState.get_air_traits(c.air).has("CONDUCTIVE"):
		return true
	var b := _body_at_ignoring(state, pos, actor.id)
	return b != null and EWState.get_body_traits(b).has("CONDUCTIVE")


static func _collect_conductive_virtual(state: EWState, origin: Vector2i, max_dist: int, actor: EWState.BodyEntity) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not _is_tile_conductive_virtual(state, origin, actor, origin):
		return result
	var visited: Dictionary = {origin: true}
	result.append(origin)
	var queue: Array = [[origin, 0]]
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var p: Vector2i = item[0]
		var dist: int = item[1]
		if dist >= max_dist:
			continue
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var n := p + EWTypes.dir_vec(d)
			if not visited.has(n) and _is_tile_conductive_virtual(state, n, actor, origin):
				visited[n] = true
				result.append(n)
				queue.append([n, dist + 1])
	return result


static func collect_smoke_network(state: EWState, origin: Vector2i, max_dist: int = EWTypes.FLASHOVER_RANGE) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not state.in_bounds(origin):
		return result
	var oa := state.cell_at(origin).air
	if oa == null or oa.kind != EWTypes.AirKind.SMOKE:
		return result
	var visited: Dictionary = {origin: true}
	result.append(origin)
	var queue: Array = [[origin, 0]]
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var p: Vector2i = item[0]
		var dist: int = item[1]
		if dist >= max_dist:
			continue
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var n := p + EWTypes.dir_vec(d)
			if not visited.has(n) and state.in_bounds(n):
				var na := state.cell_at(n).air
				if na != null and na.kind == EWTypes.AirKind.SMOKE:
					visited[n] = true
					result.append(n)
					queue.append([n, dist + 1])
	return result


static func find_magnetized_partner_on_axis(state: EWState, origin: Vector2i, self_id: String) -> EWState.BodyEntity:
	var best: EWState.BodyEntity = null
	var best_dist := 999
	for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		var dv := EWTypes.dir_vec(d)
		for step_i in range(1, state.config.magnet_snap_range + 1):
			var p := origin + dv * step_i
			if not state.in_bounds(p) or state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
				break
			var b := state.body_at(p)
			if b != null and b.id != self_id:
				if EWState.is_magnetized(b):
					if step_i < best_dist:
						best_dist = step_i
						best = b
				break
	return best


static func _inactive_intent_preview(
	reason: String, origin: Vector2i, intent: EWState.EnemyIntent,
	eff_dmg: int, eff_force: int, weakened: bool, weak_penalty: int = 0
) -> Dictionary:
	return {
		"active": false, "reason": reason, "tiles": [], "origin": origin, "dir": intent.dir,
		"eff_damage": eff_dmg, "eff_force": eff_force, "weakened": weakened, "weak_penalty": weak_penalty,
	}


# ==============================================================================
# SINGLE-SOURCE INTENT GEOMETRY RESOLVERS (Shared by Preview & EWTurn Exec)
# ==============================================================================

static func is_charge_step_blocked(state: EWState, from_elev: int, next_pos: Vector2i) -> bool:
	if not state.in_bounds(next_pos):
		return true
	var ter := state.cell_at(next_pos).terrain
	return ter.kind == EWTypes.TerrainKind.WALL or ter.elevation > from_elev


static func collect_axial_metallic_bodies(
	state: EWState,
	origin: Vector2i,
	ignore_id: String
) -> Array[EWState.BodyEntity]:
	## Deterministically ordered (closest first, then id) axial metallic targets.
	var axial: Array[EWState.BodyEntity] = []
	for k in state.bodies.keys():
		if String(k) == ignore_id:
			continue
		var mb: EWState.BodyEntity = state.bodies[k]
		if mb.hp > 0 and EWState.get_body_traits(mb).has("METALLIC") and (mb.pos.x == origin.x or mb.pos.y == origin.y):
			axial.append(mb)
	axial.sort_custom(func(a: EWState.BodyEntity, b: EWState.BodyEntity) -> bool:
		var da := EWTypes.manhattan(origin, a.pos)
		var db := EWTypes.manhattan(origin, b.pos)
		return da < db if da != db else a.id < b.id
	)
	return axial


static func collect_boss_slam_tiles(state: EWState, boss_pos: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var p := boss_pos + Vector2i(dx, dy)
			if state.in_bounds(p) and state.cell_at(p).terrain.kind != EWTypes.TerrainKind.WALL:
				res.append(p)
	return res


static func collect_boss_oil_tiles(state: EWState, boss_pos: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		var op := boss_pos + EWTypes.dir_vec(d)
		if state.in_bounds(op) and state.cell_at(op).terrain.kind != EWTypes.TerrainKind.WALL and state.cell_at(op).terrain.kind != EWTypes.TerrainKind.PIT:
			res.append(op)
	return res


static func collect_boss_vent_tiles(state: EWState, boss_pos: Vector2i, max_range: int = 2) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var rng := maxi(1, max_range)
	for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		var dv := EWTypes.dir_vec(d)
		for step_i in range(1, rng + 1):
			var p := boss_pos + dv * step_i
			if not state.in_bounds(p) or state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
				break
			res.append(p)
	return res


static func sort_tiles_downwind(tiles: Array, dir: int) -> Array[Vector2i]:
	var sorted: Array[Vector2i] = []
	for raw_p in tiles:
		if raw_p is Vector2i:
			sorted.append(raw_p as Vector2i)
	var dv := EWTypes.dir_vec(dir)
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a.x * dv.x + a.y * dv.y) > (b.x * dv.x + b.y * dv.y)
	)
	return sorted


static func _compute_boss_magnet_pulls(state: EWState, boss: EWState.BodyEntity, boss_pos: Vector2i) -> Array[Dictionary]:
	var pulls: Array[Dictionary] = []
	for mb in collect_axial_metallic_bodies(state, boss_pos, boss.id):
		var pdir := EWTypes.vec_to_dir(boss_pos - mb.pos)
		if pdir == EWTypes.Dir.NONE:
			continue
		var dv := EWTypes.dir_vec(pdir)
		var dest := mb.pos
		for _s in range(2):
			var nxt := dest + dv
			if not state.in_bounds(nxt) or state.cell_at(nxt).terrain.kind == EWTypes.TerrainKind.WALL or nxt == boss_pos:
				break
			dest = nxt
			if state.cell_at(nxt).terrain.kind == EWTypes.TerrainKind.PIT or _body_at_ignoring(state, nxt, boss.id) != null:
				break
		pulls.append({"body_id": mb.id, "from": mb.pos, "to": dest, "dir": pdir})
	return pulls


static func compute_intent_preview(state: EWState, intent: EWState.EnemyIntent, origin_override: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	if intent.cancelled:
		return _inactive_intent_preview(intent.cancel_reason, Vector2i(-1, -1), intent, intent.damage, intent.force, false, 0)
	if not state.bodies.has(intent.enemy_id):
		return _inactive_intent_preview("已陣亡", Vector2i(-1, -1), intent, intent.damage, intent.force, false, 0)
	var enemy: EWState.BodyEntity = state.bodies[intent.enemy_id]
	var epos: Vector2i = origin_override if state.in_bounds(origin_override) else enemy.pos
	var use_virt := (epos != enemy.pos)
	var weak_penalty := enemy.blight if (enemy.blight > 0 and EWState.get_body_traits(enemy).has("ORGANIC")) else 0
	var eff_dmg := maxi(0, intent.damage - weak_penalty)
	var eff_force := maxi(0, intent.force - weak_penalty)
	var is_weak := weak_penalty > 0
	if enemy.hp <= 0:
		return _inactive_intent_preview("已陣亡", epos, intent, eff_dmg, eff_force, is_weak, weak_penalty)
	if enemy.stunned:
		return _inactive_intent_preview("麻痺中斷", epos, intent, eff_dmg, eff_force, is_weak, weak_penalty)
	if enemy.frozen:
		return _inactive_intent_preview("凍結中斷", epos, intent, eff_dmg, eff_force, is_weak, weak_penalty)
	if enemy.staggered and intent.kind != EWTypes.IntentKind.BOSS_MAGNET_SLAM and intent.kind != EWTypes.IntentKind.BOSS_VENT_ERUPTION:
		return _inactive_intent_preview("踉蹌取消", epos, intent, eff_dmg, eff_force, is_weak, weak_penalty)
	if enemy.rooted and intent.kind == EWTypes.IntentKind.CHARGE:
		return _inactive_intent_preview("凝脂定身無法衝鋒", epos, intent, eff_dmg, eff_force, is_weak, weak_penalty)

	var tiles: Array[Vector2i] = []
	var extra_fields: Dictionary = {}
	match intent.kind:
		EWTypes.IntentKind.MELEE_LINE:
			var dv := EWTypes.dir_vec(intent.dir)
			for i in range(1, intent.range_tiles + 1):
				var p := epos + dv * i
				if not state.in_bounds(p) or state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
					break
				tiles.append(p)
		EWTypes.IntentKind.CHARGE:
			var dv := EWTypes.dir_vec(intent.dir)
			var prev_elev := state.cell_at(epos).terrain.elevation
			for i in range(1, intent.range_tiles + 1):
				var p := epos + dv * i
				if is_charge_step_blocked(state, prev_elev, p):
					break
				tiles.append(p)
				prev_elev = state.cell_at(p).terrain.elevation
				var occ := _body_at_ignoring(state, p, enemy.id) if use_virt else state.body_at(p)
				if state.cell_at(p).terrain.kind == EWTypes.TerrainKind.PIT or occ != null:
					break
				if EWState.get_surface_traits(state.cell_at(p).surface).has("STICKY"):
					break
		EWTypes.IntentKind.RANGED_SNIPE:
			# Cardinal Ray Sniper: pushing sniper shifts beam; pushing bodies/spikes into ray intercepts!
			var s_dir := intent.dir if intent.dir != EWTypes.Dir.NONE else EWTypes.vec_to_dir(intent.target_pos - epos)
			if s_dir == EWTypes.Dir.NONE:
				return _inactive_intent_preview("無效狙擊方向", epos, intent, eff_dmg, eff_force, is_weak)
			var dv := EWTypes.dir_vec(s_dir)
			var max_r := maxi(intent.range_tiles, get_sniper_range(state, epos))
			if state.tile_is_obscured(epos):
				var adj := epos + dv
				var adj_b := _body_at_ignoring(state, adj, enemy.id) if use_virt else state.body_at(adj)
				if state.in_bounds(adj) and adj_b != null:
					tiles.append(adj)
				else:
					return _inactive_intent_preview("視野被雲霧遮蔽", epos, intent, eff_dmg, eff_force, is_weak)
			else:
				var hit_body := false
				var obscured_stop := false
				for i in range(1, max_r + 1):
					var p := epos + dv * i
					if not state.in_bounds(p) or state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
						break
					var b_here := _body_at_ignoring(state, p, enemy.id) if use_virt else state.body_at(p)
					if i == 1:
						if b_here != null:
							tiles.append(p)
							hit_body = true
							break
						if state.tile_is_obscured(p):
							obscured_stop = true
							break
						tiles.append(p)
					else:
						if state.tile_is_obscured(p):
							obscured_stop = true
							break
						tiles.append(p)
						if b_here != null:
							hit_body = true
							break
				if not hit_body and obscured_stop:
					return _inactive_intent_preview("視野被雲霧遮蔽", epos, intent, eff_dmg, eff_force, is_weak)
				if tiles.is_empty():
					return _inactive_intent_preview("彈道受牆阻擋", epos, intent, eff_dmg, eff_force, is_weak)
		EWTypes.IntentKind.FIREBOMB:
			var tgt := epos + intent.rel_offset
			if state.in_bounds(tgt):
				tiles.append(tgt)
		EWTypes.IntentKind.CHANNEL_ARC:
			var net := (
				_collect_conductive_virtual(state, epos, state.config.conductive_range, enemy)
				if use_virt else collect_conductive_network(state, epos, state.config.conductive_range)
			)
			if not use_virt:
				extra_fields["arc_edges"] = collect_conductive_edges(state, epos, state.config.conductive_range)
			if net.is_empty():
				for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
					var p := epos + EWTypes.dir_vec(d)
					if state.in_bounds(p):
						tiles.append(p)
			else:
				for p in net:
					if p != epos:
						tiles.append(p)
		EWTypes.IntentKind.BOSS_MAGNET_SLAM:
			var pulls := _compute_boss_magnet_pulls(state, enemy, epos)
			if enemy.staggered:
				return {
					"active": false, "partial_pull": true, "pull_targets": pulls,
					"reason": "首領踉蹌：重錘破招(仍會磁吸)", "tiles": [], "origin": epos, "dir": intent.dir,
					"eff_damage": eff_dmg, "eff_force": eff_force, "weakened": is_weak, "weak_penalty": weak_penalty,
				}
			extra_fields["pull_targets"] = pulls
			tiles = collect_boss_slam_tiles(state, epos)
		EWTypes.IntentKind.BOSS_VENT_ERUPTION:
			var oil_tiles := collect_boss_oil_tiles(state, epos)
			if enemy.staggered:
				return {
					"active": false, "partial_vent": true, "oil_tiles": oil_tiles,
					"reason": "首領踉蹌：烈焰破招(仍會噴油)", "tiles": [], "origin": epos, "dir": intent.dir,
					"eff_damage": eff_dmg, "eff_force": eff_force, "weakened": is_weak, "weak_penalty": weak_penalty,
				}
			extra_fields["oil_tiles"] = oil_tiles
			var vr := intent.range_tiles if intent.range_tiles >= 2 else 2
			tiles = collect_boss_vent_tiles(state, epos, vr)
		EWTypes.IntentKind.WIND_SHIFT:
			for y in range(state.height):
				for x in range(state.width):
					var p := Vector2i(x, y)
					var c := state.cell_at(p)
					var tb: EWState.BodyEntity = enemy if (use_virt and p == epos) else (_body_at_ignoring(state, p, enemy.id) if use_virt else state.body_at(p))
					var is_blaze := c.surface != null and c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 1
					var is_light := tb != null and EWState.get_effective_weight(tb) == EWTypes.WeightClass.LIGHT
					var is_oiled := tb != null and EWState.get_effective_coating(tb) == EWTypes.Coating.OILED
					if c.air != null or is_blaze or is_light or is_oiled:
						tiles.append(p)
		EWTypes.IntentKind.BUILD_WALL:
			var bp := epos + EWTypes.dir_vec(intent.dir)
			if state.in_bounds(bp) and state.cell_at(bp).terrain.kind != EWTypes.TerrainKind.WALL and state.cell_at(bp).terrain.kind != EWTypes.TerrainKind.PIT:
				tiles.append(bp)

	var out := {
		"active": true, "reason": "", "tiles": tiles, "origin": epos, "dir": intent.dir,
		"eff_damage": eff_dmg, "eff_force": eff_force, "weakened": weak_penalty > 0, "weak_penalty": weak_penalty,
	}
	for ek in extra_fields.keys():
		out[ek] = extra_fields[ek]
	return out
