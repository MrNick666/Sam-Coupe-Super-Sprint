# Checkpoint lines' normals made precise (largest part 32, was 4): with the
# old rounding a long slanted line (track 3's) misjudged which side a car
# hugging its far end was on, and the lap went uncounted. Masks from the
# game itself (mask page dumps, one per track).
import re, sys, numpy as np
masks = sys.argv[1]
src = open('trackdata.inc').read().split('\n')
t = 0; out = []
for line in src:
    m = re.match(r'trk(\d):', line)
    if m: t = int(m.group(1)); d = open(f'{masks}/m{t}.bin', 'rb').read(); a = np.array([[(d[y*128+x//2] >> 4 if x % 2 == 0 else d[y*128+x//2] & 15) for x in range(256)] for y in range(192)])
    m = re.match(r'        db (\d+),(\d+),(\d+),(\d+),(\d+)$', line)
    if m and t:
        col, cx, cy, nx, ny = map(int, m.groups())
        nx = nx - 256 if nx > 127 else nx; ny = ny - 256 if ny > 127 else ny
        ys, xs = np.nonzero(a == col)
        if len(xs) and col in (3, 4, 6, 10, 12, 15):
            cov = np.cov(np.vstack([xs - xs.mean(), ys - ys.mean()]))
            w, v = np.linalg.eigh(cov); u = v[:, np.argmax(w)]
            n = np.array([-u[1], u[0]])
            if n[0] * nx + n[1] * ny < 0: n = -n
            sc = 32 / max(abs(n[0]), abs(n[1]))
            NX, NY = int(round(n[0] * sc)), int(round(n[1] * sc))
            line = f'        db {col},{cx},{cy},{NX & 255},{NY & 255}'
            print(t, col, (nx, ny), '->', (NX, NY))
    out.append(line)
open('trackdata.inc', 'w').write('\n'.join(out))
