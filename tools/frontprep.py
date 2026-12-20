# Front end: the menu ('SSS Menu 1'), the player join screen (cars from
# 'SSS BigCrs' on the 'UpgrdsBg' checks) and the font they use, plus the
# 'PREPARE TO RACE' pieces for the join and track select screens.
# Exec'd from prep3.py after upgprep.py and selprep.py (needs U, UM, cut, L,
# masked_img, SW, SWB, SELP, _block, toarr, g).
import numpy as np
import lz

# --- the font: the outlined serif letters of the upgrade screen (12 rows),
#     the few it hasn't got drawn to match, digits from the status bar
FONT = {}
def _words(y, x0, x1, fill, word):
    ls = [l for l in cut(U, y, x0, x1, fill) if len(l) >= 4]
    assert len(ls) == len(word), (word, len(ls))
    for ch, l in zip(word, ls): FONT.setdefault(ch, l)
_words(45, 0, 127, 15, 'CHOOSEAN')
_words(45, 0, 255, 2, 'UPGRADE')
_words(45, 128, 255, 15, 'ITEM')
_words(73, 0, 127, 2, 'SUPER')
_words(73, 128, 255, 2, 'HIGHER')
_words(88, 0, 127, 2, 'TRACTION')
_words(134, 0, 127, 2, 'TURBO')
for k in ('Y', 'W', 'L'): FONT[k] = L[k]
def _outlined(art):
    """fill drawn as '#': add the black outline round it"""
    rows = [r.ljust(max(len(x) for x in art), '.') for x in [art] for r in x]
    h, w = len(rows), len(rows[0])
    F = np.zeros((h + 2, w + 2), bool)
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == '#': F[y + 1, x + 1] = True
    from scipy import ndimage as _nd
    O = _nd.binary_dilation(F, structure=np.ones((3, 3))) & ~F
    return [[(15 if F[y, x] else (0 if O[y, x] else None)) for x in range(w + 2)] for y in range(h + 2)]
_ART = {
 'F': ['########', '.##....#', '.##.....', '.##..#..', '.#####..', '.##..#..', '.##.....', '.##.....', '.##.....', '####....'],
 'K': ['####.###', '.##...#.', '.##..#..', '.##.#...', '.####...', '.##.##..', '.##..##.', '.##...##', '.##...##', '####.###'],
 'J': ['...#####', '.....##.', '.....##.', '.....##.', '.....##.', '.....##.', '.....##.', '##...##.', '##...##.', '.#####..'],
 'Q': ['.######.', '##....##', '##....##', '##....##', '##....##', '##....##', '##.##.##', '##..###.', '.######.', '......##'],
 'V': ['###..###', '.##...#.', '.##...#.', '.##...#.', '..##.#..', '..##.#..', '..##.#..', '...###..', '...##...', '...#....'],
 'X': ['###..###', '.##...#.', '..##.#..', '..##.#..', '...##...', '...##...', '..#.##..', '..#.##..', '.#...##.', '###..###'],
 'Z': ['########', '#....##.', '....##..', '...##...', '...##...', '..##....', '..##....', '.##.....', '##.....#', '########'],
 '/': ['......##', '......##', '.....##.', '....##..', '....##..', '...##...', '..##....', '..##....', '.##.....', '##......'],
 '-': ['........', '........', '........', '........', '.######.', '.######.', '........', '........', '........', '........'],
}
for k, art in _ART.items(): FONT[k] = _outlined(art)
# digits: the status bar's big digits (outline and fill), one row added
def _runs2(rows, x0, x1):
    used = [any(r[x] for r in rows) for x in range(x0, x1)]
    out = []; st = None
    for i, u in enumerate(used + [False]):
        if u and st is None: st = i
        if not u and st is not None: out.append((x0 + st, x0 + i)); st = None
    return out
_dcls = _classes(PDIG[0], 11)
_druns = _runs2(_dcls, 90, 256)
for d in range(10):
    a_, b_ = _druns[d]
    cls = [r[a_:b_] for r in _dcls]
    rows = [[(15 if v == 1 else (0 if v == 2 else None)) for v in r] for r in cls]
    while rows and all(v is None for v in [r[-1] for r in rows]): rows = [r[:-1] for r in rows]
    FONT[str(d)] = [[None] * len(rows[0])] + rows    # (sitting on the letters' line)
for k in list(FONT):
    assert len(FONT[k]) == 12, (k, len(FONT[k]))
missing = [c for c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789' if c not in FONT]
assert not missing, missing

def text_rows(s, fill=6, numfill=None):
    """a line of text (12 rows): letters joined outline to outline"""
    rows = [[] for _ in range(12)]
    for ch in s:
        if ch == ' ':
            for r in rows: r.extend([None] * 6)
            continue
        f = numfill if (numfill is not None and ch.isdigit()) else fill
        for y in range(12):
            rows[y].extend([(f if v == 15 else v) for v in FONT[ch][y]])
    return rows
def paint(img, rows, x0, y0):
    for y, r in enumerate(rows):
        for x, v in enumerate(r):
            if v is not None:
                b = (y0 + y) * 128 + (x0 + x) // 2
                img[b] = (img[b] & 0x0F) | (v << 4) if (x0 + x) % 2 == 0 else (img[b] & 0xF0) | v

# --- the menu: options centred in the lower blue part
# (the 'NewMenu' picture, graphics disk of 3 Nov)
MENUP = bytearray(files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/ea8be73c-Sam_Super_Sprint_Graphics.mgt')['NewMenu'][:24592])
MWHITE, MYELLOW, MBLUE = 6, 15, 2
MTOP, MGAP = 111, 14      # (the options are drawn by the menu itself)
for o in ['1 DEFINE PLAYER 1 KEYS', 'LIGHTNING STUDIOS 2026']:
    assert len(text_rows(o)[0]) <= 222, o
open('menupic.lz', 'wb').write(lz.compress(bytes(MENUP)))
# font glyphs for the overlay (white; even widths so they can go at any
# byte column)
GLYPHS = {}
for ch in FONT:
    r = [[(MWHITE if v == 15 else v) for v in row] for row in FONT[ch]]
    if len(r[0]) % 2: r = [row + [None] for row in r]
    GLYPHS[ch] = masked_img(r)
# yellow digits too, as 'a'-'j' (for the option numbers)
for d in range(10):
    r = [[(MYELLOW if v == 15 else v) for v in row] for row in FONT[str(d)]]
    if len(r[0]) % 2: r = [row + [None] for row in r]
    GLYPHS['abcdefghij'[d]] = masked_img(r)
with open('font.inc', 'w') as fo:
    fo.write('; generated by prep3.py (frontprep.py): the menu font, 12 rows\n')
    chars = sorted(GLYPHS)
    fo.write('fontchars: db "' + ''.join(chars) + '",0\n')
    fo.write('fontptrs: dw ' + ','.join(f'fg{i}' for i in range(len(chars))) + '\n')
    for i, ch in enumerate(chars):
        d = GLYPHS[ch]
        fo.write(f'fg{i}:\n')
        for j in range(0, len(d), 32): fo.write('        db ' + ','.join(str(v) for v in d[j:j + 32]) + '\n')
    fo.write(f'MBLUE equ {MBLUE * 17}\nMTOP equ {MTOP}\nMGAP equ {MGAP}\n')
print('menu font', len(GLYPHS), 'glyphs', sum(len(v) for v in GLYPHS.values()), 'bytes; menu picture packed', len(lz.compress(bytes(MENUP))))

# --- the join screen: checks in the cars' palette, the three cars, each
#     player's 'PRESS ACCELERATE TO PLAY'
JP = bytearray(g['SSS BigCrs'][:24592])
_ub = toarr(g['UpgrdsBg']); _bc = toarr(g['SSS BigCrs'])
_cm = {12: 1, 9: 3}
JUP = 13                    # (the checks sit 13 pixels higher than on the
for y in range(192):        #  sheet; below them it's plain to the bottom)
    sy = min(y + JUP, 191)
    for x in range(0, 256, 2):
        JP[y * 128 + x // 2] = (_cm[int(_ub[sy, x])] << 4) | _cm[int(_ub[sy, x + 1])]
_bgc = _bc[0, 0]
CARBOX = {1: (2, 3, 97, 38), 0: (2, 41, 97, 76), 2: (2, 80, 97, 115)}      # sheet: red, blue, yellow
CARAT = {0: (6, 64), 1: (152, 64), 2: (80, 124)}
for c, (x0, y0, x1, y1) in CARBOX.items():
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            v = int(_bc[y, x])
            if v != _bgc:
                X, Y = CARAT[c][0] + x - x0, CARAT[c][1] + y - y0
                b = Y * 128 + X // 2
                JP[b] = (JP[b] & 0x0F) | (v << 4) if X % 2 == 0 else (JP[b] & 0xF0) | v
_bcp = [_sam_rgb(v) for v in g['SSS BigCrs'][24576:24592]]
_swp = [_sam_rgb(v) for v in g['SSS TkSels'][24576:24592]]
JMAP = {i: min(range(16), key=lambda j: sum((a - b) ** 2 for a, b in zip(_swp[i], _bcp[j]))) for i in range(16)}
_PRESS = {1: (4, 106, 59, 128), 0: (4, 136, 59, 158), 2: (4, 164, 59, 186)}   # sheet blocks
_PREP = {1: ((68, 105, 134, 115), (69, 120, 133, 130)), 0: ((68, 134, 134, 144), (69, 149, 133, 159)),
         2: ((68, 163, 134, 173), (69, 178, 133, 188))}
JTEXT = {0: (26, 30), 1: (172, 30), 2: (102, 98)}       # where each player's words go
def _paint_block(img, blk, X0, Y0, cmap):
    x0, y0, x1, y1 = blk
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            v = SW[y, x]
            if v != SWB: paint(img, [[cmap[int(v)]]], X0 + x - x0, Y0 + y - y0)
for c in range(3):
    _paint_block(JP, _PRESS[c], JTEXT[c][0], JTEXT[c][1], JMAP)
open('joinpic.lz', 'wb').write(lz.compress(bytes(JP)))
# the 'joined' version of each player's words: the rectangle as it should
# end up (checks + 'PREPARE TO RACE'), drawn straight over
JPLAIN = bytearray(JP)           # (checks and cars, no words)
for y in range(192):
    for x in range(0, 256, 2):
        if any(JTEXT[c][1] <= y <= JTEXT[c][1] + 23 and JTEXT[c][0] - 8 <= x <= JTEXT[c][0] + 64 for c in range(3)):
            sy = min(y + JUP, 191)
            JPLAIN[y * 128 + x // 2] = (_cm[int(_ub[sy, x])] << 4) | _cm[int(_ub[sy, x + 1])]
def rect_after(base_plain, base_now, c, X0, Y0, cmap):
    """bytes of the box round player c's words, with 'PREPARE / TO RACE'"""
    img = bytearray(base_now)
    bx0 = (X0 - 6) // 2; bx1 = (X0 + 62) // 2; ry0 = Y0; ry1 = Y0 + 23
    for y in range(ry0, ry1 + 1):
        for b in range(bx0, bx1 + 1):
            img[y * 128 + b] = base_plain[y * 128 + b]
    (p, t) = _PREP[c]
    pw = p[2] - p[0] + 1; tw = t[2] - t[0] + 1
    cx = X0 + 28
    _paint_block(img, p, (cx - pw // 2) & ~1, Y0, cmap)
    _paint_block(img, t, (cx - tw // 2) & ~1, Y0 + 13, cmap)
    data = bytes(img[y * 128 + b] for y in range(ry0, ry1 + 1) for b in range(bx0, bx1 + 1))
    return (bx0, ry0, bx1 - bx0 + 1, ry1 - ry0 + 1, data)
JRECT = [rect_after(JPLAIN, JP, c, JTEXT[c][0], JTEXT[c][1], JMAP) for c in range(3)]
# and on the track select screen (black behind the words)
SPLAIN = bytearray(g['SSS Sel Tk'][:24592])
SRECT = [rect_after(SPLAIN, SELP, c, {0: 16, 1: 98, 2: 180}[c], 4, {i: i for i in range(16)}) for c in range(3)]
for nm, R in (('jrect', JRECT), ('srect', SRECT)):
  with open(nm + '.inc', 'w') as fo:
    fo.write('; generated by prep3.py (frontprep.py): PREPARE TO RACE boxes\n')
    if True:
        fo.write(f'{nm}: dw ' + ','.join(f'{nm}{c}' for c in range(3)) + '\n')
        for c, (bx, ry, w, h, data) in enumerate(R):
            fo.write(f'{nm}{c}: db {bx},{ry},{w},{h}\n')
            for i in range(0, len(data), 32): fo.write('        db ' + ','.join(str(v) for v in data[i:i + 32]) + '\n')
print('join picture packed', len(lz.compress(bytes(JP))), 'prepare boxes', sum(len(r[4]) for r in JRECT + SRECT))
