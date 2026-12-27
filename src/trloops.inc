; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; trloops.inc - letters from the text buffer to a screen with two, four or eight planes, line by line, two columns (32 pixels) at a time. Part of EVDI. New code, 26 and 27 December
; 2026. Macros only: used by fill030.s, and by quick030.s, whose loops go straight back to the caller.
;   a0/a2 buffer and from the end of a line in it to the next one   a1/a3 screen, the same   a4 what to keep in the first column, twice   a6 in the last one
;   a5 pairs of whole columns - 1   d2 shift to the right   d3 32 - d2   d6 what is left over of the 32 pixels before   d7 bits 16-31 lines - 1

; Two letters next to each other, two or four lines in a long each: \1 left  \2 right. After F3P1 \1 is done, after F3P2 the right one. d6 $00ff00ff, d4 is used
F3P1	MACRO
	move.l   \2,d4
	lsr.l    #8,d4
	eor.l    \1,d4
	and.l    d6,d4
	eor.l    d4,\1
	ENDM
F3P2	MACRO
	lsl.l    #8,d4
	eor.l    d4,\1
	ENDM
F3PAIR	MACRO                                     ; two lines \1/\2 of the left and the right letter (four each) become lines 0 and 2 of both (\1) and lines 1 and 3 (\2)
	move.l   \2,\3
	lsr.l    #8,\3
	eor.l    \1,\3
	and.l    d6,\3
	eor.l    \3,\1
	lsl.l    #8,\3
	eor.l    \3,\2
	ENDM

TRPUT	MACRO                                     ; \1 a column   \2 planes
	REPT     (\2)/2
	move.l   \1,(a1)+
	ENDR
	ENDM
TROR	MACRO
	REPT     \2/2
	or.l     \1,(a1)+
	ENDR
	ENDM
TRDUP	MACRO                                     ; d1 -> d1 the first of its columns twice, d4 the second.   d5 is used
	move.l   d1,d4
	swap     d4
	move.w   d1,d5
	move.w   d4,d1
	move.w   d5,d4
	ENDM
TRLEFT	MACRO                                     ; d1 to the first column   \1 planes   d5 is used
	REPT     \1/2
	move.l   a4,d5
	and.l    (a1),d5
	or.l     d1,d5
	move.l   d5,(a1)+
	ENDR
	ENDM
TRRIGHT	MACRO                                     ; \1 to the last one   \2 planes   d0/d5 are used
	move.l   a6,d0
	REPT     \2/2
	move.l   (a1),d5
	eor.l    \1,d5
	and.l    d0,d5
	eor.l    \1,d5
	move.l   d5,(a1)+
	ENDR
	ENDM
TRCUT	MACRO                                     ; \1 without what is behind the end   d0 is used
	move.l   a6,d0
	not.l    d0
	and.l    d0,\1
	ENDM
TREND	MACRO                                     ; the next line   (\2 trq: for quick030.s, which has nothing left to do then)
	adda.l   a2,a0
	adda.l   a3,a1
	subi.l   #$10000,d7
	bpl      \1
	IFC      "\2","trq"
	movem.l  (sp)+,qt_regs
	TTEND
	ELSE
	bra      t3_end
	ENDC
	ENDM
; the last column when it is on its own: what is left over, and a word from the buffer -> d1, twice
TRHALF	MACRO
	moveq    #0,d1
	move.w   (a0)+,d1
	lsr.w    d2,d1
	swap     d6
	or.w     d6,d1
	move.w   d1,d4
	swap     d1
	move.w   d4,d1
	ENDM
; \1 planes   \2 tr or trq
TRLOOPS	MACRO
	CNOP     0,4
\2_\1r1:                                          ; one column
	moveq    #0,d1
	move.w   (a0)+,d1
	lsr.w    d2,d1
	move.w   d1,d4
	swap     d1
	move.w   d4,d1
	TRRIGHT  d1,\1
	TREND    \2_\1r1,\2
	CNOP     0,4
\2_\1r2:                                          ; two
	move.l   (a0)+,d1
	lsr.l    d2,d1
	TRDUP
	TRLEFT   \1
	TRRIGHT  d4,\1
	TREND    \2_\1r2,\2
TRMANY	SET      0                                ; the last one on its own; then with another one before it
	REPT     2
	CNOP     0,4
	IFEQ     TRMANY
\2_\1ro:
	ELSE
\2_\1re:
	ENDC
	move.w   a5,d7
	move.l   (a0)+,d0
	move.l   d0,d1
	lsr.l    d2,d1
	TRDUP
	TRLEFT   \1
	lsl.l    d3,d0
	move.l   d0,d6
	TRPUT    d4,\1
	tst.w    d7
	bmi.s    .last\@
.loop\@:
	move.l   (a0)+,d0
	move.l   d0,d1
	lsr.l    d2,d1
	or.l     d6,d1
	move.l   d1,d4
	swap     d4
	move.w   d1,d5
	move.w   d4,d1
	move.l   d1,(a1)+
	move.w   d5,d4
	lsl.l    d3,d0
	IFGE     \1-4
	TRPUT    d1,(\1-2)
	ENDC
	move.l   d0,d6
	TRPUT    d4,\1
	dbra     d7,.loop\@
.last\@:
	IFEQ     TRMANY
	TRHALF
	TRRIGHT  d1,\1
	TREND    \2_\1ro,\2
	ELSE
	move.l   (a0)+,d1
	lsr.l    d2,d1
	or.l     d6,d1
	TRDUP
	TRPUT    d1,\1
	TRRIGHT  d4,\1
	TREND    \2_\1re,\2
	ENDC
TRMANY	SET      TRMANY+1
	ENDR
; transparent
	CNOP     0,4
\2_\1t1:
	moveq    #0,d1
	move.w   (a0)+,d1
	lsr.w    d2,d1
	move.w   d1,d4
	swap     d1
	move.w   d4,d1
	TRCUT    d1
	TROR     d1,\1
	TREND    \2_\1t1,\2
	CNOP     0,4
\2_\1t2:
	move.l   (a0)+,d1
	lsr.l    d2,d1
	TRDUP
	TROR     d1,\1
	TRCUT    d4
	TROR     d4,\1
	TREND    \2_\1t2,\2
TRMANY	SET      0
	REPT     2
	CNOP     0,4
	IFEQ     TRMANY
\2_\1to:
	ELSE
\2_\1te:
	ENDC
	moveq    #0,d6
	move.w   a5,d7
.tloop\@:
	move.l   (a0)+,d0
	move.l   d0,d1
	lsr.l    d2,d1
	or.l     d6,d1
	TRDUP
	TROR     d1,\1
	lsl.l    d3,d0
	move.l   d0,d6
	TROR     d4,\1
	dbra     d7,.tloop\@
	IFEQ     TRMANY
	TRHALF
	TRCUT    d1
	TROR     d1,\1
	TREND    \2_\1to,\2
	ELSE
	move.l   (a0)+,d1
	lsr.l    d2,d1
	or.l     d6,d1
	TRDUP
	TROR     d1,\1
	TRCUT    d4
	TROR     d4,\1
	TREND    \2_\1te,\2
	ENDC
TRMANY	SET      TRMANY+1
	ENDR
	ENDM
