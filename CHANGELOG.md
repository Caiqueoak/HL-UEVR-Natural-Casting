# Changelog

Versions follow [Semantic Versioning](https://semver.org). Before 1.0.0, a fix raises the last number and a new feature or a changed control raises the middle one. 1.0.0 is the first version that passes every headset check of [testing](docs/testing.md). A suffix such as `-rc.1` is only for a preview of the version that it names.

## Unreleased

## 0.3.1

- The installer corrects the version that UEVR Deluxe shows, also when the profile is already up to date.

## 0.3.0

- The card of a spell lesson is in front of the eyes, a bit below the middle, and not above the free hand.
- A tutorial page that names a spell, as for Protego, shows the card too and keeps its text.
- In a cutscene, the subtitles follow the distance that the camera of each shot is focused on. **Subtitle Distance** applies when the camera has no focus, or with **Subtitles at the Distance of Each Shot** off.
- New option, off by default and experimental: **Cutscene Camera in the Character's Head**. It is apart from the Cutscene Mode.

## 0.2.0

- A short tutorial prompt that asks for a spell shows the movement and the word to say on a card above the free hand, in place of the controller's button. The lesson also takes the wand out. When the prompt is still open 1.5 seconds after the cast, the lesson can be completed with the game's own button. The mod presses it for Revelio, Petrificus Totalis, Alohomora and the Basic Cast. For the spells in a slot, the game's text comes back and RT with the button that it shows casts the slot until the prompt closes. **Show the Movement and Word in Spell Lessons** turns the card off. Other prompts keep the game's text.
- The hands stay visible during short tutorial prompts.
- Subtitles come nearer during cutscenes, at 1.2 m by default, and keep their size in the view. **Bring Subtitles Nearer in Cutscenes** and **Subtitle Distance** change this. The Cutscene Mode is the same as before.
- The diagnostics record the name of each tutorial prompt and the start and end of each cutscene.
- `Install-NaturalCasting.bat` updates the version that UEVR Deluxe shows in the remarks of the profile. It kept the text of an older version.

## 0.1.1

- `Install-NaturalCasting.bat` always downloads the newest release. It used a `HogwartsLegacy.zip` from its own folder when there was one, which could be an old version.

## 0.1.0

- The mod starts again. The diagnostics of alpha.29 to alpha.32 used a part of Lua that UEVR does not offer, so the profile stopped with an error at injection.
- The versions are plain numbers from here on. The alpha counter ended at 32.

## 0.1.0-alpha.32

- `Install-NaturalCasting.bat` installs or updates from a release with only what Windows has, keeps your settings and calibration, saves a backup and writes a log.
- The package now starts with the settings the mod is played with: HUD on the hands, a fixed headset UI, native stereo at resolution scale 1.0 and ghosting fix. An update keeps your own `config.txt`.
- A push to `main` with a new version publishes the release with the ZIP, its SHA-256, the installer and a build attestation.

## 0.1.0-alpha.31

- The controllers vibrate only when a spell or a basic cast comes out, by movement or voice. Body places, calibration, the wand holster, a cooldown, the target lock, ladders and item grabs are silent.

## 0.1.0-alpha.30

- The icon on the back of the wand hand is the last spell tried, by voice or movement, with a red bar for the cooldown that is left.
- One equipped spell a second is loaded before its first cast. Whether this removes the first cast stall is not measured yet.

## 0.1.0-alpha.29

- Changing the spell icon at the wand no longer imports a picture of over 1000 px in the middle of a cast. The icons are at most 256 px.
- The diagnostics name the five callbacks of the mod that take the most of each frame.
- The diagnostics record the class of the tool that a spell loads. The stall of the first cast of each spell is inside the game and is not fixed yet; this is what a preload needs.

## 0.1.0-alpha.28

- A spoken spell is cast in the next tick of the game, no longer inside the event of the voice plugin, where UEVR holds its lock on every script. The game froze once after a spoken Avada Kedavra. The cause is not proven; this removes the most likely one.
- Avada Kedavra uses the game's own cast, by voice and by movement. A misspelled name sent it through the instant cast.
- The diagnostics write each step of a cast to the disk before the step, so a freeze shows where it happened. They also record the mod's share of each frame, the memory of the scripts, what was going on at each long frame, and the headset's resolution and UEVR settings.
- `tools/Watch-Game.ps1` records the health of the PC while the game runs and saves the stacks of a game that stops responding.
- The diagnostics ZIP no longer has the crash report's XML, which can hold the login of the game.

## 0.1.0-alpha.27

- Brooms, the hippogriff and the Graphorn have the original controls of HL_UEVR 2.1.1 again. Riding by gestures, the broom called to the hand, casting on a mount and their pages in the guide are gone.
- **Controls** has two choices: Gestures or Controller. Mounts are the same in both.
- The guide has seven pages.

## 0.1.0-alpha.26

- **Controls** chooses how to play: Gestures, Gestures on Foot with the Controller on Mounts, or Controller for everything. With Controller no movement and no place on the body takes a button, the thumbrest is the directional pad, and voice stays a separate option. Voice does not call the broom in this mode; the mount wheel does.
- "Up, broom" or the mount wheel brings the equipped broom to the free hand. Bring it between the legs and let go to get on.
- Mounts are ridden by gestures. Hands that hold the broom turn it and make it climb or dive, with the left stick or a lean for speed and the left trigger for the boost. Creatures go when the reins are beaten down, turn when one is pulled and stop when both are pulled to the chest. Raising the reins makes the hippogriff take off.
- Letting go keeps the mount going the same way, so the arms can rest.
- To get off, stop, let go, grip between the legs with one hand and pull it out to that side. The place reaches as far ahead and to the sides as the hands really go, and the pull no longer steers the mount.
- Named spells, Revelio and the Charmed Compass work on a mount when the wand hand lets go of it. The Basic Cast does not.
- The panels on the hands are the original ones again, without the spell panel. When a spell is ready again, the tip of the wand shows it.
- The gesture of Ancient Magic no longer drinks a potion: the game does not get its buttons while the wand's grip is held.
- Gripping at the right ear makes the hands anew again for right-handed players.
- The Basic Cast comes from a snap of the wrist to the front from any side.
- The guide has a page for riding, so eight in all.

- Confringo is only a throw over the shoulder. Snapping the wrist without moving the hand forward no longer casts it.
- The Basic Cast needs a flick of 700° per second and a hand no lower than 45 cm below the eyes, so that lowering the arm casts nothing.
- Leaning the body no longer dodges, and its option is gone. B and the right stick back dodge as before.

## 0.1.0-alpha.25

- Basic Cast needs a slower flick, so it also comes out at the frame rate of the game.
- The wrist turn (Transformation, Petrificus, Alohomora) lets the tip drift more when the wrist turns far.
- Ancient Magic Throw accepts a lower tip and a throw that goes more to the side.
- Confringo is recognized when RT is pressed with the wand already behind the shoulder. It no longer becomes Transformation.
- A smaller shake of the wrist ends Lumos, Accio or Wingardium Leviosa. The mod then checks that the spell ended and, if not, stops it. The log says which spell it was instead of "error".
- The guide in the game, the Studio, the updater and the scripts are in English. Voice casting still understands English and Portuguese accents.
- The README presents this mod and credits HL_UEVR.

## 0.1.0-alpha.24

- Natural Spellcasting is the only way of casting with movements. All-in-One (Slots), its keyboard bridge and the HL_UEVR glyphs are gone, with their options. Voice casting stays.
- The diagnostics only add new lines to their file instead of writing and reading the whole session every two seconds, which made the game stall and cancelled gestures. They also record the frame rate, the slowest frames and each stall.
- The updater installs the newest build whose tests passed, not the newest of a fixed list, and shows the version and commit.
- Natural Spellcasting casts one spell for each press of RT, and releasing RT finishes the movement. The hand coming back no longer casts.
- Wingardium Leviosa takes hold with RT and the wand's grip, then lifts. Lumos turns the wrist of an upright wand, like lighting a lamp. Shaking the wrist with RT held ends Lumos, Accio or Wingardium Leviosa. Arresto Momentum also accepts a wand drawn back upright.
- The wand's grip works close to the body, also drawn back beside it, for the curses, Ancient Magic and the throw. Before, the game got it as its own button.
- In Natural Spellcasting the Ancient Magic Throw is a throw forward with the palm in front and the tip up. The throw and Ancient Magic go by distance, not by speed. Protego needs the palm away from the body.
- Bombarda is a hammer: raise the wand, then strike down. The blow that reaches forward still works.
- A blow of Bombarda that comes down forward is no longer Confringo: a hammer goes up, a throw goes back. An uneven circle is still Revelio, and Flipendo, Descendo, Glacius, Sanctuarium and Nutritio accept looser movements.
- Similar movements no longer cast each other: beast and Room movements win where there is no fight, wide arms still stop for Arresto Momentum, and a repeated Imperio is no Avada Kedavra. Crucio also accepts shaking from side to side, and Ancient Magic a slow smash.
- In combat, leaning the body quickly to a side or back dodges that way. It needs no step, and an option turns it off.
- A hand on its way to the mouth no longer takes an item from the chest. The chest has no gap in the middle and reaches a little lower, and a left hand just past the middle still takes the healing potion.
- Arresto Momentum needs a shorter stop, so it is no longer cast as Levioso or Expelliarmus.
- Walking, getting up, bending down, putting the controllers away and moving while the tracking comes back no longer dodge.
- The waist begins lower, so the wand's grip no longer goes to the holster when a curse starts with the hands low.
- In Natural Spellcasting the wand's grip also starts Ancient Magic with the hand low in front of the body.
- Confringo casts as the wand comes forward, without waiting for the hand to stop, and drawing the wand over the shoulder no longer casts Accio.
- Basic Cast in Natural Spellcasting needs a real flick of the wrist, at any height. Lowering the hand no longer attacks.
- Basic Cast, by movement and by voice, no longer stops the character.
- Voice casting understands a Brazilian accent and answers sooner. Every official word still works.
- The in-game guide plays every movement, with its path, direction, start and end, drawn from the same reference motions that are tested against the rules.
- The game's spell menu plays the movement of the spell under the cursor instead of its glyph.
- Shops, wand and appearance choices, the lesson that teaches a spell and lockpicking keep the game's own controls.
- Natural Spellcasting recognizes what a movement resembles instead of an exact shape, among the equipped spells only. Several movements now resemble their effect: Glacius pushes a wall, Flipendo hooks from below, Confringo throws over the shoulder. No named spell or curse needs speed, and Avada Kedavra accepts both hands together or in turn.
- The wand is taken from the waist, the spell menu from the other hip and potions from the chest, each inside a zone that follows the body, gives a pulse and can be calibrated. A grip elsewhere takes nothing, and a drawn wand shows at once.
- RT with a face button and the directional pad on the thumbrest repeat gestures, so both are options and off by default.
- Studio: the simulator is a training room for the headset with a menu and targets that react to each spell. It runs the mod's own grips, body zones and buttons, records attempts on the player's computer and can hear spells through the mod's own recognizer. The player has a body, also seen from inside the headset, and the room centres itself on entering VR.
- Studio: the simulator warns when the wand is put away, and says so when a trigger was pulled for a spell that only uses the grips.
- Studio: free play, a full sequence that asks for every spell and command several times in a row, and a debug sequence that asks only for what changed since the version the player approved and says why.
- The guide has seven pages with every control and no named spells, which the game's spell menu shows. It comes from one list, which also gives the documentation and the simulation their texts.

## 0.1.0-alpha.23

- Open the individual illustrated spell reference directly and add X navigation between guides.
- Default to a wider, orientation-independent waist holster across modes; preserve the original point-down holster as an option.
- Select four sets with LT plus the left thumbstick in Slots mode without accidental movement or potion wheel activation.
- Preserve native menu buttons while the wand is stowed. Named spell patterns, voice and aim are unchanged.

## 0.1.0-alpha.22

- Unify Basic Cast as a short downward wrist flick in both natural modes; reject broad arm swings, upward motion and trigger-release recovery.
- Capture physical RT before remapping and preserve capture through temporary context or tracking loss, preventing the native tap-to-attack path from firing.
- Log capture transitions and accepted wrist rotation evidence. Keep named spells, slots, targeting and voice unchanged.

## 0.1.0-alpha.21

- Restore the exact official voice grammar, settings and lifecycle.
- Restore the distinct alpha.16 individual gesture classifier as Natural Spellcasting, alongside Glyph and All-in-One (Slots).
- Expand the in-game illustrated guide and add a standalone diagnostic collector alongside the standalone updater.

## 0.1.0-alpha.20

- Preserve the alpha.19 remote profile and restore the original HL_UEVR voice start/settings sequence without unnecessary capture restarts on level changes.
- Restore the previously tested PT-BR phonetic aliases from the alpha.12 voice grammar while retaining every upstream phrase, DLL and acoustic model.
- Keep microphone level checking independent from gesture diagnostics, and cancel stale manual voice restarts when disabled.

## 0.1.0-alpha.19

- Continuously recognize coherent RT strokes inside a rolling 300 ms window. Accept shorter, slower, slightly diagonal movements and broader palm/wand orientations. Repeat or chain spells without releasing RT or returning to a neutral pose.
- Prevent a continuous stroke from repeating; distinguish extended-arm lateral sweeps from forward thrusts. Log matched stroke evidence and pulse only after accepted keyboard/mouse dispatch.
- Preserve alpha.18 diagnostics and voice lifecycle, glyph fallback, non-RT actions and game cooldowns.
- Fix aim across casting modes: preserve the native highlighted target and use headset-center aim when no target exists. Log target selection and remove the old optional wand-based auto-aim toggle.

## 0.1.0-alpha.18

- Enable session diagnostics for existing and new profiles, write a startup marker, verify storage, and record input gates, recognition and dispatch outcomes.
- Coalesce voice start/stop lifecycle requests and log microphone activity without recording audio. Preserve original models and both alpha.17 casting modes.
- Collect candidate Deluxe Local Profile logs, runtime freshness and voice dependency hashes. Headset acceptance remains pending.

## 0.1.0-alpha.17

- Restore the official HL_UEVR v2.1.1 glyph recognizer, trainer, assets, original glyph/flick controls and voice grammar.
- Roll back experimental named trajectories and controller-pulse dispatch to the All-in-One 2.1 directional gesture mapping and keyboard/mouse inputs.
- Select the two spell modes in the overlay; voice is independent of gesture mode. Restore original Vosk settings and add a recognition restart control.
- Retain local movement diagnostics, native targeting, cutscene modes and device configuration migration. Update the illustrated PT-BR tutorial.

## 0.1.0-alpha.11

- Replace Slot 3 thrust with a vertical upward swipe completed below eye level.
- Restore the original All-in-One Lumos upper-area gesture (+20 cm entry, +10 cm exit), prioritizing it over the upward swipe.
- Update illustrated gesture guide and regression tests.

## 0.1.0-alpha.10

- Separate lateral Slot 1 and forward Slot 3 by observing the initial stroke path; require a bent-elbow start for Slot 3.
- Restore Lumos activation during a roughly half-second overhead trigger hold.
- Restrict basic attacks to the original downward wrist flick while within an estimated headset gaze cone.

## 0.1.0-alpha.9

- Added the original HL_UEVR upward wrist flick for cancelling continuous Lumos, Accio and Wingardium spells during natural casting, using the wand trigger below eye level.
- Updated the gesture reference and illustrated guide with recommended hand height, aim direction and cancellation steps.
- Added adapter regression coverage for trigger ownership, interruption and success-only feedback.
- Fixed the basic-attack path to send a short native RT pulse only after a recognized motion. Restored lateral strikes and added the original downward wrist-flick recognition.
- Require a deliberate stationary Lumos pose and trigger release before casting, one cast per trigger press, distinct forward/down and backward slot gestures, an actual curved path for circle spells, and two-hand direction reversals for Crucio.

## 0.1.0-alpha.8

- Added four selectable cutscene presentation modes, adjustable immersive depth, and restoration when switching or leaving scenes.
- Migrates the prior cinema checkbox while retaining existing voice, gesture and combat settings.
- Updated the in-game illustrated guide and tested the cinema state transitions and migration.

## 0.1.0-alpha.7

- Restored the exact alpha.5 motion classifier and original Vosk acoustic model/DLL. Added tested pronunciation aliases without replacing any original keywords.
- Added native R3 manual targeting using the original All-in-One targeting approach, original holster haptic feedback and original HL_UEVR wand trail.
- Removed physical trigger attacks during active natural casting and enabled the existing native spell cooldown checks. Added optional cooldown, grip and cinema extensions, a local diagnostic trace and refreshed illustrated tutorial.
- Retained player-specific calibration and documented actual headset acceptance checks for the new additions.

## 0.1.0-alpha.5

- Aligned casting motions and modifiers with the All-in-One 2.1 Lua release.
- Added timed two-hand curse sequences, overhead preparation for Ancient Magic, chest retrieval, and hip-based wand handling.
- Updated the illustrated guide and expanded the synthetic and input integration tests.

## 0.1.0-alpha.4

- Replaced the entire in-game tutorial with a Brazilian Portuguese dark-mode guide, including the cover, eleven illustrated pages, and custom navigation icons.
- Added instructions for exploration, menus, mounts, voice casting, and settings alongside the illustrated gesture reference.

## 0.1.0-alpha.3

- Added six illustrated in-game tutorial pages in Brazilian Portuguese. The diagrams mark hand position, direction, palm orientation where relevant, and the required controller input.

## 0.1.0-alpha.2

- Recognizes strokes before the hand returns and gives the game time to recognize the held spell diamond.
- Uses the normal cast animation for named gestures and retains source-specific voice suppression for microphone commands.
- Logs recognition and native button delivery separately when gesture diagnostics are enabled.
- Supports verified upgrades from the installed Natural Casting release.

## 0.1.0-alpha.1

- Added natural wand and offhand casting, native spell slots and sets, and quick Wiggenweld.
- Replaced the glyph trainer, recognizer and tutorial with a natural gesture reference.
- Retained the upstream voice stack and physical palette.
- Added the pinned build, automated tests and verified local profile migration.
- Headset acceptance is pending.

