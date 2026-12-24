# Gesture mapping — alpha.23

Open Hogwarts Legacy Config with L3+R3 or Insert. In **Natural Spellcasting → Casting Mode**, select **Natural Spellcasting** (individual gestures), **HL_UEVR Glyph**, or **All-in-One (Slots)**. Voice casting works in all three. Press F4 or pull LT near the eyes to open the individual guide directly. Press X to switch between the general controls and the individual guide.

## Natural Spellcasting

The default individual mode restores the named-spell classifier from alpha.16. Hold RT at chest height and perform a gesture. Keep RT held to cast more: change direction, close the circle or stop the hand, then start the next gesture from where you are. Speed does not matter. Moving straight back within half a second counts as returning the hand, so pause before casting Accio after Depulso. See [the capture rules](architecture.md#continuous-natural-spellcasting). Individual spells are dispatched by name, independent of the equipped slots. Basic Cast uses a downward wrist flick without buttons while the wand is visible. Raise your wand above your head, then press RT for Lumos. Flick upwards near eye level with RT held to cancel a continuous spell. See F4 pages 13-21 for the complete illustrated guide.

| Spell | Gesture |
| --- | --- |
| Accio / Depulso | Pull toward chest / push forward |
| Descendo / Levioso | Lower / lift forearm |
| Flipendo | Down then up in a scoop |
| Diffindo | Horizontal slash |
| Expelliarmus / Bombarda | Outward diagonal up / down |
| Incendio / Glacius | Forward diagonal up, palm up / forward diagonal down, palm down |
| Confringo | Forward wrist snap |
| Arresto Momentum | Tip upright, briefly hold |
| Transformation | Forward push with axial twist |
| Wingardium Leviosa | Side then lift, palm up |
| Reparo | Vertical circle |
| Revelio / Compass | Horizontal circle, tip up / down |
| Disillusionment | Across chest, tip inward |

## All-in-One (Slots)

The original Nexus 2423 v2.1 release maps gestures to keyboard/mouse inputs. This mode independently implements that behavior using the original All-in-One SimInput Bridge imported from the user's archive and native spell tools. The directional slots follow the reference, with more forgiving RT recognition in alpha.19. It uses keyboard/mouse slots through the bridge. Check the bridge readiness indicator in the overlay.

| Action | Movement | Game input |
| --- | --- | --- |
| Slot 1 | Hold RT, sweep right with the controller roughly horizontal. | 1 |
| Slot 2 | Hold RT, tilt the tip moderately upward and push forward/down, palm facing away. | 2 |
| Slot 3 | Hold RT, push straight forward, tip roughly horizontal or slightly up. | 3 |
| Slot 4 | Hold RT, tilt the tip up and pull, palm facing inward. | 4 |
| Sets 1–4 | Hold LT, tilt the left thumbstick up/right/down/left. Centre it before selecting another set. | 5–8 |
| Basic attack | Short downward wrist flick without trigger or grip, wand drawn and in view. | Left mouse |
| Lumos | Hold RT with wand hand about 20 cm above the eyes. | Native named spell |
| Revelio | Hold RT, point the tip nearly vertical up and move horizontally at moderate speed. | R |
| Compass | Hold RT, point the tip down and move horizontally at moderate speed. | V |
| Protego / Stupefy | Hold the free hand in front of the forehead. | Q |
| Ancient Magic Throw | Grip wand, tilt tip upward and pull with palm inward. | Z |
| Ancient Magic | Raise wand overhead, then grip and smash down within two seconds. | X |
| Crucio | Grip both controllers and shake both hands, avoiding depth-axis thrusts. | Native named spell |
| Imperio | Grip and pull both hands within one second. | Native named spell |
| Avada Kedavra | Grip and pull the free hand, grip and thrust the wand hand within one second. | Native named spell |

Keep RT held as long as you wish: the detector continuously searches the last 300 ms for a coherent stroke. No trigger release, exact starting pose, or deliberate hand reset is needed. A change in travel direction or a brief pause separates strokes, so a right sweep, leftward return, and another right sweep casts Slot 1 twice. Small jitter and a single long stroke do not repeatedly cast. Angled paths and relaxed speeds are accepted; a sideways sweep at full arm extension is not classified as a forward thrust just because the arm is extended. Lumos retains the overhead pose. LT and grip gestures preserve their previous behavior. Both natural modes use the same deliberate downward wrist flick for Basic Cast. Ordinary arm swings, upward motion and RT release recovery do not qualify. The game uses its usual keyboard bindings and native cooldowns. Spell and basic-attack aim use the live game-highlighted actor, independently of the casting movement. When there is no selected actor, aim follows the center of the headset view. Native lock remains available, and ongoing object manipulation follows its existing controls. The mod captures the spell triggers in active natural casting, while a short LT tap opens the existing wheel. Slot mode suppresses movement during set selection until the left stick returns to centre, even if LT is released first. Ordinary offhand sweeps no longer change sets. Face buttons retain their interaction functions. The separate original HL_UEVR glyph mode retains the flick-to-repeat and flick-up cancellation rules. The All-in-One archive does not provide the glyph recognizer.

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
| LT tap / double tap | Potion wheel / mount wheel |
| LT near eyes / ear | Tutorial / map |
| Left grip near ear | Field Guide or collect held item |
| Wand-hand grip near waist | Draw on press; release at the waist to stow. No required wand orientation |
| A / B in menus | Native select / back |
| Left stick, grips and face buttons in menus | Follow the native game menu prompts; point the right controller at the menu cursor when enabled |

The default waist holster applies to all three modes; Original Wand Holster (point down) is an optional fallback. Menus retain native controller inputs, even while the wand is stowed. The targeting, cutscene, holster, inventory and graphics settings remain available. Optional feedback observes recognition and known cooldowns. The local diagnostic collector archives session traces, game/injector logs and profile settings.

## Cutscene Mode

Select the scene presentation in Hogwarts Legacy Config. The choice applies only during detected cutscenes.

| Mode | Presentation |
| --- | --- |
| Cinema 2D | Flat virtual screen, depth 0.0 |
| Cinema 3D (Test) | Virtual screen with stereo depth 1.0 |
| VR Reduced Depth | Immersive view with adjustable depth (0.1–0.8, default 0.35) |
| Native VR | Original profile behavior |

The previous gameplay depth and UI presentation are restored on exit. Cinema 3D may show double vision with Virtual Desktop; switch to Cinema 2D if that occurs.


