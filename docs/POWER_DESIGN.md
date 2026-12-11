# WORDVERSE — POWER DESIGN (AI 2)

Version 0.1 — 2026-12-08. Status: **PROPOSED. Nothing implemented or tested.** All numbers are initial guesses; see `docs/COMBAT_BALANCE.md`.

Scope: a framework for all powers, full kits for the three prototype powers named in GAME_DESIGN (Hellfire, Ice Age, Singularity), and identity sketches for the other example powers. The 12 names in the brief are examples, not a locked roster (decision CD1 in COMBAT_DESIGN).

## 1. Power template (every power must fill this in)

1. **Fantasy and verb:** one sentence + one verb (e.g. Hellfire = *burn*).
2. **Signature mechanic:** the thing no other power does (not "a projectile that does X").
3. **Kit:** primary, secondary, mobility, ultimate (GAME_DESIGN s6).
4. **Role and range band.**
5. **Strengths / weaknesses.**
6. **Counterplay:** what an opponent does; what powers counter it.
7. **Environment interaction:** player damage type, environment damage type, material notes.
8. **Interactions** with other powers/statuses.
9. **Rarity-independent:** rarity says how hard to discover, never how strong.

## 2. Anti-generic rules

- At most **one** of the four abilities may be a plain projectile.
- Every power has one signature mechanic that changes how the *target* or the *battlefield* behaves (a stacking status, a persistent zone, a displacement, a state toggle).
- At most one hard CC per kit; none longer than 1.5 s.
- No invulnerability, no full healing, no unavoidable damage.
- Each ultimate is telegraphed ≥ 1.4 s and escapable (COMBAT_DESIGN s13).
- Ability values come from the budget in COMBAT_BALANCE; a "cool" effect never justifies exceeding it.

## 3. Prototype power 1 — HELLFIRE

- **Fantasy / verb:** a living furnace; *burn and deny*.
- **Role:** offence and area denial, close/mid range (≤ 16 studs direct).
- **Signature mechanic:** **Burn stacks** (up to 3) that build with repeated hits and persist after the target leaves, plus **fire zones** that punish standing still.
- **Damage types:** player Fire; environment Blast (marble resists Fire, COMBAT_DESIGN F2).

| Slot | Ability | Behaviour | Telegraph / counter |
|---|---|---|---|
| Primary | **Scorch Wave** | Short windup (0.2 s), 70° cone out to 16 studs, instant hit, 1 Burn stack. | Short range; cone visible on cast; spacing beats it. |
| Secondary | **Brimstone Pot** | Lob a pot (range 40, 0.6 s flight); lands, creates a r=7 fire zone for 5 s. Zone ticks damage + Burn. | Landing marker visible during flight; leave the zone; Ice wall blocks LOS but not the zone. |
| Mobility | **Cinder Dash** | Client-driven dash 20 studs in 0.25 s, leaves a thin fire trail for 2.5 s. | Trail is small and slow-ticking; avoidable. |
| Ultimate | **Eruption** | Marks a point (≤ 50 studs, r = 15). 1.4 s telegraph, then an explosion with minimum 40% damage at the edge, leaves a fire zone for 4 s. Environment: Blast crater. | Telegraph is escapable at walk speed; mobility abilities cancel. |

- **Strengths:** highest sustained single-target damage at close range, strong area control, good against groups.
- **Weaknesses:** short range, predictable ground telegraphs, no defence, no hard CC; Chill stacks cancel Burn.
- **Counterplay:** keep distance (the cone is 16 studs); Ice Age's Chill cancels Burn stacks; Singularity pulls can be used to drag a Hellfire out of its zone; wait out zones.
- **Environment:** Fire damage is strong against Wood (×2.5) but this map is mostly marble (×0.3), so Hellfire's fire is mostly visual there. Eruption's Blast crater is its structural tool. Wooden props, when authored, become Hellfire's natural targets.

## 4. Prototype power 2 — ICE AGE

- **Fantasy / verb:** the world slows and locks; *chill and control*.
- **Role:** crowd control and zone control; mid range; low direct damage.
- **Signature mechanic:** **Chill stacks → Freeze.** Stacks slow, the 4th freezes briefly, then Frostbite prevents repeat freezes. Walls and a field convert space into slow.
- **Damage types:** player Ice; environment none for most abilities (wall is an ability entity, not destruction).

| Slot | Ability | Behaviour | Telegraph / counter |
|---|---|---|---|
| Primary | **Frost Shard** | Projectile (speed 80, range 70), 10 damage, 1 Chill. | Visible projectile; sidestep; walls and structures block it. |
| Secondary | **Glacial Wall** | Raise a wall 14 wide × 9 high × 2 thick at a point ≤ 30 studs, 6 s, HP 120. Blocks movement and projectiles. | Can be destroyed (Fire ×2 damage to the wall; Blast). Ability entity cap applies. |
| Mobility | **Ice Slide** | Client-driven glide 26 studs over 0.6 s; leaves a 6-wide frost strip for 3 s: enemies standing in it gain 1 Chill/s. | Strip is visible; cross it quickly. |
| Ultimate | **Glacial Epoch** | Frost field r = 22 centred where cast (≤ 20 studs from the caster) for 7 s. Chill tick every 0.75 s on enemies inside; first Freeze possible only after 3 s of exposure; the caster gets +20% speed inside. 1.8 s ground telegraph. | Leave the field; Burn stacks reduce Chill; kill the caster. |

- **Strengths:** controls space and movement, sets up other players' damage in FFA (everyone benefits from a frozen target), strong vs mobility-based powers.
- **Weaknesses:** low damage (≈10 dps ideal), Fire/Burn counters it, depends on hitting a visible projectile, Freeze is limited by Frostbite.
- **Counterplay:** close distance with Hellfire, burn stacks cancel Chill; mobility abilities clear Slow; line breaks vs the projectile; destroy the wall.
- **Environment:** player Ice vs Marble is neutral (×1) but Ice has no env call in v1 (no crater). Wall is entity-only.

## 5. Prototype power 3 — SINGULARITY

- **Fantasy / verb:** local gravity wells; *pull and position*.
- **Role:** positioning and displacement; mid range; low direct damage.
- **Signature mechanic:** **Pull wells** that move targets toward a point and **bend projectiles** that pass through them. Value comes from where enemies end up, not raw damage.
- **Damage types:** player Gravity; environment Gravity (Metal ×0.7; marble neutral).

| Slot | Ability | Behaviour | Telegraph / counter |
|---|---|---|---|
| Primary | **Collapse** | Aimed point ≤ 45 studs (raycast), 0.35 s windup, a r=9 pulse for 0.6 s that pulls targets toward the centre (max 10 studs displacement) and deals 14. | Visible ring from the start of the windup; move out; mobility cancels the pull. |
| Secondary | **Event Horizon** | Throw an orb (speed 40, range 35) that becomes a r=12 black hole for 3.5 s: pull (16 studs/s, capped), 7 dps, projectiles entering it bend toward the centre. | Visible orb and zone; leave; mobility cancels pull. |
| Mobility | **Warp Step** | Blink ≤ 24 studs toward the aim point; server raycast prevents ending in geometry. No invulnerability. | Short range, long cooldown. |
| Ultimate | **Singularity** | Marker ≤ 55 studs, r = 22, 1.8 s telegraph. Then 3.5 s of strong pull (speed capped), 9 dps. Ends with an implosion: 45 damage within 8 studs of the centre and a Gravity env call. | Escapable during telegraph; mobility ends the pull; Ice wall breaks LOS for implosion damage. |

- **Strengths:** controls fights, drags enemies into hazards or other powers' zones, strong with partners in FFA chaos.
- **Weaknesses:** needs timing; low direct damage (≈9 dps ideal); counters: mobility abilities, high-speed strafing.
- **Counterplay:** any mobility ability ends a pull; blocking line of sight; leaving radius during the telegraph.
- **Environment:** only players are pulled (no voxel/debris pull API, F7). If AI 3 later adds `detachSphere`, Singularity gains debris interaction. Pull never moves a target through solid geometry.
- **Overlap flag (CD1):** the brief also lists **Gravity**. Recommended: Gravity = vertical weight/lift and fall-speed manipulation; Singularity = horizontal pull. Or merge them. Decision needed before either is expanded.

## 6. Interaction matrix (prototype)

| ↓ acts on → | Hellfire | Ice Age | Singularity |
|---|---|---|---|
| **Hellfire** | — | Burn removes Chill stacks; fire destroys ice wall (×2); can melt Chill setups. | Zones are good vs pulled-in clusters; can burn pulled players. |
| **Ice Age** | Chill removes Burn stacks; walls block cones/pots' LOS; freezes a burning player (still burns). | — | Wall blocks the pull's line of sight; Frozen/Rooted targets can still be pulled (root stops walking, not displacement). |
| **Singularity** | Pull drags Hellfire out of its zone range or into others' zones. | Pull breaks Ice Age's range advantage; wells bend Frost Shards. | — |

Damage-type multipliers for *players* are 1.0 across the board in v1 (no resistances); interactions are carried by statuses and entities only. Material multipliers belong to AI 3's Materials table.

## 7. Roster sketches (example powers)

Identity only. No numbers until the prototype powers have been tested.

| Power | Verb | Signature mechanic (not a generic projectile) | Risk / note |
|---|---|---|---|
| Gravity | weigh | Raise/lower local gravity: lifted enemies fall damage; heavy enemies move slower. | Overlaps Singularity (CD1). |
| Thunderstorm | charge | Movement builds Static; spending Static calls delayed, telegraphed lightning strikes at marked places. | Needs strike telegraph budget. |
| Eclipse | shift | Toggles a Day/Night state (8 s) that changes ability behaviour and visibility. | Visibility must remain readable on mobile. |
| Bloom | grow | Plants seeds that mature into vines/thorn zones after 4 s. Burns easily. | Needs entity cap tuning. |
| Tidal | flood | Waves and **Wet** status: amplifies Chill, extinguishes Burn, conducts Thunderstorm. | Needs new status. |
| Earth | raise | Raises temporary cover and bursts; **blocked** until AI 3 provides a temporary-geometry API or ability entities are approved for this. | F8. |
| Phantom | mislead | Decoys, short visibility cloak, sound fakes. **Cannot** phase for invulnerability. | Anti-exploit review needed. |
| Tempest | redirect | Air currents that change projectile speed/direction and lift players slightly. | Overlap risk with Singularity. |
| Radiance | focus | Committal channelled beam with reflections off gold/glass surfaces; blocked by walls. | Channel interrupt rules needed. |

## 8. Power review checklist (before approving a new power)

- Signature mechanic present and not duplicated?
- Counterplay stated for each ability?
- Within the damage and CC budget (COMBAT_BALANCE s2)?
- Env interaction uses only allowed calls (COMBAT_DESIGN s12)?
- Readable telegraphs and colour/shape coding?
- Works on mobile controls (≤ 4 ability buttons)?
- Rarity unrelated to strength?
- Plan for telemetry (pick, win, elimination rates)?
