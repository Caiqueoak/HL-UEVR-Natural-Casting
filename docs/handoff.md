# Handoff

The target is the working Windows 11 Epic setup with an RTX 3070, Quest 3S, and Virtual Desktop. The user reports VDXR. Windows registered SteamVR as the default OpenXR runtime at inspection. The effective runtime in a streaming session remains unverified.

Earlier profiles had a spectator view, missing controls, an empty Lua UI, freezes, and nil `game_engine` or `kismet_math_library` errors. The official Epic setup ultimately worked with v2.1.0. Earlier simulated prototypes supplied context. The current source starts from official release files.

Resume from [progress](../progress.md), [upstream decisions](upstream.md), [requirements](requirements.md) and the [headset checklist](testing.md).
