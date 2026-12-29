# Draws maps/garagenflohmarkt.json, the big map with two sites:   python tools/map_sale.py [show]
import json, sys
W, H = 60, 46
g = [['#'] * W for _ in range(H)]; obj = []; zones = []; signs = []
def r(c, x, y, w=1, h=1):
    for j in range(y, y + h):
        for i in range(x, x + w): g[j][i] = c
def put(k, x, y, t=0): obj.append([k, x, y, t])
def zone(en, de, x, y, w, h): zones.append([en, de, x, y, w, h])
def room(en, de, x, y, w, h): r('.', x, y, w, h); zone(en, de, x, y, w, h)

# ---- rooms. attackers start in the south, defenders in the north. A is in the east, B in the west
room("Car Boot", "Kofferraum", 21, 38, 18, 7)
room("Defenders' Lawn", "Rasen", 23, 1, 14, 6)
room("Alley", "Gasse", 2, 37, 17, 6); r('.', 19, 39, 2, 4)
room("Hose Lane", "Schlauchweg", 2, 25, 6, 12)
room("Tunnel", "Tunnel", 3, 20, 4, 5)
room("Site B", "Platz B", 2, 8, 17, 12)
room("Hedge", "Hecke", 9, 2, 14, 4); r('.', 11, 6, 3, 2)
room("Market", "Markt", 23, 14, 13, 18); r('.', 27, 32, 5, 6); zone("Slope", "Rampe", 27, 32, 5, 6)
room("Garage Door", "Garagentor", 28, 7, 4, 7)
room("Storeroom", "Lager", 10, 24, 11, 10)
room("Book Way", "Bücherweg", 19, 15, 4, 3)
room("Drive", "Einfahrt", 39, 39, 12, 4)
room("Long Row", "Lange Reihe", 51, 22, 7, 21)
room("Site A", "Platz A", 41, 7, 17, 13); r('.', 52, 20, 5, 2)
room("Terrace", "Terrasse", 37, 2, 14, 4); r('.', 45, 6, 3, 1)
room("Stairs", "Treppe", 36, 16, 5, 3)
room("Workshop", "Werkstatt", 39, 24, 10, 10); r('.', 43, 20, 3, 4)

# ---- doors and windows between them
r('n', 8, 28, 2, 2); r('n', 21, 27, 2, 2); r('n', 13, 34, 2, 3)          # storeroom: lane, market, alley
r('n', 36, 28, 3, 2); r('n', 49, 26, 2, 2); r('n', 43, 22, 3, 1)         # workshop: market, long row, site A
r('w', 21, 31, 2, 1); r('w', 37, 25, 2, 2) ; r('.', 36, 25)               # windows on the market
r('n', 3, 22, 4, 1); r('n', 28, 10, 4, 1); r('n', 19, 15, 1, 3)
r('n', 45, 6, 3, 1); r('n', 11, 6, 3, 1)

# ---- car boot
put('car', 23, 43); put('gift', 36, 38); r('C', 21, 38, 1, 1); r('c', 22, 38, 2, 1); r('o', 34, 44); put('jar', 27, 38 + 5)
# ---- alley
r('C', 12, 37, 2, 1); r('c', 6, 41, 2, 2); put('can', 17, 37); put('battery', 2, 37); r('=', 9, 42, 3, 1)
# ---- hose lane, tunnel
r('C', 2, 31, 2, 1); r('c', 6, 34, 2, 1); r('o', 7, 27); r('c', 3, 24)
# ---- site B: a barbecue on a low deck
r('1', 5, 12, 9, 7); r('2', 6, 13, 7, 5)
put('radio', 6, 13); r('C', 2, 10, 2, 2); r('c', 4, 10); r('C', 16, 12, 2, 1); r('c', 17, 13); r('O', 15, 18); put('teapot', 15, 8)
r('c', 9, 19, 2, 1); r('=', 2, 16, 2, 1); put('dice', 12, 16)
# ---- hedge
r('c', 17, 2, 2, 1); r('C', 13, 4, 1, 2); r('o', 20, 5)
# ---- defenders
put('tools', 24, 1); r('c', 34, 5, 2, 1); r('C', 32, 1, 2, 1)
# ---- garage door, market
r('c', 28, 12); r('=', 31, 8, 1, 2)
r('4', 27, 20, 5, 4); r('2', 26, 21, 1, 2); r('1', 25, 21, 1, 2); r('2', 32, 21, 1, 2); r('1', 33, 21, 1, 2); r('c', 28, 20, 2, 1); r('c', 30, 23, 2, 1)     # the table everybody wants to stand on
for x, y in ((28, 20), (29, 20), (30, 23), (31, 23)): g[y][x] = '4'
put('duck', 24, 15); put('boot', 33, 14, 0); r('C', 23, 25, 1, 2); r('c', 24, 26); r('C', 34, 30, 2, 1); r('c', 33, 30); r('=', 27, 17, 3, 1); r('=', 29, 27, 3, 1); r('O', 35, 21); r('o', 23, 20); put('mug', 24, 29)
# ---- slope
r('c', 27, 35, 2, 1); r('o', 31, 33)
# ---- storeroom
put('clock', 11, 24); r('C', 15, 26, 1, 4); r('c', 16, 29); r('1', 18, 24, 1, 2); r('2', 19, 24, 2, 2); put('bricks', 17, 32); r('C', 10, 31, 1, 2); r('c', 12, 31, 1, 1)
# ---- stairs up to A
r('c', 37, 16)
# ---- workshop
put('toaster', 40, 24); r('C', 44, 27, 1, 4); r('c', 45, 30); r('2', 39, 32, 3, 2); r('1', 42, 32, 1, 2); put('jar', 47, 32); r('c', 47, 24, 2, 1)
# ---- drive, long row
r('C', 44, 39, 2, 1); r('c', 41, 42, 2, 1); put('lamp', 51, 41)
r('C', 51, 33, 2, 1); r('c', 53, 33); r('C', 56, 28, 2, 1); r('c', 55, 28); r('o', 52, 25); r('c', 57, 37); put('gift', 56, 38); r('=', 54, 23, 2, 1)
# ---- site A: a play mat between towers of cartons
r(',', 45, 10, 8, 7); put('x', 49, 13); put('x', 9, 15); r('C', 46, 10, 1, 2); r('c', 47, 10); r('C', 53, 15, 2, 2); r('c', 52, 16); put('tools', 47, 16, 0); put('can', 54, 9)
r('1', 56, 12, 1, 4); r('2', 57, 12, 1, 4); r('=', 42, 12, 1, 3); r('C', 41, 19, 2, 1); r('c', 43, 18); r('O', 51, 8); r('c', 41, 8, 1, 2); r('o', 56, 18)
# ---- terrace
r('c', 42, 4, 2, 1); r('C', 49, 2, 2, 2); r('o', 38, 2)
# ---- lawn green under the defenders is the rug
for y in range(1, 7):
    for x in range(23, 37):
        if g[y][x] == '.': g[y][x] = ','

for x, y in ((29, 42), (31, 42), (33, 42), (30, 40), (32, 40)): put('a', x, y, 4)
for x, y in ((28, 2), (30, 2), (29, 4), (31, 4), (27, 4)): put('b', x, y, 0)
for x, y in ((4, 39), (55, 40), (30, 30), (4, 18), (56, 8), (12, 3)): put('f', x, y, 0)
for x, y in ((12, 28), (47, 28), (29, 25), (39, 4), (15, 4)): put('h', x, y)

# ---- painted on the walls: what is where   [text, x, y of the floor cell in front, where the reader looks to: 0 down 2 right 4 up 6 left]
for s in (["B", 21, 43, 6], ["A", 38, 43, 2], ["B", 23, 30, 6], ["A", 35, 27, 2], ["A", 35, 19, 2], ["B", 23, 18, 6], ["A", 57, 22, 4], ["A", 51, 22, 4], ["B", 2, 25, 4], ["B", 7, 25, 4], ["B", 23, 6, 6], ["A", 36, 6, 2]):
    dx, dy = {0: (0, 1), 2: (1, 0), 4: (0, -1), 6: (-1, 0)}[s[3]]; assert g[s[2]][s[1]] in '.,' and g[s[2] + dy][s[1] + dx] == '#', s; signs.append(s)

# nobody sees the inside of a wall: only cells that touch a room become something
def openish(c): return c != '#' and c != ' '
f = [row[:] for row in g]
for y in range(H):
    for x in range(W):
        if g[y][x] == '#' and not any(openish(g[j][i]) for j in range(max(0, y - 1), min(H, y + 2)) for i in range(max(0, x - 1), min(W, x + 2))): f[y][x] = ' '
rows = [''.join(q) for q in f]
json.dump({"v": 1, "name": "Garage Sale", "by": "Junk Jam", "theme": "yard", "w": W, "h": H, "for": ["circuit"], "rows": rows, "obj": obj, "path": [], "zones": zones, "signs": signs}, open("maps/garagenflohmarkt.json", "w", encoding="utf8", newline="\n"), ensure_ascii=False, separators=(',', ':'))
if 'show' in sys.argv:
    P = {"mug":(2,2),"teapot":(3,3),"jar":(2,2),"can":(2,2),"lamp":(2,2),"duck":(2,2),"clock":(2,2),"radio":(3,2),"toaster":(3,2),"car":(4,2),"boot":(3,2),"dice":(1,1),"battery":(2,1),"tools":(4,2),"gift":(2,2),"bricks":(3,1)}
    q = [list(s) for s in rows]
    for k, x, y, t in obj:
        w, h = P.get(k, (1, 1))
        for j in range(h):
            for i in range(w):
                if q[y + j][x + i] not in '.,2' : print('!! ', k, x, y, 'on', q[y + j][x + i])
                q[y + j][x + i] = k[0].upper() if k in P else k
    print('    ' + ''.join(str(i // 10) if i % 10 == 0 else ' ' for i in range(W))); [print('%2d  ' % y + ''.join(s)) for y, s in enumerate(q)]
