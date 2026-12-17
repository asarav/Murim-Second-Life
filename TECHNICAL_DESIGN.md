# Technical Design

This document records implementation choices. [`GAME_DESIGN.md`](GAME_DESIGN.md) remains authoritative for game identity and mechanics. The detailed cultivation, combat, and inventory systems model is in [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md). A design-level change requires the human's approval before implementation.

## Current baseline

Milestones 1–4, the Milestone 5A time-and-regression slice, and the first slice of the cultivation and inventory foundation (Qi naming and save migrations, unified items, status effects and the Status/Inventory panel) are implemented and verified. The cultivation and inventory foundation described in [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md) is **not complete**: methods, styles, meridians, fusion, meditation progress, active-style attacks, health-cost techniques and gleaning remain for later foundation slices. Do not infer them from the roadmap, and Milestone 6 stays blocked.

## Locked decisions

- Use Godot 4 and GDScript. Keep exploration and collision on a top-down 2D grid, never isometric. Draw it directly in 2D; there is no 3D stage.
- Keep rules and persistence logic in reusable scripts, apart from scene/UI presentation.
- Give authored content stable IDs. Keep early content small and data-driven only where it improves reuse or validation.
- Keep persistent legacy, current timeline, and current character as separate save stores. Version saves and add explicit migrations; regression creates a new timeline rather than undoing mutations.
- Test deterministic rules without rendering or opening a game scene. Use scene-level checks for integration behavior.
- Prefer simple scenes and explicit ownership over global mutable state or speculative abstractions.

## First battle implementation choices

`GAME_DESIGN.md` specifies turn-based combat, speed-influenced turn order, attack/defend/technique/item commands, Qi (internal-energy) costs, and victory/defeat. It does not prescribe a damage equation or first-encounter party size. These implementation choices support the first encounter without narrowing the later design:

- The first encounter is one protagonist against one roadside bandit. Encounter and combatant records use stable IDs in JSON; rules and effects remain in GDScript.
- Each round orders actors by descending speed; the protagonist acts first on a tie. The enemy uses a basic automatic attack when its turn arrives. The first encounter needs no target selection.
- Basic damage is `max(1, attacker.attack + technique_power + outgoing_status_modifier - target.defense)`. Defend applies `guard`, which halves the next incoming hit (rounding down, minimum one) and ends after absorbing a hit.
- The one authored martial technique adds its power to the damage formula, spends its authored `qi_cost` (3), and applies `stagger` (outgoing damage -2 for two turns) to the enemy. A healing item restores its authored amount and is limited by the character's inventory quantity. An unguarded bandit hit applies `bleed` (1 damage at turn start for two turns).
- Status effects tick at the start of the afflicted actor's turn; their remaining turns decrement at the end of that actor's turn, and `ends_on_hit` statuses wait for a hit instead of fading on their own turn. Reapplying a status refreshes it to the higher remaining duration. Statuses clear when battle ends and are not saved.
- The encounter awards authored silver and training insight on victory only. Milestone 3 applies these rewards to current-character state; defeat awards neither.
- Defeat has no persistent penalty in this first encounter. The player can retry; victory disables the encounter for the current session.

## Milestone 3 character-state contract

`CharacterState` is the current-character domain model. Its version-2 JSON-compatible record stores the protagonist's stable ID and realm ID, the seven core attributes, combat stats used by the current battle (including `max_qi`), current HP and Qi (`current_qi`), per-technique comprehension/mastery/execution state, equipment, inventory, silver, and training insight. The authored Young Disciple starts in the Third-rate realm with all seven attributes defined in its content record and 6 max/current Qi. Qi is the canonical name for the internal-energy resource; `internal_energy` remains the core attribute name. Version-1 records that used `max_energy` and `current_energy` migrate explicitly to v2 and keep inventory, technique progress, silver and insight. The HUD, battle cards, training panel and Status/Inventory panel all use the Qi label and Qi fields.

The initial equipment contract has one weapon slot; an empty ID means unequipped. Inventory uses stable item IDs and positive quantities; categories, icons and effects come from `ItemContent` schema v2 across all ten categories. The starting inventory is Healing Pill x1, Straight Palm Manual x1 and Travel Ration x2. `training_insight` is a spendable reward and is intentionally distinct from the `martial_insight` core attribute. Validation rejects unsupported record versions or fields, invalid attribute/stat sets, out-of-range resources, and malformed technique, equipment, inventory, or reward values.

Combat stat values remain the authored values already consumed by the first battle; attribute-to-derived-stat formulas are not introduced until progression rules need them. `CharacterState` handles record validation and conversion; file I/O, progression, and battle integration live in their own scripts.

## Versioned save-slot envelope

`SaveSlot` schema version 3 serializes five independent domains: `current_character`, `current_timeline`, `persistent_legacy`, `settings`, and `metadata`. The current-character domain is validated by `CharacterState` v2, `current_timeline` by `TimelineState` schema v2, and `persistent_legacy` by `LegacyState` schema v1. `settings` and `metadata` remain separate JSON objects; an empty timeline or legacy object stays valid.

The envelope explicitly migrates standalone character-only records (including legacy v1 characters), schema-v1 slots and schema-v2 slots. Character-only migration preserves the character and initializes empty timeline, legacy, settings, and metadata domains. Schema-v1 slot migration upgrades the slot and converts a populated schema-v1 timeline to schema v2 by adding the Year 1, Month 1, Day 1 start date and an empty fired-events map while preserving quests and relationships; schema-v2 slots keep their schema-v2 timeline and persistent legacy. Both old slot versions migrate old `Energy` character records to Qi and preserve stored inventory, technique progress, silver and insight. Empty timeline and legacy objects stay valid. Unsupported slot versions, malformed domains, invalid timeline or legacy records, and invalid character records are rejected with an actionable error. `SaveSlotStorage` reads and writes one manual slot at `user://murim_save_slot_1.json`; the pause menu's Save and Load buttons invoke it. There is no automatic load or multi-slot selection.

## Milestone 3 progression rules

`ProgressionRules` keeps progression outside UI code and does not award conventional character levels. Studying adds 25 comprehension (capped at 100); deliberate practice requires at least 25 comprehension and unlocks execution. Optional focused practice spends 1 training insight for 5 mastery, while each recorded battle use adds 10 mastery (both capped at 100). A technique must be known and execution-unlocked before battle use can increase its mastery.

The roadside battle now awards silver and training insight directly into current-character state on victory; defeat awards neither. The battle records technique-use counts, and completed combat applies mastery to eligible techniques. Victory stores remaining HP and Qi (`current_qi`); defeat restores both to their authored maxima so retry carries no penalty. Progression and rewards remain in memory until the player saves. Instructor Seo opens a training/status panel for Straight Palm study, deliberate practice, insight-funded mastery, and the authored breakthrough. Battle technique commands are unavailable until execution is unlocked.

The first authored breakthrough is `third_to_second_rate`: the character must meet the authored Internal Energy (Qi) and Martial Insight minimums, study Straight Palm, unlock its execution, reach 20 mastery, and spend 5 training insight. A successful attempt changes the realm to Second-rate and consumes the insight; failed attempts leave character state unchanged. The rule, data, and player-facing interaction are covered by deterministic and scene integration tests.

The equipment/inventory loop equips the authored Training Staff in the weapon slot (+1 attack) and gives the Young Disciple the authored starting items. Battle preparation applies the equipped weapon to the character's combat stats and takes item quantity from character inventory; item use is returned by combat and consumed from that inventory. Encounter content no longer grants a separate per-battle item quantity. Save/load round-trips current-character state and preserves the other named slot domains; the save/load buttons are covered by scene integration tests. Timeline, legacy, settings, and metadata domains are explicitly separated and validated; empty timeline and legacy records stay valid.

## Milestone 4 dialogue, quests, and timeline state

Dialogue and quest content live in `data/dialogue/<id>.json` and `data/quests/<id>.json` with schema version 1 and stable IDs. `DialogueContent` and `QuestContent` load and validate records; `DialogueRules` and `QuestRules` hold the rules, so scenes only present choices and forward them.

A dialogue definition names a speaker, ordered start entries, and a node graph. Each start entry may carry conditions; the first matching entry wins, and a default entry must exist. Conditions test quest state (`not_started`, `active`, `completed`, or `unsettled` for not completed), quest outcome, minimum silver, and minimum NPC relationship. Options may carry conditions, a target node, and effects: start a quest, settle a quest with an outcome, pay silver, begin a battle, open training, or close the dialogue. Effects are validated before state changes, so a rejected option does not spend silver.

Quest states are `not_started`, `active`, and `completed`; the state lives in current-timeline state, not in the character. Each authored outcome carries its reward (silver and training insight) and one NPC relationship change. Completion applies the reward and relationship exactly once. An objective met before the quest is accepted settles the quest directly, so a player who fights or pays first is not left with a dead end.

`current_timeline` was introduced as `TimelineState` schema version 1 with `quests` (stable ID to `state` and `outcome`) and `relationships` (stable NPC ID to integer). Milestone 5A upgrades it to schema version 2 with an explicit migration; an empty object stays valid. `SaveSlot` validates this domain, and the Save/Load buttons round-trip it.

NPC standing remains in current-timeline state, not current-character state, because it belongs to one life and a new timeline should reset it. This is an implementation placement; `GAME_DESIGN.md` section 10.2 still owns the three-store split. Time-sensitive quest conditions remain deferred: Milestone 5A adds the calendar and events, but quest definitions do not yet read the date.

## Milestone 5A time, events, and regression

`TimelineState` schema version 2 adds a `date` object (`year`, `month`, `day`), an `events` map (stable event ID to the day it fired), and the calendar helpers `validate_date`, `total_days`, `date_from_days`, `advance_days`, and `date_text`. The calendar uses 12 months of 30 days, starts at Year 1, Month 1, Day 1, and rolls into the next month and year. Version-1 timelines migrate by adding the start date and an empty events map. An empty timeline record `{}` remains valid and loads as a fresh timeline.

`LegacyState` schema version 1 is the persistent-legacy domain. It stores `life_count`, `journal` entries (`text`, `life`, `date`), `previous_lives` (`life`, `ended_date`, `summary`, and an ending timeline snapshot), and `technique_comprehension` (stable technique ID to 0–100). Validation rejects unknown fields, inconsistent life counts, malformed journal or history entries, invalid timeline snapshots, and out-of-range comprehension. `LegacyState.empty()` starts at life one.

Authored events live in `data/events/<id>.json` with schema version 1: `id`, `title`, `message`, `trigger_date`, `requires_legacy_journal`, `forbids_legacy_journal`, optional `journal` (`id`, `text`), and optional `regression` (`target_date`, `summary`). `EventContent` loads and validates definitions in sorted file order; `EventRules` checks trigger dates, unfired state, and legacy journal conditions, selects the most specific due event, and resolves outcomes on copies before returning new states. `qinghe_catastrophe` fires on Year 1, Month 1, Day 8 and regresses to Year 1, Month 1, Day 1. `qinghe_catastrophe_averted` triggers on the same date in the next life, requires the first event's journal entry, records a changed outcome, and does not regress again. `tools/murim_dev.py` validates event fields and checks event and dialogue references to journal IDs.

`RegressionRules.regress` validates its inputs, compiles retained technique comprehension from the current character into legacy, appends the ending life and timeline snapshot to `previous_lives`, raises `life_count`, restores the authored origin body through `CharacterState.from_definition`, creates a fresh timeline at the target date, and reapplies only retained comprehension with mastery zero and execution locked. Body attributes, realm, Qi, HP, equipment, inventory, silver, training insight, quests, relationships, and fired events reset; once the cultivation foundation adds meridians, opened meridians will reset with the body too. Regression starts with the authored starting inventory.

`DialogueRules` adds the `legacy_journal` condition: an option or start entry is available only when persistent legacy knows the named journal entry. The game passes `legacy_state` into dialogue context, and Instructor Seo's `greeting_offer` gains a `warn_seo` option leading to the authored `qinghe_warning` node; it is hidden before regression and visible after the catastrophe journal exists.

The pause menu adds a `Meditate (1 day)` command (between Resume and Save) that closes the pause menu, advances the calendar by one day, resolves a due authored event, and updates the HUD. The HUD status line shows the map, calendar date, and life count, and the existing message and banner lanes show event text and titles. On regression the game clears session encounter state, rebuilds the village at the entry spawn, refreshes vitals, quest state, and player control, and keeps the new legacy and timeline in memory. Saving writes character, timeline, and legacy records together; loading restores all three and validates old character-only and version-1 slots through `SaveSlot` migrations. First-life quest, dialogue, battle, and training behavior is unchanged except for time, event resolution, and the knowledge-gated option.

## Cultivation, combat, and inventory contract (in progress)

The approved systems model is [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md). The first foundation slice is implemented:

- **Qi naming and migrations:** `CharacterState` v2 stores `current_qi` and combat stat `max_qi`; Straight Palm schema v2 uses `qi_cost` (3). Old character records and slot v1/v2 saves migrate; v1/v2 slots and character-only saves remain loadable.
- **Items and inventory rules:** `ItemContent` schema v2 covers the ten categories (`skill_book`, `cultivation_book`, `external_arts_book`, `elixir`, `potion`, `alchemy_material`, `building_material`, `clothing`, `consumable`, `quest_item`) with shared keys plus category-specific `effect`, `teaches`, `equipment_slot` or `quest_id`. Authored items are Healing Pill (potion, heal 12, battle and field), Straight Palm Manual (skill_book, teaches Straight Palm +25 comprehension) and Travel Ration (consumable, heal 5, field only). `InventoryRules` consumes an item only on success and returns an explaining message for failed use. Healing Pill uses the potion placeholder because the pill-icon gap is still open.
- **Status effects:** `StatusRules` and `StatusContent` load schema-v1 records (`schema_version`, `id`, `name`, `description`, `icon`, `target`, `duration`, `stacking: "refresh"`, `resist_tags`, `effects`). `guard`, `stagger` and `bleed` are authored and wired into the first encounter; `poison` stays staged without a source. `BattleState` applies, refreshes, ticks and expires statuses deterministically and logs apply, tick and expiry lines. Statuses are not saved and clear with the battle.
- **Battle UI and panel:** Both battle cards show status icon-and-turn badges. The pause menu's **Status** command opens `StatusInventoryPanel` with Status and Inventory tabs, grouped items, icons and quantities, description and supported Use/Read actions with disabled reasons. It uses the project theme and 32×32 item icons, supports keyboard/gamepad/mouse focus and Esc close, freezes exploration, hides the HUD and blocks world/menu input until closed.
- **Validation and tests:** `tools/murim_dev.py` validates item IDs/categories/icons/book targets, status schemas/icons and references, character starting inventory, enemy and technique status entries, and battle player/enemy/technique/item links including battle-usable items and Qi capacity. Python tests cover the new checks; GDScript tests cover rules, timing, battle effects, migrations, regression, panel flows and UI legibility.

The remaining cultivation foundation is still pending: learnable methods (`normal`, `demonic`, `origin_qi`) with one active method; one active external style for basic attacks; separate health technique costs; meridians, Qi capacity growth and opening; fusion recipes; meditation progress; gleaning; teaching effects; and legacy/migrations for method and style knowledge. Rules stay in reusable GDScript, apart from UI. The body (attributes, Qi capacity, opened meridians, realm, execution, mastery, inventory, silver) resets on regression, while retained comprehension and journal/history stay in persistent legacy.

## Project shape

```text
assets/       Original/generated project art
data/         Authored content
dev/          Canonical agent, skill, and harness sources
docs/         Implementation and contributor guidance
scenes/       Godot presentation and world scenes
scripts/      Gameplay rules and reusable systems
tests/        Deterministic unit and integration checks
tools/        Validation, harness synchronization, and test runner
```

Only add directories when a real feature needs them. Generated harness copies are not canonical; edit `dev/agent_sources/` and run the sync tool.

## Verification

`python tools/murim_dev.py check` is the project quality gate. It validates required project/content structure and JSON, checks GDScript whitespace/line length and parses the Godot project, verifies the generated asset set is byte-identical to its source, runs Python and Godot unit/integration tests, and checks that all published harness files match their canonical sources.

## Presentation layer

- `tools/art/` owns every image and sound effect: palette, canvas helpers, tiles, characters,
  props, portraits, UI, effects, backdrops, audio, and the manifest/drift checker. `check`
  regenerates into a temporary folder and compares bytes, so a hand-edited PNG fails the gate.
- `scripts/character/character_state.gd`, `scripts/progression/progression_rules.gd`, `scripts/inventory/`, `scripts/status/` and `data/{characters,techniques,items,status_effects,equipment,breakthroughs,battles,enemies}/*.json` hold the current progression, inventory, status and combat slice. The rest of the foundation contract is in `docs/CULTIVATION_AND_COMBAT.md`; planned systems must not be inferred from these files.
- `data/world/*.json` is the map contract. `MapContent` loads and validates it; `WorldBuilder`
  builds the 2D rules layer from it (continuous plates, y-sorted props, collision, lights,
  ambient tint, particles). That layer is the visible world: it draws the plates, props and
  actors, and it owns collision, interaction and saves.
- `scripts/presentation/battle_stage_2d.gd` holds the battle set: a painted backdrop, a ground
  plate and two `AnimatedSprite2D` combatants, with an offset-based shake. The 128×192 cast is
  built by `tools/art/characters_hd.py` and cropped by `ActorGraphics`; battle rows are 40
  columns built from the field side chibi baseline by `tools/art/battle.py`.
- `scripts/presentation/menu_navigation.gd` is the shared keyboard focus helper for dialogue,
  pause, training and battle commands. `data/world/inn.json` uses one `InnPlate` backdrop, a
  walk-in exit portal with a visible sign, and the authored `innkeeper` dialogue.
- `scripts/presentation/` holds stateless helpers (`actor_graphics`, `ui_theme`, `fx`), the
  actor animator, the camera rig, the ink transition, the quest banner, and the `Sfx` autoload.
- Scenes keep stable node names used by tests (`Window/Text`, `Window/Options/Option_<id>`,
  `Panel/Margin/Content/Return`). Presentation code reacts to rules events; it never owns them.
- Autoload `Sfx` plays generated WAVs and is silent in headless runs so test output stays clean.
- Import is required before tests in a fresh checkout: `godot --headless --path . --import`.
  The lint step of `check` performs this import.
