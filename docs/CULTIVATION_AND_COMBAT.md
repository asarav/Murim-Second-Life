# Cultivation, Combat, and Inventory Design

This document records the detailed systems model approved for Murim: Second Life.
`GAME_DESIGN.md` remains the design source of truth. The implementation order lives in
`docs/IMPLEMENTATION_PLAN.md`; the next task is in `docs/NEXT_HARNESS.md`.

## Core principles

- **Qi is the internal-energy resource.** Rules and UI use Qi: `current_qi` / `max_qi` in
  `CharacterState` v2 and `qi_cost` on techniques. Old `Energy` saves migrate explicitly. A
  skill cost can be Qi, health, or both; health costs and combined costs arrive in a later
  foundation slice.
- **Cultivation methods are not permanent classes.** Methods gate and favour skill families,
  but a character can learn other methods, styles, and techniques with the right teacher, book,
  or prerequisite. This matches `GAME_DESIGN.md` section 6.
- **One active cultivation method at a time.** Known methods are knowledge. The active method
  shapes current training and compatible skills. Changing the active method later costs time or
  materials.
- **Comprehension, execution, and mastery stay separate.** Comprehension is understanding.
  Execution is the current body's ability to perform the art. Mastery improves effectiveness
  through use and practice.
- **Knowledge survives regression; the body does not.** Journal entries, previous-life records,
  and retained technique comprehension belong to persistent legacy. Attributes, Qi capacity,
  meridians, realm, execution, mastery, equipment, inventory, and silver belong to the current
  life and reset.

## Current implementation status

Milestone 5A, the first cultivation/inventory slice and the slice-completion build implement
this model. The cultivation and inventory foundation is **complete and verified**: methods, styles, meridians, fusions, meditation cycles, health costs, active-style attacks, poison/antidote, battle items chooser, glean comprehension, shops, crafting, harvesting/regrowth, wilds encounters and the shared time-action/regression pipeline are wired. Historical note: the foundation is **not complete**:

- `CharacterState` v2 stores the seven attributes (`internal_energy` is the Qi capacity
  attribute), `current_qi`, combat stat `max_qi`, and per-technique comprehension, mastery and
  execution state. `SaveSlot` v3 migrates old character-only and v1/v2 slot saves, preserving
  inventory, technique progress, silver and insight.
- `straight_palm` uses schema v2 with `qi_cost` 3, `power`, `brush_name` and a two-turn `stagger`
  on the enemy. Studying, practice, mastery from battle use, the Third-rate-to-Second-rate
  breakthrough and the full regression reset work with it.
- One item schema (v2) covers all ten categories. Authored items are Healing Pill (potion, heal
  12, battle and field), Straight Palm Manual (skill_book, teaches Straight Palm +25
  comprehension) and Travel Ration (consumable, heal 5, field only). Successful Use/Read consumes
  the item; failed use leaves state unchanged and explains why. Starting inventory is Healing
  Pill x1, Straight Palm Manual x1, Travel Ration x2, and regression resets to that list while
  loaded old saves keep their stored items. Healing Pill uses the potion placeholder icon because
  the pill-icon gap is still open.
- Status-effect schema v1, loader and deterministic rules are live for `guard`, `stagger` and
  `bleed`; `poison` is staged until a technique or enemy applies it. Defend applies `guard`
  (halves the next hit), Straight Palm applies `stagger` (-2 outgoing damage for two turns), and
  an unguarded bandit hit applies `bleed` (1 damage at turn start for two turns). Statuses clear
  after battle and are not saved. Battle cards show icon-and-turn badges and the battle log
  writes apply, tick and expiry lines.
- The pause-menu **Status** button opens the Status/Inventory panel. **Status** shows name, realm,
  HP, Qi, seven attributes, silver, insight, equipped weapon, Straight Palm progress, calendar
  date and life count. **Inventory** groups owned items by category with 32×32 icon, name and
  quantity, and shows description, Use/Read action and disabled reasons. The panel uses the
  project theme and supports keyboard, gamepad and mouse focus plus Esc to close; it freezes
  exploration, hides the HUD and blocks world/menu input until closed.
- `LegacyState` v1 retains technique comprehension across regression; execution and mastery
  reset with the body. Earlier lives and journal entries are also preserved.
- Instructor actions pass time only when they succeed. `ProgressionRules.TRAINING_ACTION_TIME_DAYS`
  sets Study 1 day, Practice 1 day, Focused/Insight Practice 2 days and Breakthrough 2 days;
  `training_time_days(action_id)` reads the cost. `TrainingPanel` still resolves the rules; on
  success it emits `action_resolved(action_id, days, message)` and shows the date plus each
  button's day cost before clicking. Disabled buttons and failed attempts cost no time, emit
  nothing and play no transition.
- In `Game`, a successful instructor action locks the training row and plays a Stinger card
  with Seo's portrait, the action name and the days passed. At full cover it calls the existing
  `advance_time(days)`, so due events (including the Day 8 catastrophe) resolve through the
  normal event pipeline. A normal lesson returns to the refreshed training panel with new
  stats, the result message, the new date and focus kept on an enabled action. A regression
  closes the panel cleanly, reveals the rebuilt village, shows the event message and restores
  the HUD and player control.
- The pause-menu **Meditate (1 day)** command advances the calendar and resolves events. It
  does not yet grant method, insight or meridian progress.
- Still planned for later foundation slices: methods, active styles, health or combined
  technique costs, meridians, meditation Qi progress, fusion, gleaning, teaching effects,
  additional status sources, and method/style knowledge retention.

## Cultivation methods

Each method is authored content under a future `data/cultivation_methods/` folder with a stable
ID and schema version. The three initial families are:

| Family ID | Identity | Typical skill costs and risks |
| --- | --- | --- |
| `normal` | Orthodox and ordinary internal cultivation | Qi |
| `demonic` | Forbidden or aggressive methods that trade safety for power | Qi, and optionally health or risk |
| `origin_qi` | Rare origin-qi arts that refine body and Qi together | Both health and Qi |

A method record defines:

- `id`, `name`, `description`, and `family` (`normal`, `demonic`, `origin_qi`).
- `tags` and `technique_tags`: which technique families are native or compatible.
- `training_actions`: authored meditation and other training actions, including time cost and
  their chance or rule for insight and Qi progress. Training is meditation plus authored
  teachers, manuals and elixirs.
- `meridian_ids` / `meridian_order`: how this method approaches meridian opening.
- `realm_ids` and breakthrough modifiers or requirements tied to the method.
- `learn_sources`: teacher dialogue nodes, manuals, or event rewards.
- `active_change_cost`: time, insight, or materials needed to change the active method later.

The character stores known method IDs, the active method ID, and method progress. Starting
content uses one normal method. Learning a method does not erase another method.

Meditation is the first concrete training action. It advances a calendar day and can later add
cultivation progress, insight, or meridian progress according to the active method. In
Milestone 5A, the pause menu's "Meditate (1 day)" button only advances time and resolves due
events; it is the UI hook for this system.

## Techniques and skills

The current technique record is schema v2 (`id`, `name`, `description`, `brush_name`, `qi_cost`,
`power`, and `status_effects` entries with `status_id`, `target` and `duration`). Later
foundation slices extend it with:

- `method_tags`, `discipline`, `weapon_requirements`, and `lineage_tags`.
- `hp_cost`: a non-negative integer alongside `qi_cost`. Origin-qi skills can set both or use
  health; demonic skills can use health or risk fields; normal skills normally use Qi only.
- `accuracy` and `speed`: turn-order or hit modifiers, with simple defaults until combat needs
  more granularity.
- `status_effects`: authored on-hit, self, or turn effects with target, chance, duration, and
  stacks or magnitude.
- `mastery_scaling`: how power, cost, accuracy, or status chance grows with mastery.
- `fusion_tags` and `fusion_role`: which recipes can consume this technique.
- `learn_sources`: teacher, item/book, event, or glean rules.
- `can_glean`: whether the technique can be gleaned from an enemy.
- `comprehension_survives_regression`: defaults to true; false only for explicitly temporary
  or forbidden techniques that the design says are lost.

More Qi capacity allows more Qi-costing skills in one battle. Using an unlocked technique in
battle builds mastery and improves its effectiveness through `ProgressionRules`. Straight Palm
already uses the schema-v2 Qi cost and status field; its learned behavior stays compatible.

## Styles (external arts)

Basic attacks use one active style. Styles are learned from people or external-arts books. A
style record defines:

- `id`, `name`, `description`, `discipline`, and optional weapon or attribute requirements.
- `power`, `accuracy`, and `speed` modifiers for the basic attack.
- `on_hit_status` or other effects.
- `mastery_scaling` and mastery gain rules.
- `learn_sources` (teachers, external-arts books, events).

Style mastery improves the basic attack. A character may learn several styles but has one active
style for basic attacks. Styles reset to unlearned execution and zero mastery on regression;
retained style knowledge follows the same legacy principle as techniques when that system is
added.

## Learning, books, and fusion

- **Teachers** teach through dialogue effects. Add a teaching effect only when the content
  needs it, and validate the referenced technique, style, or method ID.
- **Books and scrolls** are inventory items in categories `skill_book`, `cultivation_book`, and
  `external_arts_book`. Reading or using a book adds comprehension or knowledge for its target
  and consumes the book. A failed use must not consume it.
- **Battle gleaning.** A character with enough relevant expertise can gain partial comprehension
  of an enemy technique seen in battle. Gleaning is attempted at most once per encounter per
  technique and respects `can_glean` and authored expertise thresholds.
- **Fusion.** Authored recipes combine two compatible techniques into a stronger, variant, or
  new technique. Recipes can change Qi/health costs, accuracy, speed, status effects, or limits.
  Parent techniques are not destroyed by default. Destroying a parent, if a recipe allows it,
  must be explicit in the recipe data. Fusion never ignores prerequisite knowledge.

## Meridians

Meridians are authored records with stable IDs, an order, prerequisites such as realm,
attributes, or earlier opened meridians, authored opening costs (time, insight, materials, or
elixir items), and an authored max-Qi bonus. Opening a meridian pays the requirements, raises Qi
capacity by its bonus, and gates realm breakthroughs. The character stores opened meridian IDs
and any in-progress opening state. Meditation, time, insight, teachers, manuals, and elixirs
are opening methods. Opened meridians and Qi capacity belong to the body and do not survive
regression.

## Status effects

The first authored set is `guard` (50% incoming damage until the next hit; `ends_on_hit`),
`stagger` (-2 outgoing damage for two turns) and `bleed` (1 turn-start damage for two turns).
`poison` has a staged placeholder icon only and stays unauthored until a technique or enemy
applies it. Each effect record in `data/status_effects/<id>.json` uses schema v1 with target,
duration, stacking rule (`refresh` keeps the higher remaining duration), resistance tags and
effects drawn from `incoming_damage_percent`, `outgoing_damage`, `turn_damage` and
`ends_on_hit`. Turn damage ticks at the start of the afflicted actor's turn; remaining turns
decrement at the end of that actor's turn, except `ends_on_hit` statuses which wait for a hit.
Statuses clear after battle and are not saved. Both battle cards show an icon badge and
remaining turns, and the battle log writes apply, tick and expiry lines.

Curated CC0 placeholder icons for the item categories and status effects live under
`assets/icons/` with source, licence and visual-fit notes in
[`THIRD_PARTY_ASSETS.md`](THIRD_PARTY_ASSETS.md). The item icons and `guard`, `stagger` and
`bleed` badges are wired into the Status/Inventory panel and battle cards; replace the louder
placeholders before release. Healing Pill uses the potion placeholder while the pill-icon gap
remains open, and the `poison` icon is staged for when that effect gets a source.

## Inventory

One item schema (v2) covers all inventory categories:

`skill_book`, `cultivation_book`, `external_arts_book`, `elixir`, `potion`, `alchemy_material`,
`building_material`, `clothing`, `consumable`, `quest_item`.

Each item has a stable ID, name, description, category, stackable flag, icon path under
`assets/icons/`, and category-specific fields (`teaches`, `effect`, `equipment_slot`, or
`quest_id`). Inventory is a map from item ID to positive quantity in saves. `InventoryRules`
validates availability and consumes an item only when the action succeeds; failed use at full
HP, at maximum comprehension, or with a missing/unsupported item changes nothing and returns the
reason. The Status/Inventory panel lists owned items by category with icon, name and quantity,
shows description and supported Use/Read actions, and displays the reason when an action is
disabled. Adding, removing, using and reading are live; equipping and crafting/trading/building
remain out of scope until their milestones need them.

## Regression and legacy split

`GAME_DESIGN.md` section 10 owns the rule split. Milestone 5A implements the first slice:

- `LegacyState` schema version 1 stores `life_count`, `journal` entries, `previous_lives`
  (including each ending timeline snapshot), and `technique_comprehension`.
- `RegressionRules` records the ending life, raises the life count, creates a fresh timeline at
  the target date, restores the authored origin body, and reapplies only retained technique
  comprehension. Execution stays locked and mastery stays zero.
- Later cultivation migrations add retained style and method knowledge with explicit legacy
  schema migrations rather than changing the meaning of version 1 records.

## Data validation and testing

All new content folders need stable-ID JSON records, loaders, rule validation, and Python
cross-reference checks in `tools/murim_dev.py`. Validation checks method/style/meridian IDs,
item categories, status references, fusion parent and result techniques, and every learn
source through the same cross-reference pass. Focused tests cover deterministic rules
separately from scene integration, and save/load tests cover every migration. Run
`python tools/murim_dev.py check` before reporting a feature complete.

## Delivery order

1. **Milestone 5A (complete):** cleanup, design docs, calendar/time, timelines schema v2,
   legacy state, events, regression, pause-menu meditation, HUD date/life, Seo's knowledge-gated
   dialogue option, tests, and save migrations.
2. **Cultivation and inventory foundation (in progress):**
   - First slice complete: Qi naming and `CharacterState` v2 / `SaveSlot` v3 migrations with
     old records loadable; unified item schema (ten categories), Healing Pill, Straight Palm
     Manual, Travel Ration and starting inventory; success-only item rules; status-effect
     schema and rules for `guard`, `stagger` and `bleed` wired into battle with badges and log
     lines; and the pause-menu Status/Inventory panel with legibility checks.
   - Remaining: data schemas, loaders, validators and migrations for methods, styles, meridians
     and fusion recipes; meditation/training progress, meridian opening and Qi growth; teacher,
     book and gleaning learning effects; health technique costs, active-style basic attacks,
     extra status sources (including `poison`) and style/method legacy retention.
   - The foundation must not be marked complete until those slices are implemented and verified.
3. **Milestone 6:** Qinghe vertical-slice content using these systems, including sect/school,
   more enemies, techniques, quests, a companion, and first-life/second-life variation.
