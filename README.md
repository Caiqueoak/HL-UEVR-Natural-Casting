# HL_UEVR Natural Casting

Cast spells in Hogwarts Legacy VR with movements that resemble what each spell does. Push to push, pull to pull, throw to set something on fire. There are no shapes to trace and no slots to remember.

This is a mod of a mod. [HL_UEVR](https://github.com/jbusfield/HL_UEVR), by **jbusfield**, turned Hogwarts Legacy into a full VR game: hands, body, mounts, boats, wheels, voice. Natural Casting is built on its version 2.1.1 and replaces the way you cast and reach for things. See [credits](#credits).

> **Experimental.** It is played and tuned in the headset by its author, one session at a time. [Progress](progress.md) says what was tested, how, and what was not.

## Casting

Hold the wand trigger, move, and the spell goes to the target that the game highlights. One press casts one spell.

| | | | |
| :---: | :---: | :---: | :---: |
| <img src="mod/data/tutorial/motion/natural-Spell_Glacius-09.png" width="200" alt="Glacius: push forward with the wand upright"> | <img src="mod/data/tutorial/motion/natural-Spell_Flipendo-11.png" width="200" alt="Flipendo: drop the hand, then swing it up"> | <img src="mod/data/tutorial/motion/natural-Spell_Expulso-11.png" width="200" alt="Bombarda: raise the wand, then strike down"> | <img src="mod/data/tutorial/motion/natural-Spell_Confringo-11.png" width="200" alt="Confringo: throw over the shoulder"> |
| **Glacius**<br>push a wall of ice | **Flipendo**<br>hook from below | **Bombarda**<br>strike like a hammer | **Confringo**<br>throw over the shoulder |
| <img src="mod/data/tutorial/motion/natural-lumos-07.png" width="200" alt="Lumos: turn the wrist of an upright wand"> | <img src="mod/data/tutorial/motion/natural-protego-07.png" width="200" alt="Protego: raise the free hand in front of the forehead"> | <img src="mod/data/tutorial/motion/natural-Spell_Accio-08.png" width="200" alt="Accio: pull toward you"> | <img src="mod/data/tutorial/motion/natural-avada-07.png" width="200" alt="Avada Kedavra: draw the free hand back and thrust the wand"> |
| **Lumos**<br>light a lamp | **Protego**<br>raise your free hand | **Accio**<br>pull it to you | **Avada Kedavra**<br>both hands |

These pictures come from the mod: its guide and the game's own spell menu play the movement of every spell. The [gesture mapping](docs/gesture-mapping.md) lists them all.

What makes it work:

- **Likeness, not shapes.** A movement is compared with the spells you equipped, and the closest one wins. Size and tempo are yours.
- **No involuntary spells, as far as we can measure.** Similar movements are told apart by what the hand, the tip and the palm do. Every rule is checked against more than two thousand attempts recorded in the headset.
- **Basic Cast is a flick of the wrist**, with no button.
- **Your body is the menu.** The wand is at your waist, the spell book at the other hip, potions on your chest. Each place gives a pulse when your hand arrives.
- **Gestures or the controller.** A choice in the menu gives every action on foot back to the buttons. Brooms and creatures keep the controls of HL_UEVR.
- **You keep walking.** Most spells no longer stop the character.
- **Voice too**, understood with an English or a Brazilian Portuguese accent.
- **A guide in the game**: press F4, or pull the left trigger at your eyes.

## Install and update

You need Hogwarts Legacy on PC and a working [UEVR](https://github.com/praydog/UEVR). Nothing else.

1. Download `Install-NaturalCasting.bat` from the [newest release](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases).
2. Close the game and UEVR, then double-click the file. Windows may warn about a downloaded script: choose **More info**, then **Run anyway**.
3. To update, run it again. It keeps your settings and calibration, saves a backup and writes a log.

Prefer not to run a script? [Import the ZIP by hand](docs/installation.md#by-hand).

**Something went wrong?** [Go back to the previous version](docs/installation.md#rollback), or run [Collect-Diagnostics-Standalone.bat](tools/Collect-Diagnostics-Standalone.bat) and look at the [troubleshooting](docs/troubleshooting.md). The diagnostics stay on your computer.

To open the settings, press L3+R3 (or Insert) and choose **Hogwarts Legacy Config**.

## Controls

[Every control](docs/controls.md) is in one list, which also feeds the guide inside the game. The ones to know first:

| Action | How |
| --- | --- |
| Draw or stow the wand | Grip with the wand hand at your waist |
| Open the spell menu | Grip with the free hand at the other hip |
| Take a healing potion, or the selected item | Left grip on the left, or on the right, side of the chest |
| Basic Cast | Snap the wrist to the front, from any side |
| Protego / Stupefy | Free hand in front of your forehead, palm away from you |
| Lock on a target | Click the right stick |
| Jump | A, or right stick forward |
| Dodge | B, or right stick back |
| Pick up an object | Left grip next to it; release it at your left ear to keep it |
| Climb a ladder | Grip the rungs and pull |

### Voice

Say the name of the spell. These have a word of their own:

| Spell | Word | Spell | Word |
| --- | --- | --- | --- |
| Conjuration | Fabricaste | Disillusionment | Obscura |
| Alteration | Mutatio | Magic compass trails | Viaspecto |
| Vanishment | Evanesco | Ancient Magic Throw | Oppugno |
| Capture creatures | Sanctuarium | Ancient Magic | Tormentum |
| Feed creatures | Nutritio | Pet creatures | Placato |

The recognizer runs on your computer. The game's spell menu also shows the word of each spell.

### From HL_UEVR

These parts are the work of jbusfield, and so are the videos.

#### Gadget Wheel
The Gadget Wheel is where your potions and mounts can be accessed. Open the wheel by holding out your left hand and tapping the left trigger. You will then see all of your potions and combat plants in a circle around your hand. Grab one of the items with your left hand. To use a potion, bring it to your mouth. To use a plant, toss your hand forward while releasing the grip. You can also just release a grabbed item and it won't be consumed but will become your active item. See the video below for a tutorial on how to use the Gadget Wheel. If you prefer the standard Gadget Wheel that the game provides, set "Potion Wheel" to "2D Native" in the Hogwarts Legacy Config settings.
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/ZKa1V_I1c-w/maxresdefault.jpg)](https://www.youtube.com/watch?v=ZKa1V_I1c-w)

#### Mounts
In addition to the normal way to summon mounts, you can also summon mounts by voice command (if it is enabled). Here are the commands you can say to summon your mounts
- Broom - Upbroom
- Hippogriff - Uphippogriff
- Graphorn - Upgraphorn

Once you are on your mount, you can optionally grab your mount with your left hand, right hand or both hands. If either or both hands are grabbing the mount you can then physically control the direction the mount is flying. Tilt your hands forward or back to make the mount go up and down (except for Graphorn of course) and tilt your hand left or right to make the mount go left or right. See the video below for a demonstration
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/TaxyOO4Irfo/maxresdefault.jpg)](https://www.youtube.com/watch?v=TaxyOO4Irfo)

#### Boats
Have you ever been down at the boathouse or the docks and said "Why can't I ride in one of those boats?" Now you can. Just say "Navigato" when you are close to a body of water to apparate your boat. When you are on or near the boat, press X to control it. Press X again to release control. No need to put the boat away. Just leave it where it is and it will come to you the next time you say "Navigato". Watch a demo in the video below
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/T0xsgd-tblQ/hqdefault.jpg)](https://www.youtube.com/watch?v=T0xsgd-tblQ)

#### Item pickup and ladders
[![Watch Video](https://img.youtube.com/vi/m4a_sXA0ZbU/maxresdefault.jpg)](https://www.youtube.com/watch?v=m4a_sXA0ZbU)

The video also shows how the wand is holstered in HL_UEVR. Here the wand is at your waist instead.

#### HUD
The HUD widgets can be placed on your hands instead of the HUD for better immersion in the game. In the game settings, check the box that says "Enable Hand Placement". The HUD items will then be attached to your hands at default locations. If you are happy with their placement then that's all you need to do. You can also adjust the placement of each item by opening the tree for that item. Select "UI" for "Attach To" if you want that widget on the HUD. Select "None" if you don't want to see the widget at all. Otherwise, you can select the hand that the widget will attach to and adjust its location, rotation and scale.

<img width="723" height="453" alt="HL_Widget_2" src="https://github.com/user-attachments/assets/da941137-bccc-4902-a6f0-a560de485d9b" />

## Good to know

- Screens may blink during transitions. It clears by itself.
- In the last Fastidio challenge the game itself flips the left stick on purpose.
- If your installation of Hogwarts Legacy is from the Epic Games Store, then motion controls or some buttons might not work at first.

  To fix this, remove the file
  "C:\Program Files\Epic Games\Hogwarts Legacy\Phoenix\Binaries\Win64\EOSSDK-Win64-Shipping.dll"
  Either rename it or move it to another folder.<BR>
  ⚠ WARNING: without this file, you may experience issues connecting to your WB Games account and installing official mods.


## How it is made

The [Studio](docs/architecture.md#studio) is a training room in the browser that also runs in the headset. It plays the mod's own rules, so a movement can be tried, recorded and corrected without opening the game.

- [Architecture](docs/architecture.md): how a movement becomes a spell
- [Tests](docs/testing.md): how to build it, and what to check in the headset
- [Progress](progress.md) and [changelog](CHANGELOG.md)

## Credits

**HL_UEVR is by [jbusfield](https://github.com/jbusfield/HL_UEVR).** Without it there would be no hands, body, mounts, boats, gadget wheel, HUD or voice to build on, and most of the code in this repository is still that work. If you want Hogwarts Legacy in VR with its original glyph casting, use the original.

**praydog** made [UEVR](https://github.com/praydog/UEVR), on which all of this runs.

HL_UEVR thanks these people, and so do we:

- **JoeyHodge**, for the tireless work fixing UEVR
- **LukasBlaster**, for the fix to the lighting of widgets in the world
- **Pande4360** and **DJ**, for getting the original mod off the ground
- **ShadoWalkeR**, for recommending Vosk for the voice

And to **CharlotteLiu-VR**, whose [All-in-One VR Mod](https://github.com/CharlotteLiu-VR/Hogwarts-Legacy-All-in-One-VR-Mod) was a reference for the first gestures. None of its files are here.

Natural Casting (the gestures, body zones, guide, Studio, installer and tests) is by [Caiqueoak](https://github.com/Caiqueoak).

## License

[MIT](LICENSE), with the notice of jbusfield. The voice recognizer uses Vosk and the model vosk-model-small-en-us-0.15, both Apache 2.0: see the [notices](mod/plugins/voice/vosk/THIRD_PARTY_NOTICES.txt). [Upstream and licensing](docs/upstream.md) has the exact versions.

This is a fan project, not affiliated with Warner Bros. Games, Avalanche Software or the owners of the Harry Potter rights.
