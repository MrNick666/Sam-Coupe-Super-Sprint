; ---------------------------------------------------------------------------
; Status bar: a panel each for the red, blue and yellow cars (the labels and
; spanner icons are part of the track picture). Each panel has 7 cells:
; five score digits, the spanner count and the lap. One cell is redrawn per
; frame at most, into the picture, then copied into each screen after its
; cars have been erased.
; ---------------------------------------------------------------------------
NCELLS   equ 21

; per colour car (0 blue, 1 red, 2 yellow): score (2 bytes), spanners.
; Kept from race to race.
pstat:    ds 9
hudshown: ds NCELLS             ; what each cell shows (255: needs drawing)
hudd:     ds NCELLS             ; bit 0: screen 0 needs it, bit 1: screen 1
hpanel:   db 0
hwant:    ds 7

; at track load, just after unpacking the picture
hudinit:
        ld hl,0x8000+BGXOFF     ; glyphs and sprites into the picture page,
        ld de,BGX               ; 1K at a time (workbuf holds the bridges)
        ld bc,BGXLEN
.chunk: push bc
        ld a,b                  ; this chunk: min(BC, 512)
        cp 2
        jr c,1F
        ld bc,512
1:      push bc
        ld a,BGXPAGE
        out (HMPR),a
        push de
        ld de,buf2k
        ldir                    ; HL moves on
        pop de
        pop bc
        push hl
        push bc
        ld a,BGPAGE
        out (HMPR),a
        ld hl,buf2k
        ldir                    ; DE moves on
        pop bc
        pop hl
        ex (sp),hl              ; HL = what's left
        or a
        sbc hl,bc
        ld b,h
        ld c,l
        pop hl
        ld a,b
        or c
        jr nz,.chunk
        ld a,BGPAGE
        out (HMPR),a
        ld ix,hudcells          ; keep the picture under every cell
        ld b,NCELLS
.k:     push bc
        call cellrect
        call grabrect
        ld de,6
        add ix,de
        pop bc
        djnz .k
        ld hl,hudshown          ; draw every cell now
        ld b,NCELLS
1:      ld (hl),255
        inc hl
        djnz 1B
        ld b,NCELLS+3
1:      push bc
        call hudstep1
        pop bc
        djnz 1B
        xor a
        ld (hudpend),a
        ld hl,hudd              ; (the screens get the whole picture)
        ld b,NCELLS
1:      ld (hl),0
        inc hl
        djnz 1B
        ret

; cell IX: A = row, C = byte column, B = width, E = rows, HL = saved picture
cellrect:
        ld c,(ix+0)
        ld a,(ix+1)
        ld b,(ix+2)
        ld e,(ix+3)
        ld l,(ix+4)
        ld h,(ix+5)
        ret

; once a frame: look at the next panel, redraw its first out-of-date cell
hudstep:
        ld a,(ticks)            ; every other frame is plenty
        and 1
        ret nz
hudstep1:
        ld a,(hpanel)
        inc a
        cp 3
        jr c,1F
        xor a
1:      ld (hpanel),a
        call hudvals
        ld a,(hpanel)           ; HL -> shown values for this panel
        ld c,a
        add a,a
        add a,a
        add a,a
        sub c                   ; *7
        ld c,a                  ; C = first cell number
        ld e,a
        ld d,0
        ld hl,hudshown
        add hl,de
        ld de,hwant
        ld b,0
.c:     ld a,(de)
        cp (hl)
        jr nz,.draw
        inc hl
        inc de
        inc b
        ld a,b
        cp 7
        jr c,.c
        ret
.draw:  ld (hl),a               ; A = value, B = cell in panel, C = first cell
        ld (hval),a
        ld a,b
        ld (hcell),a
        add a,c
        ld e,a                  ; E = cell number
        ld d,0
        ld hl,hudd
        add hl,de
        ld (hl),3               ; both screens will need it
        ld hl,hudpend
        inc (hl)
        inc (hl)
        ld l,e
        ld h,0
        add hl,hl
        add hl,de
        add hl,hl               ; *6
        ld de,hudcells
        add hl,de
        push hl
        pop ix
        ld a,BGPAGE             ; put the picture back...
        out (HMPR),a
        call cellrect
        call blitrect
        ld a,(hval)             ; ...and the digit on it
        cp 10
        ret nc                  ; (a blank)
        ld e,a
        ld d,0
        ld a,(hcell)
        cp 5
        jr nz,.big
        ld hl,SMALLG            ; spanner count
        ld bc,SMALLSZ
        jr .glyph
.big:   ld hl,BIGG              ; score / lap, in this panel's colour
        ld bc,BIGSET
        ld a,(hpanel)
        or a
        jr z,2F
1:      add hl,bc
        dec a
        jr nz,1B
2:      ld bc,BIGSZ
.glyph: ld a,e
        or a
        jr z,2F
1:      add hl,bc
        dec a
        jr nz,1B
2:      ld b,(ix+0)
        ld c,(ix+1)
        jp mdraw

; hwant = what panel (hpanel) should show
hudvals:
        ld a,(hpanel)
        ld e,a
        ld d,0
        ld hl,hudpcar
        add hl,de
        ld a,(hl)               ; car number
        ld (hcar),a
        ld e,a                  ; pstat + car*3
        add a,a
        add a,e
        ld e,a
        ld hl,pstat
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)               ; spanners (shows up to 9)
        cp 10
        jr c,1F
        ld a,9
1:      ld (hwant+5),a
        ex de,hl                ; HL = score
        ld de,hwant
        ld a,1                  ; still leading blanks
        ld (hlead),a
        ld bc,-10000
        call .dig
        ld bc,-1000
        call .dig
        ld bc,-100
        call .dig
        ld bc,-10
        call .dig
        ld a,l
        ld (de),a               ; units, always shown
        ld a,(hcar)             ; lap (1 to LAPS)
        call carix
        ld a,(ix+C_LAP)
        or a
        jr nz,1F
        inc a
1:      cp LAPS+1
        jr c,1F
        ld a,LAPS
1:      ld (hwant+6),a
        ret
.dig:   ld a,-1
1:      inc a
        add hl,bc
        jr c,1B
        sbc hl,bc
        or a
        jr z,2F
        push af
        xor a
        ld (hlead),a
        pop af
2:      push af
        ld a,(hlead)
        or a
        jr z,3F
        pop af
        ld a,10                 ; leading zero: blank
        jr 4F
3:      pop af
4:      ld (de),a
        inc de
        ret

; after erasing: status bar cells that changed, into the back buffer
hudscreens:
        ld a,(hudpend)
        or a
        ret z
        ld a,(backpage)
        cp SCR0
        ld c,1
        jr z,1F
        ld c,2
1:      ld hl,hudd
        ld ix,hudcells
        ld b,NCELLS
.s:     ld a,(hl)
        and c
        jr z,.n
        ld a,c
        cpl
        and (hl)
        ld (hl),a
        push hl
        ld hl,hudpend
        dec (hl)
        pop hl
        push bc
        push hl
        call cellrect
        call bgcopy
        pop hl
        pop bc
.n:     inc hl
        ld de,6
        add ix,de
        djnz .s
        ret

; copy a block (row A, byte column C, B bytes x E rows) from the picture
; into the back buffer
bgcopy: push af
        push bc
        push de
        ld a,BGPAGE
        out (HMPR),a
        pop de
        pop bc
        pop af
        push af
        push bc
        push de
        ld hl,buf2k
        call grabrect
        ld a,(backpage)
        out (HMPR),a
        pop de
        pop bc
        pop af
        ld hl,buf2k
        jp blitrect

hudpend:  db 0               ; cell copies still to do
hval:     db 0
hcell:    db 0
hcar:     db 0
hlead:    db 0
