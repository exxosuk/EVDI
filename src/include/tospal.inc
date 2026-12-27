; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; tospal.inc - EVDI: the colours TOS sets whenever a workstation is opened. Included by the three screen drivers in
; init_palette. d0/a0/a1 are used. TOS 1.06 (STE) and later have 16 steps a colour, before that 8. In medium and high resolution TOS
; hands over a list of 4 colours and the system takes 16, so the first 12 of the next list land in colours 4 to 15.
; TOS_PAL is 0 for low resolution, 1 for the others.
                  movea.l  $4f2.w,a0              ;_sysbase
                  move.w   2(a0),d0               ;TOS version
                  lea      tos_pal2(pc),a0
                  cmpi.w   #$0106,d0
                  bcc.s    tos_pal_set
                  lea      tos_pal1(pc),a0
tos_pal_set:
                  IFEQ     TOS_PAL
                  addq.l   #8,a0
                  ENDC
                  clr.l    $45a.w                 ;colorptr: no older list may follow at the next VBL
                  lea      ST_PALETTE.w,a1
                  moveq    #15,d0
tos_pal_loop:     move.w   (a0)+,(a1)+
                  dbra     d0,tos_pal_loop
                  bra.s    init_pal_read
tos_pal2:         DC.W     $0fff,$0f00,$00f0,$0000
                  DC.W     $0fff,$0f00,$00f0,$0ff0,$000f,$0f0f,$00ff,$0555,$0333,$0f33,$03f3,$0ff3,$033f,$0f3f,$03ff,$0000
tos_pal1:         DC.W     $0777,$0700,$0070,$0000
                  DC.W     $0777,$0700,$0070,$0770,$0007,$0707,$0077,$0555,$0333,$0733,$0373,$0773,$0337,$0737,$0377,$0000
init_pal_read:
