"""Check voice memory against TI’s TMS6100 and TMS5100 data manuals."""

import argparse
import random
import re
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Bits 1:0 = M1/M0, 5:2 = ADD, bit 6 requests a serial data sample.
DUMMY, LOAD, BRANCH, READ = 1, 2, 3, 65


def address(value):
    return [LOAD | ((value >> shift) & 15) << 2 for shift in range(0, 20, 4)]


def serial(data):
    # TMS6100 section 2. First bit out is bit zero of the addressed byte.
    return "".join(f"{byte:08b}"[::-1] for byte in data)


def transactions(rom):
    init = [LOAD, DUMMY]
    yield "sequential 16 KiB", init + address(0) + [DUMMY] + [READ] * 131072, serial(rom)
    yield (
        "unpopulated bank",
        address(0x3FFF) + [DUMMY] + [READ] * 24,
        serial(rom[-1:] + b"\xff\xff"),
    )
    yield "unused ADD bits", address(0xC0123) + [DUMMY] + [READ] * 8, serial(rom[0x123:0x124])
    yield from branch_cases(rom)


def extra_transactions():
    # Outside the five-nibble sequence specified in the data manual.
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
    yield "mid-byte branch", address(0x123) + [DUMMY, READ, BRANCH] + [READ] * 15


def branch_cases(rom):
    # TMS5100 data manual p. 3 specifies MSBs first. MAME reads LSB first.
    for after_byte in (False, True):
        for start in (0x0000, 0x0123, 0x1234, 0x3FFE):
            if after_byte and start == 0x3FFE:
                continue
            ops = address(start)
            expected = ""
            pointer = start
            if after_byte:
                ops += [DUMMY] + [READ] * 8
                expected = serial(rom[start : start + 1])
                pointer += 1
            target = int.from_bytes(rom[pointer : pointer + 2], "big") & 0x3FFF
            expected += serial(rom[target : target + 1])
            name = "byte" if after_byte else "load"
            yield f"TI branch after {name} {start:04x}", ops + [BRANCH] + [READ] * 8, expected


def build_mame(tmp, source):
    method = re.search(
        r"^void tms6100_device::handle_command\(u8 cmd\).*?^\}",
        source.read_text(),
        re.MULTILINE | re.DOTALL,
    )
    if not method:
        raise SystemExit(f"Unrecognized MAME handler in {source}")
    (tmp / "mame_handler.inc").write_text(method.group())
    subprocess.run(
        ["c++", "-std=c++17", "-I", tmp, ROOT / "sim/vsm_reference.cpp", "-o", "reference"],
        cwd=tmp,
        check=True,
    )


def compare(tmp, rom, mame):
    (tmp / "voice.hex").write_text(rom.hex("\n"))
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

    cases = list(transactions(rom))
    if mame:
        build_mame(tmp, mame / "src/devices/machine/tms6100.cpp")
        cases.extend((name, ops, None) for name, ops in extra_transactions())
    stream = "".join(f"{op:02x}\n" for _, ops, _ in cases for op in ops)

    def run(command, stream):
        return subprocess.run(
            command, cwd=tmp, input=stream, text=True, stdout=subprocess.PIPE, check=True
        ).stdout

    actual = run(["vvp", "-N", "rtl"], stream).splitlines()[0]
    diagnostic = run(["./reference"], stream) if mame else None
    offset = failures = 0
    for name, ops, expected in cases:
        end = offset + ops.count(READ)
        observed = actual[offset:end]
        if expected is not None:
            if observed != expected:
                print(f"FAIL {name}, expected {len(expected)} bits in TI serial order")
                failures += 1
            else:
                print(f"PASS {name} ({end - offset} bits)")
        if diagnostic is not None:
            differences = sum(a != b for a, b in zip(observed, diagnostic[offset:end]))
            print(f"MAME diagnostic, {name}, {differences} differing bits")
        offset = end
    if len(actual) != offset or (diagnostic is not None and len(diagnostic) != offset):
        raise SystemExit("Unexpected number of samples")
    return failures


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mame", type=Path, help="optional MAME source tree for diagnostics")
    parser.add_argument("--rom", type=Path, help="use CD62190 from a local snspellit.zip")
    args = parser.parse_args()
    if args.rom:
        with zipfile.ZipFile(args.rom) as archive:
            rom = archive.read("cd62190")
        if len(rom) != 16384:
            raise SystemExit("Expected a 16 KiB voice memory")
    else:
        rng = random.Random(6100)
        rom = bytes(rng.randrange(256) for _ in range(16384))
    with tempfile.TemporaryDirectory() as work:
        failures = compare(Path(work), rom, args.mame)
    raise SystemExit(int(failures != 0))
