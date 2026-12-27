; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;******************************************************************************;
;*                                                                            *;
;*                Falcon-32768-Farb-Bildschirmtreiber fuer NVDI 3.0           *;
;*                                                                            *;
;******************************************************************************;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;Labels und Konstanten
;'Header'

VERSION           EQU $0313

 include "../include/linea.inc"
 include "../include/tos.inc"
 include "../include/hardware.inc"

 include "../include/nvdi_wk.inc"
 include "../include/vdi.inc"
 include "../include/driver.inc"

PATTERN_LENGTH    EQU (32*16)                     ;Fuellmusterlaenge bei 16 Ebenen
PAL_LENGTH        EQU 512                         ;Laenge der Pseudo-Palette
c_palette         EQU f_saddr+PATTERN_LENGTH      ;Startadresse der Pseudo-Palette

COMPATIBILITY_BIT EQU 1                           ;Kompatibilitaet       aus/ein
MAX_HANDLES       EQU 128                         ;EVDI: as in mxvdiknl.s

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;'NVDI-Treiber initialisieren'
                  TEXT

start:
header:           bra.s continue                  ;Fuer Aufrufe von normale Treibern
                  DC.B  'NVDIDRV',0               ;ID des NVDI-Treibers
                  DC.W  VERSION                   ;Versionsnummer im BCD-Format
                  DC.W  header_end-header         ;Laenge des Headers
                  DC.W  N_SCREEN                  ;Bildschirmtreiber
                  DC.L  init                      ;Adresse der Installationsfkt.
                  DC.L  reset                     ;Adresse der Reinstallationsfkt.
                  DC.L  wk_init
                  DC.L  wk_reset
                  DC.L  get_opnwkinfo
                  DC.L  get_extndinfo
                  DC.L  get_scrninfo
                  DC.L  dev_name
                  DC.L  0,0,0,0                   ;reserviert
organisation:     DC.L  32768                     ;Farben
                  DC.W  16                        ;Planes
                  DC.W  2                         ;Pixelformat
                  DC.W  2                         ;Bitverteilung
                  DC.W  0,0,0                     ;reserviert
header_end:


continue:         rts

;Treiber initialisieren
;Vorgaben:
;nur Register d0 wird veraendert
;Eingaben:
;d1.l pb
;a0.l Zeiger auf nvdi_struct
;a1.l Zeiger auf Treiberstruktur DEVICE_DRIVER
;Ausgaben:
;d0.l Laenge der Workstation oder 0L bei einem Fehler
init:             movem.l  d0-d2/a0-a2,-(sp)

                  move.l   a0,nvdi_struct
                  move.l   a1,driver_struct
                  move.l   _nvdi_aes_wk(a0),aes_wk_ptr ;Zeiger auf die AES-Workstation
                  movea.l  _nvdi_wks(a0),a0
                  move.l   -4(a0),linea_wk_ptr    ;Zeiger auf die LINEA-Workstation

                  movea.l  nvdi_struct(pc),a0
                  movea.l  _nvdi_load_NOD_driver(a0),a2
                  lea      organisation(pc),a0
                  jsr      (a2)                   ;DRIVER  *load_NOD_driver( ORGANISATION *info );
                  movea.l  driver_struct(pc),a1
                  move.l   a0,driver_offscreen(a1) ;kein Treiber vorhanden?
                  beq.s    init_err

                  bsr      save_screen_vecs
                  bsr      set_screen_vecs

                  bsr      build_exp              ;Expandier-Tabelle erstellen
                  bsr      build_color_maps
                  bsr      init_rgb_tabs
                  bsr      init_req_col
                  bsr      init_vt52              ;Daten fuer VT52
                  bsr      init_res

init_exit:        movem.l  (sp)+,d0-d2/a0-a2
                  move.l   #WK_LENGTH+PATTERN_LENGTH+PAL_LENGTH,d0 ;Laenge einer Workstation
                  rts

init_err:         movem.l  (sp)+,d0-d2/a0-a2
                  moveq    #0,d0                  ;Fehler aufgetreten
                  rts

;Treiber entfernen
;Vorgaben:
;kein Register wird veraendert
;Eingaben:
;a0.l Zeiger auf nvdi_struct
;a1.l Zeiger auf Treiberstruktur DEVICE_DRIVER
Ausgaben:
;-
reset:            movem.l  d0-d2/a0-a2,-(sp)
                  movea.l  _nvdi_unload_NOD_driver(a0),a2
                  movea.l  driver_offscreen(a1),a0 ;Offscreen-Treiber entfernen
                  jsr      (a2)                   ;WORD unload_NOD_driver( DRIVER *drv );
                  bsr      reset_screen_vecs
                  movem.l  (sp)+,d0-d2/a0-a2
                  rts

save_screen_vecs: movea.l  nvdi_struct(pc),a0

                  movea.l  _nvdi_mouse_tab(a0),a1 ;Adresse der Maustabelle
                  lea      mouse_tab(pc),a2
                  REPT 3
                  move.l   (a1)+,(a2)+
                  ENDR

                  movea.l  _nvdi_bios_tab(a0),a1
                  lea      bios_tab(pc),a2
                  REPT 5
                  move.l   (a1)+,(a2)+
                  ENDR
                  rts

set_screen_vecs:  movea.l  nvdi_struct(pc),a0

                  movea.l  _nvdi_mouse_tab(a0),a1 ;Adresse der Maustabelle
                  move.l   #mouse_len,_mouse_buffer(a1) ;Adresse des Redraw-Buffers
                  move.l   #draw_sprite,_draw_spr_vec(a1) ;Routine zum Sprite-Zeichnen
                  move.l   #undraw_sprite,_undraw_spr_vec(a1) ;Routine zum Sprite-Redraw

                  movea.l  _nvdi_bios_tab(a0),a1
                  move.l   #V_HID_CNT,_cursor_cnt_vec(a1) ;Zeiger auf den Hide-Counter
                  move.l   #vbl_cursor,_cursor_vbl_vec(a1) ;Zeiger auf Cursor-Routine im VBL
                  move.l   #con_state,_vt52_vec_vec(a1) ;eigenen VT52-Vektor eintragen
                  move.l   #vt_con,_con_vec(a1)   ;Routine fuer CON-Ausgaben
                  move.l   #vt_rawcon,_rawcon_vec(a1) ;Routine fuer RAW-Ausgaben
                  rts

reset_screen_vecs:   movea.l  nvdi_struct(pc),a0

                  movea.l  _nvdi_mouse_tab(a0),a1 ;Adresse der Maustabelle
                  lea      mouse_tab,a2
                  REPT 3
                  move.l   (a2)+,(a1)+
                  ENDR

                  movea.l  _nvdi_bios_tab(a0),a1
                  lea      bios_tab,a2
                  REPT 5
                  move.l   (a2)+,(a1)+
                  ENDR

                  lea      bios_tab,a2
                  move.l   _con_vec(a2),con_state.w ;alten Ausgabevektor wieder eintragen
                  rts

;Ausgaben von v_opnwk()/v_opnvwk()/v_opnbm() zurueckliefern
;Aus Kompatibilitaetsgruenden werden die LINEA-Variablen zurueckgeliefert
;Vorgaben:
;-
;Eingaben:
;d1.l pb oder 0L
;a0.l intout
;a1.l ptsout
;a6.l Workstation
;Ausgaben:
;-
get_opnwkinfo:    movem.l  d0/a0-a2,-(sp)
                  moveq    #44,d0                 ;45 Elemente kopieren
                  lea      DEV_TAB.w,a2
get_opnwk_int:    move.w   (a2)+,(a0)+
                  dbra     d0,get_opnwk_int
                  moveq    #11,d0
                  lea      SIZ_TAB.w,a2
get_opnwk_pts:    move.w   (a2)+,(a1)+
                  dbra     d0,get_opnwk_pts
                  movem.l  (sp)+,d0/a0-a2
                  rts

;Ausgaben von vq_extnd() zurueckliefern
;Aus Kompatibilitaetsgruenden werden die LINEA-Variablen zurueckgeliefert
;Vorgaben:
;-
;Eingaben:
;d1.l pb oder 0L
;a0.l intout
;a1.l ptsout
;a6.l Workstation
;Ausgaben:
;-
get_extndinfo:    movem.l  d0/a0-a2,-(sp)
                  lea      INQ_TAB.w,a2
                  moveq    #44,d0                 ;45 Elemente kopieren
ext_out_int:      move.w   (a2)+,(a0)+
                  dbra     d0,ext_out_int

                  move.w   #1,38-90(a0)           ;work_out[19]: Clipping an

                  movea.l  nvdi_struct(pc),a2
                  btst     #COMPATIBILITY_BIT,_nvdi_conf+1(a2) ;Fehlerkompatibilitaet ?
                  beq.s    ext_out2
                  clr.w    10-90(a0)              ;work_out[5] keine CLUT vorhanden

ext_out2:         movea.l  _nvdi_extnd_work_out(a2),a2
                  lea      90(a2),a2

                  moveq    #11,d0
ext_out_pts:      move.w   (a2)+,(a1)+
                  dbra     d0,ext_out_pts
                  lea      clip_xmin(a6),a2
                  move.l   (a2)+,0-24(a1)         ;work_out[45/46]: clip_xmin/clip_ymin
                  move.l   (a2)+,4-24(a1)         ;work_out[47/48]: clip_xmax/clip_ymax

                  movem.l  (sp)+,d0/a0-a2
                  rts

;Ausgaben von vq_scrninfo() zurueckliefern
;Vorgaben:

;Eingaben:
;a0.l intout
;a6.l Workstation
;Ausgaben:
;-
get_scrninfo:     movem.l  d0-d1/a0-a1,-(sp)
                  lea      scrninfo(pc),a1
                  move.w   (a1)+,(a0)+            ;[0] Packed Pixel
                  move.w   (a1)+,(a0)+            ;[1] Software-CLUT
                  move.w   (a1)+,(a0)+            ;[2] Anzahl der Ebenen
                  move.l   (a1)+,(a0)+            ;[3/4] Farbanzahl
                  move.w   BYTES_LIN.w,(a0)+      ;[5] Bytes pro Zeile
                  move.l   v_bas_ad.w,(a0)+       ;[6/7] Bildschirmadresse
                  addq.l   #6,a1
                  move.w   (a1)+,(a0)+            ;[8]  Bits der Rot-Intensitaet
                  move.w   (a1)+,(a0)+            ;[9]  Bits der Gruen-Intensitaet
                  move.w   (a1)+,(a0)+            ;[10] Bits der Blau-Intensitaet
                  move.w   (a1)+,(a0)+            ;[11] kein Alpha-Channel
                  move.w   (a1)+,(a0)+            ;[12] kein Genlock
                  move.w   (a1)+,(a0)+            ;[13] keine unbenutzten Bits
                  move.w   (a1)+,(a0)+            ;[14] Bitorganisation
                  move.w   (a1)+,(a0)+            ;[15] unbenutzt

                  moveq    #111,d0
                  lea      scrninfo_mot(pc),a1    ;Daten fuers Motorola-Format
scrninfo_loop:    move.w   (a1)+,(a0)+
                  dbf      d0,scrninfo_loop

                  move.w   #143,d0
scrninfo_clr:     clr.w    (a0)+
                  dbf      d0,scrninfo_clr

                  movem.l  (sp)+,d0-d1/a0-a1
                  rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;Workstation intialisieren
;Vorgaben:
;kein Register darf veraendert werden
;Eingaben:
;d1.l pb oder 0L
;a6.l Workstation
;Ausgaben:
;-
wk_init:          move.l   a0,-(sp)
                  move.w   V_REZ_HZ.w,res_x(a6)   ;Aufloesung (EVDI: was DEV_TAB0/1. The same, except after a Setscreen: TOS does not change those)
                  subq.w   #1,res_x(a6)
                  move.w   V_REZ_VT.w,res_x+2(a6)
                  subq.w   #1,res_x+2(a6)
                  move.l   DEV_TAB3.w,pixel_width(a6) ;Pixelbreite/Pixelhoehe
                  move.w   #15,r_planes(a6)       ;Anzahl der Bildebenen -1
                  move.w   #255,colors(a6)        ;hoechste Farbnummer

                  move.l   res_x(a6),clip_xmax(a6) ;clip_xmax/clip_ymax

                  lea      organisation(pc),a0    ;Zeiger auf die Formatbeschreibung
                  move.l   (a0)+,bitmap_colors(a6) ;Anzahl der gleichzeitig darstellbaren Farben
                  move.w   (a0)+,bitmap_planes(a6) ;Anzahl der Farbebenen
                  move.w   (a0)+,bitmap_format(a6) ;Pixelformat
                  move.w   (a0)+,bitmap_flags(a6) ;Bitreihenfolge

                  move.l   p_bitblt(a6),bitblt_ptr
                  move.l   p_escapes(a6),escape_ptr

                  move.l   #v_escape,p_escapes(a6)
                  move.l   #set_color_rgb,p_set_color_rgb(a6)
                  move.l   #get_color_rgb,p_get_color_rgb(a6)

                  movea.l  (sp)+,a0
                  rts

;Workstation entfernen
;Vorgaben:
;kein Register darf veraendert werden
;Eingaben:
;a6.l Workstation
;Ausgaben:
;-
wk_reset:         rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;RGB-Farbwert fuer einen VDI-Farbindex setzen
;Vorgaben:
;Register d0-d4/a0-a1 koennen veraendert werden
;Eingaben:
;d0.w Rot-Intensitaet von 0 - 1000
;d1.w Gruen-Intensitaet von 0 - 1000
;d2.w Blau-Intensitaet von 0 - 1000
;d3.w VDI-Farbindex
;a6.l Workstation
;Ausgaben:
;-
;EVDI: kept as it was asked for as well, for vq_color, and set for every workstation: TOS has one palette for everybody (the original, as
;NVDI does, had one for each workstation, so a program that sets the colours of the desktop did nothing in true colour)
set_color_rgb:    bsr.s    req_color
                  move.w   d0,(a1)+
                  move.w   d1,(a1)+
                  move.w   d2,(a1)
                  add.w    d3,d3

                  lea      rgb_in_tab(pc),a0
                  move.b   0(a0,d0.w),d0
                  lsl.w    #5,d0
                  or.b     0(a0,d1.w),d0
                  lsl.w    #6,d0
                  or.b     0(a0,d2.w),d0
                  and.w    and_mask(pc),d0        ;Maskierung fuer
                  or.w     or_mask(pc),d0         ;Genlock-Anwendungen
                  movea.l  nvdi_struct(pc),a1
                  movea.l  _nvdi_wks(a1),a1
                  subq.l   #4,a1                  ;Line-A's workstation stands in front of the others
                  move.w   #MAX_HANDLES,d4
set_col_wk:       move.l   (a1)+,d1
                  beq.s    set_col_next
                  movea.l  d1,a0
                  tst.w    wk_handle(a0)          ;closed?
                  bmi.s    set_col_next
                  tst.w    bitmap_width(a0)       ;a bitmap in memory has its own
                  bne.s    set_col_next
                  adda.w   d3,a0
                  move.w   d0,c_palette(a0)
set_col_next:     dbra     d4,set_col_wk
                  rts

;a1 = where the VDI keeps what was asked for, colour d3.  d4 is changed
req_color:        lea      REQ_COL.w,a1           ;the first 16
                  cmpi.w   #16,d3
                  blt.s    req_color_p
                  lea      REQ_COL_X-(16*2*3).w,a1 ;the other 240
req_color_p:      move.w   d3,d4
                  add.w    d4,d4
                  add.w    d3,d4
                  add.w    d4,d4
                  adda.w   d4,a1
                  rts

;RGB-Wert fuer einen VDI-Farbindex erfragen
;Vorgaben:
;Register d0-d2/a0-a1 koennen veraendert werden
;Eingaben:
;d0.w VDI-Farbindex
;d1.w 0: erbetene Intensitaet zurueckliefern, sonst realisierte Intensitaet zurueckliefern
;a6.l Workstation
;Ausgaben:
;d0.w Rot-Intensitaet in Promille
;d1.w Gruen-Intensitaet in Promille
;d2.w Blau-Intensitaet in Promille
get_color_rgb:    tst.w    d1                     ;EVDI: what was asked for?
                  bne.s    get_color_real
                  move.l   d3,-(sp)
                  move.l   d4,-(sp)
                  move.w   d0,d3
                  bsr.s    req_color
                  move.w   (a1)+,d0
                  move.w   (a1)+,d1
                  move.w   (a1),d2
                  move.l   (sp)+,d4
                  move.l   (sp)+,d3
                  rts
get_color_real:   lea      c_palette(a6),a1
                  add.w    d0,d0
                  move.w   0(a1,d0.w),d2
                  lea      rgb_out_tab(pc),a1
                  rol.w    #6,d2
                  moveq    #%111110,d0
                  and.w    d2,d0
                  move.w   0(a1,d0.w),d0          ;Rot-Intensitaet in Promille
                  rol.w    #5,d2
                  moveq    #%111110,d1
                  and.w    d2,d1
                  move.w   0(a1,d1.w),d1          ;Gruen-Intensitaet in Promille
                  rol.w    #6,d2
                  and.w    #%111110,d2
                  move.w   0(a1,d2.w),d2          ;Blau-Intensitaet in Promille
                  rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;'Daten fuer vq_scrninfo'

scrninfo:         DC.W 2                          ;Packed Pixels
                  DC.W 2                          ;Software-CLUT
                  DC.W 16                         ;16 Ebenen
                  DC.L 32768                      ;32768 Farben
                  DC.W 0,0,0
                  DC.W 5                          ;5 Bits fuer die Rot-Intensitaet
                  DC.W 5                          ;5 Bits fuer die Gruen-Intensitaet
                  DC.W 5                          ;5 Bits fuer die Blau-Intensitaet
                  DC.W 0                          ;kein Bit fuer Alpha-Channel
                  DC.W 0                          ;kein Bit fuer Genlock
                  DC.W 1                          ;1 unbenutztes Bit
                  DC.W 2                          ;Bitorganisation: falcon format
                  DC.W 0                          ;reserved

; RRRRRGG GGGxBBBBB
scrninfo_mot:     DC.W  11,12,13,14,15            ;Bits der Rot-Intensitaet
                  DCB.W 11,-1
                  DC.W  6,7,8,9,10                ;Bits der Gruen-Intensitaet
                  DCB.W 11,-1
                  DC.W  0,1,2,3,4                 ;Bits der Blau-Intensitaet
                  DCB.W 11,-1
                  DCB.W 16,-1                     ;kein Alpha-Channel
                  DCB.W 16,-1                     ;keine Bits fuer Genlock
                  DC.W  5                         ;Bit 5 ist unbenutzt
                  DCB.W 31,-1                     ;unbenutzte Bits

;EVDI: the standard colours pen by pen, as in include/flcpal.inc
req_std:
                  DC.W     $0fff,$0000,$0f00,$00f0,$000f,$00ff,$0ff0,$0f0f,$0bbb,$0888,$0a00,$00a0
                  DC.W     $000a,$00aa,$0aa0,$0a0a
                  DC.W     $0fff,$0eee,$0ddd,$0ccc,$0bbb,$0aaa,$0999,$0888,$0777,$0666,$0555,$0444
                  DC.W     $0333,$0222,$0111,$0000,$0f00,$0f01,$0f02,$0f03,$0f04,$0f05,$0f06,$0f07
                  DC.W     $0f08,$0f09,$0f0a,$0f0b,$0f0c,$0f0d,$0f0e,$0f0f,$0e0f,$0d0f,$0c0f,$0b0f
                  DC.W     $0a0f,$090f,$080f,$070f,$060f,$050f,$040f,$030f,$020f,$010f,$000f,$001f
                  DC.W     $002f,$003f,$004f,$005f,$006f,$007f,$008f,$009f,$00af,$00bf,$00cf,$00df
                  DC.W     $00ef,$00ff,$00fe,$00fd,$00fc,$00fb,$00fa,$00f9,$00f8,$00f7,$00f6,$00f5
                  DC.W     $00f4,$00f3,$00f2,$00f1,$00f0,$01f0,$02f0,$03f0,$04f0,$05f0,$06f0,$07f0
                  DC.W     $08f0,$09f0,$0af0,$0bf0,$0cf0,$0df0,$0ef0,$0ff0,$0fe0,$0fd0,$0fc0,$0fb0
                  DC.W     $0fa0,$0f90,$0f80,$0f70,$0f60,$0f50,$0f40,$0f30,$0f20,$0f10,$0b00,$0b01
                  DC.W     $0b02,$0b03,$0b04,$0b05,$0b06,$0b07,$0b08,$0b09,$0b0a,$0b0b,$0a0b,$090b
                  DC.W     $080b,$070b,$060b,$050b,$040b,$030b,$020b,$010b,$000b,$001b,$002b,$003b
                  DC.W     $004b,$005b,$006b,$007b,$008b,$009b,$00ab,$00bb,$00ba,$00b9,$00b8,$00b7
                  DC.W     $00b6,$00b5,$00b4,$00b3,$00b2,$00b1,$00b0,$01b0,$02b0,$03b0,$04b0,$05b0
                  DC.W     $06b0,$07b0,$08b0,$09b0,$0ab0,$0bb0,$0ba0,$0b90,$0b80,$0b70,$0b60,$0b50
                  DC.W     $0b40,$0b30,$0b20,$0b10,$0700,$0701,$0702,$0703,$0704,$0705,$0706,$0707
                  DC.W     $0607,$0507,$0407,$0307,$0207,$0107,$0007,$0017,$0027,$0037,$0047,$0057
                  DC.W     $0067,$0077,$0076,$0075,$0074,$0073,$0072,$0071,$0070,$0170,$0270,$0370
                  DC.W     $0470,$0570,$0670,$0770,$0760,$0750,$0740,$0730,$0720,$0710,$0400,$0401
                  DC.W     $0402,$0403,$0404,$0304,$0204,$0104,$0004,$0014,$0024,$0034,$0044,$0043
                  DC.W     $0042,$0041,$0040,$0140,$0240,$0340,$0440,$0430,$0420,$0410,$0fff,$0000
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
palette_data:     DC.W $ffdf,$f800,$07c0,$ffc0,$001f,$f81f,$07df,$d69a
                  DC.W $8410,$a800,$0540,$ad40,$0015,$a815,$0555,$0000

; OUTPUT CURSOR ADDRESSABLE ALPHA TEXT (VDI 5, ESCAPE 12)
v_curtext:        movem.l  d1-d3/a2-a3,-(sp)
                  movea.l  pb_intin(a0),a3        ;intin
                  move.w   v_nintin(a1),d3        ;Zeichenanzahl
                  subq.w   #1,d3                  ;zu wenig Zeichen ?
                  bmi.s    v_curtext_exit
v_curtext_loop:   move.w   (a3)+,d1               ;Zeichen
                  movea.l  con_state.w,a0         ;Sprungadresse
                  jsr      (a0)
                  dbra     d3,v_curtext_loop
v_curtext_exit:   movem.l  (sp)+,d1-d3/a2-a3
                  rts

;Cursor positionieren
;Eingabe
;d0 Textspalte
;d1 Textzeile
;Ausgabe
;a1 Cursoradresse
;zerstoert werden d0-d2
set_cursor_xy:    bsr.s    cursor_off
set_cur_clipx1:   move.w   V_CEL_MX.w,d2
                  tst.w    d0
                  bpl.s    set_cur_clipx2
                  moveq    #0,d0
set_cur_clipx2:   cmp.w    d2,d0
                  ble.s    set_cur_clipy1
                  move.w   d2,d0
set_cur_clipy1:   move.w   V_CEL_MY.w,d2
                  tst.w    d1
                  bpl.s    set_cur_clipy2
                  moveq    #0,d1
set_cur_clipy2:   cmp.w    d2,d1
                  ble.s    set_cursor
                  move.w   d2,d1
set_cursor:       movem.w  d0-d1,V_CUR_XY0.w
                  movea.l  v_bas_ad.w,a1
                  mulu     V_CEL_WR.w,d1
                  adda.l   d1,a1                  ;Zeilenadresse
                  lsl.w    #4,d0
                  adda.w   d0,a1                  ;Zieladresse
                  move.l   a1,V_CUR_AD.w
                  bra.s    cursor_on

;Cursor ausschalten
cursor_off:       addq.w   #1,V_HID_CNT.w         ;Hochzaehlen
                  cmpi.w   #1,V_HID_CNT.w
                  bne.s    cursor_off_exit
                  bclr     #CURSOR_STATE,V_STAT_0.w ;Cursor sichtbar ?
                  bne.s    cursor
cursor_off_exit:  rts

;Cursor einschalten
cursor_on:        cmpi.w   #1,V_HID_CNT.w
                  bcs.s    cursor_on_exit2
                  bhi.s    cursor_on_exit1
                  move.b   V_PERIOD.w,V_CUR_CT.w
                  bsr.s    cursor
                  bset     #CURSOR_STATE,V_STAT_0.w ;Cursor sichtbar
cursor_on_exit1:  subq.w   #1,V_HID_CNT.w
cursor_on_exit2:  rts

vbl_cursor:       btst     #CURSOR_BL,V_STAT_0.w  ;Blinken ein ?
                  beq.s    vbl_no_bl
                  bchg     #CURSOR_STATE,V_STAT_0.w
                  bra.s    cursor
vbl_no_bl:        bset     #CURSOR_STATE,V_STAT_0.w
                  beq.s    cursor
                  rts

;Cursor zeichnen
cursor:           movem.l  d0-d1/a1,-(sp)

                  moveq    #16,d0
                  sub.w    V_CEL_HT.w,d0
                  add.w    d0,d0
                  move.w   d0,d1
                  lsl.w    #2,d0                  ;EVDI fix: * 10, the length of a line below (was * 6: the cursor of the 8x8 font was wrong)
                  add.w    d1,d0

                  movea.l  V_CUR_AD.w,a1          ;Cursoradresse
                  moveq    #-16,d1
                  add.w    BYTES_LIN.w,d1         ;Bytes pro Zeile
                  jmp      cursor_jmp(pc,d0.w)
cursor_jmp:       REPT 15
                  not.l    (a1)+
                  not.l    (a1)+
                  not.l    (a1)+
                  not.l    (a1)+
                  adda.w   d1,a1
                  ENDR
                  not.l    (a1)+
                  not.l    (a1)+
                  not.l    (a1)+
                  not.l    (a1)+

                  movem.l  (sp)+,d0-d1/a1
cursor_exit:      rts

;BEL, Klingelzeichen
vt_bel:           btst     #2,conterm.w           ;Glocke an ?
                  beq.s    cursor_exit
                  movea.l  bell_hook.w,a0
                  jmp      (a0)

;BACKSPACE, ein Zeichen zurueck
;d0 Textspalte
;d1 Textzeile
vt_bs:            movem.w  V_CUR_XY0.w,d0-d1
                  subq.w   #1,d0                  ;eine Spalte zurueck
                  bra      set_cursor_xy
;HT
;d0 Textspalte
;d1 Textzeile
vt_ht:            andi.w   #$fff8,d0              ;maskieren
                  addq.w   #8,d0                  ;naechster Tabulator
                  bra      set_cursor_xy
;LINEFEED, naechste Zeile
;d1 Textzeile
vt_lf:            pea      cursor_on(pc)
                  bsr      cursor_off
                  sub.w    V_CEL_MY.w,d1
                  beq      scroll_up_page
                  move.w   V_CEL_WR.w,d1          ;d1: High-Word=0 ! (durch movem.w)
                  add.l    d1,V_CUR_AD.w          ;naechste Textzeile
                  addq.w   #1,V_CUR_XY1.w
                  rts
;RETURN, Zeilenanfang
;d0 Textspalte
vt_cr:            bsr      cursor_off
                  pea      cursor_on(pc)
                  movea.l  V_CUR_AD.w,a1

;Cursor an den Zeilenanfang setzen
;Eingabe
;d0 Cursorspalte
;a1 Cursoradresse
;Ausgabe
;a1 neue Cursoradresse
;zerstoert werden d0/d2
set_x0:           lsl.w    #4,d0
                  suba.w   d0,a1
                  move.l   a1,V_CUR_AD.w
                  clr.w    V_CUR_XY0.w
                  rts

;ESC
vt_esc:           move.l   #vt_esc_seq,con_state.w ;Sprungadresse
                  rts

vt_control:       cmpi.w   #27,d1
                  beq.s    vt_esc
                  subq.w   #7,d1
                  subq.w   #6,d1
                  bhi.s    vt_c_exit
                  move.l   #vt_con,con_state.w    ;Sprungadresse
                  add.w    d1,d1
                  move.w   vt_c_tab(pc,d1.w),d2
                  movem.w  V_CUR_XY0.w,d0-d1      ;Textspalte/-zeile
                  jmp      vt_c_tab(pc,d2.w)
vt_c_exit:        rts

                  DC.W vt_bel-vt_c_tab            ;7  BEL
                  DC.W vt_bs-vt_c_tab             ;8  BS
                  DC.W vt_ht-vt_c_tab             ;9  HT
                  DC.W vt_lf-vt_c_tab             ;10 LF
                  DC.W vt_lf-vt_c_tab             ;11 VT
                  DC.W vt_lf-vt_c_tab             ;12 FF
vt_c_tab:         DC.W vt_cr-vt_c_tab             ;13 CR

                  DC.L 'CFBG'                     ;EVDI: for con.s, where the console's two colours are
                  DC.W con_fg-vt_con
vt_con:           cmpi.w   #32,d1                 ;Steuerzeichen ?
                  blt.s    vt_control
vt_rawcon:        movea.l  V_CUR_AD.w,a1          ;Cursoradresse
                  moveq    #-16,d2
                  add.w    BYTES_LIN.w,d2         ;Bytes pro Zeile
                  move.b   #2,V_CUR_CT.w          ;Zaehler auf 2 -> keinen Cursor zeichnen
                  bclr     #CURSOR_STATE,V_STAT_0.w ;Cursor nicht sichtbar
                  move.l   V_FNT_AD.w,d0          ;Fontimageadresse

vt_char_col:      movem.l  d3-d4/a3,-(sp)
                  move.w   con_fg,d2          ;EVDI: the colours as they were when ESC b and ESC c were sent, as TOS keeps them
                  move.w   con_bg,d3
                  btst     #CURSOR_INVERSE,V_STAT_0.w ;invertieren ?
                  beq.s    vt_char_col2
                  exg      d2,d3
vt_char_col2:     movea.l  d0,a0                  ;EVDI: four points at a time, out of a list for the two colours (the original: point by point)
                  adda.w   d1,a0
                  movea.w  V_FNT_WD.w,a2
                  lea      vt_fours(pc),a3
                  move.w   d2,d4
                  swap     d4
                  move.w   d3,d4                  ;colour | background
                  cmp.l    -16(a3),d4
                  beq.s    vt_char_four
                  bsr.s    vt_fours_set
vt_char_four:     moveq    #-12,d2
                  add.w    BYTES_LIN.w,d2
                  ext.l    d2                     ;d2 to the next line
                  move.w   V_CEL_HT.w,d1
                  subq.w   #1,d1                  ;Zeilenzaehler
vt_char_cloop:    moveq    #0,d0
                  move.b   (a0),d0
                  adda.l   a2,a0
                  moveq    #$0f,d4
                  and.w    d0,d4
                  lsl.w    #3,d4
                  andi.w   #$f0,d0
                  lsr.w    #1,d0
                  move.l   0(a3,d0.w),(a1)+
                  move.l   4(a3,d0.w),(a1)+
                  move.l   0(a3,d4.w),(a1)+
                  move.l   4(a3,d4.w),(a1)
                  adda.l   d2,a1
                  dbra     d1,vt_char_cloop

                  movem.l  (sp)+,d3-d4/a3
                  bra.s    vt_n_column

; the four points for each of the 16 patterns of four bits:   d2 colour   d3 background   d4 both   a3 the list       d4 changed
vt_fours_set:     move.l   d4,-16(a3)
                  movem.l  d0-d1/a0,-(sp)
                  movea.l  a3,a0
                  moveq    #0,d0
vt_fours_loop:    move.w   d0,d4
                  ror.w    #4,d4
                  moveq    #3,d1
vt_fours_point:   move.w   d3,(a0)
                  add.w    d4,d4
                  bcc.s    vt_fours_next
                  move.w   d2,(a0)
vt_fours_next:    addq.l   #2,a0
                  dbra     d1,vt_fours_point
                  addq.w   #1,d0
                  cmpi.w   #16,d0
                  bne.s    vt_fours_loop
                  movem.l  (sp)+,d0-d1/a0
                  rts

vt_n_column:      move.w   V_CUR_XY0.w,d0
                  cmp.w    V_CEL_MX.w,d0          ;letzte Spalte ?
                  bge.s    vt_l_column
                  addi.l   #16,V_CUR_AD.w         ;naechste Spalte
                  addq.w   #1,V_CUR_XY0.w
                  rts
vt_l_column:      btst     #CURSOR_WRAP,V_STAT_0.w ;Wrapping ein ?
                  beq.s    vt_con_exit
                  addq.w   #1,V_HID_CNT.w         ;Cursor sperren
vt_l_column2:     ext.l    d0
                  lsl.l    #4,d0
                  sub.l    d0,V_CUR_AD.w          ;Zeilenanfang (d0: High-Word=0 !)
                  clr.w    V_CUR_XY0.w
                  move.w   V_CUR_XY1.w,d1
                  pea      vt_con_exit2(pc)
                  cmp.w    V_CEL_MY.w,d1          ;letzte Zeile (Scrolling) ?
                  bge      scroll_up_page
                  addq.l   #4,sp                  ;Stack korrigieren
                  move.w   V_CEL_WR.w,d0          ;Bytes pro Textzeile (d0: High-Word=0!)
                  add.l    d0,V_CUR_AD.w          ;naechste Textzeile
                  addq.w   #1,V_CUR_XY1.w
vt_con_exit2:     subq.w   #1,V_HID_CNT.w         ;Cursor zulassen
vt_con_exit:      rts


;;;;;;;;;;;;;;;;;;;;;;;
;ESC SEQUENZ abarbeiten
;;;;;;;;;;;;;;;;;;;;;;;
vt_esc_seq:       cmpi.w   #89,d1                 ;ESC Y ?
                  beq      vt_seq_Y
                  move.w   d1,d2

                  movem.w  V_CUR_XY0.w,d0-d1      ;Textspalte/-zeile
                  movea.l  V_CUR_AD.w,a1          ;Cursoradresse
                  movea.w  BYTES_LIN.w,a2         ;Bytes pro Zeile
                  move.l   #vt_con,con_state.w    ;Sprungadresse

vt_seq_tA:        subi.w   #65,d2                 ;>=65 & <= 77 ?
                  cmpi.w   #12,d2
                  bhi.s    vt_seq_tb
                  add.w    d2,d2
                  move.w   vt_seq_tab1(pc,d2.w),d2
                  jmp      vt_seq_tab1(pc,d2.w)

vt_seq_tb:        subi.w   #33,d2                 ;>=98 & <= 119 ?
                  cmpi.w   #21,d2
                  bhi.s    vt_seq_exit
                  add.w    d2,d2
                  move.w   vt_seq_tab2(pc,d2.w),d2
                  jmp      vt_seq_tab2(pc,d2.w)
;Beendet bei falschen Opcode
vt_seq_exit:      rts

vt_seq_tab1:      DC.W vt_seq_A-vt_seq_tab1
                  DC.W vt_seq_B-vt_seq_tab1
                  DC.W vt_seq_C-vt_seq_tab1
                  DC.W vt_seq_D-vt_seq_tab1
                  DC.W vt_seq_E-vt_seq_tab1
                  DC.W vt_seq_exit-vt_seq_tab1
                  DC.W vt_seq_exit-vt_seq_tab1
                  DC.W vt_seq_H-vt_seq_tab1
                  DC.W vt_seq_I-vt_seq_tab1
                  DC.W vt_seq_J-vt_seq_tab1
                  DC.W vt_seq_K-vt_seq_tab1
                  DC.W vt_seq_L-vt_seq_tab1
                  DC.W vt_seq_M-vt_seq_tab1

vt_seq_tab2:      DC.W vt_seq_b-vt_seq_tab2
                  DC.W vt_seq_c-vt_seq_tab2
                  DC.W vt_seq_d-vt_seq_tab2
                  DC.W vt_seq_e-vt_seq_tab2
                  DC.W vt_seq_f-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_j-vt_seq_tab2
                  DC.W vt_seq_k-vt_seq_tab2
                  DC.W vt_seq_l-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_o-vt_seq_tab2
                  DC.W vt_seq_p-vt_seq_tab2
                  DC.W vt_seq_q-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_exit-vt_seq_tab2
                  DC.W vt_seq_v-vt_seq_tab2
                  DC.W vt_seq_w-vt_seq_tab2


;d0 Textspalte
;d1 Textzeile
;a1 Cursoradresse
;a2 Bytes pro Zeile

; ALPHA CURSOR UP (VDI 5, ESCAPE 4)/ Cursor up (VT 52 ESC A)
v_curup:
vt_seq_A:         subq.w   #1,d1
                  bra      set_cursor_xy
;ALPHA CURSOR DOWN (VDI 5,ESCAPE 5)/ Cursor down (VT52 ESC B)
v_curdown:
vt_seq_B:         addq.w   #1,d1
                  bra      set_cursor_xy
; ALPHA CURSOR RIGHT (VDI 5, ESCAPE 6)/ Cursor right (VT52 ESC C)

v_curright:
vt_seq_C:         addq.w   #1,d0
                  bra      set_cursor_xy
; ALPHA CURSOR LEFT (VDI 5, ESCAPE 7)/ Cursor left (VT52 ESC D)
v_curleft:
vt_seq_D:         subq.w   #1,d0
                  bra      set_cursor_xy
;Clear screen (VT52 ESC E)
vt_seq_E:         bsr      cursor_off
                  bsr      clear_screen
                  bra.s    vt_seq_H_in
; HOME ALPHA CURSOR (VDI 5, ESCAPE 8)/ Home Cursor (VT52 ESC H)
v_curhome:
vt_seq_H:         bsr      cursor_off
vt_seq_H_in:      clr.l    V_CUR_XY0.w
                  movea.l  v_bas_ad.w,a1
                  move.l   a1,V_CUR_AD.w
                  bra      cursor_on
;Cursor up and insert (VT52 ESC I)
vt_seq_I:         pea      cursor_on(pc)
                  bsr      cursor_off
                  subq.w   #1,d1                  ;Cursor bereits in der obersten Zeile ?
                  blt      scroll_down_page
                  suba.w   V_CEL_WR.w,a1          ;eine Zeile nach oben
                  move.l   a1,V_CUR_AD.w
                  move.w   d1,V_CUR_XY1.w
                  rts
; ERASE TO END OF ALPHA SRCEEN (VDI 5, ESCAPE 9)/ Erase to end of page (VT52 ESC J)
v_eeos:
vt_seq_J:         bsr.s    vt_seq_K               ;Bis zum Zeilenende loeschen
                  move.w   V_CUR_XY1.w,d1         ;Textzeile
                  move.w   V_CEL_MY.w,d2          ;maximale Textzeile
                  sub.w    d1,d2                  ;Anzahl der zu loeschenden Textzeilen
                  beq.s    vt_seq_J_exit
                  movem.l  d2-d7/a1-a6,-(sp)
                  movea.l  v_bas_ad.w,a1
                  addq.w   #1,d1
                  mulu     V_CEL_WR.w,d1
                  adda.l   d1,a1                  ;Startadresse
                  move.w   d2,d7
                  mulu     V_CEL_HT.w,d7
                  subq.w   #1,d7                  ;Anzahl der zu loeschenden Bildzeilen -1
                  bra      clear_lines            ;Zeilen loeschen/Register zurueck
vt_seq_J_exit:    rts
; ERASE TO END OF ALPHA TEXT LINE (VDI 5, ESCAPE 10)
v_eeol:
;Clear to end of line (VT52 ESC K)
vt_seq_K:         bsr      cursor_off
                  move.w   V_CEL_MX.w,d2
                  sub.w    d0,d2                  ;Anzahl der zu loeschenden Zeichen
                  bsr      clear_line_part
                  bra      cursor_on
;Insert line (VT52 ESC I)
vt_seq_L:         pea      cursor_on(pc)
                  bsr      cursor_off
                  bsr      set_x0                 ;Cursor an Zeilenanfang
                  movem.l  d2-d7/a1-a6,-(sp)      ;Register sichern
                  move.w   V_CEL_MY.w,d5
                  sub.w    d1,d5                  ;letzte Zeile ?
                  beq.s    vt_seq_L_exit

                  movea.l  v_bas_ad.w,a0
                  movea.l  a0,a1
                  movea.w  BYTES_LIN.w,a2
                  movea.w  a2,a3
                  move.w   V_CEL_HT.w,d0
                  mulu     d0,d1
                  move.w   d1,d3
                  add.w    d0,d3
                  move.w   V_CEL_MX.w,d4
                  lsl.w    #3,d4
                  addq.w   #7,d4
                  mulu     d0,d5
                  subq.w   #1,d5
                  moveq    #3,d7
                  moveq    #0,d0
                  moveq    #0,d2
                  jsr      bitblt_in
                  movea.l  v_bas_ad.w,a1
                  move.w   V_CUR_XY1.w,d0
                  mulu     V_CEL_WR.w,d0
                  adda.l   d0,a1
                  bra      clear_line2

vt_seq_L_exit:    movea.l  V_CUR_AD.w,a1          ;Startadresse
                  bra      clear_line2            ;Zeile loeschen/ Register zurueck

;Delete Line (VT52 ESC M)
vt_seq_M:         pea      cursor_on(pc)
                  bsr      cursor_off
                  bsr      set_x0                 ;Cursor an Zeilenanfang
                  movem.l  d2-d7/a1-a6,-(sp)      ;Register sichern
                  move.w   V_CEL_MY.w,d7
                  sub.w    d1,d7                  ;nur letzte Zeile loeschen ?
                  beq.s    vt_seq_M_last
                  move.w   V_CEL_HT.w,d3
                  moveq    #0,d0
                  mulu     d3,d1
                  moveq    #0,d2
                  add.w    d1,d3
                  exg      d1,d3
                  movem.w  V_CEL_MX.w,d4-d5
                  addq.w   #1,d4
                  lsl.w    #3,d4                  ;EVDI fix: was #4, twice as wide as the screen
                  subq.w   #1,d4
                  mulu     V_CEL_HT.w,d5
                  subq.w   #1,d5
                  sub.w    d3,d5                  ;EVDI fix: was d1: the line above the last one did not move
                  bra      scroll_up2
vt_seq_M_last:    bra      clear_line2

;Set cursor position (VT52 ESC Y)
vt_seq_Y:         move.l   #vt_set_y,con_state.w  ;Sprungadresse
                  rts
;y-Koordinate setzen
vt_set_y:         subi.w   #32,d1
                  bsr.s    vt_set_max             ;EVDI: a character below the space bar: the last line, as in TOS
                  move.w   V_CUR_XY0.w,d0
                  move.l   #vt_set_x,con_state.w  ;Sprungadresse
                  bra      set_cursor_xy
;x-Koordinate setzen
vt_set_x:         subi.w   #32,d1
                  bsr.s    vt_set_max
                  move.w   d1,d0
                  move.w   V_CUR_XY1.w,d1
                  move.l   #vt_con,con_state.w    ;Sprungadresse
                  bra      set_cursor_xy

vt_set_max:       bpl.s    vt_set_max_exit        ;set_cursor_xy makes the largest one of it
                  move.w   #$7fff,d1
vt_set_max_exit:  rts

;Foreground color (VT52 ESC b)
vt_seq_b:         move.l   #vt_set_b,con_state.w
                  rts
vt_set_b:         lea      V_COL_FG.w,a1
                  lea      con_fg(pc),a0
vt_set_col:       moveq    #$0f,d0
                  and.w    d0,d1                  ;ausmaskieren
vt_write_col:     move.w   d1,(a1)
                  move.l   #vt_con,con_state.w    ;Sprungadresse
                  lea      color_remap(pc),a1     ;EVDI: the colour of the palette as it is now
                  move.b   0(a1,d1.w),d1
                  add.w    d1,d1
                  movea.l  linea_wk_ptr(pc),a1
                  adda.w   d1,a1
                  move.w   c_palette(a1),(a0)
                  rts
;Background color (VT52 ESC c)
vt_seq_c:         move.l   #vt_set_c,con_state.w
                  rts
vt_set_c:         lea      V_COL_BG.w,a1
                  lea      con_bg(pc),a0
                  bra.s    vt_set_col
;Erase to start of page (VT52 ESC d)
vt_seq_d:         bsr.s    vt_seq_o               ;ab Zeilenanfang loeschen
                  move.w   V_CUR_XY1.w,d1         ;Textzeile
                  beq.s    vt_seq_d_exit
                  movem.l  d2-d7/a1-a6,-(sp)
                  mulu     V_CEL_HT.w,d1
                  move.w   d1,d7
                  subq.w   #1,d7                  ;Zeilenzaehler

                  movea.l  v_bas_ad.w,a1
                  bra      clear_lines            ;loeschen/Register zurueck
vt_seq_d_exit:    rts
;Show cursor (VT52 ESC e)
vt_seq_e:         tst.w    V_HID_CNT.w
                  beq.s    vt_seq_e_exit
                  move.w   #1,V_HID_CNT.w
                  bra      cursor_on
vt_seq_e_exit:    rts
;Hide cursor (VT52 ESC f)
vt_seq_f:         bra      cursor_off
;Save cursor (VT52 ESC j)
vt_seq_j:         bset     #CURSOR_SAVED,V_STAT_0.w
                  move.l   V_CUR_XY0.w,V_SAV_XY.w
                  rts
;Restore cursor (VT52 ESC k)
vt_seq_k:         movem.w  V_SAV_XY.w,d0-d1
                  bclr     #CURSOR_SAVED,V_STAT_0.w
                  bne      set_cursor_xy
                  moveq    #0,d0
                  moveq    #0,d1
                  bra      set_cursor_xy
;Erase line (VT52 ESC l)
vt_seq_l:         bsr      cursor_off
                  bsr      set_x0                 ;Zeilenanfang
                  bsr      clear_line
                  bra      cursor_on
;Erase to line start (VT52 ESC o)
vt_seq_o:         bsr      cursor_off             ;EVDI: the column of the cursor goes too, as in TOS
                  move.w   d0,d2                  ;Spaltenanzahl -1
                  movea.l  v_bas_ad.w,a1
                  mulu     V_CEL_WR.w,d1
                  adda.l   d1,a1                  ;Zeilenanfang
                  bsr      clear_line_part
                  bra      cursor_on

;REVERSE VIDEO ON (VDI 5, ESCAPE 13)/Reverse video (VT52 ESC p)
v_rvon:
vt_seq_p:         bset     #CURSOR_INVERSE,V_STAT_0.w
                  rts
; REVERSE VIDEO OFF (VDI 5, ESCAPE 14)/Normal Video (VT52 ESC q)
v_rvoff:
vt_seq_q:         bclr     #CURSOR_INVERSE,V_STAT_0.w
                  rts
;Wrap at end of line (VT52 ESC v)
vt_seq_v:         bset     #CURSOR_WRAP,V_STAT_0.w

                  rts
;Discard end of line (VT52 ESC w)
vt_seq_w:         bclr     #CURSOR_WRAP,V_STAT_0.w
                  rts

scroll_up_page:   movem.l  d2-d7/a1-a6,-(sp)
                  moveq    #0,d0                  ;xs
                  move.w   V_CEL_HT.w,d1          ;ys
                  moveq    #0,d2                  ;dx
                  moveq    #0,d3                  ;yd
                  movem.w  V_CEL_MX.w,d4-d5
                  addq.w   #1,d4
                  lsl.w    #3,d4
                  subq.w   #1,d4                  ;dx
                  mulu     V_CEL_HT.w,d5
                  subq.w   #1,d5                  ;dy
scroll_up2:       moveq    #3,d7                  ;Modus fuer bitblt
                  movea.l  v_bas_ad.w,a0
                  movea.l  a0,a1
                  movea.w  BYTES_LIN.w,a2
                  movea.w  a2,a3
                  jsr      bitblt_in
                  movea.l  v_bas_ad.w,a1
                  move.w   V_CEL_MY.w,d0
                  mulu     V_CEL_WR.w,d0
                  adda.l   d0,a1
                  bra.s    clear_line2

scroll_down_page: movem.l  d2-d7/a1-a6,-(sp)
                  moveq    #0,d0                  ;xs
                  moveq    #0,d1                  ;ys
                  moveq    #0,d2                  ;xd
                  move.w   V_CEL_HT.w,d3          ;yd
                  movem.w  V_CEL_MX.w,d4-d5
                  addq.w   #1,d4
                                                  ;EVDI fix: addq #1,d5 taken out: one line of text too many, it was written behind the screen
                  lsl.w    #3,d4
                  subq.w   #1,d4                  ;dx
                  mulu     d3,d5
                  subq.w   #1,d5                  ;dy
                  moveq    #3,d7                  ;Modus fuer bitblt
                  movea.l  v_bas_ad.w,a0
                  movea.l  a0,a1
                  movea.w  BYTES_LIN.w,a2
                  movea.w  a2,a3
                  jsr      bitblt_in
                  movea.l  v_bas_ad.w,a1
                  bra.s    clear_line2

clear_line:       movem.l  d2-d7/a1-a6,-(sp)
;Eingabe
;a1.l v_bas_ad + (Pixelzeilen*BYTES_LIN)
clear_line2:      move.w   V_CEL_HT.w,d7
                  subq.w   #1,d7
;d7.w Zeilenzaehler
clear_lines:      move.w   con_bg,d6          ;EVDI fix: with a background that was not white the address was multiplied by four: crash
                  swap     d6
                  move.w   con_bg,d6

                  move.w   V_CEL_MX.w,d4

                  move.w   BYTES_LIN.w,d5
                  move.w   d4,d2
                  addq.w   #1,d2                  ;Zeichenanzahl pro Zeile
                  lsl.w    #4,d2
                  sub.w    d2,d5                  ;Abstand zur naechsten Zeile

clear_line_bloop: move.w   d4,d2
clear_line_loop:  REPT 4
                  move.l   d6,(a1)+
                  ENDR
                  dbra     d2,clear_line_loop
                  adda.w   d5,a1
                  dbra     d7,clear_line_bloop

                  movem.l  (sp)+,d2-d7/a1-a6
                  rts

;Bildschirm loeschen

;Eingaben
; -
;Ausgaben
;kein Register wird zerstoert
clear_screen:     movem.l  d2-d7/a1-a6,-(sp)
                  move.w   V_CEL_MY.w,d7          ;Textzeilenanzahl -1
                  addq.w   #1,d7
                  mulu     V_CEL_HT.w,d7
                  subq.w   #1,d7                  ;Zeilenanzahl -1
                  movea.l  v_bas_ad.w,a1
                  bra      clear_lines

;Bereich einer Textzeile loeschen
;Eingaben
;d2.w Spaltenanzahl -1
;a1.l Adresse
;a2.w Bytes pro Zeile
;Ausgaben
;d0-d2/a0-a1 werden zerstoert
clear_line_part:  move.l   d3,-(sp)
                  move.w   con_bg,d3          ;Hintergrundfarbe
                  swap     d3
                  move.w   con_bg,d3

                  move.w   V_CEL_HT.w,d1
                  subq.w   #1,d1                  ;Zeilenzaehler

                  move.w   d2,d0
                  addq.w   #1,d0
                  lsl.w    #4,d0
                  movea.w  BYTES_LIN.w,a0
                  suba.w   d0,a0

clear_lpart_bloop:move.w   d2,d0
clear_lpart_loop: move.l   d3,(a1)+
                  move.l   d3,(a1)+
                  move.l   d3,(a1)+
                  move.l   d3,(a1)+
                  dbra     d0,clear_lpart_loop
                  adda.w   a0,a1
                  dbra     d1,clear_lpart_bloop

                  move.l   (sp)+,d3
                  rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; 'Bitblocktransfer'

;Bitblocktransfer
;Vorgaben:
;Register d0-a6 duerfen veraendert werden
;Eingaben:
;d0.w xq
;d1.w yq
;d2.w xz
;d3.w yz
;d4.w Breite - 1 (dx)
;d5.w Hoehe - 1 (dy)
;d7.w Verknuepfungsmodus
;a0.l Quellblockadresse
;a1.l Zielblockadresse
;a2.w Bytes pro Quellzeile
;a3.w Bytes pro Zielzeile
;Ausgaben:
;-
bitblt_in:        movea.l  aes_wk_ptr(pc),a6

                  move.w   d7,r_wmode(a6)
                  move.l   a0,r_saddr(a6)
                  move.l   a1,r_daddr(a6)
                  move.w   a2,r_swidth(a6)
                  move.w   a3,r_dwidth(a6)
                  move.w   r_planes(a6),d6
                  move.w   d6,r_splanes(a6)
                  move.w   d6,r_dplanes(a6)

                  movea.l  bitblt_ptr(pc),a4
                  jmp      (a4)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;'Initialisierung'

;Aufloesungsabhaengige Daten initialisieren
;Eingaben
;xres, yres, line_width, pixw, pixh, fonts
;Ausgaben
;kein Register wird zerstoert
init_res:         movem.l  d0-d2/a0-a2,-(sp)

                  move.w   #16,PLANES.w

                  lea      DEV_TAB.w,a1           ;work_out fuer v_opnwk/v_opnvwk
                  move.w   V_REZ_HZ.w,(a1)
                  subq.w   #1,(a1)+               ;adressierbare Rasterbreite
                  move.w   V_REZ_VT.w,(a1)
                  subq.w   #1,(a1)+               ;adressierbare Rasterhoehe
                  clr.w    (a1)+                  ;genaue Skalierung moeglich !
                  move.l   (a2)+,(a1)+            ;Pixelbreite/Pixelhoehe
                  moveq    #39,d0                 ;40 Elemente kopieren
                  movea.l  nvdi_struct(pc),a0
                  movea.l  _nvdi_opnwk_work_out(a0),a0
                  lea      10(a0),a0              ;work_out + 5
init_res_opn:     move.w   (a0)+,(a1)+
                  dbra     d0,init_res_opn

                  movea.l  nvdi_struct(pc),a1
                  move.w   _nvdi_modecode(a1),d0  ;Falcon-Modecode
                  move.w   #278,d1
                  cmpi.w   #640,V_REZ_HZ.w
                  bge.s    init_res_flc_x
                  add.w    d1,d1                  ;Pixelbreite verdoppeln
init_res_flc_x:   move.w   d1,DEV_TAB3.w
                  move.w   #278,d1
                  cmpi.w   #400,V_REZ_VT.w
                  bge.s    init_res_flc_y
                  add.w    d1,d1                  ;Pixelhoehe verdoppeln
init_res_flc_y:   move.w   d1,DEV_TAB4.w
                  move.w   #256,DEV_TAB13.w       ;Farbanzahl
                  move.w   #1,DEV_TAB35.w         ;Farbdarstellungsflag
                  clr.w    DEV_TAB39.w            ;Anzahl der Farbabstufungen

                  moveq    #11,d0
                  lea      SIZ_TAB.w,a1           ;work_out[45-56]
init_res_opn2:    move.w   (a0)+,(a1)+
                  dbra     d0,init_res_opn2

                  moveq    #44,d0                 ;45 Elemente kopieren
                  movea.l  nvdi_struct(pc),a0
                  movea.l  _nvdi_extnd_work_out(a0),a0
                  lea      INQ_TAB0.w,a1          ;work_out fuer vq_extnd
init_res_ext:     move.w   (a0)+,(a1)+
                  dbra     d0,init_res_ext

                  move.w   DEV_TAB39.w,INQ_TAB1.w ;Anzahl der Farbabstufungen
                  move.w   PLANES.w,INQ_TAB4.w    ;Anzahl der Bildebenen
                  move.w   DEV_TAB35.w,INQ_TAB5.w ;CLUT-Unterstuetzung
                  move.w   #2200,INQ_TAB6.w       ;Anzahl der Rasteroperationen
init_res_exit:    movem.l  (sp)+,d0-d2/a0-a2
                  rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;Expandier-Tabelle erstellen

build_exp:        movem.l  d0-d2/a0-a1,-(sp)
                  lea      expand_tab(pc),a0
                  moveq    #0,d0                  ;Zaehler
build_exp_bloop:  move.w   d0,d1                  ;Bitmuster
                  moveq    #7,d2
build_exp_loop:   clr.w    (a0)+
                  add.b    d1,d1                  ;Bit gesetzt?
                  bcs.s    build_exp_next
                  not.w    -2(a0)
build_exp_next:   dbra     d2,build_exp_loop
                  addq.w   #1,d0
                  cmp.w    #256,d0                ;alle 256 Bitmuster durch?
                  blt.s    build_exp_bloop
                  movem.l  (sp)+,d0-d2/a0-a1
                  rts

build_color_maps: movem.l  d0/a0-a2,-(sp)
                  movea.l  nvdi_struct(pc),a2
                  movea.l  _nvdi_colmaptab(a2),a2

                  movea.l  _color_map_ptr(a2),a0
                  lea      color_map(pc),a1
                  moveq    #63,d0
copy_map_loop:    move.l   (a0)+,(a1)+
                  dbra     d0,copy_map_loop

                  movea.l  _color_remap_ptr(a2),a0
                  lea      color_remap(pc),a1
                  moveq    #63,d0
copy_remap_loop:  move.l   (a0)+,(a1)+
                  dbra     d0,copy_remap_loop

                  movem.l  (sp)+,d0/a0-a2
                  rts

;Die Felder rgb_in_tab und rgb_out_tab fuer vs_color/vq_color initialisieren
init_rgb_tabs:    movem.l  d0-d1/a0,-(sp)

                  move.w   #$ffff,and_mask
                  clr.w    or_mask

                  lea      rgb_in_tab(pc),a0
                  moveq    #0,d0
init_rgb_in:      move.w   d0,d1
                  mulu     #31,d1                 ;*hoechste Intensitaet
                  add.l    #500,d1                ;runden
                  divu     #1000,d1
                  move.b   d1,(a0)+
                  addq.w   #1,d0
                  cmp.w    #1000,d0
                  ble.s    init_rgb_in

                  lea      rgb_out_tab(pc),a0
                  moveq    #0,d0
init_rgb_out:     move.w   d0,d1
                  mulu     #1000,d1
                  addi.l   #15,d1                 ;runden
                  divu     #31,d1
                  move.w   d1,(a0)+
                  addq.w   #1,d0
                  cmp.w    #31,d0
                  ble.s    init_rgb_out

                  movem.l  (sp)+,d0-d1/a0
                  rts

;EVDI: what vq_color says before anybody has set a colour
init_req_col:     movem.l  d0-d4/a0-a3,-(sp)
                  movea.l  nvdi_struct(pc),a0
                  tst.w    _nvdi_follow(a0)       ;not when a program has called Setscreen: TOS leaves the colours alone then
                  bne.s    init_req_exit
                  lea      req_std(pc),a2
                  moveq    #0,d3
init_req_loop:    bsr      req_color
                  move.w   (a2)+,d2
                  move.w   d2,d0
                  lsr.w    #8,d0
                  bsr.s    init_req_gun
                  move.w   d2,d0
                  lsr.w    #4,d0
                  bsr.s    init_req_gun
                  move.w   d2,d0
                  bsr.s    init_req_gun
                  addq.w   #1,d3
                  cmpi.w   #256,d3
                  blt.s    init_req_loop
init_req_exit:    movem.l  (sp)+,d0-d4/a0-a3
                  rts
init_req_gun:     andi.w   #15,d0                 ;four bits a colour; in true colour it is five, the lowest one 0, but 31 for 15
                  add.w    d0,d0
                  cmpi.w   #30,d0
                  bne.s    init_req_5
                  moveq    #31,d0
init_req_5:       mulu     #1000,d0
                  addi.l   #15,d0
                  divu     #31,d0
                  move.w   d0,(a1)+
                  rts

;VT52-Emulator an die gewaehlte Aufloesung anpassen
;kein Register wird zerstoert
init_vt52:        move.l   a0,-(sp)
                  movea.l  nvdi_struct(pc),a0
                  movea.l  _nvdi_sys_font_info(a0),a0 ;Zeiger auf Informationen ueber den Systemfont
                  move.l   _sf_font_addr(a0),sys_font_addr ;Zeiger auf das Image des Systemfonts
                  move.l   _sf_image(a0),font_image ;Zeiger auf des umsortierte Systemfont-Image
                  move.w   #15,V_COL_FG.w
                  clr.w    V_COL_BG.w
                  move.w   palette_data+30(pc),con_fg ;EVDI: black on white
                  move.w   palette_data(pc),con_bg
                  move.l   #vt_con,con_state.w
                  movea.l  (sp)+,a0
                  rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;'LineA'

;Draw Sprite ($A00D)
;Eingaben
;d0.w x
;d1.w y
;a0.l Zeiger auf die Spritedefinition
;a2.l Zeiger auf den Hintergrundbuffer
;Ausgaben
;d0-d7/a0-a5 werden zerstoert
draw_sprite:      moveq    #15,d2                 ;Breite - 1
                  moveq    #15,d3                 ;Hoehe - 1

                  moveq    #0,d6
                  moveq    #0,d7
                  move.b   7(a0),d6               ;Hintergrundfarbe
                  move.b   9(a0),d7               ;Vordergrundfarbe

                  lea      color_remap(pc),a1
                  move.b   0(a1,d6.w),d6
                  move.b   0(a1,d7.w),d7
                                                  ;EVDI: the original drew every mouse with colours 0 and 1 here, whatever vsc_form had asked for
                  add.w    d6,d6
                  add.w    d7,d7
                  movea.l  aes_wk_ptr(pc),a1
                  lea      c_palette(a1),a1
                  move.w   0(a1,d6.w),d6
                  move.w   0(a1,d7.w),d7

                  sub.w    (a0)+,d0               ;X_Koord - intxhot
                  bpl.s    draw_spr_x2

                  add.w    d0,d2                  ;zu zeichnende Breite - 1
                  bmi      draw_spr_exit

draw_spr_x2:      move.w   DEV_TAB0.w,d4          ;WORK_OUT[0] max. Rasterbreite
                  subi.w   #15,d4
                  sub.w    d0,d4
                  bge.s    draw_spr_y

                  add.w    d4,d2                  ;zu zeichnende Breite - 1
                  bmi      draw_spr_exit

draw_spr_y:       sub.w    (a0)+,d1               ;Y_Koord - intyhot
                  addq.l   #6,a0                  ;Zeiger auf das Sprite-Image
                  bpl.s    draw_spr_y2

                  add.w    d1,d3                  ;zu zeichnende Hoehe - 1
                  bmi      draw_spr_exit
                  add.w    d1,d1
                  add.w    d1,d1
                  suba.w   d1,a0                  ;Sprite-Start korrigieren
                  moveq    #0,d1

draw_spr_y2:      move.w   DEV_TAB1.w,d5          ;WORK_OUT[0] max. Rasterbreite
                  subi.w   #15,d5
                  sub.w    d1,d5
                  bge.s    draw_spr_save

                  add.w    d5,d3                  ;zu zeichnende Hoehe - 1
                  bmi      draw_spr_exit

draw_spr_save:    move.w   d3,(a2)
                  addq.w   #1,(a2)+               ;gespeicherte Zeilenanzahl

                  muls     BYTES_LIN.w,d1
                  movea.l  v_bas_ad.w,a1
                  adda.l   d1,a1                  ;Zeilenadresse

                  movea.l  a1,a4
                  move.w   d0,d4
                  cmp.w    #15,d2                 ;volle Breite?
                  beq.s    draw_spr_saddr
                  moveq    #0,d4
                  tst.w    d0                     ;ueberschreitet den linken Rand?
                  bmi.s    draw_spr_saddr
                  moveq    #-15,d4
                  add.w    DEV_TAB0.w,d4          ;32 Bytes vom rechten Rand entfernt

draw_spr_saddr:   add.w    d4,d4
                  adda.w   d4,a4

                  move.l   a4,(a2)+               ;Adresse des Hintergrunds
                  move.w   #$0100,(a2)+           ;Bereich gesichert
                  movea.w  BYTES_LIN.w,a3
                  lea      -32(a3),a3             ;Abstand zur naechsten Zeile
                  move.w   d3,d5

draw_spr_sloop:   REPT 8
                  move.l   (a4)+,(a2)+
                  ENDR
                  adda.w   a3,a4

                  dbra     d5,draw_spr_sloop

                  movea.w  BYTES_LIN.w,a3
                  suba.w   d2,a3
                  suba.w   d2,a3
                  subq.w   #2,a3

                  adda.w   d0,a1
                  adda.w   d0,a1
                  cmp.w    #15,d2                 ;Mauszeiger an einem der Raender?
                  beq.s    draw_it

                  tst.w    d0                     ;Mauszeiger am linken Rand?
                  bpl.s    draw_it
                  suba.w   d0,a1
                  suba.w   d0,a1
                  neg.w    d0
                  bra.s    draw_spr_bloop

draw_it:          moveq    #0,d0

draw_spr_bloop:   move.w   (a0)+,d4               ;Hintergrundmaske
                  move.w   (a0)+,d5               ;Vordergrundmaske
                  lsl.w    d0,d4                  ;shiften, falls Mauszeiger am linken Rand
                  lsl.w    d0,d5
                  move.w   d2,d1                  ;Breitenzaehler

draw_spr_loop:    add.w    d5,d5                  ;Vordergrundbit gesetzt?
                  bcc.s    draw_spr_bg
                  move.w   d7,(a1)+
                  add.w    d4,d4
                  dbra     d1,draw_spr_loop
                  bra.s    draw_spr_next

draw_spr_bg:      add.w    d4,d4
                  bcc.s    draw_spr_nth
                  move.w   d6,(a1)+
                  dbra     d1,draw_spr_loop
                  bra.s    draw_spr_next

draw_spr_nth:     addq.l   #2,a1
                  dbra     d1,draw_spr_loop

draw_spr_next:    adda.w   a3,a1                  ;naechste Zeile
                  dbra     d3,draw_spr_bloop

draw_spr_exit:    rts

;Undraw Sprite ($A00C)
;Eingaben
;a2.l Zeiger auf den Sprite-Save-Block
;Ausgaben
;d2/a1-a5 werden zerstoert
undraw_sprite:    move.w   (a2)+,d2
                  subq.w   #1,d2                  ;Sprite-Zeilen - 1 wg. dbf
                  bmi.s    undraw_exit
                  movea.l  (a2)+,a1               ;Zieladresse
                  bclr     #0,(a2)                ;Bereich gesichert ?
                  beq.s    undraw_exit

                  movea.w  BYTES_LIN.w,a3
                  lea      -32(a3),a3
                  addq.l   #2,a2                  ;Adresse des Hintergrunds
undraw_spr_loop:  REPT 8
                  move.l   (a2)+,(a1)+
                  ENDR
                  adda.w   a3,a1
                  dbra     d2,undraw_spr_loop

undraw_exit:      rts


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;'7. Escapes'

;VDI-Escapes abarbeiten
;Vorgaben:
;Register d0/a0-a1 koennen veraendert werden
;Eingaben:
;d1.l pb
;a0.l pb
;a6.l Workstation
;Ausgaben:
;-
v_escape:         movea.l  (a0),a1                ;contrl
                  move.w   v_opcode2(a1),d0       ;Unteropcode
;Opcodebereich pruefen
                  cmpi.w   #V_CURTEXT,d0          ;v_curtext()?
                  beq      v_curtext
                  cmp.w    #VQ_CURADDRESS,d0
                  bhi.s    v_escape_unof
                  movem.l  d1-d7/a2-a5,-(sp)
                  movem.l  pb_intin(a0),a2-a5
                  add.w    d0,d0
                  move.w   v_escape_tab(pc,d0.w),d2
                  movea.l  a2,a5
                  movea.l  a1,a0
                  movem.w  V_CUR_XY0.w,d0-d1
                  movea.l  V_CUR_AD.w,a1
                  movea.w  BYTES_LIN.w,a2
                  jsr      v_escape_tab(pc,d2.w)
                  movem.l  (sp)+,d1-d7/a2-a5
v_escape_exit:    rts
v_escape_unof:    movea.l  escape_ptr(pc),a1
                  jmp      (a1)                   ;in normale Escapes einspringen

v_escape_tab:     DC.W v_escape_exit-v_escape_tab
                  DC.W vq_chcells-v_escape_tab    ;1
                  DC.W v_exit-v_escape_tab        ;2
                  DC.W v_enter_cur-v_escape_tab   ;3
                  DC.W v_curup-v_escape_tab       ;4
                  DC.W v_curdown-v_escape_tab     ;5
                  DC.W v_curright-v_escape_tab    ;6
                  DC.W v_curleft-v_escape_tab     ;7
                  DC.W v_curhome-v_escape_tab     ;8
                  DC.W v_eeos-v_escape_tab        ;9
                  DC.W v_eeol-v_escape_tab        ;10
                  DC.W v_curaddress-v_escape_tab  ;11
                  DC.W v_curtext-v_escape_tab     ;12
                  DC.W v_rvon-v_escape_tab        ;13
                  DC.W v_rvoff-v_escape_tab       ;14
                  DC.W vq_curaddress-v_escape_tab ;15

; INQUIRE ADDRESSABLE ALPHA CHARACTER CELLS (VDI 5, ESCAPE 1)
vq_chcells:       move.l   V_CEL_MX.w,d3          ;Spalten / Zeilen
                  addi.l   #$010001,d3
                  swap     d3
                  move.l   d3,(a4)
                  move.w   #2,v_nintout(a0)       ;Eintraege in intout
                  rts

; EXIT ALPHA MODE (VDI 5, ESCAPE 2)
v_exit:           addq.w   #1,V_HID_CNT.w         ;Cursor aus
                  bclr     #CURSOR_STATE,V_STAT_0.w
                  bra      clear_screen           ;Bildschirm loeschen

; ENTER ALPHA MODE (VDI 5, ESCAPE 3)
v_enter_cur:      clr.l    V_CUR_XY0.w            ;Spalte 0/Zeile 0
                  move.l   v_bas_ad.w,V_CUR_AD.w  ;Adresse des Cursors
                  move.l   #vt_con,con_state.w    ;Zeiger auf VT-Routine
                  bsr      clear_screen           ;Bildschirm loeschen
                  bclr     #CURSOR_STATE,V_STAT_0.w
                  move.w   #1,V_HID_CNT.w
                  bra      cursor_on              ;Cursor an

; DIRECT ALPHA CURSOR ADDRESS (VDI 5, ESCAPE 11)
v_curaddress:     move.w   (a5)+,d1               ;Zeile
                  move.w   (a5)+,d0               ;Spalte
                  subq.w   #1,d0
                  subq.w   #1,d1
                  bra      set_cursor_xy

; INQUIRE CURRENT ALPHA CURCOR ADDRESS (VDI 5, ESCAPE 15)
vq_curaddress:    addq.w   #1,d0
                  addq.w   #1,d1
                  move.w   d1,(a4)+               ;intout[0] = Zeile;
                  move.w   d0,(a4)+               ;intout[1] = Spalte;
                  move.w   #2,v_nintout(a0)       ;Eintraege in intout
                  rts

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
                  DATA

dev_name:         DC.B  'Bildschirm 32768 Farben',0
                  EVEN


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;'Laufzeitdaten'

                  BSS

nvdi_struct:      DS.L 1                          ;Zeiger auf nvdi_struct oder 0
driver_struct:    DS.L  1

aes_wk_ptr:       DS.L 1                          ;Zeiger auf die AES-Workstation
linea_wk_ptr:     DS.L 1                          ;Zeiger auf die AES-Workstation

old_xbios_vc:     DS.L 1                          ;alter Xbios-Vektorinhalt
bios_tab:         DS.L 5                          ;alte NVDI-Bios-Vektoren
mouse_tab:        DS.L 4                          ;alte Vektoren in mouse_tab

escape_ptr:       DS.L  1
bitblt_ptr:       DS.L  1

mouse_len:        DS.W 1
mouse_addr:       DS.L 1
mouse_stat:       DS.W 1
mouse_savebuf:    DS.B 32*16

and_mask:         DS.W 1
or_mask:          DS.W 1
con_fg:           DS.W 1                          ;EVDI: the console's two colours
con_bg:           DS.W 1
                  CNOP     0,16
                  DS.L 4                          ;the colours the list is made for (all zero: right for black on black)
vt_fours:         DS.L 32
rgb_in_tab:       DS.B 1002
rgb_out_tab:      DS.W 32

;Farbumwandlungstabelle fuer 256 Farben
color_map:        DS.B 256
;Tabelle fuer die Umwandlung von Farbebenenflag zu Farbnummer
color_remap:      DS.B 256

expand_tab:       DS.B 16*256

sys_font_addr:    DS.L  1
font_image:       DS.L  1

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;END
