; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; tcol030.s - text in the 8x8 and 8x16 system fonts in one of the first sixteen colours, straight to a screen with four or eight planes. For the Falcon.
; Part of EVDI. New code, 26 December 2026. text030.s sends such strings here (t3_colour): replace mode, not black; its frame on the stack is used.
; Each plane either gets the letters or is cleared. Asking for every word would take longer than writing it, so the instructions themselves are changed when
; another colour is wanted (tk_paint): MOVE into CLR and back, OR into a comparison that does nothing. The planes from the fifth on are always cleared.

	mc68020

TKN	SET      0                                ; number of the next instruction that depends on the colour
; the word in d\1 to line \2 of plane \3, or 0
TKW	MACRO
tk_l\<TKN>:
	move.w   d\1,\2*LB+2*\3(a1)
tk_p\<TKN>	EQU \3
tk_s\<TKN>	EQU $3340+\1                              ; MOVE.W Dn,d16(A1)
tk_c\<TKN>	EQU $4269                                 ; CLR.W d16(A1)
TKN	SET      TKN+1
	ENDM
; the word in d\1 put on top of line \2 of plane \3, or nothing
TKO	MACRO
tk_l\<TKN>:
	or.w     d\1,\2*LB+2*\3(a1)
tk_p\<TKN>	EQU \3
tk_s\<TKN>	EQU $8169+\1*512                          ; OR.W Dn,d16(A1)
tk_c\<TKN>	EQU $0c40                                 ; CMPI.W #,D0
TKN	SET      TKN+1
	ENDM
TKOLINE	MACRO
	TKO      \1,\2,0
	TKO      \1,\2,1
	TKO      \1,\2,2
	TKO      \1,\2,3
	ENDM
TKZERO	MACRO                                     ; planes 5 to 8 of line \2   \1 planes
	IFEQ     \1-8
	clr.l    \2*LB+8(a1)
	clr.l    \2*LB+12(a1)
	ENDC
	ENDM

; \1 name  \2 planes
TKKERNEL	MACRO
\1:
	move.w   t_color(a6),d0
	cmp.w    \1_now(pc),d0
	beq.s    \1_ready
	lea      \1_now(pc),a0
	bsr      tk_paint
\1_ready:
	btst     #T_BOLD_BIT,t_effects+1(a6)
	beq.s    \1_round
	movem.l  (sp),a0-a1/a6                    ; bold letters that reach into the next one: the ordinary way
	move.w   tf_regs+2(sp),d7
	moveq    #EFF_MARK,d0
\1_marks:
	move.w   (a6)+,d1
	cmpi.w   #255,d1                          ; (one that is not drawn may be anything)
	bhi.s    \1_mark
	cmp.l    0(a0,d1.w*8),d0
	beq      t3_above
\1_mark:
	dbra     d7,\1_marks
\1_round:
	movem.l  (sp),a0-a1/a6                    ; (tf_table, tf_screen, tf_chars)
	move.l   tf_mask(sp),d6
	suba.l   a2,a2                            ; what is left over of the column before
	suba.l   a3,a3
	suba.l   a4,a4
	suba.l   a5,a5
	move.w   tf_first(sp),d5
	bmi.s    \1_no_first
	move.l   tf_keep_l(sp),tf_keep(sp)
	bsr      \1_edge
\1_no_first:
	tst.w    tf_middle(sp)
	bmi.s    \1_no_middle
	movem.l  a1/a6,tf_half(sp)                ; the upper four lines of the whole string, then the lower ones
	bsr.s    \1_half
	movem.l  tf_half(sp),a1/a6
	lea      4*LB(a1),a1
	addq.l   #4,a0
	exg      a2,a4
	exg      a3,a5
	bsr.s    \1_half
	exg      a2,a4
	exg      a3,a5
	subq.l   #4,a0
	lea      -4*LB(a1),a1
\1_no_middle:
	move.w   tf_last(sp),d5
	bmi.s    \1_no_last
	move.l   tf_keep_r(sp),tf_keep(sp)
	bsr      \1_edge
\1_no_last:
	subq.w   #1,tf_rounds(sp)
	beq      t3_end
	addi.l   #2048,(sp)                       ; (tf_table) the lower halves
	addi.l   #8*LB,tf_screen(sp)
	bra.s    \1_round

; the columns without an edge, four lines: a0 letters  a1 screen  a2/a3 what is left over  a6 characters  d6 pixels that stay in their column
\1_half:
	move.w   tf_middle+4(sp),d7
	swap     d7
	move.w   tf_shift+4(sp),d7
	moveq    #16,d2
	sub.w    d7,d2
	move.l   (a6)+,d5
	move.l   0(a0,d5.w*8),d1
	swap     d5
	move.l   0(a0,d5.w*8),d4
	T3PAIR   d4,d1,d5                         ; d4 lines 0 and 2, d1 1 and 3
	T3SHIFTK d4,a2,d0,d5
	move.l   d0,d4
	CNOP     0,4
\1_loop:                                          ; lines 1 and 3 are shifted while 2 and 0 are written, and the next 0 and 2 while 3 and 1 are
	TKW      4,2,0
	move.l   d1,d0
	TKW      4,2,1
	lsl.l    d2,d1
	TKW      4,2,2
	lsr.l    d7,d0
	TKW      4,2,3
	move.l   a3,d3
	TKZERO   \2,2
	swap     d4
	eor.l    d3,d0
	TKW      4,0,0
	and.l    d6,d0
	TKW      4,0,1
	eor.l    d3,d0
	TKW      4,0,2
	movea.l  d1,a3
	TKW      4,0,3
	TKZERO   \2,0
	subi.l   #$10000,d7
	bmi      \1_end
	move.l   (a6)+,d5                         ; two characters
	move.l   0(a0,d5.w*8),d1
	swap     d5
	move.l   0(a0,d5.w*8),d4
	TKW      0,3,0
	move.l   d1,d5
	lsr.l    #8,d5
	TKW      0,3,1
	eor.l    d4,d5
	TKW      0,3,2
	and.l    #$00ff00ff,d5
	TKW      0,3,3
	eor.l    d5,d4
	TKZERO   \2,3
	lsl.l    #8,d5
	swap     d0
	TKW      0,1,0
	eor.l    d5,d1
	move.l   d4,d3
	TKW      0,1,1
	lsl.l    d2,d4
	TKW      0,1,2
	lsr.l    d7,d3
	TKW      0,1,3
	move.l   a2,d5
	TKZERO   \2,1
	eor.l    d5,d3
	and.l    d6,d3
	eor.l    d5,d3
	movea.l  d4,a2
	move.l   d3,d4
	T3NEXT   \2
	bra      \1_loop
\1_end:
	TKW      0,3,0
	TKW      0,3,1
	TKW      0,3,2
	TKW      0,3,3
	TKZERO   \2,3
	swap     d0
	TKW      0,1,0
	TKW      0,1,1
	TKW      0,1,2
	TKW      0,1,3
	TKZERO   \2,1
	T3NEXT   \2
	rts

; a column with an edge, eight lines: d5 letters (bit 0 left, bit 1 right one)
\1_edge:
	moveq    #0,d7
	move.w   tf_shift+4(sp),d7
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
	move.l   a6,tf_letter+4(sp)
	movea.l  tf_keep+4(sp),a6                 ; pixels to leave alone
\1_four:                                          ; four lines, and then four more
	T3PAIR   d0,d1,d4
	T3SHIFT  d0,a2
	move.l   d4,d0
	T3SHIFT  d1,a3
	move.l   d4,d1
	exg      d6,a6
TKKEEP	SET      0
	REPT     4
	and.l    d6,TKKEEP*LB(a1)
	and.l    d6,TKKEEP*LB+4(a1)
	IFEQ     \2-8
	and.l    d6,TKKEEP*LB+8(a1)
	and.l    d6,TKKEEP*LB+12(a1)
	ENDC
TKKEEP	SET      TKKEEP+1
	ENDR
	move.l   d6,d4
	not.l    d4
	and.l    d4,d0
	and.l    d4,d1
	TKOLINE  0,2
	swap     d0
	TKOLINE  0,0
	TKOLINE  1,3
	swap     d1
	TKOLINE  1,1
	exg      d6,a6
	move.l   d2,d0
	move.l   d3,d1
	exg      a2,a4
	exg      a3,a5
	lea      4*LB(a1),a1
	bchg     #31,d7
	beq      \1_four
	lea      \2*2-8*LB(a1),a1
	movea.l  tf_letter+4(sp),a6
	rts
\1_now:	dc.w     -1                               ; the colour that the instructions are for
	dc.w     \1_table-\1_now
	ENDM

TK4	EQU      TKN
	TKKERNEL t3_c4,4
TK8	EQU      TKN
	TKKERNEL t3_c8,8

; tk_paint - other colour: d0 pen (0 to 15)   a0 -> the colour that is in and the way to the table.   d0-d3/a0-a2 are used
tk_paint:
	move.w   d0,(a0)+
	movea.l  a0,a1
	adda.w   (a0),a1
	subq.l   #2,a1                            ; a1 table: distance, plane, instruction for a plane with the letters, for one without
	lea      color_map_tab,a2
	moveq    #0,d2
	move.b   0(a2,d0.w),d2                    ; d2 planes of the colour
	lea      t3_c4(pc),a2
tk_p_loop:
	move.w   (a1)+,d0
	beq.s    tk_p_done
	move.w   (a1)+,d1
	move.l   (a1)+,d3
	btst     d1,d2
	beq.s    tk_p_clear
	swap     d3
tk_p_clear:
	move.w   d3,0(a2,d0.w)
	bra.s    tk_p_loop
tk_p_done:
	jmp      clear_cpu_caches

TKENTRY	MACRO
	dc.w     tk_l\<TKI>-t3_c4,tk_p\<TKI>,tk_s\<TKI>,tk_c\<TKI>
TKI	SET      TKI+1
	ENDM
TKI	SET      TK4
t3_c4_table:
	REPT     TK8-TK4
	TKENTRY
	ENDR
	dc.w     0
t3_c8_table:
	REPT     TKN-TK8
	TKENTRY
	ENDR
	dc.w     0

	mc68000
