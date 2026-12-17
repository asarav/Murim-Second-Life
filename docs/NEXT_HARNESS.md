# Next Harness

## Next task

The cultivation and inventory foundation is complete and verified. Milestone 6 content expansion is the next planning step; do not start it without an approved plan.

Read [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md) and
[`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md) first. The Milestone 5A time-and-regression
slice and the first cultivation/inventory slice are complete and verified, but the foundation as a
whole is not complete. The current save format is `CharacterState` v2, `SaveSlot` v3,
`TimelineState` v2 and `LegacyState` v1; keep loading character-only, schema-v1 and schema-v2
slot records, and old `Energy` character records.

The completed foundation now also wires methods (`normal`, `demonic`, `origin_qi`), styles, meridian chain, fusions, meditation progress with insight and Qi growth, health costs, active-style attacks, poison/antidote, battle items chooser, glean comprehension, shops, crafting stations, harvesting with respawn, wilds map travel, tall-grass encounters, and the shared time-action/regression pipeline. That first slice already provides:

- Qi naming in `CharacterState` v2 (`current_qi`, combat stat `max_qi`, Straight Palm `qi_cost`)
  with save-slot v3 migrations and Qi labels across HUD, battle, training and status UI.
- One item schema (schema v2) covering ten categories with `Healing Pill`, `Straight Palm Manual`
  and `Travel Ration`, success-only consumption rules, and the starting inventory.
- Status-effect schema v1 with `guard`, `stagger` and `bleed` wired into the first battle,
  battle log lines and status badges; `poison` stays staged.
- The pause-menu Status/Inventory panel with status summary, grouped inventory, Use/Read actions,
  disabled-reason text, keyboard/gamepad/mouse focus and Esc close.
- Python cross-reference validation plus GDScript unit, scene and migration tests.

Validation and tests cover shops, recipes, methods, styles, meridians, fusions, equipment,
characters, harvest nodes, stations, encounter zones, water areas and point-of-interest
reachability, plus unit/integration tests for the full slice. Leave Milestone 6 unstarted until
a new plan is approved.
