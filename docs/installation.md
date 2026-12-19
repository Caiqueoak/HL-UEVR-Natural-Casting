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

Pass the unmodified ZIP of the installed release as `--baseline` and the new release ZIP as the positional argument. The tool verifies the installed release manifest before migrating your overrides. Add `--diagnostics` to log recognized gestures and unmatched strokes to UEVR's `log.txt`.

For alpha.6 the installer applies the revised casting, PT-BR voice, cooldown, hand HUD and cinematic defaults even when alpha.5 had a conflicting local setting. It reopens the updated illustrated guide. For the Quest 3S / RTX 3070 setup, run `python -B tools/tune_vr.py` while the game and injector are closed. It saves a separate hashed backup of the game and UEVR settings before applying the graphics baseline.

## Rollback

Close the game and injector. Use the full backup directory printed by the install command.

```powershell
python -B tools/install_profile.py rollback "$env:APPDATA\HL-UEVR-Natural-Casting-Backups\HogwartsLegacy-<backup timestamp>"
```

The command verifies both trees and retains the displaced profile under a new timestamp.
