# Results screen ('SSS Winner' from the graphics disk), exec'd from prep3.py
# after hudprep.py (needs g, pix, toarr, WS, WSBG, bake_hud, glyph_bytes,
# BIGW, SMALLW).
#
# winner.bin: the picture (+ palette) with the status bar labels baked in.
#   It's kept untouched in its own page pair and copied out for each race.
# resx.bin:   everything drawn over it, loaded at RESX (E100) in the page pair
#   the results are drawn in: status bar digits, the black digits for times
#   and points, and the colour changes for the three cars on the podium.
import numpy as np
from scipy import ndimage

# ('WinEmpty' from the graphics disk of 5 Nov, updated: the same picture with the
#  mechanic's corner and the crowd's flag wavers cleared)
_WD = files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/195e02b6-Sam_Super_Sprint_Graphics.mgt')
WIN = bytearray(_WD['WinEmpty'][:24592])
assert bytes(WIN[24576:24592]) == bytes(g['SSS Win Sp'][24576:24592])   # same palette
bake_hud(WIN, {i: i for i in range(16)}, -1, 1)   # (1 left, 1 down)
open('winner.bin', 'wb').write(WIN)
WB = toarr(bytes(WIN))

# --- the cars on the sheet: big ones (first place) and the two side views
_lab, _n = ndimage.label(WS != WSBG, structure=np.ones((3, 3)))
_objs = ndimage.find_objects(_lab)
def _spr(i):
    s = _objs[i - 1]; return WS[s], (_lab[s] == i)
def _find(box):                       # component whose bounding box starts here
    for i, s in enumerate(_objs, 1):
        if (s[1].start, s[0].start) == box: return i
    raise KeyError(box)
# sheet order of each set is red, blue, yellow, drone; cars are blue, red, yellow, drone
_SETS = [[(2, 65), (2, 92), (2, 119), (2, 146)],          # big, first place
         [(116, 65), (116, 80), (116, 95), (116, 110)],   # facing right, second
         [(116, 127), (116, 141), (116, 155), (116, 169)]]  # facing left, third
SLOTS = []
for st in _SETS:
    ids = [_find(b) for b in st]
    ids = [ids[1], ids[0], ids[2], ids[3]]                 # -> car order
    # where the picture already has one of them
    best = None
    for k, i in enumerate(ids):
        a, m = _spr(i); h, w = a.shape
        for y in range(24, 192 - h):
            for x in range(0, 256 - w):
                if ((WB[y:y + h, x:x + w] == a) | ~m).all():
                    best = (k, x, y); break
            if best: break
        if best: break
    SLOTS.append((ids, best))
print('podium cars', [(s[1]) for s in SLOTS])

def _recolour(ids, base):
    """Pixels to change (union over the colours) and per car a nibble map
    plus exceptions."""
    kb, x0, y0 = base
    pos = set()
    for i in ids:
        a, m = _spr(i); h, w = a.shape
        for y in range(h):
            for x in range(w):
                if m[y, x] and WB[y0 + y, x0 + x] != a[y, x]: pos.add((x0 + x, y0 + y))
    # the picture's car can have a little of its colour just outside the
    # sheet's piece (a line along the top of the third place car): those
    # pixels change with the rest
    ab, mb = _spr(ids[kb]); h, w = ab.shape
    keyc = set(int(WB[Y, X]) for (X, Y) in pos)
    extra = set()
    if y0 > 60:                       # (not the big car: crowd around it)
        for y in range(-2, h + 2):
            for x in range(-2, w + 2):
                X, Y = x0 + x, y0 + y
                inside = 0 <= y < h and 0 <= x < w and mb[y, x]
                if inside or int(WB[Y, X]) not in keyc: continue
                near = any(0 <= y + dy < h and 0 <= x + dx < w and mb[y + dy, x + dx]
                           for dy in (-1, 0, 1) for dx in (-1, 0, 1))
                if near: extra.add((X, Y))
    print('podium extra pixels', sorted(extra))
    def tg(a, m, X, Y):
        if (X, Y) in extra: return None
        return a[Y - y0, X - x0] if m[Y - y0, X - x0] else WB[Y, X]
    out = []
    for k, i in enumerate(ids):
        if k == kb: out.append(None); continue
        a, m = _spr(i); f = {}
        for (X, Y) in pos:
            f.setdefault(int(WB[Y, X]), []).append(int(tg(a, m, X, Y)))
        mp = list(range(16))
        for s_, ts in f.items(): mp[s_] = max(set(ts), key=ts.count)
        exc = []
        for (X, Y) in sorted(pos):
            tgt = tg(a, m, X, Y)
            if tgt is not None and mp[WB[Y, X]] != tgt: exc.append((X, Y, int(tgt)))
        out.append((mp, exc))
    pos |= extra
    # spans: rows of bytes, one flag byte each (bit 1: left pixel, bit 0: right)
    rows = {}
    for (X, Y) in pos: rows.setdefault(Y, set()).add(X)
    spans = bytearray()
    for Y in sorted(rows):
        xs = sorted(rows[Y]); b0, b1 = xs[0] // 2, xs[-1] // 2
        o = 0x8000 + Y * 128 + b0
        spans += bytes([o & 255, o >> 8, b1 - b0 + 1])
        spans += bytes((2 if 2 * b in rows[Y] else 0) | (1 if 2 * b + 1 in rows[Y] else 0) for b in range(b0, b1 + 1))
    spans += bytes(2)                 # (end: a row is never at 00xx)
    return spans, out

# black digits (5 rows) from the sheet, plus a decimal point
_cols = [x for x in range(0, 70) if any(WS[y, x] == 0 for y in range(56, 61))]
_runs = []; _st = None
for x in range(0, 71):
    on = x in _cols
    if on and _st is None: _st = x
    if not on and _st is not None: _runs.append((_st, x)); _st = None
assert len(_runs) == 10, _runs
def _dglyph(x0, x1, cw):
    rows = [[1 if WS[y, x] == 0 else 0 for x in range(x0, x1)] + [0] * (cw - (x1 - x0)) for y in range(56, 61)]
    return rows
DIGW = 6
RDIG = [glyph_bytes([[2 if v else 0 for v in r] for r in _dglyph(a, b, DIGW)], 0) for (a, b) in _runs]
RDOT = glyph_bytes([[0, 0, 0, 0]] * 3 + [[0, 2, 2, 0]] * 2, 0)

# --- where the numbers go, from the SEC labels on the picture
_T = (WB[75:79, 148:157] == 0)
SECS = []
for y in range(24, 188):
    for x in range(0, 247):
        if ((WB[y:y + 4, x:x + 9] == 0) == _T).all(): SECS.append((x, y))
SECS.sort(key=lambda p: (p[1], p[0]))
# first: (148,75/83); second (82,130/138); third (212,130/138); fourth (78,172/180)
_secs = {p: [] for p in range(4)}
for (x, y) in SECS:
    p = 0 if y < 100 else (3 if y > 160 else (1 if x < 128 else 2))
    _secs[p].append((x, y))
PLACES = []
PTRIGHT = [184, 116, 246, 114]         # points: right-hand pixel (even)
for p in range(4):
    (sx, sy), (_, sy2) = sorted(_secs[p], key=lambda q: q[1])
    tr = sx - 2 - (sx % 2)             # times end just short of SEC
    PLACES.append((sy - 8, PTRIGHT[p], sy, sy2, tr))
print('results layout', PLACES)

# --- resx.bin
RESX = 0xE100
resx = bytearray(); rlab = {}
def rput(name, data):
    rlab[name] = RESX + len(resx); resx.extend(data)
for p_ in range(3):
    for d_ in range(10): rput(f'big{p_}_{d_}', BIGW[p_][d_])
for d_ in range(10): rput(f'small{d_}', SMALLW[d_])
for d_ in range(10): rput(f'dig{d_}', RDIG[d_])
rput('dot', RDOT)
for s_, (ids, base) in enumerate(SLOTS):
    spans, maps = _recolour(ids, base)
    rput(f'span{s_}', spans)
    for k, mm in enumerate(maps):
        if mm is None: continue
        mp, exc = mm
        d = bytearray(bytes(mp)) + bytes([len(exc)])
        for (X, Y, v) in exc:
            o = 0x8000 + Y * 128 + X // 2
            d += bytes([o & 255, o >> 8, (0x10 if X % 2 == 0 else 0) | v])
        rput(f'map{s_}_{k}', d)
assert RESX + len(resx) <= 0x10000, hex(RESX + len(resx))
open('resx.bin', 'wb').write(resx)
with open('resx.inc', 'w') as fo:
    fo.write('; generated by prep3.py (resprep.py): results screen data\n')
    fo.write(f'RESX equ {RESX}\nRESXLEN equ {len(resx)}\n')
    fo.write(f'RBIG equ {rlab["big0_0"]}\nRSMALL equ {rlab["small0"]}\nRDIG equ {rlab["dig0"]}\nRDOT equ {rlab["dot"]}\n')
    fo.write(f'RDIGSZ equ {len(RDIG[0])}\n')
    assert all(len(x) == len(RDIG[0]) for x in RDIG)
    fo.write('; per podium place: spans, then a map per car (0: already that colour)\n')
    fo.write('rspans: dw ' + ','.join(str(rlab[f'span{s}']) for s in range(3)) + '\n')
    fo.write('rmaps:  dw ' + ','.join(str(rlab.get(f'map{s}_{k}', 0)) for s in range(3) for k in range(4)) + '\n')
    fo.write('; per place: title row, points right pixel, average row, best row, times right pixel\n')
    fo.write('rplaces: db ' + ','.join(str(v) for pl in PLACES for v in pl) + '\n')
print('results data', len(resx), 'bytes, ends', hex(RESX + len(resx)))

# --- the mechanic in the bottom corner, animated (16 frames of 48x32 drawn by
#     the user on 'Mechanic', graphics disk of 2 Nov). They go at x 155, so
#     each is kept as a 25-byte wide box from x 154; stored as frame 0 whole,
#     then each frame's changes from the one before (the last back to 0).
_MD = files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/b45944ff-Sam_Super_Sprint_Graphics.mgt')
_MM = toarr(_MD['Mechanic'])
MX0, MY0, MBX, MBW = 155, 144, 77, 25
_mf = []
MN = 17
for k in range(MN):
    # (frame rows start at 1, 34, 66, 99, 132 on the sheet; the second row is only
    #  31 high, so its missing bottom line - the same in every frame - comes
    #  from frame 0)
    fx, fy = 1 + 49 * (k % 4), (1, 34, 66, 99, 132)[k // 4]
    fr = _MM[fy:fy + 32, fx:fx + 48].copy()
    if k // 4 == 1: fr[31] = _MM[32, 1:49]
    img = WB.copy(); img[MY0:MY0 + 32, MX0:MX0 + 48] = fr
    _mf.append([[(int(img[MY0 + y, 2 * (MBX + i)]) << 4) | int(img[MY0 + y, 2 * (MBX + i) + 1]) for i in range(MBW)] for y in range(32)])
def _mdelta(a, b):
    out = bytearray()
    for y in range(32):
        xs = [i for i in range(MBW) if a[y][i] != b[y][i]]
        if not xs: continue
        runs = []; st = pv = xs[0]
        for x in xs[1:]:
            if x > pv + 3: runs.append((st, pv)); st = x
            pv = x
        runs.append((st, pv))
        for (s0, s1) in runs:
            o = 0x8000 + (MY0 + y) * 128 + MBX + s0
            out += bytes([o & 255, o >> 8, s1 - s0 + 1]) + bytes(b[y][s0:s1 + 1])
    return out + bytes(2)
with open('mech.inc', 'w') as fo:
    fo.write('; generated by prep3.py (resprep.py): the mechanic\n')
    fo.write(f'MECHADDR equ {0x8000 + MY0 * 128 + MBX}\nMECHW equ {MBW}\n')
    fo.write('mechfull:\n')
    flat = bytes(v for r in _mf[0] for v in r)
    for i in range(0, len(flat), 32): fo.write('        db ' + ','.join(str(v) for v in flat[i:i + 32]) + '\n')
    fo.write(f'MECHN equ {MN}\n')
    fo.write('mechdel: dw ' + ','.join(f'md{k}' for k in range(MN)) + '\n')
    # frames each picture stays up: frame 1 four seconds, 2-12 slow, 13-17
    # twice as fast
    fo.write('mechrate: db ' + ','.join('200' if k == 0 else '12' if k < 12 else '6' for k in range(MN)) + '\n')
    tot = 0
    for k in range(MN):
        dd = _mdelta(_mf[k - 1], _mf[k]); tot += len(dd)
        fo.write(f'md{k}:\n')
        for i in range(0, len(dd), 32): fo.write('        db ' + ','.join(str(v) for v in dd[i:i + 32]) + '\n')
print('mechanic frames', tot + len(flat), 'bytes')

# --- flags waving in the crowd ('Win Flag': 10 frames in 17-pixel cells,
#     transparent colour 2). The user's spots are the bottom left of the cell
#     in SAM BASIC terms (y counted up from the bottom).
_FL = toarr(_WD['Win Flag'])
FLSPOTS = [(37, 146), (210, 132), (12, 125), (218, 153), (198, 139), (46, 125), (231, 125), (15, 153)]
# (left upper moved 6 left, right upper 4 right, right lower 4 left; the
#  last one added on the right's bottom row, then 4 left)
FLPHASE = [0, 3, 6, 1, 8, 4, 2, 7]
_flf = []
for k in range(10):
    c = _FL[0:16, 18 * k:18 * k + 17]
    _flf.append([(x, y, int(c[y, x])) for y in range(16) for x in range(17) if c[y, x] != 2])
_c0 = min(p[0] for f in _flf for p in f); _c1 = max(p[0] for f in _flf for p in f)
_r0 = min(p[1] for f in _flf for p in f); _r1 = max(p[1] for f in _flf for p in f)
FLH = _r1 - _r0 + 1
FLW = max((x + _c1) // 2 - (x + _c0) // 2 + 1 for x, _ in FLSPOTS)
with open('flags.inc', 'w') as fo:
    fo.write('; generated by resprep.py: the waving flags in the crowd\n')
    fo.write(f'FLAGN equ {len(FLSPOTS)}\nFLW equ {FLW}\nFLH equ {FLH}\n')
    fo.write('flpos:\n')
    for x, yb in FLSPOTS:
        ytop = (191 - yb) - 15
        addr = 0x8000 + (ytop + _r0) * 128 + (x + _c0) // 2
        fo.write(f'        dw {addr}\n        db {x},{ytop}\n')
    fo.write('flphase: db ' + ','.join(map(str, FLPHASE)) + '\n')
    fo.write('flfr:   dw ' + ','.join(f'flf{k}' for k in range(10)) + '\n')
    for k, f in enumerate(_flf):
        fo.write(f'flf{k}:   db {len(f)}\n')
        for i in range(0, len(f), 8):
            fo.write('        db ' + ','.join(f'{x},{y},{v}' for x, y, v in f[i:i + 8]) + '\n')
print('crowd flags', len(FLSPOTS), 'box', FLW, 'x', FLH, 'pixels per frame', [len(f) for f in _flf])
