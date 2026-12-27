; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; blitfast.s - the blitter with less talk before it starts: small and middle sized fills on a 68000. Part of EVDI.
; New code, 24 December 2026.
; Small jobs hold the bus (HOG) until they are done, up to 100 bus cycles or 50 microseconds at a time, as Atari's own character
; routines do; there is then nothing to restart. Larger ones share the bus with the CPU as before: the blitter gives it back after
; 64 cycles (32 microseconds), interrupts are served, and the next write to the start bit makes it go on.

; (BLWAIT and BLWAITP, which keep it going, are in blwait.inc.)

; fill_fast - what fbox (box.s) calls: a filled rectangle, already clipped, d0/d1 left/top, d2/d3 right/bottom, a6 workstation.
; Back with Z set: done, all other registers used. Z clear: d0-d3/a6 kept, use the software routine.
fill_fast:        tst.w    blit68                 ;blitter on and no 68020 or later?
                  beq      fill_other
                  move.w   bitmap_width(a6),d4
                  or.w     f_planes(a6),d4
                  bne      hw_no
                  move.w   d2,d4
                  lsr.w    #4,d4
                  move.w   d0,d5
                  lsr.w    #4,d5                  ;d5 first word
                  sub.w    d5,d4                  ;d4 words in a line - 1
                  move.w   d3,d7
                  sub.w    d1,d7                  ;d7 lines - 1

; What is the pattern? For all ones or all zeros the blitter does not need to be given one.
                  moveq    #3,d6
                  and.w    wr_mode(a6),d6
                  add.w    d6,d6
                  add.w    d6,d6
                  movea.l  f_pointer(a6),a0
                  cmpa.l   f_fill1(a6),a0
                  bne.s    fb_not_solid
                  cmpi.w   #3,d4                  ;up to four words, not many lines, black or white: the CPU is quicker
                  bhi.s    fb_solid
                  movea.w  r_planes(a6),a4
                  adda.w   a4,a4
                  adda.w   a4,a4
                  adda.w   d4,a4
                  adda.l   #fb_few,a4
                  cmp.b    (a4),d7
                  bhi.s    fb_solid               ;(d7 may be more than a byte, see below)
                  cmpi.w   #255,d7
                  bhi.s    fb_solid
                  cmpi.w   #4,d6                  ;replace, transparent
                  bhi.s    fb_solid
                  movea.w  f_color(a6),a4
                  cmpa.w   #BLACK,a4
                  bhi.s    fb_solid
                  adda.w   a4,a4
                  jmp      fill_few               ;cpufill.s
fb_solid:         lea      fb_ops_solid(pc),a4
                  bra.s    fb_ops
fb_not_solid:     cmpa.l   f_fill0(a6),a0
                  bne.s    fb_pattern
                  tst.w    d6
                  bne.s    fb_hollow
                  cmpi.w   #3,d4
                  bhi.s    fb_hollow
                  movea.w  r_planes(a6),a4
                  adda.w   a4,a4
                  adda.w   a4,a4
                  adda.w   d4,a4
                  adda.l   #fb_few,a4
                  cmp.b    (a4),d7
                  bhi.s    fb_hollow
                  cmpi.w   #255,d7
                  bhi.s    fb_hollow
                  suba.l   a4,a4
                  jmp      fill_few
fb_hollow:        lea      fb_ops_hollow(pc),a4
                  bra.s    fb_ops
fb_pattern:       tst.w    d6                     ;the same for a pattern
                  bne.s    fb_pat_blit
                  cmpi.w   #FB_PATTERN,d7
                  bhi.s    fb_pat_blit
                  cmpi.w   #1,d4
                  bhi.s    fb_pat_blit
                  cmpi.w   #1,r_planes(a6)
                  bhi.s    fb_pat_blit
                  cmpi.w   #BLACK,f_color(a6)
                  bne.s    fb_pat_blit
                  movea.l  a0,a4
                  bra      ff_pattern
fb_pat_blit:      lea      fb_ops_pattern(pc),a4
fb_ops:           adda.w   d6,a4                  ;a4 two operations, for planes without and with a colour bit
                  tst.w    (a4)
                  bmi      fb_done                ;nothing to see
                  cmpi.w   #40,d4
                  bcc      hw_fill                ;wider than any ST screen

                  movea.l  v_bas_ad.w,a1
                  cmpa.l   (phystop).w,a1
                  bcc      hw_no
                  movea.w  d1,a3                  ;a3 first line, for the pattern
                  move.w   BYTES_LIN.w,d6
                  mulu     d6,d1
                  adda.l   d1,a1
                  lea      (BLT).w,a5
                  lea      hw_first(pc),a2
                  moveq    #15,d1
                  and.w    d1,d0
                  add.w    d0,d0
                  move.w   0(a2,d0.w),d0          ;d0 left mask
                  and.w    d1,d2
                  add.w    d2,d2
                  move.w   hw_last-hw_first(a2,d2.w),d2 ;d2 right mask

                  move.w   r_planes(a6),d1
                  moveq    #0,d3
                  lea      fb_shift(pc),a0
                  move.b   0(a0,d1.w),d3
                  lsl.w    d3,d5
                  adda.w   d5,a1                  ;a1 first word
                  move.w   d4,d5
                  beq.s    fb_one
                  lsl.w    d3,d5
                  sub.w    d5,d6                  ;d6 from the last word of a line to the first of the next
fb_inc:           lea      fb_limit(pc),a0        ;how many lines may be done in one go?
                  tst.b    2(a4)
                  bpl.s    fb_reads
                  lea      fb_limit2(pc),a0       ;half as many when the screen has to be read
fb_reads:         moveq    #0,d5
                  move.b   0(a0,d4.w),d5          ;d5 lines in one go
                  bra.s    fb_set
fb_one:           and.w    d2,d0                  ;only one word: both masks
                  bra.s    fb_inc
fb_set:           move.w   d1,d3
                  addq.w   #1,d3
                  add.w    d3,d3                  ;d3 to the next word of the plane
                  addq.w   #1,d4
                  move.w   d4,$36(a5)             ;words in a line
                  move.w   d6,d4
                  moveq    #-1,d1
                  movem.w  d0-d4,$28(a5)          ;masks, steps
                  addq.w   #1,d7                  ;d7 lines
                  clr.b    $3d(a5)                ;no shift
                  move.w   #$c0,d6                ;d6 start, the bus held
                  cmpi.b   #1,(a4)
                  bne.s    fb_colour
                  moveq    #15,d0                 ;with a pattern: the line to start with, and the pattern itself
                  move.w   a3,d1
                  and.w    d1,d0
                  or.w     d0,d6
                  movea.l  f_pointer(a6),a0
                  movea.w  d5,a2
                  movem.l  (a0),d0-d5/a0/a3
                  movem.l  d0-d5/a0/a3,(a5)
                  move.w   a2,d5
fb_colour:        lea      color_map_tab,a0
                  adda.w   f_color(a6),a0
                  move.b   (a0),d2                ;d2 plane bits of the colour
                  movem.w  (a4),d3-d4
                  and.w    #$7fff,d4              ;(the flag)
                  lea      $3c(a5),a3
                  move.w   d5,d1                  ;d1 lines in one go
                  move.w   r_planes(a6),d5
                  cmp.w    d1,d7
                  bhi.s    fb_parts

fb_loop:          move.w   d3,d0
                  lsr.b    #1,d2
                  bcc.s    fb_op
                  move.w   d4,d0
fb_op:            move.w   d0,$3a(a5)
                  move.l   a1,$32(a5)
                  move.w   d7,$38(a5)
                  move.b   d6,(a3)                ;go
                  addq.l   #2,a1
fb_ready:         tst.b    (a3)                   ;(over by the time the CPU can read this)
                  bmi.s    fb_ready
                  dbra     d5,fb_loop
fb_done:          cmp.w    d0,d0                  ;Z set
                  rts

fb_parts:         and.b    #$8f,d6                ;too much for one go: share the bus. (Parts of 100 cycles gained nothing)
                  btst     #8,d3
                  bne.s    fb_shared_pat
fb_shared:        move.w   d3,d0
                  lsr.b    #1,d2
                  bcc.s    fb_shared_op
                  move.w   d4,d0
fb_shared_op:     move.w   d0,$3a(a5)
                  move.l   a1,$32(a5)
                  move.w   d7,$38(a5)
                  move.b   d6,(a3)                ;go
                  cmpi.w   #FB_MANY,d7
                  bcc.s    fb_many
                  BLWAIT   d6,a3,2
                  addq.l   #2,a1
                  dbra     d5,fb_shared
                  cmp.w    d0,d0
                  rts
fb_many:          BLWAIT   d6,a3,8
                  addq.l   #2,a1
                  dbra     d5,fb_shared
                  cmp.w    d0,d0
                  rts

fb_shared_pat:    move.w   d3,d0
                  lsr.b    #1,d2
                  bcc.s    fb_shared_pop
                  move.w   d4,d0
fb_shared_pop:    move.w   d0,$3a(a5)
                  move.l   a1,$32(a5)
                  move.w   d7,$38(a5)
                  move.b   d6,(a3)                ;go
                  moveq    #7,d0
                  BLWAITP  d0,a3,3
                  addq.l   #2,a1
                  dbra     d5,fb_shared_pat
                  cmp.w    d0,d0
                  rts

fill_other:       tst.w    cpu020
                  bne      hw_fill
                  move.w   d2,d4                  ;no blitter
                  lsr.w    #4,d4
                  move.w   d0,d5
                  lsr.w    #4,d5                  ;d5 first word
                  sub.w    d5,d4                  ;d4 words in a line - 1
                  cmpi.w   #FO_WIDE,d4
                  bcs.s    fo_few
                  jmp      fill_wide              ;cpufill.s
fo_few:           move.w   bitmap_width(a6),d7
                  or.w     f_planes(a6),d7
                  bne      hw_no
                  cmpi.w   #3,r_planes(a6)
                  bhi      hw_no
                  move.w   d3,d7
                  sub.w    d1,d7                  ;d7 lines - 1
                  movea.l  f_pointer(a6),a0
                  cmpa.l   f_fill1(a6),a0
                  bne.s    fo_not_solid
                  cmpi.w   #1,wr_mode(a6)
                  bhi      hw_no
                  movea.w  f_color(a6),a4
                  cmpa.w   #BLACK,a4
                  bhi      hw_no
                  adda.w   a4,a4
                  jmp      fill_few
fo_not_solid:     tst.w    wr_mode(a6)
                  bne      hw_no
                  suba.l   a4,a4
                  cmpa.l   f_fill0(a6),a0
                  bne.s    fo_pattern
                  jmp      fill_few
fo_pattern:       cmpi.w   #1,d4                  ;a black pattern, one or two words, one or two planes: blit.s
                  bhi      hw_no
                  cmpi.w   #1,r_planes(a6)
                  bhi      hw_no
                  cmpi.w   #BLACK,f_color(a6)
                  bne      hw_no
                  cmpi.w   #47,d7
                  bhi      hw_no
                  movea.l  a0,a4
                  bra      ff_pattern
FO_WIDE           EQU      4                      ;words in a line - 1 from which it pays to build a loop

; Lines - 1 up to which the CPU is quicker than the blitter, by planes and words (found by timing)
fb_few:           dc.b     12,9,8,7
                  dc.b     28,18,14,12
                  dc.b     0,0,0,0
                  dc.b     36,24,18,15

; copy_fast - vro_cpyfm from the screen to the screen, all of the target inside the clipping area. From vro_cpyfm2 (raster.s):
;   a1 contrl   a3 ptsin   a4/a5 the two MFDBs, both with address 0   a6 workstation   r_wmode set
; Z set: done, d0-d7/a0/a2/a4-a5 used. Z clear: not for this; d0-d7/a0/a2 used, start again from the coordinates.
; The corners are put in order first, like there. Down the screen it copies from the last line up; to the right on the same lines
; it goes backwards through each line. Not here: targets one word wide.
copy_fast:        btst     #0,blitter+1
                  beq      cf_no
                  tst.w    bitmap_width(a6)
                  bne      cf_no
                  movem.w  (a3),d0-d7
                  cmp.w    d0,d2
                  bge.s    cf_sy
                  exg      d0,d2
cf_sy:            cmp.w    d1,d3
                  bge.s    cf_dx
                  exg      d1,d3
cf_dx:            cmp.w    d4,d6
                  bge.s    cf_dy
                  move.w   d6,d4
cf_dy:            cmp.w    d5,d7
                  bge.s    cf_size
                  move.w   d7,d5
cf_size:          tst.w    cpu_plain              ;nothing to shift: the 68030 on its own (see hw_bitblt)
                  beq.s    cf_blitter
                  cmpi.w   #3,r_wmode(a6)
                  bne.s    cf_blitter
                  move.w   d0,d6
                  eor.w    d4,d6
                  and.w    #15,d6
                  beq      cf_no
cf_blitter:       sub.w    d0,d2                  ;d2/d3 width/height - 1
                  sub.w    d1,d3
                  move.w   d4,d6
                  add.w    d2,d6
                  bvs      cf_no                  ;it goes round: a long way outside
                  move.w   d5,d7
                  add.w    d3,d7
                  bvs      cf_no
                  lea      clip_xmin(a6),a2
                  cmp.w    (a2)+,d4
                  blt      cf_no
                  cmp.w    (a2)+,d5
                  blt      cf_no
                  cmp.w    (a2)+,d6
                  bgt      cf_no
                  cmp.w    (a2)+,d7
                  bgt      cf_no

                  movea.l  v_bas_ad.w,a0
                  cmpa.l   (phystop).w,a0
                  bcc      cf_no
                  movea.l  a0,a1                  ;(contrl is not needed any more, but see cf_no)
                  move.w   BYTES_LIN.w,d6
                  movea.w  d3,a2                  ;a2 lines - 1
                  cmp.w    d1,d5
                  ble.s    cf_down
                  add.w    d3,d1                  ;from the last line up
                  add.w    d3,d5
                  mulu     d6,d1
                  mulu     d6,d5
                  neg.w    d6
                  bra.s    cf_lines
cf_down:          mulu     d6,d1
                  mulu     d6,d5
cf_lines:         adda.l   d1,a0
                  adda.l   d5,a1
                  movea.w  d6,a4                  ;a4 from line to line

                  moveq    #15,d7
                  cmpa.l   a0,a1
                  beq      cf_same
cf_forward:       move.w   d0,d1                  ;first words
                  lsr.w    #4,d1
                  move.w   d4,d5
                  lsr.w    #4,d5
                  and.w    d7,d0                  ;d0 source bit
                  and.w    d7,d4                  ;d4 destination bit
                  move.w   d2,d3
                  add.w    d0,d3
                  lsr.w    #4,d3                  ;d3 source words - 1
                  add.w    d4,d2
                  move.w   d2,d6
                  lsr.w    #4,d6                  ;d6 destination words - 1
                  beq      cf_no
                  and.w    d7,d2                  ;d2 last bit
                  add.w    d2,d2
                  lea      hw_first(pc),a5
                  move.w   hw_last-hw_first(a5,d2.w),d2
                  swap     d2                     ;last mask in the high word
                  move.w   d4,d7
                  add.w    d7,d7
                  move.w   0(a5,d7.w),d2          ;first mask in the low word
                  sub.w    d0,d4                  ;d4 shift to the right
                  bmi.s    cf_left
                  move.w   #$8000,d7
                  or.w     d4,d7                  ;d7 start bit, flags and shift
                  move.w   d6,d4                  ;d4 source words read in a line - 1
                  cmp.w    d6,d3
                  bcc.s    cf_words
                  bra.s    cf_nfsr
cf_left:          and.w    #15,d4
                  move.w   #$8080,d7              ;read one extra word first
                  or.w     d4,d7
                  move.w   d6,d4
                  addq.w   #1,d4
                  cmp.w    d6,d3
                  bne.s    cf_words
cf_nfsr:          or.w     #$40,d7                ;do not read a last word that is not there
                  subq.w   #1,d4
cf_words:         move.w   r_planes(a6),d0
                  lea      fb_shift(pc),a5
                  move.b   0(a5,d0.w),d0          ;(upper byte is 0)
                  lsl.w    d0,d1
                  adda.w   d1,a0                  ;a0 first word of the source
                  lsl.w    d0,d5
                  adda.w   d5,a1                  ;a1 first word of the destination
                  lea      (BLT).w,a5
                  move.w   d6,d3
                  addq.w   #1,d3
                  move.w   d3,$36(a5)             ;words in a line
                  move.w   a4,d1
                  lsl.w    d0,d4
                  sub.w    d4,d1                  ;d1 source: from the last word of a line to the first of the next
                  lsl.w    d0,d6
                  move.w   a4,d4
                  sub.w    d6,d4
                  move.w   d4,d6                  ;d6 destination, the same
                  moveq    #1,d5
                  lsl.w    d0,d5                  ;d5 to the next word of the plane
                  move.w   d5,d0
cf_set:           movem.w  d0-d1,$20(a5)
                  moveq    #-1,d3
                  move.l   d2,d4
                  swap     d4
                  movem.w  d2-d6,$28(a5)          ;masks, steps
                  move.w   #$0200,d0              ;from the source, no pattern
                  or.w     r_wmode(a6),d0
                  move.w   d0,$3a(a5)
                  move.w   a2,d5
                  addq.w   #1,d5                  ;d5 lines
                  move.w   r_planes(a6),d6
                  lea      $3c(a5),a4
                  moveq    #-128,d1
                  tst.w    blit68
                  beq.s    cf_020
                  cmpi.w   #CF_MANY,d5
                  bcs.s    cf_loop

cf_large:         move.l   a0,$24(a5)
                  move.l   a1,$32(a5)
                  move.w   d5,$38(a5)
                  move.w   d7,(a4)                ;go
                  BLWAIT   d1,a4,8
                  addq.l   #2,a0
                  addq.l   #2,a1
                  dbra     d6,cf_large
                  moveq    #0,d0                  ;Z set
                  rts

cf_loop:          move.l   a0,$24(a5)
                  move.l   a1,$32(a5)
                  move.w   d5,$38(a5)
                  move.w   d7,(a4)                ;go
                  BLWAIT   d1,a4,2
                  addq.l   #2,a0
                  addq.l   #2,a1
                  dbra     d6,cf_loop
                  moveq    #0,d0                  ;Z set
                  rts

cf_020:           moveq    #7,d1                  ;68020 and later
cf_020_loop:      move.l   a0,$24(a5)
                  move.l   a1,$32(a5)
                  move.w   d5,$38(a5)
                  move.w   d7,(a4)                ;go
cf_wait:          bset     d1,(a4)
                  nop
                  bne.s    cf_wait
                  addq.l   #2,a0
                  addq.l   #2,a1
                  dbra     d6,cf_020_loop
                  bsr      hw_cache
                  moveq    #0,d0                  ;Z set
                  rts
cf_no:            moveq    #1,d0                  ;Z clear
                  rts

cf_same:          cmp.w    d0,d4                  ;on the same lines
                  ble      cf_forward
                  move.w   d0,d1                  ;to the right: each line from its last word back
                  lsr.w    #4,d1
                  move.w   d4,d5
                  lsr.w    #4,d5
                  and.w    d7,d0                  ;d0 source bit
                  and.w    d7,d4                  ;d4 destination bit
                  move.w   d2,d3
                  add.w    d0,d3
                  lsr.w    #4,d3                  ;d3 source words - 1
                  add.w    d4,d2
                  move.w   d2,d6
                  lsr.w    #4,d6                  ;d6 destination words - 1
                  beq.s    cf_no
                  and.w    d7,d2
                  add.w    d2,d2
                  lea      hw_first(pc),a5
                  move.w   hw_last-hw_first(a5,d2.w),d7
                  move.w   d4,d2
                  add.w    d2,d2
                  move.w   0(a5,d2.w),d2          ;first mask: for the last word written, in the high word
                  swap     d2
                  move.w   d7,d2                  ;last mask: for the first word written, in the low word
                  add.w    d3,d1                  ;last words
                  add.w    d6,d5
                  sub.w    d0,d4                  ;d4 shift to the right
                  bmi.s    cf_same_left
                  move.w   #$8040,d7              ;the word left of the source is not there
                  cmp.w    d6,d3
                  bcs.s    cf_same_set
                  bra.s    cf_same_first
cf_same_left:     and.w    #15,d4
                  move.w   #$8000,d7
                  cmp.w    d6,d3
                  beq.s    cf_same_set
cf_same_first:    or.w     #$80,d7                ;read one extra word first
cf_same_set:      or.w     d4,d7
                  move.w   r_planes(a6),d0
                  lea      fb_shift(pc),a5
                  move.b   0(a5,d0.w),d0          ;(upper byte is 0)
                  lsl.w    d0,d1
                  adda.w   d1,a0
                  lsl.w    d0,d5
                  adda.w   d5,a1
                  lea      (BLT).w,a5
                  moveq    #1,d5
                  add.w    d6,d5
                  move.w   d5,$36(a5)             ;words in a line
                  lsl.w    d0,d3
                  add.w    a4,d3
                  move.w   d3,d1                  ;d1 source: from the first word of a line to the last of the next
                  lsl.w    d0,d6
                  add.w    a4,d6                  ;d6 destination, the same
                  moveq    #-1,d5
                  lsl.w    d0,d5                  ;d5 to the word before of the plane
                  move.w   d5,d0
                  bra      cf_set

FB_PATTERN        EQU      5                      ;lines - 1 up to which the CPU is quicker, one or two words wide
FB_MANY           EQU      64                     ;lines from which the blitter is only looked at after every eighth start
CF_MANY           EQU      32

fb_shift:         dc.b     1,2,0,3                ;by planes - 1: words to bytes in a line of the screen
; by mode: halftone and logic operation for planes without and with a colour bit. Bit 15 in the second: the screen is read for
; every word; in the first: nothing changes
fb_ops_solid:     dc.w     $0000,$000f            ;replace
                  dc.w     $0000,$000f            ;transparent
                  dc.w     $000a,$800a            ;xor
                  dc.w     $8000,$8000            ;reverse transparent
fb_ops_hollow:    dc.w     $0000,$0000
                  dc.w     $8000,$8000
                  dc.w     $8000,$8000
                  dc.w     $0000,$000f
fb_ops_pattern:   dc.w     $0100,$0103
                  dc.w     $0104,$8107
                  dc.w     $0106,$8106
                  dc.w     $0101,$810d
; Lines that fit in 100 bus cycles, by words - 1: writing only (but the masked words at both ends are read as well), and
; reading and writing
fb_limit:
                  dc.b     50,25,20,16,14,12,11,10,9,8,7,7,6,6,5,5,5,5,4,4
                  dc.b     4,4,4,3,3,3,3,3,3,3,3,2,2,2,2,2,2,2,2,2
fb_limit2:
                  dc.b     50,25,16,12,10,8,7,6,5,5,4,4,3,3,3,3,2,2,2,2
                  dc.b     2,2,2,2,2,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
                  EVEN

; icon_fast - vrt_cpyfm from memory to the screen, all of the target inside the clipping area: icons, buttons, pictures in dialogs.
; From vrt_cpyfm (raster.s):   a3 ptsin   a4/a5 the two MFDBs   a6 workstation with r_wmode, r_fgcol, r_bgcol
; Z set: done, all other registers used. Z clear: not for this; a3-a6 kept, start again from the coordinates.
; Not here: targets one word wide, a source that is the screen, has more planes, or is out of the blitter's reach.
if_other:         tst.w    cpu020
                  beq.s    if_no
                  jmp      icon_030               ;icon030.s
if_no:            moveq    #1,d0                  ;Z clear
                  rts
icon_fast:        tst.w    blit68
                  beq.s    if_other
                  tst.l    fd_addr(a5)            ;to the screen?
                  bne.s    if_no
                  cmpi.w   #1,fd_nplanes(a4)
                  bne.s    if_no
                  tst.w    bitmap_width(a6)
                  bne.s    if_no
                  move.l   fd_addr(a4),d0
                  beq.s    if_no
                  movea.l  d0,a0
                  movem.w  (a3),d0-d7
                  cmp.w    d0,d2                  ;the corners in order
                  bge.s    if_sy
                  exg      d0,d2
if_sy:            cmp.w    d1,d3
                  bge.s    if_dx
                  exg      d1,d3
if_dx:            cmp.w    d4,d6
                  bge.s    if_dy
                  move.w   d6,d4
if_dy:            cmp.w    d5,d7
                  bge.s    if_size
                  move.w   d7,d5
if_size:          sub.w    d0,d2                  ;d2/d3 width/height - 1
                  sub.w    d1,d3
                  move.w   d4,d6
                  add.w    d2,d6
                  bvs.s    if_no                  ;it goes round: a long way outside
                  move.w   d5,d7
                  add.w    d3,d7
                  bvs.s    if_no
                  lea      clip_xmin(a6),a2
                  cmp.w    (a2)+,d4
                  blt.s    if_no
                  cmp.w    (a2)+,d5
                  blt.s    if_no
                  cmp.w    (a2)+,d6
                  bgt.s    if_no
                  cmp.w    (a2)+,d7
                  bgt.s    if_no
                  lsr.w    #4,d6                  ;last word on the screen
                  move.w   d4,d7
                  lsr.w    #4,d7                  ;d7 first
                  sub.w    d7,d6                  ;d6 words in a line - 1
                  beq.s    if_no

                  movea.w  d7,a1
                  move.w   fd_wdwidth(a4),d7
                  add.w    d7,d7
                  movea.w  d7,a2                  ;a2 bytes in a line of the source
                  mulu     d7,d1
                  adda.l   d1,a0                  ;a0 its first line
                  move.w   a0,d1
                  lsr.w    #1,d1
                  bcs      if_no                  ;(an odd address)
                  move.w   d3,d1
                  addq.w   #1,d1
                  mulu     d7,d1
                  add.l    a0,d1
                  cmp.l    (phystop).w,d1
                  bhi      if_no
                  move.w   a1,d7
                  movea.l  v_bas_ad.w,a1
                  cmpa.l   (phystop).w,a1
                  bcc      if_no

                  move.w   BYTES_LIN.w,d1
                  movea.w  d1,a4                  ;a4 bytes in a line of the screen
                  mulu     d1,d5
                  adda.l   d5,a1
                  move.w   r_planes(a6),d1
                  lea      fb_shift(pc),a5
                  move.b   0(a5,d1.w),d1          ;d1 words to bytes
                  lsl.w    d1,d7
                  adda.w   d7,a1                  ;a1 first word on the screen
                  moveq    #15,d7
                  move.w   d0,d5
                  lsr.w    #4,d5
                  add.w    d5,d5
                  adda.w   d5,a0                  ;a0 first word of the source
                  and.w    d7,d0                  ;d0 source bit
                  and.w    d7,d4                  ;d4 destination bit
                  move.w   d2,d5
                  add.w    d0,d5
                  lsr.w    #4,d5                  ;d5 source words - 1
                  add.w    d4,d2
                  and.w    d7,d2
                  add.w    d2,d2
                  lea      hw_first(pc),a5
                  move.w   hw_last-hw_first(a5,d2.w),d2 ;d2 last mask
                  move.w   d4,d7
                  add.w    d7,d7
                  movea.w  0(a5,d7.w),a3          ;a3 first mask
                  sub.w    d0,d4                  ;d4 shift to the right
                  bmi.s    if_left
                  move.w   #$8000,d7
                  or.w     d4,d7                  ;d7 start bit, flags and shift
                  move.w   d6,d4                  ;d4 source words read in a line - 1
                  cmp.w    d6,d5
                  bcc.s    if_steps
                  bra.s    if_nfsr
if_left:          and.w    #15,d4
                  move.w   #$8080,d7              ;read one extra word first
                  or.w     d4,d7
                  move.w   d6,d4
                  addq.w   #1,d4
                  cmp.w    d6,d5
                  bne.s    if_steps
if_nfsr:          or.w     #$40,d7                ;do not read a last word that is not there
                  subq.w   #1,d4

if_steps:         lea      (BLT+$20).w,a5
                  move.w   #2,(a5)+               ;$20 source: to the next word
                  add.w    d4,d4
                  suba.w   d4,a2
                  move.w   a2,(a5)+               ;$22 to the next line
                  addq.l   #4,a5
                  move.w   a3,(a5)+               ;$28 masks
                  move.w   #$ffff,(a5)+
                  move.w   d2,(a5)+
                  moveq    #1,d0
                  lsl.w    d1,d0
                  move.w   d0,(a5)+               ;$2e screen: to the next word
                  move.w   d6,d0
                  lsl.w    d1,d0
                  suba.w   d0,a4
                  move.w   a4,(a5)+               ;$30 to the next line
                  addq.l   #4,a5
                  addq.w   #1,d6
                  move.w   d6,(a5)                ;$36 words in a line
                  addq.l   #4,a5                  ;a5 $3a
                  lea      2(a5),a3               ;a3 $3c
                  addq.w   #1,d3                  ;d3 lines

                  moveq    #3,d0
                  and.w    r_wmode(a6),d0
                  add.w    d0,d0
                  add.w    d0,d0
                  lea      hw_exp_ops(pc),a4
                  adda.w   d0,a4                  ;a4 four operations, by foreground and background bit
                  lea      color_map_tab,a2
                  move.w   r_fgcol(a6),d0
                  move.b   0(a2,d0.w),d4          ;d4/d5 plane bits of the colours
                  move.w   r_bgcol(a6),d0
                  move.b   0(a2,d0.w),d5
                  move.w   r_planes(a6),d6
                  moveq    #-128,d2

if_loop:          moveq    #0,d0
                  lsr.b    #1,d4
                  addx.w   d0,d0
                  lsr.b    #1,d5
                  addx.w   d0,d0
                  move.b   0(a4,d0.w),d0
                  or.w     #$0200,d0              ;from the source, no pattern
                  move.w   d0,(a5)
                  move.l   a0,$24-$3a(a5)
                  move.l   a1,$32-$3a(a5)
                  move.w   d3,$38-$3a(a5)
                  move.w   d7,(a3)                ;go
                  BLWAIT   d2,a3,2
                  addq.l   #2,a1                  ;next plane
                  dbra     d6,if_loop
                  moveq    #0,d0                  ;Z set
                  rts
