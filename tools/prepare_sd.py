"""Prepare MiSTer machine presets from local MAME sets."""

import argparse
import shutil
import tarfile
from pathlib import Path
from zipfile import BadZipFile

if __package__:
    from .pack_rom import MODELS, ROOT, MissingChip, build
else:
    from pack_rom import MODELS, ROOT, MissingChip, build


def prepare(rompath, sd, default=None):
    games = sd / "games/SpeakNSpell"
    games.mkdir(parents=True, exist_ok=True)
    presets = {}
    for model, spec in MODELS.items():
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
        presets[model] = games / spec.filename
        presets[model].write_bytes(image)
        print(f"{model}  {spec.filename}")
    if not presets:
        raise ValueError(f"No complete ROM sets in {rompath}. See START-HERE.txt for parent sets.")
    if default and default not in presets:
        raise ValueError(f"No complete ROM set for the requested default {default}.")

    boot = games / "boot.rom"
    if default or not boot.exists():
        if not default:
            default = next(m for m in ("snspellit", "snspell", *presets) if m in presets)
        shutil.copyfile(presets[default], boot)
        print(f"Startup machine: {presets[default].stem}")
    else:
        print("Keeping existing boot.rom. Use --default MODEL to replace it.")
    print(f"Prepared {len(presets)} preset(s) in {games}.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rompath", type=Path, default=ROOT / "ROMs")
    parser.add_argument("--sd", type=Path, default=ROOT / "SD")
    parser.add_argument("--default", choices=MODELS, help="set the startup machine in boot.rom")
    args = parser.parse_args()
    try:
        prepare(args.rompath, args.sd, args.default)
    except (ValueError, OSError) as error:
        parser.error(str(error))
