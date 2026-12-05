#!/usr/bin/env python3
"""Antigravity PreToolUse hook: blocks accidental res:// paths in filesystem file tools."""
import json
import sys
from pathlib import Path


def _resolve_repo_root(payload: dict) -> Path:
    cwd = payload.get("cwd")
    if isinstance(cwd, str) and cwd and (Path(cwd) / "godot").is_dir():
        return Path(cwd)
    for wp in payload.get("workspacePaths", []) or []:
        if isinstance(wp, str) and wp and (Path(wp) / "godot").is_dir():
            return Path(wp)
    return Path(__file__).resolve().parents[4]


def main() -> None:
    try:
        payload = json.load(sys.stdin)
    except Exception:
        print(json.dumps({"decision": "allow"}))
        return

    tool_call = payload.get("toolCall", {}) or {}
    args = tool_call.get("args", {}) or {}
    path = str(args.get("Path", "") or args.get("TargetFile", "") or "")
    if path.startswith("res://") or "/res:" in path:
        rel = path.split("res://", 1)[-1].lstrip("/")
        repo_root = _resolve_repo_root(payload)
        resolved = repo_root / "godot" / rel
        print(
            json.dumps(
                {
                    "decision": "deny",
                    "reason": (
                        f"Filesystem tool received Godot virtual path '{path}'. "
                        f"Use '{resolved}' for file tools, "
                        "or use godot_* MCP tools for res:// paths."
                    ),
                }
            )
        )
        return

    print(json.dumps({"decision": "allow"}))


if __name__ == "__main__":
    main()
