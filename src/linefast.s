; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; linefast.s - sloping lines drawn a run at a time. Part of EVDI. New code, 24 December 2026.
; The original steps from pixel to pixel and tests at each one whether the line moves to the next row (or column). A line has
; only two lengths of run, long side / short side and one more, so here one division at the start gives both, and after that
; there is one test for each run. The pixels are exactly those of the original (Bresenham with the same start value).
;
; lf_flat and lf_steep: from line (line.s), after clipping.
;   d0/d1 left end   d2/d3 right end   d4 width   d5 height (positive)   d6 line pattern   a1 -> wr_mode   a6 workstation
;   d0-d7/a1 may be changed
; Solid black lines (replace, transparent) and solid lines in XOR mode on the screen; anything else goes on to the driver.

LF_FLAT           EQU      14                     ;with less than this between width and height, and
LF_STEEP          EQU      14                     ;between height and twice the width, the set-up would not pay
LFXOR             MACRO                           ;from the entries for OR to the ones for XOR
                  IFD      FALCON
                  addi.w   #16,\1
                  ELSE
                  addq.w   #8,\1
                  ENDC
                  ENDM
LFTAB             MACRO                           ;name, table: by planes - 1
                  IFD      FALCON
                  dc.w     \1o1-\2,\1o2-\2,0,\1o4-\2,0,0,0,\1o8-\2
                  dc.w     \1e1-\2,\1e2-\2,0,\1e4-\2,0,0,0,\1e8-\2
                  ELSE
                  dc.w     \1o1-\2,\1o2-\2,0,\1o4-\2
                  dc.w     \1e1-\2,\1e2-\2,0,\1e4-\2
                  ENDC
                  ENDM

lf_flat:          move.w   (a1),d7
                  cmp.w    #$ffff,d6
                  bne      line_driver
                  tst.w    bitmap_width(a6)
                  bne      line_driver
                  subq.w   #MD_XOR-MD_REPLACE,d7  ;0 for XOR
                  bgt      line_driver            ;reverse transparent
                  beq.s    lf_f_mode
                  cmpi.w   #BLACK,l_color(a6)
                  bne      line_driver
lf_f_mode:        tst.w    d5
                  beq      line_driver            ;level (after clipping)

; More across than down: horizontal runs. The masks are looked up with bit * 4 - 64, so that the sign shows when a run goes over
; the end of the word.
                  movem.l  a0/a2-a5,-(sp)
                  movea.w  d5,a0                  ;short side
                  movea.w  d4,a2                  ;long side
                  bsr      lf_start
                  add.w    d4,d4
                  add.w    d4,d4
                  subi.w   #64,d4
                  lea      lf_masks,a3
                  cmp.w    #15,d6
                  bhi.s    lf_hlong

                  add.w    d0,d0
                  add.w    d0,d0
                  move.w   d0,-(sp)               ;last run * 4, for the kernel
                  lsl.w    #4,d0
                  lea      0(a3,d0.w),a5          ;masks of the last run
                  add.w    d7,d7
                  add.w    d7,d7
                  move.w   d7,d0
                  lsl.w    #4,d0
                  lea      0(a3,d0.w),a4          ;of the first
                  add.w    d6,d6
                  add.w    d6,d6
                  move.w   d6,d0
                  lsl.w    #4,d0
                  lea      0(a3,d0.w),a2          ;of the shorter run in between
                  lea      64(a2),a3              ;of the longer
                  swap     d6                     ;d6 high word shorter run * 4
                  move.w   d7,d6                  ;low word first run * 4
                  move.w   a0,d0
                  subq.w   #2,d0                  ;runs in between - 1
                  lea      lf_next,a0
                  move.w   r_planes(a6),d7
                  add.w    d7,d7
                  cmpi.w   #MD_XOR-1,wr_mode(a6)
                  bne.s    lf_hs_go
                  LFXOR    d7
lf_hs_go:         move.w   lf_hs_tab(pc,d7.w),d7
                  jsr      lf_hs_tab(pc,d7.w)
                  addq.l   #2,sp
                  movem.l  (sp)+,a0/a2-a5
                  rts
lf_hs_tab:
                  LFTAB    lf_hs_,lf_hs_tab

lf_hlong:         move.w   d0,-(sp)               ;last run
                  movea.w  d1,a4
                  movea.w  d2,a5
                  move.w   a0,d0
                  subq.w   #2,d0
                  lea      lf_next,a0
                  lea      16*64(a3),a2           ;masks from a bit to the end of the word
                  moveq    #-1,d2
                  move.w   r_planes(a6),d1
                  add.w    d1,d1
                  cmpi.w   #MD_XOR-1,wr_mode(a6)
                  bne.s    lf_hl_go
                  LFXOR    d1
lf_hl_go:         move.w   lf_hl_tab(pc,d1.w),d1
                  jsr      lf_hl_tab(pc,d1.w)
                  addq.l   #2,sp
                  movem.l  (sp)+,a0/a2-a5
                  rts
lf_hl_tab:
                  LFTAB    lf_hl_,lf_hl_tab

; More down than across: upright runs
lf_steep:         move.w   (a1),d7
                  cmp.w    #$ffff,d6
                  bne      line_driver
                  tst.w    bitmap_width(a6)
                  bne      line_driver
                  subq.w   #MD_XOR-MD_REPLACE,d7
                  bgt      line_driver
                  beq.s    lf_s_mode
                  cmpi.w   #BLACK,l_color(a6)
                  bne      line_driver
lf_s_mode:        tst.w    d4
                  beq      line_driver            ;upright (after clipping)
                  movem.l  a0/a2-a5,-(sp)
                  movea.w  d4,a0
                  movea.w  d5,a2
                  bsr      lf_start
                  movea.w  d0,a4                  ;last run
                  move.w   r_planes(a6),d0
                  add.w    d0,d0
                  cmpi.w   #MD_XOR-1,wr_mode(a6)
                  bne.s    lf_vs_go
                  LFXOR    d0
lf_vs_go:         cmp.w    #15,d6
                  bhi.s    lf_vlong
                  move.w   lf_vs_tab(pc,d0.w),d0
                  jsr      lf_vs_tab(pc,d0.w)
                  movem.l  (sp)+,a0/a2-a5
                  rts
lf_vlong:         move.w   a4,lf_lastrun
                  move.w   lf_vl_tab(pc,d0.w),d0
                  jsr      lf_vl_tab(pc,d0.w)
                  movem.l  (sp)+,a0/a2-a5
                  rts
lf_vs_tab:
                  LFTAB    lf_vs_,lf_vs_tab
lf_vl_tab:
                  LFTAB    lf_vl_,lf_vl_tab

; d0/d1 left end   d3 y of the right end   a0 short side   a2 long side (both at least 1)
; -> a1 first word   d5 bytes to the next row (negative upwards)   d4 bit in the word
;    d6 length of the shorter run   d7 of the first run   d0 of the last one (can be 0 without the last pixel)
;    d3 remainder now   d1 taken from it with each run   d2 added when it goes below 0, and then the run is one longer
lf_start:         move.w   BYTES_LIN.w,d5
                  movea.l  v_bas_ad.w,a1
                  move.w   d5,d6
                  mulu     d1,d6
                  adda.l   d6,a1
                  cmp.w    d1,d3
                  bge.s    lf_st_down
                  neg.w    d5
lf_st_down:       moveq    #15,d4
                  and.w    d0,d4
                  sub.w    d4,d0
                  lsr.w    #3,d0
                  move.w   r_planes(a6),d1
                  beq.s    lf_st_word
                  add.w    d0,d0
                  subq.w   #1,d1
                  beq.s    lf_st_word
                  add.w    d0,d0
                  IFD      FALCON
                  subq.w   #2,d1
                  beq.s    lf_st_word
                  add.w    d0,d0
                  ENDC
lf_st_word:       adda.w   d0,a1
                  moveq    #0,d0
                  move.w   a2,d0
                  subq.w   #1,d0
                  move.w   a0,d2
                  add.w    d2,d2                  ;twice the short side
                  divu     d2,d0
                  move.w   d0,d6
                  swap     d0
                  addq.w   #1,d0
                  move.w   d2,d3
                  sub.w    d0,d3                  ;Z set if the division would have come out even one pixel later
                  seq      d1                     ;then the last run is one longer than the first
                  move.w   d6,d7
                  addq.w   #1,d7
                  add.w    d6,d6
                  cmp.w    a0,d0                  ;long side / short side from the same division
                  bcs.s    lf_st_quot
                  addq.w   #1,d6
                  sub.w    a0,d0
                  cmp.w    a0,d0
                  bcs.s    lf_st_quot
                  addq.w   #1,d6
                  sub.w    a0,d0
lf_st_quot:       add.w    d0,d0
                  ext.w    d1
                  neg.w    d1
                  exg      d0,d1
                  add.w    d7,d0
                  add.w    l_lastpix(a6),d0
                  rts

; Kernels. Names: hs, hl horizontal runs up to 16 pixels and longer, vs, vl upright; o OR, e XOR; 1, 2 or 4 planes, 8 on the Falcon.
LFMORE            MACRO                           ;op,planes: d7 to the planes from the third on
                  IFGE     \2-4
                  \1.l     d7,4(a1)
                  ENDC
                  IFEQ     \2-8
                  \1.l     d7,8(a1)
                  \1.l     d7,12(a1)
                  ENDC
                  ENDM
LFMOREP           MACRO
                  IFGE     \2-4
                  \1.l     d7,(a1)+
                  ENDC
                  IFEQ     \2-8
                  \1.l     d7,(a1)+
                  \1.l     d7,(a1)+
                  ENDC
                  ENDM
LFNEXT            MACRO                           ;planes: the next word
                  IFEQ     \1-8
                  lea      16(a1),a1
                  ELSE
                  addq.l   #\1*2,a1
                  ENDC
                  ENDM
LFB               MACRO                           ;condition,label,planes: a branch that is too far for a short one with eight planes
                  IFEQ     \3-8
                  b\1      \2
                  ELSE
                  b\1.s    \2
                  ENDC
                  ENDM
LFOVER            MACRO                           ;op,size,planes: the pixels in the next word, d4 is now their number * 4
                  move.\2  0(a0,d4.w),d7
                  LFNEXT   \3
                  \1.\2    d7,(a1)
                  LFMORE   \1,\3
                  subi.w   #64,d4
                  ENDM

LFHS              MACRO                           ;name,op,size,planes
\1:               move.\3  0(a4,d4.w),d7
                  \2.\3    d7,(a1)
                  LFMORE   \2,\4
                  add.w    d6,d4
                  bmi.s    \1_first
                  LFOVER   \2,\3,\4
\1_first:         adda.w   d5,a1
                  swap     d6
                  tst.w    d0
                  bmi.s    \1_last
\1_row:           sub.w    d1,d3
                  bcs.s    \1_long
                  move.\3  0(a2,d4.w),d7
                  \2.\3    d7,(a1)
                  LFMORE   \2,\4
                  add.w    d6,d4
                  bpl.s    \1_over
\1_next:          adda.w   d5,a1
                  dbra     d0,\1_row
\1_last:          move.\3  0(a5,d4.w),d7
                  \2.\3    d7,(a1)
                  LFMORE   \2,\4
                  add.w    4(sp),d4
                  ble.s    \1_exit
                  LFOVER   \2,\3,\4
\1_exit:          rts
\1_long:          add.w    d2,d3
                  move.\3  0(a3,d4.w),d7
                  \2.\3    d7,(a1)
                  LFMORE   \2,\4
                  addq.w   #4,d4
                  add.w    d6,d4
                  bmi.s    \1_next
\1_over:          LFOVER   \2,\3,\4
                  adda.w   d5,a1
                  dbra     d0,\1_row
                  bra.s    \1_last
                  ENDM

LFLONG            MACRO                           ;label,op,size,planes: d1 = pixels past the end of this word * 4, 0 or more
                  move.\3  0(a2,d4.w),d7
                  \2.\3    d7,(a1)+
                  LFMOREP  \2,\4
                  move.w   d1,d7
                  lsr.w    #6,d7
                  beq.s    \1_none
                  subq.w   #1,d7
\1_fill:
                  IFC      '\2','or'
                  move.\3  d2,(a1)+
                  IFGE     \4-4
                  move.l   d2,(a1)+
                  ENDC
                  IFEQ     \4-8
                  move.l   d2,(a1)+
                  move.l   d2,(a1)+
                  ENDC
                  ELSE
                  not.\3   (a1)+
                  IFGE     \4-4
                  not.l    (a1)+
                  ENDC
                  IFEQ     \4-8
                  not.l    (a1)+
                  not.l    (a1)+
                  ENDC
                  ENDC
                  dbra     d7,\1_fill
\1_none:          moveq    #63,d7
                  and.w    d7,d1
                  beq.s    \1_even
                  move.\3  0(a0,d1.w),d7
                  \2.\3    d7,(a1)
                  LFMORE   \2,\4
\1_even:          subi.w   #64,d1
                  move.w   d1,d4
                  ENDM

LFANY             MACRO                           ;label,op,size,planes: d7 pixels, any number
                  move.w   d7,d1
                  add.w    d1,d1
                  add.w    d1,d1
                  add.w    d4,d1
                  bpl.s    \1_more
                  lsl.w    #6,d7
                  add.w    d4,d7
                  move.\3  0(a3,d7.w),d7
                  \2.\3    d7,(a1)
                  LFMORE   \2,\4
                  move.w   d1,d4
                  bra.s    \1_done
\1_more:          LFLONG   \1,\2,\3,\4
\1_done:
                  ENDM

LFHL              MACRO                           ;name,op,size,planes
\1:               LFANY    \1f,\2,\3,\4
                  adda.w   d5,a1
                  tst.w    d0
                  bmi.s    \1_last
\1_row:           move.w   d6,d7
                  sub.w    a4,d3
                  bcc.s    \1_same
                  add.w    a5,d3
                  addq.w   #1,d7
\1_same:          move.w   d7,d1
                  add.w    d1,d1
                  add.w    d1,d1
                  add.w    d4,d1
                  LFLONG   \1r,\2,\3,\4
                  adda.w   d5,a1
                  dbra     d0,\1_row
\1_last:          move.w   4(sp),d7
                  LFANY    \1l,\2,\3,\4
                  rts
                  ENDM

LFDOT             MACRO                           ;op,size,planes: one pixel, next row
                  IFGE     \3-4
                  \1.l     d7,(a1)+
                  ENDC
                  IFEQ     \3-8
                  \1.l     d7,(a1)+
                  \1.l     d7,(a1)+
                  ENDC
                  \1.\2    d7,(a1)
                  adda.w   d5,a1
                  ENDM

LFVS              MACRO                           ;name,op,size,planes
\1:               move.w   a0,d0
                  IFEQ     \4-4
                  subq.w   #4,d5
                  ENDC
                  IFEQ     \4-8
                  subi.w   #12,d5
                  ENDC
                  subq.w   #1,d0                  ;runs in between
                  lea      \1_end(pc),a5
                  movea.l  a5,a2
                  add.w    d7,d7
                  add.w    d6,d6
                  IFGE     \4-4                   ;(ten bytes of program for each pixel with eight planes, six with four)
                  suba.w   d7,a5
                  suba.w   d6,a2
                  ENDC
                  add.w    d7,d7
                  add.w    d6,d6
                  IFEQ     \4-8
                  add.w    d7,d7
                  add.w    d6,d6
                  ENDC
                  suba.w   d7,a5                  ;where to jump in for the first run
                  suba.w   d6,a2                  ;for the shorter run
                  IFEQ     \4-8
                  lea      -10(a2),a3
                  ENDC
                  IFEQ     \4-4
                  lea      -6(a2),a3              ;for the longer one
                  ENDC
                  IFLE     \4-2
                  lea      -4(a2),a3
                  ENDC
                  move.l   #$80008000,d7
                  lsr.l    d4,d7
                  jmp      (a5)
                  REPT     16
                  LFDOT    \2,\3,\4
                  ENDR
\1_end:           ror.\3   #1,d7
                  bcs.s    \1_word
                  dbra     d0,\1_next
\1_last:          move.w   a4,d4                  ;the last run
                  bra.s    \1_ltest
\1_lloop:         LFDOT    \2,\3,\4
\1_ltest:         dbra     d4,\1_lloop
                  rts
\1_word:
                  LFNEXT   \4
                  dbra     d0,\1_next
                  bra.s    \1_last
\1_next:          sub.w    d1,d3
                  bcs.s    \1_long
                  jmp      (a2)
\1_long:          add.w    d2,d3
                  jmp      (a3)
                  ENDM

; the same for runs of more than 16: whole blocks of 16 are counted in d4
LFVL              MACRO                           ;name,op,size,planes
\1:               move.w   d4,d0
                  move.w   d7,d4
                  subq.w   #1,d4                  ;first run
                  move.l   #$80008000,d7
                  lsr.l    d0,d7
                  IFEQ     \4-4
                  subq.w   #4,d5
                  ENDC
                  IFEQ     \4-8
                  subi.w   #12,d5
                  ENDC
\1_floop:         LFDOT    \2,\3,\4
                  dbra     d4,\1_floop
                  move.w   d6,d0                  ;the shorter run
                  subq.w   #1,d0
                  move.w   d0,d4
                  lsr.w    #4,d4
                  movea.w  d4,a4                  ;whole blocks before the end
                  and.w    #15,d0
                  addq.w   #1,d0
                  add.w    d0,d0
                  lea      \1_end(pc),a2
                  IFGE     \4-4
                  suba.w   d0,a2
                  ENDC
                  add.w    d0,d0
                  IFEQ     \4-8
                  add.w    d0,d0
                  ENDC
                  suba.w   d0,a2
                  move.w   d6,d0                  ;the longer one
                  move.w   d0,d4
                  lsr.w    #4,d4
                  movea.w  d4,a5
                  and.w    #15,d0
                  addq.w   #1,d0
                  add.w    d0,d0
                  lea      \1_end(pc),a3
                  IFGE     \4-4
                  suba.w   d0,a3
                  ENDC
                  add.w    d0,d0
                  IFEQ     \4-8
                  add.w    d0,d0
                  ENDC
                  suba.w   d0,a3
                  move.w   a0,d0
                  subq.w   #1,d0
                  bra      \1_column
\1_block:         REPT     16
                  LFDOT    \2,\3,\4
                  ENDR
\1_end:           dbra     d4,\1_block
\1_column:        ror.\3   #1,d7
                  bcs.s    \1_word
                  dbra     d0,\1_next
\1_last:          move.w   lf_lastrun,d4
                  bra.s    \1_ltest
\1_lloop:         LFDOT    \2,\3,\4
\1_ltest:         dbra     d4,\1_lloop
                  rts
\1_word:
                  LFNEXT   \4
                  dbra     d0,\1_next
                  bra.s    \1_last
\1_next:          sub.w    d1,d3
                  bcs.s    \1_long
                  move.w   a4,d4
                  jmp      (a2)
\1_long:          add.w    d2,d3
                  move.w   a5,d4
                  jmp      (a3)
                  ENDM

                  LFHS     lf_hs_o1,or,w,1
                  LFHS     lf_hs_o2,or,l,2
                  LFHS     lf_hs_o4,or,l,4
                  LFHS     lf_hs_e1,eor,w,1
                  LFHS     lf_hs_e2,eor,l,2
                  LFHS     lf_hs_e4,eor,l,4
                  IFD      FALCON
                  LFHS     lf_hs_o8,or,l,8
                  LFHS     lf_hs_e8,eor,l,8
                  ENDC
                  LFHL     lf_hl_o1,or,w,1
                  LFHL     lf_hl_o2,or,l,2
                  LFHL     lf_hl_o4,or,l,4
                  LFHL     lf_hl_e1,eor,w,1
                  LFHL     lf_hl_e2,eor,l,2
                  LFHL     lf_hl_e4,eor,l,4
                  IFD      FALCON
                  LFHL     lf_hl_o8,or,l,8
                  LFHL     lf_hl_e8,eor,l,8
                  ENDC
                  LFVS     lf_vs_o1,or,w,1
                  LFVS     lf_vs_o2,or,l,2
                  LFVS     lf_vs_o4,or,l,4
                  LFVS     lf_vs_e1,eor,w,1
                  LFVS     lf_vs_e2,eor,l,2
                  LFVS     lf_vs_e4,eor,l,4
                  IFD      FALCON
                  LFVS     lf_vs_o8,or,l,8
                  LFVS     lf_vs_e8,eor,l,8
                  ENDC
                  LFVL     lf_vl_o1,or,w,1
                  LFVL     lf_vl_o2,or,l,2
                  LFVL     lf_vl_o4,or,l,4
                  LFVL     lf_vl_e1,eor,w,1
                  LFVL     lf_vl_e2,eor,l,2
                  LFVL     lf_vl_e4,eor,l,4
                  IFD      FALCON
                  LFVL     lf_vl_o8,or,l,8
                  LFVL     lf_vl_e8,eor,l,8
                  ENDC

; The masks, once at start-up. lf_masks: 17 rows for 0 to 16 pixels, each with the 16 start bits, cut at the end of the word;
; lf_next: 0 to 15 pixels from the left. Always the same word twice, for two planes. All registers kept.
init_lines:       movem.l  d0-d3/a0,-(sp)
                  lea      lf_masks-64,a0
                  moveq    #0,d0                  ;number of pixels
init_ln_row:      moveq    #-1,d1
                  clr.w    d1
                  lsr.l    d0,d1                  ;that many ones at the left of the low word
                  and.l    #$ffff,d1
                  moveq    #15,d3
init_ln_bit:      move.w   d1,d2
                  swap     d2
                  move.w   d1,d2
                  move.l   d2,(a0)+
                  lsr.w    #1,d1
                  dbra     d3,init_ln_bit
                  addq.w   #1,d0
                  cmp.w    #17,d0
                  bne.s    init_ln_row
                  moveq    #0,d0
                  moveq    #15,d3
init_ln_next:     move.w   d0,d2
                  swap     d2
                  move.w   d0,d2
                  move.l   d2,(a0)+               ;lf_next
                  lsr.w    #1,d0
                  or.w     #$8000,d0
                  dbra     d3,init_ln_next
                  movem.l  (sp)+,d0-d3/a0
                  rts

                  BSS
                  AL16
                  ds.l     16                     ;row for 0 pixels
lf_masks:         ds.l     16*16
lf_next:          ds.l     16
lf_lastrun:       ds.w     1
                  TEXT
