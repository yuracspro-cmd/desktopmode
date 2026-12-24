#!/usr/bin/env python3
"""Собирает каталог Store (index.json) из готовых пакетов .dmapp.

Запуск (в CI):  python3 tools/build_store.py <каталог с .dmapp> [...] --out repo/store

Для каждого пакета копирует его файлы в <out>/apps/<id>/ и считает SHA-256.
Метаданные берутся из Info.plist пакета:
  DMAppId, DMAppName, DMAppVersion (или CFBundleVersion),
  DMAppSummary, DMAppAuthor, DMAppCategory, DMFeatured (показать на «Discover» крупно),
  DMRequires (минимальная версия DesktopMode)
"""
import argparse
import datetime
import hashlib
import json
import os
import plistlib
import re
import shutil
import sys

ID_RE = re.compile(r"^[a-z0-9][a-z0-9._-]{0,63}$")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sources", nargs="+", help="каталоги, где лежат *.dmapp")
    ap.add_argument("--out", required=True, help="куда писать каталог (например repo/store)")
    args = ap.parse_args()

    out = os.path.abspath(args.out)
    os.makedirs(os.path.join(out, "apps"), exist_ok=True)
    apps = []

    for src in args.sources:
        if not os.path.isdir(src):
            print("skip (not a directory):", src)
            continue
        for name in sorted(os.listdir(src)):
            if not name.endswith(".dmapp"):
                continue
            bundle = os.path.join(src, name)
            plist_path = os.path.join(bundle, "Info.plist")
            if not os.path.isfile(plist_path):
                sys.exit("no Info.plist in " + bundle)
            with open(plist_path, "rb") as f:
                info = plistlib.load(f)

            app_id = info.get("DMAppId") or info.get("CFBundleIdentifier") or ""
            if not ID_RE.match(app_id):
                sys.exit("bad app id %r in %s" % (app_id, bundle))

            dest = os.path.join(out, "apps", app_id)
            if os.path.exists(dest):
                shutil.rmtree(dest)
            shutil.copytree(bundle, dest)

            files = []
            for root, _dirs, names in os.walk(dest):
                for fn in sorted(names):
                    if fn == ".DS_Store":
                        continue
                    full = os.path.join(root, fn)
                    rel = os.path.relpath(full, dest).replace(os.sep, "/")
                    files.append({"path": rel, "sha256": sha256(full)})
            files.sort(key=lambda x: x["path"])

            entry = {
                "id": app_id,
                "name": info.get("DMAppName") or info.get("CFBundleDisplayName") or info.get("CFBundleName") or app_id,
                "version": str(info.get("DMAppVersion") or info.get("CFBundleVersion") or "0"),
                "summary": info.get("DMAppSummary", ""),
                "author": info.get("DMAppAuthor", ""),
                "category": info.get("DMAppCategory", "Apps"),
                "featured": bool(info.get("DMFeatured", False)),
                "base": "apps/%s/" % app_id,
                "files": files,
            }
            if info.get("DMRequires"):
                entry["requires"] = str(info["DMRequires"])
            if os.path.isfile(os.path.join(dest, "icon.png")):
                entry["icon"] = "icon.png"
            apps.append(entry)
            print("added %s %s (%d files)" % (app_id, entry["version"], len(files)))

    apps.sort(key=lambda a: a["name"].lower())
    index = {
        "version": 1,
        "generated": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "apps": apps,
    }
    with open(os.path.join(out, "index.json"), "w", encoding="utf-8") as f:
        json.dump(index, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("catalog: %d apps -> %s" % (len(apps), os.path.join(out, "index.json")))


if __name__ == "__main__":
    main()
