"""Checks data/*.json: structure, duplicates, both languages, lengths, exactly one right answer.   python tests/data.py"""
import json, os, re, sys, unicodedata
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data'); bad = 0
def err(f, *a):
    global bad; bad += 1; print('BAD', f, *a)
def norm(s):
    s = s.lower().strip()
    for a, b in ('ä', 'a'), ('ö', 'o'), ('ü', 'u'), ('ß', 'ss'): s = s.replace(a, b)
    return re.sub(r'[^a-z0-9%°α-ω]', '', unicodedata.normalize('NFD', s)) or s
def pair(f, x, n, where=''):
    if not (isinstance(x, list) and len(x) == 2 and all(isinstance(t, str) for t in x)): return err(f, 'no language pair', x)
    for t in x:
        if not t.strip() or t != t.strip() or '  ' in t: err(f, 'empty or stray spaces', x)
        if len(t) > n: err(f, 'too long (%d > %d)' % (len(t), n), t)
    if re.search(r'[äöüß]|\b(der|das|und|nicht|eine)\b', x[0]): err(f, 'German in the English text?', x)
    if len(x[0]) > 25 and x[0] == x[1]: err(f, 'not translated', x)
def uniq(f, keys, what='twice'):
    seen = {}
    for k in keys:
        n = norm(k)
        if n in seen: err(f, what, k)
        seen[n] = 1
def load(f, least):
    a = json.load(open(os.path.join(R, f + '.json'), encoding='utf8'))
    if len(a) < least: err(f, 'only', len(a), 'of', least)
    print('%-9s %d' % (f, len(a))); return a
def pairs(f, least, n):
    a = load(f, least)
    for x in a: pair(f, x, n)
    uniq(f, [x[0] for x in a]); uniq(f, [x[1] for x in a]); return a
def four(f, o, n):
    for k in 0, 1: uniq(f, [x[k] for x in o], 'same option twice')
    for x in o: pair(f, x, n)
pairs('words', 300, 24); pairs('prompts', 80, 80); pairs('jokes', 60, 50); pairs('likely', 70, 70); pairs('phrases', 80, 60)
a = load('trivia', 200); uniq('trivia', [x['q'][0] for x in a]); uniq('trivia', [x['q'][1] for x in a])
for x in a:
    pair('trivia', x['q'], 110)
    if len(x['o']) != 4: err('trivia', 'not four options', x)
    four('trivia', x['o'], 36)
a = load('bluff', 60); uniq('bluff', [x['q'][0] for x in a]); uniq('bluff', [x['q'][1] for x in a])
for x in a:
    pair('bluff', x['q'], 135)
    if any('___' not in t for t in x['q']): err('bluff', 'no gap', x['q'])
    if len(x['f']) != 3: err('bluff', 'needs three lies', x['q'])
    four('bluff', [x['a']] + x['f'], 36)
a = load('numbers', 60); uniq('numbers', [x['q'][0] for x in a])
for x in a:
    pair('numbers', x['q'], 130)
    if not isinstance(x['n'], int) or not 0 < x['n'] < 10**9: err('numbers', 'number?', x)
a = load('odd', 80); uniq('odd', [x['w'][0] for x in a]); cat = {}
for x in a:
    pair('odd', x['w'], 24); pair('odd', x['c'], 14); cat[x['c'][0]] = cat.get(x['c'][0], 0) + 1
    if len(x['h']) != 4: err('odd', 'needs four hints', x['w'])
    four('odd', x['h'], 18)
if min(cat.values()) < 5: err('odd', 'category too small', cat)
h = json.load(open(os.path.join(R, 'host.json'), encoding='utf8'))
for k, v in h.items():
    for x in v:
        pair('host', x, 80)
        if x[0].count('%s') != x[1].count('%s') : err('host', 'name in one language only', x)
def opt(f, fn):
    if os.path.exists(os.path.join(R, f + '.json')): fn()
def herd():
    a = load('herd', 60); uniq('herd', [x['q'][0] for x in a])
    for x in a: pair('herd', x['q'], 80); four('herd', x['o'], 26); len(x['o']) == 4 or err('herd', 'not four', x)
def order():
    a = load('order', 50)
    for x in a:
        pair('order', x['q'], 80); four('order', x['o'], 28)
        if len(x['o']) != 4 or len(x['v']) != 4 or sorted(x['v']) != x['v'] or len(set(x['v'])) != 4: err('order', 'values must rise', x)
        pair('order', x['u'], 16)
def wave():
    a = load('wave', 35); uniq('wave', [x['s'][0][0] + x['s'][1][0] for x in a])
    for x in a:
        pair('wave', x['s'][0], 26); pair('wave', x['s'][1], 26)
        if [k[0] for k in x['c']] != sorted(k[0] for k in x['c']) or len(x['c']) < 4: err('wave', 'clues', x['s'])
        for k in x['c']: pair('wave', k[1:], 34)
def stop(): pairs('stop', 50, 44)
def codes():
    a = load('codes', 20); w = [y for x in a for y in x['w']]; uniq('codes', [y[0] for y in w]); uniq('codes', [y[1] for y in w])
    for x in a: pair('codes', x['t'], 14); [pair('codes', y, 14) for y in x['w']]
def auction():
    a = load('auction', 40); uniq('auction', [x['n'][0] for x in a])
    for x in a: pair('auction', x['n'], 40); pair('auction', x['hi'], 60); pair('auction', x['lo'], 60)
def build():
    a = load('build', 20)
    for x in a:
        pair('build', x['w'], 20)
        if len(x['p']) != 8 or any(len(r) != 9 for r in x['p']): err('build', 'pattern size', x['w'])
for f, fn in dict(herd=herd, order=order, wave=wave, stop=stop, codes=codes, auction=auction, build=build).items(): opt(f, fn)
print('DATA', 'OK' if bad == 0 else '%d PROBLEMS' % bad); sys.exit(bad > 0)
