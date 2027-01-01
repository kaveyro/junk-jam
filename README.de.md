[English](README.md) · Deutsch

# Junk Jam

![Junk Jam](docs/pics/title.jpg)

Ein Partyspiel für 2 bis 8 Leute: Auf einem Dachboden erwacht der Krempel zum Leben und spielt gegeneinander. Läuft im Browser, auf Englisch (Standard) und Deutsch.

**Spielen:** https://junk-jam.zekit.workers.dev

- **Am selben Bildschirm:** Seite am großen Bildschirm öffnen. Mitspielen mit Controller (A), Tastatur (Leertaste, eine zweite Person mit Pfeilen und Punkt) oder Handy (QR-Code oben rechts, geht auch ohne gleiches WLAN).
- **Online:** Den Raumcode aus vier Buchstaben weitergeben. Die anderen öffnen dieselbe Seite und tippen ihn unter „Online spielen“ ein, oder öffnen gleich `…workers.dev/#CODE`.
- **Controller und Maus zusammen:** In der Lobby A auf dem Controller drücken und „Das bin ich“ wählen. Dann wechselst du jederzeit zwischen Controller und Maus mit Tastatur, zum Beispiel Controller fürs Rennen und Maus für Shooter.
- **Allein ausprobieren:** Bots in der Lobby dazunehmen, dann „Einzelspiel“.

Drei Arten zu spielen: **Brettspiel** (vier Bretter), **Mixtape** (Spiele hintereinander, einzeln abwählbar) und **Einzelspiel**. Manchmal wird ein Spiel **gekreuzt**, zum Beispiel mit Mondschwerkraft oder Glatteis.

## Ordner

| Ordner | Inhalt |
|---|---|
| `core/` | Lobby, Ablauf, Netz, Menüs, Figuren-Anpassung, Ton |
| `kits/` | Gemeinsame Bausteine: Arena, Autos, Hindernislauf, Shooter, Physik, Quiz und Malen |
| `modules/` | Je Spiel ein Ordner mit `module.json` und `main.gd`. Ein neuer Ordner taucht von selbst im Regal auf |
| `boards/`, `maps/`, `editor/` | Spielbretter, Shooter-Karten, Karten-Editor |
| `blender/`, `tools/` | Skripte, aus denen Figuren, Dachboden, Klänge und Musik entstehen |
| `web/` | Webseite, Handyseite und Raumserver (Cloudflare Worker) |
| `docs/` | [Liste aller Spiele](docs/GAMES.md), [Anleitung für ein neues Spiel](docs/MODULES.md) |

## Befehle (Git Bash)

| Zweck | Befehl |
|---|---|
| Skripte prüfen | `bash tests/syntax.sh` (nach neuen Dateien mit `import`) |
| Spiele mit Bots prüfen | `bash tests/check.sh mod=soccer,dash` oder ohne `mod` alle |
| Bilder machen | `bash tests/shots.sh mod=soccer n=6 at=10,30`, liegt dann in `shots/` |
| Netzspiel prüfen | `bash web/serve.sh`, dann `bash tests/net.sh mod=soccer` |
| Seite bauen | `bash web/build.sh` (mit `windows` auch das Programm) |
| Seite im Browser prüfen | `node tests/web.mjs http://127.0.0.1:8787 soccer`, `node tests/flow.mjs` |
| Handy, Gast und Host nebeneinander | `node tests/secret.mjs wave 5,14` |
| Schwachen Rechner nachstellen | `node tests/slow.mjs 1/8` |
| Alle Spiele nacheinander, Host und Gast | `node tests/tour.mjs karts,fish` |
| PS5-Controller im Steam-Modus (`web/page/ps5.js`) | `node tests/ps5.mjs` |
| Kaputte Nachrichten von Gast und Handy | `bash tests/fuzz.sh` |
| Steuerung von Brüllhalla, Knopf für Knopf | `-- test feel` |
| Zahlen zu Brüllhalla (Dauer, Treffer, Waffen) | `-- test brawl n=4 arena=2` |
| Hindernisse der Parcours | `-- test course` |
| Schusslinien gegen das Bild | `godot --headless --path . -s tests/hits.gd` |
| Ein Spiel im Browser mit gedrückten Tasten | `node tests/play.mjs rumble 30 hold=KeyD tap=Space:900` |
| Mal- und Schreibspiele im Browser | `node tests/draw.mjs sketchy 60` |
| Controller und Maus in einer Hand | `node tests/both.mjs`, `node tests/unplug.mjs` |
| Lobby, Gamepads, Maus | `node tests/lobby.mjs`, `node tests/pad.mjs`, `node tests/aim.mjs` |
| Shooter: Laden und Klänge, Karten, Rundenstatistik | `node tests/shop.mjs`, `godot --headless --path . -s tests/maps.gd`, `bash tests/rounds.sh` |
| Shader neu mitschneiden | `bash web/shaders.sh 1/3`, `2/3`, `3/3`, dann `join` und neu bauen |
| Vorschaubilder | `bash tools/thumbs.sh soccer` |
| Spieleliste erneuern | `python tools/games.py` |
| Klänge und Musik | `python tools/sound.py` |
| Figuren | `bash tests/figs.sh` |

Godot 4.8 wird unter `C:/Godot` erwartet (`GODOT=…` ändert das), Blender, Node und ffmpeg im Suchpfad oder am üblichen Ort.

## Veröffentlichen

`node web/publish.mjs plan` schreibt die Dateiliste, damit wird bei Cloudflare eine Hochlade-Sitzung für den Worker `junk-jam` geöffnet, `node web/publish.mjs upload` schickt die Dateien. Genaueres steht am Anfang von `web/publish.mjs`.

## Wie das Netz funktioniert

Ein Computer ist der Host und rechnet das Spiel. Der Raumserver bei Cloudflare reicht nur Nachrichten weiter, kennt keine Namen und speichert nichts außer dem Raumcode und zufälligen Schlüsseln, bis der Raum leer ist. Geht die Verbindung des Hosts kurz weg, wartet der Raum 25 Sekunden.

## Lizenz

[MIT](LICENSE). Code, Figuren, Klänge, Musik und Texte darf jeder benutzen, ändern, weitergeben oder verkaufen. Einzige Bedingung: Der Urheberhinweis und der Lizenztext bleiben dabei.

Zwei Dinge stammen von anderen und behalten ihre eigene Lizenz: die Schrift Nunito (`assets/nunito.woff2`, SIL Open Font License) und die aus Godot mitgeschnittenen Shader (`web/page/shader.json`, MIT). Fertig gebaute Versionen enthalten außerdem die Godot Engine. Die Texte stehen in [web/page/licenses.txt](web/page/licenses.txt).
