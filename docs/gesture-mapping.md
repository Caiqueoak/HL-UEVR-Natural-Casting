# Gesture mapping — alpha.23

Open Hogwarts Legacy Config with L3+R3 or Insert. In **Natural Spellcasting → Casting Mode**, select **Natural Spellcasting** (individual gestures), **HL_UEVR Glyph**, or **All-in-One (Slots)**. Voice casting works in all three. Press F4 or pull LT near the eyes to open the individual guide directly. Press X to switch between the general controls and the individual guide.

## Natural Spellcasting

Hold RT at chest height and make a movement that resembles what the spell does. The movement does not need a precise path, size or speed: it is compared with the spells in your four sets, and the closest one is cast. Between two likely spells, the one in the selected set wins. If the game does not say which spells are equipped, every spell is considered.

Keep RT held to cast more. Moving straight back within half a second counts as returning the hand, so pause before casting Accio after Depulso. See [the capture rules](architecture.md#continuous-natural-spellcasting). Basic Cast is a downward wrist flick without buttons while the wand is visible. Raise the wand above your head, then press RT for Lumos. Flick upwards near eye level with RT held to cancel a continuous spell. The game's spell menu plays the movement of each spell.

| Spell | Movement |
| --- | --- |
| Accio / Depulso | Pull toward you / push away |
| Levioso / Descendo | Lift / strike down |
| Wingardium Leviosa | Swish to the side, then lift |
| Flipendo | Hook from below: drop the hand, then swing it up |
| Diffindo | Cut across, sideways or on a downward diagonal |
| Expelliarmus | Slap outward and up |
| Incendio | Sweep a fan in front of you, palm up |
| Glacius | Push forward with the wand upright, like a wall of ice |
| Confringo | Throw over the shoulder, or snap the wrist forward from an upright wand |
| Bombarda | Raise the wand high, then slam it forward |
| Arresto Momentum | Raise the wand and stop |
| Transformation | Turn the wrist over |
| Reparo | Vertical circle |
| Disillusionment | Touch your own head with the wand |
| Revelio / Compass | Horizontal circle, tip up / down |
| Crucio | Both grips: shake both hands up and down |
| Imperio | Both grips: pull both hands back |
| Avada Kedavra | Both grips: draw the free hand back and thrust the wand, together or one after the other |

## All-in-One (Slots)

This mode recognizes the movements of the original All-in-One VR Mod 2.1 with the same speeds, directions, hand poses and pauses. It is an independent implementation. Actions go through the original SimInput Bridge imported from the user's archive, or the native spell tools. Check the bridge readiness indicator in the overlay.

The original reads the controller's **handle** (its grip pose), which points about 45° above the wand tip on Quest controllers. "Handle level" therefore means the wand tip points down and forward.

| Action | Movement | Fastest moment | Game input |
| --- | --- | --- | --- |
| Slot 1 | Hold RT, sweep right with the handle within 30° of level. | over 2 m/s | 1 |
| Slot 2 | Hold RT, handle raised 30–53°, palm facing away; push. Any direction counts. | over 1.7 m/s | 2 |
| Slot 3 | Hold RT, thrust straight forward, handle not pointing down. | over 3.2 m/s | 3 |
| Slot 4 | Hold RT, handle raised over 30°, palm facing you; pull. Any direction counts. | over 1.7 m/s | 4 |
| Sets 1–4 | Hold LT and push the movement stick up/right/down/left. Centre it to choose again. | – | 5–8 |
| Basic attack | Swing without trigger or grip, except straight forward or back. | over 3.2 m/s | Left mouse |
| Lumos | Hold RT with the wand hand 20 cm above the eyes. | – | Native named spell |
| Revelio | Hold RT, handle nearly straight up, move horizontally. | 1–2 m/s | R |
| Compass | Hold RT, handle pointing down, move horizontally. | 1–2 m/s | V |
| Protego / Stupefy | Hold the free hand in front of the forehead. | – | Q |
| Ancient Magic Throw | Grip the wand hand, then move as for Slot 4. | over 1.7 m/s | Z |
| Ancient Magic | Raise the wand hand 20 cm above the eyes, then grip and smash down within two seconds. | over 3.9 m/s | X |
| Crucio | Grip both controllers and shake both hands without pushing or pulling. | 1–3 m/s | Native named spell |
| Imperio | Grip and pull both hands within one second. | over 3.2 m/s (free hand 2.8) | Native named spell |
| Avada Kedavra | Grip and pull the free hand, grip and thrust the wand hand within one second. | over 3.2 m/s (free hand 2.8) | Native named spell |

A spell is cast during the movement, as soon as it is fast enough, and keeps its key down until the movement slows down. RT may stay held; slots 1 and 3 wait half a second before they repeat. Slow movements do nothing. Sweeps, thrusts and pulls need one axis to be 1.5 times the other two together.

Differences from the original:

- After Imperio or Avada, the original can keep the free hand's half and cast the curse again from one hand. Here both hands must move again.
- The grip gestures still need the hand away from the holster and chest zones of this profile, whose grip priorities are unchanged.
- Sets use LT and the movement stick, not the original's free-hand sweep. The stick must be centred under LT first. A short LT tap still opens the wheel.
- Movements bound to other features of that mod (mounts, potions, menus) are not included.
- Left-handed play, which the original does not offer, swaps the hands but keeps the sweep directions.

Spell and basic-attack aim use the live game-highlighted actor, independently of the casting movement. When there is no selected actor, aim follows the center of the headset view. The separate original HL_UEVR glyph mode retains the flick-to-repeat and flick-up cancellation rules.

## HL_UEVR Glyph

This mode restores the official v2.1.1 glyph recognizer DLL, model, assets, trainer and Lua dispatch. Enable **Glyph Recognition** and **Enable Flick Casting**. Keep the original confidence 0.60 and delay 0.30 seconds for initial testing.

- Hold LT, draw the glyph with the wand, then release LT. The symbol is available in the game's spell screen. Learned spells do not need to occupy a slot.
- The hand icon indicates the recognized spell. Flick the wand down to repeat it using the original HL_UEVR behavior.
- Flick up to cancel Lumos, Accio or Wingardium Leviosa when active.
- Native RT casting and ordinary controller inputs follow the original base profile.

The modes are selectable because the All-in-One set-switching LT and buttonless attack would conflict with glyph capture and flick repetition if active together.

## Voice casting

The official HL_UEVR v2.1.1 voice DLL, acoustic model, grammar, settings and start/stop callbacks are restored. Enable Spell Voice Detection and use Vosk with its original confidence 0.40, or select the original WakeWord backend. Select **Check Level** and speak to check the microphone indicator, then disable the check. Toggle Spell Voice Detection to restart capture. Gesture diagnostics remain independent of the recognizer.

## Other controls

| Input | Action |
| --- | --- |
| Left stick / L3 | Move / sprint |
| Right stick forward/back | Jump / dodge with movement direction |
| R3 | Native manual target lock during combat |
| Right stick left/right while locked | Change native target |
| L3 + R3 | UEVR menu |
| X | Interaction |
| RT + A/B/X/Y | The game's own cast of that slot, in every mode. No movement needed |
| Right thumbrest touch + left stick | Directional pad (UEVR's D-pad shifting) |
| LT tap / double tap | Potion wheel / mount wheel |
| LT near eyes / ear | Tutorial / map |
| Left grip near ear | Field Guide or collect held item |
| Wand-hand grip near waist | Draw on press; release at the waist to stow. No required wand orientation |
| A / B in menus | Native select / back |
| Left stick, grips and face buttons in menus | Follow the native game menu prompts; point the right controller at the menu cursor when enabled |

The default waist holster applies to all three modes; Original Wand Holster (point down) is an optional fallback. Menus retain native controller inputs, even while the wand is stowed. So do shops, wand and appearance choices, the lesson that teaches a spell and lockpicking, which the game runs without pausing. The targeting, cutscene, holster, inventory and graphics settings remain available. Optional feedback observes recognition and known cooldowns. The local diagnostic collector archives session traces, game/injector logs and profile settings.

## Cutscene Mode

Select the scene presentation in Hogwarts Legacy Config. The choice applies only during detected cutscenes.

| Mode | Presentation |
| --- | --- |
| Cinema 2D | Flat virtual screen, depth 0.0 |
| Cinema 3D (Test) | Virtual screen with stereo depth 1.0 |
| VR Reduced Depth | Immersive view with adjustable depth (0.1–0.8, default 0.35) |
| Native VR | Original profile behavior |

The previous gameplay depth and UI presentation are restored on exit. Cinema 3D may show double vision with Virtual Desktop; switch to Cinema 2D if that occurs.


