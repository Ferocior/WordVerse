# WORDVERSE — ARCHITECTURE

## Status
**v0.1 — PROPOSED by AI 1 (2026-12-07). Nothing below is implemented or tested unless explicitly marked.**
Section 7 lists what needs user approval before other AIs build against these interfaces.

## Architecture Owner
AI 1 — Lead Developer.

## 1. Environment
- Primary development/testing: **Roblox Studio on PC** (environment of record for all test results).
- Secondary: Studio Lite on Android. Lite API compatibility (collision groups, `SetNetworkOwner`, etc.) is **unverified**; do not assume a feature works in Lite until checked.
- Source of truth: GitHub `main`.
- Every TESTING_LOG entry must state which Studio (PC / Lite) it was run in.

## 2. Repository to Studio mapping (PROPOSED)
| Repo path | Roblox location |
|---|---|
| `src/server/` | `ServerScriptService/Server` |
| `src/shared/` | `ReplicatedStorage/Shared` |
| `src/client/` | `StarterPlayer/StarterPlayerScripts/Client` |
| `tests/` | `ServerScriptService/Tests` (never shipped in a published place) |

Sync method: **undecided.** Rojo (needs PC and the Rojo plugin; does not work in Lite) would add a `default.project.json` mirroring the table above. No project file exists yet and none will be added without approval. Until then, scripts are copied into Studio by hand.

## 3. Main Requirements
- Modular Luau code.
- Server-authoritative competitive gameplay.
- Clear client-server separation.
- Multiplayer compatibility.
- Mobile performance.
- Maintainable and reusable systems.

## 4. Proposed Systems (names only; none implemented except Destruction, which is untested)

### Server
MatchService, MatchmakingService, CombatService, AbilityService, DestructionService (+ DestructionManager), WordService, ProgressionService, LexiconService, DataService, ScoringService, WorldEventService.

### Shared
PowerRegistry, WordRegistry, GameConfig, AbilityConfig, SharedTypes, Net (remote definitions).

### Client
UIController, InputController, CameraController, EffectsController, WordSelectionController, LexiconController.

## 5. Conventions (PROPOSED)

### Service lifecycle
Each server service is a ModuleScript returning a table with:
- `Init(services)`: receives the registry table; store references only, no cross-service calls yet.
- `Start()`: begin runtime behavior.

A single bootstrap script (`src/server/Main.server.luau`, **not yet written**) requires every service, calls all `Init`, then all `Start`. Services reach each other only through the registry table, never by requiring each other directly. This keeps load order explicit and avoids circular requires.

### Naming
- Modules/classes: PascalCase. Functions and variables: camelCase. Constants: UPPER_SNAKE_CASE.
- Public methods use `:` on instances; private members are prefixed `_`.
- Stable string IDs: `lower_snake_case` (`hellfire`, `ice_age`, `singularity`). Display names live in the registries, never in logic.

### Networking
- All remotes are created by the server under `ReplicatedStorage/Remotes`, defined in one shared `Net` module (name, direction, payload shape).
- Clients send **intent only** (e.g. slot index, aim direction, word text), never results (damage, hits, rewards, positions of destruction).
- Every server handler must: check `typeof`/range/NaN on all arguments, verify the player is alive and in a valid match state, rate-limit per player, and ignore silently (or log) invalid input.
- The server computes hit detection, damage, cooldowns, eliminations, scoring and destruction.

## 6. Interface Contracts (PROPOSED, for approval)

### Destruction (EXISTS, untested; owner AI 3)
`DestructionManager:explode(worldPos, radiusStuds, power, damageType, source)` returns `{ floorCells, destroyed, fell }`.
- Server-only. It validates arguments but does **not** authorize callers.
- Contract: only `AbilityService` (AI 2) may call it, and only after validating the cast (alive, off cooldown, in range, match active). Radius and power come from server-side ability config, never from client data.
- Destruction does not damage players. Damage from blasts and falling components is applied by `CombatService`. A hook for this is not yet defined (open item).

### Combat and abilities (owner AI 2; to be designed)
- `AbilityService:Activate(player, slotIndex, aimData)` is called from a validated remote handler. It checks cooldown, restrictions and state, then runs the ability on the server.
- `CombatService:ApplyDamage(targetPlayer, amount, sourcePlayer, damageType)` is the only path that reduces health.
- Event: `CombatService.Eliminated(victim, killer, powerId)` consumed by ScoringService/MatchService.
- Per the game design, power switching must not reset cooldowns. Cooldown state is therefore keyed per player per ability, not per equipped slot.

### Words and powers (owner AI 4; to be designed)
- `PowerRegistry.get(powerId)` returns a definition: `{ id, displayName, role, abilities = { primary, secondary, mobility, ultimate } }`.
- `WordRegistry.resolve(rawText)` returns `{ ok = true, powerId }` or `{ ok = false, suggestions = {...} }`. Normalization (case, whitespace) happens inside.
- Discovery and mastery are recorded by `LexiconService` / `ProgressionService`; recognition alone does not record discovery.

### Match (owner AI 5; to be designed)
- `MatchService` exposes a state (`Lobby`, `Running`, `Ended`) and events `StateChanged`, `PlayerSpawned`, `PlayerEliminated`.
- `ScoringService` listens to `Eliminated`; clients only display scores sent by the server.
- Arena reset calls `DestructionManager:reset()` (yields).

### Data (owner AI 4/5; to be designed)
- `DataService` owns all DataStore access. Profiles carry a `schemaVersion`. No other service touches DataStores.

## 7. Decisions Needing Approval
1. Repo-to-Studio mapping in section 2.
2. Sync method: manual copy vs Rojo.
3. Service lifecycle and registry pattern in section 5.
4. The interface contracts in section 6, especially who may call `explode` and how blast damage reaches players.

## 8. Known Risks
- Studio Lite compatibility is unverified.
- Voxel destruction and floor Part count (about 1,340 assumed) are unmeasured; mobile performance is unknown.
- Multiplayer replication of destruction state, including late joiners, is untested.
- No automated test runner; tests are Studio scripts that print PASS/FAIL.

## Confirmed Interfaces
None. Everything above is a proposal until approved.

## DestructionService — AI 3 notes (PROPOSED, not confirmed by AI 1)
- Existing (untested): `src/server/Destruction/{Materials,VoxelGrid,DestructionService}.luau`; API `DestructionService.new(config)`, `arena:explode(pos, radius, power, damageType, source)`, `arena:reset()`, events `Exploded`, `Collapsed`. Server-only; callers (AI 2) must authorize.
- Approved hybrid (2026-12-06), implemented as untested prototype: `StructureGraph` (component-based architecture), `FloorZone` (4-stud craterable annulus), `DestructionManager` (single entry `explode`, protection spheres, `reset`). Debris budget shared via the floor arena. See `docs/MAP_BLUEPRINT.md` s4 and `docs/STAGE3_PROTOTYPE.md`.
