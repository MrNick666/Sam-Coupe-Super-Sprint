; ---------------------------------------------------------------------------
; Little animated things drawn over everything, straight into the screens
; (saving what's under them): the starter's flag and dust puffs off walls.
; Their sprites live in the spare top of each screen page (SCRX).
; Object 0 is the flag, 1-3 are puffs.
; ---------------------------------------------------------------------------
O_ON     equ 0          ; 0 off
O_T      equ 1          ; puff: frames since it appeared
O_SPR    equ 2          ; sprite (2 bytes)
O_COL    equ 4
O_ROW    equ 5
O_END    equ 6          ; puff: frames it lasts
OSIZE    equ 7
STARTWAIT equ 100       ; frames the cars wait under the yellow flag

objs:     ds OSIZE*NOBJ
odr0:     ds 4*NOBJ     ; drawn in screen 0: column, row, width, rows (width 0: none)
odr1:     ds 4*NOBJ
flagmode: db 0          ; 0 none, 1 yellow (start), 2 chequered (finish)
flagtime: db 0
startwait: db 0

; at track load
objinit:
        ld hl,objs
        ld de,objs+1
        ld bc,OSIZE*NOBJ+8*NOBJ-1
        ld (hl),0
        ldir
        ld a,1                  ; yellow flag; the cars wait for it
        ld (flagmode),a
        ld a,STARTWAIT+50
        ld (flagtime),a
        ld a,STARTWAIT
        ld (startwait),a
        ld a,255
        ld (flagfr),a
        xor a
        ld (fshow),a
        ld (fdirty),a
        ret

; copy the flag and puff sprites into the spare top of both screens (once)

; once a frame
objupdate:
        ld hl,startwait
        ld a,(hl)
        or a
        jr z,1F
        dec (hl)
        ld a,(hl)               ; the start: beep, beep... BEEP (as they go)
        ld hl,sfxbeep
        cp 70
        jr z,2F
        cp 40
        jr z,2F
        ld hl,sfxgo
        cp 10
        jr nz,1F
2:      di
        call sfxstart
        ei
1:      ; the flag: chequered once any car has finished
        ld a,(flagmode)
        cp 2
        jr z,.wave
        ld ix,cars
        ld b,NCARS
        ld de,CARSIZE
.f:     ld a,(ix+C_LAP)
        cp LAPS+1
        jr nc,.done
        add ix,de
        djnz .f
        ld a,(flagmode)
        or a
        jr z,.puffs
        ld hl,flagtime
        dec (hl)
        jr nz,.wave
        xor a                   ; the start flag's done
        ld (flagmode),a
        ld a,255
        jr .comp
.done:  ld a,2
        ld (flagmode),a
.wave:  ld a,(ticks)            ; waving: a frame every 4
        rrca
        rrca
        and 7
        ld c,a
        ld a,(flagmode)
        cp 2
        ld a,c
        jr nz,.comp
        add a,8
.comp:  ld hl,flagfr
        cp (hl)
        jr z,.puffs
        ld (hl),a
        call flagcomp
.puffs: ld ix,objs               ; puffs: a frame every 4, gone after 3
        ld b,NOBJ
.p:     ld a,(ix+O_ON)
        or a
        jr z,.pn
        inc (ix+O_T)
        ld a,(ix+O_T)
        cp (ix+O_END)
        jr c,1F
        ld (ix+O_ON),0
        jr .pn
1:      and 3
        jr nz,.pn
        ld l,(ix+O_SPR)         ; next frame: sprites are in order
        ld h,(ix+O_SPR+1)
        ld e,(ix+O_ON)          ; (O_ON holds the sprite size + 1)
        dec e
        ld d,0
        add hl,de
        ld (ix+O_SPR),l
        ld (ix+O_SPR+1),h
.pn:    ld de,OSIZE
        add ix,de
        djnz .p
        ret

; a dust puff (group A: 0-3 wall corners, 4 cone debris) centred at (B,C)
startfx:
        push ix
        ld (fxpos),bc
        ld c,a
        ld ix,objs
        ld b,NOBJ
.f:     ld a,(ix+O_ON)
        or a
        jr z,.free
        ld de,OSIZE
        add ix,de
        djnz .f
        pop ix
        ret
.free:  ld a,c
        add a,a                 ; first sprite of this set
        add a,c                 ; *3
        add a,a
        ld e,a
        ld d,0
        ld hl,pufftab
        add hl,de
        ld a,(hl)
        ld (ix+O_SPR),a
        inc hl
        ld a,(hl)
        ld (ix+O_SPR+1),a
        inc hl
        ld a,(hl)               ; the next sprite's address - this one = size
        sub (ix+O_SPR)
        inc a
        ld (ix+O_ON),a
        ld (ix+O_T),0
        ld a,c                  ; 3 frames of 4 (the explosion: 6, ending
        cp 5                    ;  in smoke)
        ld a,12
        jr nz,1F
        ld a,24
1:      ld (ix+O_END),a
        ld a,c                  ; size of this set
        add a,a
        ld e,a
        ld d,0
        ld hl,puffsize
        add hl,de
        ld a,(hl)
        ld (ow),a               ; width (pixels)
        inc hl
        ld a,(hl)
        ld (oh),a               ; rows
        ld a,(ow)
        srl a
        ld e,a
        ld a,(fxpos+1)          ; x
        sub e                   ; centred there
        jr nc,1F
        xor a
1:      ld e,a                  ; (all of it on the screen)
        ld a,(ow)
        neg                     ; 256 - width
        cp e
        jr c,1F
        ld a,e
1:      srl a
        ld (ix+O_COL),a
        ld a,(oh)
        srl a
        ld e,a
        ld a,(fxpos)            ; y
        sub e
        jr nc,1F
        xor a
1:      ld e,a                  ; (none of it below the screen: the
        ld a,(oh)               ;  tornado's code lives just past it)
        neg
        add a,192               ; 192 - rows
        cp e
        jr c,1F
        ld a,e
1:      ld (ix+O_ROW),a
        pop ix
        ret
pufoff: db 5,5, -5,-5, -5,5, 5,-5

; remove the objects from the back buffer (before anything else is erased)
objerase:
        ld a,(backpage)
        out (HMPR),a
        call odrlist            ; HL -> this screen's list
        ld de,4*(NOBJ-1)
        add hl,de               ; last first
        ld b,NOBJ-1
.e:     push bc
        push hl
        inc hl
        inc hl
        ld a,(hl)               ; width
        or a
        jr z,.n
        ld (hl),0
        ld d,a
        inc hl
        ld e,(hl)               ; rows
        dec hl
        dec hl
        ld a,(hl)               ; row
        dec hl
        ld c,(hl)               ; column
        push af
        ld a,b
        call osave              ; HL = what was under it
        ld b,d
        pop af
        call blitrect
.n:     pop hl
        pop bc
        ld de,-4
        add hl,de
        dec b
        jp p,.e
        ret

; HL -> the list of what's drawn in the back buffer
odrlist:
        ld hl,odr0
        ld a,(backpage)
        cp SCR0
        ret z
        ld hl,odr1
        ret

; HL = save area of object A (in the screen page)
osave:  ld hl,OSAVE
        or a
        ret z
        push de
        ld de,OSAVESZ
1:      add hl,de
        dec a
        jr nz,1B
        pop de
        ret

; draw the objects into the back buffer (after everything else)
objdraw:
        ld a,(backpage)
        out (HMPR),a
        call odrlist
        ld ix,objs
        ld b,0
.d:     ld a,(ix+O_ON)
        or a
        jr z,.n
        push bc
        push hl
        ld l,(ix+O_SPR)
        ld h,(ix+O_SPR+1)
        ld a,(hl)
        ld (ow),a
        inc hl
        ld a,(hl)
        ld (oh),a
        pop hl
        push hl                 ; remember where it goes (for erasing)
        ld a,(ix+O_COL)
        ld (hl),a
        inc hl
        ld a,(ix+O_ROW)
        ld (hl),a
        inc hl
        ld a,(ow)
        ld (hl),a
        inc hl
        ld a,(oh)
        ld (hl),a
        ld a,b
        call osave              ; keep what's there
        ld a,(ow)
        ld b,a
        ld a,(oh)
        ld e,a
        ld c,(ix+O_COL)
        ld a,(ix+O_ROW)
        call grabrect
        ld l,(ix+O_SPR)
        ld h,(ix+O_SPR+1)
        ld b,(ix+O_COL)
        ld c,(ix+O_ROW)
        call mdraw
        pop hl
        pop bc
.n:     ld de,4
        add hl,de
        ld de,OSIZE
        add ix,de
        inc b
        ld a,b
        cp NOBJ
        jr c,.d
        ret

ow:       db 0
oh:       db 0

fxpos:    dw 0
; ---------------------------------------------------------------------------
; The starter's flag: drawn into a copy of the picture under it (fcomp),
; then the status bar put back over it; fcomp is copied into each screen as
; part of the background.
flagfr:   db 255            ; frame shown (255 none)
fshow:    db 0
fdirty:   db 0
fbc:      dw 0              ; C = byte column, B = row
fclean:   dw 0
fcomp:    ds FBW*FBH

; compose flag frame A (255: no flag)
flagcomp:
        push af
        ld a,BGPAGE
        out (HMPR),a
        ld a,(track)
        add a,a
        ld e,a
        ld d,0
        ld hl,flagbox
        add hl,de
        ld c,(hl)
        inc hl
        ld b,(hl)
        ld (fbc),bc
        ld hl,CLEANT            ; the picture there without the status bar
        ld a,(track)
        or a
        jr z,2F
        ld de,FBW*FBH
1:      add hl,de
        dec a
        jr nz,1B
2:      ld (fclean),hl
        ld de,fcomp
        ld bc,FBW*FBH
        ldir
        pop af
        cp 255
        ld (fshow),a
        jr z,.hud
        add a,a                 ; the flag into it
        ld e,a
        ld d,0
        ld hl,flagoff
        add hl,de
        ld b,(hl)               ; byte offset
        inc hl
        ld c,(hl)               ; row offset
        push de
        ld a,c
        add a,a
        add a,a
        add a,a                 ; *8
        add a,b
        ld e,a
        ld d,0
        ld hl,fcomp
        add hl,de
        ex de,hl
        pop hl
        ld bc,flagtab
        add hl,bc
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        call mdraw8
.hud:   ld bc,(fbc)             ; the status bar back over it
        ld h,b
        ld l,0
        srl h
        rr l
        ld a,l
        or c
        ld l,a
        set 7,h
        push hl
        pop ix                  ; IX = the picture
        ld hl,(fclean)
        ld de,fcomp
        ld a,FBH
.r:     push af
        ld b,FBW
.b:     ld a,(ix+0)
        xor (hl)                ; where it differs from the clean picture
        ld c,0
        push af
        and 0xf0
        jr z,1F
        ld c,0xf0
1:      pop af
        and 0x0f
        jr z,2F
        ld a,c
        or 0x0f
        ld c,a
2:      ld a,c
        cpl
        ex de,hl
        and (hl)
        ld (hl),a
        ld a,(ix+0)
        and c
        or (hl)
        ld (hl),a
        ex de,hl
        inc hl
        inc de
        inc ix
        djnz .b
        ld bc,128-FBW
        add ix,bc
        pop af
        dec a
        jr nz,.r
        ld a,3
        ld (fdirty),a
        ld a,(fshow)
        inc a
        jr nz,1F
        xor a
1:      ld (fshow),a            ; (1+ frame while showing, 0 when gone)
        ret

; masked sprite HL into fcomp at DE (8 bytes a row)
mdraw8: ld a,(hl)
        ld (mw),a
        inc hl
        ld a,(hl)
        ld (mh),a
        inc hl
.row:   push de
        ld a,(mw)
        ld b,a
.col:   ld a,(de)
        and (hl)
        inc hl
        or (hl)
        inc hl
        ld (de),a
        inc de
        djnz .col
        pop de
        ex de,hl
        ld bc,FBW
        add hl,bc
        ex de,hl
        ld a,(mh)
        dec a
        ld (mh),a
        jr nz,.row
        ret

; after erasing: the flag block into the back buffer (every frame while
; it's up, as status bar cells may have been copied over it)
flagscreens:
        ld a,(backpage)
        cp SCR0
        ld c,1
        jr z,1F
        ld c,2
1:      ld a,(fdirty)
        ld b,a
        and c
        jr nz,2F
        ld a,(fshow)
        or a
        ret z
2:      ld a,c
        cpl
        and b
        ld (fdirty),a
        ld a,(backpage)
        out (HMPR),a
        ld bc,(fbc)
        ld a,b
        ld b,FBW
        ld e,FBH
        ld hl,fcomp
        jp blitrect
