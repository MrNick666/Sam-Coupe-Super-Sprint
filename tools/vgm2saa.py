"""Convert the arcade YM2151 tunes (.vgz) to SAA1099 register streams for the
SAM, one frame (50Hz) at a time.

The YM2151 is simulated at the level of what can be heard: per channel the
pitch (key code, fraction, the loudest carrier's multiplier), whether it's
keyed on, and the loudness of its carrier operators (total level plus a
rough envelope: attack, first decay to the sustain level, second decay,
release). The SAA has 6 square-wave channels to the YM's 8, so each frame
the 6 loudest sounding channels get one (a channel keeps its SAA channel
while it stays among them). Played the same both sides.

Output stream, per frame: a byte n then n (register, value) pairs; n >= 0x80
means 'nothing for n-0x80 frames'; 0xFF 0xFF = end (go back to the loop
point). The frame at the loop point is a complete set of registers.
"""
import gzip, struct, math, sys

CLOCK = 3579545
SAACLK = 8000000
NOTEOFS = {0: 0, 1: 1, 2: 2, 4: 3, 5: 4, 6: 5, 8: 6, 9: 7, 10: 8, 12: 9, 13: 10, 14: 11}
CARRIERS = {0: [3], 1: [3], 2: [3], 3: [3], 4: [1, 3], 5: [2, 1, 3], 6: [2, 1, 3], 7: [0, 2, 1, 3]}
# operator order in the registers: M1 C1 M2 C2? (YM2151: slots 0-7 M1,
# 8-15 M2, 16-23 C1, 24-31 C2). Indices here: 0 M1, 1 C1, 2 M2, 3 C2 ->
# register slot block:
OPBLOCK = {0: 0, 2: 1, 1: 2, 3: 3}       # op -> which 8-register block
# key-on bits (reg 8): bit3 M1, bit4 C1, bit5 M2, bit6 C2
KEYBIT = {0: 3, 1: 4, 2: 5, 3: 6}

def decay_time(eff):      # seconds for 96dB
    return 124.0 * 2 ** (-(eff - 4) / 4)
def attack_time(eff):
    return 8.97 * 2 ** (-(eff - 4) / 4)

class Op:
    def __init__(s): s.phase = 'off'; s.db = 96.0

def convert(path, fps=50, gain=1.6):
    d = gzip.open(path).read()
    off = 0x34 + struct.unpack('<I', d[0x34:0x38])[0]
    loopoff = struct.unpack('<I', d[0x1c:0x20])[0]
    loopabs = (0x1c + loopoff) if loopoff else None
    R = [0] * 256
    ops = [[Op() for _ in range(4)] for _ in range(8)]
    spf = 44100 / fps
    frames = []; loopframe = 0
    t = 0.0; nextf = 0.0; i = off
    def kc5(ch):
        kc = R[0x28 + ch]; return ((kc >> 4) & 7) * 4 + ((kc & 15) >> 2)
    def eff(rate, ch, op):
        if rate == 0: return 0
        ks = R[0x80 + OPBLOCK[op] * 8 + ch] >> 6
        return min(63, 2 * rate + (kc5(ch) >> (3 - ks)))
    def step_env(dt):
        for ch in range(8):
            for op in range(4):
                o = ops[ch][op]; b = OPBLOCK[op] * 8 + ch
                if o.phase == 'att':
                    e = eff(R[0x80 + b] & 31, ch, op)
                    if e >= 62: o.db = 0
                    elif e > 0: o.db -= 96 * dt / attack_time(e)
                    if o.db <= 0: o.db = 0; o.phase = 'd1'
                elif o.phase == 'd1':
                    e = eff(R[0xA0 + b] & 31, ch, op)
                    sl = (R[0xE0 + b] >> 4) * 3.0
                    if (R[0xE0 + b] >> 4) == 15: sl = 96
                    if e > 0: o.db += 96 * dt / decay_time(e)
                    if o.db >= sl: o.db = sl; o.phase = 'd2'
                elif o.phase == 'd2':
                    e = eff(R[0xC0 + b] & 31, ch, op)
                    if e > 0: o.db = min(96, o.db + 96 * dt / decay_time(e))
                elif o.phase == 'rel':
                    e = eff((R[0xE0 + b] & 15) * 2 + 1, ch, op)
                    o.db = min(96, o.db + 96 * dt / decay_time(e))
                    if o.db >= 96: o.phase = 'off'
    def sample():
        st = []
        for ch in range(8):
            con = R[0x20 + ch] & 7
            best = None
            for op in CARRIERS[con]:
                o = ops[ch][op]; b = OPBLOCK[op] * 8 + ch
                if o.phase == 'off': continue
                db = (R[0x60 + b] & 127) * 0.75 + o.db
                if best is None or db < best[0]: best = (db, op)
            if best is None: st.append(None); continue
            db, op = best
            kc = R[0x28 + ch]; oc = (kc >> 4) & 7; nt = kc & 15
            if nt not in NOTEOFS: nt = {3: 2, 7: 6, 11: 10, 15: 14}[nt]
            semis = (oc - 4) * 12 + NOTEOFS[nt] - 8 + (R[0x30 + ch] >> 2) / 64
            f = 440.0 * 2 ** (semis / 12) * CLOCK / 3579545
            mul = R[0x40 + OPBLOCK[op] * 8 + ch] & 15
            f *= (mul if mul else 0.5)
            amp = 10 ** (-db / 20) * gain
            lvl = int(round(15 * min(1.0, amp) ** 0.7))   # (a little evened out)
            pan = R[0x20 + ch] >> 6          # bit 0 left, bit 1 right
            if lvl <= 0 or pan == 0: st.append(None); continue
            st.append((min(15, lvl), f, pan, ch))
        return st
    while i < len(d):
        if loopabs is not None and i == loopabs: loopframe = len(frames) + (1 if t > nextf else 0)
        c = d[i]
        wait = 0
        if c == 0x66: break
        elif c == 0x54:
            r, v = d[i + 1], d[i + 2]; i += 3
            if r == 8:
                ch = v & 7
                for op in range(4):
                    on = (v >> KEYBIT[op]) & 1; o = ops[ch][op]
                    if on and o.phase in ('off', 'rel'): o.phase = 'att'
                    if not on and o.phase not in ('off', 'rel'): o.phase = 'rel'
            R[r] = v
        elif c == 0x61: wait = struct.unpack('<H', d[i + 1:i + 3])[0]; i += 3
        elif c == 0x62: wait = 735; i += 1
        elif c == 0x63: wait = 882; i += 1
        elif 0x70 <= c <= 0x7f: wait = (c & 15) + 1; i += 1
        else: raise ValueError(hex(c))
        while wait:
            take = min(wait, nextf + spf - t) if t < nextf + spf else 0
            if t >= nextf:
                frames.append(sample()); nextf += spf
                continue
            step = min(wait, nextf - t)
            step_env(step / 44100); t += step; wait -= step
            if wait <= 0: break
    return frames, loopframe

def saa_note(f):
    for O in range(8):
        N = round(511 - (SAACLK / 512) * 2 ** O / f)
        if 0 <= N <= 255: return O, N
    return (0, 0) if f < 100 else (7, 255)

def to_stream(frames, loopframe):
    """frames: per frame 8 channel states -> SAA register writes"""
    owner = [None] * 6                      # SAA channel -> YM channel
    regsets = []
    for st in frames:
        live = [s for s in st if s]
        live.sort(key=lambda s: -s[0])
        keep = set(s[3] for s in live[:6])
        # drop owners not kept
        for k in range(6):
            if owner[k] is not None and owner[k] not in keep: owner[k] = None
        NOISY = 2000                         # Hz: drums -> the noise generators
        for s in live[:6]:
            if s[3] not in owner:
                pref = [2, 5, 0, 1, 3, 4] if s[1] >= NOISY else [0, 1, 3, 4, 2, 5]
                owner[next(k for k in pref if owner[k] is None)] = s[3]
        regs = {}
        octs = [0] * 6; fen = 0; nen = 0; ngen = 0
        for k in range(6):
            s = next((x for x in live[:6] if x[3] == owner[k]), None) if owner[k] is not None else None
            if s is None:
                regs[k] = 0; regs[8 + k] = 0
                continue
            lvl, f, pan, _ = s
            O, N = saa_note(f)
            regs[k] = lvl * 17                   # both sides (the arcade's panning
                                                 # left whole parts on one side)
            if f >= NOISY and k in (2, 5):
                nen |= 1 << k                    # noise, not a tone
                rate = 0 if f >= 5000 else 1     # 31kHz / 15.6kHz hiss
                ngen |= rate << (0 if k == 2 else 4)
                regs[8 + k] = 0
            else:
                regs[8 + k] = N; octs[k] = O; fen |= 1 << k
        regs[0x10] = octs[0] | octs[1] << 4
        regs[0x11] = octs[2] | octs[3] << 4
        regs[0x12] = octs[4] | octs[5] << 4
        regs[0x14] = fen
        regs[0x15] = nen
        regs[0x16] = ngen
        regs[0x18] = 0; regs[0x19] = 0
        regsets.append(regs)
    # per frame: 0x80+n = nothing for n frames; else a mask byte:
    #   bits 0-5: amplitude 0-5 follow, bit 6: a second mask follows:
    #   bits 0-5: frequency 8-13 follow, bit 6: a third mask follows:
    #   bits 0-2: octaves 10-12 follow, bits 3-5: frequency enable (14),
    #   noise enable (15), noise generators (16)
    # 0xFF = end: back to the loop point (a frame that sets everything)
    out = bytearray(); prev = {}; empty = 0; loopofs = 0
    G1 = [0, 1, 2, 3, 4, 5]; G2 = [8, 9, 10, 11, 12, 13]; G3 = [0x10, 0x11, 0x12, 0x14, 0x15, 0x16]
    for fi, regs in enumerate(regsets):
        full = fi == loopframe
        chg = set(r for r, v in regs.items() if full or prev.get(r) != v)
        if full:
            if empty: out.append(0x80 + empty); empty = 0
            loopofs = len(out)
        if not (chg & set(G1 + G2 + G3)):
            empty += 1
            if empty == 0x7e: out.append(0x80 + empty); empty = 0
            prev = regs; continue
        if empty: out.append(0x80 + empty); empty = 0
        m1 = sum(1 << k for k, r in enumerate(G1) if r in chg)
        m2 = sum(1 << k for k, r in enumerate(G2) if r in chg)
        m3 = sum(1 << k for k, r in enumerate(G3) if r in chg)
        if m3: m2 |= 0x40
        if m2: m1 |= 0x40
        out.append(m1); out += bytes(regs[r] for k, r in enumerate(G1) if m1 >> k & 1)
        if m1 & 0x40:
            out.append(m2); out += bytes(regs[r] for k, r in enumerate(G2) if m2 >> k & 1)
            if m2 & 0x40:
                out.append(m3); out += bytes(regs[r] for k, r in enumerate(G3) if m3 >> k & 1)
        prev = regs
    if empty: out.append(0x80 + empty)
    out.append(0xff)
    return bytes(out), loopofs

if __name__ == '__main__':
    import glob
    for f in sys.argv[1:]:
        fr, lf = convert(f)
        s, lo = to_stream(fr, lf)
        print(f.split('-', 1)[-1], len(fr), 'frames, loop', lf, 'stream', len(s), 'bytes')
