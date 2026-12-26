"""Download the newest tested build of a branch and safely upgrade UEVR."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

from install_profile import BUILD, PROFILE, PROFILE_PROCESSES, build_name, ensure_closed, install, read_json, verified_metadata
from profile_archive import digest

REPO = "Caiqueoak/HL-UEVR-Natural-Casting"
WORKFLOW = "profile.yml"  # it packs the profile and only succeeds when every test passes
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


def tested_run(*choice):
    """The newest successful CI run, as {databaseId, headSha}, or None. Only a push to this repository counts."""
    runs = gh("run", "list", "--workflow", WORKFLOW, "--event", "push", "--status", "success", "--limit", "1",
              "--json", "databaseId,headSha", *choice)
    return next(iter(json.loads(runs)), None)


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


def verify_package(folder, expected):
    """`expected` holds the values that the build file inside the ZIP must have."""
    archive = folder / ZIP
    checksum = (folder / CHECKSUM).read_text(encoding="utf-8").split()[0].lower()
    if digest(archive) != checksum:
        raise ValueError(f"ZIP checksum mismatch: {archive}")
    with ZipFile(archive) as candidate:
        metadata = verified_metadata(candidate)
    found = {name: metadata[name] for name in expected}
    if found != expected:
        raise ValueError(f"Unexpected package: {found} (expected {expected})")
    return archive, metadata


def package(cache, name, download, expected):
    """The verified ZIP of the folder `name` of the cache, downloaded with these `gh` arguments when it is not there."""
    folder = cache / name
    if folder.is_dir():
        report("  Pacote encontrado no cache. Verificando SHA-256 e manifesto...")
        try:
            return verify_package(folder, expected)
        except (OSError, ValueError, KeyError):
            report(f"  Pacote em cache inválido: {folder}")
            raise
    with tempfile.TemporaryDirectory(prefix="download-", dir=cache) as temporary:
        stage = Path(temporary)
        report("  Baixando do GitHub...")
        download_with_feedback([*download, "-D", str(stage)], stage)
        report(f"  Download concluído ({(stage / ZIP).stat().st_size / 1024**2:.1f} MiB). Verificando SHA-256 e manifesto...")
        _, metadata = verify_package(stage, expected)
        report(f"  Pacote íntegro, {len(metadata['files'])} arquivos verificados.")
        stage.rename(folder)
    return folder / ZIP, metadata


def package_of_run(cache, run):
    return package(cache, f"build-{run['headSha']}", ["run", "download", str(run["databaseId"]), "-n", PROFILE],
                   dict(commit=run["headSha"]))


def package_of_release(cache, version):
    tag = "v" + version
    return package(cache, tag, ["release", "download", tag, "-p", ZIP, "-p", CHECKSUM], dict(version=version))


def installed_baseline(cache, installed):
    """The ZIP that the active profile came from. It tells the player's settings from the defaults."""
    archive = cached_build(cache, installed)
    if archive:
        return archive
    run = tested_run("--commit", installed["commit"])
    archive, metadata = package_of_run(cache, run) if run else package_of_release(cache, installed["version"])
    if metadata != installed:
        raise ValueError(f"No verified package matches the installed build {build_name(installed)}")
    return archive


def cached_build(cache, installed):
    for archive in cache.glob(f"*/{ZIP}"):
        with ZipFile(archive) as candidate:
            if json.loads(candidate.read(BUILD)) == installed:
                return verify_package(archive.parent, dict(commit=installed["commit"]))[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--branch", required=True, help="the branch whose newest tested build is installed")
    branch = parser.parse_args().branch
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

    report(f"[1/6] Consultando o build testado mais novo de {branch}...")
    current = read_json(active / BUILD)
    report(f"  Instalada: {build_name(current)}")
    run = tested_run("--branch", branch)
    if not run:
        raise ValueError(f"No tested build found for {branch}")
    report("[2/6] Preparando o pacote de atualização...")
    candidate, metadata = package_of_run(cache, run)
    report(f"  Disponível: {build_name(metadata)}")
    if metadata == current:
        report("OK - O perfil já está atualizado. Nenhuma reinstalação necessária.")
        return
    if version_key(current["version"]) > version_key(metadata["version"]):
        report("A versão instalada é mais recente. Nenhuma atualização necessária.")
        return
    report("[3/6] Verificando o pacote da versão instalada para preservar suas configurações...")
    baseline = installed_baseline(cache, current)
    close_profile_processes()
    report("[5/6] Extraindo a nova versão e migrando configurações...")
    install(active, candidate, baseline, backups)
    report("[6/6] OK - Pode abrir Hogwarts Legacy e UEVR novamente.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        report(f"ERRO - {type(error).__name__}: {error}")
        if os.environ.get("HL_UEVR_UPDATER_DEBUG") == "1":
            raise
        sys.exit(1)

