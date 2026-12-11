# WORDVERSE — COMBAT DESIGN (AI 2)

Version 0.2 — 2026-12-08, aligned to `ARCHITECTURE.md` v1.1 (which is itself pending user approval A1–A4). Status: **PROPOSED blueprint. Nothing here is implemented or tested.**
No combat code exists in the repository. Every interface below is a proposal until AI 1 / the user approve it (see section 17).

## 0. Repository audit (Phase 1)

Method: reading all files in the repository as of this date. No Roblox runtime available to AI 2.

### 0.1 What exists

| Area | State |
|---|---|
| Combat, abilities, health, status effects | **Does not exist.** `src/server`, `src/shared`, `src/client` contain no combat code. |
| Architecture | `docs/ARCHITECTURE.md` v1.1 (AI 1): lifecycle `Init(services)`/`Start()`, shared `Types`/`Net`/`GameConfig`, server event bus, remotes list. **Proposed, not approved; no interface is Confirmed.** Bootstrap, `Net`, `Events` not yet written. |
| Destruction (AI 3) | Voxel floor, StructureGraph, DestructionManager, Materials exist as code. **Never run** (TESTING_LOG: no tests). |
| Tests | None executed. |

### 0.2 Constraints inherited from approved/proposed docs

- Power kit = primary, secondary, mobility, ultimate (GAME_DESIGN s6).
- 3 equipped slots, switch mid-combat. Switching must not reset cooldowns, cancel attacks for exploits, grant invulnerability, or bypass restrictions (GAME_DESIGN s5).
- Respawn ≈5 s, spawn protection ends on attack, cooldowns continue normally (s9).
- FFA, 8–12 players, ≈8 min, server-validated scoring incl. assists and environmental eliminations (s3, s10).
- Contract (ARCHITECTURE v1.1 s4–s7, proposed): `AbilityService:Activate(player, kind, aimData)`; `CombatService:ApplyDamage` is the only path that reduces health; `PlayerEliminated` is published on the server bus; `LoadoutService` (AI 2) owns slots/active power; `PowerRegistry.get(powerId): PowerKit?` (AI 2, Shared); `MatchService` owns spawn protection and match state; cooldowns keyed per player per ability and cleared on `MatchReset`.
- Destruction contract: only `AbilityService` calls `DestructionManager:explode`; destruction never damages players; damage from blasts/falling components is applied by `CombatService`, and **the hook for that is an open item**.

### 0.3 Findings from AI 3's code that affect combat

| # | Finding | Impact |
|---|---|---|
| F1 | `explode` clamps radius ≤ 30 studs, power ≤ 400 (floor arena defaults). | Ability env values must stay inside these. |
| F2 | Marble HP: floor tile 80; structure component 80 × `hpScale` 3 = **240**. Marble multipliers: Fire **0.3**, all others 1. Wood: Fire 2.5. Metal: Blast 0.5. | The whole Colosseum is marble, so **Fire does ~nothing to architecture**. Hellfire's structural damage must use `Blast`. Player damage type and environment damage type must be separate fields (section 12). |
| F3 | Damage falloff `power·(1-(d/r)²)`: a component of HP 240 cannot die from one hit of power ≤ 240 unless d = 0. | Taking down a pillar section needs a heavy ability (≥ ~300 power) or two hits. Intended? Needs AI 3 + playtest. |
| F4 | `explode` is synchronous; cost unmeasured; no budgeting. | Combat must rate-limit env calls (section 12.3). |
| F5 | Collapse events: floor `Collapsed(centerPos, cellCount)` has no source player; `StructureGraph.ComponentDestroyed(id, reason)` has no position or source. | Falling-structure damage and environmental-kill credit cannot be implemented yet. Request to AI 3 (COMBAT_INTEGRATION s2.2). |
| F6 | Debris cap 64 is shared and silently drops excess. | Combat must not depend on debris existing. |
| F7 | `Gravity` damage type exists; no pull/detach API. | Singularity prototype can only pull **players**, not voxels. |
| F8 | No API to spawn temporary solid geometry. | Powers like Earth or Ice walls are ability-owned Instances, not destruction objects (section 11). |
| F9 | Protection spheres protect structures only, not players. | Spawn protection for players is a combat/match rule. |

## 1. Design principles

1. Server decides everything competitive: casts, hits, damage, statuses, cooldowns, kills.
2. Clients send **intent** (kind of ability, aim direction, optional target point). Never results.
3. Readable beats flashy: every damaging area is telegraphed; every status has an icon and a sound.
4. Mobile-first controls: a power kit fits 4 buttons + 3 slot buttons.
5. Powers differ by **mechanic**, not by recolour (see POWER_DESIGN s2).
6. Counterplay exists for every ability; nothing is unavoidable.
7. Keep per-ability server cost small and bounded (entity caps, event caps, env-call budget).

## 2. Core combat loop

`Position → Read opponent → Cast (windup, telegraph) → Resolve (server) → Feedback → Reposition / Switch → Cooldowns`

Per-player moment-to-moment: use primary on a ~1–2 s rhythm, a secondary or mobility every ~7–12 s, switch power to answer the situation, and fire the ultimate when it is available (a plain 75 s cooldown by default; optional shared meter, CD2). Fights are short: ideal time-to-kill 5–11 s depending on power (COMBAT_BALANCE s4); realistic fights are longer with misses and mobility.

Resources: **cooldowns only** (no mana). An optional shared ultimate meter (section 7.4, CD2) would replace the ultimate's cooldown only if the user approves it. Keeps mobile UI simple.

## 3. State model (server, per player)

```
PlayerCombatState = {
  health, maxHealth, lastDamagedAt,
  alive, (spawn protection is read from MatchService),
  equipped = { powerId|nil, powerId|nil, powerId|nil }, activeSlot,
  switchLockedUntil, globalLockUntil,
  cooldowns = { [abilityId] = readyAtServerTime },      -- NOT per slot
  ultMeter,                                            -- 0..100, shared
  statuses = { [statusId] = {...stacks, expiresAt, source} },
  hardCcImmuneUntil,
  casting = { abilityId, startedAt, endsAt, cancelable } | nil,
  entities = { entityId... },                          -- owned zones/walls (capped)
  damageLog = { {source, amount, t, powerId}... },     -- last 10 s, for kill credit / assists
  intentBucket = { tokens, lastRefill },               -- rate limit
}
```
Created at player join/spawn by CombatService; destroyed on leave. Time source: `workspace:GetServerTimeNow()` (client-readable) for cooldown timestamps; `os.clock()` internally for durations.

## 4. Health and damage

- Max health 100 (initial). Server-owned. Stored in the character `Humanoid` (MaxHealth/Health set only by server) and mirrored in `CombatState` for logic. **Unverified**: that no default Humanoid behaviour (void, fall damage, `Health` regen script) interferes; remove default `Health` regen script and handle void/out-of-bounds via CombatService (AI 5 owns the kill-plane rule).
- Regen: 3 HP/s after 6 s without taking damage (ends instantly on damage). Prevents hiding-for-heal abuse being instantly full yet allows recovery.
- **No healing abilities in v1.**

### 4.1 `ApplyDamage` pipeline (single choke point)

```
ApplyDamage(target, amount, source, damageType, meta?) -> appliedAmount
```
`meta = { abilityId, powerId, isDot, isEnvironmental, hitPos, knockbackDir? }` (optional trailing table; AI 1 accepted in principle, will be added to ARCHITECTURE).

Steps: reject if target dead / not in a match / amount ≤ 0 or NaN → reject if MatchService reports spawn protection active (except environmental void kill) → self-damage rule (none: source == target ignored) → apply damage-taken modifiers (initial: none) → clamp amount (≤ 100) → subtract health → write `damageLog` → grant ult meter (section 7.4) → publish `DamageDealt` on the bus (`DamageDealt(attacker, victim, amount, powerId, abilityId)`) → if health ≤ 0: publish `PlayerEliminated`.

### 4.2 Kill credit and assists

- Killer = last damager within **6 s** (includes environmental/collapse damage routed through the source that caused it). If none: no killer (self/environment death).
- Assist = other player who dealt ≥ 25 damage or applied a hard CC in the **8 s** before the kill.
- Elimination is published once on the server bus as `PlayerEliminated(victim, killer?, assists, cause, info?)`, `cause = "Player"|"Environment"|"Fall"|"Self"` (ARCHITECTURE s6). `info` is an optional trailing table `{ powerId, abilityId, damageType }` (**needs AI 1 approval**; the bus payload otherwise lacks it). Combat also publishes `DamageDealt(attacker, victim, amount, powerId, abilityId)` and `AbilityResolved(player, powerId, abilityId, hitCount)`; AI 4 mastery and AI 5 scoring subscribe. AI 5 owns scoring rules and anti-farming.

### 4.3 Spawn protection

Owned by `MatchService` (AI 5, ARCHITECTURE s4.5). CombatService only **reads** it (damage and hard CC ignored while active) and, when the protected player activates a damaging ability or deals damage, calls `MatchService.clearSpawnProtection(player)`. Length is `GameConfig` (AI 5/AI 1). Protected players cannot be damaged but also cannot attack without losing protection, so it cannot be used as invulnerability.

## 5. Ability framework

### 5.1 Definition (shared data, no logic)

`src/shared/AbilityConfig.luau` (data, AI 2) feeds `src/shared/PowerRegistry.luau` (`PowerRegistry.get(powerId): PowerKit?`). Types are AI 1's `Types.AbilityDef` (ARCHITECTURE s4.1); fields beyond it go in `extra`:

```
AbilityDef = {
  id = "hellfire_primary", kind = "Primary",   -- "Primary"|"Secondary"|"Mobility"|"Ultimate"
  cooldown = 1.4, range = 16,
  damage = 16, damageType = "Fire",            -- to players
  destruction = { radius, power, damageType }, -- to the environment (nil if none); damageType may differ (Blast)
  extra = {
    castTime = 0.2, recovery = 0.15, globalLock = 0.25,
    targeting = "cone"|"projectile"|"point"|"self"|"zone",
    telegraph = { shape, radius, duration }, falloff = "none"|"quadratic",
    statuses = { {id, stacks, duration} }, destructionTrigger = "impact"|"detonate",
    restrictions = { blockedBy = {"Stunned","Frozen"} }, tags = {...}, params = {...},
  },
}
PowerKit = { powerId = "hellfire", abilities = { Primary = ..., Secondary = ..., Mobility = ..., Ultimate = ... } }
```
Display name, rarity and description are **not** here; they are `PowerMeta` owned by AI 4 (`WordRegistry`), joined only by `powerId`. Rarity and mastery never change these numbers.

### 5.2 Behaviour (server only)

`src/server/Combat/Powers/<PowerName>.luau` returns `{ [abilityId] = function(ctx) ... end }`. A power script never touches services directly. It receives a **context** with a safe API:

`ctx.caster, ctx.origin, ctx.aim, ctx.target, ctx.config` and methods `ctx:coneHit`, `ctx:projectile`, `ctx:areaHit`, `ctx:spawnZone`, `ctx:spawnWall`, `ctx:applyStatus`, `ctx:displace`, `ctx:explodeEnvironment` (the only path to `DestructionManager:explode`, budgeted), `ctx:telegraph`, `ctx:cancelled()`.

This enforces the ARCHITECTURE rule that only AbilityService reaches destruction, and keeps power code short and reviewable.

### 5.3 Ability lifecycle

`Idle → Validate → WindUp (castTime) → Resolve → Recovery → Idle`

- Validation passes once at request time; **resolve re-checks** alive / not stunned / match active (a stun during windup cancels the cast and **still** starts the cooldown at 50% to prevent free re-try spam but reward the interrupt; initial guess).
- Casting while moving is allowed unless the ability says otherwise.
- Only one cast at a time per player (`casting`), plus a global lock (0.25 s) between any two abilities.

## 6. Activation and validation

### 6.1 Remote contract (proposed; remotes are created by AI 1's `Net` module)

| Name (ARCHITECTURE s7) | Dir | Payload | Notes |
|---|---|---|---|
| `Combat_UseAbility` | C→S | `kind: AbilityKind, aimDir: Vector3, aimPoint: Vector3?` | Slot is **not** sent; server uses the active power. No `seq` in AI 1's list: **REQUEST** AI 1 to allow an optional `seq: number` for ack matching. |
| `Combat_SwitchPower` | C→S | `slot: number (1..Slots)` | |
| `Loadout_Equip` | C→S | `slot, powerId` | Handled by `LoadoutService` (AI 2). |
| `Combat_Sync` | S→C (owner) | active power, loadout, cooldown end-times (server time), ult/charge state, statuses, and cast acks `{ ok, reason?, readyAt? }` as typed messages | On join/respawn/change only. |
| `Fx_Event` | S→C | `kind, payload`: cast start, telegraph, hit confirm, damage number, status applied/ended, kill feed | Cosmetic only; batched; ≈ 20 events/player/s cap. Replaces my earlier `CombatEvents`. |

### 6.2 Server validation (`AbilityService:Activate`)

For every `Combat_UseAbility` (after `Net.bind` has done type/range/NaN checks and its per-player token bucket):
1. `typeof` / NaN / magnitude checks (aim must be a finite Vector3; normalize; reject length < 0.1). Clamp pitch.
2. Rate limit: `Net.bind` supplies the per-handler bucket; AbilityService adds a stricter per-player cast limit (8/s, burst 4). Excess ignored silently (counted).
3. Player alive, in `InProgress` match state (`MatchService.isInProgress()`, AI 5), has an active slot with a power, ability exists for `kind`.
4. Not casting, global lock expired, not switching, no blocking status (Stunned, Frozen; Rooted blocks mobility only).
5. Cooldown: `readyAt <= now` (+ small tolerance 0.1 s for latency, applied once).
6. Origin is **server character position** (HumanoidRootPart), never client supplied. Target point (if any) is clamped to `range` and re-validated by a server raycast (must be reachable, not inside geometry).
7. Run windup, then call the ability behaviour with `ctx`.

Failures are reported to the owner as a cast ack inside `Combat_Sync` (`ok=false, reason`); the cooldown is **not** consumed.

## 7. Cooldowns, switching, restrictions

### 7.1 Cooldowns

Stored per player **per abilityId**, never per slot (ARCHITECTURE s4.2). Consequences:
- Unequipping and re-equipping a power (e.g. via word selection) does not refresh its cooldowns.
- Death does not reset cooldowns (GAME_DESIGN s9).
- Cooldown starts at **cast start** for instant abilities and at **resolve** for channels; if the cast fails server-side after the windup, 50% of the cooldown applies.

### 7.2 Power switching

- 3 slots; `Combat_SwitchPower` goes to `LoadoutService`, which changes the active slot and enforces swap time and switch cooldown.
- Swap time **0.4 s** (cannot start abilities; may move) and **1.5 s** switch cooldown (anti animation-cancel).
- In-flight effects (projectiles, zones, DoTs) belong to the **ability instance**, not the slot, so they persist after switching. Attacks are not cancelled by switching, and switching does not stop already-applied statuses.
- A cast in windup is cancelled by switching (the cooldown still applies). Switching grants **no** invulnerability, speed or cooldown change.
- Word selection (every ~75 s) results reach combat only as `Events.LoadoutChanged` / `LoadoutService.equip` (what a selection grants is ARCHITECTURE decision D1, still open). Changes are applied between casts. Cooldowns persist for old and new ability ids during a match and are cleared on `MatchReset`.

### 7.3 Restrictions

`Stunned/Frozen` block all abilities and switching. `Rooted` blocks mobility abilities only. `Silenced` is **not** included in v1 (fewer hard-CC sources).

### 7.4 Ultimate meter (OPTIONAL — CD2, needs user approval)

**Default if not approved:** ultimates use a plain per-ability cooldown (75 s, in `AbilityDef.cooldown`) like every other ability; this section is then unused. If approved, it is a config switch.

Shared 0–100 meter per player (not per power), so switching does not reset it. Gain: passive 0.8/s, +0.35 per damage dealt, +0.2 per damage taken. Ultimate costs 100. On death: meter reduced to 50% (open decision CD6). Rationale: ultimate roughly every 75 s in active play, aligned with word-selection cadence; taking damage charges it to soften snowballing. Avoids rewarding spam: no gain from hitting the same target faster than 1 hit/0.5 s.

## 8. Hit detection and targeting

All hit resolution runs on the server. Hit types:

| Type | Method | Used by |
|---|---|---|
| Projectile | Server steps each projectile at 30 Hz with one sphere/ray sweep against world geometry; candidate players are pre-filtered by distance, so there is **no per-frame sweep over all players** (ARCHITECTURE s8); active projectiles capped (24 global) (`workspace:Spherecast` if available, else stepped `Raycast`s). Client shows a cosmetic copy. | Frost Shard, Event Horizon orb |
| Cone / melee | Instant: candidates from distance + angle test on character root/torso, then a line-of-sight raycast. | Scorch Wave |
| Area | Candidates by distance to character parts; LOS raycast from blast centre; falloff per ability. | Eruption, Singularity |
| Zone | Persistent entity ticking at 0.5 s (not per frame). | Brimstone Pot, Event Horizon |
| Targeted point | Aim point validated by raycast. | Collapse, Warp Step |

**Latency (initial policy, no rewind):** no lag compensation in v1. Instead: generous hitbox radii (+0.5 stud), slow telegraphed projectiles (speed ≤ 80), and windups ≥ 0.2 s. Rationale: rewind adds complexity and cheating surface before a baseline exists. Revisit after 2-client latency tests (CD3).

**FFA targeting:** no friendly fire concept; self never damaged by own abilities (CD7). Characters of eliminated/respawning players are ignored.

**Line of sight:** area damage requires an unobstructed ray from blast centre to the target's torso. Walls (ice walls, structures) block. Prevents damage through geometry.

## 9. Movement and mobility

- Base walk speed 16, jump power per AI 1/AI 5 (Roblox defaults until set).
- **Mobility abilities are client-driven with server validation.** Rationale: server-driven dashes need network-ownership juggling and feel laggy; competitive outcomes (damage/kills) are not decided by the dash. Server records `{start, expected end, max distance}` and checks the character's actual displacement stays within the ability's budget plus 20% tolerance; violations teleport back and log. **Unverified in practice**; must be prototyped (CD4). Hard guard: the dash cannot end inside geometry; the server verifies the end position with a raycast.
- Displacement caused by others (pull, knockback): see section 10.3.
- Mobility abilities **do not** grant invulnerability. They may clear Slow and end displacement effects (the counterplay to pulls).

## 10. Status effects, knockback, crowd control

### 10.1 Status catalogue (v1)

| Status | Type | Rule |
|---|---|---|
| Burn | DoT | Stacks (max 3), each 3 dmg/s for 4 s; refreshes duration. |
| Chill | Soft CC | Stacks (max 4), each −12% move speed for 3 s (each stack has its own timer). 4th stack → Frozen. |
| Frozen | Hard CC | Root + no abilities for 1.0 s. Then Frostbite. |
| Frostbite | Immunity | 5 s immune to becoming Frozen (Chill still applies). |
| Pulled | Displacement | See 10.3. Not a hard CC. |
| Slowed (generic) | Soft CC | Strongest slow applies; they do not multiply. |
| Stunned | Hard CC | Reserved for later powers. |
| Steadfast | Immunity | 2 s immunity to any new hard CC after one ends. |

Rules:
- **Elemental cancel:** if the target has Burn stacks, an incoming Chill stack removes one Burn stack and is itself consumed (no Chill added). If the target has Chill stacks, an incoming Burn stack removes one Chill stack and is itself consumed. Otherwise stacks apply normally. This gives a built-in Hellfire↔Ice interaction (POWER_DESIGN s5).
- **Hard CC limits:** a single hard CC ≤ 1.5 s; Steadfast follows each; nothing may chain hard CC.
- **No stacking-stun-lock:** soft CC can stack; hard CC cannot overlap.
- Status state is server-only; clients get `Fx_Event`/`Combat_Sync` for icons.

### 10.2 Damage-over-time

DoT ticks every 0.5 s, each tick calls `ApplyDamage` with `isDot=true`. Kill credit follows source. DoT does not charge ult at the damage-dealt rate beyond 50% (avoid passive ult farming).

### 10.3 Knockback and pull

Player characters are physics-owned by their client, so a server impulse on `HumanoidRootPart` can be overridden. **Proposed method (needs a Studio test):** the server briefly takes network ownership of the target's root (`SetNetworkOwner(nil)`, ≤ 0.5 s) and applies a `LinearVelocity`, then restores ownership. Alternate fallback: send a `Displace` event to the victim's client, which applies it locally, with the server validating the resulting displacement. Limits: max 20 studs of knockback per effect; max 12 studs/s² change; pulls cannot move a target through solid geometry (server raycast per tick). Mobility abilities end an active pull.

## 11. Ability entities

Zones, walls, mines and black holes are **ability entities** owned by AbilityService (not by DestructionManager).
- Caps: 3 per player, 40 global. Oldest is removed when exceeded.
- Lifetime always bounded (≤ 8 s).
- Server-created, anchored, `CanTouch=false`, replicated as normal Instances.
- They may have HP (e.g. Glacial Wall HP 120) and take damage through `ApplyDamageToEntity` (a small AbilityService function, not `ApplyDamage`).
- **Not** part of the voxel/StructureGraph grid; AI 3 is not asked to support them (F8).

## 12. Environment interaction

### 12.1 Separate damage channels

Each ability has two independent outputs: `damage`/`damageType` (to players) and `destruction` (to the environment). Rationale from F2: Hellfire's *player* damage type is Fire (burn identity), but its *environment* hit must be `Blast` or it would barely scratch marble.

### 12.2 Allowed calls

An ability may request `ctx:explodeEnvironment(pos, radius, power, damageType)` only at discrete events (impact / detonation), never per tick. AbilityService forwards to `DestructionManager:explode` with the caster as `source`.

### 12.3 Budget (initial)

- Global: max 4 env calls / s, queue length 4 (excess dropped, ability still damages players).
- Per player: min 1.5 s between env calls; heavy calls (power > 150) min 6 s apart per player.
- Radius ≤ 16, power ≤ 300 for ordinary abilities; ultimates may use up to 20 / 400.
- Combat code never reads destruction state to decide player damage (it is cosmetic for combat).

### 12.4 Falling structures

Pending AI 3 hooks (F5): when a collapse is reported with a position, footprint radius and source, CombatService/AbilityService spawns a one-shot **hazard** at that spot: 20 damage once per player, credited to the source of the triggering explosion, `isEnvironmental=true`. Until AI 3 provides it, falling debris deals **no** damage (as documented by AI 3).

## 13. Feedback and readability

- **Telegraphs:** every ability that deals ≥ 20 area damage shows a ground telegraph for ≥ 0.6 s (ultimates ≥ 1.4 s). Shape + colour (shape coding for colour-blind players).
- **Escapability rule:** telegraph time × walk speed (16) ≥ radius + 4, so an alert player can leave.
- Hit confirm: marker + sound + damage number (owner of the hit only; throttled).
- Directional damage indicator; status icons with remaining time; screen edge tint for Burn/Chill.
- Colour language: Hellfire orange/red; Ice cyan/white; Singularity deep violet with a white rim (violet is a map accent only, so it stays readable against the blue/white map).
- Effects budget: ≤ 150 live particles per player effect on mobile; remote-player effects LOD'd by distance; at most 6 simultaneous enemy telegraphs rendered at full quality.
- Audio: one distinct cast cue and hit cue per ability.
- Server sends only compact events; clients build VFX locally (no server-created particle emitters).

## 14. Input (contract with AI 5 / client)

- PC: mouse aim; keys `1-3` switch; `LMB` primary, `RMB` secondary, `Q`/`Shift` mobility, `R` ultimate (proposal).
- Mobile: four ability buttons, three slot buttons, left thumbstick move. Drag-aim on a button aims that cast; tap = auto-aim toward the best target within an 8° cone (client-side assist, server only sees the direction) (CD5).
- The client never sends the slot index for casts; it sends the kind.
- The client UI starts a cooldown display from the server's cast ack in `Combat_Sync`, not from input.

## 15. Proposed module layout (needs AI 1 approval)

```
src/shared/AbilityConfig.luau          -- AbilityDef data (AI 2)
src/shared/PowerRegistry.luau          -- PowerRegistry.get -> PowerKit (AI 2)
src/server/Combat/CombatService.luau   -- health, ApplyDamage, DamageDealt, PlayerEliminated
src/server/Combat/AbilityService.luau  -- Activate(player, kind, aimData), cooldowns, ctx, entities, env budget
src/server/Combat/LoadoutService.luau  -- slots, active power, switching, equip (AI 2 per ARCHITECTURE s4.2)
src/server/Combat/StatusService.luau   -- statuses, DR, DoT
src/server/Combat/Powers/Hellfire.luau, IceAge.luau, Singularity.luau
src/client/Combat/CombatClient.luau    -- input->intent, VFX (UI by AI 5)
tests/Combat/*.luau
```
Shared numbers (global caps, env budget) go in `GameConfig` (AI 1) via requested entries, not a separate `CombatConstants` file. Maps to `ServerScriptService/Server/Combat`.
All services follow ARCHITECTURE s4.0 (`Name`, `Init(services)`, `Start()`; lookups through the registry at call time, no direct cross-requires).
**Pure-logic modules** (`Cooldowns`, `StatusRules`, `DamageModel`, `Falloff`) are written without Instances so they can be unit-tested headless (Luau CLI, logged as Headless) and in Studio.

## 16. Unverified assumptions / risks

- Studio Lite support for `Spherecast`, `GetPartBoundsInRadius`, `LinearVelocity`, `SetNetworkOwner` on characters, `GetServerTimeNow`.
- Knockback/pull reliability with client-owned characters (section 10.3).
- Mobility validation false positives under lag.
- Server cost of hit queries with 12 players and several zones (unmeasured).
- Destruction code is itself unrun; env integration assumptions cannot be tested until it is.
- Balance numbers are initial guesses (COMBAT_BALANCE).

## 17. Decisions needing approval

| ID | Decision | Default if approved as-is |
|---|---|---|
| CD1 | Roster overlap (Gravity vs Singularity, Tempest vs Thunderstorm) | Prototype with Hellfire / Ice Age / Singularity only; resolve overlaps later. |
| CD2 | Ultimate gating: plain per-ability cooldown vs shared meter | Plain 75 s cooldown; the meter exists only as an optional config mode if approved (s7.4). |
| CD3 | Lag compensation | None in v1 (s8). |
| CD4 | Mobility: client-driven with server validation | Yes (s9). |
| CD5 | Mobile aim assist | Client-side 8° cone. |
| CD6 | Ultimate meter on death (only if CD2 meter mode is approved) | Halved. |
| CD7 | Self/friendly damage | None in FFA. |
| CD8 | Optional trailing `meta` on `ApplyDamage` and optional trailing `info` on `PlayerEliminated` | AI 1 accepted in principle. |
| CD9 | Ownership of `AbilityConfig`, `PowerRegistry`, `LoadoutService`, `Combat/*` | AI 2 (confirmed by AI 1). |
| CD10 | Health stored in `Humanoid` (server-owned) | Yes. |
| CD11 | AI 3 collapse hooks (position, radius, source) | Requested. |
