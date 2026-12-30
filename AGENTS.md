# Rules for AI agents working on Kart Madness

Roblox kart racer. Read `PROGRESS.md` first, then `docs/`.
Source of truth for design: `Kart-Madness-Design-Plan.pdf`; `docs/` is its working copy.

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
