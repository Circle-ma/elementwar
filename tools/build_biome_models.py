#!/usr/bin/env python3
"""Element Wars v5 — Stage 4B Sculpted Temperate Aqueduct & Arid Forge Blender .glb Builder.

Run headless via Blender:
  blender --background --python tools/build_biome_models.py

Generates 14 museum-grade sculpted Japanese paper-cut 3D .glb meshes:
  godot/assets/models/temperate/ (7 models):
    temp_aqueduct_arch.glb, temp_bridge_arched.glb, temp_wall_pillar.glb,
    temp_cypress_origami.glb, temp_blossom_origami.glb, temp_waterfall_spout.glb, temp_stairs.glb
  godot/assets/models/arid/ (7 models):
    arid_forge_arch.glb, arid_bridge_iron.glb, arid_wall_buttress.glb,
    arid_smokestack_brazier.glb, arid_basalt_column.glb, arid_stairs.glb, arid_boss_astrolabe.glb
"""
from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMP_DIR = REPO_ROOT / "godot" / "assets" / "models" / "temperate"
ARID_DIR = REPO_ROOT / "godot" / "assets" / "models" / "arid"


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


def add_beveled_box(name: str, size: tuple[float, float, float], loc: tuple[float, float, float], mat: bpy.types.Material, bevel: float = 0.024, rot: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.28), segments=2, affect="EDGES", clamp_overlap=True)
    obj = link_mesh(name, bm, mat, smooth=False, loc=loc)
    obj.rotation_euler = rot
    return obj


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


def add_fluted_column(name: str, x: float, z_bot: float, height: float, r_bot: float, r_top: float, mat: bpy.types.Material, flutes: int = 8) -> bpy.types.Object:
    bm = bmesh.new()
    segs = max(16, flutes * 3)
    rings = 7
    grid = []
    for ri in range(rings + 1):
        t = ri / rings
        z = z_bot + t * height
        entasis = 1.0 + 0.042 * math.sin(t * math.pi)
        r_base = (r_bot * (1.0 - t) + r_top * t) * entasis
        row = []
        for si in range(segs):
            ang = si * (math.tau / segs)
            flute = 1.0 - 0.065 * (0.5 + 0.5 * math.cos(ang * flutes)) * math.sin(t * math.pi)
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


def add_arch_sweep(name: str, rx: float, rz: float, spring_z: float, pw: float, pd: float, mat: bpy.types.Material, steps: int = 28, point: float = 0.0) -> bpy.types.Object:
    bm = bmesh.new()
    hw, hd, c = pw * 0.5, pd * 0.5, 0.25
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
        tv = i / steps
        pc = pt_at(tv)
        p1, p2 = pt_at(max(0.0, tv - 0.005)), pt_at(min(1.0, tv + 0.005))
        tang = (p2 - p1).normalized()
        side_y = Vector((0.0, 1.0, 0.0))
        rad_n = tang.cross(side_y).normalized()
        rings.append([bm.verts.new(pc + rad_n * u + side_y * v) for u, v in profile])
    plen = len(profile)
    for i in range(steps):
        for j in range(plen):
            jn = (j + 1) % plen
            bm.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return link_mesh(name, bm, mat, smooth=True)


def add_flame_ribbon(name: str, ang: float, r_off: float, base_z: float, h: float, w: float, curl: float, mat: bpy.types.Material) -> None:
    bm = bmesh.new()
    segs = 10
    rows = []
    ca, sa = math.cos(ang), math.sin(ang)
    tx, ty = -sa, ca
    for i in range(segs + 1):
        t = i / segs
        rad = r_off * (1.0 - t * 0.55) + curl * math.sin(t * math.pi * 1.35) * t
        sway = 0.07 * math.sin(t * math.pi * 2.0 + ang) * t
        z = base_z + t * h
        hw = w * math.sin(max(0.05, (1.0 - t * 0.94) * math.pi * 0.65)) * (1.0 - 0.85 * (t ** 2.2))
        cx, cy = ca * rad + tx * sway, sa * rad + ty * sway
        rows.append((
            bm.verts.new((cx - tx * hw, cy - ty * hw, z)),
            bm.verts.new((cx + ca * 0.022 * (1.0 - t), cy + sa * 0.022 * (1.0 - t), z)),
            bm.verts.new((cx + tx * hw, cy + ty * hw, z)),
        ))
    for i in range(segs):
        a0, a1, a2 = rows[i]
        b0, b1, b2 = rows[i + 1]
        bm.faces.new((a0, a1, b1, b0))
        bm.faces.new((a1, a2, b2, b1))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.014)
    link_mesh(name, bm, mat, smooth=True)


def export_glb(out_dir: Path, filename: str) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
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
    out_path = out_dir / filename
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
    print(f"EXPORTED {out_dir.name}/{filename}: {out_path.stat().st_size} bytes, {total_tris} tris")


# ==============================================================================
# TEMPERATE AQUEDUCT SANCTUARY KIT (7 Sculpted .glb Models)
# ==============================================================================
def temp_palette() -> dict[str, bpy.types.Material]:
    return {
        "stone": make_mat("mat_travertine", (0.88, 0.83, 0.73, 1.0), 0.80, 0.0),
        "gold": make_mat("mat_brass_gold", (0.86, 0.70, 0.36, 1.0), 0.24, 0.86),
        "wood": make_mat("mat_cedar_wood", (0.54, 0.36, 0.22, 1.0), 0.72, 0.0),
        "moss": make_mat("mat_foliage_sage", (0.28, 0.56, 0.34, 1.0), 0.82, 0.0),
        "blossom": make_mat("mat_sakura_paper", (0.96, 0.76, 0.80, 1.0), 0.80, 0.0),
        "water": make_mat("mat_aqua_trough", (0.14, 0.66, 0.86, 1.0), 0.08, 0.04),
        "terracotta": make_mat("mat_terracotta", (0.76, 0.42, 0.28, 1.0), 0.78, 0.0),
    }


def build_temp_aqueduct_arch() -> None:
    reset_scene()
    m = temp_palette()
    # Two-bay sunlit limestone aqueduct arcade w/ elevated stone water trough & brass sluice bands
    pier_xs = (-1.75, 0.0, 1.75)
    for idx, px in enumerate(pier_xs):
        add_beveled_box(f"aq_plinth_{idx}", (0.58, 0.58, 0.26), (px, 0.0, 0.13), m["stone"], 0.028)
        add_beveled_box(f"aq_gold_base_{idx}", (0.50, 0.50, 0.045), (px, 0.0, 0.28), m["gold"], 0.010)
        add_fluted_column(f"aq_col_{idx}", px, 0.30, 1.48, 0.19, 0.16, m["stone"], flutes=8)
        add_torus(f"gold_ring_aq_{idx}", (px, 0.0, 1.74), 0.18, 0.020, m["gold"])
        add_beveled_box(f"gold_cap_{idx}", (0.48, 0.48, 0.08), (px, 0.0, 1.84), m["gold"], 0.014)
    # Two Roman semicircular arches + brass extrados trim
    for bi, cx in enumerate((-0.875, 0.875)):
        bm_s = add_arch_sweep(f"aq_arch_{bi}", 0.84, 0.76, 1.84, 0.22, 0.42, m["stone"], steps=24, point=0.0)
        bm_s.location.x = cx
        bm_g = add_arch_sweep(f"gold_trim_aq_{bi}", 0.72, 0.66, 1.83, 0.06, 0.45, m["gold"], steps=20, point=0.0)
        bm_g.location.x = cx
    # Upper aqueduct entablature & open water channel walls + glowing turquoise trough
    add_beveled_box("aq_lintel", (4.15, 0.56, 0.22), (0.0, 0.0, 2.70), m["stone"], 0.028)
    add_beveled_box("gold_cornice", (4.30, 0.62, 0.06), (0.0, 0.0, 2.83), m["gold"], 0.014)
    add_beveled_box("aq_channel_front", (4.20, 0.10, 0.24), (0.0, -0.22, 2.97), m["stone"], 0.018)
    add_beveled_box("aq_channel_back", (4.20, 0.10, 0.24), (0.0, 0.22, 2.97), m["stone"], 0.018)
    add_beveled_box("water_trough_surface", (4.12, 0.34, 0.08), (0.0, 0.0, 2.94), m["water"], 0.008)
    # Cascading sage paper-vine ribbons draping off center pier
    for vi, (vx, vz) in enumerate([(-0.18, 2.55), (0.22, 2.48)]):
        add_flame_ribbon(f"moss_vine_{vi}", math.pi * 1.5, 0.26, vz - 0.75, 0.72, 0.09, 0.06, m["moss"])
    export_glb(TEMP_DIR, "temp_aqueduct_arch.glb")


def build_temp_bridge_arched() -> None:
    reset_scene()
    m = temp_palette()
    planks = 9
    for i in range(planks):
        t = (i + 0.5) / planks - 0.5
        px = t * 1.04
        arch_z = 0.09 * math.cos(t * math.pi)
        pitch = 0.26 * math.sin(t * math.pi)
        add_beveled_box(f"wood_plank_{i}", (0.105, 0.86, 0.052), (px, 0.0, arch_z), m["wood"], 0.010, (0.0, pitch, 0.0))
    for si, sy in enumerate((-0.44, 0.44)):
        add_beveled_box(f"stone_beam_{si}", (1.10, 0.075, 0.09), (0.0, sy, 0.05), m["stone"], 0.014)
        for pi, px in enumerate((-0.42, 0.0, 0.42)):
            pz = 0.09 * math.cos((px / 1.04) * math.pi)
            add_beveled_box(f"stone_post_{si}_{pi}", (0.085, 0.085, 0.28), (px, sy, pz + 0.16), m["stone"], 0.014)
            add_beveled_box(f"gold_finial_{si}_{pi}", (0.10, 0.10, 0.045), (px, sy, pz + 0.31), m["gold"], 0.010)
        add_beveled_box(f"wood_rail_{si}", (0.98, 0.06, 0.045), (0.0, sy, 0.32), m["wood"], 0.010)
    export_glb(TEMP_DIR, "temp_bridge_arched.glb")


def build_temp_wall_pillar() -> None:
    reset_scene()
    m = temp_palette()
    # Pierced courtyard sandstone garden archway wall w/ brass lattice, terracotta coping & sakura buds
    add_beveled_box("wall_base", (0.92, 0.62, 0.18), (0.0, 0.0, 0.09), m["stone"], 0.025)
    add_beveled_box("gold_plinth_band", (0.88, 0.56, 0.032), (0.0, 0.0, 0.195), m["gold"], 0.008)
    for idx, side in enumerate((-1.0, 1.0)):
        px = side * 0.30
        add_fluted_column(f"wall_col_{idx}", px, 0.21, 0.64, 0.115, 0.098, m["stone"], flutes=6)
        add_beveled_box(f"gold_cap_w_{idx}", (0.24, 0.28, 0.055), (px, 0.0, 0.87), m["gold"], 0.012)
    add_arch_sweep("wall_arch_top", 0.30, 0.30, 0.88, 0.14, 0.28, m["stone"], steps=22, point=0.0)
    add_arch_sweep("gold_arch_lattice", 0.22, 0.23, 0.87, 0.045, 0.08, m["gold"], steps=18, point=0.0)
    # Terracotta tiled mini-eave crown
    add_beveled_box("terracotta_roof_l", (0.54, 0.44, 0.06), (-0.20, 0.0, 1.24), m["terracotta"], 0.014, (0.0, -0.26, 0.0))
    add_beveled_box("terracotta_roof_r", (0.54, 0.44, 0.06), (0.20, 0.0, 1.24), m["terracotta"], 0.014, (0.0, 0.26, 0.0))
    add_beveled_box("gold_ridge", (0.12, 0.46, 0.08), (0.0, 0.0, 1.32), m["gold"], 0.012)
    # Moss & blossom tufts
    bm_m = bmesh.new()
    for sx, sy, sz, rad in [(-0.28, 0.18, 0.94, 0.11), (0.26, -0.16, 0.96, 0.10)]:
        bmesh.ops.create_icosphere(bm_m, subdivisions=2, radius=rad, matrix=Matrix.Translation((sx, sy, sz)))
    link_mesh("moss_tuft_wall", bm_m, m["moss"], smooth=False)
    export_glb(TEMP_DIR, "temp_wall_pillar.glb")


def build_temp_cypress_origami() -> None:
    reset_scene()
    m = temp_palette()
    add_beveled_box("planter_stone", (0.64, 0.64, 0.22), (0.0, 0.0, 0.11), m["stone"], 0.030)
    add_beveled_box("gold_planter_rim", (0.68, 0.68, 0.045), (0.0, 0.0, 0.23), m["gold"], 0.012)
    bm_t = bmesh.new()
    bmesh.ops.create_cone(bm_t, cap_ends=True, cap_tris=False, segments=6, radius1=0.11, radius2=0.05, depth=0.90, matrix=Matrix.Translation((0.0, 0.0, 0.65)))
    link_mesh("wood_trunk", bm_t, m["wood"], smooth=False)
    for ti in range(6):
        bm_f = bmesh.new()
        r1 = 0.56 - ti * 0.075
        r2 = max(0.02, r1 * 0.34)
        z = 0.85 + ti * 0.30
        xf = Matrix.Translation((0.0, 0.0, z)) @ Matrix.Rotation(ti * 0.52, 4, "Z")
        bmesh.ops.create_cone(bm_f, cap_ends=True, cap_tris=False, segments=6, radius1=r1, radius2=r2, depth=0.34, matrix=xf)
        link_mesh(f"moss_tier_{ti}", bm_f, m["moss"], smooth=False)
    export_glb(TEMP_DIR, "temp_cypress_origami.glb")


def build_temp_blossom_origami() -> None:
    reset_scene()
    m = temp_palette()
    add_beveled_box("planter_stone", (0.68, 0.68, 0.22), (0.0, 0.0, 0.11), m["stone"], 0.030)
    add_beveled_box("gold_planter_rim", (0.72, 0.72, 0.045), (0.0, 0.0, 0.23), m["gold"], 0.012)
    bm_t = bmesh.new()
    bmesh.ops.create_cone(bm_t, cap_ends=True, cap_tris=False, segments=6, radius1=0.12, radius2=0.06, depth=1.08, matrix=Matrix.Translation((0.0, 0.0, 0.70)) @ Matrix.Rotation(0.16, 4, "Y"))
    bmesh.ops.create_cone(bm_t, cap_ends=True, cap_tris=False, segments=6, radius1=0.065, radius2=0.03, depth=0.68, matrix=Matrix.Translation((-0.24, 0.10, 0.96)) @ Matrix.Rotation(-0.62, 4, "Y"))
    link_mesh("wood_trunk", bm_t, m["wood"], smooth=False)
    for bi, (bx, by, bz, r1, h) in enumerate([
        (0.10, 0.0, 1.32, 0.58, 0.26), (0.14, 0.02, 1.50, 0.42, 0.22),
        (-0.38, 0.14, 1.18, 0.42, 0.20), (-0.36, 0.14, 1.32, 0.28, 0.16),
        (0.42, -0.16, 1.16, 0.36, 0.18),
    ]):
        bm_p = bmesh.new()
        bmesh.ops.create_cone(bm_p, cap_ends=True, cap_tris=False, segments=7, radius1=r1, radius2=r1 * 0.44, depth=h, matrix=Matrix.Translation((bx, by, bz)) @ Matrix.Rotation(bi * 0.7, 4, "Z"))
        link_mesh(f"blossom_canopy_{bi}", bm_p, m["blossom"], smooth=False)
    export_glb(TEMP_DIR, "temp_blossom_origami.glb")


def build_temp_waterfall_spout() -> None:
    reset_scene()
    m = temp_palette()
    add_beveled_box("spout_backing", (0.76, 0.32, 0.48), (0.0, 0.0, 0.24), m["stone"], 0.028)
    add_beveled_box("gold_spout_lip", (0.50, 0.54, 0.12), (0.0, -0.16, 0.24), m["gold"], 0.016)
    add_beveled_box("water_lip_flow", (0.36, 0.44, 0.06), (0.0, -0.22, 0.29), m["water"], 0.010)
    export_glb(TEMP_DIR, "temp_waterfall_spout.glb")


def build_temp_stairs() -> None:
    reset_scene()
    m = temp_palette()
    steps, total_h, total_d, w = 4, 0.50, 0.56, 1.00
    sh, sd = total_h / steps, total_d / steps
    for i in range(steps):
        tz = (i + 1) * sh
        cd = total_d - i * sd
        cy = total_d * 0.5 - cd * 0.5
        add_beveled_box(f"stone_step_{i}", (w, cd, sh), (0.0, cy, tz - sh * 0.5), m["stone"], 0.016)
        add_beveled_box(f"gold_nose_{i}", (w - 0.06, 0.024, 0.014), (0.0, total_d * 0.5 - cd + 0.018, tz - 0.002), m["gold"], 0.004)
    for idx, side in enumerate((-1.0, 1.0)):
        add_beveled_box(f"stone_cheek_{idx}", (0.08, total_d + 0.02, 0.24), (side * 0.47, 0.0, 0.12), m["stone"], 0.016)
        add_beveled_box(f"gold_cheek_{idx}", (0.09, total_d + 0.01, 0.022), (side * 0.47, 0.0, 0.245), m["gold"], 0.005)
    export_glb(TEMP_DIR, "temp_stairs.glb")


# ==============================================================================
# ARID FORGE & ABYSSAL BOSS SANCTUARY KIT (7 Sculpted .glb Models)
# ==============================================================================
def arid_palette() -> dict[str, bpy.types.Material]:
    return {
        "stone": make_mat("mat_sandstone", (0.76, 0.56, 0.39, 1.0), 0.80, 0.0),
        "basalt": make_mat("mat_basalt", (0.20, 0.17, 0.20, 1.0), 0.76, 0.10),
        "gold": make_mat("mat_bronze_gold", (0.86, 0.64, 0.30, 1.0), 0.26, 0.88),
        "iron": make_mat("mat_forge_iron", (0.24, 0.26, 0.32, 1.0), 0.38, 0.80),
        "banner": make_mat("mat_crimson_banner", (0.74, 0.18, 0.14, 1.0), 0.82, 0.0),
        "flame_out": make_mat("mat_flame_outer", (0.98, 0.34, 0.08, 1.0), 0.52, 0.0),
        "flame_mid": make_mat("mat_flame_mid", (1.0, 0.62, 0.16, 1.0), 0.42, 0.0),
        "flame_core": make_mat("mat_flame_core", (1.0, 0.92, 0.54, 1.0), 0.30, 0.0),
    }


def build_arid_forge_arch() -> None:
    reset_scene()
    m = arid_palette()
    col_x, ped_h, col_h = 1.22, 0.32, 1.72
    spring_z = ped_h + col_h + 0.12
    for idx, side in enumerate((-1.0, 1.0)):
        px = side * col_x
        add_beveled_box(f"basalt_ped_{idx}", (0.62, 0.62, 0.22), (px, 0.0, 0.11), m["basalt"], 0.030)
        add_beveled_box(f"gold_ped_{idx}", (0.54, 0.54, 0.06), (px, 0.0, 0.25), m["gold"], 0.012)
        add_fluted_column(f"stone_col_{idx}", px, ped_h, col_h, 0.20, 0.16, m["stone"], flutes=6)
        add_torus(f"gold_collar_lo_{idx}", (px, 0.0, ped_h + 0.08), 0.195, 0.024, m["gold"])
        add_torus(f"gold_collar_hi_{idx}", (px, 0.0, spring_z - 0.12), 0.175, 0.022, m["gold"])
        add_beveled_box(f"gold_cap_{idx}", (0.48, 0.48, 0.10), (px, 0.0, spring_z - 0.02), m["gold"], 0.016)
    add_arch_sweep("stone_arch_outer", col_x, 1.18, spring_z, 0.24, 0.38, m["stone"], steps=28, point=0.38)
    add_arch_sweep("gold_arch_inner", col_x - 0.16, 1.02, spring_z - 0.02, 0.08, 0.16, m["gold"], steps=24, point=0.38)
    # Sculpted bronze foundry gear rose keystone!
    add_torus("gold_gear_ring", (0.0, 0.0, spring_z + 1.24), 0.22, 0.032, m["gold"], segs=18)
    for ti in range(8):
        a = ti * (math.tau / 8.0)
        add_beveled_box(f"gold_tooth_{ti}", (0.06, 0.08, 0.09), (math.cos(a) * 0.26, 0.0, spring_z + 1.24 + math.sin(a) * 0.26), m["gold"], 0.010, (0.0, a, 0.0))
    # Hanging crimson paper-cut banners inside piers
    for bi, side in enumerate((-1.0, 1.0)):
        add_flame_ribbon(f"banner_crimson_{bi}", math.pi * 0.5 * (1 - side), 0.0, spring_z - 1.15, 1.05, 0.16, 0.06, m["banner"])
    export_glb(ARID_DIR, "arid_forge_arch.glb")


def build_arid_bridge_iron() -> None:
    reset_scene()
    m = arid_palette()
    planks = 9
    for i in range(planks):
        t = (i + 0.5) / planks - 0.5
        px = t * 1.04
        az = 0.08 * math.cos(t * math.pi)
        pitch = 0.22 * math.sin(t * math.pi)
        add_beveled_box(f"stone_plank_{i}", (0.105, 0.86, 0.054), (px, 0.0, az), m["stone"], 0.010, (0.0, pitch, 0.0))
    for si, sy in enumerate((-0.44, 0.44)):
        add_beveled_box(f"iron_girder_{si}", (1.10, 0.08, 0.10), (0.0, sy, 0.04), m["iron"], 0.014)
        for pi, px in enumerate((-0.42, 0.0, 0.42)):
            pz = 0.08 * math.cos((px / 1.04) * math.pi)
            add_beveled_box(f"iron_post_{si}_{pi}", (0.085, 0.085, 0.28), (px, sy, pz + 0.16), m["iron"], 0.014)
            add_beveled_box(f"gold_rivet_{si}_{pi}", (0.105, 0.105, 0.048), (px, sy, pz + 0.31), m["gold"], 0.010)
        add_beveled_box(f"gold_rail_{si}", (0.98, 0.055, 0.042), (0.0, sy, 0.32), m["gold"], 0.008)
    export_glb(ARID_DIR, "arid_bridge_iron.glb")


def build_arid_wall_buttress() -> None:
    reset_scene()
    m = arid_palette()
    # Pierced sandstone-and-iron foundry archway wall w/ bronze lattice & gear cornice (ZERO plain cubes!)
    add_beveled_box("basalt_base", (0.92, 0.64, 0.18), (0.0, 0.0, 0.09), m["basalt"], 0.025)
    add_beveled_box("gold_plinth", (0.88, 0.58, 0.036), (0.0, 0.0, 0.195), m["gold"], 0.008)
    for idx, side in enumerate((-1.0, 1.0)):
        px = side * 0.31
        add_beveled_box(f"stone_buttress_{idx}", (0.24, 0.38, 0.72), (px, 0.0, 0.56), m["stone"], 0.024)
        add_beveled_box(f"gold_band_{idx}", (0.26, 0.40, 0.045), (px, 0.0, 0.88), m["gold"], 0.010)
    add_arch_sweep("stone_arch_buttress", 0.30, 0.34, 0.88, 0.15, 0.30, m["stone"], steps=22, point=0.35)
    add_arch_sweep("gold_inner_arch", 0.22, 0.27, 0.87, 0.048, 0.10, m["gold"], steps=18, point=0.35)
    # Cast-iron furnace grate bars inside opening
    for gx in (-0.09, 0.0, 0.09):
        add_beveled_box(f"iron_grate_{gx:.2f}", (0.028, 0.032, 0.78), (gx, 0.0, 0.58), m["iron"], 0.005)
    add_beveled_box("gold_crown_crest", (0.18, 0.22, 0.14), (0.0, 0.0, 1.28), m["gold"], 0.016)
    export_glb(ARID_DIR, "arid_wall_buttress.glb")


def build_arid_smokestack_brazier() -> None:
    reset_scene()
    m = arid_palette()
    bm_b = bmesh.new()
    bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=8, radius1=0.44, radius2=0.32, depth=0.34, matrix=Matrix.Translation((0.0, 0.0, 0.17)))
    link_mesh("basalt_ped", bm_b, m["basalt"], smooth=False)
    bm_s = bmesh.new()
    bmesh.ops.create_cone(bm_s, cap_ends=True, cap_tris=False, segments=8, radius1=0.30, radius2=0.22, depth=1.18, matrix=Matrix.Translation((0.0, 0.0, 0.92)))
    link_mesh("stone_stack", bm_s, m["stone"], smooth=False)
    add_torus("gold_crown_ring", (0.0, 0.0, 1.52), 0.27, 0.032, m["gold"])
    add_torus("iron_band_mid", (0.0, 0.0, 0.92), 0.275, 0.024, m["iron"])
    # Crowned with multi-layered curved origami paper flames
    for idx in range(5):
        a = idx * (math.tau / 5.0) + 0.2
        add_flame_ribbon(f"flame_outer_{idx}", a, 0.14, 1.48, 0.68 + (idx % 2) * 0.16, 0.14, 0.12, m["flame_out"])
    for idx in range(3):
        a = idx * (math.tau / 3.0) + 0.7
        add_flame_ribbon(f"flame_mid_{idx}", a, 0.08, 1.48, 0.56, 0.11, 0.08, m["flame_mid"])
    add_flame_ribbon("flame_core_0", 0.3, 0.02, 1.48, 0.46, 0.09, 0.04, m["flame_core"])
    export_glb(ARID_DIR, "arid_smokestack_brazier.glb")


def build_arid_basalt_column() -> None:
    reset_scene()
    m = arid_palette()
    bm = bmesh.new()
    for (ox, oy, h, r, tilt) in [
        (0.0, 0.0, 1.35, 0.28, 0.04), (-0.34, 0.18, 0.88, 0.22, -0.08),
        (0.32, -0.14, 0.76, 0.20, 0.10), (0.14, 0.30, 0.58, 0.18, -0.06),
        (-0.22, -0.26, 0.46, 0.17, 0.06),
    ]:
        xf = Matrix.Translation((ox, oy, h * 0.5)) @ Matrix.Rotation(tilt, 4, "X")
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=r, radius2=r * 0.86, depth=h, matrix=xf)
    link_mesh("basalt_spires", bm, m["basalt"], smooth=False)
    add_torus("gold_vein_ring", (0.0, 0.0, 0.42), 0.29, 0.018, m["gold"], segs=6)
    export_glb(ARID_DIR, "arid_basalt_column.glb")


def build_arid_stairs() -> None:
    reset_scene()
    m = arid_palette()
    steps, total_h, total_d, w = 4, 0.50, 0.56, 1.00
    sh, sd = total_h / steps, total_d / steps
    for i in range(steps):
        tz = (i + 1) * sh
        cd = total_d - i * sd
        cy = total_d * 0.5 - cd * 0.5
        add_beveled_box(f"stone_step_{i}", (w, cd, sh), (0.0, cy, tz - sh * 0.5), m["stone"], 0.016)
        add_beveled_box(f"gold_nose_{i}", (w - 0.06, 0.026, 0.014), (0.0, total_d * 0.5 - cd + 0.018, tz - 0.002), m["gold"], 0.004)
    for idx, side in enumerate((-1.0, 1.0)):
        add_beveled_box(f"basalt_cheek_{idx}", (0.08, total_d + 0.02, 0.24), (side * 0.47, 0.0, 0.12), m["basalt"], 0.016)
        add_beveled_box(f"gold_cheek_{idx}", (0.09, total_d + 0.01, 0.024), (side * 0.47, 0.0, 0.245), m["gold"], 0.005)
    export_glb(ARID_DIR, "arid_stairs.glb")


def build_arid_boss_astrolabe() -> None:
    reset_scene()
    m = arid_palette()
    # Sculpted octagonal sandstone & bronze cradle anchoring the 3 rotating boss astrolabe rings
    bm_b = bmesh.new()
    bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=8, radius1=1.05, radius2=0.82, depth=0.36, matrix=Matrix.Translation((0.0, 0.0, 0.18)))
    link_mesh("basalt_cradle", bm_b, m["basalt"], smooth=False)
    add_torus("gold_cradle_rim", (0.0, 0.0, 0.38), 0.88, 0.042, m["gold"])
    for idx, ang in enumerate((0.0, math.pi * 0.5, math.pi, math.pi * 1.5)):
        px, py = math.cos(ang) * 0.72, math.sin(ang) * 0.72
        add_beveled_box(f"gold_strut_{idx}", (0.14, 0.14, 0.92), (px, py, 0.82), m["gold"], 0.018, (math.sin(ang) * 0.22, -math.cos(ang) * 0.22, 0.0))
    export_glb(ARID_DIR, "arid_boss_astrolabe.glb")


def main() -> None:
    build_temp_aqueduct_arch()
    build_temp_bridge_arched()
    build_temp_wall_pillar()
    build_temp_cypress_origami()
    build_temp_blossom_origami()
    build_temp_waterfall_spout()
    build_temp_stairs()
    build_arid_forge_arch()
    build_arid_bridge_iron()
    build_arid_wall_buttress()
    build_arid_smokestack_brazier()
    build_arid_basalt_column()
    build_arid_stairs()
    build_arid_boss_astrolabe()
    print(f"ALL_BIOME_GLB_DONE temp={TEMP_DIR} arid={ARID_DIR}")


if __name__ == "__main__":
    main()
