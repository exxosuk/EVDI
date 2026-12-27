; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; flcpal.inc - EVDI: the colours TOS 4 has when a workstation is opened, for the first FLC_PENS pens. Included by the Falcon's drivers in
; init_palette. Goes through the driver's own set_color_rgb, which sets the hardware with VsetRGB. d0-d4/a0-a1 are used.
; Pen by pen as measured on TOS 4.04 (tests/mkpal.py), four bits each for red, green and blue.
                  moveq    #0,d3
flc_pal_loop:     move.w   d3,d0
                  add.w    d0,d0
                  lea      flc_pal(pc),a0
                  move.w   0(a0,d0.w),d4
                  move.w   d4,d0
                  bsr.s    flc_pal_gun
                  move.w   d0,d2                  ;blue
                  lsr.w    #4,d4
                  move.w   d4,d0
                  bsr.s    flc_pal_gun
                  move.w   d0,d1                  ;green
                  lsr.w    #4,d4
                  move.w   d4,d0
                  bsr.s    flc_pal_gun            ;red
                  move.w   d3,-(sp)
                  bsr      set_color_rgb
                  move.w   (sp)+,d3
                  addq.w   #1,d3
                  cmpi.w   #FLC_PENS,d3
                  blt.s    flc_pal_loop
                  bra      init_pal_exit
flc_pal_gun:      andi.w   #15,d0
                  mulu     #1000,d0
                  addq.l   #7,d0
                  divu     #15,d0                 ;0 - 1000
                  rts
flc_pal:
                  DC.W     $0fff,$0000,$0f00,$00f0,$000f,$00ff,$0ff0,$0f0f,$0bbb,$0888,$0a00,$00a0
                  DC.W     $000a,$00aa,$0aa0,$0a0a
                  IFGT     FLC_PENS-16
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
                  ENDC
