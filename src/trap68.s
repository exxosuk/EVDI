; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; trap68.s - the way into the VDI on a 68000 and 68010, where every instruction between the trap and the function counts. Part of EVDI.
; New code, 24 December 2026.
; Handle and address of the workstation used last stand in the program itself (vt_handle, vt_wk); vt_lookup (disp.s) puts others in. Every
; function has a few lines of its own here with its numbers for contrl[2] and contrl[4], and they end the exception. The settings
; that the AES makes before everything it draws are done on the spot.
; A 68020 or later does not come here: the start-up code puts a jump to vdi_trap_gen or vdi_trap_tt in the first instruction.
; Closed workstations, wrong handles and wrong function numbers go to vdi_entry, like everything that is not usual.
;   d0.w 115   d1.l pblock     At the functions: a0 pblock   a1 contrl   a6 workstation     On the stack: a0-a1/a6

vdi_trap:         movem.l  a0-a1/a6,-(sp)
                  movea.l  d1,a0
                  movea.l  (a0),a1
vt_handle:        dc.w     $0c69,0,v_handle       ;cmpi.w #handle,v_handle(a1)
                  bne.s    vt_lookup
vt_wk:            dc.w     $2c7c,0,0              ;movea.l #workstation,a6
vt_known:         move.w   (a1),d0                ;function
                  cmpi.w   #VQT_FONTINFO,d0
                  bhi.s    vt_slow
                  add.w    d0,d0
                  add.w    d0,d0
                  jmp      vt_jump(pc,d0.w)
vt_jump:
                  bra.w    vt_none
                  bra.w    vt_1
                  bra.w    vt_2
                  bra.w    vt_3
                  bra.w    vt_4
                  bra.w    vt_5
                  bra.w    vt_6
                  bra.w    vt_7
                  bra.w    vt_8
                  bra.w    vt_9
                  bra.w    vt_10
                  bra.w    vt_11
                  bra.w    vt_12
                  bra.w    vt_13
                  bra.w    vt_14
                  bra.w    vt_15
                  bra.w    vt_16
                  bra.w    vt_17
                  bra.w    vt_18
                  bra.w    vt_19
                  bra.w    vt_20
                  bra.w    vt_21
                  bra.w    vt_22
                  bra.w    vt_23
                  bra.w    vt_24
                  bra.w    vt_25
                  bra.w    vt_26
                  bra.w    vt_27
                  bra.w    vt_28
                  bra.w    vt_29
                  bra.w    vt_30
                  bra.w    vt_31
                  bra.w    vt_32
                  bra.w    vt_33
                  bra.w    vt_none
                  bra.w    vt_35
                  bra.w    vt_36
                  bra.w    vt_37
                  bra.w    vt_38
                  bra.w    vt_39
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_none
                  bra.w    vt_100
                  bra.w    vt_101
                  bra.w    vt_102
                  bra.w    vt_103
                  bra.w    vt_104
                  bra.w    vt_105
                  bra.w    vt_106
                  bra.w    vt_107
                  bra.w    vt_108
                  bra.w    vt_109
                  bra.w    vt_110
                  bra.w    vt_111
                  bra.w    vt_112
                  bra.w    vt_113
                  bra.w    vt_114
                  bra.w    vt_115
                  bra.w    vt_116
                  bra.w    vt_117
                  bra.w    vt_118
                  bra.w    vt_119
                  bra.w    vt_120
                  bra.w    vt_121
                  bra.w    vt_122
                  bra.w    vt_123
                  bra.w    vt_124
                  bra.w    vt_125
                  bra.w    vt_126
                  bra.w    vt_127
                  bra.w    vt_128
                  bra.w    vt_129
                  bra.w    vt_130
                  bra.w    vt_131

; Handle d0.w with the workstation a6 is the one used last. Written by one instruction: an interrupt finds the old two or the new.
vt_new:           move.l   d1,-(sp)
                  swap     d0
                  move.w   #v_handle,d0
                  move.l   vt_handle+6(pc),d1
                  movem.l  d0-d1/a6,vt_handle+2
                  move.l   (sp)+,d1
                  rts
; A workstation is gone: the last one is now the Line-A workstation, handle 0. All registers kept.
vdi_forget:       movem.l  d0/a6,-(sp)
                  movea.l  wk_tab0,a6
                  moveq    #0,d0
                  bsr.s    vt_new
                  movem.l  (sp)+,d0/a6
                  jmp      tt_forget              ;the same for trap030.s

; VTOUT: the numbers for contrl: \1 points, \2 words   VTEND: back to the caller
VTOUT             MACRO
                  IFEQ     \1
                  clr.w    v_nptsout(a1)
                  ELSE
                  move.w   #\1,v_nptsout(a1)
                  ENDC
                  IFEQ     \2
                  clr.w    v_nintout(a1)
                  ELSE
                  move.w   #\2,v_nintout(a1)
                  ENDC
                  ENDM
VTEND             MACRO
                  movem.l  (sp)+,a0-a1/a6
                  moveq    #0,d0
                  rte
                  ENDM
; VT: \1 number   \2/\3 numbers for contrl   \4 function
VT                MACRO
vt_\1:            VTOUT    \2,\3
                  jsr      \4
                  VTEND
                  ENDM
; VTCLIP: d\1 is the next of the four, 0 to \2
VTCLIP            MACRO
                  move.w   (a1)+,d\1
                  bpl.s    vt_clip\1
                  moveq    #0,d\1
vt_clip\1:         cmp.w    \2,d\1
                  ble.s    vt_clip\1_ok
                  move.w   \2,d\1
vt_clip\1_ok:
                  ENDM
; VTCOLOR: \1 number   \2 where the colour goes
VTCOLOR           MACRO
vt_\1:            VTOUT    0,1
                  movea.l  pb_intin(a0),a1
                  movea.l  pb_intout(a0),a0
                  move.w   (a1),d0
                  cmp.w    colors(a6),d0
                  bls.s    vt_\1_set
                  moveq    #BLACK,d0
vt_\1_set:        move.w   d0,(a0)
                  move.w   d0,\2(a6)
                  VTEND
                  ENDM

                  VT       none,0,0,opcode_err
                  VT       1,6,45,v_opnwk
                  VT       2,0,0,v_clswk
                  VT       3,0,0,v_clrwk
                  VT       4,0,0,v_updwk
                  VT       5,0,0,v_escape
                  VT       7,0,0,v_pmarker
                  VT       9,0,0,v_fillarea
                  VT       10,0,0,v_cellarray
                  VT       11,0,0,v_gdp
                  VT       12,2,0,vst_height
                  VT       13,0,1,vst_rotation
                  VT       14,0,0,vs_color
                  VT       16,1,0,vsl_width
                  VT       18,0,1,vsm_type
                  VT       19,1,0,vsm_height
                  VT       20,0,1,vsm_color
                  VT       21,0,1,vst_font
                  VT       26,0,4,vq_color
                  VT       27,0,0,vq_cellarray
                  VT       28,0,0,v_locator
                  VT       29,0,2,v_valuator
                  VT       30,0,1,v_choice
                  VT       35,1,5,vql_attributes
                  VT       36,1,3,vqm_attributes
                  VT       37,0,5,vqf_attributes
                  VT       38,2,6,vqt_attributes
                  VT       39,0,2,vst_alignment
                  VT       100,6,45,v_opnvwk
                  VT       101,0,0,v_clsvwk
                  VT       102,6,45,vq_extnd
                  VT       103,0,0,v_contourfill
                  VT       104,0,1,vsf_perimeter
                  VT       105,0,2,v_get_pixel
                  VT       106,0,1,vst_effects
                  VT       107,2,1,vst_point
                  VT       108,0,0,vsl_ends
                  VT       109,0,0,vro_cpyfm
                  VT       110,0,0,vr_trnfm
                  VT       111,0,0,vsc_form
                  VT       112,0,0,vsf_udpat
                  VT       115,0,1,vqin_mode
                  VT       116,4,0,vqt_extent
                  VT       117,3,1,vqt_width
                  VT       118,0,1,vex_timv
                  VT       119,0,1,vst_load_fonts
                  VT       120,0,0,vst_unload_fonts
                  VT       121,0,0,vrt_cpyfm
                  VT       122,0,0,v_show_c
                  VT       124,1,1,vq_mouse
                  VT       125,0,0,vex_butv
                  VT       126,0,0,vex_motv
                  VT       127,0,0,vex_curv
                  VT       130,0,33,vqt_name
                  VT       131,5,2,vqt_fontinfo

                  VTCOLOR  17,l_color             ;vsl_color
                  VTCOLOR  22,t_color             ;vst_color
                  VTCOLOR  25,f_color             ;vsf_color

vt_32:            VTOUT    0,1                    ;vswr_mode
                  movea.l  pb_intin(a0),a1
                  movea.l  pb_intout(a0),a0
                  move.w   (a1),d0
vt_32_set:        move.w   d0,(a0)
                  subq.w   #MD_REPLACE,d0
                  move.w   d0,wr_mode(a6)
                  subq.w   #MD_ERASE-MD_REPLACE,d0
                  bhi.s    vt_32_wrong
                  VTEND
vt_32_wrong:      moveq    #MD_REPLACE,d0
                  bra.s    vt_32_set

vt_15:            VTOUT    0,1                    ;vsl_type
                  movea.l  pb_intin(a0),a1
                  movea.l  pb_intout(a0),a0
                  move.w   (a1),d0
vt_15_set:        move.w   d0,(a0)
                  subq.w   #L_SOLID,d0
                  move.w   d0,l_style(a6)
                  subq.w   #L_USER_DEF-L_SOLID,d0
                  bhi.s    vt_15_wrong
                  VTEND
vt_15_wrong:      moveq    #L_SOLID,d0
                  bra.s    vt_15_set

vt_113:           VTOUT    0,0                    ;vsl_udsty
                  movea.l  pb_intin(a0),a1
                  move.w   (a1),l_udstyle(a6)
                  VTEND

vt_23:            VTOUT    0,1                    ;vsf_interior
                  movea.l  pb_intin(a0),a1
                  move.w   (a1),d0
                  cmpi.w   #F_HATCH,d0
                  bhi.s    vt_23_other
                  movea.l  pb_intout(a0),a0
                  move.w   d0,(a0)
                  move.w   d0,f_interior(a6)
                  lea      f_planes(a6),a0
                  clr.w    (a0)
                  add.w    d0,d0
                  add.w    d0,d0
                  lea      f_fill0(a6),a1         ;f_fill0 to f_fill3
                  movea.l  0(a1,d0.w),a1
                  subq.w   #F_PATTERN*4,d0
                  bcs.s    vt_23_set
                  move.w   f_style(a6),d0
                  subq.w   #1,d0
                  lsl.w    #5,d0
                  adda.w   d0,a1
vt_23_set:        move.l   a1,-(a0)               ;f_pointer
                  VTEND
vt_23_other:      jsr      vsf_interior
                  VTEND

vt_24:            VTOUT    0,1                    ;vsf_style
                  cmpi.w   #F_SOLID,f_interior(a6)
                  bhi.s    vt_24_other
                  movea.l  pb_intin(a0),a1
                  movea.l  pb_intout(a0),a0
                  move.w   (a1),d0
                  move.w   d0,(a0)
                  move.w   d0,f_style(a6)
                  VTEND
vt_24_other:      jsr      vsf_style
                  VTEND

; The three calls that the AES makes all the time while it waits for something to happen.
vt_33:            VTOUT    0,1                    ;vsin_mode
                  movea.l  pb_intin(a0),a1
                  cmpi.l   #I_KEYBOARD<<16+I_SAMPLE,(a1)
                  bne.s    vt_33_other
                  movea.l  pb_intout(a0),a1
                  move.w   #I_SAMPLE,(a1)
                  bset     #I_KEYBOARD-1,input_mode(a6)
                  VTEND
vt_33_other:      jsr      vsin_mode
                  VTEND

vt_31:            VTOUT    0,0                    ;v_string: see input.s
                  btst     #I_KEYBOARD-1,input_mode(a6)
                  beq.s    vt_31_other
                  dc.w     $0cb8                  ;cmpi.l #address,($b4).w: the BIOS trap (init_string in input.s puts these in)
vstr_bios:        dc.l     -1
                  dc.w     $b4
                  bne.s    vt_31_other
                  dc.w     $0cb8                  ;cmpi.l #address,($526).w: the routine for Bconstat(2)
vstr_stat:        dc.l     -1
                  dc.w     $51e+CON*4
                  bne.s    vt_31_other
                  dc.w     $327c                  ;movea.w #address,a1: its buffer
vstr_iorec:       dc.w     0
                  move.w   6(a1),d0               ;the two ends of the keyboard buffer
                  cmp.w    8(a1),d0
                  bne.s    vt_31_other
                  VTEND                           ;nothing there
vt_31_other:      jsr      v_string
                  VTEND

; The mouse is hidden already: only counted. And the clipping rectangle, as in control.s
vt_123:           VTOUT    0,0                    ;v_hide_c
                  tst.w    bitmap_width(a6)
                  bne.s    vt_123_other
                  tst.w    (M_HID_CNT).w
                  beq.s    vt_123_other
                  addq.w   #1,(M_HID_CNT).w
                  VTEND
vt_123_other:     jsr      v_hide_c
                  VTEND

vt_129:           VTOUT    0,0                    ;vs_clip
                  tst.w    bitmap_width(a6)
                  bne      vt_129_other
                  movea.l  pb_intin(a0),a1
                  move.w   (a1),d0
                  beq      vt_129_other
                  move.w   d0,(CLIP).w
                  movea.l  pb_ptsin(a0),a1
                  movem.l  d1-d3,-(sp)
                  lea      (DEV_TAB0).w,a0
                  VTCLIP   0,(a0)
                  VTCLIP   1,(DEV_TAB1).w
                  VTCLIP   2,(a0)
                  VTCLIP   3,(DEV_TAB1).w
                  cmp.w    d0,d2
                  bge.s    vt_129_y
                  exg      d0,d2
vt_129_y:         cmp.w    d1,d3
                  bge.s    vt_129_set
                  exg      d1,d3
vt_129_set:       movem.w  d0-d3,clip_xmin(a6)
                  movem.w  d0-d3,(XMINCL).w
                  movem.l  (sp)+,d1-d3
                  VTEND
vt_129_other:     jsr      vs_clip
                  VTEND

vt_128:           VTOUT    0,1                    ;vq_key_s
                  movea.l  pb_intout(a0),a1
                  movea.l  key_state,a0
                  moveq    #15,d0
                  and.b    (a0),d0
                  move.w   d0,(a1)
                  VTEND

                  include  'aes68.s'              ;vt_6 v_pline, vt_8 v_gtext, vt_114 vr_recfl
