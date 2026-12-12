# Start here if you are a new coding agent

You are continuing **Murim: Second Life**, a Godot 4 JRPG. The human authorized commits and pushes of coherent, verified slices to `origin`. Do not force-push, amend pre-existing commits, or change git config.

## Read in this order

1. [`GAME_DESIGN.md`](../GAME_DESIGN.md) sections 1, 3, 10, 14, 15, and 16. Section 1 is binding on how you work. Section 10 is binding on save architecture. Section 16 is the content target for the first real slice.
2. [`TECHNICAL_DESIGN.md`](../TECHNICAL_DESIGN.md). Decisions in the "Locked decisions" section are closed. Reopen one only by writing the trade-off down and asking the human first.
3. [`IMPLEMENTATION_PLAN.md`](IMPLEMENTATION_PLAN.md). Do the first unblocked task in the active milestone. Do not skip ahead while an exit check is red.
4. [`HD2D_PRESENTATION.md`](HD2D_PRESENTATION.md) before any visual change.
5. [`CONTENT_AND_DATA.md`](CONTENT_AND_DATA.md) before any new JSON.
6. [`GUARDRAILS.md`](GUARDRAILS.md) before you claim a task is done.
7. [`HARNESS_AND_AGENTS.md`](HARNESS_AND_AGENTS.md) before you add or edit an agent or a skill.

## What is already true

Milestone 1's village-to-inn path is implemented and its automated exit check passes. The inn is the second area. Start a session by running:

```text
python tools/murim_dev.py check
godot --path .
```

Trust the command output over this paragraph if they disagree. Then update this file's "Session note" rather than arguing with a stale sentence in a comment.

## Session note

Milestones 1 and 2 are verified: the player can explore Qinghe village, talk to Instructor Seo and the innkeeper, enter the inn, and initiate a roadside bandit battle. The encounter supports attack, defend, an energy-cost technique, a healing item, speed-based turns, victory/defeat, session rewards, and retry after defeat. `python tools/murim_dev.py check` passes on the current checkout. No save/load, quests, regression gameplay, or authored pixel-art assets exist yet. The next milestone is Milestone 3, martial progression and saved rewards.

## Working rules that are easy to miss

- Build the smallest playable step that satisfies the design. The design's later chapters are not a backlog you should implement in one session.
- A feature is not complete because a class or a menu exists. It is complete when its behavior works in-game and its relevant state survives save/load when applicable.
- Persistent legacy, current timeline, and current character are three stores. A new life is a new timeline, not an undo stack.
- Combat rewards are session-only until Milestone 3 implements character progression and saving.
- Content belongs in `data/`. Damage, time, reputation, and regression rules do not belong in Control scripts.
- Use original project art; do not copy commercial game or manhwa art. Keep the camera top-down, not isometric.
- Agents and skills are edited under `dev/agent_sources/` and published with `python tools/murim_dev.py sync`. Check drift with `python tools/murim_dev.py sync --check`. Outputs target GitHub Copilot, Freebuff, OpenCode, Cursor, Kilo Code, and Cline.
- After behavior changes, run `python tools/murim_dev.py check`. Report the real result. If Godot is missing, say so and do not claim the tests passed.
- Update `TECHNICAL_DESIGN.md`, `CHANGELOG.md`, and this file when architecture, data formats, or the active milestone change. Update `GAME_DESIGN.md` only when the human changes the design.

## Commit shape

Prefer a short series of commits:

1. Plan or design-doc change, if the human changed intent.
2. The system, its data, and its tests.
3. Doc updates that describe what the system actually does now.

Push only coherent commits that leave `check` green. A red `check` is not a commit to push.

Suggested message style, subject plus one sentence on why:

```text
Add turn order for the first battle.

Speed, defend, and technique delay need a single clock before UI work starts.
```
