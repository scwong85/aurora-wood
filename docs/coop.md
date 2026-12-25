# Playing with friends

Up to four heroes go through the Shifting Wood together. The rest of the world stays your own.

- **On the same Wi-Fi** nothing needs to be set up. Works between the Windows, Linux, macOS and Android versions.
- **Over the internet** you need a small relay server. It is in this repository, is free to run for a few friends, and takes about ten
  minutes to set up once. This way also works in the browser.

## Play

1. One of you opens the party: pause menu (Esc), **Play with friends**. This hero is the host.
2. The others open the same window and join with the six-digit code, or, on the same Wi-Fi, with the address the host sees.
3. The others press **I am ready**. They can keep playing until it starts.
4. The host presses **Choose a way** in the same window, or talks to Somni, and picks a part of the wood. Everybody who is ready and has the
   level for it goes in.

Good to know:

- **Levels may differ.** Everybody fights monsters of their own level, so a level 35 and a level 100 hero can play together.
- Everybody gets their own loot, coins, EXP and chest. Each friend adds 10% to EXP and to the chests. Monsters have more health.
- The party shares its revives. Without any left, a fallen hero gets up when the others clear the area. The run ends when nobody stands.
- When somebody uses an open gate, the party follows five seconds later, or at once when everybody has used it. Loot on the ground comes along.
- Healing skills and holy ground heal friends too.
- The game does not pause for windows during a shared run, and the slower game speed setting waits until it is over.
- If the host leaves before the end, the run is over for everybody, and all keep what they picked up.
- Everybody needs the same version of the game.

### On the same Wi-Fi

The host presses **Open a party here** and reads out the address, for example `192.168.0.12`. If Windows asks whether the game may use the
network, allow it for private networks. The game uses TCP port 8910.

It does not work when: the Wi-Fi keeps devices apart (many guest and hotel networks do), or somebody plays in a browser. Use the server then.

## Set up the server

The relay only passes messages on. It stores nothing and knows nothing about heroes or saves.

### Free, on render.com

Render reads `render.yaml` from this repository.

1. Create an account at [render.com](https://render.com) and connect it to GitHub.
2. **New**, **Blueprint**, and choose this repository. Confirm the service `aurora-wood-relay`.
3. When it is live, copy its address, for example `https://aurora-wood-relay-xxxx.onrender.com`. Opening it in a browser shows "Aurora Wood relay".

A free server [falls asleep after 15 minutes without players](https://render.com/docs/your-first-deploy) and needs about a minute to wake up. The
game waits for that. Render may also restart it now and then, which ends a run. A paid plan does neither.

### On your own computer or server

With Node.js 20 or newer:

```bash
cd server/relay && npm ci --omit=dev && node server.js
```

Or with Docker:

```bash
docker build -t aurora-wood-relay server/relay && docker run -d --restart unless-stopped -p 8910:8910 aurora-wood-relay
```

Players then use `ws://your-address:8910`. For the web version of the game, which is on an `https` page, browsers only allow a server with a
certificate (`wss://`), so put a proxy such as Caddy in front:

```
relay.example.com {
	reverse_proxy localhost:8910
}
```

Settings, all optional: `PORT`, `MAX_ROOMS` (500), `MAX_CONNECTIONS` (2000), and `TRUST_PROXY=1` behind a proxy, so that limits count players and
not the proxy.

### Tell the game

Put the address into `data/net.json` and build the game. Everybody with that build can then play with a code alone:

```json
{
  "relay": "https://aurora-wood-relay-xxxx.onrender.com",
  "lan_port": 8910
}
```

To try a server without a new build, type its address into **Play with friends**.

## If it does not work

| You see | Try |
| --- | --- |
| Nobody answers at this address | Open the server's address in a browser. On Wi-Fi: same network, the firewall of the host, and the address again |
| There is no party with this code | The host has closed the party. Codes change every time |
| The party plays version ... | Update, so that both have the same version |
| Another program uses this connection | A second copy of the game hosts already |
| Nothing moves for a friend | The host's game must stay open and visible. Browsers and phones stop games in the background |

## How it works

`Party` (`scripts/net/party.gd`) keeps the list of heroes and the messages, `NetLink` the connection, and `SharedRun` the run. `LanRelay` is the same relay as
`server/relay/server.js`, inside the game.

- The relay understands four JSON messages (`create`, `join`, `ping` and its answers) and passes binary frames on. Byte 0 is the receiver, and becomes
  the sender. The rest is a Godot array without objects. `Party.SHAPES` lists every message; anything that does not fit is dropped.
- The host sends the seed of the run, and every game builds the same areas from it.
- The host's game moves the monsters and sends their places 12 times a second. Every game decides for itself what hits its own hero, so a slow
  connection never feels unfair.
- Damage travels as a share of a monster's health. That is what lets heroes of different levels fight the same monster.
- This is a game among friends. A changed game could cheat, and the relay does not try to prevent it.

`tools/coop_test.sh` plays whole runs with several copies of the game at once, over both relays.
