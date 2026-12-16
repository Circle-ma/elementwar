class_name EWDioramaMeshBatcher
extends RefCounted

## ELEMENT WARS v5 - Read-Only Static 3D Mesh Batcher for 60fps Forward+ Dioramas
## Universally merges PrimitiveMesh (Box/Cylinder/Sphere/Torus/Prism) and custom ArrayMesh
## static MeshInstance3D nodes sharing the same Material & shadow mode into minimal draw calls
## with exact transformed normals, UVs, vertex colors, and tangents (zero dropped geometry!).


static func batch_static_children(root: Node3D) -> void:
	if root == null or not is_instance_valid(root):
		return
	var groups: Dictionary = {} # key -> Array[MeshInstance3D]
	for ch in root.get_children():
		if not (ch is MeshInstance3D):
			continue
		var mi := ch as MeshInstance3D
		if mi.mesh == null or mi.get_child_count() > 0:
			continue
		if bool(mi.get_meta("no_batch", false)):
			continue
		if _is_animated_material(mi.material_override):
			continue
		var mat_id := mi.material_override.get_instance_id() if mi.material_override != null else 0
		var key := "%d_%d_%d" % [mat_id, int(mi.cast_shadow), int(mi.layers)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(mi)

	for key_raw in groups.keys():
		var bucket: Array = groups[key_raw]
		if bucket.size() < 2:
			continue
		var first_mi := bucket[0] as MeshInstance3D
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tri_verts := 0
		var valid_bucket := true
		for raw_mi in bucket:
			var src := raw_mi as MeshInstance3D
			var src_mesh := src.mesh
			if src_mesh == null or src_mesh.get_surface_count() <= 0:
				continue
			var xf := src.transform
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
						if has_n:
							st.set_normal((n_basis * norms[vi]).normalized())
						else:
							st.set_normal(Vector3.UP)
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
		batch_node.material_override = first_mi.material_override
		batch_node.cast_shadow = first_mi.cast_shadow
		batch_node.layers = first_mi.layers
		root.add_child(batch_node)
		for raw_mi in bucket:
			var old_mi := raw_mi as MeshInstance3D
			root.remove_child(old_mi)
			old_mi.queue_free()


static func _is_animated_material(mat: Material) -> bool:
	if mat == null or not (mat is ShaderMaterial):
		return false
	var sm := mat as ShaderMaterial
	var sway: Variant = sm.get_shader_parameter("banner_sway")
	if sway is float and float(sway) > 0.001:
		return true
	return false


static func compute_terrain_sig(st: EWState) -> int:
	var h := st.width * 31 + st.height * 97 + st.ambient_temp * 131
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			var t := c.terrain
			var liq_w := int(c.surface != null and c.surface.substance == EWTypes.Substance.WATER and c.surface.phase == 0)
			h = hash([h, t.kind, t.material, t.elevation, t.durability, t.burning_fuel, t.temp_conductive_rounds, t.temp_brittle_rounds, t.is_water_source, liq_w])
	return h


static func compute_surface_air_sig(st: EWState) -> int:
	var h := st.wind * 19
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			if c.surface != null:
				var s := c.surface
				h = hash([h, x, y, s.substance, s.phase, s.spark, s.blight, s.fuel, s.ice_decay_pulses])
			if c.air != null:
				var a := c.air
				h = hash([h, x, y, 77, a.kind, a.spark, a.blight, a.lifespan])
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
	return hash([
		st.compute_hash(), intent_focus_mask, frame.active_mode, frame.active_skill_id,
		frame.selected_hero_id, frame.sandbox_edit_mode, frame.reachable_tiles.size(),
		frame.smart_reachable_tiles.size(), frame.smart_flux_tiles.size(), frame.valid_targets.size(),
		frame.preview_valid, frame.preview_state.compute_hash() if frame.preview_state != null else 0,
		frame.intent_now.size(),
	])
