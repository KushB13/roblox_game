# Robot Forge

A Roblox game about building a robot, fighting other robots, and forging new powers from 36 elements.

Build, fight, earn Scrap, unlock elements by landing hits, forge compounds, improve your robot, repeat.

## Play it in Roblox Studio

1. Download `RobotForge.rbxlx` from this repository. Open the file on GitHub and choose **Download raw file**.
2. Open Roblox Studio, choose **File > Open from File**, and pick the file.
3. Press **Play** (F5).

You start as your normal Roblox avatar in front of your own giant robot. Walk up and press it (or press E), then choose:

- **Play as robot**: climb in and stomp around the island. Press F to get out.
- **Improve robot**: parts, upgrades, paint and repairs, shown live on the real robot. Drag to turn it.
- **Battle**: fight players, or choose **Practice** to fight a computer-controlled robot.

Shops for each of these also stand around the plaza.

### Test player against player

In Studio, open the **Test** tab, choose a local server with **2 players**, and start it. In both windows, press your robot, choose **Battle**, and choose **Find a battle**.

### Turn on saving

Progress saves only in a published game.

1. Choose **File > Publish to Roblox**.
2. To save during Studio tests too, open **Game Settings > Security** and turn on **Enable Studio Access to API Services**.

Set the maximum number of players to 8 in the game settings. The island has eight hangars; extra players still get one, but further out.

Without publishing, the game still runs, but progress resets when you stop.

## Controls

| Action | Keyboard and mouse | Gamepad | Touch |
| --- | --- | --- | --- |
| Move and jump | WASD, Space | Left stick, A | Thumbstick, jump button |
| Attack | Hold left mouse | RT | Hold the weapon button |
| Compounds | Q, E, R | X, Y, B | On-screen buttons |
| First or third person | V | D-pad up | Camera button |
| Get in or improve your robot | E, or click it | X | Tap it |
| Get out of your robot | F | LB | Get out button |
| Menu (outside battle) | M | Select | Menu button |

## Change the game

Most numbers are in `src/shared`:

| File | What it holds |
| --- | --- |
| `Config.luau` | Rewards, match length, repair costs, damage scales, paint colors |
| `Parts.luau` | Every robot part, with price and stats |
| `Elements.luau` | The 36 elements and their tiers |
| `Compounds.luau` | Every recipe and what it does |
| `PartVisuals.luau` | The shapes and colors that make up every robot part |
| `Arenas.luau`, `Goals.luau`, `Upgrades.luau` | Arenas, challenges and achievements, upgrade tracks |

The code lives in `src` and [Rojo](https://rojo.space) turns it into the place file. After editing `src`, rebuild:

```bash
rojo build default.project.json -o RobotForge.rbxlx
```

To see edits live in Studio, install the Rojo plugin and run:

```bash
rojo serve
```

Changes made only inside Studio are not copied back to `src`, and the next build replaces them. Edit the files in `src`.

## How it is organised

- `src/server/Logic`: rules with no Roblox objects in them (saves, purchases, crafting, combat, bot decisions).
- `src/server/Services`: saving, matchmaking and matches, robots and hangars, the world, leaderboards. `ShapeKit` carves the bevelled shapes that robots and buildings are made of when a server starts.
- `src/client`: camera, input, effects, animation, menu and battle display.

The server decides every purchase, unlock, hit and reward. Clients only send requests.

## Tests

With [Lune](https://github.com/lune-org/lune) 0.8.9 installed:

```bash
./tests/run.sh
```

- `rules`: game rules, recipes, prices and save handling.
- `boot`: the real server and client scripts running in a simulated Roblox, including full battles and every menu button.
- `balance`: thousands of simulated fights, checking that no part, weapon, upgrade or compound is far ahead of the rest.

The simulation has no physics, rendering, sound or real network. Movement feel, camera comfort, visual effects, sounds and performance need checking in Studio.

## Known limits

- Matches are between players in the same server.
- Rewards shrink when the same two players fight repeatedly in a day. This slows farming with a second account but cannot detect one.
- Models are built from carved Roblox shapes. There are no uploaded meshes or textures.
- All sounds are ones built into Roblox. There is no music yet.
