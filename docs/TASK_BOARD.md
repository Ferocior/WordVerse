# WORDVERSE — TASK BOARD

## Current Phase
Phase 1 — Playable Prototype

## Decisions
Approved by the user 2026-12-15 and recorded in ARCHITECTURE §12: **A1–A4** (mapping, Rojo, lifecycle, contracts), **D1** (a selection grants a power for the current match only; resets each match), **D2** (one match per server). Interfaces are Confirmed.
Also approved 2026-12-15: **D3** players start every match with empty power slots; first power from the first word selection (ARCHITECTURE §12).
Still open: timing of the first word selection (AI 5 proposes, user approves); CD1 and CD2 from AI 2 (user; AI 2 defaults in use, gate G-08 waived); spawn-protection length (provisional 3 s).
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
| R9 | AI 1 → AI 4/AI 5 | Empty slots decided (D3). Still open: AI 5 proposes first-selection timing; AI 4 confirms the permanent discovery record is unaffected by D1 | Partly done |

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

## AI 2 — Status (2026-12-15)
- Phases 1–4 (audit, blueprint, balance, integration): Implemented as docs (`COMBAT_DESIGN`, `POWER_DESIGN`, `COMBAT_BALANCE` v0.2, `COMBAT_INTEGRATION` v0.3). Interfaces are Confirmed (ARCHITECTURE v1.2); my seven requests were answered in §16 (R8).
- M0 pure-logic modules `src/server/Combat/Logic/{Falloff,Cooldowns,StatusRules,DamageModel}.luau` + `tests/Combat/CombatLogicTest.server.luau`: **Tested, Headless** (T-004, run by AI 1: 88/88). Not Verified in Studio.
- R5 done (`d40552a`). R7 reconciled in COMBAT_BALANCE v0.2 (`6bf8c13`): ideal Hellfire TTK ≈ 5.4 s, Eruption tile radius ≈ 11.4 studs; AI 1 may close R7. R6: `CombatLogicTest` is Instance-free and has no shared state, so it is safe to run on every Play; it only prints PASS/FAIL lines.
- **BLOCKED — G-01:** need `Types`, `GameConfig`, `Net`, `Events`, `Main` from AI 1. Not starting: `CombatService`, `AbilityService`, `LoadoutService` wiring (M1–M2; anything that calls `Net`/`Events`/`GameConfig`). Can do meanwhile: pure-data `AbilityConfig` + `PowerRegistry` for Hellfire/Ice Age/Singularity, further Instance-free logic (cast validation, loadout rules, env-call budget) with headless tests, doc updates.
- G-02: using the documented imprecise collapse attribution meanwhile. G-03: void/out-of-bounds eliminations wait for AI 3's kill-plane attribute (CombatService owns the check, ARCHITECTURE §16 #4). G-07: M4 pull/knockback method waits for the Studio probe. G-08: WAIVED, using CD1/CD2 defaults.
- User decision relayed to me 2026-12-15 (not yet recorded by AI 1): **players start every match with empty power slots**; combat rejects casts with no equipped power (`NoPower`). Relates to G-06 / R9.
