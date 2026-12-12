# Content and Data

Keep authored content small, stable, and easy to validate. Do not introduce data files for hypothetical future systems.

## Rules

- Give persistent references stable, descriptive IDs. Do not use display names as save keys.
- Keep content definitions separate from calculations and scene presentation.
- Prefer Godot Resources for structured content that benefits from editor authoring; use JSON for simple external tables and versioned save data. Do not mix formats for the same purpose without a concrete reason.
- Validate required fields, unique IDs, references, and supported schema versions before runtime use.
- Fail with a useful message when authored data is invalid; do not silently substitute success-shaped defaults.
- Keep source and generated outputs distinct. Generated content must have a reproducible source and a check-only drift test.

## Initial content scope

Milestone 1 only needs the Qinghe village, an inn interior, one local instructor, and enough interaction text to exercise movement and transitions. Add the market, school, forest, quests, combatants, and timeline variation only in their planned milestones.
