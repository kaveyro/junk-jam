"""Contact sheet from shots/*.jpg via Godot-free ffmpeg.   python tests/sheet.py out.jpg cols a.jpg b.jpg ..."""
import subprocess, sys
o, c, f = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
r = -(-len(f) // c); a = []
for x in f: a += ['-i', x]
g = ''.join(f'[{i}:v]scale=960:540:force_original_aspect_ratio=decrease,pad=960:540[v{i}];' for i in range(len(f)))
lay = '|'.join(f'{(i % c) * 960}_{(i // c) * 540}' for i in range(len(f)))
g += ''.join(f'[v{i}]' for i in range(len(f))) + (f'xstack=inputs={len(f)}:layout={lay}:fill=black' if len(f) > 1 else 'null')
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', *a, '-filter_complex', g, '-frames:v', '1', '-q:v', '3', o], check=True)
