; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; cpu68.s - one-plane pictures (text buffers, icons) to the screen without the blitter, for a 68000. Part of EVDI.
; New code, 24 December 2026.
; The original draws one plane after the other. Here all planes of a word are written together when they get the same bits, which is
; the case for black and white: the picture has to be read and shifted only once. Colours go plane by plane.
; Tried after the blitter routines (blit.s) and before the driver's own ones, with the same registers and the same Z flag:
;   Z set: done, all registers but a6 used. Z clear: d0-d5/a0/a2 kept, use the driver's routine.

; cpu_expblt - vrt_cpyfm:   d0/d1 source x/y   d2/d3 destination x/y   d4/d5 width-1/height-1   a6 workstation with the r_ values set
cpu_expblt:       tst.w    cpu020
                  beq.s    cx_icon68
                  jmp      ex_icon                ;exp030.s
cx_icon68:
                  move.w   r_wmode(a6),d6         ;replace, transparent, xor
                  beq.s    cx_replace
                  cmpi.w   #2,d6
                  bhi      cx_no
                  bra.s    cx_planes
cx_replace:       tst.w    r_bgcol(a6)            ;only on white
                  bne      cx_no
cx_planes:        cmpi.w   #3,r_dplanes(a6)
                  bhi      cx_no
                  movem.l  d0-d5/a0/a2,-(sp)
                  movea.l  r_saddr(a6),a0
                  move.w   r_swidth(a6),d7
                  movea.w  d7,a2                  ;a2 bytes in a line of the source
                  mulu     d7,d1
                  adda.l   d1,a0
                  movea.l  r_daddr(a6),a1
                  move.w   r_dwidth(a6),d7
                  movea.w  d7,a3                  ;a3 bytes in a line of the destination
                  mulu     d7,d3
                  adda.l   d3,a1
                  move.w   r_fgcol(a6),d7
                  bra      cx_go

; cpu_text - a text buffer to the screen:   the same, but the buffer in a0 and the bytes of its lines in a2
cpu_text:         tst.w    cpu020
                  beq.s    cx_text68
                  jmp      ex_text                ;exp030.s
cx_text68:
                  move.w   wr_mode(a6),d6
                  cmpi.w   #2,d6
                  bhi      cx_no
                  beq.s    cx_text                ;exclusive or, and
                  cmpi.w   #BLACK,t_color(a6)     ;colours: for plain black the driver has a loop of its own that is as good
                  beq.s    cx_black
cx_text:          tst.w    bitmap_width(a6)
                  bne      cx_no
                  move.w   r_planes(a6),d7
                  cmpi.w   #3,d7
                  bhi      cx_no
                  move.w   d7,r_dplanes(a6)
                  movem.l  d0-d5/a0/a2,-(sp)
                  move.w   a2,d7
                  mulu     d7,d1
                  adda.l   d1,a0
                  movea.l  v_bas_ad.w,a1
                  move.w   BYTES_LIN.w,d7
                  movea.w  d7,a3
                  mulu     d7,d3
                  adda.l   d3,a1
                  move.w   t_color(a6),d7
                  bra.s    cx_go

; black on white with one plane: nothing but a copy of the buffer (cpucopy.s, cpushift.s)
cx_black:         tst.w    r_planes(a6)
                  bne      cx_no
                  tst.w    bitmap_width(a6)
                  bne      cx_no
                  tst.w    d6
                  bne      cx_no
                  cmpi.w   #CS_LINES-1,d5         ;(slanted text comes two lines at a time)
                  bcs      cx_no
                  move.l   a0,r_saddr(a6)
                  move.w   a2,r_swidth(a6)
                  move.l   v_bas_ad.w,r_daddr(a6)
                  move.w   BYTES_LIN.w,r_dwidth(a6)
                  clr.w    r_splanes(a6)
                  clr.w    r_dplanes(a6)
                  move.w   #3,r_wmode(a6)
                  movem.l  a0/a2,-(sp)
                  bsr      cpu_bitblt
                  movem.l  (sp)+,a0/a2
                  rts

;   a0/a1 first lines   a2/a3 bytes in a line   d0/d2 x   d4/d5 width-1/height-1   d6 mode   d7 colour
cx_go:            move.w   a0,d1                  ;odd addresses: not here
                  move.w   a1,d3
                  or.w     d3,d1
                  move.w   a2,d3
                  or.w     d3,d1
                  move.w   a3,d3
                  or.w     d3,d1
                  lsr.w    #1,d1
                  bcs      cx_back
                  move.w   d6,-(sp)
                  move.w   d7,-(sp)
                  moveq    #15,d7
                  moveq    #-1,d1                 ;an icon: 32 pixels from the start of a word to the middle of one?
                  cmpi.w   #31,d4
                  bne.s    cx_not_icon
                  move.w   d7,d1
                  and.w    d0,d1
                  bne.s    cx_not_icon
                  move.w   d7,d1
                  and.w    d2,d1
                  seq      d1                     ;0: yes
cx_not_icon:      move.w   d1,-(sp)
                  move.w   d0,d1
                  and.w    d7,d0                  ;d0 first pixel in the source word
                  sub.w    d0,d1
                  lsr.w    #3,d1
                  adda.w   d1,a0                  ;a0 first source word
                  move.w   d2,d1
                  and.w    d7,d2                  ;d2 first pixel in the destination word
                  sub.w    d2,d1
                  move.w   r_dplanes(a6),d3
                  move.b   cx_shift(pc,d3.w),d3
                  lsr.w    d3,d1
                  adda.w   d1,a1                  ;a1 first destination word
                  move.w   d0,d1
                  add.w    d4,d1
                  lsr.w    #4,d1                  ;d1 source words - 1
                  move.w   d2,d6
                  add.w    d4,d6
                  and.w    d6,d7
                  add.w    d7,d7
                  lea      hw_first,a4
                  move.w   hw_last-hw_first(a4,d7.w),d7 ;d7 mask of the last word
                  lsr.w    #4,d6                  ;d6 destination words - 1
                  move.w   d2,d3
                  sub.w    d0,d3                  ;d3 how far to the right
                  add.w    d2,d2
                  move.w   0(a4,d2.w),d2          ;d2 mask of the first
                  tst.w    d6
                  beq      cx_one

; Every line starts with a long: the source word before the first and the first, or, when it goes to the left, the first two.
; (The word before is only read, its bits are not used.)
                  move.w   d6,d4                  ;d4 the source word that the last one ends with
                  tst.w    d3
                  bmi.s    cx_left
                  subq.l   #2,a0
                  bra.s    cx_there
cx_left:          add.w    #16,d3
                  addq.w   #1,d4
cx_there:         moveq    #0,d0
                  cmp.w    d1,d4
                  ble.s    cx_steps
                  moveq    #2,d0                  ;d0 2: that word is not there any more
cx_steps:         move.w   d6,d1
                  add.w    d1,d1
                  addq.w   #4,d1
                  sub.w    d0,d1
                  suba.w   d1,a2                  ;a2 from the end of a source line to the next
                  move.w   r_dplanes(a6),d1
                  addq.w   #1,d1
                  add.w    d1,d1
                  move.w   d6,d4
                  addq.w   #1,d4
                  mulu     d1,d4
                  suba.w   d4,a3                  ;a3 the same for the screen
                  move.w   d6,d4
                  subq.w   #2,d4                  ;d4 words between the first and the last, - 1
                  moveq    #0,d6
                  cmp.w    #8,d3                  ;more than eight to the right: less to the left
                  bls.s    cx_ops
                  neg.w    d3
                  add.w    #16,d3
                  moveq    #4,d6                  ;d6 4: to the left
                  bra.s    cx_ops

cx_shift:         dc.b     3,2,0,1                ;by planes - 1: pixels (whole words) to bytes
; Only one word wide on the screen
cx_one:           and.w    d7,d2
                  moveq    #-2,d4                 ;(for cx_run_clear)
                  move.w   r_dplanes(a6),d6
                  addq.w   #1,d6
                  add.w    d6,d6
                  suba.w   d6,a3
                  move.w   #cx1_kernels-cx_kernels,d6 ;d6 the other table
                  tst.w    d3
                  bmi.s    cx1_left
                  subq.l   #2,a0
                  bra.s    cx_ops
cx1_left:         add.w    #16,d3
                  tst.w    d1                     ;out of two source words, or one that goes to the left?
                  bne.s    cx_ops                 ;(d1 source words - 1)
                  neg.w    d3
                  add.w    #16,d3
                  addq.w   #4,d6

; Which operation for which plane? d0 0 or 2 (see above)   d6 offset in the table
cx_ops:           move.w   (sp)+,cx_icon
                  move.w   (sp)+,d1               ;colour
                  lea      color_map_tab,a4
                  move.b   0(a4,d1.w),d1          ;d1 plane bits
                  movea.w  (sp)+,a4               ;a4 mode
                  movea.w  d0,a5
                  move.w   r_dplanes(a6),d0
                  cmpa.w   #2,a4
                  beq.s    cx_xor                 ;the same for all planes
                  and.b    cx_mask(pc,d0.w),d1
                  beq.s    cx_white
                  cmp.b    cx_mask(pc,d0.w),d1
                  bne.s    cx_colour
                  move.b   cx_all(pc,d0.w),d0
                  add.w    d0,d6
                  move.w   a4,d0
                  beq.s    cx_call                ;replace
                  add.w    #CX_OP,d6              ;or
                  bra.s    cx_call
cx_xor:           move.b   cx_all(pc,d0.w),d0
                  add.w    d0,d6
                  add.w    #3*CX_OP,d6            ;exclusive or
                  bra.s    cx_call
cx_white:         move.b   cx_all(pc,d0.w),d0
                  move.w   a4,d1
                  beq.s    cx_clear
                  add.w    d0,d6
                  add.w    #2*CX_OP,d6            ;and not
cx_call:          tst.w    cx_icon
                  beq.s    cx_call_icon
                  bsr      cx_run
cx_done:          lea      8*4(sp),sp
                  cmp.w    d0,d0                  ;Z set
                  rts
cx_clear:         bsr      cx_run_clear
                  bra      cx_done
; 32 pixels: read as one long, what goes over into the third word on the screen comes round at the top
cx_call_icon:     lea      cx3_kernels,a4
                  lsr.w    #1,d6                  ;(one word an entry; no single planes)
                  move.w   0(a4,d6.w),d0
                  addq.l   #2,a0
                  addq.w   #2,a2
                  move.w   d2,d6
                  swap     d6
                  move.w   #$ffff,d6              ;d6 what stays in the first two words
                  not.w    d2
                  not.w    d7
                  jsr      0(a4,d0.w)
                  bra      cx_done

cx_mask:          dc.b     1,3,0,15               ;by planes - 1: the bits of all planes
cx_all:           dc.b     0,8,0,16               ;offsets in the table: all planes at once
cx_single:        dc.b     0,24,0,32              ;and one of them
                  EVEN

cx_colour:        and.w    #15,d1
                  swap     d1
                  move.w   a4,d1
                  swap     d1                     ;d1 mode, plane bits
cx_col_loop:      movem.l  d0-d1/d3/d5-d6/a0-a1/a5,-(sp)
                  move.w   r_dplanes(a6),d0
                  move.b   cx_single(pc,d0.w),d0
                  lsr.w    #1,d1
                  bcs.s    cx_col_set
                  swap     d1                     ;no bit in this plane
                  tst.w    d1
                  beq.s    cx_col_clear
                  add.w    #2*CX_OP,d6
                  bra.s    cx_col_run
cx_col_clear:     bsr.s    cx_run_clear
                  bra.s    cx_col_next
cx_col_set:       swap     d1
                  tst.w    d1
                  beq.s    cx_col_run
                  add.w    #CX_OP,d6
cx_col_run:       add.w    d0,d6
                  bsr.s    cx_run
cx_col_next:      movem.l  (sp)+,d0-d1/d3/d5-d6/a0-a1/a5
                  lsr.w    #1,d1
                  addq.l   #2,a1                  ;next plane
                  dbra     d0,cx_col_loop
                  bra      cx_done

cx_run:           lea      cx_kernels,a4
                  adda.w   2(a4,d6.w),a5          ;a5 where the last word of a line goes on: with the source word or without
                  adda.l   a4,a5
                  move.w   0(a4,d6.w),d0
                  jmp      0(a4,d0.w)

cx_run_clear:     move.w   d0,d6                  ;nothing but white: the picture is not needed
                  lsr.w    #2,d6
                  move.w   d2,d0
                  not.w    d0
                  move.w   d7,d1
                  not.w    d1
                  moveq    #0,d3
                  lea      cx_clears,a4
                  cmpi.w   #-2,d4
                  bne.s    cx_clr_go
                  add.w    #10,d6                 ;one word wide
cx_clr_go:        move.w   0(a4,d6.w),d6
                  jmp      0(a4,d6.w)

cx_back:          movem.l  (sp)+,d0-d5/a0/a2
cx_no:            andi.b   #$fb,ccr               ;Z clear
                  rts

; The loops. \1 operation: 0 replace, 1 or, 2 and not, 3 exclusive or
;            \2 planes: 0 one, 1 two at once, 2 four at once, 3 one out of two, 4 one out of four
;            \3 0 to the right by d3, 1 to the left
;   a0 source   a1 screen   a2/a3 from the end of a line to the next   d2/d7 first and last mask   d4 words between - 1   d5 lines - 1
; CXW: a word from register \4 to the screen with one instruction
CXW               MACRO
                  IFEQ     \1
                  move.w   \3,\4
                  ENDC
                  IFEQ     \1-1
                  or.w     \3,\4
                  ENDC
                  IFEQ     \1-2
                  and.w    \3,\4
                  ENDC
                  IFEQ     \1-3
                  eor.w    \3,\4
                  ENDC
                  ENDM
; CXOUT: a whole word: \1 operation \2 planes \3 register
CXOUT             MACRO
                  IFEQ     \1-2
                  not.w    \3
                  ENDC
                  CXALL    \1,\2,\3
                  ENDM
CXALL             MACRO                           ;to all planes in question, and on to the next word
                  IFLT     \2-3
                  REPT     1<<\2
                  CXW      \1,\2,\3,(a1)+
                  ENDR
                  ELSE
                  CXW      \1,\2,\3,(a1)
                  addq.l   #(\2-2)*4,a1
                  ENDC
                  ENDM
; CXOUTM: the same with a mask in register \4
CXOUTM            MACRO
                  IFEQ     \1
                  not.w    \3
                  and.w    \4,\3
                  IFLT     \2-3
                  REPT     1<<\2
                  or.w     \4,(a1)
                  eor.w    \3,(a1)+
                  ENDR
                  ELSE
                  or.w     \4,(a1)
                  eor.w    \3,(a1)
                  addq.l   #(\2-2)*4,a1
                  ENDC
                  ELSE
                  and.w    \4,\3
                  IFEQ     \1-2
                  not.w    \3
                  ENDC
                  CXALL    \1,\2,\3
                  ENDC
                  ENDM
CXSHIFT           MACRO                           ;\1 direction \2 register: the word is in its low half then
                  IFEQ     \1
                  lsr.l    d3,\2
                  ELSE
                  lsl.l    d3,\2
                  swap     \2
                  ENDC
                  ENDM

CXK               MACRO
cxk_\1\2\3:       move.l   (a0)+,d0
                  move.l   d0,d1
                  CXSHIFT  \3,d1
                  CXOUTM   \1,\2,d1,d2
                  move.w   d4,d6
                  bmi.s    cxl_\1\2\3
cxm_\1\2\3:       swap     d0
                  move.w   (a0)+,d0
                  move.l   d0,d1
                  CXSHIFT  \3,d1
                  CXOUT    \1,\2,d1
                  dbra     d6,cxm_\1\2\3
cxl_\1\2\3:       swap     d0
                  jmp      (a5)
cxr_\1\2\3:       move.w   (a0)+,d0
                  CXSHIFT  \3,d0
                  CXOUTM   \1,\2,d0,d7
                  adda.w   a2,a0
                  adda.w   a3,a1
                  dbra     d5,cxk_\1\2\3
                  rts
                  ENDM

CX1               MACRO                           ;one word wide on the screen
cx1_\1\2\3:
                  IFEQ     \3
                  move.l   (a0),d0
                  lsr.l    d3,d0
                  ELSE
                  move.w   (a0),d0
                  lsl.w    d3,d0
                  ENDC
                  CXOUTM   \1,\2,d0,d2
                  adda.w   a2,a0
                  adda.w   a3,a1
                  dbra     d5,cx1_\1\2\3
                  rts
                  ENDM

; 32 pixels wide, on three words: \1 operation   \2 0, 1, 2 for one, two, four planes at once   \3 direction
CX3ALL            MACRO                           ;\1 operation   \2 planes   \3 register
                  REPT     1<<\2
                  CXW      \1,\2,\3,(a1)+
                  ENDR
                  ENDM
CX3EDGE           MACRO                           ;replace: \1 what stays   \2 planes   \3 register
                  REPT     1<<\2
                  and.w    \1,(a1)
                  or.w     \3,(a1)+
                  ENDR
                  ENDM
CX3               MACRO
cx3_\1\2\3:       move.l   (a0)+,d0
                  IFEQ     \3
                  ror.l    d3,d0
                  ELSE
                  rol.l    d3,d0
                  swap     d0
                  ENDC
                  move.l   d0,d1
                  and.l    d6,d0
                  eor.l    d0,d1
                  IFEQ     \1-2
                  not.l    d0
                  not.l    d1
                  ENDC
                  swap     d0
                  IFEQ     \1
                  CX3EDGE  d2,\2,d0
                  ELSE
                  CX3ALL   \1,\2,d0
                  ENDC
                  swap     d0
                  CX3ALL   \1,\2,d0
                  swap     d1
                  IFEQ     \1
                  CX3EDGE  d7,\2,d1
                  ELSE
                  CX3ALL   \1,\2,d1
                  ENDC
                  adda.w   a2,a0
                  adda.w   a3,a1
                  dbra     d5,cx3_\1\2\3
                  rts
                  ENDM

CXC               MACRO                           ;white: d0/d1 what stays of the first and last word, d3 0
cxc_\1:           CXALL    2,\1,d0
                  move.w   d4,d6
                  bmi.s    cxcl_\1
cxcm_\1:          CXALL    0,\1,d3
                  dbra     d6,cxcm_\1
cxcl_\1:          CXALL    2,\1,d1
                  adda.w   a3,a1
                  dbra     d5,cxc_\1
                  rts
cxo_\1:           CXALL    2,\1,d0
                  adda.w   a3,a1
                  dbra     d5,cxo_\1
                  rts
                  ENDM

CXE               MACRO                           ;table entry: loop, and where the last word of a line goes on
                  dc.w     cxk_\1\2\3-cx_kernels,cxr_\1\2\3-cx_kernels
                  ENDM
CX1E              MACRO
                  dc.w     cx1_\1\2\3-cx_kernels,0
                  ENDM

CX_OP             EQU      40                     ;five kinds of planes, two directions, four bytes
cx_kernels:
                  CXE      0,0,0
                  CXE      0,0,1
                  CXE      0,1,0
                  CXE      0,1,1
                  CXE      0,2,0
                  CXE      0,2,1
                  CXE      0,3,0
                  CXE      0,3,1
                  CXE      0,4,0
                  CXE      0,4,1
                  CXE      1,0,0
                  CXE      1,0,1
                  CXE      1,1,0
                  CXE      1,1,1
                  CXE      1,2,0
                  CXE      1,2,1
                  CXE      1,3,0
                  CXE      1,3,1
                  CXE      1,4,0
                  CXE      1,4,1
                  CXE      2,0,0
                  CXE      2,0,1
                  CXE      2,1,0
                  CXE      2,1,1
                  CXE      2,2,0
                  CXE      2,2,1
                  CXE      2,3,0
                  CXE      2,3,1
                  CXE      2,4,0
                  CXE      2,4,1
                  CXE      3,0,0
                  CXE      3,0,1
                  CXE      3,1,0
                  CXE      3,1,1
                  CXE      3,2,0
                  CXE      3,2,1
                  CXE      3,3,0
                  CXE      3,3,1
                  CXE      3,4,0
                  CXE      3,4,1
cx1_kernels:
                  CX1E     0,0,0
                  CX1E     0,0,1
                  CX1E     0,1,0
                  CX1E     0,1,1
                  CX1E     0,2,0
                  CX1E     0,2,1
                  CX1E     0,3,0
                  CX1E     0,3,1
                  CX1E     0,4,0
                  CX1E     0,4,1
                  CX1E     1,0,0
                  CX1E     1,0,1
                  CX1E     1,1,0
                  CX1E     1,1,1
                  CX1E     1,2,0
                  CX1E     1,2,1
                  CX1E     1,3,0
                  CX1E     1,3,1
                  CX1E     1,4,0
                  CX1E     1,4,1
                  CX1E     2,0,0
                  CX1E     2,0,1
                  CX1E     2,1,0
                  CX1E     2,1,1
                  CX1E     2,2,0
                  CX1E     2,2,1
                  CX1E     2,3,0
                  CX1E     2,3,1
                  CX1E     2,4,0
                  CX1E     2,4,1
                  CX1E     3,0,0
                  CX1E     3,0,1
                  CX1E     3,1,0
                  CX1E     3,1,1
                  CX1E     3,2,0
                  CX1E     3,2,1
                  CX1E     3,3,0
                  CX1E     3,3,1
                  CX1E     3,4,0
                  CX1E     3,4,1
cx_clears:        dc.w     cxc_0-cx_clears,cxc_1-cx_clears,cxc_2-cx_clears,cxc_3-cx_clears,cxc_4-cx_clears
                  dc.w     cxo_0-cx_clears,cxo_1-cx_clears,cxo_2-cx_clears,cxo_3-cx_clears,cxo_4-cx_clears
                  CXK      0,0,0
                  CXK      0,0,1
                  CXK      0,1,0
                  CXK      0,1,1
                  CXK      0,2,0
                  CXK      0,2,1
                  CXK      0,3,0
                  CXK      0,3,1
                  CXK      0,4,0
                  CXK      0,4,1
                  CXK      1,0,0
                  CXK      1,0,1
                  CXK      1,1,0
                  CXK      1,1,1
                  CXK      1,2,0
                  CXK      1,2,1
                  CXK      1,3,0
                  CXK      1,3,1
                  CXK      1,4,0
                  CXK      1,4,1
                  CXK      2,0,0
                  CXK      2,0,1
                  CXK      2,1,0
                  CXK      2,1,1
                  CXK      2,2,0
                  CXK      2,2,1
                  CXK      2,3,0
                  CXK      2,3,1
                  CXK      2,4,0
                  CXK      2,4,1
                  CXK      3,0,0
                  CXK      3,0,1
                  CXK      3,1,0
                  CXK      3,1,1
                  CXK      3,2,0
                  CXK      3,2,1
                  CXK      3,3,0
                  CXK      3,3,1
                  CXK      3,4,0
                  CXK      3,4,1
                  CX1      0,0,0
                  CX1      0,0,1
                  CX1      0,1,0
                  CX1      0,1,1
                  CX1      0,2,0
                  CX1      0,2,1
                  CX1      0,3,0
                  CX1      0,3,1
                  CX1      0,4,0
                  CX1      0,4,1
                  CX1      1,0,0
                  CX1      1,0,1
                  CX1      1,1,0
                  CX1      1,1,1
                  CX1      1,2,0
                  CX1      1,2,1
                  CX1      1,3,0
                  CX1      1,3,1
                  CX1      1,4,0
                  CX1      1,4,1
                  CX1      2,0,0
                  CX1      2,0,1
                  CX1      2,1,0
                  CX1      2,1,1
                  CX1      2,2,0
                  CX1      2,2,1
                  CX1      2,3,0
                  CX1      2,3,1
                  CX1      2,4,0
                  CX1      2,4,1
                  CX1      3,0,0
                  CX1      3,0,1
                  CX1      3,1,0
                  CX1      3,1,1
                  CX1      3,2,0
                  CX1      3,2,1
                  CX1      3,3,0
                  CX1      3,3,1
                  CX1      3,4,0
                  CX1      3,4,1
                  CXC      0
                  CXC      1
                  CXC      2
                  CXC      3
                  CXC      4
cx3_kernels:
                  dc.w     cx3_000-cx3_kernels
                  dc.w     cx3_001-cx3_kernels
                  dc.w     cx3_010-cx3_kernels
                  dc.w     cx3_011-cx3_kernels
                  dc.w     cx3_020-cx3_kernels
                  dc.w     cx3_021-cx3_kernels
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     cx3_100-cx3_kernels
                  dc.w     cx3_101-cx3_kernels
                  dc.w     cx3_110-cx3_kernels
                  dc.w     cx3_111-cx3_kernels
                  dc.w     cx3_120-cx3_kernels
                  dc.w     cx3_121-cx3_kernels
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     cx3_200-cx3_kernels
                  dc.w     cx3_201-cx3_kernels
                  dc.w     cx3_210-cx3_kernels
                  dc.w     cx3_211-cx3_kernels
                  dc.w     cx3_220-cx3_kernels
                  dc.w     cx3_221-cx3_kernels
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     cx3_300-cx3_kernels
                  dc.w     cx3_301-cx3_kernels
                  dc.w     cx3_310-cx3_kernels
                  dc.w     cx3_311-cx3_kernels
                  dc.w     cx3_320-cx3_kernels
                  dc.w     cx3_321-cx3_kernels
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  dc.w     0
                  CX3      0,0,0
                  CX3      0,0,1
                  CX3      0,1,0
                  CX3      0,1,1
                  CX3      0,2,0
                  CX3      0,2,1
                  CX3      1,0,0
                  CX3      1,0,1
                  CX3      1,1,0
                  CX3      1,1,1
                  CX3      1,2,0
                  CX3      1,2,1
                  CX3      2,0,0
                  CX3      2,0,1
                  CX3      2,1,0
                  CX3      2,1,1
                  CX3      2,2,0
                  CX3      2,2,1
                  CX3      3,0,0
                  CX3      3,0,1
                  CX3      3,1,0
                  CX3      3,1,1
                  CX3      3,2,0
                  CX3      3,2,1

                  BSS
cx_icon:          ds.w     1                      ;0: 32 pixels wide, from the start of a source word to the middle of one on the screen
                  ds.w     1
                  TEXT
