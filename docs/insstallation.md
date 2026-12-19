# Install SpeakNSpell on MiSTer

1. Copy the RBF to `_Other/` and the [panels](../panels/) you want to `games/SpeakNSpell/`. With a packaged release, copy the contents of `SD/` to the SD card root.
2. Put your original MAME ZIPs in **`games/SpeakNSpell/roms/`**. Keep the filenames and internal directories intact.
3. Launch **Other → SpeakNSpell**. At **OPEN OSD**, press F12 or the MiSTer menu button. Choose **Load machine**, then a group and a machine by name. The panel and firmware load together.

For example, choose **Load machine → Italian / French → Il Grillo Parlante (1983)** with these files.

```text
_Other/SpeakNSpell_20261219.rbf
games/SpeakNSpell/Il Grillo Parlante (1983).pnl
games/SpeakNSpell/roms/snspell.zip
```

**Upgrading** — Replace the old RBF and short-name panels such as `snspellit.pnl`. Move the ZIPs into `roms/`. The panel extensions filter the lists in MiSTer. Keep them intact. **Reset** keeps the current machine.

## Supported models

With **merged sets**, one ZIP covers each family. Use `snspell.zip` for all spelling machines, including the localized versions, `snmath.zip` for Math and `snread.zip` for Read. MiSTer expects MAME clone subdirectories. For example, the Italian voice is at `snspellit/cd62190` and the controller is at `snspellfr/cd2702an2l` in `snspell.zip`.

With **non-merged sets**, use the machine ZIP in the table. With **split sets**, include the parent as well. Both use chip names at the archive root. The menu is the same for all layouts. MiSTer requires ZIP archives here and cannot open `.7z` files.

| Load machine group | Machine | Machine ZIP | Split parent |
| --- | --- | --- | --- |
| Italian / French | Il Grillo Parlante (1983) | `snspellit.zip` | `snspell.zip` |
| Italian / French | La Dictée Magique (1981) | `snspellfr.zip` | `snspell.zip` |
| Speak & Spell 1978 | US 1978 | `snspellua.zip` | `snspell.zip` |
| Speak & Spell 1978 | UK 1978 | `snspelluk.zip` | `snspell.zip` |
| Speak & Spell 1980-81 | US 1980 | `snspell.zip` | — |
| Speak & Spell 1980-81 | Japan 1980 | `snspelljp.zip` | `snspell.zip` |
| Speak & Spell 1980-81 | US 1981 | `snspellub.zip` | `snspell.zip` |
| Speak & Spell 1980-81 | UK 1981 | `snspelluka.zip` | `snspell.zip` |
| Spell Spanish/Patent | Spanish prototype | `snspellsp.zip` | `snspell.zip` |
| Spell Spanish/Patent | US patent | `snspellp.zip` | `snspell.zip` |
| Speak & Math | 1980 | `snmath.zip` | — |
| Speak & Math | 1984 | `snmatha.zip` | `snmath.zip` |
| Speak & Math | US patent | `snmathp.zip` | `snmath.zip` |
| Speak & Read | 1980 | `snread.zip` | — |

### Patent versions

MAME supplies controller programs transcribed from TI patents. [Speak & Spell](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp#L901-L915) uses the program from [US 4,189,779](../doc/patents/US4189779A.pdf) with the 1978 speech ROMs. [Speak & Math](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp#L1077-L1093) pairs the [US 4,946,391](https://patents.google.com/patent/US4946391A/en) program with the 1980 speech ROMs. **Mix It does not work in the Math patent program.** Use the retail Math set for that activity.

## Controls

All eight 4:3 panel designs share the same 320 × 224 image area and key spacing. The D-pad moves the selection, wraps at each edge and repeats when held. The selected key shows inverted colors. Held keys dim. Press **A** to hold that key for as long as the button is down. Physical keyboard and pad presses both show on screen.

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

Load a machine first. Choose **Load module** in the OSD and select a raw 16,384-byte module with a `.vsm` or `.bin` extension. This restarts the unit with the module connected. After the prompt, press **0** or the **#** key on the panel. Reset keeps the module. Loading a machine ejects it. A module for another language may give unexpected results. The 1978 US firmware can produce gibberish if you press Module Select with the slot empty.

The serial bus tests use synthetic module data. Actual cartridges and the Italian SuperModulo still need testing.

### Firmware status

If **LOAD ROM** stays on screen, check that the panel has a sibling `roms/` folder containing the required ZIPs and shared chips. Select the panel again after fixing the files. If the VFD appears on black, replace the panel with a fresh copy. The FPGA does no ROM checksum checks.

**Display → All segments** lights all connected grids for a display check.
