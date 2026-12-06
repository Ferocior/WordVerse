# WORDVERSE — DESTRUCTION IMPLEMENTATION AUDIT (AI 3, Stage 1)

Audited commit: `c04812d`. Audit method: code reading only. **No Luau runtime was available and nothing has ever been run in Roblox, so every "Implemented" below means "code exists", not "works".** Nothing was modified in this stage.

## 1. File inventory (all AI 3, all added in `c04812d`)

| File | Lines | Role |
|---|---|---|
| `src/server/Destruction/Materials.luau` | 100 | Material data (HP, damage-type multipliers, anchor/indestructible, crystal shatter) |
| `src/server/Destruction/VoxelGrid.luau` | 311 | Pure data grid: damage, crystal chain, protection, structural integrity, snapshot/restore |
| `src/server/Destruction/DestructionService.luau` | 416 | Server arena: renders surface Parts, `explode`, collapse release, debris cap/pool, reset, events |
| `tests/Destruction/DestructionPrototypeTest.server.luau` | 231 | 20+ unit checks and an integration arena (never run) |
| `docs/DESTRUCTION.md` | — | Architecture decision record |

No other AI has committed any code. The repo contains no map, no `ArenaBuilder`, no combat code, no shared config. The `ArenaBuilder v4` script and the blueprint image exist only in chat; they are not in the repo.

## 2. Current architecture

Hybrid: **authoritative voxel grid (data) + Part-per-exposed-voxel view**. One `Arena` object = one axis-aligned grid with one `voxelSize`, one folder, one debris budget, one snapshot. The origin is a `Vector3` (no rotation).

Flow of `arena:explode(pos, radius, power, type, source)`: clamp/NaN-guard → `grid:damageSphere` (HP falloff × material multiplier, crystal chain) → destroyed voxels' Parts become capped debris or return to the pool → `grid:findUnsupported` (BFS to Bedrock from neighbours of destroyed cells) → floating components removed from the grid immediately, Parts released after 0.35 s → newly exposed neighbours get Parts → exposed Parts tinted by damage → `Exploded` event.

## 3. Answers to the ten questions

| # | Question | Answer |
|---|---|---|
| 1 | Systems implemented | Voxel damage, materials, structural connectivity, debris cap/pool, protection boxes, snapshot reset, events. |
| 2 | How it works | Section 2. |
| 3 | Voxels/chunks/Parts | Voxel grid for state; one Part per *exposed* voxel for rendering. No chunk objects, no meshing. |
| 4 | Identifying destructibles | **Only by writing material IDs into the grid** (`fillBox`). There is no way to convert existing Parts/Models into voxels, no tags, no naming convention. |
| 5 | Material durability | `Materials.Defs`: per-voxel `maxHp`, `multipliers[damageType]`, `defaultMultiplier`, `anchor`, `indestructible`, `shatter`. |
| 6 | Structural integrity | Pure connectivity to an `anchor` material. Bridge anchored at one end stays up. No load/span rules. |
| 7 | Debris | Destroyed voxel Parts → unanchored debris (shrunk to 0.7×, own collision group, server-owned, lifetime ≈ 3.5–6.5 s) while under `maxDebris`; otherwise recycled. Collapsed components get sampled to the remaining budget. |
| 8 | Replication | Implicit: server creates/destroys Part Instances and Roblox replicates them. No custom remotes. Late joiners should see current state because the Instances are the state. **Unverified.** |
| 9 | Server-authoritative | Yes by construction (server-only module, no remotes). `explode` validates types, clamps and NaN-guards but **does not authorize callers**. |
| 10 | Arena restore | `arena:reset()`: epoch bump (cancels pending collapses), recycle all Parts, `grid:restore()` from snapshot, re-render in 400-Part batches. |

## 4. Feature classification

Legend: **I** = Implemented (code exists), **P** = Partial, **N** = Not implemented, **U** = Untested, **M** = Requires modification for the Celestial Colosseum.

| Feature | Status |
|---|---|
| Sphere/explosion damage with falloff | I, U |
| Material durability and damage-type multipliers | I, U |
| Materials: Wood, Stone, Metal, Crystal, Arcane, Bedrock | I, U |
| **Marble** material (new brief) | N, **M** |
| Crystal chain-shatter | I, U |
| Protected zones (box) | I, U |
| Structural collapse (connectivity) | I, U; P (no cantilever/span rule) |
| Debris cap, pooling, lifetime | I, U; **M** (cap is per arena, not global) |
| Arena reset / snapshot | I, U |
| Server authority | I (by design), U |
| Replication / late-join consistency | P, U (implicit only) |
| Mobile performance | N (never measured) |
| Multiplayer test | N |
| Per-zone rotation (gateways/towers are rotated) | N, **M** |
| **Voxelizing existing Parts/curved shapes** (cylinders, balls, wedges) | N, **M** |
| Voxel size variety in one map (floor vs props) | P (one size per arena object), **M** (shared debris, cross-grid support) |
| Support across grids (pillar standing on a craterable floor) | N, **M** |
| Statue "breaks into smaller components" | N, **M** (voxel statue would shatter to cubes, not components) |
| Combat hook for falling debris damage | N (`Collapsed` event only) |
| Gravity/Singularity interaction | N (`"Gravity"` damage type only) |
| Budgeted/queued explosion processing | N |
| Authorization/rate-limit of `explode` callers | N (AI 2 responsibility) |

## 5. Known problems found by reading (not by running)

1. **Cannot consume the map.** There is no voxelization path; the Colosseum is built from Parts, so the destruction system cannot make any of it destructible today.
2. **Axis-aligned only.** `origin` has no rotation, so the rotated gateways/towers/bridges (and anything on a circle) need either per-zone rotated frames or axis-aligned placement.
3. **Debris budget is per arena.** Several zone arenas would multiply the cap (e.g. 8 zones × 64 = 512 physics Parts). Needs one shared budget.
4. **Parts for a pending collapse stay in `self.parts` for 0.35 s** after their cells leave the grid (intentional, but `getStats().parts` is briefly inconsistent with `solidCells`).
5. **`findUnsupported` allocates** (`table.clone` per seed). Fine for prototype, wasteful for large blasts.
6. **Overflow fallback keeps big structures standing** (searches > 4000 cells are treated as supported).
7. **Reset yields** (~400 Parts/frame) so it is not instantaneous; the match system must wait for it.
8. **Debris collides with players** (not with other debris). Possible shoving/blocking.
9. `isExposed` treats the grid's side/top boundary as exposed and the bottom as hidden — correct for a floor slab, wrong for a free-floating zone placed mid-air (bottom face would be missing).
10. Test script's pass/fail expectations are hand-derived; a wrong expectation is as likely as a wrong implementation until it is run.

## 6. Integration requirements from the new brief

- A zone/volume model: several arenas (each with its own origin, rotation, voxel size) coordinated by one manager (shared debris budget, one `resetAll`, one stats call).
- `voxelizePart` / `voxelizeModel`: shape-aware cell sampling (Block, Cylinder, Ball, rotated) → grid + material; original Part removed, voxel Parts rendered in its place.
- Marble material; Bedrock footings so structures anchor to the indestructible platform/ground.
- Chunk-level "breakable component" mode for statues (a few large pieces instead of hundreds of cubes), or a fixed low-resolution voxelization for statues.
- Floor design: the 90-stud-radius platform is ~2,800 exposed Parts at 3-stud voxels. The floor must be limited to a destructible layer/zone, use larger voxels, or move to a Terrain/EditableMesh hybrid (needs a feasibility check in Studio).
- Hooks for AI 2: `explode` caller authorization, `Collapsed` damage, Singularity.

## 7. Conflicts that need AI 1 / user decision before Stage 2

1. **Radii disagree.** Brief: walkway 100–125, architecture 125–150, perimeter 150–165. `ArenaBuilder v4` and the blueprint image: walkway 100–150, spawn pads at 125, wall 150–156. Which is authoritative?
2. **Which structures are destructible.** Blueprint image: pillars, statues, bridges, tower bases/tops, stairs, platform edges, trees' neighbours *destructible*; crystals, fountains, lamp posts, waterfalls *decorative*. `ArenaBuilder v4` marked lamp posts and fountains as breakable. Assumption for Stage 2: **the image blueprint wins** unless told otherwise.
3. **Floor destruction scope.** Whole platform or a designated craterable ring/zone? This is the largest performance lever.
4. **Where the map code lives.** The v4 script was pasted truncated (ends inside `makeFountain`) and is not in the repo. The new map is "from scratch", so v4 is reference only — please confirm.
5. **Palette.** v4 is navy/violet heavy; the new brief wants bright royal blue, white marble, gold, cyan/turquoise/emerald, pink/coral with violet only as accents.

## 8. Required modifications (smallest set)

1. Add `Marble` to `Materials` (additive).
2. `DestructionService`: accept an optional origin `CFrame` (rotation) — additive; default identical to today.
3. New module `Voxelizer.luau` (new file; no existing file rewritten).
4. New module `DestructionManager.luau`: owns zones, shared debris budget, `resetAll`. Existing `Arena` API unchanged.
5. Everything else preserved as is.

## 9. Preservation statement

All existing files remain. Any later change will be additive or minimal, listed in `docs/DESTRUCTION.md` under a "Changes since audit" heading, and marked untested until run in Studio.
