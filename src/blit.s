; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; blit.s - copies with the blitter. Part of EVDI. New code, 24 December 2026.
;
; hw_bitblt and hw_expblt are tried before the original's software routines (p_bitblt, p_expblt) with the same registers:
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values set
; Back with Z set: done, all registers but a6 used. Z clear: nothing touched, use the software routine, d0-d5.w kept.
; Taken only when: the blitter is switched on; both areas are in ST-RAM (the blitter cannot see TT-RAM); the destination
; is more than one word wide. Overlapping areas are copied in the order that is safe.

BLT               EQU      $ffff8a00
phystop           EQU      $42e                   ;end of ST-RAM

hw_expblt:
                  IFD      FALCON
                  tst.w    fx_on                  ;a 68030 without fast RAM: plane030.s
                  beq.s    hw_expblt2
                  jmp      fx_expblt
                  ENDC
hw_expblt2:       btst     #0,blitter+1
                  beq      hw_no
                  movem.w  d0-d5,-(sp)
                  suba.l   a4,a4
                  moveq    #3,d7
                  and.w    r_wmode(a6),d7
                  add.w    d7,d7
                  add.w    d7,d7
                  lea      hw_exp_ops(pc),a4      ;a4: four operations for this mode, by foreground and background bit
                  adda.w   d7,a4
                  bra.s    hw_go

hw_bitblt:        btst     #0,blitter+1
                  beq      hw_no
                  tst.w    cpu_plain              ;a 68030 is quicker on its own when nothing has to be shifted (blit030.s, scrolls above all);
                  beq.s    hwb_blitter            ;GemBench on the STE536: scroll 2.905 s with the blitter, 2.760 without, shifted copies 2.055 and 2.680
                  cmpi.w   #3,r_wmode(a6)
                  bne.s    hwb_blitter
                  move.w   d0,d6
                  eor.w    d2,d6
                  and.w    #15,d6
                  beq      hw_no
                  bra.s    hwb_blitter
hw_shift:         dc.b     0,1,0,2,0,0,0,3        ;1, 2, 4 or 8 planes
hwb_blitter:
                  movem.w  d0-d5,-(sp)
                  suba.l   a4,a4                  ;a4 0: one operation for all planes
                  cmpi.w   #15,r_wmode(a6)
                  bhi      hw_fail

hw_go:            moveq    #15,d6
                  and.w    d2,d6
                  add.w    d4,d6
                  lsr.w    #4,d6                  ;d6 destination words - 1
                  beq      hw_fail

                  movea.l  r_saddr(a6),a0         ;first word of the source
                  move.w   r_swidth(a6),d7
                  mulu     d1,d7
                  adda.l   d7,a0
                  move.w   d0,d7
                  lsr.w    #4,d7
                  add.w    d7,d7
                  move.w   r_splanes(a6),d1
                  move.b   hw_shift(pc,d1.w),d1
                  lsl.w    d1,d7
                  adda.w   d7,a0
                  moveq    #2,d7
                  lsl.w    d1,d7
                  move.w   d7,d1
                  movea.w  d1,a2                  ;a2 source: bytes to the next word of the plane

                  movea.l  r_daddr(a6),a1         ;first word of the destination
                  move.w   r_dwidth(a6),d7
                  mulu     d3,d7
                  adda.l   d7,a1
                  move.w   d2,d7
                  lsr.w    #4,d7
                  add.w    d7,d7
                  move.w   r_dplanes(a6),d3
                  move.b   hw_shift(pc,d3.w),d3
                  lsl.w    d3,d7
                  adda.w   d7,a1
                  moveq    #2,d7
                  lsl.w    d3,d7
                  move.w   d7,d3
                  movea.w  d3,a3                  ;a3 destination: bytes to the next word of the plane

; Both completely in ST-RAM and at even addresses? The blitter has 24 address lines and only reaches the ST's own memory: with
; TT-RAM or other fast RAM at either end the CPU does the copy. phystop is the end of ST-RAM, whatever else is fitted.
                  move.w   a0,d1
                  move.w   a1,d3
                  or.w     d3,d1
                  btst     #0,d1
                  bne      hw_fail
                  move.w   r_swidth(a6),d1
                  move.w   r_dwidth(a6),d3
                  move.w   d1,d7
                  mulu     d5,d7
                  movea.l  d7,a5                  ;a5 source: from the first line to the last
                  add.w    d1,d7                  ;and that one's end
                  bcc.s    hw_src_end
                  add.l    #$10000,d7
hw_src_end:       add.l    a0,d7
                  cmp.l    (phystop).w,d7
                  bhi      hw_fail
                  move.l   a5,d7
                  cmp.w    d1,d3
                  beq.s    hw_span
                  move.w   d3,d7
                  mulu     d5,d7
hw_span:          move.l   d7,-(sp)               ;destination, the same
                  add.w    d3,d7
                  bcc.s    hw_dst_end
                  add.l    #$10000,d7
hw_dst_end:       add.l    a1,d7
                  cmp.l    (phystop).w,d7
                  bhi      hw_fail4

; which way? d1 becomes the line step of the source, d3 of the destination
                  move.l   (sp)+,d7
                  cmpa.l   a0,a1
                  bcs      hw_down                ;destination before the source: top to bottom
                  beq.s    hw_same
                  move.l   d7,-(sp)
                  moveq    #0,d7
                  move.w   d1,d7
                  add.l    a0,d7
                  cmp.l    a1,d7                  ;destination within the first source line?
                  bhi      hw_rtl4
                  move.l   (sp)+,d7
                  adda.l   a5,a0                  ;bottom to top
                  adda.l   d7,a1
                  neg.w    d1
                  neg.w    d3
                  bra.s    hw_down
hw_same:          cmp.w    d1,d3
                  bne      hw_fail
                  moveq    #15,d7
                  and.w    d0,d7
                  move.w   d7,-(sp)
                  moveq    #15,d7
                  and.w    d2,d7
                  cmp.w    (sp)+,d7
                  bhi      hw_rtl                 ;moves right within the word

                  bra.s    hw_down

hw_first:         dc.w     $ffff,$7fff,$3fff,$1fff,$0fff,$07ff,$03ff,$01ff,$00ff,$007f,$003f,$001f,$000f,$0007,$0003,$0001
hw_last:          dc.w     $8000,$c000,$e000,$f000,$f800,$fc00,$fe00,$ff00,$ff80,$ffc0,$ffe0,$fff0,$fff8,$fffc,$fffe,$ffff

hw_down:          lea      (BLT).w,a5
                  moveq    #15,d7                 ;masks for the first and last word
                  and.w    d2,d7
                  add.w    d7,d7
                  move.w   hw_first(pc,d7.w),$28(a5)
                  move.w   #$ffff,$2a(a5)
                  move.w   d2,d7
                  add.w    d4,d7
                  and.w    #15,d7
                  add.w    d7,d7
                  move.w   hw_last(pc,d7.w),$2c(a5)

; how far to shift, and is an extra source word needed at the start or one less at the end?
                  moveq    #15,d7
                  and.w    d7,d0                  ;source bit
                  and.w    d7,d2                  ;destination bit
                  add.w    d0,d4
                  lsr.w    #4,d4                  ;source words - 1
                  sub.w    d0,d2                  ;shift to the right
                  bmi.s    hw_left
                  move.w   blt_start,d7           ;$8000: the bus is shared (or $c000, see blt_look)
                  or.w     d2,d7                  ;d7 start bit, flags and shift
                  move.w   d6,d2                  ;d2 source words read in a line - 1
                  cmp.w    d6,d4
                  bcc.s    hw_steps
                  bra.s    hw_nfsr
hw_left:          and.w    d7,d2
                  move.w   #$8080,d7              ;read one extra word first
                  or.w     d2,d7
                  move.w   d6,d2
                  addq.w   #1,d2
                  cmp.w    d6,d4
                  bne.s    hw_steps
hw_nfsr:          or.w     #$40,d7                ;do not read a last word that is not there
                  subq.w   #1,d2

hw_steps:         move.w   a2,d0
                  move.w   d0,$20(a5)             ;source: step to the next word
                  mulu     d0,d2
                  sub.w    d2,d1
                  move.w   d1,$22(a5)             ;        step to the next line
                  move.w   a3,d0
                  move.w   d0,$2e(a5)             ;destination, the same
                  mulu     d6,d0
                  sub.w    d0,d3
                  move.w   d3,$30(a5)
hw_size:          addq.w   #1,d6
                  move.w   d6,$36(a5)             ;words in a line
                  addq.w   #1,d5                  ;lines

                  move.w   r_wmode(a6),d4         ;the operation
                  move.w   r_fgcol(a6),d2
                  move.w   r_bgcol(a6),d3
                  move.l   a4,d0
                  beq.s    hw_planes
                  lea      color_map_tab,a2       ;colour numbers to plane bits
                  moveq    #0,d0
                  move.b   0(a2,d2.w),d0
                  move.w   d0,d2
                  move.b   0(a2,d3.w),d0
                  move.w   d0,d3
hw_planes:        move.w   r_dplanes(a6),d6

hw_loop:          move.l   a4,d0
                  beq.s    hw_op
                  moveq    #0,d0
                  lsr.w    #1,d2
                  addx.w   d0,d0
                  lsr.w    #1,d3
                  addx.w   d0,d0
                  moveq    #0,d4
                  move.b   0(a4,d0.w),d4
hw_op:            move.w   d4,d0
                  or.w     #$0200,d0              ;from the source, no pattern
                  move.w   d0,$3a(a5)
                  move.l   a0,$24(a5)
                  move.l   a1,$32(a5)
                  move.w   d5,$38(a5)
                  move.w   d7,$3c(a5)             ;go
                  moveq    #7,d0
                  lea      $3c(a5),a3
hw_wait:          bset     d0,(a3)                ;the blitter gives the bus back now and then: keep it going
                  nop
                  bne.s    hw_wait
                  addq.l   #2,a1                  ;next plane
                  tst.w    r_splanes(a6)
                  beq.s    hw_next                ;one-plane source: the same again
                  addq.l   #2,a0
hw_next:          dbra     d6,hw_loop

                  tst.w    cpu020
                  beq.s    hw_done
                  bsr.s    hw_cache
hw_done:
                  lea      6*2(sp),sp
                  cmp.w    d0,d0                  ;Z set
                  rts

hw_cache:         cmpi.w   #30,nvdi_cookie_CPU+2  ;68030: its data cache does not know what the blitter wrote
                  bne.s    hw_cache_ok
                  dc.w     $4e7a,$0002            ;movec cacr,d0
                  bset     #11,d0                 ;clear data cache
                  dc.w     $4e7b,$0002            ;movec d0,cacr
hw_cache_ok:      rts

hw_fail4:         addq.l   #4,sp
hw_fail:          movem.w  (sp)+,d0-d5
hw_no:            andi.b   #$fb,ccr               ;Z clear
                  rts

; The destination starts inside the first source line: from the bottom right to the top left, so nothing is overwritten
; before it has been read. Going left the blitter takes a new word as the left half of its shifter.
hw_rtl4:          addq.l   #4,sp
hw_rtl:           move.l   a4,d7
                  bne      hw_fail                ;one plane to several, overlapping: software
                  cmp.w    d1,d3
                  bne      hw_fail
                  lea      (BLT).w,a5
                  lea      hw_first(pc),a4
                  moveq    #15,d7
                  and.w    d2,d7
                  add.w    d7,d7
                  move.w   0(a4,d7.w),$2c(a5)     ;left end, written last
                  move.w   #$ffff,$2a(a5)
                  move.w   d2,d7
                  add.w    d4,d7
                  and.w    #15,d7
                  add.w    d7,d7
                  move.w   hw_last-hw_first(a4,d7.w),$28(a5) ;right end, written first
                  moveq    #15,d7
                  and.w    d7,d0                  ;source bit
                  and.w    d7,d2                  ;destination bit
                  add.w    d0,d4
                  lsr.w    #4,d4                  ;source words - 1, all of them are read

                  move.w   d1,d7                  ;last word of the last line
                  mulu     d5,d7
                  adda.l   d7,a0
                  adda.l   d7,a1
                  move.w   a2,d7
                  mulu     d4,d7
                  adda.l   d7,a0
                  sub.w    d1,d7
                  move.w   d7,$22(a5)             ;source: step to the end of the line above
                  move.w   a3,d7
                  mulu     d6,d7
                  adda.l   d7,a1
                  sub.w    d3,d7
                  move.w   d7,$30(a5)             ;destination, the same
                  move.w   a2,d7
                  neg.w    d7
                  move.w   d7,$20(a5)             ;step to the word on the left
                  move.w   a3,d7
                  neg.w    d7
                  move.w   d7,$2e(a5)

                  suba.l   a4,a4
                  sub.w    d0,d2                  ;shift to the right
                  bmi.s    hw_rtl_left
                  move.w   #$8040,d7              ;the word left of the source is not there
                  cmp.w    d6,d4
                  bcs.s    hw_rtl_set
                  bra.s    hw_rtl_first
hw_rtl_left:      and.w    #15,d2
                  move.w   blt_start,d7           ;$8000: the bus is shared (or $c000, see blt_look)
                  cmp.w    d6,d4
                  beq.s    hw_rtl_set
hw_rtl_first:     or.w     #$80,d7                ;read one extra word first
hw_rtl_set:       or.w     d2,d7
                  bra      hw_size

hw_exp_ops:       dc.b     0,12,3,15              ;replace
                  dc.b     4,4,7,7                ;transparent
                  dc.b     6,6,6,6                ;xor
                  dc.b     1,13,1,13              ;reverse transparent

; hw_fill - filled rectangle on the screen, already clipped. Tried by fbox (box.s) before the driver's own routine.
;   d0/d1 left/top   d2/d3 right/bottom   a6 workstation
; Back with Z set: done, all other registers used. Z clear: d0-d3/a6 kept, use the software routine.
; Taken only when: the blitter is switched on, the pattern has one plane, the target is the screen, and the area is
; large enough for the set-up to pay (HWF_68000: words per plane, found by timing both ways), and never with a 68030.
HWF_68000         EQU      24

; ff_pattern - small areas with a black pattern, one or two words wide, one or two planes, with the CPU. From fill_fast (blitfast.s).
;   d0/d1 left/top   d2 right   d4 words in a line - 1   d5 first word   d7 lines - 1   a4 pattern   a6 workstation     Z set after it
ff_pattern:       movea.l  v_bas_ad.w,a1
                  move.w   BYTES_LIN.w,d6
                  movea.w  d6,a3
                  mulu     d1,d6
                  adda.l   d6,a1
                  add.w    d5,d5
                  adda.w   d5,a1
                  tst.w    r_planes(a6)
                  beq.s    ff_mask
                  adda.w   d5,a1                  ;a1 first word
ff_mask:          lea      hw_first(pc),a0
                  moveq    #15,d6
                  and.w    d6,d0
                  add.w    d0,d0
                  move.w   0(a0,d0.w),d0          ;d0 left mask
                  and.w    d6,d2
                  add.w    d2,d2
                  move.w   hw_last-hw_first(a0,d2.w),d2 ;d2 right mask
                  tst.w    d4
                  bne.s    ff_two_pattern
                  and.w    d2,d0

; With a pattern: d1 offset of the line in it, d6 30
ff_one_pattern:   moveq    #0,d2                  ;(used as the second mask)
ff_two_pattern:   moveq    #15,d6
                  and.w    d6,d1
                  add.w    d1,d1
                  moveq    #30,d6
                  tst.w    r_planes(a6)
                  bne.s    ff_pc
                  swap     d0
                  move.w   d2,d0                  ;mono: both words at once
                  tst.w    d4
                  bne.s    ff_pm_loop
                  swap     d0
ff_p1m_loop:      move.w   0(a4,d1.w),d3
                  addq.w   #2,d1
                  and.w    d6,d1
                  move.w   (a1),d4
                  eor.w    d3,d4
                  and.w    d0,d4
                  eor.w    d4,(a1)
                  adda.w   a3,a1
                  dbra     d7,ff_p1m_loop
                  bra      ff_done
ff_pm_loop:       move.w   0(a4,d1.w),d3
                  move.w   d3,d5
                  swap     d3
                  move.w   d5,d3
                  addq.w   #2,d1
                  and.w    d6,d1
                  move.l   (a1),d4
                  eor.l    d3,d4
                  and.l    d0,d4
                  eor.l    d4,(a1)
                  adda.w   a3,a1
                  dbra     d7,ff_pm_loop
                  bra      ff_done
ff_pc:            move.w   d0,d3
                  swap     d0
                  move.w   d3,d0
                  tst.w    d4
                  beq.s    ff_p1c_loop
                  move.w   d2,d3
                  swap     d2
                  move.w   d3,d2
                  move.w   d1,d3
                  add.w    d7,d3
                  add.w    d7,d3
                  cmp.w    d6,d3                  ;does the pattern start again on the way?
                  bhi.s    ff_p2c_loop
                  adda.w   d1,a4
                  subq.w   #4,a3
ff_p2s_loop:      move.w   (a4)+,d3
                  move.w   d3,d5
                  swap     d3
                  move.w   d5,d3
                  move.l   (a1),d4
                  eor.l    d3,d4
                  and.l    d0,d4
                  eor.l    d4,(a1)+
                  move.l   (a1),d4
                  eor.l    d3,d4
                  and.l    d2,d4
                  eor.l    d4,(a1)
                  adda.w   a3,a1
                  dbra     d7,ff_p2s_loop
                  bra      ff_done
ff_p2c_loop:      move.w   0(a4,d1.w),d3
                  move.w   d3,d5
                  swap     d3
                  move.w   d5,d3
                  addq.w   #2,d1
                  and.w    d6,d1
                  move.l   (a1),d4
                  eor.l    d3,d4
                  and.l    d0,d4
                  eor.l    d4,(a1)+
                  move.l   (a1),d4
                  eor.l    d3,d4
                  and.l    d2,d4
                  eor.l    d4,(a1)
                  lea      -4(a1,a3.w),a1
                  dbra     d7,ff_p2c_loop
                  bra.s    ff_done
ff_p1c_loop:      move.w   0(a4,d1.w),d3
                  move.w   d3,d5
                  swap     d3
                  move.w   d5,d3
                  addq.w   #2,d1
                  and.w    d6,d1
                  move.l   (a1),d4
                  eor.l    d3,d4
                  and.l    d0,d4
                  eor.l    d4,(a1)
                  adda.w   a3,a1
                  dbra     d7,ff_p1c_loop
ff_done:          cmp.w    d0,d0                  ;Z set
                  rts

hw_fill:          btst     #0,blitter+1
                  beq      hw_no
                  tst.w    cpu_plain              ;a 68030 fills as fast as the bus goes, and has nothing to set up
                  bne      hw_no
                  move.w   bitmap_width(a6),d4
                  or.w     f_planes(a6),d4
                  bne      hw_no
                  move.w   d2,d4
                  lsr.w    #4,d4
                  move.w   d0,d5
                  lsr.w    #4,d5                  ;d5 first word
                  sub.w    d5,d4                  ;d4 words in a line - 1
                  move.w   d3,d6
                  sub.w    d1,d6
                  addq.w   #1,d6                  ;d6 lines
                  move.w   d4,d7
                  addq.w   #1,d7
                  mulu     d6,d7
                  cmpi.w   #HWF_68000,d7
                  bcs      hw_no
hwf_size:         movea.l  v_bas_ad.w,a1
                  move.w   BYTES_LIN.w,d7
                  movea.w  d7,a3                  ;a3 bytes in a line
                  mulu     d1,d7
                  adda.l   d7,a1
                  move.w   r_planes(a6),d7
                  addq.w   #1,d7
                  add.w    d7,d7
                  movea.w  d7,a2                  ;a2 bytes to the next word of the plane
                  mulu     d5,d7
                  adda.l   d7,a1                  ;a1 first word
                  cmpa.l   (phystop).w,a1
                  bcc      hw_no

                  lea      (BLT).w,a5
                  lea      hw_first(pc),a0
                  moveq    #15,d5
                  and.w    d5,d0
                  add.w    d0,d0
                  move.w   0(a0,d0.w),d0          ;left mask
                  and.w    d5,d2
                  add.w    d2,d2
                  move.w   hw_last-hw_first(a0,d2.w),d2 ;right mask
                  tst.w    d4
                  bne.s    hwf_masks
                  and.w    d2,d0                  ;only one word
hwf_masks:        move.w   d0,$28(a5)
                  move.w   #$ffff,$2a(a5)
                  move.w   d2,$2c(a5)
                  move.w   a2,d0
                  move.w   d0,$2e(a5)
                  mulu     d4,d0
                  move.w   a3,d2
                  sub.w    d0,d2
                  move.w   d2,$30(a5)
                  addq.w   #1,d4
                  move.w   d4,$36(a5)
                  movea.l  f_pointer(a6),a0       ;the pattern
                  REPT 8
                  move.l   (a0)+,(a5)+
                  ENDR
                  lea      -32(a5),a5
                  and.w    d5,d1                  ;pattern line to start with
                  lsl.w    #8,d1
                  or.w     blt_start,d1

                  moveq    #3,d7
                  and.w    wr_mode(a6),d7
                  add.w    d7,d7
                  lea      hw_fill_ops(pc),a4
                  adda.w   d7,a4                  ;a4 two operations, for planes without and with a colour bit
                  move.w   f_color(a6),d0
                  lea      color_map_tab,a0
                  moveq    #0,d2
                  move.b   0(a0,d0.w),d2          ;d2 plane bits of the colour
                  move.w   r_planes(a6),d3
hwf_loop:         moveq    #0,d0
                  lsr.w    #1,d2
                  addx.w   d0,d0
                  move.w   #$0100,d5              ;from the pattern
                  move.b   0(a4,d0.w),d5
                  move.w   d5,$3a(a5)
                  move.l   a1,$32(a5)
                  move.w   d6,$38(a5)
                  move.w   d1,$3c(a5)             ;go
                  moveq    #7,d0
                  lea      $3c(a5),a3
hwf_wait:         tas      (a3)                   ;not bset: the pattern line in here must not change between read and write (blwait.inc)
                  nop
                  bmi.s    hwf_wait
                  addq.l   #2,a1
                  dbra     d3,hwf_loop
                  bsr      hw_cache
                  cmp.w    d0,d0                  ;Z set
                  rts

hw_fill_ops:      dc.b     0,3                    ;replace
                  dc.b     4,7                    ;transparent
                  dc.b     6,6                    ;xor
                  dc.b     1,13                   ;reverse transparent

; blt_look - which one is quicker? Called when the blitter is switched on (once) and at the start-up when it is on, 68020 and up only.
; With the blitter of an ST or STE, a 68030 does every job that needs no shift as fast as the blitter or faster: cpu_plain stays 1. One in
; an FPGA may be many times as fast: 800 words of the screen are copied onto themselves both ways, three times each, and if the blitter takes
; less than two thirds of the time it gets those jobs as well: cpu_plain 0. A really quick one is not asked to share the bus either. The clock is the counter of MFP timer C, 26 microseconds a
; step, which runs without interrupts too. About 5 ms in all.      Uses d0-d2/a0-a2
BLK_WORDS         EQU      800
TCDR              EQU      $fffffa23

BLKTIME           MACRO                           ;the counter -> \1 (byte in a word), \2 is used; it has to read the same twice
                  moveq    #0,\1
blkt\@:           move.b   (TCDR).w,\1
                  move.b   (TCDR).w,\2
                  cmp.b    \1,\2
                  bne.s    blkt\@
                  ENDM

blt_look:         tst.w    blt_looked
                  bne      blk_exit
                  move.w   #1,blt_looked
                  move.l   v_bas_ad.w,d0          ;only what the blitter can reach
                  add.l    #2*BLK_WORDS,d0
                  cmp.l    (phystop).w,d0
                  bhi      blk_exit
                  movem.l  d3-d7/a3-a5,-(sp)
                  move.w   #192,d6                ;d6/d7 shortest times: processor, blitter
                  move.w   d6,d7
                  moveq    #2,d5
blk_again:        move.w   sr,-(sp)
                  ori.w    #$0700,sr
                  movea.l  v_bas_ad.w,a0
                  movea.l  a0,a1
                  BLKTIME  d3,d0
                  moveq    #BLK_WORDS/16-1,d1
blk_cpu:
                  REPT     8
                  move.l   (a0)+,(a1)+
                  ENDR
                  dbra     d1,blk_cpu
                  BLKTIME  d4,d0
                  move.w   (sp),sr
                  bsr      blk_took
                  cmp.w    d6,d3
                  bcc.s    blk_cpu_ok
                  move.w   d3,d6
blk_cpu_ok:       ori.w    #$0700,sr
                  lea      (BLT+$20).w,a5
                  BLKTIME  d3,d0
                  move.l   #$00020002,(a5)+       ;$20 source: from word to word, and from line to line
                  move.l   v_bas_ad.w,(a5)+       ;$24
                  moveq    #-1,d0
                  move.l   d0,(a5)+               ;$28 all bits
                  move.w   d0,(a5)+
                  move.l   #$00020002,(a5)+       ;$2e destination
                  move.l   v_bas_ad.w,(a5)+       ;$32
                  move.w   #BLK_WORDS,(a5)+       ;$36 one line
                  move.w   #1,(a5)+
                  move.w   #$0203,(a5)+           ;$3a the source as it is
                  move.w   #$8000,(a5)            ;$3c go
                  moveq    #7,d0
blk_wait:         bset     d0,(a5)
                  nop
                  bne.s    blk_wait
                  BLKTIME  d4,d0
                  move.w   (sp)+,sr
                  bsr.s    blk_took
                  cmp.w    d7,d3
                  bcc.s    blk_blt_ok
                  move.w   d3,d7
blk_blt_ok:       dbra     d5,blk_again
                  bsr      hw_cache
                  cmpi.w   #2,d7                  ;more than about 15 times as fast as the ST's: it may hold the bus to the end, a whole screen
                  bhi.s    blk_shared             ;is less than a millisecond then
                  move.w   #$c000,blt_start
blk_shared:       mulu     #3,d7
                  add.w    d6,d6
                  cmp.w    d6,d7
                  bcc.s    blk_done
                  clr.w    cpu_plain
blk_done:         movem.l  (sp)+,d3-d7/a3-a5
blk_exit:         rts
blk_took:         sub.w    d4,d3                  ;d3 steps from d3 to d4: it counts down from 192 to 1
                  bpl.s    blk_exit
                  add.w    #192,d3
                  rts

                  DATA
blt_start:        dc.w     $8000,0                ;how blit.s starts the blitter: sharing the bus; blt_look may change that
                  TEXT

; hw_text - a finished text buffer to the screen. Tried by textblt (text_bmp.s) before the driver's own routine.
;   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a0/a2 buffer and its bytes per line
; Z set: done, all registers but a6 used. Z clear: all of these kept. Only when the buffer is in ST-RAM: on machines with TT-RAM it is there, and
; the CPU is faster anyway.
HWT_WORDS         EQU      24
HWT_WORDS8        EQU      256                    ;with eight planes

hw_text:
                  IFD      FALCON
                  tst.w    fx_on
                  beq.s    hw_text2
                  jmp      fx_text
                  ENDC
hw_text2:         btst     #0,blitter+1
                  beq      hw_no
                  tst.w    bitmap_width(a6)
                  bne      hw_no
                  cmpa.l   (phystop).w,a0
                  bcc      hw_no
                  move.w   d4,d7
                  lsr.w    #4,d7
                  move.w   d5,d6
                  addq.w   #1,d6
                  mulu     d6,d7
                  IFND     FALCON
                  cmpi.w   #HWT_WORDS,d7
                  bcs      hw_no
                  ELSE
                  bne.s    hwt_enough             ;on the Falcon the blitter pays from two words on, in a colour with one as well: the processor is slow at that
                  cmpi.w   #BLACK,t_color(a6)
                  beq      hw_no
hwt_enough:
                  ENDC
                  IFD      DEEP
                  cmpi.w   #7,r_planes(a6)        ;eight planes: eight times to set up. On the Falcon only large pieces of text in replace mode are
                  bne.s    hwt_size               ;quicker with its blitter (GemBench: text 0.88 s, 0.99 with the CPU; small text 1.33 and 1.10,
                  tst.w    cpu_plain              ;justified text, which is transparent, 2.98 and 2.60)
                  beq.s    hwt_size
                  tst.w    wr_mode(a6)
                  bne      hw_no
                  cmpi.w   #HWT_WORDS8,d7
                  bcs      hw_no
hwt_size:
                  ENDC
                  move.l   v_bas_ad.w,d6
                  cmp.l    (phystop).w,d6
                  bcc      hw_no
                  tst.w    d0                     ;clipped at the left?
                  bne      hw_text_any

; The usual case: the buffer starts on a word, so the blitter only has to shift to the right.
                  moveq    #15,d6
                  and.w    d2,d6                  ;d6 shift
                  move.w   d6,d7
                  add.w    d4,d7
                  move.w   d7,d0
                  lsr.w    #4,d0                  ;d0 words in a line of the screen - 1
                  IFND     FALCON
                  beq      hw_text_any            ;(d0 is 0 again)
                  ENDC

                  lea      (BLT).w,a5
                  lea      hw_first(pc),a4
                  and.w    #15,d7
                  add.w    d7,d7
                  move.w   hw_last-hw_first(a4,d7.w),$2c(a5)
                  move.w   #$ffff,$2a(a5)
                  move.w   d6,d7
                  add.w    d7,d7
                  move.w   0(a4,d7.w),$28(a5)
                  IFD      FALCON
                  tst.w    d0                     ;a single word: only the first mask counts
                  bne.s    hwt_masks
                  move.w   $2c(a5),d7
                  and.w    d7,$28(a5)
hwt_masks:
                  ENDC

                  movea.l  v_bas_ad.w,a1          ;a1 first word on the screen
                  move.w   BYTES_LIN.w,d7
                  mulu     d7,d3
                  adda.l   d3,a1
                  move.w   r_planes(a6),d3
                  addq.w   #1,d3
                  add.w    d3,d3
                  move.w   d3,$2e(a5)
                  lsr.w    #4,d2
                  mulu     d3,d2
                  adda.l   d2,a1
                  mulu     d0,d3
                  sub.w    d3,d7
                  move.w   d7,$30(a5)

                  move.w   a2,d7
                  tst.w    d1                     ;first line of the buffer to draw
                  beq.s    hwt_source
                  mulu     d7,d1
                  adda.l   d1,a0
hwt_source:       move.w   d6,d3
                  or.w     blt_start,d3           ;d3 start bit, flags and shift
                  move.w   d0,d2                  ;d2 words read in a line - 1
                  lsr.w    #4,d4                  ;words in a line of the buffer - 1
                  cmp.w    d0,d4
                  bcc.s    hwt_step
                  or.w     #$40,d3                ;do not read a last word that is not there
                  subq.w   #1,d2
hwt_step:
                  IFD      FALCON
                  tst.w    d7
                  bmi      hwt_columns
                  ENDC
                  add.w    d2,d2
                  sub.w    d2,d7
                  move.w   #2,$20(a5)
                  move.w   d7,$22(a5)
hwt_count:        addq.w   #1,d0
                  move.w   d0,$36(a5)
                  addq.w   #1,d5

hwt_colour:       lea      hw_exp_ops(pc),a4      ;d4, d6: operation for planes with and without a colour bit
                  moveq    #3,d0
                  and.w    wr_mode(a6),d0
                  moveq    #2,d1                  ;the letters have the colour
                  cmp.w    #3,d0
                  bne.s    hwt_mode
                  moveq    #1,d1                  ;reverse transparent: what is round them
hwt_mode:         add.w    d0,d0
                  add.w    d0,d0
                  adda.w   d0,a4
                  move.w   #$0200,d6              ;from the source, no pattern
                  move.w   d6,d4
                  move.b   (a4),d6
                  move.b   0(a4,d1.w),d4
                  lea      color_map_tab,a4
                  move.w   t_color(a6),d0
                  moveq    #0,d2
                  move.b   0(a4,d0.w),d2          ;d2 plane bits of the colour
                  move.w   r_planes(a6),d7

hwt_loop:         move.w   d6,d0
                  lsr.w    #1,d2
                  bcc.s    hwt_op
                  move.w   d4,d0
hwt_op:           move.w   d0,$3a(a5)
                  move.l   a0,$24(a5)
                  move.l   a1,$32(a5)
                  move.w   d5,$38(a5)
                  move.w   d3,$3c(a5)             ;go
                  moveq    #7,d0
                  lea      $3c(a5),a3
hwt_wait:         bset     d0,(a3)
                  nop
                  bne.s    hwt_wait
                  addq.l   #2,a1
                  dbra     d7,hwt_loop
                  bsr      hw_cache
                  cmp.w    d0,d0                  ;Z set
                  rts

                  IFD      FALCON
hwt_columns:      neg.w    d7                     ;from fill030.s: column after column, 16 or 32 bytes each
                  move.w   d7,$20(a5)
                  lsl.w    #4,d2
                  cmpi.w   #16,d7
                  beq.s    hwt_columns8
                  add.w    d2,d2
hwt_columns8:     neg.w    d2
                  addq.w   #2,d2                  ;back to the first one, and a line further
                  move.w   d2,$22(a5)
                  bra      hwt_count
                  ENDC

hw_text_any:
                  move.l   a0,r_saddr(a6)
                  move.w   a2,r_swidth(a6)
                  clr.w    r_splanes(a6)
                  move.l   v_bas_ad.w,r_daddr(a6)
                  move.w   BYTES_LIN.w,r_dwidth(a6)
                  move.w   r_planes(a6),r_dplanes(a6)
                  move.w   wr_mode(a6),d7
                  move.w   d7,r_wmode(a6)
                  move.w   t_color(a6),r_fgcol(a6)
                  clr.w    r_bgcol(a6)
                  subq.w   #3,d7                  ;reverse transparent draws the background
                  bne.s    hwt_any
                  clr.w    r_fgcol(a6)
                  move.w   t_color(a6),r_bgcol(a6)
hwt_any:          movem.l  a0/a2,-(sp)            ;the software routine needs them if this does not work
                  bsr      hw_expblt2
                  movem.l  (sp)+,a0/a2
                  rts
