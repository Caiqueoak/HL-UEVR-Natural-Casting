# Architecture

Alpha.17 restores two mutually exclusive spell modes on the HL_UEVR v2.1.1 base. The original glyph plugin, model, trainer, image assets, callback, confidence/delay configuration, wrist flick and spell-by-name dispatch are restored. Voice uses the original DLL, Vosk acoustic model and grammar, settings and independent recognition event. The backend receives its settings before start; the microphone can be restarted from the overlay.

All-in-One Natural reuses the alpha.5 independent motion implementation with the reference pose/speed bands, thrust slot 3, overhead Lumos and bare swing. The adapter uses the original local All-in-One SimInput Bridge with the 1–8, R, V, Q, X, Z and left-click bindings. It releases held keyboard/mouse actions on motion exit, context loss, mode switch and script reset. Named AIO spells use native tool availability, cooldown and activation. Native controller interactions retain their existing grip priorities. The plugin receives GestureStop in this mode. Glyph mode disables the natural adapter and restores original GestureStart and flick callbacks. Glyph is the fallback until the imported bridge reports ready.

The optional local diagnostic session records recognition events and bounded controller trajectories. The collector packages local logs and settings without sending them to the repository. The existing independent lock, cutscene presentation, holster and device configuration migration remain intact.

The ZIP builder overlays committed changes on the official release. The build replaces the entire upstream tutorial directory with the authored Brazilian Portuguese guide and button artwork. Regenerate the PNGs on Windows with `python tools/render_tutorial.py` using Pillow and the installed Segoe UI fonts.
