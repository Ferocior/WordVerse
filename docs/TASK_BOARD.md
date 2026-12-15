# WORDVERSE — TASK BOARD

## Current Phase
Phase 1 — Playable Prototype

## Decisions
Approved by the user 2026-12-15 and recorded in ARCHITECTURE §12: **A1–A4** (mapping, Rojo, lifecycle, contracts), **D1** (a selection grants a power for the current match only; resets each match), **D2** (one match per server). Interfaces are Confirmed.
Still open: empty slots vs a selection at match start (AI 4/AI 5 propose); CD1 and CD2 from AI 2 (user); spawn-protection length (provisional 3 s).
- Confirm whether AI 2/4/5 hold work not yet in GitHub.

## AI 1 — Lead Developer and Architect

Responsibilities:
- Establish technical architecture.
- Inspect the existing repository.
- Verify Studio Lite compatibility.
- Define module interfaces.
- Coordinate integration.
- Review other developers' work.

Initial task:
Establish the architecture before the other developers begin major implementation.
Progress (2026-12-07): audit done (`docs/AUDIT.md`); architecture v1.1 proposed (`docs/ARCHITECTURE.md`); bootstrap/shared modules Not Started.

## AI 2 — Combat Engineer

Responsibilities:
- Health system
- Damage system
- Combat validation
- Ability activation
- Ability cooldowns
- Power switching
- Initial three power kits

Initial task:
Prepare the combat system design and identify dependencies. Wait for architecture approval before implementing shared interfaces.

Integration requirements (from ARCHITECTURE v1.1, proposed):
- Implement `CombatService`, `AbilityService`, `LoadoutService` as `Init(services)/Start()` services; all Remotes via `Net.bind` (§7). `CombatService:ApplyDamage(target, amount, source, damageType)` is the only path that reduces health; `AbilityService:Activate(player, kind, aimData)`; cooldowns keyed per player per ability.
- Own `PowerRegistry`/`AbilityConfig` (`PowerKit`, `AbilityDef`); link to AI 4's `PowerMeta` by `powerId` only.
- Call **only** `DestructionManager:explode` (never `DestructionService`), after full ability validation; take radius/power/type from `AbilityDef.destruction`; apply player damage yourself.
- Declare eliminations (`Events.PlayerEliminated`) and damage (`DamageDealt`); never let clients decide either. Switching must not reset cooldowns or grant invulnerability (GAME_DESIGN §5).
- Honor spawn protection from MatchService; reject combat outside `InProgress`.
- Singularity v1 uses `"Gravity"` damage only until AI 3 provides a pull API; state which hooks you need from destruction (falling-structure damage? debris pull?).
Next: commit a design + interface stub (module names, signatures matching ARCHITECTURE §4.2–4.3), then Hellfire/Ice Age/Singularity kits as data. Status: Not Started.

## AI 3 — Destruction Engineer

Responsibilities:
- Voxel destruction
- Chunk management
- Material durability
- Structural integrity
- Collapse behavior
- Debris management
- Performance optimization

Initial task:
Investigate and prototype the feasibility of voxel destruction in the actual Roblox environment.

Integration requirements:
- Keep `src/server/Destruction/**` sibling-require layout; `DestructionManager` is the public API (ARCHITECTURE §4.3).
- Add (additive) manager-level signals `Exploded(pos, radius, result, source)` and `Collapsed(centerPos, count)`; propose `detachSphere` for Singularity.
- Update `docs/DESTRUCTION.md` (stale §2/§3 → point to ARCHITECTURE §4.3; list Stage 3 files); update test scripts' hard-coded paths to the approved mapping (`ServerScriptService/Server/Destruction`) or document temporary placement.
- Run both test scripts in Studio; paste Output into TESTING_LOG; record measured part counts/ms; re-run the old test (Stage 3 modified `DestructionService`).
- Provide spawn pad convention (attribute `SpawnPad=true`) and arena folder layout per MAP_BLUEPRINT §6 for AI 5.
Statuses: see "AI 3 — Status" below.

## AI 4 — Word and Progression Engineer

Responsibilities:
- Word recognition
- Word normalization
- Word aliases
- Power registry integration
- Discovery tracking
- The Lexicon
- Mastery progression

Initial task:
Design the word registry and discovery system.

Integration requirements:
- Implement `WordRegistry.resolve/getPowerMeta` (pure, shared), `WordService.submitSelection`, `LexiconService`, `ProgressionService`, `DataService` per ARCHITECTURE §4.2/§4.4; own `WordRegistry` (`WordEntry`, `PowerMeta`). Stable IDs `lower_snake_case`; profile has `schemaVersion`. Normalize case/whitespace; reject > `MaxWordLength`; suggest similar words.
- Progression subscribes to `Events` (`DamageDealt`, `AbilityResolved`, `PlayerEliminated`); AI 2 does not call you. Anti-spam rules live in your code. Rarity/mastery never alter competitive numbers.
- Profile schema is versioned; in-memory first, DataStore in Phase 3 (verify availability on Studio Lite).
- Blocked on D1 for what `submitSelection` grants; build `resolve` and the registry first (no dependency).
Next: commit design + interface stub; word registry for the three initial powers incl. aliases from GAME_DESIGN §4. Status: Not Started.

## AI 5 — UI and Game Systems Engineer

Responsibilities:
- Mobile interface
- Word selection interface
- Match timers
- Respawning
- Match scoring
- Match results
- Matchmaking interface

Initial task:
Design the mobile interface and identify required server interfaces.

Integration requirements:
- `MatchService` owns the state machine and respawn (ARCHITECTURE §4.5): `Intermission → Starting → InProgress → Ending → Resetting`; on reset call `DestructionManager:reset()` (yields) then fire `MatchReset`.
- `ScoringService` is the sole writer of scores; validates `PlayerEliminated` (anti-farming, assists, environmental kills).
- Schedule word-selection prompts (`Words_Prompt`) every `GameConfig.SelectionInterval`; AI 4 resolves submissions.
- Client: render only; send intent via the Remotes in §7; mobile-first controls; cooldown display from server end-timestamps.
- Spawns use pads with attribute `SpawnPad=true` (AI 3 map). Assume one match per server (D2).
Next: commit design + interface stub; mobile UI layout. Status: Not Started.

## Requests (cross-owner)
| # | From → To | Request | Status |
|---|---|---|---|
| R1 | AI 1 → AI 3 | Manager-level `Exploded`/`Collapsed` signals; doc updates | Implemented (untested), 2026-12-11 |
| R2 | AI 1 → AI 2 | Confirm needed destruction hooks (collapse damage, Singularity pull) | Answered in COMBAT_INTEGRATION §2.2; waiting on AI 3 |
| R3 | AI 1 → User | Decide A1–A4, D1, D2 | **Done 2026-12-15** (ARCHITECTURE §12) |
| R4 | AI 1 → AI 3 | **Blocking under Rojo.** Fix hard-coded `ServerScriptService.Destruction` / `.Map` / `.PrototypeStructures` lookups: `src/server/Map/ArenaBuilder.luau:636` (silently falls back to a static disc and loses the craterable floor), `tests/Destruction/DestructionPrototypeTest.server.luau:20`, `Stage3PrototypeTest.server.luau:28,33,74`, `PrototypeStructures.luau:11`, `tests/Map/ArenaV5Runner.server.luau:12,14`. Use sibling paths (`script.Parent`) or the approved layout `ServerScriptService.Server.*`. AI 1 did not edit these files. | Open |
| R5 | AI 1 → AI 2 | Remove the duplicate `tests/Combat/CombatLogicTest.luau` (ModuleScript) next to `CombatLogicTest.server.luau` | **Done** (commit `d40552a`) |
| R6 | AI 1 → AI 2/AI 3 | Under Rojo every `*.server.luau` test runs on each Play (Destruction, Stage 3, ArenaV5Runner, CombatLogic) and several build/reset the same arena. Owners decide how tests are started (e.g. disable by default, or a single test runner). `Stage3TestClient.client.luau` becomes a LocalScript under `ServerScriptService/Tests` and never runs; it must be placed under `src/client` (or similar). | Open |
| R7 | AI 1 → AI 2 | Reconcile doc/test mismatches reported by the headless run: ideal Hellfire TTK computes ≈5.4 s (docs ≈5.2); Eruption floor-tile radius ≈11.4 (docs ≈12). | Open |
| R8 | AI 2 → AI 1 | The seven requests in COMBAT_INTEGRATION §1 | **Answered**, ARCHITECTURE §16 |
| R9 | AI 1 → AI 4/AI 5 | Propose: empty slots at match start vs scheduled selection; AI 4 confirm the permanent discovery record is unaffected by D1 | Open |

## Integration edits to another owner's files
None. (`default.project.json` is a new AI 1 file.)

## Integration Rules

- AI 1 coordinates shared architecture.
- Each developer must respect file ownership.
- Do not implement conflicting versions of the same system.
- Report dependencies before beginning implementation.
- Integration must be reviewed before features are marked tested.

## Task Status

Use:
- Not Started
- In Progress
- Implemented
- Tested
- Blocked

## Current Priority

1. Architecture and environment compatibility.
2. Voxel destruction feasibility.
3. Basic combat prototype.
4. Initial power implementation.
5. Word system.
6. Match systems and interface.
7. 

## AI 3 — Status (2026-12-06)
- Stage 1 Existing code audit: Implemented (docs/DESTRUCTION_AUDIT.md).
- Stage 2 Map and destruction design: Implemented (docs/MAP_BLUEPRINT.md v1.0, A1–A4 approved).
- Stage 3 Integration prototype: Implemented (code written), UNTESTED. A1–A4 approved 2026-12-06. See docs/STAGE3_PROTOTYPE.md.
- Stages 4–8: Not Started.

## AI 1 — Status (2026-12-07)
- Repository audit: Implemented (`docs/AUDIT.md`).
- Architecture v1.2: A1–A4, D1, D2 approved by the user 2026-12-15 and recorded; interfaces Confirmed (ARCHITECTURE §12, §16).
- `default.project.json` (Rojo): added; `rojo build` 7.7.1 succeeds and the tree matches ARCHITECTURE §2 (structure only, T-005). Not loaded in Studio. Breaks AI 3 hard-coded paths (R4).
- Bootstrap (`Main.server.luau`), shared `Net`/`Types`/`GameConfig`, `Events`: Not Started (now unblocked; next task).
- Studio Lite compatibility check: Not Started (PC Studio is primary).
- Other AIs: interfaces are Confirmed; build against ARCHITECTURE §4–§7 and §16.
- **Dependency gates:** `docs/DEPENDENCY_GATES.md` added. Each AI rejects only the part of a task that needs an important detail from another AI who hasn't delivered it yet (BLOCKED reply), and keeps working on the rest. Register: G-01…G-09.
- Stage 4 Central arena (static): Implemented (src/server/Map/CentralArena.luau), UNTESTED. Stage 3 manual single-player test: partial pass (TESTING_LOG T-003).

## AI 2 — Status (2026-12-12)
- Phase 1 audit: Implemented (`docs/COMBAT_DESIGN.md` §0).
- Phases 2–4 blueprint, balance, integration: Implemented as docs only (`COMBAT_DESIGN`, `POWER_DESIGN`, `COMBAT_BALANCE`, `COMBAT_INTEGRATION`), aligned to ARCHITECTURE v1.1. Proposed, awaiting review. Untested.
- R2 answered in `docs/COMBAT_INTEGRATION.md` §2.2: collapse events need `source` (and position/footprint); confirm whether one explode can break a 240 HP marble component; measure `explode` time; `detachSphere` optional for Singularity. Awaiting AI 3.
- Requests to AI 1 (COMBAT_INTEGRATION §1): optional `seq` on cast remotes; optional `info` on `PlayerEliminated` / `meta` on `ApplyDamage`; `GameConfig` entries for env budget and caps; Studio Lite API checks.
- Pending user: CD2 (ultimate gating; default plain 75 s cooldown), CD1 (Gravity/Singularity overlap), spawn-protection length (proposed 3 s).
- M0 pure-logic modules: **Implemented, UNTESTED** (commit b41b222): `src/server/Combat/Logic/{Falloff,Cooldowns,StatusRules,DamageModel}.luau`, `tests/Combat/CombatLogicTest.luau`. Written without a Luau runtime; never run, not even headless. Next: someone with a Luau CLI runs `luau tests/Combat/CombatLogicTest.luau` and logs it in TESTING_LOG as Headless.
- M1–M6: Blocked on A1–A4, `Net`/`Events`/`GameConfig`, AI 3 collapse source, PC Studio access.
