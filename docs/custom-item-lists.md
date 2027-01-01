# Custom Item Lists

Custom Item Lists let you maintain your own class- and faction-specific gear sets alongside the addon's generated BiS guides. They are stored in the addon's account-wide SavedVariables and do not modify the generated guide data.

## Open the manager

Open **Custom Lists** from the main BiS window, or use either command:

- `/biscustom`
- `/fbis custom`

## Create a list

1. Open the Custom Lists manager and enter a list name.
2. Select the class the list is intended for.
3. Confirm the faction. The addon detects the current character's faction and uses it as the default; choose the other faction when building a list for a character on that side.
4. Create the list.

You can create multiple lists for the same class. The list's class and faction define the equipment profile used when checking items. There is no race selector.

## Add items

1. Select the list you want to edit.
2. Choose an equipment position before searching or adding an item.
3. Enter an item ID, paste an item hyperlink, or search by item name.
4. Review the matching results and add the compatible item.
5. Add an optional note to explain why the item is included.

Uncached item information is requested from the game client and resolved asynchronously. Items are not added until their slot and class/faction compatibility can be checked; known-incompatible or unverified entries are rejected. Item names, icons and quality are resolved from the client when available.

### Search coverage

Name search is deliberately bounded. It searches:

- Item names in the addon's bundled BiS guide data.
- Item metadata already known or cached by the game client.
- An exact item-name lookup when the game client can resolve the supplied name.

The game client does not expose a complete enumerable item catalogue to addons. A failed name search does not mean the item cannot be added: use its numeric ID or paste its item hyperlink. Search requires an equipment position so results can be filtered against the actual item type and the selected list's class/faction profile.

## Equipment positions and compatibility

The selector uses canonical equipment positions, not a separate option for every weapon subtype.

| Position | What it covers |
|---|---|
| Head, Neck, Shoulders, Back, Chest, Wrists, Hands, Waist, Legs, Feet | Armor slots |
| Rings, Trinkets | Accessory slots |
| Main Hand | Supported one-hand main-hand weapons, including daggers |
| Off Hand | Compatible off-hand weapons, shields and held-in-off-hand items |
| Two-Hand | Supported two-handed weapons |
| Ranged | Bows, crossbows, guns and thrown weapons |
| Wand | Wands, shown separately from Ranged |
| Class relic | Druid Idols, Paladin Librams or Shaman Totems, where supported |

The selector does not split Main Hand into daggers, swords, axes or maces, and it does not expose separate One-Hand or Shield categories. The class profile performs the subtype compatibility checks behind these positions.

The class/faction profile can report these states:

| Status | Meaning |
|---|---|
| Available | Listed as available to the class. |
| Trainable | Requires the relevant weapon skill to be trained. |
| Level-gated | Requires a level or proficiency milestone. |
| Talent-gated | Requires a talent in addition to class access. |
| Character-dependent | Access varies between characters within the selected faction. |
| Unsupported | The class profile does not support the category. |
| Unknown | Available metadata is insufficient to classify the item safely. |

A faction-level profile cannot resolve every character-specific restriction. An item can also have its own restrictions beyond the broad class profile, so verify unusual items in-game.

Older lists may contain legacy slot assignments. Migration and import normalize known aliases to the canonical positions. Slotless or ambiguous legacy entries are retained as **Unassigned** rather than silently placed in the wrong slot; assign a suitable position before using them as normal equipment entries.

## Manage lists and browse them

The manager supports:

- Rename, duplicate and delete.
- Add, remove and reorder items.
- Edit an item's note.
- Browse saved lists from the main BiS window, using the same slot and item presentation as the generated class/spec guides.

Deleting a list also removes its saved custom-list notification selection. The list data is separate from the built-in Wowhead guide tables.

## Notification targets and tooltips

Open the addon's options and find **Notification Targets**.

Built-in BiS targets and custom-list targets are independent:

- **My Class** monitors every specialization for the player's current class.
- **Custom Targets** lets you select complete classes and individual specializations for built-in BiS matches.
- **Custom List Targets** lets you select one or more saved lists.

Selected custom lists contribute their items to item-tooltip membership. When notifications are enabled, selected lists can also trigger alerts for the enabled sources: **Group Loot Drops** and **Quest Rewards**. Visual and audio alerts can be configured independently, with a selectable sound, a test control, optional auto-close and a combat-opacity setting.

An item that matches several selected lists or both a custom list and a built-in BiS target is aggregated into one alert. Alert details identify the matching list and class. Turn-in items and tokens can also match when they produce an item on a selected list and a source-to-reward mapping is available.

The separate BiS tooltip panel shows built-in matches with **class, specialization/build, equipment slot, position and guide rating**. Custom-list matches use a distinct section and show the list name, target class/faction and equipment position. By default, built-in tooltip rows show the top three positions and entries explicitly marked BiS; enable **Show every listed item in tooltips** or use `/fbis all` to show the full ranked list. Use `/fbis top` to restore the default filter.

The panel avoids covering equipped-item comparison tooltips: it moves to the opposite side when possible and temporarily hides when neither side has room. It returns when the comparison closes. It also closes with its source item tooltip.

## Export and import

Lists can be transferred manually between players or accounts using the **Export** and **Import** controls in the manager.

### Export

1. Select the list to export.
2. Click **Export**.
3. Copy the complete text block from the transfer window.
4. Send it through an external channel such as Discord or a website.

New exports use this format:

`FBISL:3:<8-hex Adler-32 checksum>:<Base64 payload>`

The payload preserves the list name, class, faction, item order, equipment position and note. The checksum detects incomplete or altered text; Base64 is an encoding, not encryption.

### Import

1. Click **Import** in the manager.
2. Paste the complete export text into the transfer window.
3. Click **Import List**.

The addon validates the format, Base64 data, UTF-8 text, checksum, class/faction values, item IDs, notes and recognized slot keys before creating a new list. Import does not run the editor's full equipment-compatibility check against every item's live metadata, so review imported entries in-game. Imports never overwrite an existing list. If the imported name conflicts with an existing list for that class, the addon appends an **(Imported)** suffix and then a number if needed.

The current format supports up to 500 items per list, with a decoded payload limit of 32 KB and an encoded text limit of 50 KB. Wrapped Base64 text may contain whitespace. Legacy `FBISL:2` and `FBISL:1` exports remain importable; older slotless entries are assigned to **Unassigned**.

There is no automatic in-game synchronization or addon-message sharing. Export and import are an explicit, manual transfer workflow.

## Data and persistence

- Custom lists are stored account-wide in `ForeverBetterBiSListsDB`.
- The SavedVariables schema is currently version 4 and is normalized during addon initialization.
- List definitions and their item order persist across `/reload` and client restarts.
- Character-specific browser class/spec selection is kept separately from account-wide lists.
- Custom lists remain separate from `Data.lua`, which is generated from the Wowhead Forever BiS guides.

## Troubleshooting

**A name search does not find an item.** Use the item's numeric ID or hyperlink. Name search is limited to bundled guide names and item information known to the client.

**The search control is unavailable.** Select an equipment position first. Search results are filtered to that position.

**An item remains unresolved or cannot be added.** The client may not have returned usable item metadata yet. The addon needs enough item information to validate the equipment position and class/faction compatibility.

**A list import is rejected.** Copy the complete export block, including its header and checksum. Re-export if the text may have been truncated or edited.

**A list does not appear in tooltips or alerts.** Check that the list is selected under **Custom List Targets**. Also confirm that notifications are enabled and the relevant source (Group Loot Drops or Quest Rewards) is enabled when testing alerts.
