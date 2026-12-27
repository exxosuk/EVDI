; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; trap030.s - the way into the VDI on a 68020 or 68030 with fast RAM. Part of EVDI. New code, 24 December 2026.
; The start-up code puts a jump to vdi_trap_tt at vdi_trap. The supervisor stack of TOS and the arrays of most programs are in ST-RAM,
; behind the slow bus, where a word takes as long as 25 instructions in the processor. So:
;   - the call works on a stack of its own in fast RAM. Not the functions that call the system or may wait for the user: they go the
;     ordinary way (tt_slow in the table). A call from inside a VDI call (from an interrupt) goes on with the stack it finds;
;   - what has to be read or written in ST-RAM is done one after the other with as little as possible between: a bus cycle that is not
;     asked for in time is lost;
;   - wk_fast holds the workstation for each handle, 0 when it has not been looked up yet. vdi_forget empties it when one is closed.
;   d0.w 115   d1.l pblock     At the functions: a0 pblock   a1 contrl   a6 workstation

	mc68020

; The handler itself when we are in front of the AES (take_front in evdi.s): the test for the VDI's number, and then straight on. From front_tt to the jump to the function it is
; 64 bytes, four lines of the cache.
	CNOP     244,256                          ; front_tt at the start of the instruction cache; what is called most stands behind it (TTPLACE)
	dc.b     'XBRA','EVDI'
old_front_tt:	dc.l     0
front_tt:
	cmp.w    #115,d0
	bne.s    front_tt_old
vdi_trap_tt:
	move.l   sp,d0
	cmp.l    #tt_stack,d0
	bcc.s    tt_nested
tt_switch:
	lea      tt_stack_top,sp                  ; (the start-up code puts this address on a long)
tt_there:
	movem.l  d0/a0-a1/a6,-(sp)
	movea.l  d1,a0                            ; pblock
	movea.l  (a0),a1                          ; contrl
	move.w   (a1),d0                          ; function
	movea.w  v_handle(a1),a6
	cmpi.w   #VQT_FONTINFO,d0
	bhi.s    tt_slow
	cmpa.w   #MAX_HANDLES,a6                  ; (a negative one is a large number here)
	bhi.s    tt_slow
	movea.l  wk_fast(pc,a6.l*4),a6
	tst.l    a6
	beq.s    tt_lookup
tt_known:
	move.w   tt_jump(pc,d0.w*2),d0
	jmp      tt_jump(pc,d0.w)
front_tt_old:
	move.l   old_front_tt(pc),-(sp)
	rts
tt_nested:
	cmp.l    #tt_stack_top,d0
	bls.s    tt_there
	bra.s    tt_switch
tt_lookup:                                        ; not used before, or closed
	move.w   v_handle(a1),d0
	lea      wk_tab0,a6
	movea.l  0(a6,d0.w*4),a6
	tst.w    wk_handle(a6)
	bmi.s    tt_slow
	lea      wk_fast(pc),a0
	move.l   a6,0(a0,d0.w*4)
	DCCLEAR  d0
	movea.l  d1,a0
	move.w   (a1),d0
	bra.s    tt_known
tt_slow:                                          ; everything that is not usual
	movem.l  (sp)+,d0/a0-a1/a6
	movea.l  d0,sp
	jsr      vdi_entry
	rte
	AL4
wk_fast:	dcb.l    MAX_HANDLES+1,0

; a workstation is gone (vdi_forget in trap68.s). All registers kept
tt_forget:
	tst.w    cpu020
	beq.s    tt_forget_none
	movem.l  d0/a0,-(sp)
	lea      wk_fast(pc),a0
	move.w   #MAX_HANDLES,d0
tt_forget_loop:
	clr.l    (a0)+
	dbra     d0,tt_forget_loop
	DCCLEAR  d0
	movem.l  (sp)+,d0/a0
tt_forget_none:
	rts

T	MACRO
	dc.w     \1-tt_jump
	ENDM
tt_jump:
	T        tt_slow                          ; 0
	T        tt_slow
	T        tt_slow
	T        tt_3
	T        tt_slow
	T        tt_slow
	T        tt_6
	T        tt_7
	T        tt_8
	T        tt_9
	T        tt_10                            ; 10
	T        tt_11
	T        tt_12
	T        tt_13
	T        tt_14
	T        tt_15
	T        tt_16
	T        tt_17
	T        tt_18
	T        tt_19
	T        tt_20                            ; 20
	T        tt_21
	T        tt_22
	T        tt_23
	T        tt_24
	T        tt_25
	T        tt_26
	T        tt_27
	T        tt_slow
	T        tt_slow
	T        tt_slow                          ; 30
	T        tt_31
	T        tt_32
	T        tt_33
	T        tt_slow
	T        tt_35
	T        tt_36
	T        tt_37
	T        tt_38
	T        tt_39
	REPT     60                               ; 40
	T        tt_slow
	ENDR
	T        tt_slow                          ; 100
	T        tt_slow
	T        tt_102
	T        tt_103
	T        tt_104
	T        tt_105
	T        tt_106
	T        tt_107
	T        tt_108
	T        tt_109
	T        tt_110                           ; 110
	T        tt_111
	T        tt_112
	T        tt_113
	T        tt_114
	T        tt_115
	T        tt_116
	T        tt_117
	T        tt_slow
	T        tt_slow
	T        tt_slow                          ; 120
	T        tt_121
	T        tt_122
	T        tt_123
	T        tt_124
	T        tt_slow
	T        tt_slow
	T        tt_slow
	T        tt_128
	T        tt_129
	T        tt_130                           ; 130
	T        tt_131

; TTOUT: the numbers for contrl: \1 points, \2 words   TTEND: back to the caller
TTOUT	MACRO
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
TTEND	MACRO
	movem.l  (sp)+,d0/a0-a1/a6
	movea.l  d0,sp
	moveq    #0,d0
	rte
	ENDM
; TTPLACE: the next 192 bytes do not push front_tt out of the instruction cache of a 68030 (256 bytes, each address has its one place in it)
TTPLACE	MACRO
	CNOP     64,256
	ENDM
; TT: \1 number   \2/\3 numbers for contrl   \4 function
TT	MACRO                                     ; (24 bytes: on 8, so that they are never in three lines of the cache)
	CNOP     0,8
tt_\1:	TTOUT    \2,\3
	jsr      \4
	TTEND
	ENDM
; TTCOLOR: \1 number   \2 where the colour goes   \3 1 for text: the way for it is to be looked at again (quick030.s), but only when it is another colour
TTCOLOR	MACRO
	AL16
tt_\1:	TTOUT    0,1
	movea.l  pb_intin(a0),a1
	movea.l  pb_intout(a0),a0
	move.w   (a1),d0
	cmp.w    colors(a6),d0
	bls.s    tt_\1_set
	moveq    #BLACK,d0
tt_\1_set:
	move.w   d0,(a0)
	IFD      FALCON
	IFNC     "\3",""
	cmp.w    \2(a6),d0
	beq.s    tt_\1_same
	clr.w    t_route(a6)
	ENDC
	ENDC
	move.w   d0,\2(a6)
tt_\1_same:
	TTEND
	ENDM

	TT       3,0,0,v_clrwk
	TT       6,0,0,v_pline                    ; (on a Falcon without fast RAM tq_6, qline030.s: bt_setup changes the table)
	TT       7,0,0,v_pmarker
	TT       8,0,0,v_gtext                    ; (there tq_8, quick030.s)
	TT       9,0,0,v_fillarea
	TT       10,0,0,v_cellarray
	TT       11,0,0,v_gdp
	TT       12,2,0,vst_height
	TT       13,0,1,vst_rotation
	TT       14,0,0,vs_color
	TT       16,1,0,vsl_width
	TT       18,0,1,vsm_type
	TT       19,1,0,vsm_height
	TT       20,0,1,vsm_color
	TT       21,0,1,vst_font
	TT       26,0,4,vq_color
	TT       27,0,0,vq_cellarray
	TT       35,1,5,vql_attributes
	TT       36,1,3,vqm_attributes
	TT       37,0,5,vqf_attributes
	TT       38,2,6,vqt_attributes
	TT       39,0,2,vst_alignment
; vq_extnd as in the drivers (get_extndinfo, get_opnwkinfo), the Line-A variables out of ST-RAM in one go
	AL16
tt_102:	TTOUT    6,45
	movea.l  pb_intin(a0),a1
	move.w   (a1),d0
	cmpi.w   #2,d0
	beq      tt_102_other                     ; vq_scrninfo
	tst.l    device_drvr(a6)
	beq      tt_102_other
	movem.l  d1-d7/a2-a5,-(sp)
	movem.l  pb_intout(a0),a0-a1
	tst.w    d0
	beq      tt_102_open
	lea      INQ_TAB.w,a2
	movem.l  (a2)+,d0-d7/a3-a5                ; 45 words
	movem.l  d0-d7/a3-a5,(a0)
	movem.l  (a2)+,d0-d7/a3-a5
	movem.l  d0-d7/a3-a5,44(a0)
	move.w   (a2),88(a0)
	move.w   #1,38(a0)                        ; [19]: clipping on
	movea.l  nvdi_ext_wo_ptr,a2
	lea      90+8(a2),a2
	move.l   clip_xmin(a6),(a1)+              ; [45] to [48]
	move.l   clip_xmax(a6),(a1)+
	REPT     4                                ; [49] to [56]
	move.l   (a2)+,(a1)+
	ENDR
	movem.l  (sp)+,d1-d7/a2-a5
	TTEND
; The answers of v_opnwk stand among the Line-A variables, 57 words in ST-RAM. A copy of them is kept in the program; the size of the screen is looked at each time, and whoever
; writes them in here (control.s, follow.s) clears it.
tt_102_open:
	lea      wo_copy,a2
	move.l   DEV_TAB.w,d0
	cmp.l    (a2),d0
	bne.s    tt_102_read
tt_102_give:
	movem.l  (a2)+,d0-d7/a3-a5                ; 45 words
	movem.l  d0-d7/a3-a5,(a0)
	movem.l  (a2)+,d0-d7/a3-a5
	movem.l  d0-d7/a3-a5,44(a0)
	move.w   (a2),88(a0)
	movem.l  4(a2),d0-d5                      ; 12 words
	movem.l  d0-d5,(a1)
	movem.l  (sp)+,d1-d7/a2-a5
	TTEND
tt_102_read:
	lea      DEV_TAB.w,a3
	moveq    #45-1,d0
tt_102_word:
	move.w   (a3)+,(a2)+
	dbra     d0,tt_102_word
	addq.l   #2,a2
	lea      SIZ_TAB.w,a3
	moveq    #12-1,d0
tt_102_size:
	move.w   (a3)+,(a2)+
	dbra     d0,tt_102_size
	lea      wo_copy,a2
	bra.s    tt_102_give
	BSS
	AL16
wo_copy:	ds.w     45+1+12
	TEXT
tt_102_other:
	jsr      vq_extnd
	TTEND
	TT       103,0,0,v_contourfill
	TT       104,0,1,vsf_perimeter
	TT       105,0,2,v_get_pixel
	TT       106,0,1,vst_effects
	TT       107,2,1,vst_point
	TT       108,0,0,vsl_ends
	TT       109,0,0,vro_cpyfm
	TT       110,0,0,vr_trnfm
	TT       111,0,0,vsc_form
	TT       112,0,0,vsf_udpat
	TT       114,0,0,vr_recfl                 ; (there, and in true colour, tq_114, qbox030.s)
	TT       115,0,1,vqin_mode
	TT       116,4,0,vqt_extent
	TT       117,3,1,vqt_width
	TT       121,0,0,vrt_cpyfm
	TT       122,0,0,v_show_c
	TT       124,1,1,vq_mouse
	TT       130,0,33,vqt_name
	TT       131,5,2,vqt_fontinfo

	TTPLACE
	TTCOLOR  17,l_color                       ; vsl_color
	TTCOLOR  22,t_color,1                     ; vst_color
	TTCOLOR  25,f_color                       ; vsf_color

	TTPLACE
tt_32:	TTOUT    0,1                              ; vswr_mode
	movea.l  pb_intin(a0),a1
	movea.l  pb_intout(a0),a0
	move.w   (a1),d0
tt_32_set:
	move.w   d0,(a0)
	subq.w   #MD_REPLACE,d0
	IFD      FALCON
	cmp.w    wr_mode(a6),d0                   ; another one? then text takes another way (quick030.s)
	beq.s    tt_32_same
	clr.w    t_route(a6)
	ENDC
	move.w   d0,wr_mode(a6)
	subq.w   #MD_ERASE-MD_REPLACE,d0
	bhi.s    tt_32_wrong
tt_32_same:
	TTEND
tt_32_wrong:
	moveq    #MD_REPLACE,d0
	bra.s    tt_32_set

	AL16
tt_15:	TTOUT    0,1                              ; vsl_type
	movea.l  pb_intin(a0),a1
	movea.l  pb_intout(a0),a0
	move.w   (a1),d0
tt_15_set:
	move.w   d0,(a0)
	subq.w   #L_SOLID,d0
	move.w   d0,l_style(a6)
	subq.w   #L_USER_DEF-L_SOLID,d0
	bhi.s    tt_15_wrong
	TTEND
tt_15_wrong:
	moveq    #L_SOLID,d0
	bra.s    tt_15_set

	AL16
tt_113:	TTOUT    0,0                              ; vsl_udsty
	movea.l  pb_intin(a0),a1
	move.w   (a1),l_udstyle(a6)
	TTEND

	TTPLACE
tt_23:	TTOUT    0,1                              ; vsf_interior
	movea.l  pb_intin(a0),a1
	movea.l  pb_intout(a0),a0
	move.w   (a1),d0
	cmpi.w   #F_HATCH,d0
	bhi.s    tt_23_other
	move.w   d0,(a0)
	move.w   d0,f_interior(a6)
	clr.w    f_planes(a6)
	movea.l  f_fill0(a6,d0.w*4),a1            ; f_fill0 to f_fill3
	subq.w   #F_PATTERN,d0
	bcs.s    tt_23_set
	move.w   f_style(a6),d0
	subq.w   #1,d0
	lsl.w    #5,d0
	adda.w   d0,a1
tt_23_set:
	move.l   a1,f_pointer(a6)
	TTEND
tt_23_other:
	movea.l  d1,a0
	jsr      vsf_interior
	TTEND

	AL16
tt_24:	TTOUT    0,1                              ; vsf_style
	cmpi.w   #F_SOLID,f_interior(a6)
	bhi.s    tt_24_other
	movea.l  pb_intin(a0),a1
	movea.l  pb_intout(a0),a0
	move.w   (a1),d0
	move.w   d0,(a0)
	move.w   d0,f_style(a6)
	TTEND
tt_24_other:
	jsr      vsf_style
	TTEND

; The three calls that the AES makes all the time while it waits for something to happen.
	TTPLACE
tt_33:	TTOUT    0,1                              ; vsin_mode
	movea.l  pb_intin(a0),a1
	movea.l  pb_intout(a0),a0
	cmpi.l   #I_KEYBOARD<<16+I_SAMPLE,(a1)
	bne.s    tt_33_other
	move.w   #I_SAMPLE,(a0)
	bset     #I_KEYBOARD-1,input_mode(a6)
	TTEND
tt_33_other:
	movea.l  d1,a0
	jsr      vsin_mode
	TTEND

	AL16
tt_31:	TTOUT    0,0                              ; v_string: see input.s
	btst     #I_KEYBOARD-1,input_mode(a6)
	beq.s    tt_31_other
	movea.w  vstr_iorec,a1
	move.l   ($b4).w,d0                       ; the BIOS trap
	movea.l  ($51e+CON*4).w,a0                ; the routine for Bconstat(2)
	movea.l  6(a1),a1                         ; the two ends of the keyboard buffer
	cmp.l    vstr_bios,d0
	bne.s    tt_31_other
	cmpa.l   vstr_stat,a0
	bne.s    tt_31_other
	move.l   a1,d0
	swap     d0
	cmp.w    a1,d0
	bne.s    tt_31_other
	TTEND                                     ; nothing there
tt_31_other:                                      ; it calls the BIOS and may wait: not on this stack
	bra      tt_slow

; The mouse is hidden already: only counted. And the clipping rectangle, as in control.s
	TTPLACE
tt_123:	TTOUT    0,0                              ; v_hide_c
	tst.w    bitmap_width(a6)
	bne.s    tt_123_other
	move.w   (M_HID_CNT).w,d0
	beq.s    tt_123_other
	addq.w   #1,d0
	move.w   d0,(M_HID_CNT).w
	TTEND
tt_123_other:
	jsr      v_hide_c
	TTEND

TTCLIP	MACRO                                     ; \1 one of the four, 0 to \2
	tst.w    \1
	bpl.s    .a\@
	moveq    #0,\1
.a\@:	cmp.w    \2,\1
	ble.s    .b\@
	move.w   \2,\1
.b\@:
	ENDM
	AL16
tt_129:	TTOUT    0,0                              ; vs_clip
	tst.w    bitmap_width(a6)
	bne.s    tt_129_other
	movea.l  pb_intin(a0),a1
	move.w   (a1),d0
	beq.s    tt_129_other
	movem.l  d1-d5,-(sp)
	movea.l  pb_ptsin(a0),a0
	movem.w  (a0),d1-d4
	movem.w  (DEV_TAB0).w,a0-a1               ; DEV_TAB0, DEV_TAB1
	move.w   d0,(CLIP).w
	move.w   a0,d5
	TTCLIP   d1,d5
	TTCLIP   d3,d5
	move.w   a1,d5
	TTCLIP   d2,d5
	TTCLIP   d4,d5
	cmp.w    d1,d3
	bge.s    tt_129_y
	exg      d1,d3
tt_129_y:
	cmp.w    d2,d4
	bge.s    tt_129_set
	exg      d2,d4
tt_129_set:
	movem.w  d1-d4,(XMINCL).w
	movem.w  d1-d4,clip_xmin(a6)
	movem.l  (sp)+,d1-d5
	TTEND
tt_129_other:
	movea.l  d1,a0
	jsr      vs_clip
	TTEND

	AL16
tt_128:	TTOUT    0,1                              ; vq_key_s
	movea.l  pb_intout(a0),a1
	movea.l  key_state,a0
	moveq    #15,d0
	and.b    (a0),d0
	move.w   d0,(a1)
	TTEND

	mc68000
