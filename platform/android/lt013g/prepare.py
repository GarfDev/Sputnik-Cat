"""Apply Sputnik changes to a disposable reader or Android source checkout."""
import argparse
import hashlib
import re
import shutil
import struct
import subprocess
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROM = HERE / "rom"


def copy_new(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    with source.open("rb") as inp, target.open("xb") as out:
        shutil.copyfileobj(inp, out)


def apply(patches):
    for mode in (["--check"], []):
        for tree, patch in patches:
            subprocess.run(["git", "apply", *mode, str(patch)], cwd=tree, check=True)


def reader(root, frame, sdk):
    launcher = root / "platform/android/luajit-launcher"
    app = launcher / "app"
    api = HERE / "launcher/compile-only/Profiles.java"
    contract = app / "profiles-api.jar"
    if contract.exists():
        raise SystemExit("Use a fresh checkout for the lt013g build")
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["javac", "--release", "8", "-classpath", str(sdk),
                        "-d", tmp, str(api)], check=True)
        jar = Path(tmp) / "api.jar"
        subprocess.run(["jar", "cf", str(jar), "-C", tmp, "org"], check=True)
        apply([(root, HERE / "reader.patch"), (root / "base", HERE / "base.patch"),
               (launcher, HERE / "launcher.patch")])
        copy_new(jar, contract)
    main = app / "src/main"
    for src in (HERE / "launcher/java").rglob("*.java"):
        copy_new(src, main / src.relative_to(HERE / "launcher"))
    for src in (HERE / "launcher/res").rglob("*.xml"):
        dst = main / src.relative_to(HERE / "launcher")
        if dst.name == "splash_icon.xml":
            shutil.copyfile(src, dst)
        else:
            copy_new(src, dst)
    copy_new(frame, main / "res/drawable-nodpi/reader_frame.png")
    copy_new(root / "resources/sputnik-ninja.png", launcher / "assets/sputnik-ninja.png")


def android(root, frame, apk):
    for line in (ROM / "upstream.sha256").read_text().splitlines():
        digest, name = line.split()
        if hashlib.sha256((root / name).read_bytes()).hexdigest() != digest:
            raise SystemExit("Unexpected source revision for " + name)
    vendor = root / "vendor/garfreader"
    sources = [(f, root / f.relative_to(ROM / "overlay"))
               for f in (ROM / "overlay").rglob("*") if f.is_file()]
    if vendor.exists() or any(dst.exists() for _, dst in sources):
        raise SystemExit("Use a clean Android checkout without existing vendor overrides")
    libs = re.findall(r"vendor/garfreader/arm/([^:]+):", (ROM / "overlay/vendor/garfreader/product.mk").read_text())
    with zipfile.ZipFile(apk) as z:
        if z.testzip() or any("lib/armeabi-v7a/" + lib not in z.namelist() for lib in libs):
            raise SystemExit("Expected the complete ARMv7 reader APK")
        apply([(root, ROM / "lt013g.patch")])
        for src, dst in sources:
            copy_new(src, dst)
        (vendor / "arm").mkdir()
        for lib in libs:
            (vendor / "arm" / lib).write_bytes(z.read("lib/armeabi-v7a/" + lib))
        # The Android build signs the prebuilt with the product's garfreader key.
        with zipfile.ZipFile(vendor / "GarfReader.apk", "x") as output:
            for item in z.infolist():
                if not re.fullmatch(r"META-INF/(MANIFEST.MF|[^/]+\.(SF|RSA|DSA|EC))", item.filename, re.I):
                    output.writestr(item, z.read(item))
    copy_new(frame, vendor / "overlay/frameworks/base/core/res/res/drawable-nodpi/default_wallpaper.png")
    with zipfile.ZipFile(vendor / "bootanimation.zip", "x", zipfile.ZIP_STORED) as anim:
        anim.writestr("desc.txt", "800 1280 1\np 0 0 part0\n")
        anim.write(frame, "part0/00000.png")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("target", choices=("reader", "android"))
    cli.add_argument("root", type=Path, help="clean build checkout, modified in place")
    cli.add_argument("frame", type=Path, help="local portrait PNG, 800 x 1280")
    cli.add_argument("artifact", type=Path, help="android.jar for reader, ARMv7 APK for android")
    args = cli.parse_args()
    with args.frame.open("rb") as f:
        header = f.read(24)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[16:] != struct.pack(">II", 800, 1280):
        cli.error("Supply an 800 x 1280 PNG outside the repository")
    (reader if args.target == "reader" else android)(
        args.root.resolve(), args.frame.resolve(), args.artifact.resolve())
