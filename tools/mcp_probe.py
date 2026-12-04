#!/usr/bin/env python3
"""End-to-end live MCP probe for Element Wars v5 + Godot 4.7 Editor MCP Bridge.

Starts `uvx godot-editor-mcp` over stdio and a temporary headless Godot Editor instance
with the `godot_mcp` addon active, waits for WebSocket bridge connection, enables the
`project_tools` toolset, invokes `godot_project_ew_run_smoke_check`, and tears down cleanly.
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
GODOT_BIN = os.environ.get("GODOT_BIN", shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot")
UVX_BIN = os.environ.get("UVX_BIN", shutil.which("uvx") or os.path.expanduser("~/.local/bin/uvx"))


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


def main() -> int:
    probe_env = os.environ.copy()
    probe_env["GODOT_MCP_BRIDGE_URL"] = "ws://127.0.0.1:19080"

    mcp_proc = subprocess.Popen(
        [UVX_BIN, "godot-editor-mcp"],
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
                "clientInfo": {"name": "ew-mcp-probe", "version": "1.0"},
            },
        })
        init_res = read_rpc(mcp_proc, 1, timeout=15.0)
        srv_info = init_res.get("result", {}).get("serverInfo", {})
        print(f"[ok] MCP server initialized: {srv_info.get('name')} v{srv_info.get('version')}")

        send_rpc(mcp_proc, {"jsonrpc": "2.0", "method": "notifications/initialized"})

        # 2. Wait for Godot Editor Addon to connect over isolated probe port ws://127.0.0.1:19080
        connected = False
        status_payload = {}
        for _ in range(30):
            send_rpc(mcp_proc, {
                "jsonrpc": "2.0",
                "id": 2,
                "method": "tools/call",
                "params": {"name": "godot_health_check", "arguments": {}},
            })
            st_res = read_rpc(mcp_proc, 2, timeout=10.0)
            content = st_res.get("result", {}).get("content", [])
            if content and content[0].get("type") == "text":
                try:
                    status_payload = json.loads(content[0]["text"])
                except Exception:
                    status_payload = {"raw": content[0]["text"]}
                bridge_state = str(status_payload.get("bridge", "")).lower()
                if (
                    status_payload.get("bridge_connected")
                    or status_payload.get("connected")
                    or bridge_state == "connected"
                    or status_payload.get("status") in ("ok", "ready", "healthy")
                ):
                    connected = True
                    break
            time.sleep(0.5)

        if not connected:
            print(f"[fail] Godot Editor addon did not connect within timeout. Last health: {status_payload}")
            return 1
        print(f"[ok] Live Godot Editor bridge connected: {json.dumps(status_payload, ensure_ascii=False)}")

        # Fetch server info & active toolsets
        send_rpc(mcp_proc, {
            "jsonrpc": "2.0",
            "id": 21,
            "method": "tools/call",
            "params": {"name": "godot_get_server_info", "arguments": {}},
        })
        info_res = read_rpc(mcp_proc, 21, timeout=10.0)
        info_txt = info_res.get("result", {}).get("content", [{}])[0].get("text", "{}")
        try:
            info_json = json.loads(info_txt)
            print(f"[ok] Server contract v{info_json.get('contract_version')}, godot={info_json.get('godot_version')}, scene={info_json.get('active_scene')}")
        except Exception:
            print(f"[ok] Server info: {info_txt[:200]}")

        # 3. Enable `project` toolset -> call `godot_project_scan_tools` -> verify & run `ew_run_smoke_check`!
        send_rpc(mcp_proc, {
            "jsonrpc": "2.0",
            "id": 3,
            "method": "tools/call",
            "params": {"name": "godot_enable_toolset", "arguments": {"category": "project"}},
        })
        read_rpc(mcp_proc, 3, timeout=10.0)

        send_rpc(mcp_proc, {
            "jsonrpc": "2.0",
            "id": 31,
            "method": "tools/call",
            "params": {"name": "godot_project_scan_tools", "arguments": {}},
        })
        scan_res = read_rpc(mcp_proc, 31, timeout=10.0)
        scan_txt = scan_res.get("result", {}).get("content", [{}])[0].get("text", "{}")
        print(f"[ok] godot_project_scan_tools -> {scan_txt}")

        send_rpc(mcp_proc, {"jsonrpc": "2.0", "id": 4, "method": "tools/list", "params": {}})
        list_res = read_rpc(mcp_proc, 4, timeout=10.0)
        tools = [t.get("name", "") for t in list_res.get("result", {}).get("tools", [])]
        ew_tools = [t for t in tools if "ew_" in t]
        print(f"[ok] Active MCP tools: {len(tools)} total, Element Wars @mcp_tool entries ({len(ew_tools)}): {ew_tools}")
        if not ew_tools:
            print("[fail] No Element Wars @mcp_tool functions registered after godot_project_scan_tools!")
            return 1

        if len(ew_tools) < 9:
            print(f"[fail] Expected all 9 EW MCP tools, got {ew_tools}")
            return 1

        # 4. Execute live Element Wars project MCP smoke tool (`ew_run_smoke_check`)
        smoke_tool = next((t for t in ew_tools if t.endswith("ew_run_smoke_check")), ew_tools[0])
        send_rpc(mcp_proc, {
            "jsonrpc": "2.0",
            "id": 5,
            "method": "tools/call",
            "params": {"name": smoke_tool, "arguments": {}},
        })
        call_res = read_rpc(mcp_proc, 5, timeout=15.0)
        call_txt = call_res.get("result", {}).get("content", [{}])[0].get("text", "")
        print(f"[ok] Live MCP call {smoke_tool} -> {call_txt}")
        try:
            call_json = json.loads(call_txt)
            if isinstance(call_json, dict) and call_json.get("ok") is False:
                print(f"[fail] {smoke_tool} returned ok=false: {call_json}")
                return 1
        except json.JSONDecodeError:
            pass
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
