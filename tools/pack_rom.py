"""Build a MiSTer image from a local MAME Speak & Spell set."""

import argparse
import subprocess
import tarfile
from pathlib import Path
from typing import NamedTuple
from zipfile import BadZipFile, ZipFile
from zlib import crc32

ROMPATH = Path.home() / ".mame/roms-local"
OUTPUT_DIR = Path(__file__).resolve().parents[1] / "roms"
INSTRUCTION_PLA = 0x42DB9A38
BANK_SIZE = 16384


class MissingChip(ValueError):
    """The set and its parent do not contain all required chips."""


class Model(NamedTuple):
    filename: str
    image_crc: int
    program: int
    micro: int
    output: int
    speech: tuple


# CRC32 values identify chips independently of the archive's file names.
# fmt: off
MODELS = {
    "snread":     Model("SpeakNRead.bin",        0x78D40330, 0xC235636E, 0x504B96BB, 0xBF859848, (0xCBB0E2B1, 0x3D519504)),
    "snmath":     Model("SpeakNMath.bin",        0xF1A94C7C, 0x7E06C7C5, 0x504B96BB, 0x5A2EB949, (0x4ED2E920, 0x571D5B5A)),
    "snmatha":    Model("SpeakNMath1984.bin",    0x85B360A4, 0x35937360, 0x504B96BB, 0x1ABAD753, (0xF048DC81, 0x11989074)),
    "snmathp":    Model("SpeakNMathPatent.bin",  0x6888D9C5, 0x011F0C2D, 0x504B96BB, 0x5A2EB949, (0x4ED2E920, 0x571D5B5A)),
    "snspellfr":  Model("DicteeMagique.bin",     0x78F1E05B, 0x895D6A4E, 0x504B96BB, 0x2478C595, (0x181A239E,)),
    "snspellit":  Model("Grillo.bin",            0x5814E52F, 0x895D6A4E, 0x504B96BB, 0x2478C595, (0x63832002,)),
    "snspellp":   Model("SpeakNSpellPatent.bin", 0x1D076C88, 0xD3F5A37D, 0x86737AC1, 0x9EBE12AB, (0xBEEA3373, 0xD51F0587)),
    "snspellsp":  Model("SpeakNSpellES.bin",     0xBB404962, 0x5230612A, 0x86737AC1, 0xF26980BD, (0xF293AC2F, 0x16B68766)),
    "snspellua":  Model("SpeakNSpell1978.bin",   0xEDB15132, 0xC2A7B747, 0x86737AC1, 0x9EBE12AB, (0xBEEA3373, 0xD51F0587)),
    "snspellub":  Model("SpeakNSpell1981.bin",   0x1CA33CDA, 0xF83B5D2D, 0x86737AC1, 0x2478C595, (0x2ADDA742,)),
    "snspelluk":  Model("SpeakNSpellUK.bin",     0xB7FF4E95, 0xC2A7B747, 0x86737AC1, 0x9EBE12AB, (0x0FAE755C, 0xE2A270EB)),
    "snspelluka": Model("SpeakNSpellUK1981.bin", 0x4B4A087C, 0xF83B5D2D, 0x86737AC1, 0x2478C595, (0x6E1063D4,)),
    "snspelljp":  Model("SpeakNSpellJP.bin",     0xB60F056B, 0xF83B5D2D, 0x86737AC1, 0x2478C595, (0xAC010CCE, 0xB6F4BBA4)),
    "snspell":    Model("SpeakNSpell.bin",       0xED8A4B1B, 0xF83B5D2D, 0x86737AC1, 0x2478C595, (0x2D03B292, 0xA6D56883)),
}
# fmt: on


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


def read_7z(path):
    """Stream small members through bsdtar without extracting to disk."""
    command = ["bsdtar", "-cf", "-", "--format", "pax", "@" + str(path)]
    try:
        process = subprocess.Popen(command, stdout=subprocess.PIPE)
    except FileNotFoundError:
        raise ValueError("Install bsdtar to read 7z sets or use a ZIP or directory.") from None
    with process:
        with tarfile.open(fileobj=process.stdout, mode="r|") as archive:
            for entry in archive:
                if entry.isfile() and entry.size <= BANK_SIZE:
                    yield archive.extractfile(entry).read()
        # Drain the padding before waiting for bsdtar.
        while process.stdout.read(65536):
            pass
        if process.wait():
            raise ValueError(f"Cannot read {path}")


def build(directory, model="snspellit"):
    spec = MODELS[model]
    required = {spec.program, spec.micro, spec.output, INSTRUCTION_PLA, *spec.speech}
    parent = next(name for name in ("snmath", "snread", "snspell") if model.startswith(name))
    parts = {}
    for name in dict.fromkeys((model, parent)):
        for chip in (directory / name).rglob("*"):
            if chip.is_file() and chip.stat().st_size <= BANK_SIZE:
                data = chip.read_bytes()
                checksum = crc32(data)
                if checksum in required:
                    parts[checksum] = data
        path = directory / (name + ".zip")
        if path.exists() and not required.issubset(parts):
            with ZipFile(path) as archive:
                for entry in archive.infolist():
                    if entry.CRC in required and entry.file_size <= BANK_SIZE:
                        parts[entry.CRC] = archive.read(entry)
        path = directory / (name + ".7z")
        if path.exists() and not required.issubset(parts):
            for data in read_7z(path):
                checksum = crc32(data)
                if checksum in required:
                    parts[checksum] = data
        if required.issubset(parts):
            break

    missing = required.difference(parts)
    if missing:
        raise MissingChip(
            f"Missing CRC {min(missing):08x} in {directory}. Check {model} and its parent {parent}."
        )

    image = b"".join(
        (
            parts[spec.speech[0]],  # 0000 first VSM
            parts[spec.program],  # 4000 program, big-endian
            expand(parts[INSTRUCTION_PLA], 9, 4),  # 5000 instruction PLA
            expand(parts[spec.micro], 6, 4, micro=True),  # 5800 microinstruction PLA
            expand(parts[spec.output], 6, 2),  # 5900 output PLA
            # The 1984 Math CD2614 repeats four times in the second bank.
            *(parts[crc] * (4 if model == "snmatha" else 1) for crc in spec.speech[1:]),
        )
    )
    expected_size = 0x5980 + BANK_SIZE * (len(spec.speech) - 1)
    if len(image) != expected_size or crc32(image) != spec.image_crc:
        raise ValueError(f"Invalid {model} image ({len(image)} bytes, CRC32 {crc32(image):08x})")
    return image


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rompath", type=Path, default=ROMPATH)
    parser.add_argument("--model", choices=MODELS, default="snspellit")
    parser.add_argument("-o", "--output", type=Path)
    args = parser.parse_args()
    try:
        image = build(args.rompath, args.model)
    except (ValueError, OSError, BadZipFile, tarfile.TarError) as error:
        parser.error(str(error))
    args.output = args.output or OUTPUT_DIR / MODELS[args.model].filename
    args.output.parent.mkdir(exist_ok=True, parents=True)
    args.output.write_bytes(image)
    print(f"{args.output} ({len(image)} bytes, CRC32 {crc32(image):08x})")
