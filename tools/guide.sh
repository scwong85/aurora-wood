#!/usr/bin/env bash
# Makes docs/skills.md and docs/media/guide/*.jpg again after the game changed. Usage: tools/guide.sh [part ...]
set -euo pipefail
cd "$(dirname "$0")/.."
parts=("$@")
[[ $# -gt 0 ]] || parts=(text windows blade_sovereign wyrmlord titan sunheart stormcrown dawnkeeper wildheart starpiercer nightweaver wraithdancer skyreaver seraph portraits)
mkdir -p docs/media/guide
part() {
	local script=tools/guide.gd
	[[ $1 != portraits ]] || script=tools/portraits.gd
	xvfb-run -a -s "-screen 0 1280x720x24" "${GODOT:-godot}" --path . --resolution 1280x720 --rendering-driver opengl3 --audio-driver Dummy \
		--fixed-fps 60 -s $script -- "$1" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" -A3 || true
}
export -f part
printf '%s\n' "${parts[@]}" | xargs -P 3 -I{} timeout 60 bash -c 'part {}'
