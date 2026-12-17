# Content and Data

Keep authored content small, stable, and easy to validate. Do not introduce data files for hypothetical future systems.

## Rules

- Give persistent references stable, descriptive IDs. Do not use display names as save keys.
- Keep content definitions separate from calculations and scene presentation.
- Prefer Godot Resources for structured content that benefits from editor authoring; use JSON for simple external tables and versioned save data. Do not mix formats for the same purpose without a concrete reason.
- Validate required fields, unique IDs, references, and supported schema versions before runtime use.
- Fail with a useful message when authored data is invalid; do not silently substitute success-shaped defaults.
- Keep source and generated outputs distinct. Generated content must have a reproducible source and a check-only drift test.

## Current content scope

The verified slice contains Qinghe village and inn interactions, the Young Disciple and roadside bandit, Straight Palm, Healing Pill, Straight Palm Manual, Travel Ration, Training Staff, the guard/stagger/bleed status effects, the roadside encounter/rewards, the Third-rate-to-Second-rate breakthrough, the "Clear the Road" quest with Seo and bandit dialogue, and the authored Qinghe day-8 events. Authored records live under `data/` and use stable IDs; save records live in the separate `SaveSlot` schema-v3 envelope containing `CharacterState` v2, `TimelineState` v2 and `LegacyState` v1 records.

Add content only when the active feature consumes it. The market, additional martial arts/equipment, further quests, crafting, and broader timeline variation remain out of scope until their milestones. `current_timeline` (schema v2) stores the calendar date, quests, NPC relationships, and fired events. `persistent_legacy` (schema v1) stores the life count, journal, previous-life/timeline history, and retained technique comprehension; settings and metadata stay separate objects.

## Events, calendar, and legacy records

Authored time events live in `data/events/<id>.json` with schema version 1. Each event has a stable `id` matching its file name, `title`, `message`, calendar `trigger_date` (`year`, `month`, `day` in a 12×30 calendar), `requires_legacy_journal`, `forbids_legacy_journal`, optional `journal` (`id`, `text`), and optional `regression` (`target_date`, `summary`). Journal IDs are stable keys in persistent legacy. Event triggers and journal conditions are exclusive: a due event with more required journal entries wins selection; a fired event is recorded by ID in the timeline and does not fire again in that life. Event validation in `tools/murim_dev.py` checks event fields, calendar dates, and every referenced journal ID.

`LegacyState` schema v1 holds `life_count`, `journal` entries (`text`, `life`, `date`), `previous_lives` (`life`, `ended_date`, `summary`, ending `timeline` snapshot), and `technique_comprehension` (technique ID to 0–100). `RegressionRules` copies the ending life into `previous_lives`, raises `life_count`, restores the authored origin body, creates a fresh `TimelineState` at the target date, and reapplies retained comprehension only. Execution stays locked and mastery resets.

Dialogue nodes and start entries accept the `legacy_journal` condition. The value must be a journal ID defined by an authored event; `validate` reports unknown references. `instructor_seo` uses this condition for its post-regression `warn_seo` option and `qinghe_warning` node.

## Cultivation, combat, and inventory records

The approved systems model is in [`docs/CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md). The first cultivation/inventory slice uses explicit schema versions:

- `data/characters/young_disciple.json` stores the seven attributes (`internal_energy` is the Qi capacity attribute), `max_qi`, starting equipment and `starting_inventory` (Healing Pill x1, Straight Palm Manual x1, Travel Ration x2), and authored combat stats. `data/techniques/straight_palm.json` uses schema v2 with `id`, `name`, `description`, `qi_cost` (3), `power`, `brush_name` and `status_effects` (`stagger` on the enemy for two turns). `data/enemies/qinghe_roadside_bandit.json` adds `attack_status_effects` (`bleed` on the player for two turns when unguarded). `data/breakthroughs/third_to_second_rate.json` stores the breakthrough requirements.
- Items live in `data/items/<id>.json` with schema v2: common keys `id`, `name`, `description`, `category`, `stackable` and `icon` (path under `assets/icons/`), plus one category-specific field where needed (`effect` for `potion`/`consumable`/`elixir`, `teaches` for book categories, `equipment_slot` for `clothing`, `quest_id` for `quest_item`). The ten categories are `skill_book`, `cultivation_book`, `external_arts_book`, `elixir`, `potion`, `alchemy_material`, `building_material`, `clothing`, `consumable` and `quest_item`. Authored items are Healing Pill (potion, heal 12, battle + field), Straight Palm Manual (skill_book, teaches `straight_palm` +25 comprehension) and Travel Ration (consumable, heal 5, field only). Healing Pill uses the potion icon placeholder until a custom pill icon is drawn.
- Status effects live in `data/status_effects/<id>.json` with schema v1: `id`, `name`, `description`, `icon`, `target` (`self` or `enemy`), `duration`, `stacking: "refresh"`, `resist_tags`, and `effects` from `incoming_damage_percent`, `outgoing_damage`, `turn_damage` and `ends_on_hit`. Authored effects are `guard`, `stagger` and `bleed`; `poison` has a staged placeholder icon only and no source yet. Technique and enemy entries use exact keys `status_id`, `target` and `duration`.
- `CharacterState` schema v2 stores per-technique comprehension, mastery and execution, `current_qi`, combat stat `max_qi`, and inventory as item ID to positive quantity. Old character records and slot v1/v2 saves migrate explicitly: `max_energy`/`current_energy` map to `max_qi`/`current_qi` and stored inventory, technique progress, silver and insight are preserved. `LegacyState` schema v1 stores retained technique comprehension; `RegressionRules` keeps that knowledge and resets body state, resources, realm, execution, mastery and inventory to the authored starting list.
- `tools/murim_dev.py` validates item categories, IDs, icon files and book targets, status schemas/icons and references on techniques and enemies, character starting inventory, and battle player/enemy/technique/item links including battle usability and Qi capacity.
- Planned stable-ID records not yet created: `data/cultivation_methods/` (families `normal`, `demonic`, `origin_qi`), `data/styles/`, `data/meridians/` and `data/fusion_recipes/`. Add a folder and schema only when its feature consumes it, and validate every cross-reference in `tools/murim_dev.py`.

## World and art records

`data/world/village.json` and `data/world/inn.json` are the first map contract. A map stores
size, legend, tile rows, collision, props, lights, spawns, NPCs, enemies, portals, and ambient
tint. `MapContent` validates it, `WorldBuilder` builds the drawn ground, scenery and solid prop
bases from it, and `WorldMap` spawns its interactables and roaming enemies. `validate`
cross-checks dialogue, quest, battle, event, spawn, prop, portal and enemy references before the
game runs.

A portal may set `"walk_in": true` with an `"area": [w, h]` box: walking into it opens the
door and pressing E still works. An `enemies` entry (`id`, `sprite`, `x`, `y`, `aggro`,
`speed`, `post_radius`, `contact`, `encounter`, `dialogue`) adds a visible enemy that wanders
around its post, chases the player and starts the encounter on contact or on E.

Generated art is not content data. It lives under `assets/` with a manifest that records its
generator, size, frame count, palette version, and licence. `python tools/murim_dev.py assets`
rebuilds it; `assets --check` fails on drift. Never edit a generated PNG by hand; change
`tools/art` and regenerate. Environment records: `scenery/ground.png` (one 256×256 drawn grass
tile), `scenery/grass.png` and `scenery/tree.png` (sway strips), `scenery/water.png` (four
drawn pond ripple keyframes), `scenery/wind.png` (twelve drawn gust keyframes cut from
`scenery_wind.png`) and `backdrops/clouds.png` (four drawn cloud keyframes), each cut by
`strips.slice_cells()` (clouds after `refs.key_flat_background()`) with its AI reference
provenance and `pipeline` field. The runtime ground plates `backdrops/village_ground.png` and
`backdrops/battle_ground.png` copy pixels from drawn terrain tiles
(`scenery_ground.png` via `strips.slice_cells()`, `scenery_dirt.png`, `scenery_yard.png`,
`scenery_stone.png` via `refs.tile()`) and record every tile reference in their manifest
provenance references.
