# Unreleased

- Fixed first-click BiS tooltip display for chat item links by resolving the hyperlink directly from `ItemRefTooltip:SetHyperlink` and avoiding duplicate processing when the tooltip data callback also fires.

- Enabled loot and quest notifications by default on first use. Existing saved notification preferences, including an explicit opt-out, are preserved.

- Fixed missing BiS tooltips on vendor and buyback items by hooking the merchant tooltip setters directly and resolving item IDs from vendor tooltip data. The panel appears directly beneath the main tooltip, matches its width, and reflows its content when that width changes.

- Added a complete, copy-ready CurseForge project description covering the browser, contextual tooltips, custom lists, import/export, notifications, minimap controls, commands, and documented limitations.
- Added class names to every built-in BiS tooltip row, alongside specialization and equipment slot, so matches remain clear with multiple class/spec targets selected.
- Kept BiS and custom-list details in an independent panel beneath the native item tooltip, leaving the native tooltip and other addons' content untouched; added stale-panel cleanup and source-tooltip lifecycle handling.
- Simplified the custom-list equipment selector to canonical positions: Main Hand (including daggers), Off Hand, Two-Hand and Ranged, with separate Wand and class-specific relic options. Removed overlapping Weapon, One-Hand, Shield and dagger-specific choices.
- Applied class/faction equipment-profile validation during item search and insertion, so unsupported class/weapon combinations are rejected.
- Migrated legacy saved-list and import slot assignments to the canonical positions. Ambiguous generic Weapon entries become Unassigned instead of being assigned to an incorrect position; item IDs and notes are retained.
- Refined the Custom Lists window to use the main window's small `x` close control, fill more of the right-hand panel with item rows, and anchor list-name editing and management actions at the bottom of the left panel.
- Kept the Choose Slot menu closed on initial open and matched its width to the selector button.
- Reworked the custom-list add flow into a slot-first process; item lookup is disabled until a position is chosen, and search results are filtered by verified WoW equipment metadata.
- Added asynchronous slot-compatibility checks so known-incompatible or unverified items cannot be inserted into the selected position.
- Added Wowhead-compatible equipment-position assignments to every custom-list item, with schema migration for existing entries.
- Added custom lists to the main browser dropdown and adapted them to the same slot navigation/item panel model as generated class guides.
- Resolved actual item icons, names and quality from the game client for custom items not present in the generated guide catalogue.
- Updated exports to `FBISL:3`, preserving slot assignments while keeping `FBISL:2` and `FBISL:1` import compatibility.
- Removed in-game custom-list sharing because addon-message communication is unavailable in the Forever client API.
- Replaced plain-text exports with a versioned Base64 format protected by an Adler-32 checksum; imports verify integrity and strictly validate UTF-8 and Base64 data.
- Retained import compatibility with existing `FBISL:1` exports.
---

# 1.2.1

- Fixed native item-slot placeholder icons when browsing other classes, using Forever's `C_PaperDollInfo.GetInventorySlotInfoForInvSlot()` API with compatibility fallbacks.
- Retained equipped-item icons when viewing the current character's class.

---

# 1.2.0

- Main BiS window can browse all 9 classes and every guide specialization/build.
- Defaults to the current character's class and active specialization, with per-character class/spec selection.
- Redesigned the main window and options palette to follow World of Warcraft: Forever's dark panels, Blizzard fonts, warm gold highlights and native-style controls.

---

# 1.1.0

- Configurable tooltip highlight colors (red by default) with outlined, bold emphasis.
- Visual and audio notifications for selected BiS item group-loot rolls and quest rewards.
- Notifications default to every spec for the player's class; custom mode supports multiple classes and specs.
- Added a draggable minimap button with visibility and quick-access options.
- Notification code observes Blizzard loot-roll and quest reward APIs without modifying native loot frames; designed to coexist with ForeverLootRollMover.

---

# 1.0.15

- Tier tokens show their BiS places in the tooltip, with the name of the piece they give your class. Corrupted Gloves of the Sentinel says "BiS 1  Retribution Hands  Justice Gauntlets" to a Paladin. All 18 tokens from Onyxia's Lair, Hyjal Summit and the Barrow Deeps.
- The same for items you hand in, combine or upgrade: Head of Onyxia, the Dire Maul class books, Darkmoon decks, Nostro's Compendium of Dragon Slaying, Pristine Hide of the Beast, Chromatic Carapace, Sonya's Darkened Glaive, Twisted Bough of the World Tree, and the dungeon set 1 pieces that become dungeon set 2.
- Holy Paladin: new order of the raid belts, as in the guide.
- Lists rebuilt as of December 27.

# 1.0.14

- Fury Warrior: the Wowhead guide added raid loot to most slots, 21 to 36 raid rows. Switch to Phase 1 in the window to see them.
- Assassination, Combat and Subtlety Rogue, all three Warlock specs: many Barrow Deeps items now name the boss that drops them, where the guide used to say "unknown".
- Warlock: new ranks for many items. The three Rogue lists no longer include the PvP belt and bracers, as in the guides.
- Beast Mastery Hunter: new rank for The Uncertain Circle.
- An item a guide writes twice in a row is listed once.
- Lists rebuilt as of December 26.

# 1.0.13

- Phase 1 no longer mixes in a guide's separate pre-raid list. Where the Wowhead guide gives a slot a raid tab and a pre-raid tab, each with its own ranks, Phase 1 shows the raid tab and Pre-raid shows the pre-raid tab. Before, a pre-raid "Great" could sit under a raid "Good". This applies to Retribution Paladin, Elemental Shaman, Beast Mastery, Marksmanship and Survival (Full Melee) Hunter.
- Survival Full Melee has its raid list now (106 rows): the guide split each slot into build and phase tabs, and the old reader missed them.
- Five more items for each Warlock spec. Lists rebuilt as of December 24.

# 1.0.12

- Raid loot for four more specs from the Wowhead guides: Subtlety Rogue 89 raid rows, Assassination Rogue 70, Marksmanship Hunter 48, Beast Mastery Hunter 39. Switch to Phase 1 in the window to see them.
- Retribution Paladin: the guide now splits every slot into Unsealed Wrath, Shockadin and Pre-Raid tabs. The build tabs become the Phase 1 list (21 to 135 raid rows), Shockadin picks are marked "(Shockadin)", and an item is no longer listed twice.
- More rows for Holy Paladin, Combat Rogue, Restoration Shaman, Restoration Druid and the three Warlock specs.
- Lists rebuilt as of December 23.

# 1.0.11

- Retribution Paladin now has its raid list: 21 Phase 1 items for the Unsealed Wrath and Shockadin builds. The Wowhead guide gives this set only as a gear planner link, with no table rows, so the addon skipped it before.
- The same fix adds raid sets for Discipline Priest (14 items) and Restoration Shaman (13), and a few missing raid picks for Feral Tank, Balance, Restoration Druid, Shadow Priest, Frost Mage, Warlock and Arms.

# 1.0.10

- Raid loot for four more specs from the Wowhead guides: Fire Mage 43 raid rows, Frost Mage 42, Protection Paladin 41, Feral Tank Druid 38. Switch to Phase 1 in the window to see them.
- A few more raid items for the three Warlock specs, Arms and Fury Warrior, Balance Druid and Enhancement Shaman.
- Lists rebuilt as of December 20.

# 1.0.9

- Raid loot for six more specs: the Wowhead guides added Onyxia's Lair, Hyjal Summit and the Barrow Deeps items. Combat Rogue 88 raid rows, Elemental Shaman 85 (was 18), Demonology Warlock 84 (was 4), Protection Warrior 62, Holy Priest 39, Enhancement Shaman 30. Switch to Phase 1 in the window to see them.
- More raid items for Arcane Mage (8 to 43), Shadow Priest (27 to 37), Destruction Warlock (71 to 79), Arms Warrior (40 to 46) and Balance Druid (33 to 36).
- Lists rebuilt as of December 18.

# 1.0.8

- `/fbis` opens the window. Forever Leveling BiS also uses `/bis`, so with both addons `/bis` could open the other one. `/bis` still works when it is free.
- Arms and Fury Warrior have raid loot now: the Wowhead guides added Onyxia's Lair, Hyjal Summit and the Barrow Deeps items, 40 raid rows for Arms and 20 for Fury. Switch to Phase 1 in the window to see them.
- Arcane Mage: 8 raid items, the first in its guide.
- Restoration Druid: five more raid items (42 to 47); Affliction Warlock: six more (73 to 79).
- Balance Druid: Bracers of the Unmade King now sit under Phase 1 (a Hyjal Summit drop).
- Lists rebuilt as of December 16.

# 1.0.7

- Destruction Warlock has raid loot now: the Wowhead guide added Onyxia's Lair, Hyjal Summit and the Barrow Deeps items, 4 to 71 raid rows. Switch to Phase 1 in the window to see them.
- Balance Druid: five more raid items (27 to 32).
- Elemental Shaman: the raid items now name the boss that drops them.
- Affliction Warlock: one more raid item.
- Lists rebuilt as of December 15.

# 1.0.6

- Holy Paladin has raid loot now: the Wowhead guide added Onyxia's Lair, Hyjal Summit and the Barrow Deeps items, 79 to 129 rows. Switch to Phase 1 in the window to see them.
- Affliction Warlock: one more item from the December 14 guide update.

# 1.0.5

- Raid loot is in: switch to Phase 1 in the window to see what drops in Onyxia's Lair, Hyjal Summit and the Barrow Deeps. The Wowhead guides list it for Shadow Priest, Elemental Shaman, Affliction Warlock, Balance Druid and Restoration Druid so far. The other specs still show pre-raid gear in both views and get their raid loot once their guides do.
- The rings of The Watchers, the Barrow Deeps reputation, moved from the pre-raid lists to Phase 1. For Demonology and Destruction Warlock they are the only raid items so far.
- Lists rebuilt from the Wowhead guides as of December 14: 13 of the 29 lists changed. Affliction Warlock grew from 240 to 295 rows, Restoration Druid from 93 to 141, Shadow Priest from 87 to 113, Elemental Shaman from 99 to 117, Balance Druid from 73 to 86, Holy Paladin from 70 to 79; Retribution Paladin from 135 to 143 with the fast weapons for Shockadin.
- A guide's small print under a rank now reads in brackets: "BiS (Raid BiS)", "Great (Pre-raid BiS)", "BiS (Technical)".

# 1.0.4

- Lists rebuilt from the Wowhead guides as of December 8: 19 of the 28 guides changed. Holy Paladin now lists the Soulforge set in place of Lightforge (62 to 70 rows), Beast Mastery Hunter grew from 95 to 104 rows, Holy Priest from 56 to 63 with more weapon and off hand picks, Shadow Priest from 81 to 87, and most other specs gained or swapped one to three items.
- Survival Hunter has two tabs now, Survival Weaving and Survival Melee: the Wowhead guide gives each build its own list for every slot.

# 1.0.3

- Lists rebuilt from the Wowhead guides as of November 30: Assassination Rogue now has a list (68 rows), the Combat Rogue list grew from 75 to 91 rows; small changes for Survival Hunter, Restoration Shaman, Frost Mage and all three Warlock specs.

# 1.0.2

- Lists rebuilt from the Wowhead guides as of November 29: the Holy Priest list grew from 20 to 56 rows and now covers every slot; small changes for Beast Mastery Hunter, Elemental Shaman and Enhancement Shaman.

# 1.0.1

- Hovering a slot in the left column no longer pops up the tooltip of the item you wear there.

# 1.0.0

- First release: ranked Best in Slot lists from the Wowhead class guides for all 9 classes, a tab per spec of your class.
- `/bis` opens the window: every slot in the guide's order, where each item comes from, what you wear and what is in your bags.
- Item tooltips say "BiS 1", "BiS 2", "BiS 3" and mark everything the guide calls BiS.
- Items of the other faction are left out.
- Pre-raid lists by default, with a Phase 1 switch for raid loot once the guides list it.
