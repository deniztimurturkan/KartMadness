# Progress

| # | Milestone | Status |
|---|---|---|
| 0-2 | Setup, driving, drift | DONE-UNVERIFIED (driving played; latest effects not) |
| 3 | Track system + Sprinkle Dunes | DONE-UNVERIFIED |
| 4 | Race flow and menus | DONE-UNVERIFIED (new front page, track pick, settings, pause, results) |
| 5 | Items | DONE-UNVERIFIED |
| 6 | Bots | DONE-UNVERIFIED |
| 7 | Coins and shop | DONE-UNVERIFIED (saving needs a published place) |
| 8 | Jungle and Reef maps | DONE-UNVERIFIED |
| 9 | Polish | DONE-UNVERIFIED (sound, built-in tune, kart shapes, FAST graphics option, FPS readout) |
| 10 | Release | not started: needs the owner; see `docs/03-RELEASE.md` |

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

## Open questions for the owner
- Music is a simple tune made from a built-in blip. Add real tracks' audio ids in `Config.audio.music`.
- Explosions play on menu hover and click, hard bumps, item hits and finishing, not at race start.
- Mouse lag: not yet traced. Try GRAPHICS FAST and the FRAME RATE readout in Settings.
