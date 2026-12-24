# Changelog

## 0.2.1

- Test heroes: pick any level, class and map from the pause menu to try builds
- A Max button in the Skills window spends as many points as a skill takes
- Fixed the Vanguard skill tree, which failed to draw, so Vanguards could not learn skills

## 0.2.0

- Level cap raised from 30 to 60
- Ten second jobs at level 30, each with eight new skills, opened by a trial in the Hall of Echoes
- Two regions with 13 maps: the Mirefen (levels 30 to 45) and the Aurora Peaks (levels 45 to 60)
- Ten new kinds of monster, including two three-phase bosses: the Tidemother and the Aurora King
- 86 new pieces of equipment, stronger potions and 14 new quests
- A wagon between the towns you have visited
- Three new pieces of music

- 12 save slots, up from 3, shown four to a page
- Moved from Godot 4.6.2 to 4.8
- Smooth scrolling on every refresh rate: motion is now interpolated between physics steps
- Optional frame rate display in Settings
- Local build guide for Linux and Windows
- Ready-to-play Windows archive in `downloads/`, and `tools/package.sh` to rebuild it
- Guides for running locally and for publishing to Netlify and GitHub Pages
- Fixed the run-from-source steps, which missed the first import

## 0.1.0

First playable version.

- Movement with ropes, ladders, drop-through platforms, coyote time and jump buffering
- Novice and four first jobs, with skill trees and level scaling to 30
- 13 maps, 12 monsters, a mini-boss and a three-phase boss
- Equipment, upgrade scrolls, shops, quests, drops and three difficulties
- Save slots with backups, migration, export and import
- Keyboard and gamepad play with rebinding
- Original Blender and code-generated art and sound effects, CC0 music
- Web, Windows, Linux and macOS builds from GitHub Actions
