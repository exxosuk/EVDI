; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; deep.s - screens with more than four planes, and lines of any length. Part of EVDI. New code, 26 December 2026. Only in builds with a driver for such a screen (DEEP).
; The quick routines of this program are for one, two and four planes that lie next to each other word by word. On any other screen
; they must not run, but asking every time would cost all the others something. So the first instruction of each one is replaced by a
; jump, to a routine for that kind of screen or to the original's way, when such a screen is opened, and put back when it is a small one again.
; There is a list for each kind of screen: deep_8 for eight planes word by word (the Falcon's 256 colours), deep_16 for a word for each pixel (true colour), and
; deep_all, for the graphics cards' byte for each pixel, takes everything away.

; deep_setup - from load_scr_drvr (mxvdiknl.s), after the screen driver has set PLANES. No register changed.
deep_setup:       movem.l  d0-d3/a0-a3,-(sp)
                  moveq    #0,d3                  ;d3 not 0: something has been changed
                  suba.l   a3,a3                  ;a3 the list for this screen, 0 for none
                  move.w   (PLANES).w,d0
                  IFD      DEEPALL                ;(only to test the quick ways against the original's: build.py --orig)
                  moveq    #127,d0
                  ENDC
                  cmpi.w   #4,d0
                  bls.s    deep_known
                  lea      deep_all(pc),a3
                  IFD      FALCON
                  cmpi.w   #8,d0
                  bne.s    deep_not8
                  lea      deep_8(pc),a3
deep_not8:        cmpi.w   #16,d0
                  bne.s    deep_known
                  lea      deep_16(pc),a3
                  jsr      tc_init                ;true030.s
                  ENDC
                  tst.w    cpu020
                  bne.s    deep_known
                  lea      deep_all68(pc),a3      ;the way in: the 68000's own one is full of short cuts, the 68030's is not
deep_known:
                  IFD      FALCON
                  IFND     DEEPALL
; fx_on - one-plane pictures by the processor (plane030.s): with eight planes; with four, if there is no fast RAM (with it exp030.s is there), and then only black
; text: for the rest the blitter is quicker. With two planes it is quicker with everything (timed on the model of a Falcon)
; tr_on, tb_on - text in the system fonts by way of the text buffer (fill030.s), without fast RAM only: black, and with two or four planes in a colour by the blitter
                  clr.w    fx_on
                  clr.w    tb_on
                  clr.w    tr_on
                  tst.w    cpu020
                  beq.s    deep_no_fx
                  move.w   (PLANES).w,d0
                  cmpi.w   #2,d0
                  bcs.s    deep_no_fx
                  cmpi.w   #8,d0
                  bhi.s    deep_no_fx
                  bne.s    deep_ram
                  move.w   #-1,fx_on
deep_ram:         move.l   #tt_stack,d1
                  cmp.l    (phystop).w,d1
                  bcc.s    deep_no_fx
                  move.w   #-1,tr_on
                  cmpi.w   #4,d0
                  bhi.s    deep_no_fx
                  move.w   #-1,tb_on
                  cmpi.w   #4,d0
                  bne.s    deep_no_fx
                  move.w   #-1,fx_on
deep_no_fx:
                  ENDC
                  ENDC
                  cmpa.l   deep_now(pc),a3
                  beq.s    deep_lines
                  moveq    #1,d3
                  movea.l  deep_now(pc),a0        ;first everything as it was
                  lea      deep_saved,a1
                  move.l   a0,d0
                  beq.s    deep_put
deep_back:        move.l   (a0)+,d2
                  beq.s    deep_put
                  movea.l  d2,a2
                  addq.l   #4,a0
                  move.l   (a1)+,(a2)
                  move.w   (a1)+,4(a2)
                  bra.s    deep_back
deep_put:         lea      deep_now(pc),a1
                  move.l   a3,(a1)
                  beq.s    deep_lines
                  lea      deep_saved,a1
deep_loop:        move.l   (a3)+,d2
                  beq.s    deep_lines
                  movea.l  d2,a2                  ;a2 routine
                  move.l   (a2),(a1)+
                  move.w   4(a2),(a1)+
                  move.w   #$4ef9,(a2)            ;jmp
                  move.l   (a3)+,2(a2)            ;where to instead
                  bra.s    deep_loop
deep_lines:
                  IFD      FALCON
; lb_setup - the length of a line of this screen into every instruction and table (t3_lines) that has one (lb_table, made by tools/build.py: distance, lines, bytes)
; The program starts with LB, 160: what has it must be right for a screen like that from the start, this is skipped then.
                  move.w   (BYTES_LIN).w,d0
                  lea      lb_now(pc),a2
                  cmp.w    (a2),d0
                  beq.s    lb_done
                  move.w   d0,(a2)
                  moveq    #1,d3
                  lea      lb_table,a1
                  lea      prg_start,a0
lb_loop:          moveq    #0,d1
                  move.w   (a1)+,d1
                  beq.s    lb_done
                  subq.w   #1,d1                  ;(1: 65534 bytes further on, nothing to set there)
                  beq.s    lb_far
                  lea      1(a0,d1.l),a0
                  move.w   (a1)+,d1
                  muls.w   d0,d1
                  add.w    (a1)+,d1
                  move.w   d1,(a0)
                  bra.s    lb_loop
lb_far:           adda.l   #65534,a0
                  addq.l   #4,a1
                  bra.s    lb_loop
lb_done:
                  ENDC
                  IFD      FALCON
                  IFND     DEEPALL
                  jsr      bt_setup               ;qbox030.s: the routines for boxes, and the colours
                  moveq    #1,d3
                  ENDC
                  ENDC
                  tst.w    d3
                  beq.s    deep_exit
                  jsr      clear_cpu_caches
deep_exit:        movem.l  (sp)+,d0-d3/a0-a3
                  rts

deep_no:          andi.b   #$fb,ccr               ;Z clear: not done here
                  rts

deep_now:         dc.l     0                      ;the list that is in use
                  IFD      FALCON
lb_now:           dc.w     LB
                  ENDC

deep_all68:       dc.l     vdi_trap,vdi_trap_gen
deep_all:         dc.l     box_fast,box_no
                  dc.l     text_direct,text_ord
                  dc.l     tj_030,tj_no
                  dc.l     lf_flat,line_driver
                  dc.l     lf_steep,line_driver
                  dc.l     fill_fast,deep_no
                  dc.l     copy_fast,deep_no
                  dc.l     icon_fast,deep_no
                  dc.l     cpu_bitblt,deep_no
                  dc.l     cpu_expblt,deep_no
                  dc.l     cpu_text,deep_no
                  dc.l     span_ellipse,deep_no
                  dc.l     hw_bitblt,deep_no
                  dc.l     hw_expblt,deep_no
                  dc.l     hw_text,deep_no
deep_all_end:     dc.l     0
                  IFD      FALCON
deep_8:           dc.l     box_fast,box_no        ;(text_direct, tj_030, lf_flat, lf_steep and icon_030 have loops for eight planes, and the blitter's routines can do them)
                  dc.l     fill_fast,deep_no      ;(cp_030 does the copies in which nothing has to be shifted)
                  dc.l     copy_fast,deep_no
                  dc.l     cpu_expblt,deep_no
                  dc.l     cpu_text,deep_no
                  dc.l     span_ellipse,deep_no
                  dc.l     0
deep_16:          dc.l     box_fast,box_no        ;(tc_...: true030.s)
                  dc.l     text_direct,tc_text
                  dc.l     tj_030,tj_no
                  dc.l     line_inside,tc_line
                  dc.l     fline_driver,tc_fline
                  dc.l     hline_driver,tc_hline
                  dc.l     fbox_draw,fbox_any
                  dc.l     fill_fast,tc_fill
                  dc.l     copy_fast,deep_no
                  dc.l     icon_fast,deep_no
                  dc.l     cpu_bitblt,deep_no
                  dc.l     cpu_expblt,deep_no
                  dc.l     cpu_text,deep_no
                  dc.l     span_ellipse,deep_no
                  dc.l     hw_bitblt,deep_no
                  dc.l     hw_expblt,tc_expblt
                  dc.l     hw_text,tc_buffer
deep_16_end:      dc.l     0
                  ENDC

                  BSS
                  AL4
DEEP_MAX          EQU      20                     ;entries in a list
deep_saved:       ds.b     DEEP_MAX*6
                  IFGT     (deep_all_end-deep_all68)/8-DEEP_MAX
                  FAIL     deep_saved is too small for deep_all
                  ENDC
                  IFD      FALCON
                  IFGT     (deep_16_end-deep_16)/8-DEEP_MAX
                  FAIL     deep_saved is too small for deep_16
                  ENDC
                  ENDC
                  EVEN
                  TEXT
