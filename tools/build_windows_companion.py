"""Build the separate Windows companion ZIP from an explicit source allowlist."""
import argparse
import hashlib
import io
import pathlib
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from build_release import version, STAMP


def build():
    ver = version()
    files = {name: (ROOT / "companion" / name).read_bytes()
             for name in ("navigate.py", "menu.py", "telemetry.py", "recovery.py", "vision.py", "mobs.py", "setup_support.py", "tuning.py", "StartNavigation.cmd", "README.txt")}
    for name in ("navigate.py", "menu.py", "telemetry.py", "recovery.py", "vision.py", "mobs.py", "setup_support.py", "tuning.py"):
        compile(files[name], name, "exec")
    files["VERSION.txt"] = (ver + "\n").encode()
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, content in sorted(files.items()):
            info = zipfile.ZipInfo("QuestSharing-WindowsNavigation/" + name, STAMP)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, content)
    data = buffer.getvalue()
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        assert archive.testzip() is None
        assert len(archive.namelist()) == len(files)
        for name, content in files.items():
            assert archive.read("QuestSharing-WindowsNavigation/" + name) == content
    return ver, data


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    ver, data = build()
    dest = ROOT / "dist" / ("QuestSharing-WindowsNavigation-" + ver + ".zip")
    if not args.check:
        dest.parent.mkdir(exist_ok=True)
        if dest.exists() and dest.read_bytes() != data:
            raise SystemExit("Refusing to replace a different companion ZIP; bump the version.")
        dest.write_bytes(data)
    print(("Checked " if args.check else "Built ") + dest.name + ": " + str(len(data))
          + " bytes, SHA256 " + hashlib.sha256(data).hexdigest())
