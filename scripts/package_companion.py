#!/usr/bin/env python3
"""Validate and package an unsigned iOS app with an embedded watchOS companion.

This intentionally does NOT sign anything. Signing is done locally by the owner
using WatchBridge; NEVER upload Apple credentials/certificates to Actions.
"""
from __future__ import annotations

import argparse
import os
import plistlib
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

HOST_ID = "dev.starshelter.eclipsenative"
WATCH_ID = HOST_ID + ".watchkitapp"


def check(app: Path) -> None:
    if not app.is_dir():
        raise RuntimeError(f"Missing iPhone app: {app}")
    watch = app / "Watch" / "EclipseNative.app"
    if not watch.is_dir():
        raise RuntimeError(f"Missing embedded Watch app: {watch}")

    with (app / "Info.plist").open("rb") as f:
        host_plist = plistlib.load(f)
    with (watch / "Info.plist").open("rb") as f:
        watch_plist = plistlib.load(f)

    if host_plist.get("CFBundleIdentifier") != HOST_ID:
        raise RuntimeError("Unexpected iOS bundle ID")
    if watch_plist.get("CFBundleIdentifier") != WATCH_ID:
        raise RuntimeError("Unexpected watchOS bundle ID")
    if watch_plist.get("WKWatchOnly") is not False:
        raise RuntimeError("Watch app still declares watch-only mode")
    if watch_plist.get("WKCompanionAppBundleIdentifier") != HOST_ID:
        raise RuntimeError("Watch companion link is missing")
    if watch_plist.get("WKApplication") is not True:
        raise RuntimeError("Expected a watchOS application")
    if not (app / host_plist["CFBundleExecutable"]).is_file():
        raise RuntimeError("Missing iOS executable")
    if not (watch / watch_plist["CFBundleExecutable"]).is_file():
        raise RuntimeError("Missing watchOS executable")
    print(f"Validated: {HOST_ID} with Watch/{watch.name} ({WATCH_ID})")


def package(app: Path, output: Path) -> None:
    check(app)
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w", ZIP_DEFLATED, compresslevel=6) as archive:
        for root, dirs, files in os.walk(app):
            dirs[:] = sorted(d for d in dirs if d != ".DS_Store")
            for name in sorted(files):
                if name == ".DS_Store":
                    continue
                path = Path(root) / name
                archive.write(path, Path("Payload") / app.name / path.relative_to(app))
    with ZipFile(output) as archive:
        bad = archive.testzip()
        if bad is not None:
            raise RuntimeError(f"Damaged IPA entry: {bad}")
    print(f"Unsigned companion IPA: {output} ({output.stat().st_size:,} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path("dist/EclipseNative-companion-unsigned.ipa"))
    args = parser.parse_args()
    package(args.app, args.output)
