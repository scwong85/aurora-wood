#!/usr/bin/env python3
"""Lets whole parties fight bosses of the Shifting Wood: one copy of the game for each hero, joined over the local network.

  tools/balance/party.py <level> <boss>[,<boss>...] [heroes, such as 1,2,3,4]

Never more than four copies run at once. JOBS_OF=cleric,hunter,... picks the heroes. DEAF=1: nobody does what the boss asks.
MEASURE=1: normal speed, and how much work a frame is: the middle, the worst in a hundred, the worst. GODOT=path
"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run

PARTY = [run.LINES[i] for i in (0, 5, 6, 9)]  # sword, cleric, hunter, stars
_port = 18950


def fight(level, boss, heroes, port, work):
    names = os.environ["JOBS_OF"].split(",") if "JOBS_OF" in os.environ else [run.job_at(l, level) for l in PARTY]
    room = os.path.join(work, f"{port}.room")
    games = [subprocess.Popen([run.GODOT, "--headless", "--max-fps", "180", "--path", run.ROOT, "res://tools/balance/party.tscn", "--",
                               "host" if i == 0 else "guest", f"P{port}{i}", str(level), names[i], "", room, str(heroes), boss, str(port)],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) for i in range(heroes)]
    found = []
    for game in games:
        try:
            text = game.communicate(timeout=240)[0]
        except subprocess.TimeoutExpired:
            game.kill()
            text = game.communicate()[0]
        if "SCRIPT ERROR" in text:
            print(text[text.index("SCRIPT ERROR"):][:500])
        found += [json.loads(l[7:]) for l in text.splitlines() if l.startswith("RESULT ")]
    return level, boss, heroes, found


def main(level, bosses, sizes=(1, 2, 3, 4)):
    todo = [(level, b, n) for b in bosses for n in sizes]
    # One and three heroes, two and two, or four: always four copies at most.
    rounds = []
    for one in sorted(todo, key=lambda t: -t[2]):
        for r in rounds:
            if sum(t[2] for t in r) + one[2] <= 4:
                r.append(one)
                break
        else:
            rounds.append([one])
    print("level boss              heroes  minutes  falls in all  potions each")
    port = _port
    with tempfile.TemporaryDirectory() as work, ThreadPoolExecutor(4) as pool:
        for r in rounds:
            tasks = []
            for one in r:
                port += 1
                tasks.append(pool.submit(fight, *one, port, work))
            for level, boss, heroes, found in (t.result() for t in tasks):
                if len(found) < heroes:
                    print(f"{level:5} {boss:18} {heroes:4}   only {len(found)} finished")
                    continue
                time = max(f["time"] for f in found) / 60
                falls = ", ".join(f"{f['job']} {f['falls']}" for f in found if f["falls"])
                print(f"{level:5} {boss:18} {heroes:4} {time:9.1f}{'' if found[0]['won'] else '+'} {sum(f['falls'] for f in found):8}"
                      f" {sum(f['potions'] for f in found)/heroes:12.1f}   {falls}", flush=True)
                for f in found if "MEASURE" in os.environ else []:
                    print("     ", f["job"], {k: [round(x * 1000, 1) if k in ("process", "physics") else round(x) for x in v] for k, v in f["frames"].items()})


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(int(sys.argv[1]), sys.argv[2].split(","), [int(n) for n in sys.argv[3].split(",")] if len(sys.argv) > 3 else (1, 2, 3, 4))
