# Technical Design

This document records implementation choices. [`GAME_DESIGN.md`](GAME_DESIGN.md) remains authoritative for game identity and mechanics. A design-level change requires the human's approval before implementation.

## Current baseline

Milestones 1–3 are implemented and verified. Do not infer later features from the design roadmap; Milestone 4 has not started.

## Locked decisions

- Use Godot 4 and GDScript. Keep the camera and exploration top-down, never isometric.
- Keep rules and persistence logic in reusable scripts, apart from scene/UI presentation.
- Give authored content stable IDs. Keep early content small and data-driven only where it improves reuse or validation.
- Keep persistent legacy, current timeline, and current character as separate save stores. Version saves and add explicit migrations; regression creates a new timeline rather than undoing mutations.
- Test deterministic rules without rendering or opening a game scene. Use scene-level checks for integration behavior.
- Prefer simple scenes and explicit ownership over global mutable state or speculative abstractions.

## First battle implementation choices

`GAME_DESIGN.md` specifies turn-based combat, speed-influenced turn order, attack/defend/technique/item commands, internal-energy costs, and victory/defeat. It does not prescribe a damage equation or first-encounter party size. These implementation choices support the first encounter without narrowing the later design:

- The first encounter is one protagonist against one roadside bandit. Encounter and combatant records use stable IDs in JSON; rules and effects remain in GDScript.
- Each round orders actors by descending speed; the protagonist acts first on a tie. The enemy uses a basic automatic attack when its turn arrives. The first encounter needs no target selection.
- Basic damage is `max(1, attacker.attack + technique_power - target.defense)`. Defend halves the next incoming hit (rounding down, minimum one).
- The one authored martial technique adds its power to the damage formula and consumes its energy cost. A healing item restores its authored amount and is limited by the character's inventory quantity.
- The encounter awards authored silver and training insight on victory only. Milestone 3 applies these rewards to current-character state; defeat awards neither.
- Defeat has no persistent penalty in this first encounter. The player can retry; victory disables the encounter for the current session.

## Milestone 3 character-state contract

`CharacterState` is the current-character domain model. Its version-1 JSON-compatible record stores the protagonist's stable ID and realm ID, the seven core attributes, combat stats used by the current battle, current HP and energy, per-technique comprehension/mastery/execution state, equipment, inventory, silver, and training insight. The authored Young Disciple starts in the Third-rate realm with all seven attributes defined in its content record.

The initial equipment contract has one weapon slot; an empty ID means unequipped. Inventory uses stable item IDs and positive quantities. `training_insight` is a spendable reward and is intentionally distinct from the `martial_insight` core attribute. Validation rejects unsupported record versions or fields, invalid attribute/stat sets, out-of-range resources, and malformed technique, equipment, inventory, or reward values.

Combat stat values remain the authored values already consumed by the first battle; attribute-to-derived-stat formulas are not introduced until progression rules need them. `CharacterState` handles record validation and conversion; file I/O, progression, and battle integration live in their own scripts.

## Versioned save-slot envelope

`SaveSlot` schema version 1 serializes five independent domains: `current_character`, `current_timeline`, `persistent_legacy`, `settings`, and `metadata`. The current-character domain is validated by `CharacterState`; the other domains must remain separate JSON objects until their owning gameplay systems are implemented.

The envelope explicitly migrates a standalone version-1 character record into the version-1 slot shape, preserving the character and initializing the other domains as empty objects. Unsupported slot versions, malformed domains, and invalid character records are rejected with an actionable error. `SaveSlotStorage` reads and writes one manual slot at `user://murim_save_slot_1.json`; the HUD Save and Load buttons invoke it. There is no automatic load or multi-slot selection.

## Milestone 3 progression rules

`ProgressionRules` keeps progression outside UI code and does not award conventional character levels. Studying adds 25 comprehension (capped at 100); deliberate practice requires at least 25 comprehension and unlocks execution. Optional focused practice spends 1 training insight for 5 mastery, while each recorded battle use adds 10 mastery (both capped at 100). A technique must be known and execution-unlocked before battle use can increase its mastery.

The roadside battle now awards silver and training insight directly into current-character state on victory; defeat awards neither. The battle records technique-use counts, and completed combat applies mastery to eligible techniques. Victory stores remaining HP and energy; defeat restores both to their authored maxima so retry carries no penalty. Progression and rewards remain in memory until the player saves. Instructor Seo opens a training/status panel for Straight Palm study, deliberate practice, insight-funded mastery, and the authored breakthrough. Battle technique commands are unavailable until execution is unlocked.

The first authored breakthrough is `third_to_second_rate`: the character must meet the authored Internal Energy and Martial Insight minimums, study Straight Palm, unlock its execution, reach 20 mastery, and spend 5 training insight. A successful attempt changes the realm to Second-rate and consumes the insight; failed attempts leave character state unchanged. The rule, data, and player-facing interaction are covered by deterministic and scene integration tests.

The minimum equipment/inventory loop equips the authored Training Staff in the weapon slot (+1 attack) and gives the Young Disciple one Healing Pill. Battle preparation applies the equipped weapon to the character's combat stats and takes item quantity from character inventory; item use is returned by combat and consumed from that inventory. Encounter content no longer grants a separate per-battle item quantity. Save/load round-trips current-character state and preserves the other named slot domains; the save/load buttons are covered by scene integration tests. Timeline, legacy, settings, and metadata domains are explicitly separated but remain empty until their systems are implemented.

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

`python tools/murim_dev.py check` is the project quality gate. It validates required project/content structure and JSON, checks GDScript whitespace/line length and parses the Godot project, runs Python and Godot unit/integration tests, and checks that all published harness files match their canonical sources.
