; ---------------------------------------------------------------------------
; High scores: an overlay run at game over, from gatebuf. The menu picture is
; already showing (in BGPAGE). Each player who's made the table (best score
; first) turns the letter wheel for three initials, then the table shows.
; Steer turns the wheel, accelerate takes the letter at the top; DEL takes
; the last one back, END finishes (after the third letter the wheel turns to
; END by itself, but you still press it).
; ---------------------------------------------------------------------------
        MODULE hs
NSYM     equ 28                 ; A-Z, DEL, END
NPOS     equ NSYM*4             ; steps round the whole wheel
PANTOP   equ 96

        jp hiscentry            ; game over: initials, then the table
        jp hshowonly            ; from the menu: just the table

; an untouched copy of the menu picture (in the results page, free now) for
; clearing the panel back to
hkeep:  ld hl,24576
        ld (pccount),hl
        ld a,BGPAGE
        ld hl,0
        ld c,RESPAGE
        ld de,0
        call pcset
        ld a,BGPAGE
        out (HMPR),a
        ret

hshowonly:
        call hkeep
        jp hshow

hiscentry:
        call hkeep
        call hfail              ; "YOU FAILED TO QUALIFY... GAME OVER"
        xor a
        ld (hdone),a
.next:  ld a,0xff               ; best player left who makes the table
        ld (hbest),a
        ld hl,(hitab+4*5+3)     ; (the lowest score on it)
        ld (hbs),hl
        ld b,0
.p:     push bc
        ld a,b
        call hbit
        ld c,a
        ld a,(played)
        and c
        jr z,.n
        ld a,(hdone)
        and c
        jr nz,.n
        ld a,b
        call hscore
        ld de,(hbs)
        or a
        sbc hl,de
        jr c,.n
        jr z,.n
        add hl,de
        ld (hbs),hl
        pop bc
        push bc
        ld a,b
        ld (hbest),a
.n:     pop bc
        inc b
        ld a,b
        cp 3
        jr nz,.p
        ld a,(hbest)
        cp 0xff
        jr z,.table
        ld (hp),a
        call hbit
        ld hl,hdone
        or (hl)
        ld (hl),a
        call henter
        call hinsert
        jr .next
.table: ld a,UPGSRC             ; the table kept (in the copy the overlay
        out (HMPR),a            ;  comes from)
        ld hl,hitab
        ld de,0xe010+hitab-gatebuf
        ld bc,25
        ldir
        ld a,BGPAGE
        out (HMPR),a
        jp hshow

; the table (kept until the computer's switched off): initials, score
hitab:  db "SAM"
        dw 5000
        db "ACE"
        dw 4000
        db "PIT"
        dw 3000
        db "GAS"
        dw 2000
        db "ZIP"
        dw 1000

; A = player -> A = its bit
hbit:   push bc
        ld b,a
        inc b
        ld a,0x80
1:      rlca
        djnz 1B
        pop bc
        ret

; A = player -> HL = its score
hscore: ld e,a
        add a,a
        add a,e
        ld e,a
        ld d,0
        ld hl,pstat
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ret

; player (hp)'s initials (hini) and score into the table, in order
hinsert:
        ld a,(hp)
        call hscore
        ex de,hl                ; DE = score
        ld hl,hitab+3
        ld b,0
1:      ld a,(hl)               ; first entry it beats
        inc hl
        push hl
        ld h,(hl)
        ld l,a
        or a
        sbc hl,de
        pop hl
        jr c,2F
        inc hl
        inc hl
        inc hl
        inc hl
        inc b
        ld a,b
        cp 5
        jr nz,1B
        ret                     ; (can't happen: it was checked)
2:      push de
        ld a,4                  ; the ones below it down one
        sub b
        jr z,3F
        ld c,a                  ; (4 - place) * 5 bytes
        add a,a
        add a,a
        add a,c
        ld c,a
        push bc
        ld b,0
        ld hl,hitab+4*5-1
        ld de,hitab+5*5-1
        lddr
        pop bc
3:      ld a,b                  ; place * 5
        add a,a
        add a,a
        add a,b
        ld e,a
        ld d,0
        ld hl,hitab
        add hl,de
        ex de,hl
        ld hl,hini
        ld bc,3
        ldir
        pop hl
        ex de,hl
        ld (hl),e
        inc hl
        ld (hl),d
        ret

; ---------------------------------------------------------------------------
; one player's initials
henter:
        call blackpal           ; (dark till it's all drawn)
        ld a,BGPAGE             ; (the menu page: texts there first)
        out (HMPR),a
        ld a,MODE4|BGPAGE
        out (VMPR),a
        call hclear
        ld a,(hp)               ; "BLUE CAR  01806"
        add a,a
        ld e,a
        ld d,0
        ld hl,hnames
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld de,hbuf
1:      ld a,(hl)
        ldi
        or a
        jr nz,1B
        ld hl,hbuf              ; (the name, over the picture's cars)
        ld c,PANTOP-7
        call mcentre
        ld a,(hp)               ; the score in the middle of the wheel
        call hscore
        ld de,hbuf
        call hdec
        xor a
        ld (de),a
        ld hl,hbuf
        ld c,165
        call mcentre
        call hptr
        ld hl,24576             ; that onto both race screens: the wheel's
        ld (pccount),hl         ;  drawn on the one not showing, then shown
        ld a,BGPAGE
        ld hl,0
        ld c,SCR0
        ld de,0
        call pcset
        ld hl,24576
        ld (pccount),hl
        ld a,BGPAGE
        ld hl,0
        ld c,SCR1
        ld de,0
        call pcset
        ld a,SCR0
        ld (hbk),a
        ld hl,hini
        ld a,'-'
        ld (hl),a
        inc hl
        ld (hl),a
        inc hl
        ld (hl),a
        xor a
        ld (hlen),a
        ld (hpend),a
        ld (hpos),a
        ld (htgt),a
        call hinits
        ld a,0xff               ; (keys held from before don't count)
        ld (hkeys),a
        ld hl,1500              ; 30 seconds
        ld (htime),hl
        call hdraw
        ld a,BGPAGE             ; all there: the colours on
        call setpalp
.loop:  ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        ld hl,(htime)           ; out of time: as it stands
        dec hl
        ld (htime),hl
        ld a,h
        or l
        ret z
        ld a,(hp)
        call playerin
        ld b,a
        ld a,(hkeys)
        cpl
        and b
        ld c,a                  ; just pressed
        ld a,b
        ld (hkeys),a
        bit 2,c                 ; (accelerate while it's turning: taken
        jr z,1F                 ;  when it stops)
        ld a,1
        ld (hpend),a
1:      ld a,(hpos)
        ld e,a
        ld a,(htgt)
        cp e
        jr nz,.turn
        ld a,(hpend)
        or a
        jr nz,.press
        ld a,(htgt)
        bit 1,b                 ; right: on through the alphabet
        jr z,1F
        add a,4
        call hwrap
        ld (htgt),a
        jr .turn
1:      bit 0,b
        jr z,.loop
        sub 4
        call hwrap
        ld (htgt),a
.turn:  ld a,(htgt)             ; towards it the short way round: half a
        sub e                   ;  letter a step, one while it's more than
        jr nc,1F                ;  two letters away, two while more than
        add a,NPOS              ;  four (the spin to END)
1:      or a
        jr z,.loop
        ld c,2
        cp NPOS/2
        jr nc,2F
        cp 9
        jr c,4F
        ld c,4
        cp 17
        jr c,4F
        ld c,8
4:      ld a,e
        add a,c
        jr 3F
2:      ld b,a
        ld a,NPOS
        sub b
        cp 9
        jr c,5F
        ld c,4
        cp 17
        jr c,5F
        ld c,8
5:      ld a,e
        sub c
3:      call hwrap
        ld (hpos),a
        call hdraw
        jp .loop
.press: xor a
        ld (hpend),a
        ld a,(htgt)
        srl a
        srl a
        cp 26
        jr c,.letter
        ret nz                  ; END
        ld a,(hlen)             ; DEL
        or a
        jp z,.loop
        dec a
        ld (hlen),a
        ld e,a
        ld d,0
        ld hl,hini
        add hl,de
        ld (hl),'-'
        call hinits
        jp .loop
.letter:
        ld c,a
        ld a,(hlen)
        cp 3
        jp nc,.loop
        ld e,a
        ld d,0
        ld hl,hini
        add hl,de
        ld a,c
        add a,'A'
        ld (hl),a
        ld a,(hlen)
        inc a
        ld (hlen),a
        call hinits
        ld a,(hlen)
        cp 3
        jp nz,.loop
        ld a,27*4               ; three letters: round to END
        ld (htgt),a
        jp .loop

; A (a little under 0 or over the end) back round the wheel
hwrap:  cp 0x80
        jr c,1F
        add a,NPOS
        ret
1:      cp NPOS
        ret c
        sub NPOS
        ret

; the panel cleared, back to the picture
hclear: ld hl,(184-PANTOP+11)*128
        ld (pccount),hl
        ld a,RESPAGE
        ld hl,(PANTOP-10)*128
        ld c,BGPAGE
        ld de,(PANTOP-10)*128
        call pcset
        ld a,BGPAGE
        out (HMPR),a
        ret

; the initials so far, "A B -", on both screens
hinits: ld a,SCR0
        call .one
        ld a,SCR1
.one:   out (HMPR),a
        ld a,0x22
        ld b,112
        ld c,8
        ld e,12
        ld l,PANTOP+14
        call mclear
        ld hl,hini
        ld de,hbuf
        ld b,3
1:      ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,' '
        ld (de),a
        inc de
        djnz 1B
        dec de
        xor a
        ld (de),a
        ld hl,hbuf
        ld c,PANTOP+14
        jp mcentre

; the marker over the top of the wheel (drawn in BGPAGE, before the copies)
hptr:   ld a,PANTOP+26
        ld e,9
1:      push af
        call hrowa
        ld a,128
        ld d,e
        srl d
        sub d
        ld b,a
        add a,e
        ld c,a
        ld d,0xff
        call hline
        pop af
        inc a
        dec e
        dec e
        bit 7,e
        jr z,1B
        ret

; HL = the address of the start of row A (and in hrb)
hrowa:  ld h,a
        ld l,0
        srl h
        rr l
        set 7,h
        ld (hrb),hl
        ret

; ---------------------------------------------------------------------------
; the wheel at (hpos): tyre, edges, kerb stripes, then the letters
hdraw:  ld a,(hbk)
        out (HMPR),a
        call .all
        ld a,(hbk)              ; show it; draw on the other next time
        or MODE4
        out (VMPR),a
        ld a,(hbk)
        xor SCR0^SCR1
        ld (hbk),a
        ret
.all:   ld hl,wrows
        ld a,WTOP
        ld (hrow),a
        ld b,WROWS
.r:     push bc
        push hl
        ld a,(hrow)
        call hrowa
        pop hl
        ld de,hke
        ld bc,6
        ldir                    ; ke ko kk kb kl, runs
        ld (hrun),hl
        ld d,0x00               ; black outer edge
        ld a,(hke)
        ld e,a
        ld a,(hko)
        call hpair
        ld d,0x88               ; tyre
        ld a,(hkk)
        ld e,a
        ld a,(hkb)
        call hpair
        ld d,0xaa               ; light inner edge
        ld a,(hkb)
        ld e,a
        ld a,(hkl)
        call hpair
        ld a,(hnr)
        or a
        jr z,.rd
        ld a,(hko)              ; kerb, left: from the outside in
        neg
        add a,128
        ld (hxw),a
        ld hl,(hrun)
        ld a,(hnr)
        ld b,a
.lr:    push bc
        ld e,(hl)
        inc hl
        ld a,(hl)
        inc hl
        push hl
        call hstripe
        call hrun1
        pop hl
        pop bc
        djnz .lr
        ld a,(hkk)              ; and right, mirrored
        add a,128
        ld (hxw),a
        ld a,(hnr)
        ld b,a
.rr:    push bc
        dec hl
        ld c,(hl)
        dec hl
        ld e,(hl)
        push hl
        ld a,3
        sub c
        call hstripe
        call hrun1
        pop hl
        pop bc
        djnz .rr
.rd:    ld hl,(hrun)
        ld a,(hnr)
        add a,a
        ld e,a
        ld d,0
        add hl,de
        ld a,(hrow)
        inc a
        ld (hrow),a
        pop bc
        dec b
        jp nz,.r
        jp hletters

; E pixels from (hxw) in colour D
hrun1:  ld a,(hxw)
        ld b,a
        add a,e
        ld c,a
        ld (hxw),a
        ld hl,(hrb)
        jp hline

; A = stripe class -> D = its colour now (yellow or black)
hstripe:
        ld d,a
        ld a,(hpos)
        add a,d
        and 3
        cp 2
        ld d,0xff
        ret c
        ld d,0
        ret

; colour D from half-width A out to half-width E, both sides of the middle
hpair:  cp e
        ret nc
        push af
        ld a,128
        sub e
        ld b,a
        pop af
        push af
        neg
        add a,128
        ld c,a
        ld hl,(hrb)
        call hline
        pop af
        add a,128
        ld b,a
        ld a,e
        add a,128
        ld c,a
        ld hl,(hrb)
        ; fall into hline

; row HL, pixels B to C-1 in colour D (both nibbles)
hline:  ld a,b
        cp c
        ret nc
        push de
        push hl
        srl a
        add a,l
        ld l,a
        bit 0,b
        jr z,1F
        ld a,(hl)
        and 0xf0
        ld e,a
        ld a,d
        and 0x0f
        or e
        ld (hl),a
        inc hl
        inc b
1:      ld a,c
        sub b
        jr z,3F
        ld e,a
        srl a
        jr z,2F
4:      ld (hl),d
        inc hl
        dec a
        jr nz,4B
2:      bit 0,e
        jr z,3F
        ld a,(hl)
        and 0x0f
        ld e,a
        ld a,d
        and 0xf0
        or e
        ld (hl),a
3:      pop hl
        pop de
        ret

; the letters in view round the top of the wheel
hletters:
        ld a,-7
.d:     ld (hd),a
        add a,a                 ; step = 4d - (hpos & 3)
        add a,a
        ld c,a
        ld a,(hpos)
        and 3
        ld b,a
        ld a,c
        sub b
        add a,KMAX              ; (0 .. 2*KMAX in view)
        cp 2*KMAX+1
        jp nc,.nx
        ld (hk),a
        add a,a
        ld e,a
        ld d,0
        ld hl,wslots
        add hl,de
        ld a,(hl)
        ld (hxw),a               ; centre x
        inc hl
        ld a,(hl)
        ld (hyw),a               ; top row
        ld a,(hpos)             ; which symbol: (hpos/4 + d) round the wheel
        srl a
        srl a
        ld b,a
        ld a,(hd)
        add a,b
        jp p,1F
        add a,NSYM
1:      cp NSYM
        jr c,2F
        sub NSYM
2:      cp 26
        jr nc,3F
        add a,'A'
        call mglyph
        ld b,0
        jr 4F
3:      ld hl,wdel
        jr z,5F
        ld hl,wend
5:      ld b,3                  ; (small: a bit lower)
4:      push bc                 ; yellow at the top, light grey elsewhere
        ld a,(hk)
        sub KMAX-2
        cp 5
        ld a,15
        jr c,6F
        ld a,10
6:      call hrecol
        pop bc
        ld a,(hyw)
        add a,b
        ld c,a
        ld a,(hl)               ; width in bytes
        srl a
        ld b,a
        ld a,(hxw)
        srl a
        sub b
        ld b,a
        call mdraw
.nx:    ld a,(hd)
        inc a
        cp 8
        jp nz,.d
        ret

; HL -> glyph (width, rows, mask/ink pairs): a copy in buf2k+256 with its
; colours (all but black) made A; HL = the copy
hrecol: ld (hcol),a
        ld de,buf2k+256
        ld a,(hl)
        ld c,a
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld b,a
        ld (de),a
        inc hl
        inc de
.r:     push bc
        ld b,c
.p:     ld a,(hl)               ; mask
        ld (de),a
        inc de
        inc hl
        ld c,a
        ld a,(hl)               ; ink
        inc hl
        push hl
        ld h,a
        ld a,c                  ; left pixel: see-through or black stays
        and 0xf0
        jr nz,1F
        ld a,h
        and 0xf0
        jr z,1F
        ld a,(hcol)
        rlca
        rlca
        rlca
        rlca
        jr 2F
1:      ld a,h
        and 0xf0
2:      ld l,a
        ld a,c                  ; and the right
        and 0x0f
        jr nz,3F
        ld a,h
        and 0x0f
        jr z,3F
        ld a,(hcol)
        jr 4F
3:      ld a,h
        and 0x0f
4:      or l
        ld (de),a
        inc de
        pop hl
        djnz .p
        pop bc
        djnz .r
        ld hl,buf2k+256
        ret
hcol:   db 0
hk:     db 0
hch:    db 0

; HL -> 5 digits at DE (DE moves on)
hdec:   ld bc,-10000
        call .dg
        ld bc,-1000
        call .dg
        ld bc,-100
        call .dg
        ld bc,-10
        call .dg
        ld bc,-1
.dg:    ld a,'0'-1
1:      inc a
        add hl,bc
        jr c,1B
        sbc hl,bc
        ld (de),a
        inc de
        ret

; ---------------------------------------------------------------------------
; the table, until a key or 8 seconds
hshow:  call blackpal
        ld a,BGPAGE
        out (HMPR),a
        ld a,MODE4|BGPAGE
        out (VMPR),a
        call hclear
        ld a,15                 ; (yellow in the menu picture)
        ld (htcol),a
        ld hl,htitle
        ld c,PANTOP-5
        call mcentre
        xor a
        ld (htcol),a
        ld hl,hitab
        ld c,PANTOP+17
        ld b,'1'
.e:     push bc
        push hl
        ld a,b                  ; place
        ld (hbuf),a
        xor a
        ld (hbuf+1),a
        ld hl,hbuf
        ld b,34
        call hdigits
        pop hl
        pop bc
        push bc
        push hl
        ld de,hbuf              ; initials
        ld bc,3
        ldir
        xor a
        ld (de),a
        pop hl
        pop bc
        push bc
        push hl
        push hl
        ld hl,hbuf
        ld b,44
        call mtext
        pop hl
        inc hl
        inc hl
        inc hl
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld de,hbuf
        call hdec
        xor a
        ld (de),a
        pop hl
        pop bc
        push bc
        push hl
        ld hl,hbuf
        ld b,70
        call hdigits
        pop hl
        ld de,5
        add hl,de
        pop bc
        ld a,c
        add a,14
        ld c,a
        inc b
        ld a,b
        cp '6'
        jr nz,.e
        ld a,BGPAGE             ; all there: the colours on
        call setpalp
        ld hl,400
        ld (htime),hl
1:      xor a                   ; (let go of everything first)
        in a,(0xfe)
        and 0x1f
        cp 0x1f
        jr nz,1B
.w:     ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        xor a
        in a,(0xfe)
        and 0x1f
        cp 0x1f
        ret nz
        ld hl,(htime)
        dec hl
        ld (htime),hl
        ld a,h
        or l
        jr nz,.w
        ret

; digits HL (0-terminated) at column B, row C, each in a cell as wide as a
; '0' (so a '1', narrower, sits in the middle of its cell)
hdigits:
        ld a,(hl)
        inc hl
        or a
        ret z
        push hl
        push bc
        ld (hch),a
        call mglyph
        ld a,(hch)
        cp '1'
        jr nz,1F
        inc b
1:      push bc
        call mdraw
        pop bc
        pop bc
        ld a,b
        add a,5
        ld b,a
        pop hl
        jr hdigits

; game over: its own picture (unpacked into SCR0 by hiscrun), the wrecked
; car in the last player's colour; "YOU FAILED / TO QUALIFY..." in white and
; the pit board's times (gotimes) and "GAME OVER" flashing yellow and
; white, for five seconds (a key, after the first second, moves on)
GOTOP    equ 14
GOCX     equ 34                 ; (the text's centre, in bytes)
hfail:  call blackpal
        ld hl,GOTLEN            ; the board's code and numbers into the
        ld (pccount),hl         ;  picture page's spare top
        ld a,WINLZPAGE
        ld hl,WINLZOFF+GOLZLEN
        ld c,SCR0
        ld de,gotimes-0x8000
        call pcset
        ld a,SCR0
        out (HMPR),a
        ld a,MODE4|SCR0
        out (VMPR),a
        ld a,GOCX
        ld (hcentre),a
        ld a,15                 ; (white in this picture)
        ld (htcol),a
        ld hl,hfail1
        ld c,GOTOP
        call mcentre
        ld hl,hfail2
        ld c,GOTOP+16
        call mcentre
        xor a
        ld (htcol),a
        ld a,(lasthum)          ; whose car: the best scorer still in at the end
        ld c,a
        ld b,0
        ld a,1                  ; (red if nobody)
        ld (hbest),a
        ld hl,0
        ld (hbs),hl
.w:     ld a,b
        call hbit
        and c
        jr z,.wn
        push bc
        ld a,b
        call hscore
        ld de,(hbs)
        or a
        sbc hl,de
        jr c,.wl
        add hl,de
        ld (hbs),hl
        pop bc
        ld a,b
        ld (hbest),a
        jr .wn
.wl:    pop bc
.wn:    inc b
        ld a,b
        cp 3
        jr nz,.w
        ld a,(hbest)            ; the board
        call gotimes
        ld a,SCR0               ; the picture's colours, the car's three changed
        call setpalp            ;  (and so the player's dot)
        ld a,(hbest)
        ld e,a
        add a,a
        add a,e
        ld e,a
        ld d,0
        ld hl,hcarcols
        add hl,de
        ld bc,6*256+CLUT
1:      ld a,(hl)
        out (c),a
        inc hl
        inc b
        ld a,b
        cp 9
        jr nz,1B
        ld hl,250               ; five seconds (keys from the second one)
        ld (htime),hl
.f:     ld a,(htime)            ; yellow, then white, every 8 frames
        and 7
        jr nz,2F
        ld a,(htime)
        and 8
        ld a,11
        jr z,1F
        ld a,15
1:      ld (htcol),a
        ld hl,hover
        ld c,GOTOP+44
        call mcentre
        xor a
        ld (htcol),a
2:      call hfwait
        ld hl,(htime)
        ld de,200
        or a
        sbc hl,de
        jr nc,3F
        xor a
        in a,(0xfe)
        and 0x1f
        cp 0x1f
        jr nz,.x
3:
        ld hl,(htime)
        dec hl
        ld (htime),hl
        ld a,h
        or l
        jr nz,.f
.x:     ld a,64
        ld (hcentre),a
        ret
; the car's three reds for blue, red, yellow
hcarcols: db 16,17,25, 32,34,42, 96,102,110
hfwait: ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        ret
hfail1: db "YOU FAILED",0
hfail2: db "TO QUALIFY...",0
hover:  db "GAME OVER",0
htcol:  db 0                    ; (text colour: 0 as drawn)

htitle: db "HIGH SCORES",0
hnames: dw hn0,hn1,hn2
hn0:    db "BLUE CAR",0
hn1:    db "RED CAR",0
hn2:    db "YELLOW CAR",0

hp:     db 0
hbk:    db 0
hpend:  db 0
hdone:  db 0
hbest:  db 0
hbs:    dw 0
hlen:   db 0
hini:   ds 3
hpos:   db 0
htgt:   db 0
hkeys:  db 0
htime:  dw 0
hrow:   db 0
hrb:    dw 0
hke:    db 0
hko:    db 0
hkk:    db 0
hkb:    db 0
hkl:    db 0
hnr:    db 0
hrun:   dw 0
hxw:    db 0
hyw:    db 0
hd:     db 0
hbuf:   ds 24

; text and fill (as the menu's)
mclear: ld h,l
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
mcentre:
        push hl
        push bc
        ld b,0
1:      ld a,(hl)
        inc hl
        or a
        jr z,2F
        push hl
        call mglyph
        ld a,b
        jr nc,3F
        add a,(hl)
        jr 4F
3:      add a,2
4:      ld b,a
        pop hl
        jr 1B
2:      db 0x3e             ; ld a,(the centre)
hcentre: db 64
        srl b
        sub b
        ld b,a
        pop de
        ld c,e
        pop hl
mtext:  ld a,(hl)
        inc hl
        or a
        ret z
        push hl
        push bc
        call mglyph
        pop bc
        jr nc,1F
        ld a,(htcol)            ; (in a colour)
        or a
        jr z,3F
        push bc
        call hrecol
        pop bc
3:      push hl
        push bc
        call mdraw
        pop bc
        pop hl
        ld a,b
        add a,(hl)
        ld b,a
        jr 2F
1:      inc b
        inc b
2:      pop hl
        jr mtext
mglyph: push bc
        ld hl,fontchars
        ld c,0
1:      cp (hl)
        jr z,2F
        inc hl
        inc c
        ld e,a
        ld a,(hl)
        or a
        ld a,e
        jr nz,1B
        pop bc
        or a
        ret
2:      ld l,c
        ld h,0
        add hl,hl
        ld de,fontptrs
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        pop bc
        scf
        ret

        include "hisc.inc"
        ENDMODULE
