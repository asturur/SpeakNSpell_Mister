# Simulation

Run these commands from the repository root. The [installation guide](insstallation.md#supported-models) lists the MAME set names.

## Tests without firmware

```sh
./sim/test.sh
./sim/test_mixer.sh
```

Run `./sim/test.sh` with Python 3, Icarus Verilog and vvp. The tests cover packaging, the board, all 40 spelling and reading keys, all 28 Math keys, keyboard, power, panel data, video timing, speech commands, multiplier arithmetic, lattice history and serial ROM readback with synthetic data. They do not require Quartus, the MiSTer framework or original ROMs.

The [TMS0270 test](../sim/tms0270_tb.sv) loads synthetic instructions and PLAs through the download port. It checks the [six clock slots](../doc/CHIPS.md#ti-controller-sources), all 128 program counter states, branch and return, RAM and DAM transfers, carry, all 64 character codes, keyboard sampling and speech pin direction.

The [chip bus test](../sim/speech_bus_tb.sv) runs TI’s “HELP” example through the TMS5100 and TMS6100 and checks the frame boundaries, CTL turnaround, direct and indirect reads and TEST TALK. The [table test](../sim/speech_tables_tb.sv) checks the two sets of tables against the [TI publications and documented exceptions](../doc/CHIPS.md#evidence-for-the-speech-model).

Run `./sim/test_mixer.sh` with Verilator 5 and a C++20 compiler to compare the native and line-doubled MiSTer video against the panel pixels at neutral and extreme CRT offsets.

## Firmware and MAME

Run the firmware regression with Verilator 5, a C++20 compiler and the same MAME ZIPs used on MiSTer in `~/.mame/roms-local/` or the directory given by `--rompath`. The second command saves the RTL output and compares it with MAME 0.288. The loader uses the same lookup for merged, split and non-merged sets.

```sh
python3 sim/firmware.py
python3 sim/firmware.py --mame ../mame/mame288 --wav roms/Grillo-RTL.wav
python3 sim/firmware.py --rompath /path/to/roms --model snspellit
for model in snspellua snspelluk snspell snspellub snspelluka snspellp \
             snspelljp snspellsp snspellfr snread snmath snmatha snmathp; do
  python3 sim/firmware.py --model "$model"
done
```

The [simulation driver](../sim/mame_files.py) reads the actual OSD supplement list, opens the selected ZIP and available parents, then feeds the panel and individual chips to the RTL loader in transfer order. Each run boots the selected machine, verifies the speech chip, presses Go, powers off with F2, wakes with the pad and resets. The active machine must stay the same throughout. The test also checks for simultaneous CPU and speech chip drive on CTL at every system clock. It checks the first exercise on Read and Math and enters B on spelling units.

The [testbench](../sim/firmware_tb.sv) records the board’s 8 kHz mono output for 64,000 samples on Read and Math and 49,000 samples on the spelling units. With `--mame`, the script schedules Go, Départ, Via or Listo one video frame ahead in MAME to select the same word.

The optional audio comparison compensates for MAME’s half gain and reports the RMS difference in 25 ms frame levels. This number is informational. Firmware tests check for startup speech, continuing speech after Go and the expected display and power behavior.

### Italian dictation sample

Run the Italian firmware through two words to record “Ora scrivi e controlla … buco” at 8 kHz, mono, 16-bit. Add `--mame ../mame/mame288` to compare the same passage with MAME.

```sh
python3 sim/firmware.py --buco --wav output_files/Grillo-Buco.wav
```

The test presses Via at sample 7,504 (938 ms), types BACO and presses Controllo. It checks the speech ROM addresses for BACO (`0x2c1a`), the follow-up prompt (`0x377a`) and BUCO (`0x2be1`). The WAV contains samples 73,500 through 99,999 of the board output, starting in the pause after “Esatto”.

### Serial memory

The [synthetic test](../sim/vsm_tb.sv) in `./sim/test.sh` exercises the 16-clock direct fetch, 64-clock branch, serial and parallel transfers, chip selection and cartridge mapping. The [speech probe](../sim/speech_probe.sv) checks CTL direction, TEST TALK, RESET and resuming a partial frame. It checks that the TMC0281D combines the later energy scale with the early K1 and chirp tables. For each chip, the probe checks energy writes and pitch reset after one or two unvoiced frames followed by silence. It verifies the [TMC0281 hold](../doc/CHIPS.md#interpolation-by-revision) through IP7 and release at IP0.

The suite also reads a complete 16 KiB synthetic memory using [TI’s serial transfer rules](../doc/CHIPS.md#serial-memory-comparison). To run this check alone or with your own Italian CD62190, use either command.

```sh
python3 sim/compare_vsm.py
python3 sim/compare_vsm.py --rom ~/.mame/roms-local/snspellit.zip
```

Add `--mame ../mame` with a local MAME source tree and a C++17 compiler for optional comparisons. The script reports differences separately, including MAME’s reversed branch byte order. Only the TI checks determine whether the data passes. Extracted data and binaries stay in a temporary directory.

## Rendering a frame

Use Python 3 with Pillow, Icarus Verilog and vvp to capture a frame from the video RTL. The renderer loads `Il Grillo Parlante (1983).pnl` by default to reproduce the Italian machine. Key numbers run from 0 (Stop) to 39 (Controllo) in row order. Use `--digits` for nine four-digit hexadecimal masks, leftmost digit first.

```sh
python3 sim/render.py sim/grillo-fpga.png --scale 3
python3 sim/render.py sim/speaknspell-1978-fpga.png --english --panel "panels/Speak & Spell (US 1978).p78" --scale 3
python3 sim/render.py sim/speaknspell-fpga.png --english --scale 3
python3 sim/render.py sim/speaknspell-japan-fpga.png --english --panel "panels/Speak & Spell (Japan 1980).p80" --scale 3
python3 sim/render.py sim/speaknspell-spanish-fpga.png --spanish --scale 3
python3 sim/render.py sim/dictee-magique-fpga.png --french --scale 3
python3 sim/render.py sim/speaknread-fpga.png --read --scale 3
python3 sim/render.py sim/speaknmath-fpga.png --math --scale 3
python3 sim/render.py /tmp/grillo-b.png --focus 11 --pressed
```

The [artwork generator](../tools/panel_art.py) uses only the Python standard library. Run `python3 tools/panel_art.py` after editing it to refresh the [panel files](../panels/) and [VFD stencils and layout](../rtl/panel/). The generated artwork is included in the project.

## Loadable panel ROMs

Each machine has a panel named for its MAME set. Several versions share the same artwork. Each file contains the artwork and the key outlines for selection and press feedback. Only one downloadable panel occupies FPGA memory. More panels take space only on the SD card.

The [panel loader](../rtl/panel_rom.sv) receives a 71,880-byte file in MiSTer slot 1, 3 or 4. It checks sequential addresses, size, signature and reserved bits before switching to the new artwork at a frame boundary. Only the packaging tools check the trailing CRC32. Until a valid panel loads, the VFD remains visible on black and key feedback is hidden. A new panel transfer clears the previous artwork. Slot 2 accepts an expansion module.

| Byte offset | Size | Data |
| ---: | ---: | --- |
| 0 | 3 | ASCII `SN2` |
| 3 | 1 | Set ID 1–14 from [the panel generator](../tools/panel_art.py) |
| 4 | 192 | 64 RGB triples, 8 bits per channel |
| 196 | 71,680 | 320 × 224 pixels in row order. Bits 0–5 index the palette, bit 6 marks the key face, bit 7 must be zero |
| 71,876 | 4 | Little-endian CRC32 of all preceding bytes |

The VFD, key selection and press feedback are live overlays. Each VFD cell uses the stencil for the selected display. The [Spanish display](https://github.com/mamedev/mame/blob/master/src/mame/layout/snspellsp.lay) uses bit 14 for the triangle above the letter and bit 15 for the decimal point. Read uses 27 of the 30 columns per cell. A stencil pixel selects one bit of that digit's 16-bit mask and a glow intensity. Changing a letter only changes the mask. The renderer samples the model, digit masks and keyboard state at the start of each frame.

[SpeakNSpell.sv](../SpeakNSpell.sv) sends RGB, sync, active video and pixel enable to the template's [sys_top](../sys/sys_top.v), which handles HDMI scaling and analog output. The default HDMI aspect ratio is 4:3.

### Redrawing the panel

Edit [panel_art.py](../tools/panel_art.py) for visual changes. Keep [panel_layout.py](../tools/panel_layout.py) fixed across redraws. It defines the stencil, key order and positions shared by the artwork and the generated [RTL constants](../rtl/panel/layout.svh). Pixel coordinates start at the upper left.

| Area | Origin (x, y) | Size | Arrangement |
| --- | --- | --- | --- |
| English, French and Spanish VFD | (40, 33) | 240 × 40 | Eight 30 × 40 cells, left to right |
| Read VFD | (25, 33) | 270 × 40 | Ten 27 × 40 positions, rightmost unconnected |
| Italian and Math VFD | (25, 33) | 270 × 40 | Nine 30 × 40 cells, left to right |
| Keyboard | (15, 99) | 290 × 104 | Ten columns and four rows of 29 × 26 cells |
| First key cap | (17, 101) | 25 × 22 | Two-pixel inset in each cell |

Regenerate with `python3 tools/panel_art.py` and run `./sim/test.sh`. Copy the updated panel from `panels/` to MiSTer and use **Load machine** to see it. All artwork, including `Il Grillo Parlante (1983).pnl`, can be replaced without rebuilding the core. Changing the VFD stencils or RTL layout constants requires a new RBF. The [video test](../sim/video_tb.sv) independently checks the positions and cell sizes, so regenerating the assets cannot silently move the controls. Refresh the preview with the [render command](#rendering-a-frame).

## Implementation

[The OSD](../SpeakNSpell.sv) groups the panels by extension under **Load machine**. MiSTer Main copies one `f1` supplement list into a 1,024-byte buffer before opening a file picker. Keep each list under 1,024 bytes. All paths begin with `!roms/` so they resolve relative to the selected panel's directory regardless of its display name.

MiSTer sends the panel first. The low byte of the file index selects the picker. The high byte gives the one-based list position even when earlier members are missing. Each machine ZIP contributes a consecutive group of program, instruction PLA, microcode PLA, output PLA and one or two voice ROMs. The remaining entries cover shared or relocated parent ZIP members. The [loader](../rtl/mame_loader.sv) uses the SN2 ID from the [panel catalog](../tools/machines.py) to select the matching group and parent positions.

MiSTer may send members for several variants. The FPGA accepts only the first matching member for each required bank, holds the board in reset until all banks are complete and ignores other transfers. The [synthetic tests](../sim/test_tools.py) cover parent precedence, missing chips, set switching, shared artwork, nested members and PLA expansion.

- [Board wiring](../rtl/grillo.sv) connects the [TMS0270](../rtl/tms0270/tms0270.sv), [keyboard](../rtl/grillo_keyboard.sv), power latch and [display](../rtl/vfd_video.sv). The eight-character displays leave grid R8 disconnected. Math uses columns 0, 2–5, 8 and 9 of the keyboard grid and scans On through R6. A 20 ms window accumulates the lit segments between filament pulses. Video is 320 × 224 at 60.01 Hz with optional line doubling.
- [CD2801 / TMC0281 / TMC0281D](../rtl/tms51xx/tms51xx.sv) reads the [serial voice memory](../rtl/tms6100.sv) and outputs signed 8 kHz mono samples to both MiSTer audio channels. The [chip notes](../doc/CHIPS.md) describe the decoder, licenses, loader memory map and remaining limitations.
- The Quartus project uses [MiSTer-devel/Template_MiSTer at d6324f2](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e), with one 26⅔ MHz PLL output for the board and video. One pixel every four clocks gives 6⅔ MHz. Three speech enables per 125 clocks give 640 kHz, divided by two for the CPU and by four for the voice memory.

[Video output](../rtl/grillo_video.sv) uses `arcade_video` and [jtframe_resync](../rtl/jtframe_resync.v) from the local `jtpublicfork` checkout at `37013d049` (JTFRAME paths `target/mister/hdl/sys/arcade_video.v` and `hdl/video/jtframe_resync.v`). The template retains its own `screen_rotate`. The resync module defaults to 320-pixel timing, with a defined initial field. The mixer receives 24-bit RGB, separate blanking, gamma controls and the MiSTer forced scandoubler setting.

The wiring, clock rates and ROM checksums follow the [MAME snspellit driver](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) and [snmath display layout](https://github.com/mamedev/mame/blob/master/src/mame/layout/snmath.lay).
