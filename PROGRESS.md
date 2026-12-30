# Progress

| # | Milestone | Status |
|---|---|---|
| 0 | Project setup | DONE-UNVERIFIED |
| 1 | Kart on flat arena | DONE-UNVERIFIED |
| 2 | Drift, boost, surfaces | DONE-UNVERIFIED |
| 3 | Track system + Sprinkle Dunes | next, after playtest |
| 4-10 | see docs/10-ROADMAP.md | planned |

## Notes
- 2026-12-30: M0-M2 rebuilt from the design PDF (original zip lost). Tests, lint and build pass; never run in Studio.
- Tools live in `tools/` (Rojo 7.8.1, StyLua 2.7.0, Selene 0.33.0, Lune 0.11.2). Rojo Studio plugin installed.
- Driving numbers in `src/shared/Config.luau` and the arena layout are first guesses.
- Since then: softer drift that keeps speed, brake overrides gas, no drifting on sand or mud, terrain particles,
  drift sparks and sparkles. Playtest still needed for the particles, sparks and sand/mud rule.
- Temporary `[kart]` print logging is still in `src/client/init.client.luau`; remove once drifting is confirmed.
- Live sync: `tools\rojo serve`, then Plugins > Rojo > Connect in Studio. Shift+F5 stops a playtest.
- Next: confirm M0-M2 by playtest, then M3. Characters stay original (no Chiikawa).
