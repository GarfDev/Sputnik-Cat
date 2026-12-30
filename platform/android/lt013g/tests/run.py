"""Run in a checkout with koreader-base, LuaJIT, libarchive and JDK 17."""
import os
import subprocess
import tempfile
import zipfile
from pathlib import Path

tests = Path(__file__).resolve().parent
device = tests.parent
root = device.parents[2]


def run(*args):
    subprocess.run(args, cwd=root, check=True)


def sample(file, large):
    with zipfile.ZipFile(file, "w") as z:
        z.writestr("mimetype", "application/epub+zip")
        z.writestr("META-INF/container.xml",
                   '<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
                   '<rootfiles><rootfile full-path="content.opf" media-type="application/oebps-package+xml"/>'
                   '</rootfiles></container>')
        z.writestr("content.opf",
                   '<package xmlns="http://www.idpf.org/2007/opf" version="3.0"><manifest>'
                   '<item id="p" href="p.xhtml" media-type="application/xhtml+xml"/></manifest>'
                   '<spine><itemref idref="p"/></spine></package>')
        z.writestr("p.xhtml", '<html xmlns="http://www.w3.org/1999/xhtml"><body>Test</body></html>')
        if large:
            z.writestr("boundary.bin", os.urandom(146000), compress_type=zipfile.ZIP_DEFLATED)


with tempfile.TemporaryDirectory() as folder:
    tmp = Path(folder)
    sample(tmp / "sample.epub", False)
    sample(tmp / "boundary.epub", True)
    for name in ("layout", "cover", "epub"):
        run(os.getenv("LUAJIT", "luajit"), tests / (name + ".lua"), tmp)
    run("javac", "-encoding", "UTF-8", "-d", tmp, tests / "NetworkTest.java",
        tests / "CheckFaces.java", device / "launcher/java/org/koreader/launcher/NetworkRules.java")
    run("java", "-ea", "-cp", tmp, "org.koreader.launcher.NetworkTest")
    faces = list((device / "assets/fonts").glob("*/*.ttf"))
    if len(faces) != 8:
        raise SystemExit("Expected eight reading faces")
    run("java", "-Djava.awt.headless=true", "-cp", tmp, "CheckFaces", *faces)
