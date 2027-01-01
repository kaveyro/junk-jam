# Writes docs/GAMES.md, the list of all games, from the module.json files.   python tools/games.py
import json, glob, os
G = {'arena': 'Arena', 'fight': 'Kampf', 'shooter': 'Shooter', 'sport': 'Sport', 'race': 'Rennen', 'quick': 'Reaktion', 'reaction': 'Reaktion', 'brain': 'Quiz und Knobeln', 'draw': 'Malen und Schreiben', 'doodle': 'Malen und Schreiben', 'bluff': 'Bluffen'}
m = {}
for f in sorted(glob.glob('modules/*/module.json')): j = json.load(open(f, encoding='utf-8')); j.get('off') or m.setdefault(j['genre'], []).append((os.path.basename(os.path.dirname(f)), j))
n = sum(len(x) for x in m.values()); o = [f'# Alle {n} Spiele', '', 'Erzeugt mit `python tools/games.py`. „Handy“ heißt: braucht ein Handy oder einen eigenen Bildschirm, weil etwas geheim ist oder getippt wird. „Eigener Bildschirm“ heißt: Maus und Tastatur, nur online.', '']
for g, a in sorted(m.items(), key=lambda x: -len(x[1])):
    o += [f'## {G.get(g, g)} ({len(a)})', '', '| Spiel | Englisch | Worum es geht | Spieler | Hinweis | Ordner |', '|---|---|---|---|---|---|']
    for i, j in a: o.append('| **%s** | %s | %s | %d–%d | %s | `%s` |' % (j['name'][1], j['name'][0], j['tag'][1].replace('|', '/'), *j['seats'], {'': '', 'secret': 'Handy', 'mouse': 'Eigener Bildschirm'}.get(j.get('need', ''), j.get('need')), i))
    o.append('')
open('docs/GAMES.md', 'w', encoding='utf-8', newline='\n').write('\n'.join(o)); print(n, {g: len(a) for g, a in m.items()})
