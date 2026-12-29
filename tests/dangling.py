"""GDScript binds an 'else' to the LAST 'if' of the line above, even if that one is nested: 'if a: x; if b: y' + 'else:'.
Finds such places and moves the body to its own line.   python tests/dangling.py [folder or file …]"""
import glob, re, sys, os
def colon(s):                                  # position of the colon that ends the condition
    d = 0; q = ''
    for i, c in enumerate(s):
        if q:
            if c == q and s[i-1] != '\\': q = ''
        elif c in '"\'': q = c
        elif c in '([{': d += 1
        elif c in ')]}': d -= 1
        elif c == ':' and d == 0 and s[i+1:i+2] != '=': return i
    return -1
def bare(s): return re.sub(r'"(\\.|[^"\\])*"', '""', s)
A = sys.argv[1:] or sys.exit('usage: python tests/dangling.py <your files or folders>')
for f in sorted({f for a in A for f in ([a] if os.path.isfile(a) else glob.glob(a + '/**/*.gd', recursive=True))}):
    L = open(f, encoding='utf-8').read().split('\n'); o = []; n = 0
    for i, l in enumerate(L):
        t = l.lstrip('\t'); ind = l[:len(l)-len(t)]; nx = L[i+1] if i+1 < len(L) else ''
        if re.match(r'(if|elif) ', t) and re.match(ind + r'(else:|elif )', nx):
            k = colon(t); body = t[k+1:].strip()
            if body and re.search(r'(^|[;:] )(if|for|while) .*:', bare(body)): o += [ind + t[:k+1], ind + '\t' + body]; n += 1; continue
        o.append(l)
    if n: open(f, 'w', encoding='utf-8', newline='\n').write('\n'.join(o)); print(f, n)
