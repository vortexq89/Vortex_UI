#!/usr/bin/env python3
"""Vortex UI's tests. They run here, on this machine; GitHub only stores the code (no Actions).

  python3 tools/test.py            everything, both games (before a push or an install)
  python3 tools/test.py --quick    the same without the long write-every-setting loop (while working)
  python3 tools/test.py retail     one game only (retail | forever)
  python3 tools/test.py --only luacheck,api     some checks only: syntax luacheck api ids locales comments boxes whatsnew stores lazy
                                                simc screen pages samples windows smoke journey

  python3 tools/test.py --fresh    everything again, also what has passed on this very commit

A run that was cut off goes on where it stopped: what passed on a clean work tree is remembered for exactly that commit
(.git/vui-tests), so only the rest is run. Any other commit, or a change in the tree, starts from nothing.

Per game: luacheck with that client's generated std, check_api and check_ids against that client's data, and the
smoke harness booted as that client, split in parts that run side by side (one job per processor). Prints one line
per check and the output of the ones that fail; exit code 1 if any fails. A full pass on a clean work tree writes
the git note the pre-push hook looks for (refs/notes/prepush).
Needs lua5.1, luac5.1, luacheck and python3 (on the owner's PC: `. ../pctools/linux/env.sh` first).
"""
import concurrent.futures
import json
import os
import pathlib
import shutil
import subprocess
import sys
import threading
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
STD = {"retail": "lua51+wow", "forever": "lua51+wowf"}
CHECKS = ("syntax", "luacheck", "api", "ids", "locales", "comments", "boxes", "whatsnew", "stores", "lazy", "simc", "screen", "pages",
          "samples", "windows", "smoke", "journey")
PARTS = ("sets", "rest", "layout")


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def clean(head):
    return not git("status", "--porcelain", "--untracked-files=no") and git("rev-parse", "HEAD") == head


def memory(head):
    """The file that remembers what passed on this commit (a worktree's own .git folder, never part of the code)."""
    return pathlib.Path(ROOT, git("rev-parse", "--git-dir")) / "vui-tests" / f"{head}.json"


def recall(path):
    try:
        return set(json.loads(path.read_text()))
    except (OSError, ValueError):
        return set()


def lua_files():
    out = git("ls-files", "*.lua") + "\n" + git("ls-files", "-o", "--exclude-standard", "*.lua")
    return [f for f in out.splitlines() if f and (ROOT / f).exists()]


def jobs(games, only, quick):
    """(name, command, extra environment), the longest first so the processors stay busy to the end."""
    py, lua = sys.executable, ["lua5.1", "tools/smoke/harness.lua", "."]
    smoke, short = [], []
    if "smoke" in only:
        for part in PARTS:
            if quick and part == "sets":
                continue
            smoke += [(f"smoke {part}", g, [*lua, g], {"VUI_PART": part}) for g in games]
        short.append(("smoke core only", "retail", lua, {"VUI_NOPLUGINS": "1"}))
        # (the lazy files run as they load, as they do for somebody who cloned the repository in place of a package)
        short += [("smoke as cloned", g, [*lua, g], {"VUI_PART": "layout", "VUI_EAGER": "1"}) for g in games]
        # (each lazy unit used before the next is compiled, in the order of the TOC and against it: none may need another)
        short += [(f"smoke alone {way}", g, [*lua, g], {"VUI_ALONE": way}) for g in games for way in ("forward", "reverse")]
    if "journey" in only and not quick:
        smoke += [("journey", g, [py, "tools/journey.py", g], {}) for g in games]
    if "windows" in only and not quick:  # (skips itself without the reference checkouts)
        smoke += [("windows", g, [py, "tools/windows.py", g, "--check"], {}) for g in games]
    if "samples" in only and not quick and "retail" in games:  # (the samples of WoW Forever are the same code)
        some = "GroupFrames,NamePlates,CastBars"  # (about half of the work)
        smoke += [("samples " + how[2:], "retail", [py, "tools/follow.py", "retail", how, some], {}) for how in ("--pages", "--but")]
    if "pages" in only and not quick:
        smoke += [("pages", g, [py, "tools/pages.py", g], {}) for g in games]
    for g in games:
        if "luacheck" in only:
            short.append(("luacheck", g, ["luacheck", "-q", "--no-color", "--std", STD[g], "."], {}))
        if "api" in only:
            short.append(("api", g, [py, "tools/check_api.py"], {}))
        if "screen" in only:
            short.append(("screen", g, [py, "tools/screen.py", g], {}))
        if "ids" in only:
            short.append(("ids", g, [py, "tools/check_ids.py"], {}))
    if "locales" in only:
        short.append(("locales", "both", [py, "tools/check_locales.py"], {}))
    if "comments" in only:
        short.append(("comments", "both", [py, "tools/check_comments.py"], {}))
    if "boxes" in only:  # (every frame a module puts on the screen has a Layout box or a reason)
        short.append(("boxes", "both", [py, "tools/check_layout.py"], {}))
    if "whatsnew" in only:
        short.append(("whatsnew", "both", [py, "tools/gen_changelog.py", "--check"], {}))
    if "stores" in only:  # (the uploader for CurseForge and Wago, without a network)
        short.append(("stores", "both", [py, "tools/stores_test.py"], {}))
    if "lazy" in only:  # (what the packages hold as text is the code of the files, and compiles)
        short.append(("lazy", "both", [py, "tools/check_lazy.py"], {}))
    if "simc" in only:  # (the Sim export against the SimulationCraft addon's own code, in one made-up game)
        short.append(("simc data", "retail", [py, "tools/sync/simc_export.py", "--check"], {}))
        short.append(("simc parity", "retail", ["lua5.1", "tools/sync/simc_parity.lua", "."], {}))
    if "syntax" in only:
        short.append(("syntax", "both", ["luac5.1", "-p", *lua_files()], {}))
    return short + smoke if quick else smoke + short


def big(job):
    """The part of the harness that needs more than 3 GB by its end: two of them side by side are more than an 8 GB machine has
    (2 Jan 2027: the system ended one of them, and it looked like a failed test)."""
    return job[0] == "smoke rest"


def in_turn(todo):
    """A function that runs the next job of the list and returns its result; a big one waits until no other big one runs."""
    left, lock, busy = list(todo), threading.Condition(), [False]

    def step():
        with lock:
            while True:
                job = next((j for j in left if not (big(j) and busy[0])), None)
                if job:
                    break
                lock.wait()
            left.remove(job)
            mine = big(job)
            busy[0] = busy[0] or mine
        try:
            return run(job)
        finally:
            if mine:
                with lock:
                    busy[0] = False
                    lock.notify_all()
    return step


def run(job):
    name, game, cmd, extra = job
    env = dict(os.environ, **extra)
    if game != "both":
        env["VUI_FLAVOR"] = game
    start = time.time()
    r = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True)
    lines = (r.stdout + r.stderr).strip().splitlines()
    ok = r.returncode == 0
    if name.startswith(("smoke", "journey", "screen", "pages", "samples", "windows")):  # a harness that dies early must not count as a pass
        ok = ok and any(", 0 errors" in line for line in lines)
    if r.returncode < 0:
        lines.append(f"ended by the system (signal {-r.returncode}; 9: out of memory), not by a test")
    return name, game, ok, time.time() - start, lines


def main():
    args = sys.argv[1:]
    if "-h" in args or "--help" in args:
        print(__doc__)
        return 0
    quick = "--quick" in args
    only = CHECKS
    if "--only" in args:
        only = tuple(args[args.index("--only") + 1].split(","))
        unknown = set(only) - set(CHECKS)
        if unknown:
            sys.exit("unknown check: " + ", ".join(sorted(unknown)))
    games = [a for a in args if a in STD] or list(STD)
    missing = [t for t in ("lua5.1", "luac5.1", "luacheck") if not shutil.which(t)]
    if missing:
        print("not installed: " + ", ".join(missing))
        return 2
    head, start, bad = git("rev-parse", "HEAD"), time.time(), []
    path, todo = memory(head), jobs(games, only, quick)
    done = recall(path) if clean(head) and "--fresh" not in args else set()
    if any(f"{j[1]} {j[0]}" in done for j in todo):
        todo = [j for j in todo if f"{j[1]} {j[0]}" not in done]
        print(f"going on with this commit: {len(done)} checks passed before, {len(todo)} to run", flush=True)
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 1) as pool:
        step = in_turn(todo)
        for future in concurrent.futures.as_completed([pool.submit(step) for _ in todo]):
            name, game, ok, took, lines = future.result()
            print(f"{'ok  ' if ok else 'FAIL'} {game:8} {name:16} {took:5.0f}s  {(lines or [''])[-1]}", flush=True)
            if not ok:  # every failure of the part, not only its last line (29 Dec: a second failing test stood unseen)
                for line in lines[-41:-1]:
                    print(f"     {line}", flush=True)
            if ok and clean(head):
                done.add(f"{game} {name}")
                path.parent.mkdir(exist_ok=True)
                path.write_text(json.dumps(sorted(done)))
            if not ok:
                bad.append(f"{name} ({game})")
                print("\n".join("     " + line for line in lines[-25:]), flush=True)
    print(f"\n{'FAILED: ' + ', '.join(bad) if bad else 'all passed'} in {time.time() - start:.0f}s")
    if bad:
        return 1
    if quick or set(only) != set(CHECKS) or len(games) != len(STD):
        return 0
    if not clean(head):
        print("the work tree has uncommitted changes: no push note written")
        return 0
    note = subprocess.run(["git", "notes", "--ref=prepush", "add", "-f", "-m", "ok", head], cwd=ROOT, capture_output=True, text=True)
    if note.returncode:
        print("could not write the push note: " + note.stderr.strip())
        return 1
    print(f"push note written for {head[:8]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
