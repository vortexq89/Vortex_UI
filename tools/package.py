#!/usr/bin/env python3
"""Packs what players download, one zip for each game, from the last commit (never from the working folder):

  python3 tools/package.py --out DIR [--ref v2.4.1]     (--ref: a tag or commit in place of the last commit)

What stays out and which folder stands next to Vortex_UI is read from .pkgmeta, as CurseForge's packager does. A folder without a
<name>_Forever.toc is not for WoW Forever and is left out of its zip. The same commit always gives the same zip.

The files a TOC lists between "# lazy" and "# lazy end" go in as text: their code as one long string that Core/Lazy.lua compiles when
it is first needed (tools/check_lazy.py reads every one of them back).
"""
import argparse
import hashlib
import io
import pathlib
import re
import subprocess
import sys
import tarfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAIN = "Vortex_UI"


def committed(ref):
    data = subprocess.run(["git", "archive", "--format=tar", ref], cwd=ROOT, check=True, capture_output=True).stdout
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        return {m.name: tar.extractfile(m).read() for m in tar if m.isfile()}


def rules(ref):
    """What stays out and what stands beside Vortex_UI, as that commit said it."""
    text = subprocess.run(["git", "show", ref + ":.pkgmeta"], cwd=ROOT, check=True, capture_output=True).stdout.decode("utf-8")
    moved = re.findall(r"^  %s/(\S+): (\S+)$" % MAIN, text, re.M)
    ignored = re.findall(r"^  - (\S+)$", text.split("\nignore:\n")[1], re.M)
    return dict(moved), set(ignored) | {".pkgmeta"}


def lazy_units(files, beside):
    """{file: unit} of the files between "# lazy" and "# lazy end" of the TOCs; a unit is the file's path from the AddOns folder."""
    lazy, plain = {}, set()
    for toc, data in files.items():
        if not toc.endswith(".toc"):
            continue
        folder, inside = toc.rpartition("/")[0], False
        for line in data.decode("utf-8").splitlines():
            line = line.strip()
            if line in ("# lazy", "# lazy end"):
                if inside == (line == "# lazy"):
                    sys.exit(f"package: {toc}: '{line}' where the other one was expected")
                inside = line == "# lazy"
            elif line and not line.startswith("#"):
                name = (folder + "/" if folder else "") + line.replace("\\", "/")
                if inside:
                    lazy[name] = name if name.split("/")[0] in beside else f"{MAIN}/{name}"
                else:
                    plain.add(name)
        if inside:
            sys.exit(f"package: {toc}: '# lazy' without '# lazy end'")
    both = plain & set(lazy)
    if both:
        sys.exit("package: lazy in one TOC and not in another: " + ", ".join(sorted(both)))
    return lazy


def as_text(unit, source):
    """A lazy unit's file as players get it: the code as one long string for Lazy:Text, which gets the file's own arguments too."""
    code = source.decode("utf-8").replace("\r\n", "\n")
    if code.startswith("\ufeff") or "\r" in code or "\0" in code:
        sys.exit(f"package: {unit}: a byte order mark, a lone carriage return or a zero byte, which a long string does not keep")
    level = 1  # (never [[ ]]: code is full of both)
    while "]" + "=" * level + "]" in code:
        level += 1
    return f'local _, ns = ...\nns.Lazy:Text("{unit}", [{"=" * level}[\n{code}]{"=" * level}], ...)\n'.encode("utf-8")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", required=True, type=pathlib.Path)
    ap.add_argument("--ref", default="HEAD", help="a tag or commit to pack in place of the last commit")
    args = ap.parse_args()
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    moved, ignored = rules(args.ref)
    files = {name: data for name, data in committed(args.ref).items() if name.split("/")[0] not in ignored}
    versions = {re.search(rb"^## Version: (\S+)", data, re.M).group(1).decode() for name, data in files.items() if name.endswith(".toc")}
    if len(versions) != 1:
        sys.exit("package: the TOC files name more than one version: " + ", ".join(sorted(versions)))
    beside = {name.split("/")[0] for name in files if re.match(r"(Vortex_UI_\w+|Phoenix_UI)/", name)}
    if beside != set(moved):
        sys.exit("package: .pkgmeta does not name the same folders as the repository: " + ", ".join(sorted(beside ^ set(moved))))
    for name, unit in lazy_units(files, set(moved)).items():
        files[name] = as_text(unit, files[name])
    for game in ("Retail", "Forever"):
        path = out / f"{MAIN}-{versions.copy().pop()}-{game}.zip"
        count = 0
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for name in sorted(files):
                top = name.split("/")[0]
                if game == "Forever" and top in moved and f"{top}/{top}_Forever.toc" not in files:
                    continue
                info = zipfile.ZipInfo(name if top in moved else f"{MAIN}/{name}", (2026, 1, 1, 0, 0, 0))
                info.compress_type, info.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
                z.writestr(info, files[name])
                count += 1
        print(f"{path.name}  {count} files  {path.stat().st_size / 1e6:.1f} MB  sha256 {hashlib.sha256(path.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
