; EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 (LICENSE) with additional terms: keep this line, mark changes (ADDITIONAL_TERMS.md).
; blwait.inc - Part of EVDI. New code, 24 December 2026.
; Keep the blitter going until it is done, 68000 only. \1 data register with the start byte (sharing, no pattern: this also writes the
; pattern line), \2 address of the start byte, \3 how many restarts between two looks. A plain move writes first and fetches the
; next instruction while the blitter asks for the bus, so each restart costs 20 to 24 cycles instead of the 38 of the usual
; bset/nop/bne. Starting it when it has finished does nothing (its line count is 0), as with the last round of the usual loop.
BLWAIT            MACRO
blw\@:            REPT     \3
                  move.b   \1,(\2)
                  ENDR
                  tst.b    (\2)
                  bmi.s    blw\@
                  ENDM
; The same with a pattern: the register also holds the line of the pattern and the blitter counts it on, so it has to be read and written back
; without the blitter in between: tas, as in Atari's own code. With bset (as in the original, and here up to 0.13) the blitter can take the bus between the
; read and the write; then an old line goes back and the pattern jumps from there on: 34 of 4000 fills of the whole screen (tests/pattest).
; \1 free (was the data register with 7), \2 address of the start byte, \3 how many restarts between two looks
BLWAITP           MACRO
blw\@:            REPT     \3
                  tas      (\2)
                  nop
                  ENDR
                  bmi.s    blw\@
                  ENDM
