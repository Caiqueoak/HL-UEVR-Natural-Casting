# Alpha.13 diagnostic candidate

- Complete gestures while RT is held; log trajectory, candidate gates, intended spell and dispatch events.
- Relax ordinary directional stroke matching and remove the free-hand movement veto.
- Use the existing immediate/channeling cast path for individual spells.
- Add opt-in manual session upload to the public diagnostics branch.
- Headset validation pending; alpha.12 failed physical acceptance.

# Changelog

## 0.1.0-alpha.16 (candidate)

- Enable local gesture diagnostics once on upgrade even for existing saved OFF settings. Later manual disabling remains respected. No changes to recognition, voice or uploading.

## 0.1.0-alpha.15 (candidate)

- Default local gesture diagnostics to enabled in the shipped configuration and UI; preserve the option to disable.
- No changes to recognition, voice, tutorial or automatic upload behavior.

## 0.1.0-alpha.14 (candidate)

- Replace exact trajectory templates with directional, rotational and contextual motion features; accept natural arcs and shorter settling while holding RT.
- Overhead RT press for Lumos, eye-level upward flick for cancellation, wrist twist for Petrificus, revised movement set and illustrated PT-BR tutorial.
- Silent gesture rejections; move feedback after native dispatch and log blocked spells separately. Native cooldown animation is requested only through verified equipped slots; unassigned actions use the red icon pending native hook validation.
- Expand traces with candidate eligibility, features, segmentation speeds, sequence, native dispatch/haptic outcomes and voice lifecycle/level diagnostics.
- Preserve voice setup and four-slot fallback. Physical cast and animation confirmation remains pending.


## 0.1.0-alpha.12 (candidate)

- Default to individual spell gestures on RT release with the original four-slot fallback.
- Compare complete 3D paths, distinguish rotations from translations, support handedness and retain the original overhead Lumos and special controls.
- Add key-turn-then-pull Alohomora, stationary-twist cancellation, context-sensitive spells and conservative ambiguous-gesture rejection.
- Add nine dark PT-BR tutorial pages with original articulated figures in side, rear and overhead views.
- Preserve voice assets, cooldown and game integration; initial aim snapshot is experimental.
- Lua synthetic/adapter tests and installer migration tests pass locally; full ZIP CI and Quest acceptance pending.

## 0.1.0-alpha.11

- Replace Slot 3 thrust with a vertical upward swipe completed below eye level.
- Restore the original All-in-One Lumos upper-area gesture (+20 cm entry, +10 cm exit), prioritizing it over the upward swipe.
- Update illustrated gesture guide and regression tests.

## 0.1.0-alpha.10

- Separate lateral Slot 1 and forward Slot 3 by observing the initial stroke path; require a bent-elbow start for Slot 3.
- Restore Lumos activation during a roughly half-second overhead trigger hold.
- Restrict basic attacks to the original downward wrist flick while within an estimated headset gaze cone.

## 0.1.0-alpha.9

- Added the original HL_UEVR upward wrist flick for cancelling continuous Lumos, Accio and Wingardium spells during natural casting, using the wand trigger below eye level.
- Updated the gesture reference and illustrated guide with recommended hand height, aim direction and cancellation steps.
- Added adapter regression coverage for trigger ownership, interruption and success-only feedback.
- Fixed the basic-attack path to send a short native RT pulse only after a recognized motion. Restored lateral strikes and added the original downward wrist-flick recognition.
- Require a deliberate stationary Lumos pose and trigger release before casting, one cast per trigger press, distinct forward/down and backward slot gestures, an actual curved path for circle spells, and two-hand direction reversals for Crucio.

## 0.1.0-alpha.8

- Added four selectable cutscene presentation modes, adjustable immersive depth, and restoration when switching or leaving scenes.
- Migrates the prior cinema checkbox while retaining existing voice, gesture and combat settings.
- Updated the in-game illustrated guide and tested the cinema state transitions and migration.

## 0.1.0-alpha.7

- Restored the exact alpha.5 motion classifier and original Vosk acoustic model/DLL. Added tested pronunciation aliases without replacing any original keywords.
- Added native R3 manual targeting using the original All-in-One targeting approach, original holster haptic feedback and original HL_UEVR wand trail.
- Removed physical trigger attacks during active natural casting and enabled the existing native spell cooldown checks. Added optional cooldown, grip and cinema extensions, a local diagnostic trace and refreshed illustrated tutorial.
- Retained player-specific calibration and documented actual headset acceptance checks for the new additions.

## 0.1.0-alpha.5

- Aligned casting motions and modifiers with the All-in-One 2.1 Lua release.
- Added timed two-hand curse sequences, overhead preparation for Ancient Magic, chest retrieval, and hip-based wand handling.
- Updated the illustrated guide and expanded the synthetic and input integration tests.

## 0.1.0-alpha.4

- Replaced the entire in-game tutorial with a Brazilian Portuguese dark-mode guide, including the cover, eleven illustrated pages, and custom navigation icons.
- Added instructions for exploration, menus, mounts, voice casting, and settings alongside the illustrated gesture reference.

## 0.1.0-alpha.3

- Added six illustrated in-game tutorial pages in Brazilian Portuguese. The diagrams mark hand position, direction, palm orientation where relevant, and the required controller input.

## 0.1.0-alpha.2

- Recognizes strokes before the hand returns and gives the game time to recognize the held spell diamond.
- Uses the normal cast animation for named gestures and retains source-specific voice suppression for microphone commands.
- Logs recognition and native button delivery separately when gesture diagnostics are enabled.
- Supports verified upgrades from the installed Natural Casting release.

## 0.1.0-alpha.1

- Added natural wand and offhand casting, native spell slots and sets, and quick Wiggenweld.
- Replaced the glyph trainer, recognizer and tutorial with a natural gesture reference.
- Retained the upstream voice stack and physical palette.
- Added the pinned build, automated tests and verified local profile migration.
- Headset acceptance is pending.

