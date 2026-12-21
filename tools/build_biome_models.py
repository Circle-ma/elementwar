#!/usr/bin/env python3
"""Element Wars v5 — Museum-Grade Sculpted Temperate & Arid Blender .glb Asset Builder.

Run headless via Blender:
  blender --background --python tools/build_biome_models.py

Generates 14 cohesive, material-merged (1 MeshInstance3D per material!) museum-grade sculpted
Japanese papercraft-architectural .glb meshes:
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
from mathutils import Euler, Matrix, Vector

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMP_DIR = REPO_ROOT / "godot" / "assets" / "models" / "temperate"
ARID_DIR = REPO_ROOT / "godot" / "assets" / "models" / "arid"


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba: tuple[float, float, float, float], rough: float, metal: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
    return mat


class AssetPack:
    """Accumulates geometry cleanly into one BMesh per material key for ultra-low draw calls."""

    def __init__(self, palette: dict[str, bpy.types.Material]) -> None:
        self.palette = palette
        self.bms: dict[str, bmesh.types.BMesh] = {}

    def _bm(self, key: str) -> bmesh.types.BMesh:
        if key not in self.bms:
            self.bms[key] = bmesh.new()
        return self.bms[key]

    def merge_bm(self, key: str, src: bmesh.types.BMesh, smooth: bool = False, xform: Matrix | None = None) -> None:
        bmesh.ops.recalc_face_normals(src, faces=src.faces[:])
        if xform is not None:
            bmesh.ops.transform(src, matrix=xform, verts=src.verts[:])
        for f in src.faces:
            f.smooth = smooth
        dst = self._bm(key)
        vert_map: dict[int, bmesh.types.BMVert] = {}
        for v in src.verts:
            vert_map[v.index] = dst.verts.new(v.co)
        for f in src.faces:
            try:
                nf = dst.faces.new([vert_map[v.index] for v in f.verts])
                nf.smooth = f.smooth
            except ValueError:
                pass
        src.free()

    def box(
        self,
        key: str,
        size: tuple[float, float, float],
        loc: tuple[float, float, float],
        bevel: float = 0.022,
        rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
        segs: int = 2,
        smooth: bool = False,
    ) -> None:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
        if bevel > 0.001:
            bmesh.ops.bevel(
                bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.28), segments=segs, affect="EDGES", clamp_overlap=True
            )
        xf = Matrix.Translation(loc) @ Euler(rot, "XYZ").to_matrix().to_4x4()
        self.merge_bm(key, bm, smooth=smooth, xform=xf)

    def cone(
        self,
        key: str,
        r1: float,
        r2: float,
        depth: float,
        loc: tuple[float, float, float],
        segs: int = 8,
        rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
        smooth: bool = False,
    ) -> None:
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
        xf = Matrix.Translation(loc) @ Euler(rot, "XYZ").to_matrix().to_4x4()
        self.merge_bm(key, bm, smooth=smooth, xform=xf)

    def torus(
        self,
        key: str,
        loc: tuple[float, float, float],
        major_r: float,
        minor_r: float,
        segs: int = 24,
        minor_segs: int = 8,
        rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
        smooth: bool = True,
    ) -> None:
        bm = bmesh.new()
        grid = []
        for i in range(segs):
            a = i * math.tau / segs
            ca, sa = math.cos(a), math.sin(a)
            row = []
            for j in range(minor_segs):
                b = j * math.tau / minor_segs
                r = major_r + math.cos(b) * minor_r
                row.append(bm.verts.new((ca * r, sa * r, math.sin(b) * minor_r)))
            grid.append(row)
        for i in range(segs):
            inext = (i + 1) % segs
            for j in range(minor_segs):
                jnext = (j + 1) % minor_segs
                bm.faces.new((grid[i][j], grid[inext][j], grid[inext][jnext], grid[i][jnext]))
        xf = Matrix.Translation(loc) @ Euler(rot, "XYZ").to_matrix().to_4x4()
        self.merge_bm(key, bm, smooth=smooth, xform=xf)

    def fluted_col(
        self,
        key: str,
        x: float,
        y: float,
        z_bot: float,
        height: float,
        r_bot: float,
        r_top: float,
        flutes: int = 8,
    ) -> None:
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
                flute = 1.0 - 0.062 * (0.5 + 0.5 * math.cos(ang * flutes)) * math.sin(t * math.pi)
                r = r_base * flute
                row.append(bm.verts.new((x + math.cos(ang) * r, y + math.sin(ang) * r, z)))
            grid.append(row)
        for ri in range(rings):
            for si in range(segs):
                sn = (si + 1) % segs
                bm.faces.new((grid[ri][si], grid[ri][sn], grid[ri + 1][sn], grid[ri + 1][si]))
        bm.faces.new(list(reversed(grid[0])))
        bm.faces.new(grid[-1])
        self.merge_bm(key, bm, smooth=True)

    def strut(self, key: str, p0: Vector, p1: Vector, rad: float = 0.026, segs: int = 8, smooth: bool = True) -> None:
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
        bm = bmesh.new()
        bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=segs, radius1=rad, radius2=rad * 0.85, depth=length, matrix=mat_rot
        )
        self.merge_bm(key, bm, smooth=smooth)

    def arch_sweep(
        self,
        key: str,
        rx: float,
        rz: float,
        spring_z: float,
        pw: float,
        pd: float,
        steps: int = 28,
        point: float = 0.0,
        offset_x: float = 0.0,
        offset_y: float = 0.0,
    ) -> None:
        bm = bmesh.new()
        hw, hd, c = pw * 0.5, pd * 0.5, 0.25
        profile = [
            (-hw, -hd * (1.0 - c)), (-hw * (1.0 - c), -hd), (hw * (1.0 - c), -hd), (hw, -hd * (1.0 - c)),
            (hw, hd * (1.0 - c)), (hw * (1.0 - c), hd), (-hw * (1.0 - c), hd), (-hw, hd * (1.0 - c)),
        ]

        def pt_at(tv: float) -> Vector:
            th = math.pi * tv
            s = max(0.0, math.sin(th))
            return Vector((offset_x - math.cos(th) * rx, offset_y, spring_z + (s ** (1.0 - point * 0.35)) * rz + point * 0.22 * (s ** 3)))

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
        self.merge_bm(key, bm, smooth=True)

    def foliage_pad(
        self,
        key: str,
        loc: tuple[float, float, float],
        scale: tuple[float, float, float],
        seed: float = 0.0,
        subdiv: int = 2,
        smooth: bool = False,
    ) -> None:
        """Creates an organic, artisan-faceted botanical cloud/bough pad (zero stacked cones!)."""
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
        for v in bm.verts:
            p = v.co
            n1 = math.sin(p.x * 3.2 + seed) * math.cos(p.y * 2.9 - seed * 0.7)
            n2 = math.sin(p.z * 4.1 + p.x * 2.3 + seed * 1.4)
            radial = 1.0 + 0.16 * n1 + 0.09 * n2
            # Flatten underside gently like real pruned Japanese cloud-bonsai foliage
            z_mod = p.z * (0.58 if p.z < 0.0 else 1.08)
            v.co = Vector((p.x * scale[0] * radial, p.y * scale[1] * radial, z_mod * scale[2] * (1.0 + 0.10 * n1)))
        self.merge_bm(key, bm, smooth=smooth, xform=Matrix.Translation(loc))

    def draped_banner(self, key: str, top_center: Vector, width: float, length: float, sway_dir: float = 1.0) -> None:
        """Pleated cloth banner hanging cleanly from a solid horizontal mounting rod (never floating!)."""
        bm = bmesh.new()
        nx, nz = 6, 12
        grid = []
        for iz in range(nz + 1):
            t = iz / nz
            z = top_center.z - t * length
            hw = width * 0.5 * (1.0 - 0.18 * t)
            sway_y = sway_dir * (0.045 * math.sin(t * math.pi * 1.35) * t + 0.025 * t * t)
            row = []
            for ix in range(nx + 1):
                u = (ix / nx) * 2.0 - 1.0
                pleat = 0.014 * math.sin(u * math.pi * 2.0) * (0.3 + 0.7 * t)
                tip_drop = (1.0 - abs(u)) * 0.16 * (t ** 3.0)
                row.append(bm.verts.new((top_center.x + u * hw, top_center.y + sway_y + pleat, z - tip_drop)))
            grid.append(row)
        for iz in range(nz):
            for ix in range(nx):
                bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.014)
        self.merge_bm(key, bm, smooth=True)

    def flame_ribbon(self, key: str, ang: float, r_off: float, base_z: float, h: float, w: float, curl: float) -> None:
        bm = bmesh.new()
        segs = 10
        rows = []
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa, ca
        for i in range(segs + 1):
            t = i / segs
            rad = r_off * (1.0 - t * 0.58) + curl * math.sin(t * math.pi * 1.35) * t
            sway = 0.055 * math.sin(t * math.pi * 2.0 + ang) * t
            z = base_z + t * h
            hw = w * math.sin(max(0.04, (1.0 - t * 0.96) * math.pi * 0.65)) * (1.0 - 0.90 * (t ** 2.0))
            cx, cy = ca * rad + tx * sway, sa * rad + ty * sway
            rows.append((
                bm.verts.new((cx - tx * hw, cy - ty * hw, z)),
                bm.verts.new((cx + ca * 0.018 * (1.0 - t), cy + sa * 0.018 * (1.0 - t), z)),
                bm.verts.new((cx + tx * hw, cy + ty * hw, z)),
            ))
        for i in range(segs):
            a0, a1, a2 = rows[i]
            b0, b1, b2 = rows[i + 1]
            bm.faces.new((a0, a1, b1, b0))
            bm.faces.new((a1, a2, b2, b1))
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.012)
        self.merge_bm(key, bm, smooth=True)

    def export(self, out_dir: Path, filename: str) -> None:
        out_dir.mkdir(parents=True, exist_ok=True)
        total_tris = 0
        deps = bpy.context.evaluated_depsgraph_get()
        for key, bm in self.bms.items():
            if len(bm.faces) == 0:
                bm.free()
                continue
            mesh = bpy.data.meshes.new(f"mesh_{key}")
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(f"mesh_{key}", mesh)
            obj.data.materials.append(self.palette[key])
            bpy.context.collection.objects.link(obj)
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
        print(f"EXPORTED {out_dir.name}/{filename}: {len(self.bms)} meshes, {total_tris} tris, {out_path.stat().st_size} bytes")


# ==============================================================================
# TEMPERATE AQUEDUCT SANCTUARY KIT (7 Museum-Grade Sculpted .glb Models)
# ==============================================================================
def temp_palette() -> dict[str, bpy.types.Material]:
    return {
        "stone": make_mat("mat_travertine", (0.88, 0.83, 0.74, 1.0), 0.78, 0.0),
        "gold": make_mat("mat_brass_gold", (0.86, 0.70, 0.36, 1.0), 0.24, 0.86),
        "wood": make_mat("mat_cedar_wood", (0.50, 0.33, 0.20, 1.0), 0.72, 0.0),
        "moss": make_mat("mat_foliage_deep", (0.20, 0.44, 0.28, 1.0), 0.84, 0.0),
        "moss_lit": make_mat("mat_foliage_lit", (0.34, 0.58, 0.36, 1.0), 0.80, 0.0),
        "blossom": make_mat("mat_sakura_deep", (0.88, 0.54, 0.62, 1.0), 0.80, 0.0),
        "blossom_lit": make_mat("mat_sakura_lit", (0.98, 0.82, 0.86, 1.0), 0.78, 0.0),
        "water": make_mat("mat_aqua_trough", (0.12, 0.64, 0.86, 1.0), 0.08, 0.04),
        "terracotta": make_mat("mat_terracotta", (0.76, 0.40, 0.26, 1.0), 0.76, 0.0),
    }


def build_temp_aqueduct_arch() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    pier_xs = (-1.78, 0.0, 1.78)
    for px in pier_xs:
        a.box("stone", (0.66, 0.64, 0.16), (px, 0.0, 0.08), 0.024)
        a.box("gold", (0.56, 0.54, 0.042), (px, 0.0, 0.18), 0.010)
        a.box("stone", (0.52, 0.50, 0.18), (px, 0.0, 0.29), 0.020)
        a.fluted_col("stone", px, 0.0, 0.38, 1.44, 0.195, 0.165, flutes=8)
        a.torus("gold", (px, 0.0, 0.43), 0.192, 0.020)
        a.torus("gold", (px, 0.0, 1.77), 0.174, 0.022)
        a.box("stone", (0.46, 0.46, 0.10), (px, 0.0, 1.85), 0.018)
        a.box("gold", (0.54, 0.52, 0.068), (px, 0.0, 1.93), 0.014)

    # Two sculpted Roman arches with projecting voussoir keystones & spandrel medallions
    for cx in (-0.89, 0.89):
        a.arch_sweep("stone", 0.85, 0.76, 1.92, 0.24, 0.44, steps=24, point=0.0, offset_x=cx)
        a.arch_sweep("gold", 0.72, 0.65, 1.91, 0.056, 0.47, steps=20, point=0.0, offset_x=cx)
        a.box("gold", (0.18, 0.48, 0.24), (cx, 0.0, 2.66), 0.018)
    # Recessed bronze spandrel rosette medallion on center spandrel
    a.torus("gold", (0.0, -0.24, 2.34), 0.14, 0.022, segs=16, rot=(math.pi * 0.5, 0.0, 0.0))
    a.torus("gold", (0.0, 0.24, 2.34), 0.14, 0.022, segs=16, rot=(math.pi * 0.5, 0.0, 0.0))

    # Molded entablature with dentil frieze & raised limestone water trough
    a.box("stone", (4.24, 0.58, 0.22), (0.0, 0.0, 2.76), 0.024)
    for dx in range(-9, 10):
        a.box("stone", (0.11, 0.64, 0.06), (dx * 0.21, 0.0, 2.64), 0.008)
    a.box("gold", (4.38, 0.64, 0.062), (0.0, 0.0, 2.89), 0.012)
    a.box("stone", (4.28, 0.11, 0.24), (0.0, -0.23, 3.03), 0.016)
    a.box("stone", (4.28, 0.11, 0.24), (0.0, 0.23, 3.03), 0.016)
    for ex in (-2.09, 2.09):
        a.box("stone", (0.10, 0.46, 0.24), (ex, 0.0, 3.03), 0.014)
    a.box("water", (4.06, 0.35, 0.08), (0.0, 0.0, 2.98), 0.006)
    # Hanging organic ivy leaf garlands draping off center pier (sculpted botanical pads, NOT flame blobs!)
    for idx, (vx, vy, vz, sc, lit) in enumerate([
        (-0.16, -0.22, 2.60, (0.16, 0.11, 0.12), False),
        (0.14, -0.24, 2.52, (0.14, 0.10, 0.11), True),
        (-0.08, -0.23, 2.36, (0.12, 0.09, 0.13), True),
        (-0.04, -0.22, 2.14, (0.10, 0.08, 0.12), False),
        (0.18, -0.20, 2.72, (0.15, 0.10, 0.10), False),
    ]):
        a.foliage_pad("moss_lit" if lit else "moss", (vx, vy, vz), sc, seed=idx * 1.7, subdiv=1)
    a.export(TEMP_DIR, "temp_aqueduct_arch.glb")


def build_temp_bridge_arched() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    span_x, arch_h, width_y = 1.16, 0.12, 0.88
    for side in (-1.0, 1.0):
        a.box("stone", (0.16, width_y + 0.06, 0.16), (side * (span_x * 0.5 - 0.04), 0.0, -0.02), 0.018)
    planks = 11
    for i in range(planks):
        t = (i / (planks - 1)) - 0.5
        px = t * (span_x - 0.08)
        az = arch_h * (1.0 - 4.0 * t * t) + 0.015
        pitch = -math.atan(-8.0 * t * arch_h / span_x)
        a.box("wood", (0.096, width_y - 0.04, 0.046), (px, 0.0, az), 0.009, (0.0, pitch, 0.0))
    for sy in (-0.42, 0.42):
        for i in range(8):
            tm = ((i + 0.5) / 8.0) - 0.5
            xm = tm * span_x
            zm = arch_h * (1.0 - 4.0 * tm * tm) + 0.015
            pitch = -math.atan(-8.0 * tm * arch_h / span_x)
            slen = span_x / 8.0 + 0.02
            a.box("stone", (slen, 0.075, 0.085), (xm, sy, zm - 0.036), 0.012, (0.0, pitch, 0.0))
            a.box("wood", (slen, 0.052, 0.044), (xm, sy, zm + 0.26), 0.009, (0.0, pitch, 0.0))
            a.box("gold", (slen, 0.028, 0.022), (xm, sy, zm + 0.14), 0.006, (0.0, pitch, 0.0))
        for pt in (-0.46, 0.0, 0.46):
            px = pt * span_x
            pz = arch_h * (1.0 - 4.0 * pt * pt) + 0.015
            a.box("stone", (0.082, 0.082, 0.30), (px, sy, pz + 0.13), 0.012)
            a.box("gold", (0.098, 0.098, 0.038), (px, sy, pz + 0.295), 0.009)
            a.cone("gold", 0.036, 0.008, 0.062, (px, sy, pz + 0.34), segs=8)
    a.export(TEMP_DIR, "temp_bridge_arched.glb")


def build_temp_wall_pillar() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    # Cohesive travertine courtyard bastion wall (0.94 x 0.94 x 1.32m) with barrel-tile eaves!
    a.box("stone", (0.94, 0.94, 0.16), (0.0, 0.0, 0.08), 0.022)
    a.box("gold", (0.90, 0.90, 0.032), (0.0, 0.0, 0.175), 0.008)
    a.box("stone", (0.68, 0.68, 0.84), (0.0, 0.0, 0.61), 0.020)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            a.fluted_col("stone", sx * 0.34, sy * 0.34, 0.19, 0.82, 0.105, 0.095, flutes=6)
            a.box("gold", (0.20, 0.20, 0.044), (sx * 0.34, sy * 0.34, 1.02), 0.009)
    # Recessed brass lattice arches on both sides
    for oy in (-0.36, 0.36):
        a.arch_sweep("stone", 0.26, 0.25, 0.72, 0.095, 0.10, steps=16, offset_y=oy)
        a.arch_sweep("gold", 0.20, 0.20, 0.71, 0.036, 0.05, steps=14, offset_y=oy)
        a.box("gold", (0.026, 0.030, 0.56), (0.0, oy, 0.56), 0.004)
        a.box("gold", (0.38, 0.030, 0.026), (0.0, oy, 0.58), 0.004)
    # Sculpted overhanging ribbed terracotta barrel-tile pitched cap roof!
    a.box("stone", (0.92, 0.92, 0.075), (0.0, 0.0, 1.06), 0.016)
    a.box("terracotta", (0.56, 0.96, 0.055), (-0.24, 0.0, 1.18), 0.012, (0.0, -0.30, 0.0))
    a.box("terracotta", (0.56, 0.96, 0.055), (0.24, 0.0, 1.18), 0.012, (0.0, 0.30, 0.0))
    for ri in range(-3, 4):
        ry = ri * 0.135
        a.cone("terracotta", 0.034, 0.030, 0.52, (-0.24, ry, 1.215), segs=6, rot=(0.0, math.pi * 0.5 - 0.30, 0.0))
        a.cone("terracotta", 0.034, 0.030, 0.52, (0.24, ry, 1.215), segs=6, rot=(0.0, math.pi * 0.5 + 0.30, 0.0))
    a.box("gold", (0.11, 1.00, 0.085), (0.0, 0.0, 1.28), 0.014)
    a.foliage_pad("moss", (-0.34, 0.36, 1.07), (0.15, 0.13, 0.07), seed=0.8, subdiv=1)
    a.foliage_pad("moss_lit", (-0.28, 0.40, 1.10), (0.11, 0.09, 0.055), seed=1.9, subdiv=1)
    a.export(TEMP_DIR, "temp_wall_pillar.glb")


def build_temp_cypress_origami() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    # Sculpted octagonal carved travertine bonsai planter + organic Hinoki Cypress cloud-pruned foliage!
    a.cone("stone", 0.42, 0.48, 0.24, (0.0, 0.0, 0.12), segs=8)
    a.torus("gold", (0.0, 0.0, 0.25), 0.47, 0.026, segs=8)
    a.foliage_pad("moss", (0.0, 0.0, 0.24), (0.38, 0.38, 0.07), seed=0.3, subdiv=1)
    # Sculpted multi-segment organic slightly-curved trunk + primary boughs
    a.strut("wood", Vector((0.0, 0.0, 0.22)), Vector((0.04, -0.02, 0.78)), rad=0.095, segs=8, smooth=False)
    a.strut("wood", Vector((0.04, -0.02, 0.76)), Vector((-0.03, 0.03, 1.48)), rad=0.068, segs=7, smooth=False)
    a.strut("wood", Vector((-0.03, 0.03, 1.44)), Vector((0.01, 0.0, 2.10)), rad=0.042, segs=6, smooth=False)
    for b_end in [
        Vector((-0.34, 0.18, 1.02)), Vector((0.36, -0.14, 1.16)),
        Vector((-0.24, -0.26, 1.48)), Vector((0.26, 0.22, 1.66)),
    ]:
        a.strut("wood", Vector((0.0, 0.0, b_end.z - 0.26)), b_end, rad=0.036, segs=6, smooth=False)
    # Layered asymmetric sculptural Japanese cloud-bonsai foliage cushions (2-tone shaded & sunlit!)
    pads = [
        ((-0.34, 0.18, 1.06), (0.44, 0.38, 0.22), False, 1.1),
        ((-0.30, 0.16, 1.16), (0.32, 0.28, 0.15), True, 1.7),
        ((0.36, -0.14, 1.20), (0.46, 0.40, 0.23), False, 2.3),
        ((0.38, -0.12, 1.31), (0.34, 0.30, 0.16), True, 2.9),
        ((-0.24, -0.26, 1.50), (0.38, 0.34, 0.20), False, 3.5),
        ((-0.20, -0.24, 1.60), (0.28, 0.25, 0.14), True, 4.1),
        ((0.26, 0.22, 1.68), (0.36, 0.32, 0.19), False, 4.7),
        ((0.24, 0.20, 1.78), (0.25, 0.23, 0.13), True, 5.3),
        ((0.02, -0.02, 2.02), (0.36, 0.34, 0.24), False, 5.9),
        ((0.04, 0.0, 2.16), (0.24, 0.23, 0.18), True, 6.5),
    ]
    for loc, sc, is_lit, sd in pads:
        a.foliage_pad("moss_lit" if is_lit else "moss", loc, sc, seed=sd, subdiv=2)
    a.export(TEMP_DIR, "temp_cypress_origami.glb")


def build_temp_blossom_origami() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    # Sculpted bending Sakura Bonsai tree in octagonal carved planter!
    a.cone("stone", 0.44, 0.50, 0.24, (0.0, 0.0, 0.12), segs=8)
    a.torus("gold", (0.0, 0.0, 0.25), 0.49, 0.026, segs=8)
    a.foliage_pad("moss", (0.0, 0.0, 0.24), (0.40, 0.40, 0.065), seed=0.6, subdiv=1)
    # Gnarled wind-swept trunk & 3 spreading sakura limbs
    a.strut("wood", Vector((0.0, 0.0, 0.22)), Vector((0.12, -0.04, 0.72)), rad=0.10, segs=8, smooth=False)
    a.strut("wood", Vector((0.12, -0.04, 0.70)), Vector((0.20, 0.04, 1.24)), rad=0.068, segs=7, smooth=False)
    a.strut("wood", Vector((0.10, -0.02, 0.80)), Vector((-0.38, 0.16, 1.18)), rad=0.054, segs=6, smooth=False)
    a.strut("wood", Vector((0.16, 0.02, 1.06)), Vector((0.46, -0.18, 1.32)), rad=0.046, segs=6, smooth=False)
    a.strut("wood", Vector((0.18, 0.04, 1.18)), Vector((-0.08, -0.26, 1.50)), rad=0.042, segs=6, smooth=False)
    # Billowing multi-layered faceted sakura blossom clouds (2-tone deep blush & pale sunlit pink!)
    clusters = [
        ((0.20, 0.04, 1.44), (0.56, 0.48, 0.28), False, 1.2),
        ((0.18, 0.02, 1.58), (0.44, 0.38, 0.22), True, 2.0),
        ((-0.40, 0.18, 1.26), (0.46, 0.40, 0.24), False, 2.8),
        ((-0.38, 0.16, 1.38), (0.35, 0.31, 0.18), True, 3.6),
        ((0.48, -0.20, 1.36), (0.40, 0.35, 0.22), False, 4.4),
        ((0.46, -0.18, 1.46), (0.30, 0.26, 0.16), True, 5.2),
        ((-0.08, -0.26, 1.56), (0.38, 0.34, 0.22), False, 6.0),
        ((-0.06, -0.24, 1.66), (0.28, 0.25, 0.16), True, 6.8),
    ]
    for loc, sc, is_lit, sd in clusters:
        a.foliage_pad("blossom_lit" if is_lit else "blossom", loc, sc, seed=sd, subdiv=2)
    a.export(TEMP_DIR, "temp_blossom_origami.glb")


def build_temp_waterfall_spout() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    # Carved stone spillway housing + bronze spout + lower catch-basin rim (anchored at z=-1.85 below spout)
    a.box("stone", (0.78, 0.34, 0.48), (0.0, 0.0, 0.24), 0.026)
    a.box("gold", (0.82, 0.36, 0.048), (0.0, 0.0, 0.49), 0.010)
    a.box("gold", (0.46, 0.56, 0.12), (0.0, -0.18, 0.22), 0.016)
    a.box("water", (0.34, 0.48, 0.06), (0.0, -0.22, 0.27), 0.008)
    a.export(TEMP_DIR, "temp_waterfall_spout.glb")


def build_temp_stairs() -> None:
    reset_scene()
    a = AssetPack(temp_palette())
    steps, total_h, total_d, w = 4, 0.50, 0.52, 0.94
    sh, sd = total_h / steps, total_d / steps
    for i in range(steps):
        tz = (i + 1) * sh
        cd = total_d - i * sd
        cy = total_d * 0.5 - cd * 0.5
        a.box("stone", (w - 0.10, cd, sh), (0.0, cy, tz - sh * 0.5), 0.013)
        a.box("gold", (w - 0.14, 0.024, 0.014), (0.0, total_d * 0.5 - cd + 0.016, tz - 0.002), 0.004)
    for side in (-1.0, 1.0):
        sx = side * (w * 0.5 - 0.045)
        a.box("stone", (0.09, total_d + 0.02, 0.26), (sx, 0.0, 0.13), 0.014)
        a.box("gold", (0.10, total_d + 0.01, 0.022), (sx, 0.0, 0.266), 0.005)
        a.box("stone", (0.11, 0.12, 0.34), (sx, -total_d * 0.5 + 0.05, 0.17), 0.014)
        a.box("gold", (0.125, 0.135, 0.028), (sx, -total_d * 0.5 + 0.05, 0.352), 0.006)
    a.export(TEMP_DIR, "temp_stairs.glb")


# ==============================================================================
# ARID FORGE & ABYSSAL BOSS SANCTUARY KIT (7 Museum-Grade Sculpted .glb Models)
# ==============================================================================
def arid_palette() -> dict[str, bpy.types.Material]:
    return {
        "stone": make_mat("mat_sandstone", (0.78, 0.58, 0.40, 1.0), 0.78, 0.0),
        "basalt": make_mat("mat_basalt", (0.20, 0.18, 0.23, 1.0), 0.74, 0.12),
        "gold": make_mat("mat_bronze_gold", (0.86, 0.66, 0.32, 1.0), 0.24, 0.88),
        "iron": make_mat("mat_forge_iron", (0.24, 0.27, 0.34, 1.0), 0.36, 0.82),
        "banner": make_mat("mat_crimson_banner", (0.76, 0.18, 0.14, 1.0), 0.82, 0.0),
        "ember": make_mat("mat_ember_core", (0.96, 0.34, 0.06, 1.0), 0.52, 0.0),
        "flame_out": make_mat("mat_flame_outer", (0.98, 0.36, 0.08, 1.0), 0.50, 0.0),
        "flame_mid": make_mat("mat_flame_mid", (1.0, 0.64, 0.16, 1.0), 0.40, 0.0),
        "flame_core": make_mat("mat_flame_core", (1.0, 0.94, 0.56, 1.0), 0.28, 0.0),
    }


def build_arid_forge_arch() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    col_x, ped_h, col_h = 1.22, 0.36, 1.72
    spring_z = ped_h + col_h + 0.12

    for side in (-1.0, 1.0):
        px = side * col_x
        a.box("basalt", (0.68, 0.66, 0.18), (px, 0.0, 0.09), 0.026)
        a.box("gold", (0.58, 0.56, 0.052), (px, 0.0, 0.205), 0.010)
        a.box("stone", (0.52, 0.50, 0.14), (px, 0.0, 0.295), 0.020)
        a.fluted_col("stone", px, 0.0, ped_h, col_h, 0.21, 0.17, flutes=6)
        a.torus("iron", (px, 0.0, ped_h + 0.10), 0.212, 0.024)
        a.torus("iron", (px, 0.0, ped_h + col_h * 0.5), 0.198, 0.022)
        a.torus("gold", (px, 0.0, spring_z - 0.13), 0.182, 0.024)
        a.box("gold", (0.52, 0.50, 0.10), (px, 0.0, spring_z - 0.02), 0.016)
        # Solidly bolted wrought-iron banner arm extending inward from pier capital + anchored pleated crimson banner!
        arm_z = spring_z - 0.22
        arm_in = px - side * 0.48
        a.strut("iron", Vector((px, 0.0, arm_z)), Vector((arm_in, 0.0, arm_z)), rad=0.028, segs=8)
        a.cone("gold", 0.042, 0.012, 0.08, (arm_in - side * 0.03, 0.0, arm_z), segs=6, rot=(0.0, -side * math.pi * 0.5, 0.0))
        a.draped_banner("banner", Vector((px - side * 0.28, 0.0, arm_z)), width=0.28, length=0.92, sway_dir=1.0)

    a.arch_sweep("stone", col_x, 1.20, spring_z, 0.26, 0.40, steps=28, point=0.38)
    a.arch_sweep("gold", col_x - 0.17, 1.03, spring_z - 0.02, 0.075, 0.18, steps=24, point=0.38)
    a.arch_sweep("iron", col_x + 0.15, 1.32, spring_z + 0.02, 0.062, 0.30, steps=24, point=0.38)
    # Sculpted bronze foundry clockwork gear keystone!
    gear_z = spring_z + 1.26
    a.torus("gold", (0.0, 0.0, gear_z), 0.23, 0.036, segs=18, rot=(math.pi * 0.5, 0.0, 0.0))
    a.torus("iron", (0.0, 0.0, gear_z), 0.11, 0.026, segs=12, rot=(math.pi * 0.5, 0.0, 0.0))
    for ti in range(8):
        ang = ti * (math.tau / 8.0)
        a.box("gold", (0.065, 0.09, 0.09), (math.cos(ang) * 0.27, 0.0, gear_z + math.sin(ang) * 0.27), 0.010, (0.0, ang, 0.0))
    a.export(ARID_DIR, "arid_forge_arch.glb")


def build_arid_bridge_iron() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    span_x, arch_h, width_y = 1.16, 0.11, 0.88
    for side in (-1.0, 1.0):
        a.box("basalt", (0.16, width_y + 0.06, 0.16), (side * (span_x * 0.5 - 0.04), 0.0, -0.02), 0.018)
    planks = 11
    for i in range(planks):
        t = (i / (planks - 1)) - 0.5
        px = t * (span_x - 0.08)
        az = arch_h * (1.0 - 4.0 * t * t) + 0.015
        pitch = -math.atan(-8.0 * t * arch_h / span_x)
        a.box("stone", (0.096, width_y - 0.04, 0.048), (px, 0.0, az), 0.009, (0.0, pitch, 0.0))
    for sy in (-0.42, 0.42):
        for i in range(8):
            tm = ((i + 0.5) / 8.0) - 0.5
            xm = tm * span_x
            zm = arch_h * (1.0 - 4.0 * tm * tm) + 0.015
            pitch = -math.atan(-8.0 * tm * arch_h / span_x)
            slen = span_x / 8.0 + 0.02
            a.box("iron", (slen, 0.078, 0.095), (xm, sy, zm - 0.040), 0.012, (0.0, pitch, 0.0))
            a.box("gold", (slen, 0.052, 0.040), (xm, sy, zm + 0.26), 0.008, (0.0, pitch, 0.0))
            a.box("iron", (slen, 0.032, 0.028), (xm, sy, zm + 0.14), 0.006, (0.0, pitch, 0.0))
        for pt in (-0.46, 0.0, 0.46):
            px = pt * span_x
            pz = arch_h * (1.0 - 4.0 * pt * pt) + 0.015
            a.box("iron", (0.084, 0.084, 0.30), (px, sy, pz + 0.13), 0.012)
            a.box("gold", (0.104, 0.104, 0.044), (px, sy, pz + 0.295), 0.010)
    a.export(ARID_DIR, "arid_bridge_iron.glb")


def build_arid_wall_buttress() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    # Fortified sandstone & forged-iron foundry bastion (0.94 x 0.94 x 1.32m)
    a.box("basalt", (0.94, 0.94, 0.18), (0.0, 0.0, 0.09), 0.022)
    a.box("gold", (0.90, 0.90, 0.034), (0.0, 0.0, 0.196), 0.008)
    # Recessed dark furnace hearth core with warm ember backing
    a.box("stone", (0.76, 0.76, 0.86), (0.0, 0.0, 0.64), 0.022)
    a.box("ember", (0.36, 0.79, 0.44), (0.0, 0.0, 0.56), 0.012)
    a.box("ember", (0.79, 0.36, 0.44), (0.0, 0.0, 0.56), 0.012)
    # Heavy corner iron buttress ribs + riveted bands
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            a.box("basalt", (0.24, 0.24, 0.88), (sx * 0.35, sy * 0.35, 0.64), 0.020)
            a.box("iron", (0.26, 0.26, 0.055), (sx * 0.35, sy * 0.35, 0.52), 0.009)
            a.box("gold", (0.26, 0.26, 0.048), (sx * 0.35, sy * 0.35, 0.96), 0.009)
    # Cast-iron furnace grate bars framing the glowing recessed embrasures
    for gx in (-0.11, 0.0, 0.11):
        a.box("iron", (0.030, 0.84, 0.52), (gx, 0.0, 0.58), 0.005)
        a.box("iron", (0.84, 0.030, 0.52), (0.0, gx, 0.58), 0.005)
    # Crenellated sandstone & matte-basalt battlements + riveted bronze cornice bands (zero sky-mirror iron lid!)
    a.box("basalt", (0.94, 0.94, 0.075), (0.0, 0.0, 1.10), 0.014)
    a.box("stone", (0.86, 0.86, 0.045), (0.0, 0.0, 1.155), 0.010)
    for sx in (-0.31, 0.31):
        for sy in (-0.31, 0.31):
            a.box("stone", (0.28, 0.28, 0.16), (sx, sy, 1.24), 0.018)
            a.box("gold", (0.22, 0.22, 0.030), (sx, sy, 1.33), 0.006)
    a.export(ARID_DIR, "arid_wall_buttress.glb")


def build_arid_smokestack_brazier() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    # Architectural foundry beacon-tower with glowing ember vents & graceful flames
    a.cone("basalt", 0.48, 0.38, 0.24, (0.0, 0.0, 0.12), segs=8)
    a.torus("gold", (0.0, 0.0, 0.25), 0.39, 0.022, segs=16)
    a.cone("stone", 0.34, 0.24, 1.06, (0.0, 0.0, 0.78), segs=8)
    a.torus("iron", (0.0, 0.0, 0.62), 0.31, 0.024, segs=16)
    a.torus("iron", (0.0, 0.0, 1.06), 0.27, 0.022, segs=16)
    # Glowing draft vents in chimney shaft
    a.box("ember", (0.14, 0.58, 0.22), (0.0, 0.0, 0.84), 0.008)
    a.box("ember", (0.58, 0.14, 0.22), (0.0, 0.0, 0.84), 0.008)
    # Flared forged-iron & bronze fire-basket crown
    a.cone("iron", 0.22, 0.36, 0.22, (0.0, 0.0, 1.40), segs=10)
    a.torus("gold", (0.0, 0.0, 1.51), 0.365, 0.028, segs=18)
    a.cone("ember", 0.28, 0.14, 0.08, (0.0, 0.0, 1.50), segs=10)
    for idx in range(5):
        ang = idx * (math.tau / 5.0) + 0.2
        a.flame_ribbon("flame_out", ang, 0.14, 1.49, 0.56 + (idx % 2) * 0.14, 0.11, 0.11)
    for idx in range(3):
        ang = idx * (math.tau / 3.0) + 0.7
        a.flame_ribbon("flame_mid", ang, 0.08, 1.49, 0.46, 0.085, 0.07)
    a.flame_ribbon("flame_core", 0.3, 0.02, 1.49, 0.38, 0.068, 0.03)
    a.export(ARID_DIR, "arid_smokestack_brazier.glb")


def build_arid_basalt_column() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    # Sculpted columnar volcanic basalt outcrop with beveled terraces, talus apron & molten crevice
    columns = [
        (0.0, 0.0, 1.24, 0.27, 0.04, 0.02),
        (-0.32, 0.18, 0.86, 0.22, -0.08, 0.05),
        (0.30, -0.15, 0.74, 0.21, 0.09, -0.04),
        (0.16, 0.30, 0.58, 0.19, -0.05, -0.07),
        (-0.22, -0.26, 0.48, 0.18, 0.07, 0.06),
        (0.38, 0.14, 0.36, 0.16, -0.10, 0.04),
        (-0.38, -0.06, 0.32, 0.15, 0.08, -0.06),
    ]
    for ox, oy, h, r, tx, ty in columns:
        a.cone("basalt", r * 1.04, r * 0.92, h, (ox, oy, h * 0.5), segs=6, rot=(tx, ty, ox * 1.3))
        # Chamfered sheared stone cap
        a.cone("stone", r * 0.90, r * 0.68, 0.06, (ox, oy, h + 0.01), segs=6, rot=(tx * 1.4, ty * 1.4, ox * 1.3))
    # Iron survey clamp ring + glowing molten volcanic vein seam at base
    a.torus("iron", (0.0, 0.0, 0.44), 0.285, 0.020, segs=6)
    a.torus("gold", (0.0, 0.0, 0.49), 0.275, 0.012, segs=6)
    a.cone("ember", 0.46, 0.34, 0.06, (0.0, 0.0, 0.03), segs=7)
    a.export(ARID_DIR, "arid_basalt_column.glb")


def build_arid_stairs() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    steps, total_h, total_d, w = 4, 0.50, 0.52, 0.94
    sh, sd = total_h / steps, total_d / steps
    for i in range(steps):
        tz = (i + 1) * sh
        cd = total_d - i * sd
        cy = total_d * 0.5 - cd * 0.5
        a.box("stone", (w - 0.10, cd, sh), (0.0, cy, tz - sh * 0.5), 0.013)
        a.box("gold", (w - 0.14, 0.024, 0.014), (0.0, total_d * 0.5 - cd + 0.016, tz - 0.002), 0.004)
    for side in (-1.0, 1.0):
        sx = side * (w * 0.5 - 0.045)
        a.box("basalt", (0.09, total_d + 0.02, 0.26), (sx, 0.0, 0.13), 0.014)
        a.box("gold", (0.10, total_d + 0.01, 0.022), (sx, 0.0, 0.266), 0.005)
        a.box("basalt", (0.11, 0.12, 0.34), (sx, -total_d * 0.5 + 0.05, 0.17), 0.014)
        a.box("gold", (0.125, 0.135, 0.028), (sx, -total_d * 0.5 + 0.05, 0.352), 0.006)
    a.export(ARID_DIR, "arid_stairs.glb")


def build_arid_boss_astrolabe() -> None:
    reset_scene()
    a = AssetPack(arid_palette())
    # Grand octagonal basalt & bronze celestial observatory cradle
    a.cone("basalt", 1.18, 0.98, 0.26, (0.0, 0.0, 0.13), segs=8)
    a.torus("gold", (0.0, 0.0, 0.28), 1.00, 0.036, segs=16)
    a.cone("stone", 0.90, 0.74, 0.24, (0.0, 0.0, 0.40), segs=8)
    a.torus("gold", (0.0, 0.0, 0.53), 0.76, 0.032, segs=16)
    a.cone("ember", 0.52, 0.24, 0.10, (0.0, 0.0, 0.54), segs=12)
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        px, py = math.cos(ang) * 0.72, math.sin(ang) * 0.72
        a.box("iron", (0.16, 0.16, 0.96), (px, py, 0.94), 0.018, (math.sin(ang) * 0.22, -math.cos(ang) * 0.22, 0.0))
        a.box("gold", (0.19, 0.19, 0.06), (px * 0.85, py * 0.85, 1.38), 0.012)
    a.export(ARID_DIR, "arid_boss_astrolabe.glb")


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
