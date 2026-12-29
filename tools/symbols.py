# Draws the small symbol font assets/symbols.ttf (own shapes, nothing copied):  python tools/symbols.py
# Browsers have no system font behind Nunito, so every symbol used in texts has to be in here.
import struct, math
U = 1000
def ring(r, cx=500, cy=360, n=40, rev=False, a0=0): p = [(cx + r * math.cos(a0 + i * 2 * math.pi / n), cy + r * math.sin(a0 + i * 2 * math.pi / n)) for i in range(n)]; return p[::-1] if not rev else p
def star(k, R, r, cx=500, cy=360): return [(cx + (R if i % 2 == 0 else r) * math.sin(i * math.pi / k), cy + (R if i % 2 == 0 else r) * math.cos(i * math.pi / k)) for i in range(2 * k)]
def rot(p, deg, cx=500, cy=360): a = math.radians(deg); return [(cx + (x - cx) * math.cos(a) - (y - cy) * math.sin(a), cy + (x - cx) * math.sin(a) + (y - cy) * math.cos(a)) for x, y in p]
def cw(p): return p if sum((b[0] - a[0]) * (b[1] + a[1]) for a, b in zip(p, p[1:] + p[:1])) > 0 else p[::-1]
def bar(x0, y0, x1, y1, w): d = math.hypot(x1 - x0, y1 - y0); nx, ny = (y1 - y0) / d * w / 2, -(x1 - x0) / d * w / 2; return [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]
up = [(500, 740), (890, 30), (110, 30)]; arrow = [(120, 300), (120, 420), (520, 420), (520, 620), (900, 360), (520, 100), (520, 300)]
sq = lambda a: [(500 - a, 360 - a), (500 - a, 360 + a), (500 + a, 360 + a), (500 + a, 360 - a)]; x = [bar(200, 60, 800, 660, 150), bar(200, 660, 800, 60, 150)]
heart = [(500 + 25 * 16 * math.sin(t) ** 3, 390 + 25 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in [i * 2 * math.pi / 48 for i in range(48)]]
dia = [(500, 780), (800, 360), (500, -60), (200, 360)]; tick = [(110, 330), (220, 440), (400, 260), (780, 680), (890, 570), (400, 30)]; bolt = [(620, 800), (190, 300), (470, 300), (380, -80), (820, 450), (530, 450)]
stem = [(450, 330), (380, -40), (620, -40), (550, 330)]
G = {'▲': [up], '▼': [rot(up, 180, 500, 385)], '◀': [rot(up, 90, 500, 385)], '▶': [rot(up, -90, 500, 385)], '●': [ring(370)], '○': [ring(370), ring(270, rev=True)], '✕': x, '✖': x, '✗': x, '✹': [star(12, 440, 260)], '➹': [rot([(60, 330), (60, 390), (600, 390), (560, 560), (950, 360), (560, 160), (600, 330)], 40)], '■': [sq(340)], '□': [sq(340), sq(250)[::-1]], '▣': [sq(370), sq(280)[::-1], sq(180)],
 '◆': [dia], '♦': [dia], '★': [star(5, 440, 185, cy=330)], '☆': [star(5, 440, 185, cy=330), cw(star(5, 290, 120, cy=330))[::-1]], '✦': [star(4, 440, 140)], '♥': [heart], '♠': [rot(heart, 180, 500, 400), stem], '♣': [ring(200, 500, 560), ring(200, 300, 270), ring(200, 700, 270), stem],
 '♫': [ring(130, 260, 80), ring(130, 740, 160), bar(355, 80, 355, 700, 70), bar(835, 160, 835, 780, 70), [(320, 700), (320, 560), (870, 640), (870, 790)]], '♪': [ring(150, 380, 80), bar(490, 80, 490, 760, 80), [(450, 760), (760, 560), (720, 420), (450, 580)]], '☀': [ring(210)] + [bar(500 + 270 * math.cos(a), 360 + 270 * math.sin(a), 500 + 420 * math.cos(a), 360 + 420 * math.sin(a), 80) for a in [i * math.pi / 4 for i in range(8)]],
 '→': [arrow], '←': [rot(arrow, 180)], '↑': [rot(arrow, 90)], '↓': [rot(arrow, -90)], '✓': [tick], '✔': [tick], '⚡': [bolt], '⟳': [ring(360, n=40)[:34] + ring(240, n=40)[:34][::-1], [(560, 360), (990, 360), (780, 90)]]}
def glyph(cs):
    if not cs: return b''
    cs = [[(round(a), round(b)) for a, b in c] for c in cs]; al = [p for c in cs for p in c]; xs, ys = [p[0] for p in al], [p[1] for p in al]; o = struct.pack('>hhhhh', len(cs), min(xs), min(ys), max(xs), max(ys)); n = -1
    for c in cs: n += len(c); o += struct.pack('>H', n)
    o += struct.pack('>H', 0) + bytes([1] * len(al)); px = py = 0; X = Y = b''
    for a, b in al: X += struct.pack('>h', a - px); Y += struct.pack('>h', b - py); px, py = a, b
    o += X + Y; return o + b'\0' * (-len(o) % 4)
keys = sorted(G, key=ord); hole = {'○', '□', '☆', '▣'}
gl = [b''] + [glyph(G[k] if k in hole else [cw(c) for c in G[k]]) for k in keys]; loca = [0]
for g in gl: loca.append(loca[-1] + len(g))
codes = [ord(k) for k in keys]; n = len(gl); seg = len(codes) + 1; sr = 2 * 2 ** int(math.log2(seg))
c4 = struct.pack('>HHHHHHH', 4, 16 + 8 * seg, 0, seg * 2, sr, int(math.log2(sr // 2)), seg * 2 - sr) + struct.pack(f'>{seg}H', *codes, 0xffff) + b'\0\0' + struct.pack(f'>{seg}H', *codes, 0xffff) + struct.pack(f'>{seg}H', *[(i + 1 - c) & 0xffff for i, c in enumerate(codes)], 1) + struct.pack(f'>{seg}H', *[0] * seg)
names = {1: 'Junk Symbols', 2: 'Regular', 4: 'Junk Symbols', 6: 'JunkSymbols'}; st = b''; rec = b''
for i, v in names.items(): e = v.encode('utf-16-be'); rec += struct.pack('>HHHHHH', 3, 1, 0x409, i, len(e), len(st)); st += e
T = {'head': struct.pack('>IIIIHHQQhhhhHHhhh', 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, U, 0, 0, 0, -100, 1000, 820, 0, 8, 2, 1, 0), 'hhea': struct.pack('>IhhhHhhhhhhhhhhhH', 0x10000, 900, -200, 0, 1000, 0, 0, 1000, 1, 0, 0, 0, 0, 0, 0, 0, n), 'maxp': struct.pack('>IHHHHHHHHHHHHHH', 0x10000, n, 500, 20, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
 'hmtx': b''.join(struct.pack('>Hh', 1000, struct.unpack('>h', g[2:4])[0] if g else 0) for g in gl), 'cmap': struct.pack('>HHHHI', 0, 1, 3, 1, 12) + c4, 'loca': struct.pack(f'>{n + 1}I', *loca), 'glyf': b''.join(gl), 'name': struct.pack('>HHH', 0, len(names), 6 + 12 * len(names)) + rec + st, 'post': struct.pack('>IIhhIIIII', 0x30000, 0, 0, 0, 0, 0, 0, 0, 0),
 'OS/2': struct.pack('>HhHHHhhhhhhhhhhh', 4, 1000, 400, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) + bytes(10) + struct.pack('>IIII', 0, 0, 0, 0) + b'JUNK' + struct.pack('>HHHhhhHHIIhhHHH', 64, codes[0], codes[-1], 900, -200, 0, 900, 200, 0, 0, 500, 700, 0, 32, 1)}
su = lambda b: sum(struct.unpack(f'>{(len(b) + 3) // 4}I', b + b'\0' * (-len(b) % 4))) & 0xffffffff
k = sorted(T); es = int(math.log2(len(k))); d = struct.pack('>IHHHH', 0x10000, len(k), 16 * 2 ** es, es, 16 * len(k) - 16 * 2 ** es); off = 12 + 16 * len(k); body = b''
for t in k: d += t.encode().ljust(4) + struct.pack('>III', su(T[t]), off + len(body), len(T[t])); body += T[t] + b'\0' * (-len(T[t]) % 4)
open('assets/symbols.ttf', 'wb').write(d + body); print(len(d + body), 'bytes', n - 1, 'symbols')
