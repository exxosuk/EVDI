# EVDI

EVDI is a single program for the AUTO folder which replaces the screen drawing part of TOS (the VDI) with much faster code. It is the same idea as NVDI. It works on a plain 68000 and on the 68030, with or without a blitter, in all 3 ST resolutions. There is a second program for the Falcon.

**This is a test version.** The first one has run on my real ST, 0.22 on my STE536 (an STE with a 68030), 0.20 on a real Falcon with its own 68030, and 0.22 on one with a CT63. The rest has only been tested in an emulator so far. That is where you come in.

**Use it at your own risk.** It works here, but it may not work for others. There is no warranty of any kind.

## Which one do I need?

| File | For |
|---|---|
| [EVDI.PRG](https://raw.githubusercontent.com/exxosuk/EVDI/main/bin/EVDI.PRG) | ST, STE and Mega STE, 68000 to 68030 |
| [EVDIFALC.PRG](https://raw.githubusercontent.com/exxosuk/EVDI/main/bin/EVDIFALC.PRG) | Falcon with TOS 4.0x, 2 colours up to true colour. Please read [FALCON.md](FALCON.md) first |

The TOS versions I have tested them with, in the emulator, are 1.04, 1.62, 2.06, 4.00, 4.02 and 4.04. Both of them together with the read me files: [EVDI_0.22_TEST.zip](https://raw.githubusercontent.com/exxosuk/EVDI/main/download/EVDI_0.22_TEST.zip)

1. Copy it into the AUTO folder of the drive you boot from.
2. Reset.

To get rid of it again, delete or rename it and reset. It does not change anything on your disks. If the machine will not start with it: with TOS 2.05 or later (the Falcon as well) hold down Control while it starts, then nothing in the AUTO folder is run. With an older TOS start from a floppy.

It will not load next to NVDI or fVDI, on a TT, with a graphics card or an overscan screen, or under MagiC. It says so and leaves everything as it was. With MiNT it has to come before MINT.PRG in the AUTO folder. A file that was just copied is usually the last one in there, so use an AUTO folder sorter, or take MINT.PRG out and copy it back in.

## How fast is it?

NVDI 5.03 against EVDI on the same machine, with GemBench 6. The figures are its average for the ten display tests, where 100% is a standard 8MHz STE with TOS 2.06. **All of them are from an emulator, for all three**, which is why I am after figures from real machines. The first ones from a real Falcon are in [FALCON.md](FALCON.md#on-a-real-falcon): EVDI is 55% faster than NVDI there with the 68030, and 67% faster with a CT63.

<!-- table -->

| Machine | TOS by itself | NVDI 5.03 | EVDI 0.20 |
|---|---|---|---|
| Stock ST, 8MHz 68000, no blitter | 49% | 166% | **257%** |
| Stock STE, 8MHz 68000, blitter | 100% | 242% | **367%** |
| Stock Falcon, 4 colours | 161% | 514% | **778%** |
| Stock Falcon, 16 colours | 137% | 424% | **603%** |
| Stock Falcon, 256 colours | 111% | 297% | **441%** |
| Stock Falcon, true colour | 86% | 233% | **335%** |
| STE536, 68030, blitter off | 161% | 735% | **1312%** |

<!-- end -->

Every test in seconds is in [BENCHMARKS.md](BENCHMARKS.md). In the pictures the tests where EVDI is faster are green. EVDI does not have the scalable fonts that NVDI has, it is purely about speed.

### Stock ST

![EVDI and NVDI side by side in GemBench 6 on a stock ST](bench/ST.png)

### Stock Falcon

![EVDI and NVDI side by side in GemBench 6 on a stock Falcon with 16 colours](bench/Falcon_16_colours.png)

![EVDI and NVDI side by side in GemBench 6 on a stock Falcon with 256 colours](bench/Falcon_256_colours.png)

### STE536

![EVDI and NVDI side by side in GemBench 6 on the STE536](bench/STE536.png)

### How far can the emulator be trusted?

EVDI 0.14 on my real STE536 took the same time as in the emulator in all ten display tests, to within 3%. NVDI gets 237% on my real ST and 242% in the emulator. The emulated Falcon is set up to match the real one whose results come with GemBench: TOS by itself gets 161% there and 159% on the real one, with 4 colours. On a real Falcon EVDI then got 672% and NVDI 434%, where the emulator said 778% and 474% (with NVDI as it comes, without the blitter). So the emulator is a bit too kind to both, but nothing beats a real machine.

## What I need from testers

- Which machine and accelerator, which TOS, and which of the two programs.
- A photo of GemBench 6 with and without EVDI. If you have a blitter, with it on and off.
- Anything that looks wrong on the screen: which program, which resolution, and a photo.

Please post it in the EVDI thread on the forum: https://www.exxosforum.co.uk/forum/viewtopic.php?t=8860

If you find EVDI useful, please make a donation via exxosforum.co.uk.

## The source

It is the source of exactly the version in bin/. To build it you need Python 3 and vasm (vasmm68k_mot, 2.0g is what I use), with the variable VASM set to where vasm is.

    python3 tools/build.py             builds EVDI.PRG
    python3 tools/build.py --falcon    builds EVDIFALC.PRG

## Licence and credit

EVDI by EXXOS, exxosforum.co.uk

The drawing code started out as the VDI of the MagiC operating system, (C) 1990-98 Sven & Wilfried Behne, who provided it to the MagicMac project of Andreas Kromke. It was taken from https://github.com/th-otto/MagicMac, kernel/vdi, commit 90ae7dcc28c9dc45c3d1986a796ba7f71c2188d8. EVDI has nothing to do with the commercial program NVDI and has none of its code.

EVDI is under the GNU General Public License, version 3: see [LICENSE](LICENSE). Anyone who passes it on, or anything which is based on it, has to make the complete source available under the same licence. For everything that was added there are additional terms, as that licence allows: the credit line above has to stay in, and a changed version has to say that it was changed. See [ADDITIONAL_TERMS.md](ADDITIONAL_TERMS.md).
