# WORDVERSE — STAGE 3 INTEGRATION PROTOTYPE (AI 3)

Status: **code written, NEVER RUN.** Nothing below is Tested. Approvals A1–A4 given 2026-12-06 (floor voxel size configurable via `voxelSize`).

## Preserved / modified / added

**Preserved unchanged:** `VoxelGrid.luau`; all existing `Materials` IDs 1–6 and their values; `DestructionService` public API (`new, fillBox, protectBox, build, explode, getMaterialAt, getStats, reset, destroy`, events); `tests/Destruction/DestructionPrototypeTest.server.luau`.

**Modified (additive, small):**
- `Materials.luau`: new IDs 7–12 (`Footing` invisible anchor, `Marble`, 4 colour variants with Marble durability); `invisible` flag.
- `DestructionService.luau`: skips Parts for `invisible` materials; `_toDebris` takes `opts {keepSize, discard}` and returns bool; new `_retire`; new public `debrisBudget`, `spawnDebris`, `spawnFragments` (shared debris sink for structures). Risk: this touches previously-untested code, so re-run the old test too.

**Added:** `StructureGraph.luau`, `FloorZone.luau`, `DestructionManager.luau`, `tests/Destruction/PrototypeStructures.luau`, `tests/Destruction/Stage3PrototypeTest.server.luau`.

## What the prototype contains (blueprint coordinates)
- Floor: full annulus r 20–85, 4-stud voxels, tile layer over invisible Footing, static pit disc; plus static centre disc, transition ring, walkway ring (visual only).
- Pillar at `ringPos(140, 30°)`: plinth, 4 shaft sections, capital (6 components, 1 decor-bearing).
- Statue at `ringPos(112, 30°)`: 9 components (pedestal x2, torso, head, 2 arms, 2 wings, spear).
- Bridge along +X, deck top Y=30: abutment, 8 deck segments (maxReach 1, neighbour link cost 1), 2 two-section pylons, end tower.
- Samples: Wood / Marble / Metal cubes on the north walkway.

## Support model (StructureGraph)
Cost = min over live supports of (support cost + link cost), ground = 0. Falls if cost = inf or > `maxReach`; repeated until stable. Expected outcomes encoded in the test: pillar base section lost → 4 sections above fall; statue upper pedestal lost → 7 pieces fall, arm lost → only spear; bridge pylon 1 lost → deck segments 2,3,4 fall; then pylon 2 lost → segment 5 falls; abutment lost → segments 0,1 fall.

## Test procedure
1. Studio, Play. Setup layout is in the header of `Stage3PrototypeTest.server.luau`.
2. Read Output for `[Stage3] PASS/FAIL` and `MEASURED ...` lines; paste them into `docs/TESTING_LOG.md` (nothing counts as tested before that).
3. Multiplayer: Test tab → Clients and Servers → Start with 2 players. The script loops a demo (crater → pillar → bridge pylon → statue → reset). Verify both clients see identical state, including a client that joins mid-demo.
4. Re-run `DestructionPrototypeTest.server.luau` (regression for the `DestructionService` edits).

## Performance — ASSUMED (not measured)
- Floor ≈ 1,340 tile Parts at 4 studs (area arithmetic: π(85²−20²)/16). The script prints the real count.
- Structures ≈ 6 + 9 + 14 = 29 components in this prototype (full map estimate ≈ 450).
- Debris cap 64 is assumed adequate for mobile; component Parts are Destroyed (not pooled) when expired.
- Explosion cost assumed small for these sizes; floor reset assumed ≈ 4 frames at 400 Parts/frame.

## Performance — MEASURED
None yet. (The test prints floor build time, crater / pillar / bridge explode ms, reset ms, idle Heartbeat, Lua memory, descendant count.)

## Known limitations / risks
- Component collision/damage uses bounding boxes (cylinders, balls, rotated wings approximated).
- No crack tint for components; HP scale (`hpScale` = 3 × voxel HP) is a guess.
- Falling components are not welded, may land on and push players; no player damage hook yet.
- Component Parts expire after the debris lifetime and vanish; structures are only restored by `reset()`.
- `explode` does not authorize callers (AI 2). Protection spheres apply to structures, not the floor.
- Static inlay rings that hide the floor's ragged edge are not built yet; the edge may show gaps/steps.
- Studio Lite compatibility of collision groups / `SetNetworkOwner` still unverified.
