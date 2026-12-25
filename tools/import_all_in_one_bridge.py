"""Import the SimInput Bridge from the user's verified All-in-One 2.1 archive."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ARCHIVE_SHA256 = "37cca1d5a136fa1f6c49ed56a3a7423cdf2c29ff766da151319e4b2bc09cf547"
BRIDGE_SHA256 = "3c1844943952d93aa7aba954f7b1c722d50328a1976782390bf52abad6176f5e"
BRIDGE_NAME = "sim_input_bridge_UE.dll"
# The script that talks to the bridge: its place now, and its place up to alpha.23.
BRIDGE_CLIENTS = ("scripts/natural_casting/casting/keyboard.lua", "scripts/helpers/all_in_one_input.lua")


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def cached_bridge(root):
    return root / "HL-UEVR-Natural-Casting-Packages" / "All-in-One-2.1" / BRIDGE_NAME


def uses_bridge(profile):
    return any((profile / client).is_file() for client in BRIDGE_CLIENTS)


def import_archive(archive, root):
    if sha256(archive) != ARCHIVE_SHA256:
        raise ValueError("The archive does not match the verified All-in-One 2.1 release")
    payload = subprocess.check_output(["tar", "-xOf", str(archive), f"plugins/{BRIDGE_NAME}"])
    if hashlib.sha256(payload).hexdigest() != BRIDGE_SHA256:
        raise ValueError("Unexpected All-in-One input bridge checksum")
    destination = cached_bridge(root)
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.resolve() != destination:
        raise ValueError("Unexpected redirect from local bridge cache")
    with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as stream:
        stream.write(payload)
        temporary = Path(stream.name)
    try:
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
    return destination


def install_cached_bridge(profile, root):
    source = cached_bridge(root)
    if not source.is_file():
        return False
    if source.resolve() != source or sha256(source) != BRIDGE_SHA256:
        raise ValueError("Local All-in-One input bridge failed verification")
    destination = profile / "plugins" / BRIDGE_NAME
    if destination.exists():
        if destination.resolve() != destination or sha256(destination) != BRIDGE_SHA256:
            raise ValueError("An unexpected input bridge is already present")
        return False
    temporary = destination.with_suffix(".tmp")
    try:
        shutil.copyfile(source, temporary)
        if sha256(temporary) != BRIDGE_SHA256:
            raise ValueError("All-in-One bridge copy failed verification")
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    root = Path(os.environ["APPDATA"]).resolve()
    print(f"Verified local bridge: {import_archive(args.archive.resolve(strict=True), root)}")
