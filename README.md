English · [Deutsch](README.de.md)

# Junk Jam

![Junk Jam](docs/pics/title.jpg)

A party game for 2 to 8 players. In an attic, the junk comes to life and plays against each other: teapots, alarm clocks, cacti and socks with googly eyes. 92 minigames and four boards, in English and German.

### [▶ Play in your browser](https://junk-jam.zekit.workers.dev)

| | | |
|---|---|---|
| ![Board game](docs/pics/board.jpg) | ![Soccer](docs/pics/soccer.jpg) | ![Obstacle course](docs/pics/dash.jpg) |
| ![Painting the floor](docs/pics/paint.jpg) | ![Kitchen race](docs/pics/karts.jpg) | ![Pancakes](docs/pics/pancake.jpg) |

## How to play together

- **On one screen:** open the page on the big screen. Join with a controller (A / ✕), the keyboard (Space, a second person uses the arrow keys and the period key) or a phone (scan the QR code, no shared Wi-Fi needed).
- **Online:** pass on the four-letter room code. The others open the same page and type it in under "Play online".
- **Controller and mouse together:** press A on the controller in the lobby and pick "It's me". Then you switch between controller and mouse + keyboard whenever you like, for example controller for racing and mouse for shooters.
- **On your own:** add bots in the lobby.

There are three ways to play: **Board game**, **Mixtape** (one game after the other) and **Single game**. Only games that fit the number of players and their devices come up. Shooters need mouse and keyboard and a screen for everybody.

## How it is built

Godot 4.8, exported to WebAssembly. The host's computer runs the game. A small room server on Cloudflare (a Worker with a Durable Object) only passes messages on. Figures, attic, sounds and music are made by scripts in `blender/` and `tools/`.

| Folder | What is in it |
|---|---|
| `core/` | lobby, flow, network, menus, dressing up, sound |
| `kits/` | shared parts: arena, cars, obstacle course, shooter, physics, quiz, drawing |
| `modules/` | one folder per game with `module.json` and `main.gd`; a new folder shows up by itself |
| `boards/`, `maps/`, `editor/` | boards, shooter maps, map editor |
| `web/` | web page, phone page, room server |
| `tests/` | bots, pictures, network and browser tests |

```bash
bash web/build.sh     # build the page
bash web/serve.sh     # run it on http://127.0.0.1:8787
bash tests/check.sh mod=soccer,dash     # let bots play and check
```

The scripts are written for Git Bash on Windows and expect Godot under `C:/Godot` (change it with `GODOT=...`). More details, in German: [README.de.md](README.de.md), [all games](docs/GAMES.md), [how to add a game](docs/MODULES.md), [plan](PLAN.md).

## License

[MIT](LICENSE). Use, change, share or sell the code, figures, sounds, music and texts. The only condition: keep the copyright notice and the license text with it.

Two things are by others and keep their own licenses: the typeface Nunito (`assets/nunito.woff2`, SIL Open Font License) and the shaders captured from Godot (`web/page/shader.json`, MIT). Built versions also contain the Godot Engine. The texts are in [web/page/licenses.txt](web/page/licenses.txt).
