# Art style guide

**Feel:** cozy storybook. Rounded shapes, big heads, small bodies, clear silhouettes.

| Rule | Value |
| --- | --- |
| Outline | Dark brown, never pure black, even width |
| Shading | Two or three flat tones, light from the upper left |
| Hero | About two heads tall, turned three-quarters to the camera |
| Faces | Big eyes and bold brows, because a head is only about 35 px wide in the game. Fringes end above the brows |
| Village | Fresh greens and sky blue |
| Meadow | Warm gold and olive |
| Mine | Navy and slate with cyan crystals and lamp light |
| Interface | Cream parchment, wood frames, yellow focus ring, green for the selected tab |
| Danger | Red-orange areas always come before a boss attack lands |

Backgrounds use low contrast and no outlines, so anything outlined can be touched.

## Pipeline

Run from `art/render_scripts/` with Python 3 and `bpy`, `pillow` and `numpy` installed. Blender renders with Cycles on the
CPU, so no graphics card is needed.

| Script | Makes |
| --- | --- |
| `hero.py OUT [part ...]` | Hero layers that bend: body, face, hair, clothes |
| `gear.py stills/views/icons/poses/masks OUT [name ...]` | Weapons, hats, capes, shields, their icons and `poses.json` |
| `monsters.py OUT [name ...]` | Monster sheets and their manifest |
| `props.py props OUT` or `props.py icons OUT` | Scenery and item icons |
| `skill_icons.py OUT [skill ...]` | One picture per skill (also needs `skia-python`) |
| `paint.py ASSETS [tiles backgrounds fx ui]` | Tiles, parallax layers, effects, interface |
| `sfx.py OUT` | Sound effects |

`toon.py` holds the shared shader, outline and camera. Blender files are saved in `art/src/blender/`.

## Gear tiers

Better gear has a bigger outline and more ornament, never just a new colour. The tier follows the item level.

| Tier | Level | Look |
| --- | --- | --- |
| 1 simple | 1 to 19 | Wood and plain steel, no trim |
| 2 fine | 20 to 39 | Gold bands, piping, one feather |
| 3 heroic | 40 to 59 | Gems, winged guards, small horns. Heavy, cloth and light armour part ways |
| 4 legendary | 60 to 75 | Big horns, plumes, wings, spiked shoulders, long hems, a halo on the weapon |
| 5 mythic | 76 and up | Glowing edges and floating shards on weapons. Clothes use tier 4 art with a stronger shine |

Heavy armour is plate with a horned helm, cloth is a robe with a pointed hat, light is a long coat with a plumed hat.

Paint gear with these colours only. The game swaps them per item:

- White and grey: takes the item's `tint`.
- Gold `f2c14b`: takes the item's `trim`.
- Pink `ff3da6`: takes the item's `gem`.
- Brown leather, wood and ivory `ffe2ac` stay as painted.

`gear_weapons.py` and `gear_wear.py` hold the designs. If a pose in `hero.py` changes, run `gear.py poses`, `views` and
`masks` again, because they follow the same poses.

Costumes are the exception: they keep the colours painted in `costumes.py`, and take none from an item. Each has a hat, a cape, a top with its
gloves and a bottom with its shoes. Give every one a silhouette of its own.

Hero layers share one camera and frame grid, so any clothes and weapon line up on every frame.

The face is a layer too, but `hero.py OUT face` packs it into one small sheet: one block of cells per expression, plus
`face.json` with the place of the face in every frame. Back views have none. Expressions are drawn in `hero_face.py`, and
`eyes=` in a pose names the one that pose wears. `face.png` must stay on lossless import with "Fix Alpha Border" off,
which is smaller than the lossy setting the other layers use.
