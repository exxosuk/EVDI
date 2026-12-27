; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; boxfast.s - v_pline round a rectangle in one go. Part of EVDI. New code, 24 December 2026.
; Five points, the last one the same as the first, all sides level or upright: what the AES and most programs draw for a border.
; Only for the usual kind: one pixel wide, solid, black or white, replace or transparent, on the screen and not clipped. Anything
; else goes back and is drawn line by line. The pixels are exactly the same.
;   a0 pb   a6 workstation   d0 = 3
box_fast:         cmpi.w   #1,wr_mode(a6)
                  bhi.s    box_no
                  cmpi.w   #BLACK,l_color(a6)
                  bhi.s    box_no
                  move.w   l_style(a6),d0         ;(the AES uses the user's style with all bits set)
                  add.w    d0,d0
                  cmpi.w   #$ffff,l_styles(a6,d0.w)
                  bne.s    box_no
                  tst.w    bitmap_width(a6)
                  beq.s    box_look
box_no:           moveq    #3,d0
                  jmp      v_plines_any
box_back:         movem.l  (sp)+,d1-d7/a2-a5
                  bra.s    box_no

box_look:         movem.l  d1-d7/a2-a5,-(sp)
                  movea.l  pb_ptsin(a0),a1
                  movem.w  (a1)+,d0-d7
                  cmp.w    (a1)+,d0               ;closed?
                  bne.s    box_back
                  cmp.w    (a1),d1
                  bne.s    box_back
                  cmp.w    d1,d3
                  bne.s    box_upright
                  cmp.w    d2,d4                  ;level side first
                  bne.s    box_back
                  cmp.w    d5,d7
                  bne.s    box_back
                  cmp.w    d0,d6
                  beq.s    box_order
                  bra.s    box_back
box_upright:      cmp.w    d0,d2                  ;upright side first
                  bne.s    box_back
                  cmp.w    d3,d5
                  bne.s    box_back
                  cmp.w    d4,d6
                  bne.s    box_back
                  cmp.w    d1,d7
                  bne.s    box_back

box_order:        cmp.w    d0,d4                  ;d0/d1 left/top   d4/d5 right/bottom
                  bge.s    box_order_y
                  exg      d0,d4
box_order_y:      cmp.w    d1,d5
                  bge.s    box_clip
                  exg      d1,d5
box_clip:         lea      clip_xmin(a6),a1
                  cmp.w    (a1)+,d0
                  blt.s    box_back
                  cmp.w    (a1)+,d1
                  blt.s    box_back
                  cmp.w    (a1)+,d4
                  bgt.s    box_back
                  cmp.w    (a1)+,d5
                  bgt.s    box_back

                  move.w   r_planes(a6),d2        ;(on the screen: up to 3)
                  movea.l  v_bas_ad.w,a1
                  move.w   BYTES_LIN.w,d3         ;d3 bytes in a line
                  sub.w    d1,d5                  ;d5 lines - 1
                  mulu     d3,d1
                  adda.l   d1,a1
                  moveq    #15,d7
                  move.w   d0,d1
                  and.w    d7,d1                  ;d1 left bit
                  sub.w    d1,d0
                  move.w   d4,d6
                  and.w    d7,d6                  ;d6 right bit
                  sub.w    d6,d4
                  sub.w    d0,d4                  ;pixels from the first word to the last
                  move.b   box_shift(pc,d2.w),d7
                  lsr.w    d7,d0
                  adda.w   d0,a1                  ;a1 first word of the top line
                  lsr.w    d7,d4                  ;d4 bytes from the first word of a line to the last
                  lea      hw_first,a2
                  add.w    d1,d1
                  move.w   0(a2,d1.w),d0          ;d0 left mask
                  add.w    d6,d6
                  move.w   hw_last-hw_first(a2,d6.w),d1 ;d1 right mask
                  move.w   d0,d6
                  lsr.w    #1,d6
                  eor.w    d0,d6                  ;d6 left pixel
                  move.w   d1,d7
                  add.w    d7,d7
                  eor.w    d1,d7                  ;d7 right pixel
                  add.w    d2,d2
                  add.w    d2,d2
                  move.w   l_color(a6),a2
                  add.w    a2,d2
                  add.w    a2,d2
                  move.w   box_kinds(pc,d2.w),d2
                  jmp      box_kinds(pc,d2.w)

box_shift:        dc.b     3,2,0,1                ;by planes - 1: pixels (whole words) to bytes
box_kinds:        dc.w     box_1w-box_kinds,box_1b-box_kinds
                  dc.w     box_2w-box_kinds,box_2b-box_kinds
                  dc.w     box_2w-box_kinds,box_2b-box_kinds ;(there is no screen with three)
                  dc.w     box_4w-box_kinds,box_4b-box_kinds

; \1 label   \2 planes   \3 colour: 0 white, 1 black
BOXSET            MACRO                           ;\1 l or w   \2 mask   \3 target   \4 colour
                  IFEQ     \4
                  and.\1   \2,\3
                  ELSE
                  or.\1    \2,\3
                  ENDC
                  ENDM

BOXKIND           MACRO
\1:               movea.l  a1,a3                  ;a3 left side
                  lea      0(a1,d4.w),a4          ;a4 right side
                  move.w   d5,d2
                  mulu     d3,d2
                  movea.l  a1,a2
                  adda.l   d2,a2                  ;a2 bottom line
                  IFGE     \2-2                   ;two planes at a time
                  move.w   d0,d2
                  swap     d0
                  move.w   d2,d0
                  move.w   d1,d2
                  swap     d1
                  move.w   d2,d1
                  ENDC
                  tst.w    d4
                  beq      \1_narrow
                  IFEQ     \3
                  not.l    d0
                  not.l    d1
                  moveq    #0,d2
                  ELSE
                  moveq    #-1,d2
                  ENDC
                  IFEQ     \2-1
                  BOXSET   w,d0,(a1)+,\3
                  BOXSET   w,d0,(a2)+,\3
                  subq.w   #2,d4                  ;bytes between the first word and the last
                  btst     #1,d4
                  beq.s    \1_long
                  move.w   d2,(a1)+
                  move.w   d2,(a2)+
                  subq.w   #2,d4
                  ENDC
                  IFEQ     \2-2
                  BOXSET   l,d0,(a1)+,\3
                  BOXSET   l,d0,(a2)+,\3
                  subq.w   #4,d4
                  ENDC
                  IFEQ     \2-4
                  BOXSET   l,d0,(a1)+,\3
                  BOXSET   l,d0,(a1)+,\3
                  BOXSET   l,d0,(a2)+,\3
                  BOXSET   l,d0,(a2)+,\3
                  subq.w   #8,d4
                  ENDC
\1_long:          neg.w    d4
                  add.w    #160,d4
                  bmi.s    \1_wide
\1_go:            jmp      \1_middle(pc,d4.w)
\1_wide:          move.l   d2,(a1)+               ;(a screen wider than 640)
                  move.l   d2,(a2)+
                  addq.w   #4,d4
                  bmi.s    \1_wide
                  bra.s    \1_go
\1_middle:        REPT     40                     ;four bytes of program for four bytes of each line
                  move.l   d2,(a1)+
                  move.l   d2,(a2)+
                  ENDR
                  IFEQ     \2-1
                  BOXSET   w,d1,(a1),\3
                  BOXSET   w,d1,(a2),\3
                  ENDC
                  IFEQ     \2-2
                  BOXSET   l,d1,(a1),\3
                  BOXSET   l,d1,(a2),\3
                  ENDC
                  IFEQ     \2-4
                  BOXSET   l,d1,(a1)+,\3
                  BOXSET   l,d1,(a1),\3
                  BOXSET   l,d1,(a2)+,\3
                  BOXSET   l,d1,(a2),\3
                  ENDC

\1_sides:         subq.w   #1,d5                  ;d5 lines between top and bottom
                  ble      box_done
                  adda.w   d3,a3
                  adda.w   d3,a4
                  cmpi.w   #BX_BLIT,d5            ;the blitter needs 8 cycles a pixel and plane and the CPU more
                  bcs.s    \1_cpu
                  tst.w    blit68
                  beq.s    \1_cpu
                  cmpa.l   (phystop).w,a4
                  bcc.s    \1_cpu
                  lea      (BLT).w,a5
                  move.w   d3,d4                  ;from the last plane of a pixel to the first of the one below
                  IFGE     \2-2
                  subq.w   #\2*2-2,d4
                  ENDC
                  move.w   d6,d0
                  move.w   d6,d1
                  move.w   d6,d2
                  moveq    #2,d3
                  movem.w  d0-d4,$28(a5)          ;masks, steps
                  move.w   #\2,$36(a5)            ;words in a line: all planes at once
                  move.w   #\3*$f,$3a(a5)         ;all bits set or all clear
                  move.w   #$c000,d0
                  cmpi.w   #100/(\2*2),d5         ;more than 100 bus cycles: share the bus with the CPU
                  bls.s    \1_blit
                  move.w   #$8000,d0
\1_blit:          lea      $3c(a5),a2
                  move.l   a3,$32(a5)
                  move.w   d5,$38(a5)
                  move.w   d0,(a2)                ;go
                  lsr.w    #8,d0
                  bsr      box_wait
                  move.w   d7,d1
                  move.w   d7,d2
                  movem.w  d1-d2,$28(a5)
                  move.w   d7,$2c(a5)
                  move.l   a4,$32(a5)
                  move.w   d5,$38(a5)
                  move.b   d0,(a2)
                  bsr      box_wait
                  bra      box_done

\1_cpu:           subq.w   #1,d5
                  moveq    #7,d2                  ;eight lines in a row
                  and.w    d5,d2
                  lsr.w    #3,d5
                  eori.w   #7,d2
                  IFEQ     \2-1
                  add.w    d2,d2                  ;* 8, the bytes of the program for a line
                  add.w    d2,d2
                  add.w    d2,d2
                  IFEQ     \3
                  not.w    d6
                  not.w    d7
                  ENDC
                  ELSE
                  move.w   d6,d0
                  swap     d6
                  move.w   d0,d6
                  move.w   d7,d0
                  swap     d7
                  move.w   d0,d7
                  IFEQ     \3
                  not.l    d6
                  not.l    d7
                  ENDC
                  IFEQ     \2-2
                  add.w    d2,d2                  ;* 8
                  add.w    d2,d2
                  add.w    d2,d2
                  ELSE
                  add.w    d2,d2                  ;* 12
                  add.w    d2,d2
                  move.w   d2,d0
                  add.w    d2,d2
                  add.w    d0,d2
                  subq.w   #4,d3
                  ENDC
                  ENDC
                  jmp      \1_line(pc,d2.w)
\1_line:          REPT     8
                  IFEQ     \2-1
                  BOXSET   w,d6,(a3),\3
                  adda.w   d3,a3
                  BOXSET   w,d7,(a4),\3
                  adda.w   d3,a4
                  ENDC
                  IFEQ     \2-2
                  BOXSET   l,d6,(a3),\3
                  adda.w   d3,a3
                  BOXSET   l,d7,(a4),\3
                  adda.w   d3,a4
                  ENDC
                  IFEQ     \2-4
                  BOXSET   l,d6,(a3)+,\3
                  BOXSET   l,d6,(a3),\3
                  adda.w   d3,a3
                  BOXSET   l,d7,(a4)+,\3
                  BOXSET   l,d7,(a4),\3
                  adda.w   d3,a4
                  ENDC
                  ENDR
                  dbra     d5,\1_line
                  bra      box_done

\1_narrow:        and.l    d1,d0                  ;left and right in the same word
                  IFEQ     \3
                  not.l    d0
                  ENDC
                  IFEQ     \2-1
                  BOXSET   w,d0,(a1),\3
                  BOXSET   w,d0,(a2),\3
                  ENDC
                  IFEQ     \2-2
                  BOXSET   l,d0,(a1),\3
                  BOXSET   l,d0,(a2),\3
                  ENDC
                  IFEQ     \2-4
                  BOXSET   l,d0,(a1)+,\3
                  BOXSET   l,d0,(a1),\3
                  BOXSET   l,d0,(a2)+,\3
                  BOXSET   l,d0,(a2),\3
                  ENDC
                  bra      \1_sides
                  ENDM

BX_BLIT           EQU      14                     ;lines from which the blitter is quicker for the sides, found by timing

box_done:         movem.l  (sp)+,d1-d7/a2-a5
                  rts

box_wait:         BLWAIT   d0,a2,2                ;(with the bus held it is over by now)
                  rts

                  BOXKIND  box_1w,1,0
                  BOXKIND  box_1b,1,1
                  BOXKIND  box_2w,2,0
                  BOXKIND  box_2b,2,1
                  BOXKIND  box_4w,4,0
                  BOXKIND  box_4b,4,1
