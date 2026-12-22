---
name: godot-architecture
description: Make or review a structural decision in University Pixel Life — adding a system, choosing a GoF pattern, adding an autoload, moving responsibilities between scenes/scripts, or changing how systems communicate. Use before any change that adds a new script type, signal contract, Resource type, autoload or scene-composition change. Not for routine bug fixes inside one script.
---

# Godot architecture decisions

## Purpose
Keep the codebase small, modular and verifiable. Add structure only when a concrete
problem in this repository needs it, and record every structural decision.

## Trigger conditions
- A new system, Resource type, autoload, composition root or cross-system signal.
- Someone proposes a design pattern, framework, plugin or base class.
- A change crosses the data / simulation / world / UI boundaries.
- A script would grow past about 200 lines, or a node starts finding siblings via tree lookups.

## Required context (read first)
`AGENTS.md`; `docs/ARCHITECTURE.md` (current); `docs/DESIGN_RATIONALE.md` (rationale,
dependency rules, deferred patterns); `docs/PATTERN_DECISIONS.md`; `docs/PROJECT_STATUS.md`; and every file
you will touch.

## Inputs
The problem statement, the affected systems, and the requirement source (GDD, a feature spec, the roadmap in PROJECT_STATUS, or an issue).

## Workflow
1. **State the problem** in one or two sentences, with file:line evidence. If you cannot
   point to code or a requirement, stop: the change is speculative.
2. **Check the engine first.** Signals (Observer), the node tree (Composite), input
   propagation (Chain of Responsibility), `PackedScene`/`Resource.duplicate` (Prototype),
   shared Resources (Flyweight) and autoloads (Singleton) are built in. Do not re-implement them.
3. **Check existing decisions.** If a `Deferred` entry covers the case, confirm that its
   trigger has actually occurred.
4. **Apply the adoption rules** (`AGENTS.md`, "Pattern selection rules"). Choose the
   simplest option that is still correct over the project lifetime, and write down the
   alternative you rejected.
5. **Respect the dependency rules** (`docs/DESIGN_RATIONALE.md`): data → nothing;
   simulation → data; world/UI → simulation via signals or injection; only the composition
   root knows everything; no new autoload without an accepted decision (PD-018 replaced PD-009).
6. **Record the decision**: add a new `PD-xxx` row (the next free number) with status `Proposed`, pattern,
   trigger/scope and rationale. Supersede old rows; never edit them.
7. Implement only after the owner marks the row `Accepted`.

## Verification
- Every new contract (signal, public method, Resource field) has a test, or a named reason why it cannot.
- The import passes. The checks for the change's scope (`AGENTS.md`, "Testing requirements") pass, run and reported.
- `git diff` contains no generated scenes, `.import` churn or unrelated files.

## Deliverables
- A decision row in `docs/PATTERN_DECISIONS.md`.
- An updated `docs/ARCHITECTURE.md` (what exists) and, if the rationale changed, `docs/DESIGN_RATIONALE.md`.
- A short report: problem, options considered, decision, files, risks.
