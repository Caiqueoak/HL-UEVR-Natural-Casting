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


Alpha.12 candidate: individual casting default, four-slot fallback, trajectory matching and separate rotational features, contextual spells, initial aim snapshot and new PT-BR articulated figures. Local Lua 5.4 tests (motion, adapter, individual, holster, cancellation, cutscene) and four installer migration tests passed. Full package CI and Quest physical acceptance pending. The installed/released version is still alpha.11 until independently verified.

Alpha.12 headset acceptance failed: uploaded diagnostics captured 24 no-match and 6 invalid-trace rejections, no individual template matches, and working basic, voice, Imperio and occasional Lumos. Alpha.13 candidate switches to motion completion while holding RT, records raw relative poses and candidate gates, labels intended spells, uses the voice execution route for named casts, and adds manual GitHub synchronization. Physical validation remains pending.

Alpha.14 candidate: all revised individual gestures enabled with slot fallback. Directional motion features replace exact shapes; broad palm/orientation cues and contexts separate overlapping movements. Added overhead RT-edge Lumos, active eye-level flick cancellation, distinct stealth twist, and PT-BR figures. Local Lua 5.4 tests pass at 30/72/120 Hz including flexible variants, continuous RT and integration; installer migration tests pass. Replay of 35 unlabelled alpha.13 recorded traces produced only a few candidates, not a measured accuracy improvement: mixed, incomplete movements still require physical labelled acceptance. Haptics occur after native API/input dispatch, which is not proof of the spell effect. Named cooldown native feedback is limited to confirmed equipped slots; other blocked casts use a red icon. No voice backend or model changes. Full packaged CI and actual headset acceptance pending.

Alpha.15 candidate enables gesture diagnostics by default in both the packaged configuration and in-game setting. Existing explicit opt-outs remain respected. Added migration and packaged configuration checks. Alpha.14 packaged CI passed (run 50700224760). Recognition and native dispatch are unchanged; headset acceptance remains pending.

Alpha.16 candidate supersedes the old diagnostics setting to enable local traces for all users upgrading from alpha.15 or older, including saved OFF. The installer ignores the obsolete key for new profiles and preserves subsequent explicit opt-out. The existing checkbox and --diagnostics option remain available. Alpha.15 packaged CI passed (run 50702254152). No recognition, voice, or automatic upload changes.
