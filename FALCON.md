# EVDI on the Falcon: EVDIFALC.PRG

State on 27 December 2026: works in the emulator with TOS 4.04. It has not been on a real Falcon yet.

- It goes into the AUTO folder like EVDI.PRG. Only use one of the two.
- All video modes of TOS 4.0x: RGB and VGA, 320 and 640 wide, overscan, interlace and double lines, 2, 4, 16 and 256 colours and true colour.
- It takes about 465K of memory, 400K if the machine has less than 2MB.
- No FPU is needed. Fast RAM is used if there is any.
- It stays out on a graphics card, behind a resolution extender that has changed the size of the screen, next to NVDI or fVDI, and under MiNT or MagiC. It says so.

## Speed

GemBench 6 display average, where 100% is a standard 8MHz STE with TOS 2.06. TOS 4.04 in 640x200, from the emulator, for all three.

<!-- ftable -->

| | TOS by itself | NVDI 5.03 | EVDI 0.20 |
|---|---|---|---|
| 4 colours | 161% | 514% | **778%** |
| 16 colours | 137% | 424% | **603%** |
| 256 colours | 111% | 297% | **441%** |
| true colour | 86% | 233% | **335%** |

<!-- end -->

With 256 colours and true colour a real Falcon will be a bit slower than that, with all three, as the video takes more of the memory's time there. I do not have figures from a real one.

## Not known yet

- How fast it is on a real Falcon.
- Accelerators. None has been tried. The 68060 of a CT60 needs a test of its own.
- Resolution extenders like Videlity, BlowUP and ScreenBlaster.
- Graphics cards like the SuperVidel are not supported.

## If you want to test it

1. Put EVDIFALC.PRG into the AUTO folder and reset. It shows its text for a moment and then "Installed.". If the Falcon will not start with it, hold down Control while it starts and nothing in the AUTO folder is run.
2. Look at the desktop in 16, 256 and true colour: colours, windows, text, and the mouse at all four edges. Change the video mode from the desktop as well.
3. Run GemBench 6 with and without it in the same mode and take a photo of both.
4. Use the programs you use most. If something looks wrong, which video mode was it, which program, and a photo please.
