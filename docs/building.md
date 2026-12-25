# Build and run locally

You need two things: Godot 4.8 and this repository. To make a standalone game you also need the export templates.

Use the **standard** edition of Godot, not the .NET one with `mono` in its name. The game does not use C#, and each
edition only finds its own templates.

- [Linux](#linux)
- [Windows](#windows)
- [Web](#web)
- [Android (APK)](#android-apk)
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

To copy the game, take `AuroraWood.exe` and the `libwebrtc_native` DLL beside it. The DLL is for direct lines between
friends; without it the rest of the game works. The game is not code-signed, so on another computer Windows may show a
SmartScreen box: choose **More info**, then **Run anyway**.

## Web

Works on Linux and Windows. You need the export templates (see "Build a standalone game" above) and Python 3 for a small local
server. If you only want to play or publish it, download `aurora-wood-web` from the latest green run on the repository's
**Actions** tab instead, and unzip it into `build/web`.

### Build

Import once after cloning or pulling, then export. On Linux:

```bash
godot --headless --import
```

```bash
mkdir -p build/web && godot --headless --export-release Web build/web/index.html
```

On Windows, with `$godot` set as above:

```powershell
& $godot --headless --import
```

```powershell
New-Item -ItemType Directory -Force build\web
```

```powershell
& $godot --headless --export-release Web build\web\index.html
```

### Play it on this computer

Opening `index.html` directly does not work, so serve the folder. On Linux:

```bash
python3 -m http.server 8000 --directory build/web
```

On Windows:

```powershell
py -m http.server 8000 --directory build\web
```

Open http://localhost:8000. After a new export, reload with Ctrl + Shift + R, or the browser may show the old version. Stop the
server with Ctrl + C.

### Play it on a phone

With the phone on the same Wi-Fi as the computer, start the server as above. Find the computer's address with `hostname -I` on Linux
or `ipconfig` on Windows (the IPv4 address), then open it on the phone with the port, for example `http://192.168.1.20:8000`, and
hold the phone sideways. If it does not load, allow Python through the computer's firewall for private networks.

To play away from home, [publish it](publishing.md) or build an APK, as below. Heroes are saved per address, so use **Export** and
**Import save** on the title screen to take them along.

## Android (APK)

An APK installs the game on an Android phone or tablet. It runs on Android 7 and later with a 64-bit ARM processor, which is
nearly every phone since 2017. It is about 57 MB.

### Download a test APK

GitHub builds one on every push, so you do not need Android Studio just to play. Open the latest green run on the **Actions** tab,
download `aurora-wood-android`, unzip it, and [put it on your phone](#put-it-on-your-phone). A newer one installs over it and keeps
your heroes. An APK you build yourself has another key and does not, so stay with one of the two or export your heroes first.

The key for these test builds is in `.github/android` with a public password. Never sign a release with it.

### Set up once

1. Install the Godot 4.8 export templates, as above. They include Android.
2. Install [Android Studio](https://developer.android.com/studio) and start it once, so it downloads the Android SDK. It also
   brings the Java that Godot needs.
3. In Android Studio, open **More Actions > SDK Manager**. Tick **Show Package Details**, choose these, and press **Apply**:

| Tab | Package |
| --- | --- |
| SDK Platforms | Android 16: Android SDK Platform 36 |
| SDK Tools | Android SDK Build-Tools: 36.1.0 |
| SDK Tools | Android SDK Command-line Tools: latest |
| SDK Tools | Android SDK Platform-Tools |

4. In Godot, open **Editor > Editor Settings > Export > Android** and check both paths. These are the usual ones:

| Setting | Linux | Windows |
| --- | --- | --- |
| Java SDK Path | The `jbr` folder inside `android-studio` | `C:/Program Files/Android/Android Studio/jbr` |
| Android SDK Path | `/home/YOU/Android/Sdk` | `C:/Users/YOU/AppData/Local/Android/Sdk` |

Then close Godot, so it saves them. The commands below use the same settings.

### Build an APK to try

A debug APK needs no key of your own. Import once after cloning or pulling, then export. On Linux:

```bash
mkdir -p build/android && godot --headless --export-debug Android build/android/AuroraWood-debug.apk
```

On Windows:

```powershell
New-Item -ItemType Directory -Force build\android
```

```powershell
& $godot --headless --export-debug Android build\android\AuroraWood-debug.apk
```

### Put it on your phone

Copy the APK to the phone, for example by USB or a cloud drive, and tap it. Android asks once to allow installs from that app.

With a cable it is quicker: turn on **USB debugging** in the phone's developer options, connect it, and run this. `adb` is in the
SDK's `platform-tools` folder:

```bash
adb install -r build/android/AuroraWood-debug.apk
```

### Build an APK to share

A release APK is faster and has to be signed with your own key. Make the key once, and keep it **outside** the repository.
`keytool` is in the `bin` folder of the Java path above. It asks you to choose a password:

```bash
keytool -genkeypair -keystore aurorawood.keystore -alias aurorawood -keyalg RSA -keysize 2048 -validity 10000
```

Keep a backup of this file and its password. Android only installs an update that is signed with the same key, so without it
players would have to uninstall first and lose their heroes.

Tell Godot about the key, then export. On Linux:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/keys/aurorawood.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=aurorawood
```

```bash
read -rsp "Key password: " GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD && export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
```

```bash
mkdir -p build/android && godot --headless --export-release Android build/android/AuroraWood.apk
```

On Windows:

```powershell
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = "C:\keys\aurorawood.keystore"
```

```powershell
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = "aurorawood"
```

```powershell
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = Read-Host "Key password"
```

```powershell
& $godot --headless --export-release Android build\android\AuroraWood.apk
```

These settings last until you close the window. Share only the `.apk`, not the `.idsig` file beside it.

### Good to know

- Before you share an update, raise `version/code` under `[preset.4.options]` in `export_presets.cfg`. Android refuses a lower
  number. The version players see comes from `project.godot`.
- Keep `package/unique_name` (`com.aurorawood.game`) as it is once people have the game. Android treats another name as another game.
- The debug and the release APK have different keys, so one cannot replace the other. Uninstall the old one first. That deletes its
  heroes, so use **Export** on the title screen before.
- An APK from outside a store makes Android show a warning. Google Play wants an `.aab` file, which this preset does not make.
- For the Android emulator on a PC, turn on `architectures/x86_64` in the preset.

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

Either system can build for the other, and for the web and Android: use the `Windows`, `Linux`, `Web` or `Android` preset with the
matching file name.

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
| `Unable to find Android SDK package ...` | Install the package it names in Android Studio's SDK Manager, in exactly that version |
| `A valid Java SDK path is required` or similar | Set the Java SDK Path in Godot's Editor Settings |
| `App not installed` on the phone | An older copy with another key is installed, or the version code is lower. Export your heroes, then uninstall it |
| Blank page or an error about a file in the browser | Start the local server, and open the `http://` address instead of the file |
| `godot: command not found` | Add Godot's folder to `PATH`, or on Windows set `$godot` again |

## The WebRTC library

`addons/webrtc_native` lets friends connect [directly](coop.md#direct-lines). It comes from the official
[webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) release (MIT; the other licences are in the folder), with only the
files for Windows, Linux, macOS and Android. To update it, copy the same four libraries from a newer release and keep our `webrtc_native.gdextension`.
Browsers have WebRTC built in, so the web version does not include it.
