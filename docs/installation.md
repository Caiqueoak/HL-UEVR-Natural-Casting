# Installation and rollback

Close Hogwarts Legacy and UEVR before changing the profile. Compare `Get-FileHash .\HogwartsLegacy.zip -Algorithm SHA256` against the checksum from the same prerelease.

## Upgrade from the verified v2.1.0 profile

From this repository:

```powershell
gh release download v2.1.0 -R jbusfield/HL_UEVR -p HogwartsLegacy.zip -O old-HogwartsLegacy.zip
python -B tools/install_profile.py install .\HogwartsLegacy.zip --baseline .\old-HogwartsLegacy.zip
```

The tool verifies the candidate content manifest, compares local JSON settings against official v2.1.0 defaults, and migrates user overrides. It retains device and camera configs, current CVar overrides, ImGui settings, and Deluxe's backend selection metadata. It keeps the previous tree in `%APPDATA%\HL-UEVR-Natural-Casting-Backups`.

Use the existing **Local Profile** for Hogwarts Legacy in Deluxe. Installing a catalog entry replaces that local profile. Use your existing launcher and backend. For other profile versions, retain a complete verified backup, then import the ZIP using standard UEVR's **Import Config** or extract it into the closed injector's verified local profile directory.

## Upgrade an existing Natural Casting installation

For alpha.17 All-in-One Natural, import the original keyboard/mouse bridge from the genuine Nexus All-in-One 2.1 RAR before updating:

```powershell
python -B tools/import_all_in_one_bridge.py "C:\Downloads\All-in-One-2.1.rar"
```

The importer verifies the archive and DLL hashes and keeps the DLL in the local package cache. Run `tools/Update-UEVR.bat` to install the verified bridge and profile. The official HL_UEVR Glyph mode works without this optional archive; the profile falls back to Glyph until the bridge reports ready.

On Windows, double-click [`Update-UEVR-Standalone.bat`](../tools/Update-UEVR-Standalone.bat) from any folder, or [`Update-UEVR.bat`](../tools/Update-UEVR.bat) from the cloned repository. Python 3.11+ and authenticated GitHub CLI (`gh auth login`) must be available on PATH. The standalone launcher downloads all Python tools from a single current commit, so new dependencies are included automatically. The updater selects the highest published release or validated preview version, skips withdrawn releases, verifies the ZIP checksum and runtime manifest, and caches packages in `%APPDATA%\HL-UEVR-Natural-Casting-Packages`. After download and baseline validation, it automatically closes Hogwarts Legacy and UEVR, forcibly terminates remaining processes, migrates settings and verifies a backup and the installed profile. Save your game before launching the updater. Each stage is printed as it happens. If the installed build is already current or newer, it leaves the profile and processes intact. The standalone launcher supports `--no-pause` for unattended use. Set `HL_UEVR_UPDATER_DEBUG=1` to show a full Python traceback for troubleshooting.

Pass the unmodified ZIP of the installed release as `--baseline` and the new release ZIP as the positional argument. The tool verifies the installed release manifest before migrating your overrides. Add `--diagnostics` to log recognized gestures and unmatched strokes to UEVR's `log.txt`.

Alpha.7 preserves the alpha.5 gesture effort, wand/hand calibration, acoustic model, voice backend and confidence. The installer enables the individual extensions and reopens the updated illustrated tutorial. Each can be disabled in Hogwarts Legacy Config. Optional `python -B tools/tune_vr.py` applies the Quest/RTX graphics baseline with hashed local backups.

## Rollback

Close the game and injector. Use the full backup directory printed by the install command.

```powershell
python -B tools/install_profile.py rollback "$env:APPDATA\HL-UEVR-Natural-Casting-Backups\HogwartsLegacy-<backup timestamp>"
```

The command verifies both trees and retains the displaced profile under a new timestamp.
