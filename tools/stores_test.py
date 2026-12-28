#!/usr/bin/env python3
"""Checks tools/stores.py without a network and without a key: what it would send, and that a dry run sends nothing.

    python3 tools/stores_test.py
"""
import contextlib
import io
import json
import pathlib
import sys
import tempfile
import zipfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import stores  # noqa: E402

NOTES = "### Fixed\n- **One thing** is right now."
CHANGES = "# Vortex UI changelog\n\n## 9.9.9 (1 Jan 2027)\n\n### Fixed\n- **One thing** (1 Jan) is right now.\n\n## 9.9.8 (1 Jan 2027)\n\n### New\n- x\n"
TOC = "## Interface: 120107\n## Version: 9.9.9\n## X-Curse-Project-ID: 111\n## X-Wago-ID: abc\n"


def said(fn, *args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = fn(*args)
    return code, out.getvalue()


def main():
    assert stores.patch_of("120107") == "12.1.7" and stores.patch_of("16001") == "1.60.1", "interface numbers"
    facts = stores.toc_facts(TOC)
    assert facts == {"version": "9.9.9", "curse": "111", "wago": "abc", "patches": ["12.1.7"]}, facts
    assert stores.changelog(CHANGES, "9.9.9") == NOTES, stores.changelog(CHANGES, "9.9.9")
    try:
        stores.changelog(CHANGES, "1.0.0")
        raise AssertionError("a version without notes was accepted")
    except stores.Stop:
        pass

    # several games have a version of the same name: the kind of the version decides, and a doubt stops
    known = {"12.1.7": [{"id": 7, "kind": "retail"}, {"id": 8, "kind": "something else"}], "1.60.1": [{"id": 9, "kind": "wow forever"}],
             "3.0.0": [{"id": 1, "kind": "a"}, {"id": 2, "kind": "b"}]}
    assert stores.curse_version_id(known, "12.1.7", ("retail",)) == 7 and stores.curse_version_id(known, "1.60.1", ("forever",)) == 9
    for patch in ("3.0.0", "4.0.0"):
        try:
            stores.curse_version_id(known, patch, ("retail",))
            raise AssertionError("a game version in doubt was accepted: " + patch)
        except stores.Stop:
            pass
    held = stores.curse_metadata("9.9.9", "Forever", NOTES, 9, True)
    assert held["isMarkedForManualRelease"] is True and held["gameVersions"] == [9] and held["releaseType"] == "release"
    assert held["displayName"] == "Vortex UI 9.9.9, WoW Forever" and held["changelogType"] == "markdown"
    assert "isMarkedForManualRelease" not in stores.curse_metadata("9.9.9", "Retail", NOTES, 7, False)
    wago = stores.wago_metadata("9.9.9", "Forever", NOTES, "1.60.1")
    assert wago == {"label": "9.9.9 Forever", "stability": "stable", "changelog": NOTES, "supported_forever_patches": ["1.60.1"]}, wago
    assert stores.wago_metadata("9.9.9", "Retail", NOTES, "12.1.7")["label"] == "9.9.9"

    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        zips = {}
        for game in stores.GAMES:
            path = tmp / ("Vortex_UI-9.9.9-%s.zip" % game)
            with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
                z.writestr("Vortex_UI/%s.lua" % game, "-- %s\n" % game * 40)
            zips[game] = {"path": path, "name": path.name, "size": path.stat().st_size, "sha256": "0" * 64}
        body, kind = stores.multipart({"label": "9.9.9"}, zips["Retail"]["path"])
        boundary = kind.split("boundary=")[1].encode()
        assert body.count(b"--" + boundary) == 3 and body.endswith(b"--" + boundary + b"--\r\n"), "the form has two parts"
        assert b'name="metadata"' in body and b'{"label": "9.9.9"}' in body and zips["Retail"]["path"].read_bytes() in body

        plan = {"tag": "v9.9.9", "sha": "f" * 40, "version": "9.9.9", "curse": "111", "wago": "abc",
                "patch": {"Retail": "12.1.7", "Forever": "1.60.1"}, "notes": NOTES}
        # the same files squeezed another way are the same contents; one changed file is not
        other = tmp / "other.zip"
        with zipfile.ZipFile(other, "w", zipfile.ZIP_STORED) as z:
            z.writestr("Vortex_UI/Retail.lua", "-- Retail\n" * 40)
        assert other.read_bytes() != zips["Retail"]["path"].read_bytes() and stores.contents(other) == stores.contents(zips["Retail"]["path"])
        with zipfile.ZipFile(other, "w", zipfile.ZIP_STORED) as z:
            z.writestr("Vortex_UI/Retail.lua", "-- retail\n" * 40)
        assert stores.contents(other) != stores.contents(zips["Retail"]["path"]), "a changed file went unnoticed"

        calls, keys, github = [], {}, {"assets": True, "bytes": None}
        stores.plan, stores.package = (lambda tag: dict(plan)), (lambda tag, version: {g: dict(z) for g, z in zips.items()})
        stores.github_repo = lambda: "someone/somewhere"

        def fetch(url, path, timeout=0):
            path.write_bytes(github["bytes"] or zips[url.rsplit("-", 1)[1][:-4]]["path"].read_bytes())
        stores.fetch = fetch
        stores.secret = lambda name: keys.get(name)
        stores.LOG = tmp / "stores.log"

        def call(url, headers, body=None, content_type=None, timeout=0):
            calls.append((url, dict(headers), body))
            if url.endswith("/game/version-types"):
                return 200, [{"id": 1, "name": "Retail"}, {"id": 2, "name": "WoW Forever"}]
            if url.endswith("/game/versions"):
                return 200, [{"id": 7, "gameVersionTypeID": 1, "name": "12.1.7"}, {"id": 9, "gameVersionTypeID": 2, "name": "1.60.1"}]
            if url.endswith("/data/game"):
                return 200, {"patches": {"retail": ["12.1.7"], "forever": ["1.60.1"]}}
            if "/releases/tags/" in url:
                return 200, {"assets": [{"name": z["name"], "browser_download_url": "https://x/" + z["name"]}
                                        for z in zips.values()] if github["assets"] else []}
            return 200, {"id": 4242}
        stores.call = call

        # a dry run without keys: everything is shown, nothing is sent, nothing is remembered
        code, text = said(stores.main, ["--tag", "v9.9.9", "--dry-run"])
        assert code == 0 and "DRY RUN" in text and text.count("would be sent now") == 4, text
        assert text.count("GitHub's own file") == 2, text
        # a GitHub release that holds other files, or lacks a zip: nothing goes anywhere
        github["bytes"] = other.read_bytes()
        code, text = said(stores.main, ["--tag", "v9.9.9", "--dry-run"])
        assert code == 1 and "does not hold the files of v9.9.9" in text, text
        github["bytes"], github["assets"] = None, False
        code, text = said(stores.main, ["--tag", "v9.9.9", "--dry-run"])
        assert code == 1 and "has no Vortex_UI-9.9.9-Retail.zip" in text, text
        github["assets"] = True
        calls.clear()
        assert not [c for c in calls if c[2] is not None] and not stores.LOG.exists(), "a dry run sent or remembered something"
        # without --dry-run and without keys both sites are skipped and named
        calls.clear()
        code, text = said(stores.main, ["--tag", "v9.9.9"])
        assert text.count("skipped: no key") == 2 and "CF_API_KEY" in text and "WAGO_API_TOKEN" in text, text
        assert not [c for c in calls if c[2] is not None], "something was sent without a key"
        # one key: that site is served, the other one skipped; the key is in the header and never in the words
        keys["WAGO_API_TOKEN"] = "wago-secret-token"
        calls.clear()
        code, text = said(stores.main, ["--tag", "v9.9.9", "--hold"])
        posts = [c for c in calls if c[2] is not None]
        assert len(posts) == 2 and all("addons.wago.io/api/projects/abc/version" in c[0] for c in posts), posts
        assert all(c[1]["Authorization"] == "Bearer wago-secret-token" for c in posts) and "wago-secret-token" not in text
        assert text.count("sent: HTTP 200, file 4242") == 2 and "skipped: no key (CF_API_KEY" in text, text
        assert len(stores.LOG.read_text().splitlines()) == 2
        # both keys: CurseForge gets its two files with the numbers of its own list, held back; Wago is not sent twice
        keys["CF_API_KEY"] = "curse-secret-key"
        calls.clear()
        code, text = said(stores.main, ["--tag", "v9.9.9", "--hold"])
        posts = [c for c in calls if c[2] is not None]
        assert len(posts) == 2 and all("wow.curseforge.com/api/projects/111/upload-file" in c[0] for c in posts), [c[0] for c in posts]
        assert all(c[1]["X-Api-Token"] == "curse-secret-key" for c in posts) and "curse-secret-key" not in text
        sent = [json.loads(c[2].split(b"\r\n\r\n")[1].split(b"\r\n--")[0]) for c in posts]
        assert sorted(m["gameVersions"][0] for m in sent) == [7, 9] and all(m["isMarkedForManualRelease"] for m in sent), sent
        assert text.count("already sent") == 2 and len(stores.LOG.read_text().splitlines()) == 4, text
        # a site that refuses: said so, the other files still go, and the exit code never stops a release
        def refuse(url, headers, body=None, content_type=None, timeout=0):
            if body is not None and "curseforge" in url:
                raise OSError("refused")
            return call(url, headers, body, content_type, timeout)
        stores.call = refuse
        calls.clear()
        code, text = said(stores.main, ["--tag", "v9.9.9", "--force"])
        assert code == 0 and text.count("STORES FAILED: curseforge") == 2 and text.count("sent: HTTP 200") == 2, text
    print("stores: 0 problems")


if __name__ == "__main__":
    main()
