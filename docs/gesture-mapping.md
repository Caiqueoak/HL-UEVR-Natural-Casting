# Gesture mapping

## Illustrated in-game tutorial

Press **F4** after injection to open the tutorial. If the intro appears, press **A** to start. Use the right grip for the next page, the left grip to go back, and **B** to close.

The illustrated cards show the start pose, movement arrow, end pose, and required input. The cover is an index. Page 1 covers navigation, 2 wand and defense, 3 equipped slots, 4 circles and sets, 5 potions, 6 exploration, 7 mounts and boats, 8 Ancient Magic, 9 curses, 10 voice, and 11 settings.


Directions use your view. The default wand hand is right. The motion controls follow the configured wand hand. The physical potion wheel keeps its upstream left-hand binding.

| Action | Motion | Dispatch |
| --- | --- | --- |
| Basic Cast | Lower the wand with a quick wrist flick | HL_UEVR basic cast |
| End a continuous spell | Flick the wand upward without a modifier | HL_UEVR cancels Lumos, Accio or Wingardium |
| Slot 1 | Swipe right with the wand hand | RT + X |
| Slot 2 | Hold wand trigger. Push forward and down, palm forward | RT + Y |
| Slot 3 | Hold wand trigger. Thrust straight forward | RT + B |
| Slot 4 | Hold wand trigger. Pull inward and up, palm up | RT + A |
| Sets 1–4 | Hold both triggers. Swipe the offhand up, right, down or left | RT + direction on D-pad |
| Revelio | Hold wand trigger. Draw a level circle, wand pointed skyward | D-pad left |
| Magic compass | Hold wand trigger. Draw a level circle, wand pointed down | D-pad up |
| Lumos | Hold wand trigger and raise the wand overhead. Repeat to switch off | Named spell |
| Protego | Hold offhand in front of forehead. Maintain for Stupefy when available | Native Y |
| Ancient Magic Throw | Hold wand grip and flick upward, palm up | Native RB |
| Ancient Magic | Hold wand grip and smash downward from overhead | Native LB + RB |
| Crucio | Hold both grips and shake both hands with palms facing in | Named spell |
| Imperio | Hold both grips and retract both hands | Named spell |
| Avada Kedavra | Hold both grips. Retract offhand and thrust wand | Named spell |
| Quick Wiggenweld | Press the wand grip beside your mouth | D-pad down |
| Physical potion | Use 3D Potion Wheel and enable **Left Grip Creates Selected Gadget in Hand**. Retrieve a potion with left grip. Keep holding it as you bring it to your mouth | Upstream 3D palette |

Press both triggers together or start with the wand trigger. A solo left-trigger tap still opens the 3D wheel. The All-in-One profile maps up/right/down/left to keys 5/6/7/8 when both triggers are held. Its manual uses the offhand for slots 1, 2 and 4 and for the Ancient Magic gestures. This profile uses the requested wand-hand motions and both-hand retraction for Imperio. Curses use named spell tools and leave equipped sets as chosen.

Slot numbering follows the clockwise order from the left tip of the diamond. RT + face button and RT + D-pad are documented. The keyboard number equivalence and native inputs still need headset confirmation. [Native control reference](https://eip.gg/hogwarts-legacy/db/basic-controls/)

The bundled FreePIE recognizer checks speed, headset-relative axis purity, controller tilt, analog modifier thresholds and enter/exit state. Its circle zones use horizontal motion while pointing vertically. This build also checks arc closure to distinguish a circle from a swipe. The forehead hold has a short dwell and rejects a two-hand headset adjustment pose.
