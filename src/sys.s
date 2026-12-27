; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; sys.s - memory, driver and bitmap handling for the standalone VDI.
; Part of EVDI. Replaces the original's tos.s, drivers.c, init_res.c, filediv.c and setup.c.
; New code, 24 Dec 2026, written to the same interfaces (Pure C: pointers in a0/a1, numbers in d0-d2, result in d0/a0,
; d3-d7/a2-a6 kept). Differences: the drivers are built into the program and never loaded or freed.

                  TEXT

;void *Malloc_sys( LONG len )     d0.l length -> d0.l/a0.l address or 0. Keeps d1-d2/a1-a2.
;The block starts on 16 (TOS gives any even address, and on an odd word every long in a workstation costs a 68030 two bus cycles). TOS's own address is in front of it.
;TT-RAM is preferred where the system has Mxalloc. The memory belongs to the calling program, as with TOS's own VDI.
Malloc_sys:       movem.l  d1-d2/a1-a2,-(sp)
                  moveq    #20,d1
                  add.l    d1,d0
                  tst.b    has_mxalloc
                  beq.s    malloc_old
                  move.w   #3,-(sp)               ;TT-RAM preferred
                  move.l   d0,-(sp)
                  move.w   #68,-(sp)              ;Mxalloc
                  trap     #1
                  addq.l   #8,sp
                  bra.s    malloc_exit
malloc_old:       move.l   d0,-(sp)
                  move.w   #72,-(sp)              ;Malloc
                  trap     #1
                  addq.l   #6,sp
malloc_exit:      movea.l  d0,a0
                  move.l   d0,d1
                  beq.s    malloc_none
                  add.l    #19,d1
                  and.w    #$fff0,d1
                  movea.l  d1,a0
                  move.l   d0,-4(a0)
                  move.l   a0,d0
malloc_none:      movem.l  (sp)+,d1-d2/a1-a2
                  rts

;WORD Mfree_sys( void *addr )     a0.l address (from Malloc_sys) -> d0.w. Keeps d1-d2/a0-a2.
Mfree_sys:        movem.l  d1-d2/a0-a2,-(sp)
                  move.l   -4(a0),-(sp)
                  move.w   #73,-(sp)
                  trap     #1
                  addq.l   #6,sp
                  movem.l  (sp)+,d1-d2/a0-a2
                  rts

Mshrink_sys:                                      ;only referenced by an unused routine
load_file:                                        ;loading files is not supported here
load_prg:         suba.l   a0,a0
                  moveq    #0,d0
                  rts

;DRVR_HEADER *load_ATARI_driver( WORD shiftmode )      d0.w ST resolution 0-2 -> a0.l driver
load_ATARI_driver:
                  IFD      GFX
                  tst.w    gfx_on                 ;gfx.s
                  beq.s    load_st_driver
                  lea      drv_gfx256,a0
                  move.l   a0,d0
                  rts
load_st_driver:
                  ENDC
                  IFD      FALCON
                  cmpi.w   #FALCONMDS,d0          ;a Falcon: the number of planes is in the lowest bits of the mode
                  bne.s    load_st_only
                  moveq    #7,d0
                  and.w    nvdi_struct+_nvdi_modecode,d0
                  add.w    d0,d0
                  add.w    d0,d0
                  lea      flc_drivers(pc),a0
                  movea.l  0(a0,d0.w),a0
                  move.l   a0,d0
                  rts
flc_drivers:      dc.l     drv_mfa2,drv_mfa4,drv_mfa16,drv_mfa256,drv_mfa32k,drv_mfa32k,drv_mfa32k,drv_mfa32k
load_st_only:
                  ENDC
                  add.w    d0,d0
                  add.w    d0,d0
                  lea      scr_drivers(pc),a0
                  movea.l  0(a0,d0.w),a0
                  move.l   a0,d0
                  rts
scr_drivers:      dc.l     drv_mfa16,drv_mfa4,drv_mfa2

;WORD init_NOD_drivers( void )    builds the list of the three offscreen drivers and starts the mono one.
init_NOD_drivers: movem.l  d3/a2-a3,-(sp)
                  lea      nod_list,a1
                  lea      nod_codes(pc),a2
                  move.l   a1,OFFSCREEN_ptr
                  move.w   #NOD_COUNT,OFFSCREEN_count
                  moveq    #NOD_COUNT-1,d3
init_nod_loop:    movea.l  (a2)+,a3
                  lea      sizeof_DRIVER(a1),a0
                  move.l   a0,DRIVER_next(a1)
                  move.l   a3,DRIVER_code(a1)
                  clr.w    DRIVER_used(a1)
                  move.l   DRVR_colors(a3),DRIVER_info+ORGANISATION_colors(a1)
                  move.l   DRVR_planes(a3),DRIVER_info+ORGANISATION_planes(a1)  ;planes and format
                  move.w   DRVR_flags(a3),DRIVER_info+ORGANISATION_flags(a1)
                  movem.l  d3/a0-a3,-(sp)
                  lea      nvdi_struct,a0
                  move.l   a1,-(sp)
                  movea.l  DRVR_init(a3),a2
                  jsr      (a2)                   ;LONG init( nvdi_struct ): length of its workstation
                  movea.l  (sp)+,a1
                  move.l   d0,DRIVER_wk_len(a1)
                  movem.l  (sp)+,d3/a0-a3
                  movea.l  a0,a1
                  dbra     d3,init_nod_loop
                  clr.l    DRIVER_next-sizeof_DRIVER(a1)   ;end of the list
                  lea      drv_off002,a0
                  bsr      init_mono_NOD
                  moveq    #1,d0
                  movem.l  (sp)+,d3/a2-a3
                  rts
nod_codes:        dc.l     drv_off002,drv_off004ip,drv_off016ip
                  IFD      GFX
                  dc.l     drv_off256pk
                  ENDC
                  IFD      FALCON
                  dc.l     drv_off256ip,drv_off32kfl
                  ENDC
NOD_COUNT         EQU      (*-nod_codes)/4

;DRIVER *load_NOD_driver( ORGANISATION *info )         a0.l -> a0.l driver or 0
load_NOD_driver:  move.l   OFFSCREEN_ptr,d0
load_nod_loop:    beq.s    load_nod_none
                  movea.l  d0,a1
                  move.l   ORGANISATION_colors(a0),d1
                  cmp.l    DRIVER_info+ORGANISATION_colors(a1),d1
                  bne.s    load_nod_next
                  move.l   ORGANISATION_planes(a0),d1                   ;planes and format
                  cmp.l    DRIVER_info+ORGANISATION_planes(a1),d1
                  bne.s    load_nod_next
                  move.w   ORGANISATION_flags(a0),d1
                  move.w   DRIVER_info+ORGANISATION_flags(a1),d2
                  and.w    d1,d2
                  cmp.w    d1,d2                  ;all wanted flags there?
                  beq.s    load_nod_found
load_nod_next:    move.l   DRIVER_next(a1),d0
                  bra.s    load_nod_loop
load_nod_found:   addq.w   #1,DRIVER_used(a1)
                  movea.l  a1,a0
                  move.l   a0,d0
                  rts
load_nod_none:    suba.l   a0,a0
                  moveq    #0,d0
                  rts

;WORD unload_NOD_driver( DRIVER *drv )                 a0.l
unload_NOD_driver: subq.w  #1,DRIVER_used(a0)
                  moveq    #1,d0
                  rts

;WK *create_bitmap( DEVICE_DRIVER *device_driver, WK *dev_wk, MFDB *fdb, WORD *intin )
;a0.l device_driver, a1.l dev_wk, 4(sp) fdb, 8(sp) intin -> a0.l workstation or 0
create_bitmap:    movem.l  d3-d7/a2-a6,-(sp)
                  movea.l  a0,a4                  ;device_driver
                  movea.l  a1,a5                  ;dev_wk
                  movea.l  4+40(sp),a3            ;fdb
                  movea.l  8+40(sp),a2            ;intin
                  lea      -sizeof_ORGANISATION(sp),sp
                  move.l   15*2(a2),ORGANISATION_colors(sp)
                  move.w   17*2(a2),ORGANISATION_planes(sp)
                  move.w   18*2(a2),ORGANISATION_format(sp)
                  move.w   19*2(a2),ORGANISATION_flags(sp)
                  clr.l    ORGANISATION_reser(sp)
                  clr.w    ORGANISATION_reser+4(sp)

                  tst.l    ORGANISATION_colors(sp)   ;special layout asked for?
                  bne.s    crbm_planes
                  movea.l  driver_addr(a4),a0
                  move.w   fd_nplanes(a3),d0
                  beq.s    crbm_as_screen
                  cmp.w    DRVR_planes(a0),d0
                  bne.s    crbm_mono
crbm_as_screen:   lea      DRVR_colors(a0),a0     ;same as the screen
                  movea.l  sp,a1
                  moveq    #sizeof_ORGANISATION/2-1,d0
crbm_org:         move.w   (a0)+,(a1)+
                  dbra     d0,crbm_org
crbm_planes:      cmpi.w   #1,ORGANISATION_planes(sp)
                  bne.s    crbm_load
crbm_mono:        move.l   #2,ORGANISATION_colors(sp)
                  move.w   #1,ORGANISATION_planes(sp)
                  move.w   #2,ORGANISATION_format(sp)        ;FORM_ID_PIXPACKED
                  move.w   #1,ORGANISATION_flags(sp)

crbm_load:        movea.l  sp,a0
                  bsr      load_NOD_driver
                  move.l   a0,d7                  ;d7 driver
                  beq      crbm_none
                  move.l   DRIVER_wk_len(a0),d0
                  bsr      create_wk
                  move.l   a0,d6                  ;d6 workstation
                  beq      crbm_no_wk
                  movea.l  d6,a6
                  lea      bitmap_colors(a6),a1
                  movea.l  sp,a0
                  moveq    #sizeof_ORGANISATION/2-1,d0
crbm_info:        move.w   (a0)+,(a1)+
                  dbra     d0,crbm_info

                  move.l   a6,-(sp)               ;wk_init( NULL, drv, bitmap )
                  suba.l   a0,a0
                  movea.l  d7,a1
                  bsr      wk_init
                  addq.l   #4,sp

                  move.l   11*2(a2),d0            ;size given (intin 11/12)?
                  tst.w    11*2(a2)
                  bne.s    crbm_size
                  move.l   res_x(a5),d0           ;as the screen
crbm_size:        move.l   d0,res_x(a6)           ;res_x/res_y
                  move.l   13*2(a2),d0            ;pixel size given (intin 13/14)?
                  tst.w    13*2(a2)
                  bne.s    crbm_pixel
                  move.l   pixel_width(a5),d0
crbm_pixel:       move.l   d0,pixel_width(a6)     ;pixel_width/pixel_height

                  move.w   res_x(a6),d0
                  add.w    #16,d0
                  and.w    #$fff0,d0
                  subq.w   #1,d0
                  move.w   d0,bitmap_dx(a6)
                  move.w   res_y(a6),bitmap_dy(a6)
                  move.l   res_x(a6),clip_xmax(a6)   ;clip_xmax/clip_ymax
                  moveq    #0,d0
                  move.w   res_x(a6),d0
                  addq.l   #1,d0
                  move.w   r_planes(a6),d1
                  addq.w   #1,d1
                  mulu     d1,d0
                  lsr.l    #3,d0
                  move.w   d0,bitmap_width(a6)
                  clr.w    t_plain(a6)
                  TFORGET
                  move.w   res_y(a6),d1
                  addq.w   #1,d1
                  mulu     d1,d0
                  move.l   d0,bitmap_len(a6)
                  move.l   d7,bitmap_drvr(a6)

                  move.l   fd_addr(a3),d0         ;memory supplied by the caller?
                  bne.s    crbm_given
                  move.w   res_x(a6),d0
                  addq.w   #1,d0
                  move.w   d0,fd_w(a3)
                  move.w   res_y(a6),d0
                  addq.w   #1,d0
                  move.w   d0,fd_h(a3)
                  move.w   r_planes(a6),d1
                  addq.w   #1,d1
                  move.w   d1,fd_nplanes(a3)
                  clr.w    fd_stand(a3)
                  moveq    #0,d0
                  move.w   bitmap_width(a6),d0
                  divu     d1,d0
                  lsr.w    #1,d0
                  move.w   d0,fd_wdwidth(a3)
                  move.l   bitmap_len(a6),d0
                  bsr      Malloc_sys
                  move.l   a0,fd_addr(a3)
                  move.l   a0,bitmap_addr(a6)
                  beq.s    crbm_no_mem
                  ori.w    #$8000,bitmap_flags(a6)   ;memory is ours
                  movea.l  a6,a0
                  bsr      clear_bitmap
                  bra.s    crbm_done

crbm_no_mem:      movea.l  a6,a0
                  bsr      delete_wk
crbm_no_wk:       movea.l  d7,a0
                  bsr      unload_NOD_driver
crbm_none:        moveq    #0,d6
crbm_done:        lea      sizeof_ORGANISATION(sp),sp
                  movea.l  d6,a0
                  move.l   d6,d0
                  movem.l  (sp)+,d3-d7/a2-a6
                  rts

crbm_given:       move.l   d0,bitmap_addr(a6)
                  move.w   fd_wdwidth(a3),d0
                  add.w    d0,d0
                  mulu     fd_nplanes(a3),d0
                  move.w   d0,bitmap_width(a6)
                  clr.w    t_plain(a6)
                  TFORGET
                  tst.w    fd_stand(a3)           ;standard format?
                  beq.s    crbm_done
                  lea      -sizeof_MFDB(sp),sp    ;turn it into the screen format
                  movea.l  a3,a0
                  movea.l  sp,a1
                  moveq    #sizeof_MFDB/2-1,d0
crbm_mfdb:        move.w   (a0)+,(a1)+
                  dbra     d0,crbm_mfdb
                  clr.w    fd_stand(sp)
                  move.l   bitmap_len(a6),d0
                  bsr      Malloc_sys
                  move.l   a0,d5                  ;d5 temporary block or 0 (then in place)
                  beq.s    crbm_trans
                  move.l   d5,fd_addr(sp)
crbm_trans:       movea.l  a3,a0
                  movea.l  sp,a1
                  move.l   a6,-(sp)
                  bsr      transform_bitmap       ;( src, des, wk )
                  addq.l   #4,sp
                  tst.l    d5
                  beq.s    crbm_trans_ok
                  move.l   bitmap_len(a6),d0      ;copy back
                  movea.l  d5,a0
                  movea.l  fd_addr(a3),a1
                  bsr      copy_block
                  movea.l  d5,a0
                  bsr      Mfree_sys
crbm_trans_ok:    lea      sizeof_MFDB(sp),sp
                  bra.s    crbm_done

;copy d0.l bytes (even) from a0 to a1
copy_block:       lsr.l    #1,d0
                  bra.s    copy_block_next
copy_block_loop:  move.w   (a0)+,(a1)+
copy_block_next:  subq.l   #1,d0
                  bpl.s    copy_block_loop
                  rts

;WORD delete_bitmap( WK *wk )     a0.l
delete_bitmap:    move.l   a2,-(sp)
                  movea.l  a0,a2
                  movea.l  bitmap_drvr(a2),a0
                  bsr      unload_NOD_driver
                  tst.w    bitmap_flags(a2)       ;bit 15: memory is ours
                  bpl.s    delbm_wk
                  movea.l  bitmap_addr(a2),a0
                  bsr      Mfree_sys
delbm_wk:         movea.l  a2,a0
                  bsr      delete_wk
                  moveq    #1,d0
                  movea.l  (sp)+,a2
                  rts

;WK *create_wk( LONG wk_len )     d0.l -> a0.l workstation or 0, entered in wk_tab and cleared
create_wk:        movem.l  d3-d4/a2,-(sp)
                  move.l   d0,d3
                  lea      wk_tab+4,a2            ;handle 2 is the first free one
                  moveq    #2,d4
crwk_loop:        cmpi.l   #closed,(a2)
                  beq.s    crwk_free
                  addq.l   #4,a2
                  addq.w   #1,d4
                  cmp.w    #MAX_HANDLES,d4
                  bls.s    crwk_loop
crwk_none:        suba.l   a0,a0
                  bra.s    crwk_exit
crwk_free:        move.l   d3,d0
                  bsr      Malloc_sys
                  tst.l    d0
                  beq.s    crwk_none
                  move.l   a0,-(sp)
                  move.l   d3,d0
                  bsr      clear_mem
                  movea.l  (sp)+,a0
                  move.w   d4,wk_handle(a0)
                  move.l   a0,(a2)
crwk_exit:        movem.l  (sp)+,d3-d4/a2
                  rts

;WORD delete_wk( WK *wk )         a0.l
delete_wk:        move.w   wk_handle(a0),d0
                  subq.w   #1,d0
                  add.w    d0,d0
                  add.w    d0,d0
                  lea      wk_tab,a1
                  adda.w   d0,a1
                  cmpa.l   (a1),a0
                  bne.s    delwk_exit
                  move.l   #closed,(a1)
                  jsr      vdi_forget             ;trap68.s
                  bsr      Mfree_sys
delwk_exit:       rts

;Bytes loeschen: d0.l length, a0.l address (word aligned). Changes d0-d1/a0.
clear_mem:        moveq    #0,d1
                  lsr.l    #1,d0
                  bra.s    clear_mem_next
clear_mem_loop:   move.w   d1,(a0)+
clear_mem_next:   subq.l   #1,d0
                  bpl.s    clear_mem_loop
                  rts

                  BSS
ftb_save:         ds.w     6                       ;text_bmp.s, while a character is copied
ftb_save_a1:      ds.l     1
has_mxalloc:      ds.b     1
                  AL4                           ;(on 4 bytes: a 68030 reads such longs in one go, the ST536 blocks on 16 in bursts)
nod_list:         ds.b     NOD_COUNT*sizeof_DRIVER
                  AL16
linea_wk_mem:     ds.b     WK_SIZE
                  AL16
aes_wk_mem:       ds.b     WK_SIZE
                  AL16
buffer_mem:       ds.b     NVDI_BUF_SIZE
                  TEXT
