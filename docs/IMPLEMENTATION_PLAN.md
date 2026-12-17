# Implementation Plan

`GAME_DESIGN.md` is the design source of truth. This plan tracks verified implementation state and must not silently change its mechanics. The detailed cultivation, combat, and inventory model is in [`docs/CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md).

## Completed milestones

### Milestone 1 — Project foundation

**Status:** Complete. The player can explore Qinghe village and enter the inn. Covered by deterministic interaction tests and the village/inn transition integration test.

### Milestone 2 — First JRPG battle

**Status:** Complete. One protagonist faces the roadside bandit in a deterministic turn-based encounter with attack, defend, technique, item, speed order, victory, defeat, and rewards. The complete encounter is exercised through scene integration tests and the project quality gate.

Milestone 2's broad mechanics are specified in `GAME_DESIGN.md` section 3.2 and its roadmap. The first-battle defaults are recorded in `TECHNICAL_DESIGN.md`; they do not replace the broader game design.

### Milestone 3 — Martial progression

**Status:** Complete.

1. Define the current-character state contract. **Complete:** versioned character records cover attributes, realm, combat resources, technique knowledge/mastery/execution, equipment, inventory, and rewards.
2. Add the versioned save-slot envelope, domain separation, migrations, and invalid-save handling. **Complete:** schema-v3 slots with legacy character-only, schema-v1 and schema-v2 slot migrations, plus validation, are covered by tests.
3. Implement progression rules, teacher/manual access, practice, technique-use mastery, and insight-supported training. **Complete:** reusable rules distinguish comprehension, execution, and mastery; combat rewards enter current-character state.
4. Add and test one Third-rate-to-Second-rate breakthrough. **Complete:** authored attributes, technique, and insight prerequisites gate the realm change.
5. Integrate the minimum equipment, inventory, and reward loop. **Complete:** the equipped Training Staff affects combat, Healing Pill use consumes character inventory, and battle rewards update current-character state.
6. Add the training/status and save/load interaction, then test the full learn/grow/unlock/persist loop. **Complete:** Instructor Seo's training panel, technique-use combat gate, manual save/load, reward/inventory persistence, and one breakthrough are covered by integration tests.

The first cultivation/inventory slice moved this baseline off the Milestone 3 bridge: `internal_energy` remains the Qi capacity attribute, `CharacterState` v2 stores `current_qi` and combat stat `max_qi`, Straight Palm schema v2 uses `qi_cost`, and the UI labels read Qi. Old `Energy` records still load through explicit migrations. Separate health costs, methods, styles, meridians, fusion and later foundation systems still need separate slices; see [`docs/CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md).

### Milestone 4 — Dialogue and quests

**Status:** Complete except time-sensitive quest conditions.

1. Add authored dialogue with conditions and branches. **Complete:** Seo's dialogue changes with quest state and outcome, hides the toll option below ten silver, and hides a trust line until the relationship rises. Milestone 5A adds one legacy-journal-gated option and node.
2. Add quest states, objectives, and rewards. **Complete:** `qinghe_road_toll` moves from not started to active to completed, and its authored outcome reward is applied once.
3. Add NPC relationships. **Complete:** outcomes change Seo's relationship, and a dialogue option requires it.
4. Persist quest and relationship state in the save slot. **Complete:** timeline state fills `current_timeline`, `SaveSlot` validates it, and Save/Load round-trip it. The timeline is now schema v2 with explicit v1 migration.
5. Add time-sensitive quest conditions. **Deferred:** the calendar and events now exist, but quest definitions do not yet read the date.

## Completed recent milestone

### Milestone 5A — Time and regression

**Status:** Complete and verified.

1. Record the cultivation, combat, and inventory design in `docs/CULTIVATION_AND_COMBAT.md` and link it from the design, technical, and roadmap docs. **Complete.**
2. Upgrade `TimelineState` to schema v2 with a 12×30 calendar, `advance_days`, fired-event records, and version-1 migration; keep empty records valid. **Complete.**
3. Upgrade `SaveSlot` to schema v2 with explicit migration from schema-v1 slots and character-only records. **Complete.**
4. Add `LegacyState` schema v1 for life count, journal, previous-life/timeline history, and retained technique comprehension. **Complete.**
5. Implement `EventContent`/`EventRules` and authored Qinghe events: the first-life catastrophe on Day 8 regresses, and a journal-gated second-life event changes the outcome without regressing again. **Complete.**
6. Implement `RegressionRules`: reset the authored origin body, Qi/HP, realm, resources, equipment, inventory, quests, relationships, and events while retaining journal, history, and technique comprehension with execution locked and mastery zero. **Complete.**
7. Add the `legacy_journal` dialogue condition, pass legacy state into dialogue context, and add Instructor Seo's knowledge-gated warning option and node. **Complete.**
8. Add the pause-menu `Meditate (1 day)` command, HUD date and life count, event message/banner output, and safe regression world rebuild. **Complete.**
9. Validate events and dictionary references in `tools/murim_dev.py`; add unit and scene integration tests, including old-save migrations and save/load round-trips. **Complete.**
10. Run `python tools/murim_dev.py check` and record verified results. **Complete.**

**Exit check:** The player studies a technique, meditates through Day 8, regresses to 1年1月1日 of Life 2 with comprehension retained and body resources reset, then sees the changed Day 8 event and Seo's knowledge-gated dialogue option. The state survives save/load. **Verified** by deterministic rules tests, save migration tests, scene integration tests, content validation, and the full project check.

## Active step — Cultivation and inventory foundation (complete and verified)

Read [`docs/CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md) before starting. The foundation is **complete**: world travel (village, inn, wilds), shops, crafting stations, harvesting and regrowth, tall-grass encounters, battle items and poison/antidote, glean comprehension, meditation methods/meridians/styles/fusions, manual learning, shared time-action regression handling, validation and tests are wired. Milestone 6 stays unstarted until a plan is approved.

**First slice complete and verified:** Qi naming and save migrations (`CharacterState` v2 and `SaveSlot` v3 loading character-only and slot v1/v2 saves); one item schema covering all ten categories with Healing Pill, Straight Palm Manual and Travel Ration, success-only rules and the authored starting inventory; status-effect schema with `guard`, `stagger` and `bleed` wired into battle, badges and log lines (`poison` stays staged); the pause-menu Status/Inventory panel with grouped items, Use/Read actions and disabled reasons; Python cross-reference checks; and focused unit, scene and migration tests.

Foundation slices completed in this build:

- Data schemas, loaders, validators and migrations for cultivation methods (`normal`, `demonic`, `origin_qi`), styles, meridians and fusion recipes, including legacy retention for method and style knowledge.
- Meditation/training progress, meridian opening, Qi growth, and teacher learning effects.
- Battle integration for health technique costs, active-style basic attacks, additional status sources, and gleaning.
- Focused tests and documentation for each slice; mark the foundation complete only when all are verified.

Then **Milestone 6 — First vertical slice** expands Qinghe content using those systems.

## Later milestones

6. **First vertical slice:** Expand Qinghe content to include more quests, enemies, a sect/school, a companion, and first-life/second-life variation using the core loop.
7. **Release systems:** professions, trading, alchemy, medicine, forging, factions, companions, regions, and more events.
8. **Content completion and polish:** main story, balance, art, audio, accessibility, compatibility, and playtesting.

## Change discipline

Work on the first unblocked task in the active milestone. Keep each change playable or verifiably functional. Record technical/data-format changes in `TECHNICAL_DESIGN.md`, player/architecture-visible work in `CHANGELOG.md`, and update `docs/NEXT_HARNESS.md` when the next action or milestone changes.

## Presentation pass (completed)

The current slice runs on original generated pixel art: a data-driven village and inn, four animated characters, portraits, a nine-slice UI kit, weather-free atmosphere, an ink-wash transition, a staged battle with hit effects, and generated sound effects. The village, inn, and battle render directly in 2D with a 128×192 cast, soft shadow sprites, additive light pools, and a 2D battle stage. Outdoor scenery—grass, trees, water shimmer, wind sway, clouds, and backdrop plates—comes from AI-drawn keyframe art converted by `tools/art/refs.py` and `tools/art/strips.py` (`scenery.py` and `ground.py`) and wired into world rendering; `WindLayer` plays twelve drawn 128×64 gust frames cut from the `scenery_wind.png` keyframe strip in the village and battle field. The old procedural environment drawing code is removed. Headless environment tests check that grass, tree, water and wind frames differ between consecutive samples, clouds drift between consecutive samples, and plants sway; Python asset tests check distinct frames for every scenery sheet. `tools/art` regenerates every asset deterministically; `tools/murim_dev.py` checks drift, content references, and tests.
