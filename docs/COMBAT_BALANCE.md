# WORDVERSE — COMBAT BALANCE (AI 2)

Version 0.2 — 2026-12-15. Status: **PROPOSED. Every number below is an initial tuning guess. Only the arithmetic has been checked (headless run T-004: 88/88 pass); no number has been tested in play.**
Numbers live in `src/shared/AbilityConfig.luau` / `GameConfig` once approved; this document explains *why*.

Change log: v0.2 reconciles two figures flagged by the headless run (TASK_BOARD R7): ideal Hellfire time-to-kill is ≈ 5.4 s (was 5.2) and the Eruption floor-tile radius is ≈ 11.4 studs (was ≈ 12). It also states the one-hit rule for marble components precisely.

## 1. Global constants

| Constant | Value | Why |
|---|---|---|
| Max health | 100 | Round number; damage values read as percentages. |
| Walk speed | 16 | Roblox default; telegraph rules assume it. |
| Regen | 3 HP/s after 6 s without damage | Recovery without instant reset; discourages hiding for a full heal. |
| Global cast lock | 0.25 s | Blocks animation-cancel and same-frame multi-cast. |
| Switch time / switch cooldown | 0.4 s / 1.5 s | Switching is a decision, not a free action; satisfies the "no exploit" rule. |
| Hard CC cap | 1.5 s per effect | Prevents lock-out frustration. |
| Steadfast (post-CC immunity) | 2 s | Prevents chained hard CC. |
| Frostbite (post-Freeze immunity) | 5 s | Freeze needs setup; repeating it is not allowed. |
| Spawn protection | 3 s (AI 5 owns; provisional in `GameConfig`) | Ends on attack. |
| Kill credit window / assist window | 6 s / 8 s | Covers hit-and-run; assist needs ≥ 25 dmg or a hard CC. |
| Ultimate meter (OPTIONAL, only if CD2 approved; default is a 75 s cooldown) | passive 0.8/s, +0.35 per damage dealt, +0.2 per damage taken, cost 100, halved on death | ≈ one ultimate per 75 s of active play (≈ 4–5 per match), same cadence as word selection. |
| Intent rate limit | 8/s, burst 4 | Above any legitimate input rate (shortest cooldown 1.0 s). |
| Entity caps | 3 per player, 40 global | Bounds server cost. |
| Env call budget | 4/s global; ≥ 1.5 s per player; heavy (power > 150) ≥ 6 s per player | Destruction is synchronous and unmeasured (F4). |

## 2. Budget method

Each ability is assigned **damage-equivalent points** (DEP) per cooldown so unlike effects can be compared.

| Effect | DEP value |
|---|---|
| 1 direct damage | 1 |
| Burn stack-second | 3 (per stack, per second of one stack) |
| Slow 12% for 1 s | 2 |
| Hard CC (root) per second | 25 |
| Displacement 10 studs | 8 |
| Zone denial per second per target-sized area | 6 |

Target **sustained DEP/s**: offence-role power ≈ 20, control-role ≈ 14, positioning-role ≈ 10 (including non-damage value). Direct damage is therefore deliberately highest on Hellfire and lowest on Singularity. The weights are guesses; the point is a consistent yardstick that playtests then adjust.

## 3. Ability tables

### 3.1 Hellfire

| Ability | Dmg | Status | Cooldown | Windup | Range / shape | Duration | Env call |
|---|---|---|---|---|---|---|---|
| Scorch Wave | 16 | 1 Burn stack | 1.4 s | 0.2 s | cone 70°, 16 studs | instant | none |
| Brimstone Pot | zone 8/s | Burn every 1 s | 10 s | 0.3 s | lob 40, r = 7 | 5 s | impact: Blast r4 power 60 (cosmetic on marble) |
| Cinder Dash | trail 4/s | none | 7 s | 0 | dash 20 | trail 2.5 s | none |
| Eruption | 55 centre → 40% at edge | Burn 1 stack, zone 8/s | 75 s (or meter 100, CD2) | 1.4 s telegraph | point ≤ 50, r = 15 | zone 4 s | Blast r14 power 240 |

Burn: 3 dmg/s per stack, 4 s, max 3 stacks, duration refreshes.

Why: Scorch Wave is the baseline damage tool: 16/1.4 ≈ 11.4 dps plus Burn. Over 5 s of perfect hits (casts at 0, 1.4, 2.8, 4.2 s) it deals 64 direct + 32.4 Burn = 96.4 (verified arithmetic, T-004), so the target has ≈ 3.6 HP left at 5 s and Burn alone (9 dps) finishes it by ≈ 5.4 s: ideal TTK ≈ 5.4 s. Its cost is a 16-stud range and a visible cone, so hit rate is lower than a ranged power's. Pot costs 10 s because a 5 s zone with ≈ 8 dps (plus Burn) is strong denial. The pot's env call is intentionally weak (marble is Fire-resistant and this call is cosmetic). Eruption's env power 240: marble floor tiles (HP 80) are destroyed out to 14 × √(1 − 80/240) ≈ 11.4 studs from the centre. A marble component (HP 240) takes 240 × (1 − (d/14)²) where d is the distance from the blast centre to the component's bounding box: it dies in one hit only if the centre lies inside the box (d = 0), otherwise it survives and a pillar section normally needs two hits (F3). To be reviewed with AI 3.

### 3.2 Ice Age

| Ability | Dmg | Status | Cooldown | Windup | Range / shape | Duration | Env call |
|---|---|---|---|---|---|---|---|
| Frost Shard | 10 | 1 Chill | 1.0 s | 0.15 s | projectile speed 80, range 70 | — | none |
| Glacial Wall | 0 | blocks | 12 s | 0.4 s | point ≤ 30; 14×9×2; HP 120 | 6 s | none (ability entity) |
| Ice Slide | 0 | frost strip: 1 Chill/s | 8 s | 0 | glide 26 over 0.6 s | strip 3 s | none |
| Glacial Epoch | 4/s | Chill tick 0.75 s | 75 s (or meter 100, CD2) | 1.8 s telegraph | field r = 22, ≤ 20 from caster | 7 s | none |

Chill: −12% move speed per stack, 3 s per stack timer, max 4. 4th stack → Frozen (root, no abilities) 1.0 s, then Frostbite 5 s. First Freeze from the field only after 3 s of continuous exposure.

Why: Frost Shard at cooldown 1.0 s can keep at most 3 stacks alive (3 s timers), so a Freeze **always** needs a second source (strip, field, an ally's setup, or a Wall funnel). That is the intended skill gate and why direct damage is only 10 dps (ideal TTK ≈ 10 s). Wall HP 120: breakable by about four Scorch Wave hits (16 × 2 fire multiplier = 32 each), so it is a delay, not a safe zone. Field radius 22 needs a telegraph of at least (22 + 4) / 16 = 1.63 s under the escape rule, so the telegraph is 1.8 s (1.8 × 16 = 28.8 ≥ 26). In addition the field applies no hard CC for its first 3 s of exposure, so leaving is easy. Re-check in playtest.

### 3.3 Singularity

| Ability | Dmg | Status | Cooldown | Windup | Range / shape | Duration | Env call |
|---|---|---|---|---|---|---|---|
| Collapse | 14 | Pull ≤ 10 studs | 2.0 s | 0.35 s | point ≤ 45; r = 9 | 0.6 s | none |
| Event Horizon | 7/s | Pull 16 studs/s (cap) | 14 s | 0.3 s | orb speed 40, range 35; r = 12 | 3.5 s | none |
| Warp Step | 0 | none | 8 s | 0 | blink ≤ 24 | instant | none |
| Singularity | 9/s + 45 implosion (≤ 8 studs) | Pull 28 studs/s (cap) | 75 s (or meter 100, CD2) | 1.8 s telegraph | point ≤ 55; r = 22 | 3.5 s | Gravity r10 power 250 at implosion |

Why: Collapse 14/2.0 = 7 dps with 0.6 s of displacement; Event Horizon adds ≈ 1.75 dps sustained (7 dps × 3.5 s / 14 s) → ≈ 8.75 dps total, ideal TTK ≈ 11.4 s alone. The power's budget is spent on displacement DEP (a 10-stud pull ≈ 8 DEP per 2 s ≈ 4 DEP/s). Ultimate telegraph 1.8 × 16 = 28.8 ≥ 22 + 4 = 26, so it satisfies the escape rule. Implosion env: Gravity power 250 r10 — marble tiles destroyed out to ≈ 8.2 studs; a marble component (HP 240) dies in one hit only if the implosion centre is inside its bounding box (same d = 0 rule as Eruption).

## 4. Derived targets (ideal = every hit lands, single target)

| Power | Sustained dps | Ideal time-to-kill | Notes |
|---|---|---|---|
| Hellfire | ≈ 19 | ≈ 5.4 s | Needs close range; realistic TTK 10 s+. |
| Ice Age | ≈ 10 | ≈ 10 s | Plus setup potential for others. |
| Singularity | ≈ 8.75 | ≈ 11.4 s | Value in displacement. |

Target: in an average 1v1 with misses and mobility, kills take 10–20 s so fights are readable. In FFA, several players typically contribute. Expect Hellfire to be over-represented in close fights (to watch).

Ultimates add burst: a full Eruption on a stationary target ≈ 55 + 32 zone ≈ 87, a Singularity full cycle ≈ 31 + 45 = 76. Both are escapable by design and neither one-shots a full-health player.

## 5. Why these values avoid known problems

- No power kills from full health in one ability. Highest single hit 55.
- Burn and Chill cancel, so none dominates the other.
- Mobility abilities clear Slow and end pulls but do not grant invulnerability.
- No healing, no unavoidable damage, no hard CC beyond 1.5 s; Freeze needs setup.
- Rarity is not a variable anywhere in this document.

## 6. Anti-abuse values

- Spam: per-ability cooldowns, global lock, per-player intent bucket.
- Ult farming: damage-dealt gain ignores hits < 0.5 s apart on the same target; DoT gain at 50%.
- Cooldown reset via loadout change: impossible (cooldowns are per ability id).
- Repeated Freeze: Frostbite 5 s; hard CC: Steadfast 2 s.
- Environmental farming: kill credit only via last damager within 6 s; env hazards once per player per collapse.

## 7. Telemetry (for tuning; storage owned by AI 4/5)

Per match and per power: picks, time equipped, damage dealt/taken, eliminations, deaths, assists, ability uses and hit rates, statuses applied, ultimate uses and outcomes, average TTK, beginner vs experienced split (needs the player-level definition from AI 4/5). Rule from GAME_DESIGN: do not nerf solely because a power is popular — look at win rate and elimination rate together.

## 8. Test plan (what must be measured before any number is trusted)

1. Combat pure-logic unit tests (damage, cooldowns, status rules, falloff). **Done headless (T-004, 88/88); arithmetic only.**
2. Single-player dummy tests: dps and TTK vs a 100 HP dummy with each power's rotation.
3. Two-client tests: hit registration under added latency (Studio network simulator), pull/knockback behaviour, mobility validation false-positive rate.
4. 8-player bot test: server frame time, event rate, entity counts.
5. Mobile device test: effects budget, input layout.
6. Playtests: compare against the targets in section 4.

Record all results in `docs/TESTING_LOG.md`. Nothing is called balanced until (6) has happened.
