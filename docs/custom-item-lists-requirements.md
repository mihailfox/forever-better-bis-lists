# Custom Item Lists — Requirements and Design

**Status:** Implemented on `feature/custom-item-lists`; pending pull-request review  
**Implementation branch:** `feature/custom-item-lists`  
**Base:** `master` at `73665376655882bbc9d6244cbf36f5a9e47036ce`

## 1. Goal

Add user-managed item lists that can be created, edited and viewed in-game. Each list stores a selected character class and faction so the editor can show a faction-aware equipment profile. The addon detects the active character's faction automatically and uses it as the default for new lists. Examples include Hunter ranged weapons, Druid idols, Paladin librams and Shaman totems.

A user can select one or more saved custom lists in the notification options. Items in selected lists become eligible for the existing group-loot and quest-reward notifications. Selected custom-list membership should also be reflected in item tooltips, following the existing rule that tooltip matches follow notification targets.

Custom lists supplement the Wowhead-derived BiS guides. They must not replace, modify or become a dependency of the generated BiS data.

## 2. Product boundaries

### In scope

- Multiple named, user-owned lists.
- One required base class per list; multiple lists may belong to the same class.
- A class equipment profile that guides item selection and categorization.
- A required faction (Alliance or Horde) for each list. New lists default to the active character's automatically detected faction; users can override it for alternate characters.
- Faction-level equipment profiles that aggregate the current class/faction character combinations. The designer never asks users to select a race.
- Adding/removing items and maintaining a user-defined order.
- In-game list management and browsing.
- Independent custom-list selection in Notification Options.
- Custom-list notifications and tooltip labels.
- SavedVariables persistence, migration, validation and tests.

### Not part of the first release

- A complete searchable database of every item in WoW.
- Automatic scraping of the live game database.
- Automatic gear scoring or BiS ranking for custom-list entries.
- Automatic equipping, gear swapping or bag management.
- Sharing/synchronizing lists between accounts or players.
- Spec-specific eligibility rules. The starting profile is class-based; specialization can be considered later.

**Important data constraint:** the current `Data.lua` is generated from the Wowhead Forever BiS guides. It is not a complete item catalogue. The first implementation should therefore add items by item hyperlink or item ID, and resolve names/icons/item details through the game client when available. It must not pretend that the addon can search every item in the game unless a separate catalogue capability is designed.

## 3. User experience requirements

### 3.1 Create a custom list

The user must be able to:

1. Open a **Custom Lists** view from the main BiS window.
2. Create a new list.
3. Enter a list name.
4. Select one of the nine supported classes as the starting class.
5. Use the automatically detected current faction (Alliance or Horde), which is preselected for a new list. Allow the user to switch factions for a list intended for another character.
6. Review the class-and-faction equipment profile before adding items.
7. Save the list.

Multiple lists per class must be supported. A list name must be unique within its class; the underlying list ID must remain stable when the list is renamed.

### 3.2 Class equipment profile

The selected class and faction must provide a structured, visible starting point for item eligibility. It should cover:

- **Armor:** Cloth, Leather, Mail and Plate, including level-gated proficiency where applicable.
- **Weapons:** one- and two-handed Axes, Maces and Swords; Daggers; Fist Weapons; Polearms; Staves; Bows; Crossbows; Guns; Thrown weapons; and Wands.
- **Off-hand equipment:** shields, held-in-off-hand items and one-hand weapons that can be used in the off hand. The editor exposes these under one **Off Hand** position; the profile retains the underlying shield/holdable/weapon distinctions.
- **Class-specific relics:** Druid Idols, Paladin Librams and Shaman Totems. These use the ranged/relic inventory position, but each supported relic type is presented by its own name and is never treated as an ordinary ranged weapon.
- **Other equipment slots:** head, neck, shoulders, back, chest, wrists, hands, waist, legs, feet, rings and trinkets.

The class/faction profile distinguishes at least these states:

| State | Meaning |
|---|---|
| Available | The class can use this equipment category. |
| Trainable | The class can learn the relevant weapon skill. |
| Level-gated | The proficiency becomes available after a required level/trainer milestone. |
| Talent-gated | The equipment requires a specific talent in addition to class proficiency. |
| Character-dependent | The faction contains supported character combinations with different access; the faction-only profile cannot resolve the individual character. |
| Unsupported | The class cannot use this category. |
| Unknown | The item cannot be classified confidently from available metadata. |

The editor shows a concise class/faction profile summary. Item insertion is checked against both the selected equipment position and the selected list's class/faction profile. The selector intentionally uses positions, not weapon subtypes: Main Hand includes all supported one-hand main-hand weapons (daggers included); Off Hand combines compatible off-hand weapons, shields and holdables; Two-Hand is separate; Ranged excludes wands; Wand and the matching class relic remain separate choices. It must not silently treat every item in a shared inventory slot as the same equipment type.

**Compatibility model requirements:**

- Keep class and faction equipment rules in a data-driven profile, separate from the UI and notification code.
- The profile API accepts class and faction only. It must not expose a race picker, persist a race field, or require race selection.
- Automatically detect the active faction with `UnitFactionGroup("player")`. Use that value as the default for new lists, while allowing a manual Alliance/Horde override for lists targeting other characters.
- Build faction profiles from the currently supported class/faction character combinations. Where weapon access is mixed within one faction, report **Character-dependent** rather than claiming the category is universally usable or unsupported.
- Treat "Default" versus "Trainable" as a training-status distinction. If all supported character combinations in a faction can use a category but some must train it, summarize the faction profile as Trainable.
- Faction-specific weapon trainer locations should be considered separately from character weapon eligibility. The trainer network differs between Alliance and Horde, but the availability of a faction trainer alone does not establish that every character of that faction can use every weapon.
- Model level requirements for armor proficiencies (for example, Mail or Plate training at level 40 where applicable in WoW: Forever).
- Model talent-gated weapon access separately from ordinary weapon training. Current Forever weapon-skill tables list Shaman two-handed axes and maces as trainable; do not mark them talent-gated without a current in-game or official reference confirming that restriction.
- Treat the profile as a practical eligibility guide, not an unconditional guarantee that every individual item is equipable. Item-level character restrictions and unusual requirements still need to be respected.
- Do not use the current player's usability result as the sole answer for a list assigned to a different class.
- Allow a user to keep an item marked **Unknown** in a list. Unknown classification must not cause data loss or Lua errors.

### 3.3 Add and manage items

For the first version:

- Accept a pasted item hyperlink or numeric item ID.
- Extract and validate the item ID.
- Resolve item name, icon, quality and available equipment metadata from the game client.
- Handle uncached item information asynchronously. Show a pending/unresolved state and refresh the row when item information arrives.
- Keep the item ID even when metadata is not currently available, so the user can retry or remove the entry.
- Allow the user to add an optional note.
- Allow removal and reordering.
- Prevent duplicate item IDs within a single list. The same item may exist in different lists.
- Keep custom order; do not invent BiS ranks for custom entries.
- Present entries grouped or filterable by equipment category, without changing their saved order.

Dragging an item from a bag into the list can be added as a convenience, but pasted links and item IDs are the baseline input methods. A global item-name search is explicitly outside the first version unless the project adds a genuine catalogue or search source.

### 3.4 Browse and edit lists

The Custom Lists view should:
- Use the same small `x` close control and hover treatment as the main BiS window.
- Keep the slot dropdown closed on first open; its menu width should match the selector button.
- Use the available right-panel height for the item rows, and anchor list-name editing and list-management actions at the bottom of the left panel.

- Show the user's saved lists, their class and item count.
- Let the user select a list and inspect its contents.
- Support create, rename, edit, duplicate and delete operations.
- Show item icons and names when cached, and a clear unresolved state otherwise.
- Open the normal item tooltip when hovering an entry.
- Allow an entry to be removed or reordered without accidentally changing the built-in BiS guide data.
- Use the addon's existing visual style and remain usable at the current main-window dimensions.

Deleting a list that is selected for notifications must also remove its notification selection. The UI should make that consequence clear before deletion.

## 4. Notification integration

Custom lists must be selectable from **Options → Notification Targets**.

- Add a dedicated **Custom Lists** selection area that displays list name, class and item count.
- Allow more than one custom list to be selected.
- Keep custom-list selections independent from the existing **My Class** / **Custom Targets** BiS class/spec selection. Adding or removing a custom list must not reset existing class/spec choices.
- A selected custom list contributes its item IDs to the notification matching index.
- Existing Group Loot Drops and Quest Rewards switches, visual/audio switches, sound, auto-close and combat-opacity settings continue to apply.
- Changing a list, its items, or its notification selection must rebuild the relevant indexes immediately.
- Only selected custom lists participate in notifications. An unselected list must not trigger an alert.

### 4.1 Alert presentation and de-duplication

When an item matches a selected custom list:

- Use the existing notification pipeline and popup.
- Identify the matching list name and base class in the alert details.
- Show the item once even when it appears in multiple selected lists or also matches a built-in BiS target.
- Aggregate all applicable matches into the same alert rather than playing repeated sounds or opening duplicate popups.
- Preserve the existing group-loot and quest-reward source labels.

If the item is a turn-in/token that produces an item in a selected custom list, the source item should also match, using the existing turn-in mapping where available.

### 4.2 Tooltip presentation

Because tooltips currently follow notification targets:

- Selected custom lists must contribute tooltip membership.
- Show a distinct label such as `Custom List — <list name> (<class>)`.
- Do not display a fake `BiS 1/2/3` rank for custom entries.
- If an item belongs to multiple selected lists, show each distinct list membership once.
- Keep built-in BiS tooltip entries and custom-list labels visually distinguishable.
- The main-window class dropdown must not affect custom-list tooltip membership.

## 5. Persistence and data model

Custom lists are user data and must be stored in SavedVariables, not in generated `Data.lua`.

Suggested structure (names can change during implementation, but the concepts must remain):

```lua
db.customLists = {
    schemaVersion = 4,
    nextID = 1,
    order = { "custom-1" },
    byID = {
        ["custom-1"] = {
            id = "custom-1",
            name = "Raid Utility",
            class = "DRUID",
            faction = "Alliance",
            items = {
                { itemID = 22397, slot = "main_hand", note = "Example note" },
            },
        },
    },
}

db.alerts.customListIDs = {
    ["custom-1"] = true,
}
```

Requirements:

- Use stable IDs; never use the display name as the identity.
- Preserve custom list order and item order.
- Store item IDs and user-authored notes. Prefer resolving volatile item names/icons from the client rather than storing stale metadata as authoritative.
- Keep list definitions account-wide in the existing account SavedVariables, consistent with the addon database. Character-specific window/spec state remains separate.
- Validate the schema on login and migrate older/missing values safely.
- Ignore or clean invalid notification references without breaking addon startup.
- Migrate schema-v1 race refinements to factions where the old race has an unambiguous faction. Skyborne entries inherit the active character's faction because Skyborne characters may join either faction. Remove the legacy race field after migration.
- Renaming a list must not break notification selections.
- Deleting a list must clean up its notification references.


### 5.1 Slot-aware custom lists and portable import/export

**Slot-aware custom lists**

- Every custom item has a Wowhead-compatible equipment-position assignment.
- Slot keys, labels and inventory IDs originate from the ordered slot catalogue generated by `tools/build_data.py`. The custom-list editor exposes a canonical subset: armor/accessory positions, Main Hand, Off Hand, Two-Hand, Ranged, Wand and the applicable class relic. Legacy catalogue aliases remain understood for migration/import but are not offered as new selector choices.
- Main Hand accepts supported one-hand weapons, including daggers; weapon subtype is validated through the class/faction profile rather than a separate dagger/sword/axe/mace selector.
- Off Hand is the single editor position for compatible one-hand weapons, shields and held-in-off-hand items. The class profile continues to distinguish the underlying equipment types.
- Preserve slot assignments through migration, duplication and import/export. Older slotless items appear under Unassigned until assigned by the user.
- Older assignments are normalized during migration/import: dagger-specific Main Hand entries map to Main Hand; One-Hand maps to Main Hand or Off Hand according to item equip location; Shield maps to Off Hand; and class-specific generic Relic maps to the class relic. A legacy generic Weapon entry is classified from cached item metadata and becomes Unassigned when its equipment position cannot be determined safely.
- The manager requires users to select an equipment position before item search or insertion is enabled. The dropdown starts closed and its menu matches the button width.
- Item-name and item-ID searches are filtered to the selected position using game item metadata; unavailable metadata is resolved asynchronously.
- An item is added only after its position and class compatibility are verified. Known-incompatible or unverified items cannot be inserted into the selected position.
- The main browser class dropdown includes saved custom lists. A selected list uses the same slot sidebar and item panel as a Wowhead class/spec view, without mutating generated guide specs.
- Custom item rows resolve icon, quality and name from the game client when available; the bundled Wowhead item table is not assumed to be exhaustive.

**Portable import/export**

- Export one list as `FBISL:3:<8-hex Adler-32 checksum>:<Base64 payload>`.
- Serialize list name, class, faction, ordered item IDs, each item's slot key and note.
- Verify checksum before parsing or creating a list; allow whitespace in a wrapped Base64 body.
- Continue accepting `FBISL:2` and `FBISL:1` exports; old items with no slot data migrate to Unassigned. Legacy overlapping slot keys are normalized to the canonical equipment positions.
- Import never overwrites an existing list and parses data only.

**Item search**

- Support direct item IDs and pasted item hyperlinks.
- Support partial name search over the addon’s bundled BiS item index and item metadata already cached by the game client. Use the client’s exact-name-to-ID item APIs when a name is already known to the client.
- Require an equipment slot before searching; filter known results by their actual inventory type and subtype, and resolve uncached metadata asynchronously before allowing insertion.
- Resolve selected IDs through the existing asynchronous item metadata resolver.
- The game client does not expose an enumerable, complete item catalogue to addons. Do not label this local search as a search of every item in WoW. An arbitrary item remains addable by its numeric ID or hyperlink even when it is absent from the bundled name index.


## 6. Internal architecture

Keep responsibilities separated:

1. **Class equipment profiles** — data-only definitions for armor, weapon skills, faction-level summaries, level gates, shields, off-hand items and relic categories; item matching checks both equipment position and profile eligibility.
2. **Custom list storage** — CRUD, validation, stable IDs, ordering and SavedVariables migration.
3. **Item resolver** — parses hyperlinks/IDs, requests client item data, tracks pending metadata and refreshes the UI.
4. **Custom list UI** — list manager, class profile summary and item editor.
5. **Slot-aware custom list browsing** — stores item-to-position assignments and adapts each user list to the main Wowhead-style browser model.
6. **Portable import/export** — serializes lists as validated, checksummed text data for manual exchange outside the game.
7. **Item search** — searches the bundled BiS item names and client-known item metadata, then uses the existing asynchronous item resolver.
8. **Notification index** — merges selected custom-list item IDs with the existing BiS notification matching path without changing built-in selection semantics.
9. **Tooltip index** — merges selected custom-list membership with built-in tooltip entries while preserving their distinct presentation.

A custom list should be a separate data source, not a synthetic BiS specialization. It must not mutate `ns.data.specs`, `ns.data.items` or the generated guide rows.

## 7. Acceptance criteria

The feature is complete when all of the following hold:

1. A user can create multiple named lists and assign each one a class and faction.
2. Selecting a class displays its supported armor, weapon, off-hand and relic categories.
3. Druid profiles identify Idols, Paladin profiles identify Librams, and Shaman profiles identify Totems as class relics rather than ordinary ranged weapons.
4. Hunter profiles include the appropriate ranged weapon categories.
5. Faction-level weapon-training summaries and level-gated armor proficiency are represented without presenting mixed character access as universally usable.
6. A user can add an item by hyperlink, ID or name search; see its resolved metadata when available; add a note; reorder it; and remove it.
7. A user can assign every custom item to a canonical equipment position (Main Hand, Off Hand, Two-Hand, Ranged, Wand or the applicable class relic); legacy overlapping slot keys migrate without losing item IDs, and ambiguous generic Weapon entries become Unassigned.
8. A custom list can be selected from the main browser dropdown and browsed by slot using the same UI as generated class/spec lists.
9. Custom items show the actual client-provided item icon, name and quality when metadata is available.
10. A user can export a list using the slot-aware Base64 format with an Adler-32 checksum; importing verifies integrity and creates a new list without overwriting an existing one.
11. Legacy `FBISL:2` and `FBISL:1` exports remain importable, with items assigned to Unassigned.
12. Lists and their order survive `/reload` and client restart.
13. Selecting a custom list in Notification Options causes its items to match the enabled group-loot and quest-reward notification sources.
14. Custom-list selection does not reset or replace the existing BiS class/spec notification targets.
15. Tooltip entries reflect selected custom lists and show their assigned slot.
16. An item matching multiple custom lists and/or built-in BiS targets produces one aggregated alert.
17. Turn-in/token mappings continue to work for custom-list result items.
18. Deleting a selected list removes stale notification references.
19. Existing built-in BiS browsing, ranking, tooltips and notifications continue to behave as before.
20. Lua 5.1 syntax, data validation, package validation and new unit/static tests pass.
21. The selector does not expose overlapping Weapon, One-Hand, Shield or dagger-specific categories; class compatibility is enforced during search and insertion.
22. The Custom Lists window uses the main window's x close control, fills the right-hand item area with rows, anchors left-side editing/actions at the panel bottom, and opens with a closed, button-width slot menu.

## 8. Suggested implementation order

### Phase 1 — Data foundation

- Define and test class/faction equipment profiles for all nine supported classes and both factions.
- Include faction-level aggregation of weapon training and armor level gates where verified for WoW: Forever.
- Add custom list SavedVariables schema, migration and CRUD helpers.
- Add item hyperlink/ID parsing and asynchronous metadata resolution.

### Phase 2 — In-game list manager

- Add the Custom Lists view to the main addon UI.
- Implement create, rename, duplicate, delete, class/faction selection and item management.
- Display equipment profile guidance and categorize list entries.

### Phase 3 — Notifications and tooltips

- Add independent custom-list checkboxes to Notification Options.
- Extend notification matching and alert detail aggregation.
- Extend tooltip indexing with distinct custom-list membership.
- Handle turn-in items, deduplication and list deletion/rename safely.

### Phase 4 — Verification and polish

- Add tests for every class/faction profile, character-dependent weapon category, level gate, talent gate and relic category.
- Add tests for SavedVariables migration, item resolution, duplicate handling, notifications, tooltip independence and de-duplication.
- Verify in-game with at least one class that has a ranged weapon (Hunter) and each relic class (Druid, Paladin, Shaman).
- Confirm the existing BiS guide flows are unchanged.

## 9. Reference material for the initial class profiles

The profile definitions should be checked against WoW: Forever information, not copied blindly from generic Retail-era class rules.

- [WoW: Forever — Weapon Trainer & Skill Guide](https://www.wowhead.com/forever/guide/classes/weapon-trainer-skill-locations) — faction-specific trainer networks and class/character weapon-skill matrices. The designer aggregates any mixed access within a faction as Character-dependent; Shaman two-handed axes/maces are trainable.
- [WoW: Forever — Hunter Leveling Guide](https://www.wowhead.com/forever/guide/classes/hunter/leveling-guide) — Hunter ranged and melee weapon categories, exclusions, and Mail training.
- [WoW: Forever — Druid class page](https://www.wowhead.com/forever/class=11/druid) — Druid weapon capabilities and Idol relic slot.
- [WoW: Forever — Paladin class page](https://www.wowhead.com/forever/class=2/paladin) — Libram relics and armor proficiencies.
- [WoW: Forever — Shaman class page](https://www.wowhead.com/forever/class=7/shaman) — Totem relics and armor proficiencies.
- [Blizzard — Return to Azeroth in World of Warcraft: Forever](https://news.blizzard.com/en-us/article/24315643/return-to-azeroth-in-world-of-warcraft-forever) — current playable class/faction combinations and Skyborne faction choice.
- [WoW API — C_ChatInfo.SendAddonMessage](https://warcraft.wiki.gg/wiki/API:C_ChatInfo.SendAddonMessage) — addon whisper channel, 255-byte message limit and per-prefix throttling.
- [WoW API — SendAddonMessage changes](https://warcraft.wiki.gg/wiki/API:SendAddonMessage) — Forever 1.60.1 restriction on trial and veteran accounts sending addon messages.
- [WoW API — C_Item.GetItemInfoInstant](https://warcraft.wiki.gg/wiki/API:C_Item.GetItemInfoInstant) and [C_Item.GetItemInfo](https://warcraft.wiki.gg/wiki/API:C_Item.GetItemInfo) — item lookup inputs and cache-dependent name resolution.

The reference pages are starting points for verification. The final profiles should be reviewed against the current WoW: Forever class/faction/trainer behavior before they are treated as authoritative.
