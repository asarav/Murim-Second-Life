# Development Guardrails

## For every change

1. Read the applicable design and technical guidance and inspect existing code before editing.
2. Keep the change within the active milestone and preserve existing behavior.
3. Add or update focused unit tests for changed deterministic behavior. Add scene/integration coverage when a feature depends on scene wiring or input.
4. Run `python tools/murim_dev.py check`. Fix failures before claiming completion or publishing a change. If a required tool is unavailable, state that explicitly and do not claim its checks passed.
5. Update technical documentation when architecture or data formats change; keep the README and handoff aligned with verified behavior.

## Quality gate

The single `check` command must run:

- project/content validation;
- GDScript parsing/linting using the project's Godot runtime;
- deterministic unit tests and scene-level integration tests;
- Python unit tests for developer tooling; and
- harness synchronization in check-only mode, which fails on missing or stale generated copies.

Keep focused subcommands available for diagnosis. Checks must be deterministic and must not rewrite source files in check mode.

## Scope and safety

- Do not skip a red milestone exit check to start later gameplay.
- Do not add empty subsystems or dependencies without a current use.
- Do not hand-edit generated harness copies or generated assets.
- Do not claim a feature is complete because a class, menu, or scene exists; verify the behavior and persistence required by the feature.
- Use only original or appropriately licensed assets.
