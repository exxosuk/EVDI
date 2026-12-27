; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; quick030.s - v_gtext for a 68030 without fast RAM: the Falcon. Part of EVDI. New code, 27 December 2026.
; There every word of an instruction, and every setting looked at, comes over the slow 16 bit bus, for each string anew: 4.5 clocks a word. With a string of a few letters
; most of the time went into asking what the workstation is set to. So that is asked once (qt_look), and the way for it kept in the workstation (t_route). Every call that
; changes one of these settings makes it 0 again: attribut.s, control.s, sys.s, follow.s, linea.s, trap030.s, and Blitmode() for all of them (qt_forget).
; Each way is written out for its number of planes, its font and its colour or mode, so that nothing has to be asked on it, and the loops are short: they stay in the 256
; bytes of the instruction cache, and there is little to fetch the first time.
; Anything out of the ordinary goes to qt_old: the ways that were there before (text030.s, text_bmp.s).
;
; The parts:
;   QBLIT  the letters into the text buffer, from there with the blitter. Any colour and mode. (qb_: from four letters, qs_: any number)
;   QBYTE  (qk_) strings that start on a byte: straight to the screen, two letters at a time. Black, and replace in a colour
;   QFEW   (qf_) one to three letters: straight to the screen
;   QROWS  (qr_) black, by way of the text buffer line by line (the loops are in trloops.inc)
; Their kinds: 1 black, replace   2 black, transparent   3 in a colour, replace   4 in a colour, transparent   (5 all others)

	mc68020

	include  "trloops.inc"

; on the stack of these routines: the caller's d1-d7/a2-a5, and over that what front_tt keeps
qt_regs	REG	d1-d7/a2-a5

	CNOP     0,16
tq_8:	TTOUT    0,0
	movem.l  qt_regs,-(sp)
	move.w   t_route(a6),d0
	jmp      qt_base(pc,d0.w)
	CNOP     0,4
qt_base:                                          ; (0: not looked at yet)
	bra      qt_look
; The way it was before 0.20: qt_direct from the start, qt_old when a part has found that it cannot do it. Some of those use a6 for something else, so there the workstation is
; looked up again.
	CNOP     0,4
qt_direct:
	movem.l  (a0),a1-a3
	movea.l  p_gtext(a6),a4
	jsr      (a4)
	bra.s    qt_exit
	CNOP     0,4
qt_old:
	movea.l  (sp),a0                          ; d1: the parameter block
	movem.l  (a0),a1-a3
	movea.w  v_handle(a1),a6
	lea      wk_fast,a4
	movea.l  0(a4,a6.w*4),a6
	movea.l  p_gtext(a6),a4
	jsr      (a4)
qt_exit:
	movem.l  (sp)+,qt_regs
	TTEND

; QROUTE: where is the text, is all of it to be seen, and which part is the one for it?   \1 name   \2 planes   \3 lines
;   \4 part for a string that starts on a byte, or none   \5 for up to three letters   \6 for the rest
; From the trap: a0 parameter block   a1 contrl   a6 workstation
; To the parts:  d0 x   d1 y of the top line   d2 width - 1   d3 first pixel in its word (0 to 15)   d6 letters - 1   a2 intin   a6 workstation   (all of them longs)
; The long comparisons are there for places a long way outside: a word would go round, and the text land somewhere in memory.
QROUTE	MACRO
	CNOP     0,4
\1_out:	bra      qt_exit
\1_x:	bra      qt_old
\1:	moveq    #0,d6
	move.w   v_nintin(a1),d6
	ble.s    \1_out
	movem.l  pb_intin(a0),a2-a3
	movem.w  (a3),d0-d1
	movem.w  clip_xmin(a6),d2-d5              ; left, top, right, bottom
	sub.w    t_plain_top(a6),d1
	subq.w   #1,d6
	cmp.l    d2,d0
	blt.s    \1_x
	cmp.l    d3,d1
	blt.s    \1_x
	moveq    #\3-1,d7
	sub.l    d0,d4                            ; d4 room - 1
	add.l    d1,d7
	cmp.l    d5,d7
	bgt.s    \1_x
	IFEQ     \3-8
	cmpi.l   #dat_table_09pt,font_hdr2+dat_table
	ELSE
	cmpi.l   #dat_table_10pt,font_hdr3+dat_table
	ENDC
	bne.s    \1_x                             ; somebody has put another font image into the header
	moveq    #1,d2
	add.l    d6,d2
	lsl.l    #3,d2
	moveq    #15,d3
	subq.l   #1,d2
	and.w    d0,d3
	cmp.l    d4,d2
	bgt.s    \1_cut
	IFNC     "\4","none"
	moveq    #7,d4
	and.w    d0,d4
	beq      \4
	ENDC
	IFNC     "\5","\6"
	cmpi.w   #3,d6
	bcs      \5
	ENDC
	bra      \6
\1_cut:	move.l   d4,d2                            ; at the right only a part of it is to be seen
	bmi      qt_old
	move.l   d4,d6
	lsr.l    #3,d6
	IFNC     "\5","\6"
	cmpi.w   #3,d6
	bcs      qt_old
	ENDC
	bra      \6
	ENDM

; The table with the letters: \1 lines   \2 register   \3 1: of every four lines the second and the third have changed places (init_f3 in fill030.s)
QFONT	MACRO
	IFEQ     \1-8
	IFNE     \3
	lea      glyphs_c8,\2
	ELSE
	lea      glyphs_8x8,\2
	ENDC
	ELSE
	IFNE     \3
	lea      glyphs_c16,\2
	ELSE
	lea      glyphs_n16,\2
	ENDC
	ENDC
	ENDM
; x of a column -> bytes: \1 register   \2 planes
QCOLUMN	MACRO
	IFEQ     \2-2
	lsr.w    #2,\1
	ENDC
	IFEQ     \2-4
	lsr.w    #1,\1
	ENDC
	ENDM
; columns -> bytes
QBYTES	MACRO
	IFEQ     \2-2
	lsl.w    #2,\1
	ENDC
	IFEQ     \2-4
	lsl.w    #3,\1
	ENDC
	IFEQ     \2-8
	lsl.w    #4,\1
	ENDC
	ENDM

;----------------------------------------------------------------------------------------------------------------------
; QBLIT: the letters into the text buffer, two at a time, column by column, and from there a blit for each plane.   \1 name  \2 planes  \3 lines  \4 1: from one letter on
; The blitter gets its settings before the letters are put together: that way nothing has to be kept anywhere in between.
; Without \4 the text has to be more than a column wide.
QBLIT	MACRO
	CNOP     0,4
\1:	movea.l  v_bas_ad.w,a5
	move.w   BYTES_LIN.w,d4
	sub.w    d3,d0
	mulu.w   d4,d1
	QCOLUMN  d0,\2
	adda.l   d1,a5
	add.w    d3,d2
	adda.w   d0,a5                            ; a5 the first column on the screen
	moveq    #15,d5
	and.w    d2,d5
	lsr.w    #4,d2                            ; d2 columns on the screen - 1
	move.w   d6,d7
	lsr.w    #1,d7                            ; d7 columns in the buffer - 1
	lea      ($ffff8a20).w,a4
	move.w   d7,d0
	IFEQ     \3-8
	move.l   #$00100002,d1                    ; $20: from one column of the buffer to the next; back to the first and a line down
	lsl.w    #4,d0
	ELSE
	move.l   #$00200002,d1
	lsl.w    #5,d0
	ENDC
	sub.w    d0,d1
	move.l   d1,(a4)+
	addq.l   #4,a4
	moveq    #1,d1
	ror.l    #1,d1
	asr.l    d5,d1
	IFGE     \2-8
	move.w   #2*\2,d1
	ELSE
	addq.w   #2*\2,d1
	ENDC
	moveq    #-1,d0
	lsr.w    d3,d0
	swap     d0
	IFNE     \4
	tst.w    d2                               ; a single column: only the first mask counts
	bne.s    \1_masks
	move.l   d1,d5
	swap     d5
	swap     d0
	and.w    d5,d0
	swap     d0
\1_masks:
	ENDC
	move.l   d0,(a4)+                         ; $28: first mask; the one for the middle
	move.w   d2,d0
	move.l   d1,(a4)+                         ; $2c: last mask; and to the next word of the same plane
	QBYTES   d0,\2
	sub.w    d0,d4
	move.w   d4,(a4)+                         ; $30: to the next line
	addq.l   #4,a4
	move.w   d2,d0
	addq.w   #1,d0
	move.w   d0,(a4)+                         ; $36: words in a line
	sub.w    d7,d2                            ; 1: the last word on the screen has only what is left of the one before
	lsl.w    #6,d2
	or.w     d2,d3                            ; so do not read another one
	move.w   d3,d7
	swap     d7
	move.w   d6,d7                            ; d7 for the last register; letters still to do - 1
	movea.l  buffer_addr(a6),a1
	QFONT    \3,a0,1
	move.l   #$00ff00ff,d6
	IFNE     \4
	tst.w    d7
	beq      \1_odd
	ENDC
	CNOP     0,4
\1_loop:
	move.l   (a2)+,d3                         ; two characters
\1_one:
	move.l   d3,d4
	or.l     d6,d4
	cmp.l    d6,d4
	bne      qt_old                           ; one above 255
	IFGE     \3-16
	add.l    d3,d3
	ENDC
	lea      0(a0,d3.w*8),a4
	swap     d3
	lea      0(a0,d3.w*8),a3
	move.l   (a3)+,d0
	move.l   (a4)+,d1
	F3P1     d0,d1
	move.l   d0,(a1)+
	F3P2     d1
	move.l   (a3)+,d2
	move.l   (a4)+,d5
	move.l   d1,(a1)+
	F3P1     d2,d5
	move.l   d2,(a1)+
	F3P2     d5
	IFGE     \3-16
	move.l   (a3)+,d0
	move.l   (a4)+,d1
	move.l   d5,(a1)+
	F3P1     d0,d1
	move.l   d0,(a1)+
	F3P2     d1
	move.l   (a3)+,d2
	move.l   (a4)+,d5
	move.l   d1,(a1)+
	F3P1     d2,d5
	move.l   d2,(a1)+
	F3P2     d5
	ENDC
	move.l   d5,(a1)+
	subq.w   #2,d7
	bgt      \1_loop
	beq      \1_odd
	swap     d7
	movem.l  t_q_op1(a6),d4-d6                ; d4/d5 lines and operation for a plane with and without a bit of the colour
	movea.l  buffer_addr(a6),a0
	or.w     d6,d7                            ; the start bit
	swap     d6                               ; d6 the colour
	lea      ($ffff8a24).w,a4
	lea      $3c-$24(a4),a3
	moveq    #7,d1
	moveq    #\2-1,d2
\1_plane:
	move.l   d5,d0
	lsr.w    #1,d6
	bcc.s    \1_op
	move.l   d4,d0
\1_op:	move.l   a0,(a4)
	move.l   a5,$32-$24(a4)
	move.l   d0,$38-$24(a4)
	move.w   d7,(a3)
\1_wait:
	bset     d1,(a3)
	nop
	bne.s    \1_wait
	addq.l   #2,a5
	dbra     d2,\1_plane
	dc.w     $4e7a,$0002                      ; movec cacr,d0: the data cache does not know what the blitter has written (nothing to clear on a 68020)
	bset     #11,d0
	dc.w     $4e7b,$0002
	movem.l  (sp)+,qt_regs
	TTEND
\1_odd:	moveq    #0,d3                            ; the last one is on its own: the other half is masked out
	move.w   (a2),d3
	swap     d3
	bra      \1_one
	ENDM

	QBLIT    qb_2_8,2,8,0
	QBLIT    qb_2_16,2,16,0
	QBLIT    qb_4_8,4,8,0
	QBLIT    qb_4_16,4,16,0
	QBLIT    qb_8_8,8,8,0
	QBLIT    qb_8_16,8,16,0
	QBLIT    qs_2_8,2,8,1
	QBLIT    qs_2_16,2,16,1
	QBLIT    qs_4_8,4,8,1
	QBLIT    qs_4_16,4,16,1
	QBLIT    qs_8_8,8,8,1
	QBLIT    qs_8_16,8,16,1

;----------------------------------------------------------------------------------------------------------------------
; QBYTE: the string starts on a byte, so nothing has to be moved to the right and nothing be kept at the edges.   \1 name  \2 planes  \3 lines  \4 kind (1, 2, 3)
; Two letters are a column of the screen. Four lines of both are read at a time, and each line goes out twice, four or eight times. A letter on its own, in the right half of
; the first column or in the left half of the last one, goes byte by byte.
;   a0 letters   a1 screen   a2 intin   a3/a4 the two letters   a5 a line   a6 back up to the first line, and a column further   d5/d3 the colour for the first and for the
;   other two planes   d6 $00ff00ff   d7 letters still to do - 1
QKDUP	MACRO                                     ; two lines in \1 -> the first one twice in \1, the second one twice in d2.   \2 is used
	move.l   \1,d2
	swap     d2
	move.w   \1,\2
	move.w   d2,\1
	move.w   \2,d2
	ENDM
QKLINE	MACRO                                     ; \1 to the screen   \2 planes   \3 kind    (d4 is used with four planes in a colour)
	IFEQ     \3-1
	move.l   \1,(a1)
	IFGE     \2-4
	move.l   \1,4(a1)
	ENDC
	IFGE     \2-8
	move.l   \1,8(a1)
	move.l   \1,12(a1)
	ENDC
	ENDC
	IFEQ     \3-2
	IFGE     \2-4
	tst.l    \1
	beq.s    .no\@
	ENDC
	or.l     \1,(a1)
	IFGE     \2-4
	or.l     \1,4(a1)
	ENDC
	IFGE     \2-8
	or.l     \1,8(a1)
	or.l     \1,12(a1)
	ENDC
.no\@:
	ENDC
	IFEQ     \3-3
	IFGE     \2-4
	move.l   \1,d4
	and.l    d5,d4
	move.l   d4,(a1)
	and.l    d3,\1
	move.l   \1,4(a1)
	ELSE
	and.l    d5,\1
	move.l   \1,(a1)
	ENDC
	ENDC
	ENDM
QKHALF	MACRO                                     ; the next letter as one byte   \1 0 left, 1 right   \2 planes  \3 lines  \4 kind   d0-d2/d4/d7 are used
	move.w   (a2)+,d1
	cmpi.w   #255,d1
	bhi      qt_old
	IFEQ     \3-16
	add.w    d1,d1
	ENDC
	QFONT    \3,a3,0
	lea      0(a3,d1.w*8),a3
	moveq    #\3-1,d1
	IFEQ     \4-3
	move.l   d5,d2                            ; d2 and d5: first and second plane
	swap     d2
	IFGE     \2-4
	move.l   d3,d4                            ; d4 and d3: the other two
	swap     d4
	ENDC
	ENDC
.line\@:
	move.b   (a3)+,d0
	IFEQ     \4-1
	move.b   d0,\1(a1)
	move.b   d0,\1+2(a1)
	IFGE     \2-4
	move.b   d0,\1+4(a1)
	move.b   d0,\1+6(a1)
	ENDC
	IFGE     \2-8
	move.b   d0,\1+8(a1)
	move.b   d0,\1+10(a1)
	move.b   d0,\1+12(a1)
	move.b   d0,\1+14(a1)
	ENDC
	ENDC
	IFEQ     \4-2
	beq.s    .none\@
	or.b     d0,\1(a1)
	or.b     d0,\1+2(a1)
	IFGE     \2-4
	or.b     d0,\1+4(a1)
	or.b     d0,\1+6(a1)
	ENDC
	IFGE     \2-8
	or.b     d0,\1+8(a1)
	or.b     d0,\1+10(a1)
	or.b     d0,\1+12(a1)
	or.b     d0,\1+14(a1)
	ENDC
.none\@:
	ENDC
	IFEQ     \4-3
	move.b   d0,d7
	and.b    d2,d7
	move.b   d7,\1(a1)
	IFGE     \2-4
	move.b   d0,d7
	and.b    d5,d7
	move.b   d7,\1+2(a1)
	move.b   d0,d7
	and.b    d4,d7
	move.b   d7,\1+4(a1)
	and.b    d3,d0
	move.b   d0,\1+6(a1)
	ELSE
	and.b    d5,d0
	move.b   d0,\1+2(a1)
	ENDC
	ENDC
	adda.l   a5,a1
	dbra     d1,.line\@
	ENDM
QBYTE	MACRO
	CNOP     0,4
\1:	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d7                   ; (the upper half of d7 is 0)
	sub.w    d3,d0
	mulu.w   d7,d1
	QCOLUMN  d0,\2
	adda.l   d1,a1
	movea.l  d7,a5
	adda.w   d0,a1
	IFEQ     \3-8
	lsl.l    #3,d7
	ELSE
	lsl.l    #4,d7
	ENDC
	move.w   d3,d2
	IFEQ     \4-3
	IFGE     \2-4
	movem.l  t_q_c2(a6),d3/d5
	ELSE
	move.l   t_q_c1(a6),d5
	ENDC
	ENDC
	neg.l    d7
	IFGE     \2-8
	movea.l  d7,a6
	lea      2*\2(a6),a6
	ELSE
	addq.l   #2*\2,d7
	movea.l  d7,a6
	ENDC
	tst.w    d2
	bne      \1_right
	move.w   d6,d7
	beq      \1_left
\1_pairs:
	QFONT    \3,a0,1
	move.l   #$00ff00ff,d6
	CNOP     0,4
\1_col:	move.l   (a2)+,d1                         ; two characters
	move.l   d1,d4
	or.l     d6,d4
	cmp.l    d6,d4
	bne      qt_old                           ; one above 255: what has been drawn is drawn again there
	IFGE     \3-16
	add.l    d1,d1
	ENDC
	lea      0(a0,d1.w*8),a4
	swap     d1
	lea      0(a0,d1.w*8),a3
\1_four:
	move.l   (a3)+,d0
	move.l   (a4)+,d1
	F3P1     d0,d1
	IFEQ     \2-2
	QKDUP    d0,d3                            ; (what can be done while a write is on its way stands behind it)
	QKLINE   d0,\2,\4
	adda.l   a5,a1
	F3P2     d1
	QKLINE   d2,\2,\4
	adda.l   a5,a1
	QKDUP    d1,d3
	QKLINE   d1,\2,\4
	adda.l   a5,a1
	QKLINE   d2,\2,\4
	ELSE
	F3P2     d1
	QKDUP    d0,d4
	QKLINE   d0,\2,\4
	adda.l   a5,a1
	QKLINE   d2,\2,\4
	adda.l   a5,a1
	QKDUP    d1,d4
	QKLINE   d1,\2,\4
	adda.l   a5,a1
	QKLINE   d2,\2,\4
	ENDC
	adda.l   a5,a1
	move.w   a3,d0                            ; (a letter lies on 8 or 16 bytes)
	and.w    #\3-1,d0
	bne      \1_four
	adda.l   a6,a1
	subq.w   #2,d7
	bgt      \1_col
	beq.s    \1_left
\1_done:
	movem.l  (sp)+,qt_regs
	TTEND
\1_right:
	QKHALF   1,\2,\3,\4
	adda.l   a6,a1
	move.w   d6,d7
	subq.w   #1,d7
	bgt      \1_pairs
	bmi.s    \1_done
\1_left:
	QKHALF   0,\2,\3,\4
	movem.l  (sp)+,qt_regs
	TTEND
	ENDM

	QBYTE    qk_2_8_1,2,8,1
	QBYTE    qk_2_16_1,2,16,1
	QBYTE    qk_2_8_2,2,8,2
	QBYTE    qk_2_16_2,2,16,2
	QBYTE    qk_2_8_3,2,8,3
	QBYTE    qk_2_16_3,2,16,3
	QBYTE    qk_4_8_1,4,8,1
	QBYTE    qk_4_16_1,4,16,1
	QBYTE    qk_4_8_2,4,8,2
	QBYTE    qk_4_16_2,4,16,2
	QBYTE    qk_4_8_3,4,8,3
	QBYTE    qk_4_16_3,4,16,3
	QBYTE    qk_8_8_1,8,8,1
	QBYTE    qk_8_16_1,8,16,1
	QBYTE    qk_8_8_2,8,8,2
	QBYTE    qk_8_16_2,8,16,2

;----------------------------------------------------------------------------------------------------------------------
; QFEW: one to three letters that do not start on a byte. A line of them is moved to its place in one long, two words of the screen, and goes there with what is around it.
;   \1 name  \2 planes  \3 lines  \4 kind (1 to 4)  \5 the part for three letters that reach into a third word
; In the loops: a4/a5/a0 the letters   a1 screen   a3 a line   d2 how far to the left (with four planes or more lines - 1 in the upper half; with two they are in d7)
;   d6 what stays in the first word, twice   d3 or a2 and in the second one   d5/d3 the colour for the first and for the other two planes
QFCHAR	MACRO                                     ; \1 where the letter goes   \2 lines
	move.w   (a2)+,d1
	cmpi.w   #255,d1
	bhi      qt_old
	IFEQ     \2-16
	add.w    d1,d1
	ENDC
	lea      0(a0,d1.w*8),\1
	ENDM
QFGO	MACRO                                     ; \1 planes  \2 lines  \3 kind  \4 words   d1 what stays in the second one, twice
	IFGE     \3-3
	IFGE     \1-4
	IFEQ     \4-2
	IFEQ     \3-3
	movea.l  d1,a2
	ENDC
	ENDC
	movem.l  t_q_c2(a6),d3/d5
	ELSE
	IFEQ     \4-2
	IFEQ     \3-3
	move.l   d1,d3
	ENDC
	ENDC
	move.l   t_q_c1(a6),d5
	ENDC
	ELSE
	IFEQ     \3-1
	IFEQ     \4-2
	move.l   d1,d3
	ENDC
	ENDC
	ENDC
	IFGE     \1-4
	ori.l    #(\2-1)<<16,d2
	ELSE
	moveq    #\2-1,d7
	ENDC
	ENDM
QFEW	MACRO
	CNOP     0,4
\1:	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d7                   ; (the upper half of d7 is 0)
	sub.w    d3,d0
	mulu.w   d7,d1
	QCOLUMN  d0,\2
	adda.l   d1,a1
	movea.l  d7,a3
	adda.w   d0,a1
	QFONT    \3,a0,0
	QFCHAR   a4,\3
	subq.w   #1,d6
	bpl.s    \1_two
; one letter
	moveq    #8,d2
	sub.w    d3,d2
	bmi.s    \1_12
	IFNE     (\4-2)*(\4-4)
	move.l   #$00ff00ff,d6
	lsl.l    d2,d6
	not.l    d6
	ENDC
	QFGO     \2,\3,\4,1
	bra      ql_\2_\4_1_1
\1_12:	addi.w   #16,d2                           ; it reaches into the next word
	IFNE     (\4-2)*(\4-4)
	moveq    #0,d6
	not.b    d6
	lsl.l    d2,d6
	not.l    d6
	move.l   d6,d1
	swap     d1
	move.w   d6,d0
	move.w   d1,d6
	move.w   d0,d1
	ENDC
	QFGO     \2,\3,\4,2
	bra      ql_\2_\4_1_2
; two letters: always in two words, or they would start on a byte
\1_two:	QFCHAR   a5,\3
	subq.w   #1,d6
	bpl.s    \1_three
	moveq    #16,d2
	sub.w    d3,d2
	IFNE     (\4-2)*(\4-4)
	moveq    #-1,d1
	lsr.w    d3,d1
	move.w   d1,d0
	swap     d1
	move.w   d0,d1
	move.l   d1,d6
	not.l    d6
	ENDC
	QFGO     \2,\3,\4,2
	bra      ql_\2_\4_2_2
\1_three:
	moveq    #8,d2
	sub.w    d3,d2
	bmi.s    \1_wide
	QFCHAR   a0,\3
	IFNE     (\4-2)*(\4-4)
	moveq    #-1,d6
	lsr.w    d3,d6
	not.w    d6
	move.w   d6,d0
	swap     d6
	move.w   d0,d6
	moveq    #0,d1
	not.b    d1
	lsr.w    d3,d1
	move.w   d1,d0
	swap     d1
	move.w   d0,d1
	ENDC
	QFGO     \2,\3,\4,2
	bra      ql_\2_\4_3_2
\1_wide:                                          ; three words: as the longer ones
	movea.l  (sp),a0
	movea.l  (a0),a1
	movem.l  pb_intin(a0),a2-a3
	movem.w  (a3),d0-d1
	sub.w    t_plain_top(a6),d1
	moveq    #3*8-1,d2
	moveq    #2,d6
	bra      \5
	ENDM

; a line of the letters -> d1
QFGET	MACRO                                     ; \1 letters
	moveq    #0,d1
	move.b   (a4)+,d1
	IFGE     \1-2
	lsl.w    #8,d1
	move.b   (a5)+,d1
	ENDC
	IFGE     \1-3
	lsl.l    #8,d1
	move.b   (a0)+,d1
	ENDC
	ENDM
; \1 a line twice (or a word of it), with what is around it, to the screen at \2.   \3 planes  \4 kind  \5 what stays: d6, or d1 with \6 0 when that is in it, else in d3
QFPUT	MACRO
	IFEQ     \4-1
	move.l   \2(a1),d0
	and.l    \5,d0
	or.l     \1,d0
	move.l   d0,\2(a1)
	IFGE     \3-4
	move.l   \2+4(a1),d0
	and.l    \5,d0
	or.l     \1,d0
	move.l   d0,\2+4(a1)
	ENDC
	ENDC
	IFEQ     \4-2
	IFGE     \3-4
	tst.l    \1                               ; nothing in this line?
	beq.s    .no\@
	ENDC
	or.l     \1,\2(a1)
	IFGE     \3-4
	or.l     \1,\2+4(a1)
	ENDC
	IFGE     \3-8
	or.l     \1,\2+8(a1)
	or.l     \1,\2+12(a1)
	ENDC
.no\@:
	ENDC
	IFEQ     \4-3
	IFGE     \3-4
	move.l   \1,d7
	and.l    d5,d7
	move.l   \2(a1),d0
	and.l    \5,d0
	or.l     d7,d0
	move.l   d0,\2(a1)
	and.l    d3,\1
	move.l   \2+4(a1),d0
	and.l    \5,d0
	or.l     \1,d0
	move.l   d0,\2+4(a1)
	ELSE
	and.l    d5,\1
	move.l   \2(a1),d0
	and.l    \5,d0
	or.l     \1,d0
	move.l   d0,\2(a1)
	ENDC
	ENDC
	IFEQ     \4-4
	move.l   \2(a1),d0
	move.l   d0,d6
	eor.l    d5,d6
	and.l    \1,d6
	eor.l    d6,d0
	move.l   d0,\2(a1)
	IFGE     \3-4
	move.l   \2+4(a1),d0
	move.l   d0,d6
	eor.l    d3,d6
	and.l    \1,d6
	eor.l    d6,d0
	move.l   d0,\2+4(a1)
	ENDC
	ENDC
	ENDM
; ql_planes_kind_letters_words
QFLOOP	MACRO                                     ; \1 planes  \2 kind  \3 letters  \4 words
	CNOP     0,16
ql_\1_\2_\3_\4:
	QFGET    \3
.line\@:
	IFEQ     \4-1
	lsl.w    d2,d1
	move.w   d1,d0
	swap     d1
	move.w   d0,d1
	QFPUT    d1,0,\1,\2,d6
	QFGET    \3
	ELSE
	lsl.l    d2,d1
	move.l   d1,d4
	swap     d4
	move.w   d1,d0
	move.w   d4,d1
	move.w   d0,d4
	IFEQ     (\1-2)*8+(\2-1)                  ; two planes, black: both longs are read first, and the second one is made ready while the first one is on its way
	move.l   (a1),d0
	move.l   4(a1),d5
	and.l    d6,d0
	or.l     d1,d0
	move.l   d0,(a1)
	and.l    d3,d5
	or.l     d4,d5
	QFGET    \3
	move.l   d5,4(a1)
	ELSE
	QFPUT    d1,0,\1,\2,d6
	IFEQ     \2-3
	IFGE     \1-4
	move.l   a2,d1
	QFPUT    d4,2*\1,\1,\2,d1
	QFGET    \3
	ELSE
	QFGET    \3
	QFPUT    d4,2*\1,\1,\2,d3
	ENDC
	ELSE
	QFGET    \3
	QFPUT    d4,2*\1,\1,\2,d3
	ENDC
	ENDC
	ENDC
	adda.l   a3,a1
	IFGE     \1-4
	subi.l   #$10000,d2
	bpl      .line\@
	ELSE
	dbra     d7,.line\@
	ENDC
	movem.l  (sp)+,qt_regs
	TTEND
	ENDM
QFLOOPS	MACRO
	QFLOOP   \1,\2,1,1
	QFLOOP   \1,\2,1,2
	QFLOOP   \1,\2,2,2
	QFLOOP   \1,\2,3,2
	ENDM

	QFEW     qf_2_8_1,2,8,1,qb_2_8
	QFEW     qf_2_16_1,2,16,1,qb_2_16
	QFEW     qf_2_8_2,2,8,2,qb_2_8
	QFEW     qf_2_16_2,2,16,2,qb_2_16
	QFEW     qf_2_8_3,2,8,3,qb_2_8
	QFEW     qf_2_16_3,2,16,3,qb_2_16
	QFEW     qf_2_8_4,2,8,4,qb_2_8
	QFEW     qf_2_16_4,2,16,4,qb_2_16
	QFEW     qf_4_8_1,4,8,1,qb_4_8
	QFEW     qf_4_16_1,4,16,1,qb_4_16
	QFEW     qf_4_8_2,4,8,2,qb_4_8
	QFEW     qf_4_16_2,4,16,2,qb_4_16
	QFEW     qf_4_8_3,4,8,3,qb_4_8
	QFEW     qf_4_16_3,4,16,3,qb_4_16
	QFEW     qf_4_8_4,4,8,4,qb_4_8
	QFEW     qf_4_16_4,4,16,4,qb_4_16
	QFEW     qf_8_8_2,8,8,2,qr_8_8_1
	QFEW     qf_8_16_2,8,16,2,qr_8_16_1
	QFLOOPS  2,1
	QFLOOPS  2,2
	QFLOOPS  2,3
	QFLOOPS  2,4
	QFLOOPS  4,1
	QFLOOPS  4,2
	QFLOOPS  4,3
	QFLOOPS  4,4
	QFLOOPS  8,2

;----------------------------------------------------------------------------------------------------------------------
; QROWS: black, by way of the text buffer, and from there line by line, two columns at a time.   \1 name  \2 planes  \3 lines  \4 0 replace, 1 transparent
; The letters are put together first (their lines are 256 bytes apart in the buffer), with what is known by then in a3 to a5; then the edges, and off to the loop (TRLOOPS in
; trloops.inc, where its registers are described).
QROWS	MACRO
	CNOP     0,4
\1:	movea.l  v_bas_ad.w,a3
	mulu.w   BYTES_LIN.w,d1
	sub.w    d3,d0
	adda.l   d1,a3
	QCOLUMN  d0,\2
	add.w    d3,d2
	adda.w   d0,a3                            ; a3 the first column on the screen
	swap     d2
	move.w   d3,d2
	movea.l  d2,a4                            ; a4 the last pixel, counted from there, and the first one
	movea.l  buffer_addr(a6),a1
	move.w   d6,d7
	movea.l  a1,a5
	QFONT    \3,a0,0
	move.l   #$00ff00ff,d6
	tst.w    d7
	beq      \1_odd
	CNOP     0,4
\1_loop:
	move.l   (a2)+,d3                         ; two characters
\1_one:
	move.l   d3,d4
	or.l     d6,d4
	cmp.l    d6,d4
	bne      qt_old                           ; one above 255
	IFGE     \3-16
	add.l    d3,d3
	move.w   d3,d5
	ENDC
	move.l   0(a0,d3.w*8),d1                  ; the right one
	move.l   4(a0,d3.w*8),d2
	swap     d3
	move.l   0(a0,d3.w*8),d0                  ; and the left one
	F3PAIR   d0,d1,d4
	move.w   d0,2*256(a1)
	move.l   4(a0,d3.w*8),d4
	swap     d0
	move.w   d1,3*256(a1)
	swap     d1
	move.w   d0,(a1)
	move.l   d4,d0
	move.w   d1,1*256(a1)
	F3PAIR   d0,d2,d4
	move.w   d0,6*256(a1)
	swap     d0
	move.w   d2,7*256(a1)
	swap     d2
	move.w   d0,4*256(a1)
	IFGE     \3-16
	move.l   8(a0,d5.w*8),d1
	move.w   d2,5*256(a1)
	move.l   12(a0,d5.w*8),d2
	move.l   8(a0,d3.w*8),d0
	F3PAIR   d0,d1,d4
	move.w   d0,10*256(a1)
	move.l   12(a0,d3.w*8),d4
	swap     d0
	move.w   d1,11*256(a1)
	swap     d1
	move.w   d0,8*256(a1)
	move.l   d4,d0
	move.w   d1,9*256(a1)
	F3PAIR   d0,d2,d4
	move.w   d0,14*256(a1)
	swap     d0
	move.w   d2,15*256(a1)
	swap     d2
	move.w   d0,12*256(a1)
	move.w   d2,13*256(a1)
	ELSE
	move.w   d2,5*256(a1)
	ENDC
	addq.l   #2,a1
	subq.w   #2,d7
	bgt      \1_loop
	beq      \1_odd
	movea.l  a5,a0
	movea.l  a3,a1
	move.l   a4,d1
	moveq    #-1,d3
	move.w   d1,d2                            ; d2 how far to the right
	lsr.w    d1,d3
	swap     d1
	not.w    d3
	move.w   d3,d0
	swap     d3
	move.w   d0,d3
	movea.l  d3,a4                            ; a4 what stays in the first column, twice
	moveq    #15,d6
	and.w    d1,d6
	moveq    #-1,d3
	addq.w   #1,d6
	lsr.w    d6,d3
	move.w   d3,d0
	swap     d3
	move.w   d0,d3
	lsr.w    #4,d1                            ; d1 the last column
	bne.s    \1_edges
	move.l   a4,d0                            ; a single one: both edges
	or.l     d0,d3
\1_edges:
	movea.l  d3,a6                            ; a6 in the last one
	move.w   d1,d0
	addq.w   #1,d0
	lea      (256).w,a2
	suba.w   d0,a2
	suba.w   d0,a2                            ; a2 from the end of a line in the buffer to the next one
	QBYTES   d0,\2
	movea.w  BYTES_LIN.w,a3
	suba.w   d0,a3                            ; a3 on the screen, the same
	moveq    #\3-1,d7
	swap     d7
	moveq    #32,d3
	sub.w    d2,d3
	lsr.w    #1,d1
	bcs.s    \1_even
	IFEQ     \4
	beq      trq_\2r1
	subq.w   #2,d1
	movea.w  d1,a5
	bra      trq_\2ro
	ELSE
	beq      trq_\2t1
	subq.w   #1,d1
	movea.w  d1,a5
	bra      trq_\2to
	ENDC
\1_even:
	IFEQ     \4
	beq      trq_\2r2
	subq.w   #2,d1
	movea.w  d1,a5
	bra      trq_\2re
	ELSE
	beq      trq_\2t2
	subq.w   #1,d1
	movea.w  d1,a5
	bra      trq_\2te
	ENDC
\1_odd:	moveq    #0,d3                            ; the last one is on its own: the other half is masked out
	move.w   (a2),d3
	swap     d3
	bra      \1_one
	ENDM

	TRLOOPS  8,trq
	TRLOOPS  4,trq
	QROWS    qr_8_8_0,8,8,0
	QROWS    qr_8_16_0,8,16,0
	QROWS    qr_8_8_1,8,8,1
	QROWS    qr_8_16_1,8,16,1
	QROWS    qr_4_8_0,4,8,0
	QROWS    qr_4_16_0,4,16,0
	QROWS    qr_4_8_1,4,8,1
	QROWS    qr_4_16_1,4,16,1

;----------------------------------------------------------------------------------------------------------------------
; and which part for what
	QROUTE   qt_2_8_1,2,8,qk_2_8_1,qf_2_8_1,qb_2_8
	QROUTE   qt_2_16_1,2,16,qk_2_16_1,qf_2_16_1,qb_2_16
	QROUTE   qt_2_8_2,2,8,qk_2_8_2,qf_2_8_2,qb_2_8
	QROUTE   qt_2_16_2,2,16,qk_2_16_2,qf_2_16_2,qb_2_16
	QROUTE   qt_2_8_3,2,8,qk_2_8_3,qf_2_8_3,qb_2_8
	QROUTE   qt_2_16_3,2,16,qk_2_16_3,qf_2_16_3,qb_2_16
	QROUTE   qt_2_8_4,2,8,none,qf_2_8_4,qb_2_8
	QROUTE   qt_2_16_4,2,16,none,qf_2_16_4,qb_2_16
	QROUTE   qt_2_8_5,2,8,none,qs_2_8,qb_2_8
	QROUTE   qt_2_16_5,2,16,none,qs_2_16,qb_2_16
	QROUTE   qt_4_8_1,4,8,qk_4_8_1,qf_4_8_1,qr_4_8_0
	QROUTE   qt_4_16_1,4,16,qk_4_16_1,qf_4_16_1,qr_4_16_0
	QROUTE   qt_4_8_2,4,8,qk_4_8_2,qf_4_8_2,qr_4_8_1
	QROUTE   qt_4_16_2,4,16,qk_4_16_2,qf_4_16_2,qr_4_16_1
	QROUTE   qt_4_8_3,4,8,qk_4_8_3,qf_4_8_3,qb_4_8
	QROUTE   qt_4_16_3,4,16,qk_4_16_3,qf_4_16_3,qb_4_16
	QROUTE   qt_4_8_4,4,8,none,qf_4_8_4,qb_4_8
	QROUTE   qt_4_16_4,4,16,none,qf_4_16_4,qb_4_16
	QROUTE   qt_4_8_5,4,8,none,qs_4_8,qb_4_8
	QROUTE   qt_4_16_5,4,16,none,qs_4_16,qb_4_16
	QROUTE   qt_8_8_1,8,8,qk_8_8_1,qr_8_8_0,qr_8_8_0
	QROUTE   qt_8_16_1,8,16,qk_8_16_1,qr_8_16_0,qr_8_16_0
	QROUTE   qt_8_8_2,8,8,qk_8_8_2,qf_8_8_2,qr_8_8_1
	QROUTE   qt_8_16_2,8,16,qk_8_16_2,qf_8_16_2,qr_8_16_1
	QROUTE   qt_8_8_5,8,8,none,qs_8_8,qb_8_8
	QROUTE   qt_8_16_5,8,16,none,qs_8_16,qb_8_16

QTW	MACRO                                     ; for the kinds 1 to 5
	dc.w     \1-qt_base,\2-qt_base,\3-qt_base,\4-qt_base,\5-qt_base
	ENDM
qt_ways:                                          ; planes, lines, kind
	QTW      qt_2_8_1,qt_2_8_2,qt_2_8_3,qt_2_8_4,qt_2_8_5
	QTW      qt_2_16_1,qt_2_16_2,qt_2_16_3,qt_2_16_4,qt_2_16_5
	QTW      qt_4_8_1,qt_4_8_2,qt_4_8_3,qt_4_8_4,qt_4_8_5
	QTW      qt_4_16_1,qt_4_16_2,qt_4_16_3,qt_4_16_4,qt_4_16_5
	QTW      qt_8_8_1,qt_8_8_2,qt_8_8_5,qt_8_8_5,qt_8_8_5
	QTW      qt_8_16_1,qt_8_16_2,qt_8_16_5,qt_8_16_5,qt_8_16_5

; What is this workstation set to, and which way is the one for it?
qt_look:
	lea      qt_direct(pc),a5
	tst.w    tr_on                            ; no fast RAM, and two, four or eight planes (deep.s)
	beq      qt_set
	move.w   t_plain(a6),d5
	bne.s    qt_known
	bsr      t3_look_at                       ; text030.s
qt_known:
	cmpi.w   #8,d5                            ; 8 or 16 lines: plain text in one of these two fonts
	blt      qt_set
	tst.w    t_effects(a6)
	bne      qt_set
	lea      color_map_tab,a4                 ; the colour: a bit for each plane
	move.w   t_color(a6),d0
	moveq    #0,d1
	move.b   0(a4,d0.w),d1
	move.w   r_planes(a6),d4                  ; 1, 3, 7
	moveq    #2,d0
	lsl.w    d4,d0
	subq.w   #1,d0                            ; d0 all of them: black
	and.w    d0,d1
	move.w   d1,t_q_bits(a6)
	move.w   blt_start,t_q_start(a6)
	moveq    #3,d2
	and.w    d1,d2
	move.l   qt_colours(pc,d2.w*4),t_q_c1(a6)
	moveq    #12,d2
	and.w    d1,d2
	move.l   qt_colours(pc,d2.w),t_q_c2(a6)
	moveq    #5,d3                            ; d3 kind
	move.w   wr_mode(a6),d2
	cmpi.w   #1,d2
	bhi.s    qt_ops
	moveq    #1,d3
	add.w    d2,d3
	cmp.w    d0,d1
	beq.s    qt_ops
	addq.w   #2,d3
qt_ops:
	btst     #0,blitter+1                     ; without the blitter: only black, with eight planes
	bne.s    qt_blitter
	cmpi.w   #7,d4
	bne      qt_set
	cmpi.w   #2,d3
	bhi      qt_set
qt_blitter:
	lea      hw_exp_ops,a4                    ; as hwt_colour (blit.s)
	andi.w   #3,d2
	lea      0(a4,d2.w*4),a4
	moveq    #2,d1
	cmpi.w   #3,d2
	bne.s    qt_mode
	moveq    #1,d1                            ; reverse transparent: what is round the letters
qt_mode:
	move.w   d5,d2
	swap     d2
	move.w   #$0200,d2                        ; from the source, no pattern
	move.l   d2,d0
	move.b   (a4),d2
	move.b   0(a4,d1.w),d0
	move.l   d0,t_q_op1(a6)
	move.l   d2,t_q_op0(a6)
	subq.w   #1,d4                            ; 0, 2, 6
	cmpi.w   #6,d4
	bne.s    qt_planes
	moveq    #4,d4                            ; 0, 2, 4
qt_planes:
	cmpi.w   #8,d5
	beq.s    qt_lines
	addq.w   #1,d4
qt_lines:
	mulu.w   #5,d4
	add.w    d3,d4
	move.w   qt_ways-2(pc,d4.w*2),d0
	lea      qt_base(pc,d0.w),a5
qt_set:
	move.l   a5,d0
	sub.l    #qt_base,d0
	move.w   d0,t_route(a6)
	movea.l  (sp),a0
	movea.l  (a0),a1
	jmp      (a5)
	CNOP     0,4
qt_colours:	dc.l     0,$ffff0000,$0000ffff,$ffffffff

; Something has changed for all of them: every way is to be looked at again (Blitmode in evdi.s). All registers kept
qt_forget:
	movem.l  d0-d1/a0-a1,-(sp)
	lea      wk_tab0,a0
	move.w   #MAX_HANDLES,d0
qt_forget_loop:
	move.l   (a0)+,d1
	beq.s    qt_forget_next
	movea.l  d1,a1
	clr.w    t_route(a1)
qt_forget_next:
	dbra     d0,qt_forget_loop
	movem.l  (sp)+,d0-d1/a0-a1
	rts

	mc68000
