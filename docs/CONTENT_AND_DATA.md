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

The verified slice contains Qinghe village and inn interactions, the Young Disciple and roadside bandit, Straight Palm, Healing Pill, Training Staff, the roadside encounter/rewards, the Third-rate-to-Second-rate breakthrough, and the "Clear the Road" quest with Seo and bandit dialogue. Authored records live under `data/` and use stable IDs; save records live in the separate `SaveSlot` envelope.

Add content only when the active feature consumes it. The market, additional martial arts/equipment, further quests, calendar events, and timeline variation remain out of scope until their milestones. `current_timeline` now stores quest states and NPC relationships; persistent legacy, settings, and metadata stay explicit but empty.

## World and art records

`data/world/village.json` and `data/world/inn.json` are the first map contract. A map stores
size, legend, tile rows, collision, props, lights, spawns, NPCs, portals, and ambient tint.
`MapContent` validates it, `WorldBuilder` builds the 2D rules layer from it, and `Hd2dStage`
draws the visible 3D scene from the same record. `validate` cross-checks dialogue, quest,
battle, spawn, prop, and portal references before the game runs.

Generated art is not content data. It lives under `assets/` with a manifest that records its
generator, size, frame count, palette version, and licence. `python tools/murim_dev.py assets`
rebuilds it; `assets --check` fails on drift. Never edit a generated PNG by hand; change
`tools/art` and regenerate.
