# Progress

What is true now and what proves it. The history of each version is in the [changelog](CHANGELOG.md) and in Git.

## State

| Item | State |
| --- | --- |
| Last published build | [0.1.0-alpha.23](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases) |
| Work in progress | Branch `gesture-platform`: not merged, published or installed |
| Base | [HL_UEVR v2.1.1](docs/upstream.md), pinned by checksum |
| Headset acceptance | Pending for everything below; follow [testing](docs/testing.md) and record the build identifier |

Alpha.6 was rejected in the headset: the voice stopped, gestures got worse, and lock-on and cooldown feedback failed. Its changes to detection and voice files must not return.

## Evidence for the branch

All of it is software testing with synthetic motion, sound and devices, unless a line says otherwise.

| Part | Evidence | Known limits |
| --- | --- | --- |
| Natural Spellcasting | Every reference casts only its own spell at 30, 72 and 120 Hz with either hand. Replaying 448 attempts that the user recorded in the headset for the full sequence, 370 give exactly what was asked for and none gives an extra spell; before one spell per press they were 237 and 114. In the user's debug sequence, 187 attempts with the version before the last changes, Cancel, Basic Cast, Descendo, Diffindo, Revelio and Placato came out every time. Of its 23 attempts at Ancient Magic, 20 come out now, against 11. | These recordings were also used to choose the rules, and the grip of the new Wingardium Leviosa was added to them. The throw with the palm forward was never made by a person: with the palm of 58 recorded throws turned around, and pulls played backwards, 42 come out. The recordings of Confringo that failed end before the throw, so they were completed with the throw of another attempt. Nobody tried the last changes to Confringo, Protego, the throw, Ancient Magic, Avada Kedavra and Arresto Momentum in the headset. |
| Similar movements and Bombarda | The user's attempts from three rounds were replayed with the current rules. Of 525 attempts at every movement except the last Bombarda, 481 give exactly what was asked for (474 before) and 12 give something else (19 before); no attempt that came out before is lost, also when it is drawn 0.7, 1.4 and 1.7 times as wide or 0.6 and 1.6 times as fast. 9 of the 12 are another movement than the one asked for. The other three are a Confringo read as Accio, a dodge while walking sideways during Protego and an Avada Kedavra whose grip took a potion. The 29 Bombardas of the last round, each at three sizes: 74 of 87 come out (49 before) and 6 are Confringo (31 before). 35 references bent at random 600 times each (turned 20, tilted 15 and wrist off 15 degrees, 0.75 to 1.4 times as wide, 0.6 to 1.6 times as fast): none of 21,000 gives another spell. A smaller version of that check is a permanent test. | The recordings also served to choose the rules. The blow straight down was only simulated, by turning recorded blows downward: 76 or 77 of 87 come out. An earlier version of this table gave too high a lower limit for that simulation. Lowering the hand after Levioso gives Bombarda in 31 of 40 when the tip also drops half a radian, and never with a level tip or half that drop. Arresto Momentum needs the stop: lowering the hand at once, without it, gives Levioso or Descendo in 140 of 183. Beast and Room movements only have recordings of the first round. In these replays every spell competes; in the game only the equipped ones do. |
| Dodging with the body | In 207 s of recordings with free hands, one false dodge. Synthetic leans at 30, 72 and 120 Hz dodge once and toward the lean; turning, tilting the head, crouching, busy hands and All-in-One do not. | No person has recorded a lean, and the direction of the character was never seen in the game. |
| All-in-One | Compared with the original 2.1 recognizer on 400 random sequences of 20 s at 45, 72, 90 and 120 Hz: the same actions in the same frame, except the differences listed in [architecture](docs/architecture.md). | Not tried with real controllers. |
| Voice | On 702 synthetic samples, whose voices were also used to choose the words: Portuguese 340 of 342 and English 351 of 360, with a median delay of 110 and 130 ms after the word. No wrong spell, against 14 before. | 5 false spells in 60 ordinary sentences, as before. No real accent or microphone was measured. |
| Casting without stopping | The dispatch tests check which native call each spell uses. | The effect on the character is only visible in the game. The option for All-in-One slots is experimental and off by default. |
| Whole game | The adapter releases every control in shops, lessons, lockpicking and choices. | No part of the story was played. |
| Guide and spell menu | A test fails when the pictures no longer match the rules. Loading and clean-up were tested with substitute widgets. | Not seen in the game. |
| Studio simulator | It runs the mod's grips, body zones and buttons. A simulated WebXR headset in the browser went through the debug sequence: 17 gestures, each completed. Three synthetic voice samples were heard and cast. | The user went through the debug sequence with a real headset. Its commands at the body and on the sticks, except the wand, were not in the list then and still have no recording. |
| Structure | The runtime was byte-identical before and after grouping the Studio, tools and tests. The Lua and Python tests run on the packaged ZIP and on the repository. | `main.lua` lost our integration code to `natural_casting/game`; its start in the game is untested. |

## Next

1. Install a build of the branch and follow the [ordered checks](docs/testing.md), starting with the start-up, the voice and the wand.
2. Do the debug sequence in the simulator again. It asks for the movements that changed, their neighbours and every command without a complete recording. A gesture is accepted with four of five right and no involuntary cast.
