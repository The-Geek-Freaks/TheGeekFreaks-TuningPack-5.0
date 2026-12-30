"""Verify every step in a disposable macOS runner. Never run this on a user's Mac."""
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import tempfile

if not (sys.platform == "darwin" and os.getenv("GITHUB_ACTIONS") == "true"
        and os.getenv("RUNNER_ENVIRONMENT") == "github-hosted" and os.getenv("TGF_DISPOSABLE") == "1"):
    sys.exit("Only supported on disposable hosted runners")
root = Path(os.environ["RUNNER_TEMP"])
dest = root/"report"
dest.mkdir(exist_ok=True)
os.environ.update(HOMEBREW_NO_AUTO_UPDATE="1", HOMEBREW_NO_ANALYTICS="1",
                  HOMEBREW_NO_INSTALL_CLEANUP="1", HOMEBREW_NO_AUTOREMOVE="1",
                  HOMEBREW_NO_ENV_HINTS="1", NONINTERACTIVE="1")
arm = platform.machine() == "arm64"

# Homebrew no longer publishes a current Intel bottle for every formula.
# This immutable upstream snapshot still ships x86_64 bottles for these tools.
core_revision="9884484c8740f62f3fe420ee2f84809928915a25"
brew_revision="28d1032df297777442cf84e97af72c87d3d98ac3"
# This Core snapshot still included an Intel ShellCheck bottle, after GHC
# removed its obsolete Catalina branch.
shellcheck_core="be89a1e1bbd46d315b66744653c0d8ca75d447a5"

def run(*args, env=None, timeout=360):
    proc = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          text=True, timeout=timeout, env=env)
    if proc.returncode:
        raise RuntimeError(f"{Path(args[0]).name} exit {proc.returncode}: {(proc.stdout+proc.stderr)[-1000:]}")
    return proc.stdout.strip()

def brew(*args):
    return run("brew", *args)

def use_snapshot(revision=core_revision):
    repo=Path(brew("--repository","homebrew/core"))
    if repo.exists():
        if not (repo/".git").is_dir() or run("git","-C",str(repo),"rev-parse","HEAD")!=revision:
            raise RuntimeError("would change the runner's existing homebrew/core checkout")
    else:
        repo.mkdir(parents=True)
        run("git","init","-q",str(repo))
        run("git","-C",str(repo),"remote","add","origin","https://github.com/Homebrew/homebrew-core.git")
        run("git","-C",str(repo),"fetch","--depth=1","origin",revision)
        run("git","-C",str(repo),"switch","--detach","FETCH_HEAD")
        assert run("git","-C",str(repo),"rev-parse","HEAD")==revision
    os.environ["HOMEBREW_NO_INSTALL_FROM_API"]="1"

def native(op, key=""):
    data = run(str(root/"guest.test"), "-test.v", "-test.run", "^TestGuestPackage$",
               env={**os.environ,"TGF_ID":key,"TGF_OPERATION":op}, timeout=510)
    prefix="CATALOG " if op=="names" else "STATE "
    return json.loads(next(l[len(prefix):] for l in data.splitlines() if l.startswith(prefix)))

def fetch(url, headers=()):
    args=["curl","--fail","--silent","--show-error","--location","--max-time","80","--retry","2"]
    for h in headers:args.extend(["--header",h])
    p=subprocess.run([*args,url],stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=270)
    if p.returncode:raise RuntimeError("public Homebrew artifact download failed "+str(p.returncode))
    return p.stdout

def version(v):
    # ImageMagick uses a dash for its patch and tmux appends a release letter.
    m=re.fullmatch(r'([0-9]+(?:\.[0-9]+)*)(?:-([0-9]+))?([a-z]?)(?:_([0-9]+))?',v)
    if not m:raise ValueError("unrecognized package version "+v)
    num,patch,letter,revision=m.groups()
    return tuple(map(int,num.split('.'))),int(patch or 0),letter,int(revision or 0)

def split_tag(name,tag):
    patch=r'-[0-9]+' if name=='imagemagick' else ''
    match=re.fullmatch(r'([0-9]+(?:\.[0-9]+)*'+patch+r'[a-z]?(?:_[0-9]+)?)(?:-([0-9]+))?',tag)
    return match.groups() if match else (None,None)

def bottle(name,current,folder):
    # The official registry stores package revisions (_N) separately from
    # bottle rebuilds (-N). A rebuild of the same version cannot prove an update.
    auth=json.loads(fetch("https://ghcr.io/token?service=ghcr.io&scope=repository:homebrew/core/"+name+":pull"))
    headers=["Authorization: Bearer "+auth["token"]]
    registry="https://ghcr.io/v2/homebrew/core/"+name
    tags=json.loads(fetch(registry+'/tags/list?n=1000',headers))['tags']
    earlier=[]
    for tag in tags:
        base,rebuild=split_tag(name,tag)
        if base and version(base)<version(current):
            earlier.append((version(base),int(rebuild or 0),tag,base))
    targets=['sequoia','sonoma','ventura','monterey','big_sur']
    if int(platform.mac_ver()[0].split('.')[0])>=26:targets.insert(0,'tahoe')
    if arm:targets=['arm64_'+x for x in targets]
    for _,rebuild,tag,base in sorted(earlier,reverse=True)[:48]:
        index=json.loads(fetch(registry+'/manifests/'+tag,headers+['Accept: application/vnd.oci.image.index.v1+json']))
        for suffix in targets:
            for image in index.get("manifests",[]):
                attrs=image['annotations']
                if attrs.get('org.opencontainers.image.ref.name')!=base+'.'+suffix+('.'+str(rebuild) if rebuild else ''):continue
                digest=image['digest']
                assert re.fullmatch('sha256:[0-9a-f]{64}',digest)
                raw=fetch(registry+'/manifests/'+digest,headers+['Accept: application/vnd.oci.image.manifest.v1+json'])
                assert hashlib.sha256(raw).hexdigest()==digest[7:]
                layer=json.loads(raw)['layers'][0]
                checksum=layer['digest']
                assert re.fullmatch('sha256:[0-9a-f]{64}',checksum)
                assert attrs.get('sh.brew.bottle.digest',checksum[7:])==checksum[7:]
                key=layer['annotations']['org.opencontainers.image.title']
                assert '/' not in key and key.startswith(name+'--') and key.endswith('.tar.gz')
                data=fetch(registry+'/blobs/'+checksum,headers)
                assert hashlib.sha256(data).hexdigest()==checksum[7:] and len(data)==layer['size']
                path=folder/key
                path.write_bytes(data)
                return path,base,checksum
    raise RuntimeError("no compatible previous bottle for "+name+" "+current)

def old_sl():
    # Upstream SL 5.01, identical SHA-256 to Homebrew/homebrew-core@17492816cc.
    # Compile with the modern Homebrew DSL because there was no 5.01 bottle.
    repo=Path(brew("--repository","homebrew/core"))
    recipe=repo/"Formula"/"s"/"sl.rb"
    prior=None
    if repo.exists():
        if run("git","-C",str(repo),"rev-parse","HEAD")!=core_revision:
            raise RuntimeError("refusing to alter an existing source tap")
        prior=recipe.read_bytes()
    else:
        recipe.parent.mkdir(parents=True)
        run("git","init","-q",str(repo))
    recipe.write_text('''class Sl < Formula
  desc "Steam locomotive"
  homepage "https://github.com/mtoyoda/sl"
  url "https://github.com/mtoyoda/sl/archive/5.01.tar.gz"
  sha256 "b16fcaa40cb195105e97f86280e3f37a9011d0c01d7e534946386d126408f6da"
  def install
    # SL 5.01 predates C99's requirement for explicit function declarations.
    # Build unchanged upstream sources in the dialect they use.
    system "make", "CC=#{ENV.cc}", "CFLAGS=-O -std=gnu89"
    bin.install "sl"
    man1.install "sl.1"
  end
end
''')
    try:
        run("brew","install","--build-from-source","homebrew/core/sl",
            env={**os.environ,"HOMEBREW_NO_INSTALL_FROM_API":"1"})
    finally:
        if prior is not None:recipe.write_bytes(prior)
        else:repo.rename(root/"sl-5.01-source-tap")
    return "5.01"

def install_archived_formula(key,result):
    # Older Homebrew releases do not all accept local bottles. Read the
    # actual upstream formula that was published with the previous release.
    commit,blob,version_name={
        "pandoc":("9c4579345731b47afcd1225ae5e270a6c4fa74f0","aec682466b0a10253dd94d4aaf43277f772ab5b1","3.9.0.1"),
        "shellcheck":("4e386e665e38901dfd2c630cf929d8f6230668e8","18e697a72a0ab66b13c67ad8f873f4ee14451d01","0.10.0"),
    }[key]
    repo=Path(brew("--repository","homebrew/core"))
    assert run("git","-C",str(repo),"rev-parse","HEAD")==result["core"]
    filename=f"Formula/{key[0]}/{key}.rb"
    recipe=repo/filename
    current=recipe.read_bytes()
    data=fetch("https://raw.githubusercontent.com/Homebrew/homebrew-core/"+commit+"/"+filename)
    assert hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()==blob
    result["previous_core"]=commit
    try:
        recipe.write_bytes(data)
        brew("install","--formula","homebrew/core/"+key)
    finally:
        recipe.write_bytes(current)
    return version_name

def test_one(key,name,result):
    # A runner image can already contain popular utilities. Set up a clean
    # target before the test, not a pre-populated version directory.
    current=native('status',key)
    if current['installed']:
        result['preinstalled']=current['version']
        brew('uninstall','--formula','--force',name)
    assert not native('status',key)['installed']
    current_meta=json.loads(brew('info','--formula','--json=v2',name))['formulae'][0]
    latest=current_meta['versions']['stable']
    if current_meta['revision']:latest+="_"+str(current_meta['revision'])
    result['candidate']=latest
    with tempfile.TemporaryDirectory() as tmp:
        if name=="sl":
            prior=old_sl()
        elif snapshot and key in ("shellcheck","pandoc"):
            prior=install_archived_formula(key,result)
        else:
            local,prior,result['digest']=bottle(name,latest,Path(tmp))
            result['bottle']=local.name
            brew('install','--formula',str(local))
    old=native("status",key)
    result['baseline']=old['version']
    assert old['installed'] and old['version']==prior and version(prior)<version(latest), (old,prior,latest)
    updated=native('update',key)
    result['updated']=updated['version']
    assert updated['installed'] and latest in updated['version'].split()
    result['kegs']=updated['version'].split()
    result['updated']=latest
    assert not native('remove',key)['installed']
    result['upgrade_removed']=True
    new=native('install',key)
    assert new['installed'] and new['version']==latest
    result['installed']=new['version']
    assert not native('remove',key)['installed']
    result['removed']=True

run("go","test","-c","-o",str(root/"guest.test"),"./packages")
names=native('names')
assert len(names)==32
only=os.environ.get('ONLY','').strip()
ids=only.split(',') if only else list(names)
assert len(ids)==len(set(ids)) and set(ids)<=set(names)
ids=ids[int(os.environ['SHARD'])::int(os.environ['SHARDS'])]
failures=[]
snapshot=os.environ.get("CORE_SNAPSHOT")=="true"
if snapshot:use_snapshot()
for key in ids:
    record={"id":key,"name":names[key],"arch":platform.machine(),"ok":False}
    print('BEGIN',key,flush=True)
    original_path=os.environ["PATH"]
    try:
        isolated={"zstd":"/opt/tgf5"}
        if not arm:
            isolated.update(cmake="/opt/tgc5",curl="/opt/tgu5")
        if snapshot:
            isolated.update(shellcheck="/opt/tgs5",pandoc="/opt/tgp5")
        if key in isolated:
            # The preinstalled developer tools may require these formulas.
            # Never remove the runner's copy. Use relocatable bottles.
            # Mach-O path relocation cannot grow /usr/local or /opt/homebrew.
            # Only a new, empty, VM-owned directory may be used for this test.
            prefix=Path(isolated[key])
            run("sudo","-n","/bin/mkdir","-m","700",str(prefix))
            run("sudo","-n","/usr/sbin/chown",str(os.getuid()),str(prefix))
            assert prefix.resolve()==prefix and not any(prefix.iterdir())
            if key=="pandoc":
                # The June GHC definition uses a DSL removed in newer Brew.
                # Use matching official Brew and Core revisions in this VM.
                run("git","init","-q",str(prefix))
                run("git","-C",str(prefix),"remote","add","origin","https://github.com/Homebrew/brew.git")
                run("git","-C",str(prefix),"fetch","--depth=1","origin",brew_revision)
                run("git","-C",str(prefix),"switch","--detach","FETCH_HEAD")
                assert run("git","-C",str(prefix),"rev-parse","HEAD")==brew_revision
                record['brew']=brew_revision
            else:
                run("git","clone","-q","--no-hardlinks",brew("--repository"),str(prefix))
            os.environ["PATH"]=str(prefix/"bin")+os.pathsep+original_path
            assert Path(brew("--prefix")).resolve()==prefix.resolve()
            if snapshot:use_snapshot(shellcheck_core if key=="shellcheck" else core_revision)
            brew("list","--formula","--versions")
        if snapshot:record['core']=shellcheck_core if key=="shellcheck" else core_revision
        test_one(key,names[key],record)
        record["ok"]=True
    except Exception as e:
        failures.append(key)
        record["reason"]=str(e)[-1100:]
    finally:
        os.environ["PATH"]=original_path
    (dest/(key+".json")).write_text(json.dumps(record))
    print("CASE",json.dumps(record),flush=True)
if failures:sys.exit("Incomplete: "+", ".join(failures))
