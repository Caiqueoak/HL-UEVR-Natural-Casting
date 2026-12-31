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

1. Start with Virtual Desktop and the existing injector. Inject after shader loading. In a safe area check the first-person camera, hand tracking, wand aim, IK, HUD, movement, menus, jump and dodge. Check voice casting. Keep **Record Gesture Diagnostics** on.
2. Equip distinct spells across the four sets and cast each one. Reassign spells and repeat: only equipped spells are recognized.
3. Test Basic Cast, both circles, Lumos on and off, and Protego. Time a combat block and hold for Stupefy. Test Throw with a suitable prop and Ancient Magic with meter. Try all learned curses and repeat on cooldown.
4. Check Wiggenweld below full health. Retrieve a physical potion and bring it to your mouth. Confirm one inventory decrement. Check full health, leaving and re-entering the mouth zone, 3D wheel opening and double-tap, and gadget use.
5. Verify holstering, item pickup, inventory, boat, ladder, broom, Hippogriff, Graphorn and menu navigation. Try ordinary movement, headset adjustment, cutscenes, transitions and deliberate tracking loss. Look for unexpected casts, competing actions or stuck modifiers.
6. Record build ID, recognized action and timestamp, expected versus actual behavior, and game state. Retain `%APPDATA%\UnrealVRMod\HogwartsLegacy\log.txt`.

Physical controller tolerances, native action response and gameplay compatibility remain pending.

## Alpha.7 incremental acceptance

The alpha.6 headset log explicitly reported `[VoiceRecognizer] vosk: no model at .../plugins/voice/vosk/model`. Alpha.7 retains the exact model directory and voice DLL from alpha.5, and verifies the plugin's `model/am/final.mdl` layout. `tests/mod/test_voice.py` validates the grammar with the original installed DLL. The local synthetic Portuguese sample corpus improved from 21/38 exact matches to 35/38, including Revelio. The English corpus retained its existing results (at least 29/36 exact matches). These samples are not a substitute for the user's microphone and accent.

- Verify voice first on the existing Vosk backend. Check the newest `data/natural_casting_diagnostics_*.jsonl` for the canonical voice command and any errors. Use the original confidence and gesture effort.
- Repeat each gesture from the alpha.5 guide. The classifier source is identical; verify RT tap and RT + face shortcuts do not cast while natural controls remain active. Check the actual wand trail and point-down grip holster.
- In a duel, press R3 and send left/right stick inputs with Native Target Lock enabled. Inspect the native target indicator and the diagnostic lock state. Switch Native Target Lock off if needed to recover the original auto-targeting mode.
- Cast a spell, then attempt it during its normal cooldown through voice and each equipped slot. A confirmed blocked spell must emit two pulses and a red icon; the green icon should return when ready. Native slot casting must still use the game's own cooldown. Record the actual equipped spell, slot and feedback result.
- Check menus, ladders, potions, tutorial prompts, lockpicking and mounts. Use 2D Cinema in Cutscenes on/off and test both eyes over Virtual Desktop and normal depth restoration after the scene.

The diagnostic journal is a local record of commands and outcomes; it is written while the existing gesture logging option is enabled. It avoids depending on the injector's info-level output filter. Do not treat a logged gesture as proof that the game actually cast the intended spell.

## Spell lessons and subtitles (0.3.0)

`tests/mod/screens/lessons.lua` and `tests/mod/game/install.lua` cover the choice of the spell, the card, the wand, the game's button for each spell and the subtitle plane with stand-ins for the game. These points need the headset:

1. In a lesson for Revelio or Lumos, both hands are visible and the card is in front of the eyes, a bit below the middle, readable. The game's text is hidden.
2. The wand comes out by itself, one time.
3. Cast by the movement, then in another lesson by the word. The prompt closes. The diagnostics have `prompt tutorial=`, `lesson ... cast` and, when the game did not accept the cast, `pressed the game's button` (Revelio, Petrificus Totalis, Alohomora, Basic Cast) or `waits for the slot's button` (all other spells). In the second case the game's text is back and RT with its button closes the prompt.
4. A prompt for sprinting or the map keeps the game's text.
5. In a cutscene, read the subtitles with both eyes. They stay readable when the shot changes; the diagnostics have a `subtitles moved` line for each new distance. After the cutscene, the menus are at the usual distance.
6. With **Cutscene Camera in the Character's Head** on, the view is at the character's eyes, faces the same way as the body and does not show the inside of the head or the hair. The diagnostics have `head camera on`, or `head camera off:` with the reason. After the cutscene, the normal view and the head come back.

If a prompt does not close, note its name in the diagnostics.

## Alpha.8 cutscene modes

`tests/mod/screens/cutscenes.lua` verifies all four settings, adjustments within an active scene, idempotent callbacks, invalid depth clamping, restoration on exit and script reset. During headset acceptance, compare both eyes in the same dialogue scene using each mode. Cinema 3D is experimental on Virtual Desktop because [UEVR issue #409](https://github.com/praydog/UEVR/issues/409) reports double vision for its 2D screen at nonzero depth. Try Cinema 2D first; if the 3D scene is preferable, test VR Reduced Depth around 0.35. Confirm gameplay depth and presentation return afterward. The global rendering method is unchanged; the selector does not switch the renderer during gameplay.
## Collect local diagnostics

Enable gesture diagnostics in Hogwarts Legacy Config, reproduce the issue, wait at least six seconds for any pending session flush and close the game. Run [`Collect-Diagnostics.bat`](../tools/Collect-Diagnostics.bat). It creates a ZIP on the desktop containing UEVR and game logs, available gesture events and motion traces, current profile and graphics configuration, build metadata, crash logs, and GPU/CPU/OpenXR information. Review the ZIP before sharing it. It remains local until you choose to send it. Alpha.12 captures recognition events; alpha.13 adds labelled controller trajectories. The collector cannot reconstruct movements that were not recorded. Save files, raw memory dumps and the XML of crash reports, which can hold the login of the game, are outside the collection.

## Controls and mounts (alpha.27)

The software tests cover the rules and the buttons with mock callbacks. Nothing here was tried in the game. In the menu, **Controls** has two choices; change it on foot.

1. Restart Windows before the session, and note the frame rate and any freeze.
2. **Mounts.** Call the broom, the hippogriff and the Graphorn by voice and on the mount wheel. Ride each with the sticks, then by tilting the hands with the grips held. Boost, take off, land and get off with the buttons of HL_UEVR. No movement of the wand may cast.
3. **Controller.** RT casts the Basic Cast and RT with A, B, X or Y the slots; Y blocks, LB with RB is Ancient Magic, LB opens the wheel and the right thumbrest with the left stick is the directional pad. No movement, grip at the body or trigger at the head may do anything. A wand that was put away comes back to the hand.
4. Go back to Gestures without restarting: the movements, the places on the body and the wheel must work again.
5. Cast Ancient Magic from top to bottom ten times below full health: no potion may be drunk.
6. Let a cooldown end: the tip of the wand must show it once, and the panels on the hands must be the original ones.

## Spoken spells and freezes (alpha.28)

`tests/mod/casting/voice_cast.lua` and `tests/mod/helpers/spells.lua` prove, with stand-ins for the game, that a spoken spell waits for the next tick and that each native step is on the disk before it runs. `tests/tools/test_diagnostics.py` proves that the watcher records a frozen window and saves its stacks. The freeze was not reproduced, so only the game can tell whether it is gone.

1. Before the game, run `powershell -ExecutionPolicy Bypass -File tools\Watch-Game.ps1` and leave its window open. It writes `game_watch_<time>.csv` to the profile's `data` folder and ends with the game.
2. Save the game. Say Avada Kedavra ten times in fights, then other spells. Avada now has the game's own animation, also by movement.
3. If the game freezes, wait one minute for the stacks before you close it. The last `[Cast]` line of the journal names the step. `game_hang_<time>.dmp` holds a piece of the game's memory: do not share it.

## Stalls and frame share (alpha.29)

`tests/tools/test_spell_icons.py` keeps the icons small. `tests/mod/game/script_time.lua` and `frame_times.lua` cover the share of each callback. None of this ran in the game.

1. Check that the updater names alpha.29, then play with the watcher and fight.
2. Change spells and cast each equipped one twice. The second cast of a spell must never stall, and the first should stall only inside the game, between `activate` and `tool` in the journal.
3. `"kind":"performance"` lines have `busiest`: the callbacks by file and line, in milliseconds per frame. The `tool` lines name the classes to preload.

## Diagnostics and frame rate (alpha.24)

`tests/mod/casting/diagnostics.lua` proves that a flush adds only new lines, tries a failed write again and stops when the option is off. `tests/mod/game/frame_times.lua` covers the frame rate and the stalls. Speed on a real disk and inside the game was not measured.

1. Install, and check that the updater names alpha.28 and that the overlay shows the same version. The Diagnostics status must say Recording.
2. Play for ten minutes with fights. Lines with `"kind":"performance"` give, for ten seconds each, `fps`, `medianMs`, `p99Ms`, `slowestMs`, `slowestFlushMs`, `scriptMeanMs` and `scriptSlowestMs` for the mod's callbacks, `luaMb`, and the `stalls` with their time, `scriptMs`, `scene` and `lastEvent`. One `"kind":"system"` line has the resolution of each eye and the UEVR settings.
3. There must be no stall every two seconds. `slowestFlushMs` should stay the same at the beginning and at the end of the session.
4. Close the game, then collect the diagnostics before updating again.

## Aim acceptance

Highlight an enemy, keep your gaze on it, and perform a sideways or downward gesture that ends pointing elsewhere. Verify a basic attack, an equipped projectile and a voice spell use the highlighted enemy. Switch between two enemies with native R3 lock and verify each cast follows the currently highlighted actor. Try a puzzle target, Accio on a flying page, and a shot with no highlight: the latter should aim at headset center. Check the [Aim] log and native dispatch; line-of-sight, cooldowns, spell range and target eligibility still apply.

## Casting without stopping

Walk forward and cast while walking, first outside and then in combat. The character must keep walking, and the spell, its sound, its effect and its cooldown must be the same as before.

1. By movement: Basic Cast, Glacius, Depulso, Crucio.
2. By voice: "basic attack" and two equipped spells.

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


## Basic Cast isolation (alpha.22)

Cast three deliberate short downward wrist flicks with no modifiers; raise the wrist between them. Move your arm sideways, walk, turn, and lower the wand without rotating the wrist: no Basic Cast should occur. Hold RT, try successful and unsuccessful spell movements, and partially release RT; no basic shot should occur. Release RT while returning your hand to rest, then perform a new intentional flick. Test temporary tracking loss while RT remains held. Confirm the original RT behavior with the wand stowed. The trace records physical RT capture transitions and the pitch, duration and hand travel for accepted basic attacks.

## Playing the whole game

The software tests check that every listed screen releases the controls and that RT with a face button reaches the game. They do not run the game. In the headset, check in story order:

1. Character creation, including typing the name, then the prologue up to the first Basic Cast, Protego and Stupefy lessons.
2. The first lesson that teaches a spell: its tracing minigame must respond to the stick and buttons.
3. Buying from a shop with the wand drawn and then stowed. Choosing the wand at Ollivanders.
4. A lock: both sticks turn the discs, and casting works again after it opens or is cancelled.
5. With **Cast Slots with RT + A/B/X/Y** on, RT with a face button casts the four slots; RT with the right stick still jumps and dodges.
6. A dueling club fight, a broom race, a Room of Requirement edit, a beast rescue, the Deathly Hallows tale and a boss.

7. On foot, A jumps and B dodges, with the wand drawn and stowed. Leaning, crouching and walking during a fight must dodge nothing.

With diagnostics on, `[Native controls]` lines name each screen as it opens and closes. A screen that opens and never closes would keep casting off: report it.

## Tutorial and waist holster

Open the guide with F4 and also with LT near the eyes, and go through its eight pages. Test the waist, hip and chest zones, including looking down and to the sides and with the offhand out of tracking: each entry pulses once, a drawn wand shows at once, and a grip in front of the body takes nothing. Calibrate them and test again. Walk with the right thumb resting on the controller: no potion, menu or spell may start. Verify LT tap/double tap and normal walking. Open the Field Guide/map with the wand stowed; check native A/B, Y, RT, navigation, map zoom and settings.

The pictures of the movements must play: each card holds the start, moves along the path in the direction of the arrows and holds the end. Check their place over the page, that opening a page does not stall the headset, and that changing the page, closing the guide and changing the level leave no picture behind.

In the game's spell menu, hold the cursor on a spell: its movement must play at the bottom right without covering the spells or the spoken name. Move across several spells, leave the grid and close the menu.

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

Choose **Simulator**. The spell the mod would cast acts on the target and its name appears above it. There are three activities: **Free**, **Full sequence** and **Debug sequence**.

In free play the panel asks after each attempt which spell you wanted. Answer when you can: only answered attempts are used to judge the rules, and one without an answer stays unconfirmed. Attempts stay on this computer in `studio/recordings/`; delete the folder to forget them. `python studio/generator/attempts.py` shows how the current rules read them.

- **Quest controllers, headset not worn:** connect Virtual Desktop, open the Studio in Chrome and clear **I am wearing the headset**. Cover the sensor between the lenses so the headset stays awake, and stand it at chest height facing you: its cameras track the controllers. Press **Start the controllers**. **The headset faces me (reversed)** takes your direction as the opposite of the headset's, so left, right, forward and back are yours. Hold both hands in front of your chest and press A or X to centre; hold the wand controller at your brow and press B or Y for the exact head height, which Lumos, Ancient Magic and Protego need. Without that option, hold the wand controller at your brow pointing straight ahead and press any face button. Centre again if you move.
- **Quest controllers, headset worn (default):** connect Virtual Desktop, open the Studio in Chrome, choose **Controles do Quest** and press **Entrar no VR**. Y opens the menu; point the wand and pull its trigger. The room places itself in front of you once your head has been still for half a second; the menu can centre it again. It also hides the paths and leaves VR. A and B go to the game. X answers "yes, that one"; Y after an attempt opens the list to choose another. A stick to the side changes the spell.

- **Full sequence:** the simulator asks for every spell and command, 5 times in a row unless you choose another number, and shows its path. A wrong or missing spell starts that spell over; lost tracking, a trigger without a movement and the hand coming back do not count. If a movement gave nothing and the count did not move, press X (**I did it, nothing came out** on the page): movements without buttons leave no other trace. A stick skips a spell. After everything is done, **Approve this version** makes this version the one later changes are compared with.
- **Debug sequence:** the same, only for what changed since the approved version, and what may be mistaken for it, or only for what `studio/wanted-logs.json` names. Each item says why it is there. In an item that asks for the free trigger, whatever comes out while it is released counts against it and is recorded. An item that asks for a movement that must cast nothing counts each try in which nothing came out. `python studio/generator/selection.py` chooses again; the Studio does it by itself after a change.
- Afterwards, `python studio/generator/attempts.py` lists for each spell how often it came out, what came out instead and what the current rules would give.
- **Voice (Windows):** press **Cast by voice**, or **Voice** in the headset's menu, and allow the microphone. The browser asks once. Say the spell in Portuguese or English. The sound goes only to the server on this computer.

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

## Hand icon and preload (alpha.30)

1. **Icon.** Cast by movement and by voice. The back of the wand hand shows that spell, and a red bar that shrinks while it cools.
2. **First cast.** Wait a few seconds after loading, then cast each equipped spell twice. The log says `loaded before true` when the preload worked; compare the stall of the first cast with the second.
