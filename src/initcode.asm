; ---------------------------------------------------------------------------
; Start up only: run once from savebuf (the cars' save-under space, not used
; till the first race), copied there from where it loaded (page 20)
; ---------------------------------------------------------------------------
initovl:
        call twcopy
        call scrxcopy
        ld c,SCR0               ; the bridge cover code into both screens
        call covcopy
        ld c,SCR1
        call covcopy
        ld c,SCR0               ; and its loops
        call cov2copy
        ld c,SCR1
        call cov2copy
                                ; (the results page's top module loads in place)
        ld hl,HISCLEN           ; the high score screen's code to the spare top
        ld (pccount),hl         ;  of the upgrade picture's pages
        ld a,HISCSRCPAGE
        ld hl,0
        ld c,UPGSRC
        ld de,0x6010
        call pcset
        ; fall into resinit

resinit:
        ld hl,0x8000+24592
        ld (lzend),hl
        ld hl,winlz
        ld a,WINPAGE
        call unpackfrom
        ld hl,upglz
        ld a,UPGSRC
        call unpackfrom
        ld hl,RESXLEN
        ld (pccount),hl
        ld a,RESXSRCPAGE
        ld hl,RESXSRCOFF
        ld c,RESPAGE
        ld de,RESX-0x8000
        call pcset
        ld hl,UPGXLEN
        ld (pccount),hl
        ld a,UPGXSRCPAGE
        ld hl,UPGXSRCOFF
        ld c,UPGPAGE
        ld de,UPGX-0x8000
        call pcset
        ld hl,GOLZLEN+GOTLEN    ; the game over picture (packed) over the
        ld (pccount),hl         ;  winner's, used now
        ld a,HISCSRCPAGE
        ld hl,0x2200
        ld c,WINLZPAGE
        ld de,WINLZOFF
        call pcset
        ld hl,BANKBLEN          ; music bank B (and the join screen) into pages 0-1
        ld (pccount),hl
        ld a,MUSBSRCPAGE
        ld hl,0
        ld c,0
        ld de,0
        jp pcset

covcopy:
        ld hl,COVLEN
        ld (pccount),hl
        ld a,HISCSRCPAGE
        ld hl,COVSRC
        ld de,cvcar-0x8000
        jp pcset

cov2copy:
        ld hl,COV2LEN
        ld (pccount),hl
        ld a,HISCSRCPAGE
        ld hl,COVSRC+COVLEN
        ld de,coverall-0x8000
        jp pcset

twcopy: ld a,TWPAGE
        out (HMPR),a
        ld hl,0x8000+TWOFF
        ld de,workbuf
        ld bc,TWLEN
        ldir
        ld a,SCR0
        call .put
        ld a,SCR1
.put:   out (HMPR),a
        ld hl,workbuf
        ld de,TWORG
        ld bc,TWLEN
        ldir
        ret

scrxcopy:
        ld a,SCRXPAGE
        out (HMPR),a
        ld hl,0x8000+SCRXOFF
        ld de,workbuf
        ld bc,SCRXLEN
        ldir
        ld a,SCR0
        call .put
        ld a,SCR1
.put:   out (HMPR),a
        ld hl,workbuf
        ld de,SCRX
        ld bc,SCRXLEN
        ldir
        ret
