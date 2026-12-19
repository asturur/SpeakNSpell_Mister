"""Reproduce MiSTer Main's panel and ZIP transfers for the testbench."""

import re
import sys
from contextlib import ExitStack
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
if not __package__:
    sys.path.insert(0, str(ROOT))

from tools.machines import MACHINES, panel_path


def pickers():
    top = (ROOT / "SpeakNSpell.sv").read_text().split("localparam CONF_STR = {")[1]
    config = "".join(re.findall(r'"([^"]*)"', top.split("};")[0]))
    assert len(config) + 8 < 10240
    entries = config.split(";")
    assert entries.count("P1,Load machine") == 1
    result = {}
    for i, entry in enumerate(entries):
        if not entry.startswith("P1F"):
            continue
        slot, ext, label = entry[3:].split(",")
        addon = entries[i - 1].removeprefix("P1")
        assert addon.startswith("f1,") and len(addon) < 1024
        paths = addon.split(",")[1:]
        assert all(path.startswith("!roms/") for path in paths)
        assert len(paths) <= 31 and len(ext) == 3 and ext.lower() not in result
        result[ext.lower()] = int(slot), label, paths
    return result


def transfers(directory, model, work):
    """Use directory as the SD roms/ folder. Missing files keep their indices."""
    panel = panel_path(model)
    slot, _, paths = pickers()[panel.suffix[1:]]
    (work / "slot").write_text(str(slot))
    (work / "part0").write_bytes(panel.read_bytes())
    with ExitStack() as stack:
        archives = {}
        for index, path in enumerate(paths, 1):
            name, member = path.removeprefix("!roms/").split("/", 1)
            if name not in archives:
                if not (directory / name).is_file():
                    continue
                archives[name] = stack.enter_context(ZipFile(directory / name))
            archive = archives[name]
            if member in archive.namelist():
                (work / f"part{index}").write_bytes(archive.read(member))
