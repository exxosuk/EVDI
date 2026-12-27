; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; moveup.s - puts the program on a 16 byte boundary before it does anything else. Part of EVDI. New code, 26 December 2026.
; TOS puts programs on any even address (the ST536 TOS on 4 bytes). For a 68020 or later every long that is only on an even one is two accesses to memory instead of one,
; and the ST536 reads memory in bursts of 16 bytes that start on a multiple of 16: with the program somewhere else, nothing that is lined up in the sources is lined up
; in memory. So it moves itself up by as much as is missing, 2 to 14 bytes. TOS has put the addresses in while it loaded the program and has thrown the list of their places
; away; tools/build.py keeps a copy of it in the program (reloc_table: the same coding: a long, then bytes from one place to the next, 1 for 254 bytes without one, 0 at the end).
; Not on a 68000 or 68010, which reads memory in words in any case. At the start of install, in user mode, with nothing changed yet:
;   a5 basepage     ->  d5 bytes it has moved. All other registers can be changed; goes on at ins_placed
install:          movea.l  4(sp),a5               ;basepage
                  moveq    #0,d5
                  move.l   8(a5),d4               ;where the text is
                  neg.l    d4
                  andi.l   #15,d4                 ;d4 how far up
                  beq      ins_placed
                  clr.l    -(sp)
                  move.w   #32,-(sp)              ;Super
                  trap     #1
                  addq.l   #6,sp
                  move.l   d0,d7
                  move.l   ($5a0).w,d0            ;the cookie jar
                  beq      mu_leave
                  movea.l  d0,a0
mu_cookie:        move.l   (a0)+,d0
                  beq      mu_leave
                  move.l   (a0)+,d3
                  cmpi.l   #'_CPU',d0
                  bne.s    mu_cookie
                  cmpi.w   #20,d3                 ;d3 which CPU
                  bcs      mu_leave
; What moves the program cannot be in it: copied behind its end first.
                  movea.l  24(a5),a2
                  adda.l   28(a5),a2
                  lea      64(a2),a2
                  movea.l  a2,a1
                  lea      mu_code(pc),a0
                  moveq    #(mu_code_end-mu_code)/2-1,d0
mu_copy:          move.w   (a0)+,(a1)+
                  dbra     d0,mu_copy
                  lea      ins_moved(pc),a3       ;where it goes on, in the new place
                  adda.l   d4,a3
                  movea.l  #reloc_table,a4        ;and where the list is then
                  adda.l   d4,a4
                  jsr      mu_flush-mu_code(a2)   ;(flushes what the instruction cache may have had for this place, and comes back: the program is still there)
                  jmp      (a2)

mu_code:          movea.l  24(a5),a0              ;the end of text and data
                  movea.l  a0,a1
                  adda.l   d4,a1
                  move.l   12(a5),d0
                  add.l    20(a5),d0
                  lsr.l    #1,d0
mu_words:         move.w   -(a0),-(a1)
                  subq.l   #1,d0
                  bne.s    mu_words
                  movea.l  (a4)+,a0               ;the addresses in it
                  adda.l   a1,a0
mu_address:       add.l    d4,(a0)
mu_next:          moveq    #0,d0
                  move.b   (a4)+,d0
                  beq.s    mu_bss
                  cmpi.b   #1,d0
                  bne.s    mu_far
                  lea      254(a0),a0
                  bra.s    mu_next
mu_far:           adda.l   d0,a0
                  bra.s    mu_address
mu_bss:           add.l    d4,8(a5)               ;the basepage
                  add.l    d4,16(a5)
                  add.l    d4,24(a5)
                  movea.l  24(a5),a0
                  move.l   28(a5),d0
                  lsr.l    #2,d0
mu_clear:         clr.l    (a0)+
                  subq.l   #1,d0
                  bpl.s    mu_clear
                  move.l   a3,-(sp)
mu_flush:         cmpi.w   #40,d3
                  bcc.s    mu_040
                  dc.w     $4e7a,$0002            ;movec cacr,d0
                  ori.w    #$0808,d0              ;both caches empty
                  dc.w     $4e7b,$0002            ;movec d0,cacr
                  rts
mu_040:           dc.w     $f4f8                  ;cpusha bc
                  rts
mu_code_end:

ins_moved:        move.l   d4,d5
mu_leave:         move.l   d7,-(sp)
                  move.w   #32,-(sp)
                  trap     #1
                  addq.l   #6,sp
ins_placed:
