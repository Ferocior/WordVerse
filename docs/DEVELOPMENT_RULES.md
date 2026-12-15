# WORDVERSE — DEVELOPMENT RULES

## General Rules

1. GitHub is the authoritative source of truth.
2. All developers must follow GAME_DESIGN.md.
3. All developers must follow ARCHITECTURE.md once finalized.
4. Do not redesign established mechanics without approval.
5. Do not duplicate another developer's systems.
6. Do not overwrite another developer's files without approval.
7. Inspect existing code before proposing changes.
8. Use consistent Luau naming conventions.
9. Identify dependencies before implementation.
10. Never claim code was tested unless it was actually tested.
11. Distinguish planned, implemented, and tested features.
12. Provide complete modified files.
13. Document bugs and integration problems.
14. Optimize for Roblox multiplayer and mobile performance.
15. Do not assume Studio Lite supports an API without verifying it. Roblox Studio on PC is the environment of record for tests; every test entry states PC or Lite.

## Team Coordination

AI 1 is the lead developer.

Each AI account has a designated responsibility.

Developers must:
- Stay within their assigned responsibilities.
- Coordinate interfaces with Claude 1.
- Report dependencies.
- Report conflicts before modifying shared systems.
- Avoid changing another developer's modules unnecessarily.

## File Ownership

AI 1:
Architecture, integration, shared interfaces, code review.

AI 2:
Combat and ability implementation.

AI 3:
Voxel destruction and structural integrity.

AI 4:
Word recognition, discovery, Lexicon, and mastery.

AI 5:
User interface, matchmaking, scoring, respawning, and match systems.

## Code Requirements

Every code submission must include:
1. File path.
2. Complete file contents.
3. Purpose of the file.
4. Dependencies.
5. Required setup.
6. Testing instructions.
7. Known limitations.

Do not provide incomplete placeholder code unless explicitly requested.

## GitHub Rules

- Use the main branch for the initial simple workflow.
- Read the latest repository before working.
- Do not overwrite newer changes with older copies.
- Keep documentation updated.
- Commit only the files belonging to the assigned task.
- Never claim a change has been committed unless it actually has.

## Testing Rules

Test systems in the actual Roblox environment whenever possible.

If testing is not possible, clearly state that the code is untested.

Never describe an untested prototype as production-ready.

---
# Extended Rules (AI 1, v1.1 — aligned with ARCHITECTURE v1.1, PROPOSED pending approval)
The sections above are unchanged. The sections below add detail; where they overlap, follow the more specific one.

## Status vocabulary
Not Started / In Progress / Implemented (code exists) / Integrated (wired to its neighbours) / Tested (run, with evidence in TESTING_LOG) / Verified in Studio (run in Roblox Studio PC or Lite, stated). Static analysis or headless runs are logged but are *not* "Verified in Studio". Blocked is used as before.

## Detailed File Ownership
"Owns" = may create/edit freely. "Consult" = needs the owner's approval. Everything not listed → AI 1 decides.

| Path | Owner | Notes |
|---|---|---|
| `docs/ARCHITECTURE.md`, `DEVELOPMENT_RULES.md`, `AUDIT.md` | AI 1 | Others propose changes via TASK_BOARD "Requests". |
| `docs/GAME_DESIGN.md` | User (approval) | Changes only with user approval. |
| `docs/PROJECT_STATUS.md`, `TASK_BOARD.md`, `TESTING_LOG.md` | AI 1 (structure) | Each AI edits **only its own section** (headed `AI n — …`). |
| `docs/MAP_BLUEPRINT.md`, `DESTRUCTION*.md`, `STAGE3_PROTOTYPE.md` | AI 3 | |
| `src/shared/Types.luau`, `GameConfig.luau`, `Net.luau` | AI 1 | Others request additions; may add a *clearly marked section* of their own tunables in `GameConfig` after notifying AI 1. |
| `src/shared/PowerRegistry.luau`, `AbilityConfig.luau` | AI 2 | Gameplay numbers, kits. |
| `src/shared/WordRegistry.luau` | AI 4 | Words, aliases, `PowerMeta`. |
| `src/server/Main.server.luau`, `src/server/Core/**` | AI 1 | Bootstrap, event bus. |
| `src/server/Destruction/**`, `tests/Destruction/**` | AI 3 | Sibling-require layout must be preserved. |
| `src/server/Combat/**`, `tests/Combat/**` | AI 2 | Combat, Ability, Loadout services. |
| `src/server/Words/**`, `src/server/Data/**`, `tests/Words/**` | AI 4 | Word, Lexicon, Progression, Data services. Profile schema changes: consult AI 1. |
| `src/server/Match/**`, `tests/Match/**` | AI 5 | Match, Scoring, Matchmaking. |
| `src/client/**` | AI 5 (UI, input, camera); AI 2 owns `src/client/Combat/**` (FX/HUD for abilities); AI 4 owns `src/client/Words/**` (word-entry/Lexicon UI logic, UI shell by AI 5) | Clients render and send intent only. |
| `README.md`, `src/*/README.md`, `tests/README.md` | AI 1 | |

Cross-owner changes: (1) stop, (2) list affected files and the reason in TASK_BOARD "Requests", (3) the owner (or AI 1 for owner-less files) makes or approves the edit, (4) existing behaviour preserved, (5) consumers notified. AI 1 may make a minimal compatibility edit to another AI's file only to unblock integration, and must log it under "Integration edits" in TASK_BOARD.

## Coding Standards (Luau)
- `--!strict` on new modules where practical; type annotations on public functions; exported types in `Shared/Types`.
- Naming: modules/classes `PascalCase`; functions/variables `camelCase`; constants `UPPER_SNAKE`; private members prefixed `_`; Remotes `Domain_Action`; events past tense (`PlayerEliminated`) or `…Changed`; stable string IDs `lower_snake_case` (`hellfire`, `ice_age`) with display names only in registries.
- One system per module; no script > ~500 lines without a reason; no unrelated systems in one script.
- Tunables in config modules, not literals. No magic numbers for gameplay.
- Services follow the `Init(services)` / `Start()` shape (ARCHITECTURE §4.0); no work at require time; no cross-service `require` by path (use the `services` registry, looked up at call time).
- Error handling: validate inputs at public boundaries (type, NaN, range); return `nil`/`false, reason` for rejected input — do not `error()` on player-driven input; use `pcall` around Roblox services of unverified availability.
- Connections: every `:Connect` is stored and disconnected on teardown; per-player state cleared on `PlayerRemoving` and match-scoped state on `MatchReset`.
- Server authority: the client never supplies damage, hit results, time, other players' state, or unvalidated ids. All Remote handlers go through `Net.bind` validation + rate limits.
- Performance: no per-frame loops over all players × all parts; prefer events; cap debris/effects; no unbounded loops; mobile budgets in ARCHITECTURE §8.
- Sync is **Rojo** (`default.project.json`, approved). No other third-party libraries or sync tooling without AI 1 approval and user sign-off.
- File suffixes decide the class under Rojo: `*.server.luau` Script, `*.client.luau` LocalScript, plain `*.luau` ModuleScript. Do not keep a ModuleScript and a Script with the same name in one folder. Every `*.server.luau` under `tests/` runs on every Play, so tests must not depend on or disturb each other; locate other systems via the `services` registry or sibling `script.Parent` paths, never `ServerScriptService.<Folder>` (the code lives under `ServerScriptService/Server`).
- **Dependency gates (`docs/DEPENDENCY_GATES.md`):** read it before every task. If the task needs an important detail from another AI that is not yet available (gate WAITING), reject only that part with the BLOCKED reply, mark it Blocked in TASK_BOARD, keep working on everything else, and never guess or fake the missing piece. Providers open a gate only when its Done check passes on `main`.
- Adding `GameConfig` values: AI 1 owns the file; other AIs may add a clearly marked block of their own tunables after notifying AI 1 (no combat-, word- or match-private constants elsewhere).
- Comments: file header (purpose, owner, dependencies, status line `Implemented / UNTESTED`), then only non-obvious logic.

## Integration Review Checklist (AI 1 applies before marking "Integrated")
Matches ARCHITECTURE contract · server-authoritative · inputs validated · no duplicated system · no new cross-AI coupling · cleanup on teardown/reset · mobile budget respected · docs and status updated.
