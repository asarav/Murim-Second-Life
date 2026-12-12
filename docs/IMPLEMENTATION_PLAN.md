# Implementation Plan

`GAME_DESIGN.md` is the design source of truth. This plan tracks verified implementation state and must not silently change its mechanics.

## Milestone 1 — Project foundation

**Status:** Complete.

1. Establish project settings, input, and a launchable main scene.
2. Build the smallest Qinghe village map and a second area (the inn).
3. Implement player movement/collision, one NPC interaction, and door transitions.
4. Add focused unit tests for deterministic rules and a scene-level check for the village-to-inn path.
5. Run `python tools/murim_dev.py check` and update docs to match the verified result. **Verified:** the full check passes, including deterministic interaction tests and the village/inn transition test.

**Exit check:** The player can explore the village and enter the inn. A successful parse or an existing scene/menu alone does not satisfy this check.

## Active milestone

### Milestone 2 — First JRPG battle

**Status:** Complete.

1. Add stable-ID data for one party member, one enemy, a technique, a healing item, and one encounter.
2. Implement deterministic speed ordering, attack, defend, technique energy spending, item use, victory, defeat, and rewards.
3. Trigger the encounter from Qinghe village and provide a basic battle interface.
4. Test combat rules independently and exercise the complete encounter through its rewards.
5. Run `python tools/murim_dev.py check`. **Verified:** GDScript parsing, content loading, focused combat tests, complete battle integration, and the full project check pass.

**Exit check:** A complete encounter works from initiation through rewards. Saving combat rewards remains Milestone 3 work.

Milestone 2's broad mechanics are specified in `GAME_DESIGN.md` section 3.2 and its roadmap. It contains no detailed combat formula, tie-breaking, or first encounter roster. The first-battle defaults above are recorded in `TECHNICAL_DESIGN.md`; they do not replace the broader game design.

### Milestone 3 — Martial progression

**Status:** Complete.

1. Define the current-character state contract. **Complete:** versioned character records cover attributes, realm, combat resources, technique knowledge/mastery/execution, equipment, inventory, and rewards.
2. Add the versioned save-slot envelope, domain separation, migrations, and invalid-save handling. **Complete:** schema-v1 JSON-compatible domains, a character-record migration, and validation are covered by tests.
3. Implement progression rules, teacher/manual access, practice, technique-use mastery, and insight-supported training. **Complete:** reusable rules distinguish comprehension, execution, and mastery; combat rewards now enter current-character state.
4. Add and test one Third-rate-to-Second-rate breakthrough. **Complete:** authored attributes, technique, and insight prerequisites gate the realm change.
5. Integrate the minimum equipment, inventory, and reward loop. **Complete:** the equipped Training Staff affects combat, Healing Pill use consumes character inventory, and battle rewards update current-character state.
6. Add the training/status and save/load interaction, then test the full learn/grow/unlock/persist loop. **Complete:** Instructor Seo's training panel, technique-use combat gate, manual save/load, reward/inventory persistence, and one breakthrough are covered by integration tests.
7. Run the project quality gate and update docs to match verified behavior. **Complete:** `python tools/murim_dev.py check` passes.

**Exit check:** The player can learn and practice Straight Palm with Instructor Seo, unlock its battle command, gain mastery and rewards in combat, complete the first realm breakthrough, and preserve character progress (including current resources) through save/load. **Verified** by Godot scene integration tests and the project quality gate.

Regression, calendar/time simulation, quests, and faction systems remain out of scope for this milestone. The detailed feature choices are recorded in the approved Milestone 3 session plan.

## Later milestones

4. **Dialogue and quests:** Branching dialogue, quest outcomes, NPC relationships, and persistence.
5. **Time and regression:** Calendar, authored events, separated state, historical knowledge, and new timeline initialization.
6. **First vertical slice:** Expand Qinghe content to include the first-life/second-life variation and core loop.
7–8. **Release and polish:** Broader professions, factions, regions, story, balance, art, and compatibility testing.

## Change discipline

Work on the first unblocked task in the active milestone. Keep each change playable or verifiably functional. Record technical/data-format changes in `TECHNICAL_DESIGN.md`, player/architecture-visible work in `CHANGELOG.md`, and update `docs/NEXT_HARNESS.md` when the next action or milestone changes.
