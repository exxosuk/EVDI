; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; ital030.s - italic text in the 8x8 and 8x16 system fonts on a 68020 or 68030: replace mode, black in sixteen colours, any in four, cut
; at the right edge if need be. Part of EVDI. New code, 25 December 2026.
; Jumped to from td_030 (text030.s). The letters are put into the text buffer four at a time, eight lines of them at once in
; registers, from the set that has the other effects in it already. Then every line goes to the screen at its own place: the first
; one a few pixels to the right, and one pixel back after every odd line, as text_ital_loop0 in text_bmp.s does it with a blit for each.
;   a0 letters   d0 x   d1 top line   d5 lines   d6 characters-1   a1 clip_xmax   a2 intin   a3 ptsin   a6 workstation

	mc68020

; on the stack
ti_regs	EQU      0                                ; d6/a2-a3/a6 for td_no
ti_screen	EQU      16                       ; the line on the screen, pixel 0
ti_x	EQU      20                               ; first pixel of this line
ti_width	EQU      22
ti_end	EQU      24                               ; clip_xmax + 1
ti_lines	EQU      26                       ; still to do - 1
ti_last	EQU      28                               ; pixels to draw in the last column, twice
ti_chars	EQU      32                       ; the last few characters, filled up with blanks
ti_bytes	EQU      40                       ; in a line of the screen
ti_colour	EQU      44                       ; two planes: what to let through
TI_SIZE	EQU      48

ti_no:
	jmp      td_no
ti_fail:
	movem.l  ti_regs(sp),d6/a2-a3/a6
	lea      TI_SIZE(sp),sp
	jmp      td_no

ti_start:
	tst.w    wr_mode(a6)
	bne.s    ti_no
	movea.w  d4,a5                            ; a5 0 black, 2 or 3 only one of the two planes
	move.w   r_planes(a6),d3
	beq.s    ti_no                            ; one plane
	add.w    t_whole_off(a6),d0
	sub.w    t_left_off(a6),d0                ; d0 first pixel of the top line
	move.w   d5,d7
	lsr.w    #1,d7
	neg.w    d7
	add.w    d0,d7                            ; first pixel of the lowest line
	cmp.w    clip_xmin(a6),d7
	blt.s    ti_no
	move.w   a1,d4
	addq.w   #1,d4                            ; d4 end
	; how many letters can be seen?
	move.w   d4,d2
	sub.w    d7,d2                            ; pixels from there to the edge
	ble.s    ti_no
	addq.w   #7,d2
	lsr.w    #3,d2
	addq.w   #1,d6
	cmp.w    d6,d2
	ble.s    ti_count
	move.w   d6,d2
ti_count:                                         ; d2 letters
	subq.w   #1,d6
	lea      -TI_SIZE(sp),sp
	movem.l  d6/a2-a3/a6,ti_regs(sp)
	moveq    #-1,d3
	cmpa.w   #2,a5
	bcs.s    ti_black
	clr.w    d3
	cmpa.w   #2,a5
	beq.s    ti_black
	swap     d3
ti_black:
	move.l   d3,ti_colour(sp)
	move.w   d0,ti_x(sp)
	move.w   d4,ti_end(sp)
	move.w   d2,d7
	lsl.w    #3,d7
	move.w   d7,ti_width(sp)
	move.w   d5,ti_lines(sp)
	subq.w   #1,ti_lines(sp)
	movea.l  v_bas_ad.w,a1
	moveq    #0,d3
	move.w   BYTES_LIN.w,d3
	move.l   d3,ti_bytes(sp)
	mulu.w   d3,d1
	adda.l   d1,a1
	move.l   a1,ti_screen(sp)
	addq.w   #3,d2
	and.w    #$fffc,d2
	moveq    #0,d3
	move.w   d2,d3                            ; one byte for each, and one long that is read but not used
	addq.w   #4,d3
	movea.l  d3,a3                            ; a3 bytes in a buffer line
	mulu.w   d5,d3
	cmp.l    buffer_len(a6),d3
	bgt      ti_fail
	move.w   ti_width(sp),d6
	lsr.w    #3,d6                            ; d6 letters
	btst     #T_BOLD_BIT,t_effects+1(a6)
	sne      d7
	movea.l  buffer_addr(a6),a1
	movea.l  a2,a5
	lsr.w    #3,d5                            ; d5 upper half: parts of eight lines - 1
	subq.w   #1,d5
	swap     d5

; one part: a0 letters   a1 buffer   a3 bytes in a line   a5 intin   d6 letters   d7.b not 0: bold
ti_part:
	movem.l  d5-d7/a0-a1/a5,-(sp)
	tst.b    d7
	beq.s    ti_plain
	move.l   #$00ff00ff,d7
	bsr      ti_bold_go
	bra.s    ti_part_end
ti_plain:
	move.l   #$00ff00ff,d7
	bsr      ti_plain_go
ti_part_end:
	movem.l  (sp)+,d5-d7/a0-a1/a5
	bne      ti_fail                          ; (movem leaves the flags) a character above 255, or a marked one
	sub.l    #$10000,d5
	bmi.s    ti_built
	lea      8*256(a0),a0                     ; the lower halves
	lea      0(a1,a3.l*8),a1
	bra.s    ti_part

ti_built:
	movea.l  ti_regs+12(sp),a6
	movea.l  a3,a2                            ; a2 bytes in a buffer line
	movea.l  buffer_addr(a6),a5               ; a5 the line in the buffer
	movea.l  ti_colour(sp),a3
	cmpi.w   #1,r_planes(a6)
	bne      ti_4_line
	bra      ti_2_line
ti_done:
	movea.l  ti_regs+12(sp),a6
	lea      TI_SIZE(sp),sp
	rts

; four letters, four lines each, in d0-d3 become four lines of four letters. d5 is used, d7 $00ff00ff
TITURN	MACRO
	swap     d2
	move.w   d2,d5
	move.w   d0,d2
	move.w   d5,d0
	swap     d2
	swap     d3
	move.w   d3,d5
	move.w   d1,d3
	move.w   d5,d1
	swap     d3
	TITURN2  d0,d1
	TITURN2  d2,d3
	ENDM
TITURN2	MACRO
	move.l   \2,d5
	lsr.l    #8,d5
	eor.l    \1,d5
	and.l    d7,d5
	eor.l    d5,\1
	lsl.l    #8,d5
	eor.l    d5,\2
	ENDM
TISTORE	MACRO
	move.l   d0,(a1)
	adda.l   a3,a1
	move.l   d1,(a1)
	adda.l   a3,a1
	move.l   d2,(a1)
	adda.l   a3,a1
	move.l   d3,(a1)
	adda.l   a3,a1
	ENDM
; \1 label   \2 1: look for marks. Z set when all is well
TIBUILD	MACRO
\1_tail:                                          ; less than four: the others blank
	lea      ti_chars+4+4+6*4(sp),a2
	clr.l    (a2)
	clr.l    4(a2)
	subq.w   #1,d6
\1_tail_loop:
	move.w   (a5)+,(a2)+
	dbra     d6,\1_tail_loop
	lea      ti_chars+4+4+6*4(sp),a5
	moveq    #0,d6
	bra.s    \1_four
\1_go:                                            ; (called by bsr with six registers and a return address on the stack)
	clr.l    -(sp)                            ; (keeps the distances the same for both)
\1_loop:
	subq.w   #4,d6
	bpl.s    \1_four
	addq.w   #4,d6
	bne.s    \1_tail
	addq.l   #4,sp
	cmp.w    d0,d0
	rts
\1_other:
	addq.l   #4,sp
	moveq    #1,d0
	rts
\1_four:
	movem.w  (a5)+,d0-d3
	move.w   d0,d5
	or.w     d1,d5
	or.w     d2,d5
	or.w     d3,d5
	and.w    #$ff00,d5
	bne.s    \1_other
	lea      0(a0,d0.w*8),a2
	lea      0(a0,d1.w*8),a4
	lea      0(a0,d2.w*8),a6
	move.w   d3,d4
	move.l   (a2)+,d0
	move.l   (a4)+,d1
	move.l   (a6)+,d2
	move.l   0(a0,d4.w*8),d3
	IFNE     \2
	moveq    #EFF_MARK,d5
	cmp.l    d5,d0
	beq.s    \1_other
	cmp.l    d5,d1
	beq.s    \1_other
	cmp.l    d5,d2
	beq.s    \1_other
	cmp.l    d5,d3
	beq.s    \1_other
	ENDC
	TITURN
	TISTORE
	move.l   (a2),d0
	move.l   (a4),d1
	move.l   (a6),d2
	move.l   4(a0,d4.w*8),d3
	TITURN
	TISTORE
	move.l   a3,d5
	lsl.l    #3,d5
	suba.l   d5,a1
	addq.l   #4,a1
	bra      \1_loop
	ENDM

; From fill_spread (textfast.s): every letter at its own place in the buffer, four lines at a time. The word it goes to may start on
; any byte here.   d1 gaps   d2 0   d4 steps   d5 lines-1   d6 characters-1   d7 bit 31: between all letters, bits 0-7 $ff
;   a1 buffer   a3 bytes in a line   a4 letters   a5 intin   a6 workstation
fsp_030:
	move.w   d5,-(sp)
	lea      fsp030_8(pc),a0
	cmpi.w   #7,d5
	beq.s    fsp030_go
	lea      fsp030_16(pc),a0
fsp030_go:
	move.l   a0,-(sp)
	bra.s    fsp030_loop
fsp030_words:
	cmpi.w   #SPACE,-2(a5)
	beq.s    fsp030_gap
	addq.w   #8,d2
	add.w    t_eff_thicken(a6),d2
	bra.s    fsp030_loop
fsp030_above:
	move.w   t_unknown_index(a6),d0
	bra.s    fsp030_char
fsp030_next:
	subq.w   #1,d6
	bmi.s    fsp030_end
	tst.l    d7
	bpl.s    fsp030_words
fsp030_gap:
	add.w    d4,d2
	subq.w   #1,d1
	bne.s    fsp030_loop
	swap     d4
fsp030_loop:
	move.w   (a5)+,d0
	cmp.w    d7,d0
	bhi.s    fsp030_above
fsp030_char:
	move.w   d2,d3
	lsr.w    #3,d3
	lea      0(a1,d3.w),a2                    ; the byte it starts in
	moveq    #7,d3
	and.w    d2,d3                            ; and the pixel there
	movea.l  (sp),a0
	jmp      (a0)
fsp030_end:
	addq.l   #4,sp
	move.w   (sp)+,d5
	jmp      fsp_end
FSP4	MACRO                                     ; four lines
	move.l   (a0)+,d0
	move.l   d0,d5
	and.l    #$ff00ff00,d0
	eor.l    d0,d5
	lsl.l    #8,d5
	lsr.l    d3,d0                            ; d0 lines 0 and 2   d5 lines 1 and 3
	lsr.l    d3,d5
	or.w     d0,0(a2,a3.l*2)
	swap     d0
	or.w     d0,(a2)
	adda.l   a3,a2
	or.w     d5,0(a2,a3.l*2)
	swap     d5
	or.w     d5,(a2)
	ENDM
fsp030_8:
	lea      0(a4,d0.w*8),a0
	FSP4
	adda.l   a3,a2
	lea      0(a2,a3.l*2),a2
	FSP4
	bra      fsp030_next
fsp030_16:
	lsl.w    #4,d0
	lea      0(a4,d0.w),a0
	REPT     3
	FSP4
	adda.l   a3,a2
	lea      0(a2,a3.l*2),a2
	ENDR
	FSP4
	bra      fsp030_next

	TIBUILD  ti_plain,0
	TIBUILD  ti_bold,1

; the next 32 pixels: two columns, d4 and d5. d0 the long from the buffer. d1 is used   \1 planes; two: a3 what to let through
TINEXT	MACRO
	move.l   d0,d4                            ; (no rotates: see CPSHIFT in blit030.s)
	lsl.l    d6,d0
	lsr.l    d7,d4
	add.l    a6,d4
	movea.l  d0,a6
	move.l   d4,d5
	swap     d5
	move.w   d4,d1
	move.w   d5,d4
	move.w   d1,d5
	IFEQ     \1-2
	move.l   a3,d1
	and.l    d1,d4
	and.l    d1,d5
	ENDC
	ENDM
TIPUT	MACRO                                     ; \1 a column   \2 planes
	move.l   \1,(a1)+
	IFEQ     \2-4
	move.l   \1,(a1)+
	ENDC
	ENDM
; Every line on its own, down to the last one.   a5 the line in the buffer   a2 bytes to the next   \1 label  \2 planes  \3 their shift
TILINES	MACRO
\1_line:
	move.w   ti_x(sp),d0
	move.w   d0,d1
	add.w    ti_width(sp),d1
	move.w   ti_end(sp),d2
	cmp.w    d2,d1
	ble.s    \1_whole
	move.w   d2,d1
\1_whole:                                         ; d1 end
	movea.l  ti_screen(sp),a1
	moveq    #15,d7
	and.w    d0,d7                            ; d7 first pixel in the first column
	sub.w    d7,d0
	sub.w    d0,d1
	subq.w   #1,d1                            ; d1 last pixel, from there
	bmi      \1_next                          ; (cannot be seen)
	lsr.w    #4,d0
	lsl.w    #\3,d0
	adda.w   d0,a1                            ; a1 first column
	move.w   d1,d3
	lsr.w    #4,d3                            ; d3 columns - 1
	moveq    #15,d0
	and.w    d0,d1
	lea      hw_first,a4
	move.w   hw_last-hw_first(a4,d1.w*2),d1
	move.w   d1,ti_last(sp)
	move.w   d1,ti_last+2(sp)
	move.w   0(a4,d7.w*2),d2
	move.w   d2,d6
	swap     d2
	move.w   d6,d2                            ; d2 pixels to draw in the first one, twice
	moveq    #32,d6
	sub.w    d7,d6                            ; d6 how far the rest of a long goes the other way
	movea.l  a5,a0
	suba.l   a6,a6
	move.l   (a0)+,d0
	cmpi.w   #-1,d2
	beq.s    \1_first_full
	IFEQ     \2-4
	movea.l  4(a1),a3
	ENDC
	movea.l  (a1),a4
	TINEXT   \2
	move.l   a4,d1
	move.l   d1,d0
	eor.l    d4,d1
	and.l    d2,d1
	eor.l    d0,d1                            ; d1 the first long of the column
	IFEQ     \2-4
	move.l   a3,d0
	eor.l    d0,d4
	and.l    d2,d4
	eor.l    d0,d4                            ; d4 the second
	tst.w    d3
	beq.s    \1_only
	move.l   d1,(a1)+
	move.l   d4,(a1)+
	ELSE
	tst.w    d3
	beq.s    \1_only
	move.l   d1,(a1)+
	ENDC
	bra.s    \1_second
\1_only:                                          ; nothing but one column
	move.l   a4,d0
	eor.l    d0,d1
	and.l    ti_last(sp),d1
	eor.l    d0,d1
	move.l   d1,(a1)+
	IFEQ     \2-4
	move.l   a3,d0
	eor.l    d0,d4
	and.l    ti_last(sp),d4
	eor.l    d0,d4
	move.l   d4,(a1)+
	ENDC
	bra      \1_next
\1_first_full:
	TINEXT   \2
	tst.w    d3
	beq      \1_last_a
	TIPUT    d4,\2
\1_second:                                        ; d5 waits   d3 columns from it on, itself left out
	subq.w   #1,d3
	bra.s    \1_test
	CNOP     0,16
\1_loop:                                          ; four at a time
	move.l   (a0)+,d0
	move.l   (a0)+,d2
	TIPUT    d5,\2
	TINEXT   \2
	TIPUT    d4,\2
	TIPUT    d5,\2
	move.l   d2,d0
	TINEXT   \2
	TIPUT    d4,\2
	subq.w   #4,d3
\1_test:
	cmpi.w   #4,d3
	bge.s    \1_loop
	subq.w   #1,d3
	bmi.s    \1_last_b                        ; the one that waits is the last
	move.l   (a0)+,d0
	TIPUT    d5,\2
	TINEXT   \2
	subq.w   #1,d3
	bmi.s    \1_last_a
	TIPUT    d4,\2
	subq.w   #1,d3
	bmi.s    \1_last_b
	move.l   (a0)+,d0
	TIPUT    d5,\2
	TINEXT   \2
\1_last_a:
	move.l   d4,d5
\1_last_b:                                        ; d5 for the last column
	move.l   ti_last(sp),d2
	cmpi.w   #-1,d2
	beq.s    \1_last_full
	move.l   (a1),d0
	IFEQ     \2-4
	move.l   4(a1),d1
	ENDC
	move.l   d0,d4
	eor.l    d5,d4
	and.l    d2,d4
	eor.l    d0,d4
	move.l   d4,(a1)
	IFEQ     \2-4
	move.l   d1,d4
	eor.l    d5,d4
	and.l    d2,d4
	eor.l    d1,d4
	move.l   d4,4(a1)
	ENDC
	bra.s    \1_next
\1_last_full:
	TIPUT    d5,\2
\1_next:
	adda.l   a2,a5
	move.l   ti_bytes(sp),d0
	add.l    d0,ti_screen(sp)
	move.w   ti_lines(sp),d0
	btst     #0,d0                            ; after the first line, the third, and so on
	beq.s    \1_same
	subq.w   #1,ti_x(sp)
\1_same:
	dbra     d0,\1_more
	bra      ti_done
\1_more:
	move.w   d0,ti_lines(sp)
	bra      \1_line
	ENDM

	TILINES  ti_2,2,2
	TILINES  ti_4,4,3

	mc68000
