; MSX1 SCREEN 2 cartridge. The demo owns the VDP after boot.
VDP_DATA     equ $98
VDP_CONTROL  equ $99
STAR_X       equ $C000
SCROLL_PHASE equ $C041
MESSAGE_POS  equ $C042
FADE_TICK    equ $C044
FADE_LEVEL   equ $C046
SCROLL_BUFFER equ $C100
NAME_TABLE   equ $1800
SPRITE_TABLE equ $1B00
SPRITE_PATTERNS equ $3800
SCROLL_ROW   equ $1700
SCROLL_COLOR equ $3700
LOGO_Y       equ 79       ; SAT Y is one less than the first sprite line.
LOGO_COLOR   equ 13       ; Magenta in the TMS9918 palette.

    macro SEND_MASKED_ROW maskReg
    ld a,(hl)
    and maskReg
    out (VDP_DATA),a
    inc hl
    endm

    org $4000
    db "AB"
    dw Start, 0, 0, 0, 0, 0, 0

Start:
    di
    ld hl,VdpRegisters
    ld c,$80
.setRegister:
    ld a,(hl)
    out (VDP_CONTROL),a
    ld a,c
    out (VDP_CONTROL),a
    inc hl
    inc c
    ld a,c
    cp $88
    jr nz,.setRegister

    ; Clear the pattern table and the color table.
    ld hl,0
    call SetWriteAddress
    ld bc,$1800
    call ClearVram
    ld hl,$2000
    call SetWriteAddress
    ld bc,$1800
    call ClearVram

    ; SCREEN 2 uses a separate set of 256 patterns in each 64-line band.
    ld hl,NAME_TABLE
    call SetWriteAddress
    ld b,3
    xor a
.nameEntry:
    out (VDP_DATA),a
    inc a
    jr nz,.nameEntry
    djnz .nameEntry

    ld hl,SPRITE_PATTERNS
    call SetWriteAddress
    ld hl,LogoPatterns
    ld bc,LogoPatternsEnd - LogoPatterns
.copyLogoPatterns:
    ld a,(hl)
    out (VDP_DATA),a
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,.copyLogoPatterns

    xor a
    ld (SCROLL_PHASE),a
    ld (FADE_TICK),a
    ld (FADE_TICK+1),a
    ld (FADE_LEVEL),a
    ld hl,Message
    ld (MESSAGE_POS),hl
    ld hl,SCROLL_BUFFER
    ld de,SCROLL_BUFFER + 1
    ld bc,255
    ld (hl),0
    ldir

    ld hl,SCROLL_COLOR
    call SetWriteAddress
    ld b,0
.scrollColor:
    ld a,$F1
    out (VDP_DATA),a
    djnz .scrollColor
    call DrawLogo

    ld ix,STAR_X
    ld iy,Stars
    ld b,StarCount
.copyX:
    ld a,(iy+0)
    ld (ix+0),a

    ; Set the star's scanline colors across all 32 tiles once.
    ld h,(iy+2)
    set 5,h
    ld e,0
.starColor:
    ld l,(iy+1)
    call SetStarAddress
    ld a,(iy+4)
    call WriteStarRows
    ld a,e
    add a,8
    ld e,a
    jr nc,.starColor

    inc ix
    ld de,StarRecordSize
    add iy,de
    djnz .copyX

    ld a,$C3             ; Display on, 16x16 sprites at 2x, VDP IRQ off.
    out (VDP_CONTROL),a
    ld a,$81
    out (VDP_CONTROL),a
    in a,(VDP_CONTROL)   ; Discard the pending VBlank from initialization.

Frame:
.waitVBlank:
    in a,(VDP_CONTROL)
    rlca
    jr nc,.waitVBlank

    call UpdateFade
    call DrawLogo

    ; Update stars in scanline order before sending the bottom text row.
    ld ix,STAR_X
    ld iy,Stars
    ld b,StarCount
.updateStar:
    ld l,(iy+1)
    ld h,(iy+2)
    ld e,(ix+0)
    xor a
    ld d,a
    call WriteStar      ; Erase the previous block.

    ld a,e
    sub (iy+3)
    ld e,a
    ld (ix+0),a         ; Unsigned wrap re-enters from the right edge.

    ld a,(FADE_LEVEL)
    cp (iy+5)
    jr c,.nextStar

    ld a,e
    push hl
    and 7
    add a,a
    bit 0,(iy+6)
    jr z,.maskOffset
    or 16
.maskOffset:
    ld l,a
    ld h,0
    push bc
    ld bc,StarMasks
    add hl,bc
    pop bc
    ld a,(hl)
    inc hl
    ld d,(hl)
    pop hl
    call WriteStar

.nextStar:
    inc ix
    ld de,StarRecordSize
    add iy,de
    djnz .updateStar
    call ScrollText
FrameComplete:
    jr Frame

DrawLogo:
    ld hl,SPRITE_TABLE
    call SetWriteAddress
    ld a,(FADE_LEVEL)
    add a,a
    add a,a
    add a,a
    add a,a
    ld e,a              ; Sixteen 8x8 patterns per fade level.
    ld hl,LogoAttributes
    ld b,4
.sprite:
    ld a,LOGO_Y
    out (VDP_DATA),a
    ld a,(hl)
    out (VDP_DATA),a
    inc hl
    ld a,(hl)
    add a,e
    out (VDP_DATA),a
    inc hl
    ld a,(hl)
    out (VDP_DATA),a
    inc hl
    djnz .sprite
    ld a,208
    out (VDP_DATA),a
    ret

; Look up the coverage level every eight frames over a 512-frame loop.
UpdateFade:
    ld hl,(FADE_TICK)
    ld d,h
    ld e,l
    inc hl
    ld (FADE_TICK),hl
    ld a,d
    rrca
    ld a,e
    rra
    rrca
    rrca
    and 63
    ld e,a
    ld d,0
    ld hl,FadeTimeline
    add hl,de
    ld a,(hl)
    ld (FADE_LEVEL),a
    ret

ScrollText:
    ld a,(SCROLL_PHASE)
    ld e,a
    inc a
    and 7
    ld (SCROLL_PHASE),a
    ld d,0
    ld hl,PixelMasks
    add hl,de
    ld c,(hl)

    ld hl,(MESSAGE_POS)
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld a,(SCROLL_PHASE)
    or a
    jr nz,.shift
    ld a,(hl)
    inc hl
    or (hl)
    dec hl
    jr nz,.savePosition
    ld hl,Message
.savePosition:
    ld (MESSAGE_POS),hl
.shift:
    ex de,hl             ; HL points to the eight scanlines of the glyph.
    ld ix,SCROLL_BUFFER + 128
    ld b,8
ScrollScanline:
    ld a,(hl)
    and c
    neg                  ; Carry is the pixel entering from the right.
ScrollColumn = 120
    dup 32
    rl (ix+ScrollColumn)
ScrollColumn = ScrollColumn - 8
    edup
    inc ix
    inc hl
    dec b
    jp nz,ScrollScanline

    ld hl,SCROLL_ROW
    call SetWriteAddress
    ld a,(FADE_LEVEL)
    add a,a
    add a,a
    ld e,a
    ld d,0
    ld hl,DitherMasks
    add hl,de
    ld b,(hl)
    inc hl
    ld c,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld e,(hl)
    ; Move the dither with the glyphs so their texture does not shimmer.
    ld a,(SCROLL_PHASE)
    and 3
    jr z,.masksReady
.rotateMasks:
    rlc b
    rlc c
    rlc d
    rlc e
    dec a
    jr nz,.rotateMasks
.masksReady:
    ld hl,SCROLL_BUFFER
.sendTile:
    ; Four masks repeat over eight rows. Each byte has at least 29 T-states
    ; between VDP writes, even when the screen is actively being drawn.
    SEND_MASKED_ROW b
    SEND_MASKED_ROW c
    SEND_MASKED_ROW d
    SEND_MASKED_ROW e
    SEND_MASKED_ROW b
    SEND_MASKED_ROW c
    SEND_MASKED_ROW d
    SEND_MASKED_ROW e
    ld a,l
    or a
    jr nz,.sendTile
    ret

; HL is the first pattern row at x=0 and E is x. A is the first tile's
; mask, and D supplies the next tile's mask when the star straddles tiles.
WriteStar:
    ld c,a
    ld a,e
    and $F8
    or l
    out (VDP_CONTROL),a
    ld a,h
    or $40
    out (VDP_CONTROL),a
    ld a,c
    nop
    call WriteStarRows

    ld a,e
    and 7
    cp 7
    jr z,.split
    cp 6
    ret nz
    bit 0,(iy+6)
    ret z
.split:
    ld a,e
    add a,2             ; Pixels past x=255 wrap to the first tile.
    and $F8
    or l
    out (VDP_CONTROL),a
    ld a,h
    or $40
    out (VDP_CONTROL),a
    ld a,d
    nop
WriteStarRows:
    out (VDP_DATA),a
    nop
    nop
    nop
    nop
    out (VDP_DATA),a
    bit 0,(iy+6)
    ret z
    nop
    nop
    out (VDP_DATA),a
    ret

SetStarAddress:
    ld a,e
    and $F8
    or l
    ld l,a
SetWriteAddress:
    ld a,l
    out (VDP_CONTROL),a
    ld a,h
    or $40
    out (VDP_CONTROL),a
    ret

ClearVram:
.loop:
    xor a
    out (VDP_DATA),a
    dec bc
    ld a,b
    or c
    jr nz,.loop
    ret

VdpRegisters:
    db $02,$80,$06,$FF,$03,$36,$07,$01

PixelMasks:
    db $80,$40,$20,$10,$08,$04,$02,$01

StarMasks:
    ; Each pair covers the current tile and, when split, the next tile.
    db $C0,0,$60,0,$30,0,$18,0,$0C,0,$06,0,$03,0,$01,$80
    db $E0,0,$70,0,$38,0,$1C,0,$0E,0,$07,0,$03,$80,$01,$C0

; Each star owns its scanlines within a single tile row.
; The three interleaved layers differ in color and speed in pixels per frame.
    macro STAR x,y,speed,color,size
    assert size == 2 || size == 3
    assert (y & 7) + size <= 8 && y + size <= 184
    db x
    dw (y / 8) * 256 + (y & 7)
    db speed,color * 16 + 1,((x + y * 3) & 7) + 1
    db size
    endm

Stars:
    STAR 45,5,1,4,2
    STAR 209,9,2,7,2
    STAR 100,13,3,15,3
    STAR 140,19,1,4,2
    STAR 63,22,2,7,2
    STAR 244,27,3,15,2
    STAR 13,30,1,4,2
    STAR 182,36,2,7,2
    STAR 75,40,3,15,3
    STAR 249,44,1,4,2
    STAR 28,48,2,7,2
    STAR 160,52,3,15,2
    STAR 118,58,1,4,2
    STAR 223,62,2,7,2
    STAR 50,67,3,15,3
    STAR 191,72,1,4,2
    STAR 91,76,2,7,2
    STAR 31,80,3,15,2
    STAR 62,84,1,4,2
    STAR 154,88,2,7,2
    STAR 210,92,3,15,3
    STAR 2,96,1,4,2
    STAR 120,101,2,7,2
    STAR 254,106,3,15,2
    STAR 231,110,1,4,2
    STAR 35,115,2,7,2
    STAR 81,117,3,15,3
    STAR 132,123,1,4,2
    STAR 195,128,2,7,2
    STAR 17,133,3,15,2
    STAR 168,137,1,4,2
    STAR 77,141,2,7,2
    STAR 146,145,3,15,3
    STAR 41,150,1,4,2
    STAR 198,155,2,7,2
    STAR 101,157,3,15,2
    STAR 218,165,1,4,2
    STAR 11,169,2,7,2
    STAR 60,173,3,15,3
    STAR 109,177,1,4,2
    STAR 152,179,2,7,2
    STAR 223,181,3,15,2     ; The final eight scanlines belong to the scroller.
StarRecordSize equ 7
StarCount equ ($ - Stars) / StarRecordSize

FadeTimeline:
    db 0,1,2,3,4,5,6,7
    dup 48
    db 8
    edup
    db 7,6,5,4,3,2,1,0

; Four rows of a 4x4 Bayer mask, with two ranks added at each level.
    macro SET_DITHER_MASKS level
Dither0 = ((level > 0) & $88) | ((level > 4) & $44) | ((level > 1) & $22) | ((level > 5) & $11)
Dither1 = ((level > 6) & $88) | ((level > 2) & $44) | ((level > 7) & $22) | ((level > 3) & $11)
Dither2 = ((level > 1) & $88) | ((level > 5) & $44) | ((level > 0) & $22) | ((level > 4) & $11)
Dither3 = ((level > 7) & $88) | ((level > 3) & $44) | ((level > 6) & $22) | ((level > 2) & $11)
    endm

DitherMasks:
DitherLevel = 0
    dup 9
    SET_DITHER_MASKS DitherLevel
    db Dither0,Dither1,Dither2,Dither3
DitherLevel = DitherLevel + 1
    edup

; Two letters share each of the four hardware sprites on a scanline.
LogoAttributes:
    db 64,0,LOGO_COLOR
    db 96,4,LOGO_COLOR
    db 128,8,LOGO_COLOR
    db 160,12,LOGO_COLOR

; Each 16x16 pattern stores the left column of tiles before the right.
    macro LOGO_TILE r0,r1,r2,r3,r4,r5,r6,r7
    db r0 & Dither0,r1 & Dither1,r2 & Dither2,r3 & Dither3
    db r4 & Dither0,r5 & Dither1,r6 & Dither2,r7 & Dither3
    endm

; A glyph takes one column of two tiles, doubling each row vertically.
    macro LOGO_GLYPH r0,r1,r2,r3,r4,r5,r6
    LOGO_TILE 0,r0,r0,r1,r1,r2,r2,r3
    LOGO_TILE r3,r4,r4,r5,r5,r6,r6,0
    endm

LogoPatterns:
DitherLevel = 0
    dup 9
    SET_DITHER_MASKS DitherLevel
    ; S
    LOGO_GLYPH $3C,$40,$40,$38,$04,$04,$78
    ; U
    LOGO_GLYPH $44,$44,$44,$44,$44,$44,$38
    ; R
    LOGO_GLYPH $78,$44,$44,$78,$50,$48,$44
    ; A
    LOGO_GLYPH $38,$44,$44,$7C,$44,$44,$44
    ; J
    LOGO_GLYPH $1C,$08,$08,$08,$08,$48,$30
    ; A
    LOGO_GLYPH $38,$44,$44,$7C,$44,$44,$44
    ; N
    LOGO_GLYPH $44,$64,$54,$4C,$44,$44,$44
    ; G
    LOGO_GLYPH $38,$44,$40,$5C,$44,$44,$38
DitherLevel = DitherLevel + 1
    edup
LogoPatternsEnd:

; Five-pixel glyphs with spacing inside each eight-pixel cell.
GlyphA:
    db $38,$44,$44,$7C,$44,$44,$44,$00
GlyphD:
    db $78,$44,$44,$44,$44,$44,$78,$00
GlyphE:
    db $7C,$40,$40,$78,$40,$40,$7C,$00
GlyphG:
    db $38,$44,$40,$5C,$44,$44,$38,$00
GlyphL:
    db $40,$40,$40,$40,$40,$40,$7C,$00
GlyphM:
    db $44,$6C,$54,$54,$44,$44,$44,$00
GlyphN:
    db $44,$64,$54,$4C,$44,$44,$44,$00
GlyphO:
    db $38,$44,$44,$44,$44,$44,$38,$00
GlyphP:
    db $78,$44,$44,$78,$40,$40,$40,$00
GlyphR:
    db $78,$44,$44,$78,$50,$48,$44,$00
GlyphS:
    db $3C,$40,$40,$38,$04,$04,$78,$00
GlyphU:
    db $44,$44,$44,$44,$44,$44,$38,$00
GlyphX:
    db $44,$44,$28,$10,$28,$44,$44,$00
GlyphY:
    db $44,$44,$28,$10,$10,$10,$10,$00
GlyphZ:
    db $7C,$04,$08,$10,$20,$40,$7C,$00
Glyph8:
    db $38,$44,$44,$38,$44,$44,$38,$00
Glyph0:
    db $38,$44,$4C,$54,$64,$44,$38,$00
GlyphSpace:
    db $00,$00,$00,$00,$00,$00,$00,$00

Message:
    dw GlyphSpace,GlyphSpace,GlyphSpace,GlyphM,GlyphS,GlyphX,GlyphSpace
    dw GlyphP,GlyphL,GlyphA,GlyphY,GlyphG,GlyphR,GlyphO,GlyphU,GlyphN,GlyphD,GlyphSpace,GlyphSpace,GlyphSpace
    dw GlyphZ,Glyph8,Glyph0,GlyphSpace,GlyphD,GlyphE,GlyphM,GlyphO,GlyphSpace,GlyphSpace,GlyphSpace
    dw 0

    ds $8000 - $, $FF
