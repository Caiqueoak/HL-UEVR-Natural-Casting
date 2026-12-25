# Project instructions

Read [progress](progress.md) and [architecture](docs/architecture.md) before editing the runtime. Keep the official release pin, the upstream MIT notice and existing grip priorities. Use atomic commits. Test every motion or input change against the shipped adapter, build the ZIP and update the relevant acceptance evidence.

## Code principles (mandatory)

Every change to code, tests, tools or the Studio follows the skill [oak-code-best-practices](.claude/skills/oak-code-best-practices/SKILL.md), kept in this repository as an unedited copy of [its source](https://github.com/Caiqueoak/skills/tree/05730a3347ce90b23bc6c4df8835f7c0d672f4dc/skills/oak-code-best-practices). Load it before you change code, and read the references it names for the task. The rules below are its summary for this project. A change that breaks one of them is not finished, unless the commit message says why the exception is right.

1. **Priorities, in this order.** Correct and safe behaviour and kept contracts; readability; one owner per rule; the smallest solution for a need that exists today; performance only with a measurement.
2. **Intent First.** A function that coordinates work reads as a sequence of named steps at one level of abstraction. Move meaningful decisions, calculations and mechanics into functions named after their purpose, even when used once. Keep branches, order, side effects and failures visible. Put the public operation first and its helpers below it. Do not add wrappers that only forward a call, and do not split code to meet a line count.
3. **One source of truth.** Thresholds live in `gestures/catalog.lua`, zones in `gestures/body_zones.lua`, controls and their texts in `studio/controls.json`, movements in `references.py`. The Studio runs the mod's rules and never copies them.
4. **Clear ownership.** Keep data and the behaviour that needs it together. Prefer composition and pure functions, and keep input, drawing, files and network at the edges. Tolerate a small local repetition when sharing it would couple unrelated parts.
5. **KISS and YAGNI.** No layer, option, interface or dependency without a present need that outweighs its cost.
6. **Failures are visible.** Validate where trust changes, and do not hide or reinterpret an error.
7. **Tests prove behaviour.** Cover the normal case, limits, failures and each fixed bug, with assertions that fail when the behaviour breaks. Prefer to see the test fail first. Never weaken a test to make it pass.
8. **Refactoring keeps behaviour.** Do not mix it with a behaviour change or with unrelated edits.

Before finishing, read the coordinating functions you touched and the diff once for these rules, run the relevant checks, and report what passed, what failed and what was not run.
