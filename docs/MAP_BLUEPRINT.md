# WORDVERSE — CELESTIAL COLOSSEUM MASTER BLUEPRINT (AI 3)

Version 1.0 (Stage 2). Status: **DESIGN ONLY. Nothing here is built, run or tested.**
Sources: user decisions of 2026-12-06 (authoritative), blueprint image (appearance), `ArenaBuilder v4` pasted excerpt (reference only; incomplete, not in repo).

## 0. Confirmed decisions (authoritative, not to be changed without approval)

1. Arena layout radii are the **v4** values: platform 0–90, inner steps 90–100, walkway 100–150, spawn pads r=125, outer wall 150–156. These are *layout* dimensions, **not** a map limit.
2. Destructible: pillars, statues, bridges, tower bases and upper sections, staircases, platform edges, structural supports. Decorative/indestructible: crystals, fountains, lamp posts, waterfalls, small ornaments, non-structural lighting. Tower collapse must respect structural integrity.
3. Floor: protected centre r 0–20; **destructible combat floor r 20–85**; protected transition r 85–100. Centre must stay intact.
4. v4 is reference only; the map is built from scratch.
5. No maximum map size. Overall scale is chosen here for composition/gameplay/performance (section 3).
6. **Override 2026-12-11 (user): everything in the playable arena is destructible EXCEPT THE GROUND**, so players never fall into the void and die in a loop. This supersedes the earlier "decorative / non-destructible" list: fountains, lamp posts, crystals, banners, trees, wall segments, waterfalls (tied to their spout: removed when the spout breaks), ornaments etc. become breakable StructureGraph components. Indestructible: the walkway, steps, centrepiece base discs, spawn pads, the floor zone's Footing layer + pit disc (craters are one tile layer deep, never through to the void), the invisible boundary + roof. Distant scenery (floating islands, mountains, clouds) is out of reach and stays non-destructible. Known consequence: bridges and elevated platforms can collapse under players (environmental elimination).

## 1. Coordinate system and formulas

- Origin (0,0,0) = arena centre. Y up. **N = −Z, S = +Z, E = +X, W = −X.**
- Angle θ is measured from +X toward +Z (so E=0°, S=90°, W=180°, N=270°).
- `ringPos(r, θ, y) = Vector3.new(r·cosθ, y, r·sinθ)`
- `ringCF(r, θ, y) = CFrame.lookAt(ringPos(r,θ,y), ringPos(r+1,θ,y))` → local −Z points outward, local X is tangent.
- Gateways at θc ∈ {0°(E), 90°(S), 180°(W), 270°(N)}.
- Elevation datums: platform top **Y = +1.4**; walkway/steps base **Y = 0**; bridges **Y = +30**; tower tops **Y = +60**; forecourts **Y = −14**; understructure **Y = −20**; floating islands up to **+260**.

## 2. Arena layout (playable core, r ≤ 156)

| Zone | Radii | Top Y | Build | Destruction |
|---|---|---|---|---|
| Centrepiece | 0–20 | +1.4 (pedestal to +6) | static Parts, gold/cyan inlay rings; neon beam (1 Part + 1 light, decorative) | **Protected, intact** |
| **Combat floor** | **20–85** | +1.4 | **Voxel zone "FloorZone"** (section 5) | **Craterable** |
| Transition | 85–90 | +1.4 | static, gold inlay ring | Protected |
| Inner steps | 90–100 | +0.7 (90–95), 0 (95–100) | 2 stacked disc rings, static | Protected |
| Outer walkway | 100–150 | 0 | one base disc r=150 + decorative tile rings (non-colliding) | Static ground (indestructible) |
| Spawn pads | r=125, θ = 15° + 30°·k, k=0..11 (12 pads) | 0 | disc r=8 + cyan ring; protection sphere r=14 | Protected (structures within 14 of pad centres are excluded; verified ≥33 studs from any pillar/statue below) |
| Outer wall | 150–156 | 0 → +22 | 48 arc segments: `chord = 2·153·sin(π/48) ≈ 20.0`, thick 6, height 22; skip segments within ±6.5° of each θc | Static, indestructible (boundary) |
| Gateway openings | at θc, width 24 | — | wall gaps | — |

**Floor ragged edge.** A circular annulus cannot be matched exactly by square voxels. See section 5 and approval item A2.

### 2.1 Structure placement (all positions are formulas)

| Structure | Count | Placement | Elevation | Size (studs) | Material / colour | Purpose |
|---|---|---|---|---|---|---|
| Pillars (outer) | 8 | r=140, θ=30°·k, k ∈ {1,2,4,5,7,8,10,11} | 0 | plinth 9×9×3, shaft Ø4.6 × 28, capital 8.6×8.6×3 → ~38 tall | Marble (white) + Royal Blue shaft bands; gold trim (decor) | Cover, sightline control |
| Pillars (inner corner) | 4 | r=106, θ=45°+90°·k | 0 | same | same | Cover at platform corners |
| Statues | 8 (4 angel, 4 guardian, alternating) | r=112, θ=30°·k, same k set as outer pillars, facing centre | 0 | pedestal 7×7×4.8, figure ~19 tall, wings span 21 | Marble white; gold trim | Cover, landmarks |
| Gate towers | 8 (2 per gateway) | r=153, θ = θc ± 9° (≈24 studs from gate axis) | 0 → +60 | footprint 16×16, height 60 | Marble + Royal Blue; gold crown; crystal tip (decor) | Landmarks, bridge anchors, vertical play |
| Wall stairs (E/W) | 4 | arc along r=143 from θc±40° (Y=0) to θc±6° (Y=+30): arc ≈ 85 studs, 60 steps (rise 0.5, run ≈1.41), width 10 | 0 → +30 | — | Marble | Access to bridge level |
| Grand stairs (N/S) | 2 | width 36 (flares from 24 at gate), 28 steps rise 0.5 run 2, from r=156 (Y=0) to r=212 (Y=−14) | 0 → −14 | — | White marble, gold nosing | Entrances |
| Forecourts (N/S) | 2 | disc Ø80 centred r=232 | −14 | — | Marble, blue inlay | Spill-over combat area, 2 fountains (decor) |
| Bridges (E/W) | 2 | from gate landing r=150 to end tower r=230, deck width 14, length 80 | +30 | 8 deck segments (10 long), pylons at r=185 and r=215 | Marble deck, gold rails | Elevated lane |
| End towers (E/W) | 2 | r=240, θc | −30 → +60 | footprint 22×22, height 90 (base at Y=−30 on a floating rock) | Marble + Royal Blue | Bridge anchor, landmark |
| Lamp posts | 8 | r=128, θ=30°·k, k ∉ {0,3,6,9} (8 lamps between pads, none at gateways) | 0 | 8.3 tall | Gold + cyan | Lighting, **decorative** |
| Banners | 16 | on wall inner face, between lamps | +10 | 4×9 | Royal Blue + gold | **decorative** |

Spacing check (law of cosines): pad (125,15°) to pillar (140,30°) = 37.7; pad to statue (112,30°) = 33.5 → both outside the 14-stud pad protection.

Barrier (invisible, 120 tall, thickness 2.5): 64-segment polygon at **r=262** from Y=−20 up, plus a cap above Y=+100; encloses arena + gateway wings. Nothing playable lies beyond it (approval item A4).

## 3. Overall map dimensions (proposal, no hard maximum)

| Layer | Radius from centre | Altitude (Y) | Notes |
|---|---|---|---|
| Playable core (arena) | 0–156 | −20…+60 | section 2 |
| Gateway wings | 156–262 | −30…+90 | forecourts, bridges, end towers |
| Floating islands (14) | 320–800 | +20…+260 | Ø60–220; ≈40 Parts each (stacked cylinders/wedges), CanCollide/CanQuery/CanTouch off |
| Distant mountains (10) | 900–1,800 | base +50…+250, height 300–700 | wide cone stacks, ≈25 Parts each |
| Clouds (20) | 500–2,200 | +150…+500 | flat neon-white cylinders, no shadows |
| Sky | — | — | Atmosphere + Sky + Bloom/ColorCorrection, bright blue gradient |

Overall scenery diameter ≈ 4,400 studs; free to grow. Individual Parts must stay ≤ 2,048 studs per axis. Rendering at these distances needs StreamingEnabled/persistent scenery models and fog tuning — **unverified in Studio**.

Palette (image hex + brief): Royal Blue #1E3A8A, Deep Blue #0B1E3F, White Marble #F3F4F6, Gold #FBBF24, Electric Cyan #22D3EE, Turquoise #2DD4BF, Emerald #10B981 / #22C55E, Pink #EC4899, Coral #FB7185, Violet #A855F7 (**accents only**).

## 4. Destruction architecture for the map (requires approval — item A1)

**Technical limitation found.** Voxelizing the architecture with the existing per-voxel-Part renderer gives roughly: pillars ≈ 56 Parts ×12, gate towers ≈ 185 ×8 (at 4-stud voxels), statues ≈ 120 ×8, bridges and stairs more — on the order of **5,000+ gameplay Parts** on top of the floor. That exceeds a sensible mobile budget, and 3–4-stud cubes would also destroy the curved/fluted look.

**Proposal: hybrid.**
- **Voxel grid (existing, preserved)** — used for the **FloorZone only**, where free-form craters matter.
- **StructureGraph (new module, additive)** — for authored architecture: each structure is a graph of **components** (a Part/Model with material, HP, support edges). It **reuses `Materials` (durability/multipliers) and the debris budget**; it does not create a second durability system.
  - Component fields: `id, part, material, hp, supports = {ids|"ground"}, maxReach, decor = {Parts}`.
  - Explosion: distance-to-component falloff × material multiplier (same formula as voxel `damageSphere`).
  - Component destroyed → ≤4 pooled fragment Parts (budgeted); components that lose support fall (primary Part only becomes debris; decor Parts are removed).
  - Structural integrity = BFS from `ground` nodes. Edge cost: vertical 1, horizontal `material.horizontalCost`; a node falls when cost > `maxReach`. This also provides the **cantilever rule** the voxel connectivity model lacks (bridges).
- Both modules feed one **DestructionManager**: shared debris cap (default 64 active), protection spheres (spawn pads), `explode(pos, radius, power, type, source)` fan-out to FloorZone + structures in range, `resetAll()`, `getStats()`. Existing `Arena:explode` API unchanged.

### 4.1 Structure → destruction mapping

| Structure | Components (≈) | Support relations | Behaviour |
|---|---|---|---|
| Pillar (×12) | Plinth, 4 shaft sections, capital = 6 | stacked: each supported by the one below; plinth → ground | Break a lower section → everything above falls; debris capped |
| Statue (×8) | pedestal×2, legs, robe, shoulders, head, 2 arms, wings×4 (angel) / shield, sword, pauldrons (guardian) ≈ 14–16 | pedestal → ground; torso chain above; limbs/wings hang from torso | Individual pieces break off; destroyed pedestal topples the statue |
| Gate tower (×8) | base ×4 corner/face chunks, shaft ×6, upper chamber ×4 ≈ 14 | upper stacked on shaft on base; base chunks all → ground | Destroy a base chunk: if remaining chunks still carry the load (≥2 of 4 intact) tower stands; otherwise shaft/upper fall |
| Bridge (×2) | 8 deck segments, 2 pylons (3 sections each), 2 abutments, end tower | deck seg supported by pylon/abutment/tower or by neighbour within `maxReach` (cantilever ≈ 2 segments) | Destroy a pylon → neighbouring segments beyond reach collapse |
| Grand/wall stairs | flights of 4–5 steps as one component + side walls | each flight → ground; side walls support none | Flights break individually (no gameplay-critical collapse) |
| Floor edge | outermost voxel ring of FloorZone (r ≈ 78–85) | part of the grid | Craters can reach the edge; see A3 |
| Spawn pads, centrepiece, wall, walkway | static | — | Never damaged |

Component budget: pillars ≈ 72 + statues ≈ 120 + towers ≈ 112 + bridges/end towers ≈ 70 + stairs ≈ 70 ≈ **450 collidable Parts**.

## 5. FloorZone (voxel) specification

- Zone: annulus r 20–85 on the platform, top Y=+1.4. Area = π(85²−20²) = **21,440 studs²**.
- Voxel size options (top-layer Parts ≈ area/size²): 3 studs ≈ 2,380; **4 studs ≈ 1,340 (recommended)**; 5 studs ≈ 860.
- Layers: 1 destructible tile layer (Y −2.6…+1.4) over an **invisible Footing layer** (anchor, indestructible, no Part) and one static dark "pit" disc r=85 at Y=−2.6 so craters show a clean pit floor (no extra Parts).
- Grid bounding box 43×43 cells (4-stud); only cells whose **centre** lies in 20 ≤ r ≤ 85 are filled.
- Ragged edge: cell corners deviate from the circle by up to ≈2.8 studs. Hidden by raised gold inlay rings (r 19–22 and r 83–86, decorative, 0.2 high). Static centre disc and static transition ring each extend 3 studs into the zone, 0.08 below tile tops, so no gaps show.
- Patterned floor: tile material variants (white, blue, deep blue, gold, cyan marble) chosen by ring radius and checker parity → **new material IDs** that share `Marble` durability (extension of `Materials`).
- Protection: cells outside 20–85 do not exist; centrepiece and transition are static Parts. Nothing in the zone is protected, except optional match-event rules.
- Reset: existing `reset()` (snapshot). Target time TBD by measurement (~1,340 Parts ≈ 4 frames at 400/frame).
- Optimization path (Stage 8): merge row runs of identical tiles into single Parts; second tile layer only if craters feel too shallow.

## 6. Object hierarchy

```
Workspace
└─ Arena (Folder)
   ├─ Static (Folder)            -- centrepiece, rings, walkway, pads, wall, stairs, forecourts, pit disc
   ├─ FloorZone (Folder)         -- voxel Parts (DestructionManager-owned)
   ├─ Structures (Folder)        -- one Model per structure: Pillar_##, Statue_##, GateTower_##, Bridge_E/W, Stairs_*
   │   └─ <Structure>/ { Components/<id> (Model: primary Part + decor), Decor/ }
   ├─ Decor (Folder)             -- lamps, banners, fountains, crystals (non-colliding)
   ├─ Barriers (Folder)          -- invisible barrier polygon
   ├─ SpawnPads (Folder)         -- attribute-tagged, 12 pads
   └─ Scenery (Folder)           -- floating islands, mountains, clouds, waterfalls (CanCollide/CanQuery/CanTouch off)
```
Attributes: `DestructibleStructure=true`, `Material`, `Hp` on component Parts; spawn pads `SpawnPad=true`, `ProtectionRadius=14`.

## 7. Budgets and rules

- Gameplay Parts target: FloorZone ≈ 1,340 + structures ≈ 450 + static ≈ 400 → **≈ 2,200 collidable** (target ≤ 3,000 on mobile).
- Scenery ≤ ~1,500 Parts, anchored, non-colliding, no shadows; ParticleEmitters only on waterfalls (≤ 8) and centrepiece; PointLights ≤ 20 (Shadows off).
- Physics: ≤ 64 active debris (shared). Debris collision group `WVDebris` (no debris↔debris).
- All destruction server-authoritative; clients receive Instance changes only; `explode` callers (AI 2) must validate.
- **Never mark anything Tested without a real Studio run.**

## 8. Items requiring approval (do not proceed to Stage 3 geometry until answered)

- **A1 — Hybrid destruction.** Voxel grid for the floor only; new StructureGraph (component/chunk) module for architecture, justified in section 4. Existing voxel code is preserved and reused. Approve?
- **A2 — Floor voxel size 4 studs (≈1,340 Parts) with ≤2.8-stud ragged edge hidden by inlay rings.** 3 studs costs ≈2,380 Parts. Approve 4?
- **A3 — "Platform edges destructible" vs "transition 85–100 protected".** Interpreted as: the *outer ring of the destructible floor zone* (r ≈ 78–85) is the destructible platform edge; r 85–100 stays protected. Correct?
- **A4 — Playable footprint.** Combat may use the gateway wings (N/S forecourts, E/W bridges and end towers) inside a barrier at r=262; E/W bridges (Y=+30) are reached by arc stairs along the inner wall. Correct, or should the wings be spectator-only scenery?
