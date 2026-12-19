# Install SpeakNSpell on MiSTer

Open **Other → SpeakNSpell** and choose **Load machine** to switch versions. Each `.sns` preset contains the machine ID, firmware, speech data and matching keyboard panel. Expansion modules load separately.

## Prepare the SD card

Use a core that supports **Load machine**. The December 17, 2026 RBF predates presets. If upgrading, replace the old RBF and remove the old SpeakNSpell launchers from `_Other/`. Keep any expansion modules.

If you have the setup ZIP, extract it, put your MAME sets in `ROMs/` and run `Prepare.command` on macOS or `Prepare.bat` on Windows. Alternatively, run `python3 tools/prepare_sd.py` from the extracted directory.

From a source checkout, use Python 3 and a build of this revision. Copy the RBF and generate presets for all complete sets with

```sh
mkdir -p SD/_Other
cp output_files/SpeakNSpell.rbf SD/_Other/SpeakNSpell.rbf
python3 tools/prepare_sd.py --rompath ~/.mame/roms-local
```

Merge the contents of `SD/` into the card root. The resulting layout for two sets looks like this.

```text
_Other/SpeakNSpell.rbf
games/SpeakNSpell/boot.rom
games/SpeakNSpell/Il Grillo Parlante.sns
games/SpeakNSpell/Speak and Read US 1980.sns
```

Keep your MAME sets on the computer. The generated presets and `boot.rom` contain ROM data and must stay private. The standalone [panels](../panels/) are packer inputs. To make a firmware-free setup ZIP from a tested build, run `python3 tools/package.py output_files/SpeakNSpell.rbf`.

### Startup machine

On first launch the core loads `boot.rom`, a copy of one preset. The helper prefers Italian, then US 1980, then the first complete set it finds. It preserves an existing `boot.rom` in the output directory unless you supply `--default`. For example, to choose the Spanish prototype, run

```sh
python3 tools/prepare_sd.py --rompath ~/.mame/roms-local --default snspellsp
```

Once you choose **Load machine**, MiSTer saves that path and loads it on subsequent launches in preference to `boot.rom`. If you move or rename a preset, select it again. Reset keeps the current machine and panel.

## Pack a MAME set

For a single preset, run the following command and copy the resulting `roms/Il Grillo Parlante.sns` into `games/SpeakNSpell/`. You can also copy the same file as `boot.rom` for automatic startup.

```sh
python3 tools/pack_rom.py --rompath ~/.mame/roms-local --model snspellit
```

To reuse an existing packed BIN, specify its exact model. This also works for modified firmware with the same length. Use `--panel path/to/custom.pnl` to replace the standard artwork.

```sh
python3 tools/pack_rom.py --model snspellit --firmware roms/Grillo.bin
```

### Supported models

Keep your local MAME sets in `~/.mame/roms-local/` or specify `--rompath DIRECTORY`. The packer reads ZIP files, 7z archives (via `bsdtar`) and extracted directories. For split sets keep the parent alongside its clones. The 1984 and patent Math sets use shared files from `snmath`. The generated images stay in the ignored `roms/` directory.

| Preset | MAME set | Machine ID | Panel |
| --- | --- | ---: | --- |
| Speak and Spell US 1978.sns | `snspellua` | 2 | `Speak1978.pnl` |
| Speak and Spell UK 1978.sns | `snspelluk` | 2 | `Speak1978.pnl` |
| Speak and Spell US 1980.sns | `snspell` | 2 | `Speak1980.pnl` |
| Speak and Spell US 1981.sns | `snspellub` | 6 | `Speak1980.pnl` |
| Speak and Spell UK 1981.sns | `snspelluka` | 7 | `Speak1980.pnl` |
| Speak and Spell US Patent.sns | `snspellp` | 2 | `Speak1978.pnl` |
| Speak and Spell Japan 1980.sns | `snspelljp` | 2 | `SpeakJapan.pnl` |
| Speak and Spell Spanish 1980.sns | `snspellsp` | 5 | `SpeakSpain.pnl` |
| La Dictee Magique.sns | `snspellfr` | 1 | `DicteeMagique.pnl` |
| Il Grillo Parlante.sns | `snspellit` | 0 | `Grillo.pnl` |
| Speak and Read US 1980.sns | `snread` | 3 | `SpeakNRead.pnl` |
| Speak and Math US 1980.sns | `snmath` | 4 | `SpeakNMath.pnl` |
| Speak and Math US 1984.sns | `snmatha` | 4 | `SpeakNMath.pnl` |
| Speak and Math US Patent.sns | `snmathp` | 4 | `SpeakNMath.pnl` |

### Patent presets

MAME supplies controller programs transcribed from TI patents. [Speak & Spell](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp#L901-L915) uses the program from [US 4,189,779](../doc/patents/US4189779A.pdf) with the 1978 speech ROMs. [Speak & Math](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp#L1077-L1093) pairs the [US 4,946,391](https://patents.google.com/patent/US4946391A/en) program with the 1980 speech ROMs. **Mix It does not work in the Math patent program.** Use the retail Math preset for that activity.

## Machine configurations

The preset determines the keyboard, display, speech chip and number of voice banks.

| Machine | Firmware | Speech | Display | Speech banks |
| --- | --- | --- | --- | --- |
| Grillo | Italian | CD2801 | 9 characters | 1 |
| Dictee Magique | French | CD2801 | 8 characters | 1 |
| Speak n Spell | US and UK 1978, US and Japan 1980, US Patent | TMC0281 | 8 characters | 2 |
| Spell US 1981 | US 1981 | TMC0281D | 8 characters | 1 |
| Spell UK 1981 | UK 1981 | CD2801 | 8 characters | 1 |
| Speak n Spell ES | Spanish prototype | TMC0281 | 8 characters with accent marks | 2 |
| Speak n Read | Read | CD2801 | 9 active positions out of 10 | 2 |
| Speak n Math | Math 1980, 1984 and US Patent | CD2801 | 9 characters, Math wiring | 2 |

Math uses a 28-key matrix and has no module slot. The others use 40 keys. See the [chip notes](../doc/CHIPS.md#mister-image) for the preset layout.

## Controls

All eight 4:3 panels share the same 320 × 224 image area and key spacing. The D-pad moves the selection, wraps at each edge and repeats when held. The selected key shows inverted colors. Held keys dim. Press **A** to hold that key for as long as the button is down. Physical keyboard and pad presses both show on screen.

| Pad | Function |
| --- | --- |
| A | Press the selected key |
| B | Erase / Clear / Efface / Cancella / Borra |
| X | Enter / Essaie / Controllo / Entra |
| Y | Go / Départ / Via / Listo |

**Go** (Départ, Via or Listo) is selected on reset. On spelling units, wait for the spoken **SPELL A**, **EPELLE A**, **SCRIVI A** or **DELETREA** prompt, then press **A** or **Y** to start dictation. Use the D-pad and **A** to type, then **X** to submit. **Off** (Arrêt or Stop) turns the unit off and selects **Spell** (Marche or Scrivi). Release **A** and press it again to wake the unit.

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

The Spanish prototype omits W. It has dedicated keys for CH, LL, Ñ and RR. The shortcuts below refer to US keyboard positions.

| PC keyboard | Spanish prototype |
| --- | --- |
| Comma, period, semicolon, slash | CH, LL, Ñ, RR |
| Apostrophe | Acento |
| 1 or Home, 2 | Listo, Programa |
| Backspace or Delete, Enter or keypad Enter | Borra, Entra |
| 4, 5, 6, 7 | Repite, Otra vez, Palabra secreta, Dilo |
| F2, F1 or 9 | Off, Deletrea / On |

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

Load the machine first. Choose **Load module** in the OSD and select a raw 16,384-byte module with a `.vsm` or `.bin` extension. This restarts the unit with the module connected. After the prompt, press **0** or the **#** key on the panel. Reset keeps the module. Loading any preset ejects it. A module for another language may give unexpected results. The 1978 US firmware can produce gibberish if you press Module Select with the slot empty.

The serial bus tests use synthetic module data. Actual cartridges and the Italian SuperModulo still need testing.

### Firmware status

**LOAD ROM** means the core is waiting for a complete preset. Choose **Load machine** and select a `.sns` file. If you only see a display on black after boot, repack the preset with a valid panel.

**Display → All segments** lights all connected grids for a display check.
