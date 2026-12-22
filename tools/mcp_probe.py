#!/usr/bin/env python3
"""End-to-end live MCP probe for Element Wars v5 + Godot 4.8 Editor MCP Bridge.

Reads the portable MCP launch config directly from .agents/plugins/godot-editor-mcp/mcp_config.json,
starts `godot-editor-mcp` over stdio alongside a temporary headless Godot Editor instance on an
isolated probe port (ws://127.0.0.1:19080), verifies all 20 Element Wars @mcp_tool entries register
with zero rejections, and executes live read-only smoke, preview, and recommend calls.
"""
import json
import os
import select
import shutil
import subprocess
import sys
import time


ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT_DIR = os.path.join(ROOT, "godot")
MCP_CONFIG_PATH = os.path.join(ROOT, ".agents", "plugins", "godot-editor-mcp", "mcp_config.json")
GODOT_BIN = os.environ.get("GODOT_BIN", shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot")
sys.path.insert(0, os.path.dirname(__file__))
import repo_check  # noqa: E402


def _expected_ew_tool_names() -> list[str]:
    return sorted(repo_check.discover_mcp_tool_names())


def _load_mcp_cmd() -> list[str]:
    with open(MCP_CONFIG_PATH, encoding="utf-8") as fh:
        cfg = json.load(fh)
    srv = cfg["mcpServers"]["godot"]
    return [srv["command"], *srv.get("args", [])]


def send_rpc(proc: subprocess.Popen, req: dict) -> None:
    line = json.dumps(req) + "\n"
    assert proc.stdin is not None
    proc.stdin.write(line.encode("utf-8"))
    proc.stdin.flush()


def read_rpc(proc: subprocess.Popen, expected_id: int, timeout: float = 15.0) -> dict:
    assert proc.stdout is not None
    deadline = time.monotonic() + timeout
    fd = proc.stdout.fileno()
    buf = b""
    while time.monotonic() < deadline:
        r, _, _ = select.select([fd], [], [], max(0.05, deadline - time.monotonic()))
        if not r:
            continue
        chunk = os.read(fd, 65536)
        if not chunk:
            break
        buf += chunk
        while b"\n" in buf:
            raw_line, buf = buf.split(b"\n", 1)
            raw_str = raw_line.decode("utf-8", errors="replace").strip()
            if not raw_str:
                continue
            try:
                msg = json.loads(raw_str)
            except json.JSONDecodeError:
                continue
            if msg.get("id") == expected_id:
                return msg
    raise TimeoutError(f"Timed out waiting for MCP response id={expected_id}")


def call_tool(proc: subprocess.Popen, req_id: int, name: str, arguments: dict, timeout: float = 15.0) -> dict:
    send_rpc(proc, {
        "jsonrpc": "2.0",
        "id": req_id,
        "method": "tools/call",
        "params": {"name": name, "arguments": arguments},
    })
    res = read_rpc(proc, req_id, timeout=timeout)
    if res.get("error"):
        return {"ok": False, "rpc_error": res["error"]}
    txt = res.get("result", {}).get("content", [{}])[0].get("text", "")
    try:
        parsed = json.loads(txt)
        return parsed if isinstance(parsed, dict) else {"ok": False, "error": "Non-object MCP tool response", "raw": txt}
    except json.JSONDecodeError as exc:
        return {"ok": False, "error": f"Invalid JSON from MCP tool '{name}': {exc}", "raw": txt}


def main() -> int:
    probe_env = os.environ.copy()
    probe_env["GODOT_MCP_BRIDGE_URL"] = "ws://127.0.0.1:19080"

    mcp_cmd = _load_mcp_cmd()
    mcp_proc = subprocess.Popen(
        mcp_cmd,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        cwd=GODOT_DIR,
        env=probe_env,
    )
    godot_proc = subprocess.Popen(
        [GODOT_BIN, "--editor", "--headless", "--path", GODOT_DIR],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        env=probe_env,
    )

    try:
        # 1. MCP Initialize Handshake
        send_rpc(mcp_proc, {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {
                "protocolVersion": "2024-11-05",
                "capabilities": {},
                "clientInfo": {"name": "ew-mcp-probe", "version": "2.0"},
            },
        })
        init_res = read_rpc(mcp_proc, 1, timeout=15.0)
        srv_info = init_res.get("result", {}).get("serverInfo", {})
        print(f"[ok] MCP server initialized via mcp_config.json: {srv_info.get('name')} v{srv_info.get('version')}")
        send_rpc(mcp_proc, {"jsonrpc": "2.0", "method": "notifications/initialized"})

        # 2. Wait for Godot Editor Addon to connect over isolated probe port ws://127.0.0.1:19080
        next_id = 100
        connected = False
        status_payload: dict = {}
        for _ in range(30):
            next_id += 1
            status_payload = call_tool(mcp_proc, next_id, "godot_health_check", {}, timeout=10.0)
            bridge_state = str(status_payload.get("bridge", "")).lower()
            explicit_flag = status_payload.get("bridge_connected")
            if (
                explicit_flag is True
                or status_payload.get("connected") is True
                or bridge_state == "connected"
                or (explicit_flag is None and status_payload.get("status") in ("ready", "healthy"))
            ):
                connected = True
                break
            time.sleep(0.5)

        if not connected:
            print(f"[fail] Godot Editor addon did not connect within timeout. Last health: {status_payload}")
            return 1
        print(f"[ok] Live Godot Editor bridge connected: {json.dumps(status_payload, ensure_ascii=False)}")

        next_id += 1
        info_json = call_tool(mcp_proc, next_id, "godot_get_server_info", {}, timeout=10.0)
        print(
            f"[ok] Server contract v{info_json.get('contract_version')}, "
            f"godot={info_json.get('godot_version')}, scene={info_json.get('active_scene')}"
        )

        # 3. Enable `project` toolset -> call `godot_project_scan_tools` -> verify EXACT parity + 0 rejections
        next_id += 1
        call_tool(mcp_proc, next_id, "godot_enable_toolset", {"category": "project"}, timeout=10.0)
        next_id += 1
        scan_json = call_tool(mcp_proc, next_id, "godot_project_scan_tools", {}, timeout=10.0)
        rejected = scan_json.get("rejected", [])
        print(f"[ok] godot_project_scan_tools -> count={len(scan_json.get('tools', []))}, rejected={len(rejected)}")
        if rejected:
            print(f"[fail] Rejected @mcp_tool entries: {rejected}")
            return 1

        next_id += 1
        send_rpc(mcp_proc, {"jsonrpc": "2.0", "id": next_id, "method": "tools/list", "params": {}})
        list_res = read_rpc(mcp_proc, next_id, timeout=10.0)
        tools = [t.get("name", "") for t in list_res.get("result", {}).get("tools", [])]
        ew_tools = sorted(t for t in tools if "ew_" in t)
        expected_names = _expected_ew_tool_names()
        missing = [n for n in expected_names if not any(t.endswith(n) for t in ew_tools)]
        unexpected = [t for t in ew_tools if not any(t.endswith(n) for n in expected_names)]
        print(f"[ok] Active MCP tools: {len(tools)} total, Element Wars @mcp_tool entries ({len(ew_tools)}/{len(expected_names)})")
        if missing or unexpected:
            print(f"[fail] MCP tool parity mismatch: missing={missing}, unexpected={unexpected}")
            return 1

        # 4. Execute live Element Wars project MCP tools (smoke, audit_contracts, preview, recommend)
        def _find_tool(suffix: str) -> str:
            return next(t for t in ew_tools if t.endswith(suffix))

        def _unwrap(d: dict) -> dict:
            inner = d.get("result")
            return inner if isinstance(inner, dict) else d

        next_id += 1
        smoke_res = _unwrap(call_tool(mcp_proc, next_id, _find_tool("ew_run_smoke_check"), {}))
        if not smoke_res.get("ok"):
            print(f"[fail] ew_run_smoke_check failed: {smoke_res}")
            return 1
        print(f"[ok] Live MCP ew_run_smoke_check -> checked={smoke_res.get('checked')}, failures={smoke_res.get('failures')}")

        next_id += 1
        audit_res = _unwrap(call_tool(mcp_proc, next_id, _find_tool("ew_audit_contracts"), {}))
        if not audit_res.get("ok"):
            print(f"[fail] ew_audit_contracts failed: {audit_res}")
            return 1
        print(f"[ok] Live MCP ew_audit_contracts -> errors={audit_res.get('error_count')}, events={audit_res.get('events_audited')}")

        next_id += 1
        prev_res = _unwrap(call_tool(mcp_proc, next_id, _find_tool("ew_preview_turn"), {"level": "aqueduct_trial", "include_ascii": False}))
        if not prev_res.get("ok") or prev_res.get("mode") != "END_TURN_PREVIEW":
            print(f"[fail] ew_preview_turn failed: {prev_res}")
            return 1
        print(f"[ok] Live MCP ew_preview_turn -> mode={prev_res.get('mode')}, events={len(prev_res.get('events', []))}")

        next_id += 1
        rec_res = _unwrap(call_tool(mcp_proc, next_id, _find_tool("ew_recommend_actions"), {"level_or_state": "puzzle_flashover", "top_k": 3}))
        if not rec_res.get("ok") or not rec_res.get("recommendations"):
            print(f"[fail] ew_recommend_actions failed: {rec_res}")
            return 1
        top = rec_res["recommendations"][0]
        print(f"[ok] Live MCP ew_recommend_actions -> #1 score={top.get('score')} cmd={top.get('cmd')}")
        return 0
    finally:
        for p in (godot_proc, mcp_proc):
            try:
                p.terminate()
                p.wait(timeout=4)
            except Exception:
                try:
                    p.kill()
                except Exception:
                    pass


if __name__ == "__main__":
    sys.exit(main())
