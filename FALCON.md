# EVDI on the Falcon: EVDIFALC.PRG

State on 1 January 2027: works in the emulator with TOS 4.04, and on a real Falcon as well: version 0.20 with its own 68030, version 0.22 with a CT63 (68060 at 95MHz). The results are further down.

- It goes into the AUTO folder like EVDI.PRG. Only use one of the two.
- All video modes of TOS 4.0x: RGB and VGA, 320 and 640 wide, overscan, interlace and double lines, 2, 4, 16 and 256 colours and true colour.
- It takes about 465K of memory, 400K if the machine has less than 2MB.
- No FPU is needed. Fast RAM is used if there is any.
- It stays out on a graphics card, behind a resolution extender that has changed the size of the screen, next to NVDI or fVDI, and under MagiC. It says so.
- With MiNT it has to come before MINT.PRG in the AUTO folder, or it will not load.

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

NVDI had the blitter switched on for these. By itself it switches it off on a Falcon, and then it gets 474% with 4 colours.

With 256 colours and true colour a real Falcon will be a bit slower than that, with all three, as the video takes more of the memory's time there. I only have figures from a real one with 4 colours so far.

## On a real Falcon

These are from coonsgm on the forum, with NVDI 5.03, EVDI 0.20 (30 December 2026) and EVDI 0.22 (1 January 2027). TOS 4.04, 640x200, 4 colours, GemBench 6.31. Times are seconds, so less is better.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 68030, NVDI 5.03 | 3.495 | 1.025 | 1.350 | 3.615 | 4.725 | 6.130 | 3.580 | 2.805 | 3.095 | 5.800 | 434% |
| **68030, EVDI 0.20** | 3.310 | 0.550 | 0.720 | 1.315 | 2.215 | 6.050 | 1.925 | 2.165 | 1.915 | 6.165 | **672%** |
| EVDI 0.20 / NVDI | 1.06 | 1.86 | 1.88 | 2.75 | 2.13 | 1.01 | 1.86 | 1.30 | 1.62 | 0.94 | 1.55 |
| CT63 at 95MHz, NVDI 5.03 | 1.000 | 0.085 | 0.285 | 0.220 | 0.500 | 2.055 | 0.470 | 1.475 | 3.375 | 0.300 | 2369% |
| CT63 at 95MHz, EVDI 0.20 | 0.790 | 0.065 | 0.090 | 0.090 | 0.335 | 2.055 | 0.415 | 1.925 | 0.385 | 0.260 | 3955% |
| **CT63 at 95MHz, EVDI 0.22** | 0.750 | 0.065 | 0.090 | 0.090 | 0.330 | 2.055 | 0.405 | 1.165 | 0.385 | 0.250 | **4213%** |
| EVDI 0.22 / NVDI | 1.33 | 1.31 | 3.17 | 2.44 | 1.52 | 1.00 | 1.16 | 1.27 | 8.77 | 1.20 | 1.78 |

So EVDI 0.20 is 55% faster than NVDI with the 68030, and EVDI 0.22 is 78% faster than NVDI with the CT63. With 0.20, NVDI was still ahead in VDI Scroll on the CT63. That is why 0.22 scrolls in a different way with a 68040 or 68060, and it took VDI Scroll from 1.925 down to 1.165 seconds. With the 68030, NVDI is still ahead in VDI Enquire, by a little.

The averages in the table are on the same scale as above, where 100% is a standard STE. The percentages in the photos are lower because GemBench was comparing with a stock Falcon there. The real 68030 Falcon is a bit slower than the emulator, which had 778% for EVDI and 474% for NVDI.

### 68030, NVDI and then EVDI

![Photo of GemBench 6 with NVDI 5.03 on a real Falcon with its 68030](bench/Falcon_real_68030_NVDI.jpg)

![Photo of GemBench 6 with EVDI 0.20 on a real Falcon with its 68030](bench/Falcon_real_68030_EVDI.jpg)

### CT63 at 95MHz, NVDI, then EVDI 0.20 and EVDI 0.22

![Photo of GemBench 6 with NVDI 5.03 on a real Falcon with a CT63](bench/Falcon_real_CT63_NVDI.jpg)

![Photo of GemBench 6 with EVDI 0.20 on a real Falcon with a CT63](bench/Falcon_real_CT63_EVDI.jpg)

![Photo of GemBench 6 with EVDI 0.22 on a real Falcon with a CT63](bench/Falcon_real_CT63_EVDI_0.22.jpg)

RAM Access is a different percentage in each of these three photos. That is the data cache of the 68060, not EVDI or NVDI: with EVDI 0.22 in memory all the time, four runs of only that test gave 113, 145, 175 and 141%. With the data cache switched off it was 103% three times out of three.

Many thanks to coonsgm for running all of these.

## Not known yet

- How fast it is on a real Falcon with more than 4 colours.
- Accelerators other than the CT63.
- Resolution extenders like Videlity, BlowUP and ScreenBlaster.
- Graphics cards like the SuperVidel are not supported.

## If you want to test it

1. Put EVDIFALC.PRG into the AUTO folder and reset. It shows its text for a moment and then "Installed.". If the Falcon will not start with it, hold down Control while it starts and nothing in the AUTO folder is run.
2. Look at the desktop in 16, 256 and true colour: colours, windows, text, and the mouse at all four edges. Change the video mode from the desktop as well.
3. Run GemBench 6 with and without it in the same mode and take a photo of both.
4. Use the programs you use most. If something looks wrong, which video mode was it, which program, and a photo please.
