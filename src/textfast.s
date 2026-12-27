; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; textfast.s - faster ways for the text that programs draw most. Part of EVDI. New code, 24 December 2026.
; Everything here is tried first and falls back to the original's routines in text_bmp.s for anything out of the ordinary.

;----------------------------------------------------------------------------------------------------------------------
; text_direct - 68000/68010: plain text in the system fonts, not cut at the left, top or bottom. The ways:
;   black strings that start on a byte: straight to the screen, without a buffer. What the AES draws all the time
;   td_shifted: a few letters at any place, each with a blit of its own
;   text_columns, with the blitter: everything else in 8x8 and 8x16
;   text_six: the 6x6 font
;   d6 characters-1   a2 intin   a3 ptsin   a6 workstation
; Not suitable: goes to text_ord with these registers unchanged.
;----------------------------------------------------------------------------------------------------------------------
td_no:
	bra      text_ord

text_direct:
	tst.w    cpu020                           ; text030.s
	beq.s    text_direct68
	jmp      td_030
text_direct68:
	move.w   t_plain(a6),d5                   ; d5 lines, when it is plain text in a system font
	ble      td_look
	cmpi.w   #160,d6
	bcc.s    td_no
	lea      clip_xmin(a6),a0
	move.w   (a3),d0                          ; d0 x
	cmp.w    (a0)+,d0
	blt.s    td_no
	move.w   2(a3),d1                         ; d1 y
	sub.w    t_plain_top(a6),d1
	cmp.w    (a0)+,d1
	blt.s    td_no
	move.w   (a0)+,d7                         ; clip_xmax
	move.w   d5,d2
	add.w    d1,d2
	bvs.s    td_no                            ; near the end of what a word can hold
	subq.w   #1,d2
	cmp.w    (a0),d2                          ; clip_ymax
	bgt.s    td_no
	sub.w    d0,d7                            ; d7 pixels to the right edge
	bmi.s    td_no
	cmpi.w   #6,d5
	beq      text_six
	move.w   d6,d2
	lsl.w    #3,d2
	addq.w   #7,d2                            ; d2 width-1
	cmp.w    d7,d2
	bgt      text_columns                     ; cut at the right

	moveq    #7,d3
	and.w    d0,d3
	bne      td_shifted
	cmpi.w   #BLACK,t_color(a6)
	bne      text_columns
	move.w   wr_mode(a6),d4
	cmpi.w   #1,d4                            ; replace or transparent
	bhi      text_columns
	move.w   r_planes(a6),d3                  ; (on the screen: up to 3)
	add.w    d3,d3
	cmp.w    td_limits(pc,d3.w),d6            ; long strings are quicker with the blitter
	bcc      text_columns
td_limit:
	move.w   BYTES_LIN.w,d7
	cmp.w    td_lines(pc,d3.w),d7
	bne      text_ord
	movea.l  v_bas_ad.w,a1                    ; address of the first byte
	mulu     d7,d1
	adda.l   d1,a1
	lsr.w    #3,d0
	moveq    #1,d1
	and.w    d0,d1                            ; d1 1: it is the right byte of a word
	sub.w    d1,d0
	move.b   td_shift(pc,d3.w),d2
	lsl.w    d2,d0                            ; * planes
	add.w    d1,d0
	adda.w   d0,a1
	lsl.w    #2,d3                            ; planes * 8 + (16 lines) * 4 + (transparent) * 2
	add.w    d4,d3
	add.w    d4,d3
	cmpi.w   #8,d5
	beq.s    td_8
	addq.w   #4,d3
	cmpi.l   #dat_table_10pt,font_hdr3+dat_table
	bra.s    td_image
td_8:
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
td_image:
	bne      text_ord                         ; somebody has put another font image into the header (all programs find it with Line-A)
	move.w   td_kernels(pc,d3.w),d3
	move.l   a2,d2                            ; kept in case there is a character above 255
	move.l   a3,d4
	move.w   d6,d5
	move.l   #$ff00ff00,d7
	lea      glyphs_8x8,a4
	jmp      td_kernels(pc,d3.w)

td_limits:	dc.w     255,255,255,255          ; by planes-1 (rec_setup in aes68.s: only with the blitter TD_HIGH and so on)
td_lines:	dc.w     80,160,-1,160
td_shift:	dc.w     $0000,$0100,0,$0200
td_kernels:	; (the start-up code sends the ones with two and four planes to text_ord when there is no glyphs_wide)
	dc.w     td_1m8-td_kernels,td_1t8-td_kernels,td_1m16-td_kernels,td_1t16-td_kernels
td_kernels2:
	dc.w     td_2m8-td_kernels,td_2t8-td_kernels,td_2m16-td_kernels,td_2t16-td_kernels
	dc.w     0,0,0,0
	dc.w     td_4m8-td_kernels,td_4t8-td_kernels,td_4m16-td_kernels,td_4t16-td_kernels
td_kernels_end:

td_above255:
	movea.l  d2,a2
	movea.l  d4,a3
	move.w   d5,d6
td_none:
	bra      text_ord

; What kind of text does this workstation draw? t_plain 8 or 16 lines: the 8x8 or 8x16 system font without effects, rotation, scaling and
; with the point given at the left; 6: the 6x6 font like that; -1: anything else, text_ord draws it. Kept until a call changes one of
; these settings, which makes it 0 again (attribut.s, control.s, sys.s, linea.s). t_plain_top is the way from the point up to the top line.
td_look:
	bmi      text_ord
	moveq    #-1,d5
	move.w   t_effects(a6),d0
	or.w     t_rotation(a6),d0
	or.w     t_hor(a6),d0
	or.w     bitmap_width(a6),d0
	or.w     t_prop(a6),d0                    ; t_prop and t_grow
	bne.s    td_look_set
	lea      td_fonts(pc),a0
	moveq    #2,d2
td_look_font:
	movem.l  (a0)+,d0-d1/a1                   ; header, offsets, image
	move.w   (a0)+,d7                         ; lines
	cmpa.l   t_image(a6),a1
	bne.s    td_look_next
	cmp.l    t_offtab(a6),d1
	bne.s    td_look_next
	cmp.l    t_fonthdr(a6),d0
	bne.s    td_look_next
	cmp.w    t_cheight(a6),d7
	bne.s    td_look_next
	move.w   d7,d5
	move.w   t_ver(a6),d0
	add.w    d0,d0
	move.w   t_base(a6,d0.w),t_plain_top(a6)
	bra.s    td_look_set
td_look_next:
	dbra     d2,td_look_font
td_look_set:
	move.w   d5,t_plain(a6)
	bpl      text_direct
	bra      text_ord
	AL4
td_fonts:
	dc.l     font_hdr2,off_table_09pt,dat_table_09pt
	dc.w     8
	dc.l     font_hdr3,off_table_09pt,dat_table_10pt
	dc.w     16
	dc.l     font_hdr1,off_table_08pt,dat_table_08pt
	dc.w     6

TD_HIGH	EQU      20                               ; characters from which text_columns is quicker, found by timing both ways
TD_MED	EQU      50
TD_LOW	EQU      40

; Two characters at a time. glyphs_8x8 and glyphs_8x16 hold each character as 8 or 16 bytes from top to bottom; glyphs_wide
; the 8x8 font again as words, each byte twice.
; TDGET: the next two characters: above 255? \1 shift for the table   a0 second, d0.w first (index)
TDGET	MACRO
	move.l   (a2)+,d0
	move.l   d0,d1
	and.l    d7,d1
	bne      td_above255
	lsl.l    #\1,d0
	lea      0(a4,d0.w),a0
	swap     d0
	ENDM
; TDGET1: only one
TDGET1	MACRO
	move.w   (a2)+,d0
	cmpi.w   #255,d0
	bhi      td_above255
	lsl.w    #\1,d0
	ENDM

; one plane: \1 label  \2 lines  \3 shift  \4 0 replace, 1 transparent
TDK1	MACRO
\1:
	IFEQ     \2-16
	lea      glyphs_8x16,a4
	ENDC
	subq.w   #1,d6
	bmi      \1_last
\1_pair:
	TDGET    \3
	lea      0(a4,d0.w),a3
TDLN	SET      0
	REPT     \2
	IFEQ     \4
	IFEQ     TDLN
	move.b   (a3)+,(a1)
	ELSE
	move.b   (a3)+,TDLN*80(a1)
	ENDC
	move.b   (a0)+,TDLN*80+1(a1)
	ELSE
	move.b   (a3)+,d0
	or.b     d0,TDLN*80(a1)
	move.b   (a0)+,d0
	or.b     d0,TDLN*80+1(a1)
	ENDC
TDLN	SET      TDLN+1
	ENDR
	addq.l   #2,a1
	subq.w   #2,d6
	bpl      \1_pair
\1_last:
	addq.w   #1,d6
	bmi      \1_done
	TDGET1   \3
	lea      0(a4,d0.w),a3
TDLN	SET      0
	REPT     \2
	IFEQ     \4
	move.b   (a3)+,TDLN*80(a1)
	ELSE
	move.b   (a3)+,d0
	or.b     d0,TDLN*80(a1)
	ENDC
TDLN	SET      TDLN+1
	ENDR
\1_done:
	rts
	ENDM

; two and four planes, 8x8: \1 label  \2 planes  \3 0 replace, 1 transparent. A single character comes first when the string
; starts at the right byte of a word, and last when one is left over.
TDKONE	MACRO
	IFEQ     \3
	TDGET1   4
	lea      0(a5,d0.w),a3
	ELSE
	TDGET1   3
	lea      0(a4,d0.w),a3
	ENDC
TDLN	SET      0
	REPT     8
	IFEQ     \3
	move.w   (a3)+,d0
	IFEQ     \2-4
	move.w   d0,d1
	swap     d0
	move.w   d1,d0
	movep.l  d0,TDLN*160(a1)
	ELSE
	movep.w  d0,TDLN*160(a1)
	ENDC
	ELSE
	move.b   (a3)+,d0
	or.b     d0,TDLN*160(a1)
	or.b     d0,TDLN*160+2(a1)
	IFEQ     \2-4
	or.b     d0,TDLN*160+4(a1)
	or.b     d0,TDLN*160+6(a1)
	ENDC
	ENDC
TDLN	SET      TDLN+1
	ENDR
	ENDM

TDKN	MACRO
\1:
	lea      glyphs_wide,a5
	move.w   a1,d0
	lsr.w    #1,d0
	bcc      \1_even
	TDKONE   \1,\2,\3
	addq.l   #\2*2-1,a1
	subq.w   #1,d6
	bmi      \1_done
\1_even:
	subq.w   #1,d6
	bmi      \1_last
\1_pair:
	TDGET    3
	add.w    d0,d0
	lea      0(a5,d0.w),a3
TDLN	SET      0
	REPT     8
	move.w   (a3)+,d0
	move.b   (a0)+,d0
	IFEQ     \2-4
	move.w   d0,d1
	swap     d0
	move.w   d1,d0
	IFEQ     \3
	move.l   d0,TDLN*160(a1)
	move.l   d0,TDLN*160+4(a1)
	ELSE
	or.l     d0,TDLN*160(a1)
	or.l     d0,TDLN*160+4(a1)
	ENDC
	ELSE
	IFEQ     \3
	IFEQ     TDLN
	move.w   d0,(a1)
	ELSE
	move.w   d0,TDLN*160(a1)
	ENDC
	move.w   d0,TDLN*160+2(a1)
	ELSE
	or.w     d0,TDLN*160(a1)
	or.w     d0,TDLN*160+2(a1)
	ENDC
	ENDC
TDLN	SET      TDLN+1
	ENDR
	addq.l   #\2*2,a1
	subq.w   #2,d6
	bpl      \1_pair
\1_last:
	addq.w   #1,d6
	bmi      \1_done
	TDKONE   \1,\2,\3
\1_done:
	rts
	ENDM

; two and four planes, 8x16: one character at a time. \1 label  \2 planes  \3 0 replace, 1 transparent
TDKTALL	MACRO
\1:
	lea      glyphs_8x16,a4
	move.w   a1,d1
	and.w    #1,d1
	beq.s    \1_first
	moveq    #\2*2-2,d1
\1_first:
	addq.w   #1,d1                            ; d1 bytes to the next character
\1_loop:
	TDGET1   4
	lea      0(a4,d0.w),a3
TDLN	SET      0
	REPT     16
	move.b   (a3)+,d0
	IFEQ     \3
	move.b   d0,TDLN*160(a1)
	move.b   d0,TDLN*160+2(a1)
	IFEQ     \2-4
	move.b   d0,TDLN*160+4(a1)
	move.b   d0,TDLN*160+6(a1)
	ENDC
	ELSE
	or.b     d0,TDLN*160(a1)
	or.b     d0,TDLN*160+2(a1)
	IFEQ     \2-4
	or.b     d0,TDLN*160+4(a1)
	or.b     d0,TDLN*160+6(a1)
	ENDC
	ENDC
TDLN	SET      TDLN+1
	ENDR
	adda.w   d1,a1
	eori.w   #1^(\2*2-1),d1
	dbra     d6,\1_loop
	rts
	ENDM

	TDK1     td_1m8,8,3,0
	TDK1     td_1t8,8,3,1
	TDK1     td_1m16,16,4,0
	TDK1     td_1t16,16,4,1
	TDKN     td_2m8,2,0
	TDKN     td_2t8,2,1
	TDKN     td_4m8,4,0
	TDKN     td_4t8,4,1
	TDKTALL  td_2m16,2,0
	TDKTALL  td_2t16,2,1
	TDKTALL  td_4m16,4,0
	TDKTALL  td_4t16,4,1

;----------------------------------------------------------------------------------------------------------------------
; td_shifted - a few black 8x8 letters that do not start on a byte, with the blitter. Every plane of a letter gets the same bits,
; so one blit does them all: it goes from plane to plane and takes the same word of glyphs_wide each time (source step 0).
; A letter over the end of a word needs a second one for the rest.
;   d0/d1 x/y   d2 width-1   d5 lines   d6 characters-1   d7 clip_xmax-x   a2 intin   a3 ptsin   a6 workstation
;----------------------------------------------------------------------------------------------------------------------
TD_SHORT	EQU      2                                ; characters - 1, found by timing
td_shifted:
	cmpi.w   #TD_SHORT,d6                     ; (-1 without the blitter or glyphs_wide: rec_setup in aes68.s)
	bgt      text_columns
	cmpi.w   #BLACK,t_color(a6)
	bne      text_columns
	cmpi.w   #8,d5
	bne      text_columns
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
	bne      text_ord
	movea.l  v_bas_ad.w,a1
	cmpa.l   (phystop).w,a1
	bcc      text_ord
	move.w   BYTES_LIN.w,d4
	mulu     d4,d1
	adda.l   d1,a1
	move.w   r_planes(a6),d3
	moveq    #15,d1
	and.w    d0,d1                            ; d1 first pixel in the word
	lsr.w    #4,d0
	move.b   tc_shift(pc,d3.w),d7
	lsl.w    d7,d0
	adda.w   d0,a1                            ; a1 first word
	moveq    #1,d2
	lsl.w    d7,d2
	movea.w  d2,a3                            ; a3 to the next word of the same plane
	lea      (BLT+$20).w,a5
	move.l   #2,(a5)                          ; source: the same word for all planes, then the next line
	move.w   #2,$2e-$20(a5)
	add.w    d3,d3
	sub.w    d3,d4
	move.w   d4,$30-$20(a5)
	addq.w   #2,d3
	lsr.w    #1,d3
	move.w   d3,$36-$20(a5)                   ; words in a line: the planes
	moveq    #3,d0
	and.w    wr_mode(a6),d0
	add.w    d0,d0
	add.w    d0,d0
	move.w   tc_ops+2(pc,d0.w),$3a-$20(a5)
	lea      glyphs_wide,a4
	lea      $3c-$20(a5),a0
	exg      a0,a2                            ; a2 start byte of the blitter   a0 intin
	bra.s    tds_loop

tc_shift:	dc.b     1,2,0,3                          ; by planes - 1: words to bytes
tc_ops:	dc.w     $0200,$0203                      ; by mode: operation for planes without and with a colour bit
	dc.w     $0204,$0207
	dc.w     $0206,$0206
	dc.w     $0201,$020d

tds_loop:
	move.w   (a0)+,d0
	cmpi.w   #255,d0
	bls.s    tds_known
	move.w   t_unknown_index(a6),d0
tds_known:
	lsl.w    #4,d0
	ext.l    d0
	add.l    a4,d0                            ; d0 the letter
	move.l   #$ff000000,d2
	lsr.l    d1,d2                            ; d2 masks for this word and the next
	swap     d2
	move.w   #$c000,d7                        ; hold the bus: 48 to 104 cycles
	or.w     d1,d7
	move.l   d0,$24-$20(a5)
	move.w   d2,$28-$20(a5)
	move.w   d2,$2a-$20(a5)
	move.w   d2,$2c-$20(a5)
	move.l   a1,$32-$20(a5)
	move.w   #8,$38-$20(a5)
	move.w   d7,(a2)                          ; go
tds_wait1:
	tst.b    (a2)
	bmi.s    tds_wait1
	swap     d2
	tst.w    d2
	beq.s    tds_next
	or.w     #$80,d7                          ; read a word first: it has the bits to come from the left
	move.l   d0,$24-$20(a5)
	move.w   d2,$28-$20(a5)
	move.w   d2,$2a-$20(a5)
	move.w   d2,$2c-$20(a5)
	lea      0(a1,a3.w),a1
	move.l   a1,$32-$20(a5)
	move.w   #8,$38-$20(a5)
	move.w   d7,(a2)
tds_wait2:
	tst.b    (a2)
	bmi.s    tds_wait2
tds_next:
	bchg     #3,d1                            ; eight pixels on
	dbra     d6,tds_loop
	rts

;----------------------------------------------------------------------------------------------------------------------
; text_columns - 8x8 and 8x16 with the blitter. The buffer holds one word column after the other, each from top to
; bottom: movep writes four lines of a character at once like that, and the blitter can step through it in lines.
;   d0/d1 x/y   d2 width-1   d5 lines   d6 characters-1   d7 clip_xmax-x   a2 intin   a3 ptsin   a6 workstation
;----------------------------------------------------------------------------------------------------------------------
tc_no_blitter:
	cmp.w    d7,d2                            ; cut at the right?
	bgt      text_ord
	moveq    #7,d3
	and.w    d0,d3
	beq      text_ord
	jmp      text_shift                       ; textshift.s

text_columns:
	tst.w    blit68
	beq.s    tc_no_blitter
	movea.l  buffer_addr(a6),a1
	cmpa.l   (phystop).w,a1
	bcc      text_ord
	move.l   v_bas_ad.w,d3
	cmp.l    (phystop).w,d3
	bcc      text_ord
	cmpi.w   #8,d5
	bne.s    tc_16
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
	bne      text_ord
	lea      glyphs_8x8,a4
	bra.s    tc_width
tc_16:
	cmpi.l   #dat_table_10pt,font_hdr3+dat_table
	bne      text_ord
	lea      glyphs_8x16,a4
tc_width:
	cmp.w    d7,d2
	ble.s    tc_fits
	move.w   d7,d2                            ; cut at the right: only the characters that show
	move.w   d7,d6
	lsr.w    #3,d6
tc_fits:
	move.w   d2,d4                            ; d4 width-1
	move.w   d0,d2                            ; d2/d3 x/y
	move.w   d1,d3
	move.l   #$ff00ff00,d7
	cmpi.w   #8,d5
	bne      tc16_start

	subq.w   #1,d6
	bmi.s    tc8_last
tc8_pair:
	move.l   (a2)+,d0
	move.l   d0,d1
	and.l    d7,d1
	bne.s    tc8_above
tc8_known:
	lsl.l    #3,d0
	lea      0(a4,d0.w),a0
	swap     d0
	lea      0(a4,d0.w),a3
	move.l   (a3)+,d0
	movep.l  d0,0(a1)
	move.l   (a3),d0
	movep.l  d0,8(a1)
	move.l   (a0)+,d0
	movep.l  d0,1(a1)
	move.l   (a0),d0
	movep.l  d0,9(a1)
	lea      16(a1),a1
	subq.w   #2,d6
	bpl.s    tc8_pair
tc8_last:
	moveq    #4,d7                            ; the columns are 2^4 bytes apart
	addq.w   #1,d6
	bmi.s    tc8_draw
	bsr.s    tc_one
	lsl.w    #3,d0
	lea      0(a4,d0.w),a0
	move.l   (a0)+,d0
	movep.l  d0,0(a1)
	move.l   (a0),d0
	movep.l  d0,8(a1)
tc8_draw:
	movea.w  #2,a3
	bra      tc_draw
tc8_above:
	bsr      tc_two
	bra.s    tc8_known

tc_one:                                           ; the next character
	move.w   (a2)+,d0
	cmpi.w   #255,d0
	bls.s    tc_one_known
	move.w   t_unknown_index(a6),d0
tc_one_known:
	rts
tc_two:                                           ; two characters in d0, one of them above 255
	cmpi.w   #255,d0
	bls.s    tc_two_high
	move.w   t_unknown_index(a6),d0
tc_two_high:
	swap     d0
	cmpi.w   #255,d0
	bls.s    tc_two_known
	move.w   t_unknown_index(a6),d0
tc_two_known:
	swap     d0
	rts

tc16_start:
	subq.w   #1,d6
	bmi.s    tc16_last
tc16_pair:
	move.l   (a2)+,d0
	move.l   d0,d1
	and.l    d7,d1
	bne.s    tc16_above
tc16_known:
	lsl.l    #4,d0
	lea      0(a4,d0.w),a0
	swap     d0
	lea      0(a4,d0.w),a3
	move.l   (a3)+,d0
	movep.l  d0,0(a1)
	move.l   (a3)+,d0
	movep.l  d0,8(a1)
	move.l   (a3)+,d0
	movep.l  d0,16(a1)
	move.l   (a3),d0
	movep.l  d0,24(a1)
	move.l   (a0)+,d0
	movep.l  d0,1(a1)
	move.l   (a0)+,d0
	movep.l  d0,9(a1)
	move.l   (a0)+,d0
	movep.l  d0,17(a1)
	move.l   (a0),d0
	movep.l  d0,25(a1)
	lea      32(a1),a1
	subq.w   #2,d6
	bpl.s    tc16_pair
tc16_last:
	moveq    #5,d7
	addq.w   #1,d6
	bmi.s    tc16_draw
	bsr.s    tc_one
	lsl.w    #4,d0
	lea      0(a4,d0.w),a0
	move.l   (a0)+,d0
	movep.l  d0,0(a1)
	move.l   (a0)+,d0
	movep.l  d0,8(a1)
	move.l   (a0)+,d0
	movep.l  d0,16(a1)
	move.l   (a0),d0
	movep.l  d0,24(a1)
tc16_draw:
	movea.w  #2,a3
	bra.s    tc_draw
tc16_above:
	bsr      tc_two
	bra.s    tc16_known

tc_shift2:	dc.b     1,2,0,3                          ; by planes - 1: words to bytes

;----------------------------------------------------------------------------------------------------------------------
; tc_draw - a text buffer to the screen with the blitter.
;   d2/d3 x/y   d4 width-1   d5 lines   d7 the words of a line are 2^d7 bytes apart   a3 and the lines that many   a6 workstation
;----------------------------------------------------------------------------------------------------------------------
tc_draw:
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d0
	movea.w  d0,a4                            ; a4 bytes in a line of the screen
	mulu     d0,d3
	adda.l   d3,a1
	move.w   r_planes(a6),d0
	move.b   tc_shift2(pc,d0.w),d3            ; d3 words to bytes
	movea.w  d3,a2
	moveq    #15,d6
	and.w    d2,d6                            ; d6 shift to the right
	lsr.w    #4,d2
	lsl.w    d3,d2
	adda.w   d2,a1                            ; a1 first word on the screen
	lea      hw_first(pc),a0
	move.w   d6,d0
	add.w    d4,d0
	moveq    #15,d1
	and.w    d0,d1
	add.w    d1,d1
	move.w   hw_last-hw_first(a0,d1.w),d1     ; d1 mask of the last word
	lsr.w    #4,d0                            ; d0 words in a line of the screen - 1
	move.w   d6,d2
	add.w    d2,d2
	move.w   0(a0,d2.w),d2                    ; d2 mask of the first
	or.w     #$8000,d6                        ; d6 start bit, flags and shift
	lsr.w    #4,d4                            ; words in a line of the buffer - 1
	cmp.w    d0,d4
	bcc.s    tc_all_there
	or.w     #$40,d6                          ; do not read a last word that is not there
	move.w   d0,d4
	subq.w   #1,d4                            ; d4 words read in a line - 1
	bra.s    tc_steps
tc_all_there:
	move.w   d0,d4
	bne.s    tc_steps
	and.w    d1,d2                            ; one word: the first mask is the only one
tc_steps:
	lea      (BLT+$20).w,a5
	moveq    #1,d3
	lsl.w    d7,d3
	move.w   d3,(a5)+                         ; $20 source: to the next word
	lsl.w    d7,d4
	move.w   a3,d3
	sub.w    d4,d3
	move.w   d3,(a5)+                         ; $22 to the next line
	movea.l  buffer_addr(a6),a0
	move.l   a0,(a5)+                         ; $24
	move.w   d2,(a5)+                         ; $28 masks
	move.w   #$ffff,(a5)+                     ; $2a
	move.w   d1,(a5)+                         ; $2c
	move.w   r_planes(a6),d7                  ; d7 planes - 1
	move.w   a2,d3
	moveq    #1,d1
	lsl.w    d3,d1
	move.w   d1,(a5)+                         ; $2e screen: to the next word
	move.w   d0,d1
	lsl.w    d3,d1
	move.w   a4,d3
	sub.w    d1,d3
	move.w   d3,(a5)+                         ; $30 to the next line
	addq.l   #4,a5
	addq.w   #1,d0
	move.w   d0,(a5)                          ; $36 words in a line
	addq.l   #4,a5                            ; a5 $3a
	lea      2(a5),a3                         ; a3 $3c

	moveq    #3,d1
	and.w    wr_mode(a6),d1
	add.w    d1,d1
	add.w    d1,d1
	movem.w  tc_ops2(pc,d1.w),d3-d4           ; d3/d4 operation for planes without and with a colour bit
	lea      color_map_tab,a4
	move.w   t_color(a6),d1
	move.b   0(a4,d1.w),d2                    ; d2 plane bits of the colour

	mulu     d5,d0                            ; small enough to hold the bus?
	cmpi.w   #TC_HOLD,d0
	bls.s    tc_hold
	moveq    #-128,d0
tc_loop:
	move.w   d3,d1
	lsr.b    #1,d2
	bcc.s    tc_op
	move.w   d4,d1
tc_op:
	move.w   d1,(a5)
	move.l   a0,$24-$3a(a5)
	move.l   a1,$32-$3a(a5)
	move.w   d5,$38-$3a(a5)
	move.w   d6,(a3)                          ; go
	BLWAIT   d0,a3,4
	addq.l   #2,a1
	dbra     d7,tc_loop
	rts

tc_hold:
	or.w     #$4000,d6
tch_loop:
	move.w   d3,d1
	lsr.b    #1,d2
	bcc.s    tch_op
	move.w   d4,d1
tch_op:
	move.w   d1,(a5)
	move.l   a0,$24-$3a(a5)
	move.l   a1,$32-$3a(a5)
	move.w   d5,$38-$3a(a5)
	move.w   d6,(a3)                          ; go
tch_wait:
	tst.b    (a3)
	bmi.s    tch_wait
	addq.l   #2,a1
	dbra     d7,tch_loop
	rts

TC_HOLD	EQU      34                               ; words of a plane that take no more than about 100 bus cycles
tc_ops2:	dc.w     $0200,$0203
	dc.w     $0204,$0207
	dc.w     $0206,$0206
	dc.w     $0201,$020d

;----------------------------------------------------------------------------------------------------------------------
; text_six - the 6x6 system font: what the desktop writes under its icons, and the drive letters in them.
;   one or two black letters, transparent: straight to the screen. The rest: fill_system6 and the blitter
;   d0/d1 x/y   d5 lines   d6 characters-1   d7 clip_xmax-x   a2 intin   a3 ptsin   a6 workstation
;----------------------------------------------------------------------------------------------------------------------
text_six:
	cmpi.l   #dat_table_08pt,font_hdr1+dat_table
	bne      text_ord
	move.w   d6,d2
	add.w    d2,d2
	add.w    d6,d2
	add.w    d2,d2
	addq.w   #6,d2                            ; d2 width
	cmp.w    d7,d2
	bgt      text_ord                         ; cut at the right, or nearly
	cmpi.w   #1,d6
	bhi.s    tsx_many
	cmpi.w   #1,wr_mode(a6)
	bne.s    tsx_many
	cmpi.w   #BLACK,t_color(a6)
	beq      tsx_few

tsx_many:
	tst.w    blit68
	beq      text_ord
	movea.l  buffer_addr(a6),a1
	cmpa.l   (phystop).w,a1
	bcc      text_ord
	move.l   v_bas_ad.w,d3
	cmp.l    (phystop).w,d3
	bcc      text_ord
	movem.w  d0-d1,-(sp)
	movea.l  a2,a5
	bsr      fill_system6                     ; d4 width-1   a3 bytes in a line of the buffer
	movem.w  (sp)+,d2-d3
	moveq    #6,d5
	moveq    #1,d7
	bra      tc_draw

tsx_few:                                          ; the pixels of a line are multiplied to their place
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d4
	mulu     d4,d1
	adda.l   d1,a1
	move.w   r_planes(a6),d3
	cmpi.w   #3,d3
	bhi      text_ord
	moveq    #15,d1
	and.w    d0,d1                            ; d1 first pixel in the word
	lsr.w    #4,d0
	move.b   tsx_shift(pc,d3.w),d5
	lsl.w    d5,d0
	adda.w   d0,a1                            ; a1 first word on the screen
	add.w    d3,d3
	add.w    d3,d3                            ; d3 which loop: planes * 4 + (over the end of the word) * 2 (+ 16: two letters)
	add.w    d1,d2                            ; end of the letters
	moveq    #16,d7
	sub.w    d2,d7
	bpl.s    tsx_one_word
	add.w    #16,d7
	addq.w   #2,d3
tsx_one_word:
	moveq    #0,d1
	bset     d7,d1                            ; d1 multiplier
	lea      six_glyphs,a4
	bsr.s    tsx_get
	movea.l  a0,a3
	tst.w    d6
	beq.s    tsx_go
	bsr.s    tsx_get
	add.w    #16,d3
tsx_go:
	moveq    #5,d5
	move.w   tsx_kinds(pc,d3.w),d3
	jmp      tsx_kinds(pc,d3.w)
tsx_get:
	move.w   (a2)+,d0
	cmpi.w   #255,d0
	bls.s    tsx_known
	move.w   t_unknown_index(a6),d0
tsx_known:
	lsl.w    #3,d0
	lea      0(a4,d0.w),a0
	rts

tsx_shift:	dc.b     1,2,0,3                          ; by planes - 1: words to bytes
tsx_kinds:
	dc.w     tsx_111-tsx_kinds,tsx_112-tsx_kinds,tsx_121-tsx_kinds,tsx_122-tsx_kinds
	dc.w     0,0,tsx_141-tsx_kinds,tsx_142-tsx_kinds
	dc.w     tsx_211-tsx_kinds,tsx_212-tsx_kinds,tsx_221-tsx_kinds,tsx_222-tsx_kinds
	dc.w     0,0,tsx_241-tsx_kinds,tsx_242-tsx_kinds

TSX	MACRO                                     ; letters, planes, words on the screen
tsx_\1\2\3:
	moveq    #0,d0
	move.b   (a3)+,d0
	IFEQ     \1-2
	lsl.w    #6,d0
	or.b     (a0)+,d0
	ENDC
	mulu     d1,d0
	IFEQ     \3-2                             ; right word first
	or.w     d0,\2*2(a1)
	IFGE     \2-2
	or.w     d0,\2*2+2(a1)
	ENDC
	IFGE     \2-4
	or.w     d0,\2*2+4(a1)
	or.w     d0,\2*2+6(a1)
	ENDC
	swap     d0
	ENDC
	or.w     d0,(a1)
	IFGE     \2-2
	or.w     d0,2(a1)
	ENDC
	IFGE     \2-4
	or.w     d0,4(a1)
	or.w     d0,6(a1)
	ENDC
	adda.w   d4,a1
	dbra     d5,tsx_\1\2\3
	rts
	ENDM
	TSX      1,1,1
	TSX      1,1,2
	TSX      1,2,1
	TSX      1,2,2
	TSX      1,4,1
	TSX      1,4,2
	TSX      2,1,1
	TSX      2,1,2
	TSX      2,2,1
	TSX      2,2,2
	TSX      2,4,1
	TSX      2,4,2

;----------------------------------------------------------------------------------------------------------------------
; fill_system8 - the 8x8 and 8x16 system fonts into the buffer, lines 256 bytes apart. Jumped to from fill_text_buf.
;   d5 lines-1 (7 or 15)   d6 = d7 characters-1   a1 buffer   a5 intin   a6 workstation     ends at ftb8_width
;----------------------------------------------------------------------------------------------------------------------
fill_system8:
	move.w   t_effects(a6),d0
	or.w     t_rotation(a6),d0
	bne      fill_effects8
	cmpa.w   #256,a3
	bhi      ftb8_any
	IFD      FALCON
	tst.w    cpu020                           ; fill030.s; it comes back for a single letter
	beq.s    fill_sys68
	jmp      fill030
fill_sys68:
	ENDC
	movea.l  t_image(a6),a2
	move.w   #255,d2
	cmpi.w   #8,d5
	bcc.s    fs16_loop

FSCHAR	MACRO
\1_loop:
	move.w   (a5)+,d0
	cmp.w    d2,d0
	bhi.s    \1_above
\1_char:
	lea      0(a2,d0.w),a0
	IFGE     \2-16
	move.b   15*256(a0),15*256(a1)
	move.b   14*256(a0),14*256(a1)
	move.b   13*256(a0),13*256(a1)
	move.b   12*256(a0),12*256(a1)
	move.b   11*256(a0),11*256(a1)
	move.b   10*256(a0),10*256(a1)
	move.b   9*256(a0),9*256(a1)
	move.b   8*256(a0),8*256(a1)
	ENDC
	move.b   7*256(a0),7*256(a1)
	move.b   6*256(a0),6*256(a1)
	move.b   5*256(a0),5*256(a1)
	move.b   4*256(a0),4*256(a1)
	move.b   3*256(a0),3*256(a1)
	move.b   2*256(a0),2*256(a1)
	move.b   1*256(a0),1*256(a1)
	move.b   (a0),(a1)+
	dbra     d6,\1_loop
	movea.w  #256,a3                          ; bytes in a buffer line
	bra      ftb8_width
\1_above:
	move.w   t_unknown_index(a6),d0
	bra.s    \1_char
	ENDM

	FSCHAR   fs8,8
	FSCHAR   fs16,16

; With effects or rotation the lines of the buffer are as far apart as it is wide.
fill_effects8:
	lea      glyphs_8x8,a4
	move.l   #dat_table_09pt,d0
	cmpi.w   #7,d5
	beq.s    fe8_font
	lea      glyphs_8x16,a4
	move.l   #dat_table_10pt,d0
fe8_font:
	cmp.l    t_image(a6),d0
	bne      fe8_not
	move.w   #255,d2
	movea.l  a1,a2                            ; a2 first line of the next character
	cmpi.w   #7,d5
	bne.s    fe16_loop

FECHAR	MACRO                                     ; label, lines, shift for the glyph table
\1_loop:
	move.w   (a5)+,d0
	cmp.w    d2,d0
	bhi.s    \1_above
\1_char:
	lsl.w    #\3,d0
	lea      0(a4,d0.w),a0
	movea.l  a2,a1
	addq.l   #1,a2
	REPT     \2-1
	move.b   (a0)+,(a1)
	adda.w   a3,a1
	ENDR
	move.b   (a0),(a1)
	dbra     d6,\1_loop
	bra      ftb8_width
\1_above:
	move.w   t_unknown_index(a6),d0
	bra.s    \1_char
	ENDM

	FECHAR   fe8,8,3
	FECHAR   fe16,16,4
fe8_not:
	movea.w  t_iwidth(a6),a2
	movea.l  t_offtab(a6),a4
	bra      ftb8_any

;----------------------------------------------------------------------------------------------------------------------
; fill_system6 - the 6x6 system font into the buffer. Jumped to from fill_text_buf; ends with rts like that.
; Four characters are 24 bits: they are put together in a register, line by line, and written once. six_glyphs holds
; every character as eight bytes: six lines, each with its six pixels at the right of the byte, and two unused.
;   d5 = 5   d6 characters-1   a5 intin   a6 workstation     back: d4 width-1   d5 lines-1   a3 bytes in a buffer line
;----------------------------------------------------------------------------------------------------------------------
SIXGET	MACRO                                     ; address of the next character's bytes -> \1
	move.w   (a5)+,d0
	cmp.w    d7,d0
	bls.s    six\@
	move.w   d4,d0
six\@:
	lsl.w    #3,d0
	lea      0(a4,d0.w),\1
	ENDM

SIXTAIL	MACRO                                     ; the same when the string may be over
	lea      six_blank,\1
	subq.w   #1,d6
	bmi.s    sixt\@
	SIXGET   \1
sixt\@:
	ENDM

SIXLINE	MACRO
	moveq    #0,d0
	move.b   (a0)+,d0
	lsl.w    #6,d0
	or.b     (a1)+,d0
	lsl.l    #6,d0
	or.b     (a2)+,d0
	lsl.l    #6,d0
	or.b     (a3)+,d0
	ENDM

fill_system6:
	move.w   d6,d3
	addq.w   #1,d3
	move.w   d3,d1
	add.w    d1,d1
	add.w    d3,d1
	add.w    d1,d1
	subq.w   #1,d1                            ; width in pixels - 1
	move.w   d1,-(sp)
	move.w   d6,d2
	lsr.w    #3,d2                            ; eight characters are six bytes; two bytes to spare
	move.w   d2,d1
	add.w    d2,d2
	add.w    d1,d2
	add.w    d2,d2
	addq.w   #8,d2                            ; d2 bytes in a buffer line
	move.w   d2,-(sp)
	move.l   a6,-(sp)
	move.l   buffer_addr(a6),d5
	move.w   t_unknown_index(a6),d4
	move.w   #255,d7
	lea      six_glyphs,a4
	addq.w   #1,d6                            ; d6 characters left

six_left:
	subq.w   #4,d6
	bmi.s    six_left_tail
	SIXGET   a0
	SIXGET   a1
	SIXGET   a2
	SIXGET   a3
	bra.s    six_left_draw
six_left_tail:
	addq.w   #4,d6
	beq      six_done
	SIXTAIL  a0
	SIXTAIL  a1
	SIXTAIL  a2
	SIXTAIL  a3
	moveq    #0,d6
six_left_draw:
	movea.l  d5,a6
	REPT     6
	SIXLINE
	lsl.l    #8,d0
	move.l   d0,(a6)
	adda.w   d2,a6
	ENDR
	subq.w   #4,d6
	bmi.s    six_right_tail
	SIXGET   a0
	SIXGET   a1
	SIXGET   a2
	SIXGET   a3
	bra.s    six_right_draw
six_right_tail:
	addq.w   #4,d6
	beq      six_done
	SIXTAIL  a0
	SIXTAIL  a1
	SIXTAIL  a2
	SIXTAIL  a3
	moveq    #0,d6
six_right_draw:
	movea.l  d5,a6
	REPT     6
	SIXLINE
	move.w   d0,4(a6)
	swap     d0
	move.b   d0,3(a6)
	adda.w   d2,a6
	ENDR
	addq.l   #6,d5
	bra      six_left

six_done:
	movea.l  (sp)+,a6
	movea.w  (sp)+,a3
	move.w   (sp)+,d4
	moveq    #5,d5
	rts

;----------------------------------------------------------------------------------------------------------------------
; fill_spread - v_justified and outlined text in the 8x8 and 8x16 system fonts: every character at its own place in the buffer.
; Jumped to from fill_text_buf when there is a length to make up (t_add_length) or room between the characters (t_eff_thicken);
; ends with rts like that.
; The original divides the rest of the length by the number of gaps left at every gap. That always comes to the same: the first
; gaps get the quotient of one division at the start, and as many as its remainder says at the end get one more.
;   d5 lines-1   d6 characters-1   a3 bytes in a buffer line   a5 intin   a6 workstation     back: d4 width-1
;----------------------------------------------------------------------------------------------------------------------
fsp_not:
	movea.l  t_offtab(a6),a4
	bra      ftb_eff

fill_spread:
	tst.w    t_prop(a6)                       ; t_prop and t_grow
	bne      ftb_eff
	cmpa.l   #off_table_09pt,a4
	bne      ftb_eff
	lea      glyphs_8x8,a4
	move.l   #dat_table_09pt,d0
	cmpi.w   #7,d5
	beq.s    fsp_font
	lea      glyphs_8x16,a4
	move.l   #dat_table_10pt,d0
	cmpi.w   #15,d5
	bne.s    fsp_not
fsp_font:
	cmp.l    t_image(a6),d0
	bne.s    fsp_not

	move.w   #255,d7                          ; d7 sign bit: between all characters, not only after spaces
	moveq    #0,d1                            ; d1 number of gaps
	tst.w    t_add_length(a6)
	beq.s    fsp_all
	move.w   d6,d1
	move.w   t_space_kind(a6),d0
	bmi.s    fsp_all
	move.w   d0,d1
	bra.s    fsp_gaps
fsp_all:
	or.l     #$80000000,d7
fsp_gaps:
	moveq    #8,d4                            ; d4 from one character to the next
	add.w    t_eff_thicken(a6),d4
	move.w   d4,d0
	tst.w    d1
	ble.s    fsp_steps
	move.w   t_add_length(a6),d2
	ext.l    d2
	divs     d1,d2
	add.w    d2,d4                            ; the first gaps
	bmi      fsp_not
	move.w   d4,d0                            ; the others: one more
	addq.w   #1,d0
	swap     d2                               ; how many
	tst.w    d2
	bpl.s    fsp_rest
	neg.w    d2
	subq.w   #2,d0                            ; or one less
	bmi      fsp_not
fsp_rest:
	sub.w    d2,d1                            ; d1 gaps of the first kind
fsp_steps:
	swap     d4
	move.w   d0,d4
	swap     d4

	movea.l  buffer_addr(a6),a1
	move.w   a3,d0
	mulu.w   d5,d0
	add.w    a3,d0
	lsr.w    #4,d0
	moveq    #0,d2
fsp_clear:
	move.l   d2,(a1)+
	move.l   d2,(a1)+
	move.l   d2,(a1)+
	move.l   d2,(a1)+
	dbra     d0,fsp_clear
	movea.l  buffer_addr(a6),a1               ; d2 = 0: distance from the left

	tst.w    cpu020
	beq.s    fsp_68
	jmp      fsp_030                          ; ital030.s
fsp_68:
	cmpi.w   #7,d5
	bne      fsp16_loop
	bra      fsp8_loop

FSPONE	MACRO                                     ; lines: all in one word, two lines with one shift
	REPT     \1/2
	moveq    #0,d0
	move.b   (a0)+,d0
	swap     d0
	move.b   (a0)+,d0
	lsl.l    d3,d0
	swap     d0
	or.w     d0,(a2)
	adda.w   a3,a2
	swap     d0
	or.w     d0,(a2)
	adda.w   a3,a2
	ENDR
	ENDM

FSPTWO	MACRO                                     ; lines: over the end of a word
	REPT     \1
	moveq    #0,d0
	move.b   (a0)+,d0
	swap     d0
	lsr.l    d3,d0
	or.l     d0,(a2)
	adda.w   a3,a2
	ENDR
	ENDM

FSPREAD	MACRO                                     ; label, lines, shift for the glyph table
\1_words:
	cmpi.w   #SPACE,-2(a5)
	beq.s    \1_gap
	addq.w   #8,d2
	add.w    t_eff_thicken(a6),d2
	bra.s    \1_loop
\1_above:
	move.w   t_unknown_index(a6),d0
	bra.s    \1_char
\1_next:
	subq.w   #1,d6
	bmi      fsp_end
	tst.l    d7
	bpl.s    \1_words
\1_gap:
	add.w    d4,d2
	subq.w   #1,d1
	bne.s    \1_loop
	swap     d4
\1_loop:
	move.w   (a5)+,d0
	cmp.w    d7,d0
	bhi.s    \1_above
\1_char:
	lsl.w    #\3,d0
	lea      0(a4,d0.w),a0
	move.w   d2,d0
	moveq    #15,d3
	and.w    d0,d3
	lsr.w    #4,d0
	add.w    d0,d0
	lea      0(a1,d0.w),a2
	subq.w   #8,d3
	bhi      \1_two
	neg.w    d3
	FSPONE   \2
	bra      \1_next
\1_two:
	FSPTWO   \2
	bra      \1_next
	ENDM

	FSPREAD  fsp8,8,3
	FSPREAD  fsp16,16,4

fsp_end:
	addq.w   #7,d2
	move.w   d2,d4                            ; width-1
	rts

;----------------------------------------------------------------------------------------------------------------------
; outline_fast - the outline of a finished text buffer, two words of a line at a time, column after column. What the original
; does in two passes over the whole buffer (spread every pixel over 3x3, then take the letters out again) happens here in
; registers: a line of the result needs only the last three lines, each spread to the right by two pixels.
;   d4 width-1   d5 lines-1   a0 buffer   a2 bytes in a line, at least two pixels to spare
;   back: d4, d5 two more   a0 the other half of the buffer   a1 the old one        as from outline (text_bmp.s)
;----------------------------------------------------------------------------------------------------------------------
OUTLINE	MACRO                                     ; label, first column or not, l or w
	movea.l  a0,a3
	movea.l  a1,a4
	move.w   d5,-(sp)
	moveq    #0,d2                            ; d2/d3 the spread lines before this one
	moveq    #0,d3
	moveq    #0,d6                            ; d6 the letters of the line before, one pixel to the right
\1:
	IFEQ     \2
	move.w   -2(a3),d4                        ; the two pixels that come in from the left
	ELSE
	moveq    #0,d4
	ENDC
	move.\3   (a3),d0
	adda.w   a2,a3
	move.\3   d0,d1
	lsr.w    #1,d4
	roxr.\3   #1,d1
	or.\3     d1,d0
	or.\3     d2,d3
	move.\3   d1,d7
	lsr.w    #1,d4
	roxr.\3   #1,d1
	or.\3     d1,d0
	or.\3     d0,d3
	eor.\3    d6,d3
	move.\3   d3,(a4)
	adda.w   a2,a4
	move.\3   d7,d6
	move.\3   d2,d3
	move.\3   d0,d2
	dbra     d5,\1
	or.\3     d2,d3                            ; two lines more
	eor.\3    d6,d3
	move.\3   d3,(a4)
	adda.w   a2,a4
	move.\3   d2,(a4)
	move.w   (sp)+,d5
	ENDM

outline_fast:
	movea.l  a0,a1
	move.l   buffer_len(a6),d0
	lsr.l    #1,d0
	adda.l   d0,a1
	movem.l  a0-a1,-(sp)
	move.w   d4,-(sp)
	move.w   a2,d0
	move.w   d0,-(sp)                         ; bytes still to do in a line
	subq.w   #4,d0
	bmi      olf_narrow
	OUTLINE  olf_first,1,l
	bra      olf_next
olf_columns:
	OUTLINE  olf_line,0,l
olf_next:
	addq.l   #4,a0
	addq.l   #4,a1
	subq.w   #4,(sp)
	beq      olf_exit
	cmpi.w   #2,(sp)
	bne      olf_columns
	OUTLINE  olf_last,0,w
olf_exit:
	addq.l   #2,sp
	move.w   (sp)+,d4
	movem.l  (sp)+,a0-a1
	exg      a0,a1
	addq.w   #2,d4
	addq.w   #2,d5
	rts
olf_narrow:
	OUTLINE  olf_only,1,w
	bra      olf_exit

; The 8x8 and 8x16 fonts with the bytes of a character one after the other, once at start-up. All registers kept.
init_columns:
	movem.l  d0-d1/a0-a2,-(sp)
	lea      dat_table_09pt,a0
	lea      glyphs_8x8,a1
	moveq    #8,d1
	bsr.s    init_col_font
	lea      dat_table_10pt,a0
	lea      glyphs_8x16,a1
	moveq    #16,d1
	bsr.s    init_col_font
	movem.l  (sp)+,d0-d1/a0-a2
	rts
init_col_font:
	move.w   #255,d0
init_col_char:
	movea.l  a0,a2
	move.w   d1,-(sp)
	subq.w   #1,d1
init_col_line:
	move.b   (a2),(a1)+
	lea      256(a2),a2
	dbra     d1,init_col_line
	move.w   (sp)+,d1
	addq.l   #1,a0
	dbra     d0,init_col_char
	rts

; The 8x8 font as words, each byte twice, for 68000 machines in colour; init_wide16 the same with the 8x16 font for the ones in black
; and white without a blitter. Called by the start-up code. All registers kept.
init_wide16:
	movem.l  d0-d1/a0-a1,-(sp)
	lea      glyphs_8x16,a0
	move.w   #256*16-1,d1
	bra.s    init_wide_go
init_wide:
	movem.l  d0-d1/a0-a1,-(sp)
	lea      glyphs_8x8,a0
	move.w   #256*8-1,d1
init_wide_go:
	lea      glyphs_wide,a1
	move.w   #1,ts_ready
init_wide_loop:
	move.b   (a0),(a1)+
	move.b   (a0)+,(a1)+
	dbra     d1,init_wide_loop
	movem.l  (sp)+,d0-d1/a0-a1
	rts

; Takes the 6x6 font apart once at start-up. All registers kept.
init_six:
	movem.l  d0-d7/a0-a2,-(sp)
	lea      six_glyphs,a1
	moveq    #0,d6                            ; character
init_six_char:
	move.w   d6,d0
	mulu     #6,d0
	move.w   d0,d1
	lsr.w    #3,d0                            ; byte in the font image
	and.w    #7,d1
	lea      dat_table_08pt,a0
	adda.w   d0,a0
	moveq    #5,d7
init_six_line:
	moveq    #0,d2
	move.b   (a0),d2
	lsl.w    #8,d2
	move.b   1(a0),d2
	lsl.w    d1,d2
	lsr.w    #8,d2
	lsr.w    #2,d2
	move.b   d2,(a1)+
	lea      192(a0),a0
	dbra     d7,init_six_line
	clr.w    (a1)+
	addq.w   #1,d6
	cmpi.w   #256,d6
	bne.s    init_six_char
	movem.l  (sp)+,d0-d7/a0-a2
	rts

	BSS
	AL16
six_glyphs:	ds.b     2048
six_blank:	ds.b     8
	AL16
glyphs_8x8:	ds.b     2048
glyphs_8x16:	ds.b     4096
	TEXT
