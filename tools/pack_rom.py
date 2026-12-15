#!/usr/bin/env python3
"""Build a MiSTer image from a local split or non-merged snspellit set."""
import argparse
from pathlib import Path
from zipfile import ZipFile
from zlib import crc32

ROMPATH = Path.home() / ".mame/roms-local"
OUTPUT = Path(__file__).resolve().parents[1] / "roms/Grillo.bin"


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


def build(directory):
    parts = {}
    for name in ("snspellit.zip", "snspell.zip"):
        path = directory / name
        if path.exists():
            with ZipFile(path) as archive:
                for entry in archive.infolist():
                    if entry.file_size <= 16384:
                        parts[entry.CRC] = archive.read(entry)

    def part(checksum):
        if checksum not in parts:
            raise SystemExit(f"Missing CRC {checksum:08x} in {directory}. Check snspellit.zip and snspell.zip.")
        return parts[checksum]

    return b"".join((
        part(0x63832002),                      # 0000 CD62190
        part(0x895D6A4E),                      # 4000 program, big-endian
        expand(part(0x42DB9A38), 9, 4),        # 5000 instruction PLA
        expand(part(0x504B96BB), 6, 4, True),  # 5800 microinstruction PLA
        expand(part(0x2478C595), 6, 2),        # 5900 output PLA
    ))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rompath", type=Path, default=ROMPATH)
    parser.add_argument("-o", "--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    image = build(args.rompath)
    args.output.parent.mkdir(exist_ok=True, parents=True)
    args.output.write_bytes(image)
    print(f"{args.output} ({len(image)} bytes, CRC32 {crc32(image):08x})")
