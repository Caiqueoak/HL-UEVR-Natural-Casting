"""Install or roll back the experimental profile on a Windows UEVR Deluxe installation."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

from profile_archive import digest, excluded, validate_names

BASELINE_DIGEST = "d2fb2b74db85dc2bab039063b367016a4a30fe5dfd509bb3480da0a0cde87efb"
PROFILE = "HogwartsLegacy"
BUILD = "NaturalCastingBuild.json"
META = "ProfileMeta.json"
SETTINGS = "data/hogwarts_legacy_config.json"
DEVICE_FILES = ("config.txt", "cameras.txt", "cvars_standard.txt", "imgui.ini", "data/tutorial_state.json")
OBSOLETE_KEYS = {"natural_individual_casting", "natural_casting_enabled", "natural_casting_effort",
                 "natural_native_holster", "slot_cast_while_moving"}
MISSING = object()


def build_name(metadata):
    return f"Natural Casting {metadata['version']}, commit {metadata['commit'][:7]}"


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write_json(path, value):
    path.write_text(json.dumps(value, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")


def merge_settings(base, user, current):
    if user == base:
        return current
    if not all(isinstance(value, dict) for value in (base, user, current)):
        return user
    merged = current.copy()
    for key, value in user.items():
        if key in OBSOLETE_KEYS:
            continue
        old = base.get(key, MISSING)
        new = current.get(key, MISSING)
        if new is MISSING:
            if old is MISSING:
                merged[key] = value
        else:
            merged[key] = merge_settings(old, value, new)
    return merged


def restore_user_settings(active, stage, baseline):
    for name in DEVICE_FILES:
        old = active / name
        if old.is_file():
            shutil.copyfile(old, stage / name)

    baseline_names = set(baseline.namelist())
    preserved = []
    for path in sorted((stage / "data").rglob("*.json")):
        name = path.relative_to(stage).as_posix()
        old = active / name
        if name not in baseline_names or not old.is_file():
            continue
        try:
            reference = json.loads(baseline.read(name))
            current = read_json(path)
            user = read_json(old)
        except (ValueError, UnicodeError) as error:
            raise ValueError(f"Cannot migrate {name}: {error}") from error
        if user != reference:
            merged = merge_settings(reference, user, current)
            if merged != current:
                write_json(path, merged)
                preserved.append(name)

    if (active / META).is_file():
        meta = read_json(active / META)
        metadata = read_json(stage / BUILD)
        meta["remarks"] = f"{build_name(metadata)} (HL_UEVR {metadata['upstream_tag']})"
        write_json(stage / META, meta)
    print("  Settings migrated: " + (", ".join(preserved) or "device files"), flush=True)


def apply_extension_defaults(stage, version):
    """Some previews start with options of their own, whatever the player had."""
    change = PREVIEW_OPTIONS.get(version)
    if not change:
        return
    settings = stage / SETTINGS
    values = read_json(settings)
    change(values)
    write_json(settings, values)
    if version == "0.1.0-alpha.7":
        show_guide_again(stage)


def record_diagnostics(values):
    values["natural_diagnostics_enabled"] = True


def record_diagnostics_only(values):
    record_diagnostics(values)
    values.pop("natural_casting_log", None)
    values.pop("natural_gesture_diagnostics", None)


def record_without_auto_aiming(values):
    record_diagnostics_only(values)
    values.pop("use_auto_aiming", None)


def restore_upstream_recognition(values):
    """The defaults of HL_UEVR, for the preview that rolled casting back."""
    values.update(spell_casting_mode=1, use_gesture_detection=True, enable_flick_casting=True,
                  gesture_min_confidence=0.6, gesture_cast_delay=0.3,
                  uevr_gesture_config_flick_minThresholdAngleSpeed=500.0,
                  use_voice_detection=True, voice_backend=2, voice_min_confidence=0.4,
                  microphone_volume=1.0, use_agc=False, agc_target=0.5, agc_max_gain=8.0,
                  check_mic_level=False, mute_spell_voice=False,
                  respect_spell_cooldowns=True, enable_stick_casting=False)
    for key in OBSOLETE_KEYS:
        values.pop(key, None)


def enable_first_extensions(values):
    """Keeps the player's sensitivity, recognition backend, confidence and calibration."""
    values.update(natural_native_target_lock=True, natural_spell_feedback=True,
                  natural_native_holster=True, natural_cinema_2d=True,
                  respect_spell_cooldowns=True, enable_stick_casting=False)


PREVIEW_OPTIONS = {
    "0.1.0-alpha.7": enable_first_extensions,
    "0.1.0-alpha.17": restore_upstream_recognition,
    "0.1.0-alpha.18": record_diagnostics_only,
    "0.1.0-alpha.19": record_without_auto_aiming,
    "0.1.0-alpha.23": record_diagnostics,
    "0.1.0-alpha.24": record_diagnostics,
    "0.1.0-alpha.28": record_diagnostics,
    "0.1.0-alpha.29": record_diagnostics,
    "0.1.0-alpha.30": record_diagnostics,
    "0.1.0-alpha.31": record_diagnostics,
    "0.1.0-alpha.32": record_diagnostics,
}


def show_guide_again(stage):
    path = stage / "data/tutorial_state.json"
    if path.is_file():
        state = read_json(path)
        state.pop("natural_casting_pt_br", None)
        write_json(path, state)


def migrate_cutscene_options(active, stage, version):
    if version != "0.1.0-alpha.8":
        return
    config = stage / "data/hogwarts_legacy_config.json"
    values = read_json(config)
    previous = read_json(active / "data/hogwarts_legacy_config.json")
    # The old checkbox false meant native presentation. Preserve that choice
    # instead of forcing users back into cinema mode during this upgrade.
    if previous.get("natural_cutscene_mode") in (1,2,3,4):
        values["natural_cutscene_mode"] = previous["natural_cutscene_mode"]
    else:
        values["natural_cutscene_mode"] = 4 if previous.get("natural_cinema_2d") is False else 1
    values.pop("natural_cinema_2d",None)
    write_json(config,values)


PROFILE_PROCESSES = (
    "Get-Process | Where-Object ProcessName -Match "
    "'HogwartsLegacy|UEVR|Unreal.?VR.?Easy.?Injector|VR.?Easy.?Injector'"
)


def ensure_closed():
    command = PROFILE_PROCESSES + " | Select-Object -ExpandProperty ProcessName"
    result = subprocess.check_output(["powershell", "-NoProfile", "-Command", command], text=True).strip()
    if result:
        raise RuntimeError("Close the game and UEVR first: " + result.replace("\n", ", "))


def manifest(root):
    result = {}
    for path in root.rglob("*"):
        if path.is_symlink() or (hasattr(path, "is_junction") and path.is_junction()):
            raise ValueError(f"Unexpected link in profile tree: {path}")
        if path.is_file():
            result[path.relative_to(root).as_posix()] = digest(path)
    if "scripts/main.lua" not in result:
        raise ValueError(f"Profile missing scripts/main.lua: {root}")
    return result


def verified_metadata(archive):
    files = [info.filename for info in archive.infolist() if not info.is_dir()]
    validate_names(files)
    metadata = json.loads(archive.read(BUILD))
    if set(metadata["files"]) != set(files) - {BUILD} or any(excluded(name) for name in files):
        raise ValueError("Unexpected files in the profile ZIP")
    for name, checksum in metadata["files"].items():
        if hashlib.sha256(archive.read(name)).hexdigest() != checksum:
            raise ValueError(f"Checksum mismatch: {name}")
    return metadata


def swap(active, replacement, backup_root):
    print("  Checking the files of the current and the new profile...", flush=True)
    before, after = manifest(active), manifest(replacement)
    ensure_closed()
    backup_root.mkdir(parents=True, exist_ok=True)
    suffix = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    backup = backup_root / f"{PROFILE}-{suffix}"
    print(f"  Making a backup and replacing the profile ({len(before)} old files, {len(after)} new)...", flush=True)
    active.rename(backup)
    try:
        replacement.rename(active)
        if manifest(backup) != before or manifest(active) != after:
            raise RuntimeError("Profile hashes changed during swap")
    except BaseException:
        if active.exists():
            active.rename(replacement)
        backup.rename(active)
        print("  Replacement interrupted. The previous profile is back.", flush=True)
        raise
    print(f"  Backup verified: {backup}", flush=True)
    return backup


def install(active, archive, baseline, backup_root, diagnostics=False):
    ensure_closed()
    require_known_profile(active, baseline)
    stage = Path(tempfile.mkdtemp(prefix="HL-Natural-Staging-", dir=backup_root.parent))
    try:
        with ZipFile(archive) as candidate, ZipFile(baseline) as base:
            print("  Checking the ZIP files before extracting...", flush=True)
            metadata = verified_metadata(candidate)
            require_same_origin(active, base, metadata)
            print(f"  Extracting {len(metadata['files'])} files...", flush=True)
            candidate.extractall(stage)
            print("  Keeping local settings and calibration...", flush=True)
            restore_user_settings(active, stage, base)
        apply_extension_defaults(stage, metadata["version"])
        migrate_cutscene_options(active, stage, metadata["version"])
        if diagnostics:
            enable_diagnostics(stage)
        backup = swap(active, stage, backup_root)
        print(f"  Installed: {build_name(metadata)}", flush=True)
        return backup
    finally:
        shutil.rmtree(stage, ignore_errors=True)


def require_known_profile(active, baseline):
    """Without our own build file, the profile must be the official release that the first version was made from."""
    if (active / BUILD).is_file():
        return
    if 'versionTxt = "v2.1.0"' not in (active / "scripts/main.lua").read_text(encoding="utf-8"):
        raise ValueError("The active profile must be HL_UEVR v2.1.0 or a Natural Casting release")
    if digest(baseline) != BASELINE_DIGEST:
        raise ValueError("Baseline v2.1.0 ZIP does not match GitHub's SHA-256")


def require_same_origin(active, base, metadata):
    if not (active / BUILD).is_file():
        return
    installed = read_json(active / BUILD)
    if verified_metadata(base) != installed:
        raise ValueError("Use the ZIP of the version currently installed as --baseline")
    if metadata["upstream_sha256"] != installed["upstream_sha256"]:
        raise ValueError("The profile versions use different upstream bases")


def enable_diagnostics(stage):
    settings = stage / SETTINGS
    values = read_json(settings)
    values["natural_diagnostics_enabled" if "natural_diagnostics_enabled" in values else "natural_casting_log"] = True
    write_json(settings, values)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    operations = parser.add_subparsers(dest="operation", required=True)
    add = operations.add_parser("install")
    add.add_argument("archive", type=Path)
    add.add_argument("--baseline", type=Path, required=True)
    add.add_argument("--diagnostics", action="store_true", help="Enable local gesture logging")
    rollback = operations.add_parser("rollback")
    rollback.add_argument("backup", type=Path)
    args = parser.parse_args()

    root = Path(os.environ["APPDATA"]).resolve()
    active = root / "UnrealVRMod" / PROFILE
    backups = root / "HL-UEVR-Natural-Casting-Backups"
    if active.resolve() != active or backups.resolve() != backups:
        raise ValueError("Unexpected redirect from the UEVR profile or backup path")
    if args.operation == "install":
        install(active, args.archive, args.baseline, backups, args.diagnostics)
    else:
        source = args.backup.resolve(strict=True)
        if args.backup.is_symlink() or source.parent != backups or not source.name.startswith(PROFILE + "-"):
            raise ValueError("Choose a verified backup from the profile backup folder")
        swap(active, source, backups)


if __name__ == "__main__":
    main()

