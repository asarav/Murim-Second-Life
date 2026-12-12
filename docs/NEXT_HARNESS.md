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

Milestones 1–4 are implemented. Start a session by running:

```text
python tools/murim_dev.py check
godot --path .
```

Trust the command output over this paragraph if they disagree. Then update this file's "Session note" rather than arguing with a stale sentence in a comment.

## Session note

**Verified play path:** Explore Qinghe village, talk to Instructor Seo, accept the Clear the Road quest, and open training from the same dialogue. Study Straight Palm (25 comprehension per study), practice to unlock execution, then deal with the roadside bandit through his dialogue: fight him or pay ten silver. Each outcome settles the quest, grants its authored reward, and changes Seo's relationship, which unlocks or hides an extra dialogue line. The battle command is unavailable until execution is unlocked. The protagonist begins with a Training Staff (+1 attack) and one Healing Pill; combat consumes the character's item, not an encounter-provided quantity. Current HP and energy persist after victory; defeat restores them to their authored maxima so retry carries no penalty and does not settle the quest.

**Progression defaults:** Technique comprehension and mastery are distinct, both capped at 100. Practice requires 25 comprehension and unlocks execution. Optional focused practice spends 1 training insight for 5 mastery; each successful battle use adds 10 mastery. The authored breakthrough requires Internal Energy 4, Martial Insight 4, Straight Palm execution unlocked, mastery 20, and 5 training insight. A victory awards the encounter's authored silver and training insight; there is no conventional character-level treadmill.

**Quest defaults:** There is one authored quest, `qinghe_road_toll` (Clear the Road), given by Instructor Seo. It moves from not started to active to completed. `defeated_bandit` awards 10 silver, 10 training insight, and +1 relationship with Seo; `paid_bandit` costs the bandit's 10 silver toll, awards 5 training insight, and −1 relationship. Rewards apply once. Meeting the objective before accepting the quest settles it anyway. Time-sensitive conditions wait for the Milestone 5 calendar.

**Save format:** `CharacterState` schema v1 is wrapped by `SaveSlot` schema v1 with separate `current_character`, `current_timeline`, `persistent_legacy`, `settings`, and `metadata` objects. `current_timeline` holds `TimelineState` schema v1: `quests` (stable ID to state and outcome) and `relationships` (stable NPC ID to integer). An empty timeline object stays valid. One manual slot is stored at `user://murim_save_slot_1.json`; the HUD Save/Load buttons operate it. There is no auto-load or multi-slot selection. Legacy, settings, and metadata domains are currently empty. A standalone character record can migrate into a slot; unsupported/malformed data is rejected.

**Important entry points:** [`CharacterState`](../scripts/character/character_state.gd), [`TimelineState`](../scripts/timeline/timeline_state.gd), [`SaveSlot`](../scripts/save/save_slot.gd), [`SaveSlotStorage`](../scripts/save/save_slot_storage.gd), [`ProgressionRules`](../scripts/progression/progression_rules.gd), [`TrainingPanel`](../scripts/progression/training_panel.gd), [`DialogueRules`](../scripts/dialogue/dialogue_rules.gd), [`DialoguePanel`](../scripts/dialogue/dialogue_panel.gd), [`QuestRules`](../scripts/quests/quest_rules.gd), [`BattleState`](../scripts/combat/battle_state.gd), [`game.gd`](../scripts/world/game.gd), and [`run_tests.gd`](../tests/run_tests.gd). Authored content lives in [`third_to_second_rate.json`](../data/breakthroughs/third_to_second_rate.json), [`qinghe_road_toll.json`](../data/quests/qinghe_road_toll.json), [`instructor_seo.json`](../data/dialogue/instructor_seo.json), and [`roadside_bandit.json`](../data/dialogue/roadside_bandit.json).

**Known limits:** Attributes are authored, but attribute-to-combat-stat formulas and general stat training are not implemented. There is one protagonist, one manual save slot, one training technique, one weapon, one consumable, one quest, and two dialogue partners. Time-sensitive quest conditions, calendar/time simulation, timeline/legacy gameplay, regression, companions, and authored pixel art are not implemented.

Milestones 1–4 passed `python tools/murim_dev.py check` on the current checkout (Python tooling tests, project/content validation, GDScript style/parse, harness drift check, and Godot unit/integration tests). Milestone 4 is complete except its deferred time-sensitive conditions. Milestone 5 is Time and Regression and has not started. Do not begin it until the user directs you; when authorized, re-read `GAME_DESIGN.md`, this handoff, and `docs/IMPLEMENTATION_PLAN.md`, then take only the first unblocked task.

## Working rules that are easy to miss

- Build the smallest playable step that satisfies the design. The design's later chapters are not a backlog you should implement in one session.
- A feature is not complete because a class or a menu exists. It is complete when its behavior works in-game and its relevant state survives save/load when applicable.
- Persistent legacy, current timeline, and current character are three stores. A new life is a new timeline, not an undo stack.
- Combat rewards update current-character state; they persist between runs only after a manual save.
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
