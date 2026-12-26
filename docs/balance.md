# Balance

How the numbers of the game were measured, what was changed because of it, and what only a person can judge.

## Method

`tools/balance/bot.gd` plays real fights in the real game code, without a window. It plays every job line by its own rules: it parries, dives,
charges, vents Heat, shatters, marks, aims and strikes from behind. `tools/balance/run.py` starts the fights and prints the tables.

```
tools/balance/run.py jobs 75     # about a minute or two with three games at once (JOBS=3)
tools/balance/run.py             # lists the other tables
```

- The hero wears gear from the shops of that level. Skill points go to the main attack of each job first, then evenly.
- **Group** is six ordinary monsters that come back. **Boss** is one target with the health of a boss that hits back now and then.
- Each number is the average of three fights of 40 seconds. The same fight again gives about 1 to 5% more or less for a boss (up to 10%
  for the Crusher line), and 5 to 20% for a group. Small differences in a group mean nothing.
- 100% is the average of all jobs of that level. "Both" is the middle of group and boss. Elements were left out.

## Jobs against each other

The weakest and the strongest job of each level, group and boss together:

| Level | Weakest before | Strongest before | Weakest now | Strongest now |
| --- | --- | --- | --- | --- |
| 10 | 76% Shade | 126% Vanguard | 82% Ranger | 122% Vanguard |
| 20 | 80% Vanguard | 119% Shade | 91% Vanguard | 113% Shade |
| 30 | 68% Blademaster | 130% Marksman | 79% Blademaster | 114% Marksman |
| 45 | 69% Lancer | 123% Marksman | 84% Lancer | 111% Nightblade |
| 60 | 82% Dragoon | 120% Hawkshot | 81% Dragoon | 112% Hawkshot |
| 75 | 82% Sword Saint | 120% Hawkshot | 90% Sword Saint | 111% Wildwarden |
| 90 | 82% Titan | 112% Stormcrown | 81% Starpiercer | 113% Stormcrown |
| 100 | 80% Titan | 121% Wraithdancer | 90% Dawnkeeper | 113% Wraithdancer |

**Level 45**

| Job | Group before | Group now | Boss before | Boss now | Both before | Both now |
| --- | --- | --- | --- | --- | --- | --- |
| Blademaster | 81% | 85% | 102% | 111% | 91% | 97% |
| Lancer | 71% | 70% | 66% | 99% | 69% | 84% |
| Crusher | 94% | 99% | 120% | 115% | 106% | 107% |
| Pyromancer | 88% | 105% | 87% | 92% | 88% | 99% |
| Frostcaller | 93% | 88% | 86% | 90% | 90% | 89% |
| Cleric | 111% | 116% | 86% | 83% | 98% | 98% |
| Hunter | 125% | 130% | 94% | 91% | 108% | 109% |
| Marksman | 131% | 113% | 116% | 95% | 123% | 104% |
| Nightblade | 104% | 109% | 117% | 113% | 111% | 111% |
| Duelist | 102% | 84% | 126% | 110% | 113% | 96% |

**Level 75**

| Job | Group before | Group now | Boss before | Boss now | Both before | Both now |
| --- | --- | --- | --- | --- | --- | --- |
| Sword Saint | 72% | 76% | 93% | 107% | 82% | 90% |
| Dragoon | 95% | 102% | 98% | 97% | 96% | 100% |
| Earthbreaker | 90% | 90% | 88% | 96% | 89% | 93% |
| Emberlord | 97% | 98% | 88% | 91% | 92% | 95% |
| Stormsage | 115% | 115% | 76% | 77% | 93% | 94% |
| Lightbringer | 97% | 97% | 91% | 90% | 94% | 93% |
| Wildwarden | 119% | 112% | 111% | 109% | 115% | 111% |
| Hawkshot | 121% | 114% | 120% | 106% | 120% | 110% |
| Moonshade | 98% | 98% | 109% | 109% | 104% | 103% |
| Phantom | 97% | 98% | 127% | 118% | 111% | 107% |

**Level 100**

| Job | Group before | Group now | Boss before | Boss now | Both before | Both now |
| --- | --- | --- | --- | --- | --- | --- |
| Blade Sovereign | 82% | 82% | 94% | 103% | 87% | 92% |
| Wyrmlord | 93% | 87% | 101% | 100% | 97% | 94% |
| Titan | 74% | 88% | 87% | 99% | 80% | 94% |
| Sunheart | 114% | 115% | 87% | 89% | 100% | 101% |
| Stormcrown | 107% | 107% | 85% | 84% | 95% | 95% |
| Dawnkeeper | 95% | 95% | 86% | 85% | 90% | 90% |
| Wildheart | 91% | 92% | 114% | 112% | 102% | 101% |
| Starpiercer | 131% | 129% | 104% | 94% | 117% | 110% |
| Nightweaver | 110% | 110% | 100% | 99% | 105% | 104% |
| Wraithdancer | 103% | 94% | 142% | 134% | 121% | 113% |

Nobody died in these fights. From level 60 on, ordinary monsters take less than one health bar a minute from almost every job.

The aim was about 15% around the average, not the same number for everyone. Still outside of it: the Vanguard's Basic Strike is strong against
one target at level 10, the Blademaster is slow in groups at level 30, and the Dragoon at level 60, before Heavenfall, is still 19% low.
The Dragoon's thrust cannot simply grow: it would kill ordinary monsters in one blow.

## The Windhover line

It joined in 0.27.0, so it has no numbers from before. Two fights of 25 seconds each, 100% is the average of all eleven jobs of that level:

| Job | Level | Group | Boss |
| --- | --- | --- | --- |
| Windhover | 45 | 98% | 106% |
| Galewing | 60 | 84% | 124% |
| Galewing | 75 | 101% | 104% |
| Skyreaver | 100 | 99% | 123% |

The Skyreaver is strong against one target, but still behind the Wraithdancer (135% in the same fights). The bot always turns at the right moment.
A player who does not will be lower.

## The Fletcher line

New in 0.28.0. Measured like the Windhover, against the average of all twelve jobs of that level:

| Job | Level | Group | Boss |
| --- | --- | --- | --- |
| Fletcher | 45 | 109% | 81% |
| Arrowwing | 60 | 115% | 93% |
| Arrowwing | 75 | 95% | 92% |
| Seraph | 100 | 117% | 92% |

It is better in groups than against one enemy. In return it moves while it shoots, and the Halo and Guardian Quill make it hard to bring down.

## The Rival of the Duelist line

New in 0.30.0. Four fights of 30 seconds each, compared with the same fights before:

| Job | Level | Group | One target |
| --- | --- | --- | --- |
| Duelist | 45 | +21% | +2% |
| Phantom | 60 | -7% | 0% |
| Phantom | 75 | +6% | +4% |
| Wraithdancer | 90 | +9% | +7% |
| Wraithdancer | 100 | +18% | +3% |

Differences in a group below about 10% mean nothing. Last Waltz deals 12% less than before, because the Rival makes it stronger.

## Parties against bosses

`tools/balance/party.py` starts one copy of the game for each hero, joins them over the local network and lets them fight the boss of the wood,
with everything it asks of a party. Shop gear, one fight each, a sword, a cleric, a hunter and a star thrower:

| Level | Boss | 1 hero | 2 heroes | 4 heroes (minutes) |
| --- | --- | --- | --- | --- |
| 45 | Old Tusker | 0.8 | 0.8 | 0.8 |
| 45 | Grandmother Oak | 1.0 | 0.9 | 0.8 |
| 45 | Tidemother | 1.5 | 1.4 | 1.4 |
| 75 | The Reflection | 0.7 | 0.6 | 0.5 |
| 75 | Nimbus | 1.9 | 1.9 | 1.8 |
| 75 | Aurora King | 1.3 | 0.9 | 0.9 |
| 100 | Old Tusker | 1.1 | 1.0 | 0.8 |
| 100 | Stargazer | 1.8 | 1.3 | 1.2 |
| 100 | Lethea | 3.4 | 3.4 | 3.4 |
| 100 | Aurelion | 3.5 | 3.8 | 2.7 |

So 70% more health for each friend is right, and it stays. What had to change is what the boss asks of a party. The shared blow cost a lone hero only
15 to 47% of the health, and could miss, so a party that ignored everything did just as well. Now these blows take a share of the health. Four heroes who
ignore the Aurora King drink 2.5 potions each instead of 0.2. Nobody fell in either case: a mistake hurts, but does not end the run.

## The Lancer line

The numbers were low, and the rhythm was easy to lose. With a pause of a moment before each action, a Dragoon kept only 60% of the damage.
Now it keeps 79%. What changed:

- The hero floats for a third of a second after each attack in the air. Holding down drops at once.
- A skill pressed up to a quarter of a second early is remembered.
- A dive bends towards the nearest enemy, up to a little over two body widths further than before.
- A dive that hits protects the hero for 0.4 seconds on the way up.
- Heavenfall throws you back up and makes Vault ready, like every other dive.
- The gauge says "Dive!" when you are high enough and a dive is ready.
- Piercing Dive deals 65% more and is wider. Dragon Sweep is ready after 3.5 seconds instead of 4.5. In a group at level 45 the Lancer is
  still not faster than before. Against one target it deals half as much again.

## Other changes

| What | Change | Why |
| --- | --- | --- |
| Slash Burst, Double Shot, Triple Throw | +5 to 18%, +12% to 0, +17 to -7% (first to last level) | The first jobs were far apart at levels 10 and 20 |
| Rising Arc, Sword Storm, Crescent Wave, Heaven Cleave | +20%, +30%, +20%, +12%. Rising Arc and Sword Storm reach further | The Blademaster line was slow in groups |
| Fault Line, Worldsplitter, Titan's Blow, Avalanche | +12%, +10%, +20%, +35% | The Crusher line was low from level 60 on |
| Fire Orb, Fire Lance, Solar Flare | +8%, +6%, +4% | A little low |
| Full Heat burns | 3% of health instead of 4% | The Pyromancer drank 7 potions a minute at level 30 |
| Chain Lightning, Deep Freeze | +15 to 6%, +15% | The Frostcaller line was low against one target |
| Steady Shot, Bolt Volley, Ice Bolt, Comet Bolt, Star Bolt | -10 to -15% | The Marksman line was a fifth to a third above the others |
| Arrow Tempest | +20% at its first level, -3% at its last | It started below the attack it replaces |
| Ambush, Thousand Cuts, Ghost Flurry, Last Waltz, Phantom Edge | -4 to -10% | The Duelist line dealt a quarter to a half more to one target. It keeps a lead, because it is hard to play |

## Endless Wood

Health grew by 13% with each depth and the chest by 8%, so going deeper soon paid less. Now it is 10% and 10%. Six jobs, shop gear:

| Depth | Minutes a run before | Now | Thread an hour before | Now |
| --- | --- | --- | --- | --- |
| 1 | 4.7 | 4.7 | 51 | 51 |
| 10 | 8.0 | 6.8 | 62 | 80 |
| 20 | 18.4 | 12.6 | 38 | 62 |
| 30 | 54.2 | 26.7 | 16 | 38 |

The best depth is around 10 to 15. At depth 30 a hero in shop gear falls two or three times to the boss, close to the three revives.
Before the change, five pieces of a class set gave 80 Thread an hour at depth 10, 51 at 20 and 24 at 30.

## Bosses brought to a higher level

In company, or in the Shifting Wood, an early boss grows to the level of the heroes. Old Tusker and the Echo Warden fell in seven seconds
at level 100. A boss far above its own level now has at least as much health as 0.9 ordinary monsters for each level, and gives EXP
to match. All of them now take 0.8 minutes or more alone (Aurelion 2.8), and about three quarters of that with four heroes.
At its own level nothing changed.

## Levels, coins and crafting (not changed)

- Level 100 after about 8 hours of fighting, when 60% of the time goes into hitting things. Level 30 after 1.1, level 60 after 3.1.
- Coins earned by level 60: 1.5 million; a full shop outfit costs 0.7 million. By level 90: 9.1 against 2.7 million. Making it costs a third.
- A level 90 weapon needs 32 Dust and 3 Thread, which is one or two runs, and 16 monster parts, which is about 40 kills.
- A piece of a class set needs two Hearts, which is about four runs of depth 1 (20 minutes) or two of depth 11 (14 minutes).

## Class sets

Damage at level 100 against shop gear, one fight each, so read them roughly:

| Pieces | Group | One target |
| --- | --- | --- |
| Dawncrown Set | 91 to 125% | 125 to 165% |
| Class set, 4 | 96 to 124% | 101 to 168% |
| Class set, 5 | 98 to 131% | 126 to 178% |

The Titan and the Wildheart gain the most, the Sunheart the least.

## What only playing can tell

- Whether the Dragoon now feels right: the float, the bend of the dive, and pressing early.
- Bosses with friends who are not bots: how clear the tasks are in the middle of a fight, and how much fun.
- How hard the special attacks of monsters are to see and dodge. The bot sees them all.
- Supports: healing and blessings help others, which these tables do not count.
