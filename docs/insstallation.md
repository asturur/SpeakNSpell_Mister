# Install SpeakNSpell on MiSTer

Use an RBF with **Merged Spell** in the OSD and its matching [panels](../panels/). The older `SpeakNSpell_20261217.rbf` predates ZIP loading.

1. Copy the RBF to `_Other/` and the panels for the machines you want to `games/SpeakNSpell/`. With a packaged release, copy the contents of `SD/` to the SD card root.
2. Put your original MAME ZIPs beside the panels. Keep the filenames and internal directories intact. No preparation script is needed.
3. Open **Other → SpeakNSpell**, choose the OSD entry below and select the machine’s `.pnl` file. Skip any ZIP directories the picker shows. The panel selects the keyboard, display, speech chip, program and vocabulary.

| ZIP layout | OSD entry | Files needed beside the panel |
| --- | --- | --- |
| Merged Speak & Spell, including localized versions | **Merged Spell** | `snspell.zip` |
| Merged Speak & Math | **Merged Math / Read** | `snmath.zip` |
| Speak & Read | **Merged Math / Read** or **Load machine** | `snread.zip` |
| Split | **Load machine** | Machine ZIP and any parent listed below |
| Non-merged | **Load machine** | Self-contained machine ZIP |

For example, to start Il Grillo Parlante with a merged set, choose **Merged Spell → snspellit**. Only these files are needed.

```text
_Other/SpeakNSpell.rbf
games/SpeakNSpell/snspellit.pnl
games/SpeakNSpell/snspell.zip
```

With a split set, also copy `snspellit.zip` and choose **Load machine → snspellit** instead.

**Reset** keeps the current machine. To switch, select another panel under the appropriate entry. All entries use the same panel folder. Choosing a panel from the wrong family can leave **LOAD ROM** on screen.

## Supported models

The merged entries expect MAME’s clone subdirectories and shared chip paths. For example, the Italian voice is at `snspellit/cd62190` inside `snspell.zip`, while the shared controller is at `snspellfr/cd2702an2l`. Other merged layouts with different paths may fail. Split and non-merged sets use chip names at the archive root. MiSTer requires ZIP archives. It cannot read `.7z` files here.

The ZIP columns below apply to **Load machine**. With merged sets, use the family ZIP above and select the same panel name.

| Select | Machine | MAME ZIP | Extra ZIP for split sets |
| --- | --- | --- | --- |
| `snspell` | US 1980 | `snspell.zip` | — |
| `snspellua` | US 1978 | `snspellua.zip` | `snspell.zip` |
| `snspelluk` | UK 1978 | `snspelluk.zip` | `snspell.zip` |
| `snspellp` | US patent | `snspellp.zip` | `snspell.zip` |
| `snspellub` | US 1981 | `snspellub.zip` | `snspell.zip` |
| `snspelluka` | UK 1981 | `snspelluka.zip` | `snspell.zip` |
| `snspelljp` | Japan 1980 | `snspelljp.zip` | `snspell.zip` |
| `snspellsp` | Spanish prototype | `snspellsp.zip` | `snspell.zip` |
| `snspellfr` | La Dictée Magique | `snspellfr.zip` | `snspell.zip` |
| `snspellit` | Il Grillo Parlante | `snspellit.zip` | `snspell.zip` |
| `snread` | Speak & Read | `snread.zip` | — |
| `snmath` | Speak & Math 1980 | `snmath.zip` | — |
| `snmatha` | Speak & Math 1984 | `snmatha.zip` | `snmath.zip` |
| `snmathp` | Speak & Math patent | `snmathp.zip` | `snmath.zip` |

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

If **LOAD ROM** stays on screen, check the OSD entry, panel version, ZIP, shared parent chips and archive layout. Select the panel again after fixing the files. If the VFD appears on black, replace the panel with a fresh copy. The FPGA does no ROM checksum checks.

**Display → All segments** lights all connected grids for a display check.
