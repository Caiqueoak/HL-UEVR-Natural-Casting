# Gesture mapping

Press **F4** after injection to open the illustrated tutorial. Press **A** on the cover if it appears. The right grip advances, the left grip goes back, and **B** closes the guide.

The controls below describe a right-handed wand. Directions are relative to your headset. The chest and potion interactions use the physical left hand.

| Action | What to do |
| --- | --- |
| Basic Cast | Quickly swing the wand without holding its trigger or grip. Use a swing across or down rather than a straight thrust. |
| Slot 1 | Hold the wand trigger and swipe right with the controller roughly horizontal. |
| Slot 2 | Hold the wand trigger, tilt the controller moderately upward, and push quickly with the palm facing away. |
| Slot 3 | Hold the wand trigger and thrust straight forward. |
| Slot 4 | Hold the wand trigger, tilt the controller upward, and pull quickly with the palm facing in. |
| Spell sets | Hold the offhand trigger and swipe with that hand. Up selects 1, right 2, down 3 and left 4. |
| Revelio | Hold the wand trigger, point the controller nearly straight up, and move it horizontally as if beginning a circle. |
| Magic compass | Hold the wand trigger, point the controller down, and move it horizontally as if beginning a circle. |
| Lumos | Hold the wand trigger with the wand hand above your head. Repeat to turn it off. |
| Protego | Hold the offhand in front of your forehead. Maintain the pose for a valid Stupefy counter. |
| Ancient Magic Throw | Hold the wand grip, tilt the wand upward, and pull quickly with the palm facing in. |
| Ancient Magic | Raise the wand hand above your head. Within two seconds, hold its grip and strike down sharply. |
| Crucio | Grip both controllers and shake both hands together. |
| Imperio | Grip and pull back with each hand. Pair the two pulls within about one second. |
| Avada Kedavra | Grip and pull back with the offhand, and grip and thrust forward with the wand hand. Pair them within about one second. |
| Take Wiggenweld | With the wheel closed, grip with the left hand near the left side of your chest. |
| Take the selected tool | With the wheel closed, grip with the left hand near the right side of your chest. |
| Drink a held potion | Keep holding the bottle in the left hand and bring it to your mouth. |
| Draw or stow the wand | Bring the wand hand to the hip on that side. Press the grip to draw or release the held grip there to stow. |

Enable the 3D potion wheel and **Left Grip Creates Selected Gadget in Hand** for chest retrieval. A short offhand trigger tap still opens the HL_UEVR wheel. Use a deliberate held trigger for spell sets. A double tap keeps the mount wheel available.

## All-in-One 2.1 behavior and integration

The motion and input choices come from the Lua release archive for Nexus mod 2423, version 2.1. Its Lua binding selects slots with keyboard 1–4 and sets with 5–8. This profile selects the corresponding slots and sets through the native UEVR controller path. Its simulated controller pulse has a brief lead-in for the game’s spell diamond.

The settings, controller UI, voice casting, spell unlocks, cooldown checks and inventory come from HL_UEVR and the game. Chest retrieval uses the existing HL_UEVR 3D palette. The source mod also has its own full-body profile, haptics, and inventory or mount animations. This release concentrates on motion controls and keeps the existing HL_UEVR systems.
