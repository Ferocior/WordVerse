# WORDVERSE — DEPENDENCY GATES

Owner: AI 1. Version 1.0 — 2026-12-15. Every AI reads this file before starting work (DEVELOPMENT_RULES, "Dependency gates").

**Purpose:** stop AIs from guessing or building on missing pieces. If your task needs an important detail that another AI has not produced yet, you **reject the task (or the dependent part of it)** until that gate is READY. Gates are deliberately rare: they cover only hard dependencies, not conveniences.

## 1. Is it a gate? (all three must be true)
1. The detail (name, signature, value, file, decision, test result) is **not** already available in a Confirmed contract (`ARCHITECTURE.md` §4–§7, §16), in code on `main`, or in a documented default.
2. You **cannot proceed with a documented default** without a real risk of rework or of breaking another AI's system.
3. Only the provider can supply it.
If any answer is no, it is **not** a gate: proceed, use the default or contract, and note the assumption in TASK_BOARD. Do not block on "would be easier if", polish, or optional features.

## 2. What you must do when a gate is WAITING
1. **Reject only the dependent part**, with this reply (copy it):
   `BLOCKED — G-xx: need <artifact/detail> from <AI n / User>. Not starting: <dependent work>. Can do meanwhile: <list>.`
2. Set that task to **Blocked (G-xx)** in TASK_BOARD.
3. **Do not** guess the missing detail, invent a fake of it that looks real, or edit the provider's files.
4. **Keep working** on everything not covered by the gate: design docs, Instance-free logic, headless tests, code against Confirmed contracts, other tasks.
5. If a request comes from the user or another AI and touches a WAITING gate, answer with the BLOCKED reply instead of partial or guessed work.

## 3. What the provider must do
Build the artifact, meet the **Done check**, push to `main`, then set the gate to `READY (commit, date)` in this file. **Chat claims do not open a gate: the Done check must pass on `main`.** AI 1 audits gates and reopens any that were marked READY falsely. Provider work on a gate has priority over new features.

## 4. Rules for the gate list
- Any AI may propose a gate; **AI 1 approves** (prevents over-blocking). Each gate has one requester set, one provider, and an objective Done check.
- **No cycles.** AI 1 checks; if two AIs would wait on each other, AI 1 splits the dependency or defines the contract.
- **Waiver:** if a gate has waited past the provider's next session, the requester tells AI 1. AI 1 may WAIVE it by naming a default in this file and logging it in TASK_BOARD; the requester then proceeds on that default.
- Status values: **WAITING**, **READY**, **WAIVED**. Closed gates move to §6 (keep for history).

## 5. Gate register (verified against repo `d40552a`, 2026-12-15)
| ID | Needs (requester) | What exactly is missing | Provider | Done check | Status |
|---|---|---|---|---|---|
| G-01 | AI 2, AI 4, AI 5: any code that calls `Net`, `Events`, `GameConfig`, or is wired by `Main` | The exact foundation API: `src/shared/{Types,GameConfig,Net}.luau`, `src/server/Core/Events.luau`, `src/server/Main.server.luau` (event/remote call signatures are not specified precisely yet) | AI 1 | All five files on `main`; `rojo build` passes; no analyzer syntax errors; API summary matches ARCHITECTURE §4.0/§6/§7 | WAITING |
| G-02 | AI 2: **precise** fall damage and environmental-kill credit | `source` (and footprint) on collapse events; today `DestructionManager.Collapsed(centerPos, count)` has none | AI 3 | `Collapsed` (manager) fires with a `source` argument, documented in `docs/DESTRUCTION.md` | WAITING — *AI 2 may use its documented imprecise interim attribution meanwhile* |
| G-03 | AI 2: out-of-bounds / void eliminations | Kill-plane location: an attribute (name + height) on the arena folder; the map has no edge barriers | AI 3 | `ArenaBuilder` sets the attribute; name and value documented in `docs/MAP_BLUEPRINT.md` | WAITING |
| G-04 | AI 5: `MatchService.respawn` placement | Spawn-pad convention: folder name, per-pad attribute, positions | AI 3 | `ArenaBuilder` creates the pads (attribute `SpawnPad = true`, folder `SpawnPads`); documented | WAITING |
| G-05 | AI 2, AI 3, AI 5: running the arena or any Destruction/Map test under Rojo | Hard-coded `ServerScriptService.Destruction/Map/PrototypeStructures` lookups fixed (TASK_BOARD R4); `ArenaBuilder` otherwise loses the craterable floor | AI 3 | No `ServerScriptService:(WaitFor\|Find)Child("Destruction"\|"Map"\|"PrototypeStructures")` left in `src/` or `tests/`; a Studio-PC run logged in TESTING_LOG | WAITING |
| G-06 | AI 5: scheduling selections at match start | Decision: do players start a match with empty slots, or is a selection scheduled at match start? (combat is unaffected) | AI 4 + AI 5 propose; User approves | Decision recorded in ARCHITECTURE §12 | WAITING |
| G-07 | AI 2: choosing the pull/knockback method (M4) | Studio results for `SetNetworkOwner`, `LinearVelocity`, `Spherecast`, `GetPartBoundsInRadius` on characters (PC first, then Lite) | User (runs in Studio) with the API probe from AI 1 | TESTING_LOG entry with the results; probe script `tests/Platform/ApiProbe.server.luau` on `main` | WAITING (probe not yet written) |
| G-08 | AI 2: finalizing Gravity/Singularity and ultimate gating in `AbilityConfig` | User decisions CD1 and CD2 | User | Decision recorded in ARCHITECTURE §12 | WAIVED (AI 1, 2026-12-15): use AI 2's defaults in COMBAT_DESIGN §17: CD1 prototype only Hellfire / Ice Age / Singularity, resolve overlaps later; CD2 plain 75 s per-ability cooldown, no shared meter. Rework if the user decides otherwise |
| G-09 | AI 1: Stage 5 end-to-end slice (type a word → equip → ability → `explode` → match reset) | Real services to wire: `CombatService`+`AbilityService`+`LoadoutService` (M1–M2), `WordRegistry.resolve`+`WordService.submitSelection`, a minimal `MatchService` | AI 2, AI 4, AI 5 | Those modules on `main` with their own headless/Studio test entries; `G-01`, `G-05` READY | WAITING |

Not gates (do not block on these): anything covered by Confirmed contracts, including `MatchService.isInProgress/respawn/clearSpawnProtection`, `LoadoutService`, `WordRegistry.resolve`, `PowerRegistry.get`, `DestructionManager:explode`/`reset`; the Roblox-API notes in COMBAT_DESIGN §16; balance numbers.

## 6. Closed gates
None yet.

## 7. Checklist before you start any task
- [ ] Read this file and TASK_BOARD.
- [ ] Does my task touch a WAITING gate? If yes, reject that part with the BLOCKED reply.
- [ ] Am I about to guess a name, signature, value or file that belongs to another AI? Then it is a gate or a Confirmed contract; check, do not guess.
- [ ] Finished a provider task? Meet the Done check on `main`, then set the gate to READY.
