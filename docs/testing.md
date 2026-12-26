# Testing

```powershell
python -m pip install lupa==2.8
python -B tests/mod/run.py
python -B -m unittest discover -s tests/tools
python -B -m unittest discover -s tests/guide
python -B -m unittest discover -s studio/tests
python -B tools/release/build_profile.py --source .\official-HogwartsLegacy.zip --output .\dist\HogwartsLegacy.zip
python -B tests/mod/run.py --archive .\dist\HogwartsLegacy.zip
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

`tests/mod/gestures/cancel_flick.lua` drives the original raw wrist detector at 30, 72 and 120 Hz for both hands, including reset of an unconfirmed stroke. The adapter tests an original upward-flick confirmation with a solo wand trigger below eye level, success-only feedback, suppression of further casts until trigger release, context loss, an offhand modifier, and voice interruption. The native cancellation helper recognizes only Lumos, Accio and Wingardium Leviosa and clears Accio beam effects. In the headset, activate each spell using both voice and motion where available. With the hand at chest height, press the wand trigger, pivot the wrist sharply up and hold for confirmation. Release and lower the wand slowly. Check normal spells, basic attack, menus and the same motion with no active continuous spell. Test aiming at targets above you with the hand at chest height.

The software traces cover lateral and downward basic attacks, short raw down-flick dispatch, neutral rearming, straight reaches without attacks, one cast per trigger press, the deliberate stationary Lumos pose, high-target slot 4 with RT already held, slot 2 diagonal versus slot 3 straight, both circles versus straight motion, conflicting modifiers, and Crucio direction reversal. The adapter sends a short native RT pulse only after a recognized bare strike; physical RT remains captured. Verify the native shot in the headset while standing and moving, then test aim at high targets, release recovery, and rapid alternating spells. Diagnostic records distinguish recognition (`recognized basic`) from delivery (`sent native input for basic`).

## Alpha.7 incremental acceptance

The alpha.6 headset log explicitly reported `[VoiceRecognizer] vosk: no model at .../plugins/voice/vosk/model`. Alpha.7 retains the exact model directory and voice DLL from alpha.5, and verifies the plugin's `model/am/final.mdl` layout. `tests/mod/test_voice.py` validates the grammar with the original installed DLL. The local synthetic Portuguese sample corpus improved from 21/38 exact matches to 35/38, including Revelio. The English corpus retained its existing results (at least 29/36 exact matches). These samples are not a substitute for the user's microphone and accent.

- Verify voice first on the existing Vosk backend. Check `data/natural_casting_diagnostics.json` for the canonical voice command and any errors. Use the original confidence and gesture effort.
- Repeat each gesture from the alpha.5 guide. The classifier source is identical; verify RT tap and RT + face shortcuts do not cast while natural controls remain active. Check the actual wand trail and point-down grip holster.
- In a duel, press R3 and send left/right stick inputs with Native Target Lock enabled. Inspect the native target indicator and the diagnostic lock state. Switch Native Target Lock off if needed to recover the original auto-targeting mode.
- Cast a spell, then attempt it during its normal cooldown through voice and each equipped slot. A confirmed blocked spell must emit two pulses and a red icon; the green icon should return when ready. Native slot casting must still use the game's own cooldown. Record the actual equipped spell, slot and feedback result.
- Check menus, ladders, potions, tutorial prompts, lockpicking and mounts. Use 2D Cinema in Cutscenes on/off and test both eyes over Virtual Desktop and normal depth restoration after the scene.

The diagnostic JSON is a local bounded trace of commands and outcomes; it is written while the existing gesture logging option is enabled. It avoids depending on the injector's info-level output filter. Do not treat a logged gesture as proof that the game actually cast the intended spell.

## Alpha.8 cutscene modes

`tests/mod/screens/cutscenes.lua` verifies all four settings, adjustments within an active scene, idempotent callbacks, invalid depth clamping, restoration on exit and script reset. During headset acceptance, compare both eyes in the same dialogue scene using each mode. Cinema 3D is experimental on Virtual Desktop because [UEVR issue #409](https://github.com/praydog/UEVR/issues/409) reports double vision for its 2D screen at nonzero depth. Try Cinema 2D first; if the 3D scene is preferable, test VR Reduced Depth around 0.35. Confirm gameplay depth and presentation return afterward. The global rendering method is unchanged; the selector does not switch the renderer during gameplay.
## Collect local diagnostics

Enable gesture diagnostics in Hogwarts Legacy Config, reproduce the issue, wait at least six seconds for any pending session flush and close the game. Run [`Collect-Diagnostics.bat`](../tools/Collect-Diagnostics.bat). It creates a ZIP on the desktop containing UEVR and game logs, available gesture events and motion traces, current profile and graphics configuration, build metadata, crash reports, and GPU/CPU/OpenXR information. Review the ZIP before sharing it. It remains local until you choose to send it. Alpha.12 captures recognition events; alpha.13 adds labelled controller trajectories. The collector cannot reconstruct movements that were not recorded. Save files and raw memory dumps are outside the collection.

## Alpha.17 casting rollback

The earlier alpha-specific tests describe historical implementations. Test alpha.17 using the current gesture mapping. In Natural mode verify keyboard/mouse dispatch and release, the four directional slots, set selection, bare swing, Lumos, both circles, Protego, Ancient Magic and curses. Switch to Glyph mode and verify the original glyph confidence, draw/release, hand icon, repeat flick and cancel flick. Verify there are no AIO key events in Glyph mode. Check voice first with the original Vosk grammar and the microphone level indicator. Switch backend or restart recognition from the overlay if required. Test voice in both modes and verify normal spell cooldowns. Use Record Gesture Diagnostics to capture labelled attempts and the local collector after testing. The physical headset and microphone remain necessary to validate the actual game effects.

## Alpha.18 Deluxe Local Profile acceptance

1. Install alpha.18 and inject with UEVR Deluxe Local Profile; verify the overlay version and Diagnostics status says Recording.
2. With the wand drawn, speak Lumos and Accio independently, then test All-in-One gestures and the legacy glyph mode. Check whether a spell actually appears, not only a controller pulse.
3. Wait at least five seconds after the final attempt, then collect diagnostics **while the game is still running**, before updating or reinstalling the profile. The archive should contain a fresh session JSON (schema 2), startup/voice lifecycle events, and motion/dispatch attempts.
4. If the status reports a write error, preserve the injector log and collect anyway; the inventory identifies missing or stale sessions and candidate local profiles. Native input accepted or a cast requested is not proof of an in-game spell effect.

## Alpha.19 continuous RT acceptance

Keep RT held during the entire sequence: move down without a match, sweep right, return left, sweep right again, thrust forward. Expect Slot 1 twice and Slot 3 once. Repeat using slower, shorter motions and an extended arm with a diagonal lateral sweep. Hold the hand still or move in small random jitter: expect no spell. Perform a single long sweep: expect one cast request. Physical game cooldowns may prevent the effect from repeating even when the mod dispatches correctly. Check stroke evidence and the native input dispatch in the diagnostic session.

### Aim acceptance

Highlight an enemy, keep your gaze on it, and perform a sideways or downward gesture that ends pointing elsewhere. Verify a basic attack, an equipped projectile slot and a voice/glyph spell use the highlighted enemy. Switch between two enemies with native R3 lock and verify each cast follows the currently highlighted actor. Try a puzzle target, Accio on a flying page, and a shot with no highlight: the latter should aim at headset center. Check the [Aim] log and native dispatch; line-of-sight, cooldowns, spell range and target eligibility still apply.

## Casting without stopping

Walk forward and cast while walking, first outside and then in combat. The character must keep walking, and the spell, its sound, its effect and its cooldown must be the same as before.

1. Natural Spellcasting: Basic Cast, Glacius, Depulso, Crucio.
2. Voice: "basic attack" and two equipped spells.
3. All-in-One (Slots): Crucio, Imperio and Avada Kedavra.
4. All-in-One with **Cast Slots Without Stopping** on: cast each of the four slots in two sets. If another spell than the one shown in the slot comes out, turn the option off and note both names.

Lumos, Incendio, Reparo, Wingardium Leviosa and Accio outside combat still stop the character.

## Voice

`python -B studio/generator/voice.py <folder>` measures 16 kHz mono recordings named `<Spell>_anything.wav` with the words and the model that the game loads. On 702 synthetic samples (Windows voices, three speeds and three pitches):

| | Right before | Right now | Delay after the word, median and 90% |
| --- | --- | --- | --- |
| Brazilian voice | 228 of 342 | 340 of 342 | 110 and 270 ms |
| Two American voices | 302 of 360 | 351 of 360 | 130 and 220 ms |

Before means the official words with the same model setting; with the official setting a third of these samples had a median delay of 190 ms (Portuguese) and 150 ms (English). No sample gave another spell; 14 did before. In 60 synthetic sentences of ordinary talk 5 spells came out, as many as before. The words were chosen with these same voices, so expect less from a real one: only your own voice in the headset shows it.

In the game, say each equipped spell five times in a normal voice and note the ones that fail or are late. Talk normally for a minute and note any spell that comes out.

## Alpha.20 voice-only acceptance

The alpha.19 motion, targeting and UI runtime remain the base. The original Vosk DLL and model with the restored alpha.12 phonetic aliases recognize 35/38 local synthetic PT-BR commands (21/38 with the alpha.19 grammar) and 30/36 English sample commands. The lifecycle test verifies the upstream VoiceStart/VoiceSettings sequence, a level-change reassertion without VoiceStop, explicit restart and cancellation of stale restarts. In the headset, verify Check Level detects speech, disable it, cast Revelio, Accio and Lumos by voice, change levels, repeat the commands, then test the explicit restart button. Collect the diagnostic archive before updating again. Sample results do not establish headset microphone accuracy.


## Alpha.21 acceptance

Original Vosk vocabulary validation covers 95 phrases and 36 commands. The individual classifier is tested at 30, 72 and 120 Hz, including mirrored and contextual gestures. The adapter test verifies that individual Depulso dispatches by name without keyboard slot input and preserves LT. Test all three modes with a headset, including native spell availability, cooldown, cancellation, targeting, voice capture and feedback. Use the standalone diagnostic collector to capture failed attempts.


## Basic Cast isolation (alpha.22)

In both natural modes, cast three deliberate short downward wrist flicks with no modifiers; raise the wrist between them. Move your arm sideways, walk, turn, and lower the wand without rotating the wrist: no Basic Cast should occur. Hold RT, try successful and unsuccessful spell movements, and partially release RT; no basic shot should occur. Release RT while returning your hand to rest, then perform a new intentional flick. Test temporary tracking loss while RT remains held. Confirm the original RT behavior outside natural wand gameplay and in Glyph mode. The trace records physical RT capture transitions and the pitch, duration and hand travel for accepted basic attacks.

## Playing the whole game

The software tests check that every listed screen releases the controls and that RT with a face button reaches the game. They do not run the game. In the headset, check in both movement modes, in story order:

1. Character creation, including typing the name, then the prologue up to the first Basic Cast, Protego and Stupefy lessons.
2. The first lesson that teaches a spell: its tracing minigame must respond to the stick and buttons.
3. Buying from a shop with the wand drawn and then stowed. Choosing the wand at Ollivanders.
4. A lock: both sticks turn the discs, and casting works again after it opens or is cancelled.
5. RT with A, B, X and Y casts the four slots; RT with the right stick still jumps and dodges.
6. A dueling club fight, a broom race, a Room of Requirement edit, a beast rescue, the Deathly Hallows tale and a boss.

7. On foot, A jumps and B dodges, with the wand drawn and stowed. In combat, lean quickly to each side and back without a step: the character dodges that way once, and not again when you come back. Look around, crouch, cast and drink during a fight: nothing may dodge. If the character goes another way than the lean, note the movement orientation in the settings.

With diagnostics on, `[Native controls]` lines name each screen as it opens and closes. A screen that opens and never closes would keep casting off: report it.

## Tutorial, waist holster and set switching (alpha.23)

Open the guide with F4 and also with LT near the eyes, and go through its eight pages. Test the waist, hip and chest zones in all three modes, including looking down and to the sides and with the offhand out of tracking: each entry pulses once, a drawn wand shows at once, and a grip in front of the body takes nothing. Calibrate them and test again. Walk with the right thumb resting on the controller: no potion, menu or spell may start. In Slots mode test LT with each cardinal thumbstick deflection, hold a direction for one second, centre and choose another direction without releasing LT; releasing LT before centring does not move you. Verify LT tap/double tap and normal walking. Open the Field Guide/map with the wand stowed; check native A/B, Y, RT, navigation, map zoom and settings.

The pictures of the movements must play: each card holds the start, moves along the path in the direction of the arrows and holds the end. Check their place over the page, that opening a page does not stall the headset, and that changing the page, closing the guide and changing the level leave no picture behind.

In the game's spell menu, hold the cursor on a spell: its movement must play at the bottom right without covering the spells or the spoken name. Move across several spells, leave the grid, close the menu and change the casting mode; Glyph mode must show the glyph.

## Studio

```powershell
python -m pip install lupa==2.8
cd studio
npm install
npm run start
```

The browser opens by itself. The first run checks every reference motion, then samples tolerances in the background at idle priority; later runs reuse the result. Set `PYTHON` if `python` is not on the path. `npm run generate -- --check` fails when a reference motion does not cast its own spell.

After changing a gesture, its reference motion or the drawing code, run `npm run guide` and commit `mod/data/tutorial/` and `studio/guide.json`. `python -B -m unittest discover -s tests/guide` fails until this is done.

### Simulator

Choose **Simulator**. The spell the mod would cast acts on the target and its name appears above it. There are three activities: free play (**Livre**), the full sequence (**Sequência completa**) and the debug sequence (**Sequência debug**).

In free play the panel asks after each attempt which spell you wanted. Answer when you can: only answered attempts are used to judge the rules, and one without an answer stays unconfirmed. Attempts stay on this computer in `studio/recordings/`; delete the folder to forget them. `python studio/generator/attempts.py` shows how the current rules read them.

- **Mouse and keyboard:** click the scene. The controls are listed in the panel.
- **Quest controllers, headset not worn:** connect Virtual Desktop, open the Studio in Chrome and clear **Estou com o headset na cabeça**. Cover the sensor between the lenses so the headset stays awake, and stand it at chest height facing you: its cameras track the controllers. Press **Ligar os controles**. **O headset está de frente para mim (invertido)** takes your direction as the opposite of the headset's, so left, right, forward and back are yours. Hold both hands in front of your chest and press A or X to centre; hold the wand controller at your brow and press B or Y for the exact head height, which Lumos, Ancient Magic and Protego need. Without that option, hold the wand controller at your brow pointing straight ahead and press any face button. Centre again if you move.
- **Quest controllers, headset worn (default):** connect Virtual Desktop, open the Studio in Chrome, choose **Controles do Quest** and press **Entrar no VR**. Y opens the menu; point the wand and pull its trigger. The room places itself in front of you once your head has been still for half a second; the menu can centre it again. It also hides the paths and leaves VR. A and B go to the game. X answers "yes, that one"; Y after an attempt opens the list to choose another. A stick to the side changes the spell.

- **Full sequence (Sequência completa):** the simulator asks for every spell and command of the mode, 5 times in a row unless you choose another number, and shows its path. A wrong or missing spell starts that spell over; lost tracking, a trigger without a movement and the hand coming back do not count. If a movement gave nothing and the count did not move, press X (**Fiz e nada saiu** on the page), or Y with the mouse: movements without buttons leave no other trace. A stick skips a spell. After everything is done, **Aprovar esta versão** makes this version the one later changes are compared with.
- **Debug sequence (Sequência debug):** the same, only for what changed since the approved version, and what may be mistaken for it, or only for what `studio/wanted-logs.json` names. Each item says why it is there. `python studio/generator/selection.py` chooses again; the Studio does it by itself after a change.
- Afterwards, `python studio/generator/attempts.py` lists for each spell how often it came out, what came out instead and what the current rules would give.
- **Voice (Windows):** press **Lançar com a voz**, or **Voz** in the headset's menu, and allow the microphone. The browser asks once. Say the spell in Portuguese or English. The sound goes only to the server on this computer.

The simulator does not run the game. All spells compete, which is harder than in the game; [architecture](architecture.md#studio) lists the other differences. Reading the controllers and the body was tested with a simulated WebXR device, and the voice with synthetic speech, not with a headset or a person.

## Continuous Natural Spellcasting acceptance (pending)

Software tests use synthetic motion. They do not establish comfort, real tracking noise or in-game response. In a safe area with diagnostics enabled:

1. **Axes.** Hold each controller level with the palm facing inward, then palm up. Sweep sideways with the palm up (Incendio) and with the palm inward (Diffindo) with each hand. A swap means the palm sign is wrong. The Studio simulator can check this first.
2. **One spell per press.** Cast Diffindo, keep RT held and push: only Diffindo. Release, press again and push: Depulso.
3. **Returns.** Push and bring the hand back with RT held, at once and after a second: only Depulso.
4. **Tempo.** Cast Depulso, Flipendo and Reparo quickly, normally and very slowly.
5. **Prefixes.** Compare Descendo with Flipendo, Accio with Confringo and Arresto Momentum, and Depulso with Transformation. Note any delay that feels wrong.
6. **Taking hold.** Press RT and the wand's grip and lift: only Wingardium Leviosa, and the game's right shoulder button does nothing.
7. **Unwanted casts.** Hold RT while aiming, walking and turning for two minutes. Record every cast.
8. **After release.** Finish Arresto Momentum or Cancel, release RT and lower the wand quickly. This can cast Basic Cast; report whether it bothers you.
9. **Arms.** Repeat a few gestures with the other wand hand, seated and standing.

## All-in-One movements

This section replaces the slot, set and Basic Cast steps above for the All-in-One (Slots) mode. `tests/mod/gestures/slots.lua` checks the limits of every rule and `tests/mod/gestures/characterization.lua` pins the behaviour that was compared with the original mod.

In the headset, with the bridge ready:

1. Hold RT and cast slots 1–4 as in the [gesture mapping](gesture-mapping.md#all-in-one-slots), each ten times. Repeat slot 1 without releasing RT.
2. Repeat the four movements slowly: nothing should be cast.
3. Hold LT and sweep the free hand in the four directions. The set should change and the wheel should stay closed. Tap LT: the wheel should open. Walk with LT held.
4. Swing without buttons for a basic attack. Walk, turn and lower the wand: no attack should occur.
5. Test Revelio, Compass, Lumos, Protego, Ancient Magic, Ancient Magic Throw and the three curses.
6. Return to Natural Spellcasting and confirm that Basic Cast is again the wrist flick.
