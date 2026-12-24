#!/usr/bin/env bash
# Records the README GIFs. Needs xvfb-run and ffmpeg. Usage: tools/gifs.sh [scene ...]
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p docs/media
[[ $# -gt 0 ]] || set -- meadow mine boss
for scene in "$@"; do
	(
		mkdir -p "$work/$scene"
		xvfb-run -a -s "-screen 0 960x540x24" "${GODOT:-godot}" --rendering-driver opengl3 --audio-driver Dummy \
			--resolution 960x540 --fixed-fps 60 -s tools/demo.gd -- "$scene" "$work/$scene" >/dev/null 2>&1
		ffmpeg -v error -y -framerate 15 -i "$work/$scene/%04d.png" \
			-vf "scale=640:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
			"docs/media/$scene.gif"
	) &
done
wait
