"""Build an importable profile from the pinned official release."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import tempfile
from urllib.request import urlretrieve
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
UPSTREAM_TAG = "v2.1.1"
UPSTREAM_TAG_COMMIT = "5ff230d062289376b776b7f96a31a892b5905299"
UPSTREAM_SOURCE = "053da65e4c68b3b6c0a021cdb921c4f57fd52dff"
UPSTREAM_DIGEST = "0fb285f301ab8c75667b5bbc24d0eb0dc1a14c48fd593aaf620580076351176d"
VERSION = "0.1.0-alpha.23"
URL = f"https://github.com/jbusfield/HL_UEVR/releases/download/{UPSTREAM_TAG}/HogwartsLegacy.zip"
DOCS = ("gesture-mapping", "installation", "testing", "upstream")
REQUIRED = {
    "scripts/main.lua", "scripts/helpers/natural_casting.lua", "scripts/helpers/natural_motion.lua",
    "scripts/helpers/cutscene_mode.lua", "scripts/helpers/casting_diagnostics.lua", "scripts/helpers/spell_targeting.lua",
    "plugins/uevr_utils.dll", "plugins/voice_recognizer.dll", "plugins/ort/onnxruntime.dll",
    "plugins/voice/vosk/libvosk.dll",
    "plugins/gesture_recognizer.dll", "plugins/gesture/model.onnx",
    "scripts/libs/config/gesture_trainer.lua", "data/dev/gesture_trainer_parameters.json",
    "plugins/voice/vosk/keywords.txt", "plugins/voice/vosk/model/am/final.mdl",
    "scripts/helpers/all_in_one_input.lua", "scripts/helpers/individual_casting.lua",
    "scripts/helpers/gesture_catalog.lua", "scripts/helpers/gesture_vector.lua", "scripts/helpers/gesture_pose.lua",
    "scripts/helpers/gesture_features.lua", "scripts/helpers/gesture_classifier.lua",
    "scripts/helpers/gesture_capture.lua", "scripts/helpers/gesture_path.lua", "scripts/helpers/gesture_prefix.lua",
    "scripts/helpers/gesture_dispatch.lua", "scripts/helpers/all_in_one_motion.lua",
    "scripts/helpers/set_selector.lua",
    "scripts/helpers/native_screens.lua",
    "scripts/helpers/body_zones.lua",
    "scripts/helpers/tutorial_animation.lua", "data/tutorial/animations.json",
}
ORIGINAL_SPELL_ASSETS = ("plugins/gesture_recognizer.dll", "plugins/gesture/model.onnx",
                         "plugins/voice_recognizer.dll", "plugins/voice/vosk/libvosk.dll",
                         "plugins/voice/vosk/keywords.txt", "plugins/voice/vosk/model/am/final.mdl")
TUTORIAL_ROOT = "data/tutorial/"
TUTORIAL_PAGE_NAMES = (
    "00-capa.png",
    "01-controles-e-menus.png",
    "02-varinha-e-defesa.png",
    "03-feiticos-equipados.png",
    "04-circulos-e-conjuntos.png",
    "05-pocoes-e-roda-3d.png",
    "06-exploracao-e-interacoes.png",
    "07-montarias-e-barco.png",
    "08-magia-antiga.png",
    "09-maldicoes-imperdoaveis.png",
    "10-feiticos-por-voz.png",
    "11-ajustes-e-diagnostico.png",
    "12-glifos.png",
    "13-forca-individual.png",
    "14-dano-natural.png",
    "15-formas.png",
    "16-controle-individual.png",
    "17-luz-e-percepcao.png",
    "18-feiticos-contextuais.png",
    "19-sala-e-criaturas.png",
    "20-captura-e-defesa.png",
    "21-magia-antiga-e-maldicoes.png",
)
# Source filenames are descriptive; the existing image loader expects numbered PNGs.
TUTORIAL_FILES = {
    f"{TUTORIAL_ROOT}{name}": f"{TUTORIAL_ROOT}" + ("intro.png" if page == 0 else f"{page}.png")
    for page, name in enumerate(TUTORIAL_PAGE_NAMES)
}
TUTORIAL_FILES.update({
    f"{TUTORIAL_ROOT}buttons/{name}.png": f"{TUTORIAL_ROOT}buttons/{name}.png"
    for name in (
        "btn_A", "btn_B", "btn_LB", "btn_LT", "btn_RB", "btn_RT", "btn_X", "btn_Y",
        "status_failure", "status_success",
    )
})


def animation_files():
    """The animated movements of the guide keep their names in the profile."""
    listing = f"{TUTORIAL_ROOT}animations.json"
    pages = json.loads((ROOT / listing).read_text(encoding="utf-8"))["pages"]
    names = {f"{TUTORIAL_ROOT}motion/{name}" for cards in pages.values() for card in cards for name in card["files"]}
    return {name: name for name in names | {listing}}


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode().strip()


def excluded(name):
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


def build(source, output):
    if digest(source) != UPSTREAM_DIGEST:
        raise ValueError("The official release ZIP does not match its pinned SHA-256")
    head = git("rev-parse", "HEAD")
    if git("status", "--porcelain"):
        raise ValueError("Commit the source tree before building so metadata identifies the build exactly")
    runtime = ("scripts", "plugins", "data", "cache", "config.txt", "cameras.txt", "cvars_data.txt", "imgui.ini")
    changes = git("diff", "--name-status", "--no-renames", UPSTREAM_SOURCE, head, "--", *runtime)
    with ZipFile(source) as upstream:
        original = {item.filename: item for item in upstream.infolist() if not item.is_dir()}
        validate_names(original)
        # This directory is wholly owned by the profile, including release-only upstream pages.
        original = {name: item for name, item in original.items() if not name.startswith(TUTORIAL_ROOT)}
        tutorial = set(git("ls-tree", "-r", "--name-only", head, "--", TUTORIAL_ROOT).splitlines())
        files = TUTORIAL_FILES | animation_files()
        if tutorial != files.keys():
            raise ValueError(f"Unexpected tutorial inventory: {sorted(tutorial ^ files.keys())}")
        overlays = {files[name]: ROOT / name for name in tutorial}
        for change in changes.splitlines():
            operation, name = change.split("\t", 1)
            if name.startswith(TUTORIAL_ROOT):
                continue
            if operation == "D":
                original.pop(name, None)
            elif operation in {"A", "M"}:
                overlays[name] = ROOT / name
            else:
                raise ValueError(f"Unexpected Git status {operation} for {name}")

        names = (set(original) | set(overlays)) - {n for n in original if excluded(n)}
        if not REQUIRED <= names or any(excluded(n) for n in names):
            raise ValueError(f"Unexpected packaging inventory. Missing {sorted(REQUIRED - names)}")

        output.parent.mkdir(parents=True, exist_ok=True)
        target = output.with_suffix(".tmp")
        try:
            files = {}
            with ZipFile(target, "w", ZIP_DEFLATED, compresslevel=6) as archive:
                def write(name, content):
                    info = ZipInfo(name, (2020, 1, 1, 0, 0, 0))
                    info.create_system = 3
                    info.external_attr = 0o100644 << 16
                    archive.writestr(info, content, compress_type=ZIP_DEFLATED, compresslevel=6)
                    files[name] = hashlib.sha256(content).hexdigest()

                for name in sorted(names):
                    data = overlays[name].read_bytes() if name in overlays else upstream.read(name)
                    if name.endswith((".lua", ".json")):
                        data = data.replace(b"\r\n", b"\n")
                    write(name, data)
                for name in ("Collect-Diagnostics.bat", "tools/Collect-NaturalCastingDiagnostics.ps1"):
                    write(name, (ROOT / name).read_bytes().replace(b"\r\n", b"\n"))
                write("LICENSE", (ROOT / "LICENSE").read_bytes().replace(b"\r\n", b"\n"))
                for doc in DOCS:
                    source_doc = ROOT / "docs" / f"{doc}.md"
                    write(f"docs/{doc}.md", source_doc.read_bytes().replace(b"\r\n", b"\n"))
                metadata = {"version": VERSION, "commit": head, "upstream_tag": UPSTREAM_TAG,
                            "upstream_tag_commit": UPSTREAM_TAG_COMMIT, "upstream_source": UPSTREAM_SOURCE,
                            "upstream_sha256": UPSTREAM_DIGEST, "files": files.copy()}
                write("NaturalCastingBuild.json", (json.dumps(metadata, indent=2, sort_keys=True)+"\n").encode())
            with ZipFile(target) as archive:
                if archive.testzip() is not None:
                    raise ValueError("ZIP CRC validation failed")
                for name in ORIGINAL_SPELL_ASSETS:
                    if archive.read(name) != upstream.read(name):
                        raise ValueError(f"Original spell asset changed: {name}")
            target.replace(output)
        finally:
            target.unlink(missing_ok=True)
    print(f"{digest(output)}  {output.name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, help="Already downloaded official HogwartsLegacy.zip")
    parser.add_argument("--output", type=Path, default=Path("dist/HogwartsLegacy.zip"))
    args = parser.parse_args()
    if args.source:
        build(args.source, args.output)
    else:
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "HogwartsLegacy.zip"
            urlretrieve(URL, source)
            build(source, args.output)


if __name__ == "__main__":
    main()


