#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""Element Wars v5 - Anchor-Locked AI Art Generator (Gemini Nano Banana 3).

Reads art/manifest.json, loads GEMINI_API_KEY from environment or untracked .env,
and generates consistent 3D Japanese papercraft assets using multimodal anchor
references via the official Gemini Interactions REST API.

Usage:
  uv run --script tools/art_gen.py --status
  uv run --script tools/art_gen.py --group=anchors
  uv run --script tools/art_gen.py --group=stage1_units --concurrency=3
  uv run --script tools/art_gen.py --id=hero_storm_forger_front --force
  uv run --script tools/art_gen.py --group=stage1_units --dry-run
"""
from __future__ import annotations

import argparse
import base64
import concurrent.futures
import hashlib
import json
import mimetypes
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "art" / "manifest.json"
RAW_DIR = ROOT / "art" / "raw"
CACHE_PATH = RAW_DIR / ".gen_cache.json"
API_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
API_REVISION = "2026-05-20"


def load_api_key() -> str:
    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if key:
        return key
    env_file = ROOT / ".env"
    if env_file.exists():
        for raw_line in env_file.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k.strip() == "GEMINI_API_KEY":
                val = v.strip().strip('"').strip("'")
                if val:
                    return val
    return ""


def load_manifest() -> dict:
    return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))


def load_cache() -> dict:
    if CACHE_PATH.exists():
        try:
            return json.loads(CACHE_PATH.read_text(encoding="utf-8"))
        except Exception:
            return {}
    return {}


def save_cache(cache: dict) -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    CACHE_PATH.write_text(json.dumps(cache, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def compose_prompt(manifest: dict, asset: dict) -> str:
    kind = asset.get("kind", "unit")
    prefix = manifest.get("style_prefix", "").strip()
    core = asset.get("prompt", "").strip()
    if kind == "unit":
        suffix = manifest.get("unit_studio_suffix", "").format(
            chroma_name=asset.get("chroma_name", "pastel green"),
            chroma_hex=asset.get("chroma_hex", "#48B870"),
        )
        return f"{prefix}\n\nSUBJECT:\n{core}\n\nSTUDIO CAPTURE RULES:\n{suffix}"
    if kind == "tarot":
        suffix = manifest.get("tarot_suffix", "")
        return f"{prefix}\n\nTAROT RELIC SUBJECT:\n{core}\n\nCARD FORMAT:\n{suffix}"
    if kind == "portrait":
        suffix = manifest.get("portrait_suffix", "")
        return f"{prefix}\n\nPORTRAIT SUBJECT:\n{core}\n\nFRAMING:\n{suffix}"
    if kind == "icon":
        suffix = manifest.get("icon_suffix", "")
        return f"{prefix}\n\nEMBLEM SUBJECT:\n{core}\n\nBADGE FORMAT:\n{suffix}"
    if kind == "material":
        suffix = manifest.get("material_suffix", "")
        return f"{core}\n\nSEAMLESS TEXTURE CAPTURE RULES:\n{suffix}"
    # anchor or custom diorama
    return f"{prefix}\n\n{core}"


def target_raw_path(asset: dict) -> Path:
    if asset.get("output_rel"):
        return ROOT / asset["output_rel"]
    return RAW_DIR / f"{asset['id']}.jpg"


def find_existing_raw(asset: dict) -> Path | None:
    if asset.get("output_rel"):
        p = ROOT / asset["output_rel"]
        return p if p.exists() else None
    for ext in ("png", "jpg", "jpeg", "webp"):
        p = RAW_DIR / f"{asset['id']}.{ext}"
        if p.exists():
            return p
    return None


def prompt_hash(model: str, full_prompt: str, ref_paths: list[Path], aspect: str, size: str) -> str:
    h = hashlib.sha256()
    h.update(f"{model}|{aspect}|{size}|".encode("utf-8"))
    h.update(full_prompt.encode("utf-8"))
    for rp in ref_paths:
        h.update(b"|REF:")
        h.update(str(rp.relative_to(ROOT)).encode("utf-8"))
        if rp.exists():
            h.update(hashlib.sha256(rp.read_bytes()).digest())
    return h.hexdigest()[:16]


def extract_image(obj: object) -> tuple[str, str] | None:
    if isinstance(obj, dict):
        if obj.get("type") == "image" and obj.get("data"):
            return str(obj["data"]), str(obj.get("mime_type", "image/png"))
        inline = obj.get("inlineData")
        if isinstance(inline, dict) and inline.get("data"):
            return str(inline["data"]), str(inline.get("mimeType", "image/png"))
        for v in obj.values():
            res = extract_image(v)
            if res:
                return res
    elif isinstance(obj, list):
        for item in reversed(obj):
            res = extract_image(item)
            if res:
                return res
    return None


def generate_one(
    asset: dict,
    manifest: dict,
    api_key: str,
    model: str,
    cache: dict,
    force: bool,
    dry_run: bool,
    size_override: str = "",
) -> dict:
    aid = asset["id"]
    full_prompt = compose_prompt(manifest, asset)
    aspect = str(asset.get("aspect_ratio", "1:1"))
    default_sz = str(manifest.get("default_image_size", "2K")) if asset.get("kind") in ("unit", "material") else "1K"
    img_size = size_override or str(asset.get("image_size", default_sz))
    ref_rels = list(asset.get("anchor_refs", []))
    ref_paths: list[Path] = []
    missing_refs: list[str] = []
    for rel in ref_rels:
        p = ROOT / rel
        if p.exists():
            ref_paths.append(p)
        else:
            missing_refs.append(rel)

    if missing_refs and not dry_run:
        return {"id": aid, "status": "error", "error": f"Missing anchor_refs: {missing_refs}"}

    phash = prompt_hash(model, full_prompt, ref_paths, aspect, img_size)
    existing = find_existing_raw(asset)
    cached = cache.get(aid, {})
    if not force and existing is not None and cached.get("hash") == phash:
        return {
            "id": aid,
            "status": "cached",
            "path": str(existing.relative_to(ROOT)),
            "hash": phash,
        }

    if dry_run:
        return {
            "id": aid,
            "status": "dry_run",
            "model": model,
            "aspect_ratio": aspect,
            "image_size": img_size,
            "refs": [str(p.relative_to(ROOT)) for p in ref_paths],
            "missing_refs": missing_refs,
            "prompt_chars": len(full_prompt),
        }

    inputs: list[dict] = [{"type": "text", "text": full_prompt}]
    for rp in ref_paths:
        mime, _ = mimetypes.guess_type(str(rp))
        inputs.append({
            "type": "image",
            "mime_type": mime or "image/jpeg",
            "data": base64.b64encode(rp.read_bytes()).decode("ascii"),
        })

    payload = {
        "model": model,
        "input": inputs,
        "response_format": {
            "type": "image",
            "aspect_ratio": aspect,
            "image_size": img_size,
        },
    }

    last_err = ""
    for attempt in range(1, 4):
        t0 = time.time()
        req = urllib.request.Request(
            API_URL,
            data=json.dumps(payload).encode("utf-8"),
            headers={
                "x-goog-api-key": api_key,
                "Content-Type": "application/json",
                "Api-Revision": API_REVISION,
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                data = json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            err_body = e.read().decode("utf-8", errors="replace")[:400]
            last_err = f"HTTP {e.code}: {err_body}"
            if e.code in (429, 500, 502, 503, 504) and attempt < 3:
                time.sleep(2.5 * attempt)
                continue
            return {"id": aid, "status": "error", "error": last_err}
        except Exception as e:
            last_err = f"EXC: {e}"
            if attempt < 3:
                time.sleep(2.0 * attempt)
                continue
            return {"id": aid, "status": "error", "error": last_err}

        found = extract_image(data)
        if not found:
            last_err = f"No image in response keys={list(data.keys())}"
            if attempt < 3:
                time.sleep(2.0)
                continue
            return {"id": aid, "status": "error", "error": last_err}

        b64, mime = found
        raw_bytes = base64.b64decode(b64)
        out_path = target_raw_path(asset)
        if not asset.get("output_rel"):
            ext = "jpg" if ("jpeg" in mime or "jpg" in mime) else "png"
            out_path = RAW_DIR / f"{aid}.{ext}"
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_bytes(raw_bytes)
        dt = round(time.time() - t0, 2)
        return {
            "id": aid,
            "status": "generated",
            "path": str(out_path.relative_to(ROOT)),
            "bytes": len(raw_bytes),
            "mime": mime,
            "elapsed_sec": dt,
            "hash": phash,
            "model": model,
        }
    return {"id": aid, "status": "error", "error": last_err}


def print_status(manifest: dict, as_json: bool) -> int:
    pack_path = ROOT / "godot" / "assets" / "papercraft" / "pack_manifest.json"
    pack = json.loads(pack_path.read_text(encoding="utf-8")) if pack_path.exists() else {}
    entries = pack.get("entries", {})
    rows = []
    counts = {"total": 0, "raw_ready": 0, "processed_ready": 0, "anchors_ready": 0}
    for a in manifest.get("assets", []):
        counts["total"] += 1
        raw_p = find_existing_raw(a)
        is_anchor = a.get("kind") == "anchor"
        if raw_p is not None:
            counts["raw_ready"] += 1
            if is_anchor:
                counts["anchors_ready"] += 1
        vk = a.get("visual_key", "")
        facing = a.get("facing", "front")
        proc_ok = False
        if not is_anchor and vk in entries:
            ent = entries[vk]
            tex_key = "back_texture" if facing == "back" else "texture"
            rel_res = str(ent.get(tex_key, ""))
            if rel_res.startswith("res://"):
                proc_ok = (ROOT / "godot" / rel_res[6:]).exists()
        if proc_ok:
            counts["processed_ready"] += 1
        rows.append({
            "id": a["id"],
            "group": a.get("group", ""),
            "kind": a.get("kind", ""),
            "image_size": a.get("image_size", "1K"),
            "visual_key": vk,
            "raw": str(raw_p.relative_to(ROOT)) if raw_p else None,
            "processed": proc_ok,
        })
    if as_json:
        print(json.dumps({"ok": True, "counts": counts, "assets": rows}, ensure_ascii=False, indent=2))
    else:
        print(f"Art Manifest Status: total={counts['total']} | raw={counts['raw_ready']} | processed={counts['processed_ready']}")
        for r in rows:
            mark = "OK" if (r["processed"] or (r["kind"] == "anchor" and r["raw"])) else ("RAW" if r["raw"] else "MISS")
            print(f"  [{mark:4s}] {r['image_size']:3s} {r['group']:15s} {r['id']:34s} {r['visual_key']}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Element Wars v5 AI Art Generator")
    parser.add_argument("--status", action="store_true", help="Report asset readiness")
    parser.add_argument("--json", action="store_true", help="Emit JSON output")
    parser.add_argument("--group", default="", help="Comma-separated manifest groups to generate")
    parser.add_argument("--id", default="", help="Comma-separated asset IDs to generate")
    parser.add_argument("--model", default="", help="Override Gemini image model")
    parser.add_argument("--size", default="", help="Override image_size (e.g. 1K, 2K)")
    parser.add_argument("--concurrency", type=int, default=3, help="Max parallel API calls")
    parser.add_argument("--force", action="store_true", help="Regenerate even if cached")
    parser.add_argument("--dry-run", action="store_true", help="Preview prompts & refs without API calls")
    args = parser.parse_args()

    manifest = load_manifest()
    if args.status:
        return print_status(manifest, args.json)

    model = args.model or os.environ.get("EW_ART_MODEL") or manifest.get("default_model", "gemini-nano-banana-3")
    api_key = load_api_key()
    if not api_key and not args.dry_run:
        print("ERROR: GEMINI_API_KEY not found in environment or .env", file=sys.stderr)
        return 2

    want_groups = {g.strip() for g in args.group.split(",") if g.strip()}
    want_ids = {i.strip() for i in args.id.split(",") if i.strip()}
    selected = []
    for a in manifest.get("assets", []):
        if want_ids and a["id"] in want_ids:
            selected.append(a)
        elif want_groups and a.get("group", "") in want_groups:
            selected.append(a)
        elif not want_ids and not want_groups:
            selected.append(a)

    if not selected:
        print("No assets matched filters.", file=sys.stderr)
        return 1

    cache = load_cache()
    results = []
    # Anchors may depend on earlier anchors; run anchors sequentially in manifest order.
    seq_items = [a for a in selected if a.get("kind") == "anchor"]
    par_items = [a for a in selected if a.get("kind") != "anchor"]

    for a in seq_items:
        res = generate_one(a, manifest, api_key, model, cache, args.force, args.dry_run, args.size)
        results.append(res)
        if res.get("status") == "generated":
            cache[a["id"]] = {"hash": res["hash"], "model": model, "path": res["path"]}
            save_cache(cache)
        if not args.json:
            print(f"[{res['status'].upper():9s}] {res['id']}: {res.get('path') or res.get('error') or res.get('refs')}", flush=True)

    if par_items:
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.concurrency)) as ex:
            futs = [
                ex.submit(generate_one, a, manifest, api_key, model, cache, args.force, args.dry_run, args.size)
                for a in par_items
            ]
            for fut in concurrent.futures.as_completed(futs):
                res = fut.result()
                results.append(res)
                if res.get("status") == "generated":
                    cache[res["id"]] = {"hash": res["hash"], "model": model, "path": res["path"]}
                    save_cache(cache)
                if not args.json:
                    extra = f"{res.get('path')} ({res.get('elapsed_sec', 0)}s)" if res["status"] == "generated" else str(res.get("path") or res.get("error") or "")
                    print(f"[{res['status'].upper():9s}] {res['id']}: {extra}", flush=True)

    errors = [r for r in results if r.get("status") == "error"]
    if args.json:
        print(json.dumps({"ok": len(errors) == 0, "model": model, "results": results}, ensure_ascii=False, indent=2))
    return 0 if not errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
