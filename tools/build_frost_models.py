#!/usr/bin/env python3
"""Element Wars v5 — Museum-Grade Sculpted Frost Sanctuary Blender .glb Asset Builder.

Run headless via Blender:
  blender --background --python tools/build_frost_models.py

Generates 10 cohesive, material-merged (1 MeshInstance3D per material!) sculpted Japanese
papercraft-architectural .glb models under godot/assets/models/frost/:
  1. frost_arch_grand.glb      - Pointed cathedral wind-arch w/ trefoil gold tracery & anchored silk pennants
  2. frost_arch_ruin.glb       - Asymmetric ruined arch w/ fractured stone crown, icicles & snow cap
  3. frost_balustrade.glb      - Carved lancet stone railing w/ sculpted continuous draped snow blanket
  4. frost_bridge_arched.glb   - Full-span cambered cedar & frost-stone bridge w/ turned balusters & gold finials
  5. frost_crystal_cluster.glb - Multi-faceted double-terminated glacial quartz spire cluster & snow mound
  6. frost_snow_drift.glb      - Wind-carved sastrugi crescent snowdrift seamlessly tapering to z=0
  7. frost_altar_pedestal.glb  - Stepped octagonal alabaster & gold-filigree crystal altar dais
  8. frost_wall_monolith.glb   - Sculpted Gothic shrine bastion wall w/ recessed alcove, icicles & snow pillow
  9. frost_stairs.glb          - Exact 0.50m-rise 4-step alabaster ceremonial staircase w/ gold nosings
 10. frost_brazier_flame.glb   - Scalloped bronze-and-alabaster sanctuary fire bowl w/ layered paper flames
"""
from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "godot" / "assets" / "models" / "frost"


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


def make_palette() -> dict[str, bpy.types.Material]:
    return {
        "snow": make_mat("mat_paper_snow", (0.93, 0.96, 0.99, 1.0), 0.78, 0.0),
        "drift": make_mat("mat_snow_drift", (0.96, 0.98, 1.0, 1.0), 0.86, 0.0),
        "gold": make_mat("mat_champagne_gold", (0.86, 0.73, 0.44, 1.0), 0.22, 0.88),
        "teal": make_mat("mat_pennant_teal", (0.30, 0.74, 0.68, 1.0), 0.78, 0.0),
        "wood": make_mat("mat_wood_cedar", (0.56, 0.41, 0.30, 1.0), 0.72, 0.0),
        "ice": make_mat("mat_ice_crystal", (0.30, 0.82, 0.96, 1.0), 0.08, 0.04),
        "iron": make_mat("mat_brazier_iron", (0.22, 0.26, 0.34, 1.0), 0.38, 0.80),
        "ember": make_mat("mat_ember_bed", (0.95, 0.34, 0.08, 1.0), 0.60, 0.0),
        "flame_out": make_mat("mat_flame_outer", (0.98, 0.38, 0.10, 1.0), 0.50, 0.0),
        "flame_mid": make_mat("mat_flame_mid", (1.0, 0.66, 0.18, 1.0), 0.40, 0.0),
        "flame_core": make_mat("mat_flame_core", (1.0, 0.94, 0.60, 1.0), 0.28, 0.0),
    }


class AssetPack:
    """Accumulates geometry cleanly into one BMesh per material key for minimal Godot draw calls."""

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
                bm,
                geom=bm.edges[:],
                offset=min(bevel, min(size) * 0.28),
                segments=segs,
                affect="EDGES",
                clamp_overlap=True,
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
        rings = 8
        grid = []
        for ri in range(rings + 1):
            t = ri / rings
            z = z_bot + t * height
            entasis = 1.0 + 0.045 * math.sin(t * math.pi)
            r_base = (r_bot * (1.0 - t) + r_top * t) * entasis
            row = []
            for si in range(segs):
                ang = si * (math.tau / segs)
                flute = 1.0 - 0.065 * (0.5 - 0.5 * math.cos(ang * flutes)) * math.sin(t * math.pi)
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

    def strut(self, key: str, p0: Vector, p1: Vector, rad: float = 0.024, segs: int = 8) -> None:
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
            bm, cap_ends=True, cap_tris=False, segments=segs, radius1=rad, radius2=rad * 0.90, depth=length, matrix=mat_rot
        )
        self.merge_bm(key, bm, smooth=True)

    def filigree_ring(self, key: str, center: Vector, r_maj: float, r_min: float = 0.020, segs: int = 16) -> None:
        self.torus(key, (center.x, center.y, center.z), r_maj, r_min, segs=segs, minor_segs=6, rot=(math.pi * 0.5, 0.0, 0.0))

    def arch_sweep(
        self,
        key: str,
        rx: float,
        rz: float,
        spring_z: float,
        pw: float,
        pd: float,
        t_start: float = 0.0,
        t_end: float = 1.0,
        steps: int = 22,
        point: float = 0.30,
        offset_x: float = 0.0,
        offset_y: float = 0.0,
    ) -> None:
        bm = bmesh.new()
        hw, hd, c = pw * 0.5, pd * 0.5, 0.28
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
            tv = t_start + (t_end - t_start) * (i / steps)
            pc = pt_at(tv)
            s = max(0.0, math.sin(math.pi * tv))
            sw = 1.0 + 0.07 * s * s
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
        self.merge_bm(key, bm, smooth=True)

    def snow_blanket(
        self,
        key: str,
        cx: float,
        cy: float,
        base_z: float,
        rx: float,
        ry: float,
        height: float,
        nx: int = 12,
        ny: int = 8,
        seed: float = 0.0,
    ) -> None:
        """Creates a smooth organic wind-carved snow pillow/blanket tapering cleanly to zero at edges."""
        nx = min(nx, 14)
        ny = min(ny, 10)
        bm = bmesh.new()
        grid = []
        for iy in range(ny):
            v = (iy / (ny - 1)) * 2.0 - 1.0
            row = []
            for ix in range(nx):
                u = (ix / (nx - 1)) * 2.0 - 1.0
                r2 = u * u * 0.96 + v * v * 1.08
                dome = max(0.0, 1.0 - r2)
                ridge = 0.14 * math.sin(u * 3.8 + v * 1.7 + seed) * dome
                crest = 0.08 * math.cos(u * 2.1 - v * 2.8 + seed * 1.3) * dome
                z_val = base_z + max(0.0, (dome ** 1.25) * height + (ridge + crest) * height)
                row.append(bm.verts.new((cx + u * rx, cy + v * ry, z_val)))
            grid.append(row)
        for iy in range(ny - 1):
            for ix in range(nx - 1):
                bm.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))
        self.merge_bm(key, bm, smooth=True)

    def pennant(self, key: str, anchor: Vector, side: float, span: float = 0.82) -> None:
        """Graceful billowing wind-banner anchored solidly at `anchor` with forked swallowtail tip."""
        bm = bmesh.new()
        segs_u, segs_v = 14, 2
        grid = []
        for i in range(segs_u + 1):
            t = i / segs_u
            x = anchor.x + side * (t * span + 0.10 * math.sin(t * math.pi * 1.5))
            y = anchor.y + 0.08 * math.sin(t * math.pi * 2.1) * t
            z = anchor.z - (t ** 1.12) * 0.68 + 0.06 * math.sin(t * math.pi * 2.0) * t
            hw = 0.125 * (1.0 - 0.32 * t)
            row = []
            for j in range(segs_v + 1):
                v = j / segs_v - 0.5
                tip_notch = -0.14 if (i == segs_u and j == 1) else 0.0
                row.append(bm.verts.new((x + side * tip_notch * 0.55, y + 0.014 * abs(v), z + v * 2.0 * hw)))
            grid.append(row)
        for i in range(segs_u):
            for j in range(segs_v):
                bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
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

    def export(self, filename: str) -> None:
        OUT_DIR.mkdir(parents=True, exist_ok=True)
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
        print(f"EXPORTED frost/{filename}: {len(self.bms)} meshes, {total_tris} tris, {out_path.stat().st_size} bytes")


def build_arch_grand() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    col_x, ped_h, col_h = 1.18, 0.34, 1.66
    spring_z = ped_h + col_h + 0.14
    arch_rx, arch_rz = col_x, 1.24

    for side in (-1.0, 1.0):
        px = side * col_x
        # Stepped sculpted pier pedestal with recessed cornice band
        a.box("snow", (0.64, 0.62, 0.14), (px, 0.0, 0.07), 0.026)
        a.box("gold", (0.54, 0.52, 0.045), (px, 0.0, 0.16), 0.010)
        a.box("snow", (0.48, 0.46, 0.14), (px, 0.0, 0.25), 0.022)
        a.box("gold", (0.52, 0.50, 0.032), (px, 0.0, 0.33), 0.008)
        # Fluted pier column + delicate side pilaster fin
        a.fluted_col("snow", px, 0.0, ped_h, col_h, 0.185, 0.150, flutes=8)
        a.box("snow", (0.10, 0.34, col_h * 0.94), (px + side * 0.16, 0.0, ped_h + col_h * 0.49), 0.018)
        a.torus("gold", (px, 0.0, ped_h + 0.06), 0.178, 0.022)
        a.torus("gold", (px, 0.0, ped_h + col_h - 0.05), 0.158, 0.024)
        # Molded Gothic capital & abacus
        a.box("snow", (0.42, 0.40, 0.10), (px, 0.0, ped_h + col_h + 0.06), 0.020)
        a.box("gold", (0.50, 0.48, 0.075), (px, 0.0, ped_h + col_h + 0.14), 0.015)
        # Openwork trefoil/rosette gold spandrel tracery
        a.strut("gold", Vector((side * (col_x + 0.08), 0.0, spring_z + 0.05)), Vector((side * (col_x + 0.08), 0.0, spring_z + arch_rz * 0.86)), 0.032)
        a.strut("gold", Vector((side * (col_x + 0.08), 0.0, spring_z + arch_rz * 0.86)), Vector((side * 0.24, 0.0, spring_z + arch_rz + 0.26)), 0.028)
        a.strut("gold", Vector((side * (col_x + 0.08), 0.0, spring_z + 0.05)), Vector((side * arch_rx * 0.88, 0.0, spring_z + arch_rz * 0.44)), 0.022)
        a.strut("gold", Vector((side * (col_x + 0.08), 0.0, spring_z + arch_rz * 0.86)), Vector((side * arch_rx * 0.62, 0.0, spring_z + arch_rz * 0.78)), 0.022)
        rc = Vector((side * (col_x * 0.83), 0.0, spring_z + arch_rz * 0.73))
        a.filigree_ring("gold", rc, 0.165, 0.020, 16)
        a.filigree_ring("gold", rc + Vector((side * 0.06, 0.0, -0.24)), 0.092, 0.016, 12)
        # Brass pennant clasp ring solidly attached to pier capital + silk pennant fluttering outward!
        clasp_p = Vector((px + side * 0.15, 0.06, ped_h + col_h - 0.08))
        a.torus("gold", (clasp_p.x, clasp_p.y, clasp_p.z), 0.048, 0.012, segs=12, rot=(math.pi * 0.5, 0.0, 0.0))
        a.pennant("teal", clasp_p, side, span=0.76)

    # Layered Gothic pointed arch sweep + crisp gold intrados & extrados trim
    a.arch_sweep("snow", arch_rx, arch_rz, spring_z, 0.24, 0.32, 0.0, 1.0, 34, 0.34)
    a.arch_sweep("gold", arch_rx - 0.115, arch_rz - 0.095, spring_z, 0.068, 0.22, 0.0, 1.0, 30, 0.34)
    a.arch_sweep("gold", arch_rx + 0.115, arch_rz + 0.115, spring_z, 0.058, 0.24, 0.0, 1.0, 30, 0.34)
    # Sculpted keystone & spire finial + soft snow dusting on arch haunches
    a.box("gold", (0.28, 0.28, 0.16), (0.0, 0.0, spring_z + arch_rz + 0.20), 0.024)
    a.cone("gold", 0.095, 0.012, 0.38, (0.0, 0.0, spring_z + arch_rz + 0.46), segs=8)
    a.snow_blanket("drift", -col_x * 0.58, 0.0, spring_z + arch_rz * 0.72, 0.26, 0.16, 0.065, 10, 6, seed=1.1)
    a.snow_blanket("drift", col_x * 0.58, 0.0, spring_z + arch_rz * 0.72, 0.26, 0.16, 0.065, 10, 6, seed=2.4)
    a.export("frost_arch_grand.glb")


def build_arch_ruin() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    col_x, ped_h, col_h = 1.06, 0.28, 1.48
    spring_z = ped_h + col_h + 0.12
    arch_rx, arch_rz = col_x, 1.08

    # Intact right pier
    a.box("snow", (0.60, 0.58, 0.16), (col_x, 0.0, 0.08), 0.028)
    a.box("gold", (0.50, 0.48, 0.048), (col_x, 0.0, 0.18), 0.012)
    a.box("snow", (0.46, 0.44, 0.10), (col_x, 0.0, 0.24), 0.018)
    a.fluted_col("snow", col_x, 0.0, ped_h, col_h, 0.175, 0.145, flutes=8)
    a.torus("gold", (col_x, 0.0, ped_h + col_h - 0.04), 0.152, 0.022)
    a.box("gold", (0.46, 0.44, 0.08), (col_x, 0.0, ped_h + col_h + 0.10), 0.015)

    # Opposite weathered broken stump pier + soft snowdrift cap
    a.box("snow", (0.58, 0.56, 0.16), (-col_x, 0.0, 0.08), 0.028)
    a.fluted_col("snow", -col_x, 0.0, 0.16, 0.64, 0.175, 0.16, flutes=8)
    a.snow_blanket("drift", -col_x + 0.02, 0.0, 0.78, 0.22, 0.20, 0.11, 10, 8, seed=0.7)

    # Partial broken arch sweep + exposed fracture blocks + gold spandrel rose
    a.arch_sweep("snow", arch_rx, arch_rz, spring_z, 0.23, 0.30, 0.34, 1.0, 24, 0.30)
    a.arch_sweep("gold", arch_rx - 0.11, arch_rz - 0.085, spring_z, 0.062, 0.20, 0.36, 1.0, 22, 0.30)
    a.strut("gold", Vector((col_x + 0.04, 0.0, spring_z + 0.04)), Vector((col_x + 0.04, 0.0, spring_z + arch_rz * 0.74)), 0.030)
    a.filigree_ring("gold", Vector((col_x * 0.78, 0.0, spring_z + arch_rz * 0.66)), 0.145, 0.018, 14)

    # Clustered faceted glacial icicles under the fractured soffit
    for ix, iz, ilen, irad in [
        (0.42, spring_z + 0.86, 0.44, 0.052),
        (0.24, spring_z + 0.94, 0.58, 0.060),
        (0.06, spring_z + 0.92, 0.38, 0.044),
        (0.68, spring_z + 0.64, 0.34, 0.042),
    ]:
        a.cone("ice", irad, 0.005, ilen, (ix, 0.04, iz - ilen * 0.5), segs=6, rot=(math.pi, 0.0, 0.2))

    # Anchored mint-teal pennant attached to intact pier ring
    clasp_p = Vector((col_x + 0.14, 0.05, ped_h + col_h - 0.08))
    a.torus("gold", (clasp_p.x, clasp_p.y, clasp_p.z), 0.045, 0.012, segs=12, rot=(math.pi * 0.5, 0.0, 0.0))
    a.pennant("teal", clasp_p, 1.0, span=0.64)
    a.snow_blanket("drift", 0.32, 0.0, spring_z + arch_rz * 0.98, 0.38, 0.16, 0.08, 12, 6, seed=3.1)
    a.export("frost_arch_ruin.glb")


def build_balustrade() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    a.box("snow", (2.14, 0.36, 0.12), (0.0, 0.0, 0.06), 0.022)
    a.box("gold", (2.16, 0.38, 0.030), (0.0, 0.0, 0.135), 0.008)
    for px in (-0.94, 0.94):
        a.box("snow", (0.28, 0.38, 0.72), (px, 0.0, 0.44), 0.026)
        a.box("gold", (0.34, 0.42, 0.065), (px, 0.0, 0.82), 0.014)
        a.cone("gold", 0.068, 0.012, 0.12, (px, 0.0, 0.90), segs=8)
    for bx in (-0.54, -0.18, 0.18, 0.54):
        a.fluted_col("snow", bx, 0.0, 0.15, 0.52, 0.070, 0.054, flutes=6)
        a.torus("gold", (bx, 0.0, 0.41), 0.064, 0.012, segs=12)
    # Miniature pointed lancet arches connecting balusters
    for ax in (-0.72, -0.36, 0.0, 0.36, 0.72):
        a.arch_sweep("snow", 0.16, 0.13, 0.54, 0.055, 0.18, 0.0, 1.0, 10, 0.25, offset_x=ax)
    a.box("snow", (1.72, 0.28, 0.095), (0.0, 0.0, 0.71), 0.024)
    # Smooth continuous wind-draped snow blanket along the top coping (zero bead bumps!)
    a.snow_blanket("drift", -0.08, 0.02, 0.74, 0.84, 0.16, 0.095, 18, 8, seed=1.9)
    a.export("frost_balustrade.glb")


def build_bridge_arched() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    # Full-span 1.16m bridge seating solidly on both banks, height rise 0.14m so units stand cleanly!
    span_x, arch_h, width_y = 1.16, 0.14, 0.88
    # Carved stone abutment shoes at both ends
    for side in (-1.0, 1.0):
        a.box("snow", (0.16, width_y + 0.06, 0.16), (side * (span_x * 0.5 - 0.04), 0.0, -0.02), 0.018)
        a.box("gold", (0.18, width_y + 0.08, 0.024), (side * (span_x * 0.5 - 0.04), 0.0, 0.065), 0.006)
    planks = 11
    for i in range(planks):
        t = (i / (planks - 1)) - 0.5
        x = t * (span_x - 0.08)
        z = arch_h * (1.0 - 4.0 * t * t) + 0.015
        slope = -math.atan(-8.0 * t * arch_h / span_x)
        a.box("wood", (0.096, width_y - 0.04, 0.044), (x, 0.0, z), 0.009, (0.0, slope, 0.0))

    for side_y in (-0.41, 0.41):
        for i in range(8):
            t0, t1 = (i / 8.0) - 0.5, ((i + 1) / 8.0) - 0.5
            tm = (t0 + t1) * 0.5
            xm = tm * span_x
            zm = arch_h * (1.0 - 4.0 * tm * tm) + 0.015
            slope = -math.atan(-8.0 * tm * arch_h / span_x)
            seg_len = span_x / 8.0 + 0.022
            a.box("wood", (seg_len, 0.068, 0.082), (xm, side_y, zm - 0.036), 0.011, (0.0, slope, 0.0))
            a.box("wood", (seg_len, 0.048, 0.042), (xm, side_y, zm + 0.25), 0.009, (0.0, slope, 0.0))
            a.box("gold", (seg_len, 0.030, 0.022), (xm, side_y, zm + 0.13), 0.006, (0.0, slope, 0.0))
        for pt in (-0.47, -0.16, 0.16, 0.47):
            px = pt * span_x
            pz = arch_h * (1.0 - 4.0 * pt * pt) + 0.015
            a.box("wood", (0.066, 0.066, 0.30), (px, side_y, pz + 0.13), 0.010)
            a.box("gold", (0.084, 0.084, 0.038), (px, side_y, pz + 0.295), 0.009)
            a.cone("gold", 0.032, 0.008, 0.055, (px, side_y, pz + 0.34), segs=6)
    a.export("frost_bridge_arched.glb")


def build_crystal_cluster() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    spires = [
        (0.0, 0.0, 0.24, 1.52, (0.06, -0.05, 0.2)),
        (-0.28, 0.16, 0.17, 1.06, (0.24, -0.26, 0.9)),
        (0.26, -0.14, 0.15, 0.94, (-0.18, 0.28, 1.8)),
        (0.18, 0.25, 0.125, 0.74, (0.28, 0.22, 2.5)),
        (-0.21, -0.22, 0.13, 0.80, (-0.25, -0.18, 3.4)),
        (0.36, 0.08, 0.095, 0.54, (-0.34, 0.18, 1.1)),
        (-0.34, -0.04, 0.090, 0.50, (0.32, -0.22, 4.1)),
    ]
    for x, y, r, h, rot in spires:
        rx, ry, rz = rot
        bm = bmesh.new()
        xf = (
            Matrix.Translation((x, y, h * 0.42))
            @ Matrix.Rotation(rz, 4, "Z")
            @ Matrix.Rotation(ry, 4, "Y")
            @ Matrix.Rotation(rx, 4, "X")
        )
        # Double-terminated sharp quartz crystal prism
        bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=6, radius1=r, radius2=r * 0.88, depth=h * 0.62, matrix=xf
        )
        bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=6, radius1=r * 0.88, radius2=0.010, depth=h * 0.34,
            matrix=xf @ Matrix.Translation((0.0, 0.0, h * 0.48))
        )
        a.merge_bm("ice", bm, smooth=False)
    a.torus("gold", (0.0, 0.0, 0.06), 0.38, 0.020, segs=8)
    a.snow_blanket("drift", 0.0, 0.0, 0.0, 0.58, 0.54, 0.14, 14, 14, seed=2.2)
    a.export("frost_crystal_cluster.glb")


def build_snow_drift() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    a.snow_blanket("drift", 0.0, 0.0, -0.01, 0.92, 0.50, 0.32, 22, 14, seed=0.5)
    a.export("frost_snow_drift.glb")


def build_altar_pedestal() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    # Stepped octagonal carved sanctuary altar dais matching anchor_biome_frost.jpg
    a.cone("snow", 0.50, 0.47, 0.07, (0.0, 0.0, 0.035), segs=8)
    a.cone("gold", 0.46, 0.44, 0.022, (0.0, 0.0, 0.080), segs=8)
    a.cone("snow", 0.40, 0.37, 0.075, (0.0, 0.0, 0.125), segs=8)
    a.torus("gold", (0.0, 0.0, 0.168), 0.365, 0.016, segs=8)
    a.export("frost_altar_pedestal.glb")


def build_wall_monolith() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    # Cohesive architectural Gothic shrine bastion wall (0.94 x 0.94 x 1.32m)
    a.box("snow", (0.94, 0.94, 0.16), (0.0, 0.0, 0.08), 0.022)
    a.box("gold", (0.90, 0.90, 0.032), (0.0, 0.0, 0.176), 0.008)
    # Central recessed core + 4 fluted corner colonnettes framing arched lancet alcoves
    a.box("snow", (0.66, 0.66, 0.86), (0.0, 0.0, 0.62), 0.020)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            a.fluted_col("snow", sx * 0.34, sy * 0.34, 0.19, 0.84, 0.105, 0.092, flutes=6)
            a.torus("gold", (sx * 0.34, sy * 0.34, 0.23), 0.106, 0.013, segs=12)
            a.torus("gold", (sx * 0.34, sy * 0.34, 0.99), 0.098, 0.013, segs=12)
    # Pointed gold lancet tracery framing front/back alcoves
    for oy in (-0.35, 0.35):
        a.arch_sweep("gold", 0.25, 0.30, 0.68, 0.042, 0.055, 0.0, 1.0, 16, 0.34, offset_y=oy)
        a.arch_sweep("snow", 0.31, 0.35, 0.68, 0.095, 0.12, 0.0, 1.0, 18, 0.34, offset_y=oy)
    # Molded stepped bastion cornice crown + gold finial band
    a.box("gold", (0.92, 0.92, 0.052), (0.0, 0.0, 1.06), 0.012)
    a.box("snow", (0.95, 0.95, 0.11), (0.0, 0.0, 1.14), 0.024)
    # Hanging crystal icicles along alcove soffits
    for ix, iy, ih in [(-0.14, 0.38, 0.18), (0.0, 0.39, 0.24), (0.14, 0.38, 0.16), (0.0, -0.39, 0.20)]:
        a.cone("ice", 0.024, 0.004, ih, (ix, iy, 0.96 - ih * 0.5), segs=6, rot=(math.pi, 0.0, 0.0))
    # Smooth sculpted snow pillow cap on bastion roof
    a.snow_blanket("drift", 0.0, 0.0, 1.18, 0.46, 0.46, 0.14, 14, 14, seed=4.2)
    a.export("frost_wall_monolith.glb")


def build_stairs() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    # Exact 0.50m-rise 4-step alabaster ceremonial staircase
    steps, total_h, total_d, w = 4, 0.50, 0.52, 0.94
    step_h, step_d = total_h / steps, total_d / steps
    for i in range(steps):
        top_z = (i + 1) * step_h
        back_y = total_d * 0.5
        cur_d = total_d - i * step_d
        cy = back_y - cur_d * 0.5
        a.box("snow", (w - 0.10, cur_d, step_h), (0.0, cy, top_z - step_h * 0.5), 0.012)
        front_y = back_y - cur_d + 0.016
        a.box("gold", (w - 0.14, 0.024, 0.014), (0.0, front_y, top_z - 0.002), 0.004)
    for side in (-1.0, 1.0):
        a.box("snow", (0.09, total_d + 0.02, 0.26), (side * (w * 0.5 - 0.045), 0.0, 0.13), 0.014)
        a.box("gold", (0.10, total_d + 0.01, 0.024), (side * (w * 0.5 - 0.045), 0.0, 0.268), 0.005)
        a.box("snow", (0.11, 0.12, 0.34), (side * (w * 0.5 - 0.045), -total_d * 0.5 + 0.05, 0.17), 0.014)
        a.box("gold", (0.125, 0.135, 0.028), (side * (w * 0.5 - 0.045), -total_d * 0.5 + 0.05, 0.352), 0.006)
    a.snow_blanket("drift", -0.26, -0.14, 0.12, 0.14, 0.09, 0.036, 8, 6, seed=1.5)
    a.export("frost_stairs.glb")


def build_brazier_flame() -> None:
    reset_scene()
    a = AssetPack(make_palette())
    # Carved alabaster & bronze sanctuary fire-bowl
    a.cone("snow", 0.34, 0.28, 0.14, (0.0, 0.0, 0.07), segs=8)
    a.torus("gold", (0.0, 0.0, 0.15), 0.275, 0.018, segs=16)
    a.fluted_col("snow", 0.0, 0.0, 0.15, 0.22, 0.18, 0.14, flutes=8)
    a.cone("iron", 0.14, 0.30, 0.20, (0.0, 0.0, 0.44), segs=12)
    a.torus("gold", (0.0, 0.0, 0.54), 0.305, 0.024, segs=20)
    a.torus("gold", (0.0, 0.0, 0.38), 0.215, 0.016, segs=16)
    a.cone("ember", 0.24, 0.12, 0.08, (0.0, 0.0, 0.53), segs=10)
    for idx in range(5):
        ang = idx * (math.tau / 5.0) + 0.15
        a.flame_ribbon("flame_out", ang, 0.14, 0.52, 0.48 + (idx % 2) * 0.12, 0.10, 0.10)
    for idx in range(3):
        ang = idx * (math.tau / 3.0) + 0.65
        a.flame_ribbon("flame_mid", ang, 0.08, 0.52, 0.42 + (idx % 2) * 0.08, 0.085, 0.07)
    a.flame_ribbon("flame_core", 0.3, 0.02, 0.52, 0.34, 0.068, 0.03)
    a.export("frost_brazier_flame.glb")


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
