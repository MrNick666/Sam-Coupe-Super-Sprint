# Status bar, from the user's sprite screen 'SSS Win Sp' on the graphics disk
# (labels, LAP, big digits per colour, spanner icon and small digits), laid
# out like the upgrade-screen mockup. Exec'd from prep3.py (needs g, pix).
import numpy as np
_ws = g['SSS Win Sp']
WS = np.array([[pix(_ws, x, y) for x in range(256)] for y in range(192)])
WSBG = WS[0, 0]
def _sam_rgb(c):
    r = ((c >> 1) & 1) * 2 + ((c >> 5) & 1) * 4 + ((c >> 3) & 1)
    gg = ((c >> 2) & 1) * 2 + ((c >> 6) & 1) * 4 + ((c >> 3) & 1)
    b = (c & 1) * 2 + ((c >> 4) & 1) * 4 + ((c >> 3) & 1)
    return (r, gg, b)
_trk = [_sam_rgb(c) for c in g['SSS Tk1'][24576:24592]]
_wsp = [_sam_rgb(c) for c in _ws[24576:24592]]
# sheet colour -> track palette index (all tracks share these colours)
WMAP = {i: min(range(16), key=lambda j: sum((a - b) ** 2 for a, b in zip(_wsp[i], _trk[j]))) for i in range(16)}

# panels left to right: blue (player 1), red (player 2), yellow (player 3)
PANX = [0, 86, 172]
PCAR = [0, 1, 2]                            # car record per panel
PLAB = [14, 4, 24]                          # label row on the sheet (blue, red, yellow)
PDIG = [19, 4, 34]                          # big digit rows on the sheet
LABROW = 1                                  # race-screen rows: labels 1-6
SCOREX = [4, 14, 24, 34, 44]                # digit cells (panel-relative x, even)
DROW = 9                                    # big digits rows 9-19
ICONX, ICONROW = 57, 9                      # spanner icon (rows 9-14)
COUNTX, CROW = 60, 15                       # small spanner count (rows 15-20)
LAPX = 72

def bake_hud(img, cmap=None, dx=0, dy=0):
    """img: bytearray of a picture; draw labels, LAP and spanner icons.
    cmap: sheet colour -> picture palette index (default: the tracks').
    dx, dy: moved by this much (the results and upgrade screens)."""
    cmap = cmap or WMAP
    def put(x, y, v):
        b = y * 128 + x // 2
        img[b] = (img[b] & 0x0F) | (v << 4) if x % 2 == 0 else (img[b] & 0xF0) | v
    for p in range(3):
        x0, r0 = PANX[p], PLAB[p]
        for y in range(6):                           # car name and LAP
            for x in range(2, 84):
                v = WS[r0 + y, x]
                if v != WSBG: put(x0 + x + dx, LABROW + y + dy, cmap[v])
        for y in range(6):                           # spanner icon
            for x in range(12):
                v = WS[45 + y, 4 + x]
                if v != WSBG: put(x0 + ICONX + x + dx, ICONROW + y + dy, cmap[v])

def _runs(rows, x0, x1):
    used = [any(r[x] for r in rows) for x in range(x0, x1)]
    runs = []; st = None
    for i, u in enumerate(used + [False]):
        if u and st is None: st = i
        if not u and st is not None: runs.append((x0 + st, x0 + i)); st = None
    return runs
def _cells(rows, x0, x1, cw, shift=0):
    out = []
    for (a, b) in _runs(rows, x0, x1):
        w = b - a; off = (cw - 1 - w) // 2 + shift
        out.append([[0] * off + r[a:b] + [0] * (cw - off - w) for r in rows])
    return out
def _classes(y0, h):
    return [[0 if v == WSBG else (2 if v == 0 else 1) for v in WS[y]] for y in range(y0, y0 + h)]

def glyph_bytes(cls, colour):
    h, w = len(cls), len(cls[0]); out = bytearray([w // 2, h])
    for row in cls:
        for i in range(w // 2):
            a, b = row[2 * i], row[2 * i + 1]
            m = (0xF0 if a == 0 else 0) | (0x0F if b == 0 else 0)
            d = ((colour if a == 1 else 0) << 4) | (colour if b == 1 else 0)
            out += bytes([m, d])
    return bytes(out)

BIGG = []; BIGW = []                       # (BIGW: in the sheet's own palette)
for p in range(3):
    cs = _cells(_classes(PDIG[p], 11), 90, 256, 10)
    assert len(cs) >= 10, (p, len(cs))
    sc = [v for r in WS[PDIG[p]:PDIG[p] + 11, 90:200] for v in r if v not in (WSBG, 0)][0]
    col = WMAP[sc]
    BIGG.append([glyph_bytes(cs[d], col) for d in range(10)])
    BIGW.append([glyph_bytes(cs[d], sc) for d in range(10)])
_sc = _cells(_classes(45, 6), 17, 90, 6, 1)
assert len(_sc) >= 10, len(_sc)
SMALLG = [glyph_bytes(_sc[d], WMAP[0xf]) for d in range(10)]
SMALLW = [glyph_bytes(_sc[d], 0xf) for d in range(10)]
