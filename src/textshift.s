; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; textshift.s - text in the 8x8 and 8x16 system fonts at any place without the blitter, for a 68000. Part of EVDI.
; New code, 24 December 2026.
; Two characters are one word a line. Two lines at a time are put together in a long, rotated to their place and written straight to
; all planes: no buffer, and nothing is read twice. What does not fit into a word stays in a register for the next two characters
; (d4-d7, two lines each), so every word of the screen is written once. The words at both ends of the string, which are only partly
; text, are cleared first and then or'ed in.

; text_shift - from text_columns (textfast.s): black, replace, transparent or xor, not cut anywhere, not on a byte.
;   d0/d1 x/y   d2 width-1   d5 lines   d6 characters-1   a2 intin   a3 ptsin   a6 workstation
; Not suitable: goes to text_ord with d6/a2/a3/a6 unchanged.
text_shift:       cmpi.w   #BLACK,t_color(a6)
                  bne.s    ts_no
                  move.w   wr_mode(a6),d4         ;d4 mode
                  cmpi.w   #2,d4
                  bhi.s    ts_no
                  move.w   r_planes(a6),d3        ;d3 planes - 1
                  cmpi.w   #3,d3
                  bhi.s    ts_no
                  tst.w    ts_ready               ;(the table is made by the start-up code)
                  beq.s    ts_no
                  move.w   d3,d7
                  add.w    d7,d7
                  cmp.w    ts_height(pc,d7.w),d5  ;8x8 in colour, 8x16 in black and white: the ones with a table
                  bne.s    ts_no
                  move.w   ts_line(pc,d7.w),d7
                  cmp.w    BYTES_LIN.w,d7
                  bne.s    ts_no
                  lea      glyphs_8x8,a4
                  lea      font_hdr2+dat_table,a0
                  move.l   #dat_table_09pt,d5
                  tst.w    d3
                  bne.s    ts_font
                  lea      glyphs_8x16,a4
                  lea      font_hdr3+dat_table,a0
                  move.l   #dat_table_10pt,d5
ts_font:          cmp.l    (a0),d5                ;another font image in the header? Then not here
                  bne.s    ts_no
                  movea.l  a2,a0                  ;a character above 255? Then not here
                  move.w   d6,d5
                  moveq    #0,d7
ts_check:         or.w     (a0)+,d7
                  dbra     d5,ts_check
                  cmpi.w   #255,d7
                  bls.s    ts_go
ts_no:            jmp      text_ord
ts_line:          dc.w     80,160,-1,160          ;by planes - 1
ts_height:        dc.w     16,8,-1,8
ts_shifts:        dc.b     1,2,0,3                ;words to bytes

ts_go:            move.l   a6,-(sp)
                  movea.l  v_bas_ad.w,a1
                  mulu     BYTES_LIN.w,d1
                  adda.l   d1,a1
                  moveq    #15,d1
                  and.w    d0,d1                  ;d1 first pixel in the word
                  move.b   ts_shifts(pc,d3.w),d5
                  lsr.w    #4,d0
                  lsl.w    d5,d0
                  adda.w   d0,a1                  ;a1 first word
                  lea      hw_first,a0
                  move.w   d1,d0
                  add.w    d2,d0                  ;last pixel
                  move.w   d1,d2
                  add.w    d2,d2
                  move.w   0(a0,d2.w),d2          ;d2 mask of the first word
                  tst.w    d4
                  bne.s    ts_ops                 ;not replace: nothing to clear

                  move.w   d0,d7
                  lsr.w    #4,d7                  ;d7 last word
                  and.w    #15,d0
                  add.w    d0,d0
                  move.w   hw_last-hw_first(a0,d0.w),d0 ;d0 mask of the last
                  tst.w    d7
                  bne.s    ts_clear_two
                  and.w    d2,d0
                  bra.s    ts_clear_first
ts_clear_two:     lsl.w    d5,d7
                  lea      0(a1,d7.w),a0
                  bsr      ts_clear
                  move.w   d2,d0
ts_clear_first:   movea.l  a1,a0
                  bsr      ts_clear

; which loops? By planes, direction, and or, exclusive or, move
ts_ops:           move.w   d3,d5
                  addq.w   #1,d5
                  and.w    #6,d5                  ;0, 2, 4 for one, two, four planes
                  move.w   d5,d7
                  add.w    d5,d7
                  add.w    d5,d7
                  add.w    d7,d7                  ;* 6
                  moveq    #1,d0
                  and.w    d6,d0
                  eori.w   #1,d0                  ;d0 bit 0: an odd number of characters
                  cmpi.w   #8,d1
                  bcs.s    ts_right
                  neg.w    d1
                  add.w    #16,d1                 ;less to the left
                  addq.w   #6,d7
                  addq.w   #2,d0                  ;bit 1: more than 8 pixels, so a single one goes on into the next word
ts_right:         move.l   a2,-(sp)               ;20 string
                  move.l   a1,-(sp)               ;16 first word on the screen
                  move.w   d0,-(sp)               ;14
                  addq.w   #1,d6
                  lsr.w    #1,d6
                  subq.w   #1,d6
                  move.w   d6,-(sp)               ;12 pairs - 1
                  lea      ts_ends(pc),a0
                  adda.w   d5,a0
                  cmpi.w   #2,d4
                  bne.s    ts_end_or
                  addq.l   #6,a0
ts_end_or:        adda.w   (a0),a0
                  move.l   a0,-(sp)               ;8 writes what is left at the end
                  lea      ts_loops(pc),a0
                  adda.w   d7,a0                  ;a0 or, xor, move
                  move.w   (a0),d0
                  move.w   4(a0),d7
                  tst.w    d4
                  beq.s    ts_kinds
                  subq.w   #2,d4
                  bne.s    ts_all_same
                  move.w   2(a0),d0
ts_all_same:      move.w   d0,d7
ts_kinds:         lea      ts_loops(pc),a0
                  lea      0(a0,d7.w),a3
                  adda.w   d0,a0
                  move.l   a3,-(sp)               ;4 loop for the words that are all text
                  move.l   a0,-(sp)               ;0 loop for the first and the last
                  move.w   d1,d2                  ;d2 how far
                  moveq    #-1,d0
                  move.w   14(sp),d7
                  btst     #1,d7
                  beq.s    ts_lanes
                  neg.w    d1
                  add.w    #16,d1
ts_lanes:         lsr.w    d1,d0
                  move.w   d0,d3
                  swap     d3
                  move.w   d0,d3                  ;d3 what stays in its word
                  lea      glyphs_wide,a5

ts_round:         moveq    #0,d4                  ;nothing left over yet
                  moveq    #0,d5
                  moveq    #0,d6
                  moveq    #0,d7
                  tst.w    12(sp)
                  bmi.s    ts_first_alone
                  lea      4(a2),a6               ;the first two characters
                  movea.l  (sp),a0
                  jsr      (a0)
                  move.w   12(sp),d0
                  beq.s    ts_tail
                  add.w    d0,d0
                  add.w    d0,d0
                  lea      0(a2,d0.w),a6          ;all the other pairs
                  movea.l  4(sp),a0
                  jsr      (a0)
ts_tail:          btst     #0,15(sp)
                  beq.s    ts_flush
                  movea.l  (sp),a6                ;the last one alone
                  btst     #1,15(sp)
                  beq.s    ts_alone
                  movea.l  4(sp),a6               ;it fills its word
                  bra.s    ts_alone
ts_first_alone:   movea.l  (sp),a6
ts_alone:         moveq    #0,d0
                  move.w   (a2)+,d0
                  lsl.w    #4,d0                  ;* 16
                  lea      0(a5,d0.w),a3
                  cmpi.w   #80,BYTES_LIN.w
                  bne.s    ts_alone_wide
                  adda.w   d0,a3                  ;* 32 for a tall one
ts_alone_wide:    lea      ts_blank(pc),a0
                  pea      ts_alone_done(pc)
                  pea      TS_FETCH(a6)
                  movea.l  a2,a6                  ;(the loop ends after this one)
                  rts                             ;into the loop behind the part that gets two characters
ts_alone_done:    btst     #1,15(sp)
                  beq.s    ts_round_end
ts_flush:         movea.l  8(sp),a0
                  jsr      (a0)
ts_round_end:     cmpi.w   #80,BYTES_LIN.w
                  bne.s    ts_done
                  lea      glyphs_wide+16,a0      ;8x16: a second round with the lower halves
                  cmpa.l   a0,a5
                  beq.s    ts_done
                  movea.l  a0,a5
                  addq.l   #8,a4
                  movea.l  16(sp),a1
                  lea      8*80(a1),a1
                  movea.l  20(sp),a2
                  bra      ts_round
ts_done:          lea      24(sp),sp
                  movea.l  (sp)+,a6
                  rts
                  AL4
ts_blank:         dc.l     0,0

; the text's part of one word column goes white: a0 first word   d0.w mask   d3 planes - 1      d0/d7/a0 changed
ts_clear:         not.w    d0
                  move.w   d0,d7
                  swap     d0
                  move.w   d7,d0
                  cmpi.w   #1,d3
                  beq.s    ts_clear_2
                  bhi.s    ts_clear_4
                  moveq    #15,d7
ts_clear_1:       and.w    d0,(a0)
                  lea      80(a0),a0
                  dbra     d7,ts_clear_1
                  rts
ts_clear_2:
                  and.l    d0,(a0)
                  and.l    d0,160(a0)
                  and.l    d0,320(a0)
                  and.l    d0,480(a0)
                  and.l    d0,640(a0)
                  and.l    d0,800(a0)
                  and.l    d0,960(a0)
                  and.l    d0,1120(a0)
                  rts
ts_clear_4:
                  and.l    d0,(a0)
                  and.l    d0,4(a0)
                  and.l    d0,160(a0)
                  and.l    d0,164(a0)
                  and.l    d0,320(a0)
                  and.l    d0,324(a0)
                  and.l    d0,480(a0)
                  and.l    d0,484(a0)
                  and.l    d0,640(a0)
                  and.l    d0,644(a0)
                  and.l    d0,800(a0)
                  and.l    d0,804(a0)
                  and.l    d0,960(a0)
                  and.l    d0,964(a0)
                  and.l    d0,1120(a0)
                  and.l    d0,1124(a0)
                  rts

; TSOUT: a word to all planes: \1 instruction   \2 planes   \3 register   \4 line
TSOUT             MACRO
                  IFEQ     \2-1
                  \1.w     \3,80*(\4)(a1)
                  ELSE
                  \1.w     \3,160*(\4)(a1)
                  \1.w     \3,160*(\4)+2(a1)
                  IFEQ     \2-4
                  \1.w     \3,160*(\4)+4(a1)
                  \1.w     \3,160*(\4)+6(a1)
                  ENDC
                  ENDC
                  ENDM
; TSTWO: two lines of two characters: \1 instruction   \2 planes   \3 0 to the right, 1 to the left   \4 first line   \5 what is left over
TSTWO             MACRO
                  move.w   (a3)+,d0
                  move.b   (a0)+,d0
                  swap     d0
                  move.w   (a3)+,d0
                  move.b   (a0)+,d0
                  IFEQ     \3
                  ror.l    d2,d0
                  move.l   d0,d1
                  and.l    d3,d0
                  eor.l    d0,d1
                  swap     d1
                  ELSE
                  rol.l    d2,d0
                  move.l   d0,d1
                  and.l    d3,d0
                  eor.l    d0,d1
                  swap     d0
                  ENDC
                  or.l     \5,d0
                  move.l   d1,\5
                  TSOUT    \1,\2,d0,\4+1
                  swap     d0
                  TSOUT    \1,\2,d0,\4
                  ENDM
; TSLOOP: as many pairs as there are up to a6: \4 shift for the table
TSLOOP            MACRO
ts_\1\2\3:        move.l   (a2)+,d0
                  lsl.l    #\4,d0
                  lea      0(a4,d0.w),a0
                  swap     d0
                  add.w    d0,d0
                  lea      0(a5,d0.w),a3
tr_\1\2\3:        TSTWO    \1,\2,\3,0,d4
                  TSTWO    \1,\2,\3,2,d5
                  TSTWO    \1,\2,\3,4,d6
                  TSTWO    \1,\2,\3,6,d7
                  addq.l   #\2*2,a1
                  cmpa.l   a6,a2
                  bcs      ts_\1\2\3
                  rts
                  ENDM
; TSEND: what is left after the last character
TSEND             MACRO
te_\1\2:
                  TSOUT    \1,\2,d4,1
                  TSOUT    \1,\2,d5,3
                  TSOUT    \1,\2,d6,5
                  TSOUT    \1,\2,d7,7
                  swap     d4
                  swap     d5
                  swap     d6
                  swap     d7
                  TSOUT    \1,\2,d4,0
                  TSOUT    \1,\2,d5,2
                  TSOUT    \1,\2,d6,4
                  TSOUT    \1,\2,d7,6
                  rts
                  ENDM

ts_ends:
                  dc.w     te_or1-*
                  dc.w     te_or2-*
                  dc.w     te_or4-*
                  dc.w     te_eor1-*
                  dc.w     te_eor2-*
                  dc.w     te_eor4-*
ts_loops:
                  dc.w     ts_or10-ts_loops,ts_eor10-ts_loops,ts_move10-ts_loops
                  dc.w     ts_or11-ts_loops,ts_eor11-ts_loops,ts_move11-ts_loops
                  dc.w     ts_or20-ts_loops,ts_eor20-ts_loops,ts_move20-ts_loops
                  dc.w     ts_or21-ts_loops,ts_eor21-ts_loops,ts_move21-ts_loops
                  dc.w     ts_or40-ts_loops,ts_eor40-ts_loops,ts_move40-ts_loops
                  dc.w     ts_or41-ts_loops,ts_eor41-ts_loops,ts_move41-ts_loops
                  TSLOOP   or,1,0,4
                  TSLOOP   eor,1,0,4
                  TSLOOP   move,1,0,4
                  TSLOOP   or,1,1,4
                  TSLOOP   eor,1,1,4
                  TSLOOP   move,1,1,4
                  TSLOOP   or,2,0,3
                  TSLOOP   eor,2,0,3
                  TSLOOP   move,2,0,3
                  TSLOOP   or,2,1,3
                  TSLOOP   eor,2,1,3
                  TSLOOP   move,2,1,3
                  TSLOOP   or,4,0,3
                  TSLOOP   eor,4,0,3
                  TSLOOP   move,4,0,3
                  TSLOOP   or,4,1,3
                  TSLOOP   eor,4,1,3
                  TSLOOP   move,4,1,3
                  TSEND    or,1
                  TSEND    eor,1
                  TSEND    or,2
                  TSEND    eor,2
                  TSEND    or,4
                  TSEND    eor,4
TS_FETCH          EQU      tr_or10-ts_or10

                  BSS
ts_ready:         ds.w     1                      ;glyphs_wide is there
                  ds.w     1
                  TEXT
