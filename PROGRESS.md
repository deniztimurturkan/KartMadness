# Progress

| # | Milestone | Status |
|---|---|---|
| 0-2 | Setup, driving, drift | DONE-UNVERIFIED (driving played; latest effects not) |
| 3 | Track system + Sprinkle Dunes | DONE-UNVERIFIED |
| 4 | Race flow and menus | DONE-UNVERIFIED (menu, countdown, positions, rescue, results, pause, reduce motion; no volume until there is audio) |
| 5 | Items | DONE-UNVERIFIED |
| 6 | Bots | DONE-UNVERIFIED (retuned after "too easy, bunched") |
| 7 | Coins and shop | not started |
| 8 | Jungle and Reef maps | DONE-UNVERIFIED |
| 9 | Polish | first visual pass only; no audio |
| 10 | Release | not started |

## Notes
- The practice arena was removed; the three maps replace it (it is in git history at f5668ff).
- The server now runs the race (bots, laps, items, results); the client drives its own kart. Not yet
  played in Studio. The server limits how fast a reported position can move, but does not check walls.
- Playtest feedback applied, not yet re-tested: wider roads, sharp corners, harder bots, kart bumping,
  stronger boost view.
- `tools\lune run tests/smoke` runs the client against a stand-in Roblox. It does not test physics or looks.
- Live sync: `tools\rojo serve`, then Plugins > Rojo > Connect in Studio. Shift+F5 stops a playtest.
- Characters stay original (no Chiikawa).
- Driving numbers are in `src/shared/Config.luau`, map layouts in `src/shared/Maps.luau`.
