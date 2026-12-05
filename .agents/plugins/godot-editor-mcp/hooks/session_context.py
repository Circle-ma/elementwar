#!/usr/bin/env python3
"""Antigravity SessionStart hook: injects a concise workspace health pulse on turn 0."""
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path


def _resolve_repo_root(payload: dict) -> Path:
    cwd = payload.get("cwd")
    if isinstance(cwd, str) and cwd and (Path(cwd) / "tools" / "ew_dev.sh").is_file():
        return Path(cwd)
    for wp in payload.get("workspacePaths", []) or []:
        if isinstance(wp, str) and wp and (Path(wp) / "tools" / "ew_dev.sh").is_file():
            return Path(wp)
    return Path(__file__).resolve().parents[4]


def _find_godot() -> str:
    for cand in (
        os.environ.get("GODOT_BIN", ""),
        "/Applications/Godot.app/Contents/MacOS/Godot",
        os.path.expanduser("~/Applications/Godot.app/Contents/MacOS/Godot"),
        shutil.which("godot") or "",
        shutil.which("godot4") or "",
    ):
        if cand and os.path.isfile(cand) and os.access(cand, os.X_OK):
            return cand
    return ""


def main() -> None:
    try:
        payload = json.load(sys.stdin)
    except Exception:
        payload = {}

    repo_root = _resolve_repo_root(payload)
    branch = "unknown"
    dirty = 0
    try:
        branch = subprocess.check_output(
            ["git", "rev-parse", "--abbrev-ref", "HEAD"], cwd=str(repo_root), text=True, timeout=2
        ).strip()
        st = subprocess.check_output(["git", "status", "--porcelain"], cwd=str(repo_root), text=True, timeout=2)
        dirty = len([ln for ln in st.splitlines() if ln.strip()])
    except Exception:
        pass

    audit_status = "unknown"
    checker = repo_root / "tools" / "repo_check.py"
    if checker.is_file():
        try:
            proc = subprocess.run(
                [sys.executable, str(checker), "--json"], cwd=str(repo_root), capture_output=True, text=True, timeout=3
            )
            data = json.loads(proc.stdout)
            audit_status = "PASS" if data.get("ok") else f"FAIL ({data.get('error_count', '?')} issues)"
        except Exception:
            pass

    godot_bin = _find_godot()
    godot_status = godot_bin if godot_bin else "NOT FOUND (set GODOT_BIN)"
    msg = (
        f"[Element Wars v5 Agent Pulse] repo={repo_root} | git={branch} (dirty={dirty}) | "
        f"repo_check={audit_status} | godot={godot_status}\n"
        "Fast AI entrypoints: ./tools/ew_dev.sh quick | test --filter=<name> --json | "
        "cli --mode=<schema|inspect|step|preview|recommend|campaign|session|replay|bench|sweep> | repl | snap --level=<id> --out=<png>"
    )
    print(json.dumps({"injectSteps": [{"systemMessage": {"systemMessage": msg}}]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
