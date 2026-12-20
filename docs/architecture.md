# Architecture

`natural_motion.lua` classifies strokes in head-relative centimetres with velocity, wand direction, palm orientation and activation edges. It pairs two-hand curse motions across a short time window. `natural_casting.lua` owns trigger capture and native input pulses. It sends fixed spell tools through the existing unlock and cooldown path.

The game-thread tick verifies pawn, pose and gameplay state. The input callback follows the eye and ear gestures and precedes the 3D wheel and remapper. A short solo LT tap is replayed. Grip claims yield to ladders, held items, palette, ear gestures and prompt interactions. Native button pulses run after remap and grip suppression. Native casting stays available when natural casting is disabled. The palette owns held bottle consumption. Voice activity cancels pending natural input.

The ZIP builder overlays committed changes on the official release. The build replaces the entire upstream tutorial directory with the authored Brazilian Portuguese guide and button artwork. Regenerate the PNGs on Windows with `python tools/render_tutorial.py` using Pillow and the installed Segoe UI fonts.
