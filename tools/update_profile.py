"""Download the newest published Natural Casting build and safely upgrade UEVR."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

from build_profile import digest
from install_profile import BUILD, PROFILE, PROFILE_PROCESSES, ensure_closed, install, read_json, verified_metadata
from import_all_in_one_bridge import BRIDGE_NAME, cached_bridge, install_cached_bridge

REPO = "Caiqueoak/HL-UEVR-Natural-Casting"
PREVIEW_RUNS = {
    "v0.1.0-alpha.12": "50663255292",
    "v0.1.0-alpha.13": "50678137178",
    "v0.1.0-alpha.14": "50700224760",
    "v0.1.0-alpha.15": "50702254152",
    "v0.1.0-alpha.16": "50703218147",
    "v0.1.0-alpha.18": "50846545964",
    "v0.1.0-alpha.19": "50849244120",
    "v0.1.0-alpha.22": "51042084654",
    "v0.1.0-alpha.23": "51046925646",
}
VERSION = re.compile(r"v?(\d+)\.(\d+)\.(\d+)(?:-(alpha|beta|rc)\.(\d+))?")
ZIP = "HogwartsLegacy.zip"
CHECKSUM = "HogwartsLegacy.sha256"


def version_key(tag):
    match = VERSION.fullmatch(tag)
    if not match:
        raise ValueError(f"Unsupported version: {tag}")
    major, minor, patch, phase, number = match.groups()
    return int(major), int(minor), int(patch), {"alpha": 0, "beta": 1, "rc": 2, None: 3}[phase], int(number or 0)


def gh(*args):
    return subprocess.check_output(["gh", *args, "-R", REPO], text=True, encoding="utf-8")


def report(message):
    print(message, flush=True)


def download_with_feedback(arguments, folder):
    command = ["gh", *arguments, "-R", REPO]
    with subprocess.Popen(command) as process:
        while True:
            try:
                code = process.wait(timeout=5)
                break
            except subprocess.TimeoutExpired:
                size = 0
                for path in folder.iterdir():
                    try:
                        if path.is_file():
                            size += path.stat().st_size
                    except FileNotFoundError:
                        continue
                report(f"  Download em andamento ({size / 1024**2:.1f} MiB recebidos)..." if size else "  Download em andamento...")
        if code:
            raise subprocess.CalledProcessError(code, command)


def latest_release():
    releases = json.loads(gh("release", "list", "--limit", "100", "--json", "tagName,isDraft,name"))
    tags = [r["tagName"] for r in releases if not r["isDraft"] and VERSION.fullmatch(r["tagName"])
            and "rolled back" not in r["name"].lower()]
    return max(tags, key=version_key, default=None)


def close_profile_processes():
    """Request normal closure, then force remaining processes to exit."""
    report("[4/6] Fechando Hogwarts Legacy e UEVR automaticamente...")
    command = f"""
    $processes = @({PROFILE_PROCESSES})
    if ($processes.Count -eq 0) {{ Write-Host '  Nenhum processo do jogo ou do UEVR aberto.'; exit 0 }}
    if ($processes.Count -gt 0) {{
        foreach ($process in $processes) {{
            Write-Host ('  Encerrando ' + $process.ProcessName + ' (PID ' + $process.Id + ')')
            if ($process.MainWindowHandle -ne 0) {{
                try {{ $null = $process.CloseMainWindow() }} catch {{ }}
            }}
        }}
        Start-Sleep -Seconds 3
    }}
    for ($attempt = 0; $attempt -lt 10; $attempt++) {{
        $remaining = @({PROFILE_PROCESSES})
        if ($remaining.Count -eq 0) {{ exit 0 }}
        foreach ($process in $remaining) {{
            Write-Host ('  Forcando encerramento de ' + $process.ProcessName + ' (PID ' + $process.Id + ')')
        }}
        $remaining | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }}
    """
    subprocess.run(["powershell", "-NoProfile", "-Command", command], check=True, timeout=40)
    ensure_closed()
    report("  Processos encerrados. Perfil liberado para atualização.")


def verify_package(folder, tag):
    archive = folder / ZIP
    checksum = (folder / CHECKSUM).read_text(encoding="utf-8").split()[0].lower()
    if digest(archive) != checksum:
        raise ValueError(f"ZIP checksum mismatch: {archive}")
    with ZipFile(archive) as candidate:
        metadata = verified_metadata(candidate)
    if version_key(metadata["version"]) != version_key(tag):
        raise ValueError(f"Unexpected package version: {metadata['version']} (expected {tag})")
    return archive, metadata


def package(cache, tag, preview=False):
    folder = cache / (tag + ("-preview" if preview else ""))
    if folder.is_dir():
        try:
            report(f"  Pacote {tag} encontrado no cache. Verificando SHA-256 e manifesto...")
            archive, metadata = verify_package(folder, tag)
            report(f"  Pacote íntegro, {len(metadata['files'])} arquivos verificados ({archive.stat().st_size / 1024**2:.1f} MiB).")
            return archive, metadata
        except (OSError, ValueError, KeyError):
            report(f"  Pacote em cache inválido: {folder}")
            raise
    with tempfile.TemporaryDirectory(prefix="download-", dir=cache) as temporary:
        stage = Path(temporary)
        report(f"  Baixando {tag} do GitHub" + (" (build experimental validado)..." if preview else "..."))
        if preview:
            download_with_feedback(["run", "download", PREVIEW_RUNS[tag], "-n", PROFILE, "-D", str(stage)], stage)
        else:
            download_with_feedback(["release", "download", tag, "-p", ZIP, "-p", CHECKSUM, "-D", str(stage)], stage)
        report(f"  Download concluído ({(stage / ZIP).stat().st_size / 1024**2:.1f} MiB). Verificando SHA-256 e manifesto...")
        _, metadata = verify_package(stage, tag)
        report(f"  Pacote íntegro, {len(metadata['files'])} arquivos verificados.")
        stage.rename(folder)
    return folder / ZIP, metadata


def installed_baseline(cache, metadata, latest):
    tag = "v" + metadata["version"]
    # A preview and the release of the same version can have different manifests.
    modes = [False, True] if tag in PREVIEW_RUNS else [False]
    modes.sort(key=lambda preview: not (cache / (tag + ("-preview" if preview else ""))).exists())
    for preview in modes:
        folder = cache / (tag + ("-preview" if preview else ""))
        if not folder.exists() and not preview and latest and version_key(tag) > version_key(latest):
            continue
        try:
            archive, candidate = package(cache, tag, preview)
        except subprocess.CalledProcessError:
            if tag not in PREVIEW_RUNS or preview:
                raise
            continue
        if candidate == metadata:
            return archive
    raise ValueError(f"No verified baseline matching the installed build {tag}")


def main():
    root = Path(os.environ["APPDATA"]).resolve()
    active = root / "UnrealVRMod" / PROFILE
    backups = root / "HL-UEVR-Natural-Casting-Backups"
    cache = root / "HL-UEVR-Natural-Casting-Packages"
    if any(path.resolve() != path for path in (active, backups, cache)):
        raise ValueError("Unexpected redirect from the profile, backup or package folder")
    if not (active / BUILD).is_file():
        raise ValueError("Install Natural Casting once before using the automatic updater")
    if not shutil.which("gh"):
        raise RuntimeError("GitHub CLI (gh) is required")
    cache.mkdir(parents=True, exist_ok=True)
    report("[1/6] Consultando versões no GitHub...")
    current = read_json(active / BUILD)
    released = latest_release()
    preview_tag = max(PREVIEW_RUNS, key=version_key)
    preview = released is None or version_key(released) < version_key(preview_tag)
    tag = preview_tag if preview else released
    report(f"  Instalada: {current['version']} | Disponível: {tag}" + (" (prévia validada)" if preview else ""))
    if version_key(current["version"]) > version_key(tag):
        report("A versão instalada é mais recente. Nenhuma atualização necessária.")
        return
    report("[2/6] Preparando o pacote de atualização...")
    candidate, metadata = package(cache, tag, preview)
    if metadata == current:
        if (active / "scripts/helpers/all_in_one_input.lua").is_file() and cached_bridge(root).is_file() \
                and not (active / "plugins" / BRIDGE_NAME).is_file():
            close_profile_processes()
            if install_cached_bridge(active, root):
                report("  Bridge original All-in-One instalada e verificada.")
        report(f"OK - Perfil {current['version']} já está atualizado. Nenhuma reinstalação necessária.")
        return
    report("[3/6] Verificando o pacote da versão instalada para preservar suas configurações...")
    baseline = installed_baseline(cache, current, released)
    close_profile_processes()
    report("[5/6] Extraindo a nova versão e migrando configurações...")
    install(active, candidate, baseline, backups)
    report(f"[6/6] OK - {metadata['version']} instalada e verificada.")
    report("Pode abrir Hogwarts Legacy e UEVR novamente.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        report(f"ERRO - {type(error).__name__}: {error}")
        if os.environ.get("HL_UEVR_UPDATER_DEBUG") == "1":
            raise
        sys.exit(1)

