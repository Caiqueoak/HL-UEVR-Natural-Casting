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
| Natural Spellcasting | Every reference casts only its own spell at 30, 72 and 120 Hz with either hand. Replaying 448 attempts that the user recorded in the headset for the full sequence, 336 give exactly what was asked for and none gives an extra spell; before one spell per press they were 237 and 114. | These recordings were also used to choose the rules, and the grip of the new Wingardium Leviosa was added to them. The new Lumos and the shake that ends a spell were never made by a person. Confringo, Protego and the throw are still weak. |
| All-in-One | Compared with the original 2.1 recognizer on 400 random sequences of 20 s at 45, 72, 90 and 120 Hz: the same actions in the same frame, except the differences listed in [architecture](docs/architecture.md). | Not tried with real controllers. |
| Voice | On 702 synthetic samples, whose voices were also used to choose the words: Portuguese 340 of 342 and English 351 of 360, with a median delay of 110 and 130 ms after the word. No wrong spell, against 14 before. | 5 false spells in 60 ordinary sentences, as before. No real accent or microphone was measured. |
| Casting without stopping | The dispatch tests check which native call each spell uses. | The effect on the character is only visible in the game. The option for All-in-One slots is experimental and off by default. |
| Whole game | The adapter releases every control in shops, lessons, lockpicking and choices. | No part of the story was played. |
| Guide and spell menu | A test fails when the pictures no longer match the rules. Loading and clean-up were tested with substitute widgets. | Not seen in the game. |
| Studio simulator | It runs the mod's grips, body zones and buttons. A simulated WebXR headset in the browser went through the debug sequence: 17 gestures, each completed. Approving the version left only the wanted logs in the list. Three synthetic voice samples were heard and cast. | The user went through the full sequence with a real headset before these changes, and nobody did since. The debug sequence was not tried with real controllers. |
| Structure | The runtime was byte-identical before and after grouping the Studio, tools and tests. The Lua and Python tests run on the packaged ZIP and on the repository. | `main.lua` lost our integration code to `natural_casting/game`; its start in the game is untested. |

## Next

1. Install a build of the branch and follow the [ordered checks](docs/testing.md), starting with the start-up, the voice and the wand.
2. Do the debug sequence in the simulator. Its recordings decide the next changes: Confringo, the throw and Protego.
