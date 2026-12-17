#!/usr/bin/env python3
"""Export a standalone overseas Flutter Demo to a new directory."""
import argparse
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIRS = {"android", "ios", "lib", "test", "integration_test", "assets", "LICENSES"}
FILES = {"pubspec.yaml", "pubspec.lock", "analysis_options.yaml", ".gitignore"}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path, help="New work directory, e.g. build/overseas")
    dest = cli.parse_args().output.resolve()
    files = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
    manifest = (ROOT / "pubspec.yaml").read_text()
    pattern = r"(?m)^  tange_ads:\n    hosted: https://pub\.dev\n    version: (\d+\.\d+\.\d+(?:-beta\.[1-9]\d*)?)$"
    if not re.search(pattern, manifest):
        cli.error("Expected an exact stable or beta pub.dev SDK pin")
    dest.mkdir(exist_ok=False, parents=True)
    for name in filter(None, files):
        path = Path(name)
        if path.parts[0] not in DIRS and name not in FILES:
            continue
        if name == "ios/Podfile.lock":
            continue
        target = dest / path
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / path, target)
        if target.suffix == ".dart":
            text = target.read_text().replace("package:tange_ads/tange_ads.dart",
                                              "package:tange_ads_overseas/tange_ads_overseas.dart")
            target.write_text(text)
    (dest / "pubspec.yaml").write_text(manifest.replace("  tange_ads:\n", "  tange_ads_overseas:\n"))
    for name, old, new in (
        ("android/build.gradle", "it.name == 'tange_ads'", "it.name == 'tange_ads_overseas'"),
        ("ios/Podfile", ".symlinks/plugins/tange_ads", ".symlinks/plugins/tange_ads_overseas"),
        ("ios/RunnerTests/RunnerTests.swift", "import tange_ads", "import tange_ads_overseas"),
    ):
        file = dest / name
        text = file.read_text()
        if old not in text:
            raise ValueError(f"SDK reference missing in {name}")
        file.write_text(text.replace(old, new))
    lock = ROOT / "tool" / "overseas.pubspec.lock"
    shutil.copyfile(lock, dest / "pubspec.lock")
    print(dest)


if __name__ == "__main__":
    main()
