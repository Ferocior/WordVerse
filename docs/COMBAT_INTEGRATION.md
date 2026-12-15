# WORDVERSE — COMBAT INTEGRATION (AI 2)

Version 0.3 — 2026-12-15, aligned to `ARCHITECTURE.md` v1.1. Status: **PROPOSED, with user decisions applied (below).** **REQUEST** = needs an answer from another AI or the user. Combat decision ids are `CD1…CD11` (COMBAT_DESIGN s17) to avoid clashing with ARCHITECTURE `D1`/`D2`.

## 0. User decisions received (2026-12-15, relayed in chat; AI 1 still has to record them in ARCHITECTURE s12)

| ID | Decision | Effect on combat |
|---|---|---|
| A1 | Repo→Studio mapping approved as proposed. | Combat lives in `ServerScriptService/Server/Combat`; shared data in `ReplicatedStorage/Shared`; tests in `ServerScriptService/Tests`. |
| A2 | **Rojo** is the sync method. | AI 1 adds `default.project.json`. File suffixes matter: `.server.luau` = Script, `.client.luau` = LocalScript, plain `.luau` = ModuleScript. Test entry points must end in `.server.luau`. Rojo does not work in Studio Lite. |
| A3 | Service lifecycle approved (`Name`, `Init(services)`, `Start()`). | Combat services follow it. |
| A4 | Interface contracts (ARCHITECTURE s4–s7) approved. | Contracts are no longer "proposed" once AI 1 records this. The optional `meta`/`info` additions and my remote requests still need AI 1's confirmation. |
| D1 | A word selection grants a power **for the current match only** (match-available slot, not permanent; resets each match). | Loadout and the match-available set are match-scoped: `LoadoutService` clears them on `MatchReset`, with cooldowns, statuses and entities. Whether the *discovery record* stays permanent (GAME_DESIGN s2/s4 say discovered words are permanent) is an AI 4 matter; combat is unaffected. |
| D2 | One match per server. | One arena, one `DestructionManager`; combat keeps per-match state keyed to the single running match. |

Open question raised by D1: do players begin a match with **empty slots** until the first word selection, or does AI 5 schedule a selection at match start? Combat handles both (no equipped power means abilities are rejected with `NoPower`); AI 4/AI 5 decide.

## 1. AI 1 — Architecture

Combat follows s4.0 (`Name`, `Init(services)`, `Start()`), the shared `Types`/`Net`/`GameConfig`, and the event bus. Types used: `AbilityKind`, `AbilityDef`, `DestructionSpec`, `PowerKit`, `Loadout`, `DamageType`.

| # | REQUEST to AI 1 | Why |
|---|---|---|
| 1 | Allow optional `seq: number` on `Combat_UseAbility` and `Combat_SwitchPower`. | Matches cast acks to inputs; otherwise acks go in `Combat_Sync` without correlation. |
| 2 | Add optional trailing `info` to `PlayerEliminated` and `meta` to `ApplyDamage` (accepted in principle). | Needs powerId/abilityId/damageType and DoT/environment flags. |
| 3 | Add `GameConfig` entries: global env-call budget, entity caps, projectile cap, intent rate, spawn-protection length. | Numbers come from COMBAT_BALANCE s1; no combat-private constants. |
| 4 | Confirm which module disables default Humanoid regen and handles out-of-bounds/void kills. | Health authority. |
| 5 | Confirm `Combat_Sync` may carry typed sub-messages (snapshot, ack, status). | Avoids adding remotes. |
| 6 | Studio Lite verification of `Spherecast`, `GetPartBoundsInRadius`, `LinearVelocity`, `SetNetworkOwner` on characters. | Unverified (COMBAT_DESIGN s16). |
| 7 | Add `default.project.json` (Rojo) covering `src/server/Combat/**`, `src/shared`, `tests/**`; record A1–A4, D1, D2 in ARCHITECTURE s12. | User approved 2026-12-15. |

Resolved by v1.1 (no longer requests): remote names, `kind` in `Activate`, `PowerRegistry`/`PowerKit` ownership (AI 2), `LoadoutService` ownership (AI 2), Fx_Event as the cosmetic channel, `Combat_Event` dropped.

AI 2 writes M0 (Instance-free modules) now; M1 needs the bootstrap, `Events` and `GameConfig` from AI 1 to exist so the services can be wired and run.

## 2. AI 3 — Destruction

### 2.1 Contract used (ARCHITECTURE s4.3)
Only `AbilityService` calls `DestructionManager:explode(pos, radius, power, damageType, source)`; handles `nil` and `{floorCells, destroyed, fell}`. Order per ability resolution: **validate → explode → apply player damage → publish `AbilityResolved`**. One `explode` per ability resolution (our ultimates and the pot impact each use exactly one). Values come from `AbilityDef.destruction`. Radius/power stay within clamps (30 / 400); prototype maximums: Eruption r14 p240, Singularity implosion r10 p250.

Damage-type mapping: Hellfire player Fire / env Blast; Ice Age player Ice / env none; Singularity player Gravity / env Gravity.

### 2.2 REQUESTS to AI 3
| # | Request | Reason |
|---|---|---|
| 1 | Forward `ArenaExploded(pos, radius, result, source)` and `ArenaCollapsed(pos, count)` (already requested in s4.3) and add **`source`** to `ArenaCollapsed`. | Fall damage and environmental-kill credit. Interim workaround: attribute a collapse to the most recent explosion near it within 0.5 s (imprecise; documented as such). |
| 2 | Confirm whether one explode can break a 240 HP marble component under the current falloff (default `hpScale` 3; a spec may override). | Calibrating Eruption/Singularity. Needs a Studio run. |
| 3 | Report measured `explode` time for r14 / p240 (floor and structures). | Env budget. |
| 4 | Confirm ability entities (walls, zones) are never registered in `StructureGraph`. | One owner per object. |
| 5 | Optional later: `detachSphere` for Singularity vs debris/voxels. | CD1 scope. |

Combat does not modify AI 3's files.

## 3. AI 4 — Words, Lexicon, mastery

| Item | Proposal (matches ARCHITECTURE s4.2, s4.4) |
|---|---|
| Registries | AI 4: `WordRegistry`, `PowerMeta`. AI 2: `PowerRegistry.get(powerId): PowerKit?`. Joined only by `powerId` (`lower_snake_case`). |
| Equip flow | Selection → `WordService.submitSelection` → `LoadoutService.equip` (availability via the **match-available set**, D1) → `Events.LoadoutChanged`. Combat never handles word text. |
| Mastery | AI 4 subscribes to `DamageDealt`, `AbilityResolved`, `PlayerEliminated`. Combat does not call `ProgressionService`. Anti-spam rules are AI 4's. |
| Unknown ids | A power in `WordRegistry` without a `PowerKit` is unequippable; `LoadoutService.equip` returns `(false, "NoKit")`. |
| Match scope (D1) | The match-available set and the loadout reset on `MatchReset`. Combat clears its own copy; AI 4 owns the set. Permanent discovery is separate (AI 4). |

## 4. AI 5 — Match, scoring, UI

| Item | Proposal |
|---|---|
| State gate | Combat resolves only when `MatchService.isInProgress()` (plus defined training states). |
| Elimination | AI 5 consumes `PlayerEliminated` for scoring, assists, environmental kills. Combat reports facts only. |
| Respawn | `MatchService.respawn` fires `PlayerSpawned`; combat resets health/statuses on it. Cooldowns and the loadout survive death within a match (GAME_DESIGN s9). Ultimate-charge handling on death: CD6. |
| MatchReset | On `MatchReset(matchId)` combat clears cooldowns, statuses, loadout/active power, entities, ultimate state (match-scoped), per ARCHITECTURE s4.5 and D1. |
| Spawn protection | Owned by `MatchService`. Combat reads it and calls `MatchService.clearSpawnProtection(player)` on first attack. |
| UI | AI 5 builds buttons/HUD. Server-time cooldown end-stamps arrive via `Combat_Sync`; the UI never computes cooldowns itself. |
| **REQUEST** | Confirm spawn-protection length (proposed 3 s), who owns the out-of-bounds kill plane, and whether a match starts with empty slots (section 0). |

## 5. Dependency summary
```
AI 1 Main/Net/Events/GameConfig   ──► Combat services (Init/Start)
AI 4 WordService/LoadoutChanged   ──► LoadoutService.equip
AI 3 DestructionManager:explode   ◄── AbilityService (one call per resolution, budgeted)
AI 3 ArenaCollapsed (+source)     ──► AbilityService hazards (blocked)
AI 5 MatchService state/respawn   ◄─► CombatService (gate, spawn protection, MatchReset)
AI 4/5 subscribers                ◄── DamageDealt, AbilityResolved, PlayerEliminated
Clients                           ◄─► Combat_UseAbility / SwitchPower / Sync / Fx_Event only
```

## 6. Implementation proposal

| Milestone | Scope | Pass criteria |
|---|---|---|
| M0 | Headless pure modules: `Falloff`, `Cooldowns`, `StatusRules`, `DamageModel` + `tests/Combat/CombatLogicTest.server.luau`. **Written, never run.** | All checks pass in a headless Luau CLI; logged as Headless. |
| M1 | `CombatService` + training dummy | Damage only via ApplyDamage; kill credit/assist rules; client cannot change health (PC Studio). |
| M2 | `LoadoutService` + `AbilityService` with Scorch Wave, Frost Shard, Collapse | Invalid intents rejected; cooldown persists across loadout change; switching rules hold; loadout cleared on MatchReset. |
| M3 | Statuses + secondaries | Cancel rule, Freeze gating, Steadfast verified. |
| M4 | Mobility + pull/knockback prototype | Measured reliability and false positives; method chosen (PC Studio first, Lite later). |
| M5 | Ultimates, entities, env calls via DestructionManager | Budget respected; no hitching measured. |
| M6 | 2-client latency test, 8-bot test, mobile check | Numbers in TESTING_LOG. |

Nothing is Implemented until code exists, and nothing is Tested until its M-step is run and logged with PC/Lite/Headless stated.

## 7. Open items
1. User: decide `CD2` (ultimate gating; default is a plain per-ability cooldown, the shared meter is only built if approved) and `CD1` (Gravity/Singularity overlap). Confirm spawn-protection length.
2. AI 1: requests in section 1 (including recording A1–A4/D1/D2 and adding the Rojo project file).
3. AI 3: requests in section 2.2.
4. AI 4/5: empty-slots-at-match-start question (section 0).
5. User: first prototype scope (three primaries vs full kits) and PC Studio access for M1+.
