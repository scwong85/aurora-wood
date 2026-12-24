#!/usr/bin/env bash
# Exports the Windows and Linux games and packs them into downloads/.
# Archives are needed because GitHub rejects files over 100 MB. Needs zip and the Godot export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
mkdir -p build/windows build/linux downloads
touch build/.gdignore downloads/.gdignore
"$godot" --headless --import
"$godot" --headless --export-release Windows build/windows/AuroraWood.exe &
windows=$!
"$godot" --headless --export-release Linux build/linux/AuroraWood.x86_64 &
linux=$!
wait "$windows"
wait "$linux"
rm -f downloads/AuroraWood-windows.zip downloads/AuroraWood-linux.tar.gz
(cd build/windows && zip -q9 ../../downloads/AuroraWood-windows.zip AuroraWood.exe) &
windows=$!
tar -C build/linux --owner=0 --group=0 -czf downloads/AuroraWood-linux.tar.gz AuroraWood.x86_64
wait "$windows"
ls -lh downloads
