; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; plane030.s - one-plane pictures (icons, text buffers) to a screen with eight planes, for a 68030: the Falcon. Part of EVDI. New code, 26 December 2026.
; Before the blitter: that one reads the picture again and changes the screen word by word for each plane; here all planes of a word are done with one reading.
; hw_expblt and hw_text (blit.s) come here first when fx_on is set (deep.s): with eight planes, and with four for black text if there is no fast RAM. The loops are
; there for two planes as well, but the blitter is quicker with so few.
; Word column by word column, each from the top to the bottom; every loop is in the instruction cache.

	mc68020

; the frame
FX_LAST	EQU      0                                ; pixels of the last column
FX_ROWS	EQU      2                                ; lines - 1
FX_A0	EQU      4                                ; source and screen, top of the column
FX_A1	EQU      8
FX_A6	EQU      12
FX_COLS	EQU      16                               ; columns after this one
FX_STEP	EQU      18                               ; bytes from one to the next
FX_MODE	EQU      20
FX_FG	EQU      22                               ; plane bits of the two colours
FX_BG	EQU      24
FX_PLANES	EQU      26                               ; all planes
FX_KIND	EQU      28                               ; 0, 2, 4 for two, four, eight planes
FX_TAB	EQU      30                               ; for each long: the bits of the colour, or what to do with a picture (and, exclusive or)
FX_SIZE	EQU      FX_TAB+32

; vrt_cpyfm:   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values.   Z set: done
fx_no:
	jmp      hw_expblt2                       ; blit.s
fx_expblt:
	cmpi.w   #3,d5                            ; three lines or less: setting up the columns would take longer
	bcs.s    fx_no
	move.w   r_dplanes(a6),d7
	cmpi.w   #7,d7
	bne.s    fx_no
	move.b   fx_kinds(pc,d7.w),d7
	bmi.s    fx_no
	lea      -FX_SIZE(sp),sp
	andi.w   #$ff,d7
	move.w   d7,FX_KIND(sp)
	movea.l  r_saddr(a6),a0
	movea.l  r_daddr(a6),a1
	movea.w  r_swidth(a6),a3
	movea.w  r_dwidth(a6),a5
	lea      color_map_tab,a4
	moveq    #3,d7
	and.w    r_wmode(a6),d7
	move.w   d7,FX_MODE(sp)
	moveq    #0,d6
	move.w   r_fgcol(a6),d7
	move.b   0(a4,d7.w),d6
	move.w   d6,FX_FG(sp)
	move.w   r_bgcol(a6),d7
	move.b   0(a4,d7.w),d6
	move.w   d6,FX_BG(sp)
	bra    fx_any
fx_kinds:	dc.b     -1,0,-1,2,-1,-1,-1,4             ; by planes - 1
	dc.b     -1,-1,-1,-1,-1,-1,-1,-1

; a finished text buffer:   the same, but the buffer in a0 and the bytes of its lines in a2
fx_tno:
	jmp      hw_text2
fx_text:
	tst.w    bitmap_width(a6)
	bne.s    fx_tno
	move.w   wr_mode(a6),d7
	cmpi.w   #BLACK,t_color(a6)
	bne.s    fx_tcolour
	tst.w    d7
	beq      fx_lines                         ; black, replace: most of what comes here
	cmpi.w   #2,d7
	bne.s    fx_tno                           ; black, transparent: the driver has good loops for it
fx_tcolour:
	cmpi.w   #3,d5
	bcs.s    fx_tno
	cmpi.w   #7,r_planes(a6)
	bne.s    fx_tno
	tst.w    d7                               ; large pieces in a colour, replace: the blitter
	bne.s    fx_tgo
	btst     #0,blitter+1
	beq.s    fx_tgo
	move.w   d4,d7
	lsr.w    #4,d7
	move.w   d5,d6
	addq.w   #1,d6
	mulu.w   d6,d7
	cmpi.w   #HWT_WORDS8,d7
	bcc.s    fx_tno
fx_tgo:
	move.w   r_planes(a6),d7
	move.b   fx_kinds(pc,d7.w),d7
	bmi.s    fx_tno
	lea      -FX_SIZE(sp),sp
	andi.w   #$ff,d7
	move.w   d7,FX_KIND(sp)
	movea.l  v_bas_ad.w,a1
	movea.w  a2,a3
	movea.w  BYTES_LIN.w,a5
	lea      color_map_tab,a4
	moveq    #0,d6
	move.w   t_color(a6),d7
	move.b   0(a4,d7.w),d6
	moveq    #3,d7
	and.w    wr_mode(a6),d7
	move.w   d7,FX_MODE(sp)
	move.w   d6,FX_FG(sp)
	clr.w    FX_BG(sp)
	subq.w   #3,d7
	bne.s    fx_any
	clr.w    FX_FG(sp)                        ; reverse transparent: what is round the letters gets the colour
	move.w   d6,FX_BG(sp)

fx_any:
	move.l   a6,FX_A6(sp)
	tst.w    d1
	beq.s    fx_line0
	move.w   a3,d6
	muls.w   d6,d1
	adda.l   d1,a0
fx_line0:
	move.w   a5,d6
	muls.w   d6,d3
	adda.l   d3,a1
	move.w   FX_KIND(sp),d6
	moveq    #15,d1
	and.w    d2,d1                            ; d1 first pixel in its word
	sub.w    d1,d0                            ; d0 pixel of the source for bit 15 of that word
	lsr.w    #4,d2
	move.w   fx_steps(pc,d6.w),d3
	move.w   d3,FX_STEP(sp)
	mulu.w   d3,d2
	adda.w   d2,a1                            ; a1 first word of the screen
	move.w   d0,d2
	asr.w    #4,d2
	add.w    d2,d2
	adda.w   d2,a0                            ; a0 two words of the source with the 16 pixels
	moveq    #15,d2
	and.w    d2,d0
	moveq    #16,d2
	sub.w    d0,d2                            ; d2 how far to the right they have to go
	moveq    #-1,d3
	lsr.w    d1,d3                            ; d3 pixels of the first word
	add.w    d1,d4
	moveq    #15,d1
	and.w    d4,d1
	move.w   #$8000,d0
	asr.w    d1,d0
	move.w   d0,FX_LAST(sp)
	lsr.w    #4,d4
	move.w   d4,FX_COLS(sp)
	bne.s    fx_wide
	and.w    d0,d3
fx_wide:
	move.w   d5,FX_ROWS(sp)
	movem.l  a0-a1,FX_A0(sp)
; which loop?
	move.w   fx_all(pc,d6.w),d0
	and.w    d0,FX_FG(sp)
	and.w    d0,FX_BG(sp)
	move.w   FX_FG(sp),d4                     ; d4 the colour
	moveq    #0,d7                            ; d7 which pixels: the ones
	move.w   FX_MODE(sp),d1
	beq.s    fx_replace
	subq.w   #2,d1
	beq.s    fx_xor
	bcs.s    fx_one
	moveq    #-1,d7                           ; the zeros
	move.w   FX_BG(sp),d4
fx_one:                                           ; one colour
	lea      fx_or(pc),a4
	cmp.w    d0,d4
	beq.s    fx_same
	lea      fx_and(pc),a4
	tst.w    d4
	beq.s    fx_same
	lea      FX_TAB(sp),a2
	move.l   a2,-(sp)
	moveq    #3,d1
fx_bits:
	lsr.w    #1,d4
	subx.w   d0,d0
	swap     d0
	lsr.w    #1,d4
	subx.w   d0,d0
	move.l   d0,(a2)+
	dbra     d1,fx_bits
	movea.l  (sp)+,a2
	lea      fx_colour(pc),a4
	bra.s    fx_same
fx_xor:
	lea      fx_eor(pc),a4
fx_same:
	adda.w   0(a4,d6.w),a4
	movea.l  a4,a6
	bra      fx_start
fx_steps:	dc.w     4,8,16
fx_all:	dc.w     3,15,255

fx_replace:
	move.w   FX_BG(sp),d5
	move.w   d5,d1
	eor.w    d4,d1                            ; d1 planes that have the picture in them, d5 turned round where the background is set
	lea      FX_TAB(sp),a2
	move.l   a2,-(sp)
	moveq    #3,d7
fx_ops:
	lsr.w    #1,d1
	subx.w   d0,d0
	swap     d0
	lsr.w    #1,d1
	subx.w   d0,d0
	move.l   d0,(a2)+
	lsr.w    #1,d5
	subx.w   d0,d0
	swap     d0
	lsr.w    #1,d5
	subx.w   d0,d0
	move.l   d0,(a2)+
	dbra     d7,fx_ops
	movea.l  (sp)+,a2
	lea      fx_put(pc),a4
	lea      fx_putm(pc),a6
	tst.w    FX_BG(sp)
	bne.s    fx_general
	cmp.w    fx_all(pc,d6.w),d4               ; black on white?
	beq.s    fx_plain
	lea      fx_white(pc),a4                  ; a colour on white
	lea      fx_whitem(pc),a6
	bra.s    fx_plain
fx_general:
	lea      fx_gen(pc),a4
	lea      fx_mask(pc),a6
fx_plain:
	adda.w   0(a4,d6.w),a4
	adda.w   0(a6,d6.w),a6

; a4 loop for whole words, a6 for the edges.   a0 source  a1 screen  a2 table  a3/a5 to the next line  d2 shift  d3 pixels to draw  d5 lines - 1  d7 inversion
fx_start:
	move.w   FX_ROWS(sp),d5
	cmpi.w   #-1,d3
	bne.s    fx_edge
	jsr      (a4)
	bra.s    fx_step
fx_edge:
	jsr      (a6)
fx_step:
	subq.w   #1,FX_COLS(sp)
	bmi.s    fx_exit
	movem.l  FX_A0(sp),a0-a1
	addq.l   #2,a0
	adda.w   FX_STEP(sp),a1
	movem.l  a0-a1,FX_A0(sp)
	moveq    #-1,d3
	tst.w    FX_COLS(sp)
	bne.s    fx_start
	move.w   FX_LAST(sp),d3
	bra.s    fx_start
fx_exit:
	movea.l  FX_A6(sp),a6
	lea      FX_SIZE(sp),sp
	cmp.w    d0,d0                            ; Z set
	rts

fx_put:	dc.w     fxp_2-fx_put,fxp_4-fx_put,fxp_8-fx_put
fx_putm:	dc.w     fxq_2-fx_putm,fxq_4-fx_putm,fxq_8-fx_putm
fx_white:	dc.w     fxw_2-fx_white,fxw_4-fx_white,fxw_8-fx_white
fx_whitem:	dc.w     fxv_2-fx_whitem,fxv_4-fx_whitem,fxv_8-fx_whitem
fx_gen:	dc.w     fxg_2-fx_gen,fxg_4-fx_gen,fxg_8-fx_gen
fx_mask:	dc.w     fxm_2-fx_mask,fxm_4-fx_mask,fxm_8-fx_mask
fx_or:	dc.w     fxo_2-fx_or,fxo_4-fx_or,fxo_8-fx_or
fx_and:	dc.w     fxa_2-fx_and,fxa_4-fx_and,fxa_8-fx_and
fx_eor:	dc.w     fxe_2-fx_eor,fxe_4-fx_eor,fxe_8-fx_eor
fx_colour:	dc.w     fxc_2-fx_colour,fxc_4-fx_colour,fxc_8-fx_colour

; 16 pixels of the source into both halves of \1 (\2 is used)
FXREAD	MACRO
	move.l   (a0),\1
	adda.l   a3,a0
	lsr.l    d2,\1
	ENDM
FXTWICE	MACRO
	move.w   \1,\2
	swap     \1
	move.w   \2,\1
	ENDM
; for every long of the planes: \1 macro  \2 planes
FXEACH	MACRO
	\1       0
	IFGE     \2-4
	\1       4
	ENDC
	IFEQ     \2-8
	\1       8
	\1       12
	ENDC
	ENDM

; black on white: the next line is read and shifted while this one is written
FXPUTL	MACRO
	move.l   d0,\1(a1)
	ENDM
FXP	MACRO                                     ; \1 planes
fxp_\1:
	FXREAD   d0
	FXTWICE  d0,d1
	subq.w   #1,d5
	bmi.s    fxp_\1_last
	CNOP     0,4
fxp_\1_row:
	move.l   (a0),d4
	adda.l   a3,a0
	move.l   d0,(a1)
	lsr.l    d2,d4
	move.w   d4,d1
	IFGE     \1-4
	move.l   d0,4(a1)
	ENDC
	swap     d4
	move.w   d1,d4
	IFEQ     \1-8
	move.l   d0,8(a1)
	move.l   d0,12(a1)
	ENDC
	move.l   d4,d0
	adda.l   a5,a1
	dbra     d5,fxp_\1_row
fxp_\1_last:
	FXEACH   FXPUTL,\1
	rts
	ENDM
	FXP      2
	FXP      4
	FXP      8

; the same, only the pixels d3
FXPUTQ	MACRO
	move.l   \1(a1),d4
	and.l    d6,d4
	or.l     d0,d4
	move.l   d4,\1(a1)
	ENDM
FXKEEP	MACRO                                     ; d6: the other pixels, twice
	move.w   d3,d6
	swap     d6
	move.w   d3,d6
	not.l    d6
	ENDM
FXQ	MACRO
fxq_\1:
	FXKEEP
	CNOP     0,4
fxq_\1_row:
	FXREAD   d0
	and.w    d3,d0
	FXTWICE  d0,d1
	FXEACH   FXPUTQ,\1
	adda.l   a5,a1
	dbra     d5,fxq_\1_row
	rts
	ENDM
	FXQ      2
	FXQ      4
	FXQ      8

; a colour on white
FXWHITE	MACRO
	move.l   d0,d1
	and.l    2*\1(a2),d1
	move.l   d1,\1(a1)
	ENDM
FXW	MACRO
	CNOP     0,4
fxw_\1:
	FXREAD   d0
	FXTWICE  d0,d1
	FXEACH   FXWHITE,\1
	adda.l   a5,a1
	dbra     d5,fxw_\1
	rts
	ENDM
	FXW      2
	FXW      4
	FXW      8
FXWHITEV	MACRO
	move.l   d0,d1
	and.l    2*\1(a2),d1
	move.l   \1(a1),d4
	and.l    d6,d4
	or.l     d1,d4
	move.l   d4,\1(a1)
	ENDM
FXV	MACRO
fxv_\1:
	FXKEEP
	CNOP     0,4
fxv_\1_row:
	FXREAD   d0
	and.w    d3,d0
	FXTWICE  d0,d1
	FXEACH   FXWHITEV,\1
	adda.l   a5,a1
	dbra     d5,fxv_\1_row
	rts
	ENDM
	FXV      2
	FXV      4
	FXV      8

; any two colours
FXGENL	MACRO
	move.l   d0,d1
	and.l    2*\1(a2),d1
	move.l   2*\1+4(a2),d4
	eor.l    d4,d1
	move.l   d1,\1(a1)
	ENDM
FXG	MACRO
	CNOP     0,4
fxg_\1:
	FXREAD   d0
	FXTWICE  d0,d1
	FXEACH   FXGENL,\1
	adda.l   a5,a1
	dbra     d5,fxg_\1
	rts
	ENDM
	FXG      2
	FXG      4
	FXG      8

; the same, only the pixels d3
FXMASKL	MACRO
	move.l   d0,d1
	and.l    2*\1(a2),d1
	move.l   2*\1+4(a2),d4
	eor.l    d4,d1
	move.l   \1(a1),d4
	eor.l    d4,d1
	and.l    d6,d1
	eor.l    d4,d1
	move.l   d1,\1(a1)
	ENDM
FXM	MACRO
fxm_\1:
	move.w   d3,d6
	swap     d6
	move.w   d3,d6
	CNOP     0,4
fxm_\1_row:
	FXREAD   d0
	FXTWICE  d0,d1
	FXEACH   FXMASKL,\1
	adda.l   a5,a1
	dbra     d5,fxm_\1_row
	rts
	ENDM
	FXM      2
	FXM      4
	FXM      8

; one colour, only where the picture (or what is round it: d7) is set; words with nothing in them are passed over
FXORL	MACRO
	or.l     d0,\1(a1)
	ENDM
FXANDL	MACRO
	and.l    d0,\1(a1)
	ENDM
FXEORL	MACRO
	eor.l    d0,\1(a1)
	ENDM
FXCOLL	MACRO
	move.l   \1(a1),d4
	move.l   \1(a2),d1
	eor.l    d4,d1
	and.l    d0,d1
	eor.l    d4,d1
	move.l   d1,\1(a1)
	ENDM
FXT	MACRO                                     ; \1 name  \2 planes  \3 macro  \4 1: turned round
	CNOP     0,4
\1_\2:
	FXREAD   d0
	eor.w    d7,d0
	and.w    d3,d0
	beq.s    \1_\2_next
	FXTWICE  d0,d1
	IFNE     \4
	not.l    d0
	ENDC
	FXEACH   \3,\2
\1_\2_next:
	adda.l   a5,a1
	dbra     d5,\1_\2
	rts
	ENDM
	FXT      fxo,2,FXORL,0
	FXT      fxo,4,FXORL,0
	FXT      fxo,8,FXORL,0
	FXT      fxa,2,FXANDL,1
	FXT      fxa,4,FXANDL,1
	FXT      fxa,8,FXANDL,1
	FXT      fxe,2,FXEORL,0
	FXT      fxe,4,FXEORL,0
	FXT      fxe,8,FXEORL,0
	FXT      fxc,2,FXCOLL,0
	FXT      fxc,4,FXCOLL,0
	FXT      fxc,8,FXCOLL,0

; fx_lines - a finished text buffer, black, replace, with two, four or eight planes: line by line, so that flat ones (the small font, slices of italic text) are quick
; as well.   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a0/a2 buffer and its bytes per line   a6 workstation.   Z set: done
FL_FIRST	EQU      0                                ; pixels of the first and the last column to draw, twice; 0: the column is a whole one
FL_LAST	EQU      4
FL_MIDDLE	EQU      8                                ; whole columns - 1
FL_A6	EQU      10
FL_SIZE	EQU      14
fx_lno:
	jmp      hw_text2
fx_lines:
	move.w   r_planes(a6),d7
	move.b   fx_kinds(pc,d7.w),d7
	bmi.s    fx_lno
	lea      -FL_SIZE(sp),sp
	move.l   a6,FL_A6(sp)
	andi.w   #$ff,d7                          ; d7 kind
	move.w   a2,d6
	muls.w   d6,d1
	adda.l   d1,a0
	movea.l  v_bas_ad.w,a1
	move.w   BYTES_LIN.w,d6
	mulu.w   d6,d3
	adda.l   d3,a1
	movea.w  d6,a5
	moveq    #15,d1
	and.w    d2,d1                            ; d1 first pixel in its word
	sub.w    d1,d0
	lsr.w    #4,d2
	move.w   fx_steps(pc,d7.w),d3
	mulu.w   d3,d2
	adda.w   d2,a1                            ; a1 first word of the screen
	move.w   d0,d2
	asr.w    #4,d2
	add.w    d2,d2
	adda.w   d2,a0                            ; a0 two words of the source with the 16 pixels
	moveq    #15,d6
	and.w    d6,d0
	moveq    #16,d2
	sub.w    d0,d2                            ; d2 how far to the right they have to go
	add.w    d1,d4                            ; d4 last pixel, from the first word on
	and.w    d4,d6
	lsr.w    #4,d4                            ; d4 columns - 1
	moveq    #-1,d0
	lsr.w    d1,d0                            ; pixels of the first
	move.w   #$8000,d1
	asr.w    d6,d1                            ; and of the last one
	movea.w  d4,a4
	tst.w    d4
	bne.s    fx_lwide
	and.w    d1,d0                            ; only one: an edge, whatever it is
	moveq    #-1,d1
	moveq    #-1,d4
	bra.s    fx_lfirst
fx_lwide:
	subq.w   #1,d4                            ; whole ones: all but the edges
	cmpi.w   #-1,d1
	bne.s    fx_lright
	addq.w   #1,d4
fx_lright:
	cmpi.w   #-1,d0
	bne.s    fx_lfirst
	addq.w   #1,d4
	moveq    #0,d0
fx_lfirst:
	subq.w   #1,d4                            ; - 1
	cmpi.w   #-1,d1
	bne.s    fx_llast
	moveq    #0,d1
fx_llast:
	cmpa.w   #0,a4
	bne.s    fx_lstore
	moveq    #-1,d4
fx_lstore:
	move.w   d4,FL_MIDDLE(sp)
	move.w   d0,d6
	swap     d0
	move.w   d6,d0
	move.l   d0,FL_FIRST(sp)
	move.w   d1,d6
	swap     d1
	move.w   d6,d1
	move.l   d1,FL_LAST(sp)
	move.w   fx_lkinds(pc,d7.w),d7
	jmp      fx_lkinds(pc,d7.w)
fx_lkinds:	dc.w     fl_2-fx_lkinds,fl_4-fx_lkinds,fl_8-fx_lkinds

FXEDGEL	MACRO                                     ; a long at an edge: the letters d0 (cut already), the pixels to keep d6
	move.l   (a1),d4
	and.l    d6,d4
	or.l     d0,d4
	move.l   d4,(a1)+
	ENDM
; \1 planes.   a0/a2 source, bytes in a line   a1/a5 screen   d2 shift   d5 lines - 1
FXL	MACRO
	CNOP     0,4
fl_\1:
	movea.l  a0,a3
	movea.l  a1,a6
	move.l   (a3)+,d1                         ; d1 two words of the source
	move.l   d1,d0
	lsr.l    d2,d0
	FXTWICE  d0,d3                            ; d0 a column, twice
	move.l   FL_FIRST(sp),d6
	beq.s    fl_\1_whole
	and.l    d6,d0
	not.l    d6
	REPT     \1/2
	FXEDGEL
	ENDR
	swap     d1
	move.w   (a3)+,d1
	move.l   d1,d0
	lsr.l    d2,d0
	FXTWICE  d0,d3
fl_\1_whole:
	move.w   FL_MIDDLE(sp),d7
	bmi.s    fl_\1_edge
fl_\1_loop:
	swap     d1
	move.w   (a3)+,d1
	move.l   d0,(a1)+                         ; while a column is written the next one is made ready
	move.l   d1,d4
	IFGE     \1-4
	lsr.l    d2,d4
	move.l   d0,(a1)+
	ENDC
	IFEQ     \1-8
	move.w   d4,d3
	move.l   d0,(a1)+
	swap     d4
	move.l   d0,(a1)+
	move.w   d3,d4
	ELSE
	IFEQ     \1-2
	lsr.l    d2,d4
	ENDC
	move.w   d4,d3
	swap     d4
	move.w   d3,d4
	ENDC
	move.l   d4,d0
	dbra     d7,fl_\1_loop
fl_\1_edge:
	move.l   FL_LAST(sp),d6
	beq.s    fl_\1_next
	and.l    d6,d0
	not.l    d6
	REPT     \1/2
	FXEDGEL
	ENDR
fl_\1_next:
	adda.l   a2,a0
	lea      0(a6,a5.l),a1
	dbra     d5,fl_\1
	bra      fx_ldone
	ENDM
	FXL      2
	FXL      4
	FXL      8
fx_ldone:
	movea.l  FL_A6(sp),a6
	lea      FL_SIZE(sp),sp
	cmp.w    d0,d0                            ; Z set
	rts

	mc68000
	BSS
fx_on:	ds.w     1                                ; not 0: use these
	TEXT
