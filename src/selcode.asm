; ---------------------------------------------------------------------------
; Track select: an overlay, run from gatebuf (see 'choosetrack'). The picture
; is already in BGPAGE with its data (SELX) above it. Steer left/right to turn
; the wheel round the eight tracks, accelerate to choose (or wait for the
; music to end). F1-F8 choose a track
; straight away (testing). Returns A = track (0-7).
; ---------------------------------------------------------------------------

selentry:
        ld a,BGPAGE
        out (HMPR),a
        ld a,(track)
        ld (spos),a
        ld a,(humans)           ; players in: 'PREPARE TO RACE'
        ld c,a
        xor a
1:      rr c
        push bc
        push af
        call c,sbox
        pop af
        pop bc
        inc a
        cp 3
        jr nz,1B
        ld de,SOFILL
        call soutline
        call sshow
        ld a,MODE4|BGPAGE
        out (VMPR),a
        ld a,BGPAGE
        call setpalp
        ld a,BGPAGE
        out (HMPR),a
        ld a,0xff
        ld (skeys),a
.loop:  ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        call sfkeys             ; F1-F8: that track, now
        jr nc,1F
        ld (spos),a
        ret
1:      ld a,(mdone)            ; the music's over: go with what's chosen
        or a
        jr nz,.go
        call sjoin              ; anyone else pressing accelerate joins in
        call rdkeys
        ld b,a
        ld a,(skeys)
        cpl
        and b
        ld c,a
        ld a,b
        ld (skeys),a
        ld a,c
        or a
        jr z,.loop
        bit 2,c
        jr nz,.go
        push bc
        ld de,(sorest)          ; the old track's outline off
        call soutl2
        pop bc
        ld a,(spos)
        bit 1,c
        jr z,1F
        inc a                   ; right: clockwise
1:      bit 0,c
        jr z,1F
        dec a
1:      and 7
        ld (spos),a
        ld de,SOFILL
        call soutline
        call sshow
        jr .loop
.go:    ld hl,sfxjing           ; chosen: the jingle
        di
        call sfxstart
        ei
        ld b,50
1:      ld hl,vbl
2:      ld a,(hl)
        or a
        jr z,2B
        ld (hl),0
        djnz 1B
        ld hl,sfxnone           ; (the credit sound's data goes with this
        di                      ;  overlay)
        call sfxstart
        ei
        ld b,2
1:      ld hl,vbl
2:      ld a,(hl)
        or a
        jr z,2B
        ld (hl),0
        djnz 1B
        ld a,(spos)
        ret

; players not yet in: pressing accelerate joins them (the credit sound,
; their 'PREPARE TO RACE', and they steer the wheel too)
sjoin:  xor a
.p:     ld (sjp),a
        ld b,a
        inc b
        ld a,0x80
1:      rlca
        djnz 1B
        ld c,a
        ld a,(humans)
        and c
        jr nz,.n
        ld a,(sjp)
        push bc
        call playerin
        pop bc
        bit 2,a
        jr z,.n
        ld a,(humans)
        or c
        ld (humans),a
        ld (rdmask),a
        ld a,0xff               ; (their accelerate isn't a choice yet)
        ld (skeys),a
        ld hl,sfxjing
        di
        call sfxstart
        ei
        ld a,(sjp)
        call sbox
.n:     ld a,(sjp)
        inc a
        cp 3
        jr nz,.p
        ret

; player A's 'PREPARE TO RACE'
sbox:   add a,a
        ld e,a
        ld d,0
        ld hl,srect
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld c,(hl)               ; (column, row, width, rows, bytes)
        inc hl
        ld a,(hl)
        inc hl
        ld b,(hl)
        inc hl
        ld e,(hl)
        inc hl
        jp blitrect
sjp:    db 0

; outline of track (spos) with map DE (SOFILL: on; else its own 'off' map)
soutline:
        ld a,(spos)
        add a,a
        add a,a
        ld hl,soutl
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)               ; spans
        inc hl
        push af
        ld a,(hl)
        inc hl
        push af
        ld a,(hl)               ; this track's 'off' map, for later
        inc hl
        ld h,(hl)
        ld l,a
        ld (sorest),hl
        pop af
        ld h,a
        pop af
        ld l,a
        ld (sospan),hl
        jp recolour
soutl2: ld hl,(sospan)
        jp recolour

; the wheel, the difficulty and the bonus spanners for (spos)
sshow:  ld a,0                  ; clear the middle
        ld bc,20*256+SWCOL
        ld e,40
        ld l,SWROW
        call sclear
        ld a,0
        ld bc,24*256+52
        ld e,15
        ld l,79
        call sclear             ; (spanners above, words below)
        ld a,0
        ld bc,32*256+48         ; (wide enough for 'VERY HARD')
        ld e,7
        ld l,131
        call sclear
        ; the wheel: sprite and flips for this place
        ld a,(spos)
        add a,a
        ld hl,swtab
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)               ; sprite
        inc hl
        ld c,(hl)               ; flips: bit 0 across, bit 1 upside down
        add a,a
        ld hl,swhs
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,c
        call sflip
        ; how hard
        ld a,(spos)
        srl a
        ld e,a
        ld d,0
        ld hl,swcols
        add hl,de
        ld b,(hl)
        ld hl,swords
        add hl,de
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld c,132
        call mdraw
        ; bonus spanners for starting here
        ld a,(spos)
        srl a                   ; (0 0 1 1 2 2 3 3)
        ld hl,SDIG
        ld de,SDIGSZ
        or a
        jr z,2F
1:      add hl,de
        dec a
        jr nz,1B
2:      ld bc,59*256+80
        call mdraw
        ld hl,SSPAN
        ld bc,63*256+80
        jp mdraw

; fill a box with colour pair A: B = bytes wide, C = column, E = rows, L = row
sclear: ld h,l
        ld l,0
        srl h
        rr l
        ld d,a
        ld a,c
        add a,l
        ld l,a
        set 7,h
.r:     push hl
        push bc
1:      ld (hl),d
        inc hl
        djnz 1B
        pop bc
        pop hl
        push bc
        ld bc,128
        add hl,bc
        pop bc
        dec e
        jr nz,.r
        ret

; draw 40x40 wheel sprite HL (w,h, keep/ink pairs) at the wheel's place,
; flipped by A (bit 0 across, bit 1 upside down)
sflip:  ld (sflp),a
        inc hl
        inc hl
        ld (sspr),hl
        ld de,0x8000+SWROW*128+SWCOL
        xor a
.r:     ld (srow),a
        push de
        ld b,a
        ld a,(sflp)
        bit 1,a
        jr z,1F
        ld a,39
        sub b
        ld b,a
1:      ld l,b                  ; row * 40
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld c,l
        ld b,h
        add hl,hl
        add hl,hl
        add hl,bc
        ld bc,(sspr)
        add hl,bc
        ld a,(sflp)
        bit 0,a
        jr nz,.rev
        ld b,20
.f:     ld a,(de)
        and (hl)
        inc hl
        or (hl)
        inc hl
        ld (de),a
        inc de
        djnz .f
        jr .nr
.rev:   ld bc,38
        add hl,bc
        ld b,20
.g:     ld a,(hl)
        rlca
        rlca
        rlca
        rlca
        ld c,a
        ld a,(de)
        and c
        ld c,a
        inc hl
        ld a,(hl)
        rlca
        rlca
        rlca
        rlca
        or c
        ld (de),a
        dec hl
        dec hl
        dec hl
        inc de
        djnz .g
.nr:    pop de
        ex de,hl
        ld bc,128
        add hl,bc
        ex de,hl
        ld a,(srow)
        inc a
        cp 40
        jr nz,.r
        ret

; F1-F8 down? carry and A = track
sfkeys: ld a,0xfe               ; F1 F2 F3 (bits 5-7)
        in a,(0xf9)
        ld c,0
        call .bits
        ret c
        ld a,0xfd
        in a,(0xf9)
        ld c,3
        call .bits
        ret c
        ld a,0xfb               ; F7 F8 (F9 is the self-driving switch)
        in a,(0xf9)
        or 0x80
        ld c,6
.bits:  cpl
        rlca
        rlca
        rlca                    ; bits 5-7 -> 0-2
        ld b,3
1:      rrca
        jr c,2F
        inc c
        djnz 1B
        or a
        ret
2:      ld a,c
        scf
        ret

; places: wheel sprite (0 up, 1 up-right, 2 right, 3 up-left) and flips
swtab:  db 0,0, 1,0, 2,0, 1,2, 0,3, 1,3, 2,1, 3,0
swhs:   dw swh0,swh1,swh2,swh3

spos:   db 0
skeys:  db 0
sidle:  dw 0
sorest: dw 0
sospan: dw 0
sflp:   db 0
sspr:   dw 0
srow:   db 0
        include "selwheel.inc"
        include "srect.inc"
        MODULE sel
        include "credit.inc"
        ENDMODULE
