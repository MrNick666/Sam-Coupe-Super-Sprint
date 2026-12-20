; ---------------------------------------------------------------------------
; Players join (an overlay run from gatebuf; the picture's in BGPAGE): each
; player presses accelerate to play. After 7 seconds, half a second after
; all three are in, or once a player in holds accelerate 1.5 seconds, returns A = the players in (bits: 0 blue, 1 red,
; 2 yellow). Cars with nobody in them are driven by the computer.
; ---------------------------------------------------------------------------
JOINTIME equ 350

joinentry:
        ld a,BGPAGE
        out (HMPR),a
        ld a,MODE4|BGPAGE
        out (VMPR),a
        ld a,BGPAGE
        call setpalp
        ld a,BGPAGE
        out (HMPR),a
        ld a,3                  ; Goal 4
        call mstart
        xor a
        ld (jin),a
        ld (jhold),a
        ld hl,JOINTIME
        ld (jtime),hl
.loop:  ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        xor a                   ; each player not yet in: accelerate?
.p:     ld (jpl),a
        ld b,a
        inc b
        ld a,0x80
1:      rlca
        djnz 1B
        ld c,a                  ; C = this player's bit
        ld a,(jin)
        and c
        jr nz,.n
        ld a,(jpl)
        call playerin
        bit 2,a
        jr z,.n
        ld a,(jin)
        or c
        ld (jin),a
        ld hl,sfxjing           ; the pickup jingle
        di
        call sfxstart
        ei
        ld a,(jpl)               ; 'PREPARE TO RACE' for them
        add a,a
        ld e,a
        ld d,0
        ld hl,jrect
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        call jbox
        ld a,(jin)
        cp 7
        jr nz,.n
        ld b,25                 ; everyone's in
1:      ld hl,vbl
2:      ld a,(hl)
        or a
        jr z,2B
        ld (hl),0
        djnz 1B
        jr .done
.n:     ld a,(jpl)
        inc a
        cp 3
        jr nz,.p
        xor a                   ; a player who's in holding accelerate for
        ld (jany),a             ;  a second and a half: on we go
.h:     ld (jpl),a
        ld b,a
        inc b
        ld a,0x80
1:      rlca
        djnz 1B
        ld c,a
        ld a,(jin)
        and c
        jr z,1F
        ld a,(jpl)
        call playerin
        and 4
        jr z,1F
        ld (jany),a
1:      ld a,(jpl)
        inc a
        cp 3
        jr nz,.h
        ld hl,jhold
        ld a,(jany)
        or a
        jr nz,1F
        ld (hl),a
        jr 2F
1:      inc (hl)
        ld a,(hl)
        cp 75
        jr nc,.done
2:      ld hl,(jtime)
        dec hl
        ld (jtime),hl
        ld a,h
        or l
        jp nz,.loop
.done:  ld hl,sfxnone          ; (the effect's data goes with this overlay)
        di
        call sfxstart
        ei
        ld b,2
1:      ld hl,vbl
2:      ld a,(hl)
        or a
        jr z,2B
        ld (hl),0
        djnz 1B
        ld a,(jin)
        ret

; draw box HL (column, row, width, rows, then the bytes)
jbox:   ld c,(hl)
        inc hl
        ld a,(hl)
        inc hl
        ld b,(hl)
        inc hl
        ld e,(hl)
        inc hl
        jp blitrect

jin:    db 0
jpl:    db 0
jtime:  dw 0
jhold:  db 0
jany:   db 0
        include "jrect.inc"
        include "credit.inc"
