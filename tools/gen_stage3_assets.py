#!/usr/bin/env python3
"""Element Wars v5 — Stage 3B Gemini Multi-Pose, Frost Backdrop, VFX Flipbooks & Grimoire UI Generator.

Generates:
  - 3 Hero Cast/Action Poses on NEUTRAL WARM-IVORY studio backdrop (#F2EFE9), matted cleanly via birefnet-general-lite
  - 1 Sunlit Frost Horizon & Studio Backdrop (16:9 2K) anchored to anchor_biome_frost.jpg
  - 4 Paper-Cut Elemental VFX Flipbooks (1024x1024 4x4 grids: fire, ice, spark, smoke)
  - 2 Crisp Seamless/9-Slice Unified Warm-Ivory & Champagne-Gold UI Textures (vector-clean, zero artifacts!)
"""
from __future__ import annotations

import base64
import json
import os
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO = Path(__file__).resolve().parent.parent
RAW_S3 = REPO / "art" / "raw" / "stage3"
UNITS_DIR = REPO / "godot" / "assets" / "papercraft" / "units"
BACKDROPS_DIR = REPO / "godot" / "assets" / "papercraft" / "backdrops"
VFX_DIR = REPO / "godot" / "assets" / "papercraft" / "vfx"
UI_DIR = REPO / "godot" / "assets" / "papercraft" / "ui"
PACK_PATH = REPO / "godot" / "assets" / "papercraft" / "pack_manifest.json"

API_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
API_REVISION = "2026-05-20"
MODEL = "gemini-nano-banana-3"
STYLE_PREFIX = (
    "Studio macro photograph of luxury handcrafted smooth-flowing 3D Japanese papercraft miniature art "
    "(pepakura and layered Tant dyed cotton paper) with micro-embossed matte paper fiber grain, curved pleated layers, "
    "and delicate laser-cut matte champagne-gold foil filigree. Radiant sunlit Frieren meets Fantasian museum aesthetic. "
    "ZERO ink outlines, ZERO black comic lines, ZERO white sticker borders, ZERO text, ZERO letters, ZERO UI."
)


def extract_image_bytes(obj: object) -> bytes | None:
    if isinstance(obj, dict):
        if obj.get("type") == "image" and obj.get("data"):
            return base64.b64decode(str(obj["data"]))
        inline = obj.get("inlineData")
        if isinstance(inline, dict) and inline.get("data"):
            return base64.b64decode(str(inline["data"]))
        for v in obj.values():
            res = extract_image_bytes(v)
            if res:
                return res
    elif isinstance(obj, list):
        for item in reversed(obj):
            res = extract_image_bytes(item)
            if res:
                return res
    return None


def call_nano_banana(api_key: str, prompt: str, refs: list[Path], aspect: str, size: str = "2K") -> bytes:
    contents: list[dict] = [{"type": "text", "text": prompt}]
    for rp in refs:
        if not rp.exists():
            continue
        mime = "image/png" if rp.suffix.lower() == ".png" else "image/jpeg"
        contents.append({"type": "image", "mime_type": mime, "data": base64.b64encode(rp.read_bytes()).decode("utf-8")})
    payload = {
        "model": MODEL,
        "input": contents,
        "response_format": {"type": "image", "aspect_ratio": aspect, "image_size": size},
    }
    req = urllib.request.Request(
        API_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "Api-Revision": API_REVISION,
            "x-goog-api-key": api_key,
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="ignore")[:300]
        # Graceful retry without uppercase size/format quirks if model uses lowercase "2k"
        payload["response_format"]["image_size"] = size.lower()
        req2 = urllib.request.Request(
            API_URL,
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json", "Api-Revision": API_REVISION, "x-goog-api-key": api_key},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req2, timeout=180) as resp2:
                data = json.loads(resp2.read().decode("utf-8"))
        except Exception as exc2:
            raise RuntimeError(f"HTTP {exc.code}: {body} / retry={exc2}") from exc2

    blob = extract_image_bytes(data)
    if not blob:
        raise RuntimeError(f"No image returned by {MODEL}: keys={list(data.keys())}")
    return blob


def save_under_budget(img: Image.Image, path: Path, max_bytes: int = 1_600_000) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True, compress_level=9)
    sz = path.stat().st_size
    if sz <= max_bytes:
        return sz
    arr = np.asarray(img, dtype=np.uint8).copy()
    for shift in (1, 2):
        mask = np.uint8((0xFF << shift) & 0xFF)
        mod = arr.copy()
        if mod.ndim == 3 and mod.shape[2] == 4:
            mod[:, :, :3] = mod[:, :, :3] & mask
        else:
            mod = mod & mask
        Image.fromarray(mod, mode=img.mode).save(path, optimize=True, compress_level=9)
        sz = path.stat().st_size
        if sz <= max_bytes:
            return sz
    return sz


def crop_align_png(rgba: Image.Image, target_h: int = 1080) -> Image.Image:
    arr = np.asarray(rgba)
    ys, xs = np.where(arr[:, :, 3] > 20)
    if len(ys) == 0:
        return rgba
    cropped = rgba.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    scale = target_h / max(1, cropped.height)
    nw = max(16, int(round(cropped.width * scale)))
    resized = cropped.resize((nw, target_h), Image.Resampling.LANCZOS)
    px = max(14, int(round(nw * 0.04)))
    pt = max(14, int(round(target_h * 0.025)))
    pb = max(8, int(round(target_h * 0.015)))
    canvas = Image.new("RGBA", (nw + px * 2, target_h + pt + pb), (0, 0, 0, 0))
    canvas.paste(resized, (px, pt), resized)
    return canvas


def build_ui_textures() -> dict[str, int]:
    """Legacy helper retained for reference; UI 9-slices now come from tools/build_ui_assets.py."""
    print("  [skip] UI frames & icons are now generated by tools/build_ui_assets.py", flush=True)
    return {}


def make_alpha_from_black(img: Image.Image) -> Image.Image:
    """Converts pure-black-background luminous elemental flipbook into clean premultiplied alpha."""
    arr = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    luma = np.max(arr, axis=2)
    alpha = np.clip((luma - 0.04) / 0.88, 0.0, 1.0)
    # Softly un-premultiply RGB so colors stay vivid
    rgb = np.where(alpha[:, :, None] > 0.05, np.clip(arr / np.maximum(alpha[:, :, None], 0.16), 0.0, 1.0), arr)
    out = np.concatenate([rgb, alpha[:, :, None]], axis=2)
    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), mode="RGBA")


def main() -> None:
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        raise SystemExit("ERROR: GEMINI_API_KEY is unset")

    RAW_S3.mkdir(parents=True, exist_ok=True)
    BACKDROPS_DIR.mkdir(parents=True, exist_ok=True)
    VFX_DIR.mkdir(parents=True, exist_ok=True)
    UNITS_DIR.mkdir(parents=True, exist_ok=True)

    from rembg import new_session, remove
    session = new_session("birefnet-general-lite")

    ui_sizes = build_ui_textures()
    print(f"UI_TEXTURES_OK: {ui_sizes}", flush=True)

    # 1. Sunlit Frost Sanctuary Horizon & Studio Backdrop (16:9 2K)
    bd_raw = RAW_S3 / "backdrop_frost_sanctuary.jpg"
    bd_out = BACKDROPS_DIR / "backdrop_frost_sanctuary.png"
    if not bd_raw.exists():
        prompt = (
            f"{STYLE_PREFIX} Wide airy sunlit panoramic horizon backdrop painting for a delicate Japanese snow papercraft miniature diorama. "
            "Inspired by the serene radiant atmosphere of the reference image: soft pastel glacial morning sky blending from pale cerulean zenith "
            "into luminous warm pearl-white sunlit clouds, layered distant folded cotton-paper snow mountain ridges in soft atmospheric lavender-blue haze, "
            "ultra-clean gentle morning light, plenty of calm open breathing space, ZERO foreground characters, ZERO buildings in center, ZERO text, ZERO borders."
        )
        print("Generating backdrop_frost_sanctuary ...", flush=True)
        bd_raw.write_bytes(call_nano_banana(api_key, prompt, [REPO / "art/anchors/anchor_biome_frost.jpg"], "16:9", "2K"))
    bd_im = Image.open(bd_raw).convert("RGB").resize((1920, 1080), Image.Resampling.LANCZOS)
    bd_sz = save_under_budget(bd_im, bd_out, 1_700_000)
    print(f"SAVED {bd_out.name}: {bd_sz // 1024}KB", flush=True)

    # 2. 3 Hero Cast/Action Poses on NEUTRAL WARM-IVORY backdrop (#F2EFE9)
    cast_specs = [
        (
            "hero_storm_forger_cast",
            "hero.storm_forger",
            REPO / "art/raw/hero_storm_forger_front.jpg",
            "Reproduce KAEL faithfully from the reference images in a dramatic dynamic CASTING / STRIKE pose: leaning forward slightly, "
            "raising his ornate antique-gold astrolabe rail-lance forward to channel a surge of translucent golden-yellow and lavender-violet folded-paper lightning ribbons, "
            "flowing royal-cobalt cape billowing boldly behind him.",
        ),
        (
            "hero_frost_alchemist_cast",
            "hero.frost_alchemist",
            REPO / "art/raw/hero_frost_alchemist_front.jpg",
            "Reproduce VELA faithfully from the reference images in a graceful dynamic CASTING pose: extending both delicate hands forward "
            "to unleash an airy swirling spiral of faceted translucent aqua-cyan origami ice crystals, pleated peacock-teal cloak fluttering in the breeze.",
        ),
        (
            "hero_pyro_gale_cast",
            "hero.pyro_gale",
            REPO / "art/raw/hero_pyro_gale_front.jpg",
            "Reproduce SOL faithfully from the reference images in an agile dynamic CASTING pose: sweeping his antique-brass lantern forward "
            "to unleash curling tangerine-orange translucent washi flames wrapped in a bright mint-teal paper wind ribbon, scarlet coat flaring sharply.",
        ),
    ]
    cast_registered = {}
    for cid, vk, ref_p, desc in cast_specs:
        raw_p = RAW_S3 / f"{cid}.jpg"
        out_p = UNITS_DIR / f"{cid}.png"
        if not raw_p.exists():
            prompt = (
                f"{STYLE_PREFIX}\nSUBJECT:\n{desc}\nSTUDIO CAPTURE RULES:\n"
                "Single isolated full-body 3D papercraft figurine standing cleanly with NO pedestal and NO base plinth, "
                "38-degree elevated three-quarter studio camera, soft neutral warm daylight, completely uniform flat seamless warm-ivory studio paper backdrop (#F2EFE9) "
                "with zero props, zero floor seams, zero cast background shadows, zero green or pink screens."
            )
            print(f"Generating {cid} ...", flush=True)
            raw_p.write_bytes(call_nano_banana(api_key, prompt, [REPO / "art/anchors/anchor_heroes.jpg", ref_p], "3:4", "2K"))
        cut = remove(Image.open(raw_p).convert("RGBA"), session=session, post_process_mask=True)
        aligned = crop_align_png(cut, target_h=1024)
        sz = save_under_budget(aligned, out_p, 1_550_000)
        cast_registered[vk] = f"res://assets/papercraft/units/{cid}.png"
        print(f"SAVED {out_p.name}: {sz // 1024}KB", flush=True)

    # 3. 4 Paper-Cut Elemental VFX Flipbooks (4x4 grids, 1024x1024)
    vfx_specs = [
        (
            "vfx_fire_sheet",
            "Clean 4x4 sprite sheet grid (4 columns by 4 rows, exactly 16 evenly spaced isolated square cells) showing a single handcrafted translucent "
            "tangerine-orange and golden-ivory curled Japanese washi paper flame burst blooming from tiny ember (top-left) through dynamic roaring swirl (middle) "
            "to soft dissolving golden paper sparks (bottom-right). STRICT PURE SOLID BLACK (#000000) background, zero grid lines, zero borders, zero text, zero numbers.",
        ),
        (
            "vfx_ice_sheet",
            "Clean 4x4 sprite sheet grid (4 columns by 4 rows, exactly 16 evenly spaced isolated square cells) showing faceted translucent aqua-cyan and snow-white "
            "origami crystal ice shards erupting outward and shattering cleanly from small frost star (top-left) through dramatic crystal burst (middle) "
            "to drifting sparkling ice splinters (bottom-right). STRICT PURE SOLID BLACK (#000000) background, zero grid lines, zero borders, zero text, zero numbers.",
        ),
        (
            "vfx_spark_sheet",
            "Clean 4x4 sprite sheet grid (4 columns by 4 rows, exactly 16 evenly spaced isolated square cells) showing luminous champagne-gold and periwinkle-violet "
            "folded paper-cut lightning bolt shockwave blooming from crisp spark core (top-left) through jagged branching arcs (middle) "
            "to fading luminous static motes (bottom-right). STRICT PURE SOLID BLACK (#000000) background, zero grid lines, zero borders, zero text, zero numbers.",
        ),
        (
            "vfx_smoke_sheet",
            "Clean 4x4 sprite sheet grid (4 columns by 4 rows, exactly 16 evenly spaced isolated square cells) showing delicate layered translucent white-silver and pale-sky "
            "curled Japanese washi paper steam/vapor cloud puffs expanding gently from compact curl (top-left) through airy billowing cloud (middle) "
            "to soft wispy vanishing mist (bottom-right). STRICT PURE SOLID BLACK (#000000) background, zero grid lines, zero borders, zero text, zero numbers.",
        ),
    ]
    for vid, vprompt in vfx_specs:
        raw_p = RAW_S3 / f"{vid}.jpg"
        out_p = VFX_DIR / f"{vid}.png"
        if not raw_p.exists():
            print(f"Generating {vid} ...", flush=True)
            raw_p.write_bytes(call_nano_banana(api_key, vprompt, [], "1:1", "1K"))
        sq = Image.open(raw_p).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        rgba = make_alpha_from_black(sq)
        sz = save_under_budget(rgba, out_p, 1_150_000)
        print(f"SAVED {out_p.name}: {sz // 1024}KB", flush=True)

    # Register cast_texture paths in pack_manifest.json (keep all existing entries untouched!)
    pack = json.loads(PACK_PATH.read_text(encoding="utf-8"))
    entries = pack.get("entries", {})
    for vk, res_path in cast_registered.items():
        if vk in entries and isinstance(entries[vk], dict):
            entries[vk]["cast_texture"] = res_path
    PACK_PATH.write_text(json.dumps(pack, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"UPDATED pack_manifest.json cast_texture entries: {list(cast_registered.keys())}", flush=True)


if __name__ == "__main__":
    main()
