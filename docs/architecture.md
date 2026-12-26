# Architecture

## Layers

| Layer | Folder | Notes |
| --- | --- | --- |
| Rules | `scripts/stats`, `scripts/items`, `scripts/skills/scaling.gd` | Pure logic with no nodes, so unit tests can call it directly |
| State | `CharacterData` | One hero. Everything in it is saved |
| World | `scripts/world`, `scripts/ai`, `scripts/player`, `scripts/combat` | Nodes that move, collide and draw |
| Interface | `scripts/ui` | Built in code. Reads `Game.hero` and listens to `Events` |
| Services | `scripts/core` | Autoloads: `Events`, `DB`, `Settings`, `Sound`, `Game` |

`Main` swaps between `TitleScreen` and a `World` with a `GameUi`. Systems talk through signals on `Events`, so the rules
never reference the interface. An open window pauses the scene tree.

## Data

`DB` loads every file in `data/` at start. To add content, edit JSON:

- **Item**: add an entry in `data/items/`. Its `look` picks the paper-doll layer and `icon` the inventory picture.
  See "Gear looks" below for the other art fields.
- **Monster**: add it to `monsters.json` and `drops.json`, then to a map's `spawns`. `ai` selects the behaviour.
- **Monster attack**: a `shot` block is what a ranged monster fires, a `move` block its special attack. `motion` picks how a shot flies:
  straight, wave, homing, boomerang, lob, bounce, ground or drop (`scripts/combat/enemy_shot.gd`). `kind` picks the move: shoot, stomp,
  erupt, cloud or swoop (`scripts/ai/monster_moves.gd`), and `pattern` how many shots it sends: one, fan, ring, pair, spray, volley.
- **Skill**: add it to `data/skills/<class>.json`. Arrays such as `mpCost` hold one value per skill level. `kind: "field"`
  leaves a `SkillField` that strikes every `every` seconds.
  See "Playstyles" below for parries, gauges and pets.
- **Skill look**: add an entry with the skill's id in `data/effects/`. See "Skill looks" below.
- **Gear set**: list its pieces and the bonus for each number of pieces in `sets.json`.
  A set with a `job` belongs to that job line, and its `perk` changes a number in the playstyle; see `CharacterData.PERKS`.
- **Costume**: add it to `costumes.json` with a `price` or a `deed`, and draw it in `art/render_scripts/costumes.py`. See "Costumes" below.
- **Recipe**: add it to `recipes.json`: what it makes, what it `needs`, its price, and the page it is on.
- **Class**: add it to `classes.json` with `from` naming the job it branches from, and give it a skill file and a `starter`
  weapon. Later jobs open at the levels in `JobWindow.LEVELS`, after the quests in
  `JobWindow.TRIALS`. `"blade"` shows another weapon in the hero's hands (`WindStyle.blade_for`, `PaperDoll.hold`).
- **Quest**: add it to `quests.json` with its giver, objectives and rewards. A goal is `kill`, `collect`, `visit`, `talk`, `use` (an item) or `do`:
  something done in a window, which needs a `text` and calls `Game.record_quest("do", ...)`: `stat`, `skill`, `scroll`, `store`, `salvage`, `craft`
  or `wagon`. `rewards.gear` names one item for each first job. `tests/unit/test_early_quests.gd` plays levels 1 to 30 on paper: it fails when
  that gets slow, a goal is out of reach at its level, or a chain can get stuck.
- **Achievement**: add it to `deeds.json`. `measure` is something `Deeds.measure()` knows, or anything counted with
  `Game.record_quest("do", ...)`. That call feeds quests, `Deeds`, `MonsterBook` and `Daily` alike. A new monster or boss needs higher totals in
  `species_all`, `stars_all` and `bosses_all`; `tests/unit/test_goals.gd` says so.
- **Map**: add a file in `data/maps/`. Units are 32 px tiles, and `y` is the row whose top edge things stand on. `"water": true` makes it a map
  to swim in (`Player._swim`), with the seahorse instead of the strider. The Shifting Wood does the same for every area with the `deep` theme.

To remove a skill, delete its data, look and icon, and add its id and tier to `CharacterData.RETIRED`, so saved heroes get
their points back.

`tests/integration/test_platforms.gd` puts the hero on both ends of every platform of every map.
`tests/unit/test_content.gd` catches broken references, missing art, unreachable platforms or portals, and level ranges
where fights would be too long or too deadly.

Maps use a small JSON format of rectangles, platforms and ropes instead of Tiled's `.tmj`. It is easy to write by hand and
to check for reachability.

A map with a `course` entry is an obstacle course (`scripts/world/course.gd`): rafts, sinking pads, spouts, lamps and a bell,
with one walking speed and jump for every hero. `tests/integration/test_course.gd` has a bot that must cross it without a fall,
so change a course and run that test. Medal times are in the map file; the bot needs about 41 seconds.

The shared trunk (`scripts/items/storage.gd`) is one file per difficulty beside the saves. The side that receives an item is
saved first, so a crash can never lose one.

## Random dungeons

`DungeonRun.create(step, level, depth, seed)` plans a whole run of the Shifting Wood from `data/dungeons.json`. The same seed always gives
the same run. `DungeonMaps` builds the areas as ordinary map dictionaries and `run.open()` puts them in `DB.maps` as `deep:0`, `deep:1` and
so on, so `World` loads them like any other map; they are removed when the hero leaves. `run.scaled(monster)` brings a monster to the
level of the run by comparing it with a typical monster of its own level. `DungeonArea` counts monsters and opens the gate. A saved hero
is always in town. `tests/unit/test_dungeon.gd` checks that 60 seeds can be crossed and cleared.

## Co-op

[How it works](coop.md#how-it-works) for players and hosts. In the code:

- `Party` (autoload) holds the members and passes messages on. `Party.SHAPES` lists every message and the types of its parts. `Party.leader` is the
  hero who may start a run.
- `NetLink` is a line to a relay: `server/relay/server.js` on the internet, or `LanRelay` inside a game. Both speak the same protocol.
- `Trade` is one swap between two heroes, owned by `Party.trade`; `TradeWindow` shows it.
- `BossTasks` (every monster with `boss` has one) gives a party something to do in a run; `together` in `data/dungeons.json` lists what. `HeroMark` is
  a circle around heroes, `Ward` a lantern or roots, which is a monster like any other for the network.
- `DirectLinks` holds direct WebRTC lines beside the relay. `Party.send` picks the way for each friend; nothing else needs to know.
- `World.shared` is a `SharedMap` while the hero is in a party, else null. In a run with friends it is a `SharedRun` (`World.shared_run()`).
  `World.in_company()` is true while friends are really there; everything that differs in company asks for that.
- `SharedMap.mine` tells whether this game runs the map. Its monsters are real; in other games they are puppets (`Monster.puppet`) that follow, until
  `come_alive()` hands them over. A hit on a puppet goes to the owner with `ask_owner`. Friends are `Ally` nodes.
- `World._strength()` gives story monsters the hero's level in company. `Monster.rescale()` changes them on the spot and keeps their share of health.
- A map with `"trial": true` or a `course` is never shared (`World.is_solo`).
- Looks travel as a skill and a part of it (`SharedMap.look`), so a new skill is seen by friends without extra work if it uses `SkillCaster`.
- The tree never pauses in company. `World.is_safe()` tells whether the hero can be hurt, `input_locked()` only whether keys count.

`tools/coop_test.sh` starts several real copies of the game that play runs and roam the world, and kills one of them. CI runs it on every push.

## Play guide

`tools/guide.sh` makes `docs/skills.md` and the pictures of the guide again. Run it after changing skills, windows or
gear. `tools/portraits.gd` (`tools/guide.sh portraits`) makes the portraits: one entry in `LINES` for each line, with its look, poses and effects.
A new line needs one there, one in `SHOTS` of `tools/guide.gd` and a section in the guide. `coop.jpg`,
`party.jpg`, `together.jpg`, `friends_map.jpg` and `field.jpg` are made by hand.

## Touch and accessibility

`TouchControls` (`scripts/ui/touch_controls.gd`) reads fingers itself and presses the normal input actions, so gameplay code
never asks which device is used. It lets go of everything when a window opens. `Settings.touch_active()` says whether the
buttons are shown, and `Settings.glyph()` is empty then.

New interface code gets the accessibility settings for free if it uses `UiTheme`: `label` and `wrapped` follow the text size,
`sized` and `wide` scale a number that is drawn by hand, `good()` and `bad()` follow the colour setting, and `slot_side` and
`button_height` grow for fingers. `GameWindow` scrolls when its body outgrows the screen. Give meaning a shape or a word, not only
a colour. `tests/integration/test_touch.gd` opens every window at each text size, so add new windows to its list.

## Controllers

`Settings` turns `data/input_defaults.json` into input actions. A pad code is `btn:N` or `axis:N+`. With `hold:` in front it
works while the `pad_layer` button is held: `Settings` then swaps the events in the `InputMap`, so gameplay code still only asks
for actions. Raise `PAD_VERSION` when the default layout changes.

`PadMenu` (`scripts/ui/pad_menu.gd`) serves both `GameUi` and the title screen. It keeps the focus in the open window, repeats held
directions, scrolls, turns pages and shows the focused control's `tooltip_text`. For a new window, put its tab row in the group
`PadMenu.TABS` and give buttons a tooltip where the text beside them is not enough. `tests/integration/test_gamepad.gd` checks that
every button of every window can be reached.

## Playstyles

A job line gets its own way of playing from a few parts, all driven by data:

- **Gauge** (`scripts/player/gauge.gd`): a `gauge` block in `classes.json` gives a job a small resource with a name, a limit,
  a fade time and an `aura` that circles the hero. A skill with `spends` empties it for `percent` more damage each and a
  shorter `cooldown`. The stat `edge_power` adds damage for what is held. `LineGauge` draws it under the health bar.
- **Guard** (`scripts/player/guard.gd`): a skill of type `guard` raises the sword for `window` seconds. `Player.hurt` asks the
  guard first. A parried hit does nothing, fills the gauge and runs `SkillCaster.counter`. With `hold` the guard stays up and
  parries again and again. In the look, `answer` is the counter and `thrown` the shot that flies back.
- **Pack** (`scripts/skills/pack.gd`): every learned skill with a `pet` block keeps one `Pet` beside the hero. `PetWolf` runs and
  leaps on the ground, `PetOwl` flies, shoots and fetches loot. A skill of type `order` switches between hunt and guard, a
  `mark` block names the pack's target, and the kinds `pounce` and `howl` are carried out by the wolf (`land` in the look).
- **Playstyle** (`scripts/styles/`): the `style` key in `classes.json` picks a `Playstyle` subclass, one file per line. The
  player keeps it in `style` and makes a new one when the job changes. `SkillCaster`, `Player` and `Projectile` call its
  hooks: `press` and `allows` before a cast, `prepare` to change the attack, `strike`, `act` and `move` for skill kinds and
  types only that line has, `damage_mult` and `landed` for each hit, `soften` and `overheal` for damage taken and healing.
  The base class changes nothing. A gauge with `fade` 0 is kept up to date by its style, and `icon` picks its picture.
- **Fourth jobs** keep the style of the third job. Their passive skills change its rules through stats the style asks for, such as
  `endless_sky` or `crossing_blades`, and `gauge_bonus` raises the gauge's limit. A skill with `builds` adds to the gauge once
  per cast, and one with `fills` fills it. `ultimate` skills send `Events.ultimate_cast`, which shows the `CutIn` banner.
- **Stances** (`WindStyle`): the same skill does something else in each. A `slash` block says what it is as a flying slash, `echo` how strong its
  second cut is, and `stance:...` in `data/effects/` is what circles the hero (`PaperDoll.surround`). Friends see it through `Ally.Flag`.
- **Floating arrows** (`FeatherStyle`, `Quiver`): the gauge is the number of arrows. `Quiver` draws them, and the wings, for heroes and friends alike from
  one number (`Quiver.code_of`), which travels with the flags of `Ally.report`. `DrawBatch._fletching` keeps
  every finished shape, so a dozen of them cost next to nothing. `Playstyle.hop` gives a style a second jump.
- **Who owns which motif**: worn `wings` and `fletching` are the Fletcher line's, `vane`, `gale` and `curl` the Windhover's, `moon` the Nightblade's,
  `panes` the Duelist's, `halo` over the head and `pillar` rows the Cleric's, `vines`, `paw` and `leaf` the Hunter's, `reticle` the Marksman's. `sigil` is for
  casters, the Cleric and the Nightblade, `rays` in ultimates for fire and light. Check this list before you add an effect.
- `mobile` in `classes.json` lets a job walk while it shoots.

## Combat

Attacks are rectangle checks against `Game.world.monsters()`, not physics overlaps, so results are the same on every
platform. `Formulas` turns stats into damage, hit chance and critical chance. `SkillCaster` reads a skill's data and runs
it. All rolls use `Game.rng`, which tests seed.

Ground monsters stay on the surface they spawned on. States run idle, chase, wind-up, attack, hurt, dead. `Boss` runs the big
fights from the `script` block in `monsters.json`: three or four phases, which attacks each phase uses, their art, the helpers they call and
what they shout. `Hazard` draws the warning before each area attack.

### Skill looks

Effects draw through `DrawBatch` (`_fan`, `_strip`, `_line`, `_circle`, `_ring`), which sends one list of triangles per
layer. Do not use Godot's own `draw_` calls in effects: each makes its own buffer. Anything needed during a fight must be in
`World._gather_art`, because reading a picture from disk mid-fight freezes the game.

An effect is drawn again at most about 60 times a second. Effects of friends (`FxBase.for_friend`) are drawn about 30 times a second with half the
particles, which keeps a party of four smooth and your own effects in front.

`data/effects/` says how each skill looks and sounds. It never changes damage, range or cooldown. Every skill that
can be used needs an entry. An entry can hold:

- `gesture`: an animation from `PaperDoll.ANIMS`, and `ghosts` for after-images.
- `cast`, `strike`, `impact`: layers played when the button is pressed, when the blow lands, and on each monster hit.
- `shot` for a projectile, `field` and `tick` for a field, `aura` for as long as a buff lasts.
- `finish` with `finish_at`, `finish_shake` and `freeze`, plus `darken`, for signature skills.
- `spread`: seconds between hits. `linger`: seconds before the first one.
- `sound`, `impact_sound`, `tick_sound`, `finish_sound`.

Each layer is an `Fx` node. Its `shape` names a `_shape_...` function in `scripts/combat/fx.gd` or `fx_shapes.gd`, and the other keys set
colour (`c`, `core`, `edge`), size, place, `delay` and `life`. Entries named `weapon:<type>` list the steps of a basic
attack `combo`. `tests/unit/test_effects.gd` fails if two skills share a picture or the same mix of shapes,
if any skill has no icon, or if a skill that can be used has no look.

## Faces

Every `PaperDoll` has a `HeroFace` that picks its expression. The strongest wish wins, in the order of `HeroFace.RANK`:
knocked out, hurt, shouting, attacking, low health, happy, calm. Wishes come from three places: the pose itself, short reactions
(`doll.face.express("hurt", 0.5)`), and a lasting `mood`. `Player` sets these when it is hit, attacks, levels up or runs
low on health. Calm and low-health faces blink every 2 to 6 seconds. Each doll has its own dice for that, never `Game.rng`.

## Gear looks

These fields only change the picture, never the stats:

- `look` and `icon`: the picture names. Names end in the tier, such as `sword_4` or `top_heavy_3`.
- `tint`, `trim`, `gem`: the three colours `gear.gdshader` paints onto the grey, gold and pink parts.
- `art_tier`: 1 to 6. Sets the glint, the weapon's halo and, from 4 up, the sparks.

`GearSprite` is one layer of the paper doll. Clothes are full sheets with 96 frames. Weapons, hats, capes and shields do not
bend, so each has only a few pictures and `poses.json` says where they go on every frame. This keeps a new weapon at about
2 KB. `gear_mask.png` hides the parts that are behind an arm or the head. `GearSparks` draws the twinkles, and the aura for
a hero whose hat, top, bottom, shoes, gloves and weapon are all tier 4 or better. All motion stops when "Full skill effects" is off.

## Costumes

`Costumes` (`scripts/items/costumes.gd`) holds the rules and never touches stats. `CharacterData.costume` says what is worn on each part (`hat`, `outfit`,
`cape`, each a costume id or `hidden`) and `wardrobe` which ones were bought. A costume with a `deed` belongs to everybody who has reached that
achievement, so nothing about it is saved. Test heroes own all of them.

`Costumes.dressed()` merges gear and costume into one picture per layer, and `PaperDoll.dress()` draws that. An outfit also replaces the shoes
and gloves. `painted` tells `gear.gdshader` to leave the colours alone. In `costumes.json`, `tucks` lists the hairstyles that go under a closed hat, and
`light_hat` is for one that tall hair may stand up through.

Saves and friends are not trusted: `Costumes.tidy()` drops unknown ids and parts, and `restore()` also drops what the hero does not own. The party
sends `costume` with the look and gear; all its games have the same version, see `NetLink.version()`.

## Saves

`SaveManager` writes JSON to `user://` with a version number. It writes a temporary file first, keeps the previous save as
a backup, and falls back to it if the main file is damaged. Old versions pass through migrations. In browsers `user://` is
IndexedDB.

`Game` saves every `AUTOSAVE_SECONDS` if the hero has changed, also while the game is paused, and when the window closes or loses the focus.

`SaveFolder` copies every save of the web version to a folder the player picked, with the File System Access API. Its page script remembers the
folder, writes one file after the other and tries again if that fails. `SaveFolder.meet` brings folder and browser together at the start: the newer
`saved` time wins, `born` tells two heroes of one name apart, and nothing is overwritten without a `.before.json` copy.

## Tests

`tools/test.sh` runs each test file in its own headless Godot process, in parallel and faster than real time.
`tools/balance/run.py` lets a bot play fights with every job and prints the tables of [balance.md](balance.md). `tools/balance/party.py` does the same
with a real party of up to four games. With `MEASURE=1` it also tells how much work a frame is.
Integration tests play the real game with simulated input: movement, every map, every skill, every boss, every window.
