; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; just030.s - v_justified in the 8x8 and 8x16 system fonts on a 68020 or 68030, straight to the screen. Part of EVDI. New code, 25 December 2026.
; Tried by text_justified (text_bmp.s) first; anything out of the ordinary goes on there. Plain letters that need not be cut, one, two or four
; planes, replace and transparent, black or in one of four colours.
; First a list with the place of every letter. Then the letters are put together in fast memory, the way the screen will be written: 16
; pixels wide columns of eight lines, a long for two lines (0 and 2, 1 and 3, 4 and 6, 5 and 7; the kernels of text030.s have them like
; that as well), so a letter is four longs in one column or in two. Then column after column goes to the screen.

	mc68020

TJ_MAX	EQU      160                      ; letters
; on the stack
tj_screen	EQU      0                        ; first column on the screen
tj_glyphs	EQU      4                        ; letters, eight bytes each
tj_columns	EQU      8                        ; the columns in fast memory
tj_list	EQU      12                       ; the letters: place (from the left edge of the first column), number * 8
tj_keep_l	EQU      16                       ; pixels to leave alone in the first column, for two lines; 0: it is not an edge
tj_keep_r	EQU      20                       ; and in the last one
tj_kernel	EQU      24
tj_a1	EQU      28                       ; contrl and intin, should it be refused after all
tj_line	EQU      36                       ; bytes for eight lines of the screen
tj_rounds	EQU      40                       ; 1 for 8 lines, 2 for 16
tj_count	EQU      42                       ; letters - 1
tj_cols	EQU      44                       ; columns
tj_middle	EQU      46                       ; columns without an edge
tj_left_x	EQU      48                       ; x where the first column starts
TJ_SIZE	EQU      52

tj_no:
	jmp      text_just_ord                    ; text_bmp.s

; a1 contrl   a2 &intin[2]   a3 ptsin   a6 workstation
tj_030:
	move.w   t_effects(a6),d0
	or.w     t_rotation(a6),d0
	or.w     bitmap_width(a6),d0
	or.w     t_prop(a6),d0                    ; t_prop and t_grow
	bne.s    tj_no
	move.w   v_nintin(a1),d6
	subq.w   #3,d6                            ; d6 letters - 1
	cmpi.w   #TJ_MAX-1,d6
	bhi.s    tj_no
	; how is it drawn?
	move.w   r_planes(a6),d3                  ; d3 (planes - 1) * 2
	add.w    d3,d3
	move.w   BYTES_LIN.w,d7                   ; d7 bytes in a line of the screen
	lea      t3_lines,a0
	cmp.w    0(a0,d3.w),d7
	bne.s    tj_no
	move.w   wr_mode(a6),d4                   ; d4 mode; 2 and 3: replace in the first or the second plane, the other one empty
	cmpi.w   #1,d4
	bhi.s    tj_no
	move.w   t_color(a6),d0
	cmpi.w   #BLACK,d0
	beq.s    tj_font
	tst.w    d4
	bne.s    tj_no
	cmpi.w   #2,d3
	bne.s    tj_no
	lea      color_map_tab,a0
	moveq    #3,d1
	and.b    0(a0,d0.w),d1
	beq.s    tj_no                            ; white
	moveq    #2,d4
	subq.w   #1,d1
	beq.s    tj_font
	moveq    #3,d4
	subq.w   #1,d1
	bne.s    tj_no
tj_font:                                          ; one of the two fonts with the image they had at the start?
	cmpi.l   #off_table_09pt,t_offtab(a6)
	bne      tj_no
	move.l   t_fonthdr(a6),d0
	lea      glyphs_8x8,a4
	moveq    #8,d5                            ; d5 lines
	cmpi.l   #font_hdr2,d0
	bne.s    tj_font16
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
	bra.s    tj_image
tj_font16:
	lea      glyphs_030,a4
	moveq    #16,d5
	cmpi.l   #font_hdr3,d0
	bne      tj_no
	cmpi.l   #dat_table_10pt,font_hdr3+dat_table
tj_image:
	bne      tj_no
	cmp.w    t_cheight(a6),d5
	bne      tj_no
	; where?
	move.w   2(a3),d1                         ; d1 y
	move.w   t_ver(a6),d0
	add.w    d0,d0
	sub.w    t_base(a6,d0.w),d1
	cmp.w    clip_ymin(a6),d1
	blt      tj_no
	add.w    d1,d5
	bvs      tj_no                            ; near the end of what a word can hold
	subq.w   #1,d5
	cmp.w    clip_ymax(a6),d5
	bgt      tj_no
	sub.w    d1,d5
	addq.w   #1,d5

	lea      -TJ_SIZE(sp),sp
	movem.l  a1-a2,tj_a1(sp)
	move.w   d6,tj_count(sp)
	move.l   a4,tj_glyphs(sp)
	add.w    d3,d3
	add.w    d4,d3                            ; (planes - 1) * 4 + mode
	lea      tj_kernels(pc),a0
	move.l   0(a0,d3.w*4),tj_kernel(sp)
	lsr.w    #3,d5
	move.w   d5,tj_rounds(sp)
	moveq    #0,d3
	move.w   d7,d3
	lsl.l    #3,d3
	move.l   d3,tj_line(sp)
	mulu.w   d7,d1
	movea.l  v_bas_ad.w,a1
	adda.l   d1,a1                            ; a1 first line
	move.w   4(a3),d2                         ; d2 length

	; how much room between the letters?   d4 first gaps, d4.high the others   d1 how many of the first   d7.high: after every letter
	move.w   d6,d5
	addq.w   #1,d5
	lsl.w    #3,d5                            ; d5 length without any
	moveq    #0,d7
	tst.w    -2(a2)
	beq.s    tj_words
	moveq    #-1,d7
	move.w   d6,d1
	cmpi.w   #8,d2                            ; room for one letter at least
	bge.s    tj_long
	moveq    #8,d2
tj_long:
	sub.w    d5,d2                            ; d2 pixels to add
	bra.s    tj_room
tj_words:
	moveq    #0,d1                            ; count the spaces
	movea.l  a2,a0
	move.w   d6,d4
tj_space:
	cmpi.w   #SPACE,(a0)+
	bne.s    tj_letter
	addq.w   #1,d1
tj_letter:
	dbra     d4,tj_space
	sub.w    d5,d2
	bpl.s    tj_room
	move.w   d1,d4                            ; no space gets smaller than nothing
	lsl.w    #3,d4
	neg.w    d4
	cmp.w    d2,d4
	ble.s    tj_room
	move.w   d4,d2
tj_room:
	add.w    d2,d5                            ; d5 length there will be
	ext.l    d5
	move.w   t_hor(a6),d4                     ; the letters start at x, or end there, or it is the middle
	beq.s    tj_from
	subq.w   #TA_CENTER,d4
	bne.s    tj_to
	move.w   d5,d4
	asr.w    #1,d4
	bra.s    tj_from
tj_to:
	moveq    #-1,d4
	add.w    d5,d4
tj_from:
	ext.l    d4
	movea.w  (a3),a0
	suba.l   d4,a0                            ; a0 x
	movea.w  clip_xmin(a6),a4
	cmpa.l   a4,a0
	blt      tj_back
	lea      -1(a0,d5.l),a5
	movea.w  clip_xmax(a6),a4
	cmpa.l   a4,a5
	bgt      tj_back
	move.w   a0,d0
	moveq    #15,d3
	and.w    d0,d3                            ; d3 first pixel in the first column
	sub.w    d3,d0
	move.w   d0,tj_left_x(sp)
	lsr.w    #4,d0
	move.w   r_planes(a6),d4
	add.w    d4,d4
	lea      t3_words,a0
	move.w   0(a0,d4.w),d4
	lsl.w    d4,d0
	adda.w   d0,a1
	move.l   a1,tj_screen(sp)
	moveq    #8,d4
	move.w   d4,d0
	tst.w    d2
	bne.s    tj_divide
	moveq    #-1,d7                           ; nothing to add
	moveq    #0,d1
tj_divide:
	tst.w    d1
	ble.s    tj_steps
	ext.l    d2
	divs.w   d1,d2
	add.w    d2,d4                            ; the first gaps
	bmi      tj_back
	move.w   d4,d0                            ; the others: one more
	addq.w   #1,d0
	swap     d2                               ; how many
	tst.w    d2
	bpl.s    tj_rest
	neg.w    d2
	subq.w   #2,d0                            ; or one less
	bmi      tj_back
tj_rest:
	sub.w    d2,d1                            ; d1 gaps of the first kind
tj_steps:
	swap     d4
	move.w   d0,d4
	swap     d4
	; the columns and the list: is there room in the buffer?
	moveq    #15+8,d0                         ; (a space at the end has its full width in any case)
	add.w    d3,d0
	add.w    d5,d0
	andi.w   #$fff0,d0                        ; bytes for the columns: 16 each, as many as pixels
	ext.l    d0
	movea.l  buffer_addr(a6),a1
	move.l   a1,tj_columns(sp)
	lea      0(a1,d0.l),a0
	move.l   a0,tj_list(sp)
	moveq    #0,d5
	move.w   d6,d5
	lsl.l    #2,d5
	addq.l   #4,d5
	add.l    d5,d0
	cmp.l    buffer_len(a6),d0
	bhi      tj_back
	; the list: d2 place
	move.w   d3,d2
	bra.s    tj_put
tj_plain:                                         ; between words only
	addq.w   #8,d2
	bra.s    tj_put
tj_next:
	tst.l    d7
	bmi.s    tj_gap
	cmpi.w   #SPACE*8,d0
	bne.s    tj_plain
tj_gap:
	add.w    d4,d2
	subq.w   #1,d1
	bne.s    tj_put
	swap     d4
tj_put:
	move.w   (a2)+,d0
	cmpi.w   #255,d0
	bhi      tj_back
	lsl.w    #3,d0
	move.w   d2,(a0)+
	move.w   d0,(a0)+
	dbra     d6,tj_next
	addq.w   #8,d2                            ; d2 where the last one ends
	move.w   tj_left_x(sp),d0
	add.w    d2,d0
	subq.w   #1,d0
	cmp.w    clip_xmax(a6),d0
	bgt      tj_back

	; the edges
	moveq    #0,d0
	tst.w    d3
	beq.s    tj_left
	moveq    #-1,d0
	lsr.w    d3,d0
	not.w    d0                               ; d0 to leave alone at the left
tj_left:
	moveq    #0,d1
	moveq    #15,d3
	and.w    d2,d3
	beq.s    tj_right
	moveq    #-1,d1
	lsr.w    d3,d1                            ; d1 at the right
tj_right:
	addi.w   #15,d2
	lsr.w    #4,d2
	move.w   d2,tj_cols(sp)
	subq.w   #1,d2
	bne.s    tj_wide
	or.w     d1,d0                            ; only one column
	moveq    #0,d1
	addq.w   #1,d2
	tst.w    d0
	beq.s    tj_edges
	subq.w   #1,d2
	bra.s    tj_edges
tj_wide:                                          ; d2 columns - 1
	addq.w   #1,d2
	tst.w    d0
	beq.s    tj_wide_r
	subq.w   #1,d2
tj_wide_r:
	tst.w    d1
	beq.s    tj_edges
	subq.w   #1,d2
tj_edges:
	move.w   d2,tj_middle(sp)
	move.w   d0,tj_keep_l(sp)
	move.w   d0,tj_keep_l+2(sp)
	move.w   d1,tj_keep_r(sp)
	move.w   d1,tj_keep_r+2(sp)

; eight lines: empty columns
tj_lines:
	movea.l  tj_columns(sp),a1
	movea.l  a1,a0
	move.w   tj_cols(sp),d1
	subq.w   #1,d1
	moveq    #0,d0
tj_clear:
	move.l   d0,(a0)+
	move.l   d0,(a0)+
	move.l   d0,(a0)+
	move.l   d0,(a0)+
	dbra     d1,tj_clear
; the letters
	movea.l  tj_list(sp),a5
	movea.l  tj_glyphs(sp),a4
	move.w   tj_count(sp),d6
	move.l   #$ff00ff00,d7
tj_char:
	move.l   (a5)+,d2
	lea      0(a4,d2.w),a0                    ; the letter
	swap     d2
	moveq    #15,d3
	and.w    d2,d3                            ; d3 first pixel in the column
	eor.w    d3,d2
	lea      0(a1,d2.w),a2                    ; a2 the column
	move.l   (a0)+,d0
	move.l   (a0),d4
	move.l   d0,d1
	and.l    d7,d0                            ; d0 lines 0 and 2, at the left of their words
	eor.l    d0,d1
	lsl.l    #8,d1                            ; d1 1 and 3
	move.l   d4,d5
	and.l    d7,d4                            ; d4 4 and 6
	eor.l    d4,d5
	lsl.l    #8,d5                            ; d5 5 and 7
	cmpi.w   #8,d3
	bhi.s    tj_two
	lsr.l    d3,d0
	lsr.l    d3,d1
	lsr.l    d3,d4
	lsr.l    d3,d5
	or.l     d0,(a2)+
	or.l     d1,(a2)+
	or.l     d4,(a2)+
	or.l     d5,(a2)
	dbra     d6,tj_char
	bra.s    tj_show
TJTWO	MACRO                                     ; two lines over the end of a column: what stays there, and the rest for the next one
	ror.l    d3,\1
	movea.l  \1,a3
	and.l    d2,\1
	or.l     \1,(a2)+
	suba.l   \1,a3
	move.l   a3,\1
	swap     \1
	or.l     \1,12(a2)
	ENDM
tj_two:
	move.l   tj_masks(pc,d3.w*4),d2
	TJTWO    d0
	TJTWO    d1
	TJTWO    d4
	TJTWO    d5
	dbra     d6,tj_char
tj_show:
	movea.l  tj_screen(sp),a1
	movea.l  tj_columns(sp),a4
	moveq    #0,d7
	move.w   tj_middle(sp),d7
	move.l   tj_keep_l(sp),d6
	movea.l  tj_kernel(sp),a0
	jmp      (a0)
tj_shown:
	subq.w   #1,tj_rounds(sp)
	beq.s    tj_exit
	move.l   tj_line(sp),d0                   ; the lower halves
	add.l    d0,tj_screen(sp)
	addi.l   #2048,tj_glyphs(sp)
	bra      tj_lines
tj_exit:
	lea      TJ_SIZE(sp),sp
	rts
tj_back:                                          ; nothing has been drawn
	movem.l  tj_a1(sp),a1-a2
	lea      TJ_SIZE(sp),sp
	bra      tj_no
	AL4
tj_masks:
	dc.l     $ffffffff,$7fff7fff,$3fff3fff,$1fff1fff,$0fff0fff,$07ff07ff,$03ff03ff,$01ff01ff
	dc.l     $00ff00ff,$007f007f,$003f003f,$001f001f,$000f000f,$00070007,$00030003,$00010001
tj_kernels:                                       ; (planes - 1) * 4 + mode
	dc.l     tj_1r,tj_1t,0,0,tj_2r,tj_2t,tj_2c,tj_2d,0,0,0,0,tj_4r,tj_4t,0,0
	IFD      FALCON
	dc.l     0,0,0,0,0,0,0,0,0,0,0,0,tj_8r,tj_8t,0,0
	ENDC

; the columns to the screen: \1 label  \2 planes  \3 0 replace, 1 transparent, 2 and 3 replace, only one of the two planes
;   \4 bytes in a line of the screen       a1 screen   a4 columns   d6 tj_keep_l   d7 columns without an edge
TJKERNEL	MACRO
\1:
	IFNE     \3-1
	tst.l    d6
	beq.s    \1_middle
	bsr      \1_edge
\1_middle:
	subq.w   #1,d7
	bmi      \1_right
	ELSE
	move.w   tj_cols(sp),d7                   ; what is not black stays as it is: no edges
	subq.w   #1,d7
	ENDC
	move.l   (a4)+,d0
	move.l   (a4)+,d1
	move.l   (a4)+,d2
	move.l   (a4)+,d3
	bra.s    \1_in
	CNOP     0,16
\1_loop:
	move.l   (a4)+,d0
	move.l   (a4)+,d1
	move.l   (a4)+,d2
	move.l   (a4)+,d3
	IFEQ     \2-1
	T3PUT    d4,7*\4,\2,\3
	swap     d4
	T3PUT    d4,5*\4,\2,\3
	T3NEXT   \2
\1_in:
	T3PUT    d0,2*\4,\2,\3
	swap     d0
	T3PUT    d0,0,\2,\3
	T3PUT    d1,3*\4,\2,\3
	swap     d1
	T3PUT    d1,1*\4,\2,\3
	T3PUT    d2,6*\4,\2,\3
	swap     d2
	T3PUT    d2,4*\4,\2,\3
	move.l   d3,d4
	dbra     d7,\1_loop
	T3PUT    d4,7*\4,\2,\3
	swap     d4
	T3PUT    d4,5*\4,\2,\3
	ELSE
	T3PUT    d4,5*\4,\2,\3
	T3PUT    d5,7*\4,\2,\3
	T3NEXT   \2
\1_in:
	move.l   d0,d4
	T3EXP    d0,\2,\3
	T3PUT    d4,0,\2,\3
	T3PUT    d5,2*\4,\2,\3
	move.l   d1,d4
	T3EXP    d1,\2,\3
	T3PUT    d4,1*\4,\2,\3
	T3PUT    d5,3*\4,\2,\3
	move.l   d2,d4
	T3EXP    d2,\2,\3
	T3PUT    d4,4*\4,\2,\3
	T3PUT    d5,6*\4,\2,\3
	move.l   d3,d4
	T3EXP    d3,\2,\3
	dbra     d7,\1_loop
	T3PUT    d4,5*\4,\2,\3
	T3PUT    d5,7*\4,\2,\3
	ENDC
	T3NEXT   \2
	IFNE     \3-1
\1_right:
	move.l   tj_keep_r(sp),d6
	beq.s    \1_end
	bsr.s    \1_edge
\1_end:
	bra      tj_shown
\1_edge:
	movem.l  (a4)+,d0-d3
\1_half:                                          ; (two times four lines: the code is only read once from memory; d7.bit 31 tells which)
	T3EDGE   d0,0,2*\4,\2,\3
	T3EDGE   d1,1*\4,3*\4,\2,\3
	move.l   d2,d0
	move.l   d3,d1
	lea      4*\4(a1),a1
	bchg     #31,d7
	beq      \1_half
	lea      \2*2-8*\4(a1),a1
	rts
	ELSE
	bra      tj_shown
	ENDC
	ENDM

	IFD      FALCON
	TJKERNEL tj_1r,1,0,LB
	TJKERNEL tj_1t,1,1,LB
	TJKERNEL tj_2r,2,0,LB
	TJKERNEL tj_2t,2,1,LB
	TJKERNEL tj_2c,2,2,LB
	TJKERNEL tj_2d,2,3,LB
	TJKERNEL tj_4r,4,0,LB
	TJKERNEL tj_4t,4,1,LB
	TJKERNEL tj_8r,8,0,LB
	TJKERNEL tj_8t,8,1,LB
	ELSE
	TJKERNEL tj_1r,1,0,80
	TJKERNEL tj_1t,1,1,80
	TJKERNEL tj_2r,2,0,160
	TJKERNEL tj_2t,2,1,160
	TJKERNEL tj_2c,2,2,160
	TJKERNEL tj_2d,2,3,160
	TJKERNEL tj_4r,4,0,160
	TJKERNEL tj_4t,4,1,160
	ENDC

	mc68000
