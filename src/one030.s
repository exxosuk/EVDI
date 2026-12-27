; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; one030.s - one to three letters of the 8x8 and 8x16 system fonts straight to a screen with two or four planes, and with eight in black, transparent. For a 68030 without fast RAM: the Falcon. Part of EVDI.
; New code, 26 December 2026. From text030.s (t3_width), when the string has turned out to be plain text inside the clipping area. For so few letters the text buffer, and the loops that
; go from it to the screen, cost more than they give: here a line of the letters is moved to its place in one long, two words of the screen, and goes there with what is around it.
; Three letters only when they fit into two words of the screen.
;   d0/d1 x/y   d2 width in pixels   d3/d4 kept   d5 lines   d6 letters - 1   a0 letters   a2 &intin   a6 workstation
; Back at t3_many with all of them as they were, when it is not for here. In any of the first sixteen colours, replace and transparent, light and underlined too.

	mc68020

t3_few:
	tst.w    tr_on                            ; no fast RAM, two planes or more (deep.s)
	beq      t3_many
	cmpi.w   #1,wr_mode(a6)
	bhi      t3_many
	cmpi.w   #3,r_planes(a6)
	bls.s    of_planes_ok
	tst.w    wr_mode(a6)                      ; eight planes: only transparent and black, with the rest the loops of text030.s are as quick
	beq      t3_many
	cmpi.w   #BLACK,t_color(a6)
	bne      t3_many
of_planes_ok:
	moveq    #1,d7
	add.w    d6,d7
	lsl.w    #3,d7
	cmp.w    d7,d2                            ; cut at the right?
	bne      t3_many
	moveq    #T_BOLD|T_ITALICS,d7
	and.w    t_effects(a6),d7
	bne      t3_many
	cmpi.w   #255,(a2)
	bhi      t3_many
	movea.w  (a2),a4
	lea      0(a0,a4.w*8),a4                  ; a4 the left letter
	tst.w    d6
	beq.s    of_letters
	cmpi.w   #255,2(a2)
	bhi      t3_many
	movea.w  2(a2),a5
	lea      0(a0,a5.w*8),a5                  ; a5 the second one
	cmpi.w   #1,d6
	beq.s    of_letters
	moveq    #15,d7
	and.w    d0,d7
	cmpi.w   #8,d7
	bhi      t3_many
	cmpi.w   #255,4(a2)
	bhi      t3_many
	movea.w  4(a2),a2
	lea      0(a0,a2.w*8),a0                  ; a0 the third one
of_letters:
	; the place
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d3
	movea.w  d3,a3
	mulu.w   d3,d1
	adda.l   d1,a1
	moveq    #15,d1
	and.w    d0,d1                            ; d1 first pixel in the column
	sub.w    d1,d0
	lsr.w    #2,d0
	moveq    #0,d3                            ; d3 which loop
	cmpi.w   #3,r_planes(a6)
	bcs.s    of_planes
	add.w    d0,d0
	moveq    #18,d3
	cmpi.w   #3,r_planes(a6)
	beq.s    of_planes
	add.w    d0,d0
	moveq    #24,d3                           ; (12 more for transparent and black)
of_planes:
	adda.w   d0,a1                            ; a1 the first column
	move.w   d5,-(sp)                         ; lines to do
	tst.w    wr_mode(a6)
	beq.s    of_mode
	addq.w   #6,d3
	cmpi.w   #BLACK,t_color(a6)
	bne.s    of_mode
	addq.w   #6,d3
of_mode:
	add.w    d6,d3
	add.w    d6,d3
	; one column or two: how far to the left, and what stays as it is
	moveq    #0,d6
	bset     d2,d6
	subq.l   #1,d6                            ; $ff, $ffff or $ffffff
	add.w    d1,d2                            ; where it ends
	neg.w    d2
	addi.w   #16,d2
	bpl.s    of_one
	addi.w   #16,d2                           ; d2 shift for a long
	addq.w   #1,d3
	lsl.l    d2,d6
	not.l    d6
	move.l   d6,d1
	swap     d6
	move.w   d6,d0
	swap     d6
	move.w   d0,d6                            ; d6 first column, twice
	move.w   d1,d0
	swap     d1
	move.w   d0,d1
	movea.l  d1,a2                            ; a2 the second one
	bra.s    of_colour
of_one:
	lsl.w    d2,d6                            ; (for a word)
	not.w    d6
	move.w   d6,d0
	swap     d6
	move.w   d0,d6
of_colour:
	move.w   of_loops(pc,d3.w*2),d7
	move.w   t_color(a6),d0
	moveq    #15,d1
	and.b    (color_map_tab,d0.w),d1
	moveq    #3,d0
	and.w    d1,d0
	lsr.w    #2,d1
	move.l   of_colours(pc,d0.w*4),d5         ; d5 the colour's bits for the first two planes
	move.l   of_colours(pc,d1.w*4),d3         ; d3 and for the other two
	jmp      of_loops(pc,d7.w)
	CNOP     0,4
of_colours:	dc.l     0,$ffff0000,$0000ffff,$ffffffff
of_loops:                                         ; planes, mode (replace, transparent, transparent and black), letters, columns
	dc.w     of_2r11-of_loops,of_2r12-of_loops,of_2r21-of_loops,of_2r22-of_loops,0,of_2r32-of_loops
	dc.w     of_2t11-of_loops,of_2t12-of_loops,of_2t21-of_loops,of_2t22-of_loops,0,of_2t32-of_loops
	dc.w     of_2b11-of_loops,of_2b12-of_loops,of_2b21-of_loops,of_2b22-of_loops,0,of_2b32-of_loops
	dc.w     of_4r11-of_loops,of_4r12-of_loops,of_4r21-of_loops,of_4r22-of_loops,0,of_4r32-of_loops
	dc.w     of_4t11-of_loops,of_4t12-of_loops,of_4t21-of_loops,of_4t22-of_loops,0,of_4t32-of_loops
	dc.w     of_4b11-of_loops,of_4b12-of_loops,of_4b21-of_loops,of_4b22-of_loops,0,of_4b32-of_loops
	dc.w     of_8b11-of_loops,of_8b12-of_loops,of_8b21-of_loops,of_8b22-of_loops,0,of_8b32-of_loops

; one column: \1 its letters twice   \2 0 what stays is in d6, 1 in a2   \3 planes   \4 1 transparent, 2 transparent and black     d0/d7 are used
OFPUT	MACRO
	IFEQ     \4-2
	IFGE     \3-4
	tst.l    \1                               ; nothing in this line?
	bne.s    .put\@
	IFEQ     \3-4
	addq.l   #8,a1
	ELSE
	lea      \3*2(a1),a1
	ENDC
	bra.s    .done\@
.put\@:
	ENDC
	REPT     \3/2
	or.l     \1,(a1)+
	ENDR
.done\@:
	ELSE
	IFEQ     \4
	IFEQ     \3-2
	and.l    d5,\1
	OFKEEP   \2
	or.l     \1,d0
	move.l   d0,(a1)+
	ELSE
	move.l   \1,d7
	and.l    d5,d7
	OFKEEP   \2
	or.l     d7,d0
	and.l    d3,\1
	move.l   d0,(a1)+
	OFKEEP   \2
	or.l     \1,d0
	move.l   d0,(a1)+
	ENDC
	ELSE
	move.l   \1,d0
	not.l    d0
	IFEQ     \3-2
	and.l    (a1),d0
	and.l    d5,\1
	or.l     \1,d0
	move.l   d0,(a1)+
	ELSE
	move.l   d0,d7
	and.l    (a1),d0
	move.l   d0,-(sp)
	move.l   \1,d0
	and.l    d5,d0
	or.l     (sp)+,d0
	move.l   d0,(a1)+
	and.l    (a1),d7
	and.l    d3,\1
	or.l     \1,d7
	move.l   d7,(a1)+
	ENDC
	ENDC
	ENDC
	ENDM
OFKEEP	MACRO
	IFEQ     \1
	move.l   (a1),d0
	and.l    d6,d0
	ELSE
	move.l   a2,d0
	and.l    (a1),d0
	ENDC
	ENDM
; \1 name   \2 planes   \3 mode   \4 letters   \5 columns     d2.high counts the lines
OFLOOP	MACRO
	CNOP     0,16
\1:
	suba.w   #\2*2*\5,a3
\1_half:
	swap     d2
	move.w   #7,d2
	swap     d2
\1_line:
	moveq    #0,d1
	move.b   (a4)+,d1
	IFGE     \4-2
	lsl.w    #8,d1
	move.b   (a5)+,d1
	IFEQ     \4-3
	lsl.l    #8,d1
	move.b   (a0)+,d1
	ENDC
	ENDC
	IFEQ     \5-1
	lsl.w    d2,d1
	move.w   d1,d4
	swap     d1
	move.w   d4,d1
	OFPUT    d1,0,\2,\3
	ELSE
	lsl.l    d2,d1
	move.l   d1,d4
	swap     d4
	move.w   d1,d0
	move.w   d4,d1
	move.w   d0,d4
	OFPUT    d1,0,\2,\3
	OFPUT    d4,1,\2,\3
	ENDC
	adda.w   a3,a1
	subi.l   #$10000,d2
	bpl      \1_line
	subq.w   #8,(sp)
	beq      of_done
	lea      2048-8(a4),a4                    ; the lower halves of the 8x16 font
	IFGE     \4-2
	lea      2048-8(a5),a5
	ENDC
	IFEQ     \4-3
	lea      2048-8(a0),a0
	ENDC
	bra      \1_half
	ENDM
of_done:
	addq.l   #2,sp
	rts

	OFLOOP   of_2r11,2,0,1,1
	OFLOOP   of_2r12,2,0,1,2
	OFLOOP   of_2r21,2,0,2,1
	OFLOOP   of_2r22,2,0,2,2
	OFLOOP   of_2r32,2,0,3,2
	OFLOOP   of_2t11,2,1,1,1
	OFLOOP   of_2t12,2,1,1,2
	OFLOOP   of_2t21,2,1,2,1
	OFLOOP   of_2t22,2,1,2,2
	OFLOOP   of_2t32,2,1,3,2
	OFLOOP   of_2b11,2,2,1,1
	OFLOOP   of_2b12,2,2,1,2
	OFLOOP   of_2b21,2,2,2,1
	OFLOOP   of_2b22,2,2,2,2
	OFLOOP   of_2b32,2,2,3,2
	OFLOOP   of_4r11,4,0,1,1
	OFLOOP   of_4r12,4,0,1,2
	OFLOOP   of_4r21,4,0,2,1
	OFLOOP   of_4r22,4,0,2,2
	OFLOOP   of_4r32,4,0,3,2
	OFLOOP   of_4t11,4,1,1,1
	OFLOOP   of_4t12,4,1,1,2
	OFLOOP   of_4t21,4,1,2,1
	OFLOOP   of_4t22,4,1,2,2
	OFLOOP   of_4t32,4,1,3,2
	OFLOOP   of_4b11,4,2,1,1
	OFLOOP   of_4b12,4,2,1,2
	OFLOOP   of_4b21,4,2,2,1
	OFLOOP   of_4b22,4,2,2,2
	OFLOOP   of_4b32,4,2,3,2
	OFLOOP   of_8b11,8,2,1,1
	OFLOOP   of_8b12,8,2,1,2
	OFLOOP   of_8b21,8,2,2,1
	OFLOOP   of_8b22,8,2,2,2
	OFLOOP   of_8b32,8,2,3,2

	mc68000
