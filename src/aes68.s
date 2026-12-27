; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; aes68.s - the three calls the AES draws nearly everything with, for a 68000: boxes, borders and text. Part of EVDI.
; New code, 24 December 2026. From the table in trap68.s: a0 pblock   a1 contrl   a6 workstation   a0-a1/a6 on the stack.

; v_pline. Five points round a rectangle: one pixel wide, solid, black or white, replace or transparent, along the top first, not cut.
; That is how the AES draws every border. At least three lines high and in more than one word. All others go by way of v_pline to
; boxfast.s.
vt_6_any:         jsr      v_pline
                  VTEND
vt_6:             VTOUT    0,0
                  move.w   v_nptsin(a1),d0
                  subq.w   #2,d0
                  beq      ln_two
                  subq.w   #3,d0
                  bne.s    vt_6_any
                  movep.w  l_start+1(a6),d0       ;the same test as in v_pline: ends, thick, curves
                  add.w    l_width(a6),d0
                  add.w    v_nintin(a1),d0
                  subq.w   #1,d0
                  bne.s    vt_6_any
                  move.w   wr_mode(a6),d0         ;each 0 or 1, and on the screen
                  or.w     l_color(a6),d0
                  or.w     bitmap_width(a6),d0
                  subq.w   #1,d0
                  bhi.s    vt_6_any
                  move.w   l_style(a6),d0         ;(the AES uses the user's style with all bits set)
                  add.w    d0,d0
                  cmpi.w   #$ffff,l_styles(a6,d0.w)
                  bne.s    vt_6_any
                  movem.l  d1-d7/a2-a5,-(sp)
                  movea.l  pb_ptsin(a0),a1
                  movem.w  (a1)+,d0-d7
                  cmp.w    (a1)+,d0               ;closed?
                  bne.s    bx_other
                  cmp.w    (a1),d1
                  bne.s    bx_other
                  cmp.w    d1,d3
                  bne.s    bx_other
                  cmp.w    d2,d4
                  bne.s    bx_other
                  cmp.w    d5,d7
                  bne.s    bx_other
                  cmp.w    d0,d6
                  bne.s    bx_other
                  cmp.w    d0,d4                  ;d0/d1 left/top   d4/d5 right/bottom
                  blt.s    bx_other
                  lea      clip_xmin(a6),a1
                  cmp.w    (a1)+,d0
                  blt.s    bx_other
                  cmp.w    (a1)+,d1
                  blt.s    bx_other
                  cmp.w    (a1)+,d4
                  bgt.s    bx_other
                  cmp.w    (a1)+,d5
                  bgt.s    bx_other
                  movea.l  v_bas_ad.w,a1
                  sub.w    d1,d5
                  ble.s    bx_other               ;(right as well when the difference goes round: a bottom a long way above)
                  subq.w   #1,d5                  ;d5 lines between top and bottom
                  beq.s    bx_other
                  cmpi.w   #BX_CPU,d5
                  bls.s    bx_go
                  tst.w    blit68                 ;high ones only with the blitter
                  beq.s    bx_other
                  cmpa.l   (phystop).w,a1
                  bcs.s    bx_go
bx_other:         movem.l  (sp)+,d1-d7/a2-a5
                  movea.l  d1,a0
                  bra      vt_6_any

bx_go:            movea.w  BYTES_LIN.w,a3         ;a3 bytes in a line
                  mulu     BYTES_LIN.w,d1
                  adda.l   d1,a1
                  moveq    #15,d3
                  move.w   d0,d1
                  and.w    d3,d1                  ;d1 left bit
                  sub.w    d1,d0
                  and.w    d4,d3                  ;d3 right bit
                  sub.w    d3,d4
                  sub.w    d0,d4                  ;pixels from the first word to the last
                  beq.s    bx_other
bx_shift1:        lsr.w    #1,d0                  ;(rec_setup puts the numbers for the screen's planes in)
                  adda.w   d0,a1                  ;a1 first word of the top line
bx_shift2:        lsr.w    #1,d4                  ;d4 bytes from the first word of a line to the last
                  cmpi.w   #160,d4
                  bcc.s    bx_other               ;(a screen wider than 640)
                  lea      bx_masks(pc),a2
                  lsl.w    #4,d1
                  movem.l  0(a2,d1.w),d0/d6       ;d0 left mask   d6 left pixel, both twice
                  lsl.w    #4,d3
                  movem.l  8(a2,d3.w),d1/d7       ;d1 right mask  d7 right pixel
                  move.w   l_color(a6),d3
                  add.w    d3,d3
                  move.w   bx_kinds(pc,d3.w),d3
                  jmp      bx_kinds(pc,d3.w)
bx_kinds:         dc.w     0,0                    ;for the screen's planes: white, black (rec_setup)

; left mask, left pixel, right mask, right pixel, all twice, by the pixel in the word
bx_masks:
BXN               SET      0
                  REPT     16
                  dc.w     $ffff>>BXN,$ffff>>BXN,$8000>>BXN,$8000>>BXN
                  dc.w     $ffff-($7fff>>BXN),$ffff-($7fff>>BXN),$8000>>BXN,$8000>>BXN
BXN               SET      BXN+1
                  ENDR
bx_all_kinds:     dc.w     bx_1w-bx_kinds,bx_1b-bx_kinds,bx_2w-bx_kinds,bx_2b-bx_kinds,0,0,bx_4w-bx_kinds,bx_4b-bx_kinds
bx_shifts:        lsr.w    #3,d0
                  lsr.w    #3,d4
                  lsr.w    #2,d0
                  lsr.w    #2,d4
                  nop
                  nop
                  lsr.w    #1,d0
                  lsr.w    #1,d4
BX_CPU            EQU      14                     ;lines up to which the CPU is quicker for the sides, found by timing

; BXLINE: a level line: \1 planes   \2 and, or   \3 name for the row of moves   \4 first word   d3 into that row
BXLINE            MACRO
                  IFEQ     \1-1
                  \2.w     d0,(\4)+
                  btst     #1,d4                  ;an odd number of words between the first and the last?
                  bne.s    \3_even
                  move.w   d2,(\4)+
\3_even:
                  ELSE
                  \2.l     d0,(\4)+
                  IFEQ     \1-4
                  \2.l     d0,(\4)+
                  ENDC
                  ENDC
                  jmp      \3(pc,d3.w)
\3:               REPT     40
                  move.l   d2,(\4)+
                  ENDR
                  IFEQ     \1-1
                  \2.w     d1,(\4)
                  ELSE
                  IFEQ     \1-4
                  \2.l     d1,(\4)+
                  ENDC
                  \2.l     d1,(\4)
                  ENDC
                  ENDM

; BX: \1 planes   \2 and, or   \3 w, b   \4 all bits clear or set
BX                MACRO
bx_\1\3:          lea      0(a1,d4.w),a4          ;a4 right side
                  IFEQ     \4
                  not.l    d0
                  not.l    d1
                  ENDC
                  moveq    #\4,d2
                  IFEQ     \1-4
                  move.w   #168,d3
                  ELSE
                  move.w   #164,d3
                  ENDC
                  sub.w    d4,d3
                  lsr.w    #1,d3                  ;d3 two bytes of program for four bytes of the line
                  IFEQ     \1-1
                  andi.w   #$fffe,d3
                  ENDC
                  movea.l  a1,a2
                  BXLINE   \1,\2,bx_\1\3_top,a2
                  cmpi.w   #BX_CPU,d5
                  bhi      bx_\1\3_blit

                  IFEQ     \4
                  not.l    d6
                  not.l    d7
                  ENDC
                  adda.w   a3,a1
                  adda.w   a3,a4
                  moveq    #BX_CPU,d2
                  sub.w    d5,d2
                  IFEQ     \1-4
                  subq.w   #4,a3
                  add.w    d2,d2                  ;* 12
                  add.w    d2,d2
                  move.w   d2,d5
                  add.w    d2,d2
                  add.w    d5,d2
                  ELSE
                  lsl.w    #3,d2
                  ENDC
                  jmp      bx_\1\3_sides(pc,d2.w)
bx_\1\3_sides:    REPT     BX_CPU
                  IFEQ     \1-1
                  \2.w     d6,(a1)
                  adda.w   a3,a1
                  \2.w     d7,(a4)
                  adda.w   a3,a4
                  ENDC
                  IFEQ     \1-2
                  \2.l     d6,(a1)
                  adda.w   a3,a1
                  \2.l     d7,(a4)
                  adda.w   a3,a4
                  ENDC
                  IFEQ     \1-4
                  \2.l     d6,(a1)+
                  \2.l     d6,(a1)
                  adda.w   a3,a1
                  \2.l     d7,(a4)+
                  \2.l     d7,(a4)
                  adda.w   a3,a4
                  ENDC
                  ENDR
bx_\1\3_bottom:   moveq    #\4,d2
                  BXLINE   \1,\2,bx_\1\3_bot,a1
                  movem.l  (sp)+,d1-d7/a2-a5
                  VTEND

bx_\1\3_blit:     lea      (BLT+$28).w,a5         ;a blit for each side, all planes at once: as many words in a line as there are planes
                  move.w   d6,(a5)+               ;the pixel in all three masks
                  move.w   d6,(a5)+
                  move.w   d6,(a5)+
                  move.w   #2,(a5)+
                  move.w   a3,d2
                  IFGE     \1-2
                  subq.w   #\1*2-2,d2
                  ENDC
                  move.w   d2,(a5)+
                  lea      0(a1,a3.w),a0
                  move.l   a0,(a5)+
                  move.w   #\1,(a5)+
                  move.w   d5,(a5)+
                  IFEQ     \4
                  move.w   #0,(a5)+
                  ELSE
                  move.w   #$f,(a5)+
                  ENDC
                  move.w   #$8000,d2
                  cmpi.w   #100/(\1*2),d5         ;more than 100 bus cycles: share the bus with the CPU
                  bhi.s    bx_\1\3_go
                  move.w   #$c000,d2
bx_\1\3_go:       move.w   d2,(a5)                ;go
                  lsr.w    #8,d2
                  BLWAIT   d2,a5,2
                  move.w   d7,$28-$3c(a5)
                  move.w   d7,$2a-$3c(a5)
                  move.w   d7,$2c-$3c(a5)
                  lea      0(a4,a3.w),a0
                  move.l   a0,$32-$3c(a5)
                  move.w   d5,$38-$3c(a5)
                  move.b   d2,(a5)
                  BLWAIT   d2,a5,2
                  move.w   a3,d2
                  addq.w   #1,d5
                  mulu     d5,d2
                  adda.l   d2,a1
                  bra      bx_\1\3_bottom
                  ENDM

                  BX       1,and,w,0
                  BX       1,or,b,-1
                  BX       2,and,w,0
                  BX       2,or,b,-1
                  BX       4,and,w,0
                  BX       4,or,b,-1

; v_pline with two points, level or upright: one pixel wide, not cut, on the screen. Exclusive or in any style - the dotted boxes that
; grow, shrink and are moved about - and solid black. Everything else, slanted lines too, goes to v_pline.
ln_other:         movem.l  (sp)+,d1-d7/a2-a3
                  movea.l  d1,a0
                  jsr      v_pline
                  VTEND
ln_two:           movep.w  l_start+1(a6),d0       ;ends, thick, curves
                  add.w    l_width(a6),d0
                  add.w    v_nintin(a1),d0
                  subq.w   #1,d0
                  or.w     bitmap_width(a6),d0
                  bne      vt_6_any
                  movem.l  d1-d7/a2-a3,-(sp)
                  move.w   l_style(a6),d6
                  add.w    d6,d6
                  move.w   l_styles(a6,d6.w),d6   ;d6 style
                  move.w   wr_mode(a6),d7
                  subq.w   #MD_XOR-MD_REPLACE,d7  ;d7 0: exclusive or
                  beq.s    ln_points
                  bcc.s    ln_other
                  cmpi.w   #$ffff,d6              ;d7 not 0: or
                  bne.s    ln_other
                  cmpi.w   #BLACK,l_color(a6)
                  bne.s    ln_other
ln_points:        movea.l  pb_ptsin(a0),a1
                  movem.w  (a1),d0-d3
                  movea.l  v_bas_ad.w,a1
                  lea      clip_xmin(a6),a0
                  sub.w    d1,d3                  ;d3 height
                  beq      ln_level
                  cmp.w    d0,d2
                  bne.s    ln_other
                  tst.w    d3
                  bmi.s    ln_up
                  add.w    l_lastpix(a6),d3       ;d3 lines - 1
                  bra.s    ln_upright
ln_up:            add.w    d3,d1                  ;from the bottom up: the style ends with its first bit at the top
                  neg.w    d3
                  add.w    l_lastpix(a6),d3
                  moveq    #15,d2
                  and.w    d3,d2
                  ror.w    d2,d6
ln_upright:       cmp.w    (a0)+,d0
                  blt.s    ln_out
                  cmp.w    (a0)+,d1
                  blt.s    ln_out
                  cmp.w    (a0)+,d0
                  bgt.s    ln_out
                  move.w   d1,d2
                  add.w    d3,d2
                  bvs.s    ln_out                 ;longer than a word can say: the height went round above
                  cmp.w    (a0),d2
                  bgt.s    ln_out
                  move.w   BYTES_LIN.w,d4
                  movea.w  d4,a2                  ;a2 bytes in a line
                  mulu     d4,d1
                  adda.l   d1,a1
                  moveq    #15,d1
                  and.w    d0,d1
                  sub.w    d1,d0
ln_shift1:        lsr.w    #1,d0                  ;(rec_setup puts the number for the screen's planes in)
                  adda.w   d0,a1                  ;a1 first word
                  lea      bx_masks+4(pc),a3
                  lsl.w    #4,d1
                  move.l   0(a3,d1.w),d2          ;d2 the pixel, twice
                  tst.w    d7
                  bne.s    ln_upright_or
                  move.w   ln_kinds+2(pc),d0
                  jmp      ln_kinds(pc,d0.w)
ln_upright_or:    move.w   ln_kinds(pc),d0
                  jmp      ln_kinds(pc,d0.w)
ln_kinds:         dc.w     0,0,0,0                ;for the screen's planes: upright or, xor, level or, xor (rec_setup)

ln_out:           movem.l  (sp)+,d1-d7/a2-a3
                  movea.l  d1,a0
                  jsr      v_pline
                  VTEND
ln_level:         cmp.w    d0,d2
                  bge.s    ln_level_right
                  exg      d0,d2
ln_level_right:   add.w    l_lastpix(a6),d2
                  cmp.w    d0,d2
                  blt.s    ln_out
                  cmp.w    (a0)+,d0
                  blt.s    ln_out
                  cmp.w    (a0)+,d1
                  blt.s    ln_out
                  cmp.w    (a0)+,d2
                  bgt.s    ln_out
                  cmp.w    (a0),d1
                  bgt.s    ln_out
                  mulu     BYTES_LIN.w,d1
                  adda.l   d1,a1
                  moveq    #15,d5
                  move.w   d0,d1
                  and.w    d5,d1
                  sub.w    d1,d0
                  and.w    d2,d5
                  sub.w    d0,d2
                  lsr.w    #4,d2                  ;d2 words - 1
ln_shift2:        lsr.w    #1,d0                  ;(rec_setup)
                  adda.w   d0,a1                  ;a1 first word
                  lea      bx_masks(pc),a3
                  lsl.w    #4,d1
                  move.l   0(a3,d1.w),d4          ;d4 left mask, twice
                  lsl.w    #4,d5
                  move.l   8(a3,d5.w),d5          ;d5 right mask, twice
                  move.w   d6,d1
                  swap     d6
                  move.w   d1,d6                  ;d6 style, twice
                  tst.w    d7
                  bne.s    ln_level_or
                  move.w   ln_kinds+6(pc),d0
                  jmp      ln_kinds(pc,d0.w)
ln_level_or:      move.w   ln_kinds+4(pc),d0
                  jmp      ln_kinds(pc,d0.w)

; LNOP: \1 or, eor   \2 planes   \3 register: one word of all planes, a1 to the next word
LNOP              MACRO
                  IFEQ     \2-1
                  \1.w     \3,(a1)+
                  ELSE
                  \1.l     \3,(a1)+
                  IFEQ     \2-4
                  \1.l     \3,(a1)+
                  ENDC
                  ENDC
                  ENDM
; LNPIX: \1 or, eor   \2 planes: the pixel in one line, a1 to the next one
LNPIX             MACRO
                  IFEQ     \2-1
                  \1.w     d2,(a1)
                  ELSE
                  IFEQ     \2-4
                  \1.l     d2,(a1)+
                  ENDC
                  \1.l     d2,(a1)
                  ENDC
                  adda.w   a2,a1
                  ENDM
; LNROW: \1 or, eor   \2 planes   \3 name: d3 + 1 of them, eight in a row
LNROW             MACRO
                  IFEQ     \2-4
                  subq.w   #4,a2
                  ENDC
                  moveq    #7,d0
                  and.w    d3,d0
                  lsr.w    #3,d3
                  eori.w   #7,d0
                  add.w    d0,d0                  ;4 bytes of program each, 6 with four planes
                  IFEQ     \2-4
                  move.w   d0,d1
                  add.w    d0,d0
                  add.w    d1,d0
                  ELSE
                  add.w    d0,d0
                  ENDC
                  jmp      \3(pc,d0.w)
\3:               REPT     8
                  LNPIX    \1,\2
                  ENDR
                  dbra     d3,\3
                  bra      ln_done
                  ENDM
; LN: \1 planes
LN                MACRO
ln_\1_up_or:      LNROW    or,\1,ln_\1_up_or8

ln_\1_up_xor:     cmpi.w   #$aaaa,d6
                  beq.s    ln_\1_dots
                  cmpi.w   #$5555,d6
                  beq.s    ln_\1_dots2
                  cmpi.w   #$ffff,d6
                  beq      ln_\1_up_all
ln_\1_up_style:   rol.w    #1,d6
                  bcc.s    ln_\1_up_gap
                  IFEQ     \1-1
                  eor.w    d2,(a1)
                  ELSE
                  eor.l    d2,(a1)
                  IFEQ     \1-4
                  eor.l    d2,4(a1)
                  ENDC
                  ENDC
ln_\1_up_gap:     adda.w   a2,a1
                  dbra     d3,ln_\1_up_style
                  bra      ln_done
ln_\1_dots2:      adda.w   a2,a1                  ;every other pixel, from the second on
                  subq.w   #1,d3
                  bmi      ln_done
ln_\1_dots:       adda.w   a2,a2                  ;from the first on
                  lsr.w    #1,d3
ln_\1_up_all:     LNROW    eor,\1,ln_\1_up_xor8

ln_\1_level_or:   subq.w   #1,d2
                  bpl.s    ln_\1_or_more
                  and.l    d5,d4
                  LNOP     or,\1,d4
                  bra      ln_done
ln_\1_or_more:    LNOP     or,\1,d4
                  subq.w   #1,d2
                  bmi.s    ln_\1_or_last
ln_\1_or_loop:    LNOP     move,\1,d6
                  dbra     d2,ln_\1_or_loop
ln_\1_or_last:    LNOP     or,\1,d5
                  bra      ln_done

ln_\1_level_xor:  and.l    d6,d5
                  subq.w   #1,d2
                  bpl.s    ln_\1_xor_more
                  and.l    d5,d4
                  LNOP     eor,\1,d4
                  bra      ln_done
ln_\1_xor_more:   and.l    d6,d4
                  LNOP     eor,\1,d4
                  subq.w   #1,d2
                  bmi.s    ln_\1_xor_last
ln_\1_xor_loop:   LNOP     eor,\1,d6
                  dbra     d2,ln_\1_xor_loop
ln_\1_xor_last:   LNOP     eor,\1,d5
                  bra      ln_done
                  ENDM

                  LN       1
                  LN       2
ln_done:          movem.l  (sp)+,d1-d7/a2-a3
                  VTEND
                  LN       4
LNKIND            MACRO
                  dc.w     ln_\1_up_or-ln_kinds,ln_\1_up_xor-ln_kinds,ln_\1_level_or-ln_kinds,ln_\1_level_xor-ln_kinds
                  ENDM
ln_all_kinds:
                  LNKIND   1
                  LNKIND   2
                  dc.w     0,0,0,0
                  LNKIND   4

; v_gtext
vt_8:             VTOUT    0,0
                  move.w   v_nintin(a1),d0
                  ble.s    vt_8_none
                  movem.l  d1-d7/a2-a5,-(sp)
                  movea.l  pb_intin(a0),a2
                  movea.l  pb_ptsin(a0),a3
                  move.w   d0,d6
                  subq.w   #1,d6                  ;d6 characters - 1
                  jsr      text_direct68          ;textfast.s
                  movem.l  (sp)+,d1-d7/a2-a5
vt_8_none:        VTEND

; vr_recfl. Up to four words wide and not high, white or black, not cut: drawn here at once. That is what the parts of a window, menu
; lines and buttons are. Everything else goes on to fill_fast (blitfast.s).
rec_to_cut:       bra      rec_cut
vt_114:           VTOUT    0,0
                  movem.l  d1-d7/a2-a5,-(sp)
                  movea.l  pb_ptsin(a0),a0
                  movem.w  (a0),d0-d3             ;d0/d1 left/top   d2/d3 right/bottom
                  cmp.w    d0,d2
                  blt.s    rec_to_cut
                  cmp.w    d1,d3
                  blt.s    rec_to_cut
                  lea      clip_xmin(a6),a0
                  cmp.w    (a0)+,d0
                  blt.s    rec_to_cut
                  cmp.w    (a0)+,d1
                  blt.s    rec_to_cut
                  cmp.w    (a0)+,d2
                  bgt.s    rec_to_cut
                  cmp.w    (a0)+,d3
                  bgt.s    rec_to_cut
rec_clipped:      move.w   (a0),d6                ;d6 wr_mode, which stands behind clip_ymax
                  move.w   d0,d5
                  lsr.w    #4,d5                  ;d5 first word
                  move.w   d2,d4
                  lsr.w    #4,d4
                  sub.w    d5,d4                  ;d4 words in a line - 1
                  move.w   bitmap_width(a6),d7
                  or.w     f_planes(a6),d7
                  bne      rec_any
                  move.w   d3,d7
                  sub.w    d1,d7                  ;d7 lines - 1
                  movea.l  f_pointer(a6),a0
                  cmpa.l   f_fill1(a6),a0
                  bne.s    rec_not_solid
                  cmpi.w   #3,d4
                  bhi      rec_solid
                  cmpi.w   #1,d6                  ;replace or transparent
                  bhi      rec_solid
                  movea.w  f_color(a6),a4         ;a4 0 white, 1 black
                  cmpa.w   #BLACK,a4
                  bls.s    rec_small
                  bra      rec_solid
rec_not_solid:    cmpa.l   f_fill0(a6),a0
                  bne      rec_pattern
                  cmpi.w   #3,d4
                  bhi      rec_hollow
                  tst.w    d6                     ;replace
                  bne      rec_hollow
                  suba.l   a4,a4

; with the CPU
rec_small:        add.w    d4,d4
                  cmp.w    rec_limits(pc,d4.w),d7
                  bhi      rec_high
                  movea.l  v_bas_ad.w,a1
                  mulu     BYTES_LIN.w,d1
                  adda.l   d1,a1
rec_shift:        lsl.w    #3,d5                  ;(the start-up code puts the number for the screen's planes in)
                  adda.w   d5,a1                  ;a1 first word
                  moveq    #15,d3
                  and.w    d3,d0
                  and.w    d3,d2
                  add.w    d0,d0
                  add.w    d0,d0
                  add.w    d2,d2
                  add.w    d2,d2
                  move.l   rec_left(pc,d0.w),d0   ;d0 left mask, twice
                  move.l   rec_right(pc,d2.w),d2  ;d2 right mask, twice
                  movea.w  BYTES_LIN.w,a3
                  add.w    a4,d4
                  add.w    d4,d4
                  move.w   rec_kinds(pc,d4.w),d4
                  jmp      rec_kinds(pc,d4.w)

rec_limits:       dc.w     0,0,0,0                ;lines - 1 up to which the CPU is quicker, by words (rec_setup)
rec_kinds:        dcb.w    8,0                    ;the loops for the screen's planes, by words and colour (rec_setup)
                  AL4
rec_left:         dc.l     $ffffffff,$7fff7fff,$3fff3fff,$1fff1fff,$0fff0fff,$07ff07ff,$03ff03ff,$01ff01ff
                  dc.l     $00ff00ff,$007f007f,$003f003f,$001f001f,$000f000f,$00070007,$00030003,$00010001
rec_right:        dc.l     $80008000,$c000c000,$e000e000,$f000f000,$f800f800,$fc00fc00,$fe00fe00,$ff00ff00
                  dc.l     $ff80ff80,$ffc0ffc0,$ffe0ffe0,$fff0fff0,$fff8fff8,$fffcfffc,$fffefffe,$ffffffff

rec_high:         tst.w    blit68                 ;too high for the short loops
                  beq.s    rec_any
                  lsr.w    #1,d4
                  beq      rec_column
                  cmpa.l   f_fill1(a6),a0
                  bne.s    rec_hollow
rec_solid:        tst.w    blit68
                  beq.s    rec_any
                  cmpi.w   #1,d6                  ;replace or transparent, more than one word wide: all bits set or clear, see below
                  bhi.s    rec_solid_any
                  tst.w    d4
                  bne      rec_colour
rec_solid_any:    lea      fb_ops_solid,a4        ;with the blitter, into fill_fast (blitfast.s) behind everything that is known already
rec_blit:         add.w    d6,d6                  ;d6 there: wr_mode * 4
                  add.w    d6,d6
                  jsr      fb_ops
                  beq.s    rec_done
                  bra.s    rec_driver
rec_hollow:       tst.w    blit68
                  beq.s    rec_any
                  tst.w    d6
                  beq      rec_white
rec_hollow_any:   lea      fb_ops_hollow,a4
                  bra.s    rec_blit
rec_pattern:      tst.w    blit68
                  beq.s    rec_any
                  tst.w    d6
                  bne.s    rec_pattern_any
                  cmpi.w   #1,d4                  ;(fb_pattern has a way with the CPU for small ones, and one word needs both masks)
                  bhi      rec_grey
                  bne.s    rec_pattern_any
                  cmpi.w   #FB_PATTERN,d7
                  bhi      rec_grey
rec_pattern_any:
                  add.w    d6,d6
                  add.w    d6,d6
                  jsr      fb_pattern
                  beq.s    rec_done
                  bra.s    rec_driver
rec_any:          jsr      fill_fast
                  beq.s    rec_done
rec_driver:       movea.l  p_fbox(a6),a1
                  jsr      (a1)
rec_done:         movem.l  (sp)+,d1-d7/a2-a5
                  VTEND

; White, solid or black and white patterned areas more than one word wide, any size, with the blitter: a blit for each plane, as in
; fill_fast, but with nothing left to find out. Up to about 100 bus cycles the bus is held; more than that shares it with the CPU and is
; started again and again.
; RFSET: \1 name. d0/d2 left/right   d1 top   d4 words in a line - 1   d5 first word   d7 lines - 1
;   makes a1 first word   a3 start byte   a5 the blitter's address register   d5 planes - 1   d7 lines   d1 start value   d4 used
;   goes to \1_hold when the bus is to be held
RFSET             MACRO
                  movea.l  v_bas_ad.w,a1
                  cmpa.l   (phystop).w,a1         ;out of the blitter's reach?
                  bcc      rec_any
                  move.w   BYTES_LIN.w,d3
                  mulu     d3,d1
                  adda.l   d1,a1
\1_shift1:        lsl.w    #3,d5                  ;(rec_setup puts the numbers for the screen's planes in here and below)
                  adda.w   d5,a1                  ;a1 first word
                  moveq    #15,d1
                  and.w    d1,d0
                  add.w    d0,d0
                  and.w    d1,d2
                  add.w    d2,d2
                  lea      hw_first,a0
                  lea      (BLT+$28).w,a5
                  move.w   0(a0,d0.w),(a5)+       ;masks
                  move.w   #-1,(a5)+
                  move.w   hw_last-hw_first(a0,d2.w),(a5)+
\1_step:          move.w   #8,(a5)+               ;to the next word of the plane
                  move.w   d4,d5
\1_shift2:        lsl.w    #3,d5
                  sub.w    d5,d3
                  move.w   d3,(a5)+               ;and from the last one of a line to the first of the next
                  addq.w   #1,d4                  ;words in a line
                  addq.w   #1,d7                  ;d7 lines
                  move.w   d4,$36-$32(a5)
                  lea      $3c-$32(a5),a3
\1_planes:        moveq    #3,d5                  ;d5 planes - 1
                  ENDM

rec_colour:       lea      color_map_tab,a0
                  adda.w   f_color(a6),a0
                  move.b   (a0),d6                ;d6 plane bits of the colour
                  bra.s    rec_plain
rec_white:        tst.w    d4
                  beq      rec_hollow_any
                  moveq    #0,d6
rec_plain:        RFSET    rf
                  move.w   #$8000,d1
                  cmpi.w   #12,d7
                  bhi.s    rf_plane
                  mulu     d7,d4
                  cmpi.w   #90,d4
                  bls.s    rf_hold
rf_plane:         moveq    #0,d0                  ;all bits clear or set
                  lsr.b    #1,d6
                  bcc.s    rf_bits
                  moveq    #15,d0
rf_bits:          move.w   d0,$3a-$32(a5)
                  move.l   a1,(a5)
                  move.w   d7,$38-$32(a5)
rf_go:            REPT     8                      ;go, and go on
                  move.w   d1,(a3)
                  ENDR
                  tst.b    (a3)
                  bmi.s    rf_go
                  addq.l   #2,a1
                  dbra     d5,rf_plane
                  bra      rec_done
rf_hold:          move.w   #$c000,d1
rf_hold_plane:    moveq    #0,d0
                  lsr.b    #1,d6
                  bcc.s    rf_hold_bits
                  moveq    #15,d0
rf_hold_bits:     move.w   d0,$3a-$32(a5)
                  move.l   a1,(a5)
                  move.w   d7,$38-$32(a5)
                  move.w   d1,(a3)                ;go
                  addq.l   #2,a1
rf_hold_wait:     tst.b    (a3)                   ;(over by the time the CPU can read this)
                  bmi.s    rf_hold_wait
                  dbra     d5,rf_hold_plane
                  bra      rec_done

; a pattern in replace mode, a0 its 16 words: planes with a colour bit get the pattern, the others white
rec_grey:         movea.l  a0,a4
                  lea      color_map_tab,a0
                  adda.w   f_color(a6),a0
                  move.b   (a0),d6
                  movea.w  d1,a2                  ;a2 top line
                  RFSET    rg
                  moveq    #15,d1
                  move.w   a2,d0
                  and.w    d0,d1
                  or.w     #$80,d1                ;d1 start, line of the pattern
                  cmpi.w   #12,d7
                  bhi.s    rg_start
                  mulu     d7,d4
                  cmpi.w   #90,d4
                  bhi.s    rg_start
                  or.w     #$40,d1                ;hold the bus
rg_start:         lsl.w    #8,d1
                  lea      (BLT).w,a2
                  REPT     8
                  move.l   (a4)+,(a2)+
                  ENDR
                  moveq    #7,d2
rg_plane:         moveq    #0,d0
                  lsr.b    #1,d6
                  bcc.s    rg_bits
                  move.w   #$103,d0
rg_bits:          move.w   d0,$3a-$32(a5)
                  move.l   a1,(a5)
                  move.w   d7,$38-$32(a5)
                  move.w   d1,(a3)                ;go
                  BLWAITP  d2,a3,2
                  addq.l   #2,a1
                  dbra     d5,rg_plane
                  bra      rec_done

; only one word wide: one blit for all planes, as many words in a line as there are planes, each with the same mask
rec_column:       movea.l  v_bas_ad.w,a1
                  cmpa.l   (phystop).w,a1         ;out of the blitter's reach?
                  bcc      rec_any
                  move.w   BYTES_LIN.w,d3
                  mulu     d3,d1
                  adda.l   d1,a1
                  move.w   r_planes(a6),d6
                  move.b   rec_col_shift(pc,d6.w),d4
                  lsl.w    d4,d5
                  adda.w   d5,a1                  ;a1 the word in the first line
                  moveq    #15,d4
                  and.w    d4,d0
                  and.w    d4,d2
                  add.w    d0,d0
                  add.w    d2,d2
                  lea      hw_first,a0
                  move.w   0(a0,d0.w),d0
                  and.w    hw_last-hw_first(a0,d2.w),d0
                  add.w    d6,d6
                  sub.w    d6,d3                  ;d3 from the last plane to the first of the next line
                  lsr.w    #1,d6
                  addq.w   #1,d6                  ;d6 planes
                  addq.w   #1,d7                  ;d7 lines
                  lea      (BLT+$28).w,a5
                  move.w   d0,(a5)+
                  move.w   d0,(a5)+
                  move.w   d0,(a5)+
                  move.w   #2,(a5)+
                  move.w   d3,(a5)+
                  move.l   a1,(a5)+
                  move.w   d6,(a5)+
                  move.w   d7,(a5)+
                  move.w   a4,d0
                  neg.w    d0
                  and.w    d4,d0
                  move.w   d0,(a5)+               ;all bits clear or set
                  mulu     d7,d6
                  move.w   #$8000,d0
                  cmpi.w   #50,d6                 ;more than 100 bus cycles: share the bus with the CPU
                  bhi.s    rec_col_go
                  move.w   #$c000,d0
rec_col_go:       move.w   d0,(a5)                ;go
                  lsr.w    #8,d0
                  BLWAIT   d0,a5,4
                  bra      rec_done
rec_col_shift:    dc.b     1,2,0,3                ;by planes - 1: words to bytes
td_short:         dc.w     TD_SHORT               ;-1 when the start-up code finds that td_shifted cannot be used

rec_cut:          cmp.w    d0,d2                  ;corners the other way round, or to be cut
                  bge.s    rec_cut_y
                  exg      d0,d2
rec_cut_y:        cmp.w    d1,d3
                  bge.s    rec_cut_left
                  exg      d1,d3
rec_cut_left:     lea      clip_xmin(a6),a0
                  move.w   (a0)+,d4
                  cmp.w    d4,d0
                  bge.s    rec_cut_top
                  move.w   d4,d0
rec_cut_top:      move.w   (a0)+,d4
                  cmp.w    d4,d1
                  bge.s    rec_cut_right
                  move.w   d4,d1
rec_cut_right:    move.w   (a0)+,d4
                  cmp.w    d4,d2
                  ble.s    rec_cut_bottom
                  move.w   d4,d2
rec_cut_bottom:   move.w   (a0)+,d4
                  cmp.w    d4,d3
                  ble.s    rec_cut_done
                  move.w   d4,d3
rec_cut_done:     cmp.w    d0,d2                  ;nothing left?
                  blt      rec_done
                  cmp.w    d1,d3
                  bge      rec_clipped
                  bra      rec_done

rec_all_limits:   dc.w     12,9,8,7               ;by planes and words, found by timing
                  dc.w     28,18,14,12
                  dc.w     0,0,0,0
                  dc.w     36,24,18,15
rec_all_kinds:    dc.w     rec_11w-rec_kinds,rec_11b-rec_kinds,rec_12w-rec_kinds,rec_12b-rec_kinds,rec_13w-rec_kinds,rec_13b-rec_kinds,rec_14w-rec_kinds,rec_14b-rec_kinds
                  dc.w     rec_21w-rec_kinds,rec_21b-rec_kinds,rec_22w-rec_kinds,rec_22b-rec_kinds,rec_23w-rec_kinds,rec_23b-rec_kinds,rec_24w-rec_kinds,rec_24b-rec_kinds
                  dcb.w    8,0
                  dc.w     rec_41w-rec_kinds,rec_41b-rec_kinds,rec_42w-rec_kinds,rec_42b-rec_kinds,rec_43w-rec_kinds,rec_43b-rec_kinds,rec_44w-rec_kinds,rec_44b-rec_kinds
rec_shifts:       lsl.w    #1,d5
                  lsl.w    #2,d5
                  nop
                  lsl.w    #3,d5

; For the start-up code, v_opnwk and Blitmode(): d0 1 blitter on, 0 not. Only on a 68000: it writes into the program. Changes d0 and a0-a1.
rec_setup:        move.w   d0,blit68
                  movem.l  d1-d2,-(sp)
                  move.w   (PLANES).w,d1
                  subq.w   #1,d1
                  and.w    #3,d1                  ;d1 planes - 1
                  move.w   d1,d2
                  add.w    d2,d2
                  lea      rec_shifts(pc),a1
                  move.w   0(a1,d2.w),rec_shift
                  move.w   0(a1,d2.w),rf_shift1
                  move.w   0(a1,d2.w),rf_shift2
                  move.w   0(a1,d2.w),rg_shift1
                  move.w   0(a1,d2.w),rg_shift2
                  move.w   d1,-(sp)
                  addq.w   #1,d1
                  add.w    d1,d1
                  move.w   d1,rf_step+2
                  move.w   d1,rg_step+2
                  move.w   (sp)+,d1
                  move.b   d1,rf_planes+1
                  move.b   d1,rg_planes+1
                  lea      bx_shifts(pc),a1
                  add.w    d2,d2
                  move.w   0(a1,d2.w),bx_shift1
                  move.w   2(a1,d2.w),bx_shift2
                  move.w   0(a1,d2.w),ln_shift1
                  move.w   0(a1,d2.w),ln_shift2
                  lea      bx_all_kinds(pc),a1
                  move.l   0(a1,d2.w),bx_kinds
                  add.w    d2,d2
                  lea      ln_all_kinds(pc),a1
                  move.l   0(a1,d2.w),ln_kinds
                  move.l   4(a1,d2.w),ln_kinds+4
                  lsl.w    #3,d1
                  lea      rec_all_limits(pc),a1
                  adda.w   d1,a1
                  lea      rec_limits(pc),a0
                  moveq    #3,d2
rec_set_limits:   move.w   (a1)+,(a0)
                  tst.w    d0
                  bne.s    rec_set_next
                  move.w   #24,(a0)               ;no blitter: up to 25 lines here, more in fill_few (cpufill.s)
rec_set_next:     addq.l   #2,a0
                  dbra     d2,rec_set_limits
                  move.w   td_short(pc),d2        ;textfast.s: up to how many letters with a blit for each
                  tst.w    d0
                  bne.s    rec_set_short
                  moveq    #-1,d2
rec_set_short:    move.w   d2,td_shifted+2
                  lea      td_limits,a1           ;and from how many characters the blitter is quicker for a string on a byte
                  move.l   #255<<16+255,(a1)+
                  move.w   #255,2(a1)
                  tst.w    d0
                  beq.s    rec_set_loops
                  move.w   #TD_LOW,2(a1)
                  move.l   #TD_HIGH<<16+TD_MED,-(a1)
rec_set_loops:    add.w    d1,d1
                  lea      rec_all_kinds(pc),a1
                  adda.w   d1,a1
                  moveq    #7,d2                  ;(rec_kinds follows rec_limits)
rec_set_kinds:    move.w   (a1)+,(a0)+
                  dbra     d2,rec_set_kinds
                  movem.l  (sp)+,d1-d2
                  rts

; REC: \1 planes   \2 words   \3 and, or   \4 w, b   d0/d2 left/right masks   d7 lines - 1   a1 first word   a3 bytes in a line
REC               MACRO
rec_\1\2\4:
                  IFC      '\4','w'
                  not.l    d0
                  not.l    d2
                  IFGE     \2-3
                  moveq    #0,d1
                  ENDC
                  ELSE
                  IFGE     \2-3
                  moveq    #-1,d1
                  ENDC
                  ENDC
                  IFEQ     \2-1
                  IFC      '\4','w'
                  or.l     d2,d0
                  ELSE
                  and.l    d2,d0
                  ENDC
                  IFEQ     \1-4
                  subq.w   #4,a3
                  ENDC
                  ELSE
                  IFLE     (\2-1)*\1*2-8
                  IFEQ     \1-4
                  lea      -(\2*8-4)(a3),a3
                  ELSE
                  subq.w   #(\2-1)*\1*2,a3
                  ENDC
                  ELSE
                  IFEQ     \1-4
                  lea      -(\2*8-4)(a3),a3
                  ELSE
                  lea      -((\2-1)*\1*2)(a3),a3
                  ENDC
                  ENDC
                  ENDC
rec_\1\2\4_loop:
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
                  \3.l     d0,(a1)+
                  IFGE     \2-2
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
                  \3.l     d0,(a1)
                  ENDC
                  ENDC
                  adda.w   a3,a1
                  dbra     d7,rec_\1\2\4_loop
                  movem.l  (sp)+,d1-d7/a2-a5
                  VTEND
                  ENDM
                  REC      1,1,and,w
                  REC      1,1,or,b
                  REC      1,2,and,w
                  REC      1,2,or,b
                  REC      1,3,and,w
                  REC      1,3,or,b
                  REC      1,4,and,w
                  REC      1,4,or,b
                  REC      2,1,and,w
                  REC      2,1,or,b
                  REC      2,2,and,w
                  REC      2,2,or,b
                  REC      2,3,and,w
                  REC      2,3,or,b
                  REC      2,4,and,w
                  REC      2,4,or,b
                  REC      4,1,and,w
                  REC      4,1,or,b
                  REC      4,2,and,w
                  REC      4,2,or,b
                  REC      4,3,and,w
                  REC      4,3,or,b
                  REC      4,4,and,w
                  REC      4,4,or,b
