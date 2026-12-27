; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; true030.s - text and one-colour bitmaps in true colour on the Falcon: a word of the screen for each pixel. Part of EVDI. New code, 26 December 2026.
; deep.s puts jumps to these routines into the places where the ones for planes start, when a screen with 16 planes is opened. For a 68030.
;
; Four pixels at a time. There is a table with the eight bytes for each of the 16 ways to put two colours into four pixels (tc_table); it is 128 bytes long, so it
; stays in the data cache of the processor and costs the bus nothing. Where only one colour is drawn (transparent, exclusive or) there are 16 small pieces of
; code instead (tc_put, tc_not). All loops fit into the instruction cache.

	mc68020

TC_PAL	EQU      f_saddr+512                      ; the workstation's colours, a word each (c_palette in drivers/off32kfl.s)

; the frame of tcx_draw
TX_LAST	EQU      0                                ; pixels of the last word
TX_ROWS	EQU      2                                ; lines - 1
TX_A0	EQU      4                                ; source and screen, top of the column
TX_A1	EQU      8
TX_A6	EQU      12
TX_FG	EQU      16
TX_BG	EQU      20
TX_COLS	EQU      24                               ; columns after this one
TX_SIZE	EQU      26

; tc_expblt - vrt_cpyfm. In place of hw_expblt, with its registers:
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values.   Z set: done
tc_expblt:
	movea.l  r_saddr(a6),a0
	movea.l  r_daddr(a6),a1
	movea.w  r_swidth(a6),a3
	movea.w  r_dwidth(a6),a5
	move.w   r_fgcol(a6),d6
	moveq    #3,d7
	and.w    r_wmode(a6),d7
	movea.w  d7,a4                            ; a4 mode
	move.w   r_bgcol(a6),d7
	bra.s    tcx_any

; tc_buffer - a finished text buffer. In place of hw_text, with its registers:
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a0/a2 buffer and its bytes per line.   Z set: done
tc_buffer:
	movea.l  v_bas_ad.w,a1
	movea.w  BYTES_LIN.w,a5
	tst.w    bitmap_width(a6)
	beq.s    tcb_screen
	movea.l  bitmap_addr(a6),a1
	movea.w  bitmap_width(a6),a5
tcb_screen:
	movea.w  a2,a3
	move.w   t_color(a6),d6
	moveq    #3,d7
	and.w    wr_mode(a6),d7
	movea.w  d7,a4
	subq.w   #3,d7
	beq.s    tcb_reverse
	moveq    #0,d7
	bra.s    tcx_any
tcb_reverse:                                      ; what is round the letters gets the colour
	move.w   d6,d7
	moveq    #0,d6
tcx_any:
	exg      d6,a3
	muls.w   d6,d1
	adda.l   d1,a0
	exg      d6,a3
	exg      d7,a5
	muls.w   d7,d3
	adda.l   d3,a1
	exg      d7,a5
	lea      0(a1,d2.w*2),a1
	bsr.s    tc_pixels
	bsr    tcx_draw
	cmp.w    d0,d0
	rts

; tc_pixels - pens d6 and d7 -> d6, d7 their pixels, twice each.   d1/a2 are used
tc_pixels:
	lea      TC_PAL(a6),a2
	move.w   0(a2,d6.w*2),d6
	move.w   d6,d1
	swap     d6
	move.w   d1,d6
	move.w   0(a2,d7.w*2),d7
	move.w   d7,d1
	swap     d7
	move.w   d1,d7
	rts

; tc_table - a2: the table for the colours d6 (ones) and d7 (zeros). The last one is kept.   d0-d1 are used
tc_table:
	movea.l  tc_tab(pc),a2
	move.l   d7,d0
	move.w   d6,d0                            ; d0 zero and one
	cmp.l    tc_key(pc),d0
	bne.s    tc_make
	rts
tc_make:
	lea      tc_key(pc),a2
	move.l   d0,(a2)
	movea.l  tc_tab(pc),a2
	move.l   d6,d1
	move.w   d7,d1                            ; d1 one and zero
TCROW	MACRO
	move.l   \1,(a2)+
	move.l   d7,(a2)+
	move.l   \1,(a2)+
	move.l   d0,(a2)+
	move.l   \1,(a2)+
	move.l   d1,(a2)+
	move.l   \1,(a2)+
	move.l   d6,(a2)+
	ENDM
	TCROW    d7
	TCROW    d0
	TCROW    d1
	TCROW    d6
	lea      -128(a2),a2
	DCCLEAR  d0                               ; (tc_key)
	rts
	AL4
tc_tab:	dc.l     0                                ; at the start of a cache line
tc_key:	dc.l     0                                ; the colours in it
; tc_init - from deep_setup, before the other routines can be called.   No register changed
tc_init:
	movem.l  d0-d1/d6-d7/a2,-(sp)
	move.l   #tc_tabmem+15,d0
	andi.w   #$fff0,d0
	lea      tc_tab(pc),a2
	move.l   d0,(a2)
	moveq    #0,d6
	moveq    #0,d7
	moveq    #0,d0
	bsr      tc_make
	movem.l  (sp)+,d0-d1/d6-d7/a2
	rts

; The pieces of code for four pixels in one colour: position a4, colour d6 (twice), back to a6. Eight bytes each. Every loop that uses them has its own set, right in
; front of it: 128 bytes and the loop together are no more than the instruction cache has room for.
;   \1 name  \2 0: put the colour, 1: turn the pixels round
TCW	MACRO
	IFEQ     TCKIND
	move.w   d6,\1(a4)
	ELSE
	not.w    \1(a4)
	ENDC
	ENDM
TCL	MACRO
	IFEQ     TCKIND
	move.l   d6,\1(a4)
	ELSE
	not.l    \1(a4)
	ENDC
	ENDM
TCW0	MACRO
	IFEQ     TCKIND
	move.w   d6,(a4)
	ELSE
	not.w    (a4)
	ENDC
	ENDM
TCL0	MACRO
	IFEQ     TCKIND
	move.l   d6,(a4)
	ELSE
	not.l    (a4)
	ENDC
	ENDM
TCEND	MACRO                                     ; \1 name  \2 number of the next one
	dcb.b    \1+8*\2-*,0
	ENDM
TCSLOTS	MACRO
TCKIND	SET      \2
	CNOP     0,4
\1:
	jmp      (a6)
	TCEND    \1,1
\1_1:
	TCW      6
	jmp      (a6)
	TCEND    \1,2
	TCW      4
	jmp      (a6)
	TCEND    \1,3
\1_3:
	TCL      4
	jmp      (a6)
	TCEND    \1,4
	TCW      2
	jmp      (a6)
	TCEND    \1,5
	TCW      2
	bra.s    \1_1
	TCEND    \1,6
	TCL      2
	jmp      (a6)
	TCEND    \1,7
	TCW      2
	bra.s    \1_3
	TCEND    \1,8
	TCW0
	jmp      (a6)
	TCEND    \1,9
	TCW0
	TCW      6
	jmp      (a6)
	TCEND    \1,10
	TCW0
	TCW      4
	jmp      (a6)
	TCEND    \1,11
	TCW0
	TCL      4
	jmp      (a6)
	TCEND    \1,12
	TCL0
	jmp      (a6)
	TCEND    \1,13
	TCL0
	TCW      6
	jmp      (a6)
	TCEND    \1,14
	TCL0
	TCW      4
	jmp      (a6)
	TCEND    \1,15
	TCL0
	TCL      4
	jmp      (a6)
	TCEND    \1,16
	ENDM
; The same from the right to the left: a4 is behind the four pixels, and in front of them afterwards
TCWM	MACRO                                     ; the word before a4, a4 to it
	IFEQ     TCKIND
	move.w   d6,-(a4)
	ELSE
	not.w    -(a4)
	ENDC
	ENDM
TCLM	MACRO
	IFEQ     TCKIND
	move.l   d6,-(a4)
	ELSE
	not.l    -(a4)
	ENDC
	ENDM
TCSLOTR	MACRO
TCKIND	SET      \2
	CNOP     0,4
\1:
	subq.l   #8,a4                            ; 0
	jmp      (a6)
	TCEND    \1,1
	TCWM                                      ; 1
	subq.l   #6,a4
	jmp      (a6)
	TCEND    \1,2
	TCW      -4                               ; 2
	subq.l   #8,a4
	jmp      (a6)
	TCEND    \1,3
	TCLM                                      ; 3
	subq.l   #4,a4
	jmp      (a6)
	TCEND    \1,4
\1_4:
	TCW      -6                               ; 4
	subq.l   #8,a4
	jmp      (a6)
	TCEND    \1,5
	TCW      -2                               ; 5
	bra.s    \1_4
	TCEND    \1,6
	TCL      -6                               ; 6
	subq.l   #8,a4
	jmp      (a6)
	TCEND    \1,7
	TCLM                                      ; 7
	TCWM
	subq.l   #2,a4
	jmp      (a6)
	TCEND    \1,8
\1_8:
	subq.l   #8,a4                            ; 8
	TCW0
	jmp      (a6)
	TCEND    \1,9
	TCWM                                      ; 9
	subq.l   #6,a4
	TCW0
	jmp      (a6)
	TCEND    \1,10
	TCW      -4                               ; 10
	bra.s    \1_8
	TCEND    \1,11
	TCLM                                      ; 11
	subq.l   #4,a4
	TCW0
	jmp      (a6)
	TCEND    \1,12
\1_12:
	subq.l   #8,a4                            ; 12
	TCL0
	jmp      (a6)
	TCEND    \1,13
	TCWM                                      ; 13
	subq.l   #6,a4
	TCL0
	jmp      (a6)
	TCEND    \1,14
	TCW      -4                               ; 14
	bra.s    \1_12
	TCEND    \1,15
	TCLM                                      ; 15
	TCLM
	jmp      (a6)
	TCEND    \1,16
	ENDM
; the 16 pixels d1 (not all 0) with them: a1 the first one   \1 name.   d0 is 0 in its upper byte   d7/a4/a6 are used.   Goes on behind the macro
TCWORD	MACRO
	lea      32(a1),a4
	lea      \1_s1(pc),a6
	move.w   d1,d7
	lsr.w    #4,d7
	andi.w   #$0f0f,d1                        ; d1 the second and the last four
	andi.w   #$0f0f,d7                        ; d7 the first and the third four
	move.b   d1,d0
	jmp      0(a2,d0.w*8)
\1_s1:                                           ; (eight bytes from one to the next)
	move.b   d7,d0
	addq.l   #8,a6
	jmp      0(a2,d0.w*8)
	lsr.w    #8,d1
	addq.l   #8,a6
	jmp      0(a2,d1.w*8)
	lsr.w    #8,d7
	addq.l   #8,a6
	jmp      0(a2,d7.w*8)
	ENDM

; tcx_draw - a piece of a bitmap with one plane:
;   a0 source, the line   d0 first pixel in it   a3 to the next line   a1 screen, first pixel   a5 to the next line
;   d4/d5 width-1/height-1   a4 mode (0 to 3)   d6/d7 pixels for ones and zeros, twice.   All registers but a6 are used
; Word column by word column, each from the top to the bottom.
tcx_draw:
	move.w   d0,d1
	lsr.w    #4,d1
	lea      0(a0,d1.w*2),a0                  ; the first word
	moveq    #15,d1
	and.w    d1,d0
	move.w   d0,d2
	add.w    d2,d2
	suba.w   d2,a1                            ; a1 where its bit 15 would be
	moveq    #-1,d2
	lsr.w    d0,d2                            ; d2 pixels of the first word
	add.w    d0,d4
	and.w    d4,d1
	move.w   #$8000,d3
	asr.w    d1,d3                            ; d3 of the last one
	lsr.w    #4,d4                            ; d4 words - 1
	bne.s    tcx_wide
	and.w    d3,d2
tcx_wide:
	lea      -TX_SIZE(sp),sp
	move.w   d3,TX_LAST(sp)
	move.w   d5,TX_ROWS(sp)
	movem.l  a0-a1/a6,TX_A0(sp)
	move.w   d2,d3
	move.w   a4,d1
	beq      tr_start                         ; replace
	move.w   d4,d2                            ; d2 words - 1
	moveq    #0,d4                            ; d4 inversion
	subq.w   #2,d1
	bcs.s    tcx_colour
	beq      tcx_not
	moveq    #-1,d4                           ; reverse transparent: the zeros
	move.l   d7,d6
tcx_colour:
	lea      txc_put(pc),a2
	bra      txc_column
; the columns in one colour, or turned round: \1 name  \2 1: ones only have a short way
;   a0 source  a1 screen  a2 pieces of code  d2 columns - 1  d3 mask  d4 inversion  d5 lines - 1  d6 colour
TXLOOP	MACRO
\1_column:
	moveq    #0,d0
\1_row:
	move.w   (a0),d1
	adda.l   a3,a0
	eor.w    d4,d1
	and.w    d3,d1
	beq.s    \1_next
	IFNE     \2
	cmpi.w   #-1,d1
	beq.s    \1_full
	ENDC
	TCWORD   \1
\1_next:
	adda.l   a5,a1
	dbra     d5,\1_row
\1_end:
	subq.w   #1,d2
	bmi.s    \1_exit
	movem.l  TX_A0(sp),a0-a1
	addq.l   #2,a0
	lea      32(a1),a1
	movem.l  a0-a1,TX_A0(sp)
	move.w   TX_ROWS(sp),d5
	moveq    #-1,d3
	tst.w    d2
	bne.s    \1_column
	move.w   TX_LAST(sp),d3
	bra.s    \1_column
	IFNE     \2
\1_full:
	movea.l  a1,a4
	REPT     8
	move.l   d6,(a4)+
	ENDR
	adda.l   a5,a1
	dbra     d5,\1_row
	bra.s    \1_end
	ENDC
\1_exit:
	movea.l  TX_A6(sp),a6
	lea      TX_SIZE(sp),sp
	rts
	ENDM
	TCSLOTR  txc_put,0
	TXLOOP   txc,1
tcx_not:
	lea      txn_not(pc),a2
	bra      txn_column
	TCSLOTR  txn_not,1
	TXLOOP   txn,0

; replace: whole words and halves of words with the table, everything else at the edges in two turns, one for each colour
tr_start:
	move.w   d4,TX_COLS(sp)
	movem.l  d6-d7,TX_FG(sp)
	bsr      tc_table
tr_column:
	cmpi.w   #-1,d3
	bne      tr_edge
	lea      32(a1),a1                        ; from the right to the left
	lea      32(a5),a4
	move.w   #$0f0f,d3
	moveq    #0,d0
	CNOP     0,4
tr_row:
	move.w   (a0),d2                          ; 16 pixels
	adda.l   a3,a0
	beq.s    tr_blank                         ; (from the MOVE)
	move.w   d2,d1
	lsr.w    #4,d1
	and.w    d3,d1                            ; d1 the first and the third four of them
	and.w    d3,d2                            ; d2 the second and the last
	move.b   d2,d0
	move.l   4(a2,d0.w*8),-(a1)
	move.l   0(a2,d0.w*8),-(a1)
	move.b   d1,d0
	move.l   4(a2,d0.w*8),-(a1)
	move.l   0(a2,d0.w*8),-(a1)
	lsr.w    #8,d2
	move.l   4(a2,d2.w*8),-(a1)
	move.l   0(a2,d2.w*8),-(a1)
	lsr.w    #8,d1
	move.l   4(a2,d1.w*8),-(a1)
	move.l   0(a2,d1.w*8),-(a1)
	adda.l   a4,a1
	dbra     d5,tr_row
	bra.s    tr_next
tr_blank:
	REPT     8
	move.l   d7,-(a1)
	ENDR
	adda.l   a4,a1
	dbra     d5,tr_row
tr_next:
	subq.w   #1,TX_COLS(sp)
	bmi.s    tr_exit
	movem.l  TX_A0(sp),a0-a1
	addq.l   #2,a0
	lea      32(a1),a1
	movem.l  a0-a1,TX_A0(sp)
	move.w   TX_ROWS(sp),d5
	moveq    #-1,d3
	tst.w    TX_COLS(sp)
	bne    tr_column
	move.w   TX_LAST(sp),d3
	bra    tr_column
tr_exit:
	movea.l  TX_A6(sp),a6
	lea      TX_SIZE(sp),sp
	rts

; half a word: eight pixels at the left or at the right
tr_right:
	addq.l   #1,a0
	lea      16(a1),a1
tr_left:
	lea      16(a1),a1
	lea      16(a5),a4
	moveq    #15,d3
	moveq    #0,d1
	CNOP     0,4
trh_row:
	move.b   (a0),d1
	adda.l   a3,a0
	moveq    #15,d2
	and.w    d1,d2
	lsr.w    #4,d1
	move.l   4(a2,d2.w*8),-(a1)
	move.l   0(a2,d2.w*8),-(a1)
	move.l   4(a2,d1.w*8),-(a1)
	move.l   0(a2,d1.w*8),-(a1)
	adda.l   a4,a1
	dbra     d5,trh_row
	bra.s    tr_next

tr_edge:
	cmpi.w   #$ff00,d3
	beq.s    tr_left
	cmpi.w   #$00ff,d3
	beq.s    tr_right
	lea      tro_put(pc),a2
	moveq    #0,d4                            ; the ones, then the zeros
	bsr      tr_ones
	move.l   TX_BG(sp),d6
	moveq    #-1,d4
	movem.l  TX_A0(sp),a0-a1
	move.w   TX_ROWS(sp),d5
	bsr      tr_ones
	movem.l  TX_FG(sp),d6-d7
	movea.l  tc_tab(pc),a2
	bra      tr_next
	TCSLOTR  tro_put,0
tr_ones:
	moveq    #0,d0
tro_row:
	move.w   (a0),d1
	adda.l   a3,a0
	eor.w    d4,d1
	and.w    d3,d1
	beq.s    tro_next
	TCWORD   tro
tro_next:
	adda.l   a5,a1
	dbra     d5,tro_row
	rts

; tc_text - v_gtext in the 8x8 and 8x16 system fonts straight to the screen, any colour, replace and transparent, also bold, light and underlined. In place of
; text_direct, with its registers:
;   d6 characters-1   a2 intin   a3 ptsin   a6 workstation. Cut at the left and at the right if need be. Everything else goes to text_ord
tc_ord:
	jmp      text_ord                         ; text_bmp.s
tc_look:
	bmi.s    tc_ord
	jsr      t3_look_at                       ; text030.s
	tst.w    d5
	bmi.s    tc_ord
tc_text:
	move.w   t_plain(a6),d5                   ; d5 lines, when it is plain text in a system font
	ble.s    tc_look
	cmpi.w   #8,d5
	bne.s    tc_not8
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
	bra.s    tc_image
tc_not8:
	cmpi.w   #16,d5
	bne.s    tc_ord                           ; the 6x6 font
	cmpi.l   #dat_table_10pt,font_hdr3+dat_table
tc_image:
	bne.s    tc_ord                           ; another font image in the header
	move.w   t_effects(a6),d3
	btst     #T_ITALICS_BIT,d3
	bne.s    tc_ord
	cmpi.w   #1,wr_mode(a6)
	bhi.s    tc_ord
	movem.w  (a3),d0-d1                       ; d0 x  d1 y
	sub.w    t_plain_top(a6),d1
	cmp.w    clip_ymin(a6),d1
	blt.s    tc_ord
	move.w   d5,d2
	add.w    d1,d2
	bvs.s    tc_ord                           ; near the end of what a word can hold
	subq.w   #1,d2
	cmp.w    clip_ymax(a6),d2
	bgt.s    tc_ord
	; characters above 255, and bold letters that reach into the next one: the ordinary way
	movea.l  t_glyphs(a6),a0
	movea.l  a2,a1
	move.w   d6,d7
	moveq    #0,d4
	btst     #T_BOLD_BIT,d3
	bne.s    tc_bold
tc_check:
	or.w     (a1)+,d4
	dbra     d7,tc_check
	bra.s    tc_checked
tc_bold:
	move.w   (a1)+,d2
	or.w     d2,d4
	cmpi.w   #255,d2
	bhi    tc_ord
	moveq    #EFF_MARK,d3
	cmp.l    0(a0,d2.w*8),d3
	beq    tc_ord
	dbra     d7,tc_bold
tc_checked:
	andi.w   #$ff00,d4
	bne    tc_ord

; the frame: what the pieces of letters at the edges need
TL_PART	EQU      0                                ; characters for them: left and right, -1: there is none
TL_CUT	EQU      4                                ; the left one: pixels cut off. The right one: pixels to draw
TL_XY	EQU      8                                ; x of the two
TL_Y	EQU      12
TL_LINES	EQU      14
TL_ROOM	EQU      16                               ; for the left one: pixels up to the right edge of the clipping
TL_GLYPHS	EQU      18
TL_A6	EQU      22
TL_SIZE	EQU      26
	lea      -TL_SIZE(sp),sp
	moveq    #-1,d3
	move.l   d3,(sp)
	move.w   d1,TL_Y(sp)
	move.w   d5,TL_LINES(sp)
	move.l   a0,TL_GLYPHS(sp)
	move.l   a6,TL_A6(sp)
	addq.w   #1,d6                            ; d6 characters
	move.w   clip_xmin(a6),d2
	sub.w    d0,d2                            ; d2 pixels to cut off at the left
	ble.s    tc_left
	move.w   d2,d3
	lsr.w    #3,d3
	lea      0(a2,d3.w*2),a2                  ; whole letters
	sub.w    d3,d6
	ble      tc_done
	lsl.w    #3,d3
	add.w    d3,d0
	moveq    #7,d3
	and.w    d3,d2
	beq.s    tc_left
	move.w   (a2)+,TL_PART(sp)
	move.w   d2,TL_CUT(sp)
	move.w   d0,TL_XY(sp)
	move.w   clip_xmax(a6),d3
	sub.w    d0,d3
	addq.w   #1,d3
	move.w   d3,TL_ROOM(sp)
	addq.w   #8,d0
	subq.w   #1,d6
tc_left:
	move.w   clip_xmax(a6),d3
	sub.w    d0,d3
	addq.w   #1,d3                            ; d3 pixels up to the right edge
	bgt.s    tc_room
	moveq    #0,d6
	bra.s    tc_right
tc_room:
	move.w   d3,d2
	lsr.w    #3,d2                            ; d2 letters there is room for
	cmp.w    d2,d6
	ble.s    tc_right
	move.w   d2,d6
	moveq    #7,d2
	and.w    d2,d3
	beq.s    tc_right
	move.w   0(a2,d6.w*2),TL_PART+2(sp)
	move.w   d3,TL_CUT+2(sp)
	move.w   d6,d2
	lsl.w    #3,d2
	add.w    d0,d2
	move.w   d2,TL_XY+2(sp)
tc_right:                                         ; d0 x  d1 y  d6 whole letters  a2 characters  d5 lines  a0 letters
	movea.l  a2,a4                            ; a4 characters
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d2
	mulu.w   d2,d1
	adda.l   d1,a1
	lea      0(a1,d0.w*2),a1                  ; a1 top left
	ext.l    d2
	move.l   d2,d3                            ; d2 bytes in a line
	lsl.l    #3,d3                            ; d3 all lines of a letter
	cmpi.w   #8,d5
	beq.s    tc_height
	add.l    d3,d3
tc_height:
	move.w   d6,d4                            ; d4 whole letters
	move.w   wr_mode(a6),d0                   ; d0 mode
	move.w   t_color(a6),d6
	moveq    #0,d7
	bsr      tc_pixels                        ; d6, d7 pixels   (uses d1/a2)
	tst.w    d0
	bne      tt_start

; replace: letter by letter, from the bottom up and from the right to the left, four lines at a time
	move.l   d3,d5
	bsr      tc_table                         ; a2 (uses d0-d1)
	subq.w   #1,d4
	bmi      tc_parts                         ; no whole letter
	lea      8(a0),a0                         ; a0 behind the last half of the letters
	movea.w  #2-1,a6                          ; a6 longs of a letter - 1
	cmpi.w   #8,TL_LINES(sp)
	beq.s    tl_eight
	lea      2048(a0),a0
	movea.w  #4-1,a6
tl_eight:
	adda.l   d5,a1
	suba.l   d2,a1
	lea      16(a1),a1                        ; a1 right end of the last line of the letter
	moveq    #-16,d0
	add.l    d2,d0
	movea.l  d0,a3                            ; a3 from the left end of a line to the right end of the one above it
	moveq    #16,d0
	add.l    d0,d5                            ; d5 to the next letter
	exg      d6,d7                            ; d6 pixels of the background, twice (d7 is not needed any more)
	move.w   d4,d7                            ; d7 letters - 1
	move.l   #$0f0f0f0f,d3
	moveq    #0,d0
	CNOP     0,4
tl_letter:
	move.w   (a4)+,d0
	lea      0(a0,d0.w*8),a5
	move.w   a6,d4
tl_long:
	move.l   -(a5),d2                         ; four lines, the lowest one in the lowest byte
	beq.s    tl_blank
	move.l   d2,d1
	lsr.l    #4,d1
	and.l    d3,d1                            ; d1 the left halves
	and.l    d3,d2                            ; d2 the right halves
	REPT     3
	move.b   d2,d0
	move.l   4(a2,d0.w*8),-(a1)
	move.l   0(a2,d0.w*8),-(a1)
	move.b   d1,d0
	lsr.l    #8,d2
	move.l   4(a2,d0.w*8),-(a1)
	lsr.l    #8,d1
	move.l   0(a2,d0.w*8),-(a1)
	suba.l   a3,a1
	ENDR
	move.l   4(a2,d2.w*8),-(a1)
	move.l   0(a2,d2.w*8),-(a1)
	move.l   4(a2,d1.w*8),-(a1)
	move.l   0(a2,d1.w*8),-(a1)
	suba.l   a3,a1
tl_half:
	subq.w   #1,d4
	bmi.s    tl_next
	btst     #0,d4
	beq.s    tl_long
	lea      8-2048(a5),a5                    ; up to the upper half
	bra.s    tl_long
tl_blank:
	REPT     4
	move.l   d6,-(a1)
	move.l   d6,-(a1)
	move.l   d6,-(a1)
	move.l   d6,-(a1)
	suba.l   a3,a1
	ENDR
	bra.s    tl_half
tl_next:
	adda.l   d5,a1
	dbra     d7,tl_letter

; the pieces of letters at the edges, with tcx_draw out of 16 words on the stack
tc_parts:
	move.w   TL_PART(sp),d2
	bmi.s    tc_part2
	move.w   TL_CUT(sp),d0                    ; first pixel
	moveq    #8,d4
	cmp.w    TL_ROOM(sp),d4                   ; (cut off at the right as well?)
	ble.s    tc_part1
	move.w   TL_ROOM(sp),d4
tc_part1:
	sub.w    d0,d4                            ; pixels
	ble.s    tc_part2
	move.w   TL_XY(sp),d3
	add.w    d0,d3
	bsr.s    tc_piece
tc_part2:
	move.w   TL_PART+2(sp),d2
	bmi.s    tc_done
	moveq    #0,d0
	move.w   TL_CUT+2(sp),d4
	move.w   TL_XY+2(sp),d3
	bsr.s    tc_piece
tc_done:
	movea.l  TL_A6(sp),a6
	lea      TL_SIZE(sp),sp
	rts
; d2 character   d0 first pixel of it   d4 pixels   d3 where on the screen
tc_piece:
	movea.l  TL_A6+4(sp),a6
	movea.l  TL_GLYPHS+4(sp),a5
	lea      0(a5,d2.w*8),a5
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d1
	move.w   d1,d5
	mulu.w   TL_Y+4(sp),d1
	adda.l   d1,a1
	lea      0(a1,d3.w*2),a1
	movea.w  TL_LINES+4(sp),a4
	lea      -32(sp),sp
	movea.l  sp,a0
	moveq    #7,d1
tcp_upper:
	move.b   (a5)+,(a0)
	addq.l   #2,a0
	dbra     d1,tcp_upper
	cmpa.w   #8,a4
	beq.s    tcp_bits
	lea      2048-8(a5),a5
	moveq    #7,d1
tcp_lower:
	move.b   (a5)+,(a0)
	addq.l   #2,a0
	dbra     d1,tcp_lower
tcp_bits:
	movea.l  sp,a0
	movea.w  #2,a3
	movea.w  d5,a5
	move.w   a4,d5
	subq.w   #1,d5
	subq.w   #1,d4
	movea.w  wr_mode(a6),a4
	move.w   t_color(a6),d6
	moveq    #0,d7
	bsr      tc_pixels
	bsr      tcx_draw
	lea      32(sp),sp
	rts

; transparent: only the pixels of the letters.   d2 bytes in a line  d3 all lines of a letter  d4 letters  d6 colour  a0 letters  a1 top left  a4 characters
tt_start:
	subq.w   #1,d4
	bmi    tc_parts
	lea      0(a4,d4.w*2),a5
	move.l   a5,-(sp)                         ; the last character
	move.w   TL_LINES+4(sp),d5
	lea      8(a0),a0
	moveq    #2-1,d4                          ; d4 longs of a letter - 1, upper half: to start with
	cmpi.w   #8,d5
	beq.s    tt_eight
	lea      2048(a0),a0
	moveq    #4-1,d4
tt_eight:
	move.w   d4,d0
	swap     d4
	move.w   d0,d4
	move.l   d3,d5                            ; a letter's lines and the next letter
	addq.l   #8,d5
	addq.l   #8,d5
	exg      a1,a4                            ; a4 screen  a1 characters
	adda.l   d3,a4
	suba.l   d2,a4                            ; a4 left end of the last line
	lea      tt_put(pc),a2
	lea      tt_right(pc),a6
	lea      tt_up2(pc),a3
	move.l   d2,-(sp)
	moveq    #0,d0
	bra      tt_letter
	TCSLOTS  tt_put,0
tt_letter:
	move.w   (a1)+,d0
	lea      0(a0,d0.w*8),a5
	moveq    #0,d0
tt_long:
	move.l   -(a5),d2                         ; four lines, the lowest one in the lowest byte
	beq.s    tt_blank
	move.l   d2,d1
	lsr.l    #4,d1
	andi.l   #$0f0f0f0f,d1                    ; d1 the left halves
	andi.l   #$0f0f0f0f,d2                    ; d2 the right halves
	moveq    #3,d7
tt_row:
	move.b   d1,d0
	beq.s    tt_right
	jmp      0(a2,d0.w*8)                     ; back to a6
tt_right:
	move.b   d2,d0
	beq.s    tt_up
	addq.l   #8,a4
	exg      a3,a6
	jmp      0(a2,d0.w*8)
tt_up2:
	exg      a3,a6
	subq.l   #8,a4
tt_up:
	suba.l   (sp),a4
	lsr.l    #8,d1
	lsr.l    #8,d2
	dbra     d7,tt_row
tt_half:
	subq.w   #1,d4
	bmi.s    tt_next
	btst     #0,d4
	beq.s    tt_long
	lea      8-2048(a5),a5                    ; up to the upper half
	bra.s    tt_long
tt_blank:
	move.l   (sp),d2
	lsl.l    #2,d2
	suba.l   d2,a4
	bra.s    tt_half
tt_next:
	adda.l   d5,a4
	move.l   d4,d0
	swap     d0
	move.w   d0,d4                            ; d4 longs - 1 again (it is in the upper half too)
	cmpa.l   4(sp),a1
	bls.s    tt_letter
	addq.l   #8,sp
	bra      tc_parts

; tc_fill - a filled box. In place of fill_fast:
;   d0/d1 left and top   d2/d3 right and bottom, cut already   a6 workstation
; Z set: done, all registers but a6 used. Z clear: all of these kept, the driver does it: patterns in several colours, patterns in other modes than replace, exclusive or
tcf_no:
	andi.b   #$fb,ccr
	rts
tc_fill:
	tst.w    f_planes(a6)
	bne.s    tcf_no
	move.w   wr_mode(a6),d4
	movea.l  f_pointer(a6),a4                 ; a4 pattern
	move.w   f_color(a6),d6
	moveq    #0,d7
	cmpa.l   f_fill1(a6),a4
	beq.s    tcf_solid
	tst.w    d4
	bne.s    tcf_no
	cmpa.l   f_fill0(a6),a4
	bne.s    tcf_mode
	moveq    #0,d6                            ; hollow: colour 0, and like solid
	suba.l   a4,a4
	bra.s    tcf_mode
tcf_solid:
	cmpi.w   #1,d4
	bhi.s    tcf_no
	suba.l   a4,a4                            ; a4 0: no pattern
tcf_mode:
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d5
	tst.w    bitmap_width(a6)
	beq.s    tcf_screen
	movea.l  bitmap_addr(a6),a1
	move.w   bitmap_width(a6),d5
tcf_screen:
	ext.l    d5                               ; d5 bytes in a line
	sub.w    d1,d3                            ; d3 lines - 1
	sub.w    d0,d2
	addq.w   #1,d2                            ; d2 pixels in a line
	move.w   d1,d4                            ; d4 top line
	muls.w   d5,d1
	adda.l   d1,a1
	lea      0(a1,d0.w*2),a1                  ; a1 top left
	bsr      tc_pixels                        ; (uses d1/a2)
	move.l   a4,d1
	bne    tcf_pattern

; one colour: longs, sixteen in a row, and a word at the end if there is an odd number of pixels
tcf_one:                                          ; (qbox030.s comes in here, and at tcf_pattern)
	moveq    #0,d1
	move.w   d2,d1
	add.l    d1,d1
	sub.l    d1,d5                            ; d5 from the end of a line to the next one
	lsr.w    #1,d2                            ; d2 longs
	scs      d4                               ; d4 a word as well?
	moveq    #15,d0
	and.w    d2,d0
	add.w    d0,d0
	neg.w    d0
	lsr.w    #4,d2                            ; d2 times sixteen of them
	tst.b    d4
	bne.s    tcf_odd
; \1 name  \2 1: a word at the end.   d2 blocks  d3 lines - 1  d5 to the next line  d6 colour
TCSOLID	MACRO
	lea      \1_end(pc,d0.w),a2               ; where to start for what is left over
	jmp      (a2)
	CNOP     0,4
\1_block:
	REPT     16
	move.l   d6,(a1)+
	ENDR
\1_end:
	dbra     d1,\1_block
	IFNE     \2
	move.w   d6,(a1)+
	ENDC
	adda.l   d5,a1
	move.w   d2,d1
	subq.w   #1,d3
	bmi.s    \1_exit
	jmp      (a2)
\1_exit:
	cmp.w    d0,d0                            ; Z set
	rts
	ENDM
	move.w   d2,d1
	TCSOLID  tcf_even,0
tcf_odd:
	move.w   d2,d1
	TCSOLID  tcf_word,1

; how often is it the same? d1 = 1, 2, 3, 4: after two, four, eight, sixteen lines.   a4 pattern   d0-d1/d7 and a0-a1 used here, a1 is kept
tcp_first:                                        ; the first time with this one: to be kept
	bsr.s    tcp_look
	move.l   a4,d0
	subi.l   #fill2_1,d0
	lsr.w    #5,d0
	lea      tp_known,a0
	move.b   d1,0(a0,d0.w)
	bra      tcp_every
tcp_own:                                          ; a program's own pattern may be another one next time
	pea      tcp_every(pc)
tcp_look:
	movem.l  d2/a1,-(sp)
	moveq    #4,d1
	movem.l  (a4),d0/d2/d7/a1
	cmp.l    16(a4),d0
	bne.s    tcp_looked
	cmp.l    20(a4),d2
	bne.s    tcp_looked
	cmp.l    24(a4),d7
	bne.s    tcp_looked
	cmpa.l   28(a4),a1
	bne.s    tcp_looked
	subq.w   #1,d1
	cmp.l    d7,d0
	bne.s    tcp_looked
	cmpa.l   d2,a1
	bne.s    tcp_looked
	subq.w   #1,d1
	cmp.l    d2,d0
	bne.s    tcp_looked
	subq.w   #1,d1
tcp_looked:
	movem.l  (sp)+,d2/a1
	rts
TP_BUILTIN	EQU      36                               ; the VDI's own patterns, one behind the other from fill2_1 on

; a pattern in one colour on colour 0. All lines that have the same line of the pattern are drawn one after the other, from the right to the left, straight out of the
; table for four pixels. Most patterns are the same again after two, four or eight lines: TP_EVERY.
TP_LINES	EQU      0                                ; lines from this one on, - 1
TP_COUNT	EQU      2                                ; lines of the pattern still to do, - 1
TP_BLOCKS	EQU      4                                ; 16 pixels, how often
TP_LAST	EQU      6                                ; bit for a single pixel at the end
TP_LINE	EQU      8                                ; bytes in a line
TP_A6	EQU      12
; for large boxes only:
TP_ROWS	EQU      20                               ; lines with the same line of the pattern - 1
TP_TURN	EQU      22                               ; pixels to turn the pattern
TP_PATTERN	EQU      24                               ; its end, and its next line
TP_BYTES	EQU      32                               ; in a line of the box
TP_ENTRY	EQU      36
TP_ODD	EQU      40                               ; a single pixel at the end?
TP_EVERY	EQU      42                               ; lines until the pattern is the same again: 1, 2, 3, 4 for 2, 4, 8, 16
TP_SIZE	EQU      44
tcf_pattern:
	cmpa.l   te_pattern(pc),a4                ; the one that is there in pixels already, in these colours?
	bne.s    tcf_p_other
	move.l   d7,d1
	move.w   d6,d1
	cmp.l    te_colours(pc),d1
	beq      te_box
tcf_p_other:
	lea      -TP_SIZE(sp),sp
	move.l   a6,TP_A6(sp)
	move.l   d5,TP_LINE(sp)
	move.w   d3,TP_LINES(sp)
	exg      d0,d3                            ; d3 left edge
	bsr      tc_table                         ; a2 (uses d0-d1)
	move.l   a4,d1
	subi.l   #fill2_1,d1
	cmpi.l   #TP_BUILTIN*32,d1
	bcc      tcp_own
	lsr.w    #5,d1
	lea      tp_known,a0                      ; one of the VDI's own: looked at before?
	move.b   0(a0,d1.w),d1
	beq      tcp_first
	lea      te_seen(pc),a0
	cmpa.l   (a0),a4                          ; the second box with it, one behind the other: it is worth it to have it in pixels
	beq      te_make
	move.l   a4,(a0)
tcp_every:
	move.w   d1,TP_EVERY(sp)
	moveq    #1,d0
	lsl.w    d1,d0
	subq.w   #1,d0
	move.w   d0,TP_COUNT(sp)
	moveq    #15,d7
	and.w    d7,d4                            ; first line of the pattern
	lea      32(a4),a0                        ; a0 behind the pattern
	lea      0(a4,d4.w*2),a4
	and.w    d3,d7                            ; d7 pixels to turn it
	moveq    #0,d0
	move.w   d2,d0
	add.l    d0,d0                            ; d0 bytes of the box in a line
	lea      0(a1,d0.l),a6                    ; a6 right end of the first line
	lsl.l    d1,d5
	add.l    d0,d5
	movea.l  d5,a3                            ; a3 from the left end of a line to the right end so many lines further down
	move.w   d2,d0
	lsr.w    #4,d0
	move.w   d0,TP_BLOCKS(sp)
	beq.s    tcp_small                        ; less than 16 pixels wide
	move.w   TP_LINES(sp),d3
	lsr.w    d1,d3
	addq.w   #1,d3
	mulu.w   d0,d3
	subq.w   #TCP_LARGE,d3                    ; large: with the 16 pixels in registers
	bcc      tcp_large
tcp_small:
	moveq    #15,d1
	and.w    d2,d1                            ; what is left over: pixels
	moveq    #16,d0
	sub.w    d1,d0
	move.w   d0,TP_LAST(sp)
	lsr.w    #1,d1                            ; longs, and a word?
	bcs      tcf_pat_odd
; \1 name   \2 1: a single pixel at the end
TCPAT	MACRO
	neg.w    d1
	lea      \1_end(pc,d1.w*4),a5             ; a5 where to start for them
	CNOP     0,4
\1_line:
	move.w   (a4)+,d0
	rol.w    d7,d0                            ; the pattern from the left edge of the box on
	cmpa.l   a0,a4
	bne.s    \1_wrap
	lea      -32(a4),a4
\1_wrap:
	IFNE     \2
	move.w   (a2),d4                          ; the colour of the last pixel: that of the zeros
	move.w   TP_LAST(sp),d1
	btst     d1,d0
	beq.s    \1_zero
	move.w   120(a2),d4                       ; or of the ones
\1_zero:
	ENDC
	move.w   d0,d3
	lsl.w    #3,d3
	move.w   d0,d2
	lsr.w    #1,d2
	move.w   d0,d1
	lsr.w    #5,d1
	lsr.w    #8,d0
	lsr.w    #1,d0
	moveq    #$78,d6
	and.w    d6,d0                            ; d0 to d3 where the table has the 16 pixels
	and.w    d6,d1
	and.w    d6,d2
	and.w    d6,d3
	movea.l  a6,a1
	move.w   TP_EVERY(sp),d5
	move.w   TP_LINES(sp),d6
	lsr.w    d5,d6                            ; d6 lines with it - 1
\1_row:
	IFNE     \2
	move.w   d4,-(a1)
	ENDC
	move.w   TP_BLOCKS(sp),d5
	jmp      (a5)
\1_block:
	move.l   4(a2,d3.w),-(a1)
	move.l   0(a2,d3.w),-(a1)
	move.l   4(a2,d2.w),-(a1)
	move.l   0(a2,d2.w),-(a1)
	move.l   4(a2,d1.w),-(a1)
	move.l   0(a2,d1.w),-(a1)
	move.l   4(a2,d0.w),-(a1)
	move.l   0(a2,d0.w),-(a1)
\1_end:
	dbra     d5,\1_block
	adda.l   a3,a1
	dbra     d6,\1_row
	adda.l   TP_LINE(sp),a6
	subq.w   #1,TP_LINES(sp)
	bmi.s    \1_exit
	subq.w   #1,TP_COUNT(sp)
	bpl      \1_line
\1_exit:
	movea.l  TP_A6(sp),a6
	lea      TP_SIZE(sp),sp
	cmp.w    d0,d0                            ; Z set
	rts
	ENDM
TCP_LARGE	EQU      8                                ; found by timing
	TCPAT    tcp_even,0
tcf_pat_odd:
	TCPAT    tcp_odd,1

; the same for large boxes: d0 to d7 have the 16 pixels, and nothing but the moves is between two writes
;   a0 from the left end of a line to the right end of the next one with it   a3 bytes in so many lines   a4 the colour of a single pixel at the end   a5 left end of the line
tcp_large:
	move.w   d7,TP_TURN(sp)
	movem.l  a0/a4,TP_PATTERN(sp)
	moveq    #15,d1
	and.w    d2,d1
	moveq    #16,d0
	sub.w    d1,d0
	move.w   d0,TP_LAST(sp)
	moveq    #0,d0
	move.w   d2,d0
	add.l    d0,d0
	move.l   d0,TP_BYTES(sp)
	movea.l  a3,a0
	suba.l   d0,a3
	lea      tcp_le_end(pc),a5
	lsr.w    #1,d2                            ; longs, and a word?
	scs      TP_ODD(sp)
	bcc.s    tcp_l_even
	lea      tcp_lo_end(pc),a5
tcp_l_even:
	moveq    #31,d1
	and.w    d2,d1
	bne.s    tcp_l_rest
	moveq    #32,d1
tcp_l_rest:
	add.w    d1,d1
	suba.w   d1,a5
	move.l   a5,TP_ENTRY(sp)                  ; where to start in the row of moves
tcp_l_line:
	movea.l  tc_tab(pc),a2
	movea.l  TP_PATTERN+4(sp),a4
	move.w   (a4)+,d0
	cmpa.l   TP_PATTERN(sp),a4
	bne.s    tcp_l_wrap
	lea      -32(a4),a4
tcp_l_wrap:
	move.l   a4,TP_PATTERN+4(sp)
	move.w   TP_TURN(sp),d1
	rol.w    d1,d0
	movea.w  (a2),a4
	move.w   TP_LAST(sp),d1
	btst     d1,d0
	beq.s    tcp_l_zero
	movea.w  120(a2),a4
tcp_l_zero:
	move.w   d0,d3
	lsl.w    #3,d3
	move.w   d0,d2
	lsr.w    #1,d2
	move.w   d0,d1
	lsr.w    #5,d1
	lsr.w    #8,d0
	lsr.w    #1,d0
	moveq    #$78,d6
	and.w    d6,d0
	and.w    d6,d1
	and.w    d6,d2
	and.w    d6,d3
	move.w   TP_EVERY(sp),d5
	move.w   TP_LINES(sp),d6
	lsr.w    d5,d6
	move.w   d6,TP_ROWS(sp)
	movem.l  0(a2,d3.w),d6-d7
	movem.l  0(a2,d2.w),d4-d5
	movem.l  0(a2,d1.w),d2-d3
	movem.l  0(a2,d0.w),d0-d1
	movea.l  TP_ENTRY(sp),a2
	movea.l  a6,a1
	movea.l  a6,a5
	suba.l   TP_BYTES(sp),a5
	tst.b    TP_ODD(sp)
	bne      tcp_lo_row
; \1 name   \2 1: a single pixel at the end
TCPATL	MACRO
	CNOP     0,4
\1_row:
	IFNE     \2
	move.w   a4,-(a1)
	ENDC
	jmp      (a2)
\1_block:
	REPT     4
	move.l   d7,-(a1)
	move.l   d6,-(a1)
	move.l   d5,-(a1)
	move.l   d4,-(a1)
	move.l   d3,-(a1)
	move.l   d2,-(a1)
	move.l   d1,-(a1)
	move.l   d0,-(a1)
	ENDR
\1_end:
	cmpa.l   a5,a1
	bne.s    \1_block
	adda.l   a3,a5
	adda.l   a0,a1
	subq.w   #1,TP_ROWS(sp)
	bpl.s    \1_row
	ENDM
	TCPATL   tcp_le,0
tcp_l_next:
	adda.l   TP_LINE(sp),a6
	subq.w   #1,TP_LINES(sp)
	bmi.s    tcp_l_exit
	subq.w   #1,TP_COUNT(sp)
	bpl      tcp_l_line
tcp_l_exit:
	movea.l  TP_A6(sp),a6
	lea      TP_SIZE(sp),sp
	cmp.w    d0,d0                            ; Z set
	rts
	TCPATL   tcp_lo,1
	bra      tcp_l_next

; One of the VDI's own patterns in pixels: up to 16 lines of 32 (16 and the same again, so that a box can start in any column), as many as there are different ones.
; For boxes with the same pattern and colours one after the other, as in windows and scroll bars. Programs' own patterns are not kept: they may change at any time.
TE_LINE	EQU      64                               ; bytes in a line of it
	AL4
te_pattern:	dc.l     0                                ; which one is there, 0 none
te_colours:	dc.l     0                                ; colour of the zeros | of the ones
te_bytes:	dc.l     0                                ; all its lines
te_seen:	dc.l     0                                ; the pattern of the last box that was drawn without this
te_every:	dc.w     0                                ; 1, 2, 3, 4 for 2, 4, 8, 16 lines
te_mask:	dc.w     0                                ; lines - 1
; te_make - from tcf_pattern, with its frame:   d1 1 to 4 as above   d2 width   d3 left edge   d4 top line   d5 bytes in a line   d6/d7 colours   a1 top left   a2 tc_table's   a4 pattern
te_make:
	moveq    #1,d0
	lsl.w    d1,d0
	subq.w   #1,d0
	cmp.w    TP_LINES(sp),d0                  ; not for a box that has fewer lines than the pattern
	bhi      tcp_every
	movem.l  d2-d5/a1/a4,-(sp)
	lea      te_pattern(pc),a0
	move.l   a4,(a0)+
	move.l   d7,d2
	move.w   d6,d2
	move.l   d2,(a0)+
	moveq    #TE_LINE,d2
	lsl.l    d1,d2
	move.l   d2,(a0)
	lea      te_every(pc),a0
	move.w   d1,(a0)+
	move.w   d0,(a0)
	move.w   d0,d5                            ; d5 lines - 1
	lea      te_lines,a0
te_m_line:
	move.w   (a4)+,d0
	move.w   d0,d3                            ; where the table has the four times four pixels
	lsl.w    #3,d3
	move.w   d0,d2
	lsr.w    #1,d2
	move.w   d0,d1
	lsr.w    #5,d1
	lsr.w    #8,d0
	lsr.w    #1,d0
	moveq    #$78,d4
	and.w    d4,d0
	and.w    d4,d1
	and.w    d4,d2
	and.w    d4,d3
	moveq    #1,d4
te_m_half:
	move.l   0(a2,d0.w),(a0)+
	move.l   4(a2,d0.w),(a0)+
	move.l   0(a2,d1.w),(a0)+
	move.l   4(a2,d1.w),(a0)+
	move.l   0(a2,d2.w),(a0)+
	move.l   4(a2,d2.w),(a0)+
	move.l   0(a2,d3.w),(a0)+
	move.l   4(a2,d3.w),(a0)+
	dbra     d4,te_m_half
	dbra     d5,te_m_line
	DCCLEAR  d0                               ; (te_pattern to te_mask)
	movem.l  (sp)+,d2-d5/a1/a4
	move.w   d3,d0
	move.w   TP_LINES(sp),d3
	lea      TP_SIZE(sp),sp
; te_box - a box with it:   d0 left edge   d2 width   d3 lines - 1   d4 top line   d5 bytes in a line   a1 top left.   Z set when it is done, all registers but a6 used
te_box:
	moveq    #15,d7
	and.w    d0,d7
	lea      te_lines,a0
	lea      0(a0,d7.w*2),a0                  ; the column of the pattern at the left edge
	move.l   te_bytes(pc),d7                  ; d7 bytes of the pattern
	lea      0(a0,d7.l),a3                    ; a3 its end in this column
	and.w    te_mask(pc),d4
	lsl.w    #6,d4
	adda.w   d4,a0                            ; a0 the first line
	cmpi.w   #17,d2
	bhi      te_wide
	moveq    #0,d0
	move.w   d2,d0
	add.w    d0,d0                            ; d0 bytes of the box in a line
	sub.l    d0,d5                            ; d5 from the end of a line to the next one
	moveq    #TE_LINE,d4
	sub.l    d0,d4                            ; d4 the same in the pattern
	lsr.w    #1,d2                            ; longs, and a single pixel?
	bcs.s    te_odd
; \1 name   \2 1: a single pixel at the end
TENARR	MACRO
	neg.w    d2
	lea      \1_end(pc,d2.w*2),a2             ; a2 where to start in the row of moves
	jmp      (a2)
	CNOP     0,4
\1_row:
	REPT     8
	move.l   (a0)+,(a1)+
	ENDR
\1_end:
	IFNE     \2
	move.w   (a0)+,(a1)+
	ENDC
	adda.l   d4,a0
	cmpa.l   a3,a0
	bcs.s    \1_same
	suba.l   d7,a0                            ; the pattern from its first line on again
\1_same:
	adda.l   d5,a1
	subq.w   #1,d3
	bmi.s    \1_exit
	jmp      (a2)
\1_exit:
	cmp.w    d0,d0                            ; Z set
	rts
	ENDM
	TENARR   te_e,0
te_odd:
	TENARR   te_o,1
; wider than 17 pixels: 16 of them in d0 to d7, all lines with the same line of the pattern one after the other, from the right to the left as in tcp_large, whose frame and loops these are
te_wide:
	lea      -TP_SIZE(sp),sp
	move.l   a6,TP_A6(sp)
	move.w   d3,TP_LINES(sp)
	movem.l  a0/a3,TP_PATTERN(sp)             ; its next line, its end
	move.l   d5,TP_LINE(sp)
	moveq    #0,d0
	move.w   d2,d0
	add.l    d0,d0
	move.l   d0,TP_BYTES(sp)
	lea      0(a1,d0.l),a6                    ; a6 right end of the first line
	movem.w  te_every(pc),d1/d4
	move.w   d1,TP_EVERY(sp)
	move.w   d4,TP_COUNT(sp)
	lsl.l    d1,d5
	movea.l  d5,a3                            ; (as in tcp_large)
	lea      0(a3,d0.l),a0
	moveq    #15,d1
	and.w    d2,d1
	add.w    d1,d1
	subq.w   #2,d1
	move.w   d1,TP_LAST(sp)                   ; the last pixel, if there is a single one: where it is in a line of the pattern
	lea      te_le_end(pc),a5
	lsr.w    #1,d2                            ; longs, and a word?
	scs      TP_ODD(sp)
	bcc.s    te_w_even
	lea      te_lo_end(pc),a5
te_w_even:
	moveq    #31,d1
	and.w    d2,d1
	bne.s    te_w_rest
	moveq    #32,d1
te_w_rest:
	add.w    d1,d1
	suba.w   d1,a5
	move.l   a5,TP_ENTRY(sp)
te_w_line:
	movea.l  TP_PATTERN(sp),a4
	lea      TE_LINE(a4),a2
	cmpa.l   TP_PATTERN+4(sp),a2
	bcs.s    te_w_same
	suba.l   te_bytes(pc),a2
te_w_same:
	move.l   a2,TP_PATTERN(sp)
	move.w   TP_LINES(sp),d1
	move.w   TP_EVERY(sp),d0
	lsr.w    d0,d1
	move.w   d1,TP_ROWS(sp)
	movea.w  TP_LAST(sp),a2
	movem.l  (a4),d0-d7
	movea.w  0(a4,a2.w),a4                    ; a4 the last pixel
	movea.l  TP_ENTRY(sp),a2
	movea.l  a6,a1
	movea.l  a6,a5
	suba.l   TP_BYTES(sp),a5
	tst.b    TP_ODD(sp)
	bne      te_lo_row
	TCPATL   te_le,0
te_w_next:
	adda.l   TP_LINE(sp),a6
	subq.w   #1,TP_LINES(sp)
	bmi      tcp_l_exit
	subq.w   #1,TP_COUNT(sp)
	bpl      te_w_line
	bra      tcp_l_exit
	TCPATL   te_lo,1
	bra      te_w_next

; tc_line - sloping lines, solid. In place of line_inside (line.s), where a line comes after it has been cut:
;   d0/d1 left end   d2/d3 right end   d6 pattern   a1 -> wr_mode   a6 workstation.   d0-d7/a1 may be changed
; Pixel by pixel like the driver and with its numbers, but eight in a row without a counter, and without a pattern to turn.
tcl_other:
	jmp      line_driver                      ; line.s
tcl_none:
	rts
tc_line:
	cmpi.w   #$ffff,d6
	bne.s    tcl_other
	move.w   (a1),d7
	subq.w   #2,d7                            ; d7 0: exclusive or
	bhi.s    tcl_other
	lea      TC_PAL(a6),a1
	move.w   l_color(a6),d4
	move.w   0(a1,d4.w*2),d4                  ; d4 colour
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d5
	tst.w    bitmap_width(a6)
	beq.s    tcl_screen
	movea.l  bitmap_addr(a6),a1
	move.w   bitmap_width(a6),d5
tcl_screen:
	ext.l    d5                               ; d5 bytes to the next line
	move.w   d1,d6
	muls.w   d5,d6
	adda.l   d6,a1
	lea      0(a1,d0.w*2),a1                  ; a1 left end
	sub.w    d0,d2                            ; d2 width
	sub.w    d1,d3                            ; d3 height
	bpl.s    tcl_down
	neg.w    d3
	neg.l    d5
tcl_down:
	move.w   l_lastpix(a6),d0                 ; 0, or -1 without the last pixel
	cmp.w    d3,d2
	blt      tcl_steep

; wider than high
	add.w    d2,d0
	addq.w   #1,d0                            ; d0 pixels
	ble.s    tcl_none
	move.w   d3,d1
	add.w    d1,d1                            ; d1 with each pixel
	neg.w    d2
	move.w   d2,d3                            ; d3 error
	add.w    d2,d2                            ; d2 when it is not negative any more: one line on
	tst.w    d7
	beq      tcl_fnot
TCLPUT	MACRO                                     ; \1 0 put, 1 turn round   \2 where
	IFEQ     \1
	move.w   d4,\2
	ELSE
	not.w    \2
	ENDC
	ENDM
TCLF	MACRO                                     ; a pixel: \1 name  \2 as for TCLPUT  \3 number
	TCLPUT   \2,(a1)+
	add.w    d1,d3
	bpl.s    \1_s\3
\1_b\3:
	ENDM
TCLFS	MACRO                                     ; a line on
\1_s\3:
	adda.l   d5,a1
	add.w    d2,d3
	bra.s    \1_b\3
	ENDM
TCLEIGHT	MACRO                                     ; \1 macro  \2 name  \3 kind
	\1       \2,\3,0
	\1       \2,\3,1
	\1       \2,\3,2
	\1       \2,\3,3
	\1       \2,\3,4
	\1       \2,\3,5
	\1       \2,\3,6
	\1       \2,\3,7
	ENDM
TCLFLAT	MACRO                                     ; the loop: d0 pixels
	moveq    #7,d6
	and.w    d0,d6
	lsr.w    #3,d0                            ; d0 times eight
	move.w   d6,d7
	add.w    d6,d6
	add.w    d7,d6                            ; six bytes of program for each pixel
	neg.w    d6
	jmp      \1_end(pc,d6.w*2)
	CNOP     0,4
\1_loop:
	TCLEIGHT TCLF,\1,\2
\1_end:
	dbra     d0,\1_loop
	rts
	TCLEIGHT TCLFS,\1,\2
	ENDM
	TCLFLAT  tcl_fput,0
tcl_fnot:
	TCLFLAT  tcl_fxor,1

; higher than wide
tcl_steep:
	add.w    d3,d0
	addq.w   #1,d0                            ; d0 pixels
	ble      tcl_none
	neg.w    d3                               ; d3 error
	move.w   d3,d1
	add.w    d1,d1                            ; d1 when it is not negative any more: one pixel to the right
	add.w    d2,d2                            ; d2 with each line
	tst.w    d7
	beq      tcl_snot
TCLS	MACRO
	TCLPUT   \2,(a1)
	adda.l   d5,a1
	add.w    d2,d3
	bpl.s    \1_s\3
\1_b\3:
	ENDM
TCLSS	MACRO
\1_s\3:
	add.w    d1,d3
	addq.l   #2,a1
	bra.s    \1_b\3
	ENDM
TCLSTEEP	MACRO
	moveq    #7,d6
	and.w    d0,d6
	lsr.w    #3,d0
	neg.w    d6
	jmp      \1_end(pc,d6.w*8)
	CNOP     0,4
\1_loop:
	TCLEIGHT TCLS,\1,\2
\1_end:
	dbra     d0,\1_loop
	rts
	TCLEIGHT TCLSS,\1,\2
	ENDM
	TCLSTEEP tcl_sput,0
tcl_snot:
	TCLSTEEP tcl_sxor,1

; tc_fline and tc_hline - level lines: one line of a filled shape, and lines of v_pline. In place of the jumps to the driver at the end of fline and hline (line.s):
;   d0/d2 left and right end, cut already   d1 line   d6 pattern (tc_hline)   a1 -> wr_mode   a6 workstation.   d0-d2/d4-d7/a1 may be changed
tcs_fdriver:
	move.w   (a1),d7
	movea.l  p_fline(a6),a1
	jmp      (a1)
tcs_hdriver:
	move.w   (a1),d7
	movea.l  p_hline(a6),a1
	jmp      (a1)
tc_fline:
	tst.w    f_planes(a6)                     ; a pattern in colours
	bne.s    tcs_fdriver
	movea.l  f_pointer(a6),a1
	moveq    #15,d4
	and.w    d1,d4
	move.w   0(a1,d4.w*2),d4                  ; d4 pattern
	lea      wr_mode(a6),a1
	move.w   (a1),d7
	beq.s    tcf_known
	cmpi.w   #$ffff,d4
	bne.s    tcs_fdriver                      ; only replace is done here with a pattern
tcf_known:
	move.w   f_color(a6),d5
	bra.s    tc_span
tc_hline:
	move.w   d6,d4
	move.w   (a1),d7
	beq.s    tch_known
	cmpi.w   #$ffff,d4
	bne.s    tcs_hdriver
tch_known:
	move.w   l_color(a6),d5
tc_span:                                          ; d4 pattern  d5 pen  d7 mode
	lea      TC_PAL(a6),a1
	move.w   0(a1,d5.w*2),d6
	move.w   d6,d5
	swap     d6
	move.w   d5,d6                            ; d6 colour, twice
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d5
	tst.w    bitmap_width(a6)
	beq.s    tcs_screen
	movea.l  bitmap_addr(a6),a1
	move.w   bitmap_width(a6),d5
tcs_screen:
	muls.w   d5,d1
	adda.l   d1,a1
	lea      0(a1,d0.w*2),a1                  ; a1 left end
	sub.w    d0,d2
	addq.w   #1,d2                            ; d2 pixels
	cmpi.w   #$ffff,d4
	bne.s    tcs_pattern
	subq.w   #2,d7
	beq.s    tcs_not
	bhi.s    tcs_done                         ; reverse transparent: the zeros, and there are none
tcs_solid:
	lsr.w    #1,d2
	bcc.s    tcs_longs
	move.w   d6,(a1)+
tcs_longs:
	moveq    #15,d0
	and.w    d2,d0
	lsr.w    #4,d2
	neg.w    d0
	jmp      tcs_put_end(pc,d0.w*2)
	CNOP     0,4
tcs_put:
	REPT     16
	move.l   d6,(a1)+
	ENDR
tcs_put_end:
	dbra     d2,tcs_put
tcs_done:
	rts
tcs_not:
	lsr.w    #1,d2
	bcc.s    tcs_nlongs
	not.w    (a1)+
tcs_nlongs:
	moveq    #15,d0
	and.w    d2,d0
	lsr.w    #4,d2
	neg.w    d0
	jmp      tcs_not_end(pc,d0.w*2)
	CNOP     0,4
tcs_nloop:
	REPT     16
	not.l    (a1)+
	ENDR
tcs_not_end:
	dbra     d2,tcs_nloop
	rts

; a pattern, replace: as in tcf_pattern
tcs_pattern:
	move.w   TC_PAL(a6),d7
	move.w   d7,d5
	swap     d7
	move.w   d5,d7                            ; d7 colour 0, twice
	tst.w    d4
	bne.s    tcs_dots
	move.l   d7,d6                            ; no pixel set: colour 0
	bra    tcs_solid
tcs_dots:
	move.l   a2,-(sp)
	moveq    #15,d5
	and.w    d5,d0
	rol.w    d0,d4                            ; the pattern from the left end on
	bsr      tc_table                         ; a2 (uses d0-d1)
	moveq    #0,d0
	move.w   d2,d0
	add.l    d0,d0
	adda.l   d0,a1                            ; a1 right end
	move.w   d5,d1
	and.w    d2,d1
	lsr.w    #1,d1                            ; d1 longs left over, and a pixel?
	bcc.s    tcs_even
	move.w   d2,d0
	neg.w    d0
	and.w    d5,d0
	btst     d0,d4
	beq.s    tcs_zero
	move.w   d6,d7
tcs_zero:
	move.w   d7,-(a1)
tcs_even:
	moveq    #$78,d7
	move.w   d4,d5
	lsl.w    #3,d5
	and.w    d7,d5
	move.w   d4,d6
	lsr.w    #1,d6
	and.w    d7,d6
	move.w   d4,d0
	lsr.w    #5,d0
	and.w    d7,d0
	lsr.w    #8,d4
	lsr.w    #1,d4
	and.w    d7,d4                            ; d4, d0, d6, d5 where the table has the 16 pixels
	lsr.w    #4,d2
	neg.w    d1
	jmp      tcs_p_end(pc,d1.w*4)
	CNOP     0,4
tcs_p_loop:
	move.l   4(a2,d5.w),-(a1)
	move.l   0(a2,d5.w),-(a1)
	move.l   4(a2,d6.w),-(a1)
	move.l   0(a2,d6.w),-(a1)
	move.l   4(a2,d0.w),-(a1)
	move.l   0(a2,d0.w),-(a1)
	move.l   4(a2,d4.w),-(a1)
	move.l   0(a2,d4.w),-(a1)
tcs_p_end:
	dbra     d2,tcs_p_loop
	movea.l  (sp)+,a2
	rts

	mc68000
	BSS
	AL16
tc_tabmem:	ds.b     128+16
tp_known:	ds.b     TP_BUILTIN                       ; how often each of the VDI's own patterns is the same (tcp_look), 0: not looked at yet
	AL16
te_lines:	ds.b     16*TE_LINE
	EVEN
	TEXT
