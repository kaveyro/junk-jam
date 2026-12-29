# All sounds and all music of Junk Jam, computed with numpy.   python tools/sound.py [names...]   -> sound/*.wav, sound/m_*.ogg (needs ffmpeg)
import sys, os, subprocess, wave, numpy as np
R = 44100; rng = np.random.default_rng(7); os.chdir(os.path.join(os.path.dirname(__file__), '..'))
def T(d): return np.arange(int(d * R)) / R
def env(n, a=.004, d=8.0): t = np.arange(n) / R; return np.minimum(1, t / a) * np.exp(-d * t)
def band(x, lo=0, hi=20000, soft=.25):             # brick wall with soft shoulders
    f = np.fft.rfftfreq(len(x), 1 / R); g = np.ones(len(f))
    if lo: g *= 1 / (1 + (lo / np.maximum(f, 1)) ** (2 / soft))
    if hi < 20000: g *= 1 / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def noise(d, lo=0, hi=20000): return band(rng.uniform(-1, 1, int(d * R)), lo, hi)
def fm(f, d, ratio=1.0, idx=2.0, dec=6.0, idec=9.0): t = T(d); return np.sin(2 * np.pi * f * t + idx * np.exp(-idec * t) * np.sin(2 * np.pi * f * ratio * t)) * np.exp(-dec * t)
def sweep(f0, f1, d, k=1.0): t = T(d) / d; f = f0 * (f1 / f0) ** (t ** k); return np.sin(2 * np.pi * np.cumsum(f) / R)
def harm(f, d, amp, dec=3.0, fall=1.5, vib=0.0, vr=5.5, n=24, bend=0.0):   # harmonics that die the faster the higher they are = closing filter
    t = T(d); ph = 2 * np.pi * np.cumsum(f * (1 + vib * np.sin(2 * np.pi * vr * t) * np.minimum(1, t / .18) + bend * np.exp(-t * 30))) / R; o = np.zeros(len(t))
    for k in range(1, n + 1):
        if f * k > 15000: break
        a = amp(k)
        if a: o += a * np.sin(k * ph) * np.exp(-(dec + fall * k) * t)
    return o
def saw(k): return 1 / k
def square(k): return 1 / k if k % 2 else 0
def formant(x, peaks): f = np.fft.rfftfreq(len(x), 1 / R); g = sum(a / (1 + ((f - c) / w) ** 2) for c, w, a in peaks); return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def gate(x, d, rel=.03): n = int(d * R); m = int(rel * R); x = x[:n + m].copy(); x[n:] *= np.linspace(1, 0, len(x[n:])); return x
# ---- instruments: (frequency, length in seconds) -> sound
def i_bass(f, d): x = harm(f, d + .05, saw, 1.2, 1.1, bend=.02, n=14) + .7 * np.sin(2 * np.pi * f * T(d + .05)) * np.exp(-1.5 * T(d + .05)); return gate(np.tanh(x * 1.2), d) * .62
def i_upright(f, d): n = max(d, .35); return gate(harm(f, n, lambda k: 1 / k ** 1.6, 2.6, 2.0, bend=.03, n=8) + noise(n, 300, 1800) * env(int(n * R), .001, 90) * .3, n) * .8
def i_keys(f, d): n = d + .35; t = T(n); return gate((fm(f, n, 1, 1.6, 2.2, 5) + .25 * fm(f, n, 14, .6, 7, 14)) * (1 + .12 * np.sin(2 * np.pi * 5.2 * t)), d, .12) * .42
def i_clav(f, d): return gate(harm(f, d + .05, lambda k: abs(np.sin(k * np.pi * .18)) / k ** .7, 4, .9, n=26), d, .02) * .5
def i_marimba(f, d): n = .6; t = T(n); return (np.sin(2 * np.pi * f * t) * np.exp(-9 * t) + .35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-28 * t) + .12 * np.sin(2 * np.pi * f * 9.6 * t) * np.exp(-60 * t)) * .8
def i_glock(f, d): n = 1.0; t = T(n); return (np.sin(2 * np.pi * f * t) * np.exp(-5 * t) + .4 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-11 * t) + .2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-20 * t)) * .4
def i_kazoo(f, d): n = d + .06; x = np.tanh(3 * harm(f, n, saw, .1, .02, .012, 6, 30, -.06)); x = formant(x, [(700, 260, 1), (1500, 350, .8), (2900, 600, .6)]) + noise(n, 1500, 5000) * .05; return gate(x * np.minimum(1, T(n) / .025), d, .05) * .42
def i_brass(f, d): n = d + .08; x = sum(harm(f * c, n, saw, .6, .22, .005, 5.5, 20, -.03) for c in (.996, 1.004)); return gate(x * np.minimum(1, T(n) / .02), d, .06) * .3
def i_whistle(f, d): n = d + .06; t = T(n); x = np.sin(2 * np.pi * np.cumsum(f * (1 + .012 * np.sin(2 * np.pi * 5.8 * t) * np.minimum(1, t / .2) - .05 * np.exp(-t * 40))) / R) + noise(n, f * .9, f * 1.3) * .25; return gate(x * np.minimum(1, t / .02), d, .06) * .34
def i_organ(f, d): n = d + .03; t = T(n); l = 1 + .003 * np.sin(2 * np.pi * 6.6 * t); x = sum(a * np.sin(2 * np.pi * f * m * np.cumsum(l) / R) for m, a in ((.5, .6), (1, 1), (1.5, .6), (2, .5), (3, .25), (4, .3))); return gate(np.tanh(x * .7), d, .02) * .26
def i_pizz(f, d): return gate(harm(f, .4, lambda k: 1 / k ** 1.2, 7, 2.5, n=12), .35) * .7
def i_pad(f, d): n = d + .4; t = T(n); x = sum(harm(f * c, n, lambda k: 1 / k ** 1.5, .05, .02, n=8) for c in (.994, 1, 1.006)); return gate(x * np.minimum(1, t / .3), d, .4) * .13
def i_lead(f, d): n = d + .06; return gate(np.tanh(1.4 * harm(f, n, square, .5, .12, .008, 6, 24, -.02)) * np.minimum(1, T(n) / .008), d, .05) * .3
def i_tuba(f, d): n = d + .06; return gate(harm(f, n, lambda k: 1 / k ** 1.3, .8, .5, n=12, bend=-.05) * np.minimum(1, T(n) / .025), d, .05) * .85
# ---- drums
def kick(): return np.tanh(1.6 * sweep(150, 44, .3, .35) * env(int(.3 * R), .001, 11)) + noise(.3, 1500, 6000) * env(int(.3 * R), .0005, 180) * .3
def snare(): n = int(.22 * R); return .7 * noise(.22, 900, 9000) * env(n, .001, 20) + .5 * np.sin(2 * np.pi * 190 * T(.22)) * env(n, .001, 26)
def hat(o=False): d = .28 if o else .06; return noise(d, 7000) * env(int(d * R), .001, 14 if o else 70) * .55
def clap(): n = int(.25 * R); e = env(n, .001, 22); t = T(.25); return noise(.25, 800, 5000) * (e + sum(.8 * np.where((t > o) & (t < o + .01), 1, 0) for o in (0, .012, .024))) * .5
def shaker(): return noise(.08, 5000, 12000) * np.sin(np.pi * T(.08) / .08) ** 2 * .35
def cow(): t = T(.2); return (np.sign(np.sin(2 * np.pi * 562 * t)) + np.sign(np.sin(2 * np.pi * 845 * t))) * np.exp(-18 * t) * .16
def wood(): t = T(.1); return np.sin(2 * np.pi * 1100 * t) * np.exp(-60 * t) * .7
def pan(): t = T(.5); return sum(np.sin(2 * np.pi * f * t + f) * np.exp(-d * t) for f, d in ((520, 9), (1130, 12), (1710, 16), (2630, 22), (3890, 30))) * .16 + noise(.5, 2000, 8000) * env(int(.5 * R), .0005, 120) * .3
def boing(): t = T(.45); return np.sin(2 * np.pi * np.cumsum(180 + 130 * np.exp(-3 * t) * np.sin(2 * np.pi * (9 + 14 * t) * t)) / R) * np.exp(-6 * t) * .5
def tom(f=120): return sweep(f * 1.6, f, .3, .4) * env(int(.3 * R), .001, 11) * .9
KIT = {'k': kick, 's': snare, 'h': hat, 'o': lambda: hat(True), 'c': clap, 'x': shaker, 'b': cow, 'w': wood, 'p': pan, 'g': boing, 't': tom, 'T': lambda: tom(80)}
VOL = {'k': .95, 's': .62, 'h': .32, 'o': .3, 'c': .5, 'x': .35, 'b': .4, 'w': .4, 'p': .42, 'g': .32, 't': .5, 'T': .55}; PAN = {'h': .25, 'o': .25, 'x': -.35, 'b': .4, 'w': -.4, 'p': .3, 'g': -.2, 't': -.3, 'T': .3}
SC = {'maj': [0, 2, 4, 5, 7, 9, 11], 'mix': [0, 2, 4, 5, 7, 9, 10], 'dor': [0, 2, 3, 5, 7, 9, 10], 'min': [0, 2, 3, 5, 7, 8, 10], 'phr': [0, 1, 4, 5, 7, 8, 10]}
def hz(m): return 440 * 2 ** ((m - 69) / 12)
class Song:
    def __init__(s, bpm, bars, key=48, scale='mix', swing=.0): s.b = 60 / bpm / 4; s.bars = bars; s.key = key; s.sc = SC[scale]; s.sw = swing; s.n = int(bars * 16 * s.b * R); s.tail = R * 2; s.mix = np.zeros((s.n + s.tail, 2)); s.wet = np.zeros((s.n + s.tail, 2)); s.clash = []
    def at(s, bar, st): return int((bar * 16 + st + (s.sw if int(st) % 2 else 0)) * s.b * R)
    def put(s, x, pos, vol, pan=0.0, wet=.15):
        pos = max(0, pos) % s.n; x = x[:len(s.mix) - pos]; l, r = np.cos((pan + 1) * np.pi / 4) * 1.41, np.sin((pan + 1) * np.pi / 4) * 1.41; st = np.stack([x * l, x * r], 1) * vol; s.mix[pos:pos + len(x)] += st; s.wet[pos:pos + len(x)] += st * wet
    def pitch(s, deg): o, k = divmod(deg, 7); return s.key + 12 * o + s.sc[k]
    def drums(s, pats, bars, vol=1.0):          # {'k': 'x...x...'}: x loud, o soft
        for bar in bars:
            for d, p in pats.items():
                p = p.split('|'); q = p[bar % len(p)]
                for i, c in enumerate(q):
                    if c in 'xo': s.put(KIT[d[0]](), s.at(bar, i * 16 / len(q)) + int(rng.normal(0, .0015) * R), VOL[d[0]] * vol * (1 if c == 'x' else .5) * rng.uniform(.92, 1.05), PAN.get(d[0], 0), .06 if d in 'k' else .14)
    def chord(s, c):                            # '1', '4', '5', 'b7' ... degree of the scale, triad + seventh from the scale; '!' makes it major
        d = int(c.strip('!m')) - 1; root = s.pitch(d) if d < 5 else s.pitch(d) - 12; iv = [s.pitch(d + k) - s.pitch(d) for k in (0, 2, 4, 6)]
        if '!' in c: iv[1] = 4
        if 'm' in c: iv[1] = 3
        return root, iv
    def bass(s, prog, pat, bars, inst=i_bass, vol=.8, oct=-12):
        s.prog = prog
        for n, bar in enumerate(bars):
            root, iv = s.chord(prog[bar % len(prog)]); nx = s.chord(prog[(bar + 1) % len(prog)])[0]; p = pat.split('|'); p = p[bar % len(p)]
            for i, c in enumerate(p):
                if c in '.-': continue
                l = 1
                while i + l < len(p) and p[i + l] == '-': l += 1
                m = {'r': root, '3': root + iv[1], '5': root + iv[2], '7': root + iv[3], '8': root + 12, 'l': nx - 1, 'u': nx + 2, '4': root - 5}[c]; s.put(inst(hz(m + oct), l * s.b * .92), s.at(bar, i), vol, 0, .03)
    def comp(s, prog, pat, bars, inst=i_keys, vol=.4, pan=-.25, oct=12, wet=.2, top=3):
        for bar in bars:
            root, iv = s.chord(prog[bar % len(prog)]); p = pat.split('|'); p = p[bar % len(p)]
            for i, c in enumerate(p):
                if c in '.-': continue
                l = 1
                while i + l < len(p) and p[i + l] == '-': l += 1
                for v in iv[4 - top if top < 4 else 0:] if c == 'x' else iv[1:3]:
                    m = root + v + oct
                    while m > s.key + oct + 16: m -= 12
                    s.put(inst(hz(m), l * s.b * .9), s.at(bar, i), vol * (1 if c == 'x' else .6), pan, wet)
    def arp(s, prog, pat, bars, inst=i_marimba, vol=.4, pan=.3, oct=12):
        for bar in bars:
            root, iv = s.chord(prog[bar % len(prog)]); p = pat.split('|'); p = p[bar % len(p)]
            for i, c in enumerate(p):
                if c.isdigit(): k = int(c) - 1; s.put(inst(hz(root + iv[k % 4] + 12 * (k // 4) + oct), s.b), s.at(bar, i), vol, pan, .25)
    def tune(s, lines, start, inst=i_lead, vol=.5, pan=.0, oct=12, third=None, wet=.25):
        steps = ''.join(lines).replace(' ', '')
        for i, c in enumerate(steps):
            if c in '.-': continue
            l = 1
            while i + l < len(steps) and steps[i + l] == '-': l += 1
            d = 'ABCDEFG1234567abcdefg'.index(c) - 7; pos = s.at(start + i // 16, i % 16); root, iv = s.chord(s.prog[(start + i // 16) % len(s.prog)]); up = 1 if (s.pitch(d) - root) % 12 == 3 and iv[1] == 4 else 0      # no minor third over a major chord
            if l >= 4 or i % 16 in (0, 8): rel = (s.pitch(d) + up - root) % 12; s.clash += [(start + i // 16, i % 16, c, rel, l)] if rel not in [v % 12 for v in iv] and any((rel - v) % 12 in (1, 11) for v in [x % 12 for x in iv[:3]]) else []
            s.put(inst(hz(s.pitch(d) + up + oct), l * s.b * .93), pos, vol, pan, wet)
            if third: s.put(third(hz(s.pitch(d - 2) + oct), l * s.b * .93), pos, vol * .6, -pan - .3, wet)
    def done(s, name, loud=-15.0, low=32):          # low: everything below that many Hz is taken away
        ir = noise(1.1, 200, 6500) * np.exp(-5.5 * T(1.1)); n = len(s.wet) + len(ir); out = s.mix.copy()
        for c in (0, 1): y = np.fft.irfft(np.fft.rfft(s.wet[:, c], n) * np.fft.rfft(np.roll(ir, c * 331), n), n)[:len(s.wet)]; out[:, c] += y * .05
        out[:s.tail] += out[s.n:]; out = out[:s.n]                         # the tail rings on over the start: loops without a seam
        for c in (0, 1): out[:, c] = band(band(out[:, c], low), low)
        rms = np.sqrt((out ** 2).mean()); out = np.tanh(out * 10 ** (loud / 20) / rms * 1.05) * .92
        raw = (out * 32767).astype('<i2').tobytes(); p = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '0', f'sound/m_{name}.ogg'], input=raw); print(f'm_{name} {s.n / R:.1f} s, peak {abs(out).max():.2f}, {os.path.getsize(f"sound/m_{name}.ogg") // 1024} KB', 'rubs:', [(b, i, c, l) for b, i, c, r, l in s.clash])
def rg(a, b): return range(a, b)

# ==================== music: 70s living room, played by things from the attic
def m_lobby():      # lazy funk, 98 bpm
    s = Song(98, 20, 43, 'mix', .28); P = ['1', '1', '4', '1', '1', '6', '4', '5!']; B = rg(0, 20)
    s.drums({'k': 'x.....x.x..o....|x.....x...x...o.', 's': '....x..o.o..x...', 'h': 'x.o.x.o.x.o.x.oo', 'x': '................|..x...x...x...x.'}, B); s.drums({'c': '....x.......x...', 'w': '..x..x..........|..........x..x.x'}, [*rg(8, 12), *rg(16, 20)])
    s.bass(P, 'r--.r.7-8..5-.l-|r--.8.5-7.5.3.l-', B); s.comp(P, '..x...x..x....x.|..x..x....x..xo.', B, i_clav, .3, -.4); s.comp(P, 'x-------........|x-----..x---....', rg(8, 20), i_keys, .34, .3, 12)
    s.tune(['..1.3.5-..6.5.3-', '..5.6.a-..6.5.3.', '4-..4.6.a-..6.4.', '3-1---..........', '..1.3.5-..6.5.3-', '..5.6.a-..c.b.a-', '..b.a.6-..5.4.6.', '5-------........'], 4, i_whistle, .55, .1, 24)
    s.tune(['a--.a.6.5--.3...', '..5.5.6.a-6.5...', '4--.4.6.a--.c...', 'b-a-6-5---......'], 12, i_kazoo, .5, -.1, 12, i_kazoo); s.tune(['a--.a.6.5--.3...', '..5.5.6.a-c.b.a.', '..b.a.6.5.4.6.5.', '1-------...ABCDE'], 16, i_brass, .5, 0, 12, i_brass); s.done('lobby')
def m_play():       # ska chase, 144
    s = Song(144, 24, 48, 'mix'); P = ['1', '1', 'b7'.replace('b', ''), '4', '1', '1', '4', '5!']; B = rg(0, 24)
    s.drums({'k': 'x.......x.o.....|x.......x.....o.', 's': '....x.......x...|....x.......x..o', 'h': '..x...x...x...x.', 'x': 'x.x.x.x.x.x.x.x.'}, B); s.drums({'b': 'x...x...x...x...'}, rg(8, 16)); s.drums({'t': '........x.x.....', 'T': '............x.x.'}, [7, 15, 23])
    s.bass(P, 'r.r.5.5.8.8.5.3.|r.r.5.5.8.7.5.l.', B); s.comp(P, '..x...x...x...x.', B, i_organ, .34, .3); s.comp(P, '..x...x...x...x.', rg(8, 24), i_clav, .22, -.4)
    s.tune(['5.5.6.5.3-..1...', '3.3.5.3.1-......', '7.7.a.7.5-..4...', '4.6.a-6.4-......', '5.5.6.5.3-..1...', '3.5.6.a-..6.5...', '4.4.6.4.a.a.6...', '5---7---b-......'], 0, i_brass, .5, -.1, 12, i_brass)
    s.tune(['a.b.c-..a.b.c-..', 'e-c.a-6.5-......', 'b.a.7-..5.7.b-..', 'a-6.4-6.a-......', 'a.b.c-..a.b.c-..', 'e-f.e-c.a-......', 'd.c.b.a.6.a.b.c.', 'b---------......'], 8, i_kazoo, .5, .1, 12); s.tune(['5.5.6.5.3-..1...', '3.3.5.3.1-......', '7.7.a.7.5-..4...', '4.6.a-6.4-......', 'e.e.f.e.c-..a...', 'c.e.f.e.c.a.6...', 'd.d.f.d.b.a.6...', '5.5.7.7.b.b.d...'], 16, i_brass, .5, -.1, 12, i_kazoo); s.done('play')
def m_play2():      # rubber disco, 124
    s = Song(124, 24, 45, 'dor'); P = ['1', '1', '4!', '4!', '1', '1', '3', '5m']; B = rg(0, 24)
    s.drums({'k': 'x...x...x...x...', 's': '....x.......x...', 'o': '..x...x...x...x.', 'h': 'x..ox..ox..ox..o'}, B); s.drums({'c': '....x.......x...', 'p': '...x..x....x..x.'}, rg(8, 24)); s.drums({'g': '............x...'}, [3, 11, 19])
    s.bass(P, 'r.8.r.8.r.8.7.8.|r.8.r.8.5.7.8.l.', B); s.comp(P, 'x..x..x....x..x.|x..x..x...x.x...', B, i_clav, .28, -.35); s.comp(P, 'x---------------', rg(8, 24), i_pad, .5, .2, 12); s.arp(P, '1.3.5.3.2.3.4.3.', rg(16, 24), i_glock, .3, .4, 24)
    s.tune(['a..a..7.5..5..4.', '3-..1-..........', 'a..a..7.6..6..4.', '6-..4-..........', 'a..a..7.5..5..4.', '3-..5-..7-..a---', 'c..c..b.a..7..5.', '5-------........'], 4, i_lead, .5, .1, 12); s.tune(['e-..c-..a-..c-..', 'd.c.a-..........', 'd-..b-..6-..b-..', 'c.b.6-..........', 'e-..c-..a-..c-..', 'd.e.g-..e-......', 'e.d.c.a.7.a.c.7.', 'a-------........'], 14, i_kazoo, .48, -.1, 12, i_marimba); s.done('play2')
def m_race():       # surf in fifth gear, 168
    s = Song(168, 28, 45, 'min'); P = ['1', '1', '6', '7', '1', '1', '4', '5!']; B = rg(0, 28)
    s.drums({'k': 'x.....x.x.......|x.....x.x.x.....', 's': '....x..o....x...|....x..o....x.oo', 'h': 'x.x.x.x.x.x.x.x.'}, B); s.drums({'t': 'x.x.x.x.........', 'T': '........x.x.x.x.'}, [3, 11, 19, 27]); s.drums({'b': 'x.x.x.x.x.x.x.x.'}, rg(12, 20), .7)
    s.bass(P, 'r.r.r.r.5.5.7.7.|r.r.r.r.8.7.5.l.', B); s.comp(P, 'x.xxx.x.x.xxx.x.', B, i_clav, .24, .35)
    A = ['a.7.a.5.a.7.a.5.', 'a.b.c-..b.a.7-..', '6.6.a.6.c.6.a.6.', '7.7.b.7.d-b-7...', 'a.7.a.5.a.7.a.5.', 'c.d.e-..d.c.b-..', 'd.d.c.a.6.a.c.a.', 'b-..7-..5-......']; s.tune(A, 4, i_pizz, .7, -.15, 12, i_pizz); s.tune(A, 20, i_brass, .5, 0, 12, i_pizz)
    s.tune(['e-----..c---a---', 'b---c---a-------', 'f-----..c---a---', 'd---b---7-------', 'e-----..c---a---', 'e---g---e-------', 'f---d---c---a---', 'b-----------....'], 12, i_whistle, .55, .15, 12); s.done('race')
def m_sport():      # stadium brass band, 116
    s = Song(116, 16, 46, 'maj', .12); P = ['1', '5', '6', '4', '1', '5', '4', '5']; B = rg(0, 16)
    s.drums({'k': 'x...x...x...x.x.', 's': 'x.xxx.x.x.xxx.xx|x.xxx.x.x.x.xxxx', 'c': '....x.......x...', 'p': '..............x.'}, B, .85); s.bass(P, 'r---5---r---5-l-', B, i_tuba, .6, -12)
    s.comp(P, '..x...x...x...x.', B, i_brass, .3, .35); s.tune(['3--.3.4.5---3---', '2--.2.3.4---2---', '1--.1.3.6---5---', '4-3-2-1-2-------', '3--.3.4.5---a---', 'b--.a.7.5---....', '6--.6.a.6-5-4-6-', '5-------7-------'], 0, i_brass, .55, -.1, 12, i_brass); s.tune(['e--.e.f.e---c---', 'd--.d.e.d---b---', 'c--.c.e.c---a---', 'a-b-c-a-6-------', 'e--.e.f.g---e---', 'd--.d.e.d---....', 'c--.c.b.a-6-4-6-', '5-7-b-7-d-------'], 8, i_whistle, .5, .15, 24, i_kazoo); s.done('sport')
def m_fight():      # kitchen brawl, 152
    s = Song(152, 20, 40, 'min'); P = ['1', '1', '7', '6', '1', '1', '4', '5!']; B = rg(0, 20)
    s.drums({'k': 'x..x..x...x.....|x..x..x...x.x...', 's': '....x.......x...|....x.......x.xx', 'h': 'x.x.x.x.x.x.x.x.', 'p': '..........x..x..'}, B); s.drums({'t': 'x..x..x.........', 'T': '.........x..x.x.'}, [7, 15, 19])
    s.bass(P, 'r.rr.r8.r.rr.7l.|r.rr.r8.5.7.8.l.', B, vol=.9); s.comp(P, 'x..x..x.........|x..x..x...x...x.', B, i_brass, .3, .3); s.comp(P, 'x.x.x.x.x.x.x.x.', rg(8, 20), i_clav, .2, -.4)
    s.tune(['a..a..a.7.a.c...', 'a..a..a.7.5.4...', 'b..b..b.a.b.d...', 'b.b.a.b.7-......', 'a..a..a.7.a.c...', 'e..d..c.a-......', 'd.d.c.d.f-d-....', 'e-------7-------'], 4, i_lead, .5, -.1, 12, i_brass); s.tune(['e---c-e-g---e---', 'e---c-a-7-a-....', 'd---b-d-f---d---', 'b-a-b-7-5-7-....', 'e---c-e-g---e---', 'g-f-e-c-a---....', 'd-f-d-c-a-f-....', 'c-----------....'], 12, i_kazoo, .5, .1, 12); s.done('fight')
def m_tense():      # burglar in socks, runs now, 138
    s = Song(138, 24, 43, 'phr'); P = ['1!', '1!', '2', '1!', '4m', '4m', '2', '1!']; B = rg(0, 24)
    s.drums({'k': 'x.....x...x.....', 's': '........x.......|........x.....oo', 'x': 'x.xxx.xxx.xxx.xx', 'w': 'x..x..x.x..x..x.'}, B); s.drums({'c': '........x.......', 'T': 'x..x..x.........'}, rg(8, 24)); s.bass(P, 'r..r..r.r..r.l..|r..r..r.8.7.5.l.', B, i_upright, 1.0)
    s.comp(P, '......x.......x.', B, i_pizz, .34, .35); s.arp(P, '1.2.3.2.1.2.3.2.|3.2.1.2.3.2.4.2.', rg(4, 24), i_marimba, .34, -.35, 12)
    s.tune(['a---b---c-b-a---', '..a.b.c.d-c-b---', 'b---c---d-c-b---', 'a-------........', 'd---e---f-e-d---', '..d.e.f.g-f-d---', 'f-e-d-c-b-c-b---', 'a-------........'], 8, i_whistle, .55, 0, 12); s.tune(['a.a.b.a.c.a.b.a.', 'd.a.c.a.b.a.7.a.', 'b.b.c.b.d.b.c.b.', 'a.a.b.a.5-......', 'd.d.e.d.f.d.e.d.', 'g.d.f.d.e.d.c.d.', 'f.e.d.c.b.c.d.b.', 'a-..a-..a-......'], 16, i_clav, .55, .1, 24, i_pizz); s.done('tense', -18, 75)      # little deep bass, so that steps can be heard
def m_think():      # quiz with slippers on, 104
    s = Song(104, 16, 48, 'maj', .3); P = ['1', '6', '2', '5', '3', '6', '2', '5!']; B = rg(0, 16); s.drums({'k': 'x.......x.......', 'x': '..x...x...x...x.', 'w': '....x.......x...|....x.......x.x.'}, B); s.drums({'h': 'x.x.x.x.x.x.x.x.'}, rg(8, 16))
    s.bass(P, 'r---5---8---5-l-|r---5---3---l---', B, i_upright, .95); s.comp(P, '....x-......x-..', B, i_keys, .34, .3); s.arp(P, '1.3.4.3.2.4.3.2.', rg(0, 16), i_marimba, .3, -.3, 12)
    s.tune(['5-..3.5.6-5-3---', '..1.2.3.6-5-....', '4-..2.4.6-4-2---', '5---7---b-......', '7-..5.7.b-7-5---', 'a-..6.a.c-a-....', '..b.a.6.4-6-a-6-', '5-------........'], 8, i_whistle, .5, .1, 24); s.done('think', -17)
def m_doodle():     # crayons, 112 bouncing
    s = Song(112, 16, 41, 'maj', .33); P = ['1', '4', '1', '5', '6', '4', '2', '5']; B = rg(0, 16); s.drums({'k': 'x.......x.....x.', 's': '....o.......o...', 'x': 'x.x.x.x.x.x.x.x.', 'g': '..............x.|................', 'w': '..x..x....x..x..'}, B, .85); s.bass(P, 'r...5...r...5.l.', B, i_tuba, .55, 0)
    s.comp(P, '....x.......x...', B, i_pizz, .4, .3); s.arp(P, '..1.3.2.4.3.2.3.', B, i_glock, .22, .4, 24); s.tune(['3.4.5-..5.6.5-..', 'a-6.4-6.a-......', '3.4.5-..5.6.5.3.', '2-..2-..2-......', 'a.b.c-..a.b.c-..', 'd-c.a-6.4-......', '4.6.a-..b.a.6-..', '5-7-b-..........'], 0, i_marimba, .7, -.1, 24); s.tune(['3.4.5-..5.6.5-..', 'a-6.4-6.a-......', '3.4.5-..5.6.5.3.', '2-..2-..2-......', 'a.b.c-..a.b.c-..', 'd-c.a-6.4-......', '4.6.a.b.c.b.a.6.', '5-..5-..1-......'], 8, i_kazoo, .42, .1, 24); s.done('doodle', -17)
def m_sneak():      # who took it, 92
    s = Song(92, 16, 45, 'min', .3); P = ['1', '1', '4', '4', '6', '4', '5!', '1']; B = rg(0, 16); s.drums({'k': 'x.........x.....', 'x': '....x.......x...', 'w': '......x.......x.|......x...x..x..', 'h': 'x...x..ox...x..o'}, B, .85); s.bass(P, 'r-..5-..8-..7.5.|r-..5-..3-..l-..', B, i_upright, 1.05); s.comp(P, '..x...........x.', B, i_keys, .28, .3)
    s.tune(['1..3..5.4-3-1...', '......5.6.5.3...', '4..6..a.b-a-6...', '......a.b.a.6...', '6..a..c.b-a-6...', '4..6..a.6-4-....', '7..7..b.a-7-5...', 'a-------........'], 0, i_pizz, .7, -.2, 12, i_pizz); s.tune(['a--.7.5.a---....', '..c.b.a.7-5-....', 'a--.b.c.d---....', '..d.c.b.a-6-....', 'c--.b.a.c-e-....', 'd--.c.b.a-6-....', '7.a.b-..d-b-7-..', 'a-------........'], 8, i_whistle, .5, .15, 12); s.done('sneak', -17)
def m_board():      # walking the board, 110
    s = Song(110, 24, 43, 'maj', .25); P = ['1', '5', '6', '3', '4', '1', '2', '5!']; B = rg(0, 24); s.drums({'k': 'x.....x.x.......', 's': '....x.......x...', 'h': 'x.x.x.x.x.x.x.x.', 'p': '......x.......x.|..............x.'}, B, .9); s.bass(P, 'r--.5.8-..5.3.l-|r--.5.r-..5.7.l-', B); s.comp(P, '..x..x....x..x..', B, i_keys, .34, -.3); s.comp(P, '....x.......x...', rg(8, 24), i_clav, .24, .4)
    s.tune(['5-.6.5.3-.1.3...', '2-.3.2.7..5.....', 'a-.b.a.6-.5.6...', '5-.3.5.7-.......', '6-.a.6.4-.6.a...', '5-.6.5.3-.......', '4-.6.a.b-.a.6...', '5-.7.b.5........'], 0, i_marimba, .8, .1, 24, i_marimba); s.tune(['e--.d.c.e---c---', 'd--.c.b.d---....', 'c--.b.a.c---a---', '7--.a.b.7---....', 'a--.6.4.a---c---', 'c--.b.a.5---....', '6-a-b-c-d---c-b-', 'b-------........'], 8, i_whistle, .5, 0, 12); s.tune(['e--.d.c.e---c---', 'd--.c.b.d---....', 'c--.b.a.c---a---', '7--.a.b.7---....', 'f--.e.d.f---a---', 'e--.d.c.e---....', 'd-c-b-a-6-a-b-c-', 'd---b---5---....'], 16, i_brass, .48, 0, 12, i_kazoo); s.done('board')
def m_final():      # prize giving, 128
    s = Song(128, 16, 48, 'maj'); P = ['1', '4', '5', '1', '6', '4', '5', '1']; B = rg(0, 16); s.drums({'k': 'x...x...x...x...', 's': '....x.......x..x', 'o': '..x...x...x...x.', 'c': '....x.......x...'}, B); s.bass(P, 'r.r.5.5.8.8.5.l.', B); s.comp(P, '..x...x...x...x.', B, i_organ, .32, .3); s.arp(P, '1.2.3.5.3.2.1.2.', B, i_glock, .24, .4, 24)
    A = ['5.5.5-..5.6.7.a.', 'a-..c-..a---....', 'b.b.b-..b.a.7.b.', 'c-------........', 'e.e.e-..e.d.c.e.', 'f-..d-..a---....', 'd.d.d-..b.c.d.b.', 'c-------........']; s.tune(A, 0, i_brass, .55, 0, 12, i_brass); s.tune(A, 8, i_kazoo, .5, .1, 12, i_brass); s.done('final')

# ==================== effects (mono, 32 kHz)
V = {'a': [(800, 90, 1), (1250, 110, .7), (2700, 200, .35)], 'e': [(530, 80, 1), (1850, 140, .6), (2600, 200, .35)], 'i': [(300, 60, 1), (2300, 160, .5), (3000, 220, .35)], 'o': [(460, 80, 1), (850, 100, .7), (2600, 200, .2)], 'u': [(330, 70, 1), (700, 90, .5), (2500, 200, .12)]}
def voice(parts, buzz=.06):                                  # [(vowel, seconds, pitch from, pitch to, loudness)]: a toy that tries to talk
    out = np.zeros(0)
    for v, d, a, b, l in parts:
        n = int(d * R); t = np.linspace(0, 1, n); f = (a + (b - a) * t) * (1 + .02 * np.sin(2 * np.pi * 6.5 * t * d)); ph = np.cumsum(f) / R; x = 2 * (ph % 1) - 1 + rng.uniform(-buzz, buzz, n) * 3; x = formant(x, V[v]); x *= np.minimum(1, np.minimum(t, 1 - t) * d / .018) * l
        k = min(len(out), int(.012 * R)); y = np.zeros(max(0, len(out) - k) + n); y[:len(out)] += out; y[len(y) - n:] += x; out = y
    return out
def mixat(*l): n = max(int(o * R) + len(x) for o, x in l); y = np.zeros(n); [y.__setitem__(slice(int(o * R), int(o * R) + len(x)), y[int(o * R):int(o * R) + len(x)] + x) for o, x in l]; return y
def ns(d, lo, hi, a=.002, dec=10): return noise(d, lo, hi) * env(int(d * R), a, dec)
def tone(f, d, dec, a=.002): return np.sin(2 * np.pi * f * T(d)) * env(int(d * R), a, dec)
def metal(f, d, dec, r=(1, 1.52, 2.18, 2.94, 4.1, 5.3)): t = T(d); return sum(np.sin(2 * np.pi * f * k * t + k) * np.exp(-dec * (1 + i * .5) * t) / (1 + i * .4) for i, k in enumerate(r)) * .5
def crowd(d, vowel, f0, f1, n=26): l = []; [l.append((rng.uniform(0, .25), voice([(vowel, d * rng.uniform(.7, 1), f0 * (q := rng.uniform(.8, 1.7)), f1 * q, rng.uniform(.4, 1))]))) for _ in range(n)]; return mixat(*l) / 5
def wavy(d, f, dep, rate, dec): t = T(d); return np.sin(2 * np.pi * np.cumsum(f + dep * np.sin(2 * np.pi * rate * t) * np.exp(-dec * t)) / R)
FXS = dict(
    pop=lambda: sweep(420, 980, .07, .6) * env(int(.07 * R), .002, 34), tick=lambda: tone(1900, .03, 150) + ns(.03, 3000, 9000, .0005, 260) * .5, beep=lambda: harm(880, .12, square, 6, .8, n=7), ding=lambda: i_glock(1318, .6) + i_glock(1976, .6) * .5,
    coin=lambda: mixat((0, harm(1046, .08, square, 5, .6, n=6)), (.075, harm(1568, .4, square, 8, .7, n=6)), (.075, i_glock(3136, .4) * .5)), join=lambda: mixat((0, i_marimba(523, .2)), (.07, i_marimba(659, .2)), (.14, i_marimba(784, .2)), (.21, i_marimba(1046, .3))),
    jump=lambda: sweep(210, 620, .16, .7) * env(int(.16 * R), .004, 9) + ns(.16, 700, 3000, .01, 26) * .25, kick=lambda: sweep(190, 60, .2, .4) * env(int(.2 * R), .001, 17) + ns(.2, 400, 3500, .0006, 60) * .6, hit=lambda: sweep(300, 80, .16, .35) * env(int(.16 * R), .0008, 20) + ns(.16, 300, 6000, .0005, 45) * .9,
    whoosh=lambda: ns(.32, 500, 2600, .11, 7) * 1.4 + ns(.32, 2600, 8000, .14, 9) * .4, boost=lambda: sweep(120, 760, .5, .8) * env(int(.5 * R), .02, 3.4) * .5 + ns(.5, 600, 5000, .05, 4.5), splash=lambda: mixat((0, ns(.4, 500, 7000, .004, 11)), (.05, sweep(300, 900, .1) * env(int(.1 * R), .005, 20) * .5), (.13, sweep(420, 1200, .09) * env(int(.09 * R), .005, 24) * .4)),
    crack=lambda: mixat(*[(o, ns(.07, 900, 9000, .0004, 80 - i * 8) * (1 - i * .15)) for i, o in enumerate((0, .018, .045, .08))], (0, tone(240, .1, 40) * .7)), boom=lambda: np.tanh(2 * (sweep(120, 32, .9, .3) * env(int(.9 * R), .002, 4.2) + ns(.9, 40, 1400, .001, 5.5) * 1.4 + ns(.9, 1500, 7000, .0005, 26) * .5)),
    buzz=lambda: np.tanh(2 * harm(98, .4, square, 1.2, .1, n=16)) * .5, wrong=lambda: mixat((0, i_kazoo(233, .16)), (.17, i_kazoo(175, .34))), right=lambda: mixat((0, i_glock(1046, .2)), (.08, i_glock(1318, .2)), (.16, i_glock(1568, .5)), (.16, i_marimba(784, .4))), glitch=lambda: mixat(*[(i * .035, harm(rng.choice([180, 260, 410, 620, 940]), .04, square, 2, .2, n=9) * .7) for i in range(11)]),
    go=lambda: mixat((0, i_brass(523, .1)), (.0, i_brass(784, .1)), (.11, i_brass(784, .4)), (.11, i_brass(1046, .4)), (.11, i_brass(659, .4)), (.11, ns(.4, 5000, 14000, .001, 9) * .3)), gong=lambda: metal(147, 1.9, 1.7, (1, 1.48, 1.94, 2.61, 3.3, 4.4)) + tone(73, 1.9, 2.4) * .5, whistle=lambda: (np.sin(2 * np.pi * 2350 * T(.42) + 9 * np.sin(2 * np.pi * 33 * T(.42))) + ns(.42, 1800, 4000, .01, 1) * .6) * np.minimum(1, T(.42) / .012) * np.minimum(1, (.42 - T(.42)) / .05) * .6,
    win=lambda: mixat(*[(o, i_brass(f, l) + i_brass(f * 1.26, l) * .7) for o, f, l in ((0, 523, .1), (.13, 523, .1), (.26, 523, .1), (.39, 698, .22), (.65, 622, .16), (.84, 698, .7))], (.84, ns(.9, 5000, 14000, .001, 4) * .35), (.39, kick() * .6), (.84, kick() * .7)), step=lambda: ns(.06, 200, 1400, .002, 60) + tone(130, .06, 60) * .4,
    laser=lambda: harm(1, .22, lambda k: 0) + np.tanh(1.6 * sweep(1700, 240, .22, .5)) * env(int(.22 * R), .001, 13), smg=lambda: np.tanh(2 * (ns(.1, 300, 6500, .0004, 48) + sweep(260, 90, .1, .4) * env(int(.1 * R), .0005, 36))), rifle=lambda: np.tanh(2.4 * (ns(.2, 150, 6000, .0004, 26) + sweep(210, 60, .2, .35) * env(int(.2 * R), .0005, 20))), sniper=lambda: np.tanh(2.6 * (ns(.8, 80, 5000, .0004, 7) + sweep(170, 38, .8, .3) * env(int(.8 * R), .0005, 8))),
    reload=lambda: mixat((0, metal(900, .06, 60) + ns(.06, 1500, 8000, .0005, 90)), (.16, ns(.09, 900, 4000, .02, 30) * .7), (.27, metal(620, .09, 45) + ns(.09, 900, 7000, .0005, 70))), empty=lambda: metal(1500, .05, 90) + ns(.05, 2500, 9000, .0004, 160),
    boing=lambda: wavy(.55, 210, 120, 11, 3) * env(int(.55 * R), .003, 5) + wavy(.55, 420, 200, 11, 3) * env(int(.55 * R), .003, 9) * .4, squeak=lambda: sweep(900, 1700, .1, .6) * np.sin(np.pi * T(.1) / .1) + .3 * sweep(1800, 3400, .1, .6) * np.sin(np.pi * T(.1) / .1), splat=lambda: ns(.22, 150, 2200, .002, 20) * 1.3 + sweep(500, 90, .22, .3) * env(int(.22 * R), .002, 26) * .8, honk=lambda: np.tanh(2 * harm(311, .3, saw, .4, .05, n=16)) * .4 + np.tanh(2 * harm(392, .3, saw, .4, .05, n=14)) * .35,
    toot=lambda: formant(np.tanh(3 * (2 * ((np.cumsum(92 * (1 + .25 * np.sin(2 * np.pi * 21 * T(.42)) - .3 * T(.42))) / R) % 1) - 1)), [(260, 120, 1), (650, 200, .6)]) * np.minimum(1, (.42 - T(.42)) / .1), quack=lambda: mixat((0, formant(harm(330, .16, saw, 1, .03, bend=.2, n=30), [(900, 160, 1), (1900, 200, .8)]) * 1.2), (.2, formant(harm(300, .2, saw, 1, .03, bend=.2, n=30), [(850, 160, 1), (1800, 200, .8)]))), clang=lambda: metal(410, .7, 7) + ns(.7, 2000, 9000, .0004, 80) * .4, zap=lambda: noise(.3, 1500, 9000) * (np.sin(2 * np.pi * 58 * T(.3)) > .1) * np.exp(-7 * T(.3)) + harm(116, .3, square, 5, .1, n=20) * .4, sizzle=lambda: ns(.7, 3500, 12000, .03, 3.5) * (1 + .7 * np.sign(noise(.7, 0, 60))),
    slide_up=lambda: sweep(320, 1500, .45, 1) * np.sin(np.pi * T(.45) / .45) ** .4, slide_down=lambda: sweep(1500, 260, .6, 1) * np.sin(np.pi * T(.6) / .6) ** .4, bubble=lambda: mixat(*[(i * .06, sweep(rng.uniform(300, 600), rng.uniform(900, 1500), .07) * np.sin(np.pi * T(.07) / .07)) for i in range(4)]), glass=lambda: mixat(*[(abs(rng.normal(0, .06)), metal(rng.uniform(1800, 4200), .4, rng.uniform(12, 24)) * .5) for _ in range(9)], (0, ns(.2, 3000, 12000, .0005, 30))), wood=lambda: tone(520, .12, 45) + tone(870, .12, 60) * .5 + ns(.12, 600, 3000, .0005, 90) * .4,
    register=lambda: mixat((0, ns(.05, 1500, 7000, .0005, 70)), (.07, ns(.05, 1500, 7000, .0005, 70)), (.15, i_glock(2093, .6)), (.15, i_glock(2637, .6) * .7)), camera=lambda: mixat((0, ns(.03, 1500, 8000, .0005, 120)), (.07, ns(.05, 900, 6000, .001, 80)), (.13, ns(.3, 3000, 6000, .1, 5) * .15)), magic=lambda: mixat(*[(i * .045, i_glock(1046 * 2 ** (k / 12), .4) * .6) for i, k in enumerate((0, 4, 7, 11, 14, 19, 23))]), fire=lambda: ns(.5, 200, 3000, .05, 5) * (1 + .5 * np.sin(2 * np.pi * 17 * T(.5))), freeze=lambda: mixat(*[(i * .03, i_glock(2637 / 2 ** (i / 9), .3) * .5) for i in range(8)], (0, ns(.35, 5000, 12000, .05, 9) * .5)), drumroll=lambda: mixat(*[(i * .052, snare() * (.35 + .6 * i / 28)) for i in range(28)], (1.5, kick()), (1.5, ns(.7, 5000, 14000, .001, 6) * .6)), bell=lambda: metal(1046, 1.3, 3.2, (1, 2, 2.4, 3, 4.5, 5.33)), slip=lambda: sweep(500, 1500, .13, 1) * np.sin(np.pi * T(.13) / .13) + ns(.13, 2000, 6000, .03, 14) * .3, grab=lambda: ns(.08, 300, 2500, .004, 40) + sweep(200, 330, .08) * env(int(.08 * R), .004, 34) * .6, throw=lambda: ns(.2, 700, 4000, .05, 13) * 1.2, page=lambda: ns(.22, 1800, 9000, .05, 12), snore=lambda: mixat((0, formant(noise(.7, 60, 3000) * (np.sin(2 * np.pi * 31 * T(.7)) > .2), [(400, 200, 1), (1200, 300, .4)]) * np.sin(np.pi * T(.7) / .7)), (.8, sweep(900, 1500, .4) * np.sin(np.pi * T(.4) / .4) * .2)),
    cheer=lambda: mixat((0, crowd(1.5, 'e', 260, 330)), (0, ns(1.5, 1500, 6000, .2, 1.6) * .35)), aww=lambda: crowd(1.2, 'o', 300, 190), ooh=lambda: crowd(1.1, 'u', 230, 300), clap=lambda: mixat(*[(rng.uniform(0, 1.3), clap() * rng.uniform(.3, .8)) for _ in range(60)]),
    ouch1=lambda: voice([('a', .1, 430, 460, 1), ('u', .13, 420, 270, .8)]), ouch2=lambda: voice([('u', .07, 360, 420, .8), ('a', .15, 440, 240, 1)]), ouch3=lambda: voice([('e', .2, 520, 300, 1)]), yay1=lambda: voice([('i', .06, 420, 480, .7), ('e', .32, 520, 660, 1)]), yay2=lambda: voice([('u', .1, 330, 480, .8), ('u', .12, 480, 420, .5), ('u', .28, 520, 720, 1)]), yay3=lambda: voice([('a', .09, 400, 430, 1), ('a', .09, 440, 480, 1), ('a', .22, 520, 600, 1)]),
    hup1=lambda: voice([('a', .1, 380, 500, 1)]), hup2=lambda: voice([('o', .11, 330, 470, 1)]), hup3=lambda: voice([('e', .09, 420, 560, 1)]), laugh1=lambda: voice([(v, d, a, b, l) for a, b in ((520, 430), (490, 410), (460, 380), (430, 350)) for v, d, l in (('e', .085, 1), ('i', .035, .08))]), laugh2=lambda: voice([(v, d, a, b, l) for a, b in ((360, 300), (380, 310), (340, 270)) for v, d, l in (('o', .12, 1), ('u', .04, .08))]), fall1=lambda: voice([('a', .7, 640, 200, 1)]), fall2=lambda: voice([('u', .08, 420, 700, .8), ('i', .6, 760, 260, 1)]),
    blab1=lambda: voice([('a', .08, 340, 370, 1), ('i', .07, 400, 380, .9)]), blab2=lambda: voice([('o', .07, 310, 340, 1), ('e', .09, 380, 330, .9)]), blab3=lambda: voice([('u', .06, 330, 360, 1), ('a', .1, 420, 360, 1)]), blab4=lambda: voice([('e', .07, 390, 350, 1), ('o', .08, 330, 300, .9)]))
def effect(name, rate=32000):
    x = FXS[name](); x = x - x.mean(); x[-int(.006 * R):] *= np.linspace(1, 0, int(.006 * R)); n = int(len(x) * rate / R); f = np.fft.rfft(x); y = np.fft.irfft(f[:n // 2 + 1], n) * n / len(x)
    w = max(1, int(.05 * rate)); loud = np.sqrt(np.convolve(y ** 2, np.ones(w) / w, 'same').max()); y = np.tanh(y * .26 / loud) if loud > 0 else y      # equally loud for the ear's sake, not equally high
    with wave.open(f'sound/{name}.wav', 'wb') as o: o.setnchannels(1); o.setsampwidth(2); o.setframerate(rate); o.writeframes((np.clip(y, -1, 1) * 32000).astype('<i2').tobytes())
    return len(y) / rate, abs(y).max()
if __name__ == '__main__':
    want = sys.argv[1:]
    for n, f in list(globals().items()):
        if n.startswith('m_') and (not want or n[2:] in want or 'music' in want): f()
    e = [n for n in FXS if not want or n in want or 'effects' in want]; r = [(n, *effect(n)) for n in e]
    if r: print(len(r), 'effects,', f'{sum(x[1] for x in r):.0f} s, quietest peak', min(r, key=lambda x: x[2]), 'highest', max(r, key=lambda x: x[2]))
