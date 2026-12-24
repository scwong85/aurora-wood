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
| `hero.py OUT [part ...]` | Hero layers: body, hair, clothes, weapons |
| `monsters.py OUT [name ...]` | Monster sheets and their manifest |
| `props.py props OUT` or `props.py icons OUT` | Scenery and item icons |
| `skill_icons.py OUT [skill ...]` | One picture per skill (also needs `skia-python`) |
| `paint.py ASSETS [tiles backgrounds fx ui]` | Tiles, parallax layers, effects, interface |
| `sfx.py OUT` | Sound effects |

`toon.py` holds the shared shader, outline and camera. Blender files are saved in `art/src/blender/`.

Hero layers share one camera and frame grid, so any clothes and weapon line up on every frame.

The face is a layer too, but `hero.py OUT face` packs it into one small sheet: one block of cells per expression, plus
`face.json` with the place of the face in every frame. Back views have none. Expressions are drawn in `hero_face.py`, and
`eyes=` in a pose names the one that pose wears. `face.png` must stay on lossless import with "Fix Alpha Border" off,
which is smaller than the lossy setting the other layers use.
