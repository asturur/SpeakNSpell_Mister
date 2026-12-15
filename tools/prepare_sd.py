#!/usr/bin/env python3
"""Prepare MiSTer files from the user's local MAME sets in an unpacked release."""
import argparse
import shutil
import subprocess
from pathlib import Path
from xml.etree import ElementTree
from zipfile import BadZipFile
from zlib import crc32

from pack_rom import MODELS, build

ROOT = Path(__file__).resolve().parent.parent


def prepare(rompath, sd):
    launchers = {}
    for path in (ROOT / "releases").glob("*.mgl"):
        files = {f.get("index"): f.get("path") for f in ElementTree.parse(path).findall("file")}
        launchers[files["1"]] = path, files.get("3")

    other = sd / "_Other"
    games = sd / "games/SpeakNSpell"
    if not (other / "SpeakNSpell.rbf").is_file():
        raise SystemExit(f"Missing core in {other}. Extract the whole release ZIP first.")
    games.mkdir(parents=True, exist_ok=True)
    count = 0
    for model, parts in MODELS.items():
        name = parts[0]
        try:
            image = build(rompath, model)
        except (SystemExit, BadZipFile, subprocess.CalledProcessError) as error:
            # A merged parent can provide any subset of the clones.
            if any((rompath / (model + suffix)).exists() for suffix in ("", ".zip", ".7z")):
                print(f"Skipped {model}: {error}")
            continue
        launcher, panel = launchers[name]
        if panel:
            shutil.copyfile(launcher.parent / panel, games / panel)
        (games / name).write_bytes(image)
        shutil.copyfile(launcher, other / launcher.name)
        print(f"{launcher.stem}  {name}  CRC32 {crc32(image):08x}")
        count += 1
    if not count:
        raise SystemExit(f"No complete ROM sets in {rompath}. See START-HERE.txt for parent sets.")
    print(f"Prepared {count} launcher(s). Merge the contents of {sd} into your MiSTer SD root.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rompath", type=Path, default=ROOT / "ROMs")
    parser.add_argument("--sd", type=Path, default=ROOT / "SD")
    args = parser.parse_args()
    prepare(args.rompath, args.sd)
