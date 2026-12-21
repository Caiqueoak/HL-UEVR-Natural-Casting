# Testing

```powershell
python -m pip install lupa==2.8
python -B tools/test_profile.py
python -B -m unittest discover -s tools -p test_install_profile.py
python -B tools/build_profile.py --source .\official-HogwartsLegacy.zip --output .\dist\HogwartsLegacy.zip
python -B tools/test_profile.py --archive .\dist\HogwartsLegacy.zip
```

The motion tests exercise the detector at 30, 72 and 120 Hz. The adapter suite runs the shipped state machine against mock UEVR callbacks. Lua 5.4 validates every shipped script. CI builds twice and compares ZIP bytes.

## Headset acceptance

1. Start with Virtual Desktop and the existing injector. Inject after shader loading. In a safe area check the first-person camera, hand tracking, wand aim, IK, HUD, movement, menus, jump and dodge. Check voice casting. Open Natural Spellcasting, toggle it off to check native bindings, then turn it on and enable recognized gesture logging.
2. Equip distinct spells across the four tips and unlocked sets. Test every slot and set gesture. Reassign spells and repeat to verify dynamic dispatch. Record the keyboard numbering if it differs from the documented layout.
3. Test Basic Cast, both circles, Lumos on and off, and Protego. Time a combat block and hold for Stupefy. Test Throw with a suitable prop and Ancient Magic with meter. Try all learned curses and repeat on cooldown.
4. Check Wiggenweld below full health. Retrieve a physical potion and bring it to your mouth. Confirm one inventory decrement. Check full health, leaving and re-entering the mouth zone, 3D wheel opening and double-tap, and gadget use.
5. Verify holstering, item pickup, inventory, boat, ladder, broom, Hippogriff, Graphorn and menu navigation. Try ordinary movement, headset adjustment, cutscenes, transitions and deliberate tracking loss. Look for unexpected casts, competing actions or stuck modifiers.
6. Record build ID, recognized action and timestamp, expected versus actual behavior, and game state. Retain `%APPDATA%\UnrealVRMod\HogwartsLegacy\log.txt`. Adjust **Gesture Effort** one step at a time.

Physical controller tolerances, native action response and gameplay compatibility remain pending.

## Alpha.11 upward swipe and original Lumos

The motion and adapter traces verify Slot 3 upward movement below eye level, rejection of forward thrust, and priority for Lumos when the hand continues overhead. Test the upward swipe at chest height, a continuous overhead raise with RT held, and the cancellation wrist flick at chest height.

## Alpha.10 headset follow-up

Tests at 30/72/120 Hz cover an extended-arm sweep with initial forward acceleration, genuine thrust, Lumos held overhead with arbitrary wrist orientation, and high-aim pull before dwell. Adapter tests reject bare translations, out-of-view flicks and stale flicks on reentry. The view cone estimates headset visibility from the tracked controller and head orientation; confirm it in the headset.

## Alpha.9 gesture review and cancellation

`tests/cancel_flick.lua` drives the original raw wrist detector at 30, 72 and 120 Hz for both hands, including reset of an unconfirmed stroke. The adapter tests an original upward-flick confirmation with a solo wand trigger below eye level, success-only feedback, suppression of further casts until trigger release, context loss, an offhand modifier, and voice interruption. The native cancellation helper recognizes only Lumos, Accio and Wingardium Leviosa and clears Accio beam effects. In the headset, activate each spell using both voice and motion where available. With the hand at chest height, press the wand trigger, pivot the wrist sharply up and hold for confirmation. Release and lower the wand slowly. Check normal spells, basic attack, menus and the same motion with no active continuous spell. Test aiming at targets above you with the hand at chest height.

The software traces cover lateral and downward basic attacks, short raw down-flick dispatch, neutral rearming, straight reaches without attacks, one cast per trigger press, the deliberate stationary Lumos pose, high-target slot 4 with RT already held, slot 2 diagonal versus slot 3 straight, both circles versus straight motion, conflicting modifiers, and Crucio direction reversal. The adapter sends a short native RT pulse only after a recognized bare strike; physical RT remains captured. Verify the native shot in the headset while standing and moving, then test aim at high targets, release recovery, and rapid alternating spells. Diagnostic records distinguish recognition (`recognized basic`) from delivery (`sent native input for basic`).

## Alpha.7 incremental acceptance

The alpha.6 headset log explicitly reported `[VoiceRecognizer] vosk: no model at .../plugins/voice/vosk/model`. Alpha.7 retains the exact model directory and voice DLL from alpha.5, and verifies the plugin's `model/am/final.mdl` layout. `tools/test_voice.py` validates the grammar with the original installed DLL. The local synthetic Portuguese sample corpus improved from 21/38 exact matches to 35/38, including Revelio. The English corpus retained its existing results (at least 29/36 exact matches). These samples are not a substitute for the user's microphone and accent.

- Verify voice first on the existing Vosk backend. Check `data/natural_casting_diagnostics.json` for the canonical voice command and any errors. Use the original confidence and gesture effort.
- Repeat each gesture from the alpha.5 guide. The classifier source is identical; verify RT tap and RT + face shortcuts do not cast while natural controls remain active. Check the actual wand trail and point-down grip holster.
- In a duel, press R3 and send left/right stick inputs with Native Target Lock enabled. Inspect the native target indicator and the diagnostic lock state. Switch Native Target Lock off if needed to recover the original auto-targeting mode.
- Cast a spell, then attempt it during its normal cooldown through voice and each equipped slot. A confirmed blocked spell must emit two pulses and a red icon; the green icon should return when ready. Native slot casting must still use the game's own cooldown. Record the actual equipped spell, slot and feedback result.
- Check menus, ladders, potions, tutorial prompts, lockpicking and mounts. Use 2D Cinema in Cutscenes on/off and test both eyes over Virtual Desktop and normal depth restoration after the scene.

The diagnostic JSON is a local bounded trace of commands and outcomes; it is written while the existing gesture logging option is enabled. It avoids depending on the injector's info-level output filter. Do not treat a logged gesture as proof that the game actually cast the intended spell.

## Alpha.8 cutscene modes

`tests/cutscene_mode.lua` verifies all four settings, adjustments within an active scene, idempotent callbacks, invalid depth clamping, restoration on exit and script reset. During headset acceptance, compare both eyes in the same dialogue scene using each mode. Cinema 3D is experimental on Virtual Desktop because [UEVR issue #409](https://github.com/praydog/UEVR/issues/409) reports double vision for its 2D screen at nonzero depth. Try Cinema 2D first; if the 3D scene is preferable, test VR Reduced Depth around 0.35. Confirm gameplay depth and presentation return afterward. The global rendering method is unchanged; the selector does not switch the renderer during gameplay.

## Alpha.12 individual casting acceptance

`tests/individual_casting.lua` checks full paths, simple and compound strokes, roll versus translation, circles, context gating, mirrored handedness, head yaw, no-motion rejection and 30/72/120 Hz. `tests/natural_adapter.lua` covers default-mode dispatch simulation, initial aim capture, completion-triggered named casts, voice interruption, tracking loss and legacy slot fallback.

On Quest 3S, first validate voice and the slot fallback. Select Individual Casting. For each spell, record expected action, recognized action, native effect and feedback. Repeat with bent and extended arms, high/low aim, small/large motions, both horizontal slash directions, and recovery/locomotion movements. Compare Diffindo with Levioso/Expelliarmus, Incendio with Glacius, Flipendo with Wingardium, Depulso with Confringo, and Alohomora with Cancel and Transformation. For a lock with no recognized lock class, use the native prompt/voice rather than relaxing the guard indiscriminately. Test named spells against both locked and unlocked targets and cooldowns. Confirm captured aim when final tip orientation differs; check that ongoing Wingardium resumes live aim. Measure correct, rejected and miscast attempts per class; synthetic traces do not establish physical accuracy.


## Alpha.13 headset diagnostics

This is an experimental diagnostic build, not an accepted release. In Hogwarts Legacy Config > Natural Spellcasting, enable **Record Gesture Diagnostics**. Use **Diagnostic: Intended Spell** to label the spell you are attempting; the label never influences recognition. Use F4 as the movement reference. Try each spell five times, with different comfortable arm positions and speeds. For contextual spells, first enter the required game context. Test basic attacks and the grip-based spells too. When holding RT, finish the stroke and pause briefly without releasing; subsequent strokes require a settled hand. Reset your arm between attempts (release RT during repositioning if necessary). Note any visual cast failures separately; engine calls in diagnostics are not proof of an in-game effect.

The session includes relative controller poses, timestamps, handedness, effort, context flags, intended spell, result, candidate distances/conditions, dispatch and feedback events. It contains no audio, credentials or raw UEVR log. Up to 512 traces and 2,000 events per session are kept. When labelled as a basic, defence, ancient or curse action, short 30 Hz shared-detector windows record both controllers and input flags even if no spell matches. Tracking loss, timeouts, early release and rejected moves are logged; quiet idle poses are not saved as attempts.

## Collect local diagnostics

Enable gesture diagnostics in Hogwarts Legacy Config, reproduce the issue, wait at least six seconds for any pending session flush and close the game. Run [`Collect-Diagnostics.bat`](../Collect-Diagnostics.bat). It creates a ZIP on the desktop containing UEVR and game logs, available gesture events and motion traces, current profile and graphics configuration, build metadata, crash reports, and GPU/CPU/OpenXR information. Review the ZIP before sharing it. It remains local until you choose to send it. Alpha.12 captures recognition events; alpha.13 adds labelled controller trajectories. The collector cannot reconstruct movements that were not recorded. Save files and raw memory dumps are outside the collection.

## Alpha.14 headset acceptance

Use Individual Casting and Record Gesture Diagnostics. First verify voice with Revelio and Accio; if no recognition event is logged, enable Check Mic Level and repeat. Then label each spell using Diagnostic: Intended Spell and try five gestures per spell. Hold RT throughout a series, pausing briefly between deliberate motions; try both arm positions and both horizontal slash directions. Lumos requires raising the hand first, then pressing RT. Cancellation uses an upward wrist flick near eye level while a continuous spell is active. Test a cooldown both equipped and unassigned. Unrecognized motions must be silent. A haptic after dispatch is not proof of an effect, so note actual effects independently. The diagnostic schema 2 adds directional/rotation features, candidate eligibility/scores, peak/end motion speed, trace sequence, cast API/input outcomes, haptic call results, and voice settings/level events. Raw audio is not recorded. Collect the local archive with Collect-Diagnostics.bat after waiting for the flush; use the existing opted-in upload workflow only if desired. Do not share unreviewed full archives publicly.

## Alpha.15 diagnostics defaults

Gesture diagnostics are enabled in the shipped configuration and the in-game checkbox default. Existing explicit disabled settings are preserved by the installer; run with `--diagnostics` or enable Record Gesture Diagnostics in the overlay to turn them on. Local traces stay on disk until you choose to collect or upload them. The rest of the Alpha.14 headset acceptance procedure is unchanged.

## Alpha.16 diagnostics reset

The first upgrade from older profiles enables local gesture diagnostics even if the saved checkbox was OFF. The old setting is superseded by a new setting in the runtime and packaged configuration. Disable Record Gesture Diagnostics after upgrading if desired; the new saved OFF value is respected on later launches and installs. No automatic upload or microphone audio recording occurs.
