# Build and run locally

You need two things: Godot 4.8 and this repository. To make a standalone game you also need the export templates.

Use the **standard** edition of Godot, not the .NET one with `mono` in its name. The game does not use C#, and each
edition only finds its own templates.

- [Linux](#linux)
- [Windows](#windows)
- [Update to the latest version](#update-to-the-latest-version)
- [Debug or release](#debug-or-release)
- [If it is not smooth](#if-it-is-not-smooth)

## Linux

### Install Godot

```bash
mkdir -p ~/.local/bin && cd /tmp && curl -LO https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip && unzip -o Godot_v4.8-stable_linux.x86_64.zip && mv Godot_v4.8-stable_linux.x86_64 ~/.local/bin/godot
```

Check that this prints `4.8.stable`. If the command is not found, add `~/.local/bin` to your `PATH`.

```bash
godot --version
```

### Run in debug mode

From the repository folder, import the project. Do this once after cloning, and again after pulling new art or scripts:

```bash
godot --headless --import
```

Run the game:

```bash
godot --path .
```

### Build a standalone game

Install the export templates once (about 1.2 GB):

```bash
mkdir -p ~/.local/share/godot/export_templates && cd /tmp && curl -LO https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz && unzip -o Godot_v4.8-stable_export_templates.tpz && mv templates ~/.local/share/godot/export_templates/4.8.stable
```

Build, from the repository folder:

```bash
mkdir -p build/linux && godot --headless --export-release Linux build/linux/AuroraWood.x86_64
```

Play:

```bash
./build/linux/AuroraWood.x86_64
```

## Windows

These commands are for PowerShell.

### Install Godot

1. Download [Godot 4.8 standard for Windows](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip)
   (66 MB).
2. Unzip both files into `C:\Godot`.
3. In every new PowerShell window, set a shortcut to it. The `_console` file is the one that prints messages:

```powershell
$godot = "C:\Godot\Godot_v4.8-stable_win64_console.exe"
```

### Run in debug mode

From the repository folder, import the project. Do this once after cloning, and again after pulling new art or scripts:

```powershell
& $godot --headless --import
```

Run the game:

```powershell
& $godot --path .
```

### Build a standalone game

Install the export templates once (over 1 GB):

1. Open `Godot_v4.8-stable_win64.exe` and import the project.
2. Choose **Editor > Manage Export Templates**, then **Download and Install**. Do this even if you already installed
   templates for the .NET edition.
3. Close Godot.

Build, from the repository folder:

```powershell
New-Item -ItemType Directory -Force build\windows
```

```powershell
& $godot --headless --export-release Windows build\windows\AuroraWood.exe
```

Play:

```powershell
.\build\windows\AuroraWood.exe
```

The game is a single file that you can copy anywhere. It is not code-signed, so on another computer Windows may show a
SmartScreen box: choose **More info**, then **Run anyway**.

## Update to the latest version

Godot sometimes edits its own `.import` files, which can stop `git pull`. The first command undoes only those edits. The
commands are the same on Linux and Windows, one at a time:

```bash
git restore '*.import'
```

```bash
git pull
```

Then run the import step again, and rebuild if you use a standalone game.

## Using the editor instead

On either system, open Godot, choose **Import**, pick `project.godot`, and press F5 to play. For a standalone game use
**Project > Export**.

Either system can build for the other: use the `Windows` or `Linux` preset with the matching file name.

## Debug or release

| | Debug | Release |
| --- | --- | --- |
| How | `godot --path .`, F5, or `--export-debug` | `--export-release` |
| Good for | Seeing errors and changing the game | Playing and sharing |
| Speed | Slightly slower | Fastest |

## If it is not smooth

Turn on **Settings > Frame rate** in the game. It should match your screen, usually 60 FPS or more.

| What you see | Try |
| --- | --- |
| Below 60 FPS | Look at the `Using Device:` line printed at start. `llvmpipe` means the graphics card is not being used, so install or update its driver |
| Two graphics cards on a Linux laptop | Start with `DRI_PRIME=1 godot --path .` |
| Uneven when started with F5 | In the editor's **Game** tab, turn off embedding so the game gets its own window |
| Full frame rate but still uneven | Make sure you have the latest version, then try fullscreen in Settings |

## Common problems

| Message | Fix |
| --- | --- |
| `Could not find type "CharacterData"` | Run the import step |
| `No export template found` | Install the export templates for exactly 4.8 |
| `No export template found` with `4.8.stable.mono` in the path | That is the .NET edition of Godot. Use the standard edition, whose file name has no `mono`, and install its templates |
| `Your local changes to the following files would be overwritten by merge`, listing `.import` files | Run `git restore '*.import'`, then pull again |
| `godot: command not found` | Add Godot's folder to `PATH`, or on Windows set `$godot` again |
