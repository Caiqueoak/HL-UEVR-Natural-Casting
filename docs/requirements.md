# Requirements

- **W002-R01** When the player completes a motion during eligible gameplay, the profile shall dispatch the corresponding [action](gesture-mapping.md) at most once.
- **W002-R02** When a gesture selects a spell, the profile shall use the game's current assignments and availability rules.
- **W002-R03** When a named spell is cast, the profile shall check that it is learned and off cooldown.
- **W002-R04** While the player is in a menu, cutscene or on a ladder, holds the mount with the wand hand, is holding a physical object, or lacks tracked input, the profile shall cancel unfinished gestures.
- **W002-R05** The profile shall preserve voice casting, spell icons, 6DoF, hands and IK, riding, boats, climbing, pickup, holstering, the potion wheel, HUD, menus and native movement.
- **W002-R06** The profile shall expose persistent enable, effort, help and diagnostic settings.
- **W002-R07** The profile shall support quick Wiggenweld and physical bottle retrieval and drinking.
- **W002-R08** The package shall exclude glyph recognizer, models, trainer, callbacks and tutorial content.
- **W003-R01** The build shall verify the official archive hash and reproduce an importable ZIP with a content manifest.
- **W003-R02** When upgrading the known v2.1.0 installation, the installer shall verify and retain the old tree and preserve its relevant local settings.
