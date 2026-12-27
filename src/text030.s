; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; text030.s - text in the 8x8 and 8x16 system fonts on a 68020 or 68030, black or in one of four colours. Part of EVDI. New code, 24 and 25 December 2026.
; Tried by text_direct (textfast.s) first; anything out of the ordinary goes to text_ord. Any place on the screen, cut at the right
; edge if need be, one, two or four planes, replace and transparent.
; Bold, light and underlined text takes no longer than any other: with fast RAM there is a set of letters for each way to combine
; them (init_eff). Bold letters that reach into the next one carry a mark instead, and send the string the ordinary way.
;
; The screen is behind a slow 16-bit bus and the processor goes on while a write is on its way, but only one can be. So the letters are read
; four lines at a time, then two lines go to the screen that have been kept ready for that, and the next ones are put together in registers
; between the writes, with nothing else on the bus.
; d6 characters-1   a2 intin   a3 ptsin   a6 workstation

	mc68020

; on the stack
tf_table	EQU      0                        ; glyphs, eight bytes each
tf_screen	EQU      4                        ; first word column
tf_chars	EQU      8                        ; characters
tf_mask	EQU      12                       ; the pixels of a pair of letters that stay in its own word column, for two lines
tf_keep	EQU      16                       ; pixels to leave alone in a column at the edge: the one being drawn
tf_keep_l	EQU      20                       ; the first
tf_keep_r	EQU      24                       ; and the last
tf_shift	EQU      28                       ; 0 to 7
tf_first	EQU      30                       ; letters in the first column: bit 0 left, bit 1 right one; -1: it is not an edge
tf_middle	EQU      32                       ; columns without an edge - 1
tf_last	EQU      34                       ; letters in the last one; -1: not an edge
tf_rounds	EQU      36                       ; 1 for 8 lines, 2 for 16
tf_regs	EQU      40                       ; d6/a2-a3/a6
tf_letter	EQU      56                       ; a6 while an edge is drawn
	IFD      FALCON
tf_half	EQU      60                       ; where the string is done in two halves: a1 and a6 for the second one
TF_SIZE	EQU      68
	ELSE
TF_SIZE	EQU      60
	ENDC

t3_no:
	jmp      td_no                            ; textfast.s
t3_ord:
	jmp      text_ord                         ; text_bmp.s

td_030:
	move.w   t_plain(a6),d5                   ; d5 lines, when it is plain text in a system font
	ble      t3_look
	cmpi.w   #6,d5
	beq      t3_no
	cmpi.w   #BLACK,t_color(a6)
	bne      t3_colour
	move.w   wr_mode(a6),d4                   ; d4 mode; 2 and 3: replace in the first or the second plane, the other one empty; 4: tcol030.s
	cmpi.w   #1,d4
	IFD      FALCON
	bhi      t3_colour
	tst.w    tr_on                            ; no fast RAM and two planes or more (deep.s): line by line out of the text buffer (fill030.s), unless the
	beq.s    t3_mode                          ; string starts on a byte: that is what the loops here are best at
	moveq    #7,d7
	and.w    (a3),d7
	beq.s    t3_mode
	tst.w    d4                               ; and long ones, replace: 32 letters of the 8x8 font, 64 of the other
	bne.s    t3_rows_any
	move.w   d5,d7
	lsl.w    #2,d7
	cmp.w    d7,d6
	bcs.s    t3_rows_any
	cmpi.w   #1,r_planes(a6)                  ; with two planes and a blitter any length
	bne.s    t3_mode
	btst     #0,blitter+1
	beq.s    t3_mode
t3_rows_any:
	moveq    #T_BOLD|T_ITALICS,d7
	and.w    t_effects(a6),d7
	bne.s    t3_mode
	moveq    #5,d4
	ELSE
	bhi      t3_no
	ENDC
t3_mode:
	move.w   r_planes(a6),d3                  ; d3 (planes - 1) * 2
	add.w    d3,d3
	move.w   BYTES_LIN.w,d7
	cmp.w    t3_lines(pc,d3.w),d7
	bne      t3_no
	movea.l  t_glyphs(a6),a0
	cmpi.w   #8,d5
	bne.s    t3_16
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
	bra.s    t3_image
	IFD      FALCON
t3_lines:	dc.w     LB,LB,-1,LB,-1,-1,-1,LB          ; by planes - 1: bytes in a line of the screen; another length is put in by lb_setup (deep.s)
	ELSE
t3_lines:	dc.w     80,160,-1,160                    ; by planes - 1: bytes in a line of the screen
	ENDC
t3_16:                                            ; (256 upper halves, then 256 lower ones)
	cmpi.l   #dat_table_10pt,font_hdr3+dat_table
t3_image:
	bne      t3_no                            ; another font image in the header
	movem.w  (a3),d0-d1                       ; d0 x  d1 y
	sub.w    t_plain_top(a6),d1
	movem.w  clip_xmin(a6),d2/d7/a1           ; clip_xmin, clip_ymin, clip_xmax
	cmp.w    d2,d0
	blt      t3_no
	cmp.w    d7,d1
	blt      t3_no
	move.w   d5,d2
	add.w    d1,d2
	bvs      t3_no                            ; near the end of what a word can hold: it would go round and look as if it were above the edge
	subq.w   #1,d2
	cmp.w    clip_ymax(a6),d2
	bgt      t3_no
	btst     #T_ITALICS_BIT,t_effects+1(a6)
	IFD      FALCON
	beq.s    t3_upright
	cmpi.w   #7,r_planes(a6)                  ; (not for eight planes)
	bne      ti_start
	bra      t3_no
t3_upright:
	ELSE
	bne      ti_start                         ; ital030.s
	ENDC
	move.w   a1,d7
	sub.w    d0,d7
	bmi      t3_no
	addq.w   #1,d7                            ; pixels there is room for
	moveq    #1,d2                            ; (in longs: 4096 letters are 32768 pixels)
	add.w    d6,d2
	lsl.l    #3,d2
	cmp.l    d7,d2
	ble.s    t3_width
	move.w   d7,d2
t3_width:                                         ; d2 width
	IFD      FALCON
	cmpi.w   #2,d6                            ; one to three letters: one030.s
	bls      t3_few
t3_many:
	ENDC
	lea      -TF_SIZE(sp),sp
	movem.l  d6/a2-a3/a6,tf_regs(sp)
	move.l   a0,(sp)
	move.l   a2,tf_chars(sp)
	; is there a character above 255 among the ones to draw? Looked at here, so that the loops need not
	moveq    #0,d6
	moveq    #7,d7
	add.w    d2,d7
	lsr.w    #4,d7                            ; d7 pairs of letters; carry: and one more
	bcc.s    t3_chars
	move.w   0(a2,d7.w*4),d6
t3_chars:
	lsr.w    #1,d7
	bcc.s    t3_chars2
	or.l     (a2)+,d6
t3_chars2:
	bra.s    t3_chars_next
t3_chars4:
	or.l     (a2)+,d6
	or.l     (a2)+,d6
t3_chars_next:
	dbra     d7,t3_chars4
	and.l    #$ff00ff00,d6
	bne      t3_above
	IFD      FALCON
	cmpi.w   #5,d4
	bcc      t3_blit
	ENDC
	lsr.w    #3,d5
	move.w   d5,tf_rounds(sp)
	; address of the first column
	movea.l  v_bas_ad.w,a1
	IFD      FALCON
	mulu.w   BYTES_LIN.w,d1                   ; (a screen can have more than 32K here)
	adda.l   d1,a1
	ELSE
	move.w   d1,d7                            ; * 80 or 160
	lsl.w    #2,d7
	add.w    d7,d1
	lsl.w    #4,d1
	tst.w    d3
	beq.s    t3_line
	add.w    d1,d1
t3_line:
	adda.w   d1,a1
	ENDC
	move.w   d0,d1
	lsr.w    #4,d1
	move.w   t3_words(pc,d3.w),d7
	lsl.w    d7,d1
	adda.w   d1,a1
	move.l   a1,tf_screen(sp)

	moveq    #15,d7
	and.w    d0,d7                            ; d7 first pixel in that column
	add.w    d7,d2                            ; d2 end
	moveq    #7,d1
	and.w    d0,d1
	move.w   d1,tf_shift(sp)
	move.l   #$ffffffff,d0
	lsr.w    d1,d0
	move.w   d0,d6
	swap     d0
	move.w   d6,d0
	move.l   d0,tf_mask(sp)
	; the first column
	moveq    #0,d0                            ; what to leave alone at the left
	moveq    #-1,d5                           ; letters
	move.w   d7,d6
	beq.s    t3_first
	moveq    #-1,d0
	lsr.w    d7,d0
	not.w    d0
	moveq    #3,d5
	cmpi.w   #8,d7
	bcs.s    t3_first
	moveq    #2,d5                            ; it starts in the right half: only one letter
t3_first:                                         ; d6 0: no edge at the left
	; the last one
	moveq    #15,d7
	and.w    d2,d7                            ; pixels in it
	lsr.w    #4,d2                            ; d2 columns that are full up to the right
	bne.s    t3_more
	; one column for all: d7 is not 0, d1 shift
	moveq    #-1,d3
	lsr.w    d7,d3
	or.w     d3,d0
	tst.w    d5
	bmi.s    t3_one_a
	subq.w   #2,d5
	beq.s    t3_one_right                     ; only the letter in the right half
t3_one_a:
	moveq    #1,d5
	sub.w    d1,d7
	subq.w   #8,d7
	ble.s    t3_one
	moveq    #3,d5
	bra.s    t3_one
t3_one_right:
	moveq    #2,d5
t3_one:
	moveq    #-1,d2
	moveq    #-1,d6
	bra.s    t3_store
t3_more:
	tst.w    d6
	beq.s    t3_middle
	subq.w   #1,d2
t3_middle:
	subq.w   #1,d2
	moveq    #-1,d6
	tst.w    d7
	beq.s    t3_store
	moveq    #-1,d3
	lsr.w    d7,d3
	move.w   d3,tf_keep_r(sp)
	move.w   d3,tf_keep_r+2(sp)
	moveq    #0,d6
	sub.w    d1,d7
	ble.s    t3_store                         ; only what is left of the letters before
	moveq    #1,d6
	subq.w   #8,d7
	ble.s    t3_store
	moveq    #3,d6
t3_store:
	move.w   d0,tf_keep_l(sp)
	move.w   d0,tf_keep_l+2(sp)
	move.w   d5,tf_first(sp)
	move.w   d2,tf_middle(sp)
	move.w   d6,tf_last(sp)
	move.w   r_planes(a6),d3
	IFD      FALCON
	cmpi.w   #4,d4                            ; another colour than black?
	bne.s    t3_black
	cmpi.w   #7,d3
	beq      t3_c8
	bra      t3_c4
t3_black:
	cmpi.w   #7,d3
	bne.s    t3_to4
	moveq    #16,d3                           ; eight planes: at the end of the table
	add.w    d4,d3
	btst     #T_BOLD_BIT,t_effects+1(a6)
	beq.s    t3_go
	addq.w   #2,d3
	bra.s    t3_go
t3_to4:
	ENDC
	add.w    d3,d3
	add.w    d4,d3
	btst     #T_BOLD_BIT,t_effects+1(a6)
	beq.s    t3_go
	addq.w   #8,d3
t3_go:
	move.w   t3_kernels(pc,d3.w*2),d3
	jmp      t3_kernels(pc,d3.w)

t3_colour:                                        ; not black, or black turned round
	IFD      FALCON
	move.w   wr_mode(a6),d7
	tst.w    tb_on                            ; two or four planes and no fast RAM (deep.s), and the blitter?
	beq.s    t3_colour4
	btst     #0,blitter+1
	beq.s    t3_colour4
	tst.w    d7
	bne.s    t3_blitter
	; replace: the processor for a single letter of the 8x8 font; for strings on a byte when they have up to three letters of it, or one of the 8x16 font, or any
	; number of 8x8 ones with two planes (found by timing)
	moveq    #7,d7
	and.w    (a3),d7
	bne.s    t3_blt_any
	cmpi.w   #8,d5
	bne.s    t3_blt_two
	cmpi.w   #1,r_planes(a6)
	beq.s    t3_colour5
t3_blt_few:
	cmpi.w   #3,d6
	bcs.s    t3_colour5
	bra.s    t3_blitter
t3_blt_two:                                       ; 8x16: with two planes up to three letters as well
	cmpi.w   #1,r_planes(a6)
	beq.s    t3_blt_few
	bra.s    t3_blt_one
t3_blt_any:
	cmpi.w   #8,d5
	bne.s    t3_blitter
t3_blt_one:
	tst.w    d6
	beq.s    t3_colour5
t3_blitter:
	moveq    #T_BOLD|T_ITALICS,d7
	and.w    t_effects(a6),d7
	bne      t3_no
	moveq    #6,d4                            ; t3_blit (fill030.s)
	bra      t3_mode
t3_colour4:
	tst.w    d7
	bne      t3_no
t3_colour5:
	cmpi.w   #3,r_planes(a6)                  ; four or eight planes: tcol030.s has the first sixteen colours
	bcs.s    t3_colour2
	btst     #T_ITALICS_BIT,t_effects+1(a6)
	bne      t3_no
	cmpi.w   #15,t_color(a6)
	bhi      t3_no
	moveq    #4,d4
	bra      t3_mode
	ELSE
	tst.w    wr_mode(a6)
	bne      t3_no
	ENDC
t3_colour2:
	cmpi.w   #1,r_planes(a6)
	bne      t3_no
	lea      color_map_tab,a0
	move.w   t_color(a6),d0
	moveq    #3,d3
	and.b    0(a0,d0.w),d3
	beq      t3_no                            ; white
	moveq    #2,d4
	subq.w   #1,d3
	beq      t3_mode
	moveq    #3,d4
	subq.w   #1,d3
	beq      t3_mode
	bra      t3_no

t3_words:	dc.w     1,2,0,3                          ; by planes - 1
	IFD      FALCON
	dc.w     0,0,0,4
	ENDC
t3_kernels:
	dc.w     t3_1r-t3_kernels,t3_1t-t3_kernels
	dc.w     t3_2r-t3_kernels,t3_2t-t3_kernels
	dc.w     t3_2c-t3_kernels,t3_2d-t3_kernels        ; four colours: first plane, second plane
	dc.w     t3_4r-t3_kernels,t3_4t-t3_kernels
	dc.w     t3_1rb-t3_kernels,t3_1tb-t3_kernels      ; bold
	dc.w     t3_2rb-t3_kernels,t3_2tb-t3_kernels
	dc.w     t3_2cb-t3_kernels,t3_2db-t3_kernels
	dc.w     t3_4rb-t3_kernels,t3_4tb-t3_kernels
	IFD      FALCON
	dc.w     t3_8r-t3_kernels,t3_8t-t3_kernels
	dc.w     t3_8rb-t3_kernels,t3_8tb-t3_kernels
	ENDC

; What kind of text does this workstation draw? As td_look (textfast.s), and which set of letters.
t3_look:
	bmi      t3_ord
	bsr.s    t3_look_at
	tst.w    d5
	bpl      td_030
	bra      t3_ord
t3_look_at:                                       ; d5 and t_plain.   Uses d0-d3/d7/a0-a1
	moveq    #-1,d5
	move.w   t_effects(a6),d3                 ; d3 effects
	move.w   d3,d0
	andi.w   #(~(T_BOLD|T_LIGHT|T_ITALICS|T_UNDERLINED))&$ffff,d0
	or.w     t_rotation(a6),d0
	or.w     t_hor(a6),d0
	or.w     bitmap_width(a6),d0
	or.w     t_prop(a6),d0                    ; t_prop and t_grow
	bne.s    t3_look_set
	lea      td_fonts,a0
	moveq    #2,d2
t3_look_font:
	movem.l  (a0)+,d0-d1/a1                   ; header, offsets, image
	move.w   (a0)+,d7                         ; lines
	cmpa.l   t_image(a6),a1
	bne.s    t3_look_next
	cmp.l    t_offtab(a6),d1
	bne.s    t3_look_next
	cmp.l    t_fonthdr(a6),d0
	bne.s    t3_look_next
	cmp.w    t_cheight(a6),d7
	bne.s    t3_look_next
	bsr.s    t3_look_glyphs
	bne.s    t3_look_set
	move.l   a0,t_glyphs(a6)
	move.w   d7,d5
	move.w   t_ver(a6),d0
	add.w    d0,d0
	move.w   t_base(a6,d0.w),t_plain_top(a6)
	bra.s    t3_look_set
t3_look_next:
	dbra     d2,t3_look_font
t3_look_set:
	move.w   d5,t_plain(a6)
	rts

; The letters for the effects d3 in the font with d7 lines -> a0, Z set when there are any. d0 is used
t3_look_glyphs:
	lea      glyphs_8x8,a0
	cmpi.w   #8,d7
	beq.s    t3_lg_plain
	lea      glyphs_030,a0
	cmpi.w   #16,d7
	beq.s    t3_lg_plain
	tst.w    d3                               ; the 6x6 font: only as it is
	rts
t3_lg_plain:
	tst.w    d3
	beq.s    t3_lg_exit
	tst.w    eff_ready
	beq.s    t3_lg_none
	move.w   t_thicken(a6),d0                 ; the system fonts have 0 in both
	or.w     t_uline(a6),d0
	bne.s    t3_lg_exit
	move.w   t_whole_off(a6),d0               ; how far to the right italic text starts: 3 or 7 as a rule
	sub.w    t_left_off(a6),d0
	cmpi.w   #15,d0
	bhi.s    t3_lg_exit
	moveq    #T_BOLD|T_LIGHT,d0
	and.w    d3,d0                            ; d0 which set: bit 0 bold, bit 1 light, bit 2 underlined
	btst     #T_UNDERLINED_BIT,d3
	beq.s    t3_lg_slope
	addq.w   #4,d0
t3_lg_slope:
	btst     #T_ITALICS_BIT,d3
	beq.s    t3_lg_set
	btst     #T_LIGHT_BIT,d3
	bne.s    t3_lg_dots
	tst.w    d0                               ; nothing but italic: the letters as they are
	bne.s    t3_lg_set
	rts
t3_lg_dots:                                       ; the other light: 8, bit 0 bold, bit 1 underlined
	lsr.w    #1,d0                            ; (bit 0 to the X flag, light is bit 0 now, underlined bit 1)
	andi.w   #2,d0
	btst     #T_BOLD_BIT,d3
	beq.s    t3_lg_dots2
	addq.w   #1,d0
t3_lg_dots2:
	addq.w   #8,d0
t3_lg_set:
	mulu.w   #GLYPH_SET,d0
	lea      glyphs_eff-GLYPH_SET,a0
	adda.l   d0,a0
	cmpi.w   #8,d7
	beq.s    t3_lg_exit
	lea      8*256(a0),a0
	cmp.w    d0,d0
t3_lg_exit:
	rts
t3_lg_none:
	moveq    #1,d0
	rts

; a character above 255, or a marked one: back to the ordinary way, which draws all of it (perhaps again: these two modes give the same picture twice)
t3_above_edge:
	addq.l   #4,sp
t3_above:
	movem.l  tf_regs(sp),d6/a2-a3/a6
	lea      TF_SIZE(sp),sp
	bra      t3_no
t3_end:
	movea.l  tf_regs+12(sp),a6
	lea      TF_SIZE(sp),sp
	rts

T3NEXT	MACRO                                     ; the next column: \1 planes
	IFGE     \1-8
	lea      \1*2(a1),a1
	ELSE
	addq.l   #\1*2,a1
	ENDC
	ENDM
; two longs, lines 0 to 3 of the left and of the right letter, become lines 0 and 2 of both (\1) and lines 1 and 3 (\2)
T3PAIR	MACRO                                     ; \3 is used
	move.l   \2,\3
	lsr.l    #8,\3
	eor.l    \1,\3
	and.l    #$00ff00ff,\3
	eor.l    \3,\1
	lsl.l    #8,\3
	eor.l    \3,\2
	ENDM
; Two lines \1, moved to the right: with the rest \2 of the column before they are in \3, the new rest is in \2; \4 is used. The rest has more in
; it than it should, d6 (pixels that stay in their column) takes care of that. d2: 16 - d7. (No rotates: see CPSHIFT in blit030.s)
T3SHIFTK	MACRO
	move.l   \1,\3
	lsl.l    d2,\1
	lsr.l    d7,\3
	move.l   \2,\4
	eor.l    \4,\3
	and.l    d6,\3
	eor.l    \4,\3
	movea.l  \1,\2
	ENDM
; the same for the edges: into d4, d5 is used, d2 is not needed
T3SHIFT	MACRO
	moveq    #16,d5
	sub.w    d7,d5
	move.l   \1,d4
	lsl.l    d5,\1
	lsr.l    d7,d4
	move.l   \2,d5
	eor.l    d5,d4
	and.l    d6,d4
	eor.l    d5,d4
	movea.l  \1,\2
	ENDM
; The two lines d4 for the planes, d4 and d5: \1 is free   \2 planes (2 or 4)   \3 mode: 0 replace, 1 transparent, 2 and 3 replace, only one of the two
; planes
T3EXP	MACRO
	IFGE     \3-2
	IFEQ     \3-2
	move.l   d4,d5
	clr.w    d4
	swap     d5
	clr.w    d5
	ELSE
	moveq    #0,d5
	move.w   d4,d5
	clr.w    d4
	swap     d4
	ENDC
	ELSE
	move.l   d4,d5
	swap     d5
	move.w   d4,\1
	move.w   d5,d4                            ; d4 the first line twice
	move.w   \1,d5                            ; d5 the second one
	ENDC
	ENDM
; One line to the screen: \1 it   \2 where   \3 planes   \4 mode   (one plane: the word, the other line is in the upper half)
T3PUT	MACRO
	IFEQ     \3-1
	IFEQ     \4
	move.w   \1,\2(a1)
	ELSE
	tst.w    \1
	beq.s    .a\@
	or.w     \1,\2(a1)
.a\@:
	ENDC
	ELSE
	IFNE     \4-1
	move.l   \1,\2(a1)
	IFGE     \3-4
	move.l   \1,\2+4(a1)
	ENDC
	IFEQ     \3-8
	move.l   \1,\2+8(a1)
	move.l   \1,\2+12(a1)
	ENDC
	ELSE
	tst.l    \1
	beq.s    .a\@
	or.l     \1,\2(a1)
	IFGE     \3-4
	or.l     \1,\2+4(a1)
	ENDC
	IFEQ     \3-8
	or.l     \1,\2+8(a1)
	or.l     \1,\2+12(a1)
	ENDC
.a\@:
	ENDC
	ENDC
	ENDM
; Two lines \1 at an edge, at \2 and \3, pixels to leave alone d6; \4 planes, \5 mode. Both are read before the first one is written: a cycle of the
; bus is lost only once. d4, d5 and a0 are used
T3EDGE	MACRO
	IFEQ     \4-1
	IFEQ     \5
	move.w   \3(a1),d5
	movea.w  \2(a1),a0
	eor.w    \1,d5
	and.w    d6,d5
	eor.w    \1,d5
	move.w   d5,\3(a1)
	swap     \1
	move.w   a0,d5
	eor.w    \1,d5
	and.w    d6,d5
	eor.w    \1,d5
	move.w   d5,\2(a1)
	ELSE
	and.l    d6,\1                            ; (d6 the other way round: pixels to draw)
	or.w     \1,\3(a1)
	swap     \1
	or.w     \1,\2(a1)
	ENDC
	ELSE
	IFEQ     \5-1
	and.l    d6,\1
	ENDC
	move.l   \1,d4
	swap     d4
	move.w   \1,d5
	move.w   d4,\1
	move.w   d5,d4
	IFEQ     \5-2
	clr.w    \1
	clr.w    d4
	ENDC
	IFEQ     \5-3
	and.l    #$0000ffff,\1
	and.l    #$0000ffff,d4
	ENDC
	IFNE     \5-1
	IFEQ     \4-2
	T3EDGE2  \1,\2,d4,\3
	ELSE
	T3EDGE2  \1,\2,\1,\2+4
	IFEQ     \4-8
	T3EDGE2  \1,\2+8,\1,\2+12
	ENDC
	T3EDGE2  d4,\3,d4,\3+4
	IFEQ     \4-8
	T3EDGE2  d4,\3+8,d4,\3+12
	ENDC
	ENDC
	ELSE
	or.l     \1,\2(a1)
	IFGE     \4-4
	or.l     \1,\2+4(a1)
	ENDC
	IFEQ     \4-8
	or.l     \1,\2+8(a1)
	or.l     \1,\2+12(a1)
	ENDC
	or.l     d4,\3(a1)
	IFGE     \4-4
	or.l     d4,\3+4(a1)
	ENDC
	IFEQ     \4-8
	or.l     d4,\3+8(a1)
	or.l     d4,\3+12(a1)
	ENDC
	ENDC
	ENDC
	ENDM
T3EDGE2	MACRO                                     ; \1 to \2, \3 to \4
	move.l   \2(a1),d5
	movea.l  \4(a1),a0
	eor.l    \1,d5
	and.l    d6,d5
	eor.l    \1,d5
	move.l   d5,\2(a1)
	move.l   a0,d5
	eor.l    \3,d5
	and.l    d6,d5
	eor.l    \3,d5
	move.l   d5,\4(a1)
	ENDM
; One letter in one half of a column, on a byte: lines 0 to 3 are in d0, 4 to 7 in d2.   \1 0 left half, 1 right   \2 planes   \3 mode   \4 bytes in
; a line of the screen
T3ONE	MACRO
	IFEQ     ((\2+4)/8)*(1-((\3-1)*(\3-1)))-1   ; 4 or 8 planes and transparent
	T3ONEOR  d0,\1,0,\2,\4
	T3ONEOR  d2,\1,4*\4,\2,\4
	ELSE
	T3ONE4   d0,\1,\2,\3,\4
	T3ONE4   d2,4*\4+\1,\2,\3,\4
	ENDC
	ENDM
; four lines \1 of a letter in black, transparent: the byte goes into two planes with one long, and lines without a point are left out.   \2 0 left half of the column, 1 right
;   \3 the first line   \4 planes   \5 bytes in a line of the screen.   d1, d4 and d5 are used
T3ONEOR	MACRO
	move.l   \1,d1
	IFEQ     \2
	and.l    #$ff00ff00,\1                    ; lines 0 and 2
	lsl.l    #8,d1
	and.l    #$ff00ff00,d1                    ; lines 1 and 3
	ELSE
	lsr.l    #8,\1
	and.l    #$00ff00ff,\1
	and.l    #$00ff00ff,d1
	ENDC
	move.l   \1,d4
	T3EXP    \1,\4,1
	T3PUT    d4,\3,\4,1
	T3PUT    d5,\3+2*\5,\4,1
	move.l   d1,d4
	T3EXP    d1,\4,1
	T3PUT    d4,\3+1*\5,\4,1
	T3PUT    d5,\3+3*\5,\4,1
	ENDM
T3ONE4	MACRO
	T3ONE1   \1,3*\5+\2,\3,\4
	lsr.l    #8,\1
	T3ONE1   \1,2*\5+\2,\3,\4
	lsr.l    #8,\1
	T3ONE1   \1,1*\5+\2,\3,\4
	lsr.l    #8,\1
	T3ONE1   \1,\2,\3,\4
	ENDM
T3ONE1	MACRO                                     ; the byte \1 to \2 in each plane   \3 planes   \4 mode
	IFNE     \4-1
	T3BYTES  \1,\2,\3,\4
	ELSE
	tst.b    \1
	beq.s    .none\@
	or.b     \1,\2(a1)
	IFNE     \3-1
	or.b     \1,\2+2(a1)
	IFGE     \3-4
	or.b     \1,\2+4(a1)
	or.b     \1,\2+6(a1)
	ENDC
	IFEQ     \3-8
	or.b     \1,\2+8(a1)
	or.b     \1,\2+10(a1)
	or.b     \1,\2+12(a1)
	or.b     \1,\2+14(a1)
	ENDC
	ENDC
.none\@:
	ENDC
	ENDM
T3BYTES	MACRO                                     ; the byte \1 to \2 in each plane   \3 planes
	IFEQ     \4-3
	clr.b    \2(a1)
	ELSE
	move.b   \1,\2(a1)
	ENDC
	IFNE     \3-1
	IFEQ     \4-2
	clr.b    \2+2(a1)
	ELSE
	move.b   \1,\2+2(a1)
	ENDC
	IFGE     \3-4
	move.b   \1,\2+4(a1)
	move.b   \1,\2+6(a1)
	ENDC
	IFEQ     \3-8
	move.b   \1,\2+8(a1)
	move.b   \1,\2+10(a1)
	move.b   \1,\2+12(a1)
	move.b   \1,\2+14(a1)
	ENDC
	ENDC
	ENDM

; a bold letter that would reach into the next one?
T3MARKS	MACRO                                     ; \1 0: there are none   \2 where to go then
	IFNE     \1
	moveq    #EFF_MARK,d4
	cmp.l    d4,d0
	beq      \2
	cmp.l    d4,d1
	beq      \2
	ENDC
	ENDM

; the next letter into d0 and d2   \1 as for T3MARKS
T3LETTER	MACRO
	moveq    #0,d4
	move.w   (a6)+,d4
	move.l   0(a0,d4.w*8),d0
	move.l   4(a0,d4.w*8),d2
	IFNE     \1
	moveq    #EFF_MARK,d4
	cmp.l    d4,d0
	beq      t3_above_edge
	ENDC
	ENDM

	IFD      FALCON
T3EIGHTS	EQU      8                                ; as many planes have loops of their own for the middle part
	ELSE
T3EIGHTS	EQU      0
	ENDC

	IFD      FALCON
; Whole columns with eight planes, four lines each: \1 name  \2 mode (0 replace, 1 transparent)  \3 bytes in a line of the screen  \4 1 bold: look for marks
;   \5/\6 what is left over of the column before  \7 0 upper, 4 lower half of the letters
;   a0 letters  a1 screen  a6 characters  d2 16 - shift  d6 pixels that stay  d7 columns - 1 and shift.   At the end a1 is at the next column
; Replace: lines 1 and 3 are shifted while 0 and 2 are written, and the next 0 and 2 while 1 and 3 are.
T3MARK2	MACRO                                     ; \1 0: there are none   d5 is used
	IFNE     \1
	moveq    #EFF_MARK,d5
	cmp.l    d5,d4
	beq      t3_above
	cmp.l    d5,d1
	beq      t3_above
	ENDC
	ENDM
T3EIGHT	MACRO
	move.l   (a6)+,d5
	move.l   \7(a0,d5.w*8),d1
	swap     d5
	move.l   \7(a0,d5.w*8),d4
	T3MARK2  \4
	T3PAIR   d4,d1,d5                         ; d4 lines 0 and 2, d1 1 and 3
	T3SHIFTK d4,\5,d0,d5
	move.l   d0,d4
	T3EXP    d0,8,0                           ; d4 line 0 twice, d5 line 2
	bra      \1_loop
	IFEQ     \2
	CNOP     0,4
\1_loop:
	move.l   d4,(a1)                          ; line 0
	move.l   d1,d0
	lsl.l    d2,d1
	move.l   d4,4(a1)
	lsr.l    d7,d0
	move.l   d4,8(a1)
	move.l   \6,d3
	eor.l    d3,d0
	and.l    d6,d0
	move.l   d4,12(a1)
	eor.l    d3,d0
	movea.l  d1,\6
	move.l   d0,d3
	move.l   d5,2*\3(a1)                      ; line 2
	swap     d3
	move.w   d0,d1
	move.l   d5,2*\3+4(a1)
	move.w   d3,d0                            ; d0 line 1 twice
	move.w   d1,d3                            ; d3 line 3 twice
	move.l   d5,2*\3+8(a1)
	move.l   d5,2*\3+12(a1)
	subi.l   #$10000,d7
	bmi      \1_last
	move.l   (a6)+,d5                         ; two characters
	move.l   \7(a0,d5.w*8),d1
	swap     d5
	move.l   \7(a0,d5.w*8),d4
	T3MARK2  \4
	move.l   d0,\3(a1)                        ; line 1
	move.l   d1,d5
	lsr.l    #8,d5
	move.l   d0,\3+4(a1)
	eor.l    d4,d5
	and.l    #$00ff00ff,d5
	move.l   d0,\3+8(a1)
	eor.l    d5,d4
	lsl.l    #8,d5
	move.l   d0,\3+12(a1)
	eor.l    d5,d1
	move.l   d4,d5
	move.l   d3,3*\3(a1)                      ; line 3
	lsl.l    d2,d4
	move.l   d3,3*\3+4(a1)
	lsr.l    d7,d5
	move.l   \5,d0
	move.l   d3,3*\3+8(a1)
	eor.l    d0,d5
	and.l    d6,d5
	eor.l    d0,d5
	move.l   d3,3*\3+12(a1)
	movea.l  d4,\5
	move.l   d5,d4
	swap     d5
	move.w   d4,d0
	move.w   d5,d4                            ; d4 line 0 twice
	move.w   d0,d5                            ; d5 line 2 twice
	lea      16(a1),a1
	bra      \1_loop
\1_last:
	T3PUT    d0,\3,8,0
	T3PUT    d3,3*\3,8,0
	lea      16(a1),a1
	ELSE
	CNOP     0,4
\1_loop:
	T3PUT    d4,0,8,1
	T3PUT    d5,2*\3,8,1
	T3SHIFTK d1,\6,d4,d5
	T3EXP    d1,8,1
	T3PUT    d4,\3,8,1
	T3PUT    d5,3*\3,8,1
	lea      16(a1),a1
	subi.l   #$10000,d7
	bmi.s    \1_last
	move.l   (a6)+,d5
	move.l   \7(a0,d5.w*8),d1
	swap     d5
	move.l   \7(a0,d5.w*8),d4
	T3MARK2  \4
	T3PAIR   d4,d1,d5
	T3SHIFTK d4,\5,d0,d5
	move.l   d0,d4
	T3EXP    d0,8,1
	bra      \1_loop
\1_last:
	ENDC
	ENDM

; Whole columns of a string that starts on a byte, for a 68030 without fast RAM: 16 bits at a time come from the memory, letters, screen and program alike.
; Nothing is shifted, all of the loop is in the cache, and the work is done while the writes are on their way.
; \1 label  \2 planes  \3 mode (0 replace, 1 transparent)  \4 bytes in a line of the screen  \5 1 bold: look for marks
;   a0 letters   a1 screen   a6 characters   d7 columns - 1      a1 stays at the last column
T3BYTE	MACRO
	CNOP     0,4
\1:
	move.l   #$00ff00ff,d6
	bra.s    \1_in
	CNOP     0,16
\1_loop:
	T3NEXT   \2
\1_in:
	move.l   (a6)+,d3                         ; two characters
	move.l   0(a0,d3.w*8),d1                  ; four lines of the right one
	move.l   4(a0,d3.w*8),d2
	swap     d3
	move.l   0(a0,d3.w*8),d0                  ; and of the left one
	T3MARKS  \5,t3_above
	T3PAIRD  d0,d1,d4                         ; d0 lines 0 and 2, d1 1 and 3
	T3BYTE2  d0,0,2*\4,\2,\3
	T3BYTE2  d1,1*\4,3*\4,\2,\3
	move.l   4(a0,d3.w*8),d0
	T3PAIRD  d0,d2,d4
	T3BYTE2  d0,4*\4,6*\4,\2,\3
	T3BYTE2  d2,5*\4,7*\4,\2,\3
	dbra     d7,\1_loop
	ENDM
T3PAIRD	MACRO                                     ; T3PAIR with the mask in d6
	move.l   \2,\3
	lsr.l    #8,\3
	eor.l    \1,\3
	and.l    d6,\3
	eor.l    \3,\1
	lsl.l    #8,\3
	eor.l    \3,\2
	ENDM
T3BYTE2	MACRO                                     ; the two lines in \1 to \2 and \3   \4 planes   \5 mode
	IFEQ     \4-1
	IFEQ     \5
	move.w   \1,\3(a1)
	swap     \1
	move.w   \1,\2(a1)
	ELSE
	or.w     \1,\3(a1)
	swap     \1
	or.w     \1,\2(a1)
	ENDC
	ELSE
	move.l   \1,d4
	swap     d4
	move.w   d4,d5
	move.w   \1,d4                            ; (d4 the second line in both halves in the end)
	move.w   d5,\1
	swap     \1
	move.w   d5,\1
	exg      \1,d4
	T3PUT    d4,\2,\4,\5
	T3PUT    \1,\3,\4,\5
	ENDC
	ENDM
	ENDC

; The loop: letters are read four lines at a time. Two lines are kept ready for the screen: they go there right after the letters have been
; read, and while they are on their way the next ones are put together: nothing else needs the bus then. Only one write can be on its way,
; so the work is shared out between the writes.
; The whole string: \1 label  \2 planes  \3 mode  \4 bytes in a line of the screen  \5 1 bold: look for marks
T3KERNEL	MACRO
\1:
	movem.l  (sp),a0-a1/a6                    ; (tf_table, tf_screen, tf_chars)
	move.l   tf_mask(sp),d6
	moveq    #0,d7
	move.w   tf_shift(sp),d7
	suba.l   a2,a2                            ; what is left over of the column before, two lines each
	suba.l   a3,a3
	suba.l   a4,a4
	suba.l   a5,a5
	move.w   tf_first(sp),d5
	bmi.s    \1_no_first
	move.l   tf_keep_l(sp),tf_keep(sp)
	bsr      \1_edge
	movea.l  (sp),a0                          ; tf_table
\1_no_first:
	move.w   tf_middle(sp),d7
	bmi      \1_no_middle
	IFD      FALCON
	IFLE     \3-1
	tst.w    tf_shift(sp)                     ; on a byte: nothing to shift, and the loop fits into the cache of the 68030 (falctext.s)
	beq      \1_byte
	ENDC
	ENDC
	swap     d7
	move.w   tf_shift(sp),d7
	moveq    #16,d2
	sub.w    d7,d2
	IFD      FALCON
	IFEQ     \2-8
	movem.l  a1/a6,tf_half(sp)                ; the upper four lines of the whole string, then the lower ones: so the loop fits into the cache
	T3EIGHT  \1_h1,\3,\4,\5,a2,a3,0
	movem.l  tf_half(sp),a1/a6
	lea      4*\4(a1),a1
	move.w   tf_middle(sp),d7
	swap     d7
	move.w   tf_shift(sp),d7
	T3EIGHT  \1_h2,\3,\4,0,a4,a5,4
	lea      -4*\4(a1),a1
	ENDC
	ENDC
	IFNE     (\2)-T3EIGHTS
	move.l   (a6)+,d3
	move.l   0(a0,d3.w*8),d1
	swap     d3
	move.l   0(a0,d3.w*8),d0
	T3MARKS  \5,t3_above
	T3PAIR   d0,d1,d4
	bra.s    \1_in
	CNOP     0,16
\1_loop:
	move.l   (a6)+,d3                         ; two characters
	move.l   0(a0,d3.w*8),d1                  ; the upper four lines of the right one
	swap     d3
	move.l   0(a0,d3.w*8),d0                  ; and of the left one
	IFEQ     \2-1
	T3PUT    d5,7*\4,\2,\3                    ; the last two lines of the column before
	T3MARKS  \5,t3_above
	T3PAIR   d0,d1,d4
	swap     d5
	T3PUT    d5,5*\4,\2,\3
	T3NEXT   \2
\1_in:
	T3SHIFTK d0,a2,d4,d5
	T3PUT    d4,2*\4,\2,\3
	T3SHIFTK d1,a3,d5,d0
	swap     d4
	T3PUT    d4,0,\2,\3
	move.l   d3,d1
	swap     d1
	move.l   4(a0,d3.w*8),d0                  ; the lower four
	move.l   4(a0,d1.w*8),d1
	T3PUT    d5,3*\4,\2,\3
	T3PAIR   d0,d1,d4
	swap     d5
	T3PUT    d5,1*\4,\2,\3
	T3SHIFTK d0,a4,d4,d5
	T3PUT    d4,6*\4,\2,\3
	T3SHIFTK d1,a5,d5,d0
	swap     d4
	T3PUT    d4,4*\4,\2,\3
	subi.l   #$10000,d7
	bpl      \1_loop
	T3PUT    d5,7*\4,\2,\3
	swap     d5
	T3PUT    d5,5*\4,\2,\3
	ELSE
	T3PUT    d4,5*\4,\2,\3                    ; the last two lines of the column before
	T3MARKS  \5,t3_above
	T3PAIR   d0,d1,d4
	T3PUT    d5,7*\4,\2,\3
	T3NEXT   \2
\1_in:
	T3SHIFTK d0,a2,d4,d5
	T3EXP    d0,\2,\3
	T3PUT    d4,0,\2,\3
	T3PUT    d5,2*\4,\2,\3
	T3SHIFTK d1,a3,d4,d5
	T3EXP    d1,\2,\3
	move.l   d3,d1
	swap     d1
	move.l   4(a0,d3.w*8),d0                  ; the lower four
	move.l   4(a0,d1.w*8),d1
	T3PUT    d4,1*\4,\2,\3
	T3PAIR   d0,d1,d4
	T3PUT    d5,3*\4,\2,\3
	T3SHIFTK d0,a4,d4,d5
	T3EXP    d0,\2,\3
	T3PUT    d4,4*\4,\2,\3
	T3PUT    d5,6*\4,\2,\3
	T3SHIFTK d1,a5,d4,d5
	T3EXP    d1,\2,\3
	subi.l   #$10000,d7
	bpl      \1_loop
	T3PUT    d4,5*\4,\2,\3
	T3PUT    d5,7*\4,\2,\3
	ENDC
	T3NEXT   \2
	ENDC
\1_no_middle:
	move.w   tf_last(sp),d5
	bmi.s    \1_no_last
	move.l   tf_keep_r(sp),tf_keep(sp)
	moveq    #0,d7
	move.w   tf_shift(sp),d7
	bsr      \1_edge
\1_no_last:
	subq.w   #1,tf_rounds(sp)
	beq      t3_end
	addi.l   #2048,(sp)                       ; (tf_table) the lower halves
	addi.l   #8*\4,tf_screen(sp)
	bra      \1

	IFD      FALCON
	IFLE     \3-1
	T3BYTE   \1_byte,\2,\3,\4,\5
	moveq    #-1,d6                           ; (tf_mask, for the edge)
	T3NEXT   \2
	bra      \1_no_middle
	ENDC
	ENDC
; a column with an edge: d5 letters.   a0 is used
\1_edge:
	tst.w    d7
	bne      \1_some
	cmpi.w   #1,d5                            ; one letter on a byte?
	beq      \1_one_left
	cmpi.w   #2,d5
	bne      \1_some
	cmpi.w   #$ff00,tf_keep+4(sp)
	bne      \1_some
	T3LETTER \5
	T3ONE    1,\2,\3,\4
	T3NEXT   \2
	rts
\1_one_left:
	cmpi.w   #$00ff,tf_keep+4(sp)
	bne      \1_some
	T3LETTER \5
	T3ONE    0,\2,\3,\4
	T3NEXT   \2
	rts
\1_some:
	moveq    #0,d0
	moveq    #0,d1
	moveq    #0,d2
	moveq    #0,d3
	moveq    #0,d4
	lsr.w    #1,d5
	bcc.s    \1_e1
	move.w   (a6)+,d4
	move.l   0(a0,d4.w*8),d0
	move.l   4(a0,d4.w*8),d2
\1_e1:
	lsr.w    #1,d5
	bcc.s    \1_e2
	move.w   (a6)+,d4
	move.l   0(a0,d4.w*8),d1
	move.l   4(a0,d4.w*8),d3
\1_e2:
	T3MARKS  \5,t3_above_edge
	move.l   a6,tf_letter+4(sp)
	move.l   tf_keep+4(sp),d4
	IFEQ     \3-1
	not.l    d4
	ENDC
	movea.l  d4,a6
; four lines, and then four more: the code is only read once from memory. d7.bit 31 tells which time it is
\1_half:
	T3PAIR   d0,d1,d4
	T3SHIFT  d0,a2
	move.l   d4,d0
	T3SHIFT  d1,a3
	move.l   d4,d1
	exg      d6,a6
	T3EDGE   d0,0,2*\4,\2,\3
	T3EDGE   d1,1*\4,3*\4,\2,\3
	exg      d6,a6
	move.l   d2,d0
	move.l   d3,d1
	exg      a2,a4
	exg      a3,a5
	lea      4*\4(a1),a1
	bchg     #31,d7
	beq      \1_half
	lea      \2*2-8*\4(a1),a1
	movea.l  tf_letter+4(sp),a6
	rts
	ENDM

	IFD      FALCON
	T3KERNEL t3_1r,1,0,LB,0
	T3KERNEL t3_1t,1,1,LB,0
	T3KERNEL t3_2r,2,0,LB,0
	T3KERNEL t3_2t,2,1,LB,0
	T3KERNEL t3_2c,2,2,LB,0
	T3KERNEL t3_2d,2,3,LB,0
	T3KERNEL t3_4r,4,0,LB,0
	T3KERNEL t3_4t,4,1,LB,0
	T3KERNEL t3_8r,8,0,LB,0
	T3KERNEL t3_8t,8,1,LB,0
	T3KERNEL t3_1rb,1,0,LB,1
	T3KERNEL t3_1tb,1,1,LB,1
	T3KERNEL t3_2rb,2,0,LB,1
	T3KERNEL t3_2tb,2,1,LB,1
	T3KERNEL t3_2cb,2,2,LB,1
	T3KERNEL t3_2db,2,3,LB,1
	T3KERNEL t3_4rb,4,0,LB,1
	T3KERNEL t3_4tb,4,1,LB,1
	T3KERNEL t3_8rb,8,0,LB,1
	T3KERNEL t3_8tb,8,1,LB,1
	ELSE
	T3KERNEL t3_1r,1,0,80,0
	T3KERNEL t3_1t,1,1,80,0
	T3KERNEL t3_2r,2,0,160,0
	T3KERNEL t3_2t,2,1,160,0
	T3KERNEL t3_2c,2,2,160,0
	T3KERNEL t3_2d,2,3,160,0
	T3KERNEL t3_4r,4,0,160,0
	T3KERNEL t3_4t,4,1,160,0
	T3KERNEL t3_1rb,1,0,80,1
	T3KERNEL t3_1tb,1,1,80,1
	T3KERNEL t3_2rb,2,0,160,1
	T3KERNEL t3_2tb,2,1,160,1
	T3KERNEL t3_2cb,2,2,160,1
	T3KERNEL t3_2db,2,3,160,1
	T3KERNEL t3_4rb,4,0,160,1
	T3KERNEL t3_4tb,4,1,160,1
	ENDC

; The 8x16 font for t3_16: the upper halves of all characters, then the lower ones. By the start-up code on a 68020 and up.
; All registers kept.
init_030:
	movem.l  d0-d2/a0-a2,-(sp)
	move.l   (phystop).w,st_top
	lea      glyphs_030,a1
	lea      dat_table_10pt,a0
	moveq    #1,d2
i030_half:
	move.w   #255,d0
i030_char:
	movea.l  a0,a2
	moveq    #7,d1
i030_line:
	move.b   (a2),(a1)+
	lea      256(a2),a2
	dbra     d1,i030_line
	addq.l   #1,a0
	dbra     d0,i030_char
	lea      7*256(a0),a0
	dbra     d2,i030_half
	movem.l  (sp)+,d0-d2/a0-a2
	rts

; The letters with effects, by the start-up code when we are in fast RAM. Sets of GLYPH_SET bytes: 8x8, then the 8x16 font like
; glyphs_030. 1 to 7: bit 0 bold, bit 1 light, bit 2 underlined. 8 to 11 for italics: always light, whose dots go with the slope;
; bit 0 bold, bit 1 underlined. The order is that of text_ord: bold, underlined, light. All registers kept.
EFF_MARK	EQU      1                        ; the first long of a bold letter that would reach into the next one. No other can
			; look like that: a dot at the right end of its fourth line would have one to its left, or be taken out by light
init_eff:
	movem.l  d0-d7/a0-a3,-(sp)
	lea      glyphs_eff,a1
	moveq    #1,d7                            ; d7 which set
ieff_set:
	move.w   d7,d6                            ; d6 bit 0 bold, bit 1 underlined
	and.w    #3,d6
	move.l   #$55aa55aa,d5                    ; d5 the dots of light: line 0 $5555, then turned by one every line
	cmpi.w   #8,d7
	bcs.s    ieff_kind
	move.l   #$5555aaaa,d5                    ; and once more at each step of the slope
	bra.s    ieff_fonts
ieff_kind:
	btst     #1,d7
	bne.s    ieff_light
	moveq    #-1,d5
ieff_light:
	moveq    #1,d6
	and.w    d7,d6
	btst     #2,d7
	beq.s    ieff_fonts
	addq.w   #2,d6
ieff_fonts:
	lea      glyphs_8x8,a0
	move.w   d6,d4                            ; d4 the same, for the part at hand
	suba.l   a2,a2                            ; a2 to the other half of the letter: none
	bsr.s    ieff_part
	lea      glyphs_030,a0                    ; upper halves: no line below them
	moveq    #1,d4
	and.w    d6,d4
	lea      8*256.w,a2
	bsr.s    ieff_part
	move.w   d6,d4
	lea      -8*256.w,a2
	bsr.s    ieff_part
	addq.w   #1,d7
	cmpi.w   #12,d7
	bcs.s    ieff_set
	move.w   #-1,eff_ready
	movem.l  (sp)+,d0-d7/a0-a3
	rts
; 256 times eight lines a0 -> a1
ieff_part:
	move.w   #255,d3
ieff_char:
	move.l   0(a0,a2.l),d2                    ; d2 all of its lines together
	or.l     4(a0,a2.l),d2
	move.l   (a0)+,d0
	move.l   (a0)+,d1
	or.l     d0,d2
	or.l     d1,d2
	btst     #0,d4
	beq.s    ieff_not_bold
	move.l   d0,a3
	lsr.l    #1,d0
	and.l    #$7f7f7f7f,d0
	exg      d2,a3
	or.l     d2,d0
	move.l   d1,d2
	lsr.l    #1,d2
	and.l    #$7f7f7f7f,d2
	or.l     d2,d1
	move.l   a3,d2
ieff_not_bold:
	btst     #1,d4
	beq.s    ieff_no_line
	or.w     #$00ff,d1
ieff_no_line:
	and.l    d5,d0
	and.l    d5,d1
	btst     #0,d4
	beq.s    ieff_store
	and.l    #$01010101,d2
	beq.s    ieff_store
	moveq    #EFF_MARK,d0
ieff_store:
	move.l   d0,(a1)+
	move.l   d1,(a1)+
	dbra     d3,ieff_char
	rts
	BSS
eff_ready:	ds.w     1                                ; -1: the sets are there
	TEXT

	mc68000
