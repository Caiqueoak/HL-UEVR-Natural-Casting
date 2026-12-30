# Installation and rollback

## With the installer

Download `Install-NaturalCasting.bat` from the [newest release](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases), close the game and UEVR, and double-click it. It needs only Windows.

It uses a `HogwartsLegacy.zip` in its own folder if there is one, and otherwise downloads the newest release. It verifies the checksums, keeps your device settings, calibration and changed options, moves your current profile to `%APPDATA%\HL-UEVR-Natural-Casting-Backups` and writes `install.log` there. `--force` installs the same version again.

## By hand

Close the game. Rename `%APPDATA%\UnrealVRMod\HogwartsLegacy` if it exists: that is your backup. Then use UEVR's **Import Config** with `HogwartsLegacy.zip`, or extract the ZIP into that folder. An update by hand replaces your settings and calibration.

In UEVR Deluxe keep the **Local Profile**. Installing a catalog entry replaces it.

## Developers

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

On Windows, double-click [`Update-UEVR-Standalone.bat`](../tools/Update-UEVR-Standalone.bat) from any folder, or [`Update-UEVR.bat`](../tools/Update-UEVR.bat) from the cloned repository. Python 3.11+ and authenticated GitHub CLI (`gh auth login`) must be available on PATH. The standalone launcher downloads all Python tools from a single current commit, so new dependencies are included automatically. The updater installs the newest build of the `gesture-platform` branch whose tests all passed on GitHub, and prints the version and commit of the installed and the available build. It verifies the ZIP checksum and runtime manifest, and caches packages in `%APPDATA%\HL-UEVR-Natural-Casting-Packages`. After download and baseline validation, it automatically closes Hogwarts Legacy and UEVR, forcibly terminates remaining processes, migrates settings and verifies a backup and the installed profile. Save your game before launching the updater. Each stage is printed as it happens. If the installed build is the same one or has a higher version, it leaves the profile and processes intact. The standalone launcher supports `--no-pause` for unattended use. Set `HL_UEVR_UPDATER_DEBUG=1` to show a full Python traceback for troubleshooting.

Pass the unmodified ZIP of the installed release as `--baseline` and the new release ZIP as the positional argument. The tool verifies the installed release manifest before migrating your overrides. Add `--diagnostics` to log recognized gestures and unmatched strokes to UEVR's `log.txt`.

After installing, the tool prints the version and commit. They are also in `NaturalCastingBuild.json` in the profile folder. Alpha.24 drops the settings of the removed casting modes and turns the diagnostics on. Optional `python -B tools/tune_vr.py` applies the Quest/RTX graphics baseline with hashed local backups.

## Rollback

Without the developer tools, delete or rename `%APPDATA%\UnrealVRMod\HogwartsLegacy` and move the newest `HogwartsLegacy-<date>` folder of the backups back under that name. With them:

Close the game and injector. Use the full backup directory printed by the install command.

```powershell
python -B tools/install_profile.py rollback "$env:APPDATA\HL-UEVR-Natural-Casting-Backups\HogwartsLegacy-<backup timestamp>"
```

The command verifies both trees and retains the displaced profile under a new timestamp.
