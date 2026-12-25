"""What the build and the player's updater agree on about a packed profile."""
import hashlib
from pathlib import PurePosixPath


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def excluded(name):
    """Files that belong to one computer, never to a release."""
    return name in ("log.txt", "data/tutorial_state.json", "plugins/sim_input_bridge_UE.dll",
                    "data/sim_input_bridge.status", "data/sim_input_bridge.queue") or name.startswith("data/natural_casting_diagnostics")


def validate_names(names):
    seen = set()
    for name in names:
        path = PurePosixPath(name)
        if path.is_absolute() or ".." in path.parts or "\\" in name or ":" in name:
            raise ValueError(f"Invalid profile path {name!r}")
        key = name.casefold()
        if key in seen:
            raise ValueError(f"Duplicate profile path {name!r}")
        seen.add(key)
