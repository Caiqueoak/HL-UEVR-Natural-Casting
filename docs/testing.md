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
