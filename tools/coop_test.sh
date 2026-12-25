#!/usr/bin/env bash
# Plays with several copies of the game at once: a dungeon with two heroes over the relay inside the game and with
# three over server/relay, then three heroes out in the world, where one game hangs and is later killed.
# Usage: tools/coop_test.sh [lan|relay|world]. RELAY=<address> tries a relay that is already running. Needs Node.js and `npm ci` in server/relay for the relay part.
set -uo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
pids=()
trap 'kill "${pids[@]}" 2>/dev/null; rm -rf "$work"' EXIT
play() {  # name of the round, address, heroes, what they do
	local round="$1" url="$2" heroes="$3" what="$4" classes=(lancer cleric hunter) levels=(42 35 100) bots=()
	for ((i = 0; i < heroes; i++)); do
		local role=guest; [[ $i == 0 ]] && role=host
		timeout 115 "${GODOT:-godot}" --headless --max-fps 60 res://tests/coop/bot.tscn -- \
			$role "$round$i" "${levels[$i]}" "${classes[$i]}" "$url" "$work/$round.room" "$heroes" "$what" >"$work/$round$i.log" 2>&1 &
		bots+=($!)
	done
	local bad=0
	for pid in "${bots[@]}"; do wait "$pid" || [[ $what == world && $pid == "${bots[0]}" ]] || bad=1; done  # that one is killed
	grep -hE "^COOP|SCRIPT ERROR|^USER" -A3 "$work/$round"*.log | grep -E "COOP|SCRIPT|res://"
	grep -qE "SCRIPT ERROR" "$work/$round"*.log && bad=1
	[[ $(grep -hE "^COOP PASS" "$work/$round"*.log | wc -l) == "$heroes" ]] || bad=1
	[[ $bad == 0 ]] && echo "PASS co-op, $round, $heroes heroes" || echo "FAIL co-op, $round"
	return $bad
}
which="${1:-all}"
relay="${RELAY:-ws://127.0.0.1:18910}"
rounds=()
if [[ $which == all || $which == lan ]]; then play lan "" 2 wood & rounds+=($!); fi
if [[ $which != lan ]]; then
	PORT=18910 node server/relay/server.js >"$work/relay.log" 2>&1 & pids+=($!)
	if [[ $which != world ]]; then play relay "$relay" 3 wood & rounds+=($!); fi
	if [[ $which != relay ]]; then play world "$relay" 3 world & rounds+=($!); fi
fi
bad=0
for pid in "${rounds[@]}"; do wait "$pid" || bad=1; done
exit $bad
