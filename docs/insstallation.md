# Install SpeakNSpell on MiSTer

The repository’s `resources.zip` already contains the core, launchers, panels and nine packed firmware images. To use it, merge `_Other/` and `games/` into the SD card root. Open **Other** and select a machine. The archive predates the Machine selector. When upgrading to the new core, replace the RBF and [all launchers](../releases/) together. Copy [Grillo.pnl](../releases/Grillo.pnl) alongside `Grillo.bin`.

To prepare your own files, use a [setup ZIP](#install-from-a-setup-zip) or [pack a set from source](#pack-a-mame-set).

## Install from a setup ZIP

For a firmware-free setup ZIP, extract the entire archive on a computer with Python 3. Drop your unchanged MAME ZIPs into `ROMs/`. Open `Prepare.command` on macOS or `Prepare.bat` on Windows. From a terminal, run the helper in the extracted directory.

```sh
python3 tools/prepare_sd.py
```

The default input and output folders are `ROMs/` and `SD/`. Use `--rompath DIRECTORY` and `--sd DIRECTORY` to override them. The helper adds a launcher for each complete set it finds. Merge the contents of `SD/` into the card root, keeping the existing folders. Open **Other** on MiSTer and select the machine by name.

The ZIPs remain on the computer. MiSTer loads a single binary containing the speech data, controller program and three expanded PLA tables. Each launcher selects **Machine**, loads its BIN in slot 1 and loads its panel in slot 3. See [START-HERE.txt](../doc/START-HERE.txt) for set names, controls and manual loading.

To create a firmware-free setup ZIP from a verified build, run `python3 tools/package.py output_files/SpeakNSpell.rbf`. The output is `output_files/SpeakNSpell-setup.zip`.

## Pack a MAME set

Run the following command from the repository root with Python 3. Keep split sets alongside their parent ZIP. For Il Grillo Parlante, put `snspellit.zip` and `snspell.zip` in the same folder and substitute its path below.

```sh
python3 tools/pack_rom.py --rompath /path/to/roms --model snspellit
```

The tool combines the program, expanded PLA tables and speech ROMs into `roms/Grillo.bin`. It checks the image size and CRC32 before writing the file.

### Supported models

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

## Choose the machine

The [launchers](../releases/) set the **Machine** option before loading the firmware. This requires a MiSTer Main build that supports MGL `<option>` entries. For example, both Math launchers use `<option name="Machine" value="Speak n Math"/>`.

If you open the RBF directly or your MiSTer ignores MGL options, select **Machine** in the OSD before loading the BIN. A change takes effect on the next firmware load. Reset keeps the active machine.

| Machine | Firmware | Speech | Display | Speech banks |
| --- | --- | --- | --- | --- |
| Grillo | Italian | CD2801 | 9 characters | 1 |
| Dictee Magique | French | CD2801 | 8 characters | 1 |
| Speak n Spell | US 1978 and 1980, UK and Japan | TMC0281 | 8 characters | 2 |
| Speak n Read | Read | CD2801 | 9 active positions out of 10 | 2 |
| Speak n Math | Math 1980 and 1984 | CD2801 | 9 characters, Math wiring | 2 |

Math uses a 28-key matrix and has no module slot. The others use 40 keys. The BIN supplies the program and vocabulary. The panel controls the artwork independently.

## Install manually

1. Run the packer for each version you own. English images are 39,296 bytes. French and Italian images are 22,912 bytes.
2. Use an existing RBF or build with `gh workflow run ci_build.yml --ref main -f seed=1`. The hosted runner uses Quartus 17.0.2 with source and generated panel tables only. Check timing and download the `SpeakNSpell-seed-1` artifact.
3. Put `SpeakNSpell.rbf` and the matching [MGL launchers](../releases/) in `_Other/` on MiSTer. Put the BIN files and the [panel files](../releases/) in `games/SpeakNSpell/`. Both 1978 launchers use `Speak1978.pnl`. The 1980 US launcher uses `Speak1980.pnl` and Japan uses `SpeakJapan.pnl`. The French launcher uses `DicteeMagique.pnl`. Read uses `SpeakNRead.pnl` and both Math revisions use `SpeakNMath.pnl`. The Italian launcher loads `Grillo.pnl`.
4. Choose a launcher. For manual loading open the RBF, set **Machine**, use **Load firmware**, then **Load panel** for the matching artwork. **Reset** keeps the firmware and artwork. Loading new firmware clears the panel. If only the fluorescent display appears on black, use **Load panel** to select the matching `.pnl` file.

**Speech filter** switches between **MAME** (default) and **TI patent** during playback. Both filters use the selected model's speech data, frame decoder and speaker clipping. The experimental TI filter uses a five-stage multiplier and a 14-bit lattice. Its accuracy against a physical unit is unverified.

## Controls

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

### Keyboard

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

Speak & Math has no cartridge slot and ignores module downloads. Speak & Read has its own module family.

Load the firmware first. Choose **Load module** in the OSD and select a raw 16,384-byte module with a `.vsm` or `.bin` extension. This restarts the unit with the module connected. After the prompt, press **0** or the **#** key on the panel. Reset keeps the module. Reloading the firmware ejects it. A module for another language may give unexpected results. The 1978 US firmware can produce gibberish if you press Module Select with the slot empty.

The serial bus tests use synthetic module data. Actual cartridges and the Italian SuperModulo still need testing.

### Firmware status

**LOAD ROM** means the core is waiting for firmware. Use **Load firmware** to select a packed BIN. Modified BINs load directly. The FPGA runs the selected machine without checking the file size or checksum. If it fails to boot, check **Machine** and reload the BIN.

**Display → All segments** lights all connected grids for a display check.
