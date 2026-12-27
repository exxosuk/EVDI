; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; qline030.s - v_pline with two points for the Falcon: thin level and upright lines, what frames and the AES's growing boxes are made of. Part of EVDI. New code, 27 December 2026.
; As qbox030.s: which routine it is depends on the writing mode and the direction only (tl_table, set by bt_setup), and there is nothing between the call and the line that does
; not have to be looked at. Screens with two, four and eight planes, no fast RAM. Level: replace, transparent with an unbroken line, exclusive or. Upright: the same, but
; replace only unbroken. Everything else goes to v_pline (output.s).

	mc68020

ql_regs	REG	d1-d7

	CNOP     0,16
tq_6:	TTOUT    0,0
	cmpi.w   #2,v_nptsin(a1)
	bne.s    tl_old
	movep.w  l_start+1(a6),d0                 ; ends of its own, a wide line, bezier curves?
	add.w    l_width(a6),d0
	add.w    v_nintin(a1),d0
	subq.w   #1,d0
	bne.s    tl_old
	movea.l  pb_ptsin(a0),a1
	move.l   (a1),d0                          ; level or upright?
	sub.w    6(a1),d0
	beq.s    tl_level
	swap     d0
	sub.w    4(a1),d0
	bne.s    tl_old
	tst.w    bitmap_width(a6)
	bne.s    tl_old
	movem.l  ql_regs,-(sp)
	move.w   wr_mode(a6),d7
	movem.w  (a1),d0-d3
	move.w   tl_table+2(pc,d7.w*4),d7
	jmp      tl_base(pc,d7.w)
tl_level:
	tst.w    bitmap_width(a6)
	bne.s    tl_old
	movem.l  ql_regs,-(sp)
	move.w   wr_mode(a6),d7
	movem.w  (a1),d0-d3
	move.w   tl_table(pc,d7.w*4),d7
	jmp      tl_base(pc,d7.w)
tl_table:                                         ; mode (0 to 3): level, upright
	dcb.w    4*2,0
tl_base:
tl_other:
	movem.l  (sp)+,ql_regs
	movea.l  d1,a0
tl_old:	jsr      v_pline
	TTEND
tl_exit:
	movem.l  (sp)+,ql_regs
	TTEND

QLCOL	MACRO                                     ; the line's colour, two planes in a long: \1 planes   \2 registers   d0 is used
	move.w   l_color(a6),d0
	IFEQ     \1-2
	move.l   (bt_colours,d0.w*4),\2
	ENDC
	IFEQ     \1-4
	movem.l  (bt_colours,d0.w*8),\2
	ENDC
	IFEQ     \1-8
	lsl.w    #4,d0
	movem.l  (bt_colours,d0.w),\2
	ENDC
	ENDM

; QLLEV: level.   \1 name   \2 planes   \3 1 exclusive or.   \1t: transparent, an unbroken line is the same as in replace mode
; d0/d2 the ends   d1 line   Then:  d4 what is drawn in the first column, d6 in the last one   d7 the line's pattern, twice
QLLEV	MACRO
	CNOP     0,4
\1_no:	movem.l  (sp)+,ql_regs
	TTEND
	IFEQ     \3
	CNOP     0,4
\1t:	move.w   l_style(a6),d7
	cmpi.w   #$ffff,l_styles(a6,d7.w*2)
	bne      tl_other
	ENDC
	CNOP     0,4
\1:	cmp.w    d0,d2
	bge.s    \1_a
	exg      d0,d2
\1_a:	movem.w  clip_xmin(a6),d3-d6              ; left, top, right, bottom
	cmp.w    d4,d1
	blt.s    \1_no
	cmp.w    d6,d1
	bgt.s    \1_no
	cmp.w    d3,d0
	bge.s    \1_b
	move.w   d3,d0
\1_b:	cmp.w    d5,d2
	ble.s    \1_c
	move.w   d5,d2
\1_c:	cmp.w    d0,d2
	blt.s    \1_no
	movea.l  v_bas_ad.w,a1
	moveq    #15,d3
	mulu.w   BYTES_LIN.w,d1
	and.w    d0,d3
	sub.w    d3,d0
	adda.l   d1,a1
	sub.w    d0,d2                            ; d2 the last pixel, from the first column on
	QCOLUMN  d0,\2
	adda.w   d0,a1
	move.w   l_style(a6),d7
	move.w   l_styles(a6,d7.w*2),d7
	moveq    #-1,d4
	lsr.w    d3,d4
	moveq    #15,d5
	and.w    d2,d5
	QBTWICE  d7,d0
	moveq    #1,d6
	ror.w    #1,d6
	asr.w    d5,d6
	lsr.w    #4,d2
	bne.s    \1_wide
; in one column
	and.w    d6,d4
	QBTWICE  d4,d0
	IFEQ     \3
	not.l    d4
	IFEQ     \2-2
	QLCOL    2,d1
	and.l    d7,d1
	QBEDGE   d1,d4
	ENDC
	IFEQ     \2-4
	QLCOL    4,d1-d2
	and.l    d7,d1
	and.l    d7,d2
	QBEDGE   d1,d4
	QBEDGE   d2,d4
	ENDC
	IFEQ     \2-8
	QLCOL    8,d1-d3/d5
	and.l    d7,d1
	and.l    d7,d2
	and.l    d7,d3
	and.l    d7,d5
	QBEDGE   d1,d4
	QBEDGE   d2,d4
	QBEDGE   d3,d4
	QBEDGE   d5,d4
	ENDC
	ELSE
	and.l    d7,d4
	REPT     \2/2
	eor.l    d4,(a1)+
	ENDR
	ENDC
	movem.l  (sp)+,ql_regs
	TTEND
\1_wide:
	QBTWICE  d4,d0
	QBTWICE  d6,d0
	IFEQ     \3
	not.l    d4
	not.l    d6
	IFEQ     \2-2
	QLCOL    2,d1
	and.l    d7,d1
	QBEDGE   d1,d4
	ENDC
	IFEQ     \2-4
	QLCOL    4,d1/d3
	and.l    d7,d1
	and.l    d7,d3
	QBEDGE   d1,d4
	QBEDGE   d3,d4
	ENDC
	IFEQ     \2-8
	movea.l  d7,a0
	QLCOL    8,d1/d3/d5/d7
	exg      d7,a0
	and.l    d7,d1
	and.l    d7,d3
	and.l    d7,d5
	move.l   a0,d0
	and.l    d0,d7
	QBEDGE   d1,d4
	QBEDGE   d3,d4
	QBEDGE   d5,d4
	QBEDGE   d7,d4
	ENDC
	subq.w   #2,d2
	bmi.s    \1_last
\1_m:	move.l   d1,(a1)+
	IFGE     \2-4
	move.l   d3,(a1)+
	ENDC
	IFGE     \2-8
	move.l   d5,(a1)+
	move.l   d7,(a1)+
	ENDC
	dbra     d2,\1_m
\1_last:
	QBEDGE   d1,d6
	IFGE     \2-4
	QBEDGE   d3,d6
	ENDC
	IFGE     \2-8
	QBEDGE   d5,d6
	QBEDGE   d7,d6
	ENDC
	ELSE
	and.l    d7,d4
	and.l    d7,d6
	REPT     \2/2
	eor.l    d4,(a1)+
	ENDR
	subq.w   #2,d2
	bmi.s    \1_last
\1_m:
	REPT     \2/2
	eor.l    d7,(a1)+
	ENDR
	dbra     d2,\1_m
\1_last:
	REPT     \2/2
	eor.l    d6,(a1)+
	ENDR
	ENDC
	movem.l  (sp)+,ql_regs
	TTEND
	ENDM

; QLUP: upright.   \1 name   \2 planes   \3 1 exclusive or   (0: replace or transparent, unbroken lines only)
; d0 column   d1/d3 the ends   Then:  a0 bytes in a line   d3 lines - 1   d4 the pixel, twice   d7 the line's pattern, its first pixel at the top bit
QLUP	MACRO
	CNOP     0,4
\1_no:	movem.l  (sp)+,ql_regs
	TTEND
	CNOP     0,4
\1:	move.w   l_style(a6),d7
	move.w   l_styles(a6,d7.w*2),d7
	IFEQ     \3
	cmpi.w   #$ffff,d7
	bne      tl_other
	ELSE
	moveq    #0,d2                            ; from the bottom to the top?
	ENDC
	cmp.w    d1,d3
	bge.s    \1_a
	exg      d1,d3
	IFNE     \3
	moveq    #15,d2
	ENDC
\1_a:	movem.w  clip_xmin(a6),d4/d5/d6/a1        ; left, top, right, bottom
	cmp.w    d4,d0
	blt.s    \1_no
	cmp.w    d6,d0
	bgt.s    \1_no
	cmp.w    d5,d1
	bge.s    \1_b
	move.w   d5,d1
\1_b:	cmp.w    a1,d3
	ble.s    \1_c
	move.w   a1,d3
\1_c:	sub.w    d1,d3                            ; d3 lines - 1
	blt.s    \1_no
	IFNE     \3
	and.w    d3,d2                            ; then the pattern starts at the other end
	ror.w    d2,d7
	ENDC
	movea.l  v_bas_ad.w,a1
	movea.w  BYTES_LIN.w,a0
	moveq    #15,d5
	and.w    d0,d5
	move.w   a0,d6
	sub.w    d5,d0
	mulu.w   d6,d1
	QCOLUMN  d0,\2
	adda.l   d1,a1
	adda.w   d0,a1
	move.l   #$80008000,d4
	lsr.l    d5,d4                            ; d4 the pixel, twice (nothing reaches from the upper half into the lower one but this one bit)
	IFEQ     \3
	QLUPSET  \2
	ELSE
	cmpi.w   #$aaaa,d7
	beq.s    \1_two
	cmpi.w   #$5555,d7
	beq.s    \1_two2
\1_x:	add.w    d7,d7
	bcc.s    \1_n
	addq.w   #1,d7
	REPT     \2/2
	eor.l    d4,(a1)+
	ENDR
	lea      -2*\2(a1),a1
\1_n:	adda.l   a0,a1
	dbra     d3,\1_x
	bra.s    \1_end
\1_two2:
	adda.l   a0,a1                            ; every other line, from the second one on
	subq.w   #1,d3
	bmi.s    \1_end
\1_two:
	adda.l   a0,a0
	lea      -2*\2(a0),a0
	lsr.w    #1,d3
\1_t:
	REPT     \2/2
	eor.l    d4,(a1)+
	ENDR
	adda.l   a0,a1
	dbra     d3,\1_t
	ENDC
\1_end:	movem.l  (sp)+,ql_regs
	TTEND
	ENDM
; an unbroken line: d4 the pixel, twice
QLUPSET	MACRO                                     ; \1 planes
	IFEQ     \1-2
	QLCOL    2,d1
	and.l    d4,d1
	cmp.l    d1,d4                            ; black?
	bne.s    .col\@
.b\@:	or.l     d4,(a1)
	adda.l   a0,a1
	dbra     d3,.b\@
	bra.s    .done\@
.col\@:	not.l    d4
.c\@:	move.l   (a1),d0
	and.l    d4,d0
	or.l     d1,d0
	move.l   d0,(a1)
	adda.l   a0,a1
	dbra     d3,.c\@
.done\@:
	ENDC
	IFEQ     \1-4
	QLCOL    4,d1-d2
	subq.l   #4,a0
	and.l    d4,d1
	and.l    d4,d2
	cmp.l    d1,d4                            ; black?
	bne.s    .col\@
	cmp.l    d2,d4
	bne.s    .col\@
.b\@:	or.l     d4,(a1)+
	or.l     d4,(a1)
	adda.l   a0,a1
	dbra     d3,.b\@
	bra.s    .done\@
.col\@:	not.l    d4
.c\@:	QBKEEP   d1,d4
	move.l   (a1),d0
	and.l    d4,d0
	or.l     d2,d0
	move.l   d0,(a1)
	adda.l   a0,a1
	dbra     d3,.c\@
.done\@:
	ENDC
	IFEQ     \1-8
	lea      -12(a0),a0
	cmpi.w   #BLACK,l_color(a6)
	bne.s    .col\@
.b\@:	or.l     d4,(a1)+
	or.l     d4,(a1)+
	or.l     d4,(a1)+
	or.l     d4,(a1)
	adda.l   a0,a1
	dbra     d3,.b\@
	bra.s    .done\@
.col\@:
	QLCOL    8,d1-d2/d5-d6
	and.l    d4,d1
	and.l    d4,d2
	and.l    d4,d5
	and.l    d4,d6
	not.l    d4
.c\@:	QBKEEP   d1,d4
	QBKEEP   d2,d4
	QBKEEP   d5,d4
	move.l   (a1),d0
	and.l    d4,d0
	or.l     d6,d0
	move.l   d0,(a1)
	adda.l   a0,a1
	dbra     d3,.c\@
.done\@:
	ENDC
	ENDM

	QLLEV    tl_2l,2,0
	QLLEV    tl_2lx,2,1
	QLUP     tl_2u,2,0
	QLUP     tl_2ux,2,1
	QLLEV    tl_4l,4,0
	QLLEV    tl_4lx,4,1
	QLUP     tl_4u,4,0
	QLUP     tl_4ux,4,1
	QLLEV    tl_8l,8,0
	QLLEV    tl_8lx,8,1
	QLUP     tl_8u,8,0
	QLUP     tl_8ux,8,1

TLW	MACRO                                     ; for the four modes: level, upright
	dc.w     \1l-tl_base,\1u-tl_base,\1lt-tl_base,\1u-tl_base,\1lx-tl_base,\1ux-tl_base,0,0
	ENDM
tl_ways:
	TLW      tl_2
	TLW      tl_4
	TLW      tl_8

; tl_setup - tl_table for the screen as it is now. From bt_setup (qbox030.s).   d0 0, 1, 2 for two, four, eight planes; -1 for any other screen.   a0/a1 are used
tl_setup:
	lea      tl_table(pc),a1
	clr.l    (a1)+
	clr.l    (a1)+
	clr.l    (a1)+
	clr.l    (a1)
	tst.w    d0
	bmi.s    tl_s_exit
	lea      tl_ways(pc),a0
	lsl.w    #4,d0
	adda.w   d0,a0
	lea      tl_table(pc),a1
	move.l   (a0)+,(a1)+
	move.l   (a0)+,(a1)+
	move.l   (a0)+,(a1)+
	move.l   (a0),(a1)
tl_s_exit:
	rts

	mc68000
