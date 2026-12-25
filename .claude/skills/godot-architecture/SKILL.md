---
name: godot-architecture
description: Make or review a structural decision in University Pixel Life (UITers Simulator) - a new system, autoload, composition root, cross-system contract, plugin or design pattern, or a change to an Accepted decision (PD-xxx). Use before writing that code. Not for features or fixes that fit the existing structure.
---

# Architecture decisions

Read: `docs/DESIGN_RATIONALE.md`; the section of `docs/ARCHITECTURE.md` for the area; and the matching rows of
`docs/PATTERN_DECISIONS.md` (grep the topic or the PD number, do not read the file whole).

1. **State the problem** in one or two sentences with `file:line` evidence or a requirement. If there is none, stop: the
   change is speculative.
2. **Check the engine first.** Signals, the node tree, input propagation, `PackedScene`, shared `Resource`s and
   `Resource.duplicate()` already cover Observer, Composite, Chain of Responsibility, Prototype and Flyweight.
3. **Check existing decisions.** `Accepted` is binding: if the task conflicts with one, stop and tell the owner. For a
   `Deferred` one, confirm that its trigger has occurred.
4. **Choose the simplest option** that meets the "Pattern rule" in `AGENTS.md` and the dependency rules in
   `DESIGN_RATIONALE.md`. Write down the alternative you rejected.
5. **Record it** as a new `Proposed` row: pattern, trigger or scope, rationale. Take the next free number after
   `git fetch`, looking at `origin/main` and the open pull requests, and check again before merging: parallel branches
   have claimed the same number several times. Changing a decision needs a new row that supersedes or amends the old one;
   correcting the as-built details of a row in place is fine.
6. **Implement only after the owner accepts it.** Then update `ARCHITECTURE.md`, and `DESIGN_RATIONALE.md` if the
   reasoning changed.

Feature logic never goes into `GameShell`, `GameplayRoot` or `NetServer`: add a `*_wiring.gd` helper or a `server_*.gd`
helper.
