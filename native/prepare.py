#!/usr/bin/env python3
"""Install verified native artifacts for both demos without a Flutter toolchain."""
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import shutil
import tarfile
import tempfile
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parent
LOCK = json.loads((ROOT / "sdk-lock.json").read_text())


def fetch(channel, entry, output):
    with urlopen(entry["url"], timeout=90) as response:
        data = response.read()
    if sha256(data).hexdigest() != entry["sha256"]:
        raise ValueError(f"{channel}: unexpected package checksum")
    with tarfile.open(fileobj=BytesIO(data), mode="r:gz") as archive:
        manifest = json.load(archive.extractfile("distribution-manifest.json"))
        versions = manifest["sdkVersion"]
        if (manifest["androidChannel"] != channel
                or versions["flutterVersion"] != LOCK["version"]
                or versions["versionName"] != LOCK["nativeVersion"]):
            raise ValueError(f"{channel}: SDK version or channel mismatch")
        for name, digest in manifest["files"].items():
            if name.startswith("android/repository/"):
                dest = output / name[len("android/"):]
            elif channel == "chinaMainland" and name == "android/repositories.gradle":
                dest = output / "repositories.gradle"
            elif channel == "chinaMainland" and (
                name.startswith(("ios/Frameworks/", "ios/Resources/"))
                or name in ("ios/tange_ads.podspec", "LICENSE")
            ):
                dest = output / name
            else:
                continue
            if output not in dest.resolve().parents:
                raise ValueError("Invalid package path")
            member = archive.getmember(name)
            if not member.isfile():
                raise ValueError(f"Not a regular file: {name}")
            payload = archive.extractfile(member).read()
            if sha256(payload).hexdigest() != digest:
                raise ValueError(f"Corrupt native artifact: {name}")
            if dest.exists() and dest.read_bytes() != payload:
                raise ValueError(f"Conflicting shared artifact: {name}")
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(payload)


def prepare(output):
    for channel, entry in LOCK["archives"].items():
        fetch(channel, entry, output)
    gradle = output / "repositories.gradle"
    gradle.write_text(gradle.read_text().replace(
        "project.file('repository')", "rootProject.file('../.sdk/repository')"))
    (output / "VERSION_NAME").write_text(LOCK["nativeVersion"] + "\n")

    # Keep the published vendor dependencies, resources and native frameworks.
    # This target has no plugin classes and does not link Flutter.
    spec = output / "ios/tange_ads.podspec"
    excluded = ("s.source_files", "s.public_header_files", "s.dependency 'Flutter'")
    body = "".join(line for line in spec.read_text().splitlines(keepends=True)
                   if not line.strip().startswith(excluded))
    body = body.replace("s.name = 'tange_ads'", "s.name = 'TangeNativeBinary'")
    body = body.replace("Flutter bridge for the standalone", "Native binaries for the")
    if "Flutter" in body or "vendored_frameworks" not in body:
        raise ValueError("Unexpected native podspec structure")
    spec.with_name("TangeNativeBinary.podspec").write_text(body)
    spec.unlink()


def main():
    with tempfile.TemporaryDirectory(dir=ROOT, prefix=".sdk-") as tmp:
        output = Path(tmp) / "sdk"
        prepare(output)
        destination = ROOT / ".sdk"
        if destination.exists():
            if not (destination / "VERSION_NAME").is_file():
                raise ValueError("Unexpected contents in native/.sdk")
            destination.rename(Path(tmp) / "previous")
        shutil.move(str(output), str(destination))
    print("Installed Android and iOS SDK", LOCK["nativeVersion"])


if __name__ == "__main__":
    main()
