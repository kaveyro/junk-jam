"""The attic behind the lobby, one mesh.   blender -b --factory-startup -P blender/attic.py   ->  assets/figs/attic.glb"""
import sys, os; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'blender'))
from figkit import *
reset(); m = Model('attic'); r = m.seed; H = pi / 2; A = lambda s, *a, **k: m.box(s, *a, **k)
at = lambda x, y, z, a=0, s=1: M((x, y, z), (0, a, 0), s)
class put:                                    # everything built inside is moved as one
    def __init__(s, *a, **k): s.t = at(*a, **k)
    def __enter__(s): s.n = len(m.parts)
    def __exit__(s, *a): m.move(s.t, s.n)
# floor, back wall, roof
for i in range(16):
    z = -12
    while z < 14: l = r.uniform(5, 9); A(['main', 'wood', 'main', 'main'][r.randrange(4)] if r.random() < .8 else 'dark', (2.34, .3, l - .05), .04, (i * 2.4 - 18, -.15 - r.uniform(0, .02), z + l / 2), (0, 0, r.uniform(-.004, .004)), seg=1); z += l
WX, WY, WR = 6.6, 9.4, 1.9
for i in range(20): A('wood' if i % 3 else 'main', (1.76, 16, .4), .05, (i * 1.8 - 17, 6, -11 - r.uniform(0, .06)), seg=1)
A('dark', (40, .7, .5), .06, (0, .3, -10.7), seg=1)
for s in (-1, 1):
    a = s * .62; n = Vector((cos(a), sin(a) * -1, 0)); c = Vector((s * 10.5, 9.3, 0))
    m.box('main', (28, .5, 34), .02, (s * 11.4, 7.6, 2), (0, 0, -a), seg=1)
    for z in (-9.6, -5.2, -.8): m.box('dark', (28, .55, .6), .08, (s * 11.4 - s * .3, 7.15, z), (0, 0, -a), seg=1)
A('dark', (1, .8, 34), .1, (0, 14.6, 2), seg=1); A('dark', (30, .75, .7), .1, (0, 11.6, -5.2), seg=1); A('dark', (.7, 3.4, .7), .08, (0, 13, -5.2), seg=1)
for s in (-1, 1): A('dark', (.55, 3.2, .5), .08, (s * 2.6, 12.6, -5.2), (0, 0, s * .8), seg=1)
# round window with sky behind it
m.lathe('white', [(0, 0), (WR, 0), (WR, .06), (0, .06)], 36, 0, (WX, WY, -10.78), (H, 0, 0)); m.ring('second', WR, .26, (WX, WY, -10.7), (H, 0, 0), seg=36, seg2=8)
A('second', (.2, WR * 2, .2), .04, (WX, WY, -10.62)); A('second', (WR * 2, .2, .2), .04, (WX, WY, -10.62)); A('second', (4.6, .25, .7), .06, (WX, WY - WR - .3, -10.5))
with put(WX + 1.5, WY - WR - .17, -10.45): m.lathe('orange', [(0, 0), (.2, 0), (.28, .4), (0, .4)], 14, .03); [m.tube('green', [(0, .35, 0), (sin(i * 1.3) * .2, .8, cos(i * 1.3) * .1), (sin(i * 1.3) * .45, 1.0 - .1 * (i % 3), cos(i * 1.3) * .2)], [.04, .07, .02], 6) for i in range(6)]
# pictures on the wall: famous relatives
def frame(x, y, w, h, tilt, f): 
    with put(x, y, -10.7): n = len(m.parts); A('gold', (w, h, .22), .06, seg=2); A('cream', (w - .4, h - .4, .24), .02, seg=1); f(); m.move(M(rot=(0, 0, tilt)), n)
def duck(): m.ball('gold', .5, (0, -.35, .1), (1.2, .8, .2)); m.ball('gold', .36, (.1, .28, .12), (1, 1, .2)); m.ball('orange', .16, (.46, .24, .14), (1.4, .6, .3)); m.ball('black', .06, (.2, .38, .2), (1, 1, .4)); A('black', (.5, .06, .1), .02, (.05, .6, .15)); A('black', (.32, .3, .1), .03, (.05, .75, .15))
def cactus(): m.tube('green', [(0, -.7, .12), (0, .45, .12)], .26, 10, flat=.4); m.tube('green', [(.2, -.2, .12), (.5, -.1, .12), (.5, .25, .12)], .12, 8, flat=.4); [m.ball('black', .06, (x, .2, .24), (1, 1, .4)) for x in (-.1, .12)]; m.tube('black', [(-.16, -.02, .25), (0, .04, .26), (.18, -.02, .25)], .035, 5)
def spoon(): m.tube('metal', [(0, -.7, .12), (0, .2, .12)], .06, 7, flat=.5); m.ball('metal', .28, (0, .42, .14), (.9, 1.2, .3)); [m.ball('black', .045, (x, .48, .23), (1, 1, .4)) for x in (-.08, .08)]
frame(-1.6, 9.3, 2.0, 2.5, .05, duck); frame(1.2, 8.7, 1.6, 2.1, -.07, cactus); frame(10.8, 7.6, 1.5, 2.1, .1, spoon)
# bicycle wheel
with put(-4.6, 7.6, -10.6): m.ring('black', 1.25, .13, rot=(H, 0, 0), seg=30, seg2=7); m.ring('metal', 1.1, .05, rot=(H, 0, 0), seg=30, seg2=5); m.ball('metal', .14); [m.tube('metal', [(0, 0, 0), (sin(tau * i / 12) * 1.1, cos(tau * i / 12) * 1.1, 0)], .018, 4, caps=False) for i in range(12)]
# right: shelf
with put(12.2, 0, -9.6, -.18):
    for x in (-1.9, 1.9): A('dark', (.22, 6.4, 1.2), .05, (x, 3.2, 0), seg=1)
    for y in (.4, 2.3, 4.2, 6.2): A('main', (4, .2, 1.3), .04, (0, y, 0), seg=1)
    x = -1.6
    while x < .2: w = r.uniform(.16, .34); h = r.uniform(1.0, 1.5); A(r.choice(['second', 'red', 'gold', 'cream', 'dark']), (w - .02, h, .85), .03, (x + w / 2, 2.4 + h / 2, .1), seg=1); x += w
    A('red', (.2, 1.3, .85), .03, (.45, 2.98, .1), (0, 0, .3), seg=1); m.ball('second', .5, (1.25, 3.15, .1)); m.ring('gold', .56, .035, (1.25, 3.15, .1), (H, 0, .4), seg=20, seg2=5); m.lathe('wood', [(0, 0), (.35, 0), (.08, .12), (.08, .25), (0, .25)], 12, .02, (1.25, 2.4, .1))
    for i, (x, s) in enumerate(((-1.4, 'red'), (-.7, 'gold'), (0, 'green'), (.7, 'orange'))): m.lathe(s, [(0, 0), (.26, 0), (.27, .55), (0, .58)], 14, .04, (x, 4.3, .1)); m.lathe('cream' if i % 2 else 'second', [(0, .55), (.3, .55), (.28, .75), (0, .76)], 14, .03, (x, 4.3, .1))
    m.lathe('metal', [(0, 0), (.4, 0), (.45, .5), (.2, .8), (0, .85)], 16, .05, (1.4, 4.3, .1)); A('wood', (1.2, .8, 1), .05, (-1.0, .9, .1), seg=1); A('gold', (.9, .5, .9), .05, (.6, .75, .1), seg=1); A('cream', (1.6, .7, 1.1), .05, (-.6, 6.65, 0), seg=1); A('wood', (1.1, .9, 1), .05, (.9, 6.75, 0), (0, .2, 0), seg=1)
# trunk with things pouring out
with put(10.6, 0, -4.9, -.42):
    A('second', (3.0, 1.35, 1.7), .1, (0, .75, 0)); [A('gold', (.22, 1.42, 1.78), .03, (x, .75, 0), seg=1) for x in (-1.1, 1.1)]; m.box('second', (3.0, .28, 1.7), .1, (0, 2.1, -1.0), (1.15, 0, 0)); A('gold', (.4, .4, .1), .04, (0, 1.1, .88), seg=1); A('dark', (2.8, .1, 1.5), .02, (0, 1.4, 0), seg=1)
    m.ball('red', .5, (-.8, 1.6, .1)); m.tube('cream', [(.0, 1.45, .3), (.1, 1.8, .7), (.2, 1.4, 1.0), (.25, .8, 1.02)], [.2, .22, .2, .16], 9, flat=.6); A('gold', (.7, .7, .7), .1, (.75, 1.75, -.1), (.4, .5, .2)); m.blob('wood', lambda t: (t.ball('main', .34, (0, 0, 0)), t.ball('main', .28, (0, .45, 0)), t.ball('main', .12, (.2, .7, 0)), t.ball('main', .12, (-.2, .7, 0)), t.ball('main', .13, (.32, .05, .1)), t.ball('main', .13, (-.32, .05, .1))), .05, 4, 700, (0, 1.75, -.2), (.1, .2, .1)); [m.ball('black', .05, (x, 2.28, .07)) for x in (-.03, .17)]
# gramophone on a stool
with put(7.9, 0, -8.6, -.3):
    m.lathe('dark', [(0, 1.5), (.9, 1.5), (.9, 1.65), (0, 1.66)], 20, .03); [m.tube('dark', [(sin(i * tau / 3) * .5, 1.5, cos(i * tau / 3) * .5), (sin(i * tau / 3) * .8, 0, cos(i * tau / 3) * .8)], .07, 6) for i in range(3)]; A('wood', (1.2, .5, 1.2), .07, (0, 1.92, 0)); m.lathe('black', [(0, 0), (.52, 0), (.52, .03), (0, .03)], 22, 0, (0, 2.18, 0)); m.lathe('red', [(0, .03), (.18, .03), (0, .045)], 14, 0, (0, 2.18, 0))
    m.tube('gold', [(-.5, 2.2, -.4), (-.6, 2.8, -.5), (-.3, 3.15, -.3), (0, 3.25, 0)], [.07, .08, .1, .14], 9); m.lathe('gold', [(.12, 0), (.2, .3), (.45, .7), (.95, .95), (.9, 1.0), (.4, .8), (0, .5)], 24, .02, (0, 3.2, -.05), (1.0, .5, 0))
# left: boxes, suitcases, lamp shade, rolled rug
for x, y, z, w, h, d, a, s in ((-12.5, 0, -8, 3.4, 2.6, 2.6, .1, 'wood'), (-9.4, 0, -8.6, 2.6, 2.1, 2.4, -.15, 'main'), (-11.6, 2.6, -8.2, 2.5, 1.9, 2.2, .3, 'wood'), (-13.8, 0, -4, 2.6, 2.2, 2.4, .5, 'main')):
    with put(x, y, z, a): A(s, (w, h, d), .06, (0, h / 2, 0), seg=1); A('cream', (.4, h + .02, d + .03), .02, (0, h / 2, 0), seg=1); m.box(s, (w * .5, .06, d * .4), .01, (-w * .25, h + .22, d * .38), (.5, 0, 0), seg=1)
with put(-6.8, 0, -9.2, .1): A('red', (2.6, .8, 1.3), .12, (0, .4, 0)); A('second', (2.2, .7, 1.2), .12, (.1, 1.15, 0), (0, .1, 0)); A('gold', (1.7, .6, 1.0), .1, (-.1, 1.8, 0), (0, -.15, 0)); [m.tube('dark', [(-.25, y, z), (-.2, y + .14, z + .08), (.2, y + .14, z + .08), (.25, y, z)], .05, 6) for y, z in ((.5, .66), (1.25, .62))]
for i in range(3): m.tube(['red', 'second', 'cream'][i], [(-15.2 + i * .55, 0, -9.8), (-15.0 + i * .7, 4.6 - i * .5, -10.2)], .3, 10); 
# dressmaker's dummy with hat
with put(-3.6, 0, -9.6, .3): m.lathe('cream', [(0, 1.6), (.5, 1.6), (.62, 2.0), (.42, 2.7), (.62, 3.4), (.5, 3.9), (.16, 4.1), (.15, 4.4), (0, 4.42)], 20, sm=2); m.tube('dark', [(0, 0, 0), (0, 1.7, 0)], .06, 6); [m.tube('dark', [(0, .3, 0), (sin(i * tau / 3) * .6, 0, cos(i * tau / 3) * .6)], .05, 6) for i in range(3)]; m.lathe('second', [(0, 0), (.62, 0), (.64, .06), (.38, .1), (.34, .6), (0, .62)], 20, .03, (0, 4.3, 0), (0, 0, .15)); m.lathe('red', [(.35, .1), (.4, .1), (.38, .26), (.33, .26)], 20, 0, (0, 4.3, 0), (0, 0, .15))
# fairy lights and bunting under the beam
def hang(a, b, sag, n): a, b = Vector(a), Vector(b); return [a.lerp(b, i / n) - Vector((0, sag * 4 * (i / n) * (1 - i / n), 0)) for i in range(n + 1)]
for a, b in (((-8.2, 11.2, -4.8), (-.2, 11.3, -4.8), ), ((.2, 11.3, -4.8), (8.6, 11.0, -4.8))):
    P = hang(a, b, 1.0, 14); m.tube('black', P, .025, 4, n=1)
    for i, p in enumerate(P[1:-1]): m.ball(['glow', 'orange', 'glow', 'pink'][i % 4], .13, p - Vector((0, .17, 0)), (1, 1.35, 1), seg=8); m.lathe('black', [(0, 0), (.06, 0), (.05, .12), (0, .12)], 6, 0, p - Vector((0, .06, 0)))
for a, b in (((-9.5, 8.6, -10.5), (3.8, 10.9, -10.5)),):
    P = hang(a, b, .8, 13); m.tube('cream', P, .03, 4, n=1)
    for i, p in enumerate(P[:-1]): q = P[i + 1]; c = (p + q) / 2; m.slab(['red', 'gold', 'second', 'orange'][i % 4], [(-.36, 0), (.36, 0), (0, -.8)], .04, .01, c, (0, 0, math.atan2(q.y - p.y, q.x - p.x)), seg=1)
m.tube('black', [(-1.6, 11.3, -5.2), (-1.6, 10.4, -5.2)], .03, 4); 
# rug in front
for i, (R, s) in enumerate(((6.4, 'dark'), (6.1, 'red'), (5.2, 'cream'), (4.8, 'second'), (3.7, 'gold'), (3.3, 'red'), (1.9, 'cream'), (1.5, 'second'))): m.lathe(s, [(0, .0), (R, .0), (R, .02 + i * .008), (0, .02 + i * .008)], 44, 0, (1.6, 0, .9), sc=(1.18, 1, .5))
o = m.build(reach=1.6, noao=('white', 'glow')); print('ATTIC', o['tris']); export(os.path.join(ROOT, 'assets', 'figs', 'attic.glb'), [o])
