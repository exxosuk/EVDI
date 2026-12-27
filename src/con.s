; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; con.s - text on the console, a string at a time. Part of EVDI. New code, 26 December 2026.
; TOS writes a string character by character: for each one it asks for a key, goes through the BIOS trap and saves the registers twice. Here GEMDOS's Cconws, Cconout and Fwrite to
; the console come first (trap #1), and all characters up to the end of a line are drawn in one go; everything else in a string (line feeds, escape sequences, the last column)
; goes to the same routines as before (vt52.s). Bconout to the console takes the short way too (trap #13).
; What must not change for a program:
;   - output that goes to a file or another device, and any case in which somebody else has taken one of the vectors that lead to the console: TOS does it, as before;
;   - whoever has taken trap #1 or #13 before us stays in front of us (con_hook goes to the end of their chain, right before TOS), so only what they leave to TOS is done here;
;   - Control-C and Control-S: as soon as a key is waiting TOS does the rest of the string, and looks at the key like always;
; The letters come out of glyphs_8x8 and glyphs_8x16 (textfast.s), as long as the console shows our own fonts; any other font is drawn byte by byte (cl_any).
;   - tabs: GEMDOS counts the characters of a line in a variable of its own. It is looked for at the start (con_setup) and used and written here too. Not found: trap #1 stays as it is.
;     Up to TOS 3 it writes spaces up to the next multiple of eight, TOS 4.0x leaves the tab to the console.
; con_setup sets con_colp (0: not to be used), con_run (where the running program's basepage stands).

CON_STACK         EQU      1536
CON_FOUND         EQU      200                    ;places con_setup looks at more than once

                  AL16
                  dc.b     0,0,0,0
                  dc.b     'XBRA','EVDI'
old_gemdos:       dc.l     0
new_gemdos:       move.l   a0,-(sp)
                  btst     #5,4(sp)               ;called from user mode?
                  bne.s    gd_super
                  move.l   usp,a0
gd_look:          cmpi.w   #9,(a0)                ;Cconws
                  beq.s    gd_string
                  cmpi.w   #2,(a0)                ;Cconout
                  beq      gd_char
                  cmpi.w   #$40,(a0)              ;Fwrite
                  beq      gd_write
                  cmpi.w   #$20,(a0)              ;Super
                  beq.s    gd_stack
gd_old:           movea.l  (sp)+,a0               ;(TOS's GEMDOS keeps all registers but d0)
                  move.l   old_gemdos(pc),-(sp)
                  rts
gd_super:         lea      10(sp),a0
                  tst.w    ($59e).w               ;68010 or later: longer exception frame
                  beq.s    gd_look
                  addq.l   #2,a0
                  bra.s    gd_look

; A fault of TOS 1.04 to 4.04: the AES starts in supervisor mode with a stack of 132 bytes among TOS's variables. A GEMDOS call and an interrupt need up to 148, and what
; is overwritten then is the resolution the desktop is to start in: it comes up in another one, or bombs again and again. It depends on when the timer's interrupt comes, so
; it can be one start in sixty or, with the same programs in the AUTO folder, one in three. The AES asks for that stack with Super(0) or Super(sp): this one call, known by
; the program behind it, gets one of ours.
gd_stack:         btst     #5,4(sp)               ;a0 its stack: $20, the new stack.L
                  bne.s    gd_old
                  move.l   a1,-(sp)
                  movea.l  8+2(sp),a1             ;what comes after the call: addq.w #6,sp  movea.l $2c(a5),a0  move.l a0,address
                  cmpi.l   #$5c4f206d,(a1)+
                  bne.s    gd_stack_no
                  cmpi.l   #$002c23c8,(a1)
                  bne.s    gd_stack_no
                  cmpa.l   ($432).w,a0            ;_membot: a stack in TOS's own memory
                  bcc.s    gd_stack_no
                  move.l   #aes_stack_top-6,2(a0) ;(the 6 is for the addq)
gd_stack_no:      movea.l  (sp)+,a1
                  bra.s    gd_old

gd_string:        movem.l  d1-d7/a1-a6,-(sp)
                  bsr      gd_check
                  bne.s    gd_slow
                  movea.l  2(a0),a4               ;a4 text
                  moveq    #-1,d7                 ;d7 negative: up to a zero
                  bsr      gd_text
                  movem.l  (sp)+,d1-d7/a1-a6
                  movea.l  (sp)+,a0
                  moveq    #0,d0
                  rte
gd_slow:          movem.l  (sp)+,d1-d7/a1-a6
                  bra.s    gd_old
gd_char:          tst.b    2(a0)                  ;(a word that is no character: every TOS makes something else of it)
                  bne.s    gd_old
                  movem.l  d1-d2/a1-a2,-(sp)
                  bsr      gd_check
                  bne.s    gd_char_slow
                  movea.l  con_colp,a1
                  moveq    #0,d1
                  move.b   3(a0),d1
                  cmpi.w   #32,d1
                  bcs.s    gd_char_ctl
                  addq.w   #1,(a1)
                  cmpi.l   #vt_con,(con_state).w
                  bne.s    gd_char_out
                  bsr      vt_quick
                  beq.s    gd_char_done
gd_char_out:      move.w   d1,-(sp)
                  move.w   #CON,-(sp)
                  bsr      new_conout
                  addq.l   #4,sp
gd_char_done:     movem.l  (sp)+,d1-d2/a1-a2
                  movea.l  (sp)+,a0
                  moveq    #0,d0
                  rte
gd_char_slow:     movem.l  (sp)+,d1-d2/a1-a2
                  bra      gd_old
gd_char_ctl:      cmpi.w   #9,d1
                  beq.s    gd_char_tab
                  cmpi.w   #13,d1
                  bne.s    gd_char_bs
                  clr.w    (a1)
                  bra.s    gd_char_out
gd_char_bs:       cmpi.w   #8,d1
                  bne.s    gd_char_out
                  subq.w   #1,(a1)
                  bra.s    gd_char_out
gd_char_tab:      movem.l  d3-d7/a3-a6,-(sp)
                  lea      3(a0),a4
                  moveq    #1,d7
                  bsr      gd_text
                  movem.l  (sp)+,d3-d7/a3-a6
                  bra.s    gd_char_done
gd_write:         tst.w    con_fwrite
                  beq      gd_old
                  cmpi.w   #1,2(a0)               ;to the standard output or CON:?
                  beq.s    gd_wr_check
                  cmpi.w   #-1,2(a0)
                  bne      gd_old
gd_wr_check:      movem.l  d1-d7/a1-a6,-(sp)
                  bsr.s    gd_check
                  bne      gd_slow
                  move.l   4(a0),d7
                  bmi      gd_slow
                  movea.l  8(a0),a4
                  move.l   d7,-(sp)
                  bsr      gd_text
                  move.l   (sp)+,d0
                  movem.l  (sp)+,d1-d7/a1-a6
                  movea.l  (sp)+,a0
                  rte

; Does the output go to the console, and is nobody in between?   Z set: yes.   a0 the function's number and arguments.   d0/a1-a2 changed
gd_check:         cmpi.l   #new_conout,($586).w   ;the BIOS's routine for the console
                  bne.s    gd_no
                  cmpi.l   #new_bios,($b4).w
                  bne.s    gd_no
                  move.l   ($51e+CON*4).w,d0      ;the routine that says whether a key is waiting
                  cmp.l    vstr_stat,d0
                  bne.s    gd_no
                  lea      con_stack,a1           ;a call from inside of one (an interrupt)? The stack is not free then
                  cmpa.l   sp,a1
                  bhi.s    gd_outside
                  lea      CON_STACK(a1),a1
                  cmpa.l   sp,a1
                  bcc.s    gd_no
gd_outside:       cmpi.w   #$40,(a0)
                  bne.s    gd_handle
                  tst.w    2(a0)
                  bmi.s    gd_key
gd_handle:        movea.l  con_run,a1
                  movea.l  (a1),a1
                  IFD      FALCON
                  tst.w    con_tos4
                  bne.s    gd_handle4
                  ENDC
                  cmpi.b   #-1,$31(a1)            ;p_uft[1]: where the standard output of this program goes
                  bne.s    gd_no
gd_key:           movea.w  vstr_iorec,a1
                  move.w   6(a1),d0
                  cmp.w    8(a1),d0               ;a key?
                  rts
gd_no:            moveq    #1,d0
                  rts
                  IFD      FALCON
gd_handle4:       movea.l  $3c(a1),a1             ;TOS 4.0x: a list of longs of its own for them. 5 is the console
                  cmpi.l   #5,4(a1)
                  beq.s    gd_key
                  bra.s    gd_no
                  ENDC

; a4 text   d7.l characters   On a stack of its own: a program that is in supervisor mode may have a small one, and TOS needs little of it
gd_text:          tst.l    d7
                  beq.s    gd_nothing
                  movea.l  sp,a1
                  lea      con_stack+CON_STACK,sp
                  move.l   a1,-(sp)
                  bsr.s    con_text
                  movea.l  (sp),sp
                  tst.w    d0
                  beq.s    gd_nothing
                  move.l   a4,-(sp)               ;a key: TOS has to look at it, and writes the rest. Not on con_stack: con_scroll uses that again while TOS writes
                  tst.l    d7
                  bpl.s    gd_rest
                  move.w   #9,-(sp)               ;Cconws( the rest )
                  trap     #1
                  addq.l   #6,sp
                  rts
gd_rest:          move.l   d7,-(sp)               ;Fwrite( CON:, the rest )
                  move.l   #$0040ffff,-(sp)
                  trap     #1
                  lea      12(sp),sp
gd_nothing:       rts

; con_text - a4 text   d7.l how many, at least one, or negative: up to a zero.   All registers but a7 are used
;   back: d0 0: all of it is there. 1: a key is waiting, a4/d7 say what is left
; The cursor is taken off the screen once and comes back once, not before and after every line feed; for that V_HID_CNT is one higher in here. con_drawn: 1 as long as nothing
; since the last letter has put it on again (cursor_on in vt52.s clears it).
con_text:         movea.l  con_colp,a3
                  move.w   (a3),d6                ;d6 GEMDOS's column
                  IFD      DEEP
                  clr.w    con_own
                  cmpi.l   #vt_con,con_vec        ;a console of the screen driver's own (true colour)? It does the cursor by itself too
                  beq.s    ct_ours
                  move.w   #1,con_own
                  bra.s    ct_first
ct_ours:
                  ENDC
                  moveq    #0,d0
                  btst     #CURSOR_STATE,(V_STAT_0).w
                  bne.s    ct_visible
                  moveq    #1,d0                  ;it is not there now: that is how a letter leaves it
ct_visible:       move.w   d0,con_drawn
                  jsr      cursor_off
                  bra.s    ct_first
ct_key:           movea.w  vstr_iorec,a1          ;a key now? TOS has to look at it
                  move.w   6(a1),d0
                  cmp.w    8(a1),d0
                  bne      ct_tos
ct_first:
                  IFND     DEEP
                  cmpi.l   #vt_con,(con_state).w  ;not in the middle of an escape sequence
                  ELSE
                  movea.l  con_vec,a1
                  cmpa.l   (con_state).w,a1
                  ENDC
                  bne      ct_one
                  move.w   (V_CEL_MX).w,d5
                  sub.w    (V_CUR_XY).w,d5        ;d5 free columns in front of the last one, which may lead to the next line
                  ble      ct_one
                  tst.l    d7
                  bmi.s    ct_fits
                  moveq    #0,d0
                  move.w   d5,d0
                  cmp.l    d0,d7
                  bcc.s    ct_fits
                  move.w   d7,d5
ct_fits:          movea.l  a4,a1
                  moveq    #32,d1
                  move.w   d5,d0
                  subq.w   #1,d0
ct_count:         cmp.b    (a1)+,d1
                  dbhi     d0,ct_count            ;up to the next control character
                  bls.s    ct_all
                  subq.l   #1,a1
ct_all:           suba.l   a4,a1
                  move.w   a1,d5                  ;d5 characters to draw
                  beq.s    ct_one
                  bsr      con_line
                  bne.s    ct_one                 ;(not in these colours)
                  move.w   #1,con_drawn
                  add.w    d5,d6
                  tst.w    con_signed
                  bne.s    ct_signed
ct_counted:       tst.l    d7
                  bmi      ct_key
                  ext.l    d5
                  sub.l    d5,d7
                  bne      ct_key
                  bra.s    ct_done
ct_one:           moveq    #0,d1
                  move.b   (a4)+,d1
                  bne.s    ct_some
                  tst.l    d7                     ;the end of the string? (Fwrite may have zeros in it)
                  bmi.s    ct_done
ct_some:          cmpi.w   #9,d1
                  beq      ct_tab
                  cmpi.w   #32,d1
                  bcs.s    ct_control
                  addq.w   #1,d6
                  tst.b    d1
                  bpl.s    ct_letter
                  sub.w    con_signed,d6
ct_letter:
                  move.w   #1,con_drawn
ct_draw:          bsr      ct_out
                  tst.l    d7
                  bmi      ct_key
                  subq.l   #1,d7
                  bne      ct_key
ct_done:          move.w   d6,(a3)
                  bsr.s    ct_cursor
                  moveq    #0,d0
                  rts
ct_tos:           move.w   d6,(a3)
                  bsr.s    ct_cursor
                  moveq    #1,d0
                  rts
ct_cursor:
                  IFD      DEEP
                  tst.w    con_own
                  bne.s    ct_waits
                  ENDC
                  tst.w    con_drawn              ;after a letter the cursor waits for the next time it blinks, as in vt_rawcon
                  bne.s    ct_wait
                  jmp      cursor_on
ct_wait:          tst.w    (V_HID_CNT).w
                  beq.s    ct_waits
                  subq.w   #1,(V_HID_CNT).w
ct_waits:         rts
ct_signed:        movea.l  a4,a1                  ;TOS 1.02 and 4.0x do not count the characters from 128 on in a string
                  move.w   d5,d0
                  subq.w   #1,d0
ct_sign_loop:     tst.b    -(a1)
                  bpl.s    ct_sign_next
                  subq.w   #1,d6
ct_sign_next:     dbra     d0,ct_sign_loop
                  bra      ct_counted
ct_control:       cmpi.w   #13,d1
                  bne.s    ct_not_cr
                  moveq    #0,d6
                  bra.s    ct_draw
ct_not_cr:        cmpi.w   #8,d1
                  bne.s    ct_draw
                  subq.w   #1,d6
                  bra.s    ct_draw
ct_tab:
                  IFD      FALCON
                  tst.w    con_tos4               ;TOS 4.0x counts the same, but gives the tab itself to the console
                  beq.s    ct_tab_spaces
                  andi.w   #$fff8,d6
                  addq.w   #8,d6
                  bra.s    ct_draw
ct_tab_spaces:
                  ENDC
                  move.w   #1,con_drawn
                  moveq    #32,d1
                  bsr.s    ct_out
                  addq.w   #1,d6
                  moveq    #7,d0
                  and.w    d6,d0
                  bne.s    ct_tab
                  tst.l    d7
                  bmi      ct_key
                  subq.l   #1,d7
                  bne      ct_key
                  bra      ct_done
ct_out:           move.w   d1,-(sp)               ;one character like Bconout
                  move.w   #CON,-(sp)
                  bsr      new_conout
                  addq.l   #4,sp
                  IFD      DEEP
                  tst.w    con_own
                  bne.s    ct_out_done
                  ENDC
                  tst.w    (V_HID_CNT).w          ;ESC e puts the cursor on whatever the count is: off again
                  bne.s    ct_out_done
                  jmp      cursor_off
ct_out_done:      rts

; con_line - d5 printable characters at a4, from the cursor on, none of them in the last column.   Z set: done, a4 behind them. Z clear: not in these colours, nothing changed
; Keeps d5-d7/a3
con_line:
                  IFD      DEEP
                  tst.w    con_own
                  bne      cl_own
                  ENDC
                  move.w   (PLANES).w,d2
                  cmpi.w   #8,d2
                  bhi      cl_no
                  moveq    #0,d3
                  bset     d2,d3
                  subq.w   #1,d3                  ;d3 all planes
                  move.w   (V_COL_FG).w,d0
                  move.w   (V_COL_BG).w,d1
                  btst     #CURSOR_INVERSE,(V_STAT_0).w
                  beq.s    cl_colours
                  exg      d0,d1
cl_colours:       and.w    d3,d0
                  and.w    d3,d1
                  moveq    #0,d4                  ;d4 -1: turned round
                  tst.w    d1
                  bne.s    cl_reverse
                  cmp.w    d3,d0
                  bne      cl_no
                  bra.s    cl_go
cl_reverse:       cmp.w    d3,d1
                  bne      cl_no
                  tst.w    d0
                  bne      cl_no
                  moveq    #-1,d4
cl_go:            move.b   #4,(V_CUR_CT).w        ;as vt_rawcon does: the cursor stays away for a while
                  bclr     #CURSOR_STATE,(V_STAT_0).w
                  movem.l  d5-d7/a3,-(sp)
                  movea.l  (V_CUR_AD).w,a1        ;a1 where the first one goes
                  movea.l  (V_FNT_AD).w,a5        ;a5 font
                  movea.w  (BYTES_LIN).w,a3
                  move.w   (V_CEL_HT).w,d3
                  subq.w   #1,d3                  ;d3 lines of a character - 1
                  move.w   (V_CUR_XY).w,d1
                  move.w   d1,d0
                  add.w    d5,d0
                  move.w   d0,(V_CUR_XY).w
                  moveq    #1,d7                  ;the cursor's address behind them:  even columns times planes, and the odd one
                  and.w    d0,d7
                  eor.w    d7,d0
                  mulu     d2,d0
                  add.w    d7,d0
                  moveq    #1,d7
                  and.w    d1,d7                  ;d7 1: from an odd column on
                  eor.w    d7,d1
                  mulu     d2,d1
                  add.w    d7,d1
                  sub.w    d1,d0
                  ext.l    d0
                  add.l    d0,(V_CUR_AD).w
                  moveq    #3,d6                  ;d6 1 << d6 lines in a letter of the table
                  lea      glyphs_8x8,a0          ;one of our own fonts? They are there letter by letter too
                  cmpa.l   #dat_table_09pt,a5
                  beq.s    cl_ours
                  moveq    #4,d6
                  lea      glyphs_8x16,a0
                  cmpa.l   #dat_table_10pt,a5
                  bne      cl_any
cl_ours:          moveq    #1,d0
                  lsl.w    d6,d0
                  subq.w   #1,d0
                  cmp.w    d3,d0
                  bne      cl_any
                  movea.l  a0,a5
                  tst.w    cpu020
                  bne      cl_030
                  tst.w    d4
                  bne      cl_any_ours
                  bsr      cl_screen              ;an ST's screen?
                  bne      cl_any_ours
                  add.w    d2,d2                  ;from an even column to the next: 1; from an odd one: 2 * planes - 1
                  subq.w   #1,d2
                  tst.w    d7
                  bne.s    cl_odd
                  swap     d2
                  move.w   #1,d2
                  bra.s    cl_steps
cl_odd:           swap     d2
                  move.w   #1,d2
                  swap     d2
cl_steps:         subq.w   #1,d5
                  jmp      (a0)
cl_no:            moveq    #1,d0
                  rts
; d2 planes   d3 lines of a letter - 1   a3 bytes in a line of the screen   back: Z set: a0 the routine for it
cl_screen:        lea      cl_kinds(pc),a0
cl_kind:          movem.w  (a0)+,d0-d1
                  tst.w    d0
                  beq.s    cl_kind_none
                  cmp.w    d2,d0
                  bne.s    cl_kind_next
                  cmp.w    d3,d1
                  bne.s    cl_kind_next
                  move.w   a3,d0
                  cmp.w    (a0),d0
                  bne.s    cl_kind_next
                  movea.w  2(a0),a0
                  adda.l   #cl_kinds,a0
                  cmp.w    d0,d0
                  rts
cl_kind_next:     addq.l   #4,a0
                  bra.s    cl_kind
cl_kind_none:     moveq    #1,d0
                  rts
cl_kinds:         dc.w     2,7,160,cl_med-cl_kinds
                  dc.w     4,7,160,cl_low-cl_kinds
                  dc.w     1,15,80,cl_high-cl_kinds
                  dc.w     1,7,80,cl_high8-cl_kinds
                  dc.w     0

; any planes, lines, colours, fonts: character by character, line by line, plane by plane.   d6 0: the font's own image, else one of our tables
cl_any:           moveq    #0,d6
cl_any_ours:      subq.w   #1,d5
cl_any_char:      moveq    #0,d0
                  move.b   (a4)+,d0
                  lsl.w    d6,d0
                  lea      0(a5,d0.w),a2
                  movea.l  a1,a0
                  move.w   d3,d1
cl_any_line:      move.b   (a2)+,d0
                  eor.b    d4,d0
                  move.l   a0,-(sp)
                  move.w   d2,-(sp)
cl_any_plane:     move.b   d0,(a0)
                  addq.l   #2,a0
                  subq.w   #1,d2
                  bne.s    cl_any_plane
                  move.w   (sp)+,d2
                  movea.l  (sp)+,a0
                  tst.w    d6
                  bne.s    cl_any_next
                  lea      255(a2),a2
cl_any_next:      adda.w   a3,a0
                  dbra     d1,cl_any_line
                  addq.l   #1,a1                  ;an even column: the next byte. An odd one: the next word of the first plane
                  eori.w   #1,d7
                  bne.s    cl_any_step
                  adda.w   d2,a1
                  adda.w   d2,a1
                  subq.l   #2,a1
cl_any_step:      dbra     d5,cl_any_char
cl_done:          movem.l  (sp)+,d5-d7/a3
                  cmp.w    d0,d0                  ;Z set
                  rts

; a 68000 and an ST's screen: d5 letters - 1   a4 text   a5 table   a1 screen   d2 steps to the next column   \1 name   \2 planes   \3 lines   \4 bytes in a line of the screen
CLST              MACRO
\1:               moveq    #0,d0
                  move.b   (a4)+,d0
                  IFEQ     \3-8
                  lsl.w    #3,d0
                  ELSE
                  lsl.w    #4,d0
                  ENDC
                  lea      0(a5,d0.w),a2
CL_K              SET      0
                  REPT     \3
                  IFEQ     \2-1
                  move.b   (a2)+,CL_K*\4(a1)
                  ELSE
                  move.b   (a2)+,d0
                  move.b   d0,CL_K*\4(a1)
                  move.b   d0,CL_K*\4+2(a1)
                  IFEQ     \2-4
                  move.b   d0,CL_K*\4+4(a1)
                  move.b   d0,CL_K*\4+6(a1)
                  ENDC
                  ENDC
CL_K              SET      CL_K+1
                  ENDR
                  adda.w   d2,a1
                  swap     d2
                  dbra     d5,\1
                  bra      cl_done
                  ENDM
                  CLST     cl_med,2,8,160
                  CLST     cl_low,4,8,160
                  CLST     cl_high,1,16,80
                  CLST     cl_high8,1,8,80

                  mc68020
; a 68030: two characters at a time, in words of the screen
cl_030:           tst.w    d7                     ;from an odd column on: one by itself
                  beq.s    cl3_even
                  bsr.s    cl3_one
                  lea      -1(a1,d2.w*2),a1
                  subq.w   #1,d5
                  beq      cl_done
cl3_even:         subq.w   #2,d5
                  bmi.s    cl3_last
                  move.w   cl3_loops(pc,d2.w*2),d0
                  beq.s    cl3_singles
                  jsr      cl3_loops(pc,d0.w)
cl3_last:         addq.w   #1,d5                  ;one left over?
                  bne      cl_done
                  bsr.s    cl3_one
                  bra      cl_done
cl3_singles:      bsr.s    cl3_one                ;(so many planes, no loop for them)
                  addq.l   #1,a1
                  bsr.s    cl3_one
                  lea      -1(a1,d2.w*2),a1
                  subq.w   #2,d5
                  bpl.s    cl3_singles
                  bra.s    cl3_last
cl3_loops:        dc.w     0,cl3_1-cl3_loops,cl3_2-cl3_loops,0,cl3_4-cl3_loops,0,0,0,cl3_8-cl3_loops

cl3_one:          moveq    #0,d0                  ;one character at a1. d0-d1/d7/a0/a2 changed
                  move.b   (a4)+,d0
                  lsl.w    d6,d0
                  lea      0(a5,d0.w),a2
                  movea.l  a1,a0
                  move.w   d3,d1
cl3_one_line:     move.b   (a2)+,d0
                  eor.b    d4,d0
                  move.w   d2,d7
cl3_one_plane:    move.b   d0,-2(a0,d7.w*2)
                  subq.w   #1,d7
                  bne.s    cl3_one_plane
                  adda.w   a3,a0
                  dbra     d1,cl3_one_line
                  rts

; \1 name   \2 planes
CL3               MACRO
                  CNOP     0,16
\1:               moveq    #0,d0
                  move.b   (a4)+,d0
                  moveq    #0,d1
                  move.b   (a4)+,d1
                  lsl.w    d6,d0
                  lsl.w    d6,d1
                  lea      0(a5,d0.w),a2
                  lea      0(a5,d1.w),a6
                  movea.l  a1,a0
                  move.w   d3,d1
\1_line:          move.b   (a2)+,d0
                  lsl.w    #8,d0
                  move.b   (a6)+,d0
                  eor.w    d4,d0
                  IFEQ     \2-1
                  move.w   d0,(a0)
                  ELSE
                  move.w   d0,d7
                  swap     d0
                  move.w   d7,d0
                  move.l   d0,(a0)
                  IFGT     \2-2
                  move.l   d0,4(a0)
                  ENDC
                  IFGT     \2-4
                  move.l   d0,8(a0)
                  move.l   d0,12(a0)
                  ENDC
                  ENDC
                  adda.l   a3,a0
                  dbra     d1,\1_line
                  lea      \2*2(a1),a1
                  subq.w   #2,d5
                  bpl.s    \1
                  rts
                  ENDM
                  CL3      cl3_1,1
                  CL3      cl3_2,2
                  CL3      cl3_4,4
                  CL3      cl3_8,8
                  mc68000

                  IFD      DEEP
                  IFND     FALCON
cl_own:           moveq    #1,d0
                  rts
                  ELSE
; true colour: four lines of a letter at a time from the lowest one up, four points out of a list for the two colours, as in true030.s
cl_own:           movea.l  con_vec,a2
                  cmpi.l   #'CFBG',-6(a2)         ;(mfa32k.s says where they are)
                  bne      cl_no
                  adda.w   -2(a2),a2
                  move.l   (a2),d4                ;d4 colour | background
                  btst     #CURSOR_INVERSE,(V_STAT_0).w
                  beq.s    clt_colours
                  swap     d4
clt_colours:      movea.l  (V_FNT_AD).w,a5
                  moveq    #8,d2
                  lea      glyphs_8x8,a0
                  cmpa.l   #dat_table_09pt,a5
                  beq.s    clt_ours
                  moveq    #16,d2
                  lea      glyphs_8x16,a0
                  cmpa.l   #dat_table_10pt,a5
                  bne      cl_no
clt_ours:         cmp.w    (V_CEL_HT).w,d2        ;d2 lines of a letter
                  bne      cl_no
                  move.b   #2,(V_CUR_CT).w        ;as the driver does it
                  bclr     #CURSOR_STATE,(V_STAT_0).w
                  movem.l  d5-d7/a3,-(sp)
                  lea      cl_fours,a2            ;a2 the list
                  cmp.l    -16(a2),d4
                  beq.s    clt_list
                  bsr      clt_fours
clt_list:         movea.l  (V_CUR_AD).w,a1
                  add.w    d5,(V_CUR_XY).w
                  moveq    #0,d0
                  move.w   d5,d0
                  lsl.l    #4,d0
                  add.l    d0,(V_CUR_AD).w
                  move.w   d5,d7
                  subq.w   #1,d7                  ;d7 letters - 1
                  move.w   d4,d6
                  swap     d6
                  move.w   d4,d6                  ;d6 two points of the background
                  moveq    #0,d1
                  move.w   (BYTES_LIN).w,d1
                  move.w   d2,d5
                  mulu.w   d1,d5                  ;d5 bytes of all its lines
                  adda.l   d5,a1
                  suba.l   d1,a1
                  lea      16(a1),a1              ;a1 right end of the lowest line
                  moveq    #16,d0
                  add.l    d0,d5                  ;d5 to the next letter
                  sub.l    d0,d1
                  movea.l  d1,a3                  ;a3 from the left end of a line back to the right end of the one above it
                  adda.w   d2,a0
                  move.l   #$0f0f0f0f,d3
                  cmpi.w   #8,d2
                  bne      clt_16
; \1 name   \2 lines
CLT               MACRO
                  CNOP     0,16
\1:               moveq    #0,d0
                  move.b   (a4)+,d0
                  IFNE     \2-8
                  add.w    d0,d0
                  ENDC
                  lea      0(a0,d0.w*8),a5
                  moveq    #0,d0
                  moveq    #\2/4-1,d4
\1_long:          move.l   -(a5),d2               ;four lines, the lowest one in the lowest byte
                  beq.s    \1_blank
                  move.l   d2,d1
                  lsr.l    #4,d1
                  and.l    d3,d1                  ;d1 the left halves
                  and.l    d3,d2                  ;d2 the right halves
                  REPT     3
                  move.b   d2,d0
                  move.l   4(a2,d0.w*8),-(a1)
                  move.l   0(a2,d0.w*8),-(a1)
                  move.b   d1,d0
                  lsr.l    #8,d2
                  move.l   4(a2,d0.w*8),-(a1)
                  lsr.l    #8,d1
                  move.l   0(a2,d0.w*8),-(a1)
                  suba.l   a3,a1
                  ENDR
                  move.l   4(a2,d2.w*8),-(a1)
                  move.l   0(a2,d2.w*8),-(a1)
                  move.l   4(a2,d1.w*8),-(a1)
                  move.l   0(a2,d1.w*8),-(a1)
                  suba.l   a3,a1
                  dbra     d4,\1_long
                  adda.l   d5,a1
                  dbra     d7,\1
                  bra      cl_done
\1_blank:
                  REPT     4
                  move.l   d6,-(a1)
                  move.l   d6,-(a1)
                  move.l   d6,-(a1)
                  move.l   d6,-(a1)
                  suba.l   a3,a1
                  ENDR
                  dbra     d4,\1_long
                  adda.l   d5,a1
                  dbra     d7,\1
                  bra      cl_done
                  ENDM
                  mc68020
                  CLT      clt_8,8
                  CLT      clt_16,16
                  mc68000
; the four points for each of the 16 patterns of four bits:   d4 colour | background   a2 the list     d0-d1/d3/d6 changed
clt_fours:        move.l   d4,-16(a2)
                  movem.l  d2/a0,-(sp)
                  movea.l  a2,a0
                  move.l   d4,d3
                  swap     d3                     ;d3 colour
                  moveq    #0,d0
clt_f_loop:       move.w   d0,d6
                  ror.w    #4,d6
                  moveq    #3,d1
clt_f_point:      move.w   d4,(a0)
                  add.w    d6,d6
                  bcc.s    clt_f_next
                  move.w   d3,(a0)
clt_f_next:       addq.l   #2,a0
                  dbra     d1,clt_f_point
                  addq.w   #1,d0
                  cmpi.w   #16,d0
                  bne.s    clt_f_loop
                  movem.l  (sp)+,d2/a0
                  rts
                  ENDC
                  ENDC

; vt_quick - one printable character in black on white, in one of our own fonts, not in the last column. From vt_rawcon (vt52.s).
;   d1 character     Z set: done, d0-d2/a0-a2 used. Z clear: not for this, d1 is still there
; What it depends on is compared with what it was last time (the numbers are put into the instructions by vq_look), and only looked at anew when something is different.
vt_quick:         dc.w     $0cb8                  ;cmpi.l #lines of a letter|last column,(V_CEL_HT).w
vq_size:          dc.l     -1
                  dc.w     V_CEL_HT
                  bne.s    vq_look
                  dc.w     $0cb8                  ;cmpi.l #background|colour,(V_COL_BG).w
vq_colours:       dc.l     -1
                  dc.w     V_COL_BG
                  bne.s    vq_look
                  dc.w     $0cb8                  ;cmpi.l #font,(V_FNT_AD).w
vq_font:          dc.l     -1
                  dc.w     V_FNT_AD
                  bne.s    vq_look
                  dc.w     $0cb8                  ;cmpi.l #bytes in a line|planes,(BYTES_LIN).w
vq_screen:        dc.l     -1
                  dc.w     BYTES_LIN
                  bne.s    vq_look
vq_known:         btst     #CURSOR_INVERSE,(V_STAT_0).w
                  bne.s    vq_no
                  move.w   (V_CUR_XY).w,d0
                  cmp.w    (V_CEL_MX).w,d0
                  bge.s    vq_no
                  move.b   #4,(V_CUR_CT).w        ;the cursor stays away for a while
                  bclr     #CURSOR_STATE,(V_STAT_0).w
                  movea.l  (V_CUR_AD).w,a1
                  dc.w     $4ef9                  ;jmp to one of the vq_... below, or to vq_no
vq_draw:          dc.l     vq_no
vq_no:            moveq    #1,d2
                  rts
vq_look:          bsr      vq_set
                  bra.s    vq_known

; the letter is there: the cursor to the next column.   d0 the column it was in   \1 planes   \2 0: back to who called vt_quick, 1: the end of the BIOS call
VQOUT             MACRO
                  IFEQ     \1
                  cmp.w    d0,d0                  ;Z set
                  rts
                  ELSE
                  moveq    #1,d0
                  rte
                  ENDC
                  ENDM
VQEND             MACRO
                  addq.w   #1,(V_CUR_XY).w
                  IFNE     \1-1
                  lsr.w    #1,d0
                  bcc.s    .even\@
                  IFLE     \1-4
                  addq.l   #\1*2-1,(V_CUR_AD).w
                  ELSE
                  addi.l   #\1*2-1,(V_CUR_AD).w
                  ENDC
                  VQOUT    \2
.even\@:          
                  ENDC
                  addq.l   #1,(V_CUR_AD).w        ;(one plane: every column is a byte further on)
                  VQOUT    \2
                  ENDM
; a 68000 and an ST's screen:   \1 name   \2 planes   \3 lines (8 or 16)   \4 bytes in a line   \5 as \2 above
VQ68              MACRO
                  IFEQ     \3-8
\1:               lea      glyphs_8x8,a2
                  lsl.w    #3,d1
                  ELSE
\1:               lea      glyphs_8x16,a2
                  lsl.w    #4,d1
                  ENDC
                  adda.w   d1,a2
CL_K              SET      0
                  REPT     \3
                  IFEQ     \2-1
                  move.b   (a2)+,CL_K*\4(a1)
                  ELSE
                  move.b   (a2)+,d1
                  move.b   d1,CL_K*\4(a1)
                  move.b   d1,CL_K*\4+2(a1)
                  IFEQ     \2-4
                  move.b   d1,CL_K*\4+4(a1)
                  move.b   d1,CL_K*\4+6(a1)
                  ENDC
                  ENDC
CL_K              SET      CL_K+1
                  ENDR
                  VQEND    \2,\5
                  ENDM
                  VQ68     vq_med,2,8,160,0
                  VQ68     vq_low,4,8,160,0
                  VQ68     vq_high,1,16,80,0
                  VQ68     vq_high8,1,8,80,0
                  VQ68     bq_med,2,8,160,1
                  VQ68     bq_low,4,8,160,1
                  VQ68     bq_high,1,16,80,1
                  VQ68     bq_high8,1,8,80,1
; a 68030:   \1 name   \2 planes   \3 as \2 above. Lines of a letter as in V_CEL_HT
VQ30              MACRO
                  CNOP     0,16
\1:               move.w   (V_CEL_HT).w,d2
                  lea      glyphs_8x8,a2
                  lsl.w    #3,d1
                  cmpi.w   #8,d2
                  beq.s    \1_font
                  lea      glyphs_8x16,a2
                  add.w    d1,d1
\1_font:          adda.w   d1,a2
                  subq.w   #1,d2
                  movea.w  (BYTES_LIN).w,a0
\1_line:          move.b   (a2)+,d1
CL_K              SET      0
                  REPT     \2
                  move.b   d1,CL_K(a1)
CL_K              SET      CL_K+2
                  ENDR
                  adda.l   a0,a1
                  dbra     d2,\1_line
                  VQEND    \2,\3
                  ENDM
                  VQ30     vq3_1,1,0
                  VQ30     vq3_2,2,0
                  VQ30     vq3_4,4,0
                  VQ30     bq3_1,1,1
                  VQ30     bq3_2,2,1
                  VQ30     bq3_4,4,1
                  IFD      FALCON
                  VQ30     vq3_8,8,0
                  VQ30     bq3_8,8,1
                  ENDC

; is all as new_bios remembers it?   d1 is kept, d0/d2/a0-a2 changed
vq_check:         move.l   (V_CEL_HT).w,d0
                  cmp.l    bq_size(pc),d0
                  bne.s    vq_set
                  move.l   (V_COL_BG).w,d0
                  cmp.l    bq_colours(pc),d0
                  bne.s    vq_set
                  move.l   (V_FNT_AD).w,d0
                  cmp.l    bq_font(pc),d0
                  bne.s    vq_set
                  move.l   (BYTES_LIN).w,d0
                  cmp.l    bq_screen(pc),d0
                  bne.s    vq_set
                  move.b   (V_STAT_0).w,d0
                  cmp.b    bq_stat+1(pc),d0
                  bne.s    vq_set
                  rts
; what is there now into the instructions of vt_quick and new_bios, and the routines for it.   d1 is kept, d0/d2/a0-a2 changed
vq_set:           movem.l  d1/d3/a3,-(sp)
                  lea      vq_no(pc),a2           ;a2 the routine for vt_quick
                  lea      bi_letter(pc),a3       ;a3 and for new_bios
                  move.l   (V_CEL_HT).w,d0
                  move.l   d0,vq_size
                  move.l   d0,bq_size
                  move.w   d0,bq_last             ;(V_CEL_MX)
                  IFNE     V_CEL_MX-V_CEL_HT-2
                  FAIL     V_CEL_MX has to come right behind V_CEL_HT
                  ENDC
                  move.b   (V_STAT_0).w,d0
                  bclr     #CURSOR_STATE,d0
                  move.b   d0,bq_stat+1
                  move.l   (V_FNT_AD).w,d3
                  move.l   d3,vq_font
                  move.l   d3,bq_font
                  move.l   (BYTES_LIN).w,d0
                  move.l   d0,vq_screen
                  move.l   d0,bq_screen
                  move.l   (V_COL_BG).w,d0
                  move.l   d0,vq_colours
                  move.l   d0,bq_colours
                  IFNE     PLANES-BYTES_LIN-2
                  FAIL     PLANES has to come right behind BYTES_LIN
                  ENDC
                  move.w   (PLANES).w,d2
                  cmpi.w   #8,d2
                  bhi.s    vq_set_it
                  moveq    #0,d1
                  bset     d2,d1
                  subq.w   #1,d1                  ;d1 all planes
                  and.w    d1,d0
                  cmp.w    d1,d0                  ;black
                  bne.s    vq_set_it
                  swap     d0
                  and.w    d1,d0                  ;on white
                  bne.s    vq_set_it
                  move.w   (V_CEL_HT).w,d0
                  cmpi.l   #dat_table_09pt,d3
                  bne.s    vq_set_10pt
                  cmpi.w   #8,d0
                  beq.s    vq_set_cpu
                  bra.s    vq_set_it
vq_set_10pt:      cmpi.l   #dat_table_10pt,d3
                  bne.s    vq_set_it
                  cmpi.w   #16,d0
                  bne.s    vq_set_it
vq_set_cpu:       lea      vq_kinds(pc),a0
                  tst.w    cpu020
                  beq.s    vq_set_next
                  lea      vq_kinds3(pc),a0
vq_set_next:      movem.w  (a0)+,d1/d3/a1         ;planes, lines, bytes in a line
                  tst.w    d1
                  beq.s    vq_set_it
                  movea.l  (a0)+,a2
                  movea.l  (a0)+,a3
                  cmp.w    d1,d2
                  bne.s    vq_set_not
                  move.w   a1,d1
                  beq.s    vq_set_it              ;(any)
                  cmp.w    d3,d0
                  bne.s    vq_set_not
                  cmp.w    (BYTES_LIN).w,d1
                  beq.s    vq_set_it
vq_set_not:       lea      vq_no(pc),a2
                  lea      bi_letter(pc),a3
                  bra.s    vq_set_next
vq_set_it:        move.l   a2,vq_draw
                  btst     #CURSOR_INVERSE,(V_STAT_0).w ;(vt_quick looks at that by itself)
                  beq.s    vq_set_bios
                  lea      bi_letter(pc),a3
vq_set_bios:      move.l   a3,bq_draw
                  tst.w    cpu020
                  beq.s    vq_set_done
                  jsr      clear_cpu_caches       ;(instructions have been changed)
vq_set_done:      movem.l  (sp)+,d1/d3/a3
                  rts
VQK               MACRO
                  dc.w     \1,\2,\3
                  dc.l     \4,\5
                  ENDM
vq_kinds:         VQK      2,8,160,vq_med,bq_med
                  VQK      4,8,160,vq_low,bq_low
                  VQK      1,16,80,vq_high,bq_high
                  VQK      1,8,80,vq_high8,bq_high8
                  dc.w     0,0,0
vq_kinds3:        VQK      1,0,0,vq3_1,bq3_1
                  VQK      2,0,0,vq3_2,bq3_2
                  VQK      4,0,0,vq3_4,bq3_4
                  IFD      FALCON
                  VQK      8,0,0,vq3_8,bq3_8
                  ENDC
                  dc.w     0,0,0

; Bconout to the console without TOS's detour (it saves all registers for each character)
                  AL4
                  dc.b     'XBRA','EVDI'
old_bios:         dc.l     0
new_bios:         lea      6(sp),a0               ;(con_hook puts 8 there for a processor with a longer exception frame)
                  btst     #5,(sp)
                  bne.s    bi_super
                  move.l   usp,a0
bi_super:         cmpi.l   #$00030000+CON,(a0)
                  bne.s    bi_old
                  cmpi.l   #new_conout,($586).w
                  bne.s    bi_old
                  moveq    #0,d1
                  move.b   5(a0),d1
                  cmpi.w   #32,d1                 ;a letter, and not in an escape sequence?
                  bcs.s    bi_conout
                  cmpi.l   #vt_con,(con_state).w
                  bne.s    bi_conout
                  dc.w     $0cb8                  ;as in vt_quick; what is compared comes from vq_set
bq_size:          dc.l     -1
                  dc.w     V_CEL_HT
                  bne.s    bq_look
                  dc.w     $0cb8
bq_colours:       dc.l     -1
                  dc.w     V_COL_BG
                  bne.s    bq_look
                  dc.w     $0cb8
bq_font:          dc.l     -1
                  dc.w     V_FNT_AD
                  bne.s    bq_look
                  dc.w     $0cb8
bq_screen:        dc.l     -1
                  dc.w     BYTES_LIN
                  bne.s    bq_look
                  move.b   #4,(V_CUR_CT).w        ;the cursor stays away for a while (before it is looked whether it is there: a vertical blank may come in between)
                  dc.w     $0c38                  ;cmpi.b #flags without CURSOR_STATE,(V_STAT_0).w: the cursor is not on the screen now, and the letters are not inverse
bq_stat:          dc.w     $ff
                  dc.w     V_STAT_0
                  bne.s    bq_look
bq_known:         move.w   (V_CUR_XY).w,d0
                  dc.w     $0c40                  ;cmpi.w #last column,d0
bq_last:          dc.w     0
                  bge.s    bi_letter
                  movea.l  (V_CUR_AD).w,a1
                  dc.w     $4ef9                  ;jmp to one of the bq_... above, or to bi_letter
bq_draw:          dc.l     bi_letter
bi_old:           move.l   old_bios(pc),-(sp)
                  rts
bi_conout:        move.w   d1,-(sp)
                  move.w   #CON,-(sp)
                  bsr      new_conout
                  addq.l   #4,sp
                  moveq    #1,d0
                  rte
bi_letter:        jsr      vt_rawcon_all          ;vt52.s
                  moveq    #1,d0
                  rte
bq_look:          bclr     #CURSOR_STATE,(V_STAT_0).w   ;(the letter takes its place)
                  bsr      vq_check
                  bra.s    bq_known

; con_scroll - all lines of the console one up, with the copy routines of the VDI. From scroll_up_page (vt52.s).   Z set: done. All registers but a7 are used
con_scroll:       lea      con_stack,a0           ;they need more of a stack than there may be
                  movea.l  sp,a1
                  cmpa.l   a0,a1
                  bcs.s    cs_switch
                  lea      CON_STACK(a0),a0
                  cmpa.l   a0,a1
                  bcs.s    cs_there
cs_switch:        lea      con_stack+CON_STACK,sp
cs_there:         move.l   a1,-(sp)
                  lea      con_wk,a6
                  movea.l  (v_bas_ad).w,a0
                  adda.w   (V_CUR_OF).w,a0
                  move.l   a0,r_saddr(a6)
                  move.l   a0,r_daddr(a6)
                  move.w   (BYTES_LIN).w,d4
                  move.w   d4,r_swidth(a6)
                  move.w   d4,r_dwidth(a6)
                  move.w   (PLANES).w,d6
                  move.w   d6,d7
                  subq.w   #1,d7
                  move.w   d7,r_splanes(a6)
                  move.w   d7,r_dplanes(a6)
                  move.w   #3,r_wmode(a6)
                  ext.l    d4
                  lsl.l    #3,d4
                  divu     d6,d4
                  subq.w   #1,d4                  ;d4 width - 1
                  move.w   (V_CEL_MY).w,d5
                  mulu     (V_CEL_HT).w,d5
                  subq.w   #1,d5                  ;d5 height - 1
                  bmi      cs_no
                  move.w   (V_CEL_HT).w,d1
                  move.w   (V_CEL_WR).w,d0        ;(a program that has put something odd there gets what it had)
                  mulu     (BYTES_LIN).w,d1
                  cmp.w    d0,d1
                  bne      cs_no
                  move.w   (V_CEL_HT).w,d1
                  tst.w    cpu020
                  IFND     FALCON
                  bne.s    cs_go
                  ELSE
                  beq.s    cs_double
                  cmpi.w   #4,d6                  ;(the copy routines know up to four planes)
                  bhi.s    cs_plain
                  tst.w    plain_scroll           ;(a Falcon as it was sold)
                  beq      cs_go
cs_plain:
                  addq.w   #1,d5                  ;all lines are one piece of memory, and nothing is quicker there than a row of these
                  mulu     (BYTES_LIN).w,d5       ;d5 bytes
                  movea.l  r_daddr(a6),a1
                  adda.w   (V_CEL_WR).w,a1        ;(at most 2560 * 16)
                  movea.l  a1,a0
                  movea.l  r_daddr(a6),a1
                  move.l   d5,d6
                  lsr.l    #6,d6
                  beq.s    cs_line_rest
                  bra      cs_line
                  CNOP     0,16
cs_line:
                  REPT     16
                  move.l   (a0)+,(a1)+
                  ENDR
                  subq.l   #1,d6
                  bne.s    cs_line
cs_line_rest:     and.w    #63,d5
                  lsr.w    #1,d5
                  bra.s    cs_line_next
cs_line_word:     move.w   (a0)+,(a1)+
cs_line_next:     dbra     d5,cs_line_word
                  movea.l  (sp),sp
                  moveq    #0,d0
                  rts
                  ENDC
cs_double:        move.w   r_swidth(a6),d0        ;a 68000: the lines follow each other, so up to 640 bytes are one line for the copy: there is something to do for each
                  cmpi.w   #320,d0
                  bhi.s    cs_go
                  btst     #0,d1
                  bne.s    cs_go
                  lsr.w    #1,d1
                  lsr.w    #1,d5                  ;(an even number of lines - 1)
                  add.w    d4,d4
                  addq.w   #1,d4
                  add.w    d0,d0
                  move.w   d0,r_swidth(a6)
                  move.w   d0,r_dwidth(a6)
                  bra.s    cs_double
cs_go:            moveq    #0,d0
                  moveq    #0,d2
                  moveq    #0,d3
                  jsr      hw_bitblt
                  beq.s    cs_done
                  jsr      cpu_bitblt
cs_done:          movea.l  (sp),sp                ;(flags stay)
                  rts
cs_no:            movea.l  (sp),sp
                  moveq    #1,d0
                  rts

; con_clear - white lines as wide as the screen, on a 68000: they follow each other in memory. From clear_lines (vt52.s), all registers are saved there.
;   a1 the first one   d7 lines - 1     Z set: done. Z clear: not for this, a1/d7 are still there
con_clear:        tst.w    cpu020
                  bne.s    cc_not
                  move.w   (V_COL_BG).w,d0
                  bne.s    cc_not
                  move.w   (V_CEL_MX).w,d5        ;is it all of the line?
                  addq.w   #1,d5
                  mulu     (PLANES).w,d5
                  move.w   (BYTES_LIN).w,d6
                  cmp.w    d6,d5
                  bne.s    cc_not
                  addq.w   #1,d7
                  mulu     d6,d7
                  lea      0(a1,d7.l),a1          ;from the end
                  moveq    #0,d0
                  moveq    #0,d1
                  moveq    #0,d2
                  moveq    #0,d3
                  moveq    #0,d4
                  moveq    #0,d5
                  movea.l  d0,a0
                  movea.l  d0,a2
                  movea.l  d0,a3
                  movea.l  d0,a4
                  move.l   d7,d6
                  divu     #40*4,d6               ;160 bytes a round
                  move.l   d6,d7
                  subq.w   #1,d6
                  bmi.s    cc_rest
cc_loop:          movem.l  d0-d5/a0/a2-a4,-(a1)
                  movem.l  d0-d5/a0/a2-a4,-(a1)
                  movem.l  d0-d5/a0/a2-a4,-(a1)
                  movem.l  d0-d5/a0/a2-a4,-(a1)
                  dbra     d6,cc_loop
cc_rest:          swap     d7                     ;what is left over
                  lsr.w    #1,d7
                  bra.s    cc_rest_next
cc_rest_loop:     move.w   d0,-(a1)
cc_rest_next:     dbra     d7,cc_rest_loop
                  cmp.w    d0,d0
                  rts
cc_not:           moveq    #1,d0
                  rts

; con_hook - from the start-up code, interrupts off: trap #1 and #13. Everybody else must be in the chain with XBRA, and TOS at its end. d0-d2/a0-a1 changed
con_hook:         tst.l    con_colp
                  beq.s    ch_exit
                  lea      ($b4).w,a0
                  bsr.s    ch_end
                  subq.w   #1,d1
                  bne.s    ch_exit
                  move.l   d0,old_bios
                  tst.w    ($59e).w
                  beq.s    ch_frame
                  addq.w   #2,new_bios+2          ;(the caches are cleared after this, evdi.s)
ch_frame:         move.l   #new_bios,(a0)
                  cmpi.l   #new_bios,($b4).w      ;v_string looks there too (new_bios gives Bconstat straight on)
                  bne.s    ch_exit                ;(somebody in front of us: gd_check would always say no)
                  move.l   #new_bios,vstr_bios
                  lea      ($84).w,a0
                  bsr.s    ch_end
                  tst.w    d1
                  beq.s    ch_exit
                  subq.w   #2,d1                  ;the emulator Hatari with a folder as a drive: it knows by itself where Fwrite to handle 1 has to go
                  move.w   d1,con_fwrite
                  move.l   d0,old_gemdos
                  move.l   #new_gemdos,(a0)
ch_exit:          rts
; the end of a chain:   a0 vector    back: d1 1 it ends in TOS, 2 in a cartridge, 0 neither   d0 the last address   a0 where that stands
ch_end:           moveq    #20,d2
ch_end_loop:      move.l   (a0),d0
                  jsr      ini_rom                ;input.s
                  bcc.s    ch_end_rom
                  btst     #0,d0
                  bne.s    ch_end_no
                  cmpi.l   #$fc0000,d0
                  bcc.s    ch_end_xbra
                  cmpi.l   #$fa0000,d0
                  bcc.s    ch_end_cart
ch_end_xbra:      movea.l  d0,a1
                  cmpi.l   #'XBRA',-12(a1)
                  bne.s    ch_end_no
                  lea      -4(a1),a0
                  dbra     d2,ch_end_loop
ch_end_no:        moveq    #0,d1
                  rts
ch_end_rom:       moveq    #1,d1
                  rts
ch_end_cart:      moveq    #2,d1
                  rts

; con_setup - from the start-up code, in supervisor mode, nothing of ours is on trap #1 or #13 yet. d0-d5/a0-a4 changed
; Where GEMDOS counts: characters are sent to nowhere, and the one word in TOS's memory that follows each step is it.
con_setup:        clr.l    con_colp
                  cmpi.l   #-1,vstr_stat          ;the BIOS is one we know (init_string)
                  beq      cs_exit
                  movea.l  ($4f2).w,a0            ;where the running program's basepage stands
                  movea.l  8(a0),a0
                  move.w   2(a0),d2               ;d2 TOS version
                  cmpi.w   #$0102,d2              ;(1.00 has no vector for the console, $586 does nothing there)
                  bcs      cs_exit
                  move.l   $28(a0),d0
                  move.l   d0,con_run
                  movea.l  d0,a0
                  movea.l  (a0),a0
                  IFD      FALCON
                  clr.w    con_tos4
                  cmpi.w   #$0400,d2              ;4.00 to 4.04
                  bcs.s    cs_uft
                  cmpi.w   #$0410,d2
                  bcc      cs_exit
                  move.l   $3c(a0),d0
                  btst     #0,d0
                  bne      cs_exit
                  cmpi.l   #$800,d0
                  bcs      cs_exit
                  movea.l  d0,a1
                  cmpi.l   #5,4(a1)
                  bne      cs_exit
                  move.w   #1,con_tos4
                  bra.s    cs_look
cs_uft:
                  ENDC
                  cmpi.b   #-1,$31(a0)            ;(our own output goes to the console?)
                  bne      cs_exit
cs_look:
                  move.l   ($51e+CON*4).w,-(sp)
                  move.l   ($586).w,-(sp)
                  move.l   #cs_no_key,($51e+CON*4).w ;(a Control-C that waits must not end the program while these two are ours)
                  move.l   #cs_nowhere,($586).w
                  moveq    #13,d3
                  bsr      cs_send
                  moveq    #5,d4
                  bsr      cs_xs
                  lea      ($800).w,a0
                  movea.l  ($432).w,a1            ;end of TOS's memory
                  lea      con_list,a2
                  moveq    #0,d5                  ;d5 how many
cs_scan:          cmp.w    (a0)+,d4
                  bne.s    cs_scan_next
                  cmpi.w   #CON_FOUND,d5
                  bcc.s    cs_fail
                  pea      -2(a0)
                  move.l   (sp)+,(a2)+
                  addq.w   #1,d5
cs_scan_next:     cmpa.l   a1,a0
                  bcs.s    cs_scan
                  moveq    #8,d3                  ;one back: 4
                  bsr      cs_send
                  moveq    #4,d4
                  bsr.s    cs_filter
                  moveq    #9,d4                  ;nine more: 13
                  bsr.s    cs_xs
                  moveq    #13,d4
                  bsr.s    cs_filter
                  moveq    #13,d3
                  bsr.s    cs_send
                  moveq    #0,d4
                  bsr.s    cs_filter
                  moveq    #3,d4
                  bsr.s    cs_xs
                  bsr.s    cs_filter
                  moveq    #13,d3
                  bsr.s    cs_send
                  moveq    #0,d4
                  bsr.s    cs_filter
                  cmpi.w   #1,d5
                  bne.s    cs_fail
                  pea      cs_high(pc)            ;does it count a character from 128 on in a string?
                  move.w   #9,-(sp)
                  trap     #1
                  addq.l   #6,sp
                  movea.l  con_list,a0
                  moveq    #1,d0
                  sub.w    (a0),d0
                  cmpi.w   #1,d0
                  bhi.s    cs_fail                ;(neither yes nor no)
                  move.w   d0,con_signed
                  moveq    #13,d3
                  bsr.s    cs_send
                  move.l   con_list,con_colp
cs_fail:          move.l   (sp)+,($586).w
                  move.l   (sp)+,($51e+CON*4).w
cs_exit:          rts
cs_filter:        lea      con_list,a0            ;keep those that are d4 now
                  movea.l  a0,a1
                  move.w   d5,d0
                  moveq    #0,d5
                  bra.s    cs_f_next
cs_f_loop:        movea.l  (a0)+,a2
                  cmp.w    (a2),d4
                  bne.s    cs_f_next
                  move.l   a2,(a1)+
                  addq.w   #1,d5
cs_f_next:        dbra     d0,cs_f_loop
                  rts
cs_xs:            move.w   d4,-(sp)               ;d4 characters
cs_x:             moveq    #'x',d3
                  bsr.s    cs_send
                  subq.w   #1,d4
                  bne.s    cs_x
                  move.w   (sp)+,d4
                  rts
cs_send:          move.w   d3,-(sp)               ;Cconout
                  move.w   #2,-(sp)
                  trap     #1
                  addq.l   #4,sp
cs_nowhere:       rts
cs_high:          dc.b     200,0
cs_no_key:        moveq    #0,d0
                  rts

                  BSS
                  AL4
con_drawn:        ds.w     1
                  IFD      DEEP
con_own:          ds.w     1                      ;1: the screen driver has a console of its own
                  ENDC
con_fwrite:       ds.w     1
con_signed:       ds.w     1                      ;1: characters from 128 on are not counted in strings
                  IFD      FALCON
con_tos4:         ds.w     1
                  ENDC
                  AL4
aes_stack:        ds.b     1024                   ;for the start of the AES (gd_stack)
aes_stack_top:
con_colp:         ds.l     1                      ;GEMDOS's column of the console, 0 if we do not know where it is
con_run:          ds.l     1
con_list:                                         ;(only at the start, on the stack's place)
                  AL16
con_stack:        ds.b     CON_STACK
                  AL4
con_wk:           ds.b     WK_LENGTH
                  IFD      FALCON
                  AL16
                  ds.l     4                      ;the colours the list is made for (all zero: right for black on black)
cl_fours:         ds.l     32
                  ENDC
                  TEXT
