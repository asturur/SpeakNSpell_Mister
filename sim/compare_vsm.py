"""Compare the FPGA serial data pin with MAME's TMS6100 command handler."""

import argparse
import re
import subprocess
import tempfile
import zipfile
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Bits 1:0 = M1/M0, 5:2 = ADD, bit 6 requests a serial data sample.
DUMMY, LOAD, BRANCH, READ = 1, 2, 3, 65


def address(value):
    return [LOAD | ((value >> shift) & 15) << 2 for shift in range(0, 20, 4)]


def transactions():
    # A transfer synchronizes the address counter before the first load.
    yield "sequential 16 KiB", [DUMMY] + address(0) + [DUMMY] + [READ] * 131072
    yield "unpopulated bank", address(0x3FFF) + [DUMMY] + [READ] * 24
    for start in (0x0000, 0x0123, 0x1234, 0x3FFE):
        yield f"branch after load {start:04x}", address(start) + [BRANCH] + [READ] * 8
    for start in (0x000F, 0x00FF, 0x0FFF):
        yield (
            f"partial reload {start:04x}",
            address(start) + [DUMMY, READ, LOAD, DUMMY] + [READ] * 8,
        )
    for nibbles in (2, 3):
        yield (
            f"reload {nibbles} nibbles",
            address(0x3FFF) + [DUMMY, READ] + address(0x0123)[:nibbles] + [DUMMY] + [READ] * 8,
        )
    yield "unused ADD bits", address(0xC0123) + [DUMMY] + [READ] * 8
    yield "mid-byte branch", address(0x123) + [DUMMY, READ, BRANCH] + [READ] * 15
    for start in (0x0000, 0x0123, 0x1234):
        yield (
            f"branch after byte {start:04x}",
            address(start) + [DUMMY] + [READ] * 8 + [BRANCH] + [READ] * 8,
        )


def compare(tmp, source, rom):
    method = re.search(
        r"^void tms6100_device::handle_command\(u8 cmd\).*?^\}",
        source.read_text(),
        re.MULTILINE | re.DOTALL,
    )
    if not method:
        raise SystemExit(f"Unrecognized MAME handler in {source}")
    (tmp / "mame_handler.inc").write_text(method.group())
    (tmp / "voice.hex").write_text(rom.hex("\n"))
    subprocess.run(
        ["c++", "-std=c++17", "-I", tmp, ROOT / "sim/vsm_reference.cpp", "-o", "reference"],
        cwd=tmp,
        check=True,
    )
    subprocess.run(
        [
            "iverilog",
            "-g2012",
            "-s",
            "vsm_compare_tb",
            "-o",
            "rtl",
            ROOT / "rtl/tms6100.sv",
            ROOT / "sim/vsm_compare_tb.sv",
        ],
        cwd=tmp,
        check=True,
    )

    cases = list(transactions())
    stream = "".join(f"{op:02x}\n" for _, ops in cases for op in ops)

    def run(command):
        return subprocess.run(
            command, cwd=tmp, input=stream, text=True, stdout=subprocess.PIPE, check=True
        ).stdout

    reference = run(["./reference"])
    actual = run(["vvp", "-N", "rtl"]).splitlines()[0]
    offset = failures = 0
    for name, ops in cases:
        end = offset + ops.count(READ)
        expected, observed = reference[offset:end], actual[offset:end]
        if expected != observed or len(expected) != end - offset:
            first = next(
                (i for i, (a, b) in enumerate(zip(expected, observed)) if a != b),
                min(len(expected), len(observed)),
            )
            print(f"FAIL {name}, first differing serial bit {first}")
            failures += 1
        else:
            print(f"PASS {name} ({end - offset} bits)")
        offset = end
    if len(actual) != offset or len(reference) != offset:
        raise SystemExit("Unexpected number of samples")
    return failures


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mame", type=Path, default=ROOT.parent / "mame")
    parser.add_argument("--rom", type=Path, default=Path.home() / ".mame/roms-local/snspellit.zip")
    args = parser.parse_args()
    with zipfile.ZipFile(args.rom) as archive:
        rom = archive.read("cd62190")
    if len(rom) != 16384 or zlib.crc32(rom) != 0x63832002:
        raise SystemExit("Expected the Italian CD62190")
    with tempfile.TemporaryDirectory() as work:
        failures = compare(Path(work), args.mame / "src/devices/machine/tms6100.cpp", rom)
    raise SystemExit(int(failures != 0))
