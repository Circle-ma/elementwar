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

run_gdtool() {
  local tool="$1"
  shift
  if command -v "$tool" >/dev/null 2>&1; then
    (cd "$GODOT_DIR" && "$tool" "$@")
  else
    (cd "$GODOT_DIR" && "$UVX_BIN" --from gdtoolkit "$tool" "$@")
  fi
}

require_godot() {
  if [[ -z "$GODOT_BIN" || ! -x "$GODOT_BIN" ]]; then
    echo "ERROR: Godot 4.8+ executable not found. Install Godot 4.8 or set GODOT_BIN=/path/to/Godot." >&2
    exit 1
  fi
  local cache="$GODOT_DIR/.godot/global_script_class_cache.cfg"
  if [[ ! -f "$cache" ]] || find "$GODOT_DIR/scripts" "$GODOT_DIR/tests" "$GODOT_DIR/assets" "$GODOT_DIR/shaders" \
    \( -name "*.gd" -o -name "*.png" -o -name "*.jpg" -o -name "*.svg" -o -name "*.glb" -o -name "*.ogg" -o -name "*.ttf" -o -name "*.gdshader" \) \
    -newer "$cache" -print -quit 2>/dev/null | grep -q .; then
    "$GODOT_BIN" --headless --path "$GODOT_DIR" --import >/dev/null 2>&1 || true
  fi
}

usage() {
  cat <<'EOF'
ELEMENT WARS v5 Unified Agent-Native Toolchain Runner
Usage: ./tools/ew_dev.sh <command> [args...]

Commands:
  play          Launch playable game window directly ([H] Codex, [F2] Sandbox, [F11] Fullscreen)
  quick         Fast AI dev gate (24-check static audit + lint + boot + smoke)
  check         Run full 6-stage gate (audit + lint + boot + ui-test + test + bench)
  audit         Run static DAG, UID, MCP parity, budget, portability & level audit [--json]
  smoke         Run pure-JSON serializer & level roundtrip smoke check (cli --mode=smoke)
  package       Build a clean shareable ZIP archive in dist/ELEMENT-WARS-v5-playtest.zip
  export        Compile standalone builds: export [all|mac|win] [--no-release] -> dist/ (+ auto GitHub Release if gh logged in)
  release       Upload dist/ ZIPs + SHA256SUMS.txt to GitHub Releases: release [tag] (uses gh CLI)
  lint          Run gdlint static analysis on godot/scripts and godot/tests
  format        Format GDScript files cleanly with gdformat (pass --check to verify only)
  boot          Verify Main.tscn headless parse & boot cleanly
  ui-test       Run end-to-end UI, Tutorial, Sandbox, Relics & Agent UI Snapshot smoke test
  test          Run modular 4-tier test & 18-invariant fuzz suite ([--list] [--tier=...] [--filter=...] [--fuzz-steps=N] [--json])
  bench         Run Tier 5 Naive vs Systemic playability & 6-axis diversity telemetry ([--json])
  cli           Forward arguments to pure-JSON/ASCII headless AI Agent CLI (res://tests/agent_cli.gd)
  repl          Start persistent JSONL stdin/stdout headless Agent server (sub-2ms per request)
  snap          Capture visual PNG screenshot + pure-JSON UI layout & defect telemetry ([--level=...] [--size=WxH] [--out=png] [--headless-audit])
  art           AI Asset-as-Code pipeline: art <status|gen|process|verify> [args...]
  install-hooks Install portable git pre-commit and pre-push verification hooks
  doctor        Run environment, repo_check & live godot-editor-mcp diagnostics [--json]
  mcp-probe     Run live end-to-end MCP JSON-RPC + Godot 4.8 Editor bridge handshake test (verifies all 20 EW tools)
  lsp           Start headless GDScript Language Server on 127.0.0.1:6005 for IDE support
  editor        Open the project in Godot Editor (auto-connects MCP addon)
EOF
}

GODOT_FAIL_RE="SCRIPT ERROR:|ERROR: Failed to load|Parse Error:|USER ERROR:|ASSERTION FAILED|\[FAIL\]"

run_godot_checked() {
  require_godot
  local out
  local rc=0
  out="$("$GODOT_BIN" --no-header "$@" 2>&1)" || rc=$?
  printf '%s\n' "$out"
  if [[ $rc -ne 0 ]] || printf '%s' "$out" | grep -qE "$GODOT_FAIL_RE"; then
    echo "ERROR: Godot execution reported script or assertion failure!" >&2
    return 1
  fi
}

run_godot_stage_bg() {
  local log_file="$1"
  shift
  local rc=0
  "$GODOT_BIN" --no-header "$@" >"$log_file" 2>&1 || rc=$?
  if [[ $rc -ne 0 ]] || grep -qE "$GODOT_FAIL_RE" "$log_file"; then
    return 1
  fi
  return 0
}

package_playtest() {
  mkdir -p "$DIST_DIR"
  local stage_root
  stage_root="$(mktemp -d)"
  local bundle="$stage_root/ELEMENT-WARS-v5"
  mkdir -p "$bundle/tools"
  cp "$ROOT_DIR/README.md" "$ROOT_DIR/AGENTS.md" "$ROOT_DIR/manual.md" "$ROOT_DIR/tech_spec.md" "$ROOT_DIR/play_mac.command" "$ROOT_DIR/play_win.bat" "$bundle/"
  cp "$ROOT_DIR/tools/ew_dev.sh" "$ROOT_DIR/tools/repo_check.py" "$bundle/tools/"
  rsync -a --exclude='.godot/' --exclude='.DS_Store' --exclude='export/' "$GODOT_DIR/" "$bundle/godot/"
  chmod +x "$bundle/play_mac.command" "$bundle/tools/ew_dev.sh" "$bundle/tools/repo_check.py"
  local out_zip="$DIST_DIR/ELEMENT-WARS-v5-playtest.zip"
  rm -f "$out_zip"
  (cd "$stage_root" && zip -qr "$out_zip" "ELEMENT-WARS-v5")
  rm -rf "$stage_root"
  echo "Packaged clean playtest archive: $out_zip ($(du -h "$out_zip" | awk '{print $1}'))"
}

write_checksums() {
  local sum_file="$DIST_DIR/SHA256SUMS.txt"
  local files=()
  for f in "$DIST_DIR/ELEMENT-WARS-v5-macOS.zip" "$DIST_DIR/ELEMENT-WARS-v5-Windows.zip"; do
    [[ -f "$f" ]] && files+=("$(basename "$f")")
  done
  [[ ${#files[@]} -eq 0 ]] && return 0
  if command -v shasum >/dev/null 2>&1; then
    (cd "$DIST_DIR" && shasum -a 256 "${files[@]}" > "$sum_file")
  elif command -v sha256sum >/dev/null 2>&1; then
    (cd "$DIST_DIR" && sha256sum "${files[@]}" > "$sum_file")
  else
    return 0
  fi
  echo "  >> Checksums: $sum_file"
}

publish_github_release() {
  local tag="${1:-}"
  if [[ -z "$tag" ]]; then
    local app_ver
    app_ver="$(sed -nE 's/^application\/short_version="([^"]+)"/\1/p' "$GODOT_DIR/export_presets.cfg" | head -n 1 || true)"
    tag="v${app_ver:-5.0.0}-$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null || date +%Y%m%d)"
  fi
  local assets=()
  for f in "$DIST_DIR/ELEMENT-WARS-v5-macOS.zip" "$DIST_DIR/ELEMENT-WARS-v5-Windows.zip" "$DIST_DIR/SHA256SUMS.txt"; do
    [[ -f "$f" ]] && assets+=("$f")
  done
  if [[ ${#assets[@]} -eq 0 ]]; then
    echo "ERROR: No release archives found in $DIST_DIR. Run './tools/ew_dev.sh export' first." >&2
    exit 1
  fi
  if ! command -v gh >/dev/null 2>&1; then
    echo "ERROR: 'gh' CLI not installed. Install with 'brew install gh && gh auth login', or push tag '$tag' to trigger .github/workflows/release.yml." >&2
    exit 1
  fi
  if ! gh auth status >/dev/null 2>&1; then
    echo "ERROR: 'gh' CLI not authenticated. Run 'gh auth login', or push tag '$tag' to trigger .github/workflows/release.yml." >&2
    exit 1
  fi
  if gh release view "$tag" >/dev/null 2>&1; then
    echo "[release] Updating existing GitHub Release '$tag'..."
    gh release upload "$tag" "${assets[@]}" --clobber
  else
    echo "[release] Creating GitHub Release '$tag'..."
    gh release create "$tag" "${assets[@]}" \
      --title "ELEMENT WARS v5 ($tag)" \
      --generate-notes \
      --latest
  fi
  echo "=== GITHUB RELEASE PUBLISHED: $tag ==="
}

export_builds() {
  local target="all"
  local auto_release=1
  local arg
  for arg in "$@"; do
    case "$arg" in
      --no-release) auto_release=0 ;;
      all|mac|win) target="$arg" ;;
      *)
        echo "Usage: ./tools/ew_dev.sh export [all|mac|win] [--no-release]" >&2
        exit 1
        ;;
    esac
  done
  require_godot
  local gver_full gver_tpl tpl_dir
  gver_full="$("$GODOT_BIN" --version 2>/dev/null | head -n 1)"
  gver_tpl="$(printf '%s' "$gver_full" | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?\.[a-zA-Z0-9]+).*/\1/')"
  if [[ "$(uname -s)" == "Darwin" ]]; then
    tpl_dir="$HOME/Library/Application Support/Godot/export_templates/$gver_tpl"
  else
    tpl_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$gver_tpl"
  fi
  if [[ ! -d "$tpl_dir" ]]; then
    echo "ERROR: Godot export templates not found at $tpl_dir (detected version: $gver_full)" >&2
    exit 1
  fi

  if [[ "$target" == "all" || "$target" == "mac" ]]; then
    echo "[export 1/2] Exporting macOS Universal release build..."
    local mac_dir="$DIST_DIR/mac"
    local mac_app="$mac_dir/ELEMENT WARS v5.app"
    local mac_zip="$DIST_DIR/ELEMENT-WARS-v5-macOS.zip"
    rm -rf "$mac_app" "$mac_zip"
    mkdir -p "$mac_dir"
    "$GODOT_BIN" --headless --path "$GODOT_DIR" --export-release "macOS" "$mac_app"
    if [[ ! -d "$mac_app" ]]; then
      echo "ERROR: macOS export did not produce $mac_app" >&2
      exit 1
    fi
    if command -v ditto >/dev/null 2>&1; then
      ditto -c -k --sequesterRsrc --keepParent "$mac_app" "$mac_zip"
    else
      (cd "$mac_dir" && zip -qry "$mac_zip" "ELEMENT WARS v5.app")
    fi
    echo "  >> macOS app: $mac_app ($(du -sh "$mac_app" | awk '{print $1}'))"
    echo "  >> macOS zip: $mac_zip ($(du -h "$mac_zip" | awk '{print $1}'))"
  fi

  if [[ "$target" == "all" || "$target" == "win" ]]; then
    echo "[export 2/2] Exporting Windows Desktop x86_64 standalone .exe..."
    local win_dir="$DIST_DIR/windows"
    local win_exe="$win_dir/ELEMENT-WARS-v5.exe"
    local win_zip="$DIST_DIR/ELEMENT-WARS-v5-Windows.zip"
    rm -f "$win_exe" "$win_zip"
    mkdir -p "$win_dir"
    "$GODOT_BIN" --headless --path "$GODOT_DIR" --export-release "Windows Desktop" "$win_exe"
    if [[ ! -f "$win_exe" ]]; then
      echo "ERROR: Windows export did not produce $win_exe" >&2
      exit 1
    fi
    (cd "$win_dir" && zip -q "$win_zip" "ELEMENT-WARS-v5.exe")
    echo "  >> Windows exe: $win_exe ($(du -h "$win_exe" | awk '{print $1}'))"
    echo "  >> Windows zip: $win_zip ($(du -h "$win_zip" | awk '{print $1}'))"
  fi
  write_checksums
  echo "=== STANDALONE EXPORT COMPLETE ==="
  if [[ "$auto_release" -eq 1 ]]; then
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
      publish_github_release ""
    else
      echo "  [note] GitHub Release upload skipped locally (gh not logged in)."
      echo "         Run 'gh auth login' + './tools/ew_dev.sh release <tag>', OR 'git tag vX.Y.Z && git push --tags' (runs .github/workflows/release.yml)."
    fi
  fi
}

run_snap() {
  require_godot
  local headless_only=1
  local size_val="1600x900"
  local fwd_args=()
  local arg
  for arg in "$@"; do
    case "$arg" in
      --out=*)
        headless_only=0
        local raw_out="${arg#--out=}"
        if [[ "$raw_out" != /* && "$raw_out" != res://* && "$raw_out" != user://* ]]; then
          raw_out="$PWD/$raw_out"
        fi
        fwd_args+=("--out=$raw_out")
        ;;
      --headless-audit)
        headless_only=1
        fwd_args+=("$arg")
        ;;
      --size=*)
        size_val="${arg#--size=}"
        fwd_args+=("$arg")
        ;;
      *)
        fwd_args+=("$arg")
        ;;
    esac
  done
  if [[ "$headless_only" -eq 1 ]]; then
    "$GODOT_BIN" --no-header --headless --path "$GODOT_DIR" -s res://tests/ui_snapshot.gd -- "${fwd_args[@]}"
  else
    "$GODOT_BIN" --no-header --audio-driver Dummy --windowed --resolution "$size_val" --path "$GODOT_DIR" -s res://tests/ui_snapshot.gd -- "${fwd_args[@]}"
  fi
}

run_doctor() {
  if [[ "${1:-}" == "--json" ]]; then
    local gver=""
    if [[ -n "$GODOT_BIN" && -x "$GODOT_BIN" ]]; then
      gver="$("$GODOT_BIN" --version 2>/dev/null | head -n 1 || true)"
    fi
    local audit_json
    audit_json="$(python3 "$ROOT_DIR/tools/repo_check.py" --json || true)"
    local pre_commit_ok="false"
    local pre_push_ok="false"
    [[ -x "$ROOT_DIR/.git/hooks/pre-commit" ]] && cmp -s "$ROOT_DIR/.git/hooks/pre-commit" "$ROOT_DIR/tools/hooks/pre-commit" && pre_commit_ok="true"
    [[ -x "$ROOT_DIR/.git/hooks/pre-push" ]] && cmp -s "$ROOT_DIR/.git/hooks/pre-push" "$ROOT_DIR/tools/hooks/pre-push" && pre_push_ok="true"
    GODOT_BIN="$GODOT_BIN" GVER="$gver" UVX_BIN="$UVX_BIN" AUDIT_JSON="$audit_json" \
      PRE_COMMIT_OK="$pre_commit_ok" PRE_PUSH_OK="$pre_push_ok" python3 - <<'PY'
import json, os, re, shutil
audit = {}
try:
    audit = json.loads(os.environ.get("AUDIT_JSON", "{}"))
except Exception:
    audit = {"ok": False}
gbin = os.environ.get("GODOT_BIN", "")
gver = os.environ.get("GVER", "")
uvx = os.environ.get("UVX_BIN", "")
mv = re.match(r"(\d+)\.(\d+)", gver)
ver_ok = bool(mv and (int(mv.group(1)), int(mv.group(2))) >= (4, 8))
print(json.dumps({
    "ok": bool(gbin) and ver_ok and bool(audit.get("ok", False)),
    "godot_bin": gbin,
    "godot_version": gver,
    "godot_version_ok": ver_ok,
    "uvx_available": bool(uvx and os.path.exists(uvx)) or bool(shutil.which("uvx")),
    "gdlint_local": bool(shutil.which("gdlint")),
    "git_hooks_synced": {
        "pre_commit": os.environ.get("PRE_COMMIT_OK") == "true",
        "pre_push": os.environ.get("PRE_PUSH_OK") == "true",
    },
    "repo_check": audit,
}, ensure_ascii=False, indent=2))
PY
    return 0
  fi
  "$UVX_BIN" godot-editor-mcp doctor --project "$GODOT_DIR"
}

install_git_hooks() {
  if [[ ! -d "$ROOT_DIR/.git/hooks" ]]; then
    echo "ERROR: Not a git repository ($ROOT_DIR/.git/hooks missing)" >&2
    exit 1
  fi
  chmod +x "$ROOT_DIR/tools/hooks/pre-commit" "$ROOT_DIR/tools/hooks/pre-push"
  ln -sf "$ROOT_DIR/tools/hooks/pre-commit" "$ROOT_DIR/.git/hooks/pre-commit"
  ln -sf "$ROOT_DIR/tools/hooks/pre-push" "$ROOT_DIR/.git/hooks/pre-push"
  echo "Installed git hooks: pre-commit & pre-push -> tools/hooks/"
}

cmd="${1:-check}"
shift || true

case "$cmd" in
  lint)
    run_gdtool gdlint scripts tests
    ;;
  format)
    run_gdtool gdformat --line-length 140 "$@" scripts tests
    ;;
  audit)
    python3 "$ROOT_DIR/tools/repo_check.py" "$@"
    ;;
  smoke)
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/agent_cli.gd -- --mode=smoke
    ;;
  boot)
    run_godot_checked --headless --path "$GODOT_DIR" --quit-after 15
    ;;
  ui-test)
    run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/ui_smoke_test.gd
    ;;
  test)
    require_godot
    if [[ "${1:-}" == "--" ]]; then
      shift
    fi
    if printf '%s\n' "$@" | grep -qE "^(--json|--list)$"; then
      "$GODOT_BIN" --no-header --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd -- "$@"
    elif [[ $# -gt 0 ]]; then
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd -- "$@"
    else
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd
    fi
    ;;
  bench)
    require_godot
    if [[ "${1:-}" == "--" ]]; then
      shift
    fi
    if printf '%s\n' "$@" | grep -qE "^--json$"; then
      "$GODOT_BIN" --no-header --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd -- "$@"
    elif [[ $# -gt 0 ]]; then
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd -- "$@"
    else
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd
    fi
    ;;
  cli)
    require_godot
    if [[ "${1:-}" == "--" ]]; then
      shift
    fi
    "$GODOT_BIN" --no-header --headless --path "$GODOT_DIR" -s res://tests/agent_cli.gd -- "$@"
    ;;
  repl)
    require_godot
    exec "$GODOT_BIN" --no-header --headless --path "$GODOT_DIR" -s res://tests/agent_cli.gd -- --mode=repl
    ;;
  snap)
    run_snap "$@"
    ;;
  art)
    local_uv="${UV_BIN:-$(command -v uv 2>/dev/null || printf '%s' "$HOME/.local/bin/uv")}"
    sub="${1:-status}"
    shift || true
    case "$sub" in
      status)
        "$local_uv" run --script "$ROOT_DIR/tools/art_gen.py" --status "$@"
        ;;
      gen)
        "$local_uv" run --script "$ROOT_DIR/tools/art_gen.py" "$@"
        ;;
      process)
        "$local_uv" run --script "$ROOT_DIR/tools/art_process.py" "$@"
        ;;
      verify)
        python3 "$ROOT_DIR/tools/repo_check.py"
        mkdir -p "$ROOT_DIR/art/qa/snaps"
        run_snap --level=aqueduct_trial --size=1600x900 --out="$ROOT_DIR/art/qa/snaps/v_aqueduct.png"
        run_snap --level=oil_bridge_ambush --size=1600x900 --out="$ROOT_DIR/art/qa/snaps/v_arid.png"
        run_snap --level=gale_altar --size=1600x900 --out="$ROOT_DIR/art/qa/snaps/v_frost.png"
        run_snap --level=boss_furnace --size=1600x900 --pulse-preview --out="$ROOT_DIR/art/qa/snaps/v_boss.png"
        echo "Visual QA snapshots saved under art/qa/snaps/"
        ;;
      *)
        echo "Usage: ./tools/ew_dev.sh art <status|gen|process|verify> [args...]" >&2
        exit 1
        ;;
    esac
    ;;
  install-hooks)
    install_git_hooks
    ;;
  quick)
    echo "[1/4] Static Repo, DAG, Portability & MCP Audit..."
    python3 "$ROOT_DIR/tools/repo_check.py"
    require_godot
    local_tmp="$(mktemp -d)"
    bg_pids=()
    trap 'for p in "${bg_pids[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$local_tmp"' EXIT INT TERM
    run_gdtool gdlint scripts tests >"$local_tmp/lint.log" 2>&1 &
    pid_lint=$!
    run_godot_stage_bg "$local_tmp/boot.log" --headless --path "$GODOT_DIR" --quit-after 15 &
    pid_boot=$!
    run_godot_stage_bg "$local_tmp/smoke.log" --headless --path "$GODOT_DIR" -s res://tests/agent_cli.gd -- --mode=smoke &
    pid_smoke=$!
    bg_pids=("$pid_lint" "$pid_boot" "$pid_smoke")
    failed_stages=()
    echo "[2/4] GDScript Static Lint (gdlint)..."
    wait "$pid_lint" || failed_stages+=("lint")
    cat "$local_tmp/lint.log"
    echo "[3/4] Headless Scene Boot (Main.tscn)..."
    wait "$pid_boot" || failed_stages+=("boot")
    if [[ -s "$local_tmp/boot.log" ]]; then cat "$local_tmp/boot.log"; fi
    echo "[4/4] Serializer & Schema Roundtrip Smoke (cli --mode=smoke)..."
    if ! wait "$pid_smoke"; then
      failed_stages+=("smoke")
      cat "$local_tmp/smoke.log"
    fi
    if [[ ${#failed_stages[@]} -gt 0 ]]; then
      echo "ERROR: Fast AI verification failed (stages: ${failed_stages[*]})!" >&2
      exit 1
    fi
    echo "=== FAST AI VERIFICATION PASSED ==="
    ;;
  doctor)
    run_doctor "$@"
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
  export)
    export_builds "$@"
    ;;
  release)
    publish_github_release "${1:-}"
    ;;
  check)
    echo "[1/6] Static Repo, DAG, Portability & MCP Audit..."
    python3 "$ROOT_DIR/tools/repo_check.py"
    if [[ "${1:-}" == "--sequential" ]]; then
      echo "[2/6] GDScript Static Lint (gdlint)..."
      run_gdtool gdlint scripts tests
      echo "[3/6] Headless Scene Boot (Main.tscn)..."
      run_godot_checked --headless --path "$GODOT_DIR" --quit-after 15
      echo "[4/6] End-to-End UI, Sandbox & Agent Snapshot Smoke Test..."
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/ui_smoke_test.gd
      echo "[5/6] 4-Tier Verification & 2,000-Step 18-Invariant Fuzz Suite..."
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd
      echo "[6/6] Tier 5 Playability & Balance Telemetry..."
      run_godot_checked --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd
    else
      require_godot
      local_tmp="$(mktemp -d)"
      bg_pids=()
      trap 'for p in "${bg_pids[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$local_tmp"' EXIT INT TERM
      run_gdtool gdlint scripts tests >"$local_tmp/lint.log" 2>&1 &
      pid_lint=$!
      run_godot_stage_bg "$local_tmp/boot.log" --headless --path "$GODOT_DIR" --quit-after 15 &
      pid_boot=$!
      run_godot_stage_bg "$local_tmp/ui.log" --headless --path "$GODOT_DIR" -s res://tests/ui_smoke_test.gd &
      pid_ui=$!
      run_godot_stage_bg "$local_tmp/test.log" --headless --path "$GODOT_DIR" -s res://tests/test_runner.gd &
      pid_test=$!
      run_godot_stage_bg "$local_tmp/bench.log" --headless --path "$GODOT_DIR" -s res://tests/playability_bench.gd &
      pid_bench=$!
      bg_pids=("$pid_lint" "$pid_boot" "$pid_ui" "$pid_test" "$pid_bench")
      failed_stages=()
      echo "[2/6] GDScript Static Lint (gdlint)..."
      wait "$pid_lint" || failed_stages+=("lint")
      cat "$local_tmp/lint.log"
      echo "[3/6] Headless Scene Boot (Main.tscn)..."
      wait "$pid_boot" || failed_stages+=("boot")
      if [[ -s "$local_tmp/boot.log" ]]; then cat "$local_tmp/boot.log"; fi
      echo "[4/6] End-to-End UI, Sandbox & Agent Snapshot Smoke Test..."
      wait "$pid_ui" || failed_stages+=("ui-test")
      cat "$local_tmp/ui.log"
      echo "[5/6] 4-Tier Verification & 2,000-Step 18-Invariant Fuzz Suite..."
      wait "$pid_test" || failed_stages+=("test")
      cat "$local_tmp/test.log"
      echo "[6/6] Tier 5 Playability & Balance Telemetry..."
      wait "$pid_bench" || failed_stages+=("bench")
      cat "$local_tmp/bench.log"
      if [[ ${#failed_stages[@]} -gt 0 ]]; then
        echo "ERROR: Verification stages failed: ${failed_stages[*]}!" >&2
        exit 1
      fi
    fi
    echo "=== ALL 6 VERIFICATION STAGES PASSED ==="
    ;;
  *)
    usage
    exit 1
    ;;
esac
