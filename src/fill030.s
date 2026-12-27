; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; fill030.s - the 8x8 and 8x16 system fonts into the text buffer, two letters at a time. For a 68030 without fast RAM: the Falcon. Part of EVDI.
; New code, 26 December 2026. fill_system8 (textfast.s) comes here first, with its registers:
;   d5 lines-1 (7 or 15)   d6 = d7 characters-1   a1 buffer   a5 intin   a6 workstation.   The lines of the buffer are 256 bytes apart afterwards.
; A letter is two longs in glyphs_8x8 and glyphs_030. Byte by byte out of the font's own image the memory has to be asked twice for every line of every
; letter; here once for two of them, and the writes go on while the next words are put together.

	mc68020

; (F3PAIR: quick030.s)
; \1 name  \2 lines   a0 letters   a2 the lower halves of the 8x16 font
F3FILL	MACRO
	CNOP     0,4
\1_loop:
	move.l   (a5)+,d3                         ; two characters
\1_one:
	move.l   d3,d4
	or.l     d6,d4
	cmp.l    d6,d4
	bne      \1_above
\1_chars:
	IFGE     \2-16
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
	IFGE     \2-16
	move.l   0(a2,d5.w*8),d1
	move.w   d2,5*256(a1)
	move.l   4(a2,d5.w*8),d2
	move.l   0(a2,d3.w*8),d0
	F3PAIR   d0,d1,d4
	move.w   d0,10*256(a1)
	move.l   4(a2,d3.w*8),d4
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
	dbra     d7,\1_loop
	bra      f3_done
\1_above:
	bsr      f3_above
	bra      \1_chars
	ENDM

f3_no:
	jmp      fill_sys68                       ; textfast.s
fill030:
	lea      glyphs_8x8,a0
	move.l   #dat_table_09pt,d0
	cmpi.w   #7,d5
	beq.s    f3_font
	lea      glyphs_030,a0
	move.l   #dat_table_10pt,d0
f3_font:
	cmp.l    t_image(a6),d0
	bne.s    f3_no
	bsr.s    f3_fill
	movea.w  #256,a3
	jmp      ftb8_width                       ; text_bmp.s

; d7 characters-1 of the font a0 into the buffer a1.   d5 lines-1   a5 intin   d5, d7 and a6 are kept
f3_fill:
	movem.w  d5/d7,-(sp)
	move.l   #$00ff00ff,d6
	addq.w   #1,d7
	lsr.w    #1,d7                            ; d7 pairs; carry: and one more
	subq.w   #1,d7                            ; (keeps nothing of the carry: looked at again at the end)
	cmpi.w   #7,d5
	bne      f3_16
	tst.w    d7
	bmi      f3_done
	F3FILL   f3_8,8
f3_16:
	lea      2048(a0),a2
	tst.w    d7
	bmi      f3_done
	F3FILL   f3_t,16
f3_done:
	bchg     #7,(sp)                          ; an odd one at the end: with a blank next to it, once
	bne.s    f3_exit
	btst     #0,3(sp)
	bne.s    f3_exit
	moveq    #0,d3
	move.w   (a5),d3
	swap     d3
	move.w   #32,d3
	move.w   (sp),d5
	moveq    #0,d7
	cmpi.b   #7,1(sp)
	beq      f3_8_one
	bra      f3_t_one
f3_exit:
	andi.w   #$7fff,(sp)
	movem.w  (sp)+,d5/d7
	rts

; The same for the blitter, which can go through its source in any order: here the two bytes of a line are followed by those of the next line, 16 or 32 bytes for
; two letters, and then the next two letters. So two lines go out with one long. The letters lie in glyphs_c8 and glyphs_c16 for that, of every four lines the second
; and the third have changed places: then the two halves of what is made out of two letters are lines 0 and 1, and 2 and 3. Each write goes out while the next longs
; are put together. For plain letters without a character above 255.
;   d7 characters-1 of the font a0 into the buffer a1   a5 intin   uses d0-d7/a1/a3-a5
; (F3P1 and F3P2: two letters next to each other, quick030.s)
; \1 name  \2 lines
F3COLS	MACRO
\1:
	move.l   #$00ff00ff,d6
	move.w   d7,-(sp)
	addq.w   #1,d7
	lsr.w    #1,d7                            ; pairs
	subq.w   #1,d7
	bmi      \1_last
	bra      \1_loop
	CNOP     0,16
\1_loop:
	move.l   (a5)+,d3                         ; two characters
\1_one:
	IFGE     \2-16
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
	IFGE     \2-16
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
	dbra     d7,\1_loop
	bchg     #7,(sp)                          ; an odd one at the end: with a blank next to it, once
	bne.s    \1_exit
	btst     #0,1(sp)
	bne.s    \1_exit
	bra.s    \1_blank
\1_last:
	bset     #7,(sp)
\1_blank:
	moveq    #0,d3
	move.w   (a5),d3
	swap     d3
	move.w   #32,d3
	moveq    #0,d7
	bra      \1_one
\1_exit:
	addq.l   #2,sp
	rts
	ENDM

	F3COLS   f3_c8,8
	F3COLS   f3_c16,16

; glyphs_c8 and glyphs_c16, once by the start-up code (after init_030). All registers kept.
init_f3:
	movem.l  d0-d1/a0-a1,-(sp)
	lea      glyphs_8x8,a0
	lea      glyphs_c8,a1
	move.w   #255,d0
if3_8:
	bsr.s    if3_half
	dbra     d0,if3_8
	lea      glyphs_030,a0
	lea      glyphs_c16,a1
	move.w   #255,d0
if3_16:
	bsr.s    if3_half
	lea      2048-8(a0),a0
	bsr.s    if3_half
	lea      -2048(a0),a0
	dbra     d0,if3_16
	lea      glyphs_030,a0
	lea      glyphs_n16,a1
	move.w   #255,d0
if3_n16:
	move.l   (a0)+,(a1)+
	move.l   (a0)+,(a1)+
	move.l   2048-8(a0),(a1)+
	move.l   2048-4(a0),(a1)+
	dbra     d0,if3_n16
	movem.l  (sp)+,d0-d1/a0-a1
	rts
if3_half:
	moveq    #1,d1
if3_long:
	move.b   (a0)+,(a1)
	move.b   (a0)+,2(a1)
	move.b   (a0)+,1(a1)
	move.b   (a0)+,3(a1)
	addq.l   #4,a1
	dbra     d1,if3_long
	rts

; Text in a colour, or turned round, with two or four planes, and long black text with two: into the text buffer, and then a blit for each plane. Other black text:
; t3_rows. From text030.s, when the string is known to be plain text inside the clipping area, so nothing has to be looked at a second time.
;   d0/d1 x/y   d2 width in pixels   d5 lines   a0 letters   a6 workstation   (sp) the frame of text030.s
T3B_SMALL	EQU      10                       ; two planes, black: letters from which on the blitter is quicker (timed): 8x8,
T3B_REPLACE	EQU      2                        ; 8x16,
T3B_TRANSP	EQU      3                        ; and that transparent
t3_blit:
	movea.l  buffer_addr(a6),a1
	cmpa.l   (phystop).w,a1
	bcc      t3_above
	movea.l  tf_chars(sp),a5
	movem.w  d0-d2/d5,-(sp)
	addq.w   #7,d2
	lsr.w    #3,d2
	subq.w   #1,d2
	move.w   d2,d7                            ; d7 letters to draw - 1
	subq.w   #1,d5
	subq.w   #5,d4                            ; 5 black, 6 in a colour or turned round
	bne.s    t3_blt_font
	cmpi.w   #1,r_planes(a6)
	bne.s    t3_blt_rows
	btst     #0,blitter+1
	beq.s    t3_blt_rows
	moveq    #T3B_SMALL-1,d1
	cmpi.w   #7,d5
	beq.s    t3_blt_long
	moveq    #T3B_REPLACE-1,d1
	tst.w    wr_mode(a6)
	beq.s    t3_blt_long
	moveq    #T3B_TRANSP-1,d1
t3_blt_long:
	cmp.w    d1,d7
	bcc.s    t3_blt_font
t3_blt_rows:
	bsr      f3_fill
	movem.w  (sp)+,d2-d5                      ; x, y, width, lines
	bra      t3_rows
t3_blt_font:
	cmpa.l   #glyphs_8x8,a0
	bne.s    t3_blt_16
	lea      glyphs_c8,a0
	bsr      f3_c8
	movea.w  #-16,a2                          ; (hwt_source: the bytes of a column)
	bra.s    t3_blt_go
t3_blt_16:
	cmpa.l   #glyphs_030,a0
	bne.s    t3_blt_lines
	lea      glyphs_c16,a0
	bsr      f3_c16
	movea.w  #-32,a2
	bra.s    t3_blt_go
t3_blt_lines:                                     ; letters with effects
	bsr      f3_fill
	movea.w  #256,a2
t3_blt_go:
	movem.w  (sp)+,d2-d5
	subq.w   #1,d4
	subq.w   #1,d5
	moveq    #0,d0
	moveq    #0,d1
	movea.l  buffer_addr(a6),a0
	jsr      hwt_size                         ; blit.s
	bne      t3_above
	bra      t3_end

; Black letters, replace or transparent, out of the text buffer: line by line, two columns (32 pixels) at a time.
;   d2/d3 x/y   d4 width   d5 lines   a6 workstation   (sp) the frame of text030.s
; In the loops:
;   a0/a2 buffer and from the end of a line in it to the next one   a1/a3 screen, the same   a4 what to keep in the first column, twice   a6 in the last one
;   a5 pairs of whole columns - 1   d2 shift to the right   d3 32 - d2   d6 what is left over of the 32 pixels before   d7 bits 16-31 lines - 1
t3_rows:
	movea.l  buffer_addr(a6),a0
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d6
	movea.w  d6,a3
	mulu.w   d6,d3
	adda.l   d3,a1
	moveq    #15,d1
	and.w    d2,d1                            ; d1 first pixel in its column
	lsr.w    #4,d2
	move.w   r_planes(a6),d0                  ; 1, 3, 7
	addq.w   #1,d0
	add.w    d0,d0                            ; d0 bytes in a column
	mulu.w   d0,d2
	adda.l   d2,a1                            ; a1 first column
	add.w    d1,d4                            ; d4 pixels from there to the end
	moveq    #-1,d3
	lsr.w    d1,d3
	not.w    d3
	move.w   d3,d6
	swap     d3
	move.w   d6,d3
	movea.l  d3,a4                            ; a4 left
	moveq    #15,d6
	and.w    d4,d6
	beq.s    t3_rows_full
	moveq    #-1,d3
	lsr.w    d6,d3
	bra.s    t3_rows_right
t3_rows_full:
	moveq    #0,d3
t3_rows_right:
	move.w   d3,d6
	swap     d3
	move.w   d6,d3                            ; d3 right
	subq.w   #1,d4
	lsr.w    #4,d4                            ; d4 last column
	bne.s    t3_rows_more
	move.l   a4,d6                            ; a single one: both edges
	or.l     d6,d3
t3_rows_more:
	movea.l  d3,a6
	subq.w   #1,d5
	swap     d5
	move.l   d5,d7                            ; d7 lines - 1 in the upper half
	; bytes read and written in a line
	move.w   d4,d3
	addq.w   #1,d3
	mulu.w   d3,d0
	suba.w   d0,a3
	; which loop?  0 one column, 1 two, 2 an odd number, 3 an even number
	movea.l  tf_regs+12(sp),a2                ; (workstation)
	move.w   r_planes(a2),d0
	move.b   tr_kinds(pc,d0.w),d0             ; 0, 16, 32
	tst.w    wr_mode(a2)
	beq.s    t3_rows_mode
	addq.w   #8,d0
t3_rows_mode:
	moveq    #0,d3
	move.w   d4,d3
	cmpi.w   #2,d4
	bcs.s    t3_rows_loop
	moveq    #1,d3
	and.w    d4,d3
	addq.w   #2,d3
t3_rows_loop:
	add.w    d3,d3
	add.w    d3,d0
	move.w   d4,d3
	addq.w   #1,d3
	add.w    d3,d3                            ; bytes read in a line
	movea.w  #256,a2
	suba.w   d3,a2
	lsr.w    #1,d4                            ; pairs in front of the last one or two columns
	subq.w   #2,d4                            ; without the first one, - 1
	btst     #3,d0
	beq.s    t3_rows_count
	addq.w   #1,d4                            ; transparent: the first is like the others
t3_rows_count:
	movea.w  d4,a5
	move.w   d1,d2
	moveq    #32,d3
	sub.w    d2,d3
	move.w   tr_loops(pc,d0.w),d0
	jmp      tr_loops(pc,d0.w)
tr_kinds:	dc.b     0,0,0,16,0,0,0,32
tr_loops:
	dc.w     tr_2r1-tr_loops,tr_2r2-tr_loops,tr_2ro-tr_loops,tr_2re-tr_loops
	dc.w     tr_2t1-tr_loops,tr_2t2-tr_loops,tr_2to-tr_loops,tr_2te-tr_loops
	dc.w     tr_4r1-tr_loops,tr_4r2-tr_loops,tr_4ro-tr_loops,tr_4re-tr_loops
	dc.w     tr_4t1-tr_loops,tr_4t2-tr_loops,tr_4to-tr_loops,tr_4te-tr_loops
	dc.w     tr_8r1-tr_loops,tr_8r2-tr_loops,tr_8ro-tr_loops,tr_8re-tr_loops
	dc.w     tr_8t1-tr_loops,tr_8t2-tr_loops,tr_8to-tr_loops,tr_8te-tr_loops

; (The loops themselves: trloops.inc)
	TRLOOPS  2,tr
	TRLOOPS  4,tr
	TRLOOPS  8,tr

; a character above 255 among the two in d3.   d4 is used
f3_above:
	move.w   #255,d4
	cmp.w    d4,d3
	bls.s    f3_above2
	move.w   t_unknown_index(a6),d3
f3_above2:
	swap     d3
	cmp.w    d4,d3
	bls.s    f3_above3
	move.w   t_unknown_index(a6),d3
f3_above3:
	swap     d3
	rts
	BSS
	CNOP     0,16
glyphs_c8:	ds.b     2048                     ; init_f3
glyphs_c16:	ds.b     4096
glyphs_n16:	ds.b     4096                     ; the 8x16 font, the lines of a letter one after the other
tb_on:	ds.w     1                                ; not 0: t3_blit for colours
tr_on:	ds.w     1                                ; and t3_rows for black
	TEXT
	mc68000
