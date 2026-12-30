"""Independent, signed Ubuntu package indexes per disposable lifecycle."""
import concurrent.futures
import json
import os
from pathlib import Path
import subprocess
import sys

assert os.environ.get("RUNNER_ENVIRONMENT")=="github-hosted" and os.environ.get("TGF_DISPOSABLE")=="1"
base=os.environ.get("BASE","auto")
assert base in ("auto","22.04","24.04","26.04")
subprocess.run(["go","test","-c","-o","vm/guest.test","./packages"],check=True)
raw=subprocess.check_output(["vm/guest.test","-test.run","^TestGuestPackage$","-test.v"],env={**os.environ,"TGF_OPERATION":"names"},text=True)
names=json.loads(next(l[8:] for l in raw.splitlines() if l.startswith('CATALOG ')))
ids=os.environ.get("ONLY","").strip()
ids=ids.split(',') if ids else list(names)
assert len(names)==32 and set(ids)<=set(names) and len(ids)==len(set(ids))
def baseline(name):
    if base != "auto":
        return base
    # Crossing the library transition would require removing other installed
    # packages. Exercise both updates with two real Resolute snapshots instead.
    return "26.04" if name in {"imagemagick", "neovim"} else "24.04"
for release in sorted({baseline(name) for name in ids}):
    subprocess.run(["docker","build","--build-arg","base="+release,"--tag","tgf-apt-"+release,
                    "--file","vm/apt.Dockerfile","vm"],check=True)
dest=Path(os.environ['RUNNER_TEMP'])/'report'
dest.mkdir(exist_ok=True)
def check(name):
    base=baseline(name)
    image="tgf-apt-"+base
    cmd=["docker","run","--rm","--env","GITHUB_ACTIONS","--env","TGF_DISPOSABLE","--env","RUNNER_ENVIRONMENT",image,name,names[name]]
    data={"id":name,"name":names[name],"base":base,"ok":False}
    try:
        job=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=490)
        for line in job.stdout.splitlines():
            if line.split(" ",1)[0] in ("INSTALLED","CANDIDATE","UPDATED","REMOVED"):
                key,value=line.split(" ",1)
                data[key.lower()]=value
        data["ok"]=job.returncode==0 and all(k in data for k in ("installed","updated","removed"))
        if not data["ok"]:data["reason"]=job.stdout[-2400:]
    except subprocess.TimeoutExpired:
        data["reason"]="timed out"
    (dest/(name+".json")).write_text(json.dumps(data))
    print("CASE",json.dumps(data),flush=True)
    return data["ok"]
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
    passed=sum(pool.map(check,ids))
print(f"Verified APT upgrades {passed}/{len(ids)}")
sys.exit(int(passed!=len(ids)))
