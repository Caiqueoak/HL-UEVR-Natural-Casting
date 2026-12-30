## Install

You need Hogwarts Legacy and [UEVR](https://uevr.io/) (or UEVR Deluxe). Nothing else.

**With the installer (also updates, keeps your settings and calibration)**

1. Download `Install-NaturalCasting.bat` from this release.
2. Close the game and UEVR.
3. Double-click the file. Windows may warn about a downloaded script: choose **More info**, then **Run anyway**.

It downloads the newest release, checks its SHA-256, saves a backup of your current profile and writes a log to `%APPDATA%\HL-UEVR-Natural-Casting-Backups\install.log`.

**By hand**

1. Download `HogwartsLegacy.zip`.
2. Close the game. Rename `%APPDATA%\UnrealVRMod\HogwartsLegacy` if it exists: that is your backup.
3. In UEVR, use **Import Config** and choose the ZIP.

An update by hand replaces your settings and calibration.

## Check the download

`HogwartsLegacy.sha256` holds the checksum of the ZIP. The files are built by GitHub Actions from this repository; with the GitHub CLI you can verify it:

```powershell
gh attestation verify HogwartsLegacy.zip -R Caiqueoak/HL-UEVR-Natural-Casting
```
