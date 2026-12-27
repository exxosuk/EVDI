; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; cpushift.s - copies that have to be shifted, without the blitter, for a 68000. Part of EVDI. New code, 26 December 2026.
; cpucopy.s does the copies that start at the same pixel of a word on both sides, everything else comes here. As there, the loop
; for one line is put together for each copy: what the edges need, and in between nothing but reading, turning, joining and writing.
; Two words are read and turned at a time. What belongs into the two before comes out at the other end of the register, so nothing
; is read or turned twice:
;   one plane: turned to the left the wrong bits are all in the lower word, and joining takes three instructions on words
;   two and four planes: a long holds a word each of two planes. To the right by less than ten or to the left by less than seven
;   pixels, whichever is shorter
;   eight pixels: whole bytes, move.b for one plane, movep for the others. No turning at all
; A line goes from left to right. To the right on the same lines is not done here, the driver's own routine is.

; cs_copy - from cpu_bitblt (cpucopy.s) with the same registers and the same Z flag:
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values set

;the instructions the loops are made of
CS_RDL            EQU      $2018                  ;move.l (a0)+,dN            + N*$200
CS_RDW            EQU      $3018                  ;move.w (a0)+,dN            + N*$200
CS_OLDW           EQU      $3011                  ;move.w (a1),dN             + N*$200
CS_OLD2           EQU      $3029                  ;move.w 2(a1),dN            + N*$200, 2
CS_OLDL           EQU      $2011                  ;move.l (a1),dN             + N*$200
CS_OLD4           EQU      $2029                  ;move.l 4(a1),dN            + N*$200, 4
CS_SWAP           EQU      $4840                  ;swap dN                    + N
CS_ROLL           EQU      $efb8                  ;rol.l d7,dN                + N
CS_RORL           EQU      $eeb8                  ;ror.l d7,dN                + N
CS_ROLW           EQU      $ef78                  ;rol.w d7,dN                + N
CS_RORW           EQU      $ee78                  ;ror.w d7,dN                + N
CS_EORW           EQU      $b140                  ;eor.w dS,dN                + S*$200 + N
CS_EORL           EQU      $b180                  ;eor.l dS,dN                + S*$200 + N
CS_ANDW           EQU      $c040                  ;and.w dS,dN                + S + N*$200
CS_ANDL           EQU      $c080                  ;and.l dS,dN                + S + N*$200
CS_ANDI           EQU      $0280                  ;andi.l #mask,dN            + N, mask
CS_WRW            EQU      $32c0                  ;move.w dN,(a1)+            + N
CS_WRL            EQU      $22c0                  ;move.l dN,(a1)+            + N
CS_EORO           EQU      $b159                  ;eor.w dN,(a1)+             + N*$200
UP1               EQU      $200                   ;a register in the upper place
UP2               EQU      $400

EM                MACRO                           ;an instruction into the loop
                  move.w   #\1,(a5)+
                  ENDM
EMM               MACRO                           ;two of them
                  move.l   #((\1)<<16)|(\2),(a5)+
                  ENDM

cs_bytes:         dc.b     1,2,0,3                ;by planes - 1: words to bytes
CS_LINES          EQU      4                      ;with fewer lines the driver's routine is as quick: making the loop takes as long as two or three
cs_copy:          cmpi.w   #CS_LINES-1,d5
                  bcs      cc_no
                  move.w   r_dplanes(a6),d6
                  cmp.w    r_splanes(a6),d6
                  bne      cc_no
                  cmpi.w   #3,d6
                  bhi      cc_no
                  movem.l  d0-d5,-(sp)
                  move.b   cs_bytes(pc,d6.w),d6   ;d6 words to bytes
                  movea.l  r_saddr(a6),a0
                  move.w   r_swidth(a6),d7
                  movea.w  d7,a2                  ;a2 bytes in a line of the source
                  mulu     d7,d1
                  adda.l   d1,a0
                  movea.l  r_daddr(a6),a1
                  move.w   r_dwidth(a6),d7
                  movea.w  d7,a3                  ;a3 and of the destination
                  mulu     d7,d3
                  adda.l   d3,a1
                  move.w   a0,d1                  ;even addresses?
                  move.w   a1,d3
                  or.w     d3,d1
                  move.w   a2,d3
                  or.w     d3,d1
                  move.w   a3,d3
                  or.w     d3,d1
                  lsr.w    #1,d1
                  bcs      cc_back
                  moveq    #15,d1
                  and.w    d2,d1                  ;d1 first pixel in its word at the destination
                  moveq    #15,d7
                  and.w    d0,d7
                  sub.w    d1,d7                  ;d7 how far to the left; negative: to the right
                  lsr.w    #4,d0
                  lsl.w    d6,d0
                  adda.w   d0,a0                  ;a0 first word of the source
                  lsr.w    #4,d2
                  lsl.w    d6,d2
                  adda.w   d2,a1                  ;a1 of the destination
                  add.w    d1,d4
                  moveq    #15,d2
                  and.w    d4,d2                  ;d2 last pixel in its word
                  lsr.w    #4,d4                  ;d4 words in a line - 1
                  beq      cc_back
                  move.w   d4,d0
                  lsl.w    d6,d0
                  cmpi.w   #160,d0                ;(the longest that fits into gen_code)
                  bhi      cc_back

                  cmpa.l   a0,a1                  ;up the screen or somewhere else: from the first line down
                  bcs.s    cs_way
                  beq.s    cs_same
                  move.l   a1,d0
                  sub.l    a0,d0
                  move.w   a2,d3
                  ext.l    d3
                  cmp.l    d3,d0                  ;the same lines?
                  bcs      cc_back
                  move.w   a2,d0                  ;from the last line up
                  mulu     d5,d0
                  adda.l   d0,a0
                  move.w   a3,d0
                  mulu     d5,d0
                  adda.l   d0,a1
                  move.w   a2,d0
                  neg.w    d0
                  movea.w  d0,a2
                  move.w   a3,d0
                  neg.w    d0
                  movea.w  d0,a3
                  bra.s    cs_way
cs_same:          cmpi.w   #-8,d7                 ;to the right within the same words: a turned long is read before it is written over,
                  beq      cc_back                ;whole bytes would not be
cs_way:           lea      gen_code,a5
                  lea      hw_first,a4
                  move.l   a6,-(sp)
                  cmpi.w   #8,d7
                  beq      cs_eight
                  cmpi.w   #-8,d7
                  beq      cs_eight
                  cmpi.w   #1,d6
                  bne      cs_many

;----------------------------------------------------------------------------------------------------------------------
; One plane. In the loop: d0/d1 the last long that was read and the next one, in turn   d2 what was on the screen
;   d3/d4 first and last mask   d5 lines   d6 what stays of a long after turning   d7 how far
; d1 first pixel   d2 last pixel   d4 words - 1   d7 to the left
                  move.w   d4,d0
                  addq.w   #1,d0
                  add.w    d0,d0
                  suba.w   d0,a3                  ;a3 from the end of a line to the start of the next
                  add.w    d1,d1                  ;(0: the first word is a whole one)
                  move.w   0(a4,d1.w),d3
                  move.w   d2,d0
                  add.w    d0,d0
                  movea.w  hw_last-hw_first(a4,d0.w),a6 ;a6 last mask, -1 for a whole word
                  move.w   #CS_RDL,d0
                  subq.l   #4,a2
                  tst.w    d7
                  bpl.s    cs1_left
                  move.w   #CS_RDW,d0             ;to the right: nothing of the word before the first one is needed
                  addq.l   #2,a2
                  addi.w   #16,d7
cs1_left:         moveq    #-1,d6
                  lsl.w    d7,d6
                  add.w    d7,d2                  ;d2 above 15: the last word gets something from one more word of the source
                  subq.w   #1,d4                  ;d4 bit 0: a single word at the end, the rest: longs - 1
                  cmpi.w   #8,d7
                  bhi      cs1_right

; CSROT: a long turned by d7, with the wrong bits in the lower word: \1 0 to the left, 1 to the right   \2 register
CSROT             MACRO
                  IFEQ     \1
                  EM       CS_ROLL+\2
                  ELSE
                  EMM      CS_RORL+\2,CS_SWAP+\2
                  ENDC
                  ENDM
; CS1HEAD: the first long, and what stays on the screen at the left: \1 direction   \2 register
CS1HEAD           MACRO
                  tst.w    d1
                  beq.s    cs1_whole\1\2
                  IFEQ     \1
                  EM       CS_ROLL+\2
                  EMM      CS_SWAP+\2,CS_OLDW+UP2  ;swap / move.w (a1),d2
                  EMM      CS_EORW+UP2+\2,CS_ANDW+3+\2*UP1 ;eor.w d2 / and.w d3
                  EMM      CS_EORW+UP2+\2,CS_SWAP+\2 ;eor.w d2 / swap
                  ELSE
                  EMM      CS_RORL+\2,CS_OLDW+UP2  ;(the swap is saved)
                  EMM      CS_EORW+UP2+\2,CS_ANDW+3+\2*UP1
                  EMM      CS_EORW+UP2+\2,CS_SWAP+\2
                  ENDC
                  bra.s    cs1_headed\1\2
cs1_whole\1\2:    CSROT    \1,\2
cs1_headed\1\2:
                  ENDM
; CS1LOOP: the whole loop: \1 direction
CS1LOOP           MACRO
                  btst     #1,d4                  ;in the end the long that is not written yet has to be in d0
                  bne      cs1_odd\1
                  move.w   d0,(a5)+
                  CS1HEAD  \1,0
                  bra.s    cs1_middle\1
cs1_odd\1:        addi.w   #UP1,d0
                  move.w   d0,(a5)+
                  CS1HEAD  \1,1
                  EM       CS_RDL
                  CSROT    \1,0
                  EMM      CS_EORW+1,CS_ANDW+6+UP1 ;eor.w d0,d1 / and.w d6,d1
                  EMM      CS_EORW+1,CS_WRL+1     ;eor.w d0,d1 / move.l d1,(a1)+
cs1_middle\1:     move.w   d4,d0
                  add.w    d0,d0
                  andi.w   #$fffc,d0
                  suba.w   d0,a2                  ;4 bytes for each of the longs
                  moveq    #1,d1
                  and.w    d4,d1                  ;d1 a single word at the end?
                  lsr.w    #2,d4                  ;d4 pairs of longs
                  beq.s    cs1_tail\1
                  subq.w   #1,d4
cs1_pairs\1:      lea      cs1_pair\1(pc),a4
                  REPT     6+\1
                  move.l   (a4)+,(a5)+
                  ENDR
                  dbra     d4,cs1_pairs\1
cs1_tail\1:       tst.w    d1
                  bne.s    cs1_alone\1
                  cmpi.w   #16,d2                 ;the last word is part of the last long
                  bcs.s    cs1_enough\1
                  subq.l   #2,a2
                  IFEQ     \1
                  EMM      CS_RDW+UP1,CS_ROLW+1
                  ELSE
                  EMM      CS_RDW+UP1,CS_RORW+1
                  ENDC
                  EMM      CS_EORW+UP1,CS_ANDW+6   ;eor.w d1,d0 / and.w d6,d0
                  EM       CS_EORW+UP1
cs1_enough\1:     move.w   a6,d0
                  addq.w   #1,d0
                  beq.s    cs1_last\1
                  EMM      CS_OLD2+UP2,2           ;move.w 2(a1),d2
                  EMM      CS_EORW+UP2,CS_ANDW+4   ;eor.w d2,d0 / and.w d4,d0
                  EM       CS_EORW+UP2
cs1_last\1:       EM       CS_WRL
                  bra      cs_end
cs1_alone\1:      cmpi.w   #16,d2                 ;or behind it
                  bcs.s    cs1_short\1
                  subq.l   #4,a2
                  EM       CS_RDL+UP1
                  CSROT    \1,1
                  bra.s    cs1_join\1
cs1_short\1:      subq.l   #2,a2
                  IFEQ     \1
                  EMM      CS_RDW+UP1,CS_SWAP+1
                  EM       CS_ROLL+1
                  ELSE
                  EMM      CS_RDW+UP1,CS_RORL+1    ;(the same as a swap before and one after it)
                  ENDC
cs1_join\1:       EMM      CS_EORW+UP1,CS_ANDW+6
                  EMM      CS_EORW+UP1,CS_WRL
                  move.w   a6,d0
                  addq.w   #1,d0
                  beq.s    cs1_whole_end\1
                  EMM      CS_SWAP+1,CS_OLDW+UP2   ;swap d1 / move.w (a1),d2
                  EMM      CS_EORW+UP2+1,CS_ANDW+4+UP1 ;eor.w d2,d1 / and.w d4,d1
                  EM       CS_EORO+UP1             ;eor.w d1,(a1)+
                  bra      cs_end
cs1_whole_end\1:  EMM      CS_SWAP+1,CS_WRW+1
                  bra      cs_end
cs1_pair\1:       move.l   (a0)+,d1
                  IFEQ     \1
                  rol.l    d7,d1
                  ELSE
                  ror.l    d7,d1
                  swap     d1
                  ENDC
                  eor.w    d1,d0
                  and.w    d6,d0
                  eor.w    d1,d0
                  move.l   d0,(a1)+
                  move.l   (a0)+,d0
                  IFEQ     \1
                  rol.l    d7,d0
                  ELSE
                  ror.l    d7,d0
                  swap     d0
                  ENDC
                  eor.w    d0,d1
                  and.w    d6,d1
                  eor.w    d0,d1
                  move.l   d1,(a1)+
                  ENDM
                  CS1LOOP  0
cs1_right:        neg.w    d7
                  addi.w   #16,d7
                  CS1LOOP  1

;----------------------------------------------------------------------------------------------------------------------
; The end of every loop: a2/a3 from the end of a line to the start of the next   a6 last mask (d4 in the loop)
cs_end:           move.w   a2,d0
                  beq.s    cs_end_1
                  move.w   #$41e8,(a5)+           ;lea x(a0),a0
                  move.w   d0,(a5)+
cs_end_1:         move.w   a3,d0
                  beq.s    cs_end_2
                  move.w   #$43e9,(a5)+           ;lea x(a1),a1
                  move.w   d0,(a5)+
cs_end_2:         move.w   #$51cd,(a5)+           ;dbra d5,...
                  move.l   #gen_code,d0
                  sub.l    a5,d0
                  move.w   d0,(a5)+
                  move.w   #$4e75,(a5)            ;rts
                  move.l   a6,d4
                  jsr      gen_code
                  movea.l  (sp)+,a6
                  lea      6*4(sp),sp
                  cmp.w    d0,d0                  ;Z set
                  rts

;----------------------------------------------------------------------------------------------------------------------
; Two and four planes. In the loop: d0/d1 the last word of planes 0/1 (turned, the halves changed over) and the next one, in turn
;   d2/d3 the same for planes 2/3   d6 what comes from the word before   d7 how far
;   two planes: d2 what was on the screen   d3 what stays there at the left   d4 what is drawn at the right
;   four planes: d4 what was on the screen (the masks are in the instructions)
; d1 first pixel   d2 last pixel   d4 words - 1   d6 words to bytes   d7 to the left
cs_many:          move.w   d4,d0
                  lsl.w    d6,d0
                  suba.w   d0,a2
                  suba.w   d0,a3
                  moveq    #1,d0
                  lsl.w    d6,d0                  ;d0 bytes of one word of all planes: 4 or 8
                  suba.w   d0,a3                  ;a3 from the end of a line to the start of the next
                  add.w    d1,d1
                  move.w   0(a4,d1.w),d3
                  not.w    d3
                  move.w   d3,d1
                  swap     d3
                  move.w   d1,d3                  ;d3 left mask, 0 when the first word is a whole one
                  add.w    d2,d2
                  move.w   hw_last-hw_first(a4,d2.w),d1
                  swap     d1
                  move.w   hw_last-hw_first(a4,d2.w),d1
                  movea.l  d1,a6                  ;a6 right mask, -1 for a whole word
                  lsr.w    #1,d2
                  moveq    #0,d1
                  tst.w    d7
                  bpl.s    csm_left
                  moveq    #1,d1                  ;d1 1: to the right, nothing of the word before the first one is needed
                  addi.w   #16,d7
                  bra.s    csm_far
csm_left:         suba.w   d0,a2
csm_far:          add.w    d7,d2
                  cmpi.w   #16,d2                 ;does the last word get something from one more word of the source?
                  scc      d2                     ;d2.b
                  bcs.s    csm_mask
                  suba.w   d0,a2
csm_mask:         moveq    #-1,d6
                  lsl.w    d7,d6
                  move.w   d6,-(sp)
                  swap     d6
                  move.w   (sp)+,d6               ;d6
                  sub.w    d1,d4                  ;d4 words that are the same as all the others
                  cmpi.w   #6,d7
                  bls.s    csm_dir_left
                  neg.w    d7
                  addi.w   #16,d7
                  cmpi.w   #4,d0
                  beq      csm_21
                  bra      csm_41
csm_dir_left:     cmpi.w   #4,d0
                  bne      csm_40

; CSMGET: the next long, turned: \1 direction   \2 register
CSMGET            MACRO
                  IFEQ     \1
                  EMM      CS_RDL+\2*UP1,CS_ROLL+\2
                  EM       CS_SWAP+\2
                  ELSE
                  EMM      CS_RDL+\2*UP1,CS_RORL+\2
                  ENDC
                  ENDM
; CSMAND: and.l with a mask: \1 planes   \2 register   \3 mask register with two planes   \4 where the mask is now
CSMAND            MACRO
                  IFEQ     \1-2
                  EM       CS_ANDL+\3+\2*UP1
                  ELSE
                  EM       CS_ANDI+\2
                  move.l   \4,(a5)+
                  ENDC
                  ENDM
; CSMHEAD: the first word, when it is read: \1 planes   \2 direction   \3 register   \4 0 or 4, planes 0/1 or 2/3   \5 number
CSMHEAD           MACRO
                  IFEQ     \2
                  EMM      CS_RDL+\3*UP1,CS_ROLL+\3
                  ELSE
                  EMM      CS_RDL+\3*UP1,CS_RORL+\3
                  EM       CS_SWAP+\3
                  ENDC
                  tst.w    d3
                  beq.s    csm_whole\1\2\3
                  IFEQ     \4
                  EM       CS_OLDL+\1*UP1
                  ELSE
                  EMM      CS_OLD4+\1*UP1,4
                  ENDC
                  EM       CS_EORL+\3*UP1+\1       ;eor.l dn,d2
                  CSMAND   \1,\1,3,d3
                  EM       CS_EORL+\1*UP1+\3       ;eor.l d2,dn
csm_whole\1\2\3:
                  ENDM
; CSMFIRST: the first word when the one before it is not needed: \1 planes   \2 direction   \3 old and result   \4 next
CSMFIRST          MACRO
                  EM       CS_OLDL+\3*UP1
                  CSMGET   \2,\4
                  EM       CS_EORL+\4*UP1+\3
                  CSMAND   \1,\3,3,d3
                  EMM      CS_EORL+\4*UP1+\3,CS_WRL+\3
                  EM       CS_SWAP+\4
                  ENDM
; CSMTAIL: the last word: \1 planes   \2 direction   \3 result   \4 next
CSMTAIL           MACRO
                  tst.b    d2
                  beq.s    csm_short\1\2\3
                  CSMGET   \2,\4
                  EMM      CS_EORL+\4*UP1+\3,CS_ANDL+6+\3*UP1
                  EM       CS_EORL+\4*UP1+\3
                  move.w   a6,d0
                  addq.w   #1,d0
                  beq.s    csm_write\1\2\3
                  EMM      CS_OLDL+\1*UP1,CS_EORL+\1*UP1+\3
                  CSMAND   \1,\3,4,a6
                  EM       CS_EORL+\1*UP1+\3
                  bra.s    csm_write\1\2\3
csm_short\1\2\3:  EMM      CS_OLDL+\4*UP1,CS_EORL+\4*UP1+\3
                  CSMAND   \1,\3,4,a6
                  EM       CS_EORL+\4*UP1+\3
csm_write\1\2\3:  EM       CS_WRL+\3
                  ENDM
; CSMSTEP: the instructions for one long in between: \1 direction   \2 last one and result   \3 next
CSMSTEP           MACRO
                  move.l   (a0)+,\3
                  IFEQ     \1
                  rol.l    d7,\3
                  swap     \3
                  ELSE
                  ror.l    d7,\3
                  ENDC
                  eor.l    \3,\2
                  and.l    d6,\2
                  eor.l    \3,\2
                  move.l   \2,(a1)+
                  swap     \3
                  ENDM
; CSMLOOP: the whole loop: \1 planes   \2 direction
CSMLOOP           MACRO
                  tst.w    d1
                  bne      csm_first\1\2
                  btst     #0,d4                  ;in the end the last one has to be in d0 (and d2)
                  bne      csm_head_odd\1\2
                  CSMHEAD  \1,\2,0,0
                  IFEQ     \1-4
                  CSMHEAD  \1,\2,2,4
                  ENDC
                  bra      csm_middle\1\2
csm_head_odd\1\2: CSMHEAD  \1,\2,1,0
                  IFEQ     \1-4
                  CSMHEAD  \1,\2,3,4
                  ENDC
                  bra      csm_single\1\2
csm_first\1\2:    btst     #0,d4
                  bne      csm_first_odd\1\2
                  CSMFIRST \1,\2,1,0
                  IFEQ     \1-4
                  CSMFIRST \1,\2,3,2
                  ENDC
                  bra      csm_middle\1\2
csm_first_odd\1\2: CSMFIRST \1,\2,0,1
                  IFEQ     \1-4
                  CSMFIRST \1,\2,2,3
                  ENDC
csm_single\1\2:   lea      csm_half\1\2(pc),a4
                  REPT     (7+(1-\2))*\1/4
                  move.l   (a4)+,(a5)+
                  ENDR
                  IFEQ     \1+\2-3                ;seven words
                  move.w   (a4)+,(a5)+
                  ENDC
csm_middle\1\2:   lsr.w    #1,d4
                  beq.s    csm_tail\1\2
                  subq.w   #1,d4
csm_pairs\1\2:    lea      csm_pair\1\2(pc),a4
                  REPT     (7+(1-\2))*\1/2
                  move.l   (a4)+,(a5)+
                  ENDR
                  dbra     d4,csm_pairs\1\2
csm_tail\1\2:     CSMTAIL  \1,\2,0,1
                  IFEQ     \1-4
                  CSMTAIL  \1,\2,2,3
                  ENDC
                  bra      cs_end
csm_pair\1\2:     CSMSTEP  \2,d0,d1
                  IFEQ     \1-4
                  CSMSTEP  \2,d2,d3
                  ENDC
csm_half\1\2:     CSMSTEP  \2,d1,d0
                  IFEQ     \1-4
                  CSMSTEP  \2,d3,d2
                  ENDC
                  ENDM
csm_20:           CSMLOOP  2,0
csm_21:           CSMLOOP  2,1
csm_40:           CSMLOOP  4,0
csm_41:           CSMLOOP  4,1

;----------------------------------------------------------------------------------------------------------------------
; Eight pixels to one side or the other: columns of whole bytes. The first column is 0 at the destination and 1 at the source, or
; the other way round.   d1 first pixel   d2 last pixel   d4 words - 1   d6 words to bytes
cs_eight:         moveq    #7,d0
                  and.w    d1,d0
                  moveq    #-1,d3
                  lsr.b    d0,d3                  ;d3.b left mask
                  lsr.w    #3,d1                  ;d1 first column
                  moveq    #7,d0
                  and.w    d2,d0
                  eori.w   #7,d0
                  lsr.w    #3,d2
                  add.w    d4,d2
                  add.w    d4,d2
                  sub.w    d1,d2                  ;d2 columns - 1
                  moveq    #-1,d4
                  lsl.b    d0,d4                  ;d4.b right mask
                  cmpi.w   #1,d6
                  bne.s    cs8_many

                  adda.w   d1,a1
                  eori.w   #1,d1
                  adda.w   d1,a0
                  suba.w   d2,a2
                  subq.l   #1,a2
                  suba.w   d2,a3
                  subq.l   #1,a3
                  cmpi.b   #$ff,d3
                  beq.s    cs8_left
                  subq.w   #1,d2
                  EMM      $1018,$1211            ;move.b (a0)+,d0 / move.b (a1),d1
                  EMM      $b300,$c003            ;eor.b d1,d0 / and.b d3,d0
                  EM       $b119                  ;eor.b d0,(a1)+
cs8_left:         movea.l  d4,a6
                  addq.b   #1,d4
                  beq.s    cs8_whole
                  subq.w   #1,d2                  ;(d2 -1: there are only the two edges)
cs8_whole:        addq.w   #1,d2                  ;d2 whole bytes
                  move.w   d2,d0
                  lsr.w    #1,d0
                  beq.s    cs8_one
                  subq.w   #1,d0
                  move.l   #$12d812d8,d1          ;move.b (a0)+,(a1)+
cs8_bytes:        move.l   d1,(a5)+
                  dbra     d0,cs8_bytes
cs8_one:          lsr.w    #1,d2
                  bcc.s    cs8_right
                  EM       $12d8
cs8_right:        tst.b    d4
                  beq      cs_end
                  EMM      $1018,$1211
                  EMM      $b300,$c004            ;eor.b d1,d0 / and.b d4,d0
                  EM       $b119
                  bra      cs_end

; two and four planes: d0/d1 where the column is in a line: destination, source   d6 from one word to the next
cs8_many:         move.b   d3,d0                  ;the same mask for all planes
                  lsl.w    #8,d3
                  move.b   d0,d3
                  move.w   d3,d0
                  swap     d3
                  move.w   d0,d3
                  move.b   d4,d0
                  lsl.w    #8,d4
                  move.b   d0,d4
                  move.w   d4,d0
                  swap     d4
                  move.w   d0,d4
                  movea.l  d4,a6                  ;a6 right mask
                  addq.w   #1,d2                  ;d2 columns
                  move.w   d1,d0
                  eori.w   #1,d1
                  cmpi.w   #2,d6
                  bne      cs8_four

                  cmpi.b   #$ff,d3
                  beq.s    cs8_2left
                  subq.w   #1,d2
                  bsr.s    cs8_2edge
                  EMM      $c043,$b340            ;and.w d3,d0 / eor.w d1,d0
                  EM       $0189                  ;movep.w d0,x(a1)
                  move.w   d0,(a5)+
                  bsr.s    cs8_2next
cs8_2left:        addq.b   #1,d4                  ;(0 for a whole one)
                  beq.s    cs8_2whole
                  subq.w   #1,d2
cs8_2whole:       subq.w   #4,d2
                  bmi.s    cs8_2rest
                  moveq    #1,d6                  ;d6/d7 from this column to the one after it: destination, source
                  moveq    #3,d7
                  btst     #0,d0
                  beq.s    cs8_2loop
                  exg      d6,d7
cs8_2loop:        EM       $0148                  ;movep.l x(a0),d0      four columns: 0 and 2, 1 and 3
                  move.w   d1,(a5)+
                  add.w    d7,d1
                  EM       $0348                  ;movep.l x(a0),d1      (all read before any is written: it may be the same line)
                  move.w   d1,(a5)+
                  sub.w    d7,d1
                  EM       $01c9                  ;movep.l d0,x(a1)
                  move.w   d0,(a5)+
                  add.w    d6,d0
                  EM       $03c9                  ;movep.l d1,x(a1)
                  move.w   d0,(a5)+
                  sub.w    d6,d0
                  addq.w   #8,d0
                  addq.w   #8,d1
                  subq.w   #4,d2
                  bpl.s    cs8_2loop
cs8_2rest:        addq.w   #4,d2
                  beq.s    cs8_2right
cs8_2word:        EM       $0108                  ;movep.w x(a0),d0
                  move.w   d1,(a5)+
                  EM       $0189                  ;movep.w d0,x(a1)
                  move.w   d0,(a5)+
                  bsr.s    cs8_2next
                  subq.w   #1,d2
                  bne.s    cs8_2word
cs8_2right:       tst.b    d4
                  beq      cs_end
                  bsr.s    cs8_2edge
                  EMM      $c044,$b340            ;and.w d4,d0 / eor.w d1,d0
                  EM       $0189
                  move.w   d0,(a5)+
                  bra      cs_end
cs8_2edge:        EM       $0108                  ;movep.w x(a0),d0
                  move.w   d1,(a5)+
                  EM       $0309                  ;movep.w x(a1),d1
                  move.w   d0,(a5)+
                  EM       $b340                  ;eor.w d1,d0
                  rts
cs8_2next:        btst     #0,d0                  ;the next column: the other byte of this word or the first one of the next
                  beq.s    cs8_2even
                  addq.w   #3,d0
                  addq.w   #1,d1
                  rts
cs8_2even:        addq.w   #1,d0
                  addq.w   #3,d1
                  rts

cs8_four:         cmpi.b   #$ff,d3
                  beq.s    cs8_4left
                  subq.w   #1,d2
                  bsr.s    cs8_4edge
                  EMM      $c083,$b380            ;and.l d3,d0 / eor.l d1,d0
                  EM       $01c9                  ;movep.l d0,x(a1)
                  move.w   d0,(a5)+
                  bsr.s    cs8_4next
cs8_4left:        addq.b   #1,d4
                  beq.s    cs8_4whole
                  subq.w   #1,d2
cs8_4whole:       subq.w   #1,d2
                  bmi.s    cs8_4right
cs8_4loop:        EM       $0148                  ;movep.l x(a0),d0
                  move.w   d1,(a5)+
                  EM       $01c9                  ;movep.l d0,x(a1)
                  move.w   d0,(a5)+
                  bsr.s    cs8_4next
                  dbra     d2,cs8_4loop
cs8_4right:       tst.b    d4
                  beq      cs_end
                  bsr.s    cs8_4edge
                  EMM      $c084,$b380            ;and.l d4,d0 / eor.l d1,d0
                  EM       $01c9
                  move.w   d0,(a5)+
                  bra      cs_end
cs8_4edge:        EM       $0148                  ;movep.l x(a0),d0
                  move.w   d1,(a5)+
                  EM       $0349                  ;movep.l x(a1),d1
                  move.w   d0,(a5)+
                  EM       $b380                  ;eor.l d1,d0
                  rts
cs8_4next:        btst     #0,d0
                  beq.s    cs8_4even
                  addq.w   #7,d0
                  addq.w   #1,d1
                  rts
cs8_4even:        addq.w   #1,d0
                  addq.w   #7,d1
                  rts
