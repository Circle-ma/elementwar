#!/usr/bin/env python3
"""Antigravity PostToolUse hook: ultra-fast (<50ms) static repo audit after code/level edits.

Returns {} (silent pass) when clean; injects concise diagnostics only if an edit introduced a
DAG violation, portability regression, file-line budget breach, MCP parity error, or invalid level JSON.
"""
import json
import subprocess
import sys
from pathlib import Path


WATCHED_SEGMENTS = (
    "/godot/scripts/", "/godot/tests/", "/godot/levels/", "/godot/shaders/",
    "/godot/assets/", "/art/manifest.json", "/.agents/", "/tools/",
)
WATCHED_ROOT_DOCS = ("/README.md", "/AGENTS.md", "/manual.md", "/tech_spec.md")


def _resolve_repo_root(payload: dict) -> Path:
    cwd = payload.get("cwd")
    if isinstance(cwd, str) and cwd and (Path(cwd) / "tools" / "repo_check.py").is_file():
        return Path(cwd)
    for wp in payload.get("workspacePaths", []) or []:
        if isinstance(wp, str) and wp and (Path(wp) / "tools" / "repo_check.py").is_file():
            return Path(wp)
    return Path(__file__).resolve().parents[4]


def main() -> None:
    try:
        payload = json.load(sys.stdin)
    except Exception:
        print("{}")
        return

    if payload.get("error"):
        print("{}")
        return

    args = (payload.get("toolCall", {}) or {}).get("args", {}) or {}
    path = str(args.get("Path", "") or args.get("TargetFile", "") or "")
    norm = path.replace("\\", "/")
    watched = any(seg in norm for seg in WATCHED_SEGMENTS) or any(norm.endswith(doc) for doc in WATCHED_ROOT_DOCS)
    if not path or not watched:
        print("{}")
        return

    repo_root = _resolve_repo_root(payload)
    checker = repo_root / "tools" / "repo_check.py"
    if not checker.is_file():
        print("{}")
        return

    try:
        proc = subprocess.run(
            [sys.executable, str(checker), "--json"],
            cwd=str(repo_root),
            capture_output=True,
            text=True,
            timeout=4,
        )
        data = json.loads(proc.stdout)
    except Exception:
        print("{}")
        return

    if data.get("ok", True):
        print("{}")
        return

    lines = [
        f"Edit to '{path}' succeeded, BUT static repo audit (tools/repo_check.py) detected {data.get('error_count', 0)} issue(s):"
    ]
    for check_name, errs in (data.get("checks", {}) or {}).items():
        for err in errs[:8]:
            lines.append(f"  - [{check_name}] {err}")
        if len(errs) > 8:
            lines.append(f"  - [{check_name}] ... (+{len(errs) - 8} more)")
    print(json.dumps({"overwriteResult": "\n".join(lines)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
