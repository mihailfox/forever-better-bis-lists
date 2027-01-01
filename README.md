# Forever Better BiS Lists

An in-game gear reference for **World of Warcraft: Forever**, built around the ranked item recommendations in the Wowhead class guides.

## Screenshots

### BiS Notification
![Notification test demo](docs/screenshots/bis_notification_window.png)

### BiS browser

![Warrior BiS list with item ranks, sources and inventory status](docs/screenshots/bis_ui_01.png)

![Class selector and specialization tabs in the BiS browser](docs/screenshots/bis_ui_02.png)

### Options

![Tooltip appearance and minimap settings](docs/screenshots/bis_options_01.png)

![Loot notifications, alert sounds and notification targets](docs/screenshots/bis_options_02.png)

### Tooltip
![Tooltip representation](docs/screenshots/bis_tooltip.png)


## Browse gear by class, build and phase

- Switch between all **nine classes** from the class selector.
- Open the available specialization and build lists in the tabs below the header. The browser starts on your character's class and active specialization.
- Switch between **Pre-raid** and **Phase 1** gear.
- Browse slots in the order used by the source guide. Each entry shows its item icon, name, acquisition source, position and guide rating.
- See whether an item is already **equipped** or available **in your bags**.
- Only recommendations available to your character's faction are shown.
- Scroll through longer slot lists and **Shift-click** an item entry to link it in chat.
- The footer identifies the Wowhead guide and its last updated date.

## Item tooltips

BiS recommendations appear in a **separate tooltip panel** beside the native item tooltip. The native tooltip is left untouched, so its layout and any information added by other addons remain independent. The panel contains separate **BEST IN SLOT** and **CUSTOM LISTS** sections, with thin dividers between them.

Each BiS row identifies the **class, specialization/build and equipment slot** on the left, with its position and guide rating on the right. Class names are shown on every row, keeping matches unambiguous when multiple classes or specs are selected as notification targets. By default, the panel highlights the top three positions and entries explicitly marked BiS. Enable **Show every listed item in tooltips** to include the rest of the ranked list.

Custom-list rows show the list name and equipment position, with the class/faction target and any note or turn-in reward beneath it. BiS rows use the selected highlight color; custom-list matches retain their blue accent.

The panel appears beside the main item tooltip or item-reference tooltip and closes with its source tooltip. During equipped-item comparisons, it avoids visible comparison tooltips by moving to the opposite side when space permits; it temporarily hides when neither side is clear, then returns when the comparison closes.

Turn-in items and tokens are also matched to the BiS items they produce, so the panel identifies the recommended reward rather than leaving the source item unmarked.

## Custom item lists

Create account-wide lists for any supported class and faction. Each list has a class-and-faction equipment profile, with the current character's faction detected automatically as the default. Add items by item ID or hyperlink, or search names available in the bundled BiS data and item metadata known to the game client. Name search is not a complete in-game item database. Choose an equipment position before searching or adding; results are filtered by the selected position and the list's class profile. The editor resolves uncached item metadata asynchronously and rejects known-incompatible or unverified entries. Add notes, reorder entries, and browse saved lists from the main BiS window.

The manager supports creating, renaming, duplicating and deleting lists. Selected lists have independent notification-target controls and can add their items to tooltips. For detailed setup, equipment rules, search limits and transfer instructions, see the [Custom Item Lists guide](docs/custom-item-lists.md).

The equipment selector uses actual positions rather than overlapping weapon subtypes:

- **Main Hand** accepts supported one-hand weapons, including daggers. There are no separate dagger, sword, axe or mace selector entries.
- **Off Hand** combines compatible one-hand off-hand weapons, shields and held-in-off-hand items under one position.
- **Two-Hand** covers supported two-handed weapons.
- **Ranged** covers bows, crossbows, guns and thrown weapons. Wands remain separate.
- **Wand** and the class-specific **Libram**, **Idol** or **Totem** options appear only when supported by the selected class profile.

Selected lists can independently participate in loot and quest-reward notifications and item tooltips.

Export produces a versioned `FBISL:3` text block with a Base64-encoded payload and an Adler-32 checksum. It preserves each item's equipment position and note. Import verifies the checksum and validates the data before creating a new list; it never overwrites an existing list. Copy the complete text block to share it through Discord, a website or another external channel. The previous `FBISL:2` and `FBISL:1` formats remain supported for imports.

## Loot and quest notifications

Optional alerts identify recommended items when they appear as a **group-loot drop** or a **quest reward**.

The options panel lets you control:

- Whether notifications are enabled.
- Whether group-loot drops and quest rewards are monitored.
- Whether an alert uses a visual popup, an audio cue, or both.
- Which built-in alert sound is played. A test control is included.
- Which classes and specializations count as notification targets.

The default target is **My Class**, which monitors every specialization for your character's class. Choose **Custom Targets** to monitor complete classes or individual specializations across classes. The visual alert includes the item and the matching specializations and gear slots.

## Quick access

- `/fbis`, `/bis` or `/bislists` — open or close the BiS browser.
- `/biscustom` or `/fbis custom` — open the Custom Lists manager.
- `/fbis options` or `/fbis config` — open the addon settings.
- `/fbis all` — show every listed recommendation in item tooltips.
- `/fbis top` — return tooltips to the default top-three and BiS-only view.

The minimap button can be moved and hidden from the options panel. Left-click it to open the BiS browser; right-click it for a small menu with shortcuts to the browser and settings.

## Installation

1. Download the latest package from [GitHub Releases](https://github.com/mihailfox/forever-better-bis-lists/releases/latest) or [CurseForge](https://www.curseforge.com/wow/addons/forever-better-bis-lists).
2. Extract the `ForeverBetterBisLists` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Reload the game with `/reload` if it is already running.

## Data

Item recommendations and acquisition details are taken from the [Wowhead World of Warcraft: Forever class guides](https://www.wowhead.com/forever/guides/classes). The browser displays the last-updated date reported for the selected specialization's guide.

## Project documentation

- [Custom Item Lists guide](docs/custom-item-lists.md) — player instructions for creating, managing, and sharing lists.
- [Custom Item Lists implementation reference](docs/custom-item-lists-requirements.md) — architecture, data model, migration, and validation rules.
- [CurseForge description](docs/curseforge-description.md) — copy-ready Markdown for the project listing.
- [Refreshing BiS guide data](docs/data-refresh.md) — maintainer workflow for rebuilding the generated guide dataset.

---

Original addon: [Forever BiS Lists](https://github.com/sorrow8/forever-bis-lists) by [sorrow8](https://github.com/sorrow8).
