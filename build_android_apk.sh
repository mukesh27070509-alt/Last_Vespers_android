#!/usr/bin/env bash
set -euo pipefail
mkdir -p build

if command -v godot >/dev/null 2>&1; then
  godot --headless --export-debug "Android" "build/TheLastVespers.apk"
elif command -v godot3 >/dev/null 2>&1; then
  godot3 --headless --export-debug "Android" "build/TheLastVespers.apk"
else
  echo "Godot 3.5 not found in PATH."
  echo "Open project.godot in Godot 3.5 -> Project -> Export -> Android -> Export Project."
  exit 1
fi

echo "APK exported to build/TheLastVespers.apk"
