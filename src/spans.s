; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; spans.s - filled shapes on the screen, line by line, without going through the clipping and the driver for each line.
; Part of EVDI. New code, 24 December 2026.
; For shapes that are inside the clipping area altogether, solid black (replace, transparent) or any pattern without colour
; planes of its own in replace mode. Everything else goes the original's way.

; What is to be drawn? d0.w negative: not for us. Otherwise kind * 2: planes-1 (0, 1, 3), + 4 for a pattern, and
; d7.l the bits of the colour, plane 0 in the high word, plane 1 in the low one     d0/d7/a1 changed
span_kind:        tst.w    bitmap_width(a6)
                  bne.s    span_kind_no
                  tst.w    f_planes(a6)
                  bne.s    span_kind_no
                  cmpi.w   #640-1,clip_xmax(a6)   ;the unrolled loops are for 640 pixels
                  bhi.s    span_kind_no
                  move.w   r_planes(a6),d0
                  cmpi.w   #3,d0
                  bhi.s    span_kind_no
                  move.l   f_pointer(a6),d7
                  cmp.l    f_fill1(a6),d7         ;solid?
                  bne.s    span_kind_pat
                  cmpi.w   #BLACK,f_color(a6)
                  bne.s    span_kind_pat
                  cmpi.w   #MD_TRANS-MD_REPLACE,wr_mode(a6)
                  bhi.s    span_kind_no
                  add.w    d0,d0
                  rts
span_kind_pat:    tst.w    wr_mode(a6)            ;replace only
                  bne.s    span_kind_no
                  lea      color_map_tab,a1
                  adda.w   f_color(a6),a1
                  moveq    #0,d7
                  btst     #0,(a1)
                  beq.s    span_kind_p0
                  not.w    d7
span_kind_p0:     swap     d7
                  btst     #1,(a1)
                  beq.s    span_kind_p1
                  not.w    d7
span_kind_p1:     addq.w   #4,d0
                  add.w    d0,d0
                  rts
span_kind_no:     moveq    #-1,d0
                  rts

; Masks for the first word of a line (by x1 and 15) and for the last (by x2 and 15), the same word twice for two planes
                  AL4
span_masks:       dc.l     $ffffffff,$7fff7fff,$3fff3fff,$1fff1fff,$0fff0fff,$07ff07ff,$03ff03ff,$01ff01ff
                  dc.l     $00ff00ff,$007f007f,$003f003f,$001f001f,$000f000f,$00070007,$00030003,$00010001
span_masks2:      dc.l     $80008000,$c000c000,$e000e000,$f000f000,$f800f800,$fc00fc00,$fe00fe00,$ff00ff00
                  dc.l     $ff80ff80,$ffc0ffc0,$ffe0ffe0,$fff0fff0,$fff8fff8,$fffcfffc,$fffefffe,$ffffffff

; The pattern of line \1 (l: low word of d1, h: high word) into d6, for \2 planes. d7 changed.
SPANPAT           MACRO
                  IFC      '\1','h'
                  swap     d1
                  ENDC
                  moveq    #15,d6
                  and.w    d1,d6
                  add.w    d6,d6
                  IFC      '\1','h'
                  swap     d1
                  ENDC
                  move.w   0(a4,d6.w),d7
                  IFEQ     \2-1
                  move.w   d7,d6
                  and.w    (sp),d6
                  ELSE
                  move.w   d7,d6
                  swap     d6
                  move.w   d7,d6
                  and.l    (sp),d6
                  ENDC
                  ENDM

; First or last word: \1 mask, \2 planes, \3 0 solid black, 1 pattern in d6
SPANEDGE          MACRO
                  IFEQ     \3
                  IFEQ     \2-1
                  or.w     \1,(a1)+
                  ELSE
                  or.l     \1,(a1)+
                  ENDC
                  IFEQ     \2-4
                  or.l     \1,(a1)+
                  ENDC
                  ELSE
                  IFEQ     \2-1
                  move.w   (a1),d7
                  eor.w    d6,d7
                  and.w    \1,d7
                  eor.w    d7,(a1)+
                  ELSE
                  move.l   (a1),d7
                  eor.l    d6,d7
                  and.l    \1,d7
                  eor.l    d7,(a1)+
                  ENDC
                  ENDC
                  ENDM

; The words in between: \1 label at the end (d2 minus the bytes of code to do), \2 planes
SPANFILL          MACRO
                  jmp      \1(pc,d2.w)
                  IFEQ     \2-1
                  REPT     40
                  move.w   d6,(a1)+
                  ENDR
                  ENDC
                  IFEQ     \2-2
                  REPT     40
                  move.l   d6,(a1)+
                  ENDR
                  ENDC
                  IFEQ     \2-4
                  REPT     20
                  move.l   d6,(a1)+
                  move.l   d6,(a1)+
                  ENDR
                  ENDC
\1:
                  ENDM

; Ellipse, two lines at a time from the top and the bottom to the middle: \1 label, \2 planes, \3 0 solid black, 1 pattern
;   d1 y at the bottom:y at the top   d3 x of the middle   a0 half widths   a2/a3 upper and lower line   a4 pattern
;   a5 bytes in a line   a6 span_masks   (sp) bits of the colour
SPANELL           MACRO
\1:               move.w   (a0)+,d2
                  move.w   d3,d0
                  sub.w    d2,d0                  ;x1
                  add.w    d3,d2                  ;x2
                  moveq    #15,d4
                  and.w    d0,d4
                  add.w    d4,d4
                  add.w    d4,d4
                  move.l   0(a6,d4.w),d4
                  moveq    #15,d5
                  and.w    d2,d5
                  add.w    d5,d5
                  add.w    d5,d5
                  move.l   span_masks2-span_masks(a6,d5.w),d5
                  lsr.w    #4,d0
                  lsr.w    #4,d2
                  sub.w    d0,d2                  ;words - 1
                  add.w    d0,d0
                  IFGE     \2-2
                  add.w    d0,d0
                  ENDC
                  IFEQ     \2-4
                  add.w    d0,d0
                  ENDC
                  subq.w   #1,d2                  ;between the first and the last
                  bmi      \1_one
                  add.w    d2,d2
                  IFEQ     \2-4
                  add.w    d2,d2
                  ENDC
                  neg.w    d2
                  lea      0(a2,d0.w),a1
                  IFNE     \3
                  SPANPAT  l,\2
                  ENDC
                  SPANEDGE d4,\2,\3
                  SPANFILL \1_f1,\2
                  SPANEDGE d5,\2,\3
                  lea      0(a3,d0.w),a1
                  IFNE     \3
                  SPANPAT  h,\2
                  ENDC
                  SPANEDGE d4,\2,\3
                  SPANFILL \1_f2,\2
                  SPANEDGE d5,\2,\3
\1_next:          IFNE     \3
                  add.l    #$ffff0001,d1
                  ENDC
                  adda.w   a5,a2
                  suba.w   a5,a3
                  cmpa.l   a2,a3
                  bcc      \1
                  bra      span_ell_exit
\1_one:           and.l    d5,d4
                  lea      0(a2,d0.w),a1
                  IFNE     \3
                  SPANPAT  l,\2
                  ENDC
                  SPANEDGE d4,\2,\3
                  lea      0(a3,d0.w),a1
                  IFNE     \3
                  SPANPAT  h,\2
                  ENDC
                  SPANEDGE d4,\2,\3
                  bra      \1_next
                  ENDM

; From fellipse (ellipse.s), when the half widths are in the buffer
;   d0/d1 middle   d2/d3 radii (d3 not 0)   a0 half widths of the lines above the middle, from the top   a6 workstation
; Z set: done. d4-d7/a1-a5 changed (the caller has saved what it needs).
span_ellipse:     move.w   d0,d4                  ;all of it to be seen?   (bvs: it goes round, a long way outside)
                  sub.w    d2,d4
                  bvs      span_ell_no
                  cmp.w    clip_xmin(a6),d4
                  blt      span_ell_no
                  move.w   d0,d4
                  add.w    d2,d4
                  bvs      span_ell_no
                  cmp.w    clip_xmax(a6),d4
                  bgt      span_ell_no
                  move.w   d1,d5
                  sub.w    d3,d5
                  bvs      span_ell_no
                  cmp.w    clip_ymin(a6),d5
                  blt      span_ell_no
                  move.w   d1,d6
                  add.w    d3,d6
                  bvs      span_ell_no
                  cmp.w    clip_ymax(a6),d6
                  bgt      span_ell_no
                  movem.l  d0-d3/a0/a2-a6,-(sp)
                  bsr      span_kind
                  move.w   d0,d4
                  movem.l  (sp),d0-d1             ;(leaves the flags)
                  bmi      span_ell_not
                  lea      span_ell_tab(pc),a1
                  adda.w   d4,a1
                  move.w   (a1),d4
                  beq      span_ell_not
                  movea.l  a0,a1                  ;the middle line has the full width: it goes to the end of the table
                  adda.w   d3,a1
                  adda.w   d3,a1
                  move.w   d2,(a1)
                  tst.w    r_planes(a6)
                  bne.s    span_ell_colour
                  swap     d7
span_ell_colour:  move.l   d7,-(sp)
                  movea.w  BYTES_LIN.w,a5
                  movea.l  v_bas_ad.w,a2
                  movea.l  a2,a3
                  move.w   a5,d1
                  mulu     d5,d1
                  adda.l   d1,a2                  ;upper line
                  move.w   a5,d1
                  mulu     d6,d1
                  adda.l   d1,a3                  ;lower line
                  move.w   d6,d1
                  swap     d1
                  move.w   d5,d1
                  move.w   d0,d3
                  movea.l  f_pointer(a6),a4
                  lea      span_masks(pc),a6
                  moveq    #-1,d6
                  lea      span_ell_tab(pc),a1
                  jmp      0(a1,d4.w)
span_ell_not:     movem.l  (sp)+,d0-d3/a0/a2-a6
span_ell_no:      moveq    #1,d4                  ;Z clear
                  rts
span_ell_exit:    addq.l   #4,sp
                  movem.l  (sp)+,d0-d3/a0/a2-a6
                  moveq    #0,d4                  ;Z set
                  rts
span_ell_tab:     dc.w     span_e1s-span_ell_tab,span_e2s-span_ell_tab,0,span_e4s-span_ell_tab
                  dc.w     span_e1p-span_ell_tab,span_e2p-span_ell_tab,0,0
                  SPANELL  span_e1s,1,0
                  SPANELL  span_e2s,2,0
                  SPANELL  span_e4s,4,0
                  SPANELL  span_e1p,1,1
                  SPANELL  span_e2p,2,1
