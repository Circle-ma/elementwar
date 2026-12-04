#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_DIR="$ROOT_DIR/godot"

find_godot() {
  local candidates=(
    "${GODOT_BIN:-}"
    "/Applications/Godot.app/Contents/MacOS/Godot"
    "$HOME/Applications/Godot.app/Contents/MacOS/Godot"
    "$(ls -d "$HOME"/Downloads/Godot*.app/Contents/MacOS/Godot 2>/dev/null | head -n 1 || true)"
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

GODOT_BIN="$(find_godot || true)"
if [[ -z "$GODOT_BIN" ]]; then
  osascript -e 'display dialog "尚未在電腦中找到 Godot 4.7+！\n\n請先至 https://godotengine.org/download 下載 Godot 4.7（Standard 版免安裝，拖進「應用程式」即可），再雙擊本檔案啟動 ELEMENT WARS v5。" buttons {"前往下載頁面", "關閉"} default button 1' \
    && open "https://godotengine.org/download/macos/" || true
  exit 1
fi

exec "$GODOT_BIN" --path "$GODOT_DIR"
