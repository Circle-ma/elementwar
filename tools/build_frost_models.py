#!/usr/bin/env python3
"""Element Wars v5 — Stage 3A Sculpted Frost Sanctuary Blender .glb Asset Builder.

Run headless via Blender:
  blender --background --python tools/build_frost_models.py

Generates 8 museum-grade sculpted Japanese paper-cut 3D .glb meshes under godot/assets/models/frost/:
  1. frost_arch_grand.glb      - Tall pointed paper-cut wind arch w/ rosette tracery & mint pennants
  2. frost_arch_ruin.glb       - Asymmetric ruined arch w/ jagged fracture & hanging crystal icicles
  3. frost_balustrade.glb      - Carved low stone temple railing w/ pointed cutouts & draped snow cap
  4. frost_bridge_arched.glb   - Cambered arched cedar plank bridge w/ balusters & gold finials
  5. frost_crystal_cluster.glb - Multi-faceted asymmetrical origami glacial quartz spire cluster
  6. frost_snow_drift.glb      - Sculpted undulating cotton-paper snowdrift bank
  7. frost_altar_pedestal.glb  - Stepped octagonal carved snow-stone & gold-filigree altar plinth
  8. frost_wall_monolith.glb   - Ruined sanctuary wall pillar w/ arched niche, cornice & snow cap
"""
from __future__ import annotations

import math
import os
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "godot" / "assets" / "models" / "frost"


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba: tuple[float, float, float, float], rough: float, metal: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
    if bsdf is None:
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
    return mat


def make_palette() -> dict[str, bpy.types.Material]:
    return {
        "snow": make_mat("mat_paper_snow", (0.92, 0.95, 0.98, 1.0), rough=0.80, metal=0.0),
        "gold": make_mat("mat_champagne_gold", (0.86, 0.74, 0.46, 1.0), rough=0.22, metal=0.88),
        "teal": make_mat("mat_pennant_teal", (0.34, 0.78, 0.72, 1.0), rough=0.78, metal=0.0),
        "wood": make_mat("mat_wood_cedar", (0.56, 0.41, 0.30, 1.0), rough=0.74, metal=0.0),
        "ice": make_mat("mat_ice_crystal", (0.36, 0.84, 0.98, 1.0), rough=0.08, metal=0.04),
        "drift": make_mat("mat_snow_drift", (0.96, 0.97, 0.99, 1.0), rough=0.86, metal=0.0),
    }


def link_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, smooth: bool = True, loc: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_beveled_box(name: str, size: tuple[float, float, float], loc: tuple[float, float, float], mat: bpy.types.Material, bevel: float = 0.025, rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.28), segments=2, affect="EDGES", clamp_overlap=True)
    obj = link_mesh(name, bm, mat, smooth=False, loc=loc)
    obj.rotation_euler = rot_euler
    return obj


def add_strut(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, rad: float = 0.026, segs: int = 8) -> None:
    vec = p1 - p0
    length = vec.length
    if length < 0.008:
        return
    mid = (p0 + p1) * 0.5
    z_axis = vec.normalized()
    up = Vector((0.0, 1.0, 0.0)) if abs(z_axis.y) < 0.92 else Vector((1.0, 0.0, 0.0))
    x_axis = up.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    mat_rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, mid.x),
        (x_axis.y, y_axis.y, z_axis.y, mid.y),
        (x_axis.z, y_axis.z, z_axis.z, mid.z),
        (0.0, 0.0, 0.0, 1.0),
    ))
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=rad, radius2=rad * 0.88, depth=length, matrix=mat_rot)


def add_filigree_ring(bm: bmesh.types.BMesh, center: Vector, r_maj: float, r_min: float = 0.022, segs: int = 16) -> None:
    pts = [Vector((center.x + math.cos(i * math.tau / segs) * r_maj, center.y, center.z + math.sin(i * math.tau / segs) * r_maj)) for i in range(segs)]
    for i in range(segs):
        add_strut(bm, pts[i], pts[(i + 1) % segs], rad=r_min, segs=6)


def add_fluted_column(name: str, x: float, z_bot: float, height: float, r_bot: float, r_top: float, mat: bpy.types.Material, flutes: int = 8) -> bpy.types.Object:
    bm = bmesh.new()
    segs = max(16, flutes * 3)
    rings = 8
    grid = []
    for ri in range(rings + 1):
        t = ri / rings
        z = z_bot + t * height
        entasis = 1.0 + 0.048 * math.sin(t * math.pi)
        r_base = (r_bot * (1.0 - t) + r_top * t) * entasis
        row = []
        for si in range(segs):
            ang = si * (math.tau / segs)
            flute = 1.0 - 0.068 * (0.5 - 0.5 * math.cos(ang * flutes)) * math.sin(t * math.pi)
            r = r_base * flute
            row.append(bm.verts.new((x + math.cos(ang) * r, math.sin(ang) * r, z)))
        grid.append(row)
    for ri in range(rings):
        for si in range(segs):
            sn = (si + 1) % segs
            bm.faces.new((grid[ri][si], grid[ri][sn], grid[ri + 1][sn], grid[ri + 1][si]))
    bm.faces.new(list(reversed(grid[0])))
    bm.faces.new(grid[-1])
    return link_mesh(name, bm, mat, smooth=True)


def add_torus(name: str, loc: tuple[float, float, float], major_r: float, minor_r: float, mat: bpy.types.Material, segs: int = 24, minor_segs: int = 8) -> bpy.types.Object:
    bm = bmesh.new()
    grid = []
    for i in range(segs):
        a = i * math.tau / segs
        ca, sa = math.cos(a), math.sin(a)
        row = []
        for j in range(minor_segs):
            b = j * math.tau / minor_segs
            r = major_r + math.cos(b) * minor_r
            row.append(bm.verts.new((loc[0] + ca * r, loc[1] + sa * r, loc[2] + math.sin(b) * minor_r)))
        grid.append(row)
    for i in range(segs):
        inext = (i + 1) % segs
        for j in range(minor_segs):
            jnext = (j + 1) % minor_segs
            bm.faces.new((grid[i][j], grid[inext][j], grid[inext][jnext], grid[i][jnext]))
    return link_mesh(name, bm, mat, smooth=True)


def add_arch_sweep(name: str, rx: float, rz: float, spring_z: float, pw: float, pd: float, mat: bpy.types.Material, t_start: float = 0.0, t_end: float = 1.0, steps: int = 36, point: float = 0.30) -> bpy.types.Object:
    bm = bmesh.new()
    hw, hd, c = pw * 0.5, pd * 0.5, 0.28
    profile = [
        (-hw, -hd * (1.0 - c)), (-hw * (1.0 - c), -hd), (hw * (1.0 - c), -hd), (hw, -hd * (1.0 - c)),
        (hw, hd * (1.0 - c)), (hw * (1.0 - c), hd), (-hw * (1.0 - c), hd), (-hw, hd * (1.0 - c)),
    ]

    def pt_at(tv: float) -> Vector:
        th = math.pi * tv
        s = max(0.0, math.sin(th))
        return Vector((-math.cos(th) * rx, 0.0, spring_z + (s ** (1.0 - point * 0.35)) * rz + point * 0.22 * (s ** 3)))

    rings = []
    for i in range(steps + 1):
        tv = t_start + (t_end - t_start) * (i / steps)
        pc = pt_at(tv)
        s = max(0.0, math.sin(math.pi * tv))
        sw = 1.0 + 0.08 * s * s
        p1 = pt_at(max(0.0, tv - 0.005))
        p2 = pt_at(min(1.0, tv + 0.005))
        tang = (p2 - p1).normalized()
        side_y = Vector((0.0, 1.0, 0.0))
        rad_n = tang.cross(side_y).normalized()
        rings.append([bm.verts.new(pc + rad_n * (u * sw) + side_y * v) for u, v in profile])

    plen = len(profile)
    for i in range(steps):
        for j in range(plen):
            jn = (j + 1) % plen
            bm.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return link_mesh(name, bm, mat, smooth=True)


def add_pennant(name: str, anchor: Vector, side: float, mat: bpy.types.Material, span: float = 0.78) -> bpy.types.Object:
    bm = bmesh.new()
    segs_u, segs_v = 14, 2
    grid = []
    for i in range(segs_u + 1):
        t = i / segs_u
        x = anchor.x + side * (t * span + 0.14 * math.sin(t * math.pi * 1.4))
        y = anchor.y + 0.09 * math.sin(t * math.pi * 2.2) + 0.05 * t
        z = anchor.z - (t ** 1.15) * 0.78 + 0.08 * math.sin(t * math.pi * 2.0)
        hw = 0.13 * (1.0 - 0.34 * t)
        row = []
        for j in range(segs_v + 1):
            v = j / segs_v - 0.5
            tip_cut = -0.14 if (i == segs_u and j == 1) else 0.0
            row.append(bm.verts.new((x + side * tip_cut * 0.55, y + 0.015 * abs(v), z + v * 2.0 * hw)))
        grid.append(row)
    for i in range(segs_u):
        for j in range(segs_v):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.014)
    return link_mesh(name, bm, mat, smooth=True)


def auto_uv_and_export(filename: str) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    total_tris = 0
    deps = bpy.context.evaluated_depsgraph_get()
    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.cube_project(cube_size=1.2)
        bpy.ops.object.mode_set(mode="OBJECT")
        ev = obj.evaluated_get(deps)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        ev.to_mesh_clear()

    out_path = OUT_DIR / filename
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        use_selection=True,
    )
    print(f"EXPORTED {filename}: {out_path.stat().st_size} bytes, {total_tris} tris")


def build_arch_grand() -> None:
    reset_scene()
    m = make_palette()
    col_x, ped_h, col_h = 1.16, 0.30, 1.68
    spring_z = ped_h + col_h + 0.14
    arch_rx, arch_rz = col_x, 1.22

    for idx, side in enumerate((-1.0, 1.0)):
        px = side * col_x
        add_beveled_box(f"ped_bot_{idx}", (0.60, 0.60, 0.16), (px, 0.0, 0.08), m["snow"], 0.03)
        add_beveled_box(f"ped_gold_{idx}", (0.50, 0.50, 0.05), (px, 0.0, 0.185), m["gold"], 0.012)
        add_beveled_box(f"ped_top_{idx}", (0.46, 0.46, 0.10), (px, 0.0, 0.255), m["snow"], 0.022)
        add_fluted_column(f"column_{idx}", px, ped_h + 0.01, col_h, 0.18, 0.145, m["snow"])
        add_torus(f"gold_ring_lo_{idx}", (px, 0.0, ped_h + 0.05), 0.172, 0.022, m["gold"])
        add_torus(f"gold_ring_hi_{idx}", (px, 0.0, ped_h + col_h - 0.04), 0.152, 0.024, m["gold"])
        add_beveled_box(f"cap_mid_{idx}", (0.38, 0.38, 0.10), (px, 0.0, ped_h + col_h + 0.06), m["snow"], 0.022)
        add_beveled_box(f"cap_gold_abacus_{idx}", (0.46, 0.46, 0.07), (px, 0.0, ped_h + col_h + 0.14), m["gold"], 0.016)
        bm_t = bmesh.new()
        add_strut(bm_t, Vector((side * (col_x + 0.04), 0.0, spring_z + 0.06)), Vector((side * (col_x + 0.04), 0.0, spring_z + arch_rz * 0.88)), 0.036)
        add_strut(bm_t, Vector((side * (col_x + 0.04), 0.0, spring_z + arch_rz * 0.88)), Vector((side * 0.26, 0.0, spring_z + arch_rz + 0.28)), 0.030)
        add_strut(bm_t, Vector((side * (col_x + 0.04), 0.0, spring_z + 0.06)), Vector((side * arch_rx * 0.88, 0.0, spring_z + arch_rz * 0.42)), 0.024)
        add_strut(bm_t, Vector((side * (col_x + 0.04), 0.0, spring_z + arch_rz * 0.88)), Vector((side * arch_rx * 0.62, 0.0, spring_z + arch_rz * 0.78)), 0.024)
        rc = Vector((side * (col_x * 0.82), 0.0, spring_z + arch_rz * 0.74))
        add_filigree_ring(bm_t, rc, 0.165, 0.022, 16)
        add_filigree_ring(bm_t, rc + Vector((side * 0.06, 0.0, -0.24)), 0.095, 0.018, 12)
        link_mesh(f"gold_tracery_{idx}", bm_t, m["gold"], smooth=True)
        add_pennant(f"pennant_teal_{idx}", Vector((side * (col_x - 0.22), 0.04, spring_z + 0.28)), side, m["teal"])

    add_arch_sweep("arch_outer_snow", arch_rx, arch_rz, spring_z, 0.23, 0.30, m["snow"], 0.0, 1.0, 36, 0.32)
    add_arch_sweep("arch_inner_gold", arch_rx - 0.11, arch_rz - 0.09, spring_z, 0.075, 0.20, m["gold"], 0.0, 1.0, 36, 0.32)
    add_arch_sweep("arch_crown_gold", arch_rx + 0.10, arch_rz + 0.11, spring_z, 0.062, 0.22, m["gold"], 0.0, 1.0, 36, 0.32)
    add_beveled_box("keystone_gold_base", (0.28, 0.26, 0.16), (0.0, 0.0, spring_z + arch_rz + 0.20), m["gold"], 0.025)
    bm_sp = bmesh.new()
    bmesh.ops.create_cone(bm_sp, cap_ends=True, cap_tris=False, segments=8, radius1=0.095, radius2=0.012, depth=0.36, matrix=Matrix.Translation((0.0, 0.0, spring_z + arch_rz + 0.45)))
    link_mesh("keystone_gold_spire", bm_sp, m["gold"], smooth=False)
    auto_uv_and_export("frost_arch_grand.glb")


def build_arch_ruin() -> None:
    reset_scene()
    m = make_palette()
    col_x, ped_h, col_h = 1.05, 0.26, 1.48
    spring_z = ped_h + col_h + 0.12
    arch_rx, arch_rz = col_x, 1.06

    # Intact right-side pillar & broken partial arch reaching 64% across (matches concept art!)
    add_beveled_box("ped_bot_0", (0.58, 0.58, 0.16), (col_x, 0.0, 0.08), m["snow"], 0.03)
    add_beveled_box("ped_gold_0", (0.48, 0.48, 0.05), (col_x, 0.0, 0.18), m["gold"], 0.012)
    add_fluted_column("column_0", col_x, ped_h, col_h, 0.17, 0.14, m["snow"])
    add_torus("gold_ring_0", (col_x, 0.0, ped_h + col_h - 0.04), 0.148, 0.022, m["gold"])
    add_beveled_box("cap_gold_0", (0.44, 0.44, 0.08), (col_x, 0.0, ped_h + col_h + 0.10), m["gold"], 0.015)

    # Opposite broken stump pedestal
    add_beveled_box("ped_bot_1", (0.56, 0.56, 0.16), (-col_x, 0.0, 0.08), m["snow"], 0.03)
    add_fluted_column("column_stump", -col_x, 0.16, 0.62, 0.17, 0.155, m["snow"])
    add_beveled_box("snow_cap_stump", (0.36, 0.34, 0.10), (-col_x + 0.02, 0.0, 0.78), m["drift"], 0.04, (0.04, 0.06, -0.10))

    # Partial broken arch sweep from right side up past the crown
    add_arch_sweep("arch_ruin_snow", arch_rx, arch_rz, spring_z, 0.22, 0.28, m["snow"], 0.36, 1.0, 26, 0.28)
    add_arch_sweep("arch_ruin_gold", arch_rx - 0.11, arch_rz - 0.08, spring_z, 0.065, 0.18, m["gold"], 0.38, 1.0, 24, 0.28)
    bm_t = bmesh.new()
    add_strut(bm_t, Vector((col_x + 0.02, 0.0, spring_z + 0.04)), Vector((col_x + 0.02, 0.0, spring_z + arch_rz * 0.74)), 0.032)
    add_filigree_ring(bm_t, Vector((col_x * 0.78, 0.0, spring_z + arch_rz * 0.66)), 0.14, 0.020, 14)
    link_mesh("gold_tracery_ruin", bm_t, m["gold"], smooth=True)

    # Hanging faceted crystal icicles along the broken rim
    bm_ic = bmesh.new()
    for ix, iz, ilen, irad in [
        (0.40, spring_z + 0.88, 0.44, 0.055),
        (0.24, spring_z + 0.94, 0.56, 0.062),
        (0.06, spring_z + 0.92, 0.36, 0.046),
        (0.72, spring_z + 0.62, 0.32, 0.042),
    ]:
        mat_ic = Matrix.Translation((ix, 0.04, iz - ilen * 0.5)) @ Matrix.Rotation(math.pi, 4, "X")
        bmesh.ops.create_cone(bm_ic, cap_ends=True, cap_tris=False, segments=6, radius1=irad, radius2=0.006, depth=ilen, matrix=mat_ic)
    link_mesh("ice_icicles", bm_ic, m["ice"], smooth=False)
    add_pennant("pennant_teal_ruin", Vector((col_x - 0.18, 0.04, spring_z + 0.22)), 1.0, m["teal"], 0.62)
    auto_uv_and_export("frost_arch_ruin.glb")


def build_balustrade() -> None:
    reset_scene()
    m = make_palette()
    # Low carved temple balustrade spanning ~2.0m wide with 3 pointed arch cutouts & soft snow cap
    add_beveled_box("bal_plinth", (2.10, 0.34, 0.12), (0.0, 0.0, 0.06), m["snow"], 0.025)
    add_beveled_box("bal_gold_trim", (2.12, 0.36, 0.032), (0.0, 0.0, 0.13), m["gold"], 0.01)
    for px in (-0.92, 0.92):
        add_beveled_box(f"bal_pier_{px:+.1f}", (0.28, 0.36, 0.72), (px, 0.0, 0.44), m["snow"], 0.03)
        add_beveled_box(f"bal_cap_{px:+.1f}", (0.34, 0.42, 0.08), (px, 0.0, 0.82), m["gold"], 0.018)
    for bx in (-0.52, -0.18, 0.18, 0.52):
        add_fluted_column(f"bal_post_{bx:+.2f}", bx, 0.14, 0.52, 0.072, 0.056, m["snow"], flutes=6)
    add_beveled_box("bal_rail", (1.68, 0.26, 0.10), (0.0, 0.0, 0.70), m["snow"], 0.028)
    # Soft sculpted snow pillow draped organically along top rail
    bm_s = bmesh.new()
    segs = 18
    for i in range(segs):
        x = -0.82 + (1.64 * i / (segs - 1))
        rad_z = 0.065 + 0.035 * math.sin(i * 1.15)
        bmesh.ops.create_icosphere(bm_s, subdivisions=2, radius=1.0, matrix=Matrix.Translation((x, 0.01, 0.77 + rad_z * 0.4)) @ Matrix.Diagonal((0.15, 0.15, rad_z, 1.0)))
    link_mesh("drift_bal_snow", bm_s, m["drift"], smooth=True)
    auto_uv_and_export("frost_balustrade.glb")


def build_bridge_arched() -> None:
    reset_scene()
    m = make_palette()
    span_x, arch_h, width_y = 1.38, 0.26, 0.86
    planks = 12
    for i in range(planks):
        t = (i / (planks - 1)) - 0.5
        x = t * span_x
        z = arch_h * (1.0 - 4.0 * t * t) + 0.04
        slope = -math.atan(-8.0 * t * arch_h / span_x)
        add_beveled_box(f"wood_plank_{i}", (0.108, width_y, 0.046), (x, 0.0, z), m["wood"], 0.010, (0.0, slope, 0.0))

    for side_y in (-0.39, 0.39):
        for i in range(10):
            t0, t1 = (i / 10.0) - 0.5, ((i + 1) / 10.0) - 0.5
            tm = (t0 + t1) * 0.5
            xm = tm * span_x
            zm = arch_h * (1.0 - 4.0 * tm * tm) + 0.04
            slope = -math.atan(-8.0 * tm * arch_h / span_x)
            seg_len = span_x / 10.0 + 0.025
            add_beveled_box(f"wood_beam_{side_y:+.1f}_{i}", (seg_len, 0.068, 0.088), (xm, side_y, zm - 0.045), m["wood"], 0.012, (0.0, slope, 0.0))
            add_beveled_box(f"wood_rail_{side_y:+.1f}_{i}", (seg_len, 0.050, 0.045), (xm, side_y, zm + 0.26), m["wood"], 0.010, (0.0, slope, 0.0))
        for pt in (-0.46, -0.16, 0.16, 0.46):
            px = pt * span_x
            pz = arch_h * (1.0 - 4.0 * pt * pt) + 0.04
            add_beveled_box(f"wood_post_{side_y:+.1f}_{pt:+.2f}", (0.064, 0.064, 0.31), (px, side_y, pz + 0.14), m["wood"], 0.010)
            add_beveled_box(f"gold_finial_{side_y:+.1f}_{pt:+.2f}", (0.082, 0.082, 0.042), (px, side_y, pz + 0.31), m["gold"], 0.010)
    auto_uv_and_export("frost_bridge_arched.glb")


def build_crystal_cluster() -> None:
    reset_scene()
    m = make_palette()
    bm = bmesh.new()
    spires = [
        (0.0, 0.0, 0.0, 0.24, 1.55, (0.06, -0.05, 0.2)),
        (-0.28, 0.16, 0.0, 0.17, 1.05, (0.24, -0.26, 0.9)),
        (0.26, -0.14, 0.0, 0.15, 0.96, (-0.18, 0.28, 1.8)),
        (0.18, 0.24, 0.0, 0.12, 0.72, (0.28, 0.22, 2.5)),
        (-0.20, -0.22, 0.0, 0.13, 0.78, (-0.25, -0.18, 3.4)),
    ]
    for x, y, z, r, h, rot in spires:
        rx, ry, rz = rot
        xf = (
            Matrix.Translation((x, y, z + h * 0.44))
            @ Matrix.Rotation(rz, 4, "Z")
            @ Matrix.Rotation(ry, 4, "Y")
            @ Matrix.Rotation(rx, 4, "X")
        )
        # Double-pyramid faceted quartz prism
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=r, radius2=0.014, depth=h * 0.85, matrix=xf @ Matrix.Translation((0.0, 0.0, h * 0.15)))
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=r * 0.72, radius2=r, depth=h * 0.30, matrix=xf @ Matrix.Translation((0.0, 0.0, -h * 0.42)))
    link_mesh("ice_crystal_spires", bm, m["ice"], smooth=False)
    # Sculpted snow collar & delicate champagne-gold filigree base band around crystal cluster
    add_torus("gold_crystal_collar", (0.0, 0.0, 0.05), 0.36, 0.022, m["gold"])
    bm_b = bmesh.new()
    bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=8, radius1=0.46, radius2=0.38, depth=0.07, matrix=Matrix.Translation((0.0, 0.0, 0.02)))
    link_mesh("drift_crystal_base", bm_b, m["drift"], smooth=False)
    auto_uv_and_export("frost_crystal_cluster.glb")


def build_snow_drift() -> None:
    reset_scene()
    m = make_palette()
    bm = bmesh.new()
    # Sculpted organic undulating soft cotton-paper snowdrift bank
    nx, ny = 24, 14
    grid = []
    for iy in range(ny):
        v = (iy / (ny - 1)) * 2.0 - 1.0
        row = []
        for ix in range(nx):
            u = (ix / (nx - 1)) * 2.0 - 1.0
            dome = max(0.0, 1.0 - (u * u * 0.92 + v * v * 1.15))
            wave = 0.08 * math.sin(u * 4.5 + v * 2.2) * dome
            z = (dome ** 1.15) * 0.36 + wave
            row.append(bm.verts.new((u * 0.92, v * 0.48, max(0.0, z))))
        grid.append(row)
    for iy in range(ny - 1):
        for ix in range(nx - 1):
            bm.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))
    # Skirt closed bottom face
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.05)
    link_mesh("drift_snow_bank", bm, m["drift"], smooth=True)
    auto_uv_and_export("frost_snow_drift.glb")


def build_altar_pedestal() -> None:
    reset_scene()
    m = make_palette()
    for name, r1, r2, h, z, mat in [
        ("altar_step_0", 0.56, 0.52, 0.08, 0.04, m["snow"]),
        ("altar_gold_0", 0.48, 0.46, 0.025, 0.09, m["gold"]),
        ("altar_step_1", 0.44, 0.40, 0.08, 0.14, m["snow"]),
        ("altar_gold_1", 0.40, 0.38, 0.022, 0.19, m["gold"]),
    ]:
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=r1, radius2=r2, depth=h, matrix=Matrix.Translation((0.0, 0.0, z)))
        link_mesh(name, bm, mat, smooth=False)
    auto_uv_and_export("frost_altar_pedestal.glb")


def build_wall_monolith() -> None:
    reset_scene()
    m = make_palette()
    # Sculpted paper-cut Gothic ruined shrine archway (open pointed lancet passage, fluted piers, gold tracery, icicles & snow cap!)
    # Fits cleanly inside 0.92 x 0.92 x 1.38 tile footprint
    add_beveled_box("wall_plinth_base", (0.90, 0.62, 0.16), (0.0, 0.0, 0.08), m["snow"], 0.024)
    add_beveled_box("wall_gold_plinth", (0.86, 0.56, 0.032), (0.0, 0.0, 0.175), m["gold"], 0.008)

    for idx, side in enumerate((-1.0, 1.0)):
        px = side * 0.30
        add_fluted_column(f"pier_col_{idx}", px, 0.19, 0.62, 0.115, 0.095, m["snow"], flutes=6)
        add_torus(f"gold_ring_pier_lo_{idx}", (px, 0.0, 0.22), 0.112, 0.015, m["gold"])
        add_torus(f"gold_ring_pier_hi_{idx}", (px, 0.0, 0.78), 0.102, 0.014, m["gold"])
        add_beveled_box(f"gold_abacus_{idx}", (0.24, 0.28, 0.06), (px, 0.0, 0.83), m["gold"], 0.012)

    # Open pointed Gothic lancet arch spanning between the two fluted piers
    add_arch_sweep("arch_snow_lancet", rx=0.30, rz=0.38, spring_z=0.84, pw=0.14, pd=0.28, mat=m["snow"], t_start=0.0, t_end=1.0, steps=24, point=0.34)
    add_arch_sweep("gold_tracery_lancet", rx=0.22, rz=0.31, spring_z=0.83, pw=0.048, pd=0.09, mat=m["gold"], t_start=0.0, t_end=1.0, steps=20, point=0.34)

    # Asymmetric stepped broken cornice crown & finial
    add_beveled_box("wall_cornice_left", (0.34, 0.34, 0.09), (-0.25, 0.0, 0.90), m["snow"], 0.020)
    add_beveled_box("gold_keystone", (0.12, 0.18, 0.16), (0.0, 0.0, 1.28), m["gold"], 0.014)
    add_beveled_box("wall_cornice_right", (0.28, 0.30, 0.07), (0.27, 0.0, 0.92), m["snow"], 0.018)

    # Hanging translucent ice crystal icicles under the arch vault
    bm_ice = bmesh.new()
    for ix, iz, ih, ir in [(-0.14, 1.07, 0.18, 0.026), (0.0, 1.15, 0.24, 0.032), (0.13, 1.05, 0.16, 0.024)]:
        xf = Matrix.Translation((ix, 0.0, iz - ih * 0.5))
        bmesh.ops.create_cone(bm_ice, cap_ends=True, cap_tris=False, segments=6, radius1=0.005, radius2=ir, depth=ih, matrix=xf)
    link_mesh("icicle_vault", bm_ice, m["ice"], smooth=False)

    # Layered sculpted snow pillow cap on arch crown & left ledge
    bm_s = bmesh.new()
    for sx, sy, sz, rx, ry, rz in [
        (-0.24, 0.0, 0.97, 0.18, 0.18, 0.065),
        (-0.08, 0.0, 1.24, 0.20, 0.16, 0.065),
        (0.10, 0.0, 1.22, 0.16, 0.15, 0.055),
        (0.26, 0.0, 0.98, 0.15, 0.15, 0.055),
    ]:
        bmesh.ops.create_icosphere(bm_s, subdivisions=2, radius=1.0, matrix=Matrix.Translation((sx, sy, sz)) @ Matrix.Diagonal((rx, ry, rz, 1.0)))
    link_mesh("drift_wall_snow", bm_s, m["drift"], smooth=True)
    auto_uv_and_export("frost_wall_monolith.glb")


def build_stairs() -> None:
    reset_scene()
    m = make_palette()
    # 4 crisp beveled alabaster-snow paper steps w/ flush gold step-nose hairlines & corner snowdrifts
    # Footprint: 1.0 (width X) x 0.56 (depth Y) x 0.50 (height Z)
    steps = 4
    total_h, total_d, w = 0.50, 0.56, 1.00
    step_h = total_h / steps
    step_d = total_d / steps
    for i in range(steps):
        top_z = (i + 1) * step_h
        back_y = total_d * 0.5
        cur_d = total_d - i * step_d
        cy = back_y - cur_d * 0.5
        add_beveled_box(f"stair_step_{i}", (w, cur_d, step_h), (0.0, cy, top_z - step_h * 0.5), m["snow"], 0.016)
        # Flush gold step-nose inlay hairline along front edge
        front_y = back_y - cur_d + 0.018
        add_beveled_box(f"gold_nose_{i}", (w - 0.06, 0.026, 0.014), (0.0, front_y, top_z - 0.002), m["gold"], 0.004)
    # Low beveled side cheeks framing the stair run
    for idx, side in enumerate((-1.0, 1.0)):
        add_beveled_box(f"stair_cheek_{idx}", (0.08, total_d + 0.02, 0.24), (side * (w * 0.5 - 0.03), 0.0, 0.12), m["snow"], 0.018)
        add_beveled_box(f"gold_cheek_trim_{idx}", (0.09, total_d + 0.01, 0.024), (side * (w * 0.5 - 0.03), 0.0, 0.248), m["gold"], 0.005)
    # Soft corner snowdrift wisps nestled on lower steps
    bm_s = bmesh.new()
    for sx, sy, sz, rx, ry, rz in [
        (-0.34, -0.18, 0.145, 0.13, 0.09, 0.035),
        (0.32, -0.05, 0.270, 0.14, 0.08, 0.032),
    ]:
        bmesh.ops.create_icosphere(bm_s, subdivisions=2, radius=1.0, matrix=Matrix.Translation((sx, sy, sz)) @ Matrix.Diagonal((rx, ry, rz, 1.0)))
    link_mesh("drift_stair_snow", bm_s, m["drift"], smooth=True)
    auto_uv_and_export("frost_stairs.glb")


def build_brazier_flame() -> None:
    reset_scene()
    m = make_palette()
    m_iron = make_mat("mat_brazier_iron", (0.22, 0.25, 0.32, 1.0), rough=0.40, metal=0.78)
    m_flame_out = make_mat("mat_flame_outer", (0.98, 0.36, 0.10, 1.0), rough=0.55, metal=0.0)
    m_flame_mid = make_mat("mat_flame_mid", (1.0, 0.62, 0.16, 1.0), rough=0.45, metal=0.0)
    m_flame_core = make_mat("mat_flame_core", (1.0, 0.92, 0.56, 1.0), rough=0.30, metal=0.0)

    # Ornate octagonal carved stone-and-bronze pedestal + tripod brazier bowl
    bm_ped = bmesh.new()
    bmesh.ops.create_cone(bm_ped, cap_ends=True, cap_tris=False, segments=8, radius1=0.30, radius2=0.22, depth=0.14, matrix=Matrix.Translation((0.0, 0.0, 0.07)))
    link_mesh("brazier_ped_snow", bm_ped, m["snow"], smooth=False)
    bm_bowl = bmesh.new()
    bmesh.ops.create_cone(bm_bowl, cap_ends=True, cap_tris=False, segments=8, radius1=0.14, radius2=0.28, depth=0.22, matrix=Matrix.Translation((0.0, 0.0, 0.25)))
    link_mesh("brazier_bowl_iron", bm_bowl, m_iron, smooth=False)
    add_torus("gold_brazier_rim", (0.0, 0.0, 0.36), 0.285, 0.022, m["gold"])
    add_torus("gold_brazier_waist", (0.0, 0.0, 0.15), 0.215, 0.016, m["gold"])

    # 9 layered curving Japanese paper-cut origami flame ribbons (outer vermilion, mid amber, inner gold-white!)
    def add_flame_ribbon(name: str, ang: float, r_off: float, h: float, w: float, curl: float, mat: bpy.types.Material) -> None:
        bm = bmesh.new()
        segs = 10
        rows = []
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa, ca
        for i in range(segs + 1):
            t = i / segs
            # S-curve graceful flame sway
            rad = r_off * (1.0 - t * 0.55) + curl * math.sin(t * math.pi * 1.35) * t
            sway = 0.07 * math.sin(t * math.pi * 2.0 + ang) * t
            z = 0.33 + t * h
            hw = w * math.sin(max(0.05, (1.0 - t * 0.94) * math.pi * 0.65)) * (1.0 - 0.85 * (t ** 2.2))
            cx = ca * rad + tx * sway
            cy = sa * rad + ty * sway
            v0 = bm.verts.new((cx - tx * hw, cy - ty * hw, z))
            v1 = bm.verts.new((cx + ca * 0.022 * (1.0 - t), cy + sa * 0.022 * (1.0 - t), z))
            v2 = bm.verts.new((cx + tx * hw, cy + ty * hw, z))
            rows.append((v0, v1, v2))
        for i in range(segs):
            a0, a1, a2 = rows[i]
            b0, b1, b2 = rows[i + 1]
            bm.faces.new((a0, a1, b1, b0))
            bm.faces.new((a1, a2, b2, b1))
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.014)
        link_mesh(name, bm, mat, smooth=True)

    for idx in range(5):
        a = idx * (math.tau / 5.0) + 0.15
        add_flame_ribbon(f"flame_outer_{idx}", a, 0.16, 0.58 + (idx % 2) * 0.14, 0.13, 0.12, m_flame_out)
    for idx in range(3):
        a = idx * (math.tau / 3.0) + 0.65
        add_flame_ribbon(f"flame_mid_{idx}", a, 0.09, 0.52 + (idx % 2) * 0.10, 0.11, 0.08, m_flame_mid)
    add_flame_ribbon("flame_core_0", 0.3, 0.02, 0.44, 0.09, 0.04, m_flame_core)
    auto_uv_and_export("frost_brazier_flame.glb")


def main() -> None:
    build_arch_grand()
    build_arch_ruin()
    build_balustrade()
    build_bridge_arched()
    build_crystal_cluster()
    build_snow_drift()
    build_altar_pedestal()
    build_wall_monolith()
    build_stairs()
    build_brazier_flame()
    print(f"ALL_FROST_GLB_DONE dir={OUT_DIR}")


if __name__ == "__main__":
    main()
