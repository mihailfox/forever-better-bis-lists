# Custom Item Lists — Design and Implementation Reference

**Status:** Implemented and merged into `master` on January 1, 2027.  
**User guide:** [Custom Item Lists](custom-item-lists.md)

This document records the implemented data model, compatibility rules and integration boundaries. It is an engineering reference, not a forward-looking requirements checklist.

## 1. Purpose and boundaries

Custom Item Lists provide user-managed gear lists that supplement the generated Wowhead Forever BiS guides. Each list has a stable ID, display name, base class, faction, ordered items, equipment-position assignments and optional notes.

The feature is deliberately separate from generated guide data. It does not modify `ns.data.specs`, `ns.data.items`, or the generated `ForeverBetterBiSLists/Data.lua`.

Implemented capabilities:

- Multiple account-wide lists, including multiple lists for the same class.
- One class and one faction per list. The active character's faction is detected automatically and used as the default for new lists; users can select the other faction.
- Faction-aware class equipment profiles and item/slot compatibility checks.
- Add by numeric item ID or item hyperlink, and bounded name search over bundled guide names and item metadata known to the client.
- Asynchronous item metadata resolution, notes, removal, reordering, rename, duplicate and delete.
- Browsing custom lists through the main BiS window.
- Independent custom-list notification target selection and tooltip membership.
- Manual export/import through a versioned, checksummed text format.

Current boundaries:

- The name search is not a complete catalogue of every item in WoW. The client does not expose a complete enumerable item database to addons. Any item can still be entered by ID or hyperlink, subject to metadata and compatibility validation.
- There is no automatic cross-account synchronization or in-game addon-message sharing. Lists are transferred manually with Export and Import through an external channel.
- Equipment eligibility is class/faction-based rather than spec-specific. Individual item restrictions can still apply and should be checked in-game.
- Custom entries do not receive generated BiS ranks, automatic gear scores, or automatic equipping behavior.

## 2. User-facing behavior

The manager opens from the main window's **Custom Lists** control or the `/biscustom` and `/fbis custom` commands.

A new list requires a name, class and faction. The faction defaults to `UnitFactionGroup("player")`; there is no race selector. Users can maintain several lists for the same class/faction.

The editor requires an equipment position before item search or insertion. It accepts a numeric ID, hyperlink or bounded item-name search. Name search checks the bundled BiS item index, cached item metadata and the game's exact-name lookup where available. Item metadata can be requested asynchronously. The add flow does not accept known-incompatible or unverified entries.

Lists support create, rename, duplicate, delete, ordered item insertion/removal/reordering and optional per-item notes. Item metadata such as name, icon and quality is resolved from the game client when available. The manager's UI and the main browser use the addon's native visual style.

## 3. Class and faction equipment profiles

Equipment profiles are defined in `ClassProfiles.lua` and are data-driven. The supported status values are:

| Status | Meaning |
|---|---|
| `available` | Available to the class in the profile. |
| `trainable` | Requires the relevant weapon skill to be trained. |
| `level_gated` | Requires a level/proficiency milestone. |
| `talent_gated` | Requires a talent in addition to the base class capability. |
| `character_dependent` | The faction contains supported characters with different access; a faction-only view cannot resolve which character restriction applies. |
| `unsupported` | Not supported by the class profile. |
| `unknown` | The available item metadata or profile does not permit a safe classification. |

Faction-level summaries are intentionally conservative. Mixed weapon access is reported as character-dependent rather than presented as universally available or unsupported. The profile is a compatibility guide, not an unconditional guarantee that an individual item can be equipped; unusual item-level requirements remain subject to the game client.

Class relic categories are kept distinct from ordinary ranged weapons: Druid Idols, Paladin Librams and Shaman Totems use their appropriate class profile. The profile data and references must be maintained against WoW: Forever behavior rather than generic Retail assumptions.

## 4. Canonical equipment positions

Custom lists store a canonical position for every item. The editor does not expose overlapping weapon subtypes as separate equipment positions.

| Editor position | Mapping |
|---|---|
| Head, Neck, Shoulders, Back, Chest, Wrists, Hands, Waist, Legs, Feet | Armor positions |
| Rings, Trinkets | Accessory positions |
| Main Hand | Supported one-hand main-hand weapons, including daggers |
| Off Hand | Compatible off-hand weapons, shields and held-in-off-hand items |
| Two-Hand | Supported two-handed weapons |
| Ranged | Bows, crossbows, guns and thrown weapons; wands are excluded |
| Wand | Wands |
| Class relic | The applicable Druid Idol, Paladin Libram or Shaman Totem category |

Slot labels and inventory mappings originate from the generated slot catalogue. The editor exposes the canonical subset appropriate to the selected class/faction profile.

Legacy assignments are normalized during migration and import:

- Dagger-specific Main Hand aliases map to Main Hand.
- One-Hand maps to Main Hand or Off Hand according to the item's equip location.
- Shield maps to Off Hand.
- Generic Relic maps to the class-specific relic where it can be resolved.
- A generic Weapon assignment is classified from available item metadata; when the actual position cannot be determined safely, it becomes Unassigned.
- Slotless legacy entries remain Unassigned until the user assigns a position.

The item must match both the chosen equipment position and the selected class/faction profile. Search results are filtered by actual item inventory type/subtype where metadata permits.

## 5. Item resolution and search

The resolver accepts numeric item IDs and item hyperlinks. It reads cached item metadata first, then requests uncached data from the game client and completes pending callbacks when item-data events arrive.

Name search sources are intentionally local:

1. The generated BiS guide item index.
2. Item metadata already cached/resolved by the addon from the client.
3. The client's exact-name-to-ID lookup when supported.

Search requires a valid equipment slot. Results are filtered by slot and class/faction compatibility. An item that is not found by name can still be entered directly by ID or hyperlink, but must pass the same validation after metadata resolution.

Do not describe this feature as a search of the entire game item catalogue.

## 6. Persistence and migration

Custom-list definitions are account-wide in `ForeverBetterBiSListsDB.customLists`. The current custom-list storage schema is version 4. Browser class/spec selection is kept separately per character.

The store preserves stable IDs, list order and item order. It stores item IDs, canonical slot keys and user-authored notes; item names, icons and quality are resolved from the game client rather than treated as authoritative stored catalogue values.

Initialization normalizes saved data and removes invalid records/references safely. Renaming a list preserves its ID and notification selection. Deleting a list removes its custom-list notification selection and refreshes the matching indexes.

The migration path converts the former race field to faction where possible. Legacy race values with a known faction map to Alliance or Horde; Skyborne entries inherit the active character's faction because their faction choice is not determined by race. The current model does not expose or persist race selection.

## 7. Notification and tooltip integration

Custom-list selection is independent of the built-in BiS notification target mode:

- **My Class** selects all built-in guide specializations for the player's class.
- **Custom Targets** selects built-in guide classes and individual specializations.
- **Custom List Targets** selects saved custom lists independently.

Only selected custom lists participate in custom-list tooltip membership and custom-list alert matching. Alerts additionally require Notifications to be enabled and the corresponding event source to be enabled.

The alert path aggregates matching built-in BiS and custom-list entries into one alert per item/source event. It identifies the matched class/spec/slot or custom list/class/slot and preserves turn-in/token reward relationships where mappings exist. Visual/audio behavior, sound, auto-close and combat opacity are configurable.

The tooltip index remains separate from the main browser's current class/spec selection. The side panel displays built-in BiS rows with class, specialization/build, equipment slot, rank/position, and available note or turn-in reward details. It displays custom-list memberships in a distinct section with the list name, target and slot. The default built-in filter is the top three positions plus explicit BiS entries; `tooltipAll` and `/fbis all` show all ranked entries.

The side panel does not modify the native item tooltip. It selects a side around the source tooltip, accounts for visible equipped-item comparison frames, moves to the opposite side when possible, and temporarily hides if neither side is clear. It returns when the comparison closes and closes with the source tooltip.

## 8. Portable import/export format

Exports are explicit manual transfers; they are not addon-message synchronization.

Current export format:

`FBISL:3:<8-hex Adler-32 checksum>:<Base64 payload>`

The decoded payload contains the list name, class, faction, and ordered item records with ID, slot key and note. The checksum is calculated over the decoded UTF-8 payload. Import accepts wrapped Base64 whitespace, validates UTF-8 and checksum, validates the list profile and items, then creates a new list without overwriting an existing list.

Implementation limits:

- Maximum 500 item entries per list.
- Maximum decoded payload: 32 KB.
- Maximum encoded export text: 50 KB.
- Maximum item note length: 180 bytes.
- Legacy `FBISL:2` and `FBISL:1` formats remain importable. Older formats do not carry equipment slots, so their items are migrated to Unassigned or normalized when a legacy alias exists.

The importer does not execute Lua or other code from the supplied text. On a name conflict within the class, it creates a uniquely named imported copy.

## 9. Code map

| File | Responsibility |
|---|---|
| `ClassProfiles.lua` | Class/faction equipment profiles, item classification and compatibility evaluation. |
| `CustomLists.lua` | SavedVariables storage, validation/migration, CRUD, item resolution/search, matching indexes and import/export. |
| `CustomListsWindow.lua` | Custom-list manager, item search/results, item editor and transfer window. |
| `Window.lua` | Main BiS browser integration and custom-list browsing. |
| `Options.lua` | Built-in notification target controls, custom-list target controls and alert configuration. |
| `Core.lua` | Built-in guide indexes, custom-list integration, alerts and independent BiS tooltip panel. |
| `Data.lua` | Generated Wowhead Forever class/spec guide data; do not edit manually. |

## 10. Verification and maintenance

The CI workflow validates Lua 5.1 syntax, guide parsing, generated guide data, custom-list storage tests, custom-list alert integration, the TOC and addon packaging.

In-game checks remain important for behavior the CI environment cannot simulate: client item metadata resolution, faction detection, equipment compatibility, actual popup placement, tooltips and equipped-item comparison frames.

When changing the feature:

- Keep custom-list data independent from generated guide rows.
- Preserve stable IDs, list/item ordering and legacy import compatibility.
- Keep item search explicitly scoped to known/local item data.
- Update the user guide and README when controls or player-visible behavior change.
- Update the changelog for user-visible changes.

## 11. Reference material

These sources were used when building and reviewing the WoW: Forever class/faction profiles. Recheck them when the game's class, trainer or item rules change:

- [WoW: Forever — Weapon Trainer & Skill Guide](https://www.wowhead.com/forever/guide/classes/weapon-trainer-skill-locations)
- [WoW: Forever — Hunter Leveling Guide](https://www.wowhead.com/forever/guide/classes/hunter/leveling-guide)
- [WoW: Forever — Druid class page](https://www.wowhead.com/forever/class=11/druid)
- [WoW: Forever — Paladin class page](https://www.wowhead.com/forever/class=2/paladin)
- [WoW: Forever — Shaman class page](https://www.wowhead.com/forever/class=7/shaman)
- [Blizzard — Return to Azeroth in World of Warcraft: Forever](https://news.blizzard.com/en-us/article/24315643/return-to-azeroth-in-world-of-warcraft-forever)
- [WoW API — C_ChatInfo.SendAddonMessage](https://warcraft.wiki.gg/wiki/API:C_ChatInfo.SendAddonMessage)
- [WoW API — SendAddonMessage changes](https://warcraft.wiki.gg/wiki/API:SendAddonMessage)
- [WoW API — C_Item.GetItemInfoInstant](https://warcraft.wiki.gg/wiki/API:C_Item.GetItemInfoInstant)
- [WoW API — C_Item.GetItemInfo](https://warcraft.wiki.gg/wiki/API:C_Item.GetItemInfo)
