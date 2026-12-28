#!/usr/bin/env python3
"""Pin a SimulationCraft nightly for the Vortex app (uploader/simc.json).

SimulationCraft publishes no checksums or signatures for its Windows nightlies, and downloads.simulationcraft.org
serves them over plain HTTP. The trust anchor is GitHub itself: the official build workflow
(simulationcraft/simc-publish, "Nightly") uploads each .7z as an Actions artifact, and GitHub records a SHA-256
digest of every artifact. This tool

  1. finds the artifact (the newest Windows nightly, or --artifact ID) through the GitHub API,
  2. downloads it and checks GitHub's digest,
  3. hashes the .7z inside it and the simc.exe inside that (py7zr),
  4. reads which game build that commit's data is made for, from the engine's own source,
  5. writes the entry (size and SHA-256 of both) into uploader/simc.json.

The app then refuses any download whose size or SHA-256 differ, whichever mirror it came from.
Usage:  tools/simc/pin.py [--artifact ID] [--wow-build 12.1.7.71586] [--check]
  --check only confirms that the pinned artifact still exists with the pinned digest (no download).
Needs: python3 and py7zr (pip install py7zr). GitHub hands an artifact only to a signed-in caller: with an
authenticated gh CLI it comes from GitHub itself; without one it comes through nightly.link, a public relay for
artifacts, and counts only when its SHA-256 is the digest GitHub's own API records for that artifact. An artifact
without a recorded digest is never pinned that way.
"""
import argparse
import datetime
import hashlib
import io
import json
import pathlib
import re
import subprocess
import sys
import shutil
import tempfile
import urllib.error
import urllib.request
import zipfile

REPO = "simulationcraft/simc-publish"
WORKFLOW = "Nightly"
MANIFEST = pathlib.Path(__file__).resolve().parents[2] / "uploader" / "simc.json"
NAME = re.compile(r"^simc-(\d{3,5})\.(\d{2})\.([0-9a-f]{7,12})-win64\.7z$")
RELAY = "https://nightly.link/%s/actions/artifacts/%%d.zip" % REPO
DATA_BUILD = "https://raw.githubusercontent.com/simulationcraft/simc/%s/engine/dbc/generated/client_data_version.inc"


def signed_in():
    return bool(shutil.which("gh")) and subprocess.run(["gh", "auth", "status"], capture_output=True).returncode == 0


def gh(path, raw=False):
    """GitHub API. Metadata is public (plain HTTPS); artifact zips need an authenticated gh CLI."""
    if signed_in():
        out = subprocess.run(["gh", "api", path], check=True, capture_output=True)
        return out.stdout if raw else json.loads(out.stdout)
    if raw:
        sys.exit("downloading an artifact from GitHub needs an authenticated gh CLI (gh auth login)")
    req = urllib.request.Request(f"https://api.github.com/{path}", headers={"Accept": "application/vnd.github+json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"GitHub API {path}: {e.code} {e.reason} (sign in with gh auth login to avoid rate limits)")


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def find_artifact(artifact_id):
    if artifact_id:
        return gh(f"repos/{REPO}/actions/artifacts/{artifact_id}")
    for a in gh(f"repos/{REPO}/actions/artifacts?per_page=50")["artifacts"]:  # newest first
        if "win64" in a["name"] and not a.get("expired"):
            return a
    sys.exit("no unexpired win64 nightly artifact found")


def download(a):
    """The artifact's zip, from GitHub when signed in and through the relay when not. GitHub's digest decides."""
    if signed_in():
        return gh(f"repos/{REPO}/actions/artifacts/{a['id']}/zip", raw=True)
    if not a.get("digest"):
        sys.exit("GitHub records no digest for this artifact: sign in with gh to fetch it from GitHub itself")
    req = urllib.request.Request(RELAY % a["id"], headers={"User-Agent": "VortexUI-pin/1.0"})
    with urllib.request.urlopen(req, timeout=600) as r:
        return r.read()


def data_build(commit, given):
    """The game build the engine's data is made for at that commit, in the engine's own words."""
    try:
        with urllib.request.urlopen(DATA_BUILD % commit, timeout=30) as r:
            m = re.search(r'CLIENT_DATA_WOW_VERSION "(\d+\.\d+\.\d+\.\d+)"', r.read().decode("utf-8", "replace"))
    except (urllib.error.URLError, OSError):
        m = None
    if m:
        return m.group(1)
    if not given:
        sys.exit("the engine's data build could not be read for %s: pass --wow-build" % commit)
    return given


def check(manifest):
    ok = True
    for b in manifest["builds"]:
        src = b.get("source", {})
        a = gh(f"repos/{REPO}/actions/artifacts/{src['artifactId']}")
        same = a.get("digest") == src.get("artifactDigest") and not a.get("expired")
        ok &= same
        print(f"{b['version']}: artifact {src['artifactId']} {'ok' if same else 'CHANGED OR EXPIRED'} ({a.get('digest')})")
    return ok


def pin(a, wow_build):
    import py7zr  # noqa: PLC0415 (only needed when pinning)

    blob = download(a)
    digest = "sha256:" + sha256(blob)
    if a.get("digest") and a["digest"] != digest:
        sys.exit(f"artifact digest mismatch: GitHub says {a['digest']}, download is {digest}")
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        inside = [n for n in z.namelist() if NAME.match(n)]
        if len(inside) != 1:
            sys.exit(f"artifact {a['name']} holds {z.namelist()[:5]}, not one win64 .7z")
        name, seven = inside[0], z.read(inside[0])
    m = NAME.match(name)
    base = name[: -len(".7z")]
    with tempfile.TemporaryDirectory() as tmp:
        with py7zr.SevenZipFile(io.BytesIO(seven)) as arc:
            arc.extract(path=tmp, targets=[f"{base}/simc.exe"])
        exe = (pathlib.Path(tmp) / base / "simc.exe").read_bytes()
    return {
        "version": f"{m.group(1)}-{m.group(2)}",
        "commit": m.group(3),
        "wowBuild": data_build(m.group(3), wow_build),
        "file": name,
        "url": f"http://downloads.simulationcraft.org/nightly/{name}",
        "size": len(seven),
        "sha256": sha256(seven),
        "exe": f"{base}/simc.exe",
        "exeSize": len(exe),
        "exeSha256": sha256(exe),
        "license": f"{base}/COPYING",
        "source": {"repo": REPO, "workflow": WORKFLOW, "artifactId": a["id"], "artifactDigest": digest},
        "verified": datetime.date.today().isoformat(),
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--artifact", type=int, help="artifact ID (default: newest successful Nightly)")
    ap.add_argument("--wow-build", help="the game build the nightly's data is made for, when the engine's source cannot be read")
    ap.add_argument("--check", action="store_true", help="only confirm the pinned artifacts are unchanged")
    args = ap.parse_args()
    manifest = json.loads(MANIFEST.read_text())
    if args.check:
        sys.exit(0 if check(manifest) else 1)
    entry = pin(find_artifact(args.artifact), args.wow_build)
    manifest["builds"] = [entry] + [b for b in manifest["builds"] if b["version"] != entry["version"]][:2]
    MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"pinned {entry['file']}: {entry['size']} bytes, sha256 {entry['sha256']}")


if __name__ == "__main__":
    main()
