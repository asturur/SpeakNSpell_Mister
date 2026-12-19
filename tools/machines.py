"""Stable SN2 panel IDs, MAME sets, artwork and MiSTer picker names."""

from pathlib import Path

PANELS = Path(__file__).resolve().parents[1] / "panels"
# ID, artwork, filename. The extension selects one file list in SpeakNSpell.sv.
MACHINES = {
    "snspellit":   ( 1, "Grillo",         "Il Grillo Parlante (1983).pnl"),
    "snspellfr":   ( 2, "DicteeMagique",  "La Dictee Magique (1981).pnl"),
    "snspell":     ( 3, "Speak1980",      "Speak & Spell (US 1980).p80"),
    "snspelljp":   ( 4, "SpeakJapan",     "Speak & Spell (Japan 1980).p80"),
    "snspellua":   ( 5, "Speak1978",      "Speak & Spell (US 1978).p78"),
    "snspelluk":   ( 6, "Speak1978",      "Speak & Spell (UK 1978).p78"),
    "snspellub":   ( 7, "Speak1980",      "Speak & Spell (US 1981).p80"),
    "snspelluka":  ( 8, "Speak1980",      "Speak & Spell (UK 1981).p80"),
    "snspellsp":   ( 9, "SpeakSpain",     "Speak & Spell (Spanish).pro"),
    "snspellp":    (10, "Speak1978",      "Speak & Spell (US Patent).pro"),
    "snread":      (11, "SpeakNRead",     "Speak & Read (1980).rdr"),
    "snmath":      (12, "SpeakNMath",     "Speak & Math (1980).mth"),
    "snmatha":     (13, "SpeakNMath",     "Speak & Math (1984).mth"),
    "snmathp":     (14, "SpeakNMath",     "Speak & Math (US Patent).mth"),
}


def panel_path(model):
    return PANELS / MACHINES[model][2]
