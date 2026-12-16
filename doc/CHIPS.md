# Chip reuse for Il Grillo Parlante

[Datamath’s board inventory](https://www.datamath.org/Speech/GrilloParlante.htm) gives the physical part numbers. [MAME’s Italian set](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) supplies the ROM identities and a behavioral reference. The core uses a new controller and adapted speech and memory RTL.

## CD62190 voice memory — reused

[Marcus Comstedt’s Mega99 TMS6100](https://github.com/zeldin/Mega99/blob/82ce2157f62688eb0cd58332b52eba0eeed77538/gateware/tms5200/tms6100_vsm.v) is the basis of the locally modified version in [rtl/mega99](../rtl/mega99). The directory contains the upstream [LGPL v3](../rtl/mega99/LICENSE.txt) and accompanying [GPL v3](../rtl/mega99/COPYING). The default 16 KiB array fits one CD62190. Each enabled clock takes one command. Five low-nibble-first address loads and a dummy transfer precede LSB-first serial reads.

### Serial memory comparison

[compare_vsm.py](../sim/compare_vsm.py) compiles the local [MAME TMS6100 command handler](https://github.com/mamedev/mame/blob/master/src/devices/machine/tms6100.cpp) in a minimal single-bit fixture. The same address, transfer and branch operations are sent to the [Icarus testbench](../sim/vsm_compare_tb.sv). The test compares serial data bits using the Italian CD62190. The initial transfer synchronizes the load counter. Each command is separated by enough system clocks for prefetch.

| Case | What it checks |
| --- | --- |
| Full sequential read | 131,072 bits, LSB first within each byte |
| End of ROM | Reads past 0x3FFF return the empty bank value 0xFF |
| Branch after address load | Four pointers, including the last pair of bytes at 0x3FFE |
| Partial reload | One bit read at 0x000F, 0x00FF or 0x0FFF followed by a low-nibble load |
| Branch after a full byte | Three starting addresses, with the pointer at the next byte |

The original Mega99 implementation incremented its visible address during prefetch. A partial reload after one bit at 0x000F could therefore access 0x0010 instead of 0x0000. The local version advances after eight data bits or between the two bytes of a branch pointer. The dummy transfer leaves the loaded address intact. All 12 cases match MAME's command model.

This tests transactions only. The [TI manual](manuals/TMS6100.pdf#page=2) describes complete address loads. Partial loads, command edge timing and chip selection still need physical verification. Slot 2 maps the cartridge window at `8000–BFFF`. Physical SuperModulo compatibility is unverified. The [TI-99/4A MiSTer VHDL alternative](https://github.com/MiSTer-devel/TI-99_4A_MiSTer/blob/b25e6f40c48671580ca09eb54502f10496136bec/fpga/src/tms6100.vhd) has external memory, two-chip addressing and MSB-first output.

## CD2801 speech

[The integrated decoder](../rtl/rodimus/cd2801.sv) adapts [Rodimus’s TMS5110](https://github.com/RodimusFVC/Arcade-Galaxian_MiSTer/blob/99bc1c7af71ccf891047b1eb82f776cedcac728e/rtl/rodimus/tms5110/tms5110.sv) under [BSD-3-Clause](../rtl/rodimus/LICENSE). It uses the 2801A pitch, chirp and reflection coefficients from [MAME’s tables](https://sources.debian.org/src/mame/0.289%2Bdfsg1-1/src/devices/sound/tms5110r.hxx). Each falling PDC edge captures a command or address nibble. M1 and M0 issue address, read and indirect branch transactions to the VSM. The controller reads the CTL buffer and talk status on the shared pins.

The 640 kHz enable divided by 80 produces 8 kHz samples. The decoder processes the serial transfers and time-shared lattice multiplier at 20 MHz between sample requests. This models command transactions and sample cadence. Individual speech ROM pin edges have not been compared against hardware. [The synthetic probe](../sim/speech_probe.sv) exercises command and bus sequencing. [The firmware regression](../sim/firmware.py) compares startup and dictation PCM against MAME.

[Bagman’s VHDL decoder](https://github.com/MiSTer-devel/Arcade-Bagman_MiSTer/blob/master/rtl/plc10_speech_synthetizer.vhd) also uses five-bit pitch but expects an arcade PROM. [Mega99’s TMS5200](https://github.com/zeldin/Mega99/tree/82ce2157f62688eb0cd58332b52eba0eeed77538/gateware/tms5200) shares the CD2801 reflection coefficients in the MAME model, but the 5200 uses six-bit pitch and a different host bus. [d18c7db’s TMS5220](https://github.com/d18c7db/TMS5220_FPGA/blob/master/source/TMS5220.vhd) supports external FIFO speech only.

### Evidence for the speech model

The [TI TMS5100 manual, PDF pages 4–5](manuals/TMS5100-data-manual.pdf#page=4) provides a family-level check. At normal speed one 25 ms frame contains 200 samples at 8 kHz, split into eight 25-sample interpolation periods. A full voiced frame takes 49 bits, an unvoiced frame 28, a repeat 10 and silence or stop 4. The example “HELP” bitstream is useful for testing the parser separately from the Italian firmware. The manual describes an eight-bit speaker DAC.

[US 4,403,965, Tables III and V](patents/US4403965A.pdf#page=72) give independent checks on the lookup functions in [cd2801.sv](../rtl/rodimus/cd2801.sv). Comparing the printed hexadecimal values with the RTL gave these results.

| Values compared | Matches | Notes |
| --- | ---: | --- |
| Energy and pitch | 48/48 | 16 energy and 32 pitch entries |
| Reflection coefficients | 167/168 | K9 at index 3 is printed as 0x3ED (−19). The core uses 0x3E0 (−32), the correction documented in [MAME’s CD2801 notes](https://sources.debian.org/src/mame/0.289%2Bdfsg1-1/src/devices/sound/tms5110r.hxx). |
| Chirp | 41/41 | Compared addresses 0 through 40 against the function column. The stored ROM column is complemented. |

[US 4,189,779, PDF page 64](patents/US4189779A.pdf#page=64) describes the pitch and energy latches that inhibit interpolation and gate 237 that requests zeroing K5–K10 during unvoiced frames. A specific test for chip revision differences should include voiced → silence → unvoiced frames and capture K5–K10 as each parameter updates. [MAME’s notes](https://sources.debian.org/src/mame/0.289%2Bdfsg1-1/src/devices/sound/tms5110r.hxx) distinguish early and late CD2801 behavior. The [available images](README.md#speech-silicon) do not establish which behavior the Italian board has.

### Selectable lattice filters

In the MiSTer OSD, **Speech filter** uses status bit 3. **MAME** remains the default. Each sample updates two independent delay histories from the same previous energy, excitation and ten interpolated coefficients. Switching at a sample boundary leaves speech timing, bus access and the CPU unchanged. Both paths use the existing speaker saturation and expansion to signed 16-bit PCM. [US 4,189,779, page 68](patents/US4189779A.pdf#page=68) describes the deliberate clipping before the DAC.

The **TI patent** mode follows [US 4,403,965, Figs. 9d–11d](patents/US4403965A.pdf#page=22) and the [multiplier description on page 66](patents/US4403965A.pdf#page=66). The [multiplier](../rtl/cd2801_multiplier.sv) recodes a signed ten-bit coefficient into five radix-4 Booth digits. Its first row selects true or inverted bits without a carry input. Each subsequent row adds a signed multiple of the 14-bit operand and drops two low columns. The product has 13 retained bits and a fixed one at P0. The pipeline takes eight enabled clocks including alignment delays. The 15-bit intermediate width matters at the most negative operand (−8192), where a partial sum of +16384 wraps.

The [lattice](../rtl/cd2801_lattice.sv) uses a 14-bit wrapping sum and a bank of delay registers. In each 20 MHz burst it issues 20 products and allows eight clocks for the pipeline to drain. The slot numbers below refer to the FPGA schedule. TI's original delay stack circulates across sample boundaries.

| Issue slots | Multiplier inputs | Result slots | State update |
| --- | --- | --- | --- |
| 0 | Previous energy × excitation shifted left six | 8 | Seed U10 |
| 1–10 | K10 × B9 through K1 × B0 | 9–18 | Subtract each product from the running sum to form U9 through U0 |
| 11–19 | K9 × U8 through K1 × U0 | 19–27 | Add the previous delay values to update B9 through B1, then store U0 in B0 |

[The ROM-free test](../sim/lattice_tb.sv) checks the pipeline against direct arithmetic and compares every delay register with a separate recurrence over 1,024 samples after interrupting a calculation with reset. The normal suite covers 7,168 multiplier inputs. To test all 16,777,216 input pairs with Verilator, run from the project root.

```sh
tmp=$(mktemp -d)
verilator --binary --timing -CFLAGS -std=c++20 -MAKEFLAGS PYTHON3=python3 \
  --Mdir "$tmp/obj" --top-module lattice_tb rtl/cd2801_*.sv sim/lattice_tb.sv
"$tmp/obj/Vlattice_tb" +exhaustive
```

The [Italian firmware regression](../sim/firmware.py) captured 49,000 samples per filter. The mean signed sample changed from +128.78 to +19.25, and waveform correlation was 0.99951. This measures a small change on one startup and dictation sequence. The arithmetic tests check the implementation against the chosen interpretation of the diagrams. Only a hardware capture could establish which model more closely matches a specific Grillo.

## CD2702 controller

The [TMC0270](https://www.datamath.org/Chips/TMC0270.htm) is modeled by MAME as a [TMS0270](https://github.com/mamedev/mame/blob/master/src/devices/cpu/tms1000/tms0270.cpp) derived from the TMS0980. It uses 2048 × 9 program words, a seven-bit page counter, 144 × 4 RAM and separate instruction, microcode and output PLAs. It also multiplexes speech control with display and keyboard pins.

### Controller connections

The [Datamath pinout](datamath/TMC0270.htm) identifies pins 10, 11, 13 and 14 as the shared segment and CTL2, CTL1, CTL4 and CTL8 lines respectively. Pin 12 carries PDC during speech access. Use pin 36 for speech chip select, pin 37 for power down and pin 26 for the incoming clock. Treat the two filament pins separately from the VFD grid selects.

The family page gives 350 kHz as typical. Keep the 320 kHz CPU enable for comparison with MAME's Italian machine, which divides the 640 kHz speech clock by two. Datamath lists TMC0281 in the family table, while its [Italian board record](datamath/GrilloParlante.htm) and MAME identify CD2801. Use the board-specific identification for speech tables.

[Avalon’s AS1x00](https://github.com/AvalonSemiconductors/mpw-8-as1x00/blob/19a0d3a2ca1c652d943e9cda8919fb21c9a5763f/verilog/rtl/tms1x00.v) has a programmable PLA and six-cycle sequencing. Like [Michael Kohn’s TMS1100](https://github.com/mikeakohn/tms1000_fpga/blob/main/src/tms1100.v) and the [Microtronic TMS1600](https://github.com/lambdamikel/Microtronic_MiSTer/blob/main/rtl/tms1600.v), it has eight-bit instructions and a six-bit page counter. A ROM swap alone cannot run CD2702 code.

| MAME snspellit file | Bytes | CRC32 |
| --- | ---: | --- |
| cd2702an2l | 4096 | 895d6a4e |
| tms0980_common1_instr.pla | 1246 | 42db9a38 |
| tms0270_common1_micro.pla | 2127 | 504b96bb |
| tms0270_cd2702_output.pla | 1246 | 2478c595 |
| cd62190 | 16384 | 63832002 |

### MiSTer image

[The packer](../tools/pack_rom.py) selects parts by CRC32 across the set and its parent. The table shows the Italian image. The parent archive has the required output PLA under a different name. The instruction and output tables use first-column bit zero. The microinstruction table reverses its input lines and inverts active-low outputs with mask `43fc3`.

| Offset | Content | Encoding |
| --- | --- | --- |
| 0000 | CD62190 | 16,384 raw bytes |
| 4000 | CD2702 program | 2,048 big-endian 9-bit words in 16 bits |
| 5000 | Instruction decode | 512 little-endian 22-bit words in 32 bits |
| 5800 | Microinstructions | 64 little-endian 22-bit words in 32 bits |
| 5900 | Output decode | 64 little-endian 16-bit words |
| 5980 | Second voice bank on two-ROM models | 16,384 bytes, mapped at 0x4000 on the serial bus |

[The controller](../rtl/tms0270.sv) commits one instruction per six CPU enables. It uses synchronous reads for program and PLA lookup, a seven-bit feedback counter, a single return level, 128 RAM nibbles and 16 mirrored DAM nibbles. R12 switches between display and speech. R11 controls CTL direction and R10 supplies PDC. Instruction behavior follows the BSD-3-Clause MAME TMS0270, TMS0980 and TMS1K base models by hap and Wilbert Pol. The internal six phases are simplified. The [firmware tests](../docs/simulation.md#firmware-and-mame) cover all nine supported sets.

### Historical synthesis estimates for the Italian core

Yosys 0.71 mapped the board and video modules separately with `synth_intel_alm -family cyclonev`. The board includes the pad controller and both speech filters.

| Module | Flip-flops | M10K | MLAB | Multipliers |
| --- | ---: | ---: | ---: | --- |
| `grillo` | 2,140 | 23 | 20 | 1 × 18 × 18 |
| `vfd_video` | 285 | 20 | 0 | 1 × 9 × 9 |

The panel uses an 80 × 56 tile map, a 4 × 4 indexed tile set, a palette and one 30 × 40 segment stencil shared by all nine grids. The renderer generates the 320 × 224 image as it scans, without a framebuffer. These estimates exclude JTFRAME sync adjustment and the MiSTer mixer and framework.

The [hosted Quartus 17.0.2 build](https://github.com/asturur/SpeakNSpell_Mister/actions/runs/49614516890) of `a5c8485` with seed 1 fit the full system, including the framework, into 9,588 of 41,910 ALMs and 720,397 of 5,662,720 block memory bits. Worst setup slack was +0.306 ns and worst hold slack was +0.172 ns. Quartus inferred block RAM for the 16 KiB speech memory after moving the invalid-address fallback to the output of the synchronous read port.

```sh
rtl=$(awk '/VERILOG_FILE rtl/ {print $4}' files.qip | tr '\n' ' ')
yosys -p "read_verilog -sv $rtl; synth_intel_alm -family cyclonev -top grillo; stat"
```
