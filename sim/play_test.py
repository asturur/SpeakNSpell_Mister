"""Headless end-to-end check of the panel bridge with the local Italian ROMs."""
import argparse
import os
import subprocess
import tempfile
import wave
from pathlib import Path

from play import HERE, KEYS

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--mame', type=Path, default=HERE.parents[1] / 'mame/mame288')
parser.add_argument('--rompath', type=Path, default=Path.home() / '.mame/roms-local')
args = parser.parse_args()
sequence = {75:'ALFABETO', 150:'A', 215:'B', 270:'STOP', 312:'SCRIVI',
            420:'INDOVINA', 555:'A', 665:'STOP', 740:'SCRIVI',
            830:'VIA', 1040:'B', 1130:'CONTROLLO'}
# Emulated frames make the probe repeatable even when running unthrottled.
schedule = ','.join(f'[{frame}]={KEYS[key]}' for frame, key in sequence.items())
driver = '''
local sequence = {SCHEDULE}
local tick = 0
test_subscription = emu.add_machine_frame_notifier(function()
    tick = tick + 1
    if sequence[tick] then
        print("PRESS " .. tick)
        local file = assert(io.open("keys", "a"))
        file:write(sequence[tick], "\\n")
        file:close()
    end
end)
'''.replace('SCHEDULE', schedule)

with tempfile.TemporaryDirectory() as temp:
    work = Path(temp)
    (work / 'keys').touch()
    (work / 'test.lua').write_text(driver + (HERE / 'play.lua').read_text())
    output = subprocess.check_output([
        args.mame.resolve(), 'snspellit', '-noreadconfig', '-rompath', args.rompath.resolve(),
        '-video', 'none', '-sound', 'none', '-wavwrite', 'test.wav', '-nothrottle',
        '-seconds_to_run', '22', '-keyboardprovider', 'none', '-skip_gameinfo',
        '-autoboot_delay', '0', '-autoboot_script', 'test.lua'
    ], cwd=work, text=True, timeout=30, env=dict(os.environ, SDL_VIDEODRIVER='dummy'))
    displays = {0: []}
    for line in output.splitlines():
        if line.startswith('PRESS '):
            current = int(line.split()[1])
            displays[current] = []
        elif line.startswith('VFD '):
            displays[next(reversed(displays))].append(line[4:])
    prompt = '00ed003920f3030914300309000000f70000'
    assert displays[0][-1] == prompt, 'Startup prompt'
    assert '00f7038f0008' in displays[215][-1], 'Alfabeto A B'
    assert displays[270][-1] == '0'*36 and displays[312][-1] == prompt, 'Stop / Scrivi'
    assert displays[420][-1].startswith('0008'*3), 'Indovina'
    assert displays[830][-1] == '0008'+'0'*32, 'Via'
    assert displays[1040][-1].startswith('038f0008'), 'Dictation input'
    assert displays[1130], 'Controllo'
    with wave.open(str(work / 'test.wav')) as audio:
        audio.setpos(audio.getframerate()*14)
        samples = audio.readframes(audio.getframerate()*2)
        assert len(set(samples)) > 16, 'No speech during dictation'
    print('PASS Italian boot, Alfabeto, power, Indovina, Via, Controllo and audio')
