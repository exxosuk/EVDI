; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
;==============================================================================
; EVDI.PRG - standalone fast VDI for the Atari ST, STE and Mega STE
;
; Runs from the AUTO folder and replaces the VDI (the drawing part of GEM) and Line-A of TOS until the next reset.
; One program, no other files. The drawing code is the VDI of the MagiC operating system,
; (C) 1990-98 Sven & Wilfried Behne, from https://github.com/th-otto/MagicMac, licence GPLv3 (see LICENSE).
; This file (start-up, checks and hooks) is new, December 2026. See CHANGELOG.md for every change to the original.
;
; What it takes over (all with XBRA id 'EVDI' where the vector allows it):
;   trap #2  VDI calls (d0 = 115) and "where is the VDI" (d0 = -1); AES and GDOS calls go on to the old handler
;   Line-A   all of it
;   trap #14 Blitmode() and Setscreen(): notes the new blitter setting, and that there may be another resolution afterwards; then goes on
;            to TOS. Everything else goes straight on
;   BIOS console output, device 2 (CON) and 5 (raw screen)
; It leaves without changing anything on a TT or Falcon, on a graphics card or an overscan screen, under MiNT or MagiC, or if a
; fast VDI is already there.
;==============================================================================
                  TEXT
vdi_program:      jmp      install

COUNTRY           EQU      0                      ;messages in English (COUNTRY_US)
RAVEN             EQU      0                      ;no Raven
                  include  "version.inc"          ;made by tools/build.py
; Tables, buffers and stacks on 4 or on 16 bytes (tests/align.py looks): a 68030 needs two reads for a long that is only even, and longs of the same 16 bytes lie together in
; its cache. moveup.s sees to it that the program itself starts on 16.
AL4               MACRO
                  CNOP     0,4
                  ENDM
TFORGET           MACRO                           ;text: something about it has been set anew (quick030.s)
                  IFD      FALCON
                  clr.w    t_route(a6)
                  ENDC
                  ENDM
; What is read relative to the program counter goes into the data cache of a 68030 with another function code (program) than what is written in the ordinary way (data), and the
; tag has it in it (MC68030 User's Manual, 6.1.2): such a write does not change what the cache holds. So whoever writes a variable that is read that way clears the data cache
; afterwards; tests/pcread.py looks for them. \1 data register, used. (A 68020 has none and does nothing. Not for a 68000.)
DCCLEAR           MACRO
                  movec    cacr,\1
                  bset     #11,\1
                  movec    \1,cacr
                  ENDM
AL16              MACRO
                  CNOP     0,16
                  ENDM
                  IFD      FALCON
                  IFND     LB
LB                EQU      160                    ;bytes in a line of the screen, in the instructions of the quick loops: see lb_setup in deep.s
                  ENDC
                  ENDC
                  include  "blwait.inc"           ;two macros
                  include  "mxvdiknl.s"
                  include  "sys.s"
                  include  "blit.s"
                  include  "blitfast.s"
                  include  "textfast.s"
                  include  "linefast.s"
                  include  "spans.s"
                  include  "boxfast.s"
                  include  "cpu68.s"
                  include  "cpufill.s"
                  include  "textshift.s"
                  include  "cpucopy.s"
                  include  "cpushift.s"
                  include  "blit030.s"
                  include  "exp030.s"
                  include  "disp.s"               ;the way in: trap68.s and aes68.s are in it
                  include  "trap030.s"
                  IFD      FALCON
                  include  "quick030.s"
                  include  "qbox030.s"
                  include  "qline030.s"
                  include  "one030.s"
                  ENDC
                  include  "text030.s"
                  IFD      FALCON
                  include  "tcol030.s"
                  include  "fill030.s"
                  ENDC
                  include  "ital030.s"
                  include  "just030.s"
                  include  "icon030.s"
                  include  "follow.s"
                  IFD      DEEP
                  IFD      FALCON
                  include  "true030.s"
                  include  "plane030.s"
                  ENDC
                  include  "deep.s"
                  ENDC
                  IFD      GFX
                  include  "gfx.s"
                  ENDC

;==============================================================================
; Hooks
;==============================================================================
                  AL4
                  dc.b     'XBRA','EVDI'
old_trap2:        dc.l     0
new_trap2:        cmp.w    #115,d0
                  IFND     DIAG
                  bne.s    trap2_other
                  jmp      vdi_trap               ;disp.s
                  ELSE
                  bne.s    trap2_other
                  jsr      diag_vdi_in
                  jsr      vdi_entry
                  addq.w   #1,diag_out
                  rte
                  ENDC
trap2_other:      cmp.w    #-1,d0                 ;asks for the VDI's address (GDOS does)
                  bne.s    trap2_old
                  move.l   #vdi_entry,d0
                  movea.l  d0,a0
                  rte
trap2_old:        move.l   old_trap2(pc),-(sp)
                  rts
; table of workstations by handle
                  AL4
wk_tab0:          dcb.l    1,0                    ;the Line-A workstation
wk_tab:           dcb.l    MAX_HANDLES,0

GLYPH_SET         EQU      256*(8+16)             ;the 8x8 and the 8x16 font once
GLYPHS_EFF        EQU      11*GLYPH_SET           ;with their effects (init_eff in text030.s)
TT_STACK          EQU      8192                   ;a stack in fast RAM for the VDI calls of a 68020/030 (trap030.s)

; Called from v_opnwk, v_opnvwk and vsc_form: the AES puts its own handler back before every program it starts, and sets
; the hourglass right after that. d0/a0-a1 changed.
; The handler of the AES is the same in TOS 1.04 to 2.07: d0 = 0, 200 and 201 are its own, anything else goes to the address
; it found when it started. If that address is new_trap2 a VDI call gains nothing from passing through it.
; Anything not exactly like that (TOS 1.00 and 1.02, GDOS loaded after us) is left alone.
take_front:       move.l   ($88).w,d0
                  cmp.l    front_vec(pc),d0       ;already there
                  beq.s    take_exit
                  btst     #0,d0
                  bne.s    take_exit
                  cmp.l    #$fc0000,d0            ;in the ROM?
                  bcs.s    take_e00000
                  cmp.l    #$feff00,d0
                  bcs.s    take_look
take_exit:        rts
take_e00000:      cmp.l    #$e00000,d0
                  bcs.s    take_exit
                  cmp.l    #$e3ff00,d0
                  bcc.s    take_exit
take_look:        movea.l  d0,a0
                  cmpi.l   #$4a406714,(a0)+       ;tst.w d0 / beq
                  bne.s    take_exit
                  cmpi.l   #$0c4000c8,(a0)+       ;cmpi.w #200,d0
                  bne.s    take_exit
                  cmpi.l   #$67160c40,(a0)+       ;beq / cmpi.w
                  bne.s    take_exit
                  cmpi.l   #$00c96710,(a0)+       ;#201,d0 / beq
                  bne.s    take_exit
                  cmpi.w   #$2f39,(a0)+           ;move.l old,-(sp)
                  bne.s    take_exit
                  movea.l  (a0)+,a1
                  cmpi.w   #$4e75,(a0)            ;rts
                  bne.s    take_exit
                  cmpi.l   #new_trap2,(a1)
                  bne.s    take_exit
                  movea.l  front_vec(pc),a1
                  move.l   d0,-4(a1)              ;(old_front or old_front_tt)
                  jsr      clear_cpu_caches       ;(it is read relative to the program counter: DCCLEAR above. d0 is used)
                  move.l   a1,($88).w
                  rts
front_vec:        dc.l     front_trap2            ;or front_tt (trap030.s): the start-up code

                  AL4
                  dc.b     'XBRA','EVDI'
old_linea:        dc.l     0
new_linea:        jmp      int_linea

                  AL4
                  dc.b     'XBRA','EVDI'
old_xbios:        dc.l     0
new_xbios:        lea      6(sp),a0
                  tst.w    ($59e).w               ;68010 or later: longer exception frame
                  beq.s    xbios_frame
                  addq.l   #2,a0
xbios_frame:      btst     #5,(sp)                ;called from user mode?
                  bne.s    xbios_super
                  move.l   usp,a0
xbios_super:      cmpi.w   #64,(a0)+              ;Blitmode?
                  bne.s    xbios_rez
                  move.w   (a0),d0
                  bmi.s    xbios_old              ;only asks
                  lea      blitter,a1
                  btst     #1,1(a1)               ;is there one?
                  beq.s    xbios_old
                  and.w    #1,d0
                  andi.w   #$fffe,(a1)
                  or.w     d0,(a1)
                  IFD      FALCON
                  jsr      qt_forget              ;quick030.s: text may take another way now
                  ENDC
                  tst.w    cpu020
                  beq.s    xbios_68000
                  tst.w    d0
                  beq.s    xbios_old
                  jsr      blt_look               ;blit.s: switched on: how quick is it?
                  bra.s    xbios_old
xbios_68000:      jsr      rec_setup              ;aes68.s: blit68 and what depends on it
                  bra.s    xbios_old
xbios_rez:        cmpi.w   #5,-2(a0)              ;Setscreen?
                  bne.s    xbios_old
                  move.w   8(a0),d0               ;the resolution
                  bmi.s    xbios_old              ;only the addresses
                  IFND     FALCON
                  cmp.b    (sshiftmd).w,d0
                  beq.s    xbios_old              ;it is that already
                  ENDC
                  jsr      follow_arm             ;follow.s
xbios_old:        move.l   old_xbios(pc),-(sp)
                  rts

; Console output. TOS puts its own text routine back into con_state when the resolution changes: put ours in again.
                  AL4
                  dc.b     'XBRA','EVDI'
old_conout:       dc.l     0
new_conout:       move.l   tos_con_state(pc),d0
                  cmp.l    (con_state).w,d0
                  bne.s    conout_go
                  IFD      DEEP
                  IFD      FALCON
                  tst.w    follow_on              ;first the driver for what is there now
                  beq.s    conout_same
                  movem.l  d0-d7/a0-a6,-(sp)
                  jsr      follow_screen
                  movem.l  (sp)+,d0-d7/a0-a6
conout_same:
                  ENDC
                  move.l   con_vec,(con_state).w  ;(the screen driver may have one of its own)
                  ELSE
                  move.l   #vt_con,(con_state).w
                  ENDC
conout_go:        jmp      vdi_conout
tos_con_state:    dc.l     0

                  AL4
                  dc.b     'XBRA','EVDI'
old_rawout:       dc.l     0
new_rawout:       jmp      vdi_rawout
                  include  "con.s"
                  IFD      FALCON
                  include  "row060.s"
                  ENDC
resident_end:
                  IFD      DIAG
                  include  "diag.s"
                  ENDC

;==============================================================================
; Start-up
;==============================================================================
                  include  "moveup.s"             ;install: first of all onto 16 bytes. d5 how far the program has gone up for that
                  lea      own_stack_end,sp
                  move.l   #$100,d6
                  add.l    d5,d6
                  add.l    12(a5),d6              ;text
                  add.l    20(a5),d6              ;data
                  add.l    28(a5),d6              ;bss
                  move.l   a5,d0                  ;the memory behind us starts on 16 too, for the next program (what is taken off d6 further down are multiples of 16)
                  add.l    d6,d0
                  neg.l    d0
                  moveq    #15,d1
                  and.l    d1,d0
                  add.l    d0,d6
                  move.l   d6,-(sp)
                  move.l   a5,-(sp)
                  clr.w    -(sp)
                  move.w   #74,-(sp)              ;Mshrink
                  trap     #1
                  lea      12(sp),sp

                  pea      msg_title(pc)
                  bsr      print

; Started from the desktop? Then the AES already has a workstation open with TOS's VDI and cannot be moved over. From the
; AUTO folder there is no AES yet: nobody answers appl_init and global stays 0.
                  move.l   #aes_pb,d1
                  move.w   #200,d0
                  trap     #2
                  tst.w    aes_global
                  beq.s    ins_auto
                  pea      msg_desk(pc)
                  bsr      print
                  move.w   #7,-(sp)               ;wait for a key
                  trap     #1
                  addq.l   #2,sp
                  move.w   #19,aes_contrl         ;appl_exit
                  clr.w    aes_contrl+2
                  move.l   #aes_pb,d1
                  move.w   #200,d0
                  trap     #2
                  move.w   #1,-(sp)
                  move.w   #76,-(sp)              ;Pterm
                  trap     #1

ins_auto:         clr.l    -(sp)
                  move.w   #32,-(sp)              ;Super
                  trap     #1
                  addq.l   #6,sp
                  move.l   d0,old_ssp

                  bsr      check_machine          ;a0.l 0 or the reason to leave
                  move.l   a0,d7
                  bne      leave

                  bsr      fit_linea
                  jsr      search_cookies         ;CPU and video type (needed to clear the caches)
                  tst.w    cpu020
                  beq.s    ins_text
                  lea      text_direct,a0         ;(textfast.s asks there which CPU it is: once is enough. deep.s may put something else there later, and puts this back)
                  move.w   #$4ef9,(a0)+           ;jmp
                  move.l   #td_030,(a0)
ins_text:         jsr      clear_cpu_caches

                  move.w   #-1,-(sp)              ;Mxalloc there?
                  subq.l   #2,sp
                  move.w   #0,(sp)
                  move.l   #-1,-(sp)
                  move.w   #68,-(sp)
                  trap     #1
                  lea      10(sp),sp
                  moveq    #-32,d1
                  cmp.l    d0,d1
                  sne      has_mxalloc

                  move.w   sr,-(sp)
                  move.w   #-1,-(sp)              ;Blitmode(-1): what is set now?
                  move.w   #64,-(sp)
                  trap     #14
                  addq.l   #4,sp
                  move.w   (sp)+,sr
                  move.w   d0,d5

                  move.l   (con_state).w,tos_con_state
                  suba.l   a0,a0
                  IFD      GFX
                  tst.w    gfx_on
                  beq.s    ins_no_card
                  lea      gfx_pixmap,a0          ;a screen that somebody else has set up, as on a Mac
ins_no_card:
                  ENDC
                  jsr      vdi_blinit             ;the original's own start-up, part 1
                  IFD      FALCON
                  move.w   falcon_mode,nvdi_struct+_nvdi_modecode
                  ENDC
                  move.l   tos_con_state(pc),(con_state).w   ;(it has set con_state; switch over with the hooks below)
; Is the blitter safe with this CPU? It writes to memory behind the back of the data cache. A 68030 is told after every copy
; (hw_cache in blit.s); a 68020 has no data cache. Not with a 68040 or 68060, nor when nobody says which CPU it is.
                  jsr      search_cookies         ;(vdi_blinit has cleared what was found before)
                  move.w   nvdi_cookie_CPU+2,d0
                  bne.s    ins_known
                  tst.w    ($59e).w               ;no _CPU cookie, but not a 68000
                  beq.s    ins_cpu_ok
                  bra.s    ins_no_use
ins_known:        cmp.w    #40,d0
                  bcs.s    ins_cpu_ok
ins_no_use:       clr.w    blitter                ;as if there were none; Blitmode() cannot switch it on either
ins_cpu_ok:       btst     #1,blitter+1
                  beq.s    ins_noblit
                  and.w    #1,d5
                  or.w     d5,blitter
ins_noblit:       jsr      vdi_init               ;part 2: drivers, fonts, workstations
                  tst.w    cpu020
                  beq.s    ins_rec
                  move.w   #1,cpu_plain
                  btst     #0,blitter+1
                  beq.s    ins_look
                  jsr      blt_look               ;blit.s: or is this blitter so quick that it should do everything?
ins_look:
                  jsr      init_030               ;text030.s (blit68 stays 0)
                  IFD      FALCON
                  jsr      init_f3                ;fill030.s
                  move.l   #tt_stack,d0           ;a 68040 or 68060 with fast RAM scrolls its own way (row060.s)
                  cmp.l    (phystop).w,d0
                  bcs.s    ins_video
                  cmpi.w   #40,nvdi_cookie_CPU+2
                  bcs.s    ins_video
                  move.w   #1,row_scroll
ins_video:        jsr      no_movep               ;(row060.s; a 68060 only)
                  cmpi.w   #FALCON_VIDEO,nvdi_cookie_VDO
                  bne.s    ins_scroll
                  move.l   #tt_stack,d0           ;no fast RAM, so the processor is not a quick one either
                  cmp.l    (phystop).w,d0
                  bcc.s    ins_scroll
                  move.w   #1,plain_scroll
ins_scroll:
                  ENDC
                  bra.s    ins_blit68
ins_rec:
                  moveq    #1,d0
                  and.w    blitter,d0
                  jsr      rec_setup              ;aes68.s: sets blit68
ins_blit68:
                  IFD      FALCON
                  tst.w    row_scroll
                  bne.s    ins_rows
                  sub.l    #RWL_SIZE,d6           ;nobody else needs rwl_lines
ins_rows:
                  ENDC
                  jsr      init_string            ;input.s
                  jsr      con_setup              ;con.s: strings on the console

                  IFD      DIAG
                  jsr      diag_install
                  ENDC
                  tst.w    cpu020                 ;68020 or later, and we are in fast RAM
                  beq.s    ins_no_tt
                  IFND     FALCON                 ;(on a Falcon without fast RAM this way is the quicker one as well)
                  move.l   #tt_stack,d0
                  cmp.l    (phystop).w,d0
                  bcs.s    ins_no_tt
                  ENDC
                  move.l   tt_switch+2,d0         ;on a long too
                  andi.b   #$fc,d0
                  move.l   d0,tt_switch+2
                  IFD      FALCON
                  tst.w    row_scroll             ;(rwl_lines is behind them)
                  bne.s    ins_eff
                  cmpi.l   #$200000,(phystop).w   ;less than 2MB: the letters with effects are not worth 66K of them
                  bcc.s    ins_eff
                  sub.l    #GLYPHS_EFF,d6
                  bra.s    ins_no_eff
ins_eff:
                  ENDC
                  jsr      init_eff               ;text030.s: there is room for the letters with effects
ins_no_eff:
                  move.w   #$4ef9,vdi_trap        ;jmp vdi_trap_tt
                  move.l   #vdi_trap_tt,vdi_trap+2
                  move.l   #front_tt,front_vec
                  bra      ins_hooks
ins_no_tt:        tst.w    cpu020
                  beq.s    ins_68000
                  move.w   #$4ef9,vdi_trap        ;jmp vdi_trap_gen
                  move.l   #vdi_trap_gen,vdi_trap+2
                  sub.l    #TT_STACK+GLYPHS_EFF,d6 ;(glyphs_030 stays)
                  bra.s    ins_wide_off
ins_68000:                                        ;68000 in colour: the first part of that memory is for glyphs_wide (textfast.s)
                  cmpi.b   #2,(sshiftmd).w
                  bcc.s    ins_mono
                  jsr      init_wide
                  sub.l    #TT_STACK+GLYPHS_EFF,d6
                  cmpi.l   #glyphs_wide+WIDE_SIZE,(phystop).w ;out of reach for the blitter?
                  bcc.s    ins_hooks
                  move.w   #-1,td_short
                  move.w   #-1,td_shifted+2
                  bra.s    ins_hooks
ins_mono:         btst     #1,blitter+1           ;black and white without a blitter: twice as much for the 8x16 font
                  bne.s    ins_no_wide
                  jsr      init_wide16
                  sub.l    #TT_STACK+GLYPHS_EFF-WIDE_SIZE,d6
                  bra.s    ins_wide_off
ins_no_wide:      sub.l    #TT_STACK+GLYPHS_EFF+WIDE_SIZE,d6 ;no need to keep any of it
ins_wide_off:
                  move.w   #-1,td_short           ;these routines need it
                  move.w   #-1,td_shifted+2
                  lea      td_kernels2,a0
ins_wide_loop:    move.w   #td_none-td_kernels,(a0)+
                  cmpa.l   #td_kernels_end,a0
                  bcs.s    ins_wide_loop
ins_hooks:        move.w   sr,-(sp)
                  ori.w    #$0700,sr
                  move.l   ($88).w,old_trap2
                  move.l   #new_trap2,($88).w
                  move.l   ($28).w,old_linea
                  move.l   #new_linea,($28).w
                  move.l   ($b8).w,old_xbios
                  move.l   #new_xbios,($b8).w
                  move.l   ($586).w,old_conout    ;BIOS output vector, device 2
                  move.l   #new_conout,($586).w
                  move.l   ($592).w,old_rawout    ;device 5
                  move.l   #new_rawout,($592).w
                  jsr      con_hook               ;con.s: GEMDOS and BIOS, only if everything about them is known
                  jsr      clear_cpu_caches
                  move.w   (sp)+,sr

leave:            move.l   old_ssp,-(sp)
                  move.w   #32,-(sp)
                  trap     #1
                  addq.l   #6,sp
                  tst.l    d7
                  bne.s    leave_msg
                  pea      msg_ok(pc)
                  bsr      print
                  clr.w    -(sp)
                  move.l   d6,-(sp)
                  move.w   #49,-(sp)              ;Ptermres
                  trap     #1
leave_msg:        move.l   d7,-(sp)
                  bsr      print
                  pea      msg_not(pc)
                  bsr      print
                  move.w   #1,-(sp)
                  move.w   #76,-(sp)              ;Pterm
                  trap     #1

print:            move.l   4(sp),-(sp)
                  move.w   #9,-(sp)
                  trap     #1
                  addq.l   #6,sp
                  move.l   (sp)+,(sp)
                  rts

; Is this a machine and a system we can work on?    -> a0.l 0 or message. Only cookies and vectors are read.
check_machine:
                  IFD      GFX
                  bsr      gfx_look               ;a graphics card that is showing 256 colours?
                  beq.s    check_shifter
                  lea      check_list(pc),a2
                  bra      check_loop
check_shifter:
                  ENDC
                  move.l   #'_VDO',d3
                  bsr      get_cookie
                  swap     d0
                  lea      msg_video(pc),a0
                  IFD      FALCON
                  cmp.w    #FALCON_VIDEO,d0
                  beq      check_falcon
                  ENDC
                  cmp.w    #1,d0                  ;0 ST, 1 STE and Mega STE, 2 TT, 3 Falcon
                  bhi.s    check_exit
                  moveq    #0,d0
                  move.b   (sshiftmd).w,d0
                  cmpi.b   #2,d0
                  bhi.s    check_exit
; Is it the ST's own screen? A graphics card or an overscan program has put another size, another number of planes or an address
; outside of the ST's RAM there before us. (Not by name: fit_linea has not been here yet.)
                  lsl.w    #3,d0
                  move.w   d0,d4
                  dc.w     $a000                  ;-> a0 Line-A variables, d0-d2/a0-a2 change
                  lea      check_sizes(pc),a2
                  adda.w   d4,a2
                  move.l   (a2),d3                ;planes, bytes in a line
                  move.l   4(a2),d4               ;pixels in a line, lines
                  lea      msg_screen(pc),a3
                  cmp.w    -2(a0),d3
                  bne.s    check_screen
                  swap     d3
                  cmp.w    (a0),d3
                  bne.s    check_screen
                  cmp.w    -4(a0),d4
                  bne.s    check_screen
                  swap     d4
                  cmp.w    -12(a0),d4
                  bne.s    check_screen
                  move.l   (v_bas_ad).w,d3
                  cmp.l    (phystop).w,d3
                  bcc.s    check_screen
                  lea      check_list(pc),a2
check_loop:       move.l   (a2)+,d3
                  beq.s    check_ok
                  movea.l  (a2)+,a3
                  bsr      get_cookie
                  tst.w    d1
                  beq.s    check_loop
                  movea.l  a3,a0
                  rts
check_screen:     movea.l  a3,a0
                  rts
check_ok:         suba.l   a0,a0
check_exit:       rts
                  IFD      FALCON
; A Falcon: does the screen have the size of the video mode? A resolution extender or a graphics card has put something else there.
check_falcon:     move.w   #-1,-(sp)
                  move.w   #VSETMODE,-(sp)        ;VsetMode(-1): which one is it?
                  trap     #14
                  addq.l   #4,sp
                  move.w   d0,falcon_mode
                  move.w   d0,nvdi_struct+_nvdi_modecode
                  jsr      create_falcon_rez      ;(mxvdiknl.s)
                  movea.l  a0,a3
                  dc.w     $a000
                  movea.l  a3,a2
                  lea      msg_screen(pc),a3
                  move.w   (a2)+,d3
                  cmp.w    (a0),d3                ;planes
                  bne.s    check_screen
                  move.w   (a2)+,d3
                  cmp.w    -2(a0),d3              ;bytes in a line
                  bne.s    check_screen
                  move.w   (a2)+,d3
                  cmp.w    -12(a0),d3
                  bne.s    check_screen
                  move.w   (a2)+,d3
                  cmp.w    -4(a0),d3
                  bne.s    check_screen
                  lea      check_list(pc),a2
                  bra      check_loop
                  BSS
falcon_mode:      ds.w     1
                  TEXT
                  ENDC
check_sizes:      dc.w     4,160,320,200
                  dc.w     2,160,640,200
                  dc.w     1,80,640,400
check_list:       dc.l     'MFMV',msg_twice
                  dc.l     'NVDI',msg_other
                  dc.l     'fVDI',msg_other
                  dc.l     'MiNT',msg_multi
                  dc.l     'MagX',msg_multi
                  dc.l     0

; d3.l cookie id -> d0.l value or 0, d1.w 1 if found
get_cookie:       moveq    #0,d0
                  moveq    #0,d1
                  move.l   (p_cookies).w,d2
                  beq.s    get_ck_exit
                  movea.l  d2,a1
get_ck_loop:      move.l   (a1)+,d2
                  beq.s    get_ck_exit
                  move.l   (a1)+,d0
                  cmp.l    d3,d2
                  bne.s    get_ck_loop
                  moveq    #1,d1
                  rts
get_ck_exit:      moveq    #0,d0
                  rts

; Line-A variables are at a different address in every TOS. The program was built for LINE_A_BASE; la_table (made by
; tools/build.py) lists every word that holds a Line-A address: a list of word distances, $0000 ends it, $0001 means
; "go on 65534 bytes, nothing to change here".
fit_linea:        dc.w     $a000                  ;-> d0/a0 Line-A base of this TOS
                  sub.w    #LINE_A_BASE,d0
                  beq.s    fit_exit
                  lea      linea_table,a1
                  lea      prg_start,a0
                  moveq    #0,d1
fit_loop:         move.w   (a1)+,d1
                  beq.s    fit_exit
                  cmp.w    #1,d1
                  bne.s    fit_word
                  adda.l   #65534,a0
                  bra.s    fit_loop
fit_word:         adda.l   d1,a0
                  add.w    d0,(a0)
                  bra.s    fit_loop
fit_exit:         rts

; Everything shown here has to fit into 40 characters: most machines start in low resolution
msg_title:        dc.b     13,10,27,'p EVDI '
                  EVDI_VERSION_STR
                  dc.b     ' - fast VDI ',27,'q',13,10
                  IFD      GFX
                  dc.b     'TEST FOR GRAPHICS CARDS, 256 COLOURS',13,10
                  ENDC
                  dc.b     'EVDI by EXXOS, exxosforum.co.uk',13,10   ;(the credit: ADDITIONAL_TERMS.md)
                  dc.b     '(C) 1990-98 Sven & Wilfried Behne',13,10
                  dc.b     '(C) 2026 EXXOS. GPLv3: free to pass on,',13,10
                  dc.b     'no warranty, see LICENSE.TXT',13,10
                  dc.b     'If you find it useful, please donate',13,10
                  dc.b     'via exxosforum.co.uk',13,10,0
msg_ok:           dc.b     'Installed.',13,10,0
msg_not:          dc.b     'EVDI not installed.',13,10,0
msg_desk:         dc.b     'Please put EVDI in the AUTO folder and',13,10
                  dc.b     'reset. It cannot start from the desktop.',13,10
                  dc.b     'Nothing was changed. Press a key.',13,10,0
                  IFD      FALCON
msg_video:        dc.b     'Not for a TT.',13,10,0
msg_screen:       dc.b     'Only for the video modes of TOS, not',13,10
                  dc.b     'for a graphics card or an extender.',13,10,0
                  ELSE
msg_video:        dc.b     'Only for ST, STE and Mega STE screens.',13,10
                  dc.b     'The Falcon has its own: EVDIFALC.PRG',13,10,0
msg_screen:       dc.b     'Only for the ST',39,'s own screen sizes, not',13,10
                  dc.b     'for a graphics card or overscan.',13,10,0
                  ENDC
msg_twice:        dc.b     'EVDI is already there.',13,10,0
msg_other:        dc.b     'Another VDI is already there',13,10
                  dc.b     '(NVDI or fVDI).',13,10,0
msg_multi:        dc.b     'MiNT or MagiC is already running.',13,10
                  dc.b     'For MiNT: put EVDI before MINT.PRG',13,10
                  dc.b     'in the AUTO folder.',13,10,0
                  AL16                        ;(the end of the program text)

prg_start         EQU      vdi_program
                  BSS
                  AL4
old_ssp:          ds.l     1
                  AL16
own_stack:        ds.l     512
own_stack_end:    ds.l     1

aes_global:       ds.w     16
aes_int:          ds.w     16
aes_addr:         ds.l     8
blit68:           ds.w     1                      ;not 0 when the blitter is on and the CPU is a 68000 or 68010
                  ds.w     1                      ;(keeps the stack on a long)
; must stay the last things in the BSS: given back when they are not used
WIDE_SIZE         EQU      256*8*2
                  AL16
glyphs_030:                                       ;68020 and up: the 8x16 font, upper halves and lower halves (init_030)
glyphs_wide:      ds.b     WIDE_SIZE              ;on a 68000: the 8x8 font as words (init_wide; init_wide16 takes twice as much)
                  IFND     FALCON
glyphs_eff:       ds.b     GLYPHS_EFF             ;68020 and up with fast RAM
                  ENDC
tt_stack:         ds.b     TT_STACK               ;vdi_trap_tt
tt_stack_top:
                  IFD      FALCON
glyphs_eff:       ds.b     GLYPHS_EFF             ;only kept with 2MB or more
rwl_lines:        ds.b     RWL_SIZE               ;the last one here: only kept for a 68040 or 68060 with fast RAM (row060.s)
                  ENDC

                  DATA
                  EVEN
aes_pb:           dc.l     aes_contrl,aes_global,aes_int,aes_int,aes_addr,aes_addr
aes_contrl:       dc.w     10,0,1,0,0             ;appl_init
                  include  "drivers.inc"          ;made by tools/build.py from src/drivers
                  IFD      FALCON
                  include  "lb_table.inc"         ;made by tools/build.py
                  ENDC
                  include  "reloc_table.inc"      ;made by tools/build.py
                  include  "linea_table.inc"      ;made by tools/build.py; must stay the last thing in the program
                  AL16                        ;the BSS starts on a long (tests/align.py looks): half the bus cycles for a 68030 with a 32-bit bus
                  END
