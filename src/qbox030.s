; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; qbox030.s - vr_recfl for the Falcon: filled boxes with little to ask before the first line. Part of EVDI. New code, 27 December 2026.
; Which routine it is depends on the writing mode and the kind of filling only: bt_table has it for each of them, for the screen as it is now (bt_setup, from deep_setup), and
; bt_colours has every colour as it goes to the screen, two planes in a long. So nothing has to be kept for a workstation, and nothing can be out of date.
; Screens with two, four and eight planes, no fast RAM: one colour, a pattern in replace mode, and exclusive or in one colour, up to BT_WIDE columns of 16 pixels; wider ones go
; the way they went before, there the memory is the limit. True colour: only the way in is new, the loops are the ones of true030.s.

	mc68020

	CNOP     0,16
tq_114:	TTOUT    0,0
	movem.l  qt_regs,-(sp)
	tst.w    bitmap_width(a6)                 ; a bitmap in memory
	bne.s    bt_old
	move.w   wr_mode(a6),d0
	lsl.w    #3,d0
	add.w    f_interior(a6),d0
	move.w   bt_table(pc,d0.w*2),d0
	jmp      bt_base(pc,d0.w)
bt_table:                                         ; mode (0 to 3) * 8 + interior (0 to 4)
	dcb.w    4*8,bt_old-bt_base
bt_base:
bt_old:	movea.l  (sp),a0                          ; d1: the parameter block
	movea.l  pb_ptsin(a0),a0
	movem.w  (a0),d0-d3
	jsr      fbox_noreg
bt_exit:
	movem.l  (sp)+,qt_regs
	TTEND

; QBHEAD: the corners, inside of the clipping rectangle -> d0/d1 left/top   d2/d3 right/bottom   (longs)   \1 name
QBHEAD	MACRO
	movea.l  pb_ptsin(a0),a0
	movem.w  (a0),d0-d3
	movem.w  clip_xmin(a6),d4-d7              ; left, top, right, bottom
	cmp.l    d0,d2
	blt.s    \1_sx
\1_a:	cmp.l    d1,d3
	blt.s    \1_sy
\1_b:	cmp.l    d4,d0
	blt.s    \1_cl
\1_c:	cmp.l    d5,d1
	blt.s    \1_ct
\1_d:	cmp.l    d6,d2
	bgt.s    \1_cr
\1_e:	cmp.l    d7,d3
	bgt.s    \1_cb
	bra.s    \1_f
\1_sx:	exg      d0,d2
	bra.s    \1_a
\1_sy:	exg      d1,d3
	bra.s    \1_b
\1_cl:	move.l   d4,d0
	cmp.l    d0,d2
	bge.s    \1_c
	bra.s    \1_no
\1_ct:	move.l   d5,d1
	cmp.l    d1,d3
	bge.s    \1_d
	bra.s    \1_no
\1_cr:	move.l   d6,d2
	cmp.l    d0,d2
	bge.s    \1_e
	bra.s    \1_no
\1_cb:	move.l   d7,d3
	cmp.l    d1,d3
	bge.s    \1_f
\1_no:	bra      bt_exit
\1_f:
	ENDM

; QBOX: \1 name   \2 planes   \3 kind: 1 one colour, 2 pattern (with eight planes only black), 3 exclusive or, 4 colour 0
; In the loops:  a1 screen   a5 from line to line   d3 lines - 1 (with eight planes in one colour in the upper half of d6)   a0/a3 pattern and its end
;   one column:   d5 what stays, twice   d1/d2/d4/d7 the colour for two planes each, where the box is
;   more of them: d4/d5 what stays in the first and in the last one, twice   d1/d2/d7/d3 the colour   a2 columns between them - 1   a4 the colour's second long with a pattern
QBEDGE	MACRO                                     ; \1 colour, what stays is in \2   d0 is used
	move.l   (a1),d0
	eor.l    \1,d0
	and.l    \2,d0
	eor.l    \1,d0
	move.l   d0,(a1)+
	ENDM
QBKEEP	MACRO                                     ; \1 colour where the box is, \2 what stays
	move.l   (a1),d0
	and.l    \2,d0
	or.l     \1,d0
	move.l   d0,(a1)+
	ENDM
QBTWICE	MACRO                                     ; a word twice, \2 is used
	move.w   \1,\2
	swap     \1
	move.w   \2,\1
	ENDM
QBNEXT	MACRO                                     ; the next line of the pattern -> d1 (and d2), in its colour   \1 planes
	move.w   (a0)+,d1
	cmpa.l   a3,a0
	bne.s    .in\@
	lea      -32(a0),a0
.in\@:	QBTWICE  d1,d0
	IFEQ     \1-2
	and.l    d7,d1
	ENDC
	IFEQ     \1-4
	move.l   a4,d2
	and.l    d1,d2
	and.l    d7,d1
	ENDC
	ENDM
QBCOL	MACRO                                     ; the colour, two planes in a long: \1 planes   \2 registers   d0 is used
	move.w   f_color(a6),d0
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
QBOX	MACRO
	CNOP     0,4
\1:	QBHEAD   \1
	moveq    #-16,d4
	and.w    d0,d4
	move.w   d2,d5
	sub.w    d4,d5                            ; d5 the last pixel, from the first column on
	cmpi.w   #BT_WIDE*16-1,d5
	bhi      bt_old
	IFEQ     (\2-8)*4+(\3-2)
	cmpi.w   #BLACK,f_color(a6)
	bne      bt_old
	ENDC
	sub.w    d1,d3                            ; d3 lines - 1
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d7
	sub.w    d4,d0                            ; d0 the first one
	IFEQ     \3-2
	moveq    #15,d6
	and.w    d1,d6
	movea.l  f_pointer(a6),a0
	lea      32(a0),a3
	lea      0(a0,d6.w*2),a0                  ; a0 this line of the pattern
	ENDC
	mulu.w   d7,d1
	QCOLUMN  d4,\2
	adda.l   d1,a1
	movea.w  d7,a5
	adda.w   d4,a1                            ; a1 the first column
	moveq    #-1,d4
	lsr.w    d0,d4                            ; d4 pixels in the first column
	moveq    #15,d0
	and.w    d5,d0
	moveq    #1,d6
	ror.w    #1,d6                            ; $8000
	asr.w    d0,d6                            ; d6 in the last one
	lsr.w    #4,d5                            ; d5 columns - 1
	bne      \1_wide
; one column
	and.w    d4,d6
	QBTWICE  d6,d0
	IFEQ     \3-4
	not.l    d6
	suba.w   #2*\2,a5
\1_1:
	REPT     \2/2
	and.l    d6,(a1)+
	ENDR
	adda.l   a5,a1
	dbra     d3,\1_1
	bra      bt_exit
	ENDC
	IFEQ     \3-1
	move.l   d6,d5
	not.l    d5
	IFEQ     \2-2
	QBCOL    2,d1
	and.l    d6,d1
	ENDC
	IFEQ     \2-4
	QBCOL    4,d1-d2
	and.l    d6,d1
	and.l    d6,d2
	ENDC
	IFEQ     \2-8
	QBCOL    8,d1-d2/d4/d7
	and.l    d6,d1
	and.l    d6,d2
	and.l    d6,d4
	and.l    d6,d7
	ENDC
	suba.w   #2*\2,a5
\1_1:	QBKEEP   d1,d5
	IFGE     \2-4
	QBKEEP   d2,d5
	ENDC
	IFGE     \2-8
	QBKEEP   d4,d5
	QBKEEP   d7,d5
	ENDC
	adda.l   a5,a1
	dbra     d3,\1_1
	bra      bt_exit
	ENDC
	IFEQ     \3-2
	move.l   d6,d5
	not.l    d5
	IFEQ     \2-2
	QBCOL    2,d7
	ENDC
	IFEQ     \2-4
	QBCOL    4,d7/a4
	ENDC
	suba.w   #2*\2,a5
\1_1:	QBNEXT   \2
	QBEDGE   d1,d5
	IFEQ     \2-4
	QBEDGE   d2,d5
	ENDC
	IFEQ     \2-8
	QBEDGE   d1,d5
	QBEDGE   d1,d5
	QBEDGE   d1,d5
	ENDC
	adda.l   a5,a1
	dbra     d3,\1_1
	bra      bt_exit
	ENDC
	IFEQ     \3-3
	suba.w   #2*\2,a5
\1_1:
	REPT     \2/2
	eor.l    d6,(a1)+
	ENDR
	adda.l   a5,a1
	dbra     d3,\1_1
	bra      bt_exit
	ENDC
; more than one
\1_wide:
	move.w   d5,d0
	addq.w   #1,d0
	QBYTES   d0,\2
	suba.w   d0,a5                            ; a5 from the end of a line to the next one
	subq.w   #2,d5
	movea.w  d5,a2                            ; a2 columns in the middle - 1
	QBTWICE  d4,d0
	move.w   d6,d5
	QBTWICE  d5,d0
	IFNE     \3-3
	not.l    d4
	not.l    d5
	ENDC
	IFEQ     \3-1
	IFEQ     \2-2
	QBCOL    2,d1
	ENDC
	IFEQ     \2-4
	QBCOL    4,d1-d2
	ENDC
	IFEQ     \2-8
	move.w   d3,d6                            ; lines - 1
	swap     d6
	QBCOL    8,d1-d3/d7
	ENDC
\1_2:	QBEDGE   d1,d4
	IFGE     \2-4
	QBEDGE   d2,d4
	ENDC
	IFGE     \2-8
	QBEDGE   d3,d4
	QBEDGE   d7,d4
	ENDC
	move.w   a2,d6
	bmi.s    \1_r
\1_m:	move.l   d1,(a1)+
	IFEQ     \2-4
	move.l   d2,(a1)+
	ENDC
	IFEQ     \2-8
	move.l   d2,(a1)+
	move.l   d3,(a1)+
	move.l   d7,(a1)+
	ENDC
	dbra     d6,\1_m
\1_r:	QBEDGE   d1,d5
	IFGE     \2-4
	QBEDGE   d2,d5
	ENDC
	IFGE     \2-8
	QBEDGE   d3,d5
	QBEDGE   d7,d5
	ENDC
	adda.l   a5,a1
	IFEQ     \2-8
	subi.l   #$10000,d6
	bpl.s    \1_2
	ELSE
	dbra     d3,\1_2
	ENDC
	bra      bt_exit
	ENDC
	IFEQ     \3-2
	IFEQ     \2-2
	QBCOL    2,d7
	ENDC
	IFEQ     \2-4
	QBCOL    4,d7/a4
	ENDC
\1_2:	QBNEXT   \2
	QBEDGE   d1,d4
	IFEQ     \2-4
	QBEDGE   d2,d4
	ENDC
	IFEQ     \2-8
	QBEDGE   d1,d4
	QBEDGE   d1,d4
	QBEDGE   d1,d4
	ENDC
	move.w   a2,d6
	bmi.s    \1_r
\1_m:	move.l   d1,(a1)+
	IFEQ     \2-4
	move.l   d2,(a1)+
	ENDC
	IFEQ     \2-8
	move.l   d1,(a1)+
	move.l   d1,(a1)+
	move.l   d1,(a1)+
	ENDC
	dbra     d6,\1_m
\1_r:	QBEDGE   d1,d5
	IFEQ     \2-4
	QBEDGE   d2,d5
	ENDC
	IFEQ     \2-8
	QBEDGE   d1,d5
	QBEDGE   d1,d5
	QBEDGE   d1,d5
	ENDC
	adda.l   a5,a1
	dbra     d3,\1_2
	bra      bt_exit
	ENDC
	IFEQ     \3-4
	moveq    #0,d1
\1_2:
	REPT     \2/2
	and.l    d4,(a1)+
	ENDR
	move.w   a2,d6
	bmi.s    \1_r
\1_m:
	REPT     \2/2
	move.l   d1,(a1)+
	ENDR
	dbra     d6,\1_m
\1_r:
	REPT     \2/2
	and.l    d5,(a1)+
	ENDR
	adda.l   a5,a1
	dbra     d3,\1_2
	bra      bt_exit
	ENDC
	IFEQ     \3-3
\1_2:
	REPT     \2/2
	eor.l    d4,(a1)+
	ENDR
	move.w   a2,d6
	bmi.s    \1_r
\1_m:
	REPT     \2/2
	not.l    (a1)+
	ENDR
	dbra     d6,\1_m
\1_r:
	REPT     \2/2
	eor.l    d5,(a1)+
	ENDR
	adda.l   a5,a1
	dbra     d3,\1_2
	bra      bt_exit
	ENDC
	ENDM

BT_WIDE	EQU      8

	QBOX     bt_2_1,2,1
	QBOX     bt_2_2,2,2
	QBOX     bt_2_3,2,3
	QBOX     bt_2_4,2,4
	QBOX     bt_4_1,4,1
	QBOX     bt_4_2,4,2
	QBOX     bt_4_3,4,3
	QBOX     bt_4_4,4,4
	QBOX     bt_8_1,8,1
	QBOX     bt_8_2,8,2
	QBOX     bt_8_3,8,3
	QBOX     bt_8_4,8,4

; True colour: \1 name  \2 1 one colour, 2 a pattern, replace, 4 colour 0
QBTRUE	MACRO
	CNOP     0,4
\1:	QBHEAD   \1
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d5                   ; (the top of the clipping rectangle was in it: the upper half is 0)
	IFEQ     \2-4
	moveq    #0,d6
	ELSE
	move.w   f_color(a6),d6
	ENDC
	sub.w    d1,d3                            ; d3 lines - 1
	lea      TC_PAL(a6),a2
	sub.w    d0,d2
	IFNE     \2-2
	move.w   0(a2,d6.w*2),d6
	addq.w   #1,d2                            ; d2 pixels in a line
	mulu.w   d5,d1
	QBTWICE  d6,d7
	adda.l   d1,a1
	lea      0(a1,d0.w*2),a1
	jsr      tcf_one
	ELSE
	movea.l  f_pointer(a6),a4
	move.w   0(a2,d6.w*2),d6
	addq.w   #1,d2
	move.w   d1,d4                            ; d4 the top line
	mulu.w   d5,d1
	QBTWICE  d6,d7
	adda.l   d1,a1
	move.w   (a2),d7
	lea      0(a1,d0.w*2),a1
	QBTWICE  d7,d1
	jsr      tcf_pattern
	ENDC
	movem.l  (sp)+,qt_regs
	TTEND
	ENDM
	QBTRUE   bt_16_1,1
	QBTRUE   bt_16_2,2
	QBTRUE   bt_16_4,4

; bt_setup - bt_table and bt_colours for the screen as it is now. From deep_setup (deep.s), which clears the caches after it.   No register changed
; For the modes replace, transparent, exclusive or; hollow, one colour, pattern, hatches
BTW	MACRO
	dc.w     \1_4-bt_base,\1_1-bt_base,\1_2-bt_base,\1_2-bt_base   ; replace
	dc.w     bt_old-bt_base,\1_1-bt_base,bt_old-bt_base,bt_old-bt_base ; transparent
	ENDM
bt_ways:
	BTW      bt_2
	dc.w     bt_2_3-bt_base
	BTW      bt_4
	dc.w     bt_4_3-bt_base
	BTW      bt_8
	dc.w     bt_8_3-bt_base
	BTW      bt_16
	dc.w     bt_old-bt_base
bt_setup:
	movem.l  d0-d4/a0-a2,-(sp)
	lea      bt_table(pc),a0
	moveq    #4*8-1,d0
bt_s_old:
	move.w   #bt_old-bt_base,(a0)+
	dbra     d0,bt_s_old
	moveq    #-1,d0
	jsr      tl_setup                         ; qline030.s
	lea      tt_jump,a1                       ; and the ways as they are on any other screen
	move.w   #tt_6-tt_jump,2*6(a1)
	move.w   #tt_8-tt_jump,2*8(a1)
	move.w   #tt_114-tt_jump,2*114(a1)
	tst.w    cpu020
	beq      bt_s_exit
	move.w   (PLANES).w,d3
	lea      tt_jump,a2
	move.w   #tq_114-tt_jump,2*114(a2)
	lea      bt_ways+3*18(pc),a1
	cmpi.w   #16,d3
	beq.s    bt_s_put
	move.w   #tt_114-tt_jump,2*114(a2)
	tst.w    tr_on                            ; no fast RAM, and two, four or eight planes
	beq      bt_s_exit
	move.w   #tq_6-tt_jump,2*6(a2)
	move.w   #tq_8-tt_jump,2*8(a2)
	move.w   #tq_114-tt_jump,2*114(a2)
	move.w   d3,d0
	lsr.w    #2,d0                            ; 0, 1, 2
	move.w   d0,d1
	jsr      tl_setup
	move.w   d1,d0
	mulu.w   #18,d0
	lea      bt_ways(pc,d0.w),a1
bt_s_put:
	lea      bt_table(pc),a0
	move.l   (a1)+,(a0)
	move.l   (a1)+,4(a0)
	move.l   (a1)+,16(a0)
	move.l   (a1)+,20(a0)
	move.w   (a1),2*(2*8+1)(a0)
	cmpi.w   #16,d3
	beq.s    bt_s_exit
	lea      color_map_tab,a2                 ; every colour: a bit for each plane -> two planes in a long
	lea      bt_colours,a0
	move.w   #255,d2                          ; (all of them: a program may have changed the number of planes with a higher colour set)
	lsr.w    #1,d3                            ; d3 longs for each
bt_s_colour:
	moveq    #0,d1
	move.b   (a2)+,d1
	move.w   d3,d0
	bra.s    bt_s_longs
bt_s_long:
	moveq    #3,d4
	and.w    d1,d4
	move.l   bt_pairs(pc,d4.w*4),(a0)+
	lsr.w    #2,d1
bt_s_longs:
	dbra     d0,bt_s_long
	dbra     d2,bt_s_colour
bt_s_exit:
	movem.l  (sp)+,d0-d4/a0-a2
	rts
	CNOP     0,4
bt_pairs:	dc.l     0,$ffff0000,$0000ffff,$ffffffff
	BSS
	CNOP     0,16
bt_colours:	ds.l     256*4
	TEXT

	mc68000
