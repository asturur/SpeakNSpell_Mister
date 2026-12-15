# SpeakNSpell for MiSTer

The first target is **Il Grillo Parlante**, the Italian Texas Instruments / Clementoni Speak & Spell. The [Datamath hardware survey](https://www.datamath.org/Speech/GrilloParlante.htm) identifies the Type 3 board, nine-character fluorescent display, CD2702 controller, CD2801 speech processor and CD62190 Italian voice memory.

**FPGA status** — The board RTL boots the Italian firmware, displays SCRIVI A, speaks and accepts gamepad and keyboard input in simulation. The [first hosted Quartus 17.0.2 build](https://github.com/asturur/SpeakNSpell_Mister/actions/runs/49614516890) passed fitting and timing for the DE10-Nano. The first build booted the Italian firmware and accepted keyboard input on a DE10-Nano. The separate Mac launcher uses MAME.

See the [documentation index](doc/README.md) for hardware references, manuals, patents and implementation notes.

## MiSTer front panel

![Simulated 320×224 MiSTer panel with SCRIVI A and Via selected](sim/grillo-fpga.png)

The 4:3 panel fills the screen with the nine live VFD digits and the Italian keyboard. The D-pad moves the selection, wraps at each edge and repeats when held. The selected key shows inverted colors. Held keys dim. Press **A** to hold that key for as long as the button is down. Physical keyboard and pad presses both show on screen.

| Pad | Function |
| --- | --- |
| A | Premi, press the selected key |
| B | Cancella, erase |
| X | Controllo, submit |
| Y | Via, start |

**Via** is selected on reset. Wait for the spoken **SCRIVI A** prompt, then press **A** or **Y** to start dictation. Use the D-pad and **A** to type, then **X** to submit. **Stop** turns the unit off and selects **Scrivi**. Release **A** and press it again to wake the unit.

### Position the picture on a CRT

Use **CRT H offset** and **CRT V offset** in the MiSTer OSD. Both start at zero and accept −8 through +7. Each horizontal step shifts sync by two pixels. Each vertical step shifts it by one native scanline. These controls adjust analog timing while preserving the 320 × 224 image and the 4:3 aspect ratio. A scaler that centers the active video can hide the change on HDMI.

## Play the Italian firmware on the Mac

Double-click [Grillo Parlante.command](Grillo%20Parlante.command) in Finder or run `python3 sim/play.py`. The launcher opens the [local panel](http://127.0.0.1:8767/) and starts the installed MAME emulator with your ROMs. Sound plays through MAME on the Mac.

- **Scrivi** starts at level A. Wait for SCRIVI A, then press **Via** (1). Listen to the word, type it and press **Controllo** (Enter). Select a different level with B, C or D before pressing Via.
- **Indovina** (5) starts a hidden word. Guess one letter at a time.
- **Alfabeto** (7) lets you enter letters after the initial prompt. Allow speech to finish between keys.
- Use **Stop** (F2), then **Scrivi** (9 or F1) to power cycle. **Reset** restarts the emulator.

The launcher uses `../mame/mame288` and `~/.mame/roms-local/` by default. Keep `snspell.zip` and `snspellit.zip` in that directory. Override the paths with `--mame PATH --rompath DIRECTORY`. All tabs share one machine. Closing the last tab stops emulation after a few seconds. Ctrl+C in the terminal stops the local server. Run `python3 sim/play_test.py` for a headless firmware and audio check.

## Offline front panel diagnostic

Open [sim/panel.html](sim/panel.html) directly in a browser. Click the Italian keys or type on the computer keyboard. **Tastiera** shows the shortcuts, **Segmenti** toggles the display test and **Reset** restores the welcome message. No server, ROM or build is needed.

The panel plays back the nine display grids captured from the simulated board for each key. JavaScript handles typing, erasing and power state locally. It is a silent keyboard diagnostic with a custom illustration, separate from the MiSTer video output.

[Front panel preview](sim/panel.png)

## Build and load on MiSTer

1. Keep your local `snspell.zip` and `snspellit.zip` in `~/.mame/roms-local/`. Run `python3 tools/pack_rom.py` to create `roms/Grillo.bin` (22,912 bytes, CRC32 `5814e52f`). Use `--rompath DIRECTORY` to read another folder. The generated image stays outside Git.
2. Run `gh workflow run ci_build.yml -f seed=1` or select **Actions → CI Build → Run workflow**. The hosted runner uses Quartus 17.0.2. Download the `SpeakNSpell-seed-1` artifact for `SpeakNSpell.rbf` and check timing in the run summary. The build uses only the source and generated panel tables. Keep the firmware local.
3. Put the RBF in `_Other` on MiSTer and the BIN in `games/SpeakNSpell`. Launch the core and select **Load Grillo or VSM** in the OSD. Choose **Grillo.bin**. The serial memory check takes about 0.82 seconds. Wait for **SCRIVI A** and the spoken prompt, then press pad **Y** or keyboard **1** for Via. Let speech finish before typing. Press pad **X** or **Enter** to submit.
4. **Reset** keeps the verified image in memory. Loading a new file replaces it. With no image, the diagnostic displays **GRILLO**, echoes letters and shows function names. **Display → All segments** lights all nine grids.

**Speech filter** switches between **MAME** (default) and **TI patent** during playback. Both filters use the same Italian ROM, frame decoder and speaker clipping. The experimental TI filter uses a five-stage multiplier and a 14-bit lattice. Its accuracy against an Italian unit is still unverified.

| PC keyboard | Grillo Parlante |
| --- | --- |
| A–Z, apostrophe | Letters and apostrophe |
| Backspace or Delete | Cancella |
| Enter or keypad Enter | Controllo |
| F1 or 9 | Scrivi / power on |
| F2 | Stop / power off |
| 0 | Moduli |
| 1 or Home, 2, 3, 4 | Via, Ritorno, Replica, Aiuto |
| 5, 6, 7, 8 | Indovina, Codice, Alfabeto, Ripeti |

**Load Grillo or VSM** also accepts a standalone raw 16,384-byte Italian CD62190 speech dump for diagnostics only, with a `.bin` or `.vsm` extension. The diagnostic reads the entire memory through the serial pin and shows **ROM OK** for CRC32 `63832002` or **ROM ERROR** otherwise. No firmware, speech data or cartridges are included. SuperModulo is a separate expansion and is currently unsupported.

## How the panel reaches the screen

The [artwork generator](tools/panel_art.py) draws a 320 × 224 canvas once, splits it into 4 × 4 pixel tiles and removes duplicates. Quartus embeds the [resulting tables](rtl/panel/) in the RBF. The panel works without an SD card artwork file or a firmware image.

For each visible pixel at `(x, y)`, [vfd_video](rtl/vfd_video.sv) performs three pipelined lookups.

1. Read the tile ID from `map[(y >> 2) * 80 + (x >> 2)]`.
2. Read the color index from `tiles[tile_id * 16 + (y & 3) * 4 + (x & 3)]`.
3. Read the 24-bit RGB color from `palette[color_index]`.

The VFD, key selection and press feedback are live overlays. Each VFD cell reuses the same 30 × 40 stencil. A stencil pixel selects one bit of that digit's 16-bit mask and a glow intensity. Changing a letter only changes the mask. The renderer samples all nine masks and the keyboard state at the start of each frame.

[SpeakNSpell.sv](SpeakNSpell.sv) sends RGB, sync, active video and pixel enable to the template's [sys_top](sys/sys_top.v), which handles HDMI scaling and analog output. The default HDMI aspect ratio is 4:3.

### Redrawing the panel

Edit [panel_art.py](tools/panel_art.py) for visual changes. Keep [panel_layout.py](tools/panel_layout.py) fixed across redraws. It defines the stencil, key order and positions shared by the artwork and the generated [RTL constants](rtl/panel/layout.svh). Pixel coordinates start at the upper left.

| Area | Origin (x, y) | Size | Arrangement |
| --- | --- | --- | --- |
| VFD | (25, 33) | 270 × 40 | Nine 30 × 40 cells, left to right |
| Keyboard | (15, 99) | 290 × 104 | Ten columns and four rows of 29 × 26 cells |
| First key cap | (17, 101) | 25 × 22 | Two-pixel inset in each cell |

Regenerate with `python3 tools/panel_art.py` and run `./sim/test.sh`. The [video test](sim/video_tb.sv) independently checks the positions and cell sizes, so regenerating the assets cannot silently move the controls. Refresh the preview with the render command below.

## Implementation

- [Board wiring](rtl/grillo.sv) connects the [TMS0270](rtl/tms0270.sv), [keyboard](rtl/grillo_keyboard.sv), power latch and [display](rtl/vfd_video.sv). The firmware strobes nine grids. A 20 ms window accumulates the lit segments between filament pulses. Video is 320 × 224 at 60.01 Hz with optional line doubling.
- [CD2801](rtl/rodimus/cd2801.sv) reads the [serial voice memory](rtl/grillo_vsm.sv) and outputs signed 8 kHz mono samples to both MiSTer audio channels. The [chip notes](doc/CHIPS.md) describe the decoder, licenses, packed image and remaining limitations.
- The Quartus project uses [MiSTer-devel/Template_MiSTer at d6324f2](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e), with a 20 MHz board clock and a 40 MHz video clock from the same PLL.

[Video output](rtl/grillo_video.sv) uses `arcade_video` and [jtframe_resync](rtl/jtframe_resync.v) from the local `jtpublicfork` checkout at `37013d049` (JTFRAME paths `target/mister/hdl/sys/arcade_video.v` and `hdl/video/jtframe_resync.v`). The template retains its own `screen_rotate`. The resync module defaults to 320-pixel timing, with a defined initial field. The mixer receives 24-bit RGB, separate blanking, gamma controls and the MiSTer forced scandoubler setting.

The wiring, clock rates and ROM checksums follow the [MAME snspellit driver](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) and [snmath display layout](https://github.com/mamedev/mame/blob/master/src/mame/layout/snmath.lay).

## Simulation

Use Python 3 with Pillow, Icarus Verilog and vvp to capture a frame from the video RTL. The default inputs reproduce the Italian boot display. Key numbers run from 0 (Stop) to 39 (Controllo) in row order. Use `--digits` for nine four-digit hexadecimal masks, leftmost digit first.

```sh
python3 sim/render.py sim/grillo-fpga.png --scale 3
python3 sim/render.py /tmp/grillo-b.png --focus 11 --pressed
```

The [artwork generator](tools/panel_art.py) uses only the Python standard library. Run `python3 tools/panel_art.py` after editing it to refresh the [panel data](rtl/panel/). The generated artwork is included in the project.

Run `./sim/test.sh` with Python 3, Icarus Verilog and vvp. The tests cover the board, all 40 pad keys, keyboard, power, panel data, video timing, speech commands, multiplier arithmetic, lattice history and serial ROM readback with synthetic data. They do not require Quartus, the MiSTer framework or original ROMs.

Run `./sim/test_mixer.sh` with Verilator 5 and a C++20 compiler to compare the native and line-doubled MiSTer video against the panel pixels at neutral and extreme CRT offsets.

Run the firmware regression with Verilator 5, a C++20 compiler and your local archives. The second command also compares the default filter with MAME 0.288 and records both filters for listening.

```sh
python3 sim/firmware.py
python3 sim/firmware.py --mame ../mame/mame288 --wav roms/Grillo-RTL.wav \
  --patent-wav roms/Grillo-Patent.wav --comparison-wav roms/Grillo-Filter-AB.wav
```

The test rejects a corrupted image, boots the correct one, uses the pad to press Via and enter B, powers off with F2, wakes with the pad and resets. The test changes filters twice during playback and records both continuously. The comparison WAV plays five seconds of MAME-compatible RTL, half a second of silence and five seconds of TI patent RTL at the same gain. The MAME regression schedules Via one video frame ahead in MAME to select the same word. It compares all 49,000 signed samples after matching the speaker gain. MAME marks Italian speech imperfect, so agreement with it leaves physical speaker fidelity unverified.

To verify or update the offline panel after changing the RTL, run these from the project root.

```sh
python3 sim/panel.py --check
python3 sim/panel.py
```

For the optional [TMS6100 comparison](doc/CHIPS.md#serial-memory-comparison), run `python3 sim/compare_vsm.py`. It expects a local MAME source checkout at `../mame`, a C++17 compiler and `~/.mame/roms-local/snspellit.zip`. Override the locations with `--mame PATH` and `--rom ZIP`. It reads CD62190 from the archive and keeps extracted data and binaries in a temporary directory.
