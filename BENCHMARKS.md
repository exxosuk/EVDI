# EVDI 0.20 against NVDI 5.03 and TOS: GemBench 6

All of these are from an emulator, for all three. They were made with 0.20, and nothing that matters for these machines has changed since. Times are seconds, so less is better. The average is GemBench's own for the ten display tests: 100% is a standard 8MHz STE with TOS 2.06 in 640x200 with 4 colours.

The last line of each table says how many times as fast as NVDI EVDI is.

## Stock ST

8MHz 68000, no blitter, TOS 1.04, 640x200, 4 colours.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 21.470 | 33.130 | 41.170 | 45.990 | 30.555 | 19.185 | 20.410 | 26.470 | 26.480 | 20.590 | 49% |
| NVDI 5.03 | 7.760 | 3.030 | 4.385 | 9.525 | 13.060 | 10.200 | 11.665 | 8.420 | 9.180 | 10.920 | 166% |
| **EVDI 0.20** | 5.995 | 2.950 | 2.870 | 3.800 | 5.380 | 8.160 | 8.325 | 4.600 | 5.780 | 9.195 | **257%** |
| EVDI / NVDI | 1.29 | 1.03 | 1.53 | 2.51 | 2.43 | 1.25 | 1.40 | 1.83 | 1.59 | 1.19 | 1.54 |

![EVDI 0.20 and NVDI 5.03 side by side in GemBench 6, Stock ST](bench/ST.png)

## Stock STE

8MHz 68000, blitter, TOS 2.06, 640x200, 4 colours.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 13.140 | 14.610 | 21.550 | 22.595 | 27.855 | 10.000 | 3.590 | 9.585 | 11.610 | 20.590 | 100% |
| NVDI 5.03 | 5.680 | 1.815 | 3.340 | 8.835 | 12.425 | 6.120 | 3.140 | 5.655 | 6.860 | 10.920 | 242% |
| **EVDI 0.20** | 4.590 | 1.315 | 2.060 | 2.955 | 5.230 | 5.645 | 2.915 | 3.975 | 4.210 | 9.195 | **367%** |
| EVDI / NVDI | 1.24 | 1.38 | 1.62 | 2.99 | 2.38 | 1.08 | 1.08 | 1.42 | 1.63 | 1.19 | 1.51 |

## Stock Falcon, 4 colours

16MHz 68030, TOS 4.04, 640x200.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 9.310 | 9.725 | 12.050 | 15.075 | 10.020 | 8.185 | 2.140 | 6.210 | 7.715 | 13.265 | 161% |
| NVDI 5.03 | 3.235 | 0.775 | 1.090 | 3.240 | 4.395 | 5.850 | 1.785 | 2.770 | 2.790 | 5.330 | 514% |
| **EVDI 0.20** | 2.795 | 0.490 | 0.630 | 1.085 | 1.965 | 5.110 | 1.770 | 1.900 | 1.690 | 4.980 | **778%** |
| EVDI / NVDI | 1.16 | 1.58 | 1.73 | 2.99 | 2.24 | 1.14 | 1.01 | 1.46 | 1.65 | 1.07 | 1.51 |

## Stock Falcon, 16 colours

16MHz 68030, TOS 4.04, 640x200.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 10.130 | 10.625 | 13.330 | 16.525 | 11.245 | 10.225 | 3.420 | 8.350 | 8.705 | 13.310 | 137% |
| NVDI 5.03 | 3.700 | 0.895 | 1.275 | 3.445 | 4.940 | 6.130 | 3.050 | 4.505 | 3.450 | 5.450 | 424% |
| **EVDI 0.20** | 3.240 | 0.595 | 0.760 | 1.220 | 2.835 | 6.130 | 3.035 | 3.330 | 2.135 | 5.030 | **603%** |
| EVDI / NVDI | 1.14 | 1.50 | 1.68 | 2.82 | 1.74 | 1.00 | 1.00 | 1.35 | 1.62 | 1.08 | 1.42 |

![EVDI 0.20 and NVDI 5.03 side by side in GemBench 6, Stock Falcon, 16 colours](bench/Falcon_16_colours.png)

## Stock Falcon, 256 colours

16MHz 68030, TOS 4.04, 640x200.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 11.750 | 12.455 | 15.910 | 19.410 | 13.685 | 11.245 | 5.990 | 12.610 | 10.685 | 13.345 | 111% |
| NVDI 5.03 | 4.775 | 1.465 | 1.865 | 3.575 | 6.115 | 7.150 | 12.295 | 6.930 | 4.190 | 5.375 | 297% |
| **EVDI 0.20** | 4.095 | 0.780 | 1.195 | 1.330 | 4.015 | 7.150 | 5.650 | 6.130 | 3.030 | 4.980 | **441%** |
| EVDI / NVDI | 1.17 | 1.88 | 1.56 | 2.69 | 1.52 | 1.00 | 2.18 | 1.13 | 1.38 | 1.08 | 1.48 |

![EVDI 0.20 and NVDI 5.03 side by side in GemBench 6, Stock Falcon, 256 colours](bench/Falcon_256_colours.png)

## Stock Falcon, true colour

16MHz 68030, TOS 4.04, 640x200.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 15.825 | 12.005 | 19.900 | 17.540 | 14.520 | 25.565 | 9.545 | 18.615 | 17.305 | 12.890 | 86% |
| NVDI 5.03 | 5.075 | 2.505 | 2.865 | 4.845 | 6.575 | 9.210 | 7.895 | 12.385 | 7.965 | 5.315 | 233% |
| **EVDI 0.20** | 4.295 | 1.120 | 1.745 | 1.880 | 3.940 | 8.190 | 7.920 | 11.535 | 5.220 | 4.960 | **335%** |
| EVDI / NVDI | 1.18 | 2.24 | 1.64 | 2.58 | 1.67 | 1.12 | 1.00 | 1.07 | 1.53 | 1.07 | 1.43 |

## STE536

STE with 68030 accelerator and fast RAM, blitter off, TOS 2.06, 640x200, 4 colours.

| | Dialog | Text | Effects | Small text | Graphics | Window | Blitting | Scroll | Justified | Enquire | Average |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TOS by itself | 7.830 | 12.025 | 13.810 | 16.530 | 7.895 | 6.100 | 3.945 | 7.535 | 8.755 | 6.800 | 161% |
| NVDI 5.03 | 2.575 | 0.410 | 0.615 | 1.600 | 2.485 | 4.065 | 3.705 | 3.260 | 1.765 | 2.105 | 735% |
| **EVDI 0.20** | 1.950 | 0.235 | 0.305 | 0.405 | 1.250 | 3.065 | 2.100 | 2.215 | 1.045 | 1.355 | **1312%** |
| EVDI / NVDI | 1.32 | 1.74 | 2.02 | 3.95 | 1.99 | 1.33 | 1.76 | 1.47 | 1.69 | 1.55 | 1.79 |

![EVDI 0.20 and NVDI 5.03 side by side in GemBench 6, STE536](bench/STE536.png)
