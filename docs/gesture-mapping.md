# Gesture mapping

Press **F4** after injection to open the illustrated tutorial. Press **A** on the cover if it appears. The right grip advances, the left grip goes back, and **B** closes the guide.

## Individual Casting (default in alpha.13)

Aim at the target first, hold RT, perform one compact gesture, and briefly settle the hand to cast. Keep RT held for another gesture after settling. Lumos still activates immediately on entering the original overhead zone. Use R3 native lock when appropriate. Initial wand aim is captured briefly for named casts; the final wrist orientation need not point at the target. A missed or ambiguous trace does not cast. The four-slot mode remains available by disabling **Individual Casting** in Hogwarts Legacy Config.

| Spell | Gesture and orientation |
| --- | --- |
| Accio | Pull toward the chest; relaxed palm toward yourself. |
| Depulso | Push straight forward; relaxed palm outward. |
| Descendo | Move the forearm straight down. |
| Flipendo | Scoop down then up with a deliberate axial wrist rotation. |
| Diffindo | Horizontal slash either direction; wand roughly horizontal; bent or extended arm. |
| Expelliarmus | Diagonal upward slash with tip inclined upward. |
| Confringo | Forward wrist snap, minimal arm translation. |
| Bombarda | Compact outward then downward L. |
| Incendio | Small inverted V. |
| Glacius | Small V. |
| Levioso | Straight upward lift; palm upward is a comfortable cue, not mandatory. |
| Arresto Momentum | Rotate tip upright and hold momentarily. |
| Transformation | Push while rotating around the wand axis. |
| Wingardium Leviosa | Outward then upward L. |
| Reparo | Small square with closed path. |
| Lumos | Original overhead zone, RT held; immediate. |
| Revelio | Horizontal circle, tip up. |
| Magic compass | Horizontal circle, tip down. |
| Disillusionment | Pull toward chest while pointing wand toward yourself. |
| Alohomora | Turn like a key, then pull. Requires a positively identified lock interaction. |
| Cancel | Stationary axial wrist twist; only while Lumos, Accio or Wingardium is active. |
| Petrificus Totalus | Forward tip flick under Disillusionment; the game's stealth takedown validates the target. |
| Conjuring | Lift then extend, palm up, in the Room of Requirement. |
| Altering | Vertical circle, in the Room of Requirement. |
| Evanesco | Outward/downward dismissive sweep with palm outward, in the Room of Requirement. |
| Beast Feed | With RT, use the offhand for an underhand offering; beast context only. |
| Beast Brush | With RT, brush back and forth with the offhand; beast context only. |
| Nab-Sack | Underhand scoop toward yourself; beast context only. |

Basic Cast, Protego/Stupefy, Ancient Magic, curses, holster, chest retrieval, mounts and voice retain the existing controls below. The PT-BR tutorial displays side, rear and overhead articulated figures. The gestures are experimental until accepted in a physical Quest session. In particular, lock/creature context is conservative; use voice/native interactions if a game target does not expose the expected context. Never substitute a guessed spell on an ambiguous trajectory.

## Four-slot fallback and shared controls

The controls below describe a right-handed wand. Directions are relative to your headset. The chest and potion interactions use the physical left hand.

| Action | What to do |
| --- | --- |
| Basic Cast | Keep the wand in your view and snap the wrist sharply downward or diagonally down, with no trigger or grip. Pause between strikes. |
| Slot 1 | Hold the wand trigger and swipe right with the controller roughly horizontal. |
| Slot 2 | Hold the wand trigger, tilt the tip moderately upward, and push forward and diagonally down with the palm facing away. |
| Slot 3 | Hold the wand trigger and swipe upward from waist to chest, keeping the wand horizontal. Finish below eye level. |
| Slot 4 | Hold the wand trigger, tilt the controller upward, and pull quickly with the palm facing in. |
| Spell sets | Hold the offhand trigger and swipe with that hand. Up selects 1, right 2, down 3 and left 4. |
| Revelio | Hold the wand trigger at chest height, palm sideways, point the tip nearly straight up and draw a horizontal curve. |
| Magic compass | Hold the wand trigger at chest height, palm sideways, point the tip down and draw a horizontal curve. |
| Lumos | Hold the trigger with the wand hand 20 cm above eye level. Lumos activates on entering that zone, following the original All-in-One upper-area gesture. Repeat or use the cancellation gesture to extinguish it. |
| Cancel continuous spell | Hold the wand trigger with your hand at chest height and palm sideways. Snap the wrist upward, lift the hand slightly, hold the trigger for about half a second, then release. Cancels active Lumos, Accio or Wingardium Leviosa, regardless of casting source. |
| Protego | Hold the offhand in front of your forehead. Maintain the pose for a valid Stupefy counter. |
| Ancient Magic Throw | Hold the wand grip, tilt the wand upward, and pull quickly with the palm facing in. |
| Ancient Magic | Raise the wand hand above your head. Within two seconds, hold its grip and strike down sharply. |
| Crucio | Grip both controllers and shake both hands together back and forth. Each hand must reverse direction. |
| Imperio | Grip and pull back with each hand. Pair the two pulls within about one second. |
| Avada Kedavra | Grip and pull back with the offhand, and grip and thrust forward with the wand hand. Pair them within about one second. |
| Take Wiggenweld | With the wheel closed, grip with the left hand near the left side of your chest. |
| Take the selected tool | With the wheel closed, grip with the left hand near the right side of your chest. |
| Drink a held potion | Keep holding the bottle in the left hand and bring it to your mouth. |
| Draw or stow the wand | Point the wand controller down and press the grip, using the original HL_UEVR holster. The legacy hip-zone gesture remains selectable by disabling Original Wand Holster. |

For Basic Cast, slots 1–4, Revelio, the magic compass and Ancient Magic Throw, start at chest height, below eye level. Aim the wand tip toward the target independently of the hand height. For slots 2 and 4, tilt the tip upward (at least about 30°); for slot 2 use a moderate incline up to about 53°. Revelio points almost vertically up, and the compass almost vertically down. Lumos uses the original +20 cm entry and +10 cm exit zone. Slot 3 completes an upward swipe below eye level. Slot 1 uses the lateral path. A continuous lift into the overhead zone activates Lumos instead of slot 3. For high targets, keep the hand near the chest and point the tip toward the target; use R3 lock when appropriate. Protego uses the offhand in front of the forehead. Release trigger modifiers between casts; simultaneous trigger families do not select spells.

Enable the 3D potion wheel and **Left Grip Creates Selected Gadget in Hand** for chest retrieval. A short offhand trigger tap still opens the HL_UEVR wheel. Use a deliberate held trigger for spell sets. A double tap keeps the mount wheel available.

## All-in-One 2.1 behavior and integration

The motion and input choices come from the Lua release archive for Nexus mod 2423, version 2.1. Its Lua binding selects slots with keyboard 1–4 and sets with 5–8. This profile selects the corresponding slots and sets through the native UEVR controller path. Its simulated controller pulse has a brief lead-in for the game’s spell diamond.

The settings, controller UI, voice casting, spell unlocks, cooldown checks and inventory come from HL_UEVR and the game. Chest retrieval uses the existing HL_UEVR 3D palette. The source mod also has its own full-body profile, haptics, and inventory or mount animations. This release concentrates on motion controls and keeps the existing HL_UEVR systems.

## Combat extensions

The alpha.5 motion classifier, native spell button pulses, voice DLL, acoustic model and local gesture calibration are retained in alpha.7. Tap RT alone or RT plus a face button to verify that physical spell shortcuts do not cast during a valid natural-casting session. The face buttons remain available for their unmodified interaction actions. The wand's original HL_UEVR particle trail lights while the gesture trigger is held.

| Input | Action |
| --- | --- |
| Left stick / L3 | Move / sprint |
| Right stick forward/back | Jump / dodge with movement direction |
| R3 | Native manual target lock during combat |
| Right stick left/right while locked | Change the native target |
| L3 + R3 | UEVR menu |
| X | Interaction |
| LT tap / double tap | Potion wheel / mount wheel |
| LT near eyes / ear | Tutorial / map |
| Left grip near ear | Field Guide or collect held item |

Native Target Lock uses the All-in-One manual-targeting pattern (native game targeting with automatic sensing disabled during combat). With the setting off, the existing automatic targeting behavior returns. Spell Feedback uses the original holster vibration call. One pulse means a gesture or named spell has been recognized. Two pulses and a red icon mean an identified spell is on cooldown, and green indicates readiness. Native slot input always runs through the game. Validate the slot index lookup against the equipped diamond in the headset.

Voice keeps Vosk's original English acoustic model and all original keywords, with extra phonetic spell aliases for Brazilian pronunciation. `basic attack` is an additional voice command. A physical headset and microphone test is still required for individual pronunciations.

## Cutscene Mode

Select the scene presentation in Hogwarts Legacy Config. The choice applies only during detected cutscenes.

| Mode | Presentation |
| --- | --- |
| Cinema 2D | Flat virtual screen, depth 0.0 |
| Cinema 3D (Test) | Virtual screen with stereo depth 1.0 |
| VR Reduced Depth | Immersive view with adjustable depth (0.1–0.8, default 0.35) |
| Native VR | Original profile behavior |

The previous gameplay depth and UI presentation are restored on exit. Cinema 3D may show double vision with Virtual Desktop; switch to Cinema 2D if that occurs.

