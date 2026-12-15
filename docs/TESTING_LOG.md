# WORDVERSE — TESTING LOG

## Purpose

Record actual testing performed on WORDVERSE.

Never record a feature as tested without evidence of a real test.
Environment tags: **Studio-PC** (environment of record), **Studio-Lite** (secondary; compatibility unverified) — the only ones that count as "Verified in Studio" — plus **Headless** (Luau CLI, logic only) and **Static** (analyzer only).

## Test Entry Format

### Test ID:
### Date:
### System:
### Developer:
### Environment:
### Test Objective:

### Steps
1.
2.
3.

### Expected Result

Describe what should happen.

### Actual Result

Describe what actually happened.

### Status
- Passed
- Failed
- Partially Passed
- Not Tested

### Bugs Found

List any errors, unexpected behavior, or performance problems.

### Fixes Applied

Describe the changes made.

### Retest Result

Record whether the issue was resolved.

---

## Initial Testing Status

No gameplay systems have been confirmed as tested.

## Known Risks

- Studio Lite compatibility
- Multiplayer synchronization
- Voxel destruction performance
- Server-authoritative damage
- Data persistence
- Mobile controls
- 

## AI 3 — Destruction
No destruction test has been run. `tests/Destruction/DestructionPrototypeTest.server.luau` exists but has never been executed (no Roblox/Luau runtime available to AI 3).

## Entries

### T-001 — Static analysis of all Luau files
- Date: 2026-12-07 · Developer: AI 1 · Environment: **Static** (official Luau CLI analyzer, no Roblox typings) · Commit `1567077`
- Steps: `luau-analyze` on all 13 `.luau` files.
- Expected: no syntax errors.
- Actual: 0 syntax errors. Other output = "Unknown type/global" for Roblox types (analyzer has no typings) → not defects. One lint: unused local function `count` at `tests/Destruction/Stage3PrototypeTest.server.luau:54`.
- Status: **Passed** (syntax only). Says nothing about Roblox runtime behaviour or type correctness against Roblox APIs.

### T-002 — VoxelGrid/Materials pure-logic checks, headless
- Date: 2026-12-07 · Developer: AI 1 · Environment: **Headless** (Luau CLI; only `Color3` stubbed; `require` paths adapted; Part 1 of `DestructionPrototypeTest.server.luau` copied unmodified otherwise)
- Steps: run T1–T7 (support/collapse, durability, crystal chain, protection, snapshot/restore).
- Expected: all pass. Actual: 19 passed, 0 failed.
- Status: **Passed (headless)**. Not Verified in Studio. Part 2 (arena integration) and all Stage 3 tests were NOT run.

### T-004 — AI 2 M0 combat logic checks, headless (run by AI 1)
- Date: 2026-12-15 · Developer: AI 1 · Environment: **Headless** (Luau CLI, unmodified `tests/Combat/CombatLogicTest.server.luau`, repo `0d8fd71`)
- Steps: `luau tests/Combat/CombatLogicTest.server.luau` from the repo root.
- Expected: all checks pass. Actual: **passed=88 failed=0**. Output notes ideal Hellfire TTK ≈5.4 s (docs say ≈5.2); AI 2 to reconcile (TASK_BOARD R7). Analyzer: no findings beyond Roblox-type noise on the four Logic modules.
- Status: **Passed (headless).** Not Verified in Studio; covers only the four Instance-free modules.

### T-005 — Rojo project build (run by AI 1)
- Date: 2026-12-15 · Environment: **Static/tool** (Rojo 7.7.1 `build`, Linux) · repo `0d8fd71` + new `default.project.json`
- Result: builds without errors; resulting tree: `ReplicatedStorage/Shared`, `ServerScriptService/Server/{Combat/Logic,Destruction,Map}`, `ServerScriptService/Tests/{Combat,Destruction,Map}`, `StarterPlayer/StarterPlayerScripts/Client`. README files are not synced.
- Findings: breaks AI 3's hard-coded paths (ArenaBuilder falls back to a static disc), duplicate `CombatLogicTest` Script+ModuleScript, `Stage3TestClient` LocalScript lands under ServerScriptService (TASK_BOARD R4–R6).
- Status: **Passed (structure only).** Not loaded in Studio; behaviour under `rojo serve` is **untested**.

### Not yet run anywhere (UNTESTED)
`DestructionPrototypeTest` Part 2; `Stage3PrototypeTest` (floor build, explosions, support outcomes, multiplayer replication, reset, performance); all Combat/Words/Match systems (do not exist yet).

## Unverified assumptions (AI 1 register)
- `Enum.Material` names used in `Materials.robloxMaterial` exist as written.
- 1,340-Part floor and 64-debris cap are acceptable on target mobile devices (arithmetic, not measured).
- One match per server is sufficient for Phase 1–2 (D2).

### T-003 — Stage 3 prototype, manual play test (AI 3 / user)
- Date: 2026-12-11 · Environment: **Studio-PC**, single player (Play), scripts installed via command-bar installer · Commit `f1ff92f`
- Steps: Play; click/right-click blasts on floor ring, pillar, statue, bridge; reset with R.
- Reported by user: "works well"; no Output errors. First run also showed the (then enabled) demo loop crumbling the arena automatically. User then reported large blocks (bridge anchor / end tower) produced only tiny fragments → fixed in `f1ff92f` (size-scaled chunks); user re-tested: "all good".
- **Not recorded** (do not claim): PASS/FAIL line counts, `MEASURED` numbers (Part count, explode/reset ms, Heartbeat, memory), multiplayer replication with 2+ clients or late joiner, old `DestructionPrototypeTest` regression, mobile.
- Status: **Partially Passed (manual, single-player, Studio-PC)**. Automated results and measurements still owed.
