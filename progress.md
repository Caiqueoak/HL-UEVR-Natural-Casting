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

## Gesture platform (branch `gesture-platform`, 2026-12-24)

Not published or installed; headset acceptance is pending. Tests ran on Linux with Python 3.14 and lupa 2.8.

- **Architecture.** The named recognizer and adapter were split into modules without a behaviour change: 8,801 characterization lines and every side effect of 180,000 random adapter frames were identical before and after.
- **Continuous RT.** Replaces the previous capture, which failed 43 of the new checks. Classifier, slot and curse characterization hashes are unchanged; the capture hash changed deliberately.
- **Studio.** 53 references (28 named or contextual gestures, shared actions in both modes, slots and sets) cast only their own action at 30, 72 and 120 Hz with either hand.

Simulated recognition of 17 gestures, 300 noisy variations each (size, curvature, tremor, 30/72/120 Hz):

| Condition | Before | After |
| --- | --- | --- |
| Normal tempo | 91–100% | 99.7–100% |
| Slow (1–2.5 s) | 0–69% | 94–100% |
| After unrelated motion | 40–100% | 79–100% |

Ordered pairs of 18 gestures with RT held, the second starting where the first ended: 306 of 324 correct at 0.35 s and 317 at 0.7 s. The rest are mostly returns and down-then-up movements.

Costs and known limits:

- The recognizer takes 0.01 ms in a typical frame and 0.35 ms at the 99th percentile; the slowest frame took 3 ms on the test server. The previous capture peaked at 0.1 ms in a comparable run.
- Depulso is cast 75–170 ms after the hand stops, about as before, except very slow movements (from 0 to 75 ms). A slow Descendo waits up to 0.45 s for a possible Flipendo.
- Aimless waving of 6–12 cm with RT held casts 21–27 spells per minute, against 0.5–9 before. Aiming drift up to 1.5 cm casts nothing. This is the main risk to check in the headset.
- After unrelated motion, Incendio is read as Depulso in 20% of the simulated cases.
- Existing behaviour, not changed: lowering a raised wand quickly after releasing RT can cast Basic Cast; Slot 1 is a sweep to the right even for left-handed players; shaking for more than 0.5 s repeats Crucio.

Scaling each capture value by 0.7 and 1.4 is noticed by the tests in 97 of 100 cases; `quietDecay`, `wristTurn` and `wristTravel` at 1.4 are not. About half of the detected cases are caught only by the capture hash. Two builds of `9f98c5a` are byte-identical (`8bad3af1…2239`), the archive tests pass and [CI](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/51686083061) passed.

**Studio simulator (2026-12-24).** The Studio now shows the start and end poses and the palm direction, without the return movement, and can cast from live input. All 53 references give the same result through the live session with either hand. In the browser, simulated mouse strokes cast Depulso, Diffindo, Levioso and Basic Cast; a simulated WebXR device cast Depulso and Diffindo and reported lost tracking. Real controllers have not been tried.

**All-in-One movements (2026-12-24).** At the user's request the mode follows the original 2.1 mod, replacing the relaxed strokes, the thumbstick set selection (alpha.23) and the wrist flick (alpha.22) there. The original recognizer from the user's verified archive ran in an isolated Lua state next to `all_in_one_motion.lua` on 400 random sequences of 20 s at 45, 72, 90 and 120 Hz. All slots, sets, Revelio, Compass, Basic Cast, Throw, Ancient Magic, Crucio and Protego started in the same frame. Curses may start one frame earlier, a pose already valid in the very first frame starts one frame later, and the original's repeated one-hand curse is deliberately not reproduced. No original code is in the repository. Natural Spellcasting gives the same decisions as before the change. All Studio references cast only their own action with either hand at 30, 72 and 120 Hz. Not tried with real controllers or in the game.

**Simulator in the headset (2026-12-25).** The worn headset now shows the hands, the reference poses and a panel with the gesture and the result, and is operated from the controllers. With a simulated WebXR device in the browser, all 53 references cast only their own action, choosing each gesture and both modes with the stick; centring while turned, lost tracking, leaving and entering again also worked. Not tried with a real headset.

**Animated guide and facing headset (2026-12-25).** The guide inside the game shows the Studio's reference motions as animations with path and direction, replacing the hand-drawn diagrams; a test fails when the pictures no longer match the rules. The simulator can take a headset that faces the player as a mirror of the player's direction. Loading, timing and clean-up of the animations were tested with substitute widgets, the facing headset with calculated poses. Neither was tried in the game or with a real headset.

**Playing the whole game (2026-12-25).** A review of the screens and input paths found that the movement modes kept RT, and LT in All-in-One, during moments the game does not pause: the lesson that teaches a spell, shops, wand and appearance choices and lockpicking. They now release every control, and the stowed wand no longer hides Y there. RT with a face button casts the game's own slot in every mode, which was impossible in the movement modes. All-in-One sets are selected with LT and the movement stick again. These paths are tested against the adapter only: no part of the story was played, and the [ordered list](docs/testing.md#playing-the-whole-game) is pending in the headset.

**Spells by likeness, body zones, short guide and training room (2026-12-25).** After the user's first headset session, Natural Spellcasting stopped asking for exact shapes: it compares a movement with the equipped spells and takes the closest. Of 18 rejected strokes in that session's log, 11 are now recognized; what the player meant by them is unknown. The wand, spell menu and potions are taken from zones on the body, and inputs that repeated a gesture are off by default. All-in-One keeps its characterization hash. The guide went from 21 to 8 pages, produced with the documentation from `studio/controls.json`.

The training room ran in a browser with a simulated WebXR device: all 35 natural references cast only their own spell and played its effect, and the menu, the question about the intent, free play, the change of mode, the wand, potions and book worked. The stored attempts gave the same spells when replayed. Not tried: a real headset, the potion and wand zones in the game, the equipped spells read from the game, and the spell menu opened from the hip.
