# Rules for AI agents working on Kart Madness

Roblox kart racer. Read `PROGRESS.md` first, then `docs/`.
Source of truth for design: `Kart-Madness-Design-Plan.pdf`; `docs/` is its working copy.

## Where things live
| Folder | In Studio | Runs on | Holds |
|---|---|---|---|
| `src/server` | ServerScriptService.Server | server | races: bots, laps, items, results, coins, shop and saving |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client | player | input, own kart's driving, camera, HUD, track and kart visuals |
| `src/shared` | ReplicatedStorage.Shared | both | rules as plain Luau, map layouts, tuning numbers, palette |
| `art` | models saved in `art/roblox` will go in the game | Blender | `make_props.py` builds meshes and textures into `art/out` |
| `tests` | not in the game | Lune | rule tests (`run.luau`), stand-in races (`smoke.luau`) |

Nothing is in StarterGui: screens are built by `src/client/Menu.luau` and `Hud.luau`. The mapping is `default.project.json`.

| Shared module | Job | Client module | Job |
|---|---|---|---|
| Session | one race, as the server runs it | init.client | driving, camera, talks to the server |
| Bot, Race, Items | bot drivers, laps, items | Input, Hud | controls, screen |
| Track, Maps | road geometry, layouts | MapBuilder, Scenery | the 3D tracks |
| Physics, Drift, Boost | driving rules | KartModel, ItemView | karts, item visuals |
| Profile | coins, karts, saves, payouts | Menu, Theme | screens, exploding buttons |
| Config, Palette | tuning, colors, sound ids | Audio | effects, engine, music |

## RemoteEvents
The server creates them in `ReplicatedStorage.Remotes`. Add any new one to this table.

| Name | Direction | Sends |
|---|---|---|
| RaceRequest | client to server | `start` map, difficulty, run / `pause` bool / `quit` / `rescue` / `item` |
| KartState | client to server | x, y, z, yaw, velocity x, velocity z (30 a second) |
| RaceState | server to client | run, snapshot (20 a second) |
| RaceEvent | server to client | run, event: go, boost, spin, bump, hop, coin, finish (with reward) |
| ProfileRequest | client to server | `get` / `buy` kart id / `select` kart id |
| ProfileState | server to client | profile, whether it is being saved |

Saves are in the DataStore `KartProfiles1`, keyed by UserId.

The server checks everything a client sends. It never takes a lap, item, hit, time or coin from a client.

## Rules
- Do one milestone at a time. Stop for the human to playtest before the next.
- Anything not run in Studio is `DONE-UNVERIFIED`. Only the human's playtest makes it `DONE-TESTED`.
- Game rules live in `src/shared` as plain Luau (no Roblox types, no requires) so Lune can test them.
- Tuning numbers live in `src/shared/Config.luau` only.
- Coins, purchases, race results and item hits are decided by the server.
- All names, art and music are original. Copy nothing from other franchises.
- Use only the palette in `docs/02-ART-BIBLE.md`. Never pure black or pure white.

## Checks (PowerShell, from the project folder)
    tools\lune run tests/run
    tools\lune run tests/smoke
    tools\stylua src tests
    tools\selene src
    tools\rojo build -o build/KartMadness.rbxl
    tools\rojo serve

## Git
- After each change that passes tests and lint, commit and push to `origin main`.
- Keep anything not playtested marked as untested in `PROGRESS.md`.
