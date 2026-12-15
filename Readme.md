# SpeakNSpell for MiSTer

One MiSTer core runs the 1978 US and UK **Speak & Spell**, the 1980 US and Japan versions, **La Dictée Magique**, **Il Grillo Parlante**, **Speak & Read** and both retail versions of **Speak & Math**. Choose a launcher in **Other** or load a firmware image from the OSD. The core checks the firmware and selects the controller program, speech chip tables and display. The Italian artwork is built in. Other launchers load the matching keyboard artwork.

The [Datamath hardware survey](https://www.datamath.org/Speech/GrilloParlante.htm) identifies the Italian Type 3 board, nine-character fluorescent display, CD2702 controller, CD2801 speech processor and CD62190 Italian voice memory. The English models use a TMC0281 and an eight-character display.

See the [documentation index](doc/README.md) for hardware references, manuals, patents and implementation notes.

## MiSTer front panel

**1978 US and UK** use round keys and red rings around the vowels.

![Simulated 1978 panel with SPELL A and Go selected](sim/speaknspell-1978-fpga.png)

**1980 US** has a membrane keypad with yellow vowels.

![Simulated 320×224 English panel with SPELL A and Go selected](sim/speaknspell-fpga.png)

**Japan** uses the round keys with a grey housing, green letter keys and blue backing. The [Japanese hardware](https://www.datamath.org/Speech/SpeaknSpell_78JP.htm) has two different speech ROMs, CD2321 and CD2322, with easier English vocabulary. MAME lists it as a 1980 model. Load `SpeakJapan.pnl` on any English version for the colours alone, or use the Japan launcher for the matching vocabulary.

![Simulated Japanese panel with SPELL A and Go selected](sim/speaknspell-japan-fpga.png)

**La Dictée Magique** (France, 1981) uses the CD2801 speech processor with a French CD2352 voice ROM and an eight-character display. Its membrane keyboard highlights A, E, I, O, U and Y in yellow.

![Simulated French panel with EPELLE A and Départ selected](sim/dictee-magique-fpga.png)

**Il Grillo Parlante** doubles as the built-in startup panel.

![Simulated 320×224 MiSTer panel with SCRIVI A and Via selected](sim/grillo-fpga.png)

**Speak & Read** (US, 1980) has a yellow case, green keyboard and triangular stress marks above its letters. The glass has ten positions. Only the first nine are connected. The [Language Translator](https://datamath.org/Speech/LanguageTranslator.htm) uses R13 to drive the tenth position. Read uses R13 for power-off.

![Simulated Speak & Read panel showing BLOCK](sim/speaknread-fpga.png)

**Speak & Math** (US, 1980 and 1984) uses a nine-character display with different segment wiring. Its 28 round keys occupy seven columns of the same grid. The cursor skips the gaps. Both revisions use the light-grey panel.

![Simulated Speak & Math panel showing the first addition problem](sim/speaknmath-fpga.png)

All seven 4:3 panels share the same 320 × 224 image area and key spacing. The D-pad moves the selection, wraps at each edge and repeats when held. The selected key shows inverted colors. Held keys dim. Press **A** to hold that key for as long as the button is down. Physical keyboard and pad presses both show on screen.

| Pad | Function |
| --- | --- |
| A | Press the selected key |
| B | Erase / Clear / Efface / Cancella |
| X | Enter / Essaie / Controllo |
| Y | Go / Départ / Via |

**Go** (Départ or Via) is selected on reset. On spelling units, wait for the spoken **SPELL A**, **EPELLE A** or **SCRIVI A** prompt, then press **A** or **Y** to start dictation. Use the D-pad and **A** to type, then **X** to submit. **Off** (Arrêt or Stop) turns the unit off and selects **Spell** (Marche or Scrivi). Release **A** and press it again to wake the unit.

On Read and Math, wait for the introduction to finish before pressing **Go**. Read starts with Word Zap and Math starts with Solve It. Use **B** for Clear on Math and **X** to submit an answer.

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

## Install from a setup ZIP

Extract the entire setup ZIP on a computer with Python 3. Drop your unchanged MAME ZIPs into `ROMs/`. Run `Prepare.command` on macOS, `Prepare.bat` on Windows or `python3 tools/prepare_sd.py` from the extracted directory. The helper adds a launcher for each complete set it finds. Merge the contents of `SD/` into the card root, keeping the existing folders. Open **Other** on MiSTer and select the machine by name.

The ZIPs remain on the computer. MiSTer loads a single binary containing the speech data, controller program and three expanded PLA tables. The launcher loads its BIN in slot 1 and any external panel in slot 3. The Italian panel is built in. See [START-HERE.txt](doc/START-HERE.txt) for set names, controls and manual loading.

To create a firmware-free setup ZIP from a verified build, run `python3 tools/package.py output_files/SpeakNSpell.rbf`. The output is `output_files/SpeakNSpell-setup.zip`. Only distribute the original setup package. The prepared SD folder contains your own firmware.

## Build and load on MiSTer

Keep your local MAME sets in `~/.mame/roms-local/` or specify `--rompath DIRECTORY`. The packer reads ZIP files, 7z archives (via `bsdtar`) and extracted directories. For split sets keep the parent alongside its clones. The 1984 Math set uses shared files from `snmath`. The generated images stay in the ignored `roms/` directory.

| Launcher | Packer command | Image | CRC32 |
| --- | --- | --- | --- |
| Speak and Spell US 1978 | `python3 tools/pack_rom.py --model snspellua` | `SpeakNSpell1978.bin` | `edb15132` |
| Speak and Spell UK 1978 | `python3 tools/pack_rom.py --model snspelluk` | `SpeakNSpellUK.bin` | `b7ff4e95` |
| Speak and Spell US 1980 | `python3 tools/pack_rom.py --model snspell` | `SpeakNSpell.bin` | `ed8a4b1b` |
| Speak and Spell Japan 1980 | `python3 tools/pack_rom.py --model snspelljp` | `SpeakNSpellJP.bin` | `b60f056b` |
| La Dictee Magique | `python3 tools/pack_rom.py --model snspellfr` | `DicteeMagique.bin` | `78f1e05b` |
| Il Grillo Parlante | `python3 tools/pack_rom.py` | `Grillo.bin` | `5814e52f` |
| Speak and Read US 1980 | `python3 tools/pack_rom.py --model snread` | `SpeakNRead.bin` | `78d40330` |
| Speak and Math US 1980 | `python3 tools/pack_rom.py --model snmath` | `SpeakNMath.bin` | `f1a94c7c` |
| Speak and Math US 1984 | `python3 tools/pack_rom.py --model snmatha` | `SpeakNMath1984.bin` | `85b360a4` |

1. Run the packer for each version you own. English images are 39,296 bytes. French and Italian images are 22,912 bytes.
2. Build with `gh workflow run ci_build.yml --ref main -f seed=1`. The hosted runner uses Quartus 17.0.2 with source and generated panel tables only. Check timing and download the `SpeakNSpell-seed-1` artifact.
3. Put `SpeakNSpell.rbf` and the matching [MGL launchers](releases/) in `_Other/` on MiSTer. Put the BIN files and the [panel files](releases/) in `games/SpeakNSpell/`. Both 1978 launchers use `Speak1978.pnl`. The 1980 US launcher uses `Speak1980.pnl` and Japan uses `SpeakJapan.pnl`. The French launcher uses `DicteeMagique.pnl`. Read uses `SpeakNRead.pnl` and both Math revisions use `SpeakNMath.pnl`. The Italian launcher can use the built-in panel without a separate file.
4. Choose a launcher. For manual loading open the RBF, use **Load firmware or VSM**, then **Load panel** for the matching artwork. Verification takes about 1.64 seconds for English or 0.82 seconds for French or Italian. **Reset** keeps the verified firmware and artwork. Loading new firmware restores the built-in panel until the next panel download.

**Speech filter** switches between **MAME** (default) and **TI patent** during playback. Both filters use the selected model's speech data, frame decoder and speaker clipping. The experimental TI filter uses a five-stage multiplier and a 14-bit lattice. Its accuracy against a physical unit is unverified.

| PC keyboard | Speak & Spell | La Dictée Magique | Grillo Parlante |
| --- | --- | --- | --- |
| A–Z, apostrophe | Letters and apostrophe | Letters and apostrophe | Letters and apostrophe |
| Backspace or Delete | Erase | Efface | Cancella |
| Enter or keypad Enter | Enter | Essaie | Controllo |
| F1 or 9 | Spell / power on | Épelle / Marche | Scrivi / power on |
| F2 | Off | Arrêt | Stop |
| 0 | Module Select | Module 2 | Moduli |
| 1 or Home, 2, 3, 4 | Go, Replay, Repeat, Clue | Départ, Rejoue, Répète, Aide | Via, Ritorno, Replica, Aiuto |
| 5, 6, 7, 8 | Mystery Word, Secret Code, Letter, Say It | Mot mystère, Code secret, Lettre, Dis-le | Indovina, Codice, Alfabeto, Ripeti |

Read uses the same keys as Speak & Spell. Keys 3–9 select Word Zapper, Word Maker, Read It, Picture Read, Letter Stumper, Hear It and Word Zap/On.

| PC keyboard | Speak & Math |
| --- | --- |
| 0–9 or numeric keypad | Digits |
| Keypad +, −, *, / and decimal | Arithmetic operators and decimal point |
| Comma, period | Less than, greater than |
| Q or Home, W, E | Go, Repeat, Mix It |
| R or F1, F2 | Solve It/On, Off |
| T, Y, U, I | Word Problems, Greater/Less, Write It, Number Stumper |
| Backspace or Delete, Enter | Clear, Enter |

### Expansion modules

Speak & Math has no cartridge slot. Speak & Read has its own module family.

Load the firmware first. Choose **Load module** in the OSD and select a raw 16,384-byte module with a `.vsm` or `.bin` extension. This restarts the unit with the module connected. After the prompt, press **0** or the **#** key on the panel. Reset keeps the module. Reloading the firmware ejects it. The module slot checks length and sequential writes only. A module for another language may give unexpected results. The 1978 US firmware can produce gibberish if you press Module Select with the slot empty.

The serial bus tests use synthetic module data. Actual cartridges and the Italian SuperModulo still need testing. No firmware, speech data or cartridges are included.

### Diagnostic mode

Without firmware the Italian diagnostic displays **GRILLO**, echoes letters and shows function names. **Display → All segments** lights all grids on the selected panel. **Load firmware or VSM** also accepts a standalone 16,384-byte CD62190 speech dump for diagnostics. The diagnostic reads the entire memory through the serial pin and shows **ROM OK** for CRC32 `63832002` or **ROM ERROR** otherwise.

## Loadable panel ROMs

Use **Load panel** to try a different `.pnl` without restarting the game or changing the voice. Each file contains the artwork and the key outlines for selection and press feedback. Only one downloadable panel occupies FPGA memory. More panels take space only on the SD card.

The [panel loader](rtl/panel_rom.sv) receives a 71,880-byte file in MiSTer slot 3. It checks sequential addresses, size, signature, reserved bits and CRC before switching to the new artwork at a frame boundary. During a transfer or after a failed check it uses the built-in Italian [tile map](rtl/panel/). Slot 1 is reserved for firmware and slot 2 for an expansion module.

| Byte offset | Size | Data |
| ---: | ---: | --- |
| 0 | 4 | ASCII `SNP1` |
| 4 | 192 | 64 RGB triples, 8 bits per channel |
| 196 | 71,680 | 320 × 224 pixels in row order. Bits 0–5 index the palette, bit 6 marks the key face, bit 7 must be zero |
| 71,876 | 4 | Little-endian CRC32 of all preceding bytes |

The VFD, key selection and press feedback are live overlays. Each VFD cell uses the stencil for the selected display. Read uses 27 of the 30 columns per cell. A stencil pixel selects one bit of that digit's 16-bit mask and a glow intensity. Changing a letter only changes the mask. The renderer samples the model, digit masks and keyboard state at the start of each frame.

[SpeakNSpell.sv](SpeakNSpell.sv) sends RGB, sync, active video and pixel enable to the template's [sys_top](sys/sys_top.v), which handles HDMI scaling and analog output. The default HDMI aspect ratio is 4:3.

### Redrawing the panel

Edit [panel_art.py](tools/panel_art.py) for visual changes. Keep [panel_layout.py](tools/panel_layout.py) fixed across redraws. It defines the stencil, key order and positions shared by the artwork and the generated [RTL constants](rtl/panel/layout.svh). Pixel coordinates start at the upper left.

| Area | Origin (x, y) | Size | Arrangement |
| --- | --- | --- | --- |
| English and French VFD | (40, 33) | 240 × 40 | Eight 30 × 40 cells, left to right |
| Read VFD | (25, 33) | 270 × 40 | Ten 27 × 40 positions, rightmost unconnected |
| Italian and Math VFD | (25, 33) | 270 × 40 | Nine 30 × 40 cells, left to right |
| Keyboard | (15, 99) | 290 × 104 | Ten columns and four rows of 29 × 26 cells |
| First key cap | (17, 101) | 25 × 22 | Two-pixel inset in each cell |

Regenerate with `python3 tools/panel_art.py` and run `./sim/test.sh`. Copy the updated `.pnl` from `releases/` to MiSTer and use **Load panel** to see it. Only changes to the built-in startup art or display geometry require a new RBF. The [video test](sim/video_tb.sv) independently checks the positions and cell sizes, so regenerating the assets cannot silently move the controls. Refresh the preview with the render command below.

## Implementation

- [Board wiring](rtl/grillo.sv) connects the [TMS0270](rtl/tms0270.sv), [keyboard](rtl/grillo_keyboard.sv), power latch and [display](rtl/vfd_video.sv). The eight-character displays leave grid R8 disconnected. Math uses columns 0, 2–5, 8 and 9 of the keyboard grid and scans On through R6. A 20 ms window accumulates the lit segments between filament pulses. Video is 320 × 224 at 60.01 Hz with optional line doubling.
- [CD2801 / TMC0281](rtl/rodimus/cd2801.sv) reads the [serial voice memory](rtl/grillo_vsm.sv) and outputs signed 8 kHz mono samples to both MiSTer audio channels. The [chip notes](doc/CHIPS.md) describe the decoder, licenses, packed image and remaining limitations.
- The Quartus project uses [MiSTer-devel/Template_MiSTer at d6324f2](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e), with a 20 MHz board clock and a 40 MHz video clock from the same PLL.

[Video output](rtl/grillo_video.sv) uses `arcade_video` and [jtframe_resync](rtl/jtframe_resync.v) from the local `jtpublicfork` checkout at `37013d049` (JTFRAME paths `target/mister/hdl/sys/arcade_video.v` and `hdl/video/jtframe_resync.v`). The template retains its own `screen_rotate`. The resync module defaults to 320-pixel timing, with a defined initial field. The mixer receives 24-bit RGB, separate blanking, gamma controls and the MiSTer forced scandoubler setting.

The wiring, clock rates and ROM checksums follow the [MAME snspellit driver](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) and [snmath display layout](https://github.com/mamedev/mame/blob/master/src/mame/layout/snmath.lay).

## Simulation

Use Python 3 with Pillow, Icarus Verilog and vvp to capture a frame from the video RTL. The default inputs reproduce the Italian boot display. Key numbers run from 0 (Stop) to 39 (Controllo) in row order. Use `--digits` for nine four-digit hexadecimal masks, leftmost digit first.

```sh
python3 sim/render.py sim/grillo-fpga.png --scale 3
python3 sim/render.py sim/speaknspell-1978-fpga.png --english --panel releases/Speak1978.pnl --scale 3
python3 sim/render.py sim/speaknspell-fpga.png --english --scale 3
python3 sim/render.py sim/speaknspell-japan-fpga.png --english --panel releases/SpeakJapan.pnl --scale 3
python3 sim/render.py sim/dictee-magique-fpga.png --french --scale 3
python3 sim/render.py sim/speaknread-fpga.png --read --scale 3
python3 sim/render.py sim/speaknmath-fpga.png --math --scale 3
python3 sim/render.py /tmp/grillo-b.png --focus 11 --pressed
```

The [artwork generator](tools/panel_art.py) uses only the Python standard library. Run `python3 tools/panel_art.py` after editing it to refresh the [panel data](rtl/panel/). The generated artwork is included in the project.

Run `./sim/test.sh` with Python 3, Icarus Verilog and vvp. The tests cover the board, all 40 pad keys, keyboard, power, panel data, video timing, speech commands, multiplier arithmetic, lattice history and serial ROM readback with synthetic data. They do not require Quartus, the MiSTer framework or original ROMs.

Run `./sim/test_mixer.sh` with Verilator 5 and a C++20 compiler to compare the native and line-doubled MiSTer video against the panel pixels at neutral and extreme CRT offsets.

Run the firmware regression with Verilator 5, a C++20 compiler and your local archives. The second command compares the default filter with MAME 0.288 and records both filters for listening.

```sh
python3 sim/firmware.py
python3 sim/firmware.py --mame ../mame/mame288 --wav roms/Grillo-RTL.wav \
  --patent-wav roms/Grillo-Patent.wav --comparison-wav roms/Grillo-Filter-AB.wav
for model in snspellua snspelluk snspell snspelljp snspellfr snread snmath snmatha; do
  python3 sim/firmware.py --model "$model" --mame ../mame/mame288
done
```

The test rejects a corrupted image, boots the correct one, presses Go, powers off with F2, wakes with the pad and resets. It checks the first exercise on Read and Math and enters B on spelling units. The test changes filters twice during playback and records both continuously. The comparison WAV plays five seconds of MAME-compatible RTL, half a second of silence and five seconds of TI patent RTL at the same gain. The MAME regression schedules Go, Départ or Via one video frame ahead in MAME to select the same word. It compares 64,000 signed samples on Read and Math and 49,000 on each spelling unit after matching the speaker gain. MAME marks speech imperfect on all nine sets, so agreement with it leaves physical speaker fidelity unverified.

To verify or update the offline panel after changing the RTL, run these from the project root.

```sh
python3 sim/panel.py --check
python3 sim/panel.py
```

For the optional [TMS6100 comparison](doc/CHIPS.md#serial-memory-comparison), run `python3 sim/compare_vsm.py`. It expects a local MAME source checkout at `../mame`, a C++17 compiler and `~/.mame/roms-local/snspellit.zip`. Override the locations with `--mame PATH` and `--rom ZIP`. It reads CD62190 from the archive and keeps extracted data and binaries in a temporary directory.
