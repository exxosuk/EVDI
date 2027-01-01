; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 with additional terms, see ADDITIONAL_TERMS.md
; row060.s - scrolling for a 68040 or 68060 with fast RAM. Part of EVDI, for the Falcon. New code, 30 December 2026.
;
; An area in ST-RAM goes up or down on itself. As in blit030.s (cps_try) only what is different is written, but line by line from left to right and not column by column. The data cache of a
; 68040/060 keeps ST-RAM too and fetches 16 bytes for every long that is not there: going down a column that is one fetch for each long, and before the next column gets there the lines may have been
; pushed out again. From left to right every fetch gives the next four longs. What the destination looks like is known from the lines read before: they are kept in fast RAM, as many as the area
; goes up or down (rwl_lines), so the screen is read once.
; Used when row_scroll is set (evdi.s).

RWL_SIZE	EQU      10240                    ; bytes for these lines: 16 lines of 640 pixels in 256 colours
	mc68030

; from cp_plain: a0/a1 first words   a2 (= a3) from the end of a line to the next   a5 from a line to the next   d2 0 two planes, 1 four, 2 one, 3 eight
;   d3 longs between the edges   d4/d7 last and first mask   d5 lines - 1      Uses d0-d2/d6/a4/a6, or gives everything back to cpp_st
rwl_try:
	tst.w    d3
	ble.s    rwl_no
	move.l   a5,d1
	beq.s    rwl_no
	move.l   a0,d0
	sub.l    a1,d0
	beq.s    rwl_no
	divs.w   d1,d0                            ; how many lines behind the source
	bvs.s    rwl_no
	move.l   d0,d1
	swap     d1
	tst.w    d1
	bne.s    rwl_no                           ; not the same place in a line
	tst.w    d0
	ble.s    rwl_no
	move.w   d0,d1                            ; more than twice as many lines as it goes
	add.w    d1,d1
	bcs.s    rwl_no
	cmp.w    d5,d1
	bhi.s    rwl_no
	move.w   d3,d1
	mulu.w   d0,d1
	cmpi.l   #RWL_SIZE/4,d1
	bhi.s    rwl_no
	bset     #0,cps_busy                      ; (an interrupt in the middle of another one?)
	beq.s    rwl_run
rwl_no:
	jmp      cpp_st

rwl_run:
	move.w   d0,d6                            ; d6 lines until rwl_lines starts again
	movea.w  d0,a5                            ; a5 how many that are
	lea      rwl_lines,a3                     ; a3 what was read so many lines ago
	subq.w   #1,d3                            ; d3 longs - 1
	movea.l  rwl_ways(pc,d2.w*4),a6
	jmp      (a6)
	CNOP     0,4
rwl_ways:	dc.l     rwl_2,rwl_4,rwl_1,rwl_8

; part of a word or long: \1 w or l   \2 mask   \3 its bytes
RWLEDGE	MACRO
	move.\1  (a0)+,d0
	move.\1  (a1)+,d1
	eor.\1   d1,d0
	and.\1   \2,d0
	beq.s    rwle\@
	eor.\1   d0,d1
	move.\1  d1,-\3(a1)
rwle\@:
	ENDM
; \1 label   \2 planes
RWLROWS	MACRO
	CNOP     0,16
\1:
	lea      \1_first(pc),a4                  ; a4 the loop: the first lines are only kept
\1_line:
	IFEQ     \2-1
	tst.w    d7
	beq.s    \1_whole
	RWLEDGE  w,d7,2
\1_whole:
	tst.l    d7
	bpl.s    \1_longs
	move.w   (a0)+,(a1)+
	ELSE
	tst.l    d7
	beq.s    \1_longs
	REPT     \2/2
	RWLEDGE  l,d7,4
	ENDR
	ENDC
\1_longs:
	move.w   d3,d2
	jmp      (a4)
	CNOP     0,16
\1_first:
	move.l   (a0)+,d0
	move.l   d0,(a3)+
	move.l   d0,(a1)+
	dbra     d2,\1_first
	bra.s    \1_right
	CNOP     0,16
\1_next:
	move.l   (a0)+,d0
	addq.l   #4,a1
	cmp.l    (a3)+,d0
	beq.s    \1_same
	move.l   d0,-4(a3)
	move.l   d0,-4(a1)
\1_same:
	dbra     d2,\1_next
\1_right:
	IFEQ     \2-1
	tst.w    d4
	beq.s    \1_end
	RWLEDGE  w,d4,2
	ELSE
	tst.l    d4
	beq.s    \1_end
	REPT     \2/2
	RWLEDGE  l,d4,4
	ENDR
	ENDC
\1_end:
	adda.l   a2,a0
	adda.l   a2,a1
	subq.w   #1,d6
	bne.s    \1_go
	move.w   a5,d6
	lea      rwl_lines,a3
	lea      \1_next(pc),a4
\1_go:
	dbra     d5,\1_line
	clr.b    cps_busy
	rts
	ENDM
	RWLROWS   rwl_2,2
	RWLROWS   rwl_4,4
	RWLROWS   rwl_1,1
	RWLROWS   rwl_8,8
	mc68000

; A 68060 has no MOVEP: it takes a trap, and a program of the system does its work, which takes many times as long. v_pline has one at its start, so every line on the screen had one. These places get
; other instructions when EVDI starts on a 68060, and only then: any other processor finds what was always there.   Uses d0/a0. The caches are cleared after this (evdi.s)
no_movep:
	cmpi.w   #60,nvdi_cookie_CPU+2
	bcs.s    nm_exit
	lea      v_pline,a0
	cmpi.l   #$22680000,(a0)                  ; movea.l pb_control(a0),a1
	bne.s    nm_text
	cmpi.l   #$010e0000+l_start+1,4(a0)       ; movep.w l_start+1(a6),d0
	bne.s    nm_text
	move.w   #$4ef9,(a0)+                     ; jmp
	move.l   #v_pline_060,(a0)
nm_text:
	lea      mp060_a,a0
	cmpi.l   #$01080000,(a0)                  ; movep.w 0(a0),d0
	bne.s    nm_double
	cmpi.w   #$4200,4(a0)                     ; clr.b d0
	bne.s    nm_double
	move.l   #$1010e148,(a0)+                 ; move.b (a0),d0   lsl.w #8,d0
	move.w   #$4a40,(a0)                      ; tst.w d0, in place of clr.b
nm_double:
	lea      mp060_b,a0
	cmpi.l   #$010c0000,(a0)                  ; movep.w 0(a4),d0
	bne.s    nm_exit
	cmpi.l   #$528c1014,4(a0)                 ; addq.l #1,a4   move.b (a4),d0
	bne.s    nm_exit
	move.l   #$101ce148,(a0)+                 ; move.b (a4)+,d0   lsl.w #8,d0
	move.l   #$10144a40,(a0)                  ; move.b (a4),d0   tst.w d0
nm_exit:
	rts
; the first instructions of v_pline (output.s): ends of its own, a wide line, bezier curves?
	CNOP     0,16
v_pline_060:
	movea.l  pb_control(a0),a1
	move.w   l_start(a6),d0
	or.w     l_end(a6),d0
	add.w    l_width(a6),d0
	add.w    v_nintin(a1),d0
	subq.w   #1,d0
	bne.s    vp6_eff
	jmp      v_pline_thin
vp6_eff:
	jmp      v_pline_eff
