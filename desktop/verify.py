"""Smoke-test the packaged binary without connecting to any user profile."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request

if not (os.environ.get("GITHUB_ACTIONS") == "true" and
        os.environ.get("RUNNER_ENVIRONMENT") == "github-hosted"):
    sys.exit("Only run on disposable CI runners")
archive = Path(sys.argv[1]).resolve(strict=True)
with tempfile.TemporaryDirectory() as work:
    if sys.platform == 'darwin':
        subprocess.run(["ditto", "-x", "-k", archive, work], check=True)
        app = Path(work) / "TGF Tuning Pack 5.0.app"
        subprocess.run(["codesign", "--verify", "--strict", app], check=True)
        binary = app / "Contents/MacOS/tgf5"
    else:
        subprocess.run(["tar", "-xzf", archive, "-C", work], check=True)
        binary, = Path(work).glob("*/tgf5")
    proc = subprocess.Popen([binary, "-no-browser"], stdout=subprocess.PIPE, text=True)
    try:
        link = proc.stdout.readline().strip()
        address, token = urllib.parse.urldefrag(link)
        assert address.startswith("http://127.0.0.1:") and len(token) == 64
        def post(op, **data):
            req = urllib.request.Request(address + 'api/' + op,
                                         data=json.dumps(data).encode(),
                                         headers={'Authorization': 'Bearer ' + token,
                                                  'Content-Type': 'application/json',
                                                  'Origin': address.rstrip('/')})
            with urllib.request.urlopen(req, timeout=50) as result:
                return json.load(result)
        with urllib.request.urlopen(address, timeout=6) as result:
            assert b'TGF Tuning Pack 5.0' in result.read()
        info = post('system')
        assert info['threads'] and info['memoryMiB'] and info['diskMiB'], 'invalid system metrics'
        options = post('options')
        assert options['os'] == sys.platform
        print('OS', info['os'], info['architecture'], 'available', sum(o['available'] for o in options['options']))
        for kind in ('cpu', 'memory', 'disk', 'dns'):
            current = post('measure', kind=kind)[-1]
            assert current['kind'] == kind
            samples = sum(r['samples'] for r in current['rows'])
            failed = sum(r['failed'] for r in current['rows'])
            print(kind, 'ok', samples, 'failed', failed)
            assert samples > 0
            assert all(r['value'] > 0 for r in current['rows'] if r['samples'])
        assert len(post('runs')) == 4
        assert post('exit')
        assert proc.wait(timeout=12) == 0
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=10)
