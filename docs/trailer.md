# The trailer

Thirty seconds, filmed inside the game. A director script places heroes, monsters, light and camera, and the skills, bosses and maps are the ones
players meet. The cuts follow the beat of the music (175 beats a minute from second 5).

```bash
tools/trailer/make.py build/trailer --size 1920x1080
```

Film only some shots again, and cut everything anew:

```bash
tools/trailer/make.py build/trailer --size 1920x1080 lethea dragon
```

It needs Linux with ffmpeg, `xvfb-run` and Godot 4.8 (`GODOT=/path/to/godot` if it is not called `godot`). Use a new folder for every size.

- `tools/trailer/shots.json`: the order of the shots, how many beats each lasts, and the captions.
- `tools/trailer/director.gd`: what happens in each shot.
- `tools/trailer/make.py`: films the shots, then adds music and sound.

A size taller than wide (`--size 1080x1920`) makes the vertical film for phones. It has its own camera positions (`TALL` in `director.gd`), a lower
horizon, deeper ground for the captions, and monsters that stand closer together. Try changes at `540x960` first; full size films slowly.

The music is the game's own, so everything in the trailer is free to publish; see `assets/audio/music/CREDITS.md`.
