# WORDVERSE — PROJECT STATUS

## Current Phase
Phase 1 — Playable Prototype

## Platform
Roblox

## Development Environment
- Roblox Studio on PC (primary, environment of record for testing)
- Studio Lite on Android (secondary; API compatibility unverified)
- GitHub repository

## Development Team
- AI 1: Lead Developer and Architect
- AI 2: Combat Engineer
- AI 3: Destruction Engineer
- AI 4: Word and Progression Engineer
- AI 5: UI and Game Systems Engineer

## Completed
No systems confirmed as implemented and tested. Nothing is Verified in Studio.
Headless only (Luau CLI, not Roblox): `Materials` + `VoxelGrid` pure-logic checks pass 19/19; static analysis of all 13 `.luau` files shows no syntax errors (TESTING_LOG T-001, T-002).

## Currently Developing
- AI 1: architecture v1.1 proposed (awaiting approval of A1–A4, D1, D2); then Stage 5 integration prototype.
- AI 3: awaiting a PC Studio run of the destruction prototypes; map geometry next.
- AI 2/4/5: commit design + interface stubs conforming to ARCHITECTURE §4 (see TASK_BOARD).

## System Status (verified against repo code, 2026-12-15)
| System | Owner | Status |
|---|---|---|
| Architecture v1.2, interfaces, ownership, standards, dependency gates | AI 1 | **Approved by the user 2026-12-15**; interfaces Confirmed (ARCHITECTURE §12, §16) |
| Shared `Types/GameConfig/Net`, `Events`, `Main` | AI 1 | Not Started |
| Destruction code (Materials, VoxelGrid, DestructionService, StructureGraph, FloorZone, DestructionManager, StructureConverter) | AI 3 | Implemented; Stage 3 manual single-player play test partially passed in Studio-PC (T-003); newer parts UNTESTED |
| Map (`ArenaBuilder`, `CentralArena`) | AI 3 | Implemented, UNTESTED; full Colosseum not complete |
| Combat | AI 2 | M0 pure-logic modules (`Combat/Logic`) implemented; 88/88 checks pass headless (T-004). Services, remotes, abilities, 3 powers: Not Started. Nothing run in Roblox |
| Words / Lexicon / mastery / persistence | AI 4 | Not Started (no code in repo) |
| UI / match / respawn / scoring / matchmaking | AI 5 | Not Started (no code in repo) |
If AI 2/4/5 hold unpushed work, it is invisible to AI 1 and counts as nonexistent until committed.

## Pending
- Basic arena
- Player movement
- Health and damage
- Three initial powers
- Ability cooldowns
- Power switching
- Voxel destruction
- Respawning
- Match scoring
- Word recognition
- Word selection
- Discovery tracking
- Mobile interface
- Data persistence

## Known Limitations
- Development is now on Roblox Studio on PC (primary) plus Studio Lite on Android (secondary).
- Studio Lite may not support every feature of full Roblox Studio (collision groups, `SetNetworkOwner`, DataStore, `UnreliableRemoteEvent` unverified).
- No sync tooling (Rojo) decided; scripts are copied into Studio by hand.
- `DestructionManager:explode` does not authorize callers; safe only once AI 2's AbilityService gates it.
- Open design decisions: D1 (what a word selection grants), D2 (match instancing) — ARCHITECTURE §12.
- AI 2/4/5 work outside the repo is not visible to AI 1.
- Voxel destruction and multiplayer performance are major technical risks.

## Development Rules
Only mark a feature as completed after its implementation has been verified.

Use these statuses:
- Not Started
- In Progress
- Implemented
- Integrated (wired to its neighbours)
- Tested (real run, evidence in TESTING_LOG)
- Verified in Studio (run in Studio PC or Lite, stated)
- Blocked

## Latest Changes
Initial GitHub repository documentation.
2026-12-07 (AI 1): repository audit and architecture v0.1 proposal. Docs only; no code changed or tested.
2026-12-07 (AI 1): `docs/AUDIT.md`; architecture v1.1 merging v0.1 with the audit (reconciliation table in ARCHITECTURE §14); rules/ownership extended; TASK_BOARD and TESTING_LOG updated. Docs only; no source code changed or tested.
2026-12-15 (AI 1): user approvals A1–A4 (Rojo), D1 (match-only), D2 (one match per server) recorded; ARCHITECTURE v1.2 with answers to AI 2's requests (§16); `default.project.json` added; headless run of AI 2's M0 tests (88/88) and Rojo build logged (T-004, T-005). No gameplay code changed.

## Next Task
AI 1: write the Stage 5 foundation (`Types`, `GameConfig`, `Net`, `Events`, `Main`) and an API probe. AI 3: fix the Rojo path breaks (TASK_BOARD R4) and log measured numbers. AI 2: M1 once the foundation exists.

## AI 1 — Architecture / Integration (updated 2026-12-07)
- Repository audit: Done. Only AI 3's destruction code exists (Implemented, UNTESTED); `src/shared` and `src/client` are empty.
- Architecture v1.2: **Approved by the user 2026-12-15** (A1–A4, D1, D2); interfaces Confirmed. Full audit in `docs/AUDIT.md`.
- Rojo project file `default.project.json`: Implemented; `rojo build` passes; not loaded in Studio; breaks AI 3's hard-coded paths (TASK_BOARD R4).
- Bootstrap script, Net module, shared registries: Not Started (unblocked).
- Studio Lite compatibility: Not Verified.

## AI 3 — Destruction / Celestial Colosseum (updated 2026-12-06)
- Existing destruction prototype (voxel grid, materials, service): **Implemented, UNTESTED** (commit c04812d). See `docs/DESTRUCTION_AUDIT.md`.
- Master map blueprint v1.0: **Approved** (A1–A4, 2026-12-06). See `docs/MAP_BLUEPRINT.md`.
- Stage 3 prototype (StructureGraph, FloorZone, DestructionManager, test script): **Implemented, UNTESTED**. See `docs/STAGE3_PROTOTYPE.md`.
- Full map geometry: **Not Started**.

## AI 2 — Combat (updated 2026-12-12)
- Repository audit: Done (no combat code existed at audit time).
- Combat blueprint v0.2 (`docs/COMBAT_DESIGN.md`, `POWER_DESIGN.md`, `COMBAT_BALANCE.md`, `COMBAT_INTEGRATION.md`), aligned to ARCHITECTURE v1.1: **Proposed**, awaiting review.
- Accepted by AI 1: optional trailing `meta` on `ApplyDamage` and `info` on `PlayerEliminated`; AI 2 ownership of `AbilityConfig`, `PowerRegistry`, `LoadoutService`, `src/server/Combat/**`.
- Pending user: CD2 (ultimate gating; default is a plain 75 s cooldown), CD1 (Gravity/Singularity overlap).
- **M0 pure-logic modules: Implemented, UNTESTED.** `src/server/Combat/Logic/{Falloff,Cooldowns,StatusRules,DamageModel}.luau` and `tests/Combat/CombatLogicTest.luau` (commit b41b222). No Roblox types; written without a Luau runtime and **never run** (not even headless). The System Status table row above ("no code in repo") is stale for AI 2; it is not edited here because AI 1 owns that table.
- Known doc/test mismatches to resolve on the first run: ideal Hellfire time-to-kill computes to ≈5.4 s (docs say ≈5.2); Eruption floor-tile destruction radius computes to ≈11.4 studs (docs say ≈12).
- M1–M6: Blocked on A1–A4, `Net`/`Events`/`GameConfig`, AI 3 collapse source/position, PC Studio access.
