"""Apply the Quest 3S/RTX 3070 graphics baseline with reversible local backups."""
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re

from install_profile import ensure_closed


def set_key(content, key, value):
    pattern = rb"(?m)^" + re.escape(key.encode()) + rb"=[^\r\n]*"
    result, count = re.subn(pattern, lambda _: f"{key}={value}".encode(), content)
    if count != 1:
        raise ValueError(f"Expected one setting for {key}, found {count}")
    return result


def patch(content, values):
    for key, value in values.items():
        content = set_key(content, key, value)
    return content


def replace(path, content):
    temp = path.with_name(path.name + ".natural-casting.tmp")
    with temp.open("xb") as stream:
        stream.write(content)
    temp.replace(path)


def main():
    ensure_closed()
    game = Path(os.environ["LOCALAPPDATA"]) / "HogwartsLegacy/Saved/Config/WindowsNoEditor/GameUserSettings.ini"
    uevr = Path(os.environ["APPDATA"]) / "UnrealVRMod/HogwartsLegacy/config.txt"
    originals = {p: p.read_bytes() for p in (game, uevr)}
    quality = {"ViewDistance": 1, "AntiAliasing": 2, "Shadow": 0, "PostProcess": 0,
               "Texture": 2, "Effects": 1, "Foliage": 0, "Shading": 1,
               "Volumetrics": 0, "Sky": 1, "Population": 0, "Raytracing": 0,
               "RaytracingReflections": 0, "RaytracingShadows": 0}
    graphics = patch(originals[game], {f"sg.{key}Quality": val for key, val in quality.items()})
    graphics = patch(graphics, {"UpscaleMode": "DLSS_Balanced", "bUseVSync": "False",
                               "bEnableRaytracingShadows": "False", "bEnableRaytracingReflections": "False",
                               "bEnableRaytracingAO": "False", "NvidiaRayReconstruction": "False",
                               "FrameGeneration": '(Mode=Off,NumFramesInterpolated=0,LocStr="Off")',
                               "LatencyMode": "Nvidia_Reflex_LowLatency", "bPauseOnFocusLoss": "False"})
    for key, val in {b"CameraShake": b"0.350000", b"bCineCameraShake": b"False",
                     b"bMotionBlur": b"False", b"bDepthOfField": b"False",
                     b"bFilmGrain": b"False", b"bChromaticAberration": b"False"}.items():
        graphics = re.sub(rb"(?<=[(,])"+key+rb"=[^,)]*", key+b"="+val, graphics)
    vr = patch(originals[uevr], {"OpenXR_ResolutionScale": "0.900000", "VR_ShowFPSOverlay": "true",
                                 "VR_2DScreenMode": "false", "VR_DepthScale": "1.000000",
                                 "UI_Distance": "2.000000", "UI_Size": "2.000000"})
    changed = {game: graphics, uevr: vr}
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    backup = Path(os.environ["APPDATA"]) / "HL-UEVR-Natural-Casting-Backups" / f"vr-settings-{stamp}"
    backup.mkdir(parents=True)
    manifest = {}
    for path, data in originals.items():
        (backup / path.name).write_bytes(data)
        manifest[str(path)] = {"backup": path.name, "before_sha256": hashlib.sha256(data).hexdigest(),
                               "after_sha256": hashlib.sha256(changed[path]).hexdigest()}
    (backup / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    ensure_closed()
    if any(p.read_bytes() != data for p, data in originals.items()):
        raise RuntimeError("A configuration changed while preparing the tuning")
    completed = []
    try:
        for path, data in changed.items():
            replace(path, data)
            completed.append(path)
            assert path.read_bytes() == data
    except BaseException:
        for path in reversed(completed):
            replace(path, originals[path])
        raise
    print(f"Verified settings and backup: {backup}")


if __name__ == "__main__":
    main()
