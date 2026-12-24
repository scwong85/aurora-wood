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

## Play it

After cloning or pulling, the ready-made games are in [`downloads/`](downloads).

**Windows:** unzip `downloads/AuroraWood-windows.zip` and double-click `AuroraWood.exe`. The game is not code-signed, so
Windows may show a blue SmartScreen box: choose **More info**, then **Run anyway**.

**Linux:** unpack and run:

```bash
mkdir -p build/play && tar -xzf downloads/AuroraWood-linux.tar.gz -C build/play && build/play/AuroraWood.x86_64
```

Both are for 64-bit Intel or AMD computers and need OpenGL 3.3 graphics.

## Run it from source

Install [Godot 4.6.2](https://github.com/godotengine/godot/releases/tag/4.6.2-stable) and make sure `godot` is on your
path. In a fresh clone, import the project once:

```bash
godot --headless --import
```

Then start the game:

```bash
godot --path .
```

Or open Godot, choose **Import**, pick `project.godot` and press F5. Opening the editor does the import for you.

Run the tests (Linux, macOS, or Git Bash on Windows):

```bash
tools/test.sh
```

## Run the web version locally

Get a web build in one of two ways:

- **Download:** open the latest green run on the repository's **Actions** tab, download `aurora-wood-web`, and unzip it
  into `build/web`.
- **Export:** install the 4.6.2 export templates (in Godot: **Editor > Manage Export Templates**), import once as above,
  then run:

```bash
mkdir -p build/web && godot --headless --export-release Web build/web/index.html
```

Serve the folder, then open http://localhost:8000. Opening `index.html` directly does not work.

```bash
python3 -m http.server 8000 --directory build/web
```

## Publish it

See [Publishing](docs/publishing.md) for Netlify and GitHub Pages. The web build is single-threaded, so any static host
works without special headers.

## Rebuild the downloads

GitHub Actions tests every push and attaches fresh web, Windows, Linux and macOS builds to the run. The archives in
`downloads/` do not update by themselves. To refresh them (needs the export templates and `zip`):

```bash
tools/package.sh
```

They add about 80 MB to the repository's history each time, so refresh them for releases, not for every change.

Saves live in the browser or in Godot's user folder. Use Export and Import on the title screen to move or back up a hero.

## Read more

- [Publishing to Netlify and GitHub Pages](docs/publishing.md)
- [Architecture](docs/architecture.md)
- [Art style guide and pipeline](art/style_guide.md)
- [How AI agents built this](docs/ai_workflow.md)
- [Changelog](CHANGELOG.md)
- [Music credits](assets/audio/music/CREDITS.md)

All names, maps and art are original to this project. The font is Fredoka (SIL Open Font License 1.1) and the tests use
GUT (MIT).
