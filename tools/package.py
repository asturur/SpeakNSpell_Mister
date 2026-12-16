"""Create a firmware-free SpeakNSpell release from a tested RBF."""

import argparse
from pathlib import Path
from xml.etree.ElementTree import ParseError
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

if __package__:
    from .prepare_sd import check_panel, read_launchers
else:
    from prepare_sd import check_panel, read_launchers

ROOT = Path(__file__).resolve().parent.parent


def package(rbf, output):
    if not rbf.is_file() or rbf.suffix.lower() != ".rbf" or not rbf.stat().st_size:
        raise ValueError(f"Expected a compiled .rbf file at {rbf}")
    if output.suffix.lower() != ".zip":
        raise ValueError("Use a .zip output filename.")
    releases = ROOT / "releases"
    launchers = read_launchers(releases)
    # The built-in panel is also supplied for restoring it without a restart.
    grillo = releases / "Grillo.pnl"
    check_panel(grillo)
    assets = {grillo}
    for launcher, panel in launchers.values():
        assets.add(launcher)
        if panel:
            assets.add(panel)
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        archive.write(rbf, "SD/_Other/SpeakNSpell.rbf")
        archive.writestr("ROMs/", b"")
        for file in ("LICENSE", "tools/pack_rom.py", "tools/prepare_sd.py"):
            archive.write(ROOT / file, file)
        archive.write(ROOT / "doc/START-HERE.txt", "START-HERE.txt")
        for file in sorted(assets):
            archive.write(file, "releases/" + file.name)
        command = ZipInfo("Prepare.command")
        command.create_system = 3
        command.external_attr = 0o100755 << 16
        archive.writestr(
            command, '#!/bin/sh\ncd "$(dirname "$0")" || exit 1\npython3 tools/prepare_sd.py\n'
        )
        archive.writestr(
            "Prepare.bat", '@echo off\r\ncd /d "%~dp0"\r\npy -3 tools\\prepare_sd.py\r\npause\r\n'
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rbf", type=Path)
    parser.add_argument(
        "-o", "--output", type=Path, default=ROOT / "output_files/SpeakNSpell-setup.zip"
    )
    args = parser.parse_args()
    try:
        package(args.rbf, args.output)
        print(args.output)
    except (ValueError, OSError, ParseError) as error:
        parser.error(str(error))
