; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; blit030.s - copies of rasters on a 68020 or 68030. Part of EVDI. New code, 24 December 2026.
; The bus to ST-RAM is slow and the processor fast. A write goes on by itself while the processor works on, a read is waited for, and a
; cycle that is not asked for in time is lost. So the loops for copies that have to be shifted read some longs one after the other,
; write the long that was ready before, and work on the next ones while the writes run. That way a shifted copy takes hardly longer
; than a plain one, and neither is slower than with the blitter; and any memory will do.

	mc68020

; cp_030 - from cpu_bitblt (cpucopy.s), with the same registers and the same Z flag:
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values set
;   Z set: done, all registers but a6 used. Z clear: d0-d5 kept, use the driver's routine.
cp_no:
	andi.b   #$fb,ccr                         ; Z clear
	rts
cp_back:
	movem.l  (sp)+,d0-d5/a6
	andi.b   #$fb,ccr
	rts
cp_bytes:	dc.b     1,2,0,3                          ; by planes - 1: words to bytes
	IFD      FALCON
cp_eight:
	move.w   d0,d7
	eor.w    d2,d7
	and.w    #15,d7
	bne.s    cp_no
	moveq    #4,d6
	bra.s    cp_known
	ENDC

cp_030:
	cmpi.w   #3,r_wmode(a6)                   ; plain copy
	bne.s    cp_no
	move.w   r_dplanes(a6),d6                 ; planes - 1
	cmp.w    r_splanes(a6),d6
	bne.s    cp_no
	IFD      FALCON
	cmpi.w   #7,d6                            ; eight planes: only when nothing has to be shifted
	beq.s    cp_eight
	ENDC
	cmpi.w   #3,d6
	bhi.s    cp_no
	move.b   cp_bytes(pc,d6.w),d6             ; d6 words to bytes
	beq.s    cp_no
cp_known:
	tst.w    r_dwidth(a6)                     ; (all lines in one place?)
	beq.s    cp_no
	movem.l  d0-d5/a6,-(sp)
	movea.l  r_saddr(a6),a0
	movea.w  r_swidth(a6),a2                  ; a2 bytes in a line of the source
	move.w   a2,d7
	mulu.w   d7,d1
	adda.l   d1,a0
	movea.l  r_daddr(a6),a1
	movea.w  r_dwidth(a6),a3                  ; a3 and of the destination
	move.w   a3,d7
	mulu.w   d7,d3
	adda.l   d3,a1
	moveq    #0,d1
	move.w   d0,d1
	lsr.w    #4,d1
	lsl.l    d6,d1
	adda.l   d1,a0                            ; a0 first word of the source
	moveq    #0,d3
	move.w   d2,d3
	lsr.w    #4,d3
	lsl.l    d6,d3
	adda.l   d3,a1                            ; a1 of the destination
	moveq    #15,d7
	and.w    d7,d0                            ; d0 first pixel in it
	and.w    d7,d2                            ; d2 the same for the destination
	move.w   d0,d1
	add.w    d4,d1
	lsr.w    #4,d1                            ; d1 words in a line of the source - 1
	add.w    d2,d4
	move.w   d4,d3
	and.w    d7,d4                            ; d4 last pixel in the last word of the destination
	lsr.w    #4,d3                            ; d3 words in a line of the destination - 1

; Which line first? The last one when the destination is behind the source in memory. In a line the loops go from left to right: when a
; line goes to the right on itself it has to be put somewhere else first.
	cmpa.l   a0,a1
	bcs.s    cp_go
	bne.s    cp_behind
	cmpa.w   a2,a3                            ; the same word
	bne      cp_back
	cmp.w    d0,d2
	bls.s    cp_go
	bra.s    cp_on_itself
cp_behind:
	movea.l  a1,a4
	suba.l   a0,a4                            ; a4 how far
	move.w   a2,d7
	mulu.w   d5,d7
	adda.l   d7,a0
	move.w   a3,d7
	mulu.w   d5,d7
	adda.l   d7,a1
	move.w   a2,d7
	neg.w    d7
	movea.w  d7,a2
	move.w   a3,d7
	neg.w    d7
	movea.w  d7,a3
	moveq    #1,d7
	add.w    d1,d7
	lsl.l    d6,d7
	cmpa.l   d7,a4
	bcs.s    cp_on_itself
cp_go:
	bsr.s    cp_run
cp_done:
	movem.l  (sp)+,d0-d5/a6
	cmp.w    d0,d0                            ; Z set
	rts
cp_on_itself:                                     ; line by line, by way of cp_line
	moveq    #1,d7
	add.w    d1,d7
	lsl.l    d6,d7                            ; d7 bytes in a line of the source
	cmpi.l   #CP_LINE,d7
	bhi      cp_back
	lsr.w    #1,d7
	movem.l  a2-a3,-(sp)
cp_self_line:
	movem.l  d0-d7/a0-a1,-(sp)
	lea      cp_line,a4
	lsr.w    #1,d7
	bcc.s    cp_self_even
	move.w   (a0)+,(a4)+
cp_self_even:
	bra.s    cp_self_next
cp_self_long:
	move.l   (a0)+,(a4)+
cp_self_next:
	dbra     d7,cp_self_long
	lea      cp_line,a0
	moveq    #0,d5
	bsr.s    cp_run
	movem.l  (sp)+,d0-d7/a0-a1
	movem.l  (sp),a2-a3
	adda.l   a2,a0
	adda.l   a3,a1
	dbra     d5,cp_self_line
	addq.l   #8,sp
	bra.s    cp_done

; one area:   a0/a1 first words   a2/a3 from a line to the next   d0/d2 first pixel   d1/d3 words in a line - 1   d4 last pixel
;             d5 lines - 1   d6 1, 2, 3 for one, two, four planes.   Changes all registers
cp_run:
	lea      hw_first,a4
	move.w   0(a4,d2.w*2),d7                  ; d7 the pixels to draw in the first word
	move.w   hw_last-hw_first(a4,d4.w*2),d4   ; d4 and in the last one
	sub.w    d0,d2                            ; d2 how far to the right
	beq      cp_plain
	lea      -CPF_SIZE(sp),sp
	move.w   d5,cpf_lines-4(sp)
	move.l   a3,cpf_line-4(sp)
	moveq    #1,d5
	add.w    d1,d5
	lsl.l    d6,d5
	suba.l   d5,a2
	move.l   a2,cpf_source-4(sp)
	suba.l   a2,a2                            ; nothing left over yet
	moveq    #0,d5
	move.w   d3,d5
	lsl.l    d6,d5
	suba.l   d5,a3
	move.l   a3,cpf_dest-4(sp)
	lea      cpf_none-4(sp),a3
; the loops have in d7: bits 0-5 how far to the right (1 to 15), CPB_PRE a word is read first that is only carried on, CPB_END there is
; nothing to read for the last word, bits 8-15 columns that are left over, bits 16-31 counter for four longs at a time
	moveq    #0,d0
	tst.w    d2
	bpl.s    cpr_right
	moveq    #-128,d0
	subq.w   #1,d1
	add.w    #16,d2
cpr_right:
	or.b     d2,d0
	and.l    #$ff,d0
	cmp.w    d3,d1
	bge.s    cpr_last
	bset     #CPB_END,d0
cpr_last:
	moveq    #-1,d1
	subq.w   #2,d6
	bmi      cpr_1
	movea.w  d6,a6                            ; a6 0 two planes, 1 four
	lsr.w    d2,d1
	move.w   d1,d6
	swap     d6
	move.w   d1,d6                            ; d6 what stays in its word, twice
	move.w   d7,d5
	swap     d5
	move.w   d7,d5
	movea.l  d5,a4                            ; a4 first mask, twice
	move.w   d4,d5
	swap     d5
	move.w   d4,d5
	movea.l  d5,a5                            ; a5 last mask, twice
	tst.w    d3
	beq      cpr_one
; more than one column: a loop for this very case (CPTWO, CPFOUR) with d5 what stays in its word, d6 how far to the right, d7 how far the rest goes to
; the left
	subq.w   #1,d3                            ; columns between the first and the last
	move.w   cpf_lines-4(sp),d1
	addq.w   #1,d1
	muls.w   cpf_line+2-4(sp),d1
	add.l    a1,d1
	move.l   d1,cpf_end-4(sp)
	moveq    #0,d1                            ; which one: bit 7 a word is read first, bit 6 nothing for the last word, bits 4-5 columns left over
	move.b   d0,d1
	andi.w   #$c0,d1
	move.l   d6,d5
	moveq    #0,d6
	move.w   d2,d6
	moveq    #16,d7
	sub.w    d6,d7
	move.w   a6,d2
	bne.s    cpr_4
	moveq    #3,d2
	and.w    d3,d2
	lsl.w    #4,d2
	or.w     d2,d1
	lsr.w    #2,d3                            ; groups of four
	ext.l    d3
	lsl.l    #4,d3
	lea      0(a1,d3.l),a6                    ; a6 where they end
	cmpa.l   st_top,a0
	bcs.s    cpr_2st
	addq.w   #8,d1                            ; the source is in fast RAM
cpr_2st:
	lsr.w    #2,d1
	lea      cpr_two(pc),a2
	bra.s    cpr_jump
cpr_4:
	subq.l   #4,cpf_dest-4(sp)
	moveq    #1,d2
	and.w    d3,d2
	lsl.w    #4,d2
	or.w     d2,d1
	lsr.w    #1,d3                            ; groups of two
	swap     d3
	clr.w    d3
	move.l   d3,cpf_groups-4(sp)
	sub.l    #$10000,d3
	add.l    d3,d7                            ; d7.high how many - 1
	movea.l  a3,a6
	cmpa.l   st_top,a0
	bcs.s    cpr_4st
	addq.w   #8,d1
cpr_4st:
	lsr.w    #2,d1
	lea      cpr_four(pc),a2
cpr_jump:
	adda.w   0(a2,d1.w),a2
	jsr      (a2)
	bra.s    cpr_end
cpr_one:                                          ; one column only
	move.l   a4,d1
	and.l    d1,d5
	movea.l  d5,a4
	move.l   d0,d7
	tst.w    a6
	bne.s    cpr_one4
	bsr      cp1_2
	bra.s    cpr_end
cpr_one4:
	subq.l   #8,cpf_dest-4(sp)
	suba.l   a3,a3
	bsr      cp1_4
cpr_end:
	lea      CPF_SIZE(sp),sp
	rts
cpr_ones:	; bit 5 of the case a word is read first, 4 nothing for the last word, 1-3 words left over - 1
	dc.w     cpo_001-cpr_ones
	dc.w     cpo_002-cpr_ones
	dc.w     cpo_003-cpr_ones
	dc.w     cpo_004-cpr_ones
	dc.w     cpo_005-cpr_ones
	dc.w     cpo_006-cpr_ones
	dc.w     cpo_007-cpr_ones
	dc.w     cpo_008-cpr_ones
	dc.w     cpo_011-cpr_ones
	dc.w     cpo_012-cpr_ones
	dc.w     cpo_013-cpr_ones
	dc.w     cpo_014-cpr_ones
	dc.w     cpo_015-cpr_ones
	dc.w     cpo_016-cpr_ones
	dc.w     cpo_017-cpr_ones
	dc.w     cpo_018-cpr_ones
	dc.w     cpo_101-cpr_ones
	dc.w     cpo_102-cpr_ones
	dc.w     cpo_103-cpr_ones
	dc.w     cpo_104-cpr_ones
	dc.w     cpo_105-cpr_ones
	dc.w     cpo_106-cpr_ones
	dc.w     cpo_107-cpr_ones
	dc.w     cpo_108-cpr_ones
	dc.w     cpo_111-cpr_ones
	dc.w     cpo_112-cpr_ones
	dc.w     cpo_113-cpr_ones
	dc.w     cpo_114-cpr_ones
	dc.w     cpo_115-cpr_ones
	dc.w     cpo_116-cpr_ones
	dc.w     cpo_117-cpr_ones
	dc.w     cpo_118-cpr_ones
cpr_two:	; by bit 3 of the case: fast RAM; bits 4 and 5 columns left over; 6 and 7 as above, all / 4 (* 2 bytes)
	dc.w     cpw_000s-cpr_two
	dc.w     cpw_000t-cpr_two
	dc.w     cpw_001s-cpr_two
	dc.w     cpw_001t-cpr_two
	dc.w     cpw_002s-cpr_two
	dc.w     cpw_002t-cpr_two
	dc.w     cpw_003s-cpr_two
	dc.w     cpw_003t-cpr_two
	dc.w     cpw_010s-cpr_two
	dc.w     cpw_010t-cpr_two
	dc.w     cpw_011s-cpr_two
	dc.w     cpw_011t-cpr_two
	dc.w     cpw_012s-cpr_two
	dc.w     cpw_012t-cpr_two
	dc.w     cpw_013s-cpr_two
	dc.w     cpw_013t-cpr_two
	dc.w     cpw_100s-cpr_two
	dc.w     cpw_100t-cpr_two
	dc.w     cpw_101s-cpr_two
	dc.w     cpw_101t-cpr_two
	dc.w     cpw_102s-cpr_two
	dc.w     cpw_102t-cpr_two
	dc.w     cpw_103s-cpr_two
	dc.w     cpw_103t-cpr_two
	dc.w     cpw_110s-cpr_two
	dc.w     cpw_110t-cpr_two
	dc.w     cpw_111s-cpr_two
	dc.w     cpw_111t-cpr_two
	dc.w     cpw_112s-cpr_two
	dc.w     cpw_112t-cpr_two
	dc.w     cpw_113s-cpr_two
	dc.w     cpw_113t-cpr_two
cpr_four:
	dc.w     cpq_000s-cpr_four
	dc.w     cpq_000t-cpr_four
	dc.w     cpq_001s-cpr_four
	dc.w     cpq_001t-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpq_010s-cpr_four
	dc.w     cpq_010t-cpr_four
	dc.w     cpq_011s-cpr_four
	dc.w     cpq_011t-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpq_100s-cpr_four
	dc.w     cpq_100t-cpr_four
	dc.w     cpq_101s-cpr_four
	dc.w     cpq_101t-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpq_110s-cpr_four
	dc.w     cpq_110t-cpr_four
	dc.w     cpq_111s-cpr_four
	dc.w     cpq_111t-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four
	dc.w     cpr_four-cpr_four

; one plane: a long is two words. The last word of a line may be on its own
cpr_1:
	moveq    #32,d6
	sub.w    d2,d6                            ; d6 how far the rest of a long goes the other way
	move.w   d7,d5
	swap     d5
	move.w   #$ffff,d5
	movea.l  d5,a4                            ; a4 mask of the first two words
	subq.w   #1,d3
	bmi.s    cpr_1one
	beq.s    cpr_1two
; more than two words: a loop for this very case (CPONE) with d6 how far to the right, d7 how far the rest goes to the left
	moveq    #-1,d5                           ; a5 mask of the last long, or of the last word
	move.w   d4,d5
	movea.l  d5,a5
	move.w   cpf_lines-4(sp),d1
	addq.w   #1,d1
	muls.w   cpf_line+2-4(sp),d1
	add.l    a1,d1
	move.l   d1,cpf_end-4(sp)
	move.w   d6,d7
	move.w   d2,d6
	subq.w   #1,d3                            ; words after the first long, - 1
	moveq    #7,d1
	and.w    d3,d1                            ; d1 words after the groups of eight, - 1
	btst     #0,d1
	beq.s    cpr_1word
	addq.l   #2,cpf_dest-4(sp)                ; the last word is the second of a long
cpr_1word:
	andi.w   #$c0,d0
	lsr.w    #2,d0
	add.w    d1,d1
	or.w     d0,d1                            ; which one: bit 5 a word is read first, bit 4 nothing for the last word, bits 1-3 d1
	lsr.w    #3,d3
	ext.l    d3
	lsl.l    #4,d3
	lea      0(a1,d3.l),a6                    ; a6 where the groups end
	lea      cpr_ones(pc),a2
	bra      cpr_jump
cpr_1one:
	and.w    d4,d7
	movea.w  d7,a4
	move.l   d0,d7
	bsr      cp1_1w
	bra      cpr_end
cpr_1two:
	addq.l   #2,cpf_dest-4(sp)
	move.w   d4,d5
	movea.l  d5,a4
	move.l   d0,d7
	bsr      cp1_1l
	bra      cpr_end

CPB_PRE	EQU      7
CPB_END	EQU      6
; on the stack, seen from the loops
cpf_source	EQU      4                        ; from the end of a source line to the next one
cpf_dest	EQU      8                        ; the same for the destination
cpf_lines	EQU      12
cpf_none	EQU      14                       ; the last long before the first line
cpf_line	EQU      18                       ; from a destination line to the next one
cpf_end	EQU      22                       ; the first word of the destination after the last line
cpf_groups	EQU      26                       ; four planes: groups of two columns, upper half
CPF_SIZE	EQU      28

; While a write is on its way the processor goes on only with instructions that are "head" from start to end in the 68030 manual's tables
; (section 11.6): move, add, and, eor, swap, lsl and lsr are, a rotate is not (ror Dx: 6 of 8 clocks). It waits for the end of the write, and the
; next one comes too late for its bus cycle. So no rotates here (up to 0.14 there were; GemBench on the STE536 showed it: shifted copies took
; 2.680 s instead of the 2.160 of a model without that wait).
; \1 moved to the right: what stays plus the rest \3 of what was before is in \2, the new rest in \3. \5 is used.   \4 planes
; One plane: d6 how far to the left for the rest (32 less d7). Two and four: a mask, the pixels that stay in their word
CPSHIFT	MACRO
	IFEQ     \4-1
	move.l   \1,\2
	lsl.l    d6,\1
	lsr.l    d7,\2
	add.l    \3,\2
	movea.l  \1,\3
	ELSE
	moveq    #16,\5                           ; (the other bits of d7 count for nothing here: multiples of 64)
	sub.w    d7,\5
	move.l   \1,\2
	lsl.l    \5,\1
	lsr.l    d7,\2
	and.l    d6,\2
	move.l   \1,\5                            ; the other word of the long has left something there: out with it
	and.l    d6,\5
	eor.l    \5,\1
	add.l    \3,\2
	movea.l  \1,\3
	ENDC
	ENDM
; only the rest of \1, in \2; \3 is used   \4 planes
CPREST	MACRO
	IFEQ     \4-1
	lsl.l    d6,\1
	movea.l  \1,\2
	ELSE
	moveq    #16,\3
	sub.w    d7,\3
	lsl.l    \3,\1
	move.l   d6,\3
	not.l    \3
	and.l    \3,\1
	movea.l  \1,\2
	ENDC
	ENDM
; \1 where the mask \3 has bits, \2 elsewhere; \4 is used
CPMASK	MACRO
	eor.l    \2,\1
	move.l   \3,\4
	and.l    \4,\1
	eor.l    \2,\1
	ENDM
; Only one column on the screen: mask a4, d7 as above.   \1 label   \2 0 one plane, one word   1 one plane, two words   2, 4 planes
CPNARROW	MACRO
\1:
	tst.b    d7
	bpl.s    \1_first
	IFLT     \2-2
	moveq    #0,d0
	move.w   (a0)+,d0
	CPREST   d0,a2,d1,1
	ELSE
	IFEQ     \2-2
	move.l   (a0)+,d0
	CPREST   d0,a2,d1,2
	ELSE
	movem.l  (a0)+,d0-d1
	CPREST   d0,a2,d2,4
	CPREST   d1,a3,d2,4
	ENDC
	ENDC
\1_first:
	moveq    #0,d0
	moveq    #0,d1
	btst     #CPB_END,d7
	IFEQ     \2-1
	beq.s    \1_two
	move.w   (a0)+,d0
	swap     d0
	bra.s    \1_go
\1_two:
	move.l   (a0)+,d0
	ELSE
	bne.s    \1_go
	IFEQ     \2
	move.w   (a0)+,d0
	swap     d0
	ENDC
	IFEQ     \2-2
	move.l   (a0)+,d0
	ENDC
	IFEQ     \2-4
	movem.l  (a0)+,d0-d1
	ENDC
	ENDC
\1_go:
	IFEQ     \2
	move.w   (a1),d1
	lsr.l    d7,d0
	move.l   a2,d5
	or.l     d0,d5
	swap     d5
	eor.w    d1,d5
	move.w   a4,d2
	and.w    d2,d5
	eor.w    d1,d5
	move.w   d5,(a1)
	ENDC
	IFEQ     \2-1
	move.l   (a1),d1
	CPSHIFT  d0,d5,a2,1,d2
	CPMASK   d5,d1,a4,d2
	move.l   d5,(a1)
	ENDC
	IFEQ     \2-2
	move.l   (a1),d1
	CPSHIFT  d0,d5,a2,2,d2
	CPMASK   d5,d1,a4,d2
	move.l   d5,(a1)
	ENDC
	IFEQ     \2-4
	movem.l  (a1),d2-d3
	CPSHIFT  d0,d5,a2,4,d4
	CPMASK   d5,d2,a4,d4
	move.l   d5,(a1)+
	CPSHIFT  d1,d5,a3,4,d4
	CPMASK   d5,d3,a4,d4
	move.l   d5,(a1)+
	ENDC
	adda.l   cpf_source(sp),a0
	adda.l   cpf_dest(sp),a1
	subq.w   #1,cpf_lines(sp)
	bpl      \1
	rts
	ENDM


; Two and four planes, more than one column. One write can be on its way while the processor works, and a cycle of the bus is lost whenever it has to
; think between a read and what comes next. So: read as much as there are registers for, let the long go that has been kept ready for this, then put
; the next one together while the one before is on its way. For the 256 bytes of the instruction cache a line must be short and in one piece: there
; is a loop for every case (a word read first that is only carried on or not; something to read for the last word or not; columns left over).
; d4 is what is kept ready, over the end of a line too. Everything on the stack is read when a line ends.
; The rest of a long for the next one has more in it than it should: d5 takes care of that.

; \1 a long of the source, \2 what the one before left for this one -> d4 for the screen, \1 for the next one
CPSTEP	MACRO
	move.l   \1,d4
	lsr.l    d6,d4
	lsl.l    d7,\1
	eor.l    \2,d4
	and.l    d5,d4
	eor.l    \2,d4
	ENDM
; the same with \2 in an address register, there it must be clean
CPSTEPA	MACRO
	move.l   \1,d4
	lsr.l    d6,d4
	lsl.l    d7,\1
	and.l    d5,d4
	add.l    \2,d4
	ENDM
; the last one of a line: nothing for a next one
CPSTEPL	MACRO
	move.l   \1,d4
	lsr.l    d6,d4
	eor.l    \2,d4
	and.l    d5,d4
	eor.l    \2,d4
	ENDM
; \1 longs into d0 and up   \2 0: from fast RAM   1: from ST-RAM
CPGET	MACRO
	IFNE     \1
	IFEQ     \1-1
	move.l   (a0)+,d0
	ELSE
	IFEQ     \2
	move.l   (a0)+,d0
	move.l   (a0)+,d1
	IFGE     \1-3
	move.l   (a0)+,d2
	ENDC
	IFGE     \1-4
	move.l   (a0)+,d3
	ENDC
	ELSE
	IFEQ     \1-2
	movem.l  (a0)+,d0-d1
	ENDC
	IFEQ     \1-3
	movem.l  (a0)+,d0-d2
	ENDC
	IFEQ     \1-4
	movem.l  (a0)+,d0-d3
	ENDC
	ENDC
	ENDC
	ENDC
	ENDM
CPGET2	MACRO                                     ; two: \1 \2, \3 as above
	IFEQ     \3
	move.l   (a0)+,\1
	move.l   (a0)+,\2
	ELSE
	movem.l  (a0)+,\1/\2
	ENDC
	ENDM

; Two planes. \1 label   \2 1: a word is read first   \3 1: nothing to read for the last word   \4 columns left over: 0 to 3   \5 source: 0 fast RAM, 1 ST-RAM
;   a0/a1 first word   a3 anywhere   a4/a5 masks   a6 first column after the groups of four   d5 what stays in its word   d6/d7 shifts
CPTWO	MACRO
	CNOP     0,16
\1:
	IFNE     \2
	CPGET2   d0,d3,\5
	ELSE
	move.l   (a0)+,d3
	ENDC
	move.l   (a1),d1
	move.l   d4,(a3)                          ; the last long of the line before
	IFNE     \2
	lsl.l    d7,d0
	CPSTEP   d3,d0
	ELSE
	move.l   d3,d4                            ; (what is missing here is not drawn)
	lsr.l    d6,d4
	lsl.l    d7,d3
	ENDC
	CPMASK   d4,d1,a4,d2
	not.l    d5
	and.l    d5,d3
	not.l    d5
	movea.l  d3,a2
	cmpa.l   a6,a1
	bcc.s    \1_end
\1_four:
	CPGET    4,\5
	move.l   d4,(a1)+
	CPSTEPA  d0,a2
	move.l   d4,(a1)+
	CPSTEP   d1,d0
	move.l   d4,(a1)+
	CPSTEP   d2,d1
	move.l   d4,(a1)+
	CPSTEP   d3,d2
	not.l    d5
	and.l    d5,d3
	not.l    d5
	movea.l  d3,a2
	cmpa.l   a6,a1
	bcs.s    \1_four
\1_end:                                           ; the columns left over and the last one
	CPGET    \4+1-\3,\5
	IFEQ     \4
	move.l   4(a1),d1
	move.l   d4,(a1)+
	IFEQ     \3
	move.l   d0,d4
	lsr.l    d6,d4
	and.l    d5,d4
	add.l    a2,d4
	ELSE
	move.l   a2,d4
	ENDC
	CPMASK   d4,d1,a5,d2
	ELSE
	movea.l  \4*4+4(a1),a3
	move.l   d4,(a1)+
	CPSTEPA  d0,a2
	move.l   d4,(a1)+
	IFEQ     \4-1
	IFEQ     \3
	CPSTEPL  d1,d0
	ELSE
	move.l   d0,d4
	ENDC
	ELSE
	CPSTEP   d1,d0
	move.l   d4,(a1)+
	IFEQ     \4-2
	IFEQ     \3
	CPSTEPL  d2,d1
	ELSE
	move.l   d1,d4
	ENDC
	ELSE
	CPSTEP   d2,d1
	move.l   d4,(a1)+
	IFEQ     \3
	CPSTEPL  d3,d2
	ELSE
	move.l   d2,d4
	ENDC
	ENDC
	ENDC
	move.l   a3,d0
	CPMASK   d4,d0,a5,d1
	ENDC
	movea.l  a1,a3
	adda.l   cpf_source(sp),a0
	adda.l   cpf_dest(sp),a1
	adda.l   cpf_line(sp),a6
	cmpa.l   cpf_end(sp),a1
	bne      \1
	move.l   d4,(a3)
	rts
	ENDM

; Four planes: a column is two longs, groups of two columns. \4 columns left over: 0 or 1.   a6 anywhere, d7.high groups - 1, the rest as above
CPFOUR	MACRO
	CNOP     0,16
\1:
	IFNE     \2
	CPGET    4,\5
	ELSE
	CPGET2   d2,d3,\5
	ENDC
	movem.l  (a1),a2-a3
	move.l   d4,(a6)                          ; the last long of the line before
	IFNE     \2
	lsl.l    d7,d0
	lsl.l    d7,d1
	CPSTEP   d2,d0
	ELSE
	move.l   d2,d4
	lsr.l    d6,d4
	lsl.l    d7,d2
	ENDC
	move.l   a2,d0
	CPMASKX  d4,d0,a4
	move.l   d4,(a1)+
	IFNE     \2
	CPSTEP   d3,d1
	ELSE
	move.l   d3,d4
	lsr.l    d6,d4
	lsl.l    d7,d3
	ENDC
	move.l   a3,d0
	CPMASKX  d4,d0,a4
	CPKEEP2  d2,a2,d3,a3
	tst.l    d7
	bmi.s    \1_end
\1_two:
	CPGET    4,\5
	move.l   d4,(a1)+
	CPSTEPA  d0,a2
	move.l   d4,(a1)+
	CPSTEPA  d1,a3
	move.l   d4,(a1)+
	CPSTEP   d2,d0
	move.l   d4,(a1)+
	CPSTEP   d3,d1
	CPKEEP2  d2,a2,d3,a3
	sub.l    #$10000,d7
	bpl.s    \1_two
\1_end:
	IFNE     \4
	CPGET    2,\5
	move.l   d4,(a1)+
	CPSTEPA  d0,a2
	move.l   d4,(a1)+
	CPSTEPA  d1,a3
	ELSE
	move.l   a2,d0
	move.l   a3,d1
	ENDC
	IFEQ     \3
	CPGET2   d2,d3,\5
	ENDC
	movem.l  4(a1),a2-a3
	move.l   d4,(a1)+
	IFEQ     \3
	CPSTEPL  d2,d0
	ELSE
	move.l   d0,d4
	ENDC
	move.l   a2,d0
	CPMASK   d4,d0,a5,d2
	move.l   d4,(a1)+
	IFEQ     \3
	CPSTEPL  d3,d1
	ELSE
	move.l   d1,d4
	ENDC
	move.l   a3,d1
	eor.l    d1,d4
	and.l    d2,d4
	eor.l    d1,d4
	movea.l  a1,a6
	adda.l   cpf_source(sp),a0
	adda.l   cpf_dest(sp),a1
	add.l    cpf_groups(sp),d7
	cmpa.l   cpf_end(sp),a1
	bne      \1
	move.l   d4,(a6)
	rts
	ENDM
; One plane: a long is 32 pixels, nothing gets into the rest that does not belong there.
; \1 label   \2 and \3 as above   \4 words after the first long and the groups of eight: 1 to 8, the last one with the mask a5 (odd: on its own)
; \5 full longs among them
CPSTEP1	MACRO                                     ; \1 a long, \2 the rest of the one before -> d4, \1 the rest for the next one
	move.l   \1,d4
	lsl.l    d7,\1
	lsr.l    d6,d4
	add.l    \2,d4
	ENDM
CPONE	MACRO
	CNOP     0,16
\1:
	IFNE     \2
	moveq    #0,d0
	move.w   (a0)+,d0
	ENDC
	move.l   (a0)+,d3
	move.l   (a1),d1
	IFEQ     \4&1
	move.l   d4,(a3)                          ; the last long or word of the line before
	ELSE
	move.w   d4,(a3)
	ENDC
	IFNE     \2
	lsl.l    d7,d0
	CPSTEP1  d3,d0
	ELSE
	move.l   d3,d4                            ; (what is missing here is not drawn)
	lsl.l    d7,d3
	lsr.l    d6,d4
	ENDC
	CPMASK   d4,d1,a4,d2
	movea.l  d3,a2
	cmpa.l   a6,a1
	bcc.s    \1_end
\1_four:
	movem.l  (a0)+,d0-d3
	move.l   d4,(a1)+
	CPSTEP1  d0,a2
	move.l   d4,(a1)+
	CPSTEP1  d1,d0
	move.l   d4,(a1)+
	CPSTEP1  d2,d1
	move.l   d4,(a1)+
	CPSTEP1  d3,d2
	movea.l  d3,a2
	cmpa.l   a6,a1
	bcs.s    \1_four
\1_end:
	IFEQ     \4&1
	CPONEEV  \3,\5
	ELSE
	CPONEOD  \3,\5
	ENDC
	movea.l  a1,a3
	adda.l   cpf_source(sp),a0
	adda.l   cpf_dest(sp),a1
	adda.l   cpf_line(sp),a6
	cmpa.l   cpf_end(sp),a1
	bne      \1
	IFEQ     \4&1
	move.l   d4,(a3)
	ELSE
	move.w   d4,(a3)
	ENDC
	rts
	ENDM
; the end of a line: \2 full longs, then a last one with a mask.   \1 1: its second word has nothing in the source
CPONEEV	MACRO
	IFNE     \1
	moveq    #0,d5
	ENDC
	CPGET    \2,1
	IFEQ     \1
	move.l   (a0)+,d5
	ELSE
	move.w   (a0)+,d5
	ENDC
	IFEQ     \2
	move.l   4(a1),d1
	ELSE
	movea.l  \2*4+4(a1),a3
	ENDC
	move.l   d4,(a1)+
	IFNE     \1
	swap     d5
	ENDC
	CPONEMID \2
	lsr.l    d6,d5
	IFEQ     \2
	add.l    a2,d5
	move.l   d5,d4
	ELSE
	IFEQ     \2-1
	add.l    d0,d5
	ENDC
	IFEQ     \2-2
	add.l    d1,d5
	ENDC
	IFEQ     \2-3
	add.l    d2,d5
	ENDC
	move.l   d5,d4
	move.l   a3,d1
	ENDC
	CPMASK   d4,d1,a5,d2
	ENDM
; the same with a last word on its own.   \1 1: there is nothing for it in the source
CPONEOD	MACRO
	IFEQ     \1
	moveq    #0,d5
	ENDC
	CPGET    \2,1
	IFEQ     \1
	move.w   (a0)+,d5
	ENDC
	IFEQ     \2
	move.w   4(a1),d1
	ELSE
	movea.w  \2*4+4(a1),a3
	ENDC
	move.l   d4,(a1)+
	IFEQ     \1
	swap     d5
	ENDC
	CPONEMID \2
	IFEQ     \2
	move.l   a2,d4
	ENDC
	IFEQ     \2-1
	move.l   d0,d4
	ENDC
	IFEQ     \2-2
	move.l   d1,d4
	ENDC
	IFEQ     \2-3
	move.l   d2,d4
	ENDC
	IFEQ     \1
	lsr.l    d6,d5
	add.l    d5,d4
	ENDC
	swap     d4
	IFNE     \2
	move.w   a3,d1
	ENDC
	eor.w    d1,d4
	move.w   a5,d2
	and.w    d2,d4
	eor.w    d1,d4
	ENDM
CPONEMID	MACRO                                     ; \1 full longs: d0 and up
	IFNE     \1
	CPSTEP1  d0,a2
	move.l   d4,(a1)+
	IFGE     \1-2
	CPSTEP1  d1,d0
	move.l   d4,(a1)+
	ENDC
	IFGE     \1-3
	CPSTEP1  d2,d1
	move.l   d4,(a1)+
	ENDC
	ENDC
	ENDM

; \1 where the mask \3 has bits, \2 elsewhere: no register to spare
CPMASKX	MACRO
	eor.l    \2,\1
	exg      d5,\3
	and.l    d5,\1
	exg      d5,\3
	eor.l    \2,\1
	ENDM
CPKEEP2	MACRO                                     ; only what belongs into the next column
	not.l    d5
	and.l    d5,\1
	and.l    d5,\3
	not.l    d5
	movea.l  \1,\2
	movea.l  \3,\4
	ENDM

	CPTWO    cpw_000s,0,0,0,1
	CPFOUR   cpq_000s,0,0,0,1
	CPTWO    cpw_000t,0,0,0,0
	CPFOUR   cpq_000t,0,0,0,0
	CPTWO    cpw_001s,0,0,1,1
	CPFOUR   cpq_001s,0,0,1,1
	CPTWO    cpw_001t,0,0,1,0
	CPFOUR   cpq_001t,0,0,1,0
	CPTWO    cpw_002s,0,0,2,1
	CPTWO    cpw_002t,0,0,2,0
	CPTWO    cpw_003s,0,0,3,1
	CPTWO    cpw_003t,0,0,3,0
	CPTWO    cpw_010s,0,1,0,1
	CPFOUR   cpq_010s,0,1,0,1
	CPTWO    cpw_010t,0,1,0,0
	CPFOUR   cpq_010t,0,1,0,0
	CPTWO    cpw_011s,0,1,1,1
	CPFOUR   cpq_011s,0,1,1,1
	CPTWO    cpw_011t,0,1,1,0
	CPFOUR   cpq_011t,0,1,1,0
	CPTWO    cpw_012s,0,1,2,1
	CPTWO    cpw_012t,0,1,2,0
	CPTWO    cpw_013s,0,1,3,1
	CPTWO    cpw_013t,0,1,3,0
	CPTWO    cpw_100s,1,0,0,1
	CPFOUR   cpq_100s,1,0,0,1
	CPTWO    cpw_100t,1,0,0,0
	CPFOUR   cpq_100t,1,0,0,0
	CPTWO    cpw_101s,1,0,1,1
	CPFOUR   cpq_101s,1,0,1,1
	CPTWO    cpw_101t,1,0,1,0
	CPFOUR   cpq_101t,1,0,1,0
	CPTWO    cpw_102s,1,0,2,1
	CPTWO    cpw_102t,1,0,2,0
	CPTWO    cpw_103s,1,0,3,1
	CPTWO    cpw_103t,1,0,3,0
	CPTWO    cpw_110s,1,1,0,1
	CPFOUR   cpq_110s,1,1,0,1
	CPTWO    cpw_110t,1,1,0,0
	CPFOUR   cpq_110t,1,1,0,0
	CPTWO    cpw_111s,1,1,1,1
	CPFOUR   cpq_111s,1,1,1,1
	CPTWO    cpw_111t,1,1,1,0
	CPFOUR   cpq_111t,1,1,1,0
	CPTWO    cpw_112s,1,1,2,1
	CPTWO    cpw_112t,1,1,2,0
	CPTWO    cpw_113s,1,1,3,1
	CPTWO    cpw_113t,1,1,3,0
	CPONE    cpo_001,0,0,1,0
	CPONE    cpo_002,0,0,2,0
	CPONE    cpo_003,0,0,3,1
	CPONE    cpo_004,0,0,4,1
	CPONE    cpo_005,0,0,5,2
	CPONE    cpo_006,0,0,6,2
	CPONE    cpo_007,0,0,7,3
	CPONE    cpo_008,0,0,8,3
	CPONE    cpo_011,0,1,1,0
	CPONE    cpo_012,0,1,2,0
	CPONE    cpo_013,0,1,3,1
	CPONE    cpo_014,0,1,4,1
	CPONE    cpo_015,0,1,5,2
	CPONE    cpo_016,0,1,6,2
	CPONE    cpo_017,0,1,7,3
	CPONE    cpo_018,0,1,8,3
	CPONE    cpo_101,1,0,1,0
	CPONE    cpo_102,1,0,2,0
	CPONE    cpo_103,1,0,3,1
	CPONE    cpo_104,1,0,4,1
	CPONE    cpo_105,1,0,5,2
	CPONE    cpo_106,1,0,6,2
	CPONE    cpo_107,1,0,7,3
	CPONE    cpo_108,1,0,8,3
	CPONE    cpo_111,1,1,1,0
	CPONE    cpo_112,1,1,2,0
	CPONE    cpo_113,1,1,3,1
	CPONE    cpo_114,1,1,4,1
	CPONE    cpo_115,1,1,5,2
	CPONE    cpo_116,1,1,6,2
	CPONE    cpo_117,1,1,7,3
	CPONE    cpo_118,1,1,8,3
	CPNARROW cp1_1w,0
	CPNARROW cp1_1l,1
	CPNARROW cp1_2,2
	CPNARROW cp1_4,4

; The same pixel of a word on both sides. d0 is free, d2 0, d7 first mask, d4 last mask, the others as at cp_run
cp_plain:
	moveq    #1,d0
	add.w    d3,d0
	lsl.l    d6,d0
	movea.l  a2,a5                            ; a5 from a line of the source to the next
	suba.l   d0,a2                            ; a2/a3 from the end of a line to the next
	suba.l   d0,a3
	subq.w   #1,d3                            ; d3 columns that are copied whole
	bpl.s    cpp_two
	and.w    d4,d7                            ; only one word
	moveq    #-1,d4
cpp_two:
	cmpi.w   #-1,d7                           ; a full word is not an edge
	bne.s    cpp_left
	moveq    #0,d7
	addq.w   #1,d3
cpp_left:
	cmpi.w   #-1,d4
	bne.s    cpp_right
	moveq    #0,d4
	addq.w   #1,d3
cpp_right:
	subq.w   #2,d6
	bmi.s    cpp_1
	lsl.w    d6,d3                            ; d3 longs between the edges
	move.w   d7,d0
	swap     d7
	move.w   d0,d7                            ; the masks twice
	move.w   d4,d0
	swap     d4
	move.w   d0,d4
	move.w   d6,d2                            ; d2 0 two planes, 1 four, 2 one, 3 eight
	IFD      FALCON
	cmpi.w   #2,d2
	bne.s    cpp_set
	moveq    #3,d2
	ENDC
	bra.s    cpp_set
cpp_1:
	moveq    #2,d2
	and.l    #$ffff,d7
	lsr.w    #1,d3
	bcc.s    cpp_set
	bset     #31,d7                           ; one word left over
cpp_set:                                          ; which memory?
	cmpa.l   st_top,a1
	bcc.s    cpp_memory
	cmpa.l   st_top,a0
	bcc.s    cpp_screen
	cmpa.l   a2,a3                            ; ST-RAM to ST-RAM. Up or down on itself?
	IFND     FALCON
	beq      cps_try
	ELSE
	bne.s    cpp_st
	tst.w    row_scroll                       ; a 68040 or 68060 with fast RAM: row060.s
	beq.s    cpp_no_rows
	jmp      rwl_try
cpp_no_rows:
	cmpi.w   #3,d2                            ; (not made for eight planes)
	beq.s    cpp_st
	tst.w    plain_scroll                     ; (it takes the processor of a stock Falcon longer to compare than to write)
	beq      cps_try
	ENDC
cpp_st:
	move.w   d3,d0
	lsr.w    #3,d3
	movea.w  d3,a4                            ; a4 eight longs at a time
	and.w    #7,d0
	neg.w    d0
	lea      cpp_ends(pc),a5
	movea.l  0(a5,d2.w*4),a5
	lea      0(a5,d0.w*2),a5                  ; a5 where to start in the first eight
	lea      cpp_loops(pc),a6
	bra.s    cpp_run
cpp_screen:                                       ; fast RAM to ST-RAM
	move.w   d3,d0
	lsr.w    #2,d3
	movea.w  d3,a4                            ; a4 four longs at a time
	and.w    #3,d0
	neg.w    d0
	lea      cpp_ends+CPP_ROW(pc),a5
	movea.l  0(a5,d2.w*4),a5
	lea      0(a5,d0.w*2),a5
	lea      cpp_loops+CPP_ROW(pc),a6
cpp_run:
	movea.l  0(a6,d2.w*4),a6
	move.l   d7,d6                            ; d6 first mask, 0 for none
	exg      d4,d5                            ; d5 last mask
	move.w   d4,d7                            ; d7 lines - 1
	jmp      (a6)
cpp_memory:                                       ; to fast RAM
	lea      -CPF_SIZE(sp),sp
	move.l   a2,cpf_source-4(sp)
	move.l   a3,cpf_dest-4(sp)
	move.w   d5,cpf_lines-4(sp)
	move.w   d3,d0
	lsr.w    #3,d3
	movea.w  d3,a4                            ; a4 eight longs at a time
	and.w    #7,d0
	neg.w    d0
	lea      cpp_ends+2*CPP_ROW(pc),a5
	movea.l  0(a5,d2.w*4),a5
	lea      0(a5,d0.w*2),a5
	movea.l  cpp_loops+2*CPP_ROW(pc,d2.w*4),a6
	move.l   d7,d6
	move.l   d4,d5
	jsr      (a6)
	lea      CPF_SIZE(sp),sp
	rts
	IFND     FALCON
CPP_ROW	EQU      12
cpp_loops:	dc.l     cpp_2s,cpp_4s,cpp_1s
	dc.l     cpp_2t,cpp_4t,cpp_1t
	dc.l     cpp_2m,cpp_4m,cpp_1m
cpp_ends:	dc.l     cpp_2s_some,cpp_4s_some,cpp_1s_some
	dc.l     cpp_2t_some,cpp_4t_some,cpp_1t_some
	dc.l     cpp_2m_some,cpp_4m_some,cpp_1m_some
	ELSE
CPP_ROW	EQU      16
cpp_loops:	dc.l     cpp_2s,cpp_4s,cpp_1s,cpp_8s
	dc.l     cpp_2t,cpp_4t,cpp_1t,cpp_8t
	dc.l     cpp_2m,cpp_4m,cpp_1m,cpp_8m
cpp_ends:	dc.l     cpp_2s_some,cpp_4s_some,cpp_1s_some,cpp_8s_some
	dc.l     cpp_2t_some,cpp_4t_some,cpp_1t_some,cpp_8t_some
	dc.l     cpp_2m_some,cpp_4m_some,cpp_1m_some,cpp_8m_some
	ENDC

CPEDGE	MACRO                                     ; \1 w or l   \2 mask
	move.\1  (a0)+,d0
	move.\1  (a1),d1
	eor.\1   d1,d0
	and.\1   \2,d0
	eor.\1   d0,d1
	move.\1  d1,(a1)+
	ENDM
; \1 label   \2 planes   \3 0 ST-RAM to ST-RAM, 1 fast RAM to ST-RAM, 2 to fast RAM
;   d5/d6 last and first mask, 0 for none   d7 lines - 1   a2/a3 to the next line   a4 rounds   a5 where to start in the longs left over
CPPLAIN	MACRO
	CNOP     0,16
\1:
	IFEQ     \2-1
	tst.w    d6
	beq.s    \1_whole
	CPEDGE   w,d6
\1_whole:
	tst.l    d6
	bpl.s    \1_longs
	move.w   (a0)+,(a1)+
\1_longs:
	ELSE
	tst.l    d6
	beq.s    \1_longs
	CPEDGE   l,d6
	IFGE     \2-4
	CPEDGE   l,d6
	ENDC
	IFEQ     \2-8
	CPEDGE   l,d6
	CPEDGE   l,d6
	ENDC
\1_longs:
	ENDC
	move.w   a4,d4
	jmp      (a5)
	IFEQ     \3
\1_loop:
	REPT     8
	move.l   (a0)+,(a1)+
	ENDR
\1_some:
	dbra     d4,\1_loop
	ENDC
	IFEQ     \3-1
	REPT     3
	move.l   (a0)+,(a1)+
	ENDR
\1_some:
	bra.s    \1_next
\1_loop:
	move.l   (a0)+,d0
	move.l   (a0)+,d1
	move.l   (a0)+,d2
	move.l   (a0)+,d3
	move.l   d0,(a1)+
	move.l   d1,(a1)+
	move.l   d2,(a1)+
	move.l   d3,(a1)+
\1_next:
	dbra     d4,\1_loop
	ENDC
	IFEQ     \3-2
	REPT     7
	move.l   (a0)+,(a1)+
	ENDR
\1_some:
	bra.s    \1_next
\1_loop:
	movem.l  (a0)+,d0-d3/d7/a2-a3/a6
	movem.l  d0-d3/d7/a2-a3/a6,(a1)
	lea      32(a1),a1
\1_next:
	dbra     d4,\1_loop
	ENDC
	IFEQ     \2-1
	tst.w    d5
	beq.s    \1_end
	CPEDGE   w,d5
	ELSE
	tst.l    d5
	beq.s    \1_end
	CPEDGE   l,d5
	IFGE     \2-4
	CPEDGE   l,d5
	ENDC
	IFEQ     \2-8
	CPEDGE   l,d5
	CPEDGE   l,d5
	ENDC
	ENDC
\1_end:
	IFNE     \3-2
	adda.l   a2,a0
	adda.l   a3,a1
	dbra     d7,\1
	ELSE
	adda.l   cpf_source(sp),a0
	adda.l   cpf_dest(sp),a1
	subq.w   #1,cpf_lines(sp)
	IFNE     \2-8
	bpl.s    \1
	ELSE
	bpl      \1
	ENDC
	ENDC
	rts
	ENDM
	CPPLAIN  cpp_2s,2,0
	CPPLAIN  cpp_4s,4,0
	CPPLAIN  cpp_1s,1,0
	CPPLAIN  cpp_2t,2,1
	CPPLAIN  cpp_4t,4,1
	CPPLAIN  cpp_1t,1,1
	CPPLAIN  cpp_2m,2,2
	CPPLAIN  cpp_4m,4,2
	CPPLAIN  cpp_1m,1,2
	IFD      FALCON
	CPPLAIN  cpp_8s,8,0
	CPPLAIN  cpp_8t,8,1
	CPPLAIN  cpp_8m,8,2
	ENDC


;----------------------------------------------------------------------------------------------------------------------
; Scrolling: an area in ST-RAM goes up or down by whole lines, 8 or a multiple of it. What a line of the destination looks like
; before it is written is known then: it was read as a line of the source, that many lines earlier. So a long that is there
; already need not be written; in a window with text more than half of them are. The area is done in columns of one long, eight
; lines a round, and the last eight longs stay in d0-d7: nothing but the reads and the writes that have to be is on the bus.
;----------------------------------------------------------------------------------------------------------------------
; on the stack
cps_src	EQU      0                        ; first long of the column
cps_dst	EQU      4
cps_far	EQU      8                        ; bytes to go up or down
cps_step	EQU      12                       ; bytes from a line to the next
cps_kernel	EQU      16
cps_len	EQU      20                       ; bytes for all rounds
cps_n	EQU      24                       ; lines to go up or down
cps_pass	EQU      26                       ; the same, counts down
cps_cols	EQU      28                       ; longs between the edges, counts down
cps_rest	EQU      30                       ; lines left over
cps_regs	EQU      32                       ; d2-d5/d7/a0-a3 for them
CPS_SIZE	EQU      68

; from cp_plain: a0/a1 first words   a2 (= a3) from the end of a line to the next   a5 from a line to the next   d2 0 two planes, 1 four, 2 one
;   d3 longs between the edges   d4/d7 last and first mask   d5 lines - 1      Uses d0/d1/d6/a6, or does it all
cps_try:
	tst.w    d3
	ble.s    cps_no
	move.l   a0,d0
	sub.l    a1,d0
	beq.s    cps_no
	move.l   a5,d1
	lea      cpv_160u(pc),a6
	cmpi.w   #160,d1
	beq.s    cps_screen
	lea      cpv_80u(pc),a6
	cmpi.w   #80,d1
	beq.s    cps_screen
	lea      cpv_160d(pc),a6
	cmpi.w   #-160,d1
	beq.s    cps_screen
	lea      cpv_80d(pc),a6
	cmpi.w   #-80,d1
	bne.s    cps_no                           ; not as wide as a screen
cps_screen:
	divs.w   d1,d0                            ; how many lines behind the source
	bvs.s    cps_no
	move.l   d0,d1
	swap     d1
	tst.w    d1
	bne.s    cps_no                           ; not the same place in a line
	tst.w    d0
	ble.s    cps_no
	moveq    #7,d1
	and.w    d0,d1
	bne.s    cps_no
	move.w   d0,d1                            ; at least three rounds
	add.w    d1,d1
	add.w    d0,d1
	cmp.w    d5,d1
	bhi.s    cps_no
	bset     #0,cps_busy                      ; (an interrupt in the middle of another one?)
	beq.s    cps_run
cps_no:
	bra      cpp_st

cps_run:
	lea      -CPS_SIZE(sp),sp
	movem.l  d2-d5/d7/a0-a3,cps_regs(sp)
	move.l   a6,cps_kernel(sp)
	move.l   a5,cps_step(sp)
	move.w   d0,cps_n(sp)
	move.w   d3,cps_cols(sp)
	move.w   a5,d1
	muls.w   d0,d1
	move.l   d1,cps_far(sp)
	moveq    #1,d6
	add.w    d5,d6                            ; lines
	divu.w   d0,d6                            ; d6 rounds, d6.high lines left over
	muls.w   d6,d1
	move.l   d1,cps_len(sp)
	swap     d6
	move.w   d6,cps_rest(sp)
	sub.w    d6,d5                            ; d5 lines - 1 without those
; the edges
	move.l   a5,d3                            ; d3 from line to line
	subq.w   #2,d2
	beq.s    cps_one_plane
	addq.w   #1,d2                            ; d2 0 four planes, -1 two
	tst.l    d7
	beq.s    cps_left_done
	bsr      cpe_long
	tst.w    d2
	bne.s    cps_left_done
	bsr      cpe_long
cps_left_done:
	bsr      cps_to_right
	move.l   d4,d7
	beq.s    cps_column
	bsr      cpe_long
	tst.w    d2
	bne.s    cps_column
	bsr      cpe_long
	bra.s    cps_column
cps_one_plane:
	tst.w    d7
	beq.s    cps_one_whole
	bsr      cpe_word
cps_one_whole:
	tst.l    d7
	bpl.s    cps_one_right
	moveq    #-1,d7                           ; a word that is no edge
	bsr      cpe_word
cps_one_right:
	bsr.s    cps_to_right
	move.w   d4,d7
	beq.s    cps_column
	bsr      cpe_word
; the columns between them
cps_column:
	movem.l  cps_src(sp),a0/a5-a6             ; a6 cps_far
	addq.l   #4,cps_src(sp)
	addq.l   #4,cps_dst(sp)
	move.w   cps_n(sp),cps_pass(sp)
cps_lines:                                        ; eight lines of so many
	movem.l  a0/a5,-(sp)
	move.l   a0,d0
	add.l    cps_len+8(sp),d0
	move.l   d0,cpv_end
	movea.l  cps_kernel+8(sp),a1
	jsr      (a1)
	movem.l  (sp)+,a0/a5
	subq.w   #8,cps_pass(sp)
	beq.s    cps_next
	move.l   cps_step(sp),d0
	lsl.l    #3,d0
	adda.l   d0,a0
	adda.l   d0,a5
	bra.s    cps_lines
cps_next:
	subq.w   #1,cps_cols(sp)
	bne.s    cps_column
; what is left over like any other copy
	movem.l  cps_regs(sp),d2-d5/d7/a0-a3
	adda.l   cps_len(sp),a0
	adda.l   cps_len(sp),a1
	move.w   cps_rest(sp),d5
	lea      CPS_SIZE(sp),sp
	clr.b    cps_busy
	subq.w   #1,d5
	bpl      cpp_st
	rts

cps_to_right:                                     ; a0/a1 are at the longs: keep that, and on to the first word behind them
	movem.l  a0-a1,cps_src+4(sp)
	moveq    #0,d0
	move.w   cps_cols+4(sp),d0
	lsl.l    #2,d0
	adda.l   d0,a0
	adda.l   d0,a1
	rts

; a column at the edge: a0/a1 first word   d3 from line to line   d5 lines - 1   d7 mask      a0/a1 to the next column   d0/d1/d6/a4/a5 used
CPEDGES	MACRO
	movea.l  a0,a4
	movea.l  a1,a5
	move.w   d5,d6
\1_loop:
	move.\2   (a4),d0
	move.\2   (a5),d1
	eor.\2    d1,d0
	and.\2    d7,d0
	beq.s    \1_same
	eor.\2    d0,d1
	move.\2   d1,(a5)
\1_same:
	adda.l   d3,a4
	adda.l   d3,a5
	dbra     d6,\1_loop
	addq.l   #\3,a0
	addq.l   #\3,a1
	rts
	ENDM
cpe_long:
	CPEDGES  cpe_long,l,4
cpe_word:
	CPEDGES  cpe_word,w,2

; one long wide, eight lines every so many: a0 source   a5 destination   a6 bytes from a round to the next   cpv_end where a0 stops
; \1 label   \2 bytes from a line to the next           All registers used
CPV	MACRO
	CNOP     0,16
\1:
	move.l   0*(\2)(a0),d0                   ; the first lines: nothing is known about the destination
	move.l   1*(\2)(a0),d1
	move.l   2*(\2)(a0),d2
	move.l   3*(\2)(a0),d3
	move.l   4*(\2)(a0),d4
	move.l   5*(\2)(a0),d5
	move.l   6*(\2)(a0),d6
	move.l   7*(\2)(a0),d7
	move.l   d0,0*(\2)(a5)
	move.l   d1,1*(\2)(a5)
	move.l   d2,2*(\2)(a5)
	move.l   d3,3*(\2)(a5)
	move.l   d4,4*(\2)(a5)
	move.l   d5,5*(\2)(a5)
	move.l   d6,6*(\2)(a5)
	move.l   d7,7*(\2)(a5)
	bra      \1_next
	CNOP     0,16
\1_loop:
	movea.l  0*(\2)(a0),a1
	movea.l  1*(\2)(a0),a2
	movea.l  2*(\2)(a0),a3
	movea.l  3*(\2)(a0),a4
	cmp.l    a1,d0
	bne.s    \1_w0
\1_1:
	cmp.l    a2,d1
	bne.s    \1_w1
\1_2:
	cmp.l    a3,d2
	bne.s    \1_w2
\1_3:
	cmp.l    a4,d3
	bne.s    \1_w3
\1_4:
	movea.l  4*(\2)(a0),a1
	movea.l  5*(\2)(a0),a2
	movea.l  6*(\2)(a0),a3
	movea.l  7*(\2)(a0),a4
	cmp.l    a1,d4
	bne.s    \1_w4
\1_5:
	cmp.l    a2,d5
	bne.s    \1_w5
\1_6:
	cmp.l    a3,d6
	bne.s    \1_w6
\1_7:
	cmp.l    a4,d7
	bne.s    \1_w7
\1_next:
	adda.l   a6,a0
	adda.l   a6,a5
	cmpa.l   cpv_end,a0
	bne.s    \1_loop
	rts
\1_w0:
	move.l   a1,d0
	move.l   d0,0*(\2)(a5)
	bra.s    \1_1
\1_w1:
	move.l   a2,d1
	move.l   d1,1*(\2)(a5)
	bra.s    \1_2
\1_w2:
	move.l   a3,d2
	move.l   d2,2*(\2)(a5)
	bra.s    \1_3
\1_w3:
	move.l   a4,d3
	move.l   d3,3*(\2)(a5)
	bra.s    \1_4
\1_w4:
	move.l   a1,d4
	move.l   d4,4*(\2)(a5)
	bra.s    \1_5
\1_w5:
	move.l   a2,d5
	move.l   d5,5*(\2)(a5)
	bra.s    \1_6
\1_w6:
	move.l   a3,d6
	move.l   d6,6*(\2)(a5)
	bra.s    \1_7
\1_w7:
	move.l   a4,d7
	move.l   d7,7*(\2)(a5)
	bra.s    \1_next
	ENDM
	CPV      cpv_160u,160
	CPV      cpv_80u,80
	CPV      cpv_160d,-160
	CPV      cpv_80d,-80

	mc68000

CP_LINE	EQU      640                      ; bytes of a line that can be put aside
	BSS
	AL16
	IFD      FALCON
plain_scroll:	ds.w     1                        ; 1: a Falcon without fast RAM (evdi.s)
row_scroll:	ds.w     1                        ; 1: a 68040 or 68060, and EVDI is in fast RAM (evdi.s)
	AL16
	ENDC
cp_line:	ds.b     CP_LINE
st_top:	ds.l     1                        ; end of ST-RAM (init_030)
cpv_end:	ds.l     1
cps_busy:	ds.b     1
	EVEN
	TEXT
