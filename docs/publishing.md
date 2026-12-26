# Publishing the web version

Both hosts serve the contents of `build/web`: `index.html` and the files next to it. To get that folder, download
`aurora-wood-web` from a green run on the **Actions** tab, or export it yourself as the
[build guide](building.md#web) shows.

A published site is public. Anyone with the address can play, even if the repository is private.

To let players of the web version join each other with a code, the build needs the address of a relay in `data/net.json`. It holds ours; for your own see [Set up the server](coop.md#set-up-the-server).

| | Netlify | GitHub Pages |
| --- | --- | --- |
| Works with a private repository | Yes, you upload only the built game | Needs a paid GitHub plan |
| Updating | Upload again | By itself, with every push to `main` |
| Setup | An account | One repository setting |

## Netlify

### By drag and drop

1. Download `aurora-wood-web` from the Actions tab and unzip it.
2. Open https://app.netlify.com/drop and sign in.
3. Drag the unzipped folder onto the page. `index.html` must be directly inside that folder.
4. Netlify shows the address. You can change its name in the project's settings.

To update, open the project's **Deploys** page and drag the new folder there.

### From the command line

Needs [Node.js](https://nodejs.org). Sign in once:

```bash
npx netlify-cli login
```

Deploy. The first time, it asks you to create a project or choose one:

```bash
npx netlify-cli deploy --prod --no-build --dir=build/web
```

Leave out `--prod` to get a preview address first. Anyone with that link can open it.

Do not connect the repository to Netlify's automatic builds: its build machines do not include Godot.

## GitHub Pages

The workflow in `.github/workflows/build.yml` tests, builds and publishes the web version with every push to `main`. It needs one setting.

### Set up once

1. Make the repository public: **Settings > General > Danger Zone > Change visibility**. Everything in it, including its history, can then be read
   by anybody. On a paid plan it may stay private.
2. Open **Settings > Pages**. Under **Build and deployment**, set **Source** to **GitHub Actions**.
3. Open the **Actions** tab, choose **Build** on the left, then **Run workflow** on `main`.

After about ten minutes the address is on the `pages` job. It looks like `https://<user>.github.io/aurora-wood/`.

Until step 2 is done, the `pages` job says so and publishes nothing. Later pushes to `main` update the site if all tests pass.

## Install it as an app

On a page with `https`, which both hosts give you, the web version can be installed. It then has its own icon and window, fills the screen, stays
in landscape on phones, and starts without a connection from the second start on.

- **Chrome and Edge:** the **Install** button on the title screen, or the install icon in the address bar. On Android also **Install app** in the menu.
- **iPhone and iPad:** Share, then **Add to Home Screen**. These devices ignore the wish for landscape, so the game asks to turn the device.
- In a phone's browser without installing, **Turn for me** goes to full screen and landscape.

An installed game keeps its files. When there is a new version, the title screen shows **Get the new version**. Saves stay. The browser and the
installed app of the same browser share them.

## Check it

Open the address, click once so the browser allows sound, create a hero, then reload. The hero should still be there.

| Problem | Fix |
| --- | --- |
| Page not found | `index.html` is inside a subfolder. Upload the folder that directly contains it |
| Old version still shows | Choose **Get the new version** on the title screen, or close all tabs of the game and open it again |
| No Install button | It is installed already, the browser is not Chrome or Edge, or the page is not `https` |
| Tiny game on a phone | Hold it sideways, or [install it](#install-it-as-an-app) |
| No sound | Click or press a key. Browsers block sound until then |
| Heroes are missing | Saves belong to one browser and one address. Press **Save folder** on the title screen and choose the folder of before, or use Export and Import |
| The game asks for the folder again | Chrome asks a second question after the folder, if the site may edit files. Press **Allow** there |
| No folder can be chosen | Only Chrome and Edge can, on `https` or `localhost`, and not while the game is embedded in another page, as on itch.io |

## Switches

The web version reads [switches.json](../switches.json) from the `main` branch on GitHub each time it starts, so a change there needs no new build.

| Switch | `true` | `false` |
| --- | --- | --- |
| `web_test_hero` | New heroes on the web can be test heroes | The choice is gone. Test heroes that already exist stay, with their tools |

1. Open `switches.json` on GitHub and click the pencil.
2. Change `true` to `false`, or back, and commit to `main`.
3. Wait about five minutes, then reload the game.

If GitHub cannot be reached, the web version offers no test heroes. Windows, Linux, macOS and Android always do. The repository has to be public. In a
copy of this repository, change the address in `scripts/core/switches.gd` first.
