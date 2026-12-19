"""Create a firmware-free SpeakNSpell release from a tested RBF."""

import argparse
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile
from zlib import crc32

if __package__:
    from .machines import MACHINES, panel_path
else:
    from machines import MACHINES, panel_path

ROOT = Path(__file__).resolve().parent.parent


def check_panel(path, expected_id=None):
    data = path.read_bytes()
    if (
        len(data) != 71880
        or data[:3] != b"SN2"
        or not 1 <= data[3] <= 14
        or (expected_id is not None and data[3] != expected_id)
        or crc32(data[:-4]) != int.from_bytes(data[-4:], "little")
        or max(data[196:-4]) >= 128
    ):
        raise ValueError(f"Invalid panel {path}")


def package(rbf, output):
    if not rbf.is_file() or rbf.suffix.lower() != ".rbf" or not rbf.stat().st_size:
        raise ValueError(f"Expected a compiled .rbf file at {rbf}")
    if output.suffix.lower() != ".zip":
        raise ValueError("Use a .zip output filename.")
    panels = []
    for model, (set_id, _, _) in MACHINES.items():
        panel = panel_path(model)
        check_panel(panel, set_id)
        panels.append(panel)
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        archive.write(rbf, "SD/_Other/SpeakNSpell.rbf")
        archive.writestr("SD/games/SpeakNSpell/roms/", b"")
        for panel in panels:
            archive.write(panel, f"SD/games/SpeakNSpell/{panel.name}")
        archive.write(ROOT / "LICENSE", "LICENSE")
        for notice in sorted((ROOT / "LICENSES").glob("*.txt")):
            archive.write(notice, notice.relative_to(ROOT))
        archive.write(ROOT / "doc/START-HERE.txt", "START-HERE.txt")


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
    except (ValueError, OSError) as error:
        parser.error(str(error))
