"""Reproduce MiSTer Main's f1 transfers for the simulation testbench."""

import re
from contextlib import ExitStack
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PANELS = ROOT / "panels"


def addons(slot=1):
    top = (ROOT / "SpeakNSpell.sv").read_text().split("localparam CONF_STR = {")[1]
    config = "".join(re.findall(r'"([^"]*)"', top.split("};")[0]))
    entry = config.split(f";F{slot},PNL,")[0].split(";")[-1]
    assert entry.startswith("f1,") and len(entry) < 1024
    return entry.split(",")[1:]


def transfers(directory, model, work, merged=False):
    """Write one temporary file per transfer, preserving skipped slot numbers."""
    slot = (3 if model.startswith("snspell") else 4) if merged else 1
    (work / "slot").write_text(str(slot))
    (work / "part0").write_bytes((PANELS / f"{model}.pnl").read_bytes())
    with ExitStack() as stack:
        archives = {}
        for index, suffix in enumerate(addons(slot), 1):
            path = suffix[1:] if suffix.startswith("!") else f"{model}.{suffix}"
            name, member = path.split("/", 1)
            if name not in archives:
                if not (directory / name).is_file():
                    continue
                archives[name] = stack.enter_context(ZipFile(directory / name))
            archive = archives[name]
            if member in archive.namelist():
                (work / f"part{index}").write_bytes(archive.read(member))
