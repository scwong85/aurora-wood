# How AI agents built this

Aurora Wood was made by Claude Code from a written design spec. A person wrote the spec and chose the scope, control
layout, art approach and music style. The agent wrote the code, data, art scripts, tests and documentation.

## What worked

1. **Questions first.** Four decisions were settled before any code: milestone, controls, art and music.
2. **Data before scenes.** Items, monsters, skills and maps are JSON, which an agent can write and a test can check.
3. **Art as code.** Blender runs headlessly from Python. Every sprite can be regenerated and all share one shader.
4. **Tests that play the game.** Integration tests hold down keys and check what happens.
5. **Looking at the result.** Every screen was rendered and inspected.

## What went wrong, and what caught it

| Problem | Caught by |
| --- | --- |
| Platforms and portals no jump could reach, in five maps | A reachability test |
| Poison lost its last tick to rounding | A unit test |
| Pending skill hits outlived the player who cast them | An integration test |
| Windows showed the engine's default grey theme, and the hotbar and minimap were missing | Screenshots. All tests passed |
| Dashing attacks carried the hero past the monster before the blow landed | A test that casts every skill of every class |
| Test runs took minutes because physics ran in real time | A timeout. Fixed frame steps brought it to seconds |

The screenshot row matters most: passing tests said nothing about a broken-looking interface.

## Limits

Balance comes from a simulation and short scripted fights, not from people playing for hours. The Windows build has been
run under Wine but not on Windows itself, and the macOS build has not been run at all.
