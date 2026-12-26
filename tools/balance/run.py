#!/usr/bin/env python3
"""Lets tools/balance/bot.gd play fights and prints the tables of docs/balance.md.

  tools/balance/run.py jobs 90 100      every job of these levels: groups, a still boss, health and mana
  tools/balance/run.py clumsy 78 98     the same still boss, played with hesitation
  tools/balance/run.py pace             hours to level 100, coins earned and spent
  tools/balance/run.py sets | boss | company | moves | endless [depth ...]

SEEDS=1,2,3  SECONDS_EACH=40  JOBS=2 (games at once)  GODOT=path
"""
import collections, json, os, statistics, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GODOT = os.environ.get("GODOT", "godot")
SEEDS = [int(s) for s in os.environ.get("SEEDS", "1,2,3").split(",")]
SECONDS = int(os.environ.get("SECONDS_EACH", "40"))
LINES = [l.split() for l in """vanguard blademaster sword_saint blade_sovereign
vanguard lancer dragoon wyrmlord
vanguard crusher earthbreaker titan
spellweaver pyromancer emberlord sunheart
spellweaver frostcaller stormsage stormcrown
spellweaver cleric lightbringer dawnkeeper
ranger hunter wildwarden wildheart
ranger marksman hawkshot starpiercer
ranger fletcher arrowwing seraph
shade nightblade moonshade nightweaver
shade duelist phantom wraithdancer
shade windhover galewing skyreaver""".splitlines()]
# Level: monsters around, and a boss of about that level.
PLACES = {
    10: ("capshroom", "old_tusker"), 20: ("coal_mite,clay_golem", "old_tusker"), 30: ("reed_wraith,bog_toad", "grandmother_oak"),
    45: ("mire_shaman,frost_hare", "tidemother"), 60: ("rime_sentinel,dune_skitter", "aurora_king"),
    75: ("cloud_ram,kite_spirit", "old_sunback"), 90: ("star_gargoyle,glow_fawn", "stargazer"),
    100: ("bramble_knight,owlbear,chimebloom", "aurelion")}


FINAL = [l[3] for l in LINES]


def job_at(line, level):
    return line[0 if level < 30 else 1 if level < 60 else 2 if level < 90 else 3]


def data(name):
    return json.load(open(os.path.join(ROOT, "data", name + ".json")))


def _play(fights):
    done = subprocess.run([GODOT, "--headless", "--path", ROOT, "--fixed-fps", "60", "res://tools/balance/bot.tscn", "--"]
                          + [json.dumps(f) for f in fights], capture_output=True, text=True, timeout=600)
    if "SCRIPT ERROR" in done.stderr + done.stdout:
        text = done.stderr + done.stdout
        sys.exit(text[text.index("SCRIPT ERROR"):][:1500])
    return [json.loads(l[7:]) for l in done.stdout.splitlines() if l.startswith("RESULT ")]


def play(fights):
    """Plays them all, a handful per copy of the game."""
    parts = [fights[i::max(1, len(fights) // 8)] for i in range(max(1, len(fights) // 8))]
    with ThreadPoolExecutor(int(os.environ.get("JOBS", "2"))) as pool:
        return [r for part in pool.map(_play, parts) for r in part]


def mean(rows, key):
    return statistics.mean(r[key] for r in rows) if rows else 0.0


def noise(rows, key):
    return statistics.pstdev(r[key] for r in rows) / max(1e-9, mean(rows, key)) if len(rows) > 1 else 0.0


def group(results, *keys):
    found = collections.defaultdict(list)
    for r in results:
        found[tuple(r.get(k) for k in keys)].append(r)
    return found


def fights(jobs, level, modes=("group", "still"), seconds=None, **more):
    foes, boss = PLACES[level]
    return [dict(job=j, level=level, mode=m, foes=foes if m == "group" else boss, seed=s, seconds=seconds or SECONDS, **more)
            for j in jobs for m in modes for s in SEEDS]


def clumsy(levels):
    """How much each job loses when the player waits up to 0.4 s between actions, and with one hand on the main attack."""
    levels = [int(l) for l in levels] or [60, 100]
    for level in levels:
        names = list(dict.fromkeys(job_at(line, level) for line in LINES))
        keen = group(play(fights(names, level, ("still",))), "job")
        slow = group(play(fights(names, level, ("still",), clumsy=0.4)), "job")
        print(f"\nLevel {level}: damage to one boss that is left when the player hesitates")
        for j in names:
            print(f"{j:16}{mean(slow[(j,)], 'dps')/mean(keen[(j,)], 'dps'):5.0%}")


def jobs(levels):
    levels = [int(l) for l in levels] or [30, 60, 90, 100]
    names = {l: list(dict.fromkeys(job_at(line, l) for line in LINES)) for l in levels}
    found = group(play([f for l in levels for f in fights(names[l], l)]), "level", "job", "mode")
    for level in levels:
        crowd = {j: mean(found[(level, j, "group")], "dps") for j in names[level]}
        still = {j: mean(found[(level, j, "still")], "dps") for j in names[level]}
        a, b = statistics.mean(crowd.values()), statistics.mean(still.values())
        print(f"\nLevel {level}: average damage per second {a:,.0f} in a group, {b:,.0f} to one boss")
        print(f"{'':16}group  noise  kills/min | one boss  noise | both | health lost/min  potions/min  mana bars/min")
        for j in names[level]:
            g, s = found[(level, j, "group")], found[(level, j, "still")]
            print(f"{j:16}{crowd[j]/a:5.0%} {noise(g,'dps'):5.0%} {mean(g,'kpm'):8.0f}   | {still[j]/b:6.0%} {noise(s,'dps'):7.0%} |"
                  f"{(crowd[j]/a*still[j]/b)**.5:5.0%} | {mean(g,'lost'):5.2f} {mean(s,'lost'):5.2f} {mean(g,'hp_potions'):8.1f}"
                  f" {mean(g,'mp'):10.2f} {mean(s,'mp'):.2f}  deaths {sum(r['deaths'] for r in g+s)}")
            if os.environ.get("USED"):
                for rows in (g, s):
                    used = collections.Counter()
                    for r in rows:
                        used.update(r["used"])
                    print("      " + " ".join(f"{k}:{v:.0f}" for k, v in used.most_common(9)))


def boss(names):
    """The real fights, alone, at the level of the boss."""
    monsters = data("monsters")
    names = names or [k for k, v in monsters.items() if v["behavior"] == "boss"]
    todo = [dict(job=job_at(l, monsters[b]["level"]), level=monsters[b]["level"], mode="boss", foes=b, seed=s, seconds=600)
            for b in names for l in LINES for s in SEEDS[:1]]
    _bosses(play(todo), "foes", names)


def _bosses(results, key, order):
    found = group(results, key)
    print(f"\n{key:18} minutes: fastest, middle, slowest job | potions/min  falls per fight")
    for b in order:
        rows = found[(b,)]
        times = sorted((r["time"] if r["won"] else 600) / 60 for r in rows)
        falls = " ".join(f"{r['job']}:{r['deaths']}" for r in rows if r["deaths"])
        print(f"{str(b):18} {times[0]:5.1f} {statistics.median(times):5.1f} {times[-1]:5.1f}   | {mean(rows,'hp_potions'):5.1f} {mean(rows,'deaths'):5.1f}  {falls}")


def moves(_):
    """Health each kind of monster takes per minute from a melee and a ranged job of its level."""
    monsters = data("monsters")
    kinds = [k for k, v in sorted(monsters.items(), key=lambda x: x[1]["level"]) if "boss" not in v and v["level"] >= 5]
    todo = []
    for k in kinds:
        level = max(10, monsters[k]["level"])
        todo += [dict(job=job_at(LINES[i], level), level=level, mode="group", foes=k, seed=SEEDS[0], seconds=30) for i in (0, 4, 7, 9)]
    found = group(play(todo), "foes")
    print("Monster            level  kills/min  health bars lost/min: blademaster frostcaller marksman duelist lines")
    for k in kinds:
        rows = found[(k,)]
        print(f"{k:18} {monsters[k]['level']:4} {mean(rows,'kpm'):8.0f}      " + " ".join(f"{r['lost']:6.2f}" for r in rows))


def sets(_):
    """Class sets at level 100 against shop gear and the Dawncrown Set."""
    gears = ["shop", "crown", "class3", "class4", "class5"]
    found = group(play([f for g in gears for f in fights(FINAL, 100, gear=g)]), "job", "mode", "gear")
    print("\nDamage at level 100, shop gear = 100%")
    print(f"{'':16}" + "".join(f"{m+' '+g:>14}" for m in ("group", "still") for g in gears[1:]))
    for j in FINAL:
        print(f"{j:16}" + "".join(f"{mean(found[(j,m,g)],'dps')/mean(found[(j,m,'shop')],'dps'):14.0%}" for m in ("group", "still") for g in gears[1:]))


def endless(depths):
    """Minutes and falls per run of the Endless Wood by depth, and what the last chest is worth per minute."""
    depths = [int(d) for d in depths] or [1, 5, 10, 20, 30]
    wood = data("dungeons")
    step = wood["steps"][-1]
    names = [FINAL[i] for i in (1, 2, 4, 5, 7, 9)]
    for gear in ("shop", "class5"):
        todo = [dict(job=j, level=100, mode=m, foes=f, seed=SEEDS[0], seconds=t, depth=d, gear=gear) for d in depths for j in names
                for m, f, t in (("group", "bramble_knight,owlbear,chimebloom", 60), ("boss", "stargazer", 240))]
        found = group(play(todo), "depth", "mode")
        print(f"\nEndless Wood in {gear} gear. A run: {step['areas']} areas with {step['crowd']} monsters, 40 s of walking each, and a boss")
        print("depth  monsters/min  boss min  run min   chest  Thread/hour   falls: areas, boss")
        for d in depths:
            crowd, big = found[(d, "group")], found[(d, "boss")]
            kills = mean(crowd, "dps") * 60 / (133333 * wood["growth"]["hp"] ** (d - 1))
            # A fight that was cut short is read off from the damage done.
            health = big[0]["foe_hp"]
            fight = statistics.mean(health / r["dps"] for r in big) / 60
            areas = step["areas"] * step["crowd"] / kills
            time = areas + fight + (step["areas"] + 1) * 40 / 60
            omens = 0 if d < 3 else 1 if d < 6 else 2 if d < 10 else 3
            rich = 1 + wood["growth"]["loot"] * (d - 1) + 0.12 * omens
            falls = mean(crowd, "deaths") * areas, statistics.mean(r["deaths"] / r["time"] * 60 for r in big) * fight
            print(f"{d:5} {kills:11.1f} {fight:10.1f} {time:8.1f} {rich:7.2f} {rich * sum(step['thread']) / 2 / time * 60:10.0f}      {falls[0]:6.1f} {falls[1]:6.1f}")


def pace(_):
    """Hours of fighting to level 100, and coins earned on the way against the gear and potions of the shops."""
    monsters, drops, quests, table = data("monsters"), data("drops"), data("quests"), data("exp_table")
    items = {}
    for name in os.listdir(os.path.join(ROOT, "data", "items")):
        items.update(data("items/" + name[:-5]))
    names = [LINES[i] for i in (0, 4, 7, 9)]
    found = group(play([f for l in PLACES for f in fights(list(dict.fromkeys(job_at(n, l) for n in names)), l, ("group",))]), "level")

    def need(level):
        wall, ease = table["soft_wall_level"], table["ease"]
        way = min(1, max(0, (level - ease["from"]) / (ease["to"] - ease["from"])))
        return table["base"] * min(level, wall) ** table["power"] * table["soft_wall_mult"] ** max(0, level - wall) * ease["factor"] ** way

    share = 0.6  # of the time is spent on monsters; the rest is walking, climbing, loot and windows
    points = {}
    for level, (foes, _) in PLACES.items():
        kinds = foes.split(",")
        coins = statistics.mean(statistics.mean(drops[k]["coins"]) * drops[k]["coin_chance"] for k in kinds)
        exp = statistics.mean(monsters[k]["exp"] for k in kinds)
        points[level] = (mean(found[(level,)], "kpm") * share, exp, coins)

    def at(level, i):
        low = max([l for l in points if l <= level] or [min(points)])
        high = min([l for l in points if l >= level] or [max(points)])
        way = 0 if low == high else (level - low) / (high - low)
        return points[low][i] ** (1 - way) * points[high][i] ** way

    # Quests of a level pay their EXP there.
    paid = collections.Counter()
    gift = collections.Counter()
    for quest in quests.values():
        paid[quest.get("level", 1)] += quest["rewards"].get("exp", 0)
        gift[quest.get("level", 1)] += quest["rewards"].get("coins", 0)
    total, purse, minutes = 0.0, 0.0, {}
    print("level  kills/min  EXP/min  minutes for the level  hours so far  coins/min  coins earned so far")
    for level in range(1, 100):
        minutes[level] = max(0.0, need(level) - paid[level]) / (at(level, 0) * at(level, 1))
        total += minutes[level]
        purse += minutes[level] * at(level, 0) * at(level, 2) + gift[level]
        if (level + 1) % 10 == 0 or level == 1:
            print(f"{level + 1:5} {at(level, 0):9.0f} {at(level, 0) * at(level, 1):9,.0f} {minutes[level]:16.1f} {total / 60:18.1f} {at(level, 0) * at(level, 2):12,.0f} {purse:16,.0f}")
    print("\nA full outfit from the shops (weapon, hat, top, trousers, boots, gloves), and what making it costs in coins")
    recipes = data("recipes")
    for tier in ("fen", "frost", "sunweave", "stormglass", "starforged", "dawnwood"):
        parts = [f"{tier}_{p}" for p in ("sword", "heavy_hat", "heavy_top", "trousers", "boots", "gloves")]
        print(f"{tier:12} level {items[parts[0]]['level']}: {sum(items[p]['price'] for p in parts):10,}   made: {sum(recipes[p]['coins'] for p in parts):9,.0f} coins,"
              f" {sum(recipes[p]['needs'].get('dream_dust', 0) for p in parts)} Dust, {sum(recipes[p]['needs'].get('dream_thread', 0) for p in parts)} Thread")


def company(_):
    """Bosses of the story brought to the level of a stronger party. Every hero deals about what one hero deals alone."""
    monsters = data("monsters")
    names = [k for k, v in monsters.items() if "boss" in v]
    todo = [dict(job=FINAL[i], level=100, mode="boss", foes=b, to=100, seed=SEEDS[0], seconds=240) for b in names for i in (1, 4, 7)]
    found = group(play(todo), "foes")
    print("Boss at level 100     health       alone  2 heroes  4 heroes (minutes)   falls")
    for b in names:
        rows = found[(b,)]
        alone = statistics.mean(r["foe_hp"] / r["dps"] for r in rows) / 60
        print(f"{b:18} {rows[0]['foe_hp']:12,.0f} {alone:8.1f} {alone*1.7/2:8.1f} {alone*3.1/4:8.1f}   {mean(rows,'deaths'):8.1f}")


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in globals():
        sys.exit(__doc__)
    globals()[sys.argv[1]](sys.argv[2:])
