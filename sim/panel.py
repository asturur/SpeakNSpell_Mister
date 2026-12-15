"""Refresh the standalone panel from the Icarus simulation of the board."""
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PANEL = ROOT / "sim/panel.html"
NAMES = list("ABCDEFGHIJKLMNOPQRSTUVWXYZ'") + [
    "MODULI", "CANCELLA", "CONTROLLO", "STOP", "VIA", "RITORNO",
    "REPLICA", "AIUTO", "INDOVINA", "CODICE", "ALFABETO", "RIPETI", "SCRIVI"
]
SCANCODES = ("1c 32 21 23 24 2b 34 33 43 3b 42 4b 3a 31 44 4d 15 2d 1b 2c "
             "3c 2a 1d 22 35 1a 52 45 66 5a 06 16 1e 26 25 2e 36 3d 3e 46").split()


def capture():
    sources = [line.split()[3] for line in (ROOT / 'files.qip').read_text().splitlines()
               if 'VERILOG_FILE rtl/' in line]
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / 'capture'
        subprocess.run(['iverilog', '-g2012', '-s', 'panel_tb', '-o', binary,
                        *sources, 'sim/panel_tb.sv'], cwd=ROOT, check=True)
        output = subprocess.run(['vvp', binary], input='\n'.join(SCANCODES)+'\n',
                                capture_output=True, text=True, check=True)
    words = re.findall(r'^VFD ([a-f0-9]{36})$', output.stdout, re.M)
    if len(words) != 1 + len(NAMES):
        raise SystemExit('Missing or undefined grid values\n' + output.stdout + output.stderr)
    return dict(zip(['RESET'] + NAMES, words))


if __name__ == '__main__':
    original = PANEL.read_text()
    table = json.dumps(capture(), indent=2)
    result, count = re.subn(r'const patterns = \{.*?\n\};', 'const patterns = '+table+';',
                            original, flags=re.S)
    if count != 1:
        raise SystemExit('Missing panel table')
    if '--check' in sys.argv and original != result:
        raise SystemExit('Rebuild with python3 sim/panel.py')
    if original != result:
        PANEL.write_text(result)
    print('PASS panel reset and 40 key captures')
