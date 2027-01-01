# Junk Jam: Plan

Stand 29.12.2026.

## Worum es geht

Auf einem Dachboden erwacht der Krempel zum Leben und spielt gegeneinander: Teekannen, Wecker, Kakteen und Socken mit Glubschaugen. 2 bis 8 Leute, im Browser, auf Englisch und Deutsch, am Sofa, übers Netz oder gemischt.

**Regeln, an denen jede Idee gemessen wird**

1. In 15 Sekunden verstanden: ein Satz, ein Bild, höchstens drei Knöpfe.
2. Alle spielen immer. Wer ausscheidet, hat bald wieder etwas zu tun.
3. Nur der beste Moment eines großen Spiels, nicht das ganze Spiel in klein.
4. Eigener Stil, eigene Namen, eigene Karten. Regeln darf man nachahmen, Gestaltung nicht.
5. Ein Spiel kennt nur den Kern, nie ein anderes Spiel. So kann man jedes einzeln bauen, prüfen und wegwerfen.

## Was es gibt

| Bereich | Stand |
|---|---|
| Spiele | alle in [docs/GAMES.md](docs/GAMES.md), dazu Kreuzungen wie Mondschwerkraft, Glatteis oder Dunkelheit |
| Arten zu spielen | Brettspiel mit vier Brettern, Mixtape, Einzelspiel |
| Brettspiel | alle wählen gleichzeitig (60/35 s, jede Antwort verlängert), dann läuft einer nach dem anderen (Rückmeldung vom 29.12.) |
| Counter-Steak | Karte „Garage Sale“ (60×46, zwei Plätze, `tools/map_sale.py`), Laden mit Murmeln, vier Runden gewinnen, Seitenwechsel nach drei; wer wie oft gewinnt: `bash tests/rounds.sh` |
| Figuren | Krempel aus Blender mit Farben, Mustern, Augen, Mund, Hut, Rücken, Händen, Füßen und Siegestanz |
| Mitspielen | Controller, zwei an der Tastatur, Handy per QR-Code, eigener Computer per Raumcode |
| Auswahl | es kommen nur Spiele dran, die zu Spielerzahl und Geräten passen |
| Karten-Editor | Shooter-Karten bauen, ausprobieren, als Text weitergeben |
| Ton | alles selbst erzeugt: Klänge, Musik, Spielzeugstimmen |
| Bots | in jedem Spiel, füllen auf und springen ein, wenn jemand weg ist |

## Entscheidungen

| Frage | Entschieden | Warum |
|---|---|---|
| Womit | Godot 4.8, im Browser als WebAssembly | läuft auch als Windows-Programm, ein Bauplan für beides |
| Wer rechnet | der Computer des Hosts, die anderen schicken nur Eingaben | billig und einfach; unter Freunden ist Schummeln zu verschmerzen |
| Verbindung | Raumserver bei Cloudflare, der nur weiterreicht | geht überall, auch im Mobilfunk, und niemand sieht fremde IP-Adressen |
| Physik | eigene, kleine | gleich schnell im Browser, ohne Bild prüfbar |
| Shooter | Maus und Tastatur, jeder am eigenen Bildschirm | Vorgabe |
| Neue Spiele | ein Ordner mit zwei Dateien | [docs/MODULES.md](docs/MODULES.md) erklärt den Bau |

## Was es kostet

Der kostenlose Tarif von Cloudflare reicht nach meiner Rechnung für ungefähr vier Stunden Online-Runde zu fünft am Tag, alle Räume zusammen. Danach ist bis zum nächsten Tag (0 Uhr UTC) Schluss mit neuen Räumen. Der bezahlte Tarif ab 5 Dollar im Monat hebt das auf. Spielen am selben Bildschirm mit Controllern und Tastatur braucht den Server gar nicht, Handys schon.

## Erledigt am 01.01.2027 (Rückmeldung vom 29.12.2026, Fassung 0.4.0)

- **Versteckt** (`"off": true` in `module.json`): Über den Daumen, Für die Tonne, Badematten-Ahoi, Nachmacher, Hütchenspiel, Kissenkönig, Kopfsache, Im Porzellanladen. Es bleiben 84 Spiele.
- **Reinfall Guys** (`dash`): eine Show aus drei Runden mit zwölf Teilnehmern, fünf neue Hindernisse, Hechtsprung, Festhalten, Finale um die Krone; wer raus ist, darf stören
- **Brüllhalla** (`rumble`): neu gebaut. Fünf Knöpfe (Springen, leicht, schwer, Ausweichen, Werfen), Sprint und Sprintsprung, zwei Luftsprünge, Wandsprung, schnelles Fallen, Angriff aus dem Ausweichen, dreizehn Schläge, sieben Waffen mit eigenen Schlägen (zwei je Figur), Bombe, Mausefalle, Nadelkissen, fünf Karten, Schaden als Farbe
- **Rempelernte** größere Platte, **Overkokelt** kein Bremsen an Kanten, **Achtung, das Kabel!** ohne Lücken, **Plumps Club** sicherer Start
- **Shooter**: Schüsse prüfen gegen das gezeigte Modell statt gegen grobe Kästen
- **Draufvoll, Garstig Phone, Kritzl.oi, Fibkohl**: Bilder und Auswahl immer sichtbar, das Textfeld bleibt aktiv, nicht abgeschickte Bilder gehen nicht verloren

Offen: Brüllhalla kennt nur die Spielart mit drei Leben. Denkbar sind Teams und ein Spiel auf Zeit.

## Wie es weitergeht

**Zuerst: spielen.** Alles wurde von Bots und an Bildern geprüft, noch nie von Menschen. Nach dem ersten Abend zu viert wissen wir mehr als nach zehn weiteren Spielen. Danach:

1. **Aussortieren und nachschärfen.** Je Spiel: Verstanden? Gelacht? Nochmal? Wer zweimal Nein bekommt, wird umgebaut oder fliegt.
2. **Steuerung und Tempo** nach echten Händen einstellen, vor allem auf dem Handy und in den Shootern.
3. **Klänge** anhören und die nervigen austauschen.

**Ideen für später**

- Münzen, mit denen man Teile für die Figuren freischaltet
- selbst Gemaltes direkt auf der Figur (die eigene Fahne auf dem Rücken gibt es schon)
- Zuschauer mit dem Handy, die Störungen auslösen
- Regal für Karten aus der Community, mit Meldeknopf
- Karten-Editor auch für Hindernisläufe und Bretter
- eigene Wortlisten und Fragen für die eigene Runde
- eigene Adresse statt workers.dev
- Steam-Fassung mit denselben Räumen
