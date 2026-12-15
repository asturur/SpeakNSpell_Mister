#!/usr/bin/env python3
"""Build a MiSTer image from a local MAME Speak & Spell set."""
import argparse
from pathlib import Path
from zipfile import ZipFile
from zlib import crc32

ROMPATH = Path.home() / ".mame/roms-local"
OUTPUT_DIR = Path(__file__).resolve().parents[1] / "roms"
# MAME set -> filename, program, micro PLA, output PLA, speech ROMs (CRC32).
MODELS = {
    "snspellit": ("Grillo.bin", 0x895D6A4E, 0x504B96BB, 0x2478C595, (0x63832002,)),
    "snspellua": ("SpeakNSpell1978.bin", 0xC2A7B747, 0x86737AC1, 0x9EBE12AB, (0xBEEA3373, 0xD51F0587)),
    "snspelluk": ("SpeakNSpellUK.bin", 0xC2A7B747, 0x86737AC1, 0x9EBE12AB, (0x0FAE755C, 0xE2A270EB)),
    "snspell": ("SpeakNSpell.bin", 0xF83B5D2D, 0x86737AC1, 0x2478C595, (0x2D03B292, 0xA6D56883)),
}


def expand(pla, width, stride, micro=False):
    """Expand these positive-polarity Berkeley PLAs, first column is bit 0."""
    table = [0] * (1 << width)
    for line in pla.decode("ascii").splitlines():
        line = line.partition("#")[0].strip()
        if not line or line.startswith("."):
            continue
        pattern, value = line.split()
        # Microcode address lines are reversed on the TMS0980 family.
        if not micro:
            pattern = pattern[::-1]
        mask = int("".join("0" if c == "-" else "1" for c in pattern), 2)
        match = int(pattern.replace("-", "0"), 2)
        bits = int(value[::-1].replace("~", "0"), 2)
        for i in range(len(table)):
            if (i & mask) == match:
                table[i] |= bits
    invert = 0x43FC3 if micro else 0
    return b"".join((word ^ invert).to_bytes(stride, "little") for word in table)


def build(directory, model="snspellit"):
    _, program, micro, output, speech = MODELS[model]
    parts = {}
    for name in sorted({model, "snspell"}):
        # A merged set may keep shared chips under another clone's name.
        for chip in (directory / name).rglob("*"):
            if chip.is_file() and chip.stat().st_size <= 16384:
                data = chip.read_bytes()
                parts[crc32(data)] = data
        path = directory / (name + ".zip")
        if path.exists():
            with ZipFile(path) as archive:
                for entry in archive.infolist():
                    if entry.file_size <= 16384:
                        parts[entry.CRC] = archive.read(entry)

    def part(checksum):
        if checksum not in parts:
            raise SystemExit(f"Missing CRC {checksum:08x} in {directory}. Check the {model} set and its snspell parent.")
        return parts[checksum]

    return b"".join((
        part(speech[0]),                       # 0000 first VSM
        part(program),                         # 4000 program, big-endian
        expand(part(0x42DB9A38), 9, 4),        # 5000 instruction PLA
        expand(part(micro), 6, 4, True),       # 5800 microinstruction PLA
        expand(part(output), 6, 2),            # 5900 output PLA
        *(part(crc) for crc in speech[1:]),    # 5980 additional VSM
    ))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rompath", type=Path, default=ROMPATH)
    parser.add_argument("--model", choices=MODELS, default="snspellit")
    parser.add_argument("-o", "--output", type=Path)
    args = parser.parse_args()
    image = build(args.rompath, args.model)
    args.output = args.output or OUTPUT_DIR / MODELS[args.model][0]
    args.output.parent.mkdir(exist_ok=True, parents=True)
    args.output.write_bytes(image)
    print(f"{args.output} ({len(image)} bytes, CRC32 {crc32(image):08x})")
