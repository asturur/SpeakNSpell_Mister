"""Local panel for the original Italian firmware, running in MAME."""
import argparse
import errno
import os
import re
import subprocess
import tempfile
import threading
import webbrowser
from http.client import HTTPConnection
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
PORT = 8767
HOST = f'127.0.0.1:{PORT}'
ORIGIN = f'http://{HOST}'
KEYS = {letter: i for i, letter in enumerate("ABCDEFGHIJKLMNOPQRSTUVWXYZ'")}
KEYS.update(MODULI=27, CANCELLA=28, CONTROLLO=29, STOP=35, VIA=36,
            RITORNO=37, REPLICA=38, AIUTO=39, INDOVINA=40, CODICE=41,
            ALFABETO=42, RIPETI=43, SCRIVI=44)


class Machine:
    """One MAME process shared by all open panel tabs."""
    def __init__(self, work, options):
        self.work = work
        self.options = options
        self.changed = threading.Condition()
        self.process = None
        self.clients = 0
        self.display = 'starting'

    def start(self):
        self.stop()
        self.display = 'starting'
        (self.work / 'keys').write_bytes(b'')
        command = [
            self.options.mame, 'snspellit', '-noreadconfig',
            '-rompath', self.options.rompath, '-video', 'none',
            '-keyboardprovider', 'none', '-throttle', '-skip_gameinfo',
            '-autoboot_delay', '0', '-autoboot_script', HERE / 'play.lua',
        ]
        if self.options.silent:
            command += ['-sound', 'none']
        self.process = subprocess.Popen(
            command, cwd=self.work, env=dict(os.environ, SDL_VIDEODRIVER='dummy'),
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        threading.Thread(target=self.monitor, args=(self.process,), daemon=True).start()
        self.changed.notify_all()

    def monitor(self, process):
        with process.stdout:
            for line in process.stdout:
                if not re.fullmatch(r'VFD [0-9a-f]{36}\n', line):
                    print(line.rstrip(), flush=True)
                    continue
                with self.changed:
                    if process is not self.process:
                        return
                    self.display = line[4:].strip()
                    self.changed.notify_all()
        with self.changed:
            if process is self.process:
                self.display = 'error'
                self.changed.notify_all()

    def stop(self):
        process, self.process = self.process, None
        if process and process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=2)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


class Panel(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def reply(self, status, content=b'', mime='text/plain'):
        self.send_response(status)
        self.send_header('Content-Type', mime)
        self.send_header('Content-Length', str(len(content)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Frame-Options', 'DENY')
        self.end_headers()
        self.wfile.write(content)

    def do_GET(self):
        if self.headers.get('Host') != HOST:
            return self.reply(403)
        if self.path in ('/', '/panel.html'):
            page = (HERE / 'panel.html').read_bytes().replace(b'<html lang="it">', b'<html lang="it" data-mame>')
            return self.reply(200, page, 'text/html; charset=utf-8')
        if self.path != '/events':
            return self.reply(404)
        self.send_response(200)
        self.send_header('Content-Type', 'text/event-stream')
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        machine = self.server.machine
        with machine.changed:
            if not machine.clients:
                machine.start()
            machine.clients += 1
        previous = None
        try:
            while True:
                with machine.changed:
                    machine.changed.wait_for(lambda: machine.display != previous, timeout=2)
                    value = machine.display
                packet = f'data: {value}\n\n' if value != previous else ': ping\n\n'
                self.wfile.write(packet.encode())
                previous = value
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            with machine.changed:
                machine.clients -= 1
                if not machine.clients:
                    machine.stop()

    def do_POST(self):
        if self.headers.get('Origin') != ORIGIN or self.headers.get('Host') != HOST:
            return self.reply(403)
        if self.path != '/key' or not self.headers.get('Content-Length', '').isdigit():
            return self.reply(400)
        size = int(self.headers['Content-Length'])
        if not 1 <= size <= 9:
            return self.reply(400)
        key = self.rfile.read(size).decode('ascii', 'replace')
        machine = self.server.machine
        with machine.changed:
            if not machine.clients:
                return self.reply(503)
            if key == 'RESET':
                machine.start()
            elif key in KEYS and machine.display != 'error':
                with (machine.work / 'keys').open('a') as queue:
                    queue.write(f'{KEYS[key]}\n')
            else:
                return self.reply(400)
        self.reply(204)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--mame', type=Path, default=HERE.parents[1] / 'mame/mame288')
    parser.add_argument('--rompath', type=Path, default=Path.home() / '.mame/roms-local')
    parser.add_argument('--no-browser', action='store_true')
    parser.add_argument('--silent', action='store_true')
    args = parser.parse_args()
    args.mame = args.mame.expanduser().resolve()
    args.rompath = args.rompath.expanduser().resolve()
    if not os.access(args.mame, os.X_OK):
        parser.error(f'MAME executable missing at {args.mame}. Supply --mame PATH.')
    if not args.rompath.is_dir():
        parser.error(f'Missing ROM directory {args.rompath}. Supply --rompath PATH.')
    try:
        listener = ThreadingHTTPServer(('127.0.0.1', PORT), Panel)
    except OSError as exc:
        if exc.errno != errno.EADDRINUSE:
            raise
        # A second double-click should return to the existing game.
        conn = HTTPConnection('127.0.0.1', PORT, timeout=2)
        try:
            conn.request('GET', '/panel.html')
            if b'<html lang="it" data-mame>' not in conn.getresponse().read(512):
                parser.error(f'Port {PORT} is occupied by a different application')
        except OSError:
            parser.error(f'Cannot reach the panel on port {PORT}')
        finally:
            conn.close()
        print(f'Il Grillo Parlante already running at {ORIGIN}/')
        if not args.no_browser:
            webbrowser.open(ORIGIN + '/')
        raise SystemExit(0)

    with tempfile.TemporaryDirectory() as work, listener as server:
        server.machine = Machine(Path(work), args)
        print(f'Il Grillo Parlante   {ORIGIN}/   Ctrl+C to quit', flush=True)
        if not args.no_browser:
            webbrowser.open(ORIGIN + '/')
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            with server.machine.changed:
                server.machine.stop()
