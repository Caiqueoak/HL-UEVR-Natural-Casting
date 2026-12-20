# Architecture

`natural_motion.lua` classifies strokes in head-relative centimetres with velocity, wand direction, palm orientation and activation edges. It pairs two-hand curse motions across a short time window. `natural_casting.lua` owns trigger capture and native input pulses. It sends fixed spell tools through the existing unlock and cooldown path.

The game-thread tick verifies pawn, pose and gameplay state. The input callback follows the eye and ear gestures and precedes the 3D wheel and remapper. A short solo LT tap is replayed. Grip claims yield to ladders, held items, palette, ear gestures and prompt interactions. Native button pulses run after remap and grip suppression. Native casting stays available when natural casting is disabled. The palette owns held bottle consumption. Voice activity cancels pending natural input.

The ZIP builder overlays committed changes on the official release. The build replaces the entire upstream tutorial directory with the authored Brazilian Portuguese guide and button artwork. Regenerate the PNGs on Windows with `python tools/render_tutorial.py` using Pillow and the installed Segoe UI fonts.

Alpha.9 uses the upstream raw flick detector for continuous-spell cancellation. The adapter samples the detector only during an otherwise unused solo wand-trigger press below eye level. Reset the flick history on release, context loss, conflicting gestures, and voice input. Successful cancellation consumes the remaining trigger press and issues the existing recognition haptic. The same original raw detector also recognizes a bare downward wrist snap. Basic casts use a short native RT pulse after physical input suppression. Trigger families are exclusive and consume one action per press. Lumos requires an overhead trigger edge, 0.3 seconds of stillness and release while the pose remains valid; circles require a curved path with sideways palm. Push/pull directions distinguish slots and throw, and Crucio requires direction reversals.

Alpha.10 observes a 100 ms initial stroke for slots 1 and 3 and requires a retracted starting pose for thrusts. Lumos fires during a 450 ms overhead dwell. Bare attacks use only the upstream wrist flick gated by head-pitch-aware approximate visibility.

Alpha.11 completes a vertical Slot 3 stroke below eye level on slowing or releasing RT. Lumos restores the original All-in-One upper-area thresholds without a dwell, with priority above head height.

Alpha.7 retains the alpha.5 `natural_motion.lua` byte-for-byte. The adapter filters physical trigger shortcuts and supplies feedback and the existing wand particle effect without changing gesture geometry or the native slot dispatch. The spell helper checks the original cooldown interface and calls the optional guarded feedback callback. Manual targeting follows the All-in-One configuration's existing `ActivateAutoTargetSense` pattern, leaves R3 input to the game and avoids overriding the game's destination while a native target is reported. The original voice DLL and Vosk model layout are retained; only phonetic aliases have been added. All individual combat/cinema extensions have configuration toggles. Native API outcomes still require headset verification.


## Alpha.12 individual casting

`individual_casting.lua` captures positions and orientation during a solo wand-trigger press, freezes the starting head-yaw frame, mirrors the wand side, filters small translational noise, resamples paths by arc length, compares candidate shape errors and rejects insufficient separation. It does not require a fixed elbow pose. Wrist axial roll, wand pitch, stationary hold and valid game context disambiguate shapes. A short press or invalid tracking does not cast. Lumos retains the immediate overhead exception. The existing motion detector runs shared grip/offhand/basic/block logic; its slot branch is disabled only in individual mode. Disable Individual Casting to recover the unchanged legacy classifier and flick cancellation.

The adapter captures initial wand aim for named actions; the spell helper temporarily uses this point/direction while respecting native R3 lock and clears it on voice/context reset or expiry. Native game aiming, spell tool IDs, contextual prompts and cooldown delivery still require headset acceptance. Alohomora uses the existing Interact action only when a lock-like class is identified; contextual beast gestures require known creature context. The tutorial renderer separates source page filenames from packaged page order and uses authored articulated diagrams.

## Alpha.13 diagnostic iteration

The individual capture state detects significant movement and a quiet interval, then dispatches while the trigger is held. A subsequent quiet period rearms the detector. RT release, voice and conflicting input abort pending strokes. The legacy detector and basic/grip bindings remain separate. The diagnostic trace callback records completed or interrupted strokes and candidate-gate evidence when enabled, independently of runtime feedback. The test label never enters classifier inputs. The Windows uploader is deliberately separate from the Lua runtime and only publishes opted-in session JSON.
