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

Alpha.6 was rejected after physical headset testing: voice recognition stopped working for the user, natural spell gesture accuracy worsened, and the new lock-on and cooldown feedback did not work. The active profile was restored from the verified pre-alpha.6 alpha.5 backup. Keep alpha.6 as historical evidence only. Further changes should start from the proven upstream HL_UEVR and All-in-One behavior and be accepted with actual headset observations before adding another release.

Alpha.7 preserves the alpha.5 detector and original Vosk plugin/model. The actual alpha.6 log identified the plugin's model-path rejection. Added pronunciation aliases on the known model, native manual targeting through the documented All-in-One pattern, original holster-frequency haptics, the upstream wand trail, native cooldown enforcement and gesture-only trigger behavior. Software tests pass, and the synthetic PT-BR corpus improved to 35/38 on the existing model. An independent bounded diagnostic JSON records recognition and feedback. Native target lock, feedback accuracy, voice and all gameplay contexts require the user's headset acceptance.

Alpha.8 extends only cutscene presentation. The four mode selector and reduced-depth adjustment restore the previous VR depth at cutscene exit. Mode transition and migration tests pass. Visual headset acceptance remains pending; the casting and voice implementation is still alpha.7.

Alpha.9 integrates the original upward-flick cancellation recognizer while protecting the existing natural gestures, voice input and gameplay-context checks. The reference and tutorial describe hand height and aim direction. The follow-up gesture review fixes basic attack delivery through native input, separates overhead aiming from Lumos, and adds regression traces for ambiguous spell motions at 30/72/120 Hz. Headset verification of the native basic shot, cancellation and gesture distinctions remains pending.

Alpha.10 addresses the headset report of Slot 1/3 overlap, Lumos timing, and basic-attack visibility. Synthetic traces test the extended-arm sweep, overhead hold, and out-of-view flick rejection. Physical confirmation remains pending.

Alpha.11 changes Slot 3 to a waist-to-chest upward swipe and restores the source All-in-One Lumos upper-area trigger. [Release](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases/tag/v0.1.0-alpha.11) and [CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/50572739317) verified. Installed directly from alpha.9, preserving user settings and voice assets; runtime hashes verified. Headset verification remains pending. The handoff records proposed movement alternatives for evaluation.

See the [handoff](docs/handoff.md) to resume.

Alpha.17 rolls back experimental individual casting to the original HL_UEVR glyph/voice path and All-in-One 2.1 directional controls via the base keyboard bridge. The two gesture modes are selectable. Actual headset and microphone acceptance is pending.

Alpha.18 addresses missing runtime evidence in the alpha.17 diagnostic archive. It keeps the alpha.17 movement mapping and voice assets, adds verified startup/session journals and a delayed, coalesced voice restart. Local syntax, journal, adapter and migration tests pass; [Packaged CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/50846545964) passed, including deterministic archive and migration verification. Actual Deluxe headset/microphone acceptance is pending.

Alpha.19 adds continuous RT rolling-window recognition, relaxed directional/orientation thresholds, and repeat/chain support without deliberate rearming. Local Lua tests include noisy prefixes, extended-arm lateral sweeps, slow gestures, repeated and chained strokes with RT held at 30/72/120 Hz, sustained-motion suppression, jitter rejection and native adapter dispatch. Actual headset acceptance is pending.

Alpha.19 also removes the unconditional wand-direction override for native spell destinations. Live highlighted actors and native aim points are preferred; missing targets fall back to headset-center aim. The target policy unit tests cover live target switching, native destination preservation, immediate actor dispatch, invalid actor/HMD and recursive hook safety. Actual native targeting in a physical session is pending.

Alpha.19 combined [packaged CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/50849244120) passed deterministic archive, packaged Lua, motion and targeting tests, and settings migration. The standalone updater points to this verified artifact.

Alpha.20 is a voice-only change on the remote alpha.19 base. Restore the original HL_UEVR start/settings sequence and the tested alpha.12 aliases. Local Vosk tests improved from 21/38 to 35/38 synthetic PT-BR commands and scored 30/36 on English samples. Lifecycle and existing motion/aim tests pass. Physical microphone acceptance remains pending.


Alpha.22 addresses the alpha.21 headset report of unwanted Basic Cast during ordinary movements and RT holds. The Dec 22 diagnostic session records 21 recognized basic attacks (12 Individual, 9 All-in-One), all with RT reported released; it also records 30 RT presses during settling/context-blocked states, where the previous adapter did not capture RT. These logs do not directly establish the cause of each in-game shot. Unify both natural modes around deliberate downward wrist rotation and latch physical RT capture independently of recognition readiness. Local syntax and synthetic motion/adapter tests pass; physical acceptance is pending.

Alpha.22 [packaged CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/51042084654) passed deterministic build, exact packaged Lua integration, settings migration and artifact upload. The standalone updater points to this verified preview.


Alpha.23 adds direct individual tutorial navigation, broad waist holster and LT+left thumbstick set selection based on the user's confirmed preferences. Latest alpha.21 archive confirms all 21 tutorial pages in the installed manifest, a saved general-guide page 7, Glyph mode selected and the original 60-degree downward holster enabled. The new build preserves the selected casting mode and migrates the holster default. Menu buttons no longer get suppressed solely because the wand is stowed. Local adapter, holster, named motion and migration tests pass; headset acceptance and any new dedicated menu shortcuts remain pending.

Alpha.23 [packaged CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/51046925646) passed deterministic build, packaged Lua and integration, settings migration and artifact upload. Standalone updater points to this verified preview.

Recognition phase 2 moves the thresholds of `individual_casting.lua` and `natural_motion.lua` into `scripts/helpers/gesture_catalog.lua` with no intended behaviour change. On Windows, the characterization hashes and boundary cases pass with identical expectations on alpha.23 (`8414c24`) and on the refactor. Raising each of the 35 rechecked thresholds by 15% is detected except for the three redundant limits listed in [architecture](docs/architecture.md#gesture-catalog). Installer tests, two byte-identical builds and the packaged Lua tests pass. No version was published; headset acceptance remains pending.
