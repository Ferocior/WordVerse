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
15. Do not assume Studio Lite supports an API without verifying it.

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

