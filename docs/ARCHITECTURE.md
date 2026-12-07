# WORDVERSE — ARCHITECTURE

## Status
Initial proposal. Architecture has not yet been finalized or implemented.

## Architecture Owner
AI 1 — Lead Developer.

## Main Requirements
- Modular Luau code.
- Server-authoritative competitive gameplay.
- Clear client-server separation.
- Multiplayer compatibility.
- Mobile performance.
- Compatibility with the actual development environment.
- Maintainable and reusable systems.

## Proposed Systems

### Server Systems
- MatchService
- MatchmakingService
- CombatService
- AbilityService
- DestructionService
- WordService
- ProgressionService
- LexiconService
- DataService
- ScoringService
- WorldEventService

### Shared Systems
- PowerRegistry
- WordRegistry
- GameConfig
- AbilityConfig
- SharedTypes

### Client Systems
- UIController
- InputController
- CameraController
- EffectsController
- WordSelectionController
- LexiconController

These are proposed names, not confirmed implementations.

## System Responsibilities

### CombatService
Handles validated combat, damage, health, and eliminations.

### AbilityService
Handles ability activation, cooldowns, targeting, and restrictions.

### DestructionService
Handles voxel destruction, structural integrity, and environmental changes.

### WordService
Handles word recognition, normalization, and aliases.

### ProgressionService
Handles player progression and mastery.

### LexiconService
Handles permanent discovered-word collections.

### DataService
Handles saving and loading player data.

### ScoringService
Handles match scores and victory calculations.

### MatchService
Handles match lifecycle, players, timers, respawning, and results.

## Networking Rules

- The server validates competitive actions.
- The client must not decide its own damage.
- The client must not independently award eliminations or rewards.
- Remote events must validate player input.
- Prevent exploit-prone client-authoritative systems.

## Integration Requirements

Before implementing a system:
1. Inspect the existing repository.
2. Read this architecture document.
3. Identify dependencies.
4. Confirm interfaces with the lead developer.
5. Avoid duplicating existing systems.
6. Document changes.

## Confirmed Interfaces
None yet.

## Technical Decisions
To be established by Claude 1 after inspecting the actual environment and repository.

## Important
Do not claim a system exists simply because it is listed here.

Update this document when architecture decisions are finalized.


## DestructionService — AI 3 notes (PROPOSED, not confirmed by AI 1)
- Existing (untested): `src/server/Destruction/{Materials,VoxelGrid,DestructionService}.luau`; API `DestructionService.new(config)`, `arena:explode(pos, radius, power, damageType, source)`, `arena:reset()`, events `Exploded`, `Collapsed`. Server-only; callers (AI 2) must authorize.
- Approved hybrid (2026-12-06), implemented as untested prototype: `StructureGraph` (component-based architecture), `FloorZone` (4-stud craterable annulus), `DestructionManager` (single entry `explode`, protection spheres, `reset`). Debris budget shared via the floor arena. See `docs/MAP_BLUEPRINT.md` s4 and `docs/STAGE3_PROTOTYPE.md`.
