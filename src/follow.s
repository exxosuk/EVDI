; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; follow.s - a program changes the resolution with Setscreen and goes on drawing. Part of EVDI. New code, 26 December 2026.
; Started from a medium resolution desktop, a program calls Setscreen(-1,-1,0) and then draws in low resolution, with the workstation it
; had or with Line-A. TOS looks at the Line-A variables for everything it draws and so
; is in the new resolution at once. Here every workstation has the routines of its driver, and there is a driver for each number of
; planes. The original went on drawing with the old one and did not carry out Line-A calls at all. (NVDI 5.03 goes on with the old one as
; well, but leaves such Line-A calls to TOS.)
;
; Now Setscreen puts a jump into an instruction that every VDI call comes to (follow_arm); the next VDI call then finds out what has changed
; (follow_screen), gives the workstations their new routines and puts the instruction back. While nobody changes the resolution nothing
; is asked and nothing takes any time. Line-A has a question of its own already (linea.s, planes_changed).
; What TOS leaves alone stays as it is here too: palette, clipping, what v_opnvwk and vq_extnd give back.

; from new_xbios (evdi.s): Setscreen is about to set another resolution.  d0/a0-a1 changed
follow_arm:       tst.w    follow_on
                  bne.s    follow_a_exit
                  move.w   #1,follow_on
                  lea      vdi_trap,a1
                  cmpi.l   #vdi_trap_tt,2(a1)     ;the short way in of trap030.s? front_tt runs straight into it and never comes to vdi_trap
                  bne.s    follow_a_there
                  lea      vdi_trap_tt,a1
follow_a_there:   move.l   a1,follow_at
                  lea      follow_code,a0
                  move.l   (a1),(a0)+
                  move.w   4(a1),(a0)
                  move.w   #$4ef9,(a1)            ;jmp follow_vdi
                  move.l   #follow_vdi,2(a1)
                  jsr      clear_cpu_caches
follow_a_exit:    rts

; the first VDI call after that. All registers and the stack as at vdi_trap
follow_vdi:       movem.l  d0-d7/a0-a6,-(sp)
                  bsr.s    follow_screen
                  movem.l  (sp)+,d0-d7/a0-a6
                  jmp      vdi_trap

; is PLANES (Line-A) what the video chip shows?  Z set: yes.  d0-d1/a0-a2 changed
follow_real:
                  IFD      GFX
                  moveq    #0,d0
                  tst.w    gfx_on
                  bne.s    follow_r_exit
                  ENDC
                  IFD      FALCON
                  cmpi.w   #FALCON_VIDEO,nvdi_cookie_VDO
                  bne.s    follow_r_st
                  move.w   #-1,-(sp)
                  move.w   #VSETMODE,-(sp)
                  trap     #14
                  addq.l   #4,sp
                  moveq    #7,d1
                  and.w    d0,d1
                  moveq    #1,d0
                  lsl.w    d1,d0                  ;1, 2, 4, 8, 16
                  bra.s    follow_r_cmp
follow_r_st:
                  ENDC
                  move.b   (sshiftmd).w,d1
                  moveq    #4,d0
                  lsr.w    d1,d0                  ;4, 2, 1
follow_r_cmp:     sub.w    (PLANES).w,d0
follow_r_exit:    tst.w    d0
                  rts

; is there another driver to be used now?  All registers can be changed
follow_screen:    tst.w    follow_on
                  beq.s    follow_look            ;(called by Line-A)
                  clr.w    follow_on
                  movea.l  follow_at,a1
                  lea      follow_code,a0
                  move.l   (a0)+,(a1)
                  move.w   (a0),4(a1)
                  jsr      clear_cpu_caches
follow_look:      lea      screen_driver,a3
                  move.l   driver_addr(a3),d0
                  beq.s    follow_exit            ;(no driver yet)
                  IFD      FALCON
                  cmpi.w   #FALCON_VIDEO,nvdi_cookie_VDO
                  bne.s    follow_st
                  move.w   #-1,-(sp)
                  move.w   #VSETMODE,-(sp)        ;which one now?
                  trap     #14
                  addq.l   #4,sp
                  cmp.w    nvdi_struct+_nvdi_modecode,d0
                  beq.s    follow_exit
                  move.w   d0,nvdi_struct+_nvdi_modecode
                  bra.s    follow_change
follow_st:
                  ENDC
                  movea.l  driver_addr(a3),a0
                  move.w   DRVR_planes(a0),d0
                  cmp.w    (PLANES).w,d0
                  bne.s    follow_change
follow_exit:      rts

follow_change:    clr.l    wo_copy                 ;trap030.s
                  lea      follow_keep,a1         ;the driver fills these when it starts
                  lea      DEV_TAB.w,a0
                  moveq    #45-1,d0
follow_k1:        move.w   (a0)+,(a1)+
                  dbra     d0,follow_k1
                  lea      SIZ_TAB.w,a0
                  moveq    #12-1,d0
follow_k2:        move.w   (a0)+,(a1)+
                  dbra     d0,follow_k2
                  lea      INQ_TAB0.w,a0
                  moveq    #45-1,d0
follow_k3:        move.w   (a0)+,(a1)+
                  dbra     d0,follow_k3
                  move.w   #1,nvdi_follow         ;for the drivers: leave the palette alone
                  moveq    #1,d0                  ;another number of planes
                  jsr      unload_scr_drvr
                  jsr      load_scr_drvr
                  clr.w    nvdi_follow
                  lea      follow_keep,a1
                  lea      DEV_TAB.w,a0
                  moveq    #45-1,d0
follow_b1:        move.w   (a1)+,(a0)+
                  dbra     d0,follow_b1
                  lea      SIZ_TAB.w,a0
                  moveq    #12-1,d0
follow_b2:        move.w   (a1)+,(a0)+
                  dbra     d0,follow_b2
                  lea      INQ_TAB0.w,a0
                  moveq    #45-1,d0
follow_b3:        move.w   (a1)+,(a0)+
                  dbra     d0,follow_b3

; every workstation that is open and draws on the screen, Line-A's first
                  lea      wk_tab0,a2
                  move.w   #MAX_HANDLES,d3
follow_wk:        move.l   (a2)+,d0
                  beq.s    follow_next
                  movea.l  d0,a6
                  tst.w    wk_handle(a6)          ;closed?
                  bmi.s    follow_next
                  tst.w    bitmap_width(a6)       ;a bitmap in memory stays what it is
                  bne.s    follow_next
                  movem.l  clip_xmin(a6),d4-d5    ;(both corners)
                  moveq    #0,d7                  ;was it the whole screen?
                  tst.l    d4
                  bne.s    follow_wk_clip
                  cmp.l    res_x(a6),d5
                  bne.s    follow_wk_clip
                  moveq    #1,d7
follow_wk_clip:
                  movea.l  driver_addr(a3),a4
                  move.l   DRVR_colors(a4),bitmap_colors(a6)
                  move.w   DRVR_planes(a4),bitmap_planes(a6)
                  move.w   DRVR_format(a4),bitmap_format(a6)
                  move.w   DRVR_flags(a4),bitmap_flags(a6)
                  movea.l  driver_offscreen(a3),a5
                  move.l   a5,bitmap_drvr(a6)
                  movem.l  d3-d5/d7/a2-a4,-(sp)
                  moveq    #0,d1                  ;(no parameter block)
                  movea.l  DRIVER_code(a5),a0
                  movea.l  DRVR_wk_init(a0),a0
                  jsr      (a0)                   ;the routines of the new driver
                  movem.l  (sp),d3-d5/d7/a2-a4
                  moveq    #0,d1
                  movea.l  DRVR_wk_init(a4),a0
                  jsr      (a0)
                  movem.l  (sp)+,d3-d5/d7/a2-a4
                  tst.w    d7                     ;not clipped before: not clipped now either (wk_init has set the whole of the new screen)
                  bne.s    follow_wk_all
                  movem.l  d4-d5,clip_xmin(a6)
follow_wk_all:
                  clr.w    t_plain(a6)            ;to be looked at again (td_look in textfast.s)
                  TFORGET
follow_next:      dbra     d3,follow_wk
                  movea.l  linea_wk_ptr,a6        ;Line-A has a bit for every plane, whatever the VDI thinks of the number of pens
                  move.w   (PLANES).w,d0
                  moveq    #1,d1
                  lsl.w    d0,d1
                  subq.w   #1,d1
                  move.w   d1,colors(a6)
                  jsr      vdi_forget
                  tst.w    cpu020
                  bne.s    follow_done
                  move.w   blit68,d0
                  jsr      rec_setup              ;aes68.s has the number of planes in its instructions
follow_done:      rts

                  BSS
                  AL4
follow_keep:      ds.w     45+12+45
follow_at:        ds.l     1                      ;where the jump is
follow_code:      ds.w     3                      ;what belongs there
follow_on:        ds.w     1
                  TEXT
