#!/usr/bin/env bash
# Exports the Windows game and packs it into downloads/.
# It is zipped because GitHub rejects files over 100 MB. Needs zip and the Godot export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
mkdir -p build/windows downloads
touch build/.gdignore downloads/.gdignore
"$godot" --headless --import
"$godot" --headless --export-release Windows build/windows/AuroraWood.exe
rm -f downloads/AuroraWood-windows.zip
# The DLL is for direct lines between friends. It has to stay beside the game.
(cd build/windows && zip -q9 ../../downloads/AuroraWood-windows.zip AuroraWood.exe libwebrtc_native.windows.template_release.x86_64.dll)
ls -lh downloads
