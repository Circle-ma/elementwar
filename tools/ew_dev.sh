#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_DIR="$ROOT_DIR/godot"
DIST_DIR="$ROOT_DIR/dist"

find_godot_bin() {
  local candidates=(
    "${GODOT_BIN:-}"
    "/Applications/Godot.app/Contents/MacOS/Godot"
    "$HOME/Applications/Godot.app/Contents/MacOS/Godot"
    "$(command -v godot 2>/dev/null || true)"
    "$(command -v godot4 2>/dev/null || true)"
  )
  for c in "${candidates[@]}"; do
    if [[ -n "$c" && -x "$c" ]]; then
      printf '%s\n' "$c"
      return 0
    fi
  done
  return 1
}

GODOT_BIN="$(find_godot_bin || true)"
UVX_BIN="${UVX_BIN:-$(command -v uvx 2>/dev/null || printf '%s' "$HOME/.local/bin/uvx")}"

require_godot() {
  if [[ -z "$GODOT_BIN" || ! -x "$GODOT_BIN" ]]; then
    echo "ERROR: Godot 4.7+ executable not found. Install Godot 4.7 or set GODOT_BIN=/path/to/Godot." >&2
    exit 1
  fi
  local cache="$GODOT_DIR/.godot/global_script_class_cache.cfg"
  if [[ ! -f "$cache" ]] || find "$GODOT_DIR/scripts" -name "*.gd" -newer "$cache" -print -quit 2>/dev/null | grep -q .; then
    "$GODOT_BIN" --headless --path "$GODOT_DIR" --import >/dev/null 2>&1 || true
  fi
}

usage() {
  cat <<'EOF'
ELEMENT WARS v5 Unified Toolchain Runner
Usage: ./tools/ew_dev.sh <command> [args...]

Commands:
  play      Launch playable game window directly ([H] Codex, [F2] Sandbox, [F11] Fullscreen)
  check     Run full verification gate (lint + boot + ui-test + test + bench)
  package   Build a clean shareable ZIP archive in dist/ELEMENT-WARS-v5-playtest.zip
  lint      Run gdlint static analysis on godot/scripts and godot/tests
  format    Format GDScript files cleanly with gdformat
  boot      Verify Main.tscn headless parse & boot cleanly
  ui-test   Run end-to-end UI, Tutorial, Sandbox, Relic & coroutine smoke test
  test      Run 4-tier functional, edge-case, tutorial, scenario, and 2,000-step fuzz suite
  bench     Run Tier 5 Naive vs Systemic playability & balance telemetry
  cli       Forward arguments to headless AI Agent CLI (res://tests/agent_cli.gd)
  doctor    Run godot-editor-mcp environment & live bridge diagnostics
  mcp-probe Run live end-to-end MCP JSON-RPC + Godot 4.7 Editor bridge handshake test
  lsp       Start headless GDScript Language Server on 127.0.0.1:6005 for IDE support
  editor    Open the project in Godot Editor (auto-connects MCP addon)
EOF
}

run_godot_checked() {
  require_godot
  local out
  local rc=0
  out="$("$GODOT_BIN" "$@" 2>&1)" || rc=$?
  printf '%s\n' "$out"
  if [[ $rc -ne 0 ]] || printf '%s' "$out" | grep -qE "SCRIPT ERROR:|ERROR: Failed to load|\[FAIL\]"; then
    echo "ERROR: Godot execution reported script or assertion failure!" >&2
    return 1
  fi
}

package_playtest() {
  mkdir -p "$DIST_DIR"
  local stage_root
  stage_root="$(mktemp -d)"
  local bundle="$stage_root/ELEMENT-WARS-v5"
  mkdir -p "$bundle/tools"
  cp "$ROOT_DIR/README.md" "$ROOT_DIR/AGENTS.md" "$ROOT_DIR/manual.md" "$ROOT_DIR/tech_spec.md" "$ROOT_DIR/play_mac.command" "$ROOT_DIR/play_win.bat" "$bundle/"
  cp "$ROOT_DIR/tools/ew_dev.sh" "$bundle/tools/"
  rsync -a --exclude='.godot/' --exclude='.DS_Store' --exclude='export/' "$GODOT_DIR/" "$bundle/godot/"
  chmod +x "$bundle/play_mac.command" "$bundle/tools/ew_dev.sh"
  local out_zip="$DIST_DIR/ELEMENT-WARS-v5-playtest.zip"
  rm -f "$out_zip"
  (cd "$stage_root" && zip -qr "$out_zip" "ELEMENT-WARS-v5")
  rm -rf "$stage_root"
  echo "Packaged clean playtest archive: $out_zip ($(du -h "$out_zip" | awk '{print $1}'))"
}

cmd="${1:-check}"
shift || true

case "$cmd" in
  lint)
    (cd "$GODOT_DIR" && "$UVX_BIN" --from gdtoolkit gdlint scripts tests)
    ;;
  format)
    (cd "$GODOT_DIR" && "$UVX_BIN" --from gdtoolkit gdformat --line-length 120 scripts tests)
    ;;
  boot)
    run_godot_checked --headless --path "$GODOT_DIR" --quit-after 15
    ;;
  ui-test)
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/ui_smoke_test.gd
    ;;
  test)
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd
    ;;
  bench)
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd
    ;;
  cli)
    require_godot
    if [[ "${1:-}" == "--" ]]; then
      shift
    fi
    "$GODOT_BIN" --headless --path "$GODOT_DIR" -s res://tests/agent_cli.gd -- "$@"
    ;;
  doctor)
    "$UVX_BIN" godot-editor-mcp doctor --project "$GODOT_DIR"
    ;;
  mcp-probe)
    GODOT_BIN="$GODOT_BIN" UVX_BIN="$UVX_BIN" python3 "$ROOT_DIR/tools/mcp_probe.py"
    ;;
  lsp)
    require_godot
    echo "Starting headless GDScript LSP on 127.0.0.1:6005 (Ctrl+C to stop)..."
    exec "$GODOT_BIN" --headless --editor --path "$GODOT_DIR" --lsp-port 6005
    ;;
  editor)
    require_godot
    GODOT_MCP_AUTO_REFRESH=1 GODOT_MCP_AUTO_REFRESH_INTERVAL=3 "$GODOT_BIN" --editor --path "$GODOT_DIR" "$@"
    ;;
  play)
    require_godot
    "$GODOT_BIN" --path "$GODOT_DIR" "$@"
    ;;
  package)
    package_playtest
    ;;
  check)
    echo "[1/5] GDScript Static Lint (gdlint)..."
    (cd "$GODOT_DIR" && "$UVX_BIN" --from gdtoolkit gdlint scripts tests)
    echo "[2/5] Headless Scene Boot (Main.tscn)..."
    run_godot_checked --headless --path "$GODOT_DIR" --quit-after 15
    echo "[3/5] End-to-End UI & Sandbox Smoke Test..."
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/ui_smoke_test.gd
    echo "[4/5] 4-Tier Verification & 2,000-Step Fuzz Suite..."
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd
    echo "[5/5] Tier 5 Playability & Balance Telemetry..."
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd
    echo "=== ALL 5 VERIFICATION STAGES PASSED ==="
    ;;
  *)
    usage
    exit 1
    ;;
esac
