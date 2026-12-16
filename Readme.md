# SpeakNSpell for MiSTer

This MiSTer core recreates nine TI handhelds with a TMS0270 controller, TMC0281 or CD2801 speech synthesis and TMS6100 voice memory. The 320 × 224 panel combines a keypad with a vacuum fluorescent display. Speak & Spell and La Dictée Magique show eight characters. [Il Grillo Parlante](https://www.datamath.org/Speech/GrilloParlante.htm) and Speak & Math show nine. Speak & Read drives nine of ten positions.

[Installation and ROMs](docs/insstallation.md) · [Simulation](docs/simulation.md)

## Panels

| Speak & Spell US / UK 1978 | Speak & Spell US 1980 | Speak & Spell Japan 1980 |
| --- | --- | --- |
| ![US and UK](sim/speaknspell-1978-fpga.png) | ![US](sim/speaknspell-fpga.png) | ![Japan](sim/speaknspell-japan-fpga.png) |

| La Dictée Magique | Il Grillo Parlante |
| --- | --- |
| ![French](sim/dictee-magique-fpga.png) | ![Italian](sim/grillo-fpga.png) |

| Speak & Read | Speak & Math 1980 / 1984 |
| --- | --- |
| ![Read](sim/speaknread-fpga.png) | ![Math](sim/speaknmath-fpga.png) |

## Thanks to

- [Rodimus](https://github.com/RodimusFVC/Arcade-Galaxian_MiSTer/blob/99bc1c7af71ccf891047b1eb82f776cedcac728e/rtl/rodimus/tms5110/tms5110.sv) for the TMS5110 Verilog we adapted for the [CD2801 and TMC0281 speech decoder](rtl/rodimus/cd2801.sv).
- [Marcus Comstedt](https://github.com/zeldin/Mega99/blob/82ce2157f62688eb0cd58332b52eba0eeed77538/gateware/tms5200/tms6100_vsm.v) for Mega99’s TMS6100 voice memory.
- [MiSTer-devel](https://github.com/MiSTer-devel/Template_MiSTer), Sorgelig and José Tejada for the core template, [arcade video](sys/arcade_video.v) and [JTFRAME sync adjustment](rtl/jtframe_resync.v).
- [MAME contributors](https://github.com/mamedev/mame/blob/master/src/mame/ti/snspell.cpp) for the hardware models, speech tables and test reference.
