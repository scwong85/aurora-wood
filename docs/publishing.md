# Publishing the web version

Both hosts serve the contents of `build/web`: `index.html` and the files next to it. To get that folder, download
`aurora-wood-web` from a green run on the **Actions** tab, or export it yourself as the
[build guide](building.md#web) shows.

A published site is public. Anyone with the address can play, even if the repository is private.

To let players of the web version join each other with a code, put the address of [your relay](coop.md#set-up-the-server) into `data/net.json` first.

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

## Check it

Open the address, click once so the browser allows sound, create a hero, then reload. The hero should still be there.

| Problem | Fix |
| --- | --- |
| Page not found | `index.html` is inside a subfolder. Upload the folder that directly contains it |
| Old version still shows | Reload with Ctrl+Shift+R (Cmd+Shift+R on a Mac) |
| Tiny game on a phone | Hold it sideways. In the browser menu, "Add to Home screen" gives it more room |
| No sound | Click or press a key. Browsers block sound until then |
| Heroes are missing | Saves belong to one browser and one address. Use Export and Import on the title screen to move them |
