# SpeakNSpell for MiSTer

This MiSTer core runs Speak n Spell firmware sets with a TMS0270 controller, a TMS51xx speech synthesizer and TMS6100 voice memory. A 320 × 224 panel reproduces a keypad with a vacuum fluorescent display (VFD) for each variation of the Speak N Spell.

Copy [SpeakNSpell_20261219.rbf](releases/SpeakNSpell_20261219.rbf?raw=1) to `_Other/`, the [panels](panels/) to `games/SpeakNSpell/` and your original MAME ZIPs to `games/SpeakNSpell/roms/`. Choose a machine under **Load machine**. The core finds the matching ROMs automatically.

[Installation and ROMs](docs/insstallation.md) · [Simulation](docs/simulation.md) · [Hardware and TI references](doc/CHIPS.md)

## Hardware by version

The core follows [MAME’s machine definitions][machines] and [ROM sets][roms]. The controller column identifies the program used by each set. The two patent programs were transcribed from TI listings. VFD column counts the active characters in the core.

| Version | Controller program | Speech chip | Voice ROMs | KiB | VFD |
| --- | --- | --- | --- | ---: | ---: |
| Speak & Spell US 1978 | TMC0271NL | TMC0281 | TMC0351NL, TMC0352NL | 32 | 8 |
| Speak & Spell UK 1978 | TMC0271NL | TMC0281 | CD2303, CD2304 | 32 | 8 |
| Speak & Spell US Patent | US 4,189,779 | TMC0281 | TMC0351NL, TMC0352NL | 32 | 8 |
| Speak & Spell US 1980 | TMC0271H | TMC0281 | TMC0351N2L, TMC0352N2L | 32 | 8 |
| Speak & Spell Japan 1980 | TMC0271H | TMC0281 | CD2321, CD2322 | 32 | 8 |
| Speak & Spell US 1981 | TMC0271H | TMC0281D | CD2350A | 16 | 8 |
| Speak & Spell UK 1981 | TMC0271H | CD2801 | CD62175 | 16 | 8 |
| Speak & Spell Spanish prototype | CD2701 | TMC0281 | CD2319, CD2320 | 32 | 8 with accents |
| La Dictée Magique 1981 | CD2702A | CD2801 | CD2352 | 16 | 8 |
| [Il Grillo Parlante](https://www.datamath.org/Speech/GrilloParlante.htm) 1983 | CD2702A | CD2801 | CD62190 | 16 | 9 |
| Speak & Read 1980 | CD2705B | CD2801 | CD2394A, CD2395A | 32 | 9 of 10 |
| Speak & Math 1980 | CD2704B | CD2801 | CD2392, CD2393 | 32 | 9 |
| Speak & Math US Patent | US 4,946,391 | CD2801 | CD2392, CD2393 | 32 | 9 |
| Speak & Math 1984 | CD2708 | CD2801 | CD2381, CD2614 | 16 + 4 | 9 |

### Speech chip differences

[TI’s TMS5100 manual](doc/manuals/TMS5100-data-manual.pdf#page=4) describes frame timing, data formats and commands. [TI’s patents](doc/CHIPS.md#evidence-for-the-speech-model) supply the reference values for the energy, filter and chirp tables.

The TMC0281 and CD2801 differ in all three tables. The **TMC0281D** uses the TMC0281 filter coefficients and chirp with the CD2801 energy scale. That combination comes from [MAME’s chip dump notes][speech]. The core [approximates the TMC0281 hold before silence](doc/CHIPS.md#interpolation-by-revision) and uses the later decay behavior for TMC0281D and CD2801.

[machines]: https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/mame/ti/snspell.cpp#L1164-L1179
[roms]: https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/mame/ti/snspell.cpp#L885-L1109
[speech]: https://github.com/mamedev/mame/blob/2eba6f46c2ad46dac9c10cecb230809961443fcc/src/devices/sound/tms5110r.hxx#L336-L428

## Panels

| Speak & Spell 1978 / Patent | Speak & Spell 1980 / 1981 | Speak & Spell Japan 1980 |
| --- | --- | --- |
| ![US and UK](sim/speaknspell-1978-fpga.png) | ![US](sim/speaknspell-fpga.png) | ![Japan](sim/speaknspell-japan-fpga.png) |

| La Dictée Magique | Il Grillo Parlante | Speak & Spell Spanish prototype |
| --- | --- | --- |
| ![French](sim/dictee-magique-fpga.png) | ![Italian](sim/grillo-fpga.png) | ![Spanish](sim/speaknspell-spanish-fpga.png) |

| Speak & Read | Speak & Math 1980 / 1984 / Patent |
| --- | --- |
| ![Read](sim/speaknread-fpga.png) | ![Math](sim/speaknmath-fpga.png) |

## Thanks to

- [MiSTer-devel](https://github.com/MiSTer-devel/Template_MiSTer), Sorgelig and José Tejada for the core template, [arcade video](sys/arcade_video.v) and [JTFRAME sync adjustment](rtl/jtframe_resync.v).
- [MAME contributors](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) for the hardware models, speech tables and comparison tools.

## License

Original SpeakNSpell code is licensed under the [GNU General Public License, version 3 or later](LICENSE) (`GPL-3.0-or-later`). Third-party code retains its own terms.

- The MAME-derived [TMS0270 controller](rtl/tms0270/) and [TMS51xx speech tables](rtl/tms51xx/tms51xx_pkg.sv) retain their [BSD-3-Clause notices](LICENSES/BSD-3-Clause.txt).
- [MiSTer framework](sys/) files retain their individual licenses, including [GPL-2.0-or-later](LICENSES/GPL-2.0-or-later.txt) and GPL-3.0-or-later. The [SD card module](sys/sd_card.sv) uses [LGPL-3.0-or-later](LICENSES/LGPL-3.0-or-later.txt).
- Intel/Altera PLL files retain the vendor terms in their headers, including [the core PLL](rtl/pll.v) and [PLL reconfiguration logic](sys/pll_cfg/altera_pll_reconfig_core.v).
