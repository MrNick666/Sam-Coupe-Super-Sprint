; ---------------------------------------------------------------------------
; Music: SAA1099 register streams (musicprep.py), played from the frame
; interrupt. Each frame: 0x80+n = rest n frames; else a mask: bits 0-5
; amplitudes 0-5 follow, bit 6 another mask (bits 0-5 frequencies 8-13,
; bit 6 another mask: bits 0-2 octaves 10-12, bits 3-5 registers 14-16).
; 0xFF: back to the loop point.
; ---------------------------------------------------------------------------
SAAREG   equ 0x1ff
NEXTSTAGE equ 8
COURSESEL equ 9

; from the frame interrupt (all registers free but saved by it)
music:  ld a,0x7f                ; M: sound on/off
        in a,(0xfe)
        and 4
        ld hl,mkey
        cp (hl)
        ld (hl),a
        jr z,1F
        or a
        jr nz,1F                ; (let go)
        ld a,(mmute)
        xor 1
        ld (mmute),a
        call mrestore           ; the music silent, or all of it back
1:      ld a,(mplay)
        or a
        ret z
        ld hl,mskip
        ld a,(hl)
        or a
        jr z,1F
        dec (hl)
        ret
1:      in a,(HMPR)
        push af
        ld a,(mpage)
        out (HMPR),a
        ld hl,(mptr)
.rd:    ld a,(hl)
        inc hl
        cp 0xff
        jr nz,1F
        ld hl,(mloop)
        ld a,h
        or l
        jr nz,.rd
        ld (mplay),a            ; a one-off tune: finished
        inc a
        ld (mdone),a
        ld e,0x1c
        dec a
        call saaout
        jr .done
1:      cp 0x80
        jr c,.mask
        sub 0x81
        ld (mskip),a
        jr .done
.mask:  ld e,0                  ; amplitudes
        call .grp6
        jr z,.done
        ld a,(hl)
        inc hl
        ld e,8                  ; frequencies
        call .grp6
        jr z,.done
        ld a,(hl)               ; octaves; frequency and noise enables, noise
        inc hl
        ld e,0x10
        ld c,3
        call .grp
        ld a,d
        ld e,0x14
        ld c,3
        call .grp
.done:  ld (mptr),hl
        pop af
        out (HMPR),a
        ret
; mask A: bits 0-5 -> registers E.. (values from HL); Z if bit 6 clear
.grp6:  ld c,6
        call .grp
        bit 0,d                 ; (bit 6, shifted down)
        ret
; C bits of mask A -> registers E.., D = the mask shifted down C bits
.grp:   ld d,a
2:      rr d
        jr nc,3F
        ld a,(hl)
        inc hl
        push bc
        call mout
        pop bc
3:      inc e
        dec c
        jr nz,2B
        ret

; music's own writes: kept, and channel 5 left alone while a sound effect
; has it
mout:   push hl
        ld hl,mregs
        ld b,0
        ld c,e
        add hl,bc
        ld (hl),a
        pop hl
        ld c,a
        ld a,(mmute)            ; (muted: the chip is the effects' and the
        or a                    ;  engine's; the music just kept track of)
        ret nz
        ld a,e                  ; amplitudes: quieter while fading
        cp 6
        ld a,c
        call c,matt
        ld c,a
        ld a,(sfxon)
        or a
        ld a,c
        jr z,saaout
        ld a,e
        cp 5
        ret z
        cp 13
        ret z
        ld a,c
        cp a                    ; (Z)
        ld a,e
        cp 0x12
        jr nz,1F
        ld a,c
        and 0x0f
        ld c,a
        ld a,(sfxoct)
        or c
        jr saaout
1:      cp 0x14
        jr nz,1F
        ld a,(sfx14)
        jr 2F
1:      cp 0x15
        jr nz,1F
        ld a,(sfx15)
2:      ld b,a
        ld a,c
        and 0xdf
        or b
        jr saaout
1:      cp 0x16
        ld a,c
        jr nz,saaout
        ld a,(sfx16)            ; (noise generator 1: the effect's, if noise)
        or a
        ld a,c
        jr z,saaout
        and 0xcf
        ld b,a
        ld a,(sfx16)
        or b
        ; fall into saaout

; SAA register E = A
saaout: push af
        ld a,(engon)            ; (the engine note on channel 1: kept on)
        or a
        jr z,2F
        ld a,e
        cp 0x14
        jr nz,1F
        pop af
        or 2
        jr 3F
1:      cp 0x15
        jr nz,2F
        pop af
        and 0xfd
        jr 3F
2:      pop af
3:      ld bc,SAAREG
        out (c),e
        dec b
        out (c),a
        ret

; music off: silent at once; back on: every register as the music has it
mrestore:
        ld a,(mfade)
        call mfadeset
        ld a,(mmute)
        or a
        ret nz
        ld e,0
1:      ld hl,mregs
        ld d,0
        add hl,de
        ld a,(hl)
        push de
        call mout
        pop de
        inc e
        ld a,e
        cp 0x19
        jr nz,1B
        ret

; the engine note, music off, in a race: channel 1, its pitch rising with
; the quickest player's speed (engset sends it each frame; if that stops -
; the race over - the note goes)
engine: ld hl,englive
        ld a,(hl)
        or a
        jr z,.off
        dec (hl)
        ld a,(mmute)
        or a
        jr z,.off
        ld hl,(engspd)
        ld a,h
        or l
        jr z,.off
        srl h                   ; pitch: 40 + speed/4
        rr l
        srl h
        rr l
        ld a,h
        or a
        ld a,l
        jr z,1F
        ld a,215
1:      cp 215
        jr c,1F
        ld a,215
1:      add a,40
        ld e,9
        call saaout
        ld a,0x20               ; octave 2 (channel 0 none)
        ld e,0x10
        call saaout
        ld a,0x33
        ld e,1
        call saaout
        ld a,(engon)
        or a
        ret nz
        inc a
        ld (engon),a
        ld a,(sfx14)            ; tone on (the hook in saaout adds ours)
        ld e,0x14
        call saaout
        ld a,(sfx15)
        ld e,0x15
        jp saaout
.off:   ld a,(engon)
        or a
        ret z
        xor a
        ld (engon),a
        ld e,1
        call saaout
        ld a,(mregs+1)          ; (the music's, if it's on)
        ld e,1
        jp mout

engspd: dw 0
englive: db 0
engon:  db 0

; amplitude A turned down by mfade (each side)
matt:   push bc
        ld c,a
        ld a,(mmute)            ; muted: the music silent (the chip stays on
        or a                    ;  for the sound effects)
        ld a,c
        pop bc
        jr z,1F
        xor a
        ret
1:      push bc
        push de
        ld d,a
        ld a,(mfade)
        ld b,a
        ld a,d
        and 15
        sub b
        jr nc,1F
        xor a
1:      ld e,a
        ld a,d
        rrca
        rrca
        rrca
        rrca
        and 15
        sub b
        jr nc,1F
        xor a
1:      rlca
        rlca
        rlca
        rlca
        or e
        pop de
        pop bc
        ret

; fade level A (0 full .. 15+ silent): the music's amplitudes again at it
mfadeset:
        ld (mfade),a
        ld e,0
1:      ld a,e
        cp 5
        jr nz,2F
        ld a,(sfxon)            ; (channel 5 may be a sound effect's)
        or a
        jr nz,3F
2:      push de
        ld hl,mregs
        ld d,0
        add hl,de
        pop de
        ld a,(hl)
        call matt
        call saaout
3:      inc e
        ld a,e
        cp 6
        jr nz,1B
        ret

; start tune A (from the start)
mstart: ld (mcur),a
        push af
        call mstop
        xor a
        ld (mfade),a
        pop af
        ld l,a
        add a,a
        add a,a
        add a,l                 ; *5
        ld l,a
        ld h,0
        ld de,tunes
        add hl,de
        ld a,(hl)
        ld (mpage),a
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (mptr),de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (mloop),de
        xor a
        ld (mskip),a
        ld (mdone),a
        ld e,0x1c               ; reset, then sound on (unless muted)
        ld a,2
        call saaout
        ld e,5                  ; (and every channel quiet till the tune
1:      xor a                   ;  says otherwise)
        call saaout
        dec e
        jp p,1B
        call msound
        ld a,1
        ld (mplay),a
        ret

; sound on, or off when muted
msound: ld a,1
        ld e,0x1c
        jp saaout

; stop, silence
mstop:  xor a
        ld (mplay),a
        ld e,0x1c
        jp saaout               ; (A = 0: all off)

mplay:  db 0
mcur:   db 0            ; the tune last started
mdone:  db 0            ; a one-off tune has finished
mmute:  db 0
mfade:  db 0
mkey:   db 4
mskip:  db 0
mpage:  db 0
mptr:   dw 0
mloop:  dw 0
        include "music.inc"

; ---------------------------------------------------------------------------
; Sound effects: a few notes on SAA channel 5, over the music. A list of
; (frames, frequency, octave, loudness (bit 7: fade)) ends with frames 0.
; from the frame interrupt, after the music
sfx:    ld a,(sfxon)
        or a
        ret z
        ld hl,sfxcnt
        dec (hl)
        jr z,.next
        ld a,(sfxamp)           ; fading? (bit 7; bit 5: slowly, a step
        bit 7,a                 ;  every 4 frames)
        ret z
        bit 5,a
        jr z,1F
        ld a,(sfxcnt)
        and 3
        ret nz
        ld a,(sfxamp)
1:      ld b,a
        and 15
        ret z
        dec b
        ld a,b
        ld (sfxamp),a
        jp .amp
.next:  ld hl,(sfxptr)
        ld a,(hl)
        or a
        jp z,.end
        ld (sfxcnt),a
        inc hl
        ld a,(hl)
        inc hl
        ld e,13
        call saaout
        ld a,(hl)               ; octave (in the top nibble already)
        inc hl
        ld (sfxoct),a
        ld b,a
        ld a,(mregs+0x12)
        and 0x0f
        or b
        ld e,0x12
        call saaout
        ld a,(hl)               ; loudness: bit 7 fade, bit 6 noise (rate
        inc hl                  ;  0-2 in the frequency byte's low bits)
        ld (sfxamp),a
        ld (sfxptr),hl
        ld bc,0x2000            ; tone: B = frequency on, C = noise off
        ld d,0
        bit 6,a
        jr z,1F
        ld bc,0x0020
        dec hl
        dec hl
        dec hl
        ld a,(hl)
        and 3
        add a,a
        add a,a
        add a,a
        add a,a
        or 0x40                 ; (non-zero even for rate 0)
        ld d,a
1:      ld a,b
        ld (sfx14),a
        ld a,c
        ld (sfx15),a
        ld a,d
        ld (sfx16),a
        and 0x30
        ld b,a
        ld a,(mregs+0x16)
        and 0xcf
        or b
        ld e,0x16
        call saaout
        ld a,(sfx14)
        ld b,a
        ld a,(mregs+0x14)
        and 0xdf
        or b
        ld e,0x14
        call saaout
        ld a,(sfx15)
        ld b,a
        ld a,(mregs+0x15)
        and 0xdf
        or b
        ld e,0x15
        call saaout
        ld a,(sfxamp)
.amp:   and 15
        ld b,a                  ; both sides
        add a,a
        add a,a
        add a,a
        add a,a
        or b
        ld e,5
        jp saaout
.end:   xor a                   ; give channel 5 back to the music
        ld (sfxon),a
        ld (sfx16),a
        ld hl,.give
.g:     ld e,(hl)
        inc e
        ret z
        dec e
        push hl
        ld hl,mregs
        ld d,0
        add hl,de
        ld a,(hl)
        ld d,a
        ld a,e
        cp 5                    ; (its loudness as the music has it now:
        ld a,d                  ;  none if muted)
        call z,matt
        call saaout
        pop hl
        inc hl
        jr .g
.give:  db 5,13,0x12,0x14,0x15,0x16,0xff

; start effect HL (from the main program)
sfxstart:
        xor a
        ld (sfxon),a
        ld (sfxptr),hl
        inc a
        ld (sfxcnt),a
        ld e,0x1c               ; (sound on, unless muted)
        call msound
        ld a,1
        ld (sfxon),a
        ret

; an upgrade chosen: two quick rising notes (E6, B6)
sfxpick: db 5,132,0x50,0x8f       ; (loudness bit 7: fading)
        db 12,5,0x60,0x8f
        db 0
sfxnone: db 0                   ; (stops an effect)

; in a race: a bash on walls and cones (a player's car),
; a jingle for a pickup, a bang for a wreck. A = priority (a quieter one
; doesn't cut a louder one short)
sfxbash:
        ld a,(cur+C_AI)
        or a
        ret nz
        ld a,(speed+1)          ; (not just nudging it)
        or a
        jr nz,1F
        ld a,(speed)
        cp 160
        ret c
1:        ld hl,sfxthud
        ld a,1
rsfx:   ld b,a                  ; (music on or off: over the music, an effect
        ld a,(sfxon)            ;  borrows its channel 5 while it plays)
        or a
        jr z,1F
        ld a,(sfxpri)
        cp b
        ret nc
1:      ld a,b
        ld (sfxpri),a
        di
        call sfxstart
        ei
        ret
sfxthud: db 2,1,0,0x4f          ; noise: a crack, then a deep thud dying away
        db 4,2,0,0x4d
        db 14,2,0,0xcb
        db 0
sfxbump: db 2,1,0,0x48          ; a soft knock (cars touching)
        db 4,2,0,0xc5
        db 0
sfxjing: db 4,33,0x50,0x8e      ; C6 E6 G6 C7
        db 4,132,0x50,0x8e
        db 4,192,0x50,0x8e
        db 12,33,0x60,0x8f
        db 0
sfxboom: db 3,1,0,0x4f          ; a crack, then a long deep rumble
        db 12,2,0,0x4f
        db 12,2,0,0x4d
        db 14,2,0,0x4b
        db 16,2,0,0x49
        db 30,2,0,0xc7
        db 0
sfxbeep: db 9,132,0x40,0x0c     ; the start: E5, twice...
        db 0
sfxgo:  db 22,132,0x50,0x8e      ; ...then E6
        db 0
sfxcrowd: db 4,2,0,0x43          ; the crowd's cheer (2.4 seconds): low noise
        db 4,2,0,0x46            ;  swelling up over a third of a second,
        db 4,2,0,0x49            ;  a second of roar rising and falling, then
        db 6,2,0,0x4c            ;  a long slow fade
        db 8,2,0,0x4b
        db 6,2,0,0x4d
        db 10,2,0,0x4b
        db 8,2,0,0x4c
        db 10,2,0,0x4a
        db 62,2,0,0xea
        db 0
sfxpri: db 0
sfx14:  db 0x20
sfx15:  db 0
sfx16:  db 0

sfxon:  db 0
sfxcnt: db 0
sfxptr: dw 0
sfxoct: db 0
sfxamp: db 0
mregs:  ds 32
