# Gesture mapping — 0.2.0

Open Hogwarts Legacy Config with L3+R3 or Insert for the settings. Voice casting works beside the movements. Press F4 or pull LT near the eyes to open the guide.

## Natural Spellcasting

Hold RT at chest height and make a movement that resembles what the spell does. The movement does not need a precise path, size or speed: it is compared with the spells in your four sets, and the closest one is cast. Between two likely spells, the one in the selected set wins. If the game does not say which spells are equipped, every spell is considered.

One press of RT casts one spell: release it and press again for the next one, so the hand can come back freely. Releasing RT also finishes a movement. See [the capture rules](architecture.md#continuous-natural-spellcasting). Basic Cast is a downward wrist flick without buttons, at any height. The game's spell menu plays the movement of each spell.

| Spell | Movement |
| --- | --- |
| Accio / Depulso | Pull toward you / push away |
| Levioso / Descendo | Lift / strike down |
| Wingardium Leviosa | Take hold with RT and the wand's grip, then lift |
| Lumos | Hold the wand upright and turn the wrist, as if lighting a lamp |
| End Lumos, Accio or Wingardium Leviosa | Shake the wrist with RT held |
| Flipendo | Hook from below: drop the hand, then swing it up |
| Diffindo | Cut across, sideways or on a downward diagonal |
| Expelliarmus | Slap outward and up |
| Incendio | Sweep a fan in front of you, palm up |
| Glacius | Push forward with the wand upright, like a wall of ice |
| Confringo | Throw over the shoulder; the wrist alone casts nothing |
| Bombarda | Raise the wand, then strike down with it, like a hammer |
| Arresto Momentum | Raise the wand and stop, or draw it back upright and stop |
| Transformation | Turn the wrist over |
| Reparo | Vertical circle |
| Disillusionment | Touch your own head with the wand |
| Revelio / Compass | Horizontal circle, tip up / down |
| Protego / Stupefy | Free hand in front of the forehead, palm away from you |
| Ancient Magic Throw | Wand grip, palm forward and tip up: throw the hand 20 cm forward |
| Ancient Magic | Raise the wand above the eyes, then grip and bring it down 40 cm. The grip may come first, also with the hand low in front of the body |
| Crucio | Both grips: shake both hands, up and down or sideways |
| Imperio | Both grips: pull both hands back |
| Avada Kedavra | Both grips: draw the free hand back and thrust the wand, together or one after the other |

Spell and basic-attack aim use the live game-highlighted actor, independently of the casting movement. When there is no selected actor, aim follows the center of the headset view.

## Voice casting

The official HL_UEVR v2.1.1 voice DLL, acoustic model, grammar, settings and start/stop callbacks are restored. Enable Spell Voice Detection and use Vosk with its original confidence 0.40, or select the original WakeWord backend. Select **Check Level** and speak to check the microphone indicator, then disable the check. Toggle Spell Voice Detection to restart capture. Gesture diagnostics remain independent of the recognizer.

## Other controls

See [controls](controls.md), generated from the same list as the guide inside the game.

Menus keep the game's own inputs, even while the wand is stowed. So do shops, wand and appearance choices, the lesson that teaches a spell and lockpicking, which the game runs without pausing. The targeting, cutscene, inventory and graphics settings remain available. The local diagnostic collector archives session traces, game/injector logs and profile settings.

## Spell lessons

A short prompt that asks for a spell shows a card in front of the eyes with the movement and the word to say. Lessons that the mod knows only from the text of the prompt keep the game's text beside the card, and so do Basic Cast, Stupefy, Disillusionment and Evanesco. **Show the Movement and Word in Spell Lessons** in Hogwarts Legacy Config turns the card off. The card does not show while the controller plays.

## Subtitles

**Bring Subtitles Nearer in Cutscenes** moves the game's interface during a cutscene and puts it back at the end. With **Subtitles at the Distance of Each Shot**, the distance is the one that the scene's camera is focused on, from 0.5 to 5 m. When the camera has no focus, or with that option off, it is **Subtitle Distance (m)**. It does not act on the flat Cinema screen.

## Cutscene camera in the character's head

**Cutscene Camera in the Character's Head (Experimental)** is off by default. The view is at the character's eyes and turns softly with the body, always level; the head of the character is hidden. The game's camera stays when the character is hidden or far from the shot. It does not act on the flat Cinema screen. The view moves with the character, so it can cause motion sickness.

## Cutscene Mode

Select the scene presentation in Hogwarts Legacy Config. The choice applies only during detected cutscenes.

| Mode | Presentation |
| --- | --- |
| Cinema 2D | Flat virtual screen, depth 0.0 |
| Cinema 3D (Test) | Virtual screen with stereo depth 1.0 |
| VR Reduced Depth | Immersive view with adjustable depth (0.1–0.8, default 0.35) |
| Native VR | Original profile behavior |

The previous gameplay depth and UI presentation are restored on exit. Cinema 3D may show double vision with Virtual Desktop; switch to Cinema 2D if that occurs.


