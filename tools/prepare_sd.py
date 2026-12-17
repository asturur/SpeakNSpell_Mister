"""Prepare MiSTer SD card files from local MAME sets."""

import argparse
import re
import shutil
import tarfile
from pathlib import Path
from xml.etree import ElementTree
from zipfile import BadZipFile
from zlib import crc32

if __package__:
    from .pack_rom import MODELS, MissingChip, build
else:
    from pack_rom import MODELS, MissingChip, build

ROOT = Path(__file__).resolve().parent.parent

# Values must match the Machine option in the MiSTer OSD.
MACHINES = {
    "snspellit": "Grillo",
    "snspellfr": "Dictee Magique",
    "snspell": "Speak n Spell",
    "snspellp": "Speak n Spell",
    "snspellua": "Speak n Spell",
    "snspellub": "Spell US 1981",
    "snspelluk": "Speak n Spell",
    "snspelluka": "Spell UK 1981",
    "snspelljp": "Speak n Spell",
    "snspellsp": "Speak n Spell ES",
    "snread": "Speak n Read",
    "snmath": "Speak n Math",
    "snmatha": "Speak n Math",
    "snmathp": "Speak n Math",
}


def check_panel(path):
    data = path.read_bytes()
    if (
        len(data) != 71880
        or data[:4] != b"SNP1"
        or crc32(data[:-4]) != int.from_bytes(data[-4:], "little")
        or max(data[196:-4]) >= 128
    ):
        raise ValueError(f"Invalid panel {path}")


def read_launchers(directory):
    expected = {spec.filename: MACHINES[model] for model, spec in MODELS.items()}
    launchers = {}
    for path in sorted(directory.glob("*.mgl")):
        root = ElementTree.parse(path)
        files = root.findall("file")
        slots = [file.get("index") for file in files]
        if root.findtext("rbf") != "_Other/SpeakNSpell" or slots != ["1", "3"]:
            raise ValueError(f"Invalid core or file slots in {path}")
        name = files[0].get("path")
        if name not in expected or name in launchers:
            raise ValueError(f"Unknown or duplicate firmware in {path}")
        filename = files[1].get("path", "")
        if not re.fullmatch(r"[A-Za-z0-9_-]+[.]pnl", filename):
            raise ValueError(f"Invalid panel name in {path}")
        options = root.findall("option[@name='Machine']")
        if len(options) != 1 or options[0].get("value") != expected[name]:
            raise ValueError(f"Expected Machine {expected[name]} in {path}")
        panel = directory.parent / "panels" / filename
        check_panel(panel)
        launchers[name] = path, panel
    missing = expected.keys() - launchers.keys()
    if missing:
        raise ValueError(f"Missing launcher for {min(missing)}")
    return launchers


def prepare(rompath, sd):
    launchers = read_launchers(ROOT / "releases")
    other = sd / "_Other"
    games = sd / "games/SpeakNSpell"
    if not (other / "SpeakNSpell.rbf").is_file():
        raise ValueError(f"Place SpeakNSpell.rbf in {other} before preparing the SD card.")
    games.mkdir(parents=True, exist_ok=True)
    count = 0
    for model, spec in MODELS.items():
        name = spec.filename
        try:
            image = build(rompath, model)
        except MissingChip as error:
            # A merged parent can provide any subset of the clones.
            if any((rompath / (model + suffix)).exists() for suffix in ("", ".zip", ".7z")):
                print(f"Skipped {model}: {error}")
            continue
        except (BadZipFile, tarfile.TarError, ValueError) as error:
            print(f"Skipped {model}: {error}")
            continue
        launcher, panel = launchers[name]
        shutil.copyfile(panel, games / panel.name)
        (games / name).write_bytes(image)
        shutil.copyfile(launcher, other / launcher.name)
        print(f"{launcher.stem}  {name}  CRC32 {crc32(image):08x}")
        count += 1
    if not count:
        raise ValueError(f"No complete ROM sets in {rompath}. See START-HERE.txt for parent sets.")
    print(f"Prepared {count} launcher(s). Merge the contents of {sd} into your MiSTer SD root.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rompath", type=Path, default=ROOT / "ROMs")
    parser.add_argument("--sd", type=Path, default=ROOT / "SD")
    args = parser.parse_args()
    try:
        prepare(args.rompath, args.sd)
    except (ValueError, OSError, ElementTree.ParseError) as error:
        parser.error(str(error))
