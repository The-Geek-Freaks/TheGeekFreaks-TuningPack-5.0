"""Smoke-test the packaged binary without connecting to any user profile."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import urllib.error

if not (os.environ.get("GITHUB_ACTIONS") == "true" and
        os.environ.get("RUNNER_ENVIRONMENT") == "github-hosted"):
    sys.exit("Only run on disposable CI runners")
archive = Path(sys.argv[1]).resolve(strict=True)
with tempfile.TemporaryDirectory() as work:
    if sys.platform == 'darwin':
        subprocess.run(["ditto", "-x", "-k", archive, work], check=True)
        app = Path(work) / "TGF Tuning Pack 5.0.2.app"
        subprocess.run(["codesign", "--verify", "--strict", app], check=True)
        binary = app / "Contents/MacOS/tgf5"
    else:
        subprocess.run(["tar", "-xzf", archive, "-C", work], check=True)
        binary, = Path(work).glob("*/tgf5")
    window = binary.with_name("tgf5-view")
    assert window.is_file() and not window.is_symlink() and os.access(window, os.X_OK)
    check = [binary, "-window-check"]
    if sys.platform == "linux":
        check = ["dbus-run-session", "--", "xvfb-run", "-a", *check]
    expected = "WKWebView" if sys.platform == "darwin" else "WebKitGTK"
    with tempfile.TemporaryFile(mode="w+t", dir=work) as window_log:
        subprocess.run(check, stdout=window_log, timeout=100, check=True)
        window_log.seek(0)
        assert f"TGF_WINDOW_OK {expected}" in window_log.read().splitlines(), "Window did not connect to local system data"
    print("Native window and authenticated UI verified", expected)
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
            try:
                with urllib.request.urlopen(req, timeout=550 if op == 'package' else 52) as result:
                    return json.load(result)
            except urllib.error.HTTPError as e:
                raise RuntimeError(f"{op}: HTTP {e.code} {e.read(90)!r}") from None
        with urllib.request.urlopen(address, timeout=6) as result:
            assert b'TGF Tuning Pack 5.0.2' in result.read()
        info = post('system')
        assert info['threads'] and info['memoryMiB'] and info['diskMiB'], 'invalid system metrics'
        options = post('options')
        assert options['os'] == sys.platform
        print('OS', info['os'], info['architecture'], 'available', sum(o['available'] for o in options['options']))
        measured = {}
        for kind in ('cpu', 'memory', 'disk', 'dns'):
            current = post('measure', kind=kind)[-1]
            assert current['kind'] == kind
            samples = sum(r['samples'] for r in current['rows'])
            failed = sum(r['failed'] for r in current['rows'])
            print(kind, 'ok', samples, 'failed', failed)
            assert samples > 0
            assert all(r['value'] > 0 for r in current['rows'] if r['samples'])
            measured[kind] = current
        assert len(post('runs')) == 4
        if os.environ.get('TGF_LIVE_COMMUNITY') == 'true':
            alias = 'TGFVM' + os.environ['GITHUB_RUN_ID'] + sys.platform[0] + info['architecture'][-3:]
            setting = next(o['id'] for o in options['options'] if o['available'] and o['id'] != 'linux.power.balanced')
            assert post('mine') == []
            for kind in (*measured, 'profile'):
                data = dict(kind=kind, alias=alias, confirmed=True,
                            profileShared=True, profileName='TGF VM', ids=[setting])
                if kind in measured:
                    record = measured[kind]
                    data['time'] = record['time']
                    if kind == 'dns':
                        data['provider'] = next(r['name'] for r in record['rows'] if not r['failed'])
                try:
                    shared = post('share', **data)['id']
                    receipts = post('mine')
                    assert len(receipts) == 1 and set(receipts[0]) == {'kind','alias','date','id'}
                    assert receipts[0]['id'] == shared
                    for period in ('all','month','week'):
                        rows = post('board', kind=kind, period=period)
                        own = next(row for row in rows if row['id'] == shared)
                        assert own['alias'] == alias and own['rank'] > 0
                        assert own['tweakIds'] == [setting] and own['profileName'] == 'TGF VM'
                        assert own['profileShared'] and 'deleteToken' not in own
                        if kind in measured:
                            ref = next(x for x in measured[kind]['rows'] if kind != 'dns' or x['name'] == data['provider'])
                            assert abs(own['score'] - ref['value']) < 0.0001
                finally:
                    for receipt in post('mine'):
                        if receipt['alias'] == alias:
                            assert post('remove', id=receipt['id'], confirmed=True)
                assert post('mine') == []
                assert all(row['id'] != shared for row in post('board',kind=kind,period='all'))
                print('Live share, three periods, profile read and deletion verified:',kind)

        # Exercise only a previously absent utility on these disposable runners.
        tools = post('packages')
        assert len(tools) == 32 and len({item['id'] for item in tools}) == len(tools)
        names = [item['package'] for item in tools]
        assert len(set(names)) == len(names)
        if sys.platform == 'darwin':
            meta = json.loads(subprocess.check_output(
                ['brew', 'info', '--json=v2', '--formula', *names],
                env={**os.environ,'HOMEBREW_NO_AUTO_UPDATE':'1','HOMEBREW_NO_ANALYTICS':'1'}))
            found = {f['name'] for f in meta['formulae'] if not f.get('disabled')}
            assert set(names) <= found, sorted(set(names)-found)
        else:
            subprocess.run(['apt-get', '--simulate', '--no-remove', '--no-install-recommends',
                            'install', *names], check=True, stdout=subprocess.DEVNULL)
        print('Provider catalog verified:',len(names))
        target = next(n for n in ('sl','tree','flac') if any(t['id']==n and not t['installed'] for t in tools))
        def find_package():
            return next(t for t in post('packages') if t['id']==target)
        try:
            assert post('package',action='install',id=target,confirmed=True)['changed']
            installed = find_package()
            assert installed['installed'] and installed['version']
            print('Package installed:',installed['manager'],target,installed['version'])
            result = post('package', action='update', id=target, confirmed=True)
            refreshed = find_package()
            assert refreshed['installed']
            assert result['changed'] == (installed['version'] != refreshed['version'])
            print('Update ran. Version changed:', result['changed'])
        finally:
            if find_package()['installed']:
                assert post('package', action='remove', id=target, confirmed=True)['changed']
        assert not find_package()['installed']
        print('Package removal verified:',target)
        assert post('exit')
        assert proc.wait(timeout=12) == 0
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=10)
