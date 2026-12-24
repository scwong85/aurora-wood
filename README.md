# Aurora Wood

A cozy single-player side-scrolling action RPG for the browser and desktop, built with Godot 4.6 and typed GDScript.

![A ranger fighting Capshrooms in Mushroom Hollow](docs/media/meadow.gif)

| Crystal Gallery | Grandmother Oak |
| --- | --- |
| ![A spellweaver fighting in the mine](docs/media/mine.gif) | ![The boss fight](docs/media/boss.gif) |

## What is in it

- Levels 1 to 30: start as a Novice and become a Vanguard, Spellweaver, Ranger or Shade at level 10. Second jobs are shown but locked.
- 13 maps across a village, a meadow and an old mine, with ropes, ladders, one-way platforms and portals.
- 12 monsters, including a mini-boss that calls for help and a three-phase boss with telegraphed attacks.
- 51 pieces of equipment that show on your hero, 10 upgrade scrolls, shops, 13 quests and random item stats.
- Three difficulties, chosen once per hero:

| | Relaxed | Classic | Hardcore |
| --- | --- | --- | --- |
| Death | No penalty | Lose 5% of the level's EXP | Lose 10% EXP and an unequipped item |
| Failed scroll | Uses a slot | May destroy the item | May destroy the item |
| Respec | Costs coins | Needs a rare Mirror Tonic | Not possible |
| Heroes | Any | Any | One at a time, optional permadeath |

## Controls

Everything can be rebound in Settings, for keyboard and gamepad.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move, climb | Arrow keys | Left stick, D-pad |
| Enter a portal, talk | Up | Up |
| Drop through a platform | Down + Space | Down + A |
| Jump | Space | A |
| Attack | X | X |
| Pick up | Z | Right stick click |
| Skills 1 to 8 | Q W E R A S D F | B, Y, RB, RT, left stick click for 1 to 5 |
| Potions 1 to 4 | 1 2 3 4 | LB, LT for 1 and 2 |
| Bag, Equipment, Stats, Skills, Quests, Map | I U C K L M | Back, then LB and RB to switch |
| Pause | Esc | Start |

## Run it

Install [Godot 4.6.2](https://github.com/godotengine/godot/releases/tag/4.6.2-stable), then:

```bash
godot --path .
```

Run the tests:

```bash
tools/test.sh
```

Export the web build (needs the 4.6.2 export templates):

```bash
mkdir -p build/web && godot --headless --export-release Web build/web/index.html
```

The web build is single-threaded, so any static host works without special headers. GitHub Actions tests every push and
attaches web, Windows, Linux and macOS builds to the run. Running the workflow by hand with `deploy_pages` ticked
publishes the web build to GitHub Pages.

Saves live in the browser or in Godot's user folder. Use Export and Import on the title screen to move or back up a hero.

## Read more

- [Architecture](docs/architecture.md)
- [Art style guide and pipeline](art/style_guide.md)
- [How AI agents built this](docs/ai_workflow.md)
- [Changelog](CHANGELOG.md)
- [Music credits](assets/audio/music/CREDITS.md)

All names, maps and art are original to this project. The font is Fredoka (SIL Open Font License 1.1) and the tests use
GUT (MIT).
