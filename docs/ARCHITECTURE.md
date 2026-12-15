# WORDVERSE — ARCHITECTURE

Owner: AI 1 (Lead). Version 1.2 — 2026-12-15. v1.1 (2026-12-07) merged the earlier AI 1 proposal v0.1 (commits `8fc5727`, `8cb4f9e`) with the code audit (`docs/AUDIT.md`); §14 lists where the two differed. v1.2 records the user's approvals (§12) and answers AI 2's requests (§16).
Status: **A1–A4, D1 and D2 APPROVED by the user on 2026-12-15 (relayed in chat); interfaces in §4–§7 are Confirmed**, including the additive items accepted in §16. Nothing in §4–§8 is implemented unless §3 says so. Nothing is Verified in Studio against this architecture; the first integration slice (Stage 5) is not written.

## 1. Principles
1. The server owns every competitive outcome. Clients send *intent* (a slot, an aim direction, a text string) and render results.
2. One owner per system and per piece of data. Other systems use the owner's public API or events — never its internals or tables.
3. Systems talk through (a) the owner's module API, (b) the server event bus (§6), (c) validated Remotes (§7). No other coupling.
4. Data-driven: tunables in `GameConfig` / per-system config modules, not scattered literals.
5. Mobile first: bounded Part counts, bounded loops/connections, low Remote traffic, no per-frame server work that scales with player count × parts.
6. Environment: **Roblox Studio on PC is primary and the environment of record for test results; Studio Lite on Android is secondary.** Any API not yet verified in Lite (CollisionGroups, `UnreliableRemoteEvent`, DataStore, `SetNetworkOwner`) is **unverified** there and must be isolated behind `pcall` or a thin wrapper. Every TESTING_LOG entry states PC or Lite.

## 2. Repository → Studio mapping (adopted from v0.1; pending approval)
| Repo path | Roblox location |
|---|---|
| `src/server/` | `ServerScriptService/Server` (subfolders: `Core`, `Destruction`, `Combat`, `Words`, `Data`, `Match`) |
| `src/shared/` | `ReplicatedStorage/Shared` |
| Remotes (created at runtime by the server) | `ReplicatedStorage/Remotes` |
| `src/client/` | `StarterPlayer/StarterPlayerScripts/Client` |
| `tests/` | `ServerScriptService/Tests` (never shipped in a published place) |
Notes:
- **Sync method: Rojo (approved, A2).** `default.project.json` at the repo root implements the table above. Rojo needs a PC and does not work in Studio Lite; Lite users must copy scripts by hand. The file was checked with `rojo build` 7.7.1 (structure only, TESTING_LOG T-005); it has **not** been loaded in Studio.
- **Rojo file suffixes decide the Roblox class:** `*.server.luau` → Script (runs automatically), `*.client.luau` → LocalScript, plain `*.luau` → ModuleScript. A LocalScript placed under `ServerScriptService` never runs. Every `*.server.luau` under `tests/` becomes a Script in `ServerScriptService/Tests` and **runs on every Play**; owners must keep tests from interfering with each other (see TASK_BOARD R6).
- Destruction modules only `require` **siblings** via `script.Parent`, so the `Destruction` folder works wherever it is placed — keep it intact.
- **Known break under the approved mapping (not yet fixed; AI 3 files, TASK_BOARD R4):** `src/server/Map/ArenaBuilder.luau:636` looks up `ServerScriptService.Destruction`, which no longer exists, so under Rojo the arena silently falls back to the static `PlatformFallback` disc and **loses the craterable floor**. The tests `DestructionPrototypeTest`, `Stage3PrototypeTest`, `PrototypeStructures` and `ArenaV5Runner` hard-code `ServerScriptService.Destruction`, `.Map` or `.PrototypeStructures` and will wait forever. `tests/Destruction/Stage3TestClient.client.luau` becomes a LocalScript under `ServerScriptService/Tests` and will not run.
- Cross-folder access goes through the bootstrap's `services` registry (§4.0), not hard-coded paths.

## 3. Current implementation status (verified against repo `0d8fd71`, 2026-12-15)
| Area | Owner | State |
|---|---|---|
| Destruction: `Materials`, `VoxelGrid`, `DestructionService`, `StructureGraph`, `FloorZone`, `DestructionManager` | AI 3 | Code exists. **Not run in Roblox.** Static analysis clean (no syntax errors); 19 pure-logic VoxelGrid/Materials checks pass in a headless Luau CLI (not Roblox). See TESTING_LOG. |
| Map (`ArenaBuilder`, `CentralArena`, `StructureConverter`) | AI 3 | Code exists. Stage 3 manual single-player play test partially passed in Studio-PC (T-003); the newer map and converter are **UNTESTED**. Full Colosseum not complete. |
| Combat: `Combat/Logic/{Falloff,Cooldowns,StatusRules,DamageModel}` | AI 2 | M0 pure-logic modules exist; **88/88 checks pass headless** (T-004). No services, remotes or abilities yet; nothing run in Roblox. |
| Words / Lexicon / mastery / data | AI 4 | **No code in repo.** |
| UI / match / scoring / respawn / matchmaking | AI 5 | **No code in repo.** |
| Shared config, types, Net, event bus, bootstrap | AI 1 | **Not yet written** (this document defines them). |
If AI 2/4/5 hold unpushed work, it is invisible to AI 1 and counts as nonexistent until committed.

## 4. Module responsibilities and public API (CONTRACTS)

### 4.0 Service lifecycle (adopted from v0.1)
Every server service is a ModuleScript returning a table with:
```lua
type Service = {
  Name: string,
  Init: (services: { [string]: any }) -> (),  -- store references only; no cross-service calls, no yielding, no side effects
  Start: () -> (),                            -- begin runtime behaviour (connect events, start timers)
}
```
`src/server/Main.server.luau` (AI 1, **not yet written**) requires every service, registers it by `Name` in a `services` table (which also holds `Events`, §6), calls all `Init(services)`, then all `Start()`. Services reach each other **only** through that table, looked up at call time (never at require time), never by requiring each other. Shared modules (`GameConfig`, `Types`, `Net`) are `require`d directly from `ReplicatedStorage/Shared`.

### 4.1 Shared (AI 1 owns; others may *add* entries to their own registries)
- `Shared/Types.luau` — exported types (below). `Shared/GameConfig.luau` — all tunables (slots=3, selection interval 75 s, respawn 5 s, match 480 s, spawn protection, max word length 32, etc.; values from GAME_DESIGN, adjustable after testing).
- `Shared/Net.luau` — Remote definitions (name, direction, payload shape), creation under `ReplicatedStorage/Remotes`, and server-side validation helpers (§7).
- `Shared/DamageTypes` (in `Types`): the canonical list `"Blast" | "Fire" | "Ice" | "Gravity" | "Arcane" | "Physical"` (already used by `Materials`). Mapping: Hellfire → Fire/Blast, Ice Age → Ice, Singularity → Gravity.

Core data types (Luau; contract text, not yet compiled — Stage 5 will run them through `luau-analyze`):
```lua
export type PowerId = string                       -- stable key, lower_snake_case: "hellfire", "ice_age", "singularity"; display names live in registries only
export type Rarity = "Common" | "Uncommon" | "Rare" | "Mythical"
export type AbilityKind = "Primary" | "Secondary" | "Mobility" | "Ultimate"
export type DamageType = "Blast" | "Fire" | "Ice" | "Gravity" | "Arcane" | "Physical"

export type PowerMeta = {          -- identity; owner AI 4 (WordRegistry)
  id: PowerId, displayName: string, rarity: Rarity, role: string, description: string,
}
export type DestructionSpec = { radius: number, power: number, damageType: DamageType }
export type AbilityDef = {         -- gameplay numbers; owner AI 2 (AbilityConfig)
  id: string, kind: AbilityKind, cooldown: number, range: number,
  damage: number?, damageType: DamageType, destruction: DestructionSpec?,
  -- AI 2 extends with its own fields (statuses, projectile speed, ...) inside `extra`
  extra: { [string]: any }?,
}
export type PowerKit = { powerId: PowerId, abilities: { [AbilityKind]: AbilityDef } }

export type WordEntry = { word: string, powerId: PowerId, aliases: { string } }  -- owner AI 4
export type Loadout = { [number]: PowerId? }  -- slots 1..GameConfig.Slots; nil = empty
```
`PowerMeta` (AI 4) and `PowerKit` (AI 2) are linked **only by `powerId`**. Neither AI edits the other's registry file.

### 4.2 Combat ↔ Words (AI 2 ↔ AI 4)
AI 4 exposes `WordRegistry` (pure, shared) and `WordService` (server):
```lua
WordRegistry.resolve(rawText: string): ResolveResult        -- pure, in Shared; normalizes case/whitespace; no side effects (the server is still the only authority that acts on it)
type ResolveResult =
  { ok: true, powerId: PowerId, matchedWord: string, viaAlias: boolean }
  | { ok: false, reason: "Empty" | "TooLong" | "Unrecognized", suggestions: { string } }
WordService.submitSelection(player: Player, rawText: string): ResolveResult  -- server-only; calls WordRegistry.resolve, records discovery, grants per rules (D1)
WordRegistry.getPowerMeta(powerId: PowerId): PowerMeta?
```
AI 2 owns `PowerRegistry` (Shared, readable on both sides): `PowerRegistry.get(powerId): PowerKit?` (abilities and numbers). Power *identity* (`PowerMeta`: name, rarity, role, description) is owned by AI 4 in `WordRegistry`; the two are joined only by `powerId`.
Equip flow (all server-validated): client `Loadout_Equip(slot, powerId)` → `LoadoutService.equip(player, slot, powerId): (boolean, string?)` → allowed only if `powerId` is in the player's *match-available set* (D1: granted by selections this match, cleared on `MatchReset`) → fires `Events.LoadoutChanged(player, loadout)`.
Combat reads: `LoadoutService.get(player): Loadout`, `LoadoutService.getActive(player): PowerId?`. Cooldown state is keyed **per player per ability**, not per equipped slot, so switching never resets cooldowns (GAME_DESIGN §5). Rarity and mastery **never** change competitive numbers (GAME_DESIGN §7, §11); they may only affect cosmetics. If AI 2 ever needs mastery, it reads `LexiconService.getMastery(player, powerId)` and must raise it with AI 1 first.
Ownership: `LoadoutService` = AI 2 (slots, active power, switching state). Availability checks call `LexiconService`/`WordService` (AI 4).

### 4.3 Combat ↔ Destruction (AI 2 ↔ AI 3)
**Single entry point: `DestructionManager`** (AI 3, already in repo). `DestructionService` is the internal voxel-arena class used by `FloorZone`; gameplay code must not call it directly.
```lua
DestructionManager:explode(worldPos: Vector3, radius: number, power: number, damageType: DamageType?, source: Player?)
  -> { floorCells: number, destroyed: number, fell: number } | nil      -- nil = rejected input
DestructionManager:addProtectedSphere(center: Vector3, radius: number)  -- structures only (see limitation)
DestructionManager:reset()        -- YIELDS; MatchService waits for it
DestructionManager:getStats()
```
Rules:
1. Only server `AbilityService` (AI 2) calls `explode`, and only after validating the ability: caster alive, equipped/active power, cooldown ready, server-side range/aim, rate limit. `explode` clamps radius (≤ `floor.maxRadius`, default 30) and power (≤ 400) and rejects NaN but **does not authorize**. Never expose it via a Remote.
2. Destruction values come from `AbilityDef.destruction`; AI 2 does not invent separate numbers per call site.
3. Destruction never damages players. In the same server handler, AI 2 applies player damage using its own sphere/hit query. Order: validate → `explode` → apply player damage → fire `Events.AbilityResolved`.
4. Replication: voxel/component Parts are server-owned Instances; Roblox replicates them. No destruction Remotes. (Late-join consistency is **unverified**.)
5. Falling-structure damage to players, and Singularity pulling debris/voxels, are **not implemented**. Interim: Singularity uses `"Gravity"` damage only. AI 3 to propose `detachSphere`; AI 2 to define desired hook (see TASK_BOARD).
6. Performance: `explode` runs synchronously and may spike frames. AI 2 must not call it more than once per ability resolution; global explosion budget (calls/sec) to be set in `GameConfig` after Studio measurement.
Requested of AI 3 (additive, non-breaking): manager-level signals `Exploded(pos, radius, result, source)` and `Collapsed(centerPos, count)` forwarded from the floor arena and `StructureGraph.ComponentDestroyed`, so AI 2/AI 4/AI 5 can react without touching internals.

### 4.4 Words ↔ Progression (AI 4 internal + consumers)
```lua
LexiconService.hasDiscovered(player, powerId): boolean
LexiconService.discover(player, powerId, source: "Selection" | "Challenge" | "Admin"): boolean   -- true if newly discovered; fires Events.WordDiscovered
LexiconService.getEntry(player, powerId): LexiconEntry?
ProgressionService.addMasteryXp(player, powerId, amount: number, reason: string)   -- server-only; clamps; anti-spam rules live here
ProgressionService.getMastery(player, powerId): { xp: number, level: number }
```
Mastery inputs arrive via the event bus (`DamageDealt`, `AbilityResolved`, `PlayerEliminated`, match participation) — AI 2 does **not** call `addMasteryXp`; AI 4 subscribes and applies the anti-spam rules. Discovery, recognition and mastery stay separate concepts (GAME_DESIGN §4).
Persistent schema (owned by AI 4, reviewed by AI 1; carries `schemaVersion`; only `DataService` touches DataStores):
```lua
export type Profile = {
  schemaVersion: number,
  lexicon: { [PowerId]: { discoveredAt: number, mastery: { xp: number, level: number }, uses: number } },
  stats: { eliminations: number, deaths: number, matches: number, wins: number },
}
```
The loadout is **match-scoped (D1) and not part of the Profile**. `DataService.getProfile(player): Profile?` (nil until loaded), event `ProfileLoaded(player)`, `ProfileReleased(player)`. Only AI 4 code writes `lexicon`; everyone else uses the services above. Persistence is Phase 3: until then profiles are in-memory per session.

### 4.5 Match systems ↔ all (AI 5 owns state; others react)
`MatchService` (AI 5) owns the match state machine and respawn:
```
Intermission → Starting → InProgress → Ending → Resetting → Intermission
```
(v0.1's coarse `Lobby / Running / Ended` map to `Intermission / InProgress / Ending`; `Starting` and `Resetting` are added because the arena reset yields and must be awaited.)
```lua
MatchService.getState(): MatchState ; MatchService.getMatchId(): number?
MatchService.isInProgress(): boolean
MatchService.respawn(player)   -- server only; picks a SpawnPad (attribute SpawnPad=true), applies spawn protection
```
Events (§6): `MatchStateChanged(state, prevState, matchId)`, `PlayerSpawned(player, spawnCFrame)`, `PlayerEliminated`.
Rules:
- **Reset ordering** (MatchService enforces): `Ending` (freeze, publish results) → `Resetting`: `DestructionManager:reset()` (yields; wait for it) → fire `MatchReset(matchId)` so systems clear *match-scoped* state (cooldowns, active power, match score, status effects, per-match word grants) → `Starting`.
- Match-scoped data is keyed by `matchId` or cleared on `MatchReset`. **Permanent data (Profile) is never touched by a match reset.**
- Combat only resolves while `MatchService.isInProgress()` (plus defined training states); outside it, damage and `explode` are rejected server-side.
- Word selection prompts (~every 75 s, GameConfig) are scheduled by AI 5 (`MatchService` timers) and handled by AI 4 (`WordService.submitSelection`); AI 5 sends `Words_Prompt` to clients.
- Scoring: `ScoringService` (AI 5) is the only writer of match scores; it listens to `PlayerEliminated` and validates (anti-farming, assists, environmental kills). Eliminations are **declared by CombatService** (AI 2: it owns health), never by clients.
- Spawn protection: set by `MatchService`, read by `CombatService` (damage ignored while active); ends on first attack (CombatService clears it via `MatchService.clearSpawnProtection(player)`).
- Match instancing (D2, approved): **one match per server, one arena, one `DestructionManager`**. Hub/matchmaking, if ever added, sits outside this server's match.

## 5. Authority table
| Decision | Authority | Client may |
|---|---|---|
| Damage, health, elimination | CombatService (AI 2) | send ability intent; render |
| Cooldown completion | AbilityService (AI 2), server clock | display from a server end-timestamp |
| Equipped powers / switching | LoadoutService (AI 2) | request equip/switch |
| Word recognition, discovery, ownership, unlocks | WordService/LexiconService (AI 4) | submit text |
| Mastery / progression | ProgressionService (AI 4) | view |
| Match state, timers, results, respawn | MatchService (AI 5) | view |
| Scores / victory | ScoringService (AI 5) | view |
| Destruction validity and state | DestructionManager (AI 3) | view replicated Instances |
| Saving/loading | DataService (AI 4) | none |

## 6. Server event bus (`src/server/Core/Events.luau`, AI 1)
One module holding named signals (BindableEvent wrappers or a small Signal class; implementation chosen in Stage 5 and verified in Studio). Events are **server-only** and carry plain data. Canonical set (publisher → typical subscribers):
- `DamageDealt(attacker, victim, amount, powerId, abilityId, meta?)` — Combat → Progression, Scoring
- `AbilityResolved(player, powerId, abilityId, hitCount)` — Combat → Progression
- `PlayerEliminated(victim, killer?, assists, cause: "Player"|"Environment"|"Fall"|"Self", info?)` — Combat → Scoring, Match, Progression (this is v0.1's `CombatService.Eliminated`; one event, published on the bus)
- `LoadoutChanged(player, loadout)` — Loadout → UI sync
- `WordDiscovered(player, powerId, isNew)` — Lexicon → UI, Progression
- `MatchStateChanged(state, prevState, matchId)`, `MatchReset(matchId)`, `PlayerSpawned(player, cframe)` — Match → all
- `ArenaExploded(pos, radius, result, source)`, `ArenaCollapsed(pos, count)` — Destruction → Combat/FX
Subscribers must not yield inside handlers and must not assume handler order. Adding an event requires AI 1 approval; payload changes are breaking changes.

## 7. Networking (`Shared/Net`) and anti-exploit baseline
Remotes live in `ReplicatedStorage/Remotes`, created by the server at startup from the definitions in `Shared/Net`, named `Domain_Action`.
Client → Server:
- `Combat_UseAbility(kind: AbilityKind, aimDir: Vector3, aimPoint: Vector3?, seq: number?)` → server `AbilityService:Activate(player, kind, aimData)` (v0.1 wrote `slotIndex`; `kind` is used instead because *equipped-power* slots 1–3 and *ability kinds* are different axes — see §14)
- `Combat_SwitchPower(slot: number, seq: number?)` (1..Slots)
- `Loadout_Equip(slot: number, powerId: string)`
- `Words_Submit(text: string)` (≤ `GameConfig.MaxWordLength`)
Server → Client: `Combat_Sync` (typed sub-messages `{ t: "snapshot" | "ack" | "status", ... }`: active power, cooldown end-times, loadout, cast acks echoing `seq`, status changes — no extra remotes), `Words_Result`, `Words_Prompt(open, closesAt)`, `Match_State`, `Match_Scores`, `Fx_Event(kind, payload)` (cosmetic only; unreliable variant only after Studio verification).
Server-side rules for **every** handler (enforced in `Net.bind(name, schema, handler)`): argument type/range check (NaN, inf, string length, enum membership), per-player token-bucket rate limit, player-state check (alive, in match), then logic. Clients never send positions of *other* things, damage numbers, hit lists, times, or ids that are not validated against a registry. The origin of an attack is derived server-side from the caster's character; the client's aim is a *direction* clamped and sanity-checked (range, line of sight, max turn rate where relevant). Rejections are silent to the client and counted for tuning. Replicated "state for display" uses server timestamps (`workspace:GetServerTimeNow()`), never client clocks.

## 8. Performance budgets (targets; unmeasured)
- Collidable gameplay Parts ≤ ~3,000 (floor ≈ 1,340 + structures ≈ 450 + static ≈ 400); active debris ≤ 64 (shared).
- Remote traffic: abilities are event-driven (no per-frame remotes); sync snapshots only on change.
- No unbounded `while true` loops; every connection owned by a service that disconnects it on `destroy`/match reset; per-player data cleaned on `PlayerRemoving`.
- Physics: debris in collision group `WVDebris`; no server-side per-frame raycast sweeps over all players.

## 9. Coding standards
See `DEVELOPMENT_RULES.md` (authoritative for style, file ownership, submission format).

## 10. Dependency map (who may call whom)
```
Main → all services (init/start)           Shared: read by everyone
CombatService/AbilityService/LoadoutService → DestructionManager, LexiconService (read), MatchService (state), Events (publish)
WordService/LexiconService/ProgressionService/DataService → Events (subscribe), MatchService (state, read-only)
MatchService/ScoringService → DestructionManager:reset, Events, CombatService (spawn protection hook)
DestructionManager → (nothing outside Destruction/ except Materials-agnostic callers)
Client → Net only
```
No cycles at require time (lazy lookup through the `services` registry). Destruction depends on nothing from the other four systems; this must stay true.

## 11. Destruction notes (AI 3, preserved; the interface rules in §4.3 apply, approved, A4)
- Existing (untested): `src/server/Destruction/{Materials,VoxelGrid,DestructionService}.luau`; `arena:explode(pos, radius, power, damageType, source)`, `arena:reset()`, events `Exploded`, `Collapsed`. Server-only; callers must authorize.
- Approved hybrid (2026-12-06), implemented as untested prototype: `StructureGraph` (component-based architecture), `FloorZone` (4-stud craterable annulus), `DestructionManager` (single entry `explode`, protection spheres, `reset`). Debris budget shared via the floor arena. See `docs/MAP_BLUEPRINT.md` §4 and `docs/STAGE3_PROTOTYPE.md`.
- Coupling to note: `StructureGraph` needs the floor arena as its debris sink (`config.arena`); the floor arena must exist before any graph.

## 12. Decisions (recorded)
| ID | Decision | Approved | Effect |
|---|---|---|---|
| A1 | Repo→Studio mapping as in §2. | User, 2026-12-15 | Layout fixed. |
| A2 | **Rojo** is the sync method. | User, 2026-12-15 | `default.project.json` added (AI 1). PC only; not usable in Lite. |
| A3 | Service lifecycle `Name` / `Init(services)` / `Start()` and the `services` registry (§4.0). | User, 2026-12-15 | Binding on all services. |
| A4 | Interface contracts §4–§7. | User, 2026-12-15 | Contracts Confirmed; changes follow §13. |
| D1 | A word selection grants a power **for the current match only** (match-available slot; resets each match). | User, 2026-12-15 ("match-only slot, resets each match, one match only") | `LoadoutService` and the match-available set are match-scoped and cleared on `MatchReset`; the Profile does not store a loadout (§4.4). **AI 1 reading, to be corrected if wrong:** the permanent *discovery* record (GAME_DESIGN §2, §4: permanent word collection) is unaffected — D1 governs only what a selection grants for combat. |
| D2 | One match per server. | User, 2026-12-15 | One arena instance and one `DestructionManager` per server (§4.5). |
| D3 | **Players start every match with empty power slots**; the first power comes from the first word selection. | User, 2026-12-15 (confirmed in chat) | `LoadoutService` starts empty at match start and after `MatchReset`; combat rejects abilities with `NoPower` until a power is equipped. When the first selection happens is AI 5's to propose (see open items). |
Confirmed interfaces: §4–§7 as written, plus the additions in §16.

Still open (not decided by the user or AI 1 here):
- **Timing of the first word selection** — D3 means players have no power until they make a selection, and GAME_DESIGN has selections every ~60–90 s. AI 5 proposes the first-selection timing (e.g. shortly after match start) and the user approves; AI 1 flags the risk of a long defenceless opening.
- **AI 2's design questions CD1** (Gravity/Singularity overlap) and **CD2** (ultimate gating) — user decisions; they change approved design.
- **Spawn-protection length** — provisional 3 s in `GameConfig` until AI 5/user confirm.

## 13. Change control
Work that depends on another AI's undelivered output is governed by `DEPENDENCY_GATES.md`.
Changing a contract in §4–§7 requires: AI 1 approval, an entry here, and notice in `TASK_BOARD.md` to every consuming AI. Implementations must follow the contract or request a change; do not diverge silently.

## 14. Reconciliation with the earlier v0.1 proposal
| Topic | v0.1 | This version | Why |
|---|---|---|---|
| Repo→Studio mapping, Remotes location | `ServerScriptService/Server`, `ReplicatedStorage/Shared`, `ReplicatedStorage/Remotes`, `StarterPlayerScripts/Client`, `ServerScriptService/Tests` | **Adopted unchanged** | Already committed and compatible |
| Service lifecycle | `Init(services)` / `Start()` + registry | **Adopted** (replaces my `init(ctx)` draft) | Simpler; same cycle-avoidance |
| Power IDs | `lower_snake_case` | **Adopted** | Display names stay out of logic |
| `schemaVersion`, DataService-only DataStore access | yes | **Adopted** | — |
| Word resolution | `WordRegistry.resolve` | **Adopted**; `WordService.submitSelection` wraps it server-side | Pure function is shared/testable headless |
| Power definitions | `PowerRegistry.get` returns identity + abilities (AI 4 owner) | **Split:** `PowerMeta` (AI 4, WordRegistry) and `PowerKit` (AI 2, `PowerRegistry.get`), joined by `powerId` | Task board gives kits to AI 2 and words to AI 4; avoids two AIs editing one file |
| Health reduction | `CombatService:ApplyDamage` only path | **Adopted** (add to AI 2 requirements) | — |
| Activation | `AbilityService:Activate(player, slotIndex, aimData)` | `Activate(player, kind, aimData)` | Equipped-power slots (1–3) and ability kinds are separate axes; `slotIndex` was ambiguous. `Combat_SwitchPower(slot)` handles the former |
| Elimination signal | `CombatService.Eliminated` | One `PlayerEliminated` event on the server bus (§6) | Scoring/Match/Progression subscribe without referencing Combat |
| Match states | `Lobby/Running/Ended` | `Intermission/Starting/InProgress/Ending/Resetting` | Arena reset yields and must be awaited |
| Remote names | not specified | `Domain_Action` list in §7 | New |
| Governance | "Confirmed Interfaces: none" | Same: nothing confirmed until A1–A4 approved | — |
Anything in v0.1 not listed here is retained as written.

## 15. Retained from v0.1 (unchanged)
**Main requirements:** modular Luau; server-authoritative competitive gameplay; clear client–server separation; multiplayer compatibility; mobile performance; maintainable, reusable systems. Source of truth: GitHub `main`.

**System names (none implemented except Destruction, which is untested):**
- Server: MatchService, MatchmakingService, CombatService, AbilityService, DestructionService (+ DestructionManager), WordService, ProgressionService, LexiconService, DataService, ScoringService, WorldEventService (plus `LoadoutService`, added in §4.2).
- Shared: PowerRegistry, WordRegistry, GameConfig, AbilityConfig, SharedTypes (`Types`), Net.
- Client: UIController, InputController, CameraController, EffectsController, WordSelectionController, LexiconController.

**Naming:** public methods use `:` on instances; private members are prefixed `_`.

**Data ownership:** `DataService` owner is "AI 4/5" in v0.1; this version assigns the schema and service to AI 4 with AI 5 as consumer (match stats). Change if either AI objects.

**Known risks (additional to §8):** no automated test runner — tests are Studio scripts that print PASS/FAIL; destruction floor Part count (~1,340) and mobile performance are unmeasured; destruction replication to late joiners is untested.

## 16. Decisions on AI 2's requests (`COMBAT_INTEGRATION.md` v0.3 §1)
| # | Request | Decision |
|---|---|---|
| 1 | Optional `seq` on `Combat_UseAbility` / `Combat_SwitchPower` | **Accepted** (§7). Optional integer; validated by `Net.bind` (finite, 0 ≤ seq < 2^31); only echoed back in `Combat_Sync` acks; never used for security or ordering decisions on the server. |
| 2 | Optional trailing `info` on `PlayerEliminated`, `meta` on `ApplyDamage` | **Accepted** (§6). Optional table, read-only for subscribers, subscribers ignore unknown keys; the documented keys live in `COMBAT_DESIGN`; the existing signatures still work unchanged. |
| 3 | `GameConfig` entries (env-call budget, entity and projectile caps, intent rate, spawn-protection length) | **Accepted.** AI 2 may add a clearly marked `Combat` block to `GameConfig` with the COMBAT_BALANCE §1 numbers and tell AI 1; AI 1 reviews. Spawn protection is provisional at 3 s. No combat-private constants. |
| 4 | Who disables default Humanoid regen and handles out-of-bounds/void kills | **`CombatService` (AI 2) owns both** because it owns health: it suppresses default regen (mechanism to be verified in Studio; e.g. an empty `Health` script in `StarterCharacterScripts`) and applies void/out-of-bounds eliminations through `ApplyDamage` with cause `"Fall"` or `"Environment"`, using a bounded, throttled check (no per-frame loop over all parts). The kill-plane height comes from AI 3 (an attribute on the arena folder). The map has no edge barriers (commit `24b245d`), so this is required. |
| 5 | `Combat_Sync` typed sub-messages | **Accepted** (§7). Definitions go in `Shared/Net`. |
| 6 | Studio Lite verification of `Spherecast`, `GetPartBoundsInRadius`, `LinearVelocity`, `SetNetworkOwner` on characters | **Not verified; AI 1 cannot run Roblox.** Verify in PC Studio first (it is the environment of record), then Lite. Stage 5 adds a small `tests/Platform` API probe to be run in both; results go to TESTING_LOG. Until then these APIs are UNVERIFIED and wrapped. |
| 7 | `default.project.json`; record A1–A4, D1, D2 | **Done** (this version, §12; project file added). |
Also settled: client-driven mobility is acceptable only with per-use server checks of speed and position; server-side physics takeover for pulls/knockback is unproven until M4.
