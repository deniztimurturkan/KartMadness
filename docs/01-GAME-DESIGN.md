# Game design

Single-player-first arcade kart racer: you (Pip, a marshmallow critter) plus 7 bots, 3 laps, about 3 minutes.
Pillars: cute first, readable at speed, juicy feel, fair-ish chaos, small and finished.

## Race
Grid 4x2, player starts 6th. Laps count only with all checkpoints in order. Countdown 3-2-1-GO; gas in the last
0.5 s gives a launch boost, too early stumbles. Rescue Balloon returns stuck karts (about 3 s).
Difficulties: Chill / Zippy / Zoomy.

## Controls
| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Gas / brake | W, S, arrows | R2, L2 | auto gas, brake button |
| Steer | A, D, arrows | left stick | arrows |
| Drift | Shift, Space | A, R1 | drift button |
| Item | E, Ctrl | X, B | item slot |
| Rescue / pause | R / P | Y / D-pad up | buttons |

## Drift tiers (held -> boost)
mint 0.6 s -> 0.8 s +30% / yellow 1.3 s -> 1.3 s +38% / pink 2.2 s -> 1.9 s +45%
Normal steering is too wide for the sharp corners at full speed, so drifting is how you hold the inside.

## Bumping
Karts collide as 7 x 7.4 stud rectangles and push apart. Closing faster than 6 studs/s throws both off each other.

## Surfaces
Sand slows, mud slows a lot, ice slides, boost pads give a short burst.
No drifting on sand or mud (no boost if a drift is cut off there). Ice and water allow it.

## Karts (price; speed/accel/handling/drift, 1-5)
Biscuit Buggy free 3/3/3/3; Cloud Puff 500 2/3/5/3; Jelly Bean 1200 3/4/3/4; Waffle Wagon 2400 5/3/3/4;
Cupcake Cruiser 4500 3/5/4/4; Shooting Star Pudding 8000 5/4/4/4. Best is only ~15% faster than the starter.

## Items (one held; boxes in rows of 4, respawn 5 s)
Zoom Berry (+40% for 1.5 s), Banana Peel (spin 1.1 s), Gumball (straight, 3 bounces, spin 1.4 s),
Bubble Shield (8 s, one hit). 1.5 s protection after a spin.
Odds % (Berry/Banana/Gumball/Shield) 1st..8th:
10/45/10/35, 15/35/25/25, 25/25/30/20, 30/20/30/20, 40/10/30/20, 45/5/30/20, 50/5/30/15, 55/0/30/15

## Maps (lap studs, road width, tightest radius) - changed after playtest, not the PDF outlines
- Heights change only on straights, never in corners.
- Sprinkle Dunes: 3440, 76, ~65. U hairpin, zigzag, sugar-cube chicane, 2 pads.
- Gumdrop Jungle: 3598, 68, ~60. Serpentine, treetop bridge, 2 mud patches, stumps, 2 pads.
- Frostfin Reef: 3665, 70, ~60. Ice floes, U hairpin, glass tunnel, iceberg slalom, 2 pads.
All run counter-clockwise. Layouts are in `src/shared/Maps.luau`.

## Bots (Chill / Zippy / Zoomy)
Speed 95-98 / 100-103 / 105-107% of the kart, times each bot's own pace (94.5-104%). Share of a drift
boost 35 / 60 / 75%. Mistakes 20/8/2%. Item wait 2-5 / 1-3 / 0.5-1.5 s. Drift tier 2/3/3.
Catch-up only when more than 150 studs behind. Karts and coin multipliers (0.8 / 1.0 / 1.3) come with the shop.
Mochi (tidy drifter), Pudding (cautious), Sprout (instant items), Bubbles (few drifts),
Maple (aggressive), Tofu (mistakes), Nimbus (holds items).

## Economy
Finish 1st..8th: 120,90,70,55,40,30,20,15 (x difficulty). Track coin 5 (12 per lap). First top-4 clear per map 250.
New best 25. Quit pays nothing. No Robux, loot boxes or daily rewards.

## Screens
Main menu, map select, difficulty, garage, race HUD (position, item, laps, coins, time, minimap, drift shapes,
countdown, wrong-way), results, pause/settings (volume, reduce motion, touch style).
