# WORDVERSE — TASK BOARD

## Current Phase
Phase 1 — Playable Prototype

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
- Repository audit: Implemented (reported in chat; findings summarized in docs/PROJECT_STATUS.md).
- Architecture v0.1 (docs/ARCHITECTURE.md): In Progress, awaiting user approval of section 7.
- Bootstrap (`Main.server.luau`), shared `Net` module, interface stubs: Not Started (blocked on approval).
- Studio Lite compatibility check: Not Started.
- Blocking other AIs: AI 2, 4 and 5 should wait for approved interfaces before implementing shared contracts.
