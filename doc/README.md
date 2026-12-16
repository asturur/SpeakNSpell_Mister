# Il Grillo Parlante reference library

See the [installation](../docs/insstallation.md) and [simulation](../docs/simulation.md) guides. Start with the [Italian board](datamath/GrilloParlante.htm), the [controller pinout](datamath/TMC0270.htm) and the [chip notes](CHIPS.md). The notes include ROM checksums, simulation commands and unresolved hardware questions.

The third-party scans and museum pages live locally under `doc/` and are excluded from Git. The source links below also work from a fresh checkout. Page numbers refer to PDF pages, counting the cover as page 1.

## Italian hardware and controls

| Local reference | What to look for | Source |
| --- | --- | --- |
| [Grillo Parlante](datamath/GrilloParlante.htm) | CD2702 controller, CD2801 synthesizer and CD62190 speech memory | [Datamath](https://www.datamath.org/Speech/GrilloParlante.htm) |
| [Board and enclosure photographs](datamath/JPEG_GrilloParlante.htm) | [PCB close-up](datamath/assets/Speech-Images-GrilloParlante_PCB.jpg) and Clementoni branding | [Datamath](https://www.datamath.org/Speech/JPEG_GrilloParlante.htm) |
| [SuperModulo photographs](datamath/JPEG_GrilloParlante_Lib.htm) | Separate Italian expansion cartridge and board | [Datamath](https://www.datamath.org/Speech/JPEG_GrilloParlante_Lib.htm) |
| [European operating instructions](manuals/SpeakSpell_EU.pdf#page=19) | **Italian on pages 19–23**. This earlier multilingual edition uses English key names. See the [Italian key mapping](../docs/insstallation.md#keyboard) for the core. | [TI via Datamath](http://www.datamath.net/Manuals/SpeakSpell_EU.pdf) |
| [European word modules](manuals/WordModules_EU.pdf#page=4) | Italian installation instructions on page 4 and multilingual activity descriptions | [TI via Datamath](http://www.datamath.net/Manuals/WordModules_EU.pdf) |

## Chip manuals and diagrams

| Local reference | Use | Source |
| --- | --- | --- |
| [TMC0270](datamath/TMC0270.htm) | [Pin diagram](datamath/assets/Chips-Images-TMC0270-NDEC.png), [segment lettering](datamath/assets/Chips-Images-Fourteen.jpg), keyboard and speech bus | [Datamath](https://www.datamath.org/Chips/TMC0270.htm) |
| [TMC0270 die photos](datamath/JPEG_TMC0270.htm) | Compare CD2702 and CD2704 | [Datamath](https://www.datamath.org/Chips/JPEG_TMC0270.htm) |
| [TMC0980](datamath/TMC0980.htm) | Parent calculator architecture and nine-bit program words | [Datamath](https://www.datamath.org/Chips/TMC0980.htm) |
| [TMS 1000 series data manual](manuals/TMS1000-1976.pdf) | Earlier CPU family, useful for background on sequencing and memory | [TI via Bitsavers](https://bitsavers.trailing-edge.com/components/ti/TMS1000/TMS_1000_Series_Data_Manual_Dec76.pdf) |
| [TMS 6100 voice memory data manual](manuals/TMS6100.pdf) | Address loading, indirect reads and bit order on pages 2–4. Timing diagrams on pages 6–7. | [TI via TI99](https://www.ti99.com/exelvision/website/telechargement/tms6100-80-data-manual.pdf) |
| [TMS 5100 processor data manual](manuals/TMS5100-data-manual.pdf#page=5) | CTL/PDC commands on pages 5–9 and timing on pages 10–12. Extracted from pages 40–53 of the NASA scan. | [TI via NASA](https://ntrs.nasa.gov/api/citations/19820011964/downloads/19820011964.pdf#page=40) |
| [MOS integrated circuits for voice synthesis](manuals/TMS5100.pdf) | Overview of the speech processor, memory interface and LPC format | [TI via Adafruit](https://cdn-learn.adafruit.com/assets/assets/000/077/131/original/TMS5100_Datasheet.pdf) |
| [Speech chip catalogue](datamath/Speech_IC.htm) | TI part numbers and chip families | [Datamath](https://www.datamath.org/Speech_IC.htm) |

Use the TI manuals for command timing and the [TI patent table checks](CHIPS.md#evidence-for-the-speech-model) for the internal speech parameters.

## Speech silicon

See [Speech tables and RTL checks](CHIPS.md#evidence-for-the-speech-model) for the table comparison and multiplier experiment. The TMC0270 photographs above show the controller. These references cover the speech processor.

| Reference | What it shows |
| --- | --- |
| [TI Fig. 22](dies/US4189779A-fig22.png) from [US 4,189,779, PDF page 53](patents/US4189779A.pdf#page=53) | Labeled metal pattern of an early synthesizer. Locate multiplier 401 on the left, chirp ROM 409 and parameter ROM 202 on the right, and DAC 426 below them. |
| [Top metal](dies/T0280A-0281-metal.jpg) and [metal removed](dies/T0280A-0281-under-metal.jpg) | [Sean Riddle’s TMC0281NL die photographs](https://seanriddledecap.blogspot.com/2017/05/blog-post_25.html), marked T0280A 0281. Useful for comparing the floorplan. This earlier part does not identify the Grillo chip revision. |
| [John McMaster’s collection](https://siliconpr0n.org/archive/doku.php?id=mcmaster%3Astart) and [TMC0280FNL map](https://siliconpr0n.org/map/ti/tmc0280fnl/) | Closest lead for the CD2801 family. MAME cites this decap alongside a digital PROMOUT dump. The archive index lists the chip. Its scan was unavailable for local review. |

## Patents

| Local scan | Relevance | Searchable text |
| --- | --- | --- |
| [US 4,064,554](patents/US4064554A.pdf#page=20) | Original keyboard circuit in Fig. 22. The speech controller replaces it with Fig. 18 of US 4,189,779. | [Google Patents](https://patents.google.com/patent/US4064554A/en) |
| [US 4,073,006](patents/US4073006A.pdf) | Calculator CPU control and branch decoding | [Google Patents](https://patents.google.com/patent/US4073006A/en) |
| [US 4,074,355](patents/US4074355A.pdf#page=7) | Base CPU cited by TI. Fig. 8 shows the clocks, Figs. 18–21 the program counter and page logic, Tables I–II the instruction decoder. | [Google Patents](https://patents.google.com/patent/US4074355A/en) |
| [US 4,189,779](patents/US4189779A.pdf#page=69) | [Speech controller](CHIPS.md#ti-controller-sources) on pages 35–41 and 69–70. Table IX starts on page 75 and predates the Italian firmware. | [Google Patents](https://patents.google.com/patent/US4189779A/en) |
| [GB 2,076,205](patents/GB2076205A.pdf#page=78) | Early parameter and chirp tables on pages 78 and 80 | [Google Patents](https://patents.google.com/patent/GB2076205A/en) |
| [US 4,331,836](patents/US4331836A.pdf#page=73) | Speech synthesizer Table VI on pages 73–74 resolves three differences in the British printing | [Google Patents](https://patents.google.com/patent/US4331836A/en) |
| [US 4,335,277](patents/US4335277A.pdf) | Related speech interface used as a reference by Mega99's TMS5200 implementation | [Google Patents](https://patents.google.com/patent/US4335277A/en) |
| [US 4,403,965](patents/US4403965A.pdf) | Multiplier on page 66, parameter table on page 72 and chirp on page 73 | [Google Patents](https://patents.google.com/patent/US4403965A/en) |

## Other Speak & Spell versions

| Local reference | Source |
| --- | --- |
| [Board revisions and chip combinations](datamath/Speak_Version.htm) | [Datamath](https://www.datamath.org/Story/Speak_Version.htm) |
| [1981 product](datamath/SpeaknSpell_81.htm) and [later Type 3 product](datamath/SpeaknSpell_86.htm) | [1981](https://www.datamath.org/Speech/SpeaknSpell_81.htm) and [1986](https://www.datamath.org/Speech/SpeaknSpell_86.htm) |
| [US activity book](manuals/SpeakSpell_US.pdf) | [TI via Datamath](http://www.datamath.net/Manuals/SpeakSpell_US.pdf) |
| [US parent guide](manuals/SpeaknSpell_US.pdf) | [TI via Datamath](http://www.datamath.net/Manuals/SpeaknSpell_US.pdf) |
| [US word list](manuals/SpeaknSpell_81_US_WL.pdf) | [TI via Datamath](http://www.datamath.net/Manuals/SpeaknSpell_81_US_WL.pdf) |
