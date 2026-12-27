; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; exp030.s - one-plane pictures (text buffers, icons) to the screen on a 68020 or 68030. Part of EVDI. New code, 25 December 2026.
; Tried by cpu_text and cpu_expblt (cpu68.s), with the same registers and the same Z flag. Replace on white, transparent and xor, any
; colour, one, two and four planes. The rules are those of blit030.s: no reading between two writes that could follow each other, and
; the work on the next long while a write is on its way.
;   Replace: the columns that are covered from side to side first, then what is left at the two edges, each going down the screen.
;   Transparent, xor: only words with something in them are touched, so the edges need nothing special but a mask.
; The loops read up to eight bytes before and behind a line of the picture. In our own text buffer that does no harm. Pictures from
; anywhere else are put into ex_buf first; that also gets the reading over with where it is slow.

	mc68020

EX_BUF	EQU      2048                     ; bytes
EX_ROOM	EQU      8                        ; free bytes at both ends of it

ex_back:
	movem.l  (sp)+,d0-d5/a0/a2/a6
ex_no:
	andi.b   #$fb,ccr                         ; Z clear
	rts
ex_done:
	movem.l  (sp)+,d0-d5/a0/a2/a6
	cmp.w    d0,d0                            ; Z set
	rts

; a finished text buffer:   a0 buffer   a2 bytes in a line   d0/d1 first pixel and line in it   d2/d3 x/y   d4/d5 width-1/height-1
ex_text:
	move.w   wr_mode(a6),d6                   ; d6 replace, transparent, xor
	cmpi.w   #2,d6
	bhi.s    ex_no
	tst.w    bitmap_width(a6)
	bne.s    ex_no
	move.w   r_planes(a6),d7
	cmpi.w   #3,d7
	bhi.s    ex_no
	cmpi.w   #2,d7
	beq.s    ex_no
	movem.l  d0-d5/a0/a2/a6,-(sp)
	move.w   a2,d7
	mulu.w   d7,d1
	adda.l   d1,a0
	movea.l  v_bas_ad.w,a1
	movea.w  BYTES_LIN.w,a3
	move.w   a3,d7
	mulu.w   d7,d3
	adda.l   d3,a1
	move.w   t_color(a6),d1
	move.w   r_planes(a6),d3
	lea      color_map_tab,a4
	move.b   0(a4,d1.w),d7                    ; d7 the plane bits of the colour
	movea.l  buffer_addr(a6),a4               ; really in the text buffer? One letter may come right out of a font
	cmpa.l   a4,a0
	bcs.s    ex_copy
	adda.l   buffer_len(a6),a4
	cmpa.l   a4,a0
	bcc.s    ex_copy
	bsr      ex_go
	beq.s    ex_done
	bra.s    ex_back

; vrt_cpyfm, with the r_ values:   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1
ex_icon:
	move.w   r_wmode(a6),d6
	beq.s    ex_i_replace
	cmpi.w   #2,d6
	bhi.s    ex_no
	bra.s    ex_i_planes
ex_i_replace:
	tst.w    r_bgcol(a6)                      ; only on white
	bne      ex_no
ex_i_planes:
	move.w   r_dplanes(a6),d7
	cmpi.w   #3,d7
	bhi      ex_no
	cmpi.w   #2,d7
	beq      ex_no
	movem.l  d0-d5/a0/a2/a6,-(sp)
	movea.l  r_saddr(a6),a0
	movea.w  r_swidth(a6),a2
	move.w   a2,d7
	mulu.w   d7,d1
	adda.l   d1,a0
	movea.l  r_daddr(a6),a1
	movea.w  r_dwidth(a6),a3
	move.w   a3,d7
	mulu.w   d7,d3
	adda.l   d3,a1
	move.w   r_fgcol(a6),d1
	move.w   r_dplanes(a6),d3
	lea      color_map_tab,a4
	move.b   0(a4,d1.w),d7

; Into the buffer with it, as many lines at a time as go in.   a0/a1 first lines   a2/a3 bytes in a line   d0/d2 x   d3 planes-1
; d4/d5 width-1/height-1   d6 mode   d7 plane bits
ex_copy:
	move.w   d0,d1
	lsr.w    #4,d1
	add.w    d1,d1
	adda.w   d1,a0                            ; a0 first word
	and.w    #15,d0                           ; d0 first pixel in it
	move.w   d0,d1
	add.w    d4,d1
	lsr.w    #4,d1                            ; d1 words in a line - 1
	movea.w  d1,a5                            ; a5 the same
	addq.w   #2,d1
	and.w    #$fffe,d1
	add.w    d1,d1                            ; d1 bytes of a line in the buffer: longs
	movea.w  d1,a4                            ; a4 the same
	addq.w   #1,d5
	mulu.w   d5,d1
	cmpi.l   #EX_BUF-2*EX_ROOM,d1
	bhi.s    ex_bands
	subq.w   #1,d5
	bsr.s    ex_band
	beq      ex_done
	bra      ex_back
ex_bands:                                         ; d5 lines
	move.l   r_daddr(a6),d1                   ; not onto itself in several steps
	cmp.l    r_saddr(a6),d1
	beq      ex_back
	move.l   a4,-(sp)
	move.l   #EX_BUF-2*EX_ROOM,d1
	divu.w   2(sp),d1                         ; lines in one go
	addq.l   #4,sp
	and.l    #$ffff,d1
	beq      ex_back
	exg      d1,d5                            ; d1 lines to do   d5 lines in one go
ex_band_loop:
	cmp.w    d5,d1
	bcc.s    ex_band_all
	move.w   d1,d5
ex_band_all:
	movem.l  d0-d7/a0-a6,-(sp)
	subq.w   #1,d5
	bsr.s    ex_band
	bne.s    ex_band_fail
	movem.l  (sp)+,d0-d7/a0-a6
	sub.w    d5,d1
	beq      ex_done
	movem.l  d1/d5,-(sp)
	move.w   a2,d1
	mulu.w   d5,d1
	adda.l   d1,a0
	move.w   a3,d1
	mulu.w   d5,d1
	adda.l   d1,a1
	movem.l  (sp)+,d1/d5
	bra.s    ex_band_loop
ex_band_fail:                                     ; (only at the first one: it does not depend on the lines)
	movem.l  (sp)+,d0-d7/a0-a6
	bra      ex_back

; a5 words in a line - 1   a4 bytes of a line in the buffer. The lines to the buffer, from there to the screen
ex_band:
	movem.l  d0/d2-d7/a1/a4,-(sp)
	lea      ex_buf+EX_ROOM,a1
	cmpa.w   #1,a5
	bne.s    exb_any
	cmpa.w   #4,a2
	bne.s    exb_step
	addq.w   #1,d5                            ; 32 pixels in 32: all of it at one go
	move.w   d5,d6
	and.w    #7,d6
	lsr.w    #3,d5
	bra.s    exb_8
exb_8loop:
	movem.l  (a0)+,d0-d4/d7/a2/a4
	movem.l  d0-d4/d7/a2/a4,(a1)
	lea      32(a1),a1
exb_8:
	dbra     d5,exb_8loop
	bra.s    exb_1
exb_1loop:
	move.l   (a0)+,(a1)+
exb_1:
	dbra     d6,exb_1loop
	bra.s    exb_done
exb_step:                                         ; 32 pixels out of something wider
	addq.w   #1,d5
	lsr.w    #1,d5
	bcc.s    exb_2
	move.l   (a0),(a1)+
	adda.l   a2,a0
	bra.s    exb_2
exb_2loop:
	move.l   (a0),d0
	move.l   0(a0,a2.l),d1
	lea      0(a0,a2.l*2),a0
	move.l   d0,(a1)+
	move.l   d1,(a1)+
exb_2:
	dbra     d5,exb_2loop
	bra.s    exb_done
exb_any:
	move.w   a5,d1
	addq.w   #1,d1
	move.w   d1,d2
	add.w    d2,d2
	suba.w   d2,a2                            ; from the end of a line to the next
	lsr.w    #1,d1                            ; longs; carry: and a word
	scs      d2
	move.w   d1,d3
exb_line:
	move.w   d3,d1
	bra.s    exb_long
exb_loop:
	move.l   (a0)+,(a1)+
exb_long:
	dbra     d1,exb_loop
	tst.b    d2
	beq.s    exb_next
	move.w   (a0)+,(a1)+
	addq.l   #2,a1
exb_next:
	adda.l   a2,a0
	dbra     d5,exb_line
exb_done:
	movem.l  (sp)+,d0/d2-d7/a1/a4
	lea      ex_buf+EX_ROOM,a0
	movea.l  a4,a2

; The picture is where it can be read freely.   a0/a1 first lines   a2/a3 bytes in a line   d0/d2 x   d3 planes-1   d4/d5 width-1/height-1
; d6 mode   d7 plane bits.   Z set when done. All registers are used
ex_go:
	tst.w    d3
	bne.s    exg_planes
	tst.w    d6
	bne.s    exg_planes
	btst     #0,d7                            ; one plane, replace, black: a plain copy
	beq      ex_no
	move.w   d0,d1
	lsr.w    #4,d1
	add.w    d1,d1
	adda.w   d1,a0
	move.w   d2,d1
	lsr.w    #4,d1
	add.w    d1,d1
	adda.w   d1,a1
	moveq    #15,d7
	and.w    d7,d0
	and.w    d7,d2
	move.w   d0,d1
	add.w    d4,d1
	lsr.w    #4,d1
	add.w    d2,d4
	moveq    #0,d3
	move.w   d4,d3
	and.w    d7,d4
	lsr.w    #4,d3
	moveq    #1,d6
	bsr      cp_run                           ; blit030.s
	cmp.w    d0,d0
	rts
exg_planes:
	lea      -EXF_SIZE(sp),sp
	moveq    #0,d1
	move.b   ex_bytes(pc,d3.w),d1
	move.w   d2,d3
	lsr.w    #4,d3
	lsl.w    d1,d3
	adda.w   d3,a1                            ; a1 first column
	move.w   d1,exf_bytes(sp)
	moveq    #15,d3
	and.w    d3,d2                            ; d2 first pixel in it
	add.w    d2,d4
	and.w    d4,d3                            ; d3 last pixel in the last column
	lsr.w    #4,d4                            ; d4 columns - 1
	sub.w    d2,d0                            ; where in the picture does the first column start? That may be before it
	move.w   d0,d1
	asr.w    #4,d1
	add.w    d1,d1
	adda.w   d1,a0
	and.w    #15,d0
	move.w   a2,d1                            ; lines of longs: start on a long
	and.w    #2,d1
	bne.s    exg_word
	move.w   a0,d1
	and.w    #2,d1
	beq.s    exg_word
	subq.l   #2,a0
	add.w    #16,d0                           ; d0 first pixel after a0, 0 to 31
exg_word:
	movem.l  a0-a3,exf_a0(sp)
	move.w   d5,exf_lines(sp)
	; the colour: two planes to a long
	moveq    #0,d1
	lsr.w    #1,d7
	subx.w   d1,d1
	swap     d1
	lsr.w    #1,d7
	subx.w   d5,d5
	move.w   d5,d1
	move.l   d1,exf_fg01(sp)
	lsr.w    #1,d7
	subx.w   d5,d5
	swap     d5
	lsr.w    #1,d7
	subx.w   d7,d7
	move.w   d7,d5
	move.l   d5,exf_fg23(sp)
	lea      hw_first,a4
	move.w   0(a4,d2.w*2),d2                  ; d2 first mask
	move.w   hw_last-hw_first(a4,d3.w*2),d3   ; d3 last one
	subq.w   #1,d6
	bpl      exo

; Replace, two or four planes: what is left of the first and the last column goes on its own
	move.w   d0,exf_pixel(sp)
	move.w   d4,exf_columns(sp)
	bne.s    exr_wide
	and.w    d3,d2                            ; only one column
	moveq    #0,d1
	bsr      ex_strip
	bra      exr_done
exr_wide:
	moveq    #0,d1                            ; d1 first full column
	addq.w   #1,d4                            ; d4 how many
	cmpi.w   #-1,d2
	beq.s    exr_left_full
	move.w   d3,exf_last(sp)
	bsr      ex_strip
	move.w   exf_last(sp),d3
	move.w   exf_columns(sp),d4
	moveq    #1,d1
exr_left_full:
	cmpi.w   #-1,d3
	beq.s    exr_middle
	subq.w   #1,d4
	move.w   d4,exf_full(sp)
	move.w   d1,exf_first(sp)
	move.w   d3,d2
	move.w   exf_columns(sp),d1
	bsr      ex_strip
	move.w   exf_full(sp),d4
	move.w   exf_first(sp),d1
exr_middle:
	tst.w    d4
	beq.s    exr_done
	bsr      ex_middle
exr_done:
	lea      EXF_SIZE(sp),sp
	cmp.w    d0,d0
	rts
ex_bytes:	dc.b     1,2,0,3                          ; by planes - 1: words to bytes

; on the stack; seen from below a bsr there are four bytes more
exf_a0	EQU      0
exf_a1	EQU      4
exf_a2	EQU      8
exf_a3	EQU      12
exf_fg01	EQU      16
exf_fg23	EQU      20
exf_bytes	EQU      24                       ; 1, 2, 3: columns to bytes
exf_lines	EQU      26                       ; - 1
exf_pixel	EQU      28                       ; first pixel of the first column after a0
exf_columns	EQU      30                       ; - 1
exf_last	EQU      32
exf_full	EQU      34
exf_first	EQU      36
exf_units	EQU      38
EXF_SIZE	EQU      40

; Part of one column, going down: d1 which column, d2 mask. Two or four planes
ex_strip:
	movem.l  exf_a0+4(sp),a0-a3
	move.w   exf_pixel+4(sp),d7
	move.w   d7,d3
	lsr.w    #4,d3
	add.w    d1,d3
	add.w    d3,d3
	adda.w   d3,a0                            ; a0 the word it starts in
	and.w    #15,d7                           ; d7 first pixel there
	move.w   exf_bytes+4(sp),d3
	lsl.w    d3,d1
	adda.w   d1,a1                            ; a1 the column
	subq.w   #2,d3
	bne      exs_4
	move.l   exf_fg01+4(sp),d4
	move.w   exf_lines+4(sp),d3
	cmpi.w   #$00ff,d2                        ; whole bytes: no need to look at what is there
	beq.s    exs_2right
	cmpi.w   #$ff00,d2
	beq.s    exs_2left
	move.w   d2,d6
	swap     d6
	move.w   d2,d6                            ; d6 mask for both planes
	move.l   (a0),d0
	adda.l   a2,a0
	move.l   (a1),d1
	bra.s    exs_2in
exs_2loop:
	move.l   (a0),d0
	adda.l   a2,a0
	move.l   0(a1,a3.l),d1                    ; the next line
	move.l   d5,(a1)
	adda.l   a3,a1
exs_2in:
	lsl.l    d7,d0
	move.l   d0,d5
	swap     d5
	move.w   d5,d0                            ; twice
	and.l    d4,d0
	move.l   d1,d5
	eor.l    d5,d0
	and.l    d6,d0
	eor.l    d0,d5
	dbra     d3,exs_2loop
	move.l   d5,(a1)
	rts
exs_2right:
	move.l   d4,d5
	swap     d5                               ; d5 for the first plane, d4 for the second
exs_2rloop:
	move.l   (a0),d0
	adda.l   a2,a0
	lsl.l    d7,d0
	swap     d0
	move.b   d0,d1
	and.b    d5,d0
	and.b    d4,d1
	move.b   d0,1(a1)
	move.b   d1,3(a1)
	adda.l   a3,a1
	dbra     d3,exs_2rloop
	rts
exs_2left:
	move.l   d4,d5
	swap     d5
	addq.w   #8,d7
exs_2lloop:
	move.l   (a0),d0
	adda.l   a2,a0
	rol.l    d7,d0
	move.b   d0,d1
	and.b    d5,d0
	and.b    d4,d1
	move.b   d0,(a1)
	move.b   d1,2(a1)
	adda.l   a3,a1
	dbra     d3,exs_2lloop
	rts

exs_4:                                            ; four planes
	movea.l  exf_fg01+4(sp),a4
	movea.l  exf_fg23+4(sp),a5
	move.w   exf_lines+4(sp),d3
	cmpi.w   #$00ff,d2
	beq.s    exs_4right
	cmpi.w   #$ff00,d2
	beq.s    exs_4left
	move.w   d2,d6
	swap     d6
	move.w   d2,d6
exs_4loop:
	move.l   (a0),d0
	adda.l   a2,a0
	movem.l  (a1),d1-d2
	lsl.l    d7,d0
	move.l   d0,d5
	swap     d5
	move.w   d5,d0
	move.l   d0,d5
	move.l   a4,d4
	and.l    d4,d0
	eor.l    d1,d0
	and.l    d6,d0
	eor.l    d0,d1
	move.l   d1,(a1)
	move.l   a5,d4
	and.l    d4,d5
	eor.l    d2,d5
	and.l    d6,d5
	eor.l    d5,d2
	move.l   d2,4(a1)
	adda.l   a3,a1
	dbra     d3,exs_4loop
	rts
exs_4right:
	addq.l   #1,a1
	bra.s    exs_4bytes
exs_4left:
	subq.w   #8,d7                            ; (the same turn, a byte less)
	and.w    #31,d7
exs_4bytes:
	add.w    #16,d7
	move.l   a4,d4                            ; d4/d5 for plane 1 and 3 in their low bytes, d1/d2 for plane 0 and 2
	move.l   a5,d5
	move.l   d4,d1
	swap     d1
	move.l   d5,d2
	swap     d2
exs_4bloop:
	move.l   (a0),d0
	adda.l   a2,a0
	rol.l    d7,d0
	move.b   d0,d6
	and.b    d1,d6
	move.b   d6,(a1)
	move.b   d0,d6
	and.b    d4,d6
	move.b   d6,2(a1)
	move.b   d0,d6
	and.b    d2,d6
	move.b   d6,4(a1)
	and.b    d5,d0
	move.b   d0,6(a1)
	adda.l   a3,a1
	dbra     d3,exs_4bloop
	rts

; the next 32 pixels into d4: what is left of the long before is in a6 and at the top. d0 is used
EXNEXT	MACRO
	move.l   (a0)+,d0
	EXNEXT1
	ENDM
EXNEXT1	MACRO
	move.l   d0,d4                            ; (no rotates: see CPSHIFT in blit030.s)
	lsl.l    d6,d0
	lsr.l    d7,d4
	add.l    a6,d4
	movea.l  d0,a6
	ENDM
; the first long of a line, d0: only the rest
EXREST	MACRO
	lsl.l    d6,d0
	movea.l  d0,a6
	ENDM
; two words in d4: the first one twice in d4, the second one twice in d5. \1 is used
EXTWICE	MACRO
	move.l   d4,d5
	swap     d5
	move.w   d4,\1
	move.w   d5,d4
	move.w   \1,d5
	ENDM

; d0 first pixel wanted, 0 to 47, after a0: a0, d6 and d7 for EXNEXT
ex_stream:
	cmpi.w   #32,d0
	bcs.s    exst_near
	addq.l   #4,a0
	sub.w    #32,d0
exst_near:
	moveq    #32,d7                           ; d7 how far to the right, d6 the rest to the left
	sub.w    d0,d7
	move.w   d0,d6
	bne.s    exst_shift
	moveq    #0,d7                            ; it starts on a long: the one before is read, but nothing of it is used
	moveq    #32,d6
	subq.l   #4,a0
exst_shift:
	rts

; Full columns: d1 the first one, d4 how many. Two or four planes, replace
ex_middle:
	movem.l  exf_a0+4(sp),a0-a3
	move.w   exf_bytes+4(sp),d3
	move.w   d1,d0
	lsl.w    d3,d1
	adda.w   d1,a1
	lsl.w    #4,d0
	add.w    exf_pixel+4(sp),d0
	bsr.s    ex_stream
	moveq    #0,d1
	move.w   d4,d1
	lsl.w    d3,d1
	suba.l   d1,a3                            ; from the end of a line to the next
	move.w   d4,d1
	addq.w   #3,d1                            ; longs read in a line: one, and one for two columns
	lsr.w    #1,d1
	add.w    d1,d1
	add.w    d1,d1
	suba.w   d1,a2
	move.w   d4,d1
	lsr.w    #1,d1                            ; d1 pairs of columns; carry: and one more
	scs      d2
	move.w   exf_lines+4(sp),d5
	movea.l  exf_fg01+4(sp),a4
	subq.w   #3,d3
	beq      exm_4
	move.w   d1,d3                            ; a5: bits 0-15 pairs after the first one, bit 31 one more column
	subq.w   #1,d3
	bmi.s    exm_2one
	ext.w    d2
	swap     d2
	move.w   d3,d2
	movea.l  d2,a5
	move.w   d5,d3                            ; d3 upper half: lines - 1
	swap     d3
	bra.s    exm_2

; only one column
exm_2one:
	move.w   d5,d3
exm_2oloop:
	move.l   (a0)+,d0
	EXREST
	EXNEXT
	move.l   d4,d5
	swap     d5
	move.w   d5,d4
	move.l   a4,d2
	and.l    d2,d4
	move.l   d4,(a1)+
	adda.l   a2,a0
	adda.l   a3,a1
	dbra     d3,exm_2oloop
	rts

	CNOP     0,16
exm_2line:
	move.l   (a0)+,d0
	move.l   (a0)+,d1
	move.l   d5,(a1)+                         ; the last column of the line before
	adda.l   a3,a1
	bra.s    exm_2go
exm_2:
	move.l   (a0)+,d0
	move.l   (a0)+,d1
exm_2go:
	EXREST
	move.l   d1,d0
	EXNEXT1
	EXTWICE  d1
	move.l   a4,d1
	and.l    d1,d4
	and.l    d1,d5
	move.l   d4,(a1)+
	move.w   a5,d3
	lsr.w    #1,d3
	bcc.s    exm_2count
	move.l   (a0)+,d0
	move.l   d5,(a1)+
	EXNEXT1
	EXTWICE  d1
	move.l   a4,d1
	and.l    d1,d4
	and.l    d1,d5
	move.l   d4,(a1)+
	bra.s    exm_2count
exm_2loop:                                        ; four columns
	move.l   (a0)+,d0
	move.l   (a0)+,d2
	move.l   d5,(a1)+
	EXNEXT1
	EXTWICE  d1
	move.l   a4,d1
	and.l    d1,d4
	and.l    d1,d5
	move.l   d4,(a1)+
	move.l   d5,(a1)+
	move.l   d2,d0
	EXNEXT1
	EXTWICE  d1
	move.l   a4,d1
	and.l    d1,d4
	and.l    d1,d5
	move.l   d4,(a1)+
exm_2count:
	dbra     d3,exm_2loop
	move.l   a5,d2
	bpl.s    exm_2next
	move.l   (a0)+,d0                         ; one more
	move.l   d5,(a1)+
	EXNEXT1
	move.l   d4,d5
	swap     d5
	move.w   d5,d4
	move.l   a4,d5
	and.l    d4,d5
exm_2next:
	adda.l   a2,a0
	sub.l    #$10000,d3
	bpl      exm_2line
	move.l   d5,(a1)
	rts

exm_4:                                            ; d1 pairs   d2 one more column   d5 lines - 1
	movea.l  exf_fg23+4(sp),a5
	move.w   d1,exf_full+4(sp)
	move.b   d2,exf_first+4(sp)
	move.w   d5,exf_units+4(sp)
exm_4line:
	move.l   (a0)+,d0
	EXREST
	move.w   exf_full+4(sp),d3
	bra.s    exm_4count
exm_4loop:
	EXNEXT
	EXTWICE  d1
	move.l   a4,d1
	move.l   a5,d2
	and.l    d4,d1
	and.l    d2,d4
	move.l   d1,(a1)+
	move.l   d4,(a1)+
	move.l   a4,d1
	and.l    d5,d1
	and.l    d2,d5
	move.l   d1,(a1)+
	move.l   d5,(a1)+
exm_4count:
	dbra     d3,exm_4loop
	tst.b    exf_first+4(sp)
	beq.s    exm_4next
	EXNEXT
	move.l   d4,d5
	swap     d5
	move.w   d5,d4
	move.l   a4,d1
	and.l    d4,d1
	move.l   a5,d2
	and.l    d2,d4
	move.l   d1,(a1)+
	move.l   d4,(a1)+
exm_4next:
	adda.l   a2,a0
	adda.l   a3,a1
	subq.w   #1,exf_units+4(sp)
	bpl.s    exm_4line
	rts

; Transparent (d6 0) and xor (1).   d0 first pixel after a0   d2/d3 masks   d4 columns - 1
exo:
	swap     d2
	move.w   #$ffff,d2
	movea.l  d2,a4                            ; a4 mask for the first two columns
	lsr.w    #1,d4                            ; d4 pairs of columns - 1
	bcc.s    exo_even
	swap     d3                               ; the last column is the second of a pair
	move.w   #$ffff,d3
	swap     d3
	bra.s    exo_last
exo_even:
	swap     d3
	clr.w    d3
exo_last:
	movea.l  d3,a5                            ; a5 mask for the last two
	tst.w    d4
	bne.s    exo_set
	and.l    d3,d2                            ; only two columns or one
	movea.l  d2,a4
exo_set:
	move.w   d4,exf_units(sp)
	move.w   d6,d5                            ; d5 mode
	bsr      ex_stream
	moveq    #0,d1
	move.w   d4,d1
	addq.w   #1,d1
	move.w   exf_bytes(sp),d3
	move.l   d1,d2
	addq.w   #1,d2
	add.w    d2,d2
	add.w    d2,d2
	suba.w   d2,a2                            ; a2 longs read in a line: one more than pairs
	lsl.w    d3,d1
	add.w    d1,d1
	suba.w   d1,a3
	move.w   exf_lines(sp),d3
	swap     d3
	subq.w   #2,exf_bytes(sp)
	bmi.s    exo_1
	bne.s    exo_4
	tst.w    d5
	bne.s    exo_2x
	move.l   exf_fg01(sp),d1                  ; black, white, or a colour
	beq.s    exo_2a
	not.l    d1
	beq.s    exo_2o
	bsr      exo_keep
	tst.w    exf_fg01(sp)
	bsr.s    exo_plane2
	bsr      exo_back
	addq.l   #2,a1
	tst.w    exf_fg01+2(sp)
	bsr.s    exo_plane2
	bra      exo_done
exo_plane2:
	beq      exw_a4
	bra      exw_o4
exo_2o:
	bsr      exl_o2
	bra.s    exo_done
exo_2a:
	bsr      exl_a2
	bra.s    exo_done
exo_2x:
	bsr      exl_x2
	bra.s    exo_done
exo_1:
	tst.w    d5
	bne.s    exo_1x
	tst.w    exf_fg01(sp)
	beq.s    exo_1a
	bsr      exw_o2
	bra.s    exo_done
exo_1a:
	bsr      exw_a2
	bra.s    exo_done
exo_1x:
	bsr      exw_x2
exo_done:
	lea      EXF_SIZE(sp),sp
	cmp.w    d0,d0
	rts
exo_4:
	tst.w    d5
	bne.s    exo_4x
	move.l   exf_fg01(sp),d1
	move.l   d1,d2
	or.l     exf_fg23(sp),d2
	beq.s    exo_4a
	and.l    exf_fg23(sp),d1
	not.l    d1
	beq.s    exo_4o
	bsr      exo_keep
	tst.w    exf_fg01(sp)
	bsr.s    exo_plane4
	bsr      exo_back
	addq.l   #2,a1
	tst.w    exf_fg01+2(sp)
	bsr.s    exo_plane4
	bsr      exo_back
	addq.l   #4,a1
	tst.w    exf_fg23(sp)
	bsr.s    exo_plane4
	bsr      exo_back
	addq.l   #6,a1
	tst.w    exf_fg23+2(sp)
	bsr.s    exo_plane4
	bra.s    exo_done
exo_plane4:
	beq      exw_a8
	bra      exw_o8
exo_4o:
	bsr      exl_o4
	bra.s    exo_done
exo_4a:
	bsr      exl_a4
	bra.s    exo_done
exo_4x:
	bsr      exl_x4
	bra.s    exo_done
exo_keep:                                         ; for the next plane
	move.l   a0,exf_a0+4(sp)
	move.l   d3,exf_a2+4(sp)
	rts
exo_back:
	movem.l  exf_a0+4(sp),a0-a1
	move.l   exf_a2+4(sp),d3
	rts

; The loops: a0/a1   a2/a3 from the end of a line to the next   a4/a5 masks for the first and last pair of columns   d3 upper half lines - 1
; exf_units pairs - 1.   \1 label   \2 0 or, 1 and not, 2 exclusive or   \3 planes: 2, 4: all of them at once
;   \4 0, or the bytes from one word of a plane to the next: only this plane
EXOPL	MACRO                                     ; \1 operation   \2 register   \3 where
	IFEQ     \1
	or.l     \2,\3
	ENDC
	IFEQ     \1-1
	and.l    \2,\3
	ENDC
	IFEQ     \1-2
	eor.l    \2,\3
	ENDC
	ENDM
EXOPW	MACRO
	IFEQ     \1
	or.w     \2,\3
	ENDC
	IFEQ     \1-1
	and.w    \2,\3
	ENDC
	IFEQ     \1-2
	eor.w    \2,\3
	ENDC
	ENDM
EXOUT	MACRO
	tst.l    d4
	beq.s    .none\@
	IFEQ     \4
	EXTWICE  d1
	tst.l    d4
	beq.s    .second\@
	IFEQ     \2-1
	not.l    d4
	ENDC
	EXOPL    \2,d4,(a1)
	IFEQ     \3-4
	EXOPL    \2,d4,4(a1)
	ENDC
.second\@:
	tst.l    d5
	beq.s    .none\@
	IFEQ     \2-1
	not.l    d5
	ENDC
	EXOPL    \2,d5,\3*2(a1)
	IFEQ     \3-4
	EXOPL    \2,d5,12(a1)
	ENDC
	ELSE
	move.w   d4,d5
	beq.s    .first\@
	IFEQ     \2-1
	not.w    d5
	ENDC
	EXOPW    \2,d5,\4(a1)
.first\@:
	swap     d4
	tst.w    d4
	beq.s    .none\@
	IFEQ     \2-1
	not.w    d4
	ENDC
	EXOPW    \2,d4,(a1)
	ENDC
.none\@:
	IFEQ     \4
	lea      \3*4(a1),a1
	ELSE
	lea      \4*2(a1),a1
	ENDC
	ENDM
EXLOOP	MACRO
	CNOP     0,16
\1:
	move.l   (a0)+,d0
	EXREST
	EXNEXT
	move.l   a4,d1
	and.l    d1,d4
	move.w   exf_units+4(sp),d3
	beq      \1_end
	EXOUT    \1,\2,\3,\4
	subq.w   #1,d3
	beq.s    \1_last
\1_loop:
	EXNEXT
	EXOUT    \1,\2,\3,\4
	subq.w   #1,d3
	bne.s    \1_loop
\1_last:
	EXNEXT
	move.l   a5,d1
	and.l    d1,d4
\1_end:
	EXOUT    \1,\2,\3,\4
	adda.l   a2,a0
	adda.l   a3,a1
	sub.l    #$10000,d3
	bpl      \1
	rts
	ENDM

	EXLOOP   exl_o2,0,2,0
	EXLOOP   exl_a2,1,2,0
	EXLOOP   exl_x2,2,2,0
	EXLOOP   exl_o4,0,4,0
	EXLOOP   exl_a4,1,4,0
	EXLOOP   exl_x4,2,4,0
	EXLOOP   exw_o2,0,1,2
	EXLOOP   exw_a2,1,1,2
	EXLOOP   exw_x2,2,1,2
	EXLOOP   exw_o4,0,2,4
	EXLOOP   exw_a4,1,2,4
	EXLOOP   exw_o8,0,4,8
	EXLOOP   exw_a8,1,4,8

	mc68000

	BSS
	AL16
ex_buf:	ds.b     EX_BUF
	TEXT
