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
| Rescue / pause | R / Esc | Y / Start | buttons |

## Drift tiers (held -> boost)
mint 0.9 s -> 0.55 s +25% / yellow 1.8 s -> 1.0 s +30% / pink 2.8 s -> 1.5 s +35%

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

## Maps (lap studs, road width, tightest radius)
- Sprinkle Dunes: 3265, 56, ~87, slopes to 5.5%, ~55 s. Hairpin, S-bend with sugar-cube chicane, 2 pads.
- Gumdrop Jungle: 2998, 48, ~52, slopes to 6.9%, peak 28, ~52 s. Treetop bridge, 2 mud patches, stumps, 2 pads.
- Frostfin Reef: 2461, 52, ~64, ramps to 13%, ~43 s. Ice floes, glass tunnel, iceberg slalom, 2 pads.
All run counter-clockwise. Top-down outlines are in the PDF.

## Bots (Chill / Zippy / Zoomy)
Speed 84-92 / 92-98 / 98-104%. Mistakes 25/12/4%. Item wait 2-5 / 1-3 / 0.5-1.5 s. Drift tier 1/2/3.
Karts: starter / first four / all. Coin multiplier 0.8 / 1.0 / 1.3.
Mochi (tidy drifter), Pudding (cautious), Sprout (wide, instant items), Bubbles (few drifts),
Maple (aggressive), Tofu (mistakes), Nimbus (holds items).

## Economy
Finish 1st..8th: 120,90,70,55,40,30,20,15 (x difficulty). Track coin 5 (12 per lap). First top-4 clear per map 250.
New best 25. Quit pays nothing. No Robux, loot boxes or daily rewards.

## Screens
Main menu, map select, difficulty, garage, race HUD (position, item, laps, coins, time, minimap, drift shapes,
countdown, wrong-way), results, pause/settings (volume, reduce motion, touch style).
