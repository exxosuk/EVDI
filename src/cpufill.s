; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; cpufill.s - fills without the blitter, for a 68000. Part of EVDI. New code, 24 December 2026.
; The loop for one line is put together for each fill: exactly as many movems of eight registers as the width needs (4.5 cycles a
; word instead of the 11 of move.l and dbra), one with fewer registers for the rest, and what the words at the edges need. That
; takes about as long as two or three lines, and there is nothing left to decide or to count in the line itself.
; (A 68000 has no cache of its own that could hold old instructions.)
; The finished loop writes a line from right to left:   a1 behind its last word   d0-d3/a2-a5 what to write: d0, d2, a2, a4 the first
; two planes, the others the last two   d4/d5 left and right mask   d6 lines - 1   d7 free   a0 pattern

; fill_wide - the same registers and the same Z flag as fill_fast (blitfast.s), which goes there when there is no blitter:
;   d0/d1 left/top   d2/d3 right/bottom, already clipped   d4 words in a line - 1 (not 0)   d5 first word   a6 workstation
;   Z set: done, all other registers used. Z clear: d0-d3/a6 kept, not for this.
; Here: replace, or transparent with a solid pattern; patterns with one plane; the screen.
fw_no:            andi.b   #$fb,ccr               ;Z clear
                  rts

fill_wide:        move.w   r_planes(a6),d6        ;d6 planes - 1
                  cmpi.w   #3,d6
                  bhi.s    fw_no
                  move.w   bitmap_width(a6),d7
                  or.w     f_planes(a6),d7
                  bne.s    fw_no
                  cmpi.w   #79,d4
                  bhi.s    fw_no
                  movea.l  f_pointer(a6),a0
                  moveq    #0,d7
                  suba.l   a2,a2                  ;a2 0: no pattern
                  cmpa.l   f_fill1(a6),a0
                  beq.s    fw_solid
                  tst.w    wr_mode(a6)
                  bne.s    fw_no
                  cmpa.l   f_fill0(a6),a0
                  beq.s    fw_go                  ;white, whatever the colour
                  movea.l  a0,a2
                  bra.s    fw_colour
fw_solid:         cmpi.w   #1,wr_mode(a6)
                  bhi.s    fw_no
fw_colour:        lea      color_map_tab,a5
                  move.w   f_color(a6),d7
                  move.b   0(a5,d7.w),d7
                  and.b    fw_mask(pc,d6.w),d7    ;d7 plane bits of the colour
                  bne.s    fw_go
                  suba.l   a2,a2                  ;a white pattern on white

fw_go:            move.l   a6,-(sp)
                  sub.w    d1,d3
                  move.w   d3,-(sp)               ;2(sp) lines - 1
                  move.w   d1,-(sp)               ;0(sp) first line
                  addq.w   #1,d4                  ;d4 words in a line
                  move.b   fw_shift(pc,d6.w),d3   ;d3 words to bytes
                  movea.l  v_bas_ad.w,a1
                  lsl.w    d3,d5
                  adda.w   d5,a1
                  move.w   d4,d5
                  lsl.w    d3,d5
                  adda.w   d5,a1
                  add.w    BYTES_LIN.w,d5
                  movea.w  d5,a4                  ;a4 from the start of a line to the end of the next
                  mulu     BYTES_LIN.w,d1
                  adda.l   d1,a1                  ;a1 behind the last word of the first line
                  lea      gen_code,a5            ;a5 the loop to be made

; the colour as longs: d1 for the first two planes, a3 for the others
                  moveq    #0,d1
                  tst.w    d6
                  beq.s    fw_mono
                  moveq    #3,d5
                  and.w    d7,d5
                  add.w    d5,d5
                  add.w    d5,d5
                  move.l   fw_colours(pc,d5.w),d1
                  movea.l  d1,a3
                  cmpi.w   #1,d6
                  beq.s    fw_masks
                  and.w    #12,d7
                  movea.l  fw_colours(pc,d7.w),a3
                  bra.s    fw_masks
fw_mono:          tst.w    d7
                  beq.s    fw_mono_white
                  moveq    #-1,d1
fw_mono_white:    movea.l  d1,a3
                  bra.s    fw_masks

fw_shift:         dc.b     1,2,0,3
fw_mask:          dc.b     1,3,0,15
                  AL4
fw_colours:       dc.l     0,$ffff0000,$0000ffff,$ffffffff

; the words at the edges: d0/d2 left and right mask, 0 when the whole word is inside. d4 becomes the whole words between them
fw_masks:         lea      hw_first,a0
                  moveq    #15,d7
                  and.w    d7,d0
                  beq.s    fw_mask_right
                  add.w    d0,d0
                  move.w   0(a0,d0.w),d0
                  subq.w   #1,d4
fw_mask_right:    and.w    d7,d2
                  cmp.w    d7,d2
                  bne.s    fw_mask_last
                  moveq    #0,d2
                  bra.s    fw_mask_longs
fw_mask_last:     add.w    d2,d2
                  move.w   hw_last-hw_first(a0,d2.w),d2
                  subq.w   #1,d4
fw_mask_longs:    move.w   d0,d7
                  swap     d0
                  move.w   d7,d0
                  move.w   d2,d7
                  swap     d2
                  move.w   d7,d2
                  lsl.w    d3,d4                  ;d4 bytes between the edges

; how are the edges done? d3: 0 black, 6 white, 12 anything else; + 0, 2, 4 for one, two, four planes
                  moveq    #12,d3
                  move.l   a2,d7
                  bne.s    fw_make_pattern
                  cmpa.l   d1,a3
                  bne.s    fw_edge_kind
                  moveq    #6,d3
                  move.l   d1,d7
                  beq.s    fw_edge_kind
                  addq.l   #1,d7
                  bne.s    fw_edge_other
                  moveq    #0,d3
                  bra.s    fw_edge_kind
fw_edge_other:    moveq    #12,d3
                  bra.s    fw_edge_kind

; with a pattern: get the next line of it and spread it over as many registers as are needed
fw_make_pattern:  move.l   #$30183200,(a5)+       ;move.w (a0)+,d0   move.w d0,d1
                  move.l   #$48403001,(a5)+       ;swap d0           move.w d1,d0
                  cmpi.w   #3,d6
                  beq.s    fw_pat_four
                  moveq    #-1,d7
                  cmp.l    d7,d1
                  beq.s    fw_pat_copy
                  move.w   #$0280,(a5)+           ;and.l #colour,d0
                  move.l   d1,(a5)+
fw_pat_copy:      move.w   #$2200,(a5)+           ;move.l d0,d1
                  bra.s    fw_pat_spread
fw_pat_four:      move.w   #$2200,(a5)+           ;move.l d0,d1
                  move.w   #$0280,(a5)+           ;and.l #colour,d0
                  move.l   d1,(a5)+
                  move.w   #$0281,(a5)+           ;and.l #colour,d1
                  move.l   a3,(a5)+
fw_pat_spread:    move.w   d4,d7
                  lsr.w    #2,d7
                  cmpi.w   #8,d7
                  bls.s    fw_pat_few
                  moveq    #8,d7
fw_pat_few:       subq.w   #3,d7
                  bmi.s    fw_edge_kind
                  lea      fw_spread(pc),a0
fw_pat_loop:      move.w   (a0)+,(a5)+
                  dbra     d7,fw_pat_loop
fw_edge_kind:     move.w   d6,d7
                  addq.w   #1,d7
                  and.w    #6,d7
                  add.w    d7,d3

                  tst.w    d2
                  beq.s    fw_make_run
                  lea      fw_right(pc),a0
                  bsr      fw_template
                  bra.s    fw_make_run
fw_some:          dc.w     $c000,$e000,$f000,$f020,$f030,$f038 ;registers for two to seven longs
; the whole words
fw_make_run:      move.w   d4,d7
                  lsr.w    #2,d7
                  moveq    #7,d5
                  and.w    d7,d5
                  beq.s    fw_make_eights
                  subq.w   #1,d5
                  beq.s    fw_make_one
                  add.w    d5,d5
                  move.w   #$48e1,(a5)+           ;movem.l some,-(a1)
                  move.w   fw_some-2(pc,d5.w),(a5)+
                  bra.s    fw_make_eights
fw_make_one:      move.w   #$2300,(a5)+           ;move.l d0,-(a1)
fw_make_eights:   lsr.w    #3,d7
                  beq.s    fw_make_odd
                  move.l   #$48e1f03c,d5          ;movem.l d0-d3/a2-a5,-(a1)
                  subq.w   #1,d7
fw_make_loop:     move.l   d5,(a5)+
                  dbra     d7,fw_make_loop
fw_make_odd:      btst     #1,d4
                  beq.s    fw_make_left
                  move.w   #$3300,(a5)+           ;move.w d0,-(a1)
fw_make_left:     tst.w    d0
                  beq.s    fw_make_end
                  lea      fw_left(pc),a0
                  bsr      fw_template
fw_make_end:      move.w   #$43e9,(a5)+           ;lea x(a1),a1
                  move.w   a4,(a5)+
                  move.w   #$51ce,(a5)+           ;dbra d6,...
                  move.l   #gen_code,d7
                  sub.l    a5,d7
                  move.w   d7,(a5)+
                  move.w   #$4e75,(a5)            ;rts

                  move.l   d0,d4
                  move.l   d2,d5
                  subq.w   #6,d3
                  cmpi.w   #4,d3
                  bhi.s    fw_run                 ;(white: the masks the other way round)
                  not.l    d4
                  not.l    d5
fw_run:           move.w   (sp)+,d7               ;first line
                  move.w   (sp)+,d6               ;lines - 1
                  move.l   a2,d0
                  bne.s    fw_run_pattern
                  move.l   d1,d0
                  move.l   a3,d1
                  move.l   d0,d2
                  move.l   d1,d3
                  movea.l  d0,a2
                  movea.l  d1,a3
                  movea.l  d0,a4
                  movea.l  d1,a5
                  jsr      gen_code
fw_exit:          movea.l  (sp)+,a6
                  cmp.w    d0,d0                  ;Z set
                  rts

fw_run_pattern:   move.l   a2,-(sp)
                  move.w   d6,-(sp)               ;(sp) lines left - 1
                  and.w    #15,d7
                  movea.l  a2,a0
                  adda.w   d7,a0
                  adda.w   d7,a0                  ;a0 first line of the pattern
                  moveq    #15,d6
                  sub.w    d7,d6                  ;d6 lines to its end - 1
fw_chunk:         move.w   (sp),d7
                  cmp.w    d6,d7
                  bcc.s    fw_chunk_go
                  move.w   d7,d6
fw_chunk_go:      sub.w    d6,d7
                  subq.w   #1,d7
                  move.w   d7,(sp)
                  jsr      gen_code
                  tst.w    (sp)
                  bmi.s    fw_chunk_end
                  movea.l  2(sp),a0
                  moveq    #15,d6
                  bra.s    fw_chunk
fw_chunk_end:     addq.l   #6,sp
                  bra.s    fw_exit

; a piece of program from a table: a0 table   d3 which
fw_template:      adda.w   d3,a0
                  adda.w   (a0),a0
                  move.w   (a0)+,d7
fw_tpl_loop:      move.w   (a0)+,(a5)+
                  dbra     d7,fw_tpl_loop
                  rts

fw_spread:        move.l   d0,d2
                  move.l   d1,d3
                  movea.l  d0,a2
                  movea.l  d1,a3
                  movea.l  d0,a4
                  movea.l  d1,a5

FWT               MACRO                           ;table entry
                  dc.w     \1-*
                  ENDM
fw_right:         FWT      fwr_b1
                  FWT      fwr_b2
                  FWT      fwr_b4
                  FWT      fwr_w1
                  FWT      fwr_w2
                  FWT      fwr_w4
                  FWT      fwr_g1
                  FWT      fwr_g2
                  FWT      fwr_g4
fw_left:          FWT      fwl_b1
                  FWT      fwl_b2
                  FWT      fwl_b4
                  FWT      fwl_w1
                  FWT      fwl_w2
                  FWT      fwl_w4
                  FWT      fwl_g1
                  FWT      fwl_g2
                  FWT      fwl_g4

FWEDGE            MACRO                           ;\1 fwr or fwl   \2 mask register
\1_b1:            dc.w     1-1
                  or.w     \2,-(a1)
\1_b2:            dc.w     1-1
                  or.l     \2,-(a1)
\1_b4:            dc.w     2-1
                  or.l     \2,-(a1)
                  or.l     \2,-(a1)
\1_w1:            dc.w     1-1
                  and.w    \2,-(a1)
\1_w2:            dc.w     1-1
                  and.l    \2,-(a1)
\1_w4:            dc.w     2-1
                  and.l    \2,-(a1)
                  and.l    \2,-(a1)
\1_g1:            dc.w     4-1
                  move.w   -(a1),d7
                  eor.w    d0,d7
                  and.w    \2,d7
                  eor.w    d7,(a1)
\1_g2:            dc.w     4-1
                  move.l   -(a1),d7
                  eor.l    d0,d7
                  and.l    \2,d7
                  eor.l    d7,(a1)
\1_g4:            dc.w     8-1
                  move.l   -(a1),d7
                  eor.l    d1,d7
                  and.l    \2,d7
                  eor.l    d7,(a1)
                  move.l   -(a1),d7
                  eor.l    d0,d7
                  and.l    \2,d7
                  eor.l    d7,(a1)
                  ENDM
                  FWEDGE   fwr,d5
                  FWEDGE   fwl,d4

; fill_few - small black and white areas, one to four words wide, with the CPU: quicker than the blitter up to a few lines, and what
; machines without one use.   d0/d1 left/top   d2/d3 right/bottom   d4 words in a line - 1   d5 first word   d7 lines - 1
;   a4 0 white, 2 black   a6 workstation     All other registers used, Z set.
fill_few:         movea.l  v_bas_ad.w,a1
                  move.w   BYTES_LIN.w,d3
                  movea.w  d3,a3
                  mulu     d3,d1
                  adda.l   d1,a1
                  move.w   r_planes(a6),d6
                  move.b   few_shift(pc,d6.w),d3
                  lsl.w    d3,d5
                  adda.w   d5,a1                  ;a1 first word
                  move.w   d4,d5
                  lsl.w    d3,d5
                  suba.w   d5,a3                  ;a3 from the last word of a line to the first of the next
                  cmpi.w   #3,d6
                  bne.s    few_masks
                  subq.w   #4,a3                  ;(four planes: two longs a word)
few_masks:        lea      hw_first,a0
                  moveq    #15,d3
                  and.w    d3,d0
                  add.w    d0,d0
                  move.w   0(a0,d0.w),d0          ;d0 left mask
                  and.w    d3,d2
                  add.w    d2,d2
                  move.w   hw_last-hw_first(a0,d2.w),d2 ;d2 right mask
                  tst.w    d4
                  bne.s    few_longs
                  and.w    d2,d0
few_longs:        move.w   d0,d3                  ;both twice, for two planes
                  swap     d0
                  move.w   d3,d0
                  move.w   d2,d3
                  swap     d2
                  move.w   d3,d2
                  moveq    #-1,d1
                  move.w   a4,d3
                  bne.s    few_go
                  not.l    d0
                  not.l    d2
                  moveq    #0,d1
few_go:           lsl.w    #2,d4                  ;planes * 16 + words * 4 + colour
                  add.w    d3,d4
                  lsl.w    #4,d6
                  add.w    d6,d4
                  move.w   few_kinds(pc,d4.w),d4
                  jmp      few_kinds(pc,d4.w)
few_shift:        dc.b     1,2,0,3
few_kinds:
                  dc.w     few_11w-few_kinds,few_11b-few_kinds,few_12w-few_kinds,few_12b-few_kinds,few_13w-few_kinds,few_13b-few_kinds,few_14w-few_kinds,few_14b-few_kinds
                  dc.w     few_21w-few_kinds,few_21b-few_kinds,few_22w-few_kinds,few_22b-few_kinds,few_23w-few_kinds,few_23b-few_kinds,few_24w-few_kinds,few_24b-few_kinds
                  dc.w     few_21w-few_kinds,few_21b-few_kinds,few_22w-few_kinds,few_22b-few_kinds,few_23w-few_kinds,few_23b-few_kinds,few_24w-few_kinds,few_24b-few_kinds
                  dc.w     few_41w-few_kinds,few_41b-few_kinds,few_42w-few_kinds,few_42b-few_kinds,few_43w-few_kinds,few_43b-few_kinds,few_44w-few_kinds,few_44b-few_kinds

; \1 planes   \2 words   \3 and or or: the masked ones at the edges
FEW               MACRO
few_\1\2\4:          moveq    #15,d3                  ;sixteen lines in a row, the first time from the middle
                  and.w    d7,d3
                  eori.w   #15,d3
                  lsr.w    #4,d7
                  IFEQ     \1-4
                  mulu     #\2*4+2,d3              ;bytes of the program for a line
                  ELSE
                  mulu     #\2*2+2,d3
                  ENDC
                  jmp      few_\1\2\4_line(pc,d3.w)
few_\1\2\4_line:
                  REPT     16
                  IFEQ     \1-1
                  IFGE     \2-2
                  \3.w     d0,(a1)+
                  IFGE     \2-3
                  move.w   d1,(a1)+
                  ENDC
                  IFGE     \2-4
                  move.w   d1,(a1)+
                  ENDC
                  \3.w     d2,(a1)
                  ELSE
                  \3.w     d0,(a1)
                  ENDC
                  ENDC
                  IFEQ     \1-2
                  IFGE     \2-2
                  \3.l     d0,(a1)+
                  IFGE     \2-3
                  move.l   d1,(a1)+
                  ENDC
                  IFGE     \2-4
                  move.l   d1,(a1)+
                  ENDC
                  \3.l     d2,(a1)
                  ELSE
                  \3.l     d0,(a1)
                  ENDC
                  ENDC
                  IFEQ     \1-4
                  IFGE     \2-2
                  \3.l     d0,(a1)+
                  \3.l     d0,(a1)+
                  IFGE     \2-3
                  move.l   d1,(a1)+
                  move.l   d1,(a1)+
                  ENDC
                  IFGE     \2-4
                  move.l   d1,(a1)+
                  move.l   d1,(a1)+
                  ENDC
                  \3.l     d2,(a1)+
                  \3.l     d2,(a1)
                  ELSE
                  \3.l     d0,(a1)+
                  \3.l     d0,(a1)
                  ENDC
                  ENDC
                  adda.w   a3,a1
                  ENDR
                  dbra     d7,few_\1\2\4_line
                  cmp.w    d0,d0                  ;Z set
                  rts
                  ENDM
                  FEW      1,1,and,w
                  FEW      1,1,or,b
                  FEW      1,2,and,w
                  FEW      1,2,or,b
                  FEW      1,3,and,w
                  FEW      1,3,or,b
                  FEW      1,4,and,w
                  FEW      1,4,or,b
                  FEW      2,1,and,w
                  FEW      2,1,or,b
                  FEW      2,2,and,w
                  FEW      2,2,or,b
                  FEW      2,3,and,w
                  FEW      2,3,or,b
                  FEW      2,4,and,w
                  FEW      2,4,or,b
                  FEW      4,1,and,w
                  FEW      4,1,or,b
                  FEW      4,2,and,w
                  FEW      4,2,or,b
                  FEW      4,3,and,w
                  FEW      4,3,or,b
                  FEW      4,4,and,w
                  FEW      4,4,or,b

                  BSS
                  AL16
gen_code:         ds.w     400                    ;here at most 85: 21 for a pattern, 16 for the edges, 2 + 2 * 20 + 1 for the middle, 5 for the end;
                                                  ;cpushift.s 373: 320 for the middle, 46 for the edges, 7 for the end
                  TEXT
