; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; icon030.s - vrt_cpyfm of small one-plane pictures from memory to the screen, for a 68020 or 68030: icons. Part of EVDI. New code, 26 December 2026.
; From icon_fast (blitfast.s). A line of the picture is read once and moved to its place, and every word of the screen that gets a pixel is changed in all planes at once; the
; others are left alone, and there are many of those in an icon. The blitter reads the picture again for every plane, and changes the empty words too.
;   a3 ptsin   a4/a5 the two MFDBs   a6 workstation with r_wmode and r_fgcol     Z set: done, all other registers used. Z clear: not for this; a3-a6 kept
; Only: transparent, up to 32 pixels wide and in two words of the picture, not further to the left in its word on the screen, all of it inside the clipping area, one, two,
; four or eight planes. A colour that is neither all planes nor none only with two and four.

	mc68020

ic_no:
	moveq    #1,d0
	rts
icon_030:
	cmpi.w   #1,r_wmode(a6)
	bne.s    ic_no
	tst.l    fd_addr(a5)                      ; to the screen?
	bne.s    ic_no
	cmpi.w   #1,fd_nplanes(a4)
	bne.s    ic_no
	tst.w    bitmap_width(a6)
	bne.s    ic_no
	movem.w  (a3),d0-d7
	sub.w    d0,d2                            ; d2 width - 1
	cmpi.w   #31,d2
	bhi.s    ic_no
	sub.w    d1,d3                            ; d3 height - 1
	bmi.s    ic_no
	cmp.w    d4,d6                            ; the corners in order?
	blt.s    ic_no
	cmp.w    d5,d7
	blt.s    ic_no
	lea      clip_xmin(a6),a2
	cmp.w    (a2)+,d4
	blt.s    ic_no
	cmp.w    (a2)+,d5
	blt.s    ic_no
	move.w   d4,d6
	add.w    d2,d6
	bvs.s    ic_no                            ; it goes round: a long way outside
	cmp.w    (a2)+,d6
	bgt.s    ic_no
	move.w   d5,d7
	add.w    d3,d7
	bvs.s    ic_no
	cmp.w    (a2),d7
	bgt.s    ic_no
	tst.w    cpu_plain                        ; a blitter that is quicker than this processor?
	bne.s    ic_cpu
	btst     #0,blitter+1
	bne.s    ic_no
ic_cpu:
	move.l   fd_addr(a4),d7
	beq.s    ic_no
	movea.l  d7,a0
	move.w   fd_wdwidth(a4),d7
	add.w    d7,d7
	movea.w  d7,a2                            ; a2 bytes in a line of the picture
	mulu.w   d7,d1
	adda.l   d1,a0                            ; a0 its first line
	moveq    #15,d1
	move.w   d0,d6
	lsr.w    #4,d6
	adda.w   d6,a0
	adda.w   d6,a0                            ; and the first word in it
	and.w    d1,d0                            ; d0 first pixel in that
	moveq    #15,d7
	and.w    d4,d7                            ; d7 first pixel in the word of the screen
	move.w   d7,d6
	add.w    d2,d6
	lsr.w    #5,d6                            ; d6 a third word on the screen? (Two there are at least: as many as in the picture, and that not further to the left)
	sub.w    d0,d7                            ; d7 how far to the right
	bmi      ic_no
	move.w   d0,d1
	add.w    d2,d1
	lsr.w    #4,d1
	subq.w   #1,d1
	bne      ic_no                            ; one word of the picture, or three
	moveq    #-1,d1
	eori.w   #31,d2
	lsl.l    d2,d1
	lsr.l    d0,d1                            ; d1 the pixels of a line
	move.w   r_planes(a6),d2
	cmpi.w   #7,d2
	bhi      ic_no
	moveq    #0,d0
	move.b   ic_shift(pc,d2.w),d0
	beq      ic_no
	movea.l  v_bas_ad.w,a1
	mulu.w   BYTES_LIN.w,d5
	adda.l   d5,a1
	lsr.w    #4,d4
	lsl.w    d0,d4
	adda.w   d4,a1                            ; a1 first word on the screen
	add.b    ic_first(pc,d2.w),d6             ; d6 which loop
	move.w   r_fgcol(a6),d4
	move.b   (color_map_tab,d4.w),d4
	and.b    ic_all(pc,d2.w),d4               ; d4 the planes of the colour
	beq.s    ic_white
	cmp.b    ic_all(pc,d2.w),d4
	beq.s    ic_black
	move.w   ic_tab+8(pc,d6.w*2),d2
	beq      ic_no
	not.w    d4
	lsr.w    #1,d4
	subx.w   d0,d0
	swap     d0
	lsr.w    #1,d4
	subx.w   d0,d0
	movea.l  d0,a4                            ; a4/a5 the planes without the colour, two by two
	lsr.w    #1,d4
	subx.w   d0,d0
	swap     d0
	lsr.w    #1,d4
	subx.w   d0,d0
	movea.l  d0,a5
	bra.s    ic_go
ic_white:
	addq.w   #2,d6
ic_black:
	move.w   ic_tab(pc,d6.w*2),d2             ; d2 the loop
ic_go:
	addq.w   #1,d3
	move.w   a2,d0
	mulu.w   d0,d3
	lea      0(a0,d3.l),a6                    ; a6 end of the picture
	movea.w  BYTES_LIN.w,a3                   ; a3 bytes in a line of the screen
	move.w   d7,d5                            ; d5 to the right
	moveq    #16,d6
	sub.w    d5,d6                            ; d6 to the left, for a third word
	move.l   d1,d7                            ; d7 the pixels of a line
	jmp      ic_tab(pc,d2.w)
ic_shift:	dc.b     1,2,0,3,0,0,0,4                  ; by planes - 1: words to bytes
ic_first:	dc.b     0,6,0,12,0,0,0,18
ic_all:	dc.b     1,3,0,15,0,0,0,255
ICT	MACRO
	dc.w     \1b2-ic_tab,\1b3-ic_tab,\1w2-ic_tab,\1w3-ic_tab
	ENDM
ICTC	MACRO
	dc.w     \1c2-ic_tab,\1c3-ic_tab
	ENDM
	CNOP     0,4
ic_tab:                                           ; by planes, colour (all planes, none, some), two or three words on the screen
	ICT      ic_1
	dc.w     0,0
	ICT      ic_2
	ICTC     ic_2
	ICT      ic_4
	ICTC     ic_4
	ICT      ic_8
	dc.w     0,0

; two planes of a word:   \1 its pixels twice   \2 where from a1   \3 0 all planes of the colour, 1 none, 2 some   \4 the planes without it.   d1/d4 are used
ICPUT	MACRO
	IFEQ     \3-2
	move.l   \2(a1),d4
	or.l     \1,d4
	move.l   \4,d1
	and.l    \1,d1
	eor.l    d1,d4
	move.l   d4,\2(a1)
	ELSE
	IFEQ     \3
	or.l     \1,\2(a1)
	ELSE
	and.l    \1,\2(a1)
	ENDC
	ENDC
	ENDM
; all planes of a word:   \1 its pixels twice   \2 which word   \3 planes   \4 colour
ICWORD	MACRO
	IFEQ     \4-1
	not.l    \1
	ENDC
	ICPUT    \1,(\2*\3*2),\4,a4
	IFGT     \3-2
	ICPUT    \1,(\2*\3*2+4),\4,a5
	ENDC
	IFGT     \3-4
	ICPUT    \1,(\2*\3*2+8),\4,a4
	ICPUT    \1,(\2*\3*2+12),\4,a4
	ENDC
	ENDM
; \1 name   \2 planes   \3 colour   \4 words
ICLOOP	MACRO
	CNOP     0,16
\1:
	move.l   (a0),d0
	adda.l   a2,a0
	and.l    d7,d0
	IFEQ     \4-3
	move.w   d0,d2
	lsr.l    d5,d0
	lsl.w    d6,d2                            ; the third word
	beq.s    \1_2
	move.w   d2,d1
	swap     d2
	move.w   d1,d2
	ICWORD   d2,2,\2,\3
\1_2:
	ELSE
	lsr.l    d5,d0
	ENDC
	move.w   d0,d1
	beq.s    \1_1
	move.l   d0,d3                            ; the second one
	swap     d3
	move.w   d1,d3
	ICWORD   d3,1,\2,\3
\1_1:
	move.l   d0,d1
	swap     d1
	move.w   d1,d0                            ; the first one
	beq.s    \1_0
	ICWORD   d0,0,\2,\3
\1_0:
	adda.l   a3,a1
	cmpa.l   a6,a0
	bne      \1
	bra      ic_done
	ENDM
; one plane
ICONE	MACRO
	CNOP     0,16
\1:
	move.l   (a0),d0
	adda.l   a2,a0
	and.l    d7,d0
	IFEQ     \3-3
	move.w   d0,d2
	lsl.w    d6,d2
	ENDC
	lsr.l    d5,d0
	IFNE     \2
	not.l    d0
	IFEQ     \3-3
	not.w    d2
	ENDC
	ENDC
	IFEQ     \2
	or.l     d0,(a1)
	ELSE
	and.l    d0,(a1)
	ENDC
	IFEQ     \3-3
	IFEQ     \2
	or.w     d2,4(a1)
	ELSE
	and.w    d2,4(a1)
	ENDC
	ENDC
	adda.l   a3,a1
	cmpa.l   a6,a0
	bne.s    \1
	bra      ic_done
	ENDM
	ICONE    ic_1b2,0,2
	ICONE    ic_1b3,0,3
	ICONE    ic_1w2,1,2
	ICONE    ic_1w3,1,3
	ICLOOP   ic_2b2,2,0,2
	ICLOOP   ic_2b3,2,0,3
	ICLOOP   ic_2w2,2,1,2
	ICLOOP   ic_2w3,2,1,3
	ICLOOP   ic_2c2,2,2,2
	ICLOOP   ic_2c3,2,2,3
	ICLOOP   ic_4b2,4,0,2
	ICLOOP   ic_4b3,4,0,3
	ICLOOP   ic_4w2,4,1,2
	ICLOOP   ic_4w3,4,1,3
	ICLOOP   ic_4c2,4,2,2
	ICLOOP   ic_4c3,4,2,3
	ICLOOP   ic_8b2,8,0,2
	ICLOOP   ic_8b3,8,0,3
	ICLOOP   ic_8w2,8,1,2
	ICLOOP   ic_8w3,8,1,3

ic_done:
	cmp.w    d0,d0                            ; Z set
	rts

	mc68000
