# WORDVERSE — GAME DESIGN DOCUMENT

## 1. Game Overview

WORDVERSE is a multiplayer word-based arena fighting game on Roblox.

Players discover words and transform them into supernatural powers. Each word represents a power with unique abilities, strengths, weaknesses, and potential combinations.

Players fight in destructible arenas, experiment with different powers, and permanently expand their personal collection of discovered words.

The central gameplay loop is:

Discover words → Equip powers → Fight → Earn mastery → Experiment → Discover more.

## 2. Core Gameplay Decisions

- Players can equip multiple powers.
- Players can switch between equipped powers during combat.
- Word selection occurs every 60–90 seconds.
- The initial target selection interval is 75 seconds.
- Players can discover any recognized word during selection.
- Discovered words are permanently recorded.
- Each power has its own mastery progression.
- Players respawn during matches.
- Match victories combine eliminations and survival.
- Power rarity is based on challenges and experimentation, not simply strength.

## 3. Match Structure

The game will have a social hub and separate match instances.

The hub contains:
- Matchmaking
- Player collection
- Training areas
- Power information
- Future shops and social features

Each match takes place in a fresh arena instance.

Initial prototype:
- Free-for-all
- Approximately 8–12 players, subject to performance testing
- Approximately 8-minute matches
- Respawning enabled
- Score-based victory

These numbers are initial targets, not permanent requirements.

## 4. Word Selection

Players can enter any recognized word during a selection period.

The game uses a curated word registry rather than relying on a live AI model to interpret every selection.

The word system must:
- Normalize capitalization and whitespace.
- Recognize supported words and aliases.
- Connect synonyms to their intended power.
- Reject unsupported words clearly.
- Suggest similar recognized words.
- Record newly discovered powers permanently.

Examples:
- Inferno → Hellfire
- Blaze → Hellfire
- Frost → Ice Age
- Glacier → Ice Age
- Black Hole → Singularity
- Gravity Well → Singularity

Discovery, recognition, and mastery are separate concepts.

A player may select a recognized power they have never used before. Discovery is recorded when the game awards it according to the implemented rules.

## 5. Equipped Powers

Players can equip three powers initially.

They can switch between equipped powers during combat.

Switching must not:
- Reset ability cooldowns.
- Cancel attacks to create exploits.
- Allow unintended invulnerability.
- Bypass ability restrictions.

The number of slots may be adjusted after testing.

## 6. Power Design

Each power should have a distinct identity.

A typical power kit contains:
- Primary ability
- Secondary ability
- Mobility ability
- Ultimate ability

Initial powers to prototype:

### Hellfire
Role: Offense and area denial.

Strengths:
- High damage potential.
- Strong area control.
- Effective against groups.

Weaknesses:
- Predictable attacks.
- Limited defensive options.

### Ice Age
Role: Crowd control.

Strengths:
- Slows and freezes opponents.
- Controls important areas.
- Creates defensive opportunities.

Weaknesses:
- Lower direct damage.
- Less effective against opponents who avoid its attacks.

### Singularity
Role: Positioning and gravitational control.

Strengths:
- Pulls and displaces opponents.
- Controls positioning.
- Creates opportunities for combinations.

Weaknesses:
- Requires good timing.
- Limited direct damage compared with dedicated offensive powers.

These are starting designs. Their exact abilities and values must be established through prototyping and testing.

## 7. Power Balance

No power should be objectively superior in every situation.

Every power needs a reason to be selected.

Balance should consider:
- Damage
- Range
- Cooldowns
- Mobility
- Defensive potential
- Crowd control
- Counterplay
- Ease of use
- Skill ceiling

Power rarity must not determine competitive strength.

A Common power must remain capable of competing with a Mythical power.

Extremely powerful concepts must have meaningful limitations and counterplay.

Track:
- Pick rates
- Win rates
- Elimination rates
- Ability usage
- Beginner performance
- Experienced-player performance

Do not nerf a power solely because it is popular.

## 8. Voxel Destruction

Destruction is a major gameplay feature.

The arena should use genuine voxel or chunk-based destruction rather than simply hiding or deleting entire structures.

Destruction should support:
- Breaking walls
- Destroying floors and terrain
- Breaking pillars
- Structural collapse
- Material-specific durability
- Environmental interaction

Materials should behave differently.

Examples:
- Wood: relatively easy to destroy.
- Stone: more durable.
- Metal: highly durable.
- Crystal: breaks into distinctive fragments.
- Magical materials: special behavior.

Structural support should matter. Destroying a pillar's support should be capable of causing the connected structure to collapse.

Performance requirements:
- Limit active debris.
- Avoid excessive physics objects.
- Use chunking and object pooling where appropriate.
- Keep destruction server-authoritative.
- Protect spawn areas and arena boundaries.
- Reset the arena between matches.
- Optimize for multiplayer and mobile devices.

Voxel destruction is a major technical risk and must be prototyped early.

## 9. Death and Respawning

Players respawn during matches.

Initial proposed behavior:
- Approximately 5-second respawn delay.
- Temporary spawn protection.
- Protection ends when the player attacks.
- Spawn locations should reduce spawn camping.
- Players retain their equipped powers and progression.
- Ability cooldowns continue normally.

These values require testing.

## 10. Match Scoring

Victory combines eliminations and survival.

The scoring system should reward:
- Eliminations
- Meaningful assists
- Active survival
- Environmental eliminations
- Match challenges

Prevent:
- Hiding for the entire match.
- Repeatedly farming the same player.
- Exploiting environmental kills.
- Unfair score manipulation.

The server must validate scoring.

## 11. Progression

The permanent collection is called The Lexicon.

It records:
- Discovered words
- Power categories
- Rarity
- Mastery level
- Ability information
- Related words
- Discovery information
- Player statistics

Each power has individual mastery progression.

Mastery should reward meaningful use, including:
- Successful hits
- Effective defense
- Evasion
- Ability usage
- Challenges
- Match participation

Avoid rewarding ability spam.

Mastery rewards should primarily be cosmetic and expressive rather than direct competitive advantages.

## 12. Rarity

Rarity represents discovery difficulty, uniqueness, and experimentation.

It must not simply represent power.

Potential rarity categories:
- Common
- Uncommon
- Rare
- Mythical

A difficult-to-discover power can be mechanically specialized without being stronger than common powers.

## 13. World Events

Possible arena events:
- Meteor Shower
- Gravity Shift
- Eclipse
- Absolute Zero

Events should create opportunities rather than randomly killing players.

Players must receive clear warnings and have opportunities to respond.

## 14. Monetization

Monetization should avoid pay-to-win mechanics.

Potential purchases:
- Power skins
- Visual effects
- Auras
- Elimination effects
- Emotes
- Titles
- Cosmetic customization
- Optional battle pass
- Private servers

Competitive advantages should not be sold.

## 15. Development Roadmap

### Phase 1 — Playable Prototype
- Basic arena
- Player movement
- Health and damage
- Three initial powers
- Ability cooldowns
- Power switching
- Basic voxel destruction
- Respawning
- FFA scoring

### Phase 2 — Word System
- Word recognition
- Word aliases
- Selection interface
- Discovery tracking
- The Lexicon

### Phase 3 — Progression and Match Systems
- Mastery
- Data persistence
- Matchmaking
- Match timers
- Results
- Mobile interface improvements

### Phase 4 — Expansion
- Additional powers
- More arenas
- Power combinations
- World events
- Challenges
- Cosmetics
- Additional game modes

## 16. Development Philosophy

Prioritize a fun and stable combat experience before expanding the game's content.

Do not build dozens of powers before the first three are enjoyable.

Do not build an elaborate progression system before the core gameplay works.

Prototype risky systems early, especially voxel destruction and multiplayer synchronization.

All mechanics must be tested in the actual Roblox environment.

