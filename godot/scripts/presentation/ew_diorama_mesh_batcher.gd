class_name EWDioramaMeshBatcher
extends RefCounted

## ELEMENT WARS v5 - High-Performance Recursive Static 3D Mesh Batcher & Zero-Alloc Signatures
## Merges direct or nested (.glb) static MeshInstance3D nodes sharing the same Material, shadow mode,
## GI mode & layers into minimal ArrayMesh draw calls with exact transformed normals, UVs, colors & tangents.

const FNV_OFFSET: int = -3750763034362895579
const FNV_PRIME: int = 1099511628211


static func batch_static_children(root: Node3D) -> void:
	_batch_impl(root, false)


static func batch_static_subtree(root: Node3D) -> void:
	_batch_impl(root, true)


static func _batch_impl(root: Node3D, recursive: bool) -> void:
	if root == null or not is_instance_valid(root):
		return
	var groups: Dictionary = {} # key -> Array[MeshInstance3D]
	var candidates: Array[MeshInstance3D] = []
	if recursive:
		_collect_recursive(root, candidates)
	else:
		for ch in root.get_children():
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				if mi.get_child_count() == 0:
					candidates.append(mi)

	for mi: MeshInstance3D in candidates:
		if mi.mesh == null or bool(mi.get_meta("no_batch", false)):
			continue
		var mat := _effective_material(mi)
		if _is_animated_material(mat):
			continue
		var mat_id := mat.get_instance_id() if mat != null else 0
		var key := "%d_%d_%d_%d" % [mat_id, int(mi.cast_shadow), int(mi.layers), int(mi.gi_mode)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(mi)

	var removed_any := false
	for key_raw in groups.keys():
		var bucket: Array = groups[key_raw]
		if bucket.size() < 2:
			continue
		var first_mi := bucket[0] as MeshInstance3D
		var shared_mat := _effective_material(first_mi)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tri_verts := 0
		var valid_bucket := true
		for raw_mi in bucket:
			var src := raw_mi as MeshInstance3D
			var src_mesh := src.mesh
			if src_mesh == null or src_mesh.get_surface_count() <= 0:
				continue
			var xf := _relative_transform(src, root) if recursive else src.transform
			var det := xf.basis.determinant()
			if absf(det) < 0.000001:
				continue
			var n_basis := xf.basis.inverse().transposed()
			var flip_wind := det < 0.0
			for s_idx in range(src_mesh.get_surface_count()):
				var arrays := src_mesh.surface_get_arrays(s_idx)
				if arrays.is_empty():
					valid_bucket = false
					break
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
				if verts.is_empty():
					continue
				var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] as PackedColorArray if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var idxs: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var has_n := norms.size() == verts.size()
				var has_uv := uvs.size() == verts.size()
				var has_col := cols.size() == verts.size()
				var count := idxs.size() if not idxs.is_empty() else verts.size()
				if count < 3 or (count % 3) != 0:
					valid_bucket = false
					break
				for t_start in range(0, count, 3):
					var i0 := idxs[t_start] if not idxs.is_empty() else t_start
					var i1 := idxs[t_start + (2 if flip_wind else 1)] if not idxs.is_empty() else (t_start + (2 if flip_wind else 1))
					var i2 := idxs[t_start + (1 if flip_wind else 2)] if not idxs.is_empty() else (t_start + (1 if flip_wind else 2))
					for vi: int in [i0, i1, i2]:
						st.set_color(cols[vi] if has_col else Color.WHITE)
						st.set_uv(uvs[vi] if has_uv else Vector2.ZERO)
						st.set_normal((n_basis * norms[vi]).normalized() if has_n else Vector3.UP)
						st.add_vertex(xf * verts[vi])
					tri_verts += 3
			if not valid_bucket:
				break
		if not valid_bucket or tri_verts <= 0:
			continue
		st.generate_tangents()
		var merged_mesh := st.commit()
		if merged_mesh == null:
			continue
		var batch_node := MeshInstance3D.new()
		batch_node.name = "Batch_" + String(key_raw)
		batch_node.mesh = merged_mesh
		batch_node.material_override = shared_mat
		batch_node.cast_shadow = first_mi.cast_shadow
		batch_node.layers = first_mi.layers
		batch_node.gi_mode = first_mi.gi_mode
		root.add_child(batch_node)
		for raw_mi in bucket:
			var old_mi := raw_mi as MeshInstance3D
			var par := old_mi.get_parent()
			if par != null:
				par.remove_child(old_mi)
			old_mi.queue_free()
		removed_any = true

	if recursive and removed_any:
		_prune_empty_shells(root)


static func _collect_recursive(node: Node, out: Array[MeshInstance3D]) -> void:
	for ch in node.get_children():
		if bool(ch.get_meta("no_batch", false)):
			continue
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.get_child_count() == 0:
				out.append(mi)
				continue
		_collect_recursive(ch, out)


static func _relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _effective_material(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		var sm := mi.get_surface_override_material(0)
		return sm if sm != null else mi.mesh.surface_get_material(0)
	return null


static func _prune_empty_shells(root: Node3D) -> void:
	for ch in root.get_children():
		_prune_node_if_empty(ch)


static func _prune_node_if_empty(node: Node) -> bool:
	if bool(node.get_meta("no_batch", false)):
		return false
	if node is MeshInstance3D or node is Light3D or node is ReflectionProbe or node is Camera3D:
		return false
	for ch in node.get_children():
		_prune_node_if_empty(ch)
	if node.get_child_count() == 0:
		var par := node.get_parent()
		if par != null:
			par.remove_child(node)
		node.queue_free()
		return true
	return false


static func _is_animated_material(mat: Material) -> bool:
	if mat == null or not (mat is ShaderMaterial):
		return false
	var sm := mat as ShaderMaterial
	var sway: Variant = sm.get_shader_parameter("banner_sway")
	if sway is float and float(sway) > 0.001:
		return true
	return false


static func _mix(h: int, v: int) -> int:
	return (h ^ v) * FNV_PRIME


static func compute_terrain_sig(st: EWState) -> int:
	var h := _mix(_mix(_mix(FNV_OFFSET, st.width), st.height), st.ambient_temp)
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			var t := c.terrain
			var liq_w := int(c.surface != null and c.surface.substance == EWTypes.Substance.WATER and c.surface.phase == 0)
			var packed := (
				t.kind | (t.material << 3) | (t.elevation << 6) | (t.durability << 9)
				| (t.burning_fuel << 13) | (t.temp_conductive_rounds << 17)
				| (t.temp_brittle_rounds << 21) | (int(t.is_water_source) << 25) | (liq_w << 26)
			)
			h = _mix(h, packed)
	return h


static func compute_surface_air_sig(st: EWState) -> int:
	var h := _mix(_mix(FNV_OFFSET, st.wind), st.ambient_temp)
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			var idx := (y << 5) | x
			if c.surface != null:
				var s := c.surface
				var sp := idx | (s.substance << 10) | ((s.phase + 2) << 13) | (s.spark << 16) | (s.blight << 18) | (s.fuel << 20) | (s.ice_decay_pulses << 24)
				h = _mix(h, sp)
			if c.air != null:
				var a := c.air
				var ap := idx | (1 << 29) | (a.kind << 10) | (a.spark << 13) | (a.blight << 15) | (a.lifespan << 18)
				h = _mix(h, ap)
	return h


static func compute_tactical_sig(frame: EWPresentationFrame) -> int:
	var st := frame.state
	var intent_focus_mask := 0
	var count := mini(st.intents.size(), frame.intent_now.size())
	for i in range(count):
		var it := st.intents[i]
		var tiles: Array = (frame.intent_now[i] as Dictionary).get("tiles", [])
		var hit := tiles.has(frame.hovered_tile)
		if not hit and st.bodies.has(it.enemy_id) and (st.bodies[it.enemy_id] as EWState.BodyEntity).pos == frame.hovered_tile:
			hit = true
		if hit:
			intent_focus_mask |= (1 << i)
	var h := _mix(FNV_OFFSET, st.compute_hash())
	h = _mix(h, intent_focus_mask)
	h = _mix(h, frame.active_mode.hash())
	h = _mix(h, frame.active_skill_id.hash())
	h = _mix(h, frame.selected_hero_id.hash())
	h = _mix(h, int(frame.sandbox_edit_mode))
	h = _mix(h, frame.reachable_tiles.size())
	h = _mix(h, frame.smart_reachable_tiles.size())
	h = _mix(h, frame.smart_flux_tiles.size())
	h = _mix(h, frame.valid_targets.size())
	h = _mix(h, int(frame.preview_valid))
	h = _mix(h, frame.preview_state.compute_hash() if frame.preview_state != null else 0)
	h = _mix(h, frame.intent_now.size())
	return h
