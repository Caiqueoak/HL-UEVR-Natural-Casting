# Testing

```powershell
python -m pip install lupa==2.8
python -B tools/test_profile.py
python -B -m unittest discover -s tools -p test_install_profile.py
python -B tools/build_profile.py --source .\official-HogwartsLegacy.zip --output .\dist\HogwartsLegacy.zip
python -B tools/test_profile.py --archive .\dist\HogwartsLegacy.zip
```

The motion tests exercise the detector at 30, 72 and 120 Hz. The adapter suite runs the shipped state machine against mock UEVR callbacks. Lua 5.4 validates every shipped script. CI builds twice and compares ZIP bytes.

## Headset acceptance

1. Start with Virtual Desktop and the existing injector. Inject after shader loading. In a safe area check the first-person camera, hand tracking, wand aim, IK, HUD, movement, menus, jump and dodge. Check voice casting. Open Natural Spellcasting, toggle it off to check native bindings, then turn it on and enable recognized gesture logging.
2. Equip distinct spells across the four tips and unlocked sets. Test every slot and set gesture. Reassign spells and repeat to verify dynamic dispatch. Record the keyboard numbering if it differs from the documented layout.
3. Test Basic Cast, both circles, Lumos on and off, and Protego. Time a combat block and hold for Stupefy. Test Throw with a suitable prop and Ancient Magic with meter. Try all learned curses and repeat on cooldown.
4. Check Wiggenweld below full health. Retrieve a physical potion and bring it to your mouth. Confirm one inventory decrement. Check full health, leaving and re-entering the mouth zone, 3D wheel opening and double-tap, and gadget use.
5. Verify holstering, item pickup, inventory, boat, ladder, broom, Hippogriff, Graphorn and menu navigation. Try ordinary movement, headset adjustment, cutscenes, transitions and deliberate tracking loss. Look for unexpected casts, competing actions or stuck modifiers.
6. Record build ID, recognized action and timestamp, expected versus actual behavior, and game state. Retain `%APPDATA%\UnrealVRMod\HogwartsLegacy\log.txt`. Adjust **Gesture Effort** one step at a time.

Physical controller tolerances, native action response and gameplay compatibility remain pending.

## Alpha.6 acceptance additions

On Windows run `python -B tools/test_voice.py` to load the packaged Vosk DLL, verify every grammar word against the Portuguese acoustic model, and build the recognition grammar. Supply `--samples <folder>` for mono PCM16 WAVs named by canonical spell ID. The synthetic Microsoft Maria Desktop Portuguese corpus matched 36 of 38 spoken commands exactly, including Revelio, Incendio, Accio, Lumos and Protego. Alternative phrases `disparo básico` and `levitar` matched the two remaining commands on separate synthetic samples. Real microphone tests remain necessary. Use explicit spell names and tune the confidence threshold against both positive and ordinary-speech samples.

Headset checks for alpha.6:

- Press and release RT while motionless, then RT + face buttons or right stick: no spell. Verify X interaction, A/B and analog jump/dodge, Field Guide, potion wheel, mount controls and every mandatory tutorial/minigame.
- Try Slot 2 against Slot 3, Revelio immediately followed by raising the wand, and a continuous stroke that crosses another orientation band. Repeat genuine strokes after a pause.
- Cast each equipped spell on all four slots; attempt again during its original cooldown. Check two vibrations/red icon and green readiness using the actual equipped spell; re-equip to verify QuickActionManager indexing. Repeat by voice.
- Point at an enemy, click R3, move the headset freely, cast while locked and flick the right stick left/right. Check lock loss when the enemy dies and normal turning after unlocking. Verify the target indicator and no camera drag.
- Check both rendered eyes in dialogue, pre-rendered videos and real-time cutscenes with Virtual Desktop/VDXR. Confirm the 2D layer has zero depth during the movie and the previous gameplay depth returns afterward.
- Complete a spell learning sequence, Alohomora, astronomy table, creature capture, room of requirement, broom race, mounted combat and the later special quests. Record measured FPS/frame times at 72 Hz in Hogwarts and Hogsmeade.
