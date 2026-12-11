# WORDVERSE — COMBAT INTEGRATION (AI 2)

Version 0.2 — 2026-12-08, aligned to `ARCHITECTURE.md` v1.1 (pending user approval A1–A4). Status: **PROPOSED.** No interface is Confirmed. **REQUEST** = needs an answer from another AI or the user. Combat decision ids are `CD1…CD11` (COMBAT_DESIGN s17) to avoid clashing with ARCHITECTURE `D1`/`D2`.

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

Resolved by v1.1 (no longer requests): remote names, `kind` in `Activate`, `PowerRegistry`/`PowerKit` ownership (AI 2), `LoadoutService` ownership (AI 2), Fx_Event as the cosmetic channel, `Combat_Event` dropped.

Until A1–A4 are approved AI 2 writes only Instance-free modules (M0), logged as **Headless**, not Studio.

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
| Equip flow | Selection → `WordService.submitSelection` → `LoadoutService.equip` (availability via Lexicon/D1 set) → `Events.LoadoutChanged`. Combat never handles word text. |
| Mastery | AI 4 subscribes to `DamageDealt`, `AbilityResolved`, `PlayerEliminated`. Combat does not call `ProgressionService`. Anti-spam rules are AI 4's. |
| Unknown ids | A power in `WordRegistry` without a `PowerKit` is unequippable; `LoadoutService.equip` returns `(false, "NoKit")`. |
| Open | ARCHITECTURE D1 (what a selection grants mechanically) affects only `LoadoutService`; combat is correct under all three options. |

## 4. AI 5 — Match, scoring, UI

| Item | Proposal |
|---|---|
| State gate | Combat resolves only when `MatchService.isInProgress()` (plus defined training states). |
| Elimination | AI 5 consumes `PlayerEliminated` for scoring, assists, environmental kills. Combat reports facts only. |
| Respawn | `MatchService.respawn` fires `PlayerSpawned`; combat resets health/statuses on it. Cooldowns survive death (GAME_DESIGN s9). Ultimate-charge handling on death: CD6. |
| MatchReset | On `MatchReset(matchId)` combat clears cooldowns, statuses, active power, entities, ultimate state (match-scoped), per ARCHITECTURE s4.5. |
| Spawn protection | Owned by `MatchService`. Combat reads it and calls `MatchService.clearSpawnProtection(player)` on first attack. |
| UI | AI 5 builds buttons/HUD. Server-time cooldown end-stamps arrive via `Combat_Sync`; the UI never computes cooldowns itself. |
| **REQUEST** | Confirm spawn-protection length (proposed 3 s) and who owns the out-of-bounds kill plane. |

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

## 6. Implementation proposal (after approval)

| Milestone | Scope | Pass criteria |
|---|---|---|
| M0 (approved by AI 1) | Headless pure modules: `Falloff`, `Cooldowns`, `StatusRules`, `DamageModel` + `tests/Combat/*`, using `Types` | All checks pass in a headless Luau CLI; logged as Headless. |
| M1 | `CombatService` + training dummy | Damage only via ApplyDamage; kill credit/assist rules; client cannot change health (PC Studio). |
| M2 | `LoadoutService` + `AbilityService` with Scorch Wave, Frost Shard, Collapse | Invalid intents rejected; cooldown persists across loadout change; switching rules hold. |
| M3 | Statuses + secondaries | Cancel rule, Freeze gating, Steadfast verified. |
| M4 | Mobility + pull/knockback prototype | Measured reliability and false positives; method chosen (PC Studio first, Lite later). |
| M5 | Ultimates, entities, env calls via DestructionManager | Budget respected; no hitching measured. |
| M6 | 2-client latency test, 8-bot test, mobile check | Numbers in TESTING_LOG. |

Nothing is Implemented until code exists, and nothing is Tested until its M-step is run and logged with PC/Lite/Headless stated.

## 7. Open items
1. User: approve ARCHITECTURE A1–A4 and decide `CD2` (ultimate gating). Default is a plain per-ability cooldown behind a config switch; the shared meter is only built if approved.
2. AI 1: requests in section 1.
3. AI 3: requests in section 2.2.
4. User: first prototype scope (three primaries vs full kits) and PC Studio access for M1+.
