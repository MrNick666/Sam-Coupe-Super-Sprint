# Upgrade screen ('SSS Upgrds', laid out like 'UpgrdMock'), exec'd from
# prep3.py after hudprep.py (needs g, files, pix, toarr, WS, WSBG, bake_hud).
#
# upg.bin:  the picture with the status bar labels baked in (kept untouched in
#           its own page pair, copied out each time the screen is shown)
# upgx.bin: things drawn over it, loaded at UPGX (E100) in the page pair the
#           screen is drawn in: car names, the steering wheel, the box
#           outlines (for the yellow highlight) and the level digits.
# The status bar digits are the race ones (same colour numbers).
import numpy as np
from scipy import ndimage

_mk = files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/7363de98-Sam_Super_Sprint_Mockups.mgt')
UPG = bytearray(g['SSS Upgrds'][:24592])
UM = toarr(_mk['UpgrdMock'])
_wsp = [_sam_rgb(c) for c in g['SSS Win Sp'][24576:24592]]
_upp = [_sam_rgb(c) for c in UPG[24576:24592]]
UMAP = {i: min(range(16), key=lambda j: sum((a - b) ** 2 for a, b in zip(_wsp[i], _upp[j]))) for i in range(16)}
# the status bar's two separators (x 86 and 172, top 24 rows) one pixel left
def _gp(x, y):
    b = UPG[y * 128 + x // 2]; return (b >> 4) if x % 2 == 0 else b & 15
def _sp(x, y, v):
    i = y * 128 + x // 2
    UPG[i] = (UPG[i] & 0x0F) | (v << 4) if x % 2 == 0 else (UPG[i] & 0xF0) | v
for _x in (86, 172):
    for _y in range(24):
        _sp(_x - 1, _y, _gp(_x, _y)); _sp(_x, _y, _gp(_x + 1, _y))
bake_hud(UPG, UMAP, -1, 1)   # (1 left, 1 down)
open('upg.bin', 'wb').write(UPG)
U = toarr(bytes(UPG))

def masked_img(rows):
    """rows of pixel values, None = transparent -> w,h,(keep,ink) pairs"""
    w = (len(rows[0]) + 1) // 2; out = bytearray([w, len(rows)])
    for r in rows:
        r = r + [None] * (w * 2 - len(r))
        for i in range(w):
            a, b = r[2 * i], r[2 * i + 1]
            out += bytes([(0xF0 if a is None else 0) | (0x0F if b is None else 0),
                          ((a or 0) << 4) | (b or 0)])
    return bytes(out)

# --- car names in the title font (12 rows): letters cut from the mockup's
#     'YELLOW CAR' and the picture's own words
def cut(arr, y0, x0, x1, fill):
    """letters (as lists of rows) between x0 and x1: outline + fill columns"""
    R = arr[y0:y0 + 12, x0:x1 + 1]
    kind = ['F' if (R[:, x] == fill).any() else ('o' if (R[:, x] == 0).any() else '.') for x in range(R.shape[1])]
    out = []; x = 0
    while x < len(kind):
        if kind[x] == 'o' and x + 1 < len(kind) and kind[x + 1] == 'F':
            e = x + 1
            while e < len(kind) and kind[e] == 'F': e += 1
            out.append([[(0 if v == 0 else (15 if v == fill else None)) for v in R[y, x:e + 1]] for y in range(12)])
            x = e
        x += 1
    return out
_t = cut(UM, 30, 72, 190, 15)                  # Y E L L O W C A R
assert len(_t) == 9, len(_t)
L = {'Y': _t[0], 'E': _t[1], 'L': _t[2], 'O': _t[4], 'W': _t[5], 'C': _t[6], 'A': _t[7], 'R': _t[8]}
_w = cut(U, 45, 8, 250, 2)                     # U P G R A D E (white)
L['U'], L['D'] = _w[0], _w[5]
_b = cut(U, 134, 6, 70, 2)                     # T U R B O (white, in a box)
L['B'] = _b[3]
for k in ('U', 'D', 'B'):
    L[k] = [[(15 if v == 2 else v) for v in r] for r in L[k]]
def word(s):
    rows = [[] for _ in range(12)]
    for ch in s:
        if ch == ' ':
            for r in rows: r.extend([None] * 6)
            continue
        for y in range(12): rows[y].extend(L[ch][y])
    return rows
NAMECOL = {0: 14, 1: 13, 2: 15}                # blue, red, yellow (colour numbers)
NAMES = []
for c, s in ((0, 'BLUE CAR'), (1, 'RED CAR'), (2, 'YELLOW CAR')):
    rows = word(s)
    rows = [[(NAMECOL[c] if v == 15 else v) for v in r] for r in rows]
    x0 = (128 - len(rows[0]) // 2) & ~1
    NAMES.append((x0 // 2, masked_img(rows)))
NAMEROW = 30

# --- the steering wheel, from the mockup: pointer up-left; drawn flipped for
#     the other boxes. Its box (even-aligned) is symmetric about the centre.
_D = (U != UM)
WX0, WY0, WW, WH = 108, 100, 40, 38
_wrows = [[(int(UM[y, x]) if _D[y, x] else None) for x in range(WX0, WX0 + WW)] for y in range(WY0, WY0 + WH)]
WHEEL = masked_img(_wrows)

# --- box outlines (white): the big white shapes, one per box
_lab, _n = ndimage.label(U == 2)
BOXES = []
for i, s in enumerate(ndimage.find_objects(_lab), 1):
    if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 800:
        BOXES.append((s[1].start, s[0].start, i))
BOXES.sort(key=lambda b: (b[1], b[0]))           # TL, TR, BL, BR
assert len(BOXES) == 4
# the mockup's highlight is exactly box 0's outline?
_hl = set(zip(*np.nonzero((U == 2) & (UM == 15))))
_b0 = set(zip(*np.nonzero(_lab == BOXES[0][2])))
print('highlight matches outline:', len(_hl & _b0), 'of', len(_b0), '(mockup', len(_hl), ')')

def spans_of(pix_set):
    """rows of runs: offset(2), count, then flag bytes (bit1 left, bit0 right)"""
    rows = {}
    for (y, x) in pix_set: rows.setdefault(y, set()).add(x)
    out = bytearray()
    for y in sorted(rows):
        bs = sorted(set(x // 2 for x in rows[y]))
        runs = []; st = bs[0]; pv = bs[0]
        for b in bs[1:]:
            if b > pv + 3: runs.append((st, pv)); st = b
            pv = b
        runs.append((st, pv))
        for (b0, b1) in runs:
            o = 0x8000 + y * 128 + b0
            out += bytes([o & 255, o >> 8, b1 - b0 + 1])
            out += bytes((2 if 2 * b in rows[y] else 0) | (1 if 2 * b + 1 in rows[y] else 0) for b in range(b0, b1 + 1))
    return out + bytes(2)

BOXSP = [spans_of(set(zip(*np.nonzero(_lab == b[2])))) for b in BOXES]
# order the boxes round the wheel: TL, TR, BR, BL (= items 0 traction,
# 1 top speed, 3 score, 2 acceleration)
# --- 'LEVEL 1 2 3 4 5': the digits in each of the three upgrade boxes
LEVSP = []
for bi in (0, 1, 2):                             # traction, top speed, turbo
    bx, by, _ = BOXES[bi]
    # the small white text row: rows with white pixels not on the outline,
    # 5 rows tall, below the big words
    cand = None
    def _txt(yy): return any(U[yy, x] == 2 and _lab[yy, x] != BOXES[bi][2] for x in range(bx, bx + 125))
    for y in range(by + 20, by + 56):
        if not _txt(y - 1) and all(_txt(yy) for yy in range(y, y + 5)) and not _txt(y + 5):
            cand = y; break
    assert cand, bi
    sl = (U[cand:cand + 5, :] == 2) & (_lab[cand:cand + 5, :] != BOXES[bi][2])
    cols = [x for x in range(bx, bx + 125) if sl[:, x].any()]
    runs = []; st = None; pv = None
    for x in cols:
        if st is None: st = x
        elif x > pv + 1: runs.append((st, pv)); st = x
        pv = x
    runs.append((st, pv))
    assert len(runs) == 10, (bi, runs)           # L E V E L 1 2 3 4 5
    for (a, b) in runs[5:]:
        LEVSP.append(spans_of({(cand + y, x) for y in range(5) for x in range(a, b + 1) if sl[y, x]}))
print('level digits at', [(b[0], b[1]) for b in BOXES])

# --- upgx.bin
UPGX = 0xE100
upgx = bytearray(); ulab = {}
def uput(name, data):
    ulab[name] = UPGX + len(upgx); upgx.extend(data)
uput('wheel', WHEEL)
uput('wsave', bytes(WW // 2 * WH))
for i in range(4): uput(f'box{i}', BOXSP[i])
for i in range(15): uput(f'lev{i}', LEVSP[i])
uput('csave', bytes(10 * 11))                    # under the countdown (2 digits)
assert UPGX + len(upgx) <= 0x10000, hex(UPGX + len(upgx))
open('upgx.bin', 'wb').write(upgx)
with open('upgx.inc', 'w') as fo:
    fo.write('; generated by prep3.py (upgprep.py): upgrade screen data\n')
    fo.write(f'UPGX equ {UPGX}\nUPGXLEN equ {len(upgx)}\n')
    fo.write(f'UNAMEROW equ {NAMEROW}\n')
    fo.write(f'UWHEEL equ {ulab["wheel"]}\nUWSAVE equ {ulab["wsave"]}\nUWCOL equ {WX0 // 2}\nUWROW equ {WY0}\nUWW equ {WW // 2}\nUWH equ {WH}\n')
    fo.write('uboxes: dw ' + ','.join(str(ulab[f'box{i}']) for i in range(4)) + '\n')
    fo.write('ulevs:  dw ' + ','.join(str(ulab[f'lev{i}']) for i in range(15)) + '\n')
    fo.write(f'UCSAVE equ {ulab["csave"]}\nUCCOL equ 59\nUCROW equ 179\n')
with open('upnames.inc', 'w') as fo:              # (in the overlay, in A/B)
    fo.write('; generated by prep3.py (upgprep.py): car names, title font\n')
    fo.write('unames: dw unm0,unm1,unm2\n')
    fo.write('ucols:  db ' + ','.join(str(NAMES[c][0]) for c in range(3)) + '\n')
    for c in range(3):
        d = NAMES[c][1]
        fo.write(f'unm{c}:\n')
        for i in range(0, len(d), 32): fo.write('        db ' + ','.join(str(v) for v in d[i:i + 32]) + '\n')
print('upgrade data', len(upgx), 'bytes, ends', hex(UPGX + len(upgx)))
