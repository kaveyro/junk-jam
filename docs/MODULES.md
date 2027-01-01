# Building a cartridge (minigame) for Junk Jam

Junk Jam is a party game for 2 to 8 players: couch (one screen), online (own screens) or phones as controllers. It runs in the browser and on
Windows, Godot 4.8, GDScript, **GL Compatibility renderer**, no threads. Tone: a dusty attic where junk came alive. Toys, kitchen stuff, silly physics, warm
70s colours. Slapstick, never mean, never gory. No brand names, no copied maps, characters, logos or melodies of other games; genres and rules may be imitated.

A cartridge is one folder: `modules/<id>/module.json` + `modules/<id>/main.gd` (plus own data files). It knows the core (`core/`) and a kit (`kits/`),
never another module. Read `core/module.gd`, `kits/arena.gd`, `kits/make.gd`, `kits/fig.gd`, `kits/fx.gd` first (short), then two or three modules close to
what you build (`modules/spin`, `modules/tails`, `modules/hotpack`, `modules/crumbs`, `modules/soccer`, `modules/rumble` = side view, `modules/surge` = micro games,
`modules/trivia`/`bluff`/`doodle` = question games on `kits/talk.gd`, `modules/race` = cars, `kits/course.gd` = obstacle course).

## module.json
```
{"name":["English","Deutsch"], "tag":["One or two short sentences: what to do, how to win.","…"], "btn":[["Move","Laufen"],["what A does","…"],["B","…"],["C","…"]],
 "genre":"arena|sport|race|fight|quick|brain|draw|bluff|shooter", "color":"#hex", "seats":[2,8], "need":"", "teams":"two", "length":"short|mid|large", "secs":75,
 "music":"play|tense|think", "cross":["moon","ice","dark","turbo","giant","tiny"]}
```
`btn` lists stick first and then only the buttons really used (max 3 buttons: A, B, C; with `"keys":"brawl"` five: jump, light, heavy, dodge, throw = `p.hit[0..4]`, see core/devices.gd). `need`: "" = any device, "secret" = players type/draw/see something others must not see
(phone or own screen), "mouse" = mouse + keyboard and own screen. `teams` only for two-team games. `length` large gives double coins. `secs` = time limit.
`cross` = crossings that make sense: they only turn `kn("grav")`, `kn("fric")`, `kn("speed")`, `kn("size")`, `knob.has("dark")`. Only list those you honour.
All texts exist in English and German. German: natural, with real ä ö ü ß, informal "du/ihr". Text in code: `L.t("en","de")`, `L.p([en, de])`; `fx("say", [["en","de"], color])`.

## Rules of the contract
* The **host** runs `setup()` and `tick(dt)` (60/s), `bot(id, pad, dt)`, `rank()`. **Every computer** runs `build()`, `view(dt)`, `chip(id)`, `on_fx`, `on_key` and only looks at `K` and `S`
  (and `info, ids, team, knob, time, limit`). Never read host-only variables in `build()/view()`: on a guest they are empty. Constants and values derived from K are fine.
* `S` = everything that moves; replaced/filled every tick, sent 30/s. Keep it under ~2.5 KB with 8 players (Vector2/Vector3, ints, short arrays). `K` = what changes rarely; call `touch()` after changing it. Set K in `setup()`.
* One-off events: `fx(name, args)`. Common: `snd(name, pitch)`, `fx("shake",[.5])`, `fx("burst",[pos,color,n])`, `fx("boom",[pos,radius])`, `fx("say",[text,color])` (big text, use rarely), `fx("at",[pos,text,color])`. Own names arrive in `on_fx(n, a)` (call `super(n, a)`).
  Sounds: see `sound/*.wav` (file name = snd name).
* `pad(id)`: `.move` (Vector2, y down/towards the camera), `.aim`, `.down(0..2)`, `.hit[0..2]` (pressed this tick; valid in tick only).
* `rank()` returns groups of seats, best first, ALL ids exactly once: `[[3],[1,4],[2]]`. Use `rank_by(func)` or `rank_teams(a, b)`. Ties should be rare in the middle, fine for a draw.
* End: set `over = true`, or time runs out (`limit`). The round must always end.
* `bot(id, p, dt)` presses buttons like a human (`p.move`, `p.press(b,on)`, `p.tap(b)`), with small mistakes, so that a round with bots is lively. Bots are also the test.
* Random numbers in rules: `rng`. In `build()` use an own RandomNumberGenerator with a fixed seed or a seed from K, so all computers agree.
* Never load outside content, never use `eval`-like things. No threads, no compute, no screen-reading shaders that need Forward+. Keep draw calls and light counts low (browser!). Reuse meshes and materials via `Make`.
* All players must be found at a glance on a TV from 3 m: figures large, colours of `Game.me.color(id)` or team colours, camera static or following the pack. A game must be understood in 5 seconds.

## Look and feel (what makes it good)
`Make.world(self, top_color, low_color, dark)` first, `camera(from, to, fov)`. Playfield = toy-like set piece on a "table" (`board(...)`, `Make.box`, `Make.tube`, …), rounded, chunky, with 8–20 decorative junk pieces that tell where we are (kitchen, laundry room, toy chest, tool bench …). Below lies the attic floor with a rug automatically.
Juice: every hit, pickup, score, elimination gets sound + burst or shake or squash. Anticipation (warnings before danger), comeback chances, escalation towards the end. Eliminated players should be out for a short time only, or rounds be short.
Fig: `Fig.of(id, team_or_-1)`, `.vel`, `.air`, `.mood` ("", cheer, sad, carry, stun, sit, aim), `.act("punch|throw|hurt|jump|land")`. Keep `figs` = seat -> Fig (the result screen uses it). Arena kit does walking, dash, shove, push, bump, walls, holes (`floor_at` = -INF), pack/show.

## GDScript traps (all happened here)
* `if a: x; if b: y` + next line `else:` → the else belongs to the LAST if. Use blocks. `python tests/dangling.py modules/<id>` finds and repairs these (give it only your own files).
* `if x: a; b` puts b inside the if. A `for`/`if`/`match` branch after `;` on a one-liner swallows the rest of the line.
* `:=` cannot infer from Dictionary/Array values: write the type (`var d: float = pl[i].x`).
* No nested function names that exist in Object/Node (`free`, `get`, `set`, `name`, `rotate` …). Loop variable names may not repeat an outer one.
* Do not erase from an array while iterating it: iterate `.duplicate()`.
* Lambdas capture by value.

## Testing (Git Bash, from the project folder)
```
bash tests/syntax.sh [import]                      # parse check; "import" after adding a class_name or assets
bash tests/check.sh n=2,3,5,8 quick mod=a,b        # complete rounds with bots, prints rounds: seconds, groups, bytes of S, speed. Without "quick": all crossings
G="C:/Godot/Godot_v4.8-stable_win64_console.exe"; $G --headless --path . -- test watch mod=a n=4 get=pts,time every=300 seed=3      # print variables over time
RES=960x540 bash tests/shots.sh mod=a,b n=6 at=5,20 [cross=dark] [intro]      # pictures -> shots/a_5.jpg …
python tests/sheet.py shots/_a.jpg 2 shots/a_5.jpg shots/b_5.jpg              # contact sheet, then look at it
```
Windowed runs only through `tests/shots.sh` (hidden desktop, no sound): never open a window, grab the mouse or play sound on the user's computer.
Always look at your pictures critically with 2 and with 8 players, fix what is unreadable, empty, overexposed, clipped or boring. Then run the full contract check.
Watch the numbers: does the game end in a sensible time, are scores spread, does anyone ever die/score, do bots get stuck?

## Sounds (new, tools/sound.py)
`snd(name, pitch)` knows, besides the old ones: boing squeak splat honk toot quack clang zap sizzle slide_up slide_down bubble glass wood register camera magic fire freeze drumroll bell slip grab throw page snore cheer aww ooh clap, and toy voices ouch yay hup laugh fall blab (one of several variants is picked). Figures shout by themselves on `act("hurt"|"jump"|"trip"|"break")` and mood cheer/dance.
Music follows the genre; `"music"` in module.json may name another tune: lobby play play2 race sport fight tense think doodle sneak board final.
New in kits/fig.gd: moods dance wave scared sleep, acts break wave scratch sneeze trip hop yawn shrug, `gaze` (world point), `lively`.
`python tests/dangling.py` always with your own paths, otherwise it edits everybody's files.

kits/arena.gd: `decor(kinds, wood, …)` puts a table with junk (kits/junk.gd) around the field, `tally()` paints a team score on the ground, `fx("wave", [pos, radius, colour])` a ring. Figures are drawn 1.24x larger than they collide.
Controllers and phones tremble by themselves on `fx("act", [id, "hurt"|"break"])`; `Game.me.buzz(id, ms)` for more.
