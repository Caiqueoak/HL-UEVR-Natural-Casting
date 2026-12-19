# Progress

| Work | Status | Evidence |
| --- | --- | --- |
| W001. Verify upstream | Complete | GitHub v2.1.1 release checksum verified. Local v2.1.0 profile and backend revision identified. |
| W002. Natural casting | Implemented | New detector, adapter, configuration and tutorial replace the glyph system. |
| W003. Package and validate | Released and installed | [0.1.0-alpha.1 prerelease](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases/tag/v0.1.0-alpha.1). [Release CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/47711615730) passed Lua 5.4 syntax for 82 scripts, synthetic motion, adapter integration, migration tests and the deterministic double build. |
| W004. Headset acceptance | Pending | Use the [ordered checklist](docs/testing.md) and record results with the build identifier. |

The first headset report for alpha.1 confirmed Lumos and reported the other natural spells as unresponsive. Alpha.2 recognizes valid strokes while active, holds the native spell diamond before selecting slots, and fixes a dropped voice suppression hook result. Gesture and audio behavior in the headset remain pending.

The initial Deluxe installation matched the published alpha.1 build. The rollback rehearsal restored all 233 original files by hash. The final install retained another verified v2.1.0 directory under the backup root documented in [installation](docs/installation.md). Resume with a connected headset and the ordered checks.

Alpha.5 uses the supplied All-in-One 2.1 archive for the gestural input map. The software tests cover the isolated movement rules and the native-input adapter. Quest gameplay acceptance remains open.

Alpha.6 implements the revised controls, stroke separation, native cooldown and feedback paths, R3 target locking, Portuguese Vosk grammar, cinema depth handling and refreshed in-game guide. The shipped adapter and Lua syntax checks pass; 98 Portuguese phrases for 38 commands load through the shipped Vosk DLL. The synthetic PT-BR corpus matched 36/38 commands, including Revelio, and two alternate phrases matched the remaining commands. Native slot mapping, target switching, actual microphone recognition, binocular cutscenes, measured performance and campaign traversal still require headset acceptance.

See the [handoff](docs/handoff.md) to resume.
