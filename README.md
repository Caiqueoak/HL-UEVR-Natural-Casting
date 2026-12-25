# HL_UEVR Natural Casting

An experimental Hogwarts Legacy VR profile based on JBusfield's HL_UEVR v2.1.1.

- [Download experimental builds](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases)
- [Gesture mapping](docs/gesture-mapping.md)
- [Project handoff and movement options (PT-BR)](docs/handoff.md)
- [Installation and rollback](docs/installation.md)
- [Build, tests and headset acceptance](docs/testing.md)
- [Upstream sources and licensing](docs/upstream.md)

## Features include:
- Full first person 6DOF motion controls
- Optional IK arms or visible hands
- Full body support
- Individual natural spellcasting, All-in-One slot casting and original HL_UEVR glyph casting
- Optional built in low latency voice casting
- Smooth Cutscene transitions
- Physically controlled mounts
- Controller based mouse movement in menus
- Optional HUD widgets attached to hands
- Boats can be ridden in and controlled
- 3D Interactive Gadget Wheel
- In game tutorial
- Climb ladders with physical gestures
- Pick up items with physical gestures
- Wand Holstering

## Guide:
### Settings
Setting for the mod can be accessed by pressing L3+R3 (or INS on your keyboard) and selecting the Hogwarts Legacy Config tab in the lower left column of the UEVR screen
<BR><BR>
<img width="344" height="348" alt="HL_Config" src="https://github.com/user-attachments/assets/c63b6d80-2079-475e-9e89-d2ac89a4eaab" />

### Gadget Wheel
The Gadget Wheel is where your potions and mounts can be accessed. Open the wheel by holding out your left hand and tapping the left trigger. You will then see all of your potions and combat plants in a circle around your hand. Grab one of the items with your left hand. To use a potion, bring it to your mouth. To use an plant, toss your hand forward while releasing the grip. You can also just release a grabbed item and it wont be consumed but will become your active item. See the video below for a tutorial on how to use the Gadget Wheel. If you prefer the standard Gadget Wheel that the game provides, set "Potion Wheel" to "2D Native" in the Hogwarts Legacy Config settings.
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/ZKa1V_I1c-w/maxresdefault.jpg)](https://www.youtube.com/watch?v=ZKa1V_I1c-w)

### Wand Holstering, Item Pickup and Ladder Climbing
- Holstering - To holster or unholster, point your wand hand straight down at your side and grip. You will feel a slight vibration when done correctly. The location doesn't matter, it just matters that you are pointing straight down.
- Pick up items - When prompted, grip with your left hand and the item will come to your hand. Release your grip to drop it or bring it near your left ear and release grip to put it in your inventory
- Ladders - Walk up to the ladder until you are on the ladder. Once on it you can grip the rungs or sides of the ladder to pull yourself up or down
See this video for a demonstration
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/m4a_sXA0ZbU/maxresdefault.jpg)](https://www.youtube.com/watch?v=m4a_sXA0ZbU)

### Standalone Windows scripts

Download and run [Update-UEVR-Standalone.bat](tools/Update-UEVR-Standalone.bat) to install the latest published release, or [Collect-Diagnostics-Standalone.bat](tools/Collect-Diagnostics-Standalone.bat) to create a local diagnostics ZIP. Both scripts fetch their current implementation from this repository. The repository-local equivalents are `tools/Update-UEVR.bat` and `tools/Collect-Diagnostics.bat`.

### Natural Spellcasting

Open Hogwarts Legacy Config and select **Natural Spellcasting** (individual named gestures), **HL_UEVR Glyph**, or **All-in-One (Slots)** in Casting Mode. All use the original voice recognition option. The [gesture mapping](docs/gesture-mapping.md) describes the directional motions, glyph drawing, flicks and diagnostic settings.

For All-in-One keyboard/mouse casting, import the original SimInput Bridge from the verified All-in-One 2.1 archive using the [installation instructions](docs/installation.md).

#### Voice Casting
You can also cast spells by speaking the spell word. While most spell words correspond to the name of the spell in the Spells screen, there are some spells that do not have spell words in the original game. Here is a list of the spells that did not have spell words and the spell words you can use to cast them

- Conjuration - Fabricaste
- Alteration - Mutatio
- Vanishment - Evanesco
- Capture creatures - Sanctuarium
- Feed creatures - Nutritio
- Pet creatures - Placato
- Disillusionment - Obscura
- Magic compass trails - Viaspecto
- Ancient Magic Throw - Oppugno
- Ancient Magic - Tormentum

The words also work with a Brazilian accent. The recognizer runs on your computer and is the same for every casting mode.

The spell words can also be found in the Spell screen in the game. Hover over a spell in the Spell Screen to see its spoken word.

### Mounts
In addition to the normal way to summon mounts, you can also summon mounts by voice command (if it is enabled). Here are the commands you can say to summon your mounts
- Broom - Upbroom
- Hippogriff - Uphippogriff
- Graphorn - Upgraphorn
  
Once you are on your mount, you can optionally grab you mount with you left hand, right hand or both hands. If either or both hands are grabbing the mount you can then physically control the direction the mount is flying. Tilt your hands forward or back to make the mount go up and down (except for Graphorn of course) and tilt your hand left or right to make the mount go left or right. See the video below for a demonstration
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/TaxyOO4Irfo/maxresdefault.jpg)](https://www.youtube.com/watch?v=TaxyOO4Irfo)

### Boats
Have you ever been down at the boathouse or the docks and said "Why can't I ride in one of those boats?" Now you can. Just say "Navigato" when you are close to a body of water to apparate your boat. When you are on or near the boat, press X to control it. Press X again to release control. No need to put the boat away. Just leave it where it is and it will come to you the next time your say "Navigato". Watch a demo in the video below
<BR><BR>
[![Watch Video](https://img.youtube.com/vi/T0xsgd-tblQ/hqdefault.jpg)](https://www.youtube.com/watch?v=T0xsgd-tblQ)

### Custom Gestures
- [Protego and quick Wiggenweld](docs/gesture-mapping.md)
- Open Inventory - Left grip near your ear
- Jump - Right Stick forward
- Dodge - Right stick back + Left Stick direction

### HUD
The HUD widgets can be placed on your hands instead of the HUD for better immersion in the game. In the game settings, check the box that says "Enable Hand Placement". The HUD items will then be attached to your hands at default locations. If you are happy with their placement then that's all you need to do. You can also adjust the placement of each item by opening the tree for that item. Select "UI" for "Attach To" if you want that widget on the HUD. Select "None" if you don't want to see the widget at all. Otherwise, you can select the hand that the widget will attach to and adjust its location, rotation and scale.

<img width="723" height="453" alt="HL_Widget_2" src="https://github.com/user-attachments/assets/da941137-bccc-4902-a6f0-a560de485d9b" />


## Notes:
- Transition screen blinking is ok. In the past, the game may have crashed instead. It clears itself eventually
- In the final Fastido challenge, the game itself flips the left controller stick directions on purpose. This is not a bug (although it is annoying).
- If your installation of Hogwarts Legacy is from the Epic Games Store, then motion controls or some buttons might not work at first.

  To fix this, remove the file
  "C:\Program Files\Epic Games\Hogwarts Legacy\Phoenix\Binaries\Win64\EOSSDK-Win64-Shipping.dll"
  Either rename it or move it to another folder.<BR>
  ⚠ WARNING: without this file, you may experience issues connecting to your WB Games account and installing official mods.
  
## Contributors
Thanks to LukasBlaster for finding a fix for world based widget environmental lighting issues.<BR>
Thanks to JoeyHodge for his tireless work fixing UEVR<BR>
Thanks to Pande4360 and DJ for their work in getting this mod off the ground<BR>
Thanks to ShadoWalkeR for recommending Vosk as a voice recognition solution

Optional Vosk recognizer uses Vosk (Apache 2.0) and the vosk-model-small-en-us-0.15 model (Apache 2.0); see mod/plugins/voice/vosk/THIRD_PARTY_NOTICES.txt
