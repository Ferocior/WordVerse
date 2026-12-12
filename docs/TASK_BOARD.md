# WORDVERSE — TASK BOARD

## Current Phase
Phase 1 — Playable Prototype

## Decisions awaiting the user (block downstream work)
- **A1–A4** Repo→Studio mapping, sync method (manual vs Rojo), service lifecycle, interface contracts (ARCHITECTURE §12). Nothing is "Confirmed" until approved.
- **D1** What a word selection grants (match-only slot / permanent Lexicon only / both). Default in ARCHITECTURE §12. Blocks AI 4 schema and AI 5 selection UI.
- **D2** Match instancing (single place now, reserved servers in Phase 3).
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
| R2 | AI 1 → AI 2 | Confirm needed destruction hooks (collapse damage, Singularity pull) | Open |
| R3 | AI 1 → User | Decide A1–A4, D1, D2; confirm unpushed AI 2/4/5 work | Open |

## Integration edits to another owner's files
None.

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
- Architecture v1.1 (merged v0.1 + audit): Proposed, awaiting user approval of §12.
- Bootstrap (`Main.server.luau`), shared `Net`/`Types`/`GameConfig`, `Events`: Not Started (blocked on approval).
- Studio Lite compatibility check: Not Started (PC Studio is primary).
- Blocking other AIs: AI 2, 4, 5 may commit designs/stubs against ARCHITECTURE §4 but must not treat any interface as Confirmed yet.
- Stage 4 Central arena (static): Implemented (src/server/Map/CentralArena.luau), UNTESTED. Stage 3 manual single-player test: partial pass (TESTING_LOG T-003).

## AI 2 — Status (2026-12-12)
- Phase 1 audit: Implemented (`docs/COMBAT_DESIGN.md` §0).
- Phases 2–4 blueprint, balance, integration: Implemented as docs only (`COMBAT_DESIGN`, `POWER_DESIGN`, `COMBAT_BALANCE`, `COMBAT_INTEGRATION`), aligned to ARCHITECTURE v1.1. Proposed, awaiting review. Untested.
- R2 answered in `docs/COMBAT_INTEGRATION.md` §2.2: collapse events need `source` (and position/footprint); confirm whether one explode can break a 240 HP marble component; measure `explode` time; `detachSphere` optional for Singularity. Awaiting AI 3.
- Requests to AI 1 (COMBAT_INTEGRATION §1): optional `seq` on cast remotes; optional `info` on `PlayerEliminated` / `meta` on `ApplyDamage`; `GameConfig` entries for env budget and caps; Studio Lite API checks.
- Pending user: CD2 (ultimate gating; default plain 75 s cooldown), CD1 (Gravity/Singularity overlap), spawn-protection length (proposed 3 s).
- M0 pure-logic modules: **Implemented, UNTESTED** (commit b41b222): `src/server/Combat/Logic/{Falloff,Cooldowns,StatusRules,DamageModel}.luau`, `tests/Combat/CombatLogicTest.luau`. Written without a Luau runtime; never run, not even headless. Next: someone with a Luau CLI runs `luau tests/Combat/CombatLogicTest.luau` and logs it in TESTING_LOG as Headless.
- M1–M6: Blocked on A1–A4, `Net`/`Events`/`GameConfig`, AI 3 collapse source, PC Studio access.
