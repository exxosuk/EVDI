# EVDI: what has changed

EVDI started out as the VDI of the MagiC operating system, (C) 1990-98 Sven & Wilfried Behne. It has been changed by EXXOS since 24 December 2026. The first line of each file says whether it is new or changed.

## 0.22 - 1 January 2027

- Falcon with a 68040 or 68060 (CT60, CT63) and fast RAM: scrolling works in a different way, which should be quicker. It was the one test where NVDI was still ahead on a real CT63. Measured on a real one since then, by coonsgm on the forum: VDI Scroll in GemBench 6 takes 1.165 seconds, with 0.20 it was 1.925 and with NVDI 1.475.
- Falcon with a 68060: a few instructions which that processor does not have itself are not used any more.
- EVDI has to come before MINT.PRG in the AUTO folder. If it does not, it now says so on the screen, and the read me files say it as well.

Nothing else has changed, so on an ST, STE, ST536, STE536 or a Falcon with its own 68030 it is as fast as 0.20. Version 0.21 was not published, its changes are in here.

## 0.20 - 27 December 2026

The first public version.

- Falcon: text, small boxes and lines are quicker, above all short strings.
- Drawing a very long way outside of the screen does not upset the machine any more.
- TOS 1.04 to 4.04 have a fault of their own at the start: now and then the desktop comes up in the wrong resolution, or with bombs. EVDI keeps it away.
- 68030: some values could have stayed in its data cache for too long.
- Text turned by 90 degrees with a letter in it that the font does not have could crash, a fault of the original.
- Reading a pixel outside of the screen gives 0.

## Up to 0.19, compared with the original

- One program for the AUTO folder. The original is a part of MagiC and does not run by itself.
- New drawing routines for the 68000 and others for the 68030: text, text effects, justified text, boxes, lines, filled shapes, icons, scrolling and other copies.
- Programs get into the VDI and out of it again quicker.
- Text on the console, that is programs without windows and everything in the AUTO folder.
- The Falcon's video modes up to true colour, in a program of their own.
- The blitter does what it is quicker at. Fast RAM is used if there is any.
- It follows programs that change the resolution, and covers Line-A as well.
- Some faults of the original are gone: the end of squeezed justified text, very long lines, large fills with a pattern.
