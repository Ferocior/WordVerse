# WORDVERSE

WORDVERSE is a multiplayer Roblox arena fighting game built around words and supernatural abilities.

Players discover words, turn them into powers, fight other players, destroy the environment, and build a permanent collection of abilities through experimentation and mastery.

## Core Features

- Word-based power discovery
- Multiple equipped powers
- Real-time power switching
- Destructible voxel arenas
- Multiplayer combat
- Respawning during matches
- Permanent word collection
- Individual power mastery
- Challenges and experimentation

## Development

Platform: Roblox  
Language: Luau  
Current development environment: Roblox Studio on PC (primary) + Studio Lite on Android (secondary)  
Repository: GitHub

## Studio Sync (Rojo, PC only)

`default.project.json` maps the repo into Studio (see `docs/ARCHITECTURE.md` §2): `src/server` → `ServerScriptService/Server`, `src/shared` → `ReplicatedStorage/Shared`, `src/client` → `StarterPlayerScripts/Client`, `tests` → `ServerScriptService/Tests`.

1. Install Rojo 7.x and its Studio plugin.
2. In the repo root run `rojo serve`, then press Connect in the Studio Rojo plugin.
3. Studio Lite cannot use Rojo; copy scripts by hand there.

Status: the project file builds with `rojo build`; live sync in Studio is untested. Known path problems in AI 3's scripts are tracked in `docs/TASK_BOARD.md` (R4).

## Development Priorities

1. Build a playable combat prototype.
2. Implement three initial powers.
3. Prototype voxel destruction.
4. Develop word selection and discovery.
5. Add progression and persistence.
6. Expand content and polish.

## Project Rules

- Follow the documentation in `docs/`.
- Do not redesign established mechanics without approval.
- Do not claim something works unless it has been tested.
- Prioritize performance and multiplayer stability.
