"""Sign the six attested assets of one GitHub release. Windows, pywin32, cryptography and gh."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import unicodedata

import win32crypt
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

REPO = "The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0"
ROOT = Path(__file__).resolve().parents[1]
SECRET = Path(os.environ["LOCALAPPDATA"]) / "TheGeekFreaks" / "ReleaseSigning" / "ed25519-v1.dpapi"
PUBLIC = ROOT / "desktop" / "update" / "release.pub"
DOMAIN = b"de.thegeekfreaks.tgf5.release-v1\n"


def get_key(create):
    if create:
        if SECRET.exists() or PUBLIC.exists():
            raise SystemExit("Key already configured. Never overwrite a release key.")
        key = Ed25519PrivateKey.generate()
        protected = win32crypt.CryptProtectData(key.private_bytes_raw(), "TGF update v1", DOMAIN, None, None, 1)
        SECRET.parent.mkdir(parents=True, exist_ok=True)
        with SECRET.open("xb") as dest:
            dest.write(protected)
        with PUBLIC.open("x", encoding="ascii", newline="\n") as dest:
            dest.write(key.public_key().public_bytes_raw().hex() + "\n")
    _, raw = win32crypt.CryptUnprotectData(SECRET.read_bytes(), DOMAIN, None, None, 1)
    key = Ed25519PrivateKey.from_private_bytes(raw)
    if key.public_key().public_bytes_raw().hex() != PUBLIC.read_text("ascii").strip():
        raise SystemExit("Private key does not match the client trust anchor.")
    return key


def digest(path):
    if not path.is_file() or path.is_symlink() or not 0 < path.stat().st_size <= 128 << 20:
        raise SystemExit("Invalid package: " + path.name)
    with path.open("rb") as stream:
        return "sha256:" + hashlib.file_digest(stream, "sha256").hexdigest()


def assets(options):
    base = "TGF-Tuning-Pack-" + options.version
    windows = (".zip", ".exe")
    for suffix in (*windows, "-Linux-amd64.tar.gz", "-Linux-arm64.tar.gz", "-macOS-amd64.zip", "-macOS-arm64.zip"):
        name = base + suffix
        path = options.directory / ("Windows" if suffix in windows else "Desktop") / name
        workflow = "tgf-build.yml" if suffix in windows else "tgf-desktop.yml"
        before = digest(path)
        subprocess.run(["gh", "attestation", "verify", str(path), "--repo", REPO,
                        "--signer-workflow", f"{REPO}/.github/workflows/{workflow}",
                        "--source-ref", "refs/heads/main", "--source-digest", options.commit,
                        "--deny-self-hosted-runners"], check=True, stdout=subprocess.DEVNULL)
        if before != digest(path):
            raise SystemExit("File changed during verification: " + name)
        yield {"name": name, "size": path.stat().st_size, "digest": before}


def encode(data):
    return base64.b64encode(data).rstrip(b"=").decode("ascii")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--init", action="store_true", help="One time only, before publishing the first client")
    parser.add_argument("--directory", type=Path)
    parser.add_argument("--commit")
    parser.add_argument("--version")
    parser.add_argument("--de")
    parser.add_argument("--en")
    args = parser.parse_args()
    if args.init:
        get_key(True)
        print("Release key initialized and verified. Public key:", PUBLIC)
        return
    if not args.directory or not re.fullmatch(r"[a-f0-9]{40}", args.commit or "") or not re.fullmatch(
            r"(?:0|[1-9][0-9]{0,5})(?:\.(?:0|[1-9][0-9]{0,5})){2}", args.version or ""):
        parser.error("Provide the release directory, source commit and numeric version.")
    for note in (args.de, args.en):
        if not note or not note.strip() or len(note.encode()) > 1500 or any(
                c != "\n" and unicodedata.category(c).startswith("C") for c in note):
            parser.error("Provide short German and English release notes in plain text.")
    manifest = {"repository": REPO, "version": args.version, "commit": args.commit, "de": args.de, "en": args.en,
                "assets": list(assets(args))}
    payload = json.dumps(manifest, separators=(",", ":"), ensure_ascii=False).encode()
    key = get_key(False)
    signature = key.sign(DOMAIN + payload)
    key.public_key().verify(signature, DOMAIN + payload)
    print("<!-- tgf-update-v1:" + encode(payload) + "." + encode(signature) + " -->")


if __name__ == "__main__":
    main()
