"""Reassemble v5.0 from its original CI archives without running or replacing any download."""
import hashlib
import io
import json
from pathlib import Path
import subprocess
import time
import zipfile

REPO = "The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0"
RELEASE_ID = 504038912
WINDOWS = 52948476459
DESKTOP = 52790347441
BUILDS = {
    WINDOWS: ("tgf-build.yml", "b4bc323ae67ad23b3c4c6616d6dd854dfe0dac41"),
    DESKTOP: ("tgf-desktop.yml", "ffe53934f668153088d81fa57942f27d77f41555"),
}
# The hash of an Actions ZIP is different from the hashes of the files it contains.
ARCHIVES = {
    18323745125: (WINDOWS, "443817b3552c62e4507a70616b00b818da2f5f5a39f085366fa9026a27ee88ad"),
    18257418268: (DESKTOP, "67fe07db06972f7cdde55615945485b550c9b2f89536baa0be38b6931c12feb1"),
    18257955452: (DESKTOP, "5e1dca0ed7d11a7bb43c63e1d48df00fcefa9478b58946ac29123aa641a08cab"),
    18256989647: (DESKTOP, "02cc851c91e3801c8b0623a5df0eaa85990d9f370382605e12ccc14833632d03"),
    18261695545: (DESKTOP, "7ede92b8c8cf72391ba4905e07dc797bf511540f41dc872dd681f9887e929cf1"),
}
FILES = {
    "TGF-Tuning-Pack-5.0.exe": (18323745125, "be9bad0ec1562a89508ea60a6f197a70dda9c04e34ee6e1ba8972363ff4c91f1"),
    "TGF-Tuning-Pack-5.0.zip": (18323745125, "05019ebc35d0448d3be95c89e34b6f159a0073aad45014db52ae32710092a9a2"),
    "TGF-Tuning-Pack-5.0-Linux-amd64.tar.gz": (18257418268, "4190ee5048ad02d363046d04724712cdcaf74b9ecce01753f1910c5c9a42e9c6"),
    "TGF-Tuning-Pack-5.0-Linux-arm64.tar.gz": (18257955452, "e46799773f90ad1c2300de23190c2c40b796b572758cae7308d6c0a5a77e89e9"),
    "TGF-Tuning-Pack-5.0-macOS-amd64.zip": (18256989647, "02f407d9cd541f81ff84a0abd05705b16a1754d2e2cb6f29124604594629c625"),
    "TGF-Tuning-Pack-5.0-macOS-arm64.zip": (18261695545, "39c5fa5931e15728f128c86deb722ad92b3cc8362182b0471fbe1d8378480071"),
}


def api(path, binary=False):
    args = ["gh", "api", f"repos/{REPO}/{path}"]
    # The Actions archive API redirects with its default media type.
    if binary and path.startswith("releases/assets/"):
        args += ["-H", "Accept: application/octet-stream"]
    # Retry only GET failures. Redirect URLs in gh's stderr can contain signed credentials.
    for attempt in range(3):
        try:
            data = subprocess.check_output(args, stderr=subprocess.PIPE, timeout=75)
            return data if binary else json.loads(data)
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
            if attempt == 2:
                raise RuntimeError(f"GitHub download failed: {path}") from None
            time.sleep(2 ** attempt)


def assemble():
    release = api(f"releases/{RELEASE_ID}")
    assets = {asset["name"]: asset for asset in release["assets"]}
    if (release["tag_name"] != "v5.0" or release["draft"] or release["prerelease"]
            or len(release["assets"]) != 6 or assets.keys() != FILES.keys()):
        raise ValueError("Unexpected release or download list")
    for run_id, (workflow, commit) in BUILDS.items():
        run = api(f"actions/runs/{run_id}")
        if (run["conclusion"] != "success" or run["head_branch"] != "main"
                or run["head_repository"]["full_name"] != REPO or run["head_sha"] != commit
                or run["path"] != f".github/workflows/{workflow}"):
            raise ValueError(f"Unexpected build: {run_id}")

    results = {}
    for artifact_id, (run_id, digest) in ARCHIVES.items():
        resource = f"actions/artifacts/{artifact_id}"
        artifact = api(resource)
        if artifact["expired"] or artifact["workflow_run"]["id"] != run_id:
            raise ValueError(f"Expired or unrelated build artifact: {artifact_id}")
        data = api(resource + "/zip", binary=True)
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"Build archive mismatch: {artifact_id}")
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            for name, (source_id, expected) in FILES.items():
                if source_id != artifact_id:
                    continue
                asset = assets[name]
                if (archive.namelist().count(name) != 1 or asset["state"] != "uploaded"
                        or asset["digest"] != f"sha256:{expected}"
                        or archive.getinfo(name).file_size != asset["size"]):
                    raise ValueError(f"Unexpected file metadata: {name}")
                original = archive.read(name)
                if (hashlib.sha256(original).hexdigest() != expected
                        or api(f"releases/assets/{asset['id']}", binary=True) != original):
                    raise ValueError(f"Download differs from original build: {name}")
                results[name] = original
                print(f"{expected}  {name}  (run {run_id}, artifact {artifact_id})")
    if results.keys() != FILES.keys():
        raise ValueError("Incomplete release assembly")
    return results


if __name__ == "__main__":
    outputs = assemble()
    dest = Path("dist")
    dest.mkdir()
    for filename, payload in outputs.items():
        (dest / filename).write_bytes(payload)
