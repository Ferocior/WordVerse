# WORDVERSE — DESTRUCTION (AI 3)

Status: **PROPOSED architecture + prototype code written. NOT run in Roblox. Nothing here is Tested.**

## 1. Architecture decision

| Option | Verdict |
|---|---|
| **Custom voxel grid (data) + surface-Part rendering** | **Chosen for prototype.** Full control of material HP, structural integrity, protection, reset. Server-authoritative; Parts replicate natively. |
| Roblox `Terrain` voxels (`FillBall`, etc.) | Good for *natural ground craters* (engine-optimised, cheap replication). No per-voxel HP/structure hooks. **Candidate hybrid for later** — unverified in Studio Lite. |
| Part CSG (`SubtractAsync`/`UnionAsync`) | Rejected: slow, yields, unreliable at runtime for repeated hits. |
| `EditableMesh` greedy-meshed chunks | Best long-term perf (few instances). Availability/limits unverified. Future optimisation behind the same grid API. |

Core idea: **the grid is the truth, Parts are a view.** Only *exposed* voxels have Parts; interior voxels cost no instances. Destroying a voxel spawns Parts for newly exposed neighbours. Deleting whole models is never used.

## 2. Files (all AI 3 owned)

- `src/server/Destruction/Materials.luau` — material data (HP, damage-type multipliers, anchor/indestructible, crystal shatter).
- `src/server/Destruction/VoxelGrid.luau` — pure data: damage, crystal chain, protection, structural integrity, snapshot/restore.
- `src/server/Destruction/DestructionService.luau` — rendering, explosions, collapse, debris cap + pool, reset, events.
- `tests/Destruction/DestructionPrototypeTest.server.luau` — unit + integration checks (setup in file header).

## 3. Proposed interface (needs AI 1 approval; AI 2 consumer)

```lua
local arena = DestructionService.new({ origin, voxelSize, size, maxDebris, debrisLifetime, ... })
arena:fillBox(minCell, maxCell, Materials.Id.X); arena:protectBox(minCell, maxCell)
arena:build()
arena:explode(worldPos, radiusStuds, power, damageType, sourcePlayer) -- returns destroyedCount | nil
arena:getMaterialAt(worldPos); arena:getStats()
arena.Exploded:Connect(function(pos, radius, destroyedCount, source) end)
arena.Collapsed:Connect(function(centerPos, cellCount) end)
arena:reset()   -- yields; for match end / fresh arena
arena:destroy()
```
- One arena per match instance (matches AI 1's "fresh arena instance" design). MatchService (AI 5) owns when to call `reset()`/`destroy()`.
- `explode` clamps radius/power and rejects NaN, but **does not authorize** the caller — AI 2's ability code must validate cooldowns, range and ownership first. Never expose it to a client Remote directly.
- Damage types: `Blast, Fire, Ice, Gravity, Arcane, Physical`. Suggested mapping: Hellfire→Fire/Blast, Ice Age→Ice, Singularity→Gravity.

## 4. Behaviour implemented

- Material durability + per-damage-type multipliers (Wood weak/flammable, Stone durable, Metal very durable, Crystal chain-shatters, Arcane resists all but Arcane, Bedrock indestructible and anchors structures).
- Structural integrity = **connectivity to Bedrock**. Pillar base removed → pillar and anything on it floats → removed from grid immediately, Parts drop after `collapseDelay` (0.35 s).
- Debris: hard cap (`maxDebris`, default 64), pooled Parts, short lifetime, own collision group (debris doesn't collide with debris), server-owned physics. Over-budget collapses are recycled, not simulated.
- Protected boxes (spawn zones/boundaries) never take damage. Bedrock layer gives an unbreakable floor.
- Reset restores the authored snapshot and re-renders (yields in 400-part batches).

## 5. Known limitations / risks

1. **Untested.** No Luau runtime was available when written; syntax and logic are reviewed by hand only.
2. Connectivity model: a bridge anchored at one end stays up (cantilever). Requirement "bridge supports affect the bridge" is met only when *all* supports go. Next step: distance-based stability (per-material max reach).
3. Per-voxel Parts: floor/terrain layers cost ~1 Part per exposed cell (test arena ≈ 1.3k). Needs mobile measurement; mitigation = larger voxels, chunk meshing (EditableMesh) or Terrain hybrid.
4. `explode` and `findUnsupported` run synchronously; large blasts may spike the frame. Mitigation (later): budgeted/queued processing.
5. Searches over `maxCollapseCells` (4000) are treated as *supported* (safe fallback, silently keeps huge structures).
6. Falling debris is cosmetic: it does not damage players and is not re-attached. Needs AI 2 hook via `Collapsed` if wanted.
7. Debris still collides with players/world (not with other debris) — may nudge players; tune after playtest.
8. Crack visuals are colour tint only, on exposed voxels.
9. Gravity abilities (Singularity): only `"Gravity"` damage is supported; pulling voxels/debris needs a defined API (proposal: `arena:detachSphere(pos, radius)` returning freed Parts). Not implemented.
10. Studio Lite compatibility of `PhysicsService` collision groups, `SetNetworkOwner`, etc. unverified.

## 6. Next steps

1. Run the test script in Studio; log results in `docs/TESTING_LOG.md`.
2. AI 1: confirm interface/location; AI 2: confirm damage types and how abilities call `explode`.
3. Measure on a mobile device: part count, frame time per explosion, replication cost.
4. Implement distance-based stability; budgeted processing; Terrain hybrid evaluation.
