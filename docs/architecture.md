# Architecture

The profile provides three exclusive casting modes on HL_UEVR v2.1.1. Natural Spellcasting restores the alpha.16 named gesture classifier, with full-stroke capture, ambiguity rejection, native named dispatch and buttonless wrist flick. All-in-One (Slots) uses the existing independent motion detector and local SimInput Bridge. HL_UEVR Glyph uses the original gesture plugin, model and flick callbacks. The bridge is required only for the slots mode; Glyph is its fallback when unavailable.

Voice recognition uses the official DLLs, acoustic model, settings and lifecycle callbacks. The movement detector never controls voice capture. The plugin reads 40 ms of sound at a time and casts when four reads in a row give the same spell, so a spell needs at least 0.16 s of certainty; that rule is inside the closed plugin. After a spell it waits for 8 quiet reads and half a second. What we can change is how soon the model answers: `--frames-per-chunk=3` in `model.conf` makes it answer in smaller steps. The words are in `keywords.txt`, written with English words of the model that sound like the spell; the additions for a Brazilian accent are at the end. `studio/generator/voice.py` repeats these rules outside the game and measures recordings.

The optional local diagnostic session records recognition events and bounded controller trajectories. The collector packages local logs and settings without sending them to the repository. The existing independent lock, cutscene presentation, holster and device configuration migration remain intact.

The ZIP builder overlays committed changes on the official release. The build replaces the entire upstream tutorial directory with the authored Brazilian Portuguese guide and button artwork. Every movement in the guide is drawn from the Studio's reference motions, the same frames that are checked against the shipped rules; the pages hold only text. `npm run guide` in `studio/` renders them on Windows (Pillow, Segoe UI and an installed Chrome or Edge):

1. `render_tutorial.py --plan` lists the gestures on the pages.
2. `server/render-guide.mjs` opens `guide.html` in a hidden browser, which draws each movement with the Studio's scene, path and camera.
3. `render_tutorial.py --captures` puts the last frame on the page and writes the frames to `mod/data/tutorial/motion/` and their places to `mod/data/tutorial/animations.json`.

`mod/scripts/natural_casting/screens/guide_animation.lua` lays one image over each picture and changes its texture; Unreal cannot play a GIF. It loads one file per frame, and if a file is missing the still picture on the page remains. The same helper plays the hovered spell's movement in the game's spell menu, in the corner where upstream shows the glyph; Glyph mode keeps the glyph. In All-in-One only the actions with a movement of their own have a picture, because the other spells are cast by slot. `tests/guide/test_guide.py` compares the poses and the drawing code behind the pictures (`studio/guide.json`) with the current ones, so CI fails when a movement changes and the guide was not rendered again.

## Continuous RT recognition (alpha.19)

The All-in-One detector scans recent coherent position-path suffixes over a 300 ms rolling window. Only wand-trigger gestures use the relaxed movement thresholds; native cooldowns and the existing action map are retained. Pose orientation separates angled push/pull, straight thrust and exploration gestures. The active stroke stays latched through the same continuous motion and ends on a direction change, compatible pose change, or a brief pause. The logs include displacement, duration, direction, tip and palm for a matched stroke. Grip, LT, buttonless, glyph and voice rules are unchanged.

## Highlighted-target aim (alpha.19)

Native spell delivery preserves the game's target destination when the player has a valid highlighted actor, instead of replacing it with a physical wand ray. Immediate casts explicitly receive the live highlighted actor and native aim point (actor position if the native point is unavailable). With no highlighted target, both paths use the headset ray. The auto-target focus direction also follows the headset when unlocked, so a casting stroke cannot turn it toward the wand. Native lock, placement/manipulation behavior after a spell begins, line-of-sight and spell eligibility remain game-owned. Missing headset tracking leaves the native destination intact. This policy is shared across casting modes and does not depend on a saved auto-aim toggle.


## Basic Cast exclusivity (alpha.22)

Natural Spellcasting has one short downward wrist-rotation detector. It rejects translation-only swings and competing inputs, works at any height, and rearms after upward wrist recovery. The fastest moment of the wrist must reach 700 degrees per second for 0.03 s: over the user's recordings this keeps 36 wanted attacks instead of 31 and leaves 4 unwanted ones instead of 10. Raw RT is sampled before remapping. Its capture is independent of motion readiness and lasts through temporary context/tracking loss until physical release; the native RT tap-to-attack handler is disabled during capture. Buttonless recognition is inhibited while RT is partly or fully down, and for a brief interval after competing input. Glyph mode keeps its original controls.


## Controls and body zones

`studio/controls.json` is the only list of what the player can do. `render_tutorial.py` draws the guide's pages from it, `tools/guide/controls.py` writes [controls.md](controls.md) and the training simulation takes its texts from it. Every entry names its inputs as a place, a press and a situation; `tests/guide/test_controls.py` fails when two entries share all three. Named spells are not on the pages, because the game's spell menu plays their movements.

`gestures/body_zones.lua` places the waist, the other hip and the chest relative to the base of the neck, estimated from the headset, and to the direction of the body. The body follows the head only beyond 40 degrees or slowly, so looking down or around does not move the zones. A hand that enters a zone gets a short pulse, and a grip up to 0.15 s after leaving still counts. The calibration moves a zone by up to 15 cm per axis. The chest goes from 14 to 35 cm below the neck, so a hand on its way to the mouth takes nothing. The left hand often passes the middle on its way to the healing potion, so the item begins 7 cm to the right of it; both follow the calibration of the chest. The waist begins 50 cm below the neck, under the hands that begin a curse, whose grip it would otherwise take. `holster.lua` keeps a wand the player drew visible while the game still hides it. The grip priorities are in `grip_priority.lua`; an item in hand and the ladder come before the zones.

`gestures/body_dodge.lua` follows the same base of the neck, which turning or tilting the head does not move. In Natural Spellcasting, in combat on foot, with no trigger or grip held, a lean of 10 cm within 0.25 s to a side or backwards presses B for 0.15 s with the left stick toward the lean. No step is needed. Coming back is not another dodge: the next one waits until the player is within 5 cm of the starting place, or has stayed away for 3 s. A lean starts from a place where the player stood: a neck that moved more than 5 cm in the 0.25 s before, or that goes up or down more than 0.4 times as far as aside, is walking, getting up or bending down. The place of the neck must also have been known for 0.375 s, so a player who is moving when the tracking comes back does not dodge. Nothing dodges while a controller is not tracked, as when the player puts them away. Leaning forward and crouching do nothing. The option `body_dodge` turns it off.

RT with a face button and UEVR's directional pad on the right thumbrest repeat what gestures do, so both are options and off by default.

## Gesture catalog

`mod/scripts/natural_casting/gestures/catalog.lua` is the single source of the recognition thresholds. `individual` configures the Natural Spellcasting classifier and capture; `shared` configures the wrist flick, curses, throws, zones and cooldowns that Natural Spellcasting takes from `gestures/actions.lua`; `allInOne` configures `gestures/slots.lua`. Predicates stay in the recognizers. The ZIP builder ships the catalog with them.

`tests/mod/gestures/characterization.lua` hashes the decisions for seeded random trajectories and `tests/mod/gestures/boundaries.lua` covers limits those trajectories do not reach. A changed expectation means recognition behaviour changed and needs headset acceptance.

Adapter limits (pose reading, view test, grip zones) remain outside the catalog. Three conditions cannot bind when raised by 15%: `circle.closeDistance` and `circle.efficiency` are covered by `circle.travel` and `closeRatio`, and `crucio.maxDepthSpeed` by `curse.depthSpeed`.


## All-in-One movements

`gestures/slots.lua` follows the original 2.1 mod: each frame it measures speed, dominant axis and hand pose, and starts a gesture above one speed and ends it below a lower one. In this mode it replaces the rolling-path strokes and the shared wrist flick described above. Sets are the exception: at the user's request `casting/set_selector.lua` selects them with LT and the movement stick instead of the original's free-hand sweep. The stick must be centred under LT first, so tapping LT while walking changes nothing.

The measurements must match the original, so the detector does not use the head-relative aim poses of the other modes. `gestures/pose.readGripPoses` reads the raw UEVR poses with `vr.get_pose`, which returns the grip pose. Velocities are absolute in tracking space, with axes from the head's current heading. In the Studio the grip pose is derived from the aim pose with the Quest's 45° offset, or measured when real controllers are connected.

## Native controls

The casting layer takes RT (and LT in All-in-One) only while the player walks with the wand drawn. It stands down when the game is paused, in a cutscene, or when the UI configuration disables remapping or input. `screens/native_screens.lua` adds the moments that none of these cover: shops, wand and appearance choices, the spell lesson and lockpicking. They keep casting off until they close or the level changes.

**Casting without stopping.** The game's own cast plays an animation that stops the character. `spells.lua` avoids it with `SpellHelper:CastSpellImmediate`, as upstream does for voice, glyphs and the RT tap, and starts the cooldown itself. This now also covers Basic Cast in Natural Spellcasting and by voice, and Crucio, Imperio and Avada Kedavra in All-in-One. Spells that continue while they are held (Lumos, Incendio, Reparo, Wingardium Leviosa and the room's three, and Accio outside combat) need the game's own cast and keep it. All-in-One slots are the game's keys, so they keep it too, unless **Cast Slots Without Stopping** is on: then `game/equipped_spells.lua` names the spell in the slot. The game does not document the order of the slots, so this option is off until it is confirmed in the game; when the answer is not certain the key is used.

RT with a face button always casts the game's own slot. `casting/session.lua` reads the physical buttons before the right stick is remapped to jump and dodge, shows RT to the game 50 ms before the button, and ignores movements until RT is released.

## Where things are

| Folder | What it is responsible for |
| --- | --- |
| `mod/` | The profile as the game loads it. The names in the ZIP are relative to it. |
| `mod/scripts/natural_casting/` | Everything of ours inside the game. HL_UEVR's own modules stay in `libs/` and `helpers/`. |
| `studio/src/scene`, `movement`, `page` | The 3D figure; what is drawn about a movement; the page around it. |
| `studio/src/simulator` | The training room: `input` (mouse, headset, body), `room` (what is around the player) and `screens` (menu, boards and their words). `simulator.js` coordinates them and `review.js` keeps what each movement did and meant. |
| `studio/generator`, `studio/server` | The reference movements played through the mod's rules, and the development server. |
| `tools/` | Programs for the player. The distributed standalone launchers download `tools/*.py` and the collector from `main`, so their names and place must stay, and they may only import each other. |
| `tools/release/`, `tools/guide/` | Programs for us: the ZIP, and the guide's pages. |
| `tests/mod`, `tests/tools`, `tests/guide`, `studio/tests` | The tests of each of these parts. |

Inside `natural_casting/`, `gestures/` recognizes movements and knows nothing about the game, `casting/` turns buttons and movements into spells, `screens/` handles the game's screens, and `game/` joins them to HL_UEVR. `tests/mod/test_architecture.py` fails when one of them uses a part it should not.

## Recognition modules

| Module | Responsibility |
| --- | --- |
| `gestures/catalog.lua` | Thresholds. |
| `gestures/vector.lua` | Vector helpers. |
| `gestures/pose.lua` | Reads tracked controllers as head-relative poses, and keeps a stroke in its starting heading. |
| `gestures/spells/features.lua` | Measures a hand path. |
| `gestures/spells/classifier.lua` | Evaluates the named-spell rules, ranks them and rejects ambiguous results. |
| `gestures/spells/path.lua` | Keeps the hand path and finds corners, stops, wrist turns, loops and straight ends. |
| `gestures/spells/prefix.lua` | Decides whether a finished gesture may still become a longer one. |
| `gestures/spells/capture.lua` | Finds strokes while RT is held and casts them in order. |
| `casting/dispatch.lua` | Turns an action into a native spell or a bridge key. |
| `gestures/spells/recognizer.lua` | Joins capture and classifier for Natural Spellcasting. |
| `gestures/actions.lua` | Natural Spellcasting outside the named classifier: Basic Cast, Protego, Ancient Magic and curses; the holster and chest zones. |
| `gestures/slots.lua` | Every All-in-One movement. |
| `casting/session.lua` | Adapter: input capture, context gates and orchestration. |
| `casting/wand_trigger.lua`, `casting/set_trigger.lua` | Who owns RT, and LT with the stick in All-in-One. |
| `game/install.lua` | The one call that `main.lua` makes. It lists the parts below. |
| `game/modes.lua` | The selected mode, and Glyph as the fallback without the bridge. |
| `game/availability.lua` | When a movement may act: not in menus, cutscenes, shops or without the wand. |
| `game/body_grips.lua` | Taking the book and the wand from the body, and the calibration. |
| `gestures/body_dodge.lua`, `game/body_dodge.lua` | The lean that dodges, and the button and stick it presses. |
| `game/feedback.lua` | Pulses, the spell icon and the target lock. |
| `game/recorder.lua` | The local diagnostics. |
| `game/equipped_spells.lua` | The spells in the player's sets. |

## Continuous Natural Spellcasting

`gestures/spells/capture.lua` follows the hand for as long as RT is held. These events end a stroke:

- the hand rests; "rest" is relative to the stroke's own peak speed, so tempo does not choose the spell;
- a sharp turn in the path;
- a closed, round loop;
- the hand stops while the wrist keeps turning, or the wrist cocks and snaps back;
- RT is released.

One press of RT casts one spell. The first spell found spends the press, so what the hand does afterwards, such as coming back, casts nothing until RT is pressed again. A movement without a spell does not spend it.

**Likeness.** `gestures/spells/classifier.lua` gives each spell the player may mean a likeness from 0 to 1, and the closest wins; there are no exact shapes to draw. `game/equipped_spells.lua` reads the four sets from the game's `QuickActionManager` once a second. Spells outside the sets are not considered, and the selected set gets a small advantage. When the answer looks incomplete, every spell stays possible.

The longest movement that forms a gesture wins. Next to other motion, a straight gesture needs at least 12 cm and a fairly straight path. An isolated stroke keeps the classifier's own limits.

**Prefixes.** Some gestures begin with another complete gesture. The shorter one waits only while the hand still moves toward the longer one:

| Finished movement | Waits for | While |
| --- | --- | --- |
| Down | Flipendo | the hand turns up |
| Down (near a beast) | Nab-Sack | the hand turns any way |
| Lift | Bombarda | the hand turns down |
| Hand drawn back | Confringo | the hand turns forward, or rests with the tip over the shoulder |
| Lift or pull that ends with the tip up | Arresto Momentum | the hand rests |
| Lift, palm up (room) | Conjuration | the hand turns forward |
| Sideways, palm forward (room) | Evanesco | the hand turns down |
| Push that started to twist | Transformation | the wrist still turns |
| Any corner | A circle | corners keep turning the same way |

Only equipped spells are waited for.

**Curses.** `gestures/actions.lua` compares where each gripped hand was during the last second. Distance and direction decide, not speed or synchrony. Imperio waits until the wand hand stops, because drawing back may be the start of a thrust. A thrust is over once the wand has come back 5 cm, so taking the hands forward for the next Imperio is no Avada Kedavra.

**Neighbours.** What keeps similar movements apart:

| Pair | Difference |
| --- | --- |
| Bombarda, Confringo | a hammer goes up, a throw is drawn back: the hand rises less than 1.5 times as far as it goes back |
| Bombarda, Levioso | the tip strikes too; a lifted hand that only comes back down is still a lift |
| Arresto Momentum, Levioso | the tip points up and the hand stops |
| Expelliarmus, Diffindo or Levioso | the palm faces forward |
| Beast and Room movements | near a beast or in the Room there is no fight, so a scoop, an open free palm or a brush with the palm forward mean them |

**Taking hold.** The wand's grip pressed while RT is held means that the wand takes hold of something, so only Wingardium Leviosa is read. That grip belongs to the movement until the hand opens. Without RT, the wand's grip belongs to the movements anywhere in front of the body, in Natural Spellcasting also with the hand hanging low, or above the head; the waist, the ear, items, ladders and wheels have a higher priority, and a wand that hangs down leaves the grip to the game.

**Limits.** Moving the hand to its starting position with RT held is itself a movement and may spend the press. Go there first, then press RT.

## Studio

`studio/` is a development tool and is not part of the ZIP. `generator/references.py` defines one motion per gesture, sized from the catalog. `generator/production.lua` plays its frames through the installed adapter, substituting only UEVR and game callbacks. The browser renders those recorded frames without interpolation and contains no recognition rules. `server/gesture-data.mjs` runs one generator at a time and restarts it when `mod/scripts/natural_casting/` or `studio/generator/` change; files are replaced only when complete.

UEVR uses x forward, y right, z up; Three.js uses x right, y up, -z forward. The palm is minus the UEVR right vector on the right hand and plus on the left, as in `gestures/pose.lua`. This agrees with the OpenXR aim pose, whose x axis points right: a level right controller has its palm to the left.

The **simulator** sends live poses to the same adapter. `src/simulator/input/` reads the mouse or, through WebXR, the real controllers; `server/recognizer-session.mjs` passes each frame to `generator/live.py`, which keeps one adapter session and reports every cast and rejected stroke. As UEVR does for attached components, it takes the position from the grip pose and the orientation from the aim pose. The head is the headset, or a fixed point set by holding the wand controller at the brow. While the headset is worn, `simulator/screens/headset.js` draws the same scene in it with a renderer of its own. The scene is moved so that the mannequin's head is where the player's was when they last centred it; the recognizer still receives the live head. `layers.js` keeps the mannequin's head on the page, because the player's eyes are inside it, and the boards in the headset. The body stands under the player's head and turns with the yaw that `gestures/body_zones.lua` reports; it is solid in the headset and see-through on the page. The selected gesture supplies the mode and context; free play has no context. A headset that stands in front of the player gives the player's direction as the opposite of its own, and the hands or the brow give the place of the head.

The room is a game around that session. `room.js` holds one target and plays the effect of whatever the adapter cast; `effects.js` describes each effect as a function of time, on the original shapes of `props.js`. `menu.js` is operated by pointing the wand, and casting is off while it is open. The words come from `studio/controls.json`.

**The same rules as the game.** `generator/world.lua` loads the mod's own grips, body zones, holster and head buttons around the casting session, and reports each button that reaches the game. An attempt is right only when it gives exactly what was asked for. These parts differ from the game:

- The game itself is missing: every spell competes, a cast is always accepted, and Protego always blocks.
- The potion wheel is a stand-in that only takes an item at the chest and drinks it at the mouth.
- Nobody attacks: a lean dodges whenever the selected spell needs no beast, Room or lock.
- The wheels, sets, turning, ladders, mounts, boats and picking things up are not asked for.
- A grip of the right hand at the right ear makes the hands anew and also reaches the game as RB. That is what HL_UEVR does.

**Voice in the simulator.** `input/microphone.js` sends 40 ms pieces of plain sound to the development server, and `recognizer-session.mjs` passes them to `generator/listen.py`. That script loads the mod's own library, model, words and commit rule through `voice.py` and names the spell with `casting/spoken_words.lua`, as `main.lua` does. The sound stays on the computer and is not stored. A spoken spell is not an attempt, so it is neither recorded nor asked about. The library runs on Windows only.

**Sequences.** `streak.js` counts one spell or command at a time and decides which attempts are failures. The recording of each one carries `streak`: the run, the number asked, the count and the verdict (`hit`, `done`, `miss` or `ignored`), and `movement`, the version of the movement it was made for. The spell asked for is in `selected`; it does not become a confirmed meaning. Every item starts with open hands: what was still held when it began is ignored until released. After the last repetition only a second spell from the same press counts against it.

**Debug sequence.** `generator/selection.py` compares the current version with the one the player approved, in `studio/recordings/approved.json`. It chooses a gesture when its movement or limits changed, or when at least two recordings give another result now; then what those recordings mistake for it, and the commands that use the same button. A gesture that the player completed without a miss, and whose recordings still give it, is left out. A command stays until the player completed it once, because no test replays a person's commands. While `studio/wanted-logs.json` names something, only that is asked for, so the sequence stays as short as the change needs. Every entry carries its reasons, which the simulator shows. A recording made for a movement that is no longer taught is left out. After the full sequence the player can approve the version, and later changes are compared with it.

**Centring.** `input/centring.js` lets the room follow the head after entering VR, after the headset is worn again and after its own recentring, until the head rests for half a second or three seconds have passed. A head exactly at the origin is not a pose: Virtual Desktop reports it before the first real one.

**Recorded attempts.** `attempts.js` cuts the frames into attempts and `server/recordings.mjs` adds them to `studio/recordings/<day>.jsonl`, which Git ignores. An `attempt` line holds the frames, the selected gesture (`selected`) and the one that came out (`recognized`), with the intent `unconfirmed`. Only an answer of the player adds an `intent` line: `confirmed` when it was the gesture the question named, `other` when it was another, and always `meant`. Neither the selection nor the result is ever taken as the meaning. `python studio/generator/attempts.py` replays every attempt through the current rules and judges only those with a meaning.

`motion-path.js` decides what to trace: the hand, and the wand tip or the palm where they turn. `guide-view.js` picks, from fixed directions around the player, the camera that foreshortens those lines least. The Studio's **Best view** and the guide inside the game use both.
