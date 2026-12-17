# Harnesses and Agents

## Source of truth

Keep project-wide instructions, specialist agent definitions, and skills under `dev/agent_sources/`. Do not hand-edit published copies. Run:

```text
python tools/murim_dev.py sync
python tools/murim_dev.py sync --check
```

The generator should be deterministic. `sync --check` must fail when an output is missing or differs from its source; it must never repair files while checking.

## Supported harnesses

Publish project instructions and reusable agent/skill definitions for GitHub Copilot, OpenCode, Cursor, Freebuff, Kilo Code, and Cline Code. Outputs include root `AGENTS.md`, `.github/`, `.opencode/`, `.cursor/`, `.freebuff/`, `.kilocode/`, and `.clinerules/` project files. Use each harness's project-level conventions where they are known, keep plain Markdown fallbacks, and do not rely on private global configuration.

All copies must carry the same essential rules: honor `GAME_DESIGN.md`, work in milestone order, keep game rules out of presentation scripts, add focused tests, run the project check, and report actual validation results. Harness-specific metadata may differ, but behavioral instructions must not drift.

## Agent workflow

Agents must inspect the repository and current milestone before editing; make a small, testable change; add/update tests for behavior changes; run relevant tests and the full project check; and report files changed and real check results. Agents must not invent locked design decisions or mark work done based only on static scaffolding.

For sprite, animation, or battle-art work, use the `sprite-art-reviewer` agent and the `sprite-art-continuity` skill. They require generator-side facing declarations, a regenerated contact-sheet and running-view review, and `tests/test_facing.py` before the work is complete.

## Adding an agent or skill

Add a narrowly scoped source file with explicit responsibilities, inputs, and completion checks. Avoid duplicating project-wide instructions in specialist prompts. Regenerate all supported copies, run the check-only drift test, and review the generated diff before completion.
