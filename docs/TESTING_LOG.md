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

### Not yet run anywhere (UNTESTED)
`DestructionPrototypeTest` Part 2; `Stage3PrototypeTest` (floor build, explosions, support outcomes, multiplayer replication, reset, performance); all Combat/Words/Match systems (do not exist yet).

## Unverified assumptions (AI 1 register)
- `Enum.Material` names used in `Materials.robloxMaterial` exist as written.
- 1,340-Part floor and 64-debris cap are acceptable on target mobile devices (arithmetic, not measured).
- One match per server is sufficient for Phase 1–2 (D2).
