# Pattern and architecture decisions

This log records architecture decisions in short ADR form. Analysis is in
[DESIGN_PATTERNS.md](DESIGN_PATTERNS.md) and design in
[ARCHITECTURE_PROPOSAL.md](ARCHITECTURE_PROPOSAL.md).

**Statuses:** `Proposed` (awaiting the owner's review; do not implement) ·
`Accepted` (may be implemented) · `Deferred` (waiting for a trigger) ·
`Rejected` · `Superseded by PD-xxx`.

Agents: implement only `Accepted` decisions. To change a decision, add a new
entry that supersedes it. Do not edit history.

| ID | Decision | Pattern(s) | Status | Trigger / scope |
|---|---|---|---|---|
| PD-001 | Typed Godot signals are the only event mechanism between systems. Connections are made in `.tscn` files or the composition root. No custom observer classes and no global event bus. | Observer | Accepted | Week 1 gameplay slice |
| PD-002 | One `GameplayRoot` node in `main.tscn` wires the systems. It holds no rules or state and is split by feature beyond about 150 lines. | Mediator | Accepted | Week 1 gameplay slice |
| PD-003 | A hand-owned `World/Locations` node (`CampusLocations`) is the only world API for gameplay. Gameplay never addresses builder-generated node paths. | Facade | Accepted | Before the first quest |
| PD-004 | Keep the existing offline scene builders and their generated/hand-owned contract. Add no new builders for gameplay. Do not extend the 3D-to-2D conversion. | Builder | Accepted (documents the status quo) | Now |
| PD-005 | New GDScript tests extend a shared `SceneTreeTest` base. Existing tests migrate only when they are touched for other reasons. | Template Method | Accepted | Phase B |
| PD-006 | NPC behaviour uses an enum FSM with a `state_changed` signal. Promote it to GoF state objects only when the trigger is met. | State | Accepted (enum) / Deferred (GoF) | Trigger: more than 4 NPC states or per-state enter/exit/update logic |
| PD-007 | Data-authored dialogue and quest effects as `Resource` commands. | Command | Deferred | Trigger: 2 or more effect kinds authored in data |
| PD-008 | Versioned `GameState` snapshots for save/load. All mutable gameplay state lives in `GameState` from day one. | Memento | Deferred (the "state in GameState" rule is Accepted) | Trigger: Sprint 02 save/load |
| PD-009 | At most one autoload (`GameState`), holding state only. | Singleton | Deferred | Trigger: first scene change that must preserve state, or save/load |
| PD-010 | `NPCMovementBehavior` resources (stationary, route, schedule). | Strategy | Deferred | Trigger: a second movement behaviour |
| PD-011 | An NPC spawner instantiates NPCs from roster data. | Factory Method | Deferred | Trigger: NPCs come from data, or more than about 5 NPCs |
| PD-012 | A `DialogueProvider` port: a local deterministic provider, plus an optional remote adapter behind a caching/rate-limit wrapper. Never call a model API from the client. | Adapter, Proxy | Deferred | Trigger: P2 server-side AI dialogue is approved |
| PD-013 | Abstract Factory, Prototype, Bridge, Composite, Decorator, Flyweight, Chain of Responsibility, Interpreter, Iterator and Visitor are not implemented as custom code. Engine features or conventions cover them (see `DESIGN_PATTERNS.md`). | — | Accepted | Now |
| PD-014 | New gameplay and UI keys are `InputMap` actions (`interact` = E). Debug keys of the campus inspection scenes stay physical keycodes, shared through `CampusDebugKeys` since the 2026-11-05 cleanup; moving them to `InputMap` is still open. | (engine input propagation) | Accepted | Week 1 gameplay slice |
| PD-015 | Interaction areas use their own physics layer (proposed layer 3) and never collide with bodies. | — | Accepted | Week 1 gameplay slice |
| PD-016 | Do not install GUT or GdUnit4 now. Keep the in-repo `SceneTree` harness. Re-evaluate in a spike branch once a release that explicitly supports Godot 4.7.2 is verified. | — | Accepted | See `TESTING_STRATEGY.md` |
| PD-017 | Gameplay nodes are added to `main.tscn` (inherited) rather than to the generated `CampusPixelArt.tscn`. | — | Accepted | Week 1 gameplay slice |

## Review outcome: 2026-11-05

The owner reviewed the proposal and asked to continue, so every `Proposed` row above became `Accepted`.
`Deferred` rows still wait for their triggers. Where the owner gave no specific answer, the
recommended defaults below were applied. Each is reversible with a new superseding row.

1. **Main-scene composition (PD-017):** gameplay nodes are added to the inherited `main.tscn`.
2. **Location anchors:** new `loc_*` IDs (`loc_gate_a_arrival`, `loc_toa_a_front`) with
   `placement_verified = false`, recorded as provisional in `CAMPUS_REFERENCE.md`.
3. **Legacy stack:** kept, with its CI suites. *Superseded 2026-11-05:* the owner approved removing it in the repository cleanup (recoverable from `7087b09`).
4. **Indentation:** tabs for new files. Existing space-indented files are not reformatted.
5. **`FenceRow2` (legacy entrance):** restored to y = 32 (the fix recorded in
   [archive/CI_TROUBLESHOOTING.md](archive/CI_TROUBLESHOOTING.md)); the legacy entrance was later removed. The x = 321 set in `4281c51` is kept.
