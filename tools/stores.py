#!/usr/bin/env python3
"""Upload a released version of Vortex UI to CurseForge and Wago, from this machine.

The last step of a release, run by hand after the GitHub release:

    python3 tools/stores.py --tag v2.4.1 --dry-run     # show everything, send nothing
    python3 tools/stores.py --tag v2.4.1 --hold        # the first upload: CurseForge keeps the file until you release it
    python3 tools/stores.py --tag v2.4.1               # every release after that

What it sends is made here, from the tag and never from the working folder: the two zips of tools/package.py, one for
each game, and that version's part of CHANGES.md as the changelog. It stops unless the full local test has passed on the
tag's commit (the note tools/test.py writes). The zips of the GitHub release are fetched and compared file by file with
what was packed here: when they hold the same, GitHub's own bytes are what goes out, so all three places carry one file
with one checksum; when they do not, nothing is sent.

Where to: the project numbers in Vortex_UI.toc at the tag (X-Curse-Project-ID, X-Wago-ID). With what: CF_API_KEY and
WAGO_API_TOKEN, from the environment or the git-ignored .env at the repository root. Neither is ever printed, and nothing
of this runs on GitHub. A site without a key or a number is skipped and named; the other one is still served.

CurseForge: POST /api/projects/<id>/upload-file on wow.curseforge.com, header X-Api-Token, parts "metadata" and "file",
one upload for each game; the numbers of the game versions come from /api/game/versions there.
Wago: POST https://addons.wago.io/api/projects/<id>/version, header Authorization: Bearer, parts "metadata" and "file";
supported_retail_patches for one zip, supported_forever_patches for the other.

What was sent is kept in .release/stores.log (git-ignored), so the same file is not sent twice unless --force is given.
A failed upload prints "STORES FAILED" with the reason and the exit code stays 0: it never undoes a release.
"""
import argparse
import datetime
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
import uuid
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
NAME = "Vortex UI"
LOG = ROOT / ".release" / "stores.log"
OUT = ROOT / ".release" / "stores"
AGENT = "VortexUI-stores/1.0"
CURSE = "https://wow.curseforge.com/api"
WAGO = "https://addons.wago.io/api"
# game -> (the TOC that names its interface, the words CurseForge uses for its kind of game version, Wago's name for the game)
GAMES = {
    "Retail": ("Vortex_UI.toc", ("retail",), "retail"),
    "Forever": ("Vortex_UI_Forever.toc", ("forever",), "forever"),
}
SITE_GAME = {"Retail": "Retail", "Forever": "WoW Forever"}
MAX_ZIP = 100 * 1024 * 1024  # Wago's limit
FIRST = (2, 4, 1)  # the pages are Vortex UI's own from this version on; older tags name pages that are not


class Stop(Exception):
    """Nothing is sent: the release is not what this tool may upload."""


def git(*args):
    return subprocess.run(["git"] + list(args), cwd=ROOT, capture_output=True, text=True)


def at_tag(tag, path):
    out = git("show", "%s:%s" % (tag, path))
    if out.returncode != 0:
        raise Stop("%s has no %s" % (tag, path))
    return out.stdout


def secret(name):
    value = os.environ.get(name)
    if value and value.strip():
        return value.strip()
    path = ROOT / ".env"
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            m = re.match(r"\s*%s\s*=\s*(\S+)" % re.escape(name), line)
            if m:
                return m.group(1).strip().strip('"').strip("'")
    return None


def patch_of(interface):
    """120107 -> "12.1.7", 16001 -> "1.60.1": the game version a TOC's interface number stands for."""
    n = int(interface)
    return "%d.%d.%d" % (n // 10000, n // 100 % 100, n % 100)


def toc_facts(text):
    def field(key):
        m = re.search(r"^## %s:\s*(\S+)" % re.escape(key), text, re.M)
        return m.group(1) if m else None
    interfaces = re.search(r"^## Interface:\s*(.+)$", text, re.M)
    return {
        "version": field("Version"),
        "curse": field("X-Curse-Project-ID"),
        "wago": field("X-Wago-ID"),
        "patches": [patch_of(i) for i in re.findall(r"\d+", interfaces.group(1))] if interfaces else [],
    }


def changelog(changes, version):
    """That version's part of CHANGES.md, as the players read it on GitHub: headings and lines, without the day marks."""
    m = re.search(r"^## %s \([^)]*\)\n(.*?)(?=^## |\Z)" % re.escape(version), changes, re.M | re.S)
    if not m:
        raise Stop("CHANGES.md has no part for %s" % version)
    text = m.group(1).strip()
    return re.sub(r"(?<=\*\*) \(\d+ \w+\)", "", text)


def tested(sha):
    note = git("notes", "--ref=prepush", "show", sha)
    return note.returncode == 0 and note.stdout.strip() == "ok"


def contents(path):
    """What a zip holds, whatever packed it: every name with its checksum and size. Two packers squeeze differently."""
    with zipfile.ZipFile(path) as z:
        rows = sorted("%s %08x %d" % (i.filename, i.CRC, i.file_size) for i in z.infolist())
    return hashlib.sha256("\n".join(rows).encode("utf-8")).hexdigest()


def github_repo():
    url = git("remote", "get-url", "origin").stdout.strip()
    m = re.search(r"github\.com[:/]+([^/]+)/([^/]+?)(?:\.git)?/?$", url)
    return "%s/%s" % (m.group(1), m.group(2)) if m else None


def fetch(url, path, timeout=120):
    """Into <path>.part until it is whole: a run that is cut off leaves what it has, and the next one goes on from there."""
    part = path.with_name(path.name + ".part")
    have = part.stat().st_size if part.exists() else 0
    headers = {"User-Agent": AGENT, "Accept": "application/octet-stream"}
    if have:
        headers["Range"] = "bytes=%d-" % have
    try:
        r = urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=timeout)
    except urllib.error.HTTPError as e:
        if e.code != 416:  # (nothing left to send: the part is whole, or not of this file; its contents are compared later)
            raise
        part.replace(path)
        return
    with r, open(part, "ab" if r.status == 206 else "wb") as f:
        shutil.copyfileobj(r, f, 1 << 16)
        whole = r.headers.get("Content-Length")
    if whole and part.stat().st_size != int(whole) + (have if r.status == 206 else 0):
        raise OSError("the download was cut off")
    part.replace(path)


def released(tag, zips):
    """The same zips as GitHub hands out for the tag, where they hold what was packed here: { game: note }.

    A game whose released zip holds something else stops everything. A release that cannot be fetched leaves the zip
    packed here in place, and says so."""
    notes = {}
    repo = github_repo()
    try:
        if not repo:
            raise OSError("origin is not on GitHub")
        _, release = call("https://api.github.com/repos/%s/releases/tags/%s" % (repo, tag), {}, timeout=40)
        assets = {a["name"]: (a["browser_download_url"], a.get("size")) for a in release.get("assets", [])} \
            if isinstance(release, dict) else {}
    except Exception as e:
        return {game: "packed here; the GitHub release could not be asked (%s)" % why(e) for game in zips}
    for game, z in zips.items():
        url, size = assets.get(z["path"].name) or (None, None)
        if not url:
            raise Stop("the GitHub release %s has no %s" % (tag, z["path"].name))
        theirs = z["path"].with_name("github-" + z["path"].name)
        try:
            # a copy an earlier run fetched whole is used again (2 Jan 2027: GitHub handed the files out at 100 KB/s, three
            # minutes each, and a run that is cut off began anew); what it holds is compared below like a fresh one
            if not (size and theirs.exists() and theirs.stat().st_size == size):
                fetch(url, theirs)
        except Exception as e:
            notes[game] = "packed here; GitHub's copy could not be fetched (%s)" % why(e)
            continue
        if contents(theirs) != contents(z["path"]):
            raise Stop("%s on GitHub does not hold the files of %s" % (z["path"].name, tag))
        data = theirs.read_bytes()
        z.update(path=theirs, size=len(data), sha256=hashlib.sha256(data).hexdigest(), name=z["path"].name)
        notes[game] = "GitHub's own file, the same files inside as packed here from the tag"
    return notes


def package(tag, version):
    out = OUT / version
    run = subprocess.run([sys.executable, str(ROOT / "tools" / "package.py"), "--out", str(out), "--ref", tag],
                         cwd=ROOT, capture_output=True, text=True)
    if run.returncode != 0:
        raise Stop("tools/package.py failed: " + (run.stderr or run.stdout).strip()[-300:])
    zips = {}
    for game in GAMES:
        path = out / ("Vortex_UI-%s-%s.zip" % (version, game))
        if not path.exists():
            raise Stop("no zip for %s at %s" % (game, path))
        data = path.read_bytes()
        if len(data) > MAX_ZIP:
            raise Stop("%s is larger than 100 MB" % path.name)
        zips[game] = {"path": path, "name": path.name, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()}
    return zips


def multipart(metadata, path, name=None):
    boundary = "----vortexui" + uuid.uuid4().hex
    head = ("--%s\r\nContent-Disposition: form-data; name=\"metadata\"\r\nContent-Type: application/json\r\n\r\n%s\r\n"
            "--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"%s\"\r\nContent-Type: application/zip\r\n\r\n"
            % (boundary, json.dumps(metadata, ensure_ascii=False), boundary, name or path.name)).encode("utf-8")
    body = head + path.read_bytes() + ("\r\n--%s--\r\n" % boundary).encode("ascii")
    return body, "multipart/form-data; boundary=" + boundary


def call(url, headers, body=None, content_type=None, timeout=180):
    headers = dict(headers, **{"User-Agent": AGENT, "Accept": "application/json"})
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=body, headers=headers, method="POST" if body is not None else "GET")
    with urllib.request.urlopen(req, timeout=timeout) as r:
        text = r.read().decode("utf-8", "replace")
        try:
            return r.status, json.loads(text)
        except ValueError:
            return r.status, text[:200]


def why(error):
    """A failure in words, without anything a key could hide in."""
    if isinstance(error, urllib.error.HTTPError):
        try:
            said = error.read().decode("utf-8", "replace")[:300]
        except Exception:
            said = ""
        return "HTTP %d %s" % (error.code, " ".join(said.split()))
    return type(error).__name__


# ---------------------------------------------------------------- CurseForge
def curse_versions(key):
    """{ patch: [ { id, kind } ] } from the site's own list; kind is the name of the version's type, lower case."""
    _, types = call(CURSE + "/game/version-types", {"X-Api-Token": key}, timeout=40)
    kinds = {t["id"]: (t.get("name") or t.get("slug") or "").lower() for t in types if isinstance(t, dict)}
    _, versions = call(CURSE + "/game/versions", {"X-Api-Token": key}, timeout=40)
    out = {}
    for v in versions:
        if isinstance(v, dict) and v.get("name"):
            out.setdefault(v["name"], []).append({"id": v["id"], "kind": kinds.get(v.get("gameVersionTypeID"), "")})
    return out


def curse_version_id(known, patch, words):
    """The one number for a patch of a game. Several games can have a version of the same name: the kind decides."""
    found = known.get(patch, [])
    mine = [v for v in found if any(w in v["kind"] for w in words)]
    pick = mine or (found if len(found) == 1 else [])
    if len(pick) != 1:
        raise Stop("CurseForge knows %d game versions named %s for %s" % (len(mine or found), patch, "/".join(words)))
    return pick[0]["id"]


def curse_metadata(version, game, notes, version_id, hold):
    data = {
        "changelog": notes,
        "changelogType": "markdown",
        "displayName": "%s %s, %s" % (NAME, version, SITE_GAME[game]),
        "gameVersions": [version_id],
        "releaseType": "release",
    }
    if hold:
        data["isMarkedForManualRelease"] = True
    return data


# ---------------------------------------------------------------- Wago
def wago_label(version, game):
    return version if game == "Retail" else "%s %s" % (version, game)


def wago_metadata(version, game, notes, patch):
    return {"label": wago_label(version, game), "stability": "stable", "changelog": notes,
            "supported_%s_patches" % GAMES[game][2]: [patch]}


def wago_known():
    """The patches Wago knows for each kind of game (no key needed), or None when it cannot be asked."""
    try:
        _, data = call(WAGO + "/data/game", {}, timeout=30)
        return data.get("patches") if isinstance(data, dict) else None
    except Exception:
        return None


# ---------------------------------------------------------------- the log
def sent_before(site, version, game):
    if not LOG.exists():
        return None
    for line in LOG.read_text(encoding="utf-8").splitlines():
        parts = line.split("\t")
        if parts[:3] == [site, version, game]:
            return line
    return None


def remember(site, version, game, sha256, answer):
    LOG.parent.mkdir(parents=True, exist_ok=True)
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    with LOG.open("a", encoding="utf-8") as f:
        f.write("\t".join([site, version, game, sha256, str(answer), stamp]) + "\n")


def show(title, metadata):
    shown = dict(metadata)
    lines = shown["changelog"].splitlines()
    shown["changelog"] = "<%d lines, %d characters; the first: %s>" % (len(lines), len(metadata["changelog"]), lines[0] if lines else "")
    print("    " + title)
    for line in json.dumps(shown, indent=2, ensure_ascii=False).splitlines():
        print("      " + line)


def plan(tag):
    """Everything about the release that is known without asking a site."""
    sha = git("rev-parse", "--verify", "--quiet", tag + "^{commit}")
    if sha.returncode != 0:
        raise Stop("there is no tag %s here" % tag)
    sha = sha.stdout.strip()
    facts = {game: toc_facts(at_tag(tag, toc)) for game, (toc, _, _) in GAMES.items()}
    version = facts["Retail"]["version"]
    if not version or tag.lstrip("v") != version:
        raise Stop("%s names version %s in its TOC" % (tag, version))
    if tuple(int(n) for n in re.findall(r"\d+", version)[:3]) < FIRST:
        raise Stop("%s is older than %s, the first version that belongs on these pages" % (version, ".".join(map(str, FIRST))))
    released = git("ls-remote", "--tags", "origin", tag)
    if released.returncode != 0:
        print("stores: GitHub could not be asked whether %s is released there (no network to it from here)" % tag)
    elif sha not in released.stdout:
        raise Stop("%s is not on GitHub at %s: release it there first" % (tag, sha[:8]))
    for game, f in facts.items():
        if f["version"] != version or len(f["patches"]) != 1:
            raise Stop("the %s TOC at %s has version %s and interfaces %s" % (game, tag, f["version"], f["patches"]))
    if not tested(sha):
        raise Stop("the full local test has not passed on %s (%s): no note of tools/test.py for it here" % (tag, sha[:8]))
    return {
        "tag": tag, "sha": sha, "version": version,
        "curse": facts["Retail"]["curse"], "wago": facts["Retail"]["wago"],
        "patch": {game: f["patches"][0] for game, f in facts.items()},
        "notes": changelog(at_tag(tag, "CHANGES.md"), version),
    }


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--tag", required=True, help="the released tag, e.g. v2.4.1")
    ap.add_argument("--dry-run", action="store_true", help="show everything and send nothing")
    ap.add_argument("--hold", action="store_true", help="CurseForge: approved files wait until you release them by hand")
    ap.add_argument("--only", choices=("curseforge", "wago"), help="one site alone")
    ap.add_argument("--force", action="store_true", help="send a file again although the log has it")
    a = ap.parse_args(argv)

    try:
        p = plan(a.tag)
        zips = package(p["tag"], p["version"])
        origin = released(p["tag"], zips)
    except Stop as e:
        print("stores: stopped, nothing was sent: %s" % e)
        return 1
    print("%s %s, tag %s at %s, full test passed on it" % (NAME, p["version"], p["tag"], p["sha"][:8]))
    for game, z in zips.items():
        print("  %-8s %s  %.1f MB  sha256 %s  for game version %s" % (game, z["name"], z["size"] / 1e6, z["sha256"], p["patch"][game]))
        print("  %-8s %s" % ("", origin[game]))
    print("  changelog: %d lines from CHANGES.md at the tag" % len(p["notes"].splitlines()))
    if a.dry_run:
        print("DRY RUN: nothing is sent. The changelog every file carries:")
        for line in p["notes"].splitlines():
            print("    | " + line)

    keys = {"curseforge": secret("CF_API_KEY"), "wago": secret("WAGO_API_TOKEN")}
    numbers = {"curseforge": p["curse"], "wago": p["wago"]}
    failed = False
    for site in ("curseforge", "wago"):
        if a.only and a.only != site:
            continue
        key, number = keys[site], numbers[site]
        print()
        print("%s: project %s, key %s" % (site, number or "none in the TOC", "found" if key else "not found"))
        if not number:
            print("  skipped: the TOC at the tag names no project for it")
            continue
        if not key and not a.dry_run:
            print("  skipped: no key (%s in the environment or .env)" % ("CF_API_KEY" if site == "curseforge" else "WAGO_API_TOKEN"))
            continue
        known = None
        try:
            if site == "curseforge":
                print("  to: POST %s/projects/%s/upload-file" % (CURSE, number))
                known = curse_versions(key) if key else None
                if not key:
                    print("  the numbers of the game versions are asked from CurseForge with the key; without it they are not known here")
            else:
                print("  to: POST %s/projects/%s/version" % (WAGO, number))
                known = wago_known()
                if known is None:
                    print("  Wago's list of patches could not be asked from here; the patches are sent as the TOC names them")
                else:
                    print("  Wago knows: %s" % (", ".join("%s (%s)" % (p["patch"][g], GAMES[g][2]) for g in GAMES
                                                           if p["patch"][g] in (known.get(GAMES[g][2]) or [])) or "neither patch"))
        except Exception as e:
            print("STORES FAILED: %s did not give its game versions: %s" % (site, why(e)))
            failed = True
            continue
        for game, z in zips.items():
            patch = p["patch"][game]
            before = sent_before(site, p["version"], game)
            try:
                if site == "curseforge":
                    version_id = curse_version_id(known, patch, GAMES[game][1]) if known is not None else "<number of %s>" % patch
                    metadata = curse_metadata(p["version"], game, p["notes"], version_id, a.hold)
                    url, headers = "%s/projects/%s/upload-file" % (CURSE, number), {"X-Api-Token": key}
                else:
                    kind = GAMES[game][2]
                    if known is not None and patch not in (known.get(kind) or []):
                        raise Stop("Wago does not know patch %s for %s" % (patch, kind))
                    metadata = wago_metadata(p["version"], game, p["notes"], patch)
                    url, headers = "%s/projects/%s/version" % (WAGO, number), {"Authorization": "Bearer %s" % key}
            except Stop as e:
                print("STORES FAILED: %s, %s: %s" % (site, game, e))
                failed = True
                continue
            show("%s: %s" % (game, z["name"]), metadata)
            if before and not a.force:
                print("      already sent (%s); --force sends it again" % before.split("\t")[-1])
                continue
            if a.dry_run:
                print("      would be sent now" + (" (again)" if before else ""))
                continue
            try:
                body, content_type = multipart(metadata, z["path"], z["name"])
                status, answer = call(url, headers, body, content_type)
            except Exception as e:
                print("STORES FAILED: %s, %s: %s" % (site, game, why(e)))
                failed = True
                continue
            file_id = answer.get("id") if isinstance(answer, dict) else None
            remember(site, p["version"], game, z["sha256"], file_id or status)
            print("      sent: HTTP %d%s" % (status, ", file %s" % file_id if file_id else ""))
    if failed:
        print("\nSTORES FAILED for at least one file (see above). The release itself stands; run this again for what is missing.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
