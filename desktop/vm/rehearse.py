"""Verify the in-app desktop update flow on disposable GitHub runners.

Start an authentic prior release, change one setting, close it, then use an
updater-enabled test client to install the unmodified new archive. A new copy
of the older client (equivalent to a saved shortcut) must launch the new
version. No test transport or private key is in the delivered artifacts.
"""
import contextlib
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import urllib.parse
import urllib.request
import urllib.error

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "vm" / "testdata"
REPO = "The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0"
BASE_DIGESTS = {
    "TGF-Tuning-Pack-5.0.1-Linux-amd64.tar.gz": "7bf2785fe8c6c270aecb38efd12d517eab56a91248e4946ce1dec215243117b7",
    "TGF-Tuning-Pack-5.0.1-Linux-arm64.tar.gz": "5f30609681a9c061673009a32998f5e8de1f918f6c59177f7fcff6b7da0ede73",
    "TGF-Tuning-Pack-5.0.1-macOS-amd64.zip": "c91313081ea59898c98463ca42a7d9d3294c3efc16f9195a6220b9920b5a9eaf",
    "TGF-Tuning-Pack-5.0.1-macOS-arm64.zip": "b5a33aac4eccfbe8cb5b3583818722773d92b0edc9a51d61e25133350ec59e82",
}


def build_fixture(paths, output, view=None):
    """Compile the temporary client without modifying production sources."""
    client = (ROOT / "update/client.go").read_text(encoding="utf-8")
    assert client.count("func New()") == 1
    paths["client"].write_text(client.replace("func New()", "func realManager()"), encoding="utf-8")
    version = (ROOT / "update/release.go").read_text(encoding="utf-8")
    assert version.count('"5.0.2"') == 1
    paths["version"].write_text(version.replace('"5.0.2"', '"5.0.1"'), encoding="utf-8")
    overlay = {
        str(ROOT / "update" / "client.go"): str(paths["client"]),
        str(ROOT / "update" / "release.go"): str(paths["version"]),
        str(ROOT / "update" / "rehearsal.go"): str(FIXTURES / "feed.go.txt"),
    }
    ldflags = "-s -w"
    if view is not None:
        ldflags += " -X main.viewDigest=" + hashlib.sha256(view.read_bytes()).hexdigest()
        app = (ROOT / "web/app.js").read_text(encoding="utf-8")
        paths["js"].write_text(app + "\n" + (FIXTURES / "activate.js").read_text(encoding="utf-8"), encoding="utf-8")
        overlay[str(ROOT / "web/app.js")] = str(paths["js"])
        # Record our own candidate PID to close exactly that accepted window after the check.
        start = (ROOT / "update/start.go").read_text(encoding="utf-8")
        assert start.count("done = true") == 1
        paths["start"].write_text(start.replace("done = true",
            'done = true\n_ = os.WriteFile(os.Getenv("REHEARSAL_PID"), []byte(fmt.Sprint(cmd.Process.Pid)),0600)'), encoding="utf-8")
        overlay[str(ROOT / "update/start.go")] = str(paths["start"])
    paths["overlay"].write_text(json.dumps({"Replace": overlay}), encoding="utf-8")
    subprocess.run(["go", "build", "-trimpath", "-buildvcs=false", "-overlay", str(paths["overlay"]),
                    "-ldflags", ldflags, "-o", str(output), "." if view else "./cmd/tgfupdate"], check=True, cwd=ROOT)


@contextlib.contextmanager
def session(binary, env):
    proc = subprocess.Popen([binary, "-no-browser"], env=env, stdout=subprocess.PIPE, text=True)
    try:
        address, token = urllib.parse.urldefrag(proc.stdout.readline().strip())
        assert address.startswith("http://127.0.0.1:") and len(token) == 64

        def post(op, **payload):
            req = urllib.request.Request(address + 'api/' + op, data=json.dumps(payload).encode(),
                 headers={'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json',
                          'Origin': address.rstrip('/')})
            try:
                with urllib.request.urlopen(req, timeout=70) as stream:
                    return json.load(stream)
            except urllib.error.HTTPError as error:
                raise RuntimeError(f"{op}: HTTP {error.code} {error.read(120)!r}") from None

        yield post
        assert post("exit")
        assert proc.wait(timeout=15) == 0
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=10)


def unpack(file, target):
    target.mkdir(mode=0o700)
    if sys.platform == "darwin":
        subprocess.run(["ditto", "-x", "-k", file, target], check=True)
        binary, = target.glob("*.app/Contents/MacOS/tgf5")
    else:
        subprocess.run(["tar", "-xzf", file, "-C", target], check=True)
        binary, = target.glob("*/tgf5")
    return binary


def desktop_check(archive):
    if os.getenv("GITHUB_ACTIONS") != "true" or os.getenv("RUNNER_ENVIRONMENT") != "github-hosted":
        sys.exit("Only run in a disposable GitHub-hosted desktop VM")
    previous = archive.name.replace("-5.0.2-", "-5.0.1-")
    digest = BASE_DIGESTS[previous]
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        before = root / previous
        subprocess.run(["curl", "--fail", "--silent", "--show-error", "--location", "--proto", "=https",
                        "--retry", "2", "--max-time", "75", "--output", str(before),
                        f"https://github.com/{REPO}/releases/download/v5.0.1/{previous}"], check=True)
        assert hashlib.sha256(before.read_bytes()).hexdigest() == digest
        old = unpack(before, root / "original")
        delivered = unpack(archive, root / "new")
        view = root / "tgf5-view"
        shutil.copy2(delivered.with_name("tgf5-view"), view)
        paths = {k: root / (k + ext) for k, ext in
                 [("client", ".go"), ("version", ".go"), ("overlay", ".json"), ("start", ".go"), ("js", ".js")]}
        client = root / "old-client"
        build_fixture(paths, client, view)
        assert b"Timed out waiting for " in client.read_bytes()
        assert b"Timed out waiting for " not in delivered.read_bytes()
        shutil.copyfile(archive, root / "fixture.payload")
        (root / "fixture.source").write_text(os.environ["GITHUB_SHA"], encoding="ascii")
        (root / "fixture.version").write_text("5.0.2", encoding="ascii")
        pidfile = root / "activated.pid"
        env = dict(os.environ, REHEARSAL_PID=str(pidfile))
        if sys.platform == "linux":
            for key in ["XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_RUNTIME_DIR"]:
                # dconf-service is activated by D-Bus. Both processes must see
                # the same isolated directories for a real write and readback.
                tempdir = Path(env[key])
                assert tempdir.parent == Path(env["TGF_UPGRADE_ROOT"]) and tempdir.is_dir()
            env.update(GSETTINGS_BACKEND="dconf", XDG_CURRENT_DESKTOP="GNOME")
            config = Path(env["XDG_CONFIG_HOME"]) / "TGF5"
        else:
            config = Path.home() / "Library" / "Application Support" / "TGF5"
        active = config / "updates-v1" / (sys.platform + "-" + ("arm64" if platform.machine() in ("arm64","aarch64") else "amd64")) / "active.json"
        assert not active.exists()
        with session(old, env) as post:
            options = post("options")["options"]
            choice = next(x for x in options if x["available"] and x["current"] != x["target"]
                          and x["group"] in ("motion", "files", "workspace"))
            plan = post("preview", ids=[choice["id"]])
            post("apply", ticket=plan["ticket"])
            history = post("options")["history"][-1]
            assert history["changes"][0]["id"] == choice["id"]
        print("Previous public version changed one native preference:", choice["id"], flush=True)
        proc = subprocess.Popen([client], env=env)
        try:
            assert proc.wait(timeout=180) == 0
            assert active.is_file() and pidfile.is_file()
            slot = json.loads(active.read_text())["active"]["slot"]
            installed, = (active.parent / slot / "files").rglob("tgf5")
            assert installed.read_bytes() == delivered.read_bytes()
            # Handover left a live native window and maintained the application lock.
            conflict = subprocess.run([delivered, "-no-browser"], env=env, capture_output=True, timeout=10)
            assert conflict.returncode != 0 and b"already running" in conflict.stderr, conflict.stderr[:160]
            print("Passed Later, manual check, Install, child UI, exact binary and exclusive session", flush=True)
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=15)
            if pidfile.exists() and active.exists():
                pid = int(pidfile.read_text())
                command = subprocess.check_output(["ps", "-p", str(pid), "-o", "command="], text=True)
                assert "tgf5 -update-child" in command and "updates-v1" in command
                os.kill(pid, signal.SIGTERM)
        for _ in range(75):
            if subprocess.run(["ps", "-p", str(pid)], capture_output=True).returncode:
                break
            time.sleep(.2)
        assert b"5.0.2" in subprocess.check_output([client, "-version"], env=env, timeout=20)
        with session(client, env) as post:
            prefs = post("options")
            actual = next(x for x in prefs["options"] if x["id"] == choice["id"])
            assert actual["current"] == choice["target"]
            post("undo", time=history["time"])
            restored = next(x for x in post("options")["options"] if x["id"] == choice["id"])
            assert restored["current"] == choice["current"]
            assert not post("update", action="disable")["automatic"]
            assert post("update", action="enable")["automatic"]
        print("Passed saved shortcut, journal continuity, undo after upgrade and notification preferences", flush=True)


if __name__ == "__main__":
    desktop_check(Path(sys.argv[1]).resolve(strict=True))
