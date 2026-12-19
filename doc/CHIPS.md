# Il Grillo Parlante hardware

[Datamath’s board inventory](https://www.datamath.org/Speech/GrilloParlante.htm) gives the physical part numbers. [MAME’s Italian set](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) supplies the ROM identities and a behavioral reference. The FPGA implements the controller, synthesizer and serial memory separately.

The [Spanish prototype](https://datamath.org/Speech/SpeaknSpell_ES.htm) uses a CD2701 controller, TMC0281 synthesizer and two 16 KiB speech ROMs, CD2319 and CD2320. Datamath lists nine positions for its 1981 sample. The core follows [MAME’s 1980 prototype set](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp#L74-L79) and its [eight-position display](https://github.com/mamedev/mame/blob/master/src/mame/layout/snspellsp.lay).

## What the tests establish

The TMS5100-family synthesizer and TMS6100 pass the digital command sequences and timing checks listed below at the handheld’s nominal clock. The [TI data manuals](README.md#chip-manuals-and-diagrams) define the external interface. Where the manuals omit internal details, the tests use the cited TI patent tables and diagrams. MAME comparisons are optional diagnostics.

The tests cover the handheld interfaces. They do not establish conformance for every pin, oscillator phase, mask revision or analog output. The FPGA supplies the clocks, omits factory test pins and sends digital audio to MiSTer. The TMS0270 controller has its own [implementation limits](#cd2702-controller).

## TMS6100 serial voice memory

The [serial chip](../rtl/tms6100.sv) implements the one-bit and four-bit interfaces in the [TI manual](manuals/TMS6100.pdf#page=2). The [board wrapper](../rtl/grillo_vsm.sv) handles firmware and cartridge downloads and supplies the synchronous ROM array. One sequencer handles all populated chips. Each chip has a 14-bit offset and a four-bit select code. The board assigns code 0 to the first ROM, 1 to an optional second ROM and 2 to the module at `8000–BFFF`. An unpopulated chip returns ones. The handhelds use serial output and internal bank selection. The TMS6100 also supports a low-active external select and the optional XOR connection in the [mask truth table](manuals/TMS6100.pdf#page=3).

The speech processor drives M1, M0 and ADD on the rising ROM clock edge. The TMS6100 samples on the falling edge and recognizes a new command when at least one mode line has risen. At 160 kHz, the [minimum delays](manuals/TMS6100.pdf#page=5) are 100 µs for a direct read and 400 µs for an indirect read. The access sequence follows [US 4,189,779, Tables XI–XIII](patents/US4189779A.pdf#page=128).

- **Load address** sends five nibbles, least significant first. The last nibble supplies two bits. A shared eight-state counter tracks loads and bit transfers.
- **Transfer bit** after an address load starts a 16-clock fetch. The next transfer copies the byte into the shift register and starts fetching its successor. Bits leave ADD8 least significant first, one per two clocks at full speed. In parallel mode, the low nibble appears first and reads are eight clocks apart. The visible address advances after eight bits or two nibbles, including carry into the chip select.
- **Read and branch** takes 64 clocks. The sequencer reads two consecutive bytes, shifts seven bit pairs into a 14-bit offset and fetches the target byte. The [TMS5100 manual, PDF page 6](manuals/TMS5100-data-manual.pdf#page=6) specifies six high bits from the first byte and eight low bits from the next. [US 4,189,779, column 32](patents/US4189779A.pdf#page=70) describes the opposite byte order. The core follows the TMS5100 data manual. TI describes this operation for a single ROM. A pointer crossing a bank boundary keeps the second byte’s chip select in this implementation.

### Serial memory comparison

[compare_vsm.py](../sim/compare_vsm.py) checks the [RTL testbench](../sim/vsm_compare_tb.sv) against the contents of a 16 KiB test memory. It computes the expected 131,072 bits in least-significant-bit-first order and checks unpopulated banks and unused address bits. Four cases issue READ & BRANCH after a load. Three more issue it after a complete byte. The expected target always uses TI’s high-byte-first order. The optional [MAME comparison](../docs/simulation.md#serial-memory) uses the opposite byte order. It also reports behavior for partial address loads and a mid-byte branch, which the manual does not specify.

The [board test](../sim/vsm_tb.sv) checks power-up, held strobes, clock edges, all 32,768 nibbles of a parallel bank, both external select modes, bank carry, a branch across the cartridge boundary, reset and module ejection. The tests use the documented clock intervals. Timing and partial loads still need verification on a physical device.

## TMC0281, TMC0281D and CD2801 speech

[The speech processor](../rtl/tms51xx/tms51xx.sv) drives a TMS6100 serial memory and accepts commands from the TMS0270. The 1978 and 1980 English sets, the Spanish prototype and the spelling patent use the TMC0281. Grillo, Dictée Magique, Read, UK 1981 and all Math sets use the CD2801. All three chip variants share the pitch table and timing logic.

The [1981 US and UK sets](https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/mame/ti/snspell.cpp#L932-L977) share the 1980 US controller program. Each has one 16 KiB speech ROM, CD2350A for the US or CD62175 for the UK. [MAME’s driver](https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/mame/ti/snspell.cpp#L1164-L1169) selects TMC0281D for the US set and CD2801 for the UK set. These are the configurations we emulate. The TMS5100 data manual does not identify which revision shipped in each product.

The [tables](../rtl/tms51xx/tms51xx_pkg.sv) derive from [Rodimus’s TMS5110](https://github.com/RodimusFVC/Arcade-Galaxian_MiSTer/blob/99bc1c7af71ccf891047b1eb82f776cedcac728e/rtl/rodimus/tms5110/tms5110.sv) and [MAME](https://sources.debian.org/src/mame/0.289%2Bdfsg1-1/src/devices/sound/tms5110r.hxx) under BSD-3-Clause.

### Clocks and frames

The board supplies 640 kHz enables. Four enables form a 6.25 µs T period. Twenty periods produce one 8 kHz sample. The timing names follow [US 4,403,965, Fig. 5](https://patents.google.com/patent/US4403965A/en). That patent also describes a 10 kHz example. The handheld model uses the 8 kHz rate from the [TMS5100 manual](manuals/TMS5100-data-manual.pdf#page=4).

- [Control](../rtl/tms51xx/tms51xx_ctrl.sv) captures CTL on rising PDC when CS is high. After five oscillator periods, TEST TALK drives CTL1 and OUTPUT drives the full bus. During speech, RESET mutes the output and holds the frame and filter state until SPEAK resumes at the interrupted slot. A new ROM access while paused discards the interrupted phrase.
- [Frame timing](../rtl/tms51xx/tms51xx_frame.sv) advances the parameter counter at T16. In interpolation period 0, the A cycle shifts each new field in two slots per bit. A six-bit field starts at T1, five at T3, four at T5 and three at T7. Each finishes at T12. Repeat, silence, unvoiced and stop codes suppress the unused fields.
- [Interpolation](../rtl/tms51xx/tms51xx_interp.sv) reads a target at T17 before its replacement arrives. A computes one change and B writes it. The ten K registers circulate twice per sample. PC0–11 cover energy, pitch and K1–K10. PC12 adds the last sample of the 25-sample period. Slow mode uses three A cycles and one B, plus two cycles for PC12.
- [Excitation](../rtl/tms51xx/tms51xx_exc.sv) clocks a 13-bit noise register once per T period. The chirp address advances at T12 and stays silent beyond the waveform until the pitch counter restarts.

[Bagman’s VHDL decoder](https://github.com/MiSTer-devel/Arcade-Bagman_MiSTer/blob/master/rtl/plc10_speech_synthetizer.vhd) also uses five-bit pitch but expects an arcade PROM. [Mega99’s TMS5200](https://github.com/zeldin/Mega99/tree/82ce2157f62688eb0cd58332b52eba0eeed77538/gateware/tms5200) shares the CD2801 reflection coefficients in the MAME model, but the 5200 uses six-bit pitch and a different host bus. [d18c7db’s TMS5220](https://github.com/d18c7db/TMS5220_FPGA/blob/master/source/TMS5220.vhd) supports external FIFO speech only.

### Evidence for the speech model

The [TI TMS5100 manual, PDF pages 4–5](manuals/TMS5100-data-manual.pdf#page=4) provides a family-level check. At normal speed one 25 ms frame contains 200 samples at 8 kHz, split into eight 25-sample interpolation periods. A full voiced frame takes 49 bits, an unvoiced frame 28, a repeat 10 and silence or stop 4. The [chip bus test](../sim/speech_bus_tb.sv) drives the manual’s readback and talk sequences through both chips. It reconstructs “HELP” from [TI Table V](patents/US4189779A.pdf#page=73) using the serial order in section 2.1. The ten-bit frames in the printed example put pitch before repeat. The test sends repeat first, checks each decoded field and the bit count after each frame and expects 538 bits over 25 frames, or 5,000 active samples. The manual describes an eight-bit speaker DAC.

The data manual defines the field widths and frame timing. The [table test](../sim/speech_tables_tb.sv) checks the two sets of lookup values against TI’s published tables. MAME supplies the evidence for which tables the TMC0281D combines. All code numbers and values below are hexadecimal. Each variant has 16 energy, 32 pitch, 168 reflection and 41 chirp entries. All three use the same eight interpolation divisors. The chirp values come from the function column before storage inversion.

| Model | Evidence | Interpretation |
| --- | --- | --- |
| CD2801 | [US 4,403,965, Tables I, III and V](https://patents.google.com/patent/US4403965A/en) | K9 code `03` uses `3ED` (−19), also printed in [TI’s arithmetic learning aid patent](https://patents.google.com/patent/US4946391A/en). [MAME’s CD2801 notes](https://sources.debian.org/src/mame/0.289%2Bdfsg1-1/src/devices/sound/tms5110r.hxx) report `3E0` (−32) for the silicon. |
| TMC0281D | [MAME’s PROMOUT dump notes and coefficient definitions](https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/devices/sound/tms5110r.hxx#L366-L389) | MAME credits PlgDavid’s 2014 digital dump. The [RTL](../rtl/tms51xx/tms51xx.sv) selects the CD2801 energy scale and the TMC0281 reflection coefficients and chirp. The [speech probe](../sim/speech_probe.sv) checks all three selections. |
| TMC0281 | [GB 2,076,205, Tables IV, VI and VIII](https://patents.google.com/patent/GB2076205A/en) | K1 code `1F` uses `1E2` and K7 code `0D` uses `118`. Both appear in [US 4,189,779](patents/US4189779A.pdf#page=74) and [US 4,331,836](https://patents.google.com/patent/US4331836A/en) as well. |

The early tables disagree in several places. The British scan gives all ten coefficients in range, whereas [US 4,189,779, Table VI](patents/US4189779A.pdf#page=74) includes values such as `1754` that cannot fit ten bits. Three entries use [US 4,331,836, Table VI](patents/US4331836A.pdf#page=73) in place of the British printing. K2 code `15` uses `136` as in US 4,189,779, avoiding a duplicate `11E`. Pitch codes `17` and `1A` use `06B` and `07B` as in US 4,403,965. These are documented choices between published designs. The patents do not establish which mask TI shipped in a specific unit.

### Interpolation by revision

[Board logic](../rtl/grillo.sv) selects a single [`chip_t`](../rtl/tms51xx/tms51xx_pkg.sv) value for the speech tables and [frame decoder](../rtl/tms51xx/tms51xx_frame.sv). All three chips inhibit interpolation when voicing changes or speech starts from silence. [US 4,189,779, PDF page 64](patents/US4189779A.pdf#page=64) describes the pitch and energy latches and gate 237, which requests clearing K5–K10 during unvoiced frames.

For **TMC0281**, the decoder remembers whether interpolation was inhibited on entry to the previous frame. If that frame was unvoiced speech and the next frame is silent, energy holds through IP7 and drops to zero at the next IP0. Two consecutive unvoiced frames before silence give normal decay. This is an approximation based on [MAME’s commented-out `INTERP BUG1` condition](https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/devices/sound/tms5110.cpp#L350-L365). The TI manual does not specify this revision detail.

**TMC0281D** and **CD2801** use normal decay in both cases. [MAME’s revision notes](https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/devices/sound/tms5110r.hxx#L366-L414) report TMC0281-like behavior on early CD2801 parts and later behavior on CD2801A. We assume the later behavior for all CD2801 machines because the exact mask is uncertain. The [available images](README.md#speech-silicon) do not resolve it for Il Grillo Parlante. The [speech probe](../sim/speech_probe.sv) checks that K5–K10 clear after voiced → silence → unvoiced on every model. The reported failure to clear them on some chips remains unverified.

### Lattice and output

[US 4,209,844, Figs. 7–8](https://patents.google.com/patent/US4209844A/en) describes the shared adder and multiplier. The slot numbers below use the later convention from [US 4,403,965, Figs. 9d–11d](patents/US4403965A.pdf#page=22). The [multiplier](../rtl/tms51xx/tms51xx_mult.sv) uses five radix-4 Booth rows and three alignment registers. It accepts a signed ten-bit coefficient and a 14-bit operand every T period. P0 is fixed high. The first row uses inversion without carry and later rows retain the signed 15-bit partial sum before dropping two columns.

The [lattice](../rtl/tms51xx/tms51xx_lattice.sv) keeps products in flight across sample boundaries. A 14-bit wrapping summer feeds the delay stack. B9 feeds the next product directly. The stack holds the excitation product and B8–B1.

| Slots | Multiplier inputs | Summer output |
| --- | --- | --- |
| T1–8 | K10 × B9 through K3 × B2 | B8–B1 |
| T9–10 | K2 × B1, K1 × Y | U9, U8 |
| T11 | Energy × excitation | U7 |
| T12–18 | K9 × U8 through K3 × U2 | U6–U0 |
| T19 | K2 × U1 | Next U10 |
| T20 | K1 × U0 | B9 |

The [speaker DAC](../rtl/tms51xx/tms51xx_dac.sv) takes seven magnitude bits from Y10–Y4, inverts those bits for negative values and saturates on overflow. It outputs signed PCM at the sample boundary. Speaker acoustics, oscillator tolerance, precise command latency, the noise sequence and revision-specific interpolation still need physical measurements.

The [lattice test](../sim/lattice_tb.sv) checks each slot against an independent recurrence for 1,024 samples. The normal suite covers 7,168 multiplier inputs. To test all 16,777,216 input pairs with Verilator, run from the project root.

```sh
tmp=$(mktemp -d)
verilator --binary --timing -CFLAGS -std=c++20 -MAKEFLAGS PYTHON3=python3 \
  --Mdir "$tmp/obj" --top-module lattice_tb rtl/tms51xx/tms51xx_mult.sv \
  rtl/tms51xx/tms51xx_lattice.sv sim/lattice_tb.sv
"$tmp/obj/Vlattice_tb" +exhaustive
```

## CD2702 controller

The [TMC0270](https://www.datamath.org/Chips/TMC0270.htm) is modeled by MAME as a [TMS0270](https://github.com/mamedev/mame/blob/master/src/devices/cpu/tms1000/tms0270.cpp) derived from the TMS0980. It uses 2048 × 9 program words, a seven-bit page counter, 144 × 4 RAM and separate instruction, microcode and output PLAs. It also multiplexes speech control with display and keyboard pins.

### TI controller sources

TI describes the controller as a modified calculator processor in [US 4,189,779, columns 29–31](patents/US4189779A.pdf#page=69). Read the [base CPU patent](https://patents.google.com/patent/US4074355A/en) together with the [learning aid modifications](https://patents.google.com/patent/US4189779A/en). The examples cover an early eight-character machine. The Italian CD2702 has its own program and output decoding.

[The controller](../rtl/tms0270/tms0270.sv) uses one system clock. It advances one slot per 320 kHz enable, or one instruction every 18.75 µs. [Fig. 8](patents/US4074355A.pdf#page=7) shows overlapping clocks. The table maps their active windows to RTL transfers. Each fetch overlaps execution of the preceding instruction.

| Slot | TI clocks | RTL transfer |
| --- | --- | --- |
| 0 | φ1, φ4 | Sample K, CTL or the constant from the executing instruction. Fetch the next program word. |
| 1 | φ1 | Latch P, N and carry input. Look up the next instruction in the instruction PLA. |
| 2 | φ5 | Write RAM or DAM using the old A and Y. Update R and the TDO latches. |
| 3 | φ6 | Write A, Y, carry and status. |
| 4 | φ2, φ4 | Use that status for branch and call. Advance the program counter, update X, latch fixed functions and read the microinstruction PLA. |
| 5 | φ2, φ3 | Read the addressed RAM nibble and the parallel DAM nibble for the next ALU operation. |

The feedback counter and one-level return register follow [Figs. 18–21](patents/US4074355A.pdf#page=17). [Table IX-0](patents/US4189779A.pdf#page=75) gives a branch from address `0F` to `57`. The branch latch enables a simultaneous microinstruction. The [datapath](../rtl/tms0270/tms0270_alu.sv) uses the two adder buses, delayed carry and conditional store from Figs. 10–12 and 15–16 of US 4,074,355. See [Tables I–II](patents/US4074355A.pdf#page=42) for the controls.

The [I/O circuit](../rtl/tms0270/tms0270_io.sv) follows [Figs. 15a–18](patents/US4189779A.pdf#page=35). TDO with status set saves four low bits. TDO with status clear takes two more bits from A to address the output PLA. R12 selects the speech chip, R11 enables accumulator output and R10 supplies PDC. When reading speech, the [board](../rtl/grillo.sv) masks each CTL bit with the synthesizer’s output enable. TEST TALK drives CTL1 alone. During speech access the display retains its last decoded pattern.

The [controller test](../sim/tms0270_tb.sv) exercises these transfers with synthetic data. The [firmware tests](../docs/simulation.md#firmware-and-mame) check all 14 sets and fail if both chips drive CTL together.

**Limits.** The slot assignments approximate the transfer windows with synchronous FPGA memories. The board clears RAM and DAM during the first 128 system clocks after reset and treats undriven CTL bits as zero. The patents do not establish those startup and electrical details for CD2702. The [die photos](README.md#chip-manuals-and-diagrams) remain a reference for mask-specific differences. Instruction and PLA interpretation retain work from the BSD-3-Clause MAME TMS0270, TMS0980 and TMS1K base models by hap and Wilbert Pol.

### Controller connections

The [Datamath pinout](datamath/TMC0270.htm) identifies pins 10, 11, 13 and 14 as the shared segment and CTL2, CTL1, CTL4 and CTL8 lines respectively. Pin 12 carries PDC during speech access. Use pin 36 for speech chip select, pin 37 for power down and pin 26 for the incoming clock. Treat the two filament pins separately from the VFD grid selects.

The family page gives 350 kHz as typical. The core divides the 640 kHz speech clock by two for a 320 kHz CPU enable. Datamath lists TMC0281 in the family table, while its [Italian board record](datamath/GrilloParlante.htm) and MAME identify CD2801. Use the board-specific identification for speech tables.

[Avalon’s AS1x00](https://github.com/AvalonSemiconductors/mpw-8-as1x00/blob/19a0d3a2ca1c652d943e9cda8919fb21c9a5763f/verilog/rtl/tms1x00.v) has a programmable PLA and six-cycle sequencing. Like [Michael Kohn’s TMS1100](https://github.com/mikeakohn/tms1000_fpga/blob/main/src/tms1100.v) and the [Microtronic TMS1600](https://github.com/lambdamikel/Microtronic_MiSTer/blob/main/rtl/tms1600.v), it has eight-bit instructions and a six-bit page counter. A ROM swap alone cannot run CD2702 code.

| MAME snspellit file | Bytes | CRC32 |
| --- | ---: | --- |
| cd2702an2l | 4096 | 895d6a4e |
| tms0980_common1_instr.pla | 1246 | 42db9a38 |
| tms0270_common1_micro.pla | 2127 | 504b96bb |
| tms0270_cd2702_output.pla | 1246 | 2478c595 |
| cd62190 | 16384 | 63832002 |

### MiSTer image

[The packer](../tools/pack_rom.py) selects parts by CRC32 across a MAME set and its parent. The [loader](../rtl/sns_loader.sv) accepts the same byte stream for a named `.sns` preset or `boot.rom`. The FPGA checks framing and transfer length without a ROM checksum.

| Byte offset | Contents |
| --- | --- |
| 0–3 | ASCII `SNS1` (format version 1) |
| 4 | [Machine ID](../docs/insstallation.md#supported-models), 0–7 |
| 5–15 | Reserved, written as zero |
| 16 | Firmware, 22,912 bytes for IDs 0, 1, 6, 7 or 39,296 bytes for IDs 2–5 |
| 22,928 or 39,312 | Complete 71,880-byte [SNP1 panel](../docs/simulation.md#loadable-panel-roms) |

A preset totals 94,808 or 111,192 bytes. The following offsets are hexadecimal relative to the firmware section. The example uses the Italian set. The parent archive has the required output PLA under a different name. The instruction and output tables use first-column bit zero. The microinstruction table reverses its input lines and inverts active-low outputs with mask `43fc3`.

| Offset | Content | Encoding |
| --- | --- | --- |
| 0000 | CD62190 | 16,384 raw bytes |
| 4000 | CD2702 program | 2,048 big-endian 9-bit words in 16 bits |
| 5000 | Instruction decode | 512 little-endian 22-bit words in 32 bits |
| 5800 | Microinstructions | 64 little-endian 22-bit words in 32 bits |
| 5900 | Output decode | 64 little-endian 16-bit words |
| 5980 | Second voice bank on two-ROM models | 16,384 bytes, mapped at 0x4000 on the serial bus |

### Cyclone V synthesis

Before the SNS loader change, Yosys 0.71 mapped the `grillo` module to 1,334 flip-flops, 57 M10K blocks, 4 MLABs and no DSP multipliers. The voice memory uses 48 of the M10Ks. These figures exclude video and the MiSTer framework.

The [hosted Quartus 17.0.2 build of `2fff8c6`](https://github.com/asturur/SpeakNSpell_Mister/actions/runs/49763744859) with seed 1 used 9,762 of 41,910 ALMs and 1,420,510 of 5,662,720 block memory bits for the full system. Worst setup slack was +0.446 ns and worst hold slack was +0.243 ns. Quartus reported width warnings for unsized constants in the frame and lookup code. The table test checks the resulting ten-bit encodings.

#### Historical estimates for the Italian core

Yosys 0.71 mapped the board and video modules separately with `synth_intel_alm -family cyclonev`. The measured board revision included the pad controller and the two earlier speech filters.

| Module | Flip-flops | M10K | MLAB | Multipliers |
| --- | ---: | ---: | ---: | --- |
| `grillo` | 2,140 | 23 | 20 | 1 × 18 × 18 |
| `vfd_video` | 285 | 20 | 0 | 1 × 9 × 9 |

These estimates cover the original tiled Italian panel and exclude JTFRAME sync adjustment, the MiSTer mixer and framework. The current [video renderer](../rtl/vfd_video.sv) reads a downloadable 320 × 224 panel and overlays the VFD using [segment stencils](../rtl/panel/segments.hex).

The [hosted Quartus 17.0.2 build](https://github.com/asturur/SpeakNSpell_Mister/actions/runs/49614516890) of `a5c8485` with seed 1 fit the full system, including the framework, into 9,588 of 41,910 ALMs and 720,397 of 5,662,720 block memory bits. Worst setup slack was +0.306 ns and worst hold slack was +0.172 ns. Quartus inferred block RAM for the 16 KiB speech memory after moving the invalid-address fallback to the output of the synchronous read port.

```sh
rtl=$(awk '/VERILOG_FILE rtl/ {print $4}' files.qip | tr '\n' ' ')
yosys -p "read_verilog -sv $rtl; synth_intel_alm -family cyclonev -top grillo; stat"
```
