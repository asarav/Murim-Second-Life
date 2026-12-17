# Murim: Second Life

## Game Design & AI Development Guide

**Document status:** Foundational design specification\
**Version:** 1.0\
**Implementation:** Architecture, milestone order, and current progress live in [`TECHNICAL_DESIGN.md`](TECHNICAL_DESIGN.md) and [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md). The detailed systems model for cultivation methods, skills, styles, meridians, inventory, learning, fusion, and regression retention is in [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md). This file stays the design source of truth; do not treat the linked documents as permission to change mechanics described here.\
**Genre:** Top-down 2D pixel-art open-world JRPG, presented through a tilted 3D stage\
**Setting:** Chinese Jianghu (Murim-inspired) martial world; old China, hanfu and grey-tile roofs\
**Primary engine:** Godot 4\
**Primary language:** GDScript\
**Development approach:** Indie-scale, data-driven, incrementally
playable

------------------------------------------------------------------------

# 1. Instructions to the AI Development Agent

This document is the project's source of truth for its intended identity
and design. Read it before making architectural or gameplay decisions.

Your role is to help build a complete, playable Murim JRPG---not a
generic fantasy RPG with martial-arts terminology pasted over it.

## 1.1 Working rules

1.  **Preserve the design identity.** The game is a Chinese Jianghu (Murim-inspired)
    martial-world fantasy featuring sects, clans, martial lineages,
    internal energy, techniques, tournaments, rivalries, faction
    politics, hidden masters, regression, and extraordinary martial
    power.
2.  **Build incrementally.** Prefer a small, complete, testable
    implementation over a broad collection of unfinished systems.
3.  **Do not silently redefine the game.** If an implementation decision
    would materially change a core mechanic, explain the trade-off and
    ask before changing the design.
4.  **Keep systems data-driven.** Sects, clans, techniques, items,
    enemies, NPCs, quests, events, professions, and regions should be
    definable as data wherever practical.
5.  **Separate game rules from presentation.** Battle calculations, time
    progression, faction reputation, and regression rules should not be
    embedded in UI or scene scripts.
6.  **Keep regression architecturally central.** Persistent legacy data
    must be separate from the state of an individual life/timeline.
7.  **Avoid unnecessary simulation.** Use authored events and
    lightweight schedules instead of simulating every NPC and economic
    transaction continuously.
8.  **Do not create placeholder complexity.** A system should have a
    clear player-facing purpose before it receives elaborate
    architecture.
9.  **Use readable GDScript.** Prefer explicit names and understandable
    control flow over clever abstractions.
10. **Test stateful systems.** Regression, save/load, time progression,
    quest conditions, inventory, and combat need repeatable tests.
11. **Document decisions.** Keep `README.md`, `GAME_DESIGN.md`, and a
    concise `TECHNICAL_DESIGN.md` current. Record significant deviations
    and architectural decisions.
12. **Never claim a feature is complete merely because its interface
    exists.** A feature is complete only when its core behavior works
    in-game and its important state survives save/load where applicable.

## 1.2 Implementation workflow

For each feature:

1.  Inspect the existing project and identify relevant systems.
2.  Summarize the intended behavior and dependencies.
3.  Propose the smallest implementation that satisfies the design.
4.  Implement it without unnecessarily rewriting unrelated systems.
5.  Add or update tests.
6.  Run the available project checks and report their actual results.
7.  Update technical documentation when architecture or data formats
    change.

When requirements are ambiguous, choose the simplest implementation
consistent with this document. Ask only when the ambiguity materially
affects player experience, persistence, architecture, or scope.

## 1.3 Scope discipline

This is an indie RPG. The design describes the intended breadth of the
world and its systems, not a requirement to implement everything
immediately.

Use three implementation labels:

-   **MVP:** Required for the first complete playable vertical slice.
-   **Release:** Expected in the initial commercial/complete indie
    release.
-   **Expansion:** Designed for future additions; do not build
    prematurely.

The initial vertical slice must prove the core loop: exploration,
martial progression, turn-based combat, meaningful time passage, and
regression into a changed timeline.

------------------------------------------------------------------------

# 2. High Concept

A top-down, pixel-art, open-world JRPG set in a sprawling Chinese Jianghu
world.

The player creates a martial artist from a humble or privileged
background, lives through a disastrous future, and regresses to an
earlier point in their life with memories intact. Their body and current
resources return to an earlier state, but their knowledge of people,
techniques, secrets, and historical events gives them an extraordinary
advantage.

The player can become a legendary martial artist through many routes:
joining a famous sect, inheriting a clan's secret arts, studying under
wandering masters, mastering poison or medicine, becoming a wealthy
merchant, forging weapons, founding an organization, or combining
several disciplines.

The world is not divided into simple good and evil factions. Orthodox
sects can be corrupt; unorthodox fighters can be honorable; the Demonic
faction can contain competing philosophies and decent people; powerful
families can protect their own while exploiting others.

The game should feel like a playable celebration of the Murim manhwa
tradition: sect rivalries, family politics, hidden manuals, forbidden
techniques, tournaments, demonic cults, martial geniuses, revenge,
regression, secret identities, ancient inheritances, wars, and the
journey from an insignificant fighter to a figure who can reshape the
martial world.

## 2.1 Player fantasy

The player should be able to:

-   Begin as a poor orphan, a minor disciple, a merchant's child, or a
    member of a powerful family.
-   Be underestimated, bullied, exploited, or overlooked---or begin with
    status and expectations.
-   Discover manuals, inheritances, hidden caves, secret masters, and
    lost techniques.
-   Join famous sects and families, climb their hierarchies, or reject
    them.
-   Learn fist, sword, saber, spear, throwing weapons, poison, movement,
    internal-energy, defensive, and support arts.
-   Become a doctor, alchemist, blacksmith, trader, or wealthy patron
    alongside martial development.
-   Earn money through work, trade, crafting, rewards, and investment in
    a deliberately shallow economy.
-   Build relationships, rivalries, debts, obligations, and sworn
    brotherhoods.
-   Become rich, influential, feared, respected, or infamous.
-   Defeat increasingly powerful opponents and eventually perform
    spectacular feats of martial power.
-   Die or deliberately regress, carrying knowledge into a new life and
    changing history.

The player is not locked into one class, weapon, faction, or profession.

------------------------------------------------------------------------

# 3. Genre and Presentation

## 3.1 Visual style

-   Classic top-down 2D JRPG layout: a 2D pixel-art rules layer on a grid, drawn by a tilted 3D stage at 40° (36° in the inn). **Not isometric**.
-   Pixel-art characters, environments, objects, and effects.
-   Tile-based or grid-aligned movement with smooth presentation.
-   Towns, sect compounds, roads, forests, mountains, caves, cities,
    inns, markets, and hidden locations.
-   A readable SNES-era foundation with modern lighting, particles,
    animation, and combat effects.
-   Distinct visual identities for regions, sects, martial styles, and
    character ranks.

References for presentation include classic *Chrono Trigger*, *Final
Fantasy*, and *Pokémon* exploration, with the dramatic combat
presentation and visual effects of modern pixel-art RPGs. These are
aesthetic references, not instructions to copy protected characters,
art, music, or assets.

## 3.2 Combat

Traditional turn-based JRPG combat. This is not tactical grid combat.

-   Up to four active party members.
-   Turn order influenced by speed, techniques, status effects, and
    other combat conditions.
-   Commands such as attack, martial art, defend, item, and special
    action.
-   Qi (the internal-energy resource) is spent on advanced techniques.
    A technique cost can be Qi, health, or both; origin-qi skills cost
    both, and demonic methods may trade health or risk.
-   Basic attacks use the character's one active style (external art).
-   Techniques can apply authored status effects, and a skilled fighter
    can glean an enemy technique once per encounter.
-   Enemy groups have roles and distinct abilities.
-   Bosses use signature techniques, phases, and special rules.
-   Techniques should be visually distinct and increasingly spectacular
    as power rises.

Early enemies should become trivial as the protagonist grows. Do not
scale every enemy to the player's current strength.

## 3.3 Party structure

Hybrid party model:

-   The protagonist can explore alone or with companions.
-   Companions can accompany the player in the field.
-   Battles use a party of up to four active members.
-   Companions have individual techniques, equipment, progression,
    relationships, quests, and possible futures.
-   Companions may leave, disagree, become rivals, or become enemies
    when story and player choices justify it.

For the initial release, target approximately 6--8 meaningful
recruitable companions rather than a huge roster of shallow characters.

------------------------------------------------------------------------

# 4. Main Story: The Second Life

The main plot should be sufficiently authored to provide a coherent
beginning, escalating middle, climax, and ending. It must still
accommodate different player origins, affiliations, and approaches.

The story uses familiar Murim tropes intentionally. It should feel like
a broad, satisfying Murim saga rather than an attempt to be a completely
novel deconstruction of the genre.

## 4.1 Core premise

The protagonist's first life ends in the collapse of the martial world.

A chain of events---sect rivalries, political manipulation, the
ambitions of powerful families, the rise of a terrifying martial figure,
and a conflict that grows beyond anyone's control---culminates in a
catastrophe commonly remembered as the **Great Murim Calamity**.

The protagonist dies during the collapse. They awaken years earlier in
their younger body, at a point when the major factions still stand and
the catastrophe has not yet occurred.

They retain memories of their previous life:

-   The identities and ambitions of important people.
-   The rise and fall of sect leaders.
-   Hidden manuals and treasures.
-   Secret locations and inheritances.
-   Betrayals, wars, tournaments, and political turning points.
-   Techniques they once learned or witnessed.
-   The eventual catastrophe.

They do not retain their former physical strength. Their body,
internal-energy capacity, equipment, money, relationships, and social
standing are determined by their new starting circumstances.

Their advantage is knowledge. Their challenge is turning knowledge into
power before history catches up.

## 4.2 The central mystery

The protagonist gradually discovers that the Great Murim Calamity was
not simply the result of one villain's ambition.

Several powerful people and organizations were manipulating events. Some
were trying to prevent the catastrophe, some were exploiting it, and
some believed it was necessary.

More troublingly, the protagonist is not necessarily the only person
with memories or fragments of memories from another timeline.

The central mystery should remain rooted in Murim: forbidden martial
arts, secret histories, hidden organizations, old grudges, manipulated
succession, and the consequences of extraordinary techniques. Do not
turn the story into a generic celestial-immortal or multiverse plot.

## 4.3 Main story acts

### Prologue --- The Last Days of Murim

The player begins in the first timeline. The opening is relatively
concise and introduces the martial world through a sequence of playable
scenes.

The player sees: - The protagonist's original circumstances. - The state
of the major factions. - A major conflict or tournament that reveals the
world's power hierarchy. - The rise of a dangerous force. - The collapse
of alliances and the Great Murim Calamity.

The protagonist dies and regresses.

The prologue should establish emotional stakes and key faces without
requiring the player to complete a full-length first campaign.

### Act I --- A Second Beginning

The protagonist awakens in their younger body, years before the
catastrophe.

They must establish their new life and decide how to use their
foreknowledge.

Key content: - Character origin and starting circumstances. -
Reintroduction to family, village, sect, or local community. - First
opportunities to train and earn money. - Early encounters with people
whose future the protagonist remembers. - A first hidden opportunity
that can be exploited because of previous-life knowledge. - A local
tournament, conflict, or sect examination.

The player learns that the future is not fixed. Even small changes can
alter events.

### Act II --- Entering the Jianghu

The protagonist moves beyond their starting region and encounters the
larger martial world.

Key content: - Famous sects and powerful families. - Orthodox and
unorthodox politics. - Martial tournaments and public challenges. -
Recruitment, discipleship, and faction advancement. - Hidden masters and
lost manuals. - Companion recruitment and personal stories. - Merchant
routes, crafting, medicine, and alchemy. - Rivalries with talented peers
who may become allies or enemies.

The protagonist begins to attract attention.

### Act III --- The Fracturing Alliance

The major factions become increasingly divided. The protagonist
discovers that several events from their memories are unfolding
differently.

Key content: - Internal sect struggles. - Succession disputes within
major families. - Assassinations and intelligence operations. -
Conflicts between orthodox, unorthodox, and Demonic organizations. - A
major tournament or gathering that changes the political balance. -
Evidence that someone else may know about previous timelines. - The
protagonist's growing influence.

The player's faction and relationships should meaningfully change how
this act unfolds.

### Act IV --- The Great Murim War

The conflicts that once led to the Great Murim Calamity approach open
war.

The protagonist's choices determine which factions cooperate, which
collapse, and which become enemies.

Key content: - Regional conflicts and major battles. - Defense or
destruction of important sects. - Family alliances and betrayals. -
Companion loyalty and personal resolutions. - The emergence of the
principal antagonist. - The consequences of the player's wealth,
influence, reputation, and martial strength.

The player should be powerful by this point, but the greatest threats
should still demand preparation, allies, and mastery.

### Act V --- The Truth Behind the Calamity

The protagonist learns the truth behind the original catastrophe.

The antagonist is not merely powerful. They have a coherent motive
connected to the martial world's history, its institutions, and the use
of forbidden martial knowledge.

The protagonist discovers why the previous timeline ended as it did and
why some people appear to remember events that have not yet happened.

The final conflict should be resolved through martial ability,
relationships, faction choices, and decisions accumulated across the
game.

### Epilogue --- The Murim That Remains

The world reflects the player's actions.

Possible outcomes: - The orthodox order is preserved or reformed. - The
unorthodox factions gain legitimacy or dominate the martial world. - The
Demonic faction is defeated, transformed, or becomes part of a new
order. - A new organization founded by the protagonist becomes a major
power. - The protagonist becomes an independent legend. - The martial
world enters a fragile peace. - The protagonist becomes the strongest
figure in a world still full of unresolved conflict.

The ending should recognize the protagonist's martial realm, faction
status, important relationships, companions, economic influence, and
major decisions.

## 4.4 Principal antagonist

The principal antagonist is provisionally known as **The Black Heaven
Sovereign**. This is a working title, not a fixed final name.

In the first timeline, the antagonist becomes a near-unmatched martial
figure and is widely blamed for the Great Murim Calamity.

The truth is more complicated: - They were shaped by the martial world's
institutional cruelty and factional hypocrisy. - They believe the
existing order is irredeemably corrupt. - They have pursued forbidden
martial knowledge to impose a new order. - They have manipulated
conflicts between sects and families. - Their methods have caused
genuine suffering, even if some of their criticisms are justified.

The protagonist may discover that the antagonist's origins, allies, and
plans differ from their memories in the new timeline.

The antagonist should be a recurring presence rather than appearing only
at the end. Their identity, history, and threat should be revealed
gradually.

## 4.5 Main story design constraints

-   Do not require the player to join the Orthodox Alliance.
-   Do not make the protagonist's faction choice cosmetic.
-   Do not force a single weapon or martial discipline.
-   Allow the player to approach major conflicts through combat,
    diplomacy, information, wealth, or alliances where practical.
-   Keep the central plot understandable even when optional content is
    extensive.
-   Make previous-life knowledge useful, but allow the player to change
    history enough that knowledge becomes unreliable.
-   Do not require repeated regression to finish the main story. The
    main narrative regression is mandatory; further regression is an
    optional system once unlocked.

------------------------------------------------------------------------

# 5. The Martial World: Sects, Families, and Organizations

The world should feature recognizable Murim institutions. Names below
are familiar genre institutions and archetypes. Their specific leaders,
histories, doctrines, techniques, relationships, and storylines should
be original to this game.

Not every organization needs to be fully joinable in the first release.
Famous institutions should nevertheless exist in the world's lore and be
represented through characters, quests, manuals, events, or regional
presence.

## 5.1 Major orthodox sects and families

### Mount Hua Sect (Hwasan)

**Identity:** Swordsmanship, disciplined training, elegant and
aggressive sword forms, proud history.

Gameplay identity: - Sword techniques and combinations. - High technique
mastery. - Strong mobility and counterattacks. - Sword formations and
signature sword arts. - Rivalries and internal debates about tradition
and reform.

### Wudang Sect

**Identity:** Taoist martial tradition, internal cultivation, balance,
defensive redirection, and refined swordsmanship.

Gameplay identity: - Internal-energy control. - Defensive counters and
redirection. - Sustainable combat and energy efficiency. - Sword and
palm techniques. - Calm, precise, reactive fighting styles.

### Shaolin Temple

**Identity:** Buddhist martial tradition, physical discipline, powerful
body cultivation, staff techniques, and defensive mastery.

Gameplay identity: - Fist and palm techniques. - Staff techniques. -
Body-hardening and defensive arts. - High endurance. - Resilience
against status effects and physical damage.

Represent Shaolin respectfully as a fictionalized martial institution.
Avoid reducing it to a caricature.

### Tang Clan (Sichuan Tang)

**Identity:** Poison, concealed weapons, mechanisms, needles, darts, and
secret techniques.

Gameplay identity: - Poison application and resistance. - Throwing
weapons. - Needles, darts, hidden blades, and traps. - Preparation and
debuff-oriented combat. - Specialized crafting and alchemy. - Family
secrets and political intrigue.

The Tang Clan should be a major playable or interactable power, not just
a poison shop.

### Baek Family / Baek Clan

**Identity:** A prestigious martial family with a distinctive inherited
martial tradition. Its exact doctrine should be defined in the game's
lore.

Gameplay identity: - Family-exclusive techniques. - Inherited manuals
and lineage. - Internal family politics. - Strong social standing and
obligations. - Rival branches and succession disputes.

Do not assume a single canonical Baek family's lore from another series.
Establish an original identity and use it consistently.

### Zhuge Family

**Identity:** Strategy, intelligence, planning, formations, mechanisms,
and scholarly martial knowledge.

Gameplay identity: - Tactical support techniques within turn-based
combat. - Traps and battlefield preparation. - Intelligence gathering. -
Formation-based buffs and debuffs. - Engineering, mechanisms, and
strategic quest solutions.

Their identity should complement the classic JRPG battle system without
turning combat into grid tactics.

### Namgung Family

**Identity:** A prestigious sword-oriented martial family, associated
with authority, pride, discipline, and powerful inherited arts.

Gameplay identity: - Strong sword and internal-energy techniques. -
High-impact attacks. - Family reputation and political influence. -
Succession and marriage alliances. - Rivalry with other prestigious
families.

### Other orthodox institutions

The world may also include: - Emei. - Kunlun. - Kongtong. - Beggars'
Sect. - Other regional sects and independent temples.

Use them when they add a distinct martial identity, questline, regional
role, or relationship. Do not add organizations merely to increase the
faction count.

## 5.2 Major ideological factions

### Orthodox Alliance

A coalition of established sects and families. It claims to preserve
order and uphold martial tradition.

Internal conflicts: - Traditionalists versus reformers. - Sect
rivalries. - Political maneuvering. - Disputes over leadership and
authority. - Hypocrisy, corruption, and genuine protectors of the
public.

### Unorthodox Alliance

A broad collection of independent sects, unconventional schools,
wandering fighters, mercenary groups, and organizations outside orthodox
authority.

It is not inherently evil. Its members may value freedom, pragmatism,
personal strength, or alternative philosophies.

### Demonic Cult

A powerful, feared organization with a distinctive hierarchy, history,
and martial tradition.

It should contain: - Ambitious leaders. - Loyal followers. - Competing
internal factions. - Reformists and hardliners. - Secret techniques and
dangerous inheritances. - People who joined for different reasons.

Avoid treating every member as a villain. Its methods and ideology
should create real conflict, but individual characters should have
depth.

### Hidden organizations

Examples: - Assassination networks. - Intelligence and information
brokers. - Secret societies. - Underground fighting organizations. -
Black-market trading groups. - Hidden martial lineages.

These organizations can provide alternative routes into the story and
enable stealth, information, and economic play.

## 5.3 Faction freedom

The player should be able to: - Join eligible factions. - Complete
examinations and prove worth. - Advance through ranks. - Learn
faction-exclusive techniques. - Build relationships with leaders and
disciples. - Take on faction missions. - Influence internal politics. -
Leave or defect. - Become an enemy or wanted figure. - Maintain a secret
identity or hidden affiliation where supported. - Remain independent.

For the initial release, prioritize a few complete faction paths over
superficial access to every organization.

------------------------------------------------------------------------

# 6. Martial Disciplines and Techniques

The game must support multiple martial disciplines. Do not implement
them as mutually exclusive classes.

A character can learn techniques from different disciplines, subject to
prerequisites, compatibility, resources, and narrative circumstances.

## 6.1 Core martial disciplines

### Fist and palm arts

Examples: - Iron Fist. - Tiger Fist. - Dragon Palm. - Vajra Palm. -
Crushing Mountain Fist.

Gameplay: - High physical damage. - Stagger and disruption. -
Close-range counters. - Body-conditioning synergies. - Heavy
internal-energy attacks.

### Sword arts

Examples: - Mount Hua sword forms. - Wudang sword forms. - Namgung
family sword arts. - Quick-draw techniques. - Sword aura and ranged
sword energy.

Gameplay: - Versatile attacks. - Multi-hit combinations. - Counters and
precision. - High mastery ceiling. - Late-game sword aura and large-area
attacks.

### Saber arts

Gameplay: - Heavy damage. - Strong single-target attacks. - Armor
breaking. - Bleeding and stagger. - Aggressive, momentum-based fighting.

### Spear and polearm arts

Gameplay: - Reach-themed presentation even in conventional turn-based
combat. - Powerful thrusts and sweeping attacks. - Piercing and armor
penetration. - Defensive formations. - Strong anti-large-enemy
techniques.

### Throwing weapons and concealed weapons

Gameplay: - Darts, needles, knives, coins, and specialized
projectiles. - Debuffs and interrupts. - Critical hits and precision. -
Consumable or recoverable ammunition depending on weapon. - Synergies
with poison and traps.

### Poison arts

Gameplay: - Damage over time. - Weakening attributes. - Paralysis or
action disruption. - Poison resistance and antidotes. - Prepared
compounds and special ammunition.

Poison should have counters and tactical trade-offs. Avoid making it
either useless against bosses or an automatic solution to every
encounter.

### Mobility and lightness arts

Examples: - Nine Shadows Step. - Cloud-Soaring Movement. - Shadow
Crossing. - Wall-running and aerial movement as visual expressions.

Gameplay: - Evasion and initiative. - Extra movement or escape
opportunities in exploration. - Traversal shortcuts. - Ambushes and
disengagement. - Turn-order manipulation.

These techniques should also affect world exploration where appropriate.

### Internal-energy cultivation

Qi is the internal-energy resource. A character can learn cultivation
methods from teachers, manuals, and elixirs; methods are not permanent
classes. Known methods are knowledge, one active method shapes current
training and compatible skills, and changing it later costs time or
materials. The three initial families are `normal`, `demonic`, and
`origin_qi`.

Gameplay: - Increase Qi capacity and control. - Improve technique
efficiency. - Reinforce physical attributes. - Unlock advanced
techniques. - Support breakthroughs and resistance to internal
disruption. - Open meridians that raise Qi capacity and gate realm
breakthroughs.

Cultivation should involve choices and prerequisites, not merely holding
a button to accumulate experience. Detailed method, meridian, training,
and status rules are in [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md).

### Defensive and body arts

Gameplay: - Damage reduction. - Status resistance. - Counters. -
Temporary barriers or reinforcement. - High-end body cultivation.

### Formations and coordinated techniques

Gameplay: - Party-wide buffs. - Coordinated attacks. - Defensive
stances. - Techniques requiring compatible companions. - Faction- or
sect-specific formations.

## 6.2 Martial technique data

Each technique should define, where relevant:

-   Unique ID, name, description, and schema version.
-   Method tags, discipline, weapon requirements, source or lineage, and
    prerequisites.
-   Qi cost and health cost; either can be zero, and origin-qi skills
    can use both.
-   Accuracy and speed modifiers.
-   Damage or effect model, target rules, and status effects.
-   Mastery thresholds and mastery scaling.
-   Fusion tags and fusion role for authored recipes.
-   Learn sources (teacher, book, event, glean) and whether the technique
    can be gleaned.
-   Upgrade effects, animation and audio references, and compatibility or
    synergy tags.
-   Whether comprehension can survive regression.
-   Whether execution requires a minimum realm or attribute.

A character's **comprehension**, **mastery**, and **ability to execute** a technique are distinct concepts. The concrete record fields, Qi/health cost rules, learning and fusion rules, and phased rollout are specified in [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md).

------------------------------------------------------------------------

# 7. Professions, Wealth, and the Civilian Economy

Martial strength is not the only path to influence. The player should be
able to rise from poverty to wealth, acquire rare resources, support a
sect, fund companions, and use money to open opportunities.

The economy should remain deliberately shallow and manageable. It is not
a business simulator.

## 7.1 Currency and economic progression

Use a simple currency model, such as copper, silver, and gold, or a
single base currency with readable denominations.

The player can earn money through: - Quest rewards. - Bounties and
commissions. - Selling loot and materials. - Gathering resources. -
Crafting and selling goods. - Trading between a small number of
locations. - Profession requests. - Tournament prizes. - Faction
stipends or assignments. - Discovering valuable treasures.

Money can be spent on: - Food, lodging, and travel. - Medicine and
consumables. - Manuals and training. - Equipment and crafting
materials. - Bribes, information, and services. - Rare goods. - Property
or a modest base if supported. - Sect contributions and organization
expenses.

The economy should make poverty meaningful early and wealth satisfying
later, without requiring constant bookkeeping.

## 7.2 Merchantry and trading

A shallow trading system is explicitly desired.

Initial design: - A small set of goods with regional price
differences. - A few merchants and trading hubs. - Prices affected by
simple supply, demand, events, or reputation modifiers. - Buy low and
sell high. - Limited quests involving delivery, rare goods, or market
shortages. - Optional access to better prices through merchant
relationships.

Do not initially implement: - A simulated global economy. - Thousands of
commodities. - Complex logistics. - Autonomous trade caravans with
detailed inventories. - Real-time market fluctuations.

Trading should be a viable supplementary source of wealth and a way to
use world knowledge from previous lives.

## 7.3 Alchemy

Alchemy creates pills, powders, antidotes, medicines, and cultivation
aids.

Possible products: - Healing pills. - Internal-energy recovery pills. -
Poison antidotes. - Resistance medicines. - Breakthrough aids. - Rare
temporary combat enhancers.

Gameplay: - Gather or purchase ingredients. - Discover recipes. -
Improve crafting quality through skill and tools. - Use rare ingredients
for stronger results. - Learn recipes from manuals, teachers, and
experimentation.

Do not make pills a substitute for martial progression. Powerful
medicines should have costs, limits, or prerequisites.

## 7.4 Medicine

Medicine is distinct from alchemy.

Possible activities: - Diagnose NPC illnesses and injuries. - Treat
wounds and poison. - Craft or administer remedies. - Identify unusual
constitutions or internal injuries. - Complete requests for villages,
sects, and companions. - Discover information through medical
examination.

Medicine can unlock quests and relationships as well as provide
consumables.

## 7.5 Blacksmithing and forging

The player can: - Gather or buy materials. - Forge weapons and armor. -
Repair equipment. - Improve quality. - Create specialized weapons. -
Discover rare forging recipes. - Commission work from master smiths.

Weapon families should include swords, sabers, spears, staffs, concealed
weapons, and specialized equipment.

Keep the initial crafting loop simple: materials + recipe + skill
level + result quality.

## 7.6 Other professions

Potential supporting professions: - Gathering and herbalism. -
Cooking. - Appraisal. - Inscription or mechanism work. - Body
conditioning and training instruction.

These should be optional systems. Do not require the player to master
every profession to complete the main story.

## 7.7 Wealth and status

The player should be able to move through recognizable economic stages:

1.  **Destitute:** Limited food, equipment, and training access.
2.  **Surviving:** Can afford basic lodging, supplies, and repairs.
3.  **Comfortable:** Can buy ordinary manuals, medicine, and equipment.
4.  **Wealthy:** Can purchase rare goods, fund projects, and support
    companions.
5.  **Powerful patron:** Can finance expeditions, influence
    organizations, and acquire exceptional resources.

Wealth should unlock convenience, information, influence, and
options---not automatically make the player a better martial artist.

------------------------------------------------------------------------

# 8. Character Progression and Martial Realms

There should be no conventional experience-level treadmill as the
primary progression system.

## 8.1 Attributes

Suggested attributes: - Strength. - Agility. - Constitution. - Internal
Energy (Qi capacity and control). - Comprehension. - Martial Insight. -
Mental Fortitude.

The Internal Energy attribute is the character's Qi capacity and
control; the detailed Qi and technique rules live in
[`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md).

Keep the number of core attributes manageable. Derived statistics should
be calculated rather than independently leveled wherever possible.

## 8.2 Martial realms

Provisional hierarchy:

1.  Third-rate.
2.  Second-rate.
3.  First-rate.
4.  Peak.
5.  Transcendent.
6.  Supreme.
7.  Absolute.

These are the game's own progression labels. Individual sects and
regions may use additional terminology, but the underlying game system
should remain consistent.

A breakthrough may require: - Minimum attributes. - Qi capacity and
control. - Opened meridians. - Technique mastery. - A teacher, manual,
or insight. - A specific trial or event. - Time, materials, or
recovery. Opened meridians and Qi capacity belong to the body and do
not survive regression.

## 8.3 Power fantasy

Power must be visible in both mechanics and presentation.

Early: - Basic strikes. - Small groups of enemies. - Ordinary bandits
and disciples.

Mid-game: - Sword aura. - Energy attacks. - Multiple opponents. - Strong
masters and faction elites.

Late-game: - Battlefield-wide techniques. - Mountain-shaking or
mountain-splitting visual effects. - Extraordinary movement. - Large
enemy groups. - Legendary martial artists.

Endgame: - The protagonist can overwhelm armies of ordinary fighters. -
Only genuinely exceptional masters and special threats remain
challenging. - Early enemies should not be artificially scaled to remain
relevant.

The game should preserve a sense of scale and hierarchy.

------------------------------------------------------------------------

# 9. Time, NPCs, and World Events

Years matter. The world progresses independently of the protagonist.

## 9.1 Calendar

Use a discrete calendar. It may track days, months, and years, but
simulation should be event-driven.

Time advances through: - Travel. - Training. - Rest. - Crafting. -
Certain quests. - Scheduled story events. - Regression.

Not every action needs to consume time. The rules should be clear and
consistent.

## 9.2 NPC records

Important NPCs may track: - Age. - Martial realm. - Faction. -
Relationships. - Ambitions. - Current location. - Scheduled
milestones. - Whether they know or suspect something about the
timeline. - Historical outcomes.

Ordinary NPCs can use simpler records.

## 9.3 Event system

Events should be authored data with: - Trigger date or condition. -
Prerequisites. - Optional player intervention. - Outcomes. - State
changes. - Follow-up events.

Example: - A sect leader dies. - Several disciples compete for
succession. - If the player intervenes, a different leader may emerge. -
The result changes faction relations and future quests.

Avoid continuously simulating every faction member. Resolve meaningful
events at appropriate time boundaries.

------------------------------------------------------------------------

# 10. Regression, Legacy, and Multiple Timelines

Regression is a foundational mechanic and must be reflected in the
architecture from the beginning.

## 10.1 Two forms of regression

**Narrative regression:** The first-life catastrophe returns the
protagonist to the past. This is a scripted main-story event.

**Gameplay regression:** After the mechanic is introduced, the player
may be able to regress deliberately or through certain forms of death
and defeat.

The exact costs, limits, and triggers should be tuned during
playtesting.

## 10.2 State separation

Maintain three categories of state.

### Persistent legacy state

Survives across lives: - Previous-life records. - Memories and
discoveries. - Historical knowledge. - Selected technique
comprehension, and later retained style and method knowledge. -
Permanent unlocks. - Certain legacy rewards. - Timeline history.

### Current timeline state

Belongs to one life: - Current year and date. - NPC circumstances. -
Faction relationships. - Quest states. - World events. - Regional
state. - Current economy and market conditions.

### Current character state

Belongs to the protagonist in the current life: - Body and attributes. -
Current Qi capacity and opened meridians. - Current realm, known styles,
active cultivation method, and execution ability. - Equipment and
inventory. - Money. - Companions and current relationships.

## 10.3 Regression rules

On regression: 1. Record eligible discoveries and accomplishments. 2.
Update persistent legacy. 3. Select the target historical date. 4.
Create a new timeline state. 5. Initialize the world at that date. 6.
Recalculate important NPCs and events. 7. Restore the protagonist in
their younger body and appropriate origin circumstances. 8. Apply
retained knowledge and legacy rewards. 9. Record the new life in the
timeline journal.

Do not simply undo mutations in the current world. A new life is a new
timeline.

## 10.4 Knowledge versus power

The protagonist may retain: - Knowledge of a manual. - Knowledge of
cultivation methods and external styles. - Understanding of a technique.
- Awareness of a hidden master. - Knowledge of future events. - Memories
of a person's motivations.

The protagonist may not automatically retain: - Their old physical
attributes. - Their former Qi capacity, opened meridians, and execution.
- Their former equipment. - Their previous money. - Their old faction
rank or relationships.

A retained technique insight can reduce the effort required to relearn
an art, but the body must still be capable of executing it.

## 10.5 Fate and balance

A resource such as Fate Fragments may regulate deliberate regression or
special legacy preservation.

Do not make ordinary experimentation excessively punishing. Regression
is a core fantasy, not a penalty screen.

------------------------------------------------------------------------

# 11. Exploration and Side Content

Side content should be authored and memorable. Avoid generating large
quantities of generic fetch quests.

## 11.1 Exploration rewards

-   Hidden manuals.
-   Secret caves and chambers.
-   Abandoned sect compounds.
-   Treasure maps.
-   Lost weapons.
-   Rare herbs.
-   Hidden masters.
-   Ancient battlefields.
-   Secret paths unlocked by mobility arts.
-   Locations that only become meaningful with previous-life knowledge.

## 11.2 Quest categories

-   Sect examinations and internal politics.
-   Family succession and rivalries.
-   Companion personal stories.
-   Tournament arcs.
-   Bounties and bandit conflicts.
-   Medical and poison investigations.
-   Merchant requests and trade opportunities.
-   Hidden inheritance quests.
-   Regional crises.
-   Martial trials and optional bosses.

## 11.3 Quest quality standard

A substantial quest should ideally contain at least two of: - A
memorable character. - A meaningful decision. - A unique location. - A
martial or economic reward. - A relationship or faction consequence. - A
timeline-dependent outcome. - A secret or revelation.

Example: A forgotten sword master appears to be an ordinary villager. In
one timeline, the player meets him after he has abandoned martial arts.
In another, previous-life knowledge allows the player to meet him before
a tragedy. Helping him can unlock a unique sword technique and change
the fate of a nearby sect.

------------------------------------------------------------------------

# 12. Companions and Relationships

Target 6--8 meaningful companions for the initial release.

Possible roles: - Sword specialist. - Fist or body-cultivation
specialist. - Spear fighter. - Tang-style poison and concealed-weapon
specialist. - Healer or internal-energy support. - Assassin or mobility
specialist. - Unorthodox fighter. - Strategist or formation specialist.

Companions should have: - Personal motivations. - Unique techniques. -
Progression and equipment. - Relationship states. - Personal
questlines. - Faction affiliations. - Possible timeline-dependent
outcomes.

Some companions may remember fragments of previous lives. This should be
rare and story-significant, not a universal feature.

------------------------------------------------------------------------

# 13. Initial Indie Release Scope

The long-term design is broad, but the first release must be achievable.

## 13.1 Suggested release targets

These are planning targets, not fixed requirements:

-   15--25 hours of main story.
-   Approximately 25--40 hours including optional content.
-   2--3 fully developed regions.
-   6--8 meaningful companions.
-   3--4 deeply implemented faction paths.
-   15--25 authored side quests.
-   10--15 martial arts or major technique families.
-   Several hidden masters and optional bosses.
-   A working regression and legacy system.
-   A compact event-driven world timeline.
-   Basic alchemy, medicine, forging, and trading.

The other famous sects and families can appear through NPCs, manuals,
events, quests, and later expansion content without each requiring a
complete faction simulation.

## 13.2 Explicitly defer

Do not implement these before the core game is proven: - Multiplayer. -
A seamless continent-scale world. - Hundreds of fully simulated NPCs. -
A global autonomous economy. - Complex sect-base construction and
management. - Procedural main-story generation. - Hundreds of martial
arts. - Fully voiced dialogue. - Extensive romance simulation. -
Large-scale tactical combat. - Unlimited regression without balance
constraints.

------------------------------------------------------------------------

# 14. Technical Architecture

Use **Godot 4 and GDScript** unless a concrete project constraint
justifies another choice.

## 14.1 Architectural principles

-   Data-driven content definitions.
-   Reusable gameplay systems.
-   Scenes for presentation and interaction.
-   Explicit ownership of persistent state.
-   Stable IDs for content and save references.
-   Versioned save data.
-   Minimal global mutable state.
-   Automated tests for deterministic rules.
-   No unnecessary abstraction layers.

## 14.2 Suggested project structure

``` text
murim-second-life/
├── project.godot
├── README.md
├── GAME_DESIGN.md
├── TECHNICAL_DESIGN.md
├── CHANGELOG.md
├── assets/
│   ├── sprites/
│   ├── tilesets/
│   ├── portraits/
│   ├── effects/
│   ├── audio/
│   └── fonts/
├── data/
│   ├── characters/
│   ├── sects/
│   ├── factions/
│   ├── martial_arts/
│   ├── techniques/
│   ├── items/
│   ├── enemies/
│   ├── quests/
│   ├── events/
│   ├── professions/
│   └── regions/
├── scenes/
│   ├── world/
│   ├── battle/
│   ├── dialogue/
│   ├── menus/
│   └── ui/
├── scripts/
│   ├── core/
│   ├── character/
│   ├── party/
│   ├── combat/
│   ├── martial_arts/
│   ├── inventory/
│   ├── economy/
│   ├── professions/
│   ├── dialogue/
│   ├── quests/
│   ├── factions/
│   ├── world/
│   ├── timeline/
│   ├── regression/
│   └── save/
└── tests/
```

Adapt this structure to the actual project as it evolves. Do not create
empty folders and systems merely to match a diagram.

## 14.3 Core data models

Define stable data structures for:

-   Character.
-   Party member.
-   Sect and faction.
-   Martial art.
-   Technique.
-   Item and equipment.
-   Enemy.
-   Quest.
-   NPC.
-   World event.
-   Profession recipe.
-   Region.
-   Timeline.
-   Legacy record.

Prefer Godot Resources for strongly structured authored content where
they improve editor workflows. JSON is suitable for save data, external
content, and simple data tables. Choose one representation per purpose
rather than mixing formats arbitrarily.

## 14.4 Save system

The save system must distinguish: - Current character. - Current
timeline. - Persistent legacy. - Game settings and metadata.

Use explicit save versions and migration paths. A save should not
silently break when a new field is added.

The regression system should be testable without loading an entire
rendered world.

------------------------------------------------------------------------

# 15. Development Roadmap

Work in milestones. Each milestone should result in something playable
or verifiably functional.

## Milestone 1 --- Project foundation (MVP)

-   Create the Godot project.
-   Set resolution, input, camera, and pixel-art rendering settings.
-   Establish Git and project documentation.
-   Create a small test map.
-   Implement player movement and collision.
-   Implement basic NPC interaction and scene transitions.

**Exit criterion:** The player can explore a small village and enter a
second area.

## Milestone 2 --- First JRPG battle (MVP)

-   Battle initiation and transition.
-   Party and enemy data.
-   Turn order.
-   Attack, defend, technique, and item commands.
-   Damage and Qi (internal-energy) calculations.
-   Victory and defeat.
-   Basic battle UI.

**Exit criterion:** A complete encounter works from initiation through
rewards.

## Milestone 3 --- Martial progression (MVP)

-   Attributes.
-   Qi (internal-energy) capacity and control.
-   Martial realms.
-   Technique learning and mastery.
-   One breakthrough.
-   Equipment and inventory.
-   Basic rewards and saving.

**Exit criterion:** The player can learn techniques, grow stronger, and
unlock new combat options.

## Milestone 4 --- Dialogue and quests (MVP)

-   Dialogue conditions and branches.
-   Quest states and objectives.
-   Rewards.
-   NPC relationships.
-   Time-sensitive quest conditions.

**Exit criterion:** A short quest has multiple outcomes and persists
correctly in a save.

## Milestone 5 --- Time and regression (MVP)

-   Calendar and time advancement.
-   Event scheduler.
-   Separate timeline and legacy state.
-   Scripted regression.
-   Historical knowledge journal.
-   New timeline initialization.

**Exit criterion:** The player completes one life, regresses, retains
knowledge, and encounters at least one changed event or NPC outcome.

Between Milestone 5 and Milestone 6, implement the cultivation and
inventory foundation: data schemas for methods, styles, meridians, items,
status effects, and fusion recipes; character/save migrations;
meditation/training, meridian opening, Qi growth, inventory UI, and
learning effects; and battle integration for Qi/health costs, active
styles, status effects, and gleaning.
[`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md) owns
this order.

## Milestone 6 --- First vertical slice (MVP)

Content: - One village. - One sect compound. - One wilderness map. - One
dungeon or hidden location. - A small cast of important NPCs. - 3--5
quests. - 3--5 enemy types. - One boss. - 2--3 martial arts. - One
companion. - A first-life story and second-life variation.

**Exit criterion:** The game loop is fun and understandable from
beginning to regression.

## Milestone 7 --- Release systems

-   Multiple companions.
-   Faction advancement.
-   Several martial disciplines.
-   Basic trading.
-   Alchemy and medicine.
-   Blacksmithing.
-   Additional regions.
-   More timeline events.
-   Expanded main story and side quests.

## Milestone 8 --- Content completion and polish

-   Complete main narrative and endings.
-   Balance martial progression.
-   Complete authored quests.
-   Add art, animation, audio, and effects.
-   Improve tutorials and feedback.
-   Test save compatibility and regression edge cases.
-   Playtest and fix defects.

------------------------------------------------------------------------

# 16. First Vertical Slice: Concrete Content Brief

The first vertical slice should demonstrate the game's identity, not
attempt to represent the entire world.

## Region: Qinghe County

A modest county town on the edge of a larger martial region.

Locations: - Town square and market. - Inn. - Blacksmith. - Medicine
shop. - Small martial school or sect compound. - Nearby forest. - Hidden
cave or abandoned training ground.

Characters: - Protagonist. - A local martial instructor. - A merchant. -
A blacksmith. - A physician or herbalist. - A talented young rival. -
One mysterious older martial artist.

Content: - A local dispute. - A training opportunity. - A small
tournament or examination. - A hidden manual. - A basic trade
opportunity. - A first meaningful combat challenge. - A time-sensitive
event. - A scripted first-life catastrophe or transition into the larger
story. - A second-life opportunity to change one of the events.

The first slice should use placeholder or simple pixel art if necessary.
The purpose is to validate the game systems and player experience before
extensive asset production.

------------------------------------------------------------------------

# 17. Acceptance Criteria for the Project's Core Identity

The game is not yet a successful implementation of this design unless
all of the following can eventually be demonstrated:

-   [ ] Top-down pixel-art exploration through interconnected locations.
-   [ ] Classic turn-based JRPG combat with a party.
-   [ ] Multiple weapon and martial disciplines.
-   [ ] Martial realms and technique-specific mastery.
-   [ ] Famous Murim sects and families represented meaningfully.
-   [ ] Orthodox, Unorthodox, and Demonic faction paths.
-   [ ] Player can join, leave, and oppose factions.
-   [ ] Time advances in years and changes the world.
-   [ ] Important NPCs have independent goals and outcomes.
-   [ ] Regression creates a new timeline.
-   [ ] Memories and selected martial comprehension survive regression.
-   [ ] Physical strength and current resources do not automatically
    survive.
-   [ ] Player can become wealthy through multiple activities.
-   [ ] Trading is useful but deliberately shallow.
-   [ ] Alchemy, medicine, and blacksmithing have real gameplay uses.
-   [ ] Side quests include secrets, characters, and meaningful rewards.
-   [ ] The main story has a complete beginning, climax, and ending.
-   [ ] Early enemies become appropriately weak relative to endgame
    power.

------------------------------------------------------------------------

# 18. Final Design Principle

This game should deliver the feeling of inhabiting a complete Murim
manhwa world.

The player should be able to start with nothing, discover a hidden
manual, become a disciple of Mount Hua, learn a sword art, earn money
through trading, befriend a Tang Clan poison specialist, defeat a rival
from the Namgung family, uncover a Zhuge conspiracy, study medicine,
forge a legendary weapon, leave their sect, join the Demonic Cult,
become a Supreme martial artist, and eventually reshape the entire
martial world.

Not every playthrough needs to contain all of those events. The point is
that the world should support that breadth of fantasy.

The design's defining loop is:

**Explore → discover → learn → train → fight → earn → build
relationships → influence the world → watch history unfold → regress →
use knowledge to change history.**

Build that loop first. Expand the world only after it works.
