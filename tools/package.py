#!/usr/bin/env python3
"""Create a firmware-free SpeakNSpell release from a tested RBF."""
import argparse
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent.parent


def package(rbf, output):
    if not rbf.is_file() or rbf.suffix.lower() != ".rbf" or not rbf.stat().st_size:
        raise SystemExit(f"Expected a compiled .rbf file at {rbf}")
    if output.suffix.lower() != ".zip":
        raise SystemExit("Use a .zip output filename.")
    output.parent.mkdir(parents=True, exist_ok=True)
    # Explicit file types only. Never include a populated SD folder or ROM directory.
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        archive.write(rbf, "SD/_Other/SpeakNSpell.rbf")
        archive.writestr("ROMs/", b"")
        for file in ("LICENSE", "tools/pack_rom.py", "tools/prepare_sd.py"):
            archive.write(ROOT / file, file)
        archive.write(ROOT / "doc/START-HERE.txt", "START-HERE.txt")
        for file in sorted((ROOT / "releases").iterdir()):
            if file.suffix in (".mgl", ".pnl") and file.is_file():
                archive.write(file, "releases/" + file.name)
        command = ZipInfo("Prepare.command")
        command.create_system = 3
        command.external_attr = 0o100755 << 16
        archive.writestr(command, '#!/bin/sh\ncd "$(dirname "$0")" || exit 1\npython3 tools/prepare_sd.py\n')
        archive.writestr("Prepare.bat", '@echo off\r\ncd /d "%~dp0"\r\npy -3 tools\\prepare_sd.py\r\npause\r\n')
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rbf", type=Path)
    parser.add_argument("-o", "--output", type=Path, default=ROOT / "output_files/SpeakNSpell-setup.zip")
    args = parser.parse_args()
    package(args.rbf, args.output)
