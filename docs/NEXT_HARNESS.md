# Start here if you are a new coding agent

You are continuing **Murim: Second Life**, a Godot 4 JRPG. The human asked for a cold handoff because their Cursor trial is limited. Commit and push to `origin` (`main` on `https://github.com/asarav/Murim-Second-Life.git`) after each coherent slice. Do not force-push. Do not amend commits you did not create in the current session. Do not change git config.

## Read in this order

1. [`GAME_DESIGN.md`](../GAME_DESIGN.md) sections 1, 3, 10, 14, 15, and 16. Section 1 is binding on how you work. Section 10 is binding on save architecture. Section 16 is the content target for the first real slice.
2. [`TECHNICAL_DESIGN.md`](../TECHNICAL_DESIGN.md). Decisions in the "Locked decisions" section are closed. Reopen one only by writing the trade-off down and asking the human first.
3. [`IMPLEMENTATION_PLAN.md`](IMPLEMENTATION_PLAN.md). Do the first unchecked task whose dependencies are met. Do not skip ahead to combat, factions, or a second region while Milestone 1's exit checks are red.
4. [`HD2D_PRESENTATION.md`](HD2D_PRESENTATION.md) before any visual change.
5. [`CONTENT_AND_DATA.md`](CONTENT_AND_DATA.md) before any new JSON.
6. [`GUARDRAILS.md`](GUARDRAILS.md) before you claim a task is done.
7. [`HARNESS_AND_AGENTS.md`](HARNESS_AND_AGENTS.md) before you add or edit an agent or a skill.

## What is already true

Milestone 1 is the active milestone. Its exit criterion is: the player explores Qinghe village and enters a second area. The inn is that second area. When you start a session, run:

```text
python tools/murim_dev.py check
godot --path .
```

Trust the command output over this paragraph if they disagree. Then update this file's "Session note" rather than arguing with a stale sentence in a comment.

## Session note

Milestone 1 is implemented on top of the planning set: two maps, movement, talk, doors, HD-2D grade and lighting, versioned three-part save, tested regression reset, harness sync, and `murim_dev.py check`. The next milestone is Milestone 2, the first JRPG battle. Follow the locked combat rules in `TECHNICAL_DESIGN.md` and the task list in `IMPLEMENTATION_PLAN.md`. Do not start Milestone 2 by inventing a different battle system.

## Working rules that are easy to miss

- Build the smallest playable step that satisfies the design. The design's later chapters are not a backlog you should implement in one session.
- A feature is not complete because a class or a menu exists. It is complete when the behavior works in game and the relevant state survives save and load.
- Persistent legacy, current timeline, and current character are three stores. A new life is a new timeline, not an undo stack.
- Content belongs in `data/`. Damage, time, reputation, and regression rules do not belong in Control scripts.
- Pixel art is original and generated from `tools/generate_art.py`. Do not copy Octopath Traveler, Square Enix, or manhwa art. The Octopath reference is lighting, depth, and combat spectacle, and the camera stays top-down. It is not isometric.
- Agents and skills are edited under `dev/agent_sources/` and published with `python tools/murim_dev.py sync`. Published copies must keep working for GitHub Copilot, Freebuff, OpenCode, Kilo Code, and Cline.
- After behavior changes, run `python tools/murim_dev.py check`. Report the real result. If Godot is missing, say so and do not claim the tests passed.
- Update `TECHNICAL_DESIGN.md`, `CHANGELOG.md`, and this file when architecture, data formats, or the active milestone change. Update `GAME_DESIGN.md` only when the human changes the design.

## Commit shape

Prefer a short series of commits:

1. Plan or design-doc change, if the human changed intent.
2. The system, its data, and its tests.
3. Doc updates that describe what the system actually does now.

Push after each commit that leaves `check` green. A red `check` is not a commit to push.

Suggested message style, subject plus one sentence on why:

```text
Add turn order for the first battle.

Speed, defend, and technique delay need a single clock before UI work starts.
```
