# START HERE (for you, the human)

This folder is a "spec pack": instructions written for an AI coding agent so it can build your Roblox kart
racer in small, testable steps. You are the playtester, art director, and the person who clicks the few things
an AI cannot click.

## What you're making

**Kart Madness** (working title): a cute pastel kart racer. 3 maps (desert, jungle, ice/under-the-sea),
8 racers (you + 7 AI bots), drifting with boost sparks, items (speed boost, banana peel, and more),
and a coin shop where better karts are locked until you earn enough coins.

## One-time setup (about 60–90 minutes)

Do these in order. If a step is confusing, ask your AI agent to walk you through it.

1. **Roblox account + Studio.** Install Roblox Studio (free) from create.roblox.com. Sign in.
2. **Create an empty place.** Studio → New → Baseplate. File → Publish to Roblox → name it "Kart Madness (dev)".
   Keep it private. This is your test place.
3. **Turn on saving in Studio.** Home → Game Settings → Security → enable "Enable Studio Access to API Services".
   (Without this, coin saving cannot be tested in Studio. The game will fall back to temporary memory.)
4. **Install VS Code** (free code editor) and **Git**. Make a GitHub account if you don't have one (optional but
   recommended as a backup).
5. **Install Rojo** (the tool that syncs code files into Studio). The agent will tell you the exact current
   install steps; you need (a) the Rojo command-line tool and (b) the Rojo plugin inside Studio.
6. **Unzip this pack** into a new folder, e.g. `KartMadness/`. Open that folder in your AI agent.
7. In Studio, open the Rojo plugin and click **Connect** while the agent runs `rojo serve`.
   Press **F5** (Play) to test. You'll do this after every milestone.

## Which tool do I give these files to?

- The files are instructions. The agent must be able to READ this folder and WRITE code files in it (for example Claude Code, or any coding agent
  pointed at the unzipped folder). Rojo then syncs those files into Roblox Studio.
- A Roblox Studio MCP (a connector that lets an AI act inside Studio) is an optional extra: it helps the agent inspect/run the game, but it
  does not replace the folder workflow. Don't paste all docs into a plain chat; give the agent the folder.
- Blender is optional. Out of the box the game is built from simple shapes and runs with zero uploads. For "super nice" models, follow
  `docs/12-BLENDER-ASSET-PIPELINE.md` in Milestone 9: models are made in Blender, YOU upload them to Roblox, and the agent plugs the IDs in.

## Running the code that already exists (M0-M2: test arena, driving, drift)

The agent (this chat) already wrote the first three milestones. It could NOT run any of it, so expect small errors on first contact. That's normal; paste them back.

1. Install the tools (see "One-time setup"): Rojo (CLI + Studio plugin), StyLua, Selene, Lune.
2. In the project folder run: `lune run tests/run` (unit tests), `stylua src tests` (format), `selene src` (lint), `rojo build -o build/KartMadness.rbxl`.
   Send me any error text exactly. Syntax slips are most likely here.
3. Run `rojo serve`, open your dev place in Studio, click Connect in the Rojo plugin, press **F5**.
4. In Studio (optional): Explorer -> Lighting -> Properties -> Technology = ShadowMap.
5. You spawn at the south end of a flat pastel arena, facing north. Controls: **W/S** gas/brake, **A/D** steer, **Shift or Space** drift (hold while steering
   at speed), **R** reset to start. Things to try: boost pads (pink squares, straight ahead), sand (orange), ice (blue), mud (brown), the posts for drifting,
   the hill at the far end.
6. Drift: hold the key into a turn. Sparks change color (mint, yellow, pink = tiers). Release for a boost. The three shapes at bottom-center show the tier.
7. Send feedback using the template below (feel words, plus Output-window text for any red errors).

## Kick-off prompt (paste this to your agent)

> You are building the Roblox game in this repo. Read `AGENTS.md` first, then `PROGRESS.md`, then the Milestone 0
> section of `docs/10-ROADMAP.md`. Follow the rules in `AGENTS.md` exactly. Do only Milestone 0, verify it, update
> `PROGRESS.md`, then tell me in plain language what to test in Studio and what you need from me.
> I'm new to Roblox, so explain any Studio steps one click at a time.

For each later milestone, say: "Continue with the next milestone in PROGRESS.md."

## Your loop for each milestone

1. Agent finishes a slice and tells you what to test.
2. You run `rojo serve`, connect in Studio, press **F5**, and play for 5 minutes.
3. You send feedback using the template below. Be specific about FEEL, not code.
4. Agent tunes numbers/fixes bugs. Repeat until the milestone's checklist passes.
5. Commit. Only then move on.

### Feedback template (copy, fill in, paste)

```
Milestone: M_
What I did: (e.g., "drove 3 laps on Desert, tried drifting on every corner")
What felt good:
What felt bad (use feel words: floaty, too slidey, too slow to turn, boost too weak, camera too close...):
Bugs (what I did -> what happened -> what I expected):
Any error text in the Output window (View -> Output), pasted exactly:
Device: PC / Mac / phone, and roughly how smooth it ran (60fps / choppy):
```

## Things only YOU can do (the agent will remind you when it's time)

| When  | Task | How |
|-------|------|-----|
| M0    | Approve the toolchain list the agent proposes | Say yes/no; keep it minimal |
| M1+   | Playtest and report feel | Template above |
| M7    | Provide kart/coin icons (optional) | Create images, upload via Creator Hub → Assets, paste the IDs to the agent; until then colored shapes are used |
| M9    | Pick music & sound effects | Browse Creator Store audio (free, Roblox-approved), copy asset IDs to the agent. Pick cheerful, non-vocal tracks |
| M9    | Check cute-ness | Compare screenshots against `docs/02-ART-BIBLE.md` and tell the agent what's off |
| M10   | Experience settings | Game Settings: name, description, icon, thumbnails, genre "Racing", devices, maturity questionnaire |
| M10   | Publish | File → Publish to Roblox; start private, test with friends, then public |

Never share your Roblox login or cookies with an agent. It never needs them.

## Using a different agent tool

`AGENTS.md` is the shared standard filename. `CLAUDE.md` just points to it. If your tool wants another filename
(for example a rules file), copy or link `AGENTS.md` to it. Keep one source of truth.

## How to read the plan

- Don't read all the docs. Read this file, then `docs/01-GAME-DESIGN.md` and `docs/02-ART-BIBLE.md`
  to confirm the game is what you want. Change anything you dislike NOW; it's cheapest to change now.
- Everything else is for the agent.

## Honest expectations

- The numbers (speeds, prices, timings) are educated first guesses. Tuning by feel is the real work, and it's
  your job as the player.
- The agent may not be able to run Studio itself. Anything it can't test is labeled `DONE-UNVERIFIED`. That's
  normal and honest, not a failure. Your playtests turn it into `DONE-TESTED`.
- Plan on weeks, not days. Milestones M1–M3 (the driving and the first track) take the longest because "feel"
  needs many small iterations.
