"""Stage 2b data build.

Masks come from the user's latest masks disk, with these automatic adjustments:
  * crossover (teal) fills the full width of the road passing underneath each
    bridge (green bridge-road pixels that sit between blue under-road on both
    sides become teal)
  * red ramps are deepened 5px into the plain road in front of them
  * Track 3 gets an extra checkpoint (colour 3) across the second straight
Checkpoints carry a crossing direction, taken from the arcade videos.
"""
import math, sys, pickle
import numpy as np
from scipy import ndimage
sys.path.insert(0, '/home/claude/sss')
import lz

G = '/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/904233bb-Sam_Super_Sprint_Graphics.mgt'
M = '/home/claude/sss/masks_user.mgt'

def off(t, s): return (((t & 127) * 2 + (1 if t >= 128 else 0)) * 10 + (s - 1)) * 512
def files(path):
    d = open(path, 'rb').read(); out = {}
    for t in range(4):
        for s in range(1, 11):
            for e in range(2):
                ent = d[off(t, s) + e * 256: off(t, s) + e * 256 + 256]
                if ent[0] == 0: continue
                tt, ss = ent[13], ent[14]; buf = b''
                while tt or ss:
                    o = off(tt, ss); buf += d[o:o + 510]; tt, ss = d[o + 510], d[o + 511]
                out[ent[1:11].decode('latin1').strip()] = buf[9:]
    return out
def pix(data, x, y): b = data[y * 128 + x // 2]; return (b >> 4) if x % 2 == 0 else (b & 15)
def toarr(data): return np.array([[pix(data, x, y) for x in range(256)] for y in range(192)])
def tobytes(Z):
    out = bytearray(24576)
    for y in range(192):
        for x in range(0, 256, 2): out[y * 128 + x // 2] = (int(Z[y, x]) << 4) | int(Z[y, x + 1])
    return bytes(out)

g = files(G); m = files(M)
# corrected track pictures (27 Oct)
g.update({k: v for k, v in files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/65a578f1-Tracks.mgt').items() if k.startswith('SSS Tk')})
WALL, ROAD, BRIDGE, FIN, CROSS, RAMP, UNDER = 0, 1, 2, 6, 11, 13, 14
TR = 2
CPS = {t: [10, 12, 15] for t in range(1, 9)}
CPS[3] = [3, 10, 4, 12, 15]
CPS[4] = [10, 12, 3, 15]

def fix_mask(t):
    Z = toarr(m['Tk%d Mask' % t])
    # teal across the full width of the under-road
    G_ = (Z == BRIDGE); T = np.zeros_like(G_)
    for axis in (0, 1):
        A = Z if axis == 1 else Z.T
        Gm = G_ if axis == 1 else G_.T
        Tm = np.zeros_like(Gm)
        for r in range(A.shape[0]):
            row = A[r]; c = 0
            while c < len(row):
                if row[c] == BRIDGE:
                    s = c
                    while c < len(row) and row[c] == BRIDGE: c += 1
                    if s > 0 and c < len(row) and row[s - 1] == UNDER and row[c] == UNDER:
                        Tm[r, s:c] = True
                else: c += 1
        T |= (Tm if axis == 1 else Tm.T)
    Z[T] = CROSS
    # track 6: the jump's green landing strip becomes a ramp (down), so a car
    # that has just landed and dropped to road level isn't held by the strip
    # behind it (green is a wall to a car at road level)
    if t == 6 and not __import__('os').environ.get('OLDLAND'):
        lab, n = ndimage.label(Z == BRIDGE)
        near = ndimage.binary_dilation(Z == 4, iterations=2)
        for k in set(lab[near & (lab > 0)].tolist()):
            Z[lab == k] = RAMP
    # a ramp pixel touching the under-road would let cars underneath jump up: drop it
    Z[(Z == RAMP) & ndimage.binary_dilation(Z == UNDER)] = WALL
    # deepen ramps
    red = (Z == RAMP)
    if red.any():
        d = ndimage.distance_transform_edt(~red)
        Z[(Z == ROAD) & (d <= 5.5)] = RAMP
        assert not (ndimage.binary_dilation(Z == RAMP) & (Z == UNDER)).any(), 'ramp touches under-road'
    # extra checkpoint on track 3's second straight
    if t == 3:
        for x in (116, 117, 118):
            for y in range(56, 100):
                if Z[y, x] == ROAD: Z[y, x] = 3
        # and round the far side of the island
        for y in (137, 138, 139):
            for x in range(0, 40):
                if Z[y, x] == ROAD: Z[y, x] = 4
    # and on track 4's right-hand side
    if t == 4:
        for y in (129, 130, 131):
            for x in range(200, 256):
                if Z[y, x] == ROAD: Z[y, x] = 3
    return Z

# --- checkpoint geometry and direction from the arcade video trails
trails = pickle.load(open('/home/claude/sss/vidtrails.pkl', 'rb'))
def line_geom(Z, col, trail):
    ys, xs = np.nonzero(Z == col)
    cx, cy = xs.mean(), ys.mean()
    cov = np.cov(np.vstack([xs - cx, ys - cy]))
    w, v = np.linalg.eigh(cov)
    u = v[:, np.argmax(w)]                      # along the line
    n = np.array([-u[1], u[0]])                 # normal
    half = max(np.hypot(xs - cx, ys - cy)) + 2
    votes = 0
    for (i0, x0, y0), (i1, x1, y1) in zip(trail, trail[1:]):
        if i1 - i0 > 3: continue
        s0 = (x0 - cx) * n[0] + (y0 - cy) * n[1]; s1 = (x1 - cx) * n[0] + (y1 - cy) * n[1]
        if s0 * s1 < 0:
            # crossing point must lie on the line segment
            k = s0 / (s0 - s1); px, py = x0 + k * (x1 - x0), y0 + k * (y1 - y0)
            along = (px - cx) * u[0] + (py - cy) * u[1]
            if abs(along) <= half: votes += 1 if s1 > 0 else -1
    if votes < 0: n = -n
    sc = 4 / max(abs(n[0]), abs(n[1]))
    nx, ny = int(round(n[0] * sc)), int(round(n[1] * sc))
    return int(round(cx)), int(round(cy)), nx, ny, votes

masks = {}; cpinfo = {}
for t in range(1, 9):
    Z = fix_mask(t); masks[t] = Z
    lst = []
    for col in CPS[t] + [FIN]:
        cx, cy, nx, ny, v = line_geom(Z, col, trails[t])
        lst.append((col, cx, cy, nx, ny)); print('track', t, 'line', col, 'centre', (cx, cy), 'normal', (nx, ny), 'video votes', v)
    cpinfo[t] = lst
pickle.dump(masks, open('/home/claude/sss/masks3.pkl', 'wb'))
pickle.dump(cpinfo, open('/home/claude/sss/cpinfo.pkl', 'wb'))

# --- car sprites, tables, outline, directions (unchanged from stage 2)
cars = g['SSS Cars']
# (sprites: graphics disk of 3 Nov - new tornado, yellow flag, smoke puffs)
S = files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/e7226289-Sam_Super_Sprint_Graphics.mgt')['SSS Sprits']
spr = bytearray()
for f in range(32):
    cx = (f % 15) * 17 + 1; cy = (f // 15) * 17 + 1
    for shift in (0, 1):
        for y in range(16):
            row = [TR] * shift + [pix(cars, cx + x, cy + y) for x in range(16)]
            row += [TR] * (18 - len(row))
            for b in range(9): spr.append((row[2 * b] << 4) | row[2 * b + 1])
open('cars.bin', 'wb').write(spr)
cmap = [{15: 12, 9: 14}, {15: 13, 9: 7}, {15: 15, 9: 9}, {15: 6, 9: 10}]   # blue (P1), red (P2), yellow (P3), white
tabs = bytearray()
for c in range(4):
    mt = bytearray(); ct = bytearray()
    for b in range(256):
        hi, lo = b >> 4, b & 15
        mt.append((0xF0 if hi == TR else 0) | (0x0F if lo == TR else 0))
        f = lambda n: 0 if n == TR else cmap[c].get(n, n)
        ct.append((f(hi) << 4) | f(lo))
    tabs += mt + ct
open('cartabs.bin', 'wb').write(tabs)
shape = bytearray()
for f in range(32):
    cx = (f % 15) * 17 + 1; cy = (f // 15) * 17 + 1
    P = [(i - 8, j - 8) for j in range(16) for i in range(16) if pix(cars, cx + i, cy + j) != TR]
    for k in range(8):
        ux, uy = math.cos(k * math.pi / 4), math.sin(k * math.pi / 4)
        best = max(P, key=lambda p: (p[0] * ux + p[1] * uy, -abs(p[0] * uy - p[1] * ux)))
        shape += bytes([best[0] & 255, best[1] & 255])
open('shapetab.bin', 'wb').write(shape)
tab = bytearray()
for a in range(256): tab.append(round(-127 * math.sin(2 * math.pi * a / 256)) & 255)
for a in range(256): tab.append(round(-127 * math.cos(2 * math.pi * a / 256)) & 255)
open('dirtab.bin', 'wb').write(tab)

# --- covers: bridge pieces (hide cars underneath) and overhead signs (hide every car)
bridges = {2: [(1, 116, 57, 180, 110, 51)], 4: [(58, 116, 98, 164, 172, 57)],
           6: [(99, 116, 148, 164, 68, 98), (149, 116, 196, 164, 140, 98)], 8: [(197, 116, 237, 172, 118, 68)]}
chev = pickle.load(open('/home/claude/sss/chevrons.pkl', 'rb'))
CHEV = {'<': (129, 70, 135, 77), '>': (138, 70, 144, 77)}
def piece_bytes(bgpic, x0, y0, x1, y1, tx, ty, flag):
    P = [(x, y) for y in range(y0, y1) for x in range(x0, x1) if pix(S, x, y) != TR]
    ax = min(p[0] for p in P); ay = min(p[1] for p in P); bx = max(p[0] for p in P); by = max(p[1] for p in P)
    tx += ax - x0 if flag else 0; ty += ay - y0 if flag else 0
    sx0 = tx // 2; sx1 = (tx + (bx - ax)) // 2 + 1; w = sx1 - sx0; h = by - ay + 1
    n = w * h * 2
    out = bytearray([flag, sx0, ty, w, h, n & 255, n >> 8])
    for yy in range(h):
        for xb in range(w):
            mm = 0; dd = 0
            for half in (0, 1):
                X = (sx0 + xb) * 2 + half
                px = X - tx + ax; py = ay + yy
                v = pix(S, px, py) if ax <= px <= bx else TR
                sh = 4 if half == 0 else 0
                if v == TR: mm |= 0xF << sh
                else: dd |= pix(bgpic, X, ty + yy) << sh
            out += bytes([mm, dd])
    return out
def cover_blob(t):
    bgpic = g['SSS Tk%d' % t]; parts = []
    for (x0, y0, x1, y1, tx, ty) in bridges.get(t, []): parts.append(piece_bytes(bgpic, x0, y0, x1, y1, tx, ty, 0))
    for (k, x, y, sc) in chev.get(t, []):
        x0, y0, x1, y1 = CHEV[k]
        parts.append(piece_bytes(bgpic, x0, y0, x1, y1, x, y, 1))
    return bytes([len(parts)]) + b''.join(parts)


# --- status bar: labels, LAP and spanner icons baked into every track picture
exec(open('/home/claude/sss/hudprep.py').read())
exec(open('/home/claude/sss/resprep.py').read())
exec(open('/home/claude/sss/upgprep.py').read())
exec(open('/home/claude/sss/selprep.py').read())
exec(open('/home/claude/sss/frontprep.py').read())
import subprocess as _sp
_sp.run(['python3','/home/claude/sss/titleprep.py']); _sp.run(['python3','/home/claude/sss/routeprep.py']); _sp.run(['python3','/home/claude/sss/hiprep.py'])
ORIGART = {_t: bytes(g['SSS Tk%d' % _t]) for _t in range(1, 9)}
for _t in range(1, 9):
    _im = bytearray(g['SSS Tk%d' % _t]); bake_hud(_im); g['SSS Tk%d' % _t] = bytes(_im)

# --- gates: (gap x0, gap x1, graphics top row, timer start) per track
GATES = {3: [(83, 114, 50, 0)], 5: [(70, 101, 50, 0), (96, 127, 96, 76), (70, 101, 135, 150)], 8: [(172, 203, 89, 0)]}
GCELLS = [(69, 76), (78, 85), (87, 94), (96, 103), (105, 112), (114, 121)]   # L0 L1 L2 R2 R1 R0
def gate_tiles():
    tiles = []
    for (a, b) in GCELLS:
        P = [(x, y) for y in range(69, 85) for x in range(a, b + 1) if pix(S, x, y) != TR]
        ax = min(p[0] for p in P); bx = max(p[0] for p in P); ay = min(p[1] for p in P); by = max(p[1] for p in P)
        tiles.append([[pix(S, x, y) for x in range(ax, bx + 1)] for y in range(ay, by + 1)])
    return tiles
GT = gate_tiles()
# rising posts (base top-left of the white ring in the art) and timer phases
POSTS = {5: [(145, 152, 0), (158, 161, 18), (171, 169, 36)], 7: [(81, 152, 0), (94, 161, 18), (107, 169, 36)]}
def cell_tile(r, c):
    x0, y0 = c * 17 + 1, r * 17 + 1
    P = [(x, y) for y in range(y0, y0 + 16) for x in range(x0, x0 + 16) if pix(S, x, y) != TR]
    ax = min(p[0] for p in P); bx = max(p[0] for p in P); ay = min(p[1] for p in P); by = max(p[1] for p in P)
    return [[pix(S, x, y) for x in range(ax, bx + 1)] for y in range(ay, by + 1)]
PT = [cell_tile(2, 0), cell_tile(2, 1), cell_tile(2, 2)]
GL = [GT[0], GT[1], GT[2]]; GR = [GT[5], GT[4], GT[3]]
def gate_blob(t, Z):
    gl = GATES.get(t, [])
    if not gl and t not in POSTS: return b'\x00', Z.copy()
    bgpic = g['SSS Tk%d' % t]; out = bytearray([len(gl)]); closedZ = Z.copy()
    for (x0, x1, gtop, phase) in gl:
        # mask rows: where both posts are wall
        rows = [y for y in range(192) if Z[y, x0 - 1] == WALL and Z[y, x1 + 1] == WALL and abs(y - gtop) < 16]
        my0, my1 = min(rows), max(rows)
        th = len(GL[0])
        bx0, bx1 = x0 // 2, x1 // 2; gw = bx1 - bx0 + 1
        def render(state):
            img = [[pix(bgpic, X, Y) for X in range(bx0 * 2, bx0 * 2 + gw * 2)] for Y in range(gtop, gtop + th)]
            def put(tile, x):
                for yy, row in enumerate(tile):
                    for xx, v in enumerate(row):
                        X = x + xx - bx0 * 2
                        if v != TR and 0 <= X < gw * 2 and x0 <= x + xx <= x1: img[yy][X] = v
            # shut: widest panels by the posts, narrowest in the middle;
            # the panels grow out from the posts as it shuts (state 2 -> 0)
            n = 3 - state                # panels per side: 3 shut, 2, 1, 0 open
            xl = x0 + (x1 - x0 + 1 - 2 * sum(len(GL[k][0]) for k in range(3))) // 2; xr = x1 + 1 - (xl - x0)
            for k in range(n):
                put(GL[k], xl); xl += len(GL[k][0])
                xr -= len(GR[k][0]); put(GR[k], xr)
            return bytes((img[y][2 * i] << 4) | img[y][2 * i + 1] for y in range(th) for i in range(gw))
        stub = 0
        def mrect(open_):
            M = Z.copy()
            for y in range(my0, my1 + 1):
                for x in range(x0, x1 + 1):
                    if not open_ or x < x0 + stub or x > x1 - stub: M[y, x] = WALL
            return M
        Mc, Mo = mrect(False), mrect(True)
        for y in range(my0, my1 + 1):
            for x in range(x0, x1 + 1): closedZ[y, x] = Mc[y, x]
        mw = gw
        mbytes = lambda M: bytes((int(M[y, 2 * i]) << 4) | int(M[y, 2 * i + 1]) for y in range(my0, my1 + 1) for i in range(bx0, bx0 + mw))
        data = b''.join(render(s_) for s_ in range(4)) + mbytes(Mc) + mbytes(Mo)
        hold = (max(0, x0 - 10), max(0, my0 - 12), min(255, x1 + 10), min(191, my1 + 12))
        hdr = bytes([bx0, gtop, gw, th, bx0, my0, mw, my1 - my0 + 1, phase]) + bytes(hold)
        size = len(hdr) + 3 + len(data)
        out += hdr + bytes([size & 255, size >> 8, 0]) + data
    # rising posts: tiny 'gates' whose shut state is the post fully up
    for (px, py, phase) in POSTS.get(t, []):
        x0p, y1p = px, py + 3                     # post base 4x4 at (px..px+3, py..py+3)
        bx0 = x0p // 2; gw = (x0p + 3) // 2 - bx0 + 1
        th = len(PT[2]); gtop = y1p - th + 1
        def prender(k):
            img = [[pix(bgpic, X, Y) for X in range(bx0 * 2, bx0 * 2 + gw * 2)] for Y in range(gtop, gtop + th)]
            if k is not None:
                tile = PT[k]; top = th - len(tile)
                for yy, row in enumerate(tile):
                    for xx, v in enumerate(row):
                        if v != TR: img[top + yy][x0p - bx0 * 2 + xx] = v
            return bytes((img[y][2 * i] << 4) | img[y][2 * i + 1] for y in range(th) for i in range(gw))
        data = prender(2) + prender(1) + prender(1) + prender(None)
        Mc = Z.copy()
        for y in range(py, py + 4):
            for x in range(x0p, x0p + 4): Mc[y, x] = WALL; closedZ[y, x] = WALL
        mb = lambda M: bytes((int(M[y, 2 * i]) << 4) | int(M[y, 2 * i + 1]) for y in range(py, py + 4) for i in range(bx0, bx0 + gw))
        data += mb(Mc) + mb(Z)
        hold = (max(0, px - 10), max(0, py - 10), min(255, px + 13), min(191, py + 13))
        hdr = bytes([bx0, gtop, gw, th, bx0, py, gw, 4, phase]) + bytes(hold)
        size = len(hdr) + 3 + len(data)
        out += hdr + bytes([size & 255, size >> 8, 1]) + data
    out[0] = len(gl) + len(POSTS.get(t, []))
    return bytes(out), closedZ

# --- start grid from the finish line
def grid(Z):
    ys, xs = np.nonzero(Z == FIN)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    assert x1 - x0 < y1 - y0
    cy = (y0 + y1) / 2; dirn = -1 if cy < 96 else 1
    ang = 64 if dirn < 0 else 192
    lx = (x0 + x1) / 2; w = y1 - y0
    return [(round(lx - dirn * back), round(y0 + w * lane), ang) for back, lane in [(14, .3), (14, .7), (34, .3), (34, .7)]]

blob = bytearray(); info = []; closed = {}
for t in range(1, 9):
    bg = g['SSS Tk%d' % t][:24576 + 16]; mk = tobytes(masks[t])
    ent = {}
    gblob, closedZ = gate_blob(t, masks[t]); closed[t] = closedZ
    for key, data in (('bg', lz.compress(bg)), ('mask', lz.compress(mk)), ('cover', cover_blob(t)), ('gates', gblob)):
        o = 32768 + len(blob); ent[key] = (2 + o // 16384, o % 16384, len(data)); blob += data
    ent['grid'] = grid(masks[t]); info.append(ent)
open('tracks.bin', 'wb').write(blob)
with open('trackdata.inc', 'w') as f:
    f.write('; generated by prep3.py\ntrackptr:\n')
    for t in range(1, 9): f.write(f'        dw trk{t}\n')
    for t, e in enumerate(info, 1):
        f.write(f'trk{t}:\n')
        for key in ('bg', 'mask', 'cover', 'gates'):
            p, o, l = e[key]; f.write(f'        db {p}\n        dw {o},{l}\n')
        for (x, y, a) in e['grid']: f.write(f'        db {x},{y},{a}\n')
        for (col, cx, cy, nx, ny) in cpinfo[t]: f.write(f'        db {col},{cx},{cy},{nx & 255},{ny & 255}\n')
pickle.dump(info, open('trackinfo.pkl', 'wb'))
pickle.dump(closed, open('masks_closed.pkl', 'wb'))
print('gate blocks', [e['gates'][2] for e in info])
print('compressed track data', len(blob), 'covers', [e['cover'][2] for e in info])

# --- span-encoded car sprites: per (frame, shift): row count, then for each
#     non-empty row: screen offset from the box corner (2 bytes), count, bytes
spans = bytearray(); ptrs = []; maxbytes = 0
for f in range(32):
    for shift in (0, 1):
        ptrs.append(len(spans)); tot = 0; rows = []
        base = (f * 2 + shift) * 144
        for y in range(16):
            row = spr[base + y * 9: base + y * 9 + 9]
            used = [i for i, b in enumerate(row) if b != 0x22]
            if used:
                a_, b_ = used[0], used[-1] + 1
                off_ = y * 128 + a_
                rows.append(bytes([off_ & 255, off_ >> 8, b_ - a_]) + row[a_:b_]); tot += b_ - a_
        spans += bytes([len(rows)]) + b''.join(rows)
        maxbytes = max(maxbytes, tot)
open('carspans.bin', 'wb').write(spans)
with open('carspans.inc', 'w') as fo:
    fo.write(f'SAVEMAX  equ {maxbytes}\nsprptrs:\n')
    for i in range(0, 64, 8): fo.write('        dw ' + ','.join(f'carspans+{p}' for p in ptrs[i:i + 8]) + '\n')
print('span sprites', len(spans), 'bytes, most bytes in one frame', maxbytes)

# --- hazard sprites: w (bytes), h, then per byte (keep-mask, data); even x only
def masked(tile):
    w = (len(tile[0]) + 1) // 2; out = bytearray([w, len(tile)])
    for row in tile:
        row = row + [TR] * (w * 2 - len(row))
        for i in range(w):
            a, b = row[2 * i], row[2 * i + 1]
            m = (0xF0 if a == TR else 0) | (0x0F if b == TR else 0)
            d = ((0 if a == TR else a) << 4) | (0 if b == TR else b)
            out += bytes([m, d])
    return bytes(out)
HZ = {}
with open('hazards.inc', 'w') as fo:
    fo.write('; generated by prep3.py: hazard sprites\n')
    for k, tl in HZ.items():
        b = masked(tl); fo.write(f'{k}:\n')
        for i in range(0, len(b), 16): fo.write('        db ' + ','.join(str(v) for v in b[i:i + 16]) + '\n')
print('hazard sprites', {k: (len(v[0]), len(v)) for k, v in HZ.items()})

# --- compiled tornado: per frame a draw routine (HL = screen top-left,
#     DE = save area) and an erase routine (HL = save area, DE = screen
#     top-left). It lives in the spare top 8K of each screen page (E000+).
TWORG = 0xE100
def tw_compile():
    lines = ['; generated by prep3.py: compiled tornado (runs at E000 in each screen page)', f'        org {TWORG}']
    lines.append('twdtab: dw ' + ','.join(f'twd{k}' for k in range(3)))
    lines.append('tw_etab: dw ' + ','.join(f'twe{k}' for k in range(3)))
    maxsave = 0
    for k in range(3):
        t = cell_tile(1, k); spans = []
        for y, row in enumerate(t):
            row = row + [TR] * (14 - len(row))
            used = [i for i in range(7) if not (row[2 * i] == TR and row[2 * i + 1] == TR)]
            if used: spans.append((y, used[0], used[-1], row))
        # draw
        lines.append(f'twd{k}:'); cur = 0; n = 0
        for (y, a, b, row) in spans:
            target = y * 128 + a
            if target != cur:
                lines.append(f'        ld bc,{target - cur}'); lines.append('        add hl,bc'); cur = target
            for i in range(a, b + 1):
                p, q = row[2 * i], row[2 * i + 1]
                lines += ['        ld a,(hl)', '        ld (de),a', '        inc de']; n += 1
                m = (0xF0 if p == TR else 0) | (0x0F if q == TR else 0)
                d = ((0 if p == TR else p) << 4) | (0 if q == TR else q)
                if m == 0: lines.append(f'        ld (hl),{d}')
                elif m == 0xFF: pass
                else: lines += [f'        and {m}', f'        or {d}', '        ld (hl),a']
                if i < b: lines.append('        inc l'); cur += 1
        lines.append('        ret'); maxsave = max(maxsave, n)
        # erase
        lines.append(f'twe{k}:'); cur = 0
        for (y, a, b, row) in spans:
            target = y * 128 + a
            if target != cur:
                lines += ['        ex de,hl', f'        ld bc,{target - cur}', '        add hl,bc', '        ex de,hl']
            lines += [f'        ld bc,{b - a + 1}', '        ldir']; cur = target + b - a + 1
        lines.append('        ret')
    lines.append('twcodeend:')
    open('twcode.asm', 'w').write('\n'.join(lines) + '\n')
    return maxsave
TWSAVE = tw_compile()
with open('hazards.inc', 'a') as fo: fo.write(f'TWSAVE equ {TWSAVE}\n')
print('tornado save bytes', TWSAVE)

def cell_box(r, c, bx0, by0, bw, bh):
    x0, y0 = c * 17 + 1, r * 17 + 1
    # (anything past the 16x16 cell is the sheet's grid line: transparent)
    return [[pix(S, x0 + bx0 + x, y0 + by0 + y) if bx0 + x < 16 and by0 + y < 16 else TR
             for x in range(bw)] for y in range(bh)]
def union_box(cells):
    xs = []; ys = []
    for (r, c) in cells:
        x0, y0 = c * 17 + 1, r * 17 + 1
        for y in range(16):
            for x in range(16):
                if pix(S, x0 + x, y0 + y) != TR: xs.append(x); ys.append(y)
    return min(xs), min(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
NPSLOTS = 10
# --- extra data kept in the spare top of the track picture page (E100+):
#     status bar glyphs, oil/mud/pickup sprites; then room for saved strips
BGX = 0xE100
bgx = bytearray(); lab = {}
def bput(name, data): lab[name] = BGX + len(bgx); bgx.extend(data)
for p_ in range(3):
    for d_ in range(10): bput(f'big{p_}_{d_}', BIGG[p_][d_])
for d_ in range(10): bput(f'small{d_}', SMALLG[d_])
sprs = [('SPR_OIL', cell_tile(2, 3)), ('SPR_MUD', cell_tile(2, 4)), ('SPR_SPAN', cell_tile(1, 5)),
        ('SPR_B100', cell_tile(1, 3)), ('SPR_B150', cell_tile(1, 4)),
        ('SPR_CONEY', cell_tile(1, 6)), ('SPR_CONER', cell_tile(2, 6)), ('SPR_WATER', cell_tile(2, 5))]
psave = 0
for n_, t_ in sprs:
    b_ = masked(t_); bput(n_, b_); psave = max(psave, b_[0] * b_[1])
# the starter's flag: centred on the windows of the building by the start line
from scipy import ndimage as _nd
def flag_box(t):
    Z = masks[t]; ys, xs = np.nonzero(Z == FIN); lx = (xs.min() + xs.max()) / 2; ty = ys.min()
    A = np.array([[pix(ORIGART[t], x, y) for x in range(256)] for y in range(192)])
    lab, n = _nd.label(A == 4); best = None
    for k in range(1, n + 1):
        yy, xx = np.nonzero(lab == k)
        if len(xx) < 30: continue
        cx, cy = (xx.min() + xx.max()) / 2, (yy.min() + yy.max()) / 2
        if cy > ty + 10 or abs(cx - lx) > 30: continue
        dd = abs(cx - lx) + abs(cy - ty) * 0.5
        if best is None or dd < best[0]: best = (dd, cx, cy)
    cx, cy = (best[1], best[2]) if best else (lx, max(4, ty - 6))
    col = min(120, max(0, int(cx - 8) // 2)); row = min(192 - 9, max(0, int(round(cy - 4.5))))
    return col, row
fx0, fy0, fw, fh = union_box([(rr, c) for rr in (0, 2) for c in range(7, 15)])
fw += fw % 2
assert fw <= 16 and fh <= 9, (fw, fh)
FBW, FBH = 8, 9
foff = []; fl = []
for rr in (0, 2):
    for k in range(8):
        box = cell_box(rr, 7 + k, fx0, fy0, fw, fh)
        cols = [x for x in range(fw) if any(r[x] != TR for r in box)]
        rws = [y for y in range(fh) if any(v != TR for v in box[y])]
        a = cols[0] & ~1; b = cols[-1] + 1; b += (b - a) % 2
        foff.append((a // 2, rws[0]))
        nm = f'flag{len(fl)}'; bput(nm, masked([row[a:b] for row in box[rws[0]:rws[-1] + 1]])); fl.append(nm)
# the user's markers: the top of the flag's pole (cell pixel 7,3) goes at the top of each red line
FLAGMARK = {1: (133, 15), 2: (178, 145), 3: (165, 8), 4: (107, 8), 5: (126, 7), 6: (56, 1), 7: (133, 138), 8: (101, 153)}
def flag_box(t):
    mx, my = FLAGMARK[t]
    left = mx - (7 - fx0)
    if left % 2: left += 1                      # (the line is 2 pixels wide)
    return left // 2, my - (3 - fy0)
fboxes = [flag_box(t) for t in range(1, 9)]
lab['clean'] = BGX + len(bgx)
for t, (c, r) in enumerate(fboxes, 1):
    bgx.extend(ORIGART[t][(r + y) * 128 + c + i] for y in range(FBH) for i in range(FBW))
static_len = len(bgx)
# runtime: per HUD cell a copy of the picture under it, then patch save areas
cells = []; addr = BGX + static_len
for p_ in range(3):
    x0 = PANX[p_]
    pc = [(x0 + x, DROW, 5, 11) for x in SCOREX] + [(x0 + COUNTX, CROW, 3, 6), (x0 + LAPX, DROW, 5, 11)]
    for (x, y, w, h) in pc:
        cells.append((x // 2, y, w, h, addr)); addr += w * h
psaveb = addr; addr += psave * NPSLOTS
assert addr < 0x10000, hex(addr)
open('bgx.bin', 'wb').write(bgx)
with open('bgx.inc', 'w') as fo:
    fo.write('; generated by prep3.py: data in the picture page\n')
    fo.write(f'BGX equ {BGX}\nBGXLEN equ {static_len}\nBIGG equ {lab["big0_0"]}\nBIGSZ equ {len(BIGG[0][0])}\nBIGSET equ {len(BIGG[0][0]) * 10}\n')
    fo.write(f'SMALLG equ {lab["small0"]}\nSMALLSZ equ {len(SMALLG[0])}\n')
    for n_, t_ in sprs: fo.write(f'{n_} equ {lab[n_]}\n')
    fo.write(f'PSAVE equ {psave}\nPSAVEB equ {psaveb}\n')
    fo.write('sprtab: dw SPR_OIL,SPR_MUD,SPR_SPAN,SPR_B100,SPR_B150,SPR_CONEY,SPR_CONER,SPR_WATER\n')
    fo.write('; status bar cells: byte column, row, width, rows, saved picture\nhudcells:\n')
    for (c, y, w, h, a) in cells: fo.write(f'        db {c},{y},{w},{h}\n        dw {a}\n')
    fo.write('hudpcar: db ' + ','.join(str(c) for c in PCAR) + '\n')
    fo.write(f'FBW equ {FBW}\nFBH equ {FBH}\nCLEANT equ {lab["clean"]}\n')
    fo.write('flagtab: dw ' + ','.join(str(lab[n]) for n in fl) + '\n')
    fo.write('flagoff: db ' + ','.join(f'{c},{y}' for (c, y) in foff) + '\n')
    fo.write('flagbox: db ' + ','.join(f'{c},{r}' for (c, r) in fboxes) + '\n')
    print('flag boxes', fboxes)
print('bgx static', static_len, 'ends', hex(addr), 'patch save', psave)

# --- data in the spare top of both screen pages (EC00+): flag and dust puff
#     sprites, then save areas for what's drawn over them
SCRX = 0xEC00
scrx = bytearray(); slab = {}; maxobj = 0
def sput(name, data):
    global maxobj
    slab[name] = SCRX + len(scrx); scrx.extend(data); maxobj = max(maxobj, data[0] * data[1])
pbox = []
for gi in range(6):
    cs = [(3, 3 * gi + k) for k in range(3)] if gi < 4 else ([(4, k) for k in range(3)] if gi == 4 else [(0, k) for k in range(6)])
    bx0, by0, bw, bh = union_box(cs); bw += bw % 2; pbox.append((bw, bh))
    for k in range(len(cs)): sput(f'pf{gi}_{k}', masked(cell_box(cs[k][0], cs[k][1], bx0, by0, bw, bh)))
    # (the explosion: three blasts, then three smoke puffs)
# the recovery helicopter (cars sheet, bottom row): per frame, per row:
# screen offset (2), count, then count x (keep-mask, ink)
CS = g['SSS Cars']; HW, HH = 24, 24
heli = []
for k in range(4):
    rows = []
    for y in range(HH):
        r = [pix(CS, 1 + 25 * k + x, 167 + y) for x in range(HW)]
        used = [i for i in range(HW // 2) if r[2 * i] != TR or r[2 * i + 1] != TR]
        if not used: continue
        a, b = used[0], used[-1] + 1; o = y * 128 + a; pairs = bytearray()
        for i in range(a, b):
            p_, q_ = r[2 * i], r[2 * i + 1]
            pairs += bytes([(0xF0 if p_ == TR else 0) | (0x0F if q_ == TR else 0), ((0 if p_ == TR else p_) << 4) | (0 if q_ == TR else q_)])
        rows.append(bytes([o & 255, o >> 8, b - a]) + pairs)
    blob_ = bytes([len(rows)]) + b''.join(rows); slab[f'heli{k}'] = SCRX + len(scrx); scrx.extend(blob_); heli.append(blob_)
hsave = max(sum(rw[2] for rw in [hb[1:]]) for hb in heli)
def _hsave(hb):
    n = hb[0]; i = 1; tot = 0
    for _ in range(n): c = hb[i + 2]; tot += c; i += 3 + 2 * c
    return tot
HSAVE = max(_hsave(hb) for hb in heli)
NOBJ = 4
osave = SCRX + len(scrx)
hsaveaddr = osave + NOBJ * maxobj
assert hsaveaddr + HSAVE < 0x10000, hex(hsaveaddr + HSAVE)
open('scrx.bin', 'wb').write(scrx)
with open('scrx.inc', 'w') as fo:
    fo.write('; generated by prep3.py: data in the screen pages\n')
    fo.write(f'SCRX equ {SCRX}\nSCRXLEN equ {len(scrx)}\nOSAVE equ {osave}\nOSAVESZ equ {maxobj}\nNOBJ equ {NOBJ}\n')
    fo.write(f'HSAVEA equ {hsaveaddr}\nHSAVE equ {HSAVE}\n')
    fo.write('helitab: dw ' + ','.join(str(slab[f'heli{k}']) for k in range(4)) + '\n')
    fo.write('pufftab: dw ' + ','.join(f'{slab[f"pf{g}_{k}"]}' for g in range(6) for k in range(6 if g == 5 else 3)) + '\n')
    fo.write('puffsize: db ' + ','.join(f'{w},{h}' for (w, h) in pbox) + '\n')
print('screen-page data', len(scrx), 'save from', hex(osave), 'obj max', maxobj, 'heli save', HSAVE, 'ends', hex(hsaveaddr + HSAVE))
