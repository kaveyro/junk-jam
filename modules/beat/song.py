"""Computes the two songs of "beat" and their charts: python song.py   (needs numpy and ffmpeg)"""
import numpy as np, json, subprocess, os
SR = 32000; H = os.path.dirname(os.path.abspath(__file__)); R = np.random.RandomState
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
def env(n, a, d): t = np.arange(n) / SR; return np.minimum(1, t / a) * np.exp(-t / d)
def pluck(m, s, bright=1.0):
    n = int(s * SR); t = np.arange(n) / SR; f = hz(m); x = sum(np.sin(2 * np.pi * f * k * t + k) * np.exp(-t * k * 3.2) / k ** (1.7 - bright * .5) for k in range(1, 9)); return x * env(n, .003, s * .55)
def organ(m, s): n = int(s * SR); t = np.arange(n) / SR; f = hz(m); return sum(np.sin(2 * np.pi * f * k * (1 + .0015 * i) * t) / (k * 1.5) for i, k in enumerate([1, 2, 3, 4])) * np.minimum(1, t / .01) * np.minimum(1, (s - t) / .04)
def bass(m, s): n = int(s * SR); t = np.arange(n) / SR; f = hz(m); return np.tanh(2.2 * (np.sin(2 * np.pi * f * t) + .45 * np.sin(4 * np.pi * f * t) + .2 * np.sin(6 * np.pi * f * t))) * env(n, .004, s * .8) * np.minimum(1, (s - t) / .02)
def kick(): n = int(.28 * SR); t = np.arange(n) / SR; return np.sin(2 * np.pi * (48 * t + 9 * (1 - np.exp(-t * 28)))) * np.exp(-t * 11)
def clap(r): n = int(.2 * SR); t = np.arange(n) / SR; x = r.randn(n); x = np.diff(x, prepend=0); return x * (np.exp(-t * 26) + .7 * np.exp(-np.abs(t - .012) * 300)) * .55
def lid(r, d=.05): n = int(.12 * SR); t = np.arange(n) / SR; return (np.diff(r.randn(n), prepend=0) * .5 + .35 * np.sin(2 * np.pi * 5230 * t) + .3 * np.sin(2 * np.pi * 7411 * t)) * np.exp(-t / d)
def pot(f): n = int(.35 * SR); t = np.arange(n) / SR; return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (9 + 5 * i)) / (i + 1) for i, k in enumerate([1, 2.76, 5.4]))
def song(name, bpm, root, scale, chords, seed):
    r = R(seed); b = 60 / bpm; bars = 32; N = int((bars * 4 * b + 2.5) * SR); L = np.zeros(N); Q = np.zeros(N); chart = []
    def put(x, at, v, pan=0.0):
        i = int(at * SR); x = x[:max(0, N - i)]; L[i:i + len(x)] += x * v * (1 - max(0, pan)); Q[i:i + len(x)] += x * v * (1 + min(0, pan))
    note = lambda d: root + 12 * (d // len(scale)) + scale[d % len(scale)]
    P = {'a': [[0, 1, 2, 3], [0, 1, 2], [0, 2, 3], [0, 1, 2, 3]], 'b': [[0, .5, 1, 2, 3], [0, 1, 1.5, 2, 3], [0, 1, 2, 2.5, 3], [0, .5, 1, 2, 2.5, 3]], 'c': [[0, .75, 1.5, 2, 3], [0, .5, 1, 1.5, 2, 3], [0, .5, 1, 2, 2.5, 3, 3.5], [0, 1, 1.5, 2, 2.5, 3, 3.5]], 'x': [[0, 2], [0, 2], [0, 2, 3], [0, 1, 2, 3]]}
    form = ['i'] * 2 + ['a'] * 8 + ['b'] * 8 + ['x'] * 4 + ['c'] * 8 + ['e'] * 2; motif = {}
    for k, s in enumerate(form):
        t0 = k * 4 * b; ch = chords[k % 4]
        if s == 'e' and k == bars - 1: continue
        if s == 'e':
            for d in (0, 2, 4): put(pluck(note(ch + d + 7), 2.2), t0, .22); put(organ(note(ch + d), 1.8), t0, .08)
            put(bass(note(ch) - 24, 1.4), t0, .5); put(kick(), t0, .9); chart.append([round(t0, 3), 1]); continue
        for q in range(4):                                       # drums made of kitchen things
            if s != 'x' or q == 0: put(kick(), t0 + q * b if s in 'bc' or q % 2 == 0 else t0 + q * b, .85 if q % 2 == 0 or s in 'bc' else 0)
            if q % 2 and s not in 'ix': put(clap(r), t0 + q * b, .6)
            if s == 'i': put(pot(520 if q else 780), t0 + q * b, .35)
            for h in (0, .5): put(lid(r, .05 if h else .025), t0 + (q + h) * b, .16 if s != 'x' else .08, .3)
            if s in 'cb': put(pot(1180 + 210 * (q % 3)), t0 + (q + .5) * b, .07, -.5)
        for st in ([0, .75, 1.5, 2, 2.75, 3.5] if s in 'bc' else [0, 1.5, 2, 3] if s == 'a' else [0]): put(bass(note(ch) - 24 + (12 if st == 3.5 else 0), b * (.6 if s != 'x' else 3)), t0 + st * b, .42)
        if s != 'i':
            for st in ([.5, 1.5, 2.5, 3.5] if s != 'x' else [0]):
                for d in (0, 2, 4): put(organ(note(ch + d), b * (.3 if s != 'x' else 3.6)), t0 + st * b, .05, -.3)
            key = (s, k % 4); fresh = key not in motif
            if fresh:
                d = [0, 2, 4][r.randint(3)]; m = []
                for st in P[s][k % 4]: m.append((st, d)); d = int(np.clip(d + r.choice([-2, -1, 1, 2, 3, -3]), 0, 8))
                motif[key] = m
            for st, d in motif[key]:
                lane = 0 if d < 2 else 1 if d < 5 else 2; tt = t0 + st * b; put(pluck(note(ch + d + 7), .75 if s != 'x' else 1.3, 1.3), tt, .34, .15); put(pluck(note(ch + d + 14), .3), tt, .07, -.2)
                if s != 'a' or k > 3 or st % 2 == 0: chart.append([round(tt, 3), lane])
    x = np.stack([L, Q], 1); w = int(b * .75 * SR); e = np.zeros_like(x); e[w:] = x[:-w, ::-1] * .2; e[2 * w:] += x[:-2 * w] * .08; x = np.tanh((x + e) * .95); x = x / np.abs(x).max() * .8
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3', os.path.join(H, name + '.ogg')], input=(x * 32767).astype('<i2').tobytes(), check=True)
    gaps = np.diff([c[0] for c in chart]); print(name, len(chart), 'notes', round(N / SR, 1), 's, smallest gap', round(gaps.min(), 3), 'lanes', [sum(c[1] == l for c in chart) for l in range(3)]); return {'bpm': bpm, 'len': round((bars - 1) * 4 * b + 1.4, 2), 'n': chart}
json.dump([song('jam', 118, 60, [0, 2, 4, 7, 9], [0, 3, 1, 4], 7), song('attic', 108, 57, [0, 3, 5, 7, 10], [0, 2, 1, 3], 23)], open(os.path.join(H, 'chart.json'), 'w'))
