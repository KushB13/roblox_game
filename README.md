# Starwright

A third-person arcane action game for Unreal Engine 5.8, set in the floating Astral Sanctum. You play Maren Quill, a starwright who fights with starglass blades, linked gates, echoes of herself and a wheel of borrowed time. Archivist Tobren Hale keeps the Sanctum. The Dread Archon wants the rift open.

Everything here is original: names, characters, models, sounds and level.

## Play it

You need Windows, Unreal Engine 5.8 and Visual Studio 2022 with "Game development with C++".

1. Right-click `BuildAndTest.ps1` and choose **Run with PowerShell**. It compiles the game, imports the art, plays the self-test and prints a PASS or FAIL line for each part.
2. Open `Starwright.uproject` and press **Play**.

There is no map file to open. The game mode builds the level when you press Play. If the art has not been imported, the game still runs with plain shapes.

## Controls

| Key | Power |
|---|---|
| WASD, mouse | Move, look |
| Space, twice | Jump, hover-dash |
| Left mouse | Zenith Blades: two wrist-blade cuts, then a two-handed slam |
| Right mouse | Halo Wards: hold to block, tap in time to send shots back |
| E | Comet Lash: grapple a gold anchor, or bind and yank a foe |
| Q | Eclipse Gates: linked doorways for you and for projectiles |
| C | Parallax Echoes: three copies fight for 6 seconds |
| T | The Hourwheel. Tab or Shift+T switches Stillness Dome (freeze) and Unwind (rewind 4 seconds) |
| 1, 2, 3 | Astral Gravity Well, Mirror-Prism Shatter, Celestial Spear Barrage |
| R | Runic Sky-Steps |
| F | Read a spell tome |

Spells 1, 2, 3 and R start sealed. Each has a tome somewhere in the Sanctum.

## Test one part at a time

Open the console with the ` key during play.

| Command | What it does |
|---|---|
| `SwSelfTest` | Plays through every power, tome and boss phase, and logs PASS or FAIL |
| `SwUnlock` | Unlocks all spells |
| `SwWave` | Sends a group of Shadow Acolytes to the arena |
| `SwBoss` | Summons the Dread Archon |

`Tests/run_tests.sh` checks the rules (combo timing, rewind, gates, quests, whether every island can be reached) with any C++ compiler, without Unreal.

## Working on it with Claude and a live editor

The editor's MCP server only listens on the PC it runs on, so Claude has to run on that PC too. Open this folder in the Claude desktop app, or run `claude remote-control` in it. `BuildAndTest.ps1` already sets the server to start with the editor, and `.mcp.json` already points to it.

## Where things are

| Folder | Contents |
|---|---|
| `Source/Starwright/Core` | Rules and level data in plain C++. Change balance and layout here |
| `Source/Starwright/Public`, `Private` | The Unreal side: hero, powers, enemies, level, HUD |
| `Content/Python` | Imports the art and builds the materials when the editor opens |
| `Art` | Scripts that make every model and sound, and the exported files |

To replace a model, export a GLB with the same name over the one in `Art/Export/Meshes` and restart the editor. To replace an effect, make a Niagara system named `/Game/Starwright/FX/NS_<Name>`, for example `NS_GateOpen`; the game plays it on top of the built-in effect. The names are the first argument of each `ASwFX::Play` call.

## What has been tested

| Part | State |
|---|---|
| Rules and level reachability | Tested, all checks pass |
| Models | Exported, sizes checked, looked over in renders |
| Unreal C++ | Checked only against a hand-written stand-in for the engine. **Not yet compiled by Unreal** |
| Play in the editor, art import, `BuildAndTest.ps1` | **Not yet run** |
| Niagara systems | None made yet. The built-in effects are C++ particles |
| Sounds | Generated, not yet listened to |
