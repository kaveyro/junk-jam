# Reads the QR code out of a lobby picture with its own decoder (code words, checksums, format), to check core/qr.gd.   python tests/qr.py shots/pad_lobby.jpg
import subprocess, sys
f = sys.argv[1]; W, H = map(int, subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', f], capture_output=True, text=True).stdout.strip().split(','))
g = subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], capture_output=True).stdout; px = lambda x, y: g[int(y) * W + int(x)] < 110
best = None                                                    # find the three corner marks: 1:1:3:1:1 along rows
hits = []
for y in range(0, H // 3):
    r = []; x = W * 2 // 3
    while x < W:
        c = px(x, y); s = x
        while x < W and px(x, y) == c: x += 1
        r.append((c, s, x - s))
    for i in range(len(r) - 4):
        if r[i][0]:
            l = [q[2] for q in r[i:i + 5]]; u = sum(l) / 7
            if u >= 1.5 and all(abs(a - b * u) < .75 * u for a, b in zip(l, [1, 1, 3, 1, 1])): hits.append((r[i][1], y, sum(l)))
cl = {}
for h in hits: cl.setdefault((h[0] // 4, h[2] // 4), []).append(h)
hits = [h for c in cl.values() if len(c) >= max(map(len, cl.values())) * .4 for h in c]; print(sorted((k, len(c)) for k, c in cl.items() if len(c) > 2)) if '-v' in sys.argv else 0
xs = sorted(set(round(h[0] / 6) * 6 for h in hits)); L = min(h[0] for h in hits); R = max(h[0] for h in hits); w = sorted(h[2] for h in hits)[len(hits) // 2]
yt = [h[1] for h in hits if abs(h[0] - L) < 4]; top = min(yt); bot = max(yt); u = w / 7
size = round((R - L) / u + 7); v = (size - 17) // 4; size = 17 + 4 * v; u = (R + w - L) / size; y0 = min(h[1] for h in hits) - 2 * u
m = [[px(L + (c + .5) * u, y0 + (r + .5) * u) for c in range(size)] for r in range(size)]
print('version', v, 'module', round(u, 2), 'px'); assert all(m[6][c] == (c % 2 == 0) for c in range(8, size - 8)), 'timing line'
fmt = 0
for r, c in [(8, i) for i in (0, 1, 2, 3, 4, 5, 7, 8)] + [(7, 8)] + [(i, 8) for i in (5, 4, 3, 2, 1, 0)]: fmt = fmt << 1 | m[r][c]
fmt ^= 0x5412; e = fmt
for i in range(14, 9, -1):
    if e >> i & 1: e ^= 0x537 << (i - 10)
assert e == 0, 'format checksum'; ecl, mask = fmt >> 13, fmt >> 10 & 7; print('level', 'MLHQ'[ecl], 'mask', mask)
F = lambda r, c: (r + c) % 2 == 0 if mask == 0 else [None, r % 2 == 0, c % 3 == 0, (r + c) % 3 == 0, (r // 2 + c // 3) % 2 == 0, r * c % 2 + r * c % 3 == 0, (r * c % 2 + r * c % 3) % 2 == 0, ((r + c) % 2 + r * c % 3) % 2 == 0][mask]
al = 4 * v + 10 if v > 1 else None; res = lambda r, c: r == 6 or c == 6 or (r < 9 and c < 9) or (r < 9 and c >= size - 8) or (r >= size - 8 and c < 9) or (al and abs(r - al) < 3 and abs(c - al) < 3)
bits = []; c = size - 1; up = True
while c > 0:
    if c == 6: c -= 1
    for r in (range(size - 1, -1, -1) if up else range(size)):
        for k in (c, c - 1):
            if not res(r, k): bits.append(m[r][k] ^ F(r, k))
    c -= 2; up = not up
cw = [int(''.join('01'[b] for b in bits[i:i + 8]), 2) for i in range(0, len(bits) // 8 * 8, 8)]; ec = [7, 10, 15, 20, 26][v - 1]; cw = cw[:[26, 44, 70, 100, 134][v - 1]]
E = [1] * 512
for i in range(1, 512): E[i] = E[i - 1] << 1 ^ (0x11d if E[i - 1] & 128 else 0)
LG = {E[i]: i for i in range(255)}
for s in range(ec):
    t = 0
    for x in cw: t = (E[(LG[t] + s) % 255] if t else 0) ^ x
    assert t == 0, 'checksum %d' % s
b = ''.join(f'{x:08b}' for x in cw); assert b[:4] == '0100'; n = int(b[4:12], 2); print('reads:', bytes(int(b[12 + i * 8:20 + i * 8], 2) for i in range(n)).decode())
