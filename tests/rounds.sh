#!/bin/bash
# Who wins the rounds of Short Circuit when bots play?   bash tests/rounds.sh [map=garagenflohmarkt]
cd "$(dirname "$0")/.."; export G=/c/Godot/Godot_v4.8-stable_win64_console.exe D=$(mktemp -d); m=${1:-map=garagenflohmarkt}; export m
for n in 2 3 4 5 6 7 8; do for s in 1000 2000 3000; do echo $n $s; done; done | xargs -P 7 -L1 bash -c 'timeout 55 $G --headless --path . -- test contract mod=circuit n=$0 seed=$1 $m quick rounds > $D/$0$1.txt 2>&1'
grep -h "ERROR\|  at:" $D/*.txt | sort | uniq -c | head -5
python - "$(cygpath -w $D)" <<'P'
import glob, collections, sys
c = collections.Counter(); a = 0; t = []; per = collections.defaultdict(collections.Counter); g = collections.Counter()
for f in glob.glob(sys.argv[1] + '/*.txt'):
    for l in open(f, encoding='utf-8', errors='replace'):
        p = l.split()
        if not p or p[0] != 'round': continue
        c[p[4] + ' ' + p[5]] += 1; a += 'ARMED' in l; t.append(float(p[7])); per[p[2]][p[4]] += 1
        for w in ('rifle', 'smg', 'corn', 'straw'): g[w] += l.count('"%s"' % w)
t.sort(); print(dict(c), '\narmed', a, 'of', len(t), '  seconds median %.0f max %.0f' % (t[len(t) // 2], t[-1]), '\n', {k: dict(v) for k, v in per.items()}, '\n', dict(g))
P
