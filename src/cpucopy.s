; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; cpucopy.s - copies without the blitter, for a 68000. Part of EVDI. New code, 24 December 2026.
; Like the fills in cpufill.s: the loop for one line is put together for each copy. Ten registers at a time (twelve if both edges are whole words) are read and written with
; movem, 9.2 cycles a word instead of the 15 to 18 of move.l and dbra.
; When both sides start at the same pixel of a word: scrolling up and down, menus and windows that are saved and put back.
; Everything that has to be shifted goes to cpushift.s.

; cpu_bitblt - tried after hw_bitblt (blit.s) and before the driver's own routine, with the same registers and the same Z flag:
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values set
;   Z set: done, all registers but a6 used. Z clear: d0-d5 kept, use the driver's routine.
cc_back:          movem.l  (sp)+,d0-d5
cc_no:            andi.b   #$fb,ccr               ;Z clear
                  rts
cc_shift:         dc.b     1,2,0,3                ;by planes - 1: words to bytes

cpu_bitblt:       tst.w    cpu020
                  bne      cp_030                 ;blit030.s
                  cmpi.w   #3,r_wmode(a6)         ;plain copy
                  bne.s    cc_no
                  move.w   d0,d6
                  eor.w    d2,d6
                  and.w    #15,d6                 ;the same pixel of a word?
                  bne      cs_copy                ;cpushift.s
                  move.w   r_dplanes(a6),d6       ;d6 planes - 1
                  cmp.w    r_splanes(a6),d6
                  bne.s    cc_no
                  cmpi.w   #3,d6
                  bhi.s    cc_no
                  movem.l  d0-d5,-(sp)
                  move.b   cc_shift(pc,d6.w),d6   ;d6 words to bytes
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
                  bcs.s    cc_back
                  moveq    #15,d7
                  and.w    d2,d7                  ;d7 first pixel in the word
                  lsr.w    #4,d0
                  lsl.w    d6,d0
                  adda.w   d0,a0                  ;a0 first word of the source
                  lsr.w    #4,d2
                  lsl.w    d6,d2
                  adda.w   d2,a1                  ;a1 of the destination
                  add.w    d7,d4                  ;last pixel
                  move.w   d4,d3
                  lsr.w    #4,d3                  ;d3 words in a line - 1
                  beq      cc_back                ;one word: not worth it
                  move.w   d3,d0
                  addq.w   #1,d0
                  lsl.w    d6,d0                  ;d0 bytes in a line
                  cmpi.w   #640,d0
                  bhi      cc_back

; which way? Up the screen or to somewhere else in memory: from the first line down. Down the screen: from the last line up. To the
; right on the same lines it would have to go backwards through the line: not here
                  cmpa.l   a0,a1
                  bcs.s    cc_way
                  beq.s    cc_way
                  move.l   a1,d1
                  sub.l    a0,d1
                  move.w   a2,d2
                  ext.l    d2
                  cmp.l    d2,d1
                  bcs      cc_back
                  move.w   a2,d1
                  mulu     d5,d1
                  adda.l   d1,a0
                  move.w   a3,d1
                  mulu     d5,d1
                  adda.l   d1,a1
                  move.w   a2,d1
                  neg.w    d1
                  movea.w  d1,a2
                  move.w   a3,d1
                  neg.w    d1
                  movea.w  d1,a3
cc_way:           suba.w   d0,a2                  ;a2/a3 from the end of a line to the start of the next
                  suba.w   d0,a3

; the masks: d1 for the first word, d2 for the last, twice for two planes; 0 when the whole word is copied
cc_masks:         lea      hw_first,a4
                  add.w    d7,d7
                  beq.s    cc_mask_none
                  move.w   0(a4,d7.w),d7
                  subq.w   #1,d3
cc_mask_none:     move.w   d7,d1
                  swap     d1
                  move.w   d7,d1
                  moveq    #15,d7
                  and.w    d7,d4
                  eor.w    d4,d7
                  beq.s    cc_mask_full
                  add.w    d4,d4
                  move.w   hw_last-hw_first(a4,d4.w),d7
                  subq.w   #1,d3
cc_mask_full:     move.w   d7,d2
                  swap     d2
                  move.w   d7,d2
                  addq.w   #1,d3
                  lsl.w    d6,d3                  ;d3 bytes between the edges
                  subq.w   #1,d6                  ;d6 0, 1, 2 for one, two, four planes
                  add.w    d6,d6

                  lea      gen_code,a5
                  tst.w    d1
                  beq.s    cc_make_middle
                  lea      cc_first(pc),a4
                  adda.w   d6,a4
                  bsr      cc_template
cc_make_middle:   move.w   d3,-(sp)
                  moveq    #0,d7                  ;d7 how far in the line
                  moveq    #40,d0                 ;d0 bytes at a time, a4 the registers for them: d0-d4/a2-a6
                  movea.w  #$7c1f,a4
                  move.w   d1,d4
                  or.w     d2,d4
                  bne.s    cc_make_next
                  moveq    #48,d0                 ;no edges, so nothing in d6 and d7: these too
                  movea.w  #$7cdf,a4
                  bra.s    cc_make_next
cc_make_tens:     move.w   #$4cd8,(a5)+           ;movem.l (a0)+,...
                  move.w   a4,(a5)+
                  tst.w    d7
                  beq.s    cc_make_start
                  move.w   #$48e9,(a5)+           ;movem.l ...,x(a1)
                  move.w   a4,(a5)+
                  move.w   d7,(a5)+
                  bra.s    cc_make_ten
cc_make_start:    move.w   #$48d1,(a5)+           ;movem.l ...,(a1)
                  move.w   a4,(a5)+
cc_make_ten:      add.w    d0,d7
                  sub.w    d0,d3
cc_make_next:     cmp.w    d0,d3
                  bcc.s    cc_make_tens
                  move.w   d3,d4                  ;the longs that are left
                  lsr.w    #2,d4
                  beq.s    cc_make_odd
                  cmpi.w   #2,d4
                  bls.s    cc_make_two
                  add.w    d4,d4
                  move.w   cc_some-2(pc,d4.w),d4
                  move.w   #$4cd8,(a5)+           ;movem.l (a0)+,some
                  move.w   d4,(a5)+
                  move.w   #$48e9,(a5)+           ;movem.l some,x(a1)
                  move.w   d4,(a5)+
                  move.w   d7,(a5)+
                  bra.s    cc_make_odd
cc_make_two:      move.w   #$2358,(a5)+           ;move.l (a0)+,x(a1)
                  move.w   d7,(a5)+
                  addq.w   #4,d7
                  subq.w   #1,d4
                  bne.s    cc_make_two
cc_make_odd:      btst     #1,d3
                  beq.s    cc_make_on
                  move.w   (sp),d7
                  subq.w   #2,d7
                  move.w   #$3358,(a5)+           ;move.w (a0)+,x(a1)
                  move.w   d7,(a5)+
cc_make_on:       move.w   (sp)+,d7
                  beq.s    cc_make_last
                  move.w   #$43e9,(a5)+           ;lea x(a1),a1
                  move.w   d7,(a5)+
cc_make_last:     tst.w    d2
                  beq.s    cc_make_end
                  lea      cc_last(pc),a4
                  adda.w   d6,a4
                  bsr.s    cc_template
cc_make_end:      move.w   #$41e8,(a5)+           ;lea x(a0),a0
                  move.w   a2,(a5)+
                  move.w   #$43e9,(a5)+           ;lea x(a1),a1
                  move.w   a3,(a5)+
                  move.w   #$51cd,(a5)+           ;dbra d5,...
                  move.l   #gen_code,d7
                  sub.l    a5,d7
                  move.w   d7,(a5)+
                  move.w   #$4e75,(a5)            ;rts
                  move.l   a6,-(sp)
                  move.l   d1,d6
                  move.l   d2,d7
                  jsr      gen_code
                  movea.l  (sp)+,a6
                  lea      6*4(sp),sp
                  cmp.w    d0,d0                  ;Z set
                  rts

cc_some:          dc.w     $0001,$0003,$0007,$000f,$001f,$041f,$0c1f,$1c1f,$3c1f,$7c1f,$7c5f ;registers for one to eleven longs (more than nine only without edges)
cc_template:      adda.w   (a4),a4
                  move.w   (a4)+,d7
cc_tpl_loop:      move.w   (a4)+,(a5)+
                  dbra     d7,cc_tpl_loop
                  rts
cc_first:         dc.w     cc_f1-*
                  dc.w     cc_f2-*
                  dc.w     cc_f4-*
cc_last:          dc.w     cc_l1-*
                  dc.w     cc_l2-*
                  dc.w     cc_l4-*

CCEDGE            MACRO                           ;\1 w or l   \2 mask: only the bits under the mask change
                  move.\1   (a0)+,d0
                  move.\1   (a1),d1
                  eor.\1    d1,d0
                  and.\1    \2,d0
                  eor.\1    d0,(a1)+
                  ENDM
cc_f1:            dc.w     5-1
                  CCEDGE   w,d6
cc_f2:            dc.w     5-1
                  CCEDGE   l,d6
cc_f4:            dc.w     10-1
                  CCEDGE   l,d6
                  CCEDGE   l,d6
cc_l1:            dc.w     5-1
                  CCEDGE   w,d7
cc_l2:            dc.w     5-1
                  CCEDGE   l,d7
cc_l4:            dc.w     10-1
                  CCEDGE   l,d7
                  CCEDGE   l,d7
