# Forever Better BiS Lists

**Summary:** A class- and specialization-aware gear browser for WoW: Forever, with ranked Wowhead BiS lists, enriched item tooltips, custom gear lists, and loot and quest-reward alerts.

Forever Better BiS Lists brings the ranked gear recommendations from the Wowhead World of Warcraft: Forever class guides into a compact in-game browser. Browse all nine classes and their available specialization/build guides, check where each item comes from, compare recommendations with your current gear, and keep track of important drops and quest rewards.

## Features

### BiS gear browser

- **All nine classes:** Browse the available specialization and build guides for every supported class. The browser starts on your character's class and active specialization.
- **Pre-raid and Phase 1:** Switch between pre-raid gear and raid recommendations as the source guides publish them.
- **Guide-ranked recommendations:** Browse equipment slots in the order used by each guide. Entries show item names, icons, positions, guide ratings, and acquisition sources such as bosses, dungeons, quests, reputation, professions, vendors, and PvP.
- **Gear status:** See whether an item is already equipped or available in your bags.
- **Faction-aware results:** Items restricted to the other faction are filtered out.
- **Guide freshness:** Each specialization/build view identifies its source guide and last-updated date.
- **Quick item links:** Shift-click an item entry to link it in chat.

### Item tooltips

BiS and custom-list matches appear in a separate panel beside the normal item tooltip. The native tooltip is left untouched, so its layout and information supplied by other addons remain independent.

- **Clear class and spec labels:** Every built-in BiS row identifies the class, specialization/build, equipment slot, position, and guide rating. This is especially useful when the same item is recommended to multiple classes or specs.
- **Custom-list matches:** A separate section shows matching list names, target class/faction, equipment position, notes, and turn-in rewards.
- **Useful defaults:** The panel shows the top three positions and entries explicitly marked BiS. Enable **Show every listed item in tooltips** to display the full ranked list.
- **Turn-in and token items:** Where source-to-reward mappings are available, hovering a token or turn-in item also identifies the BiS reward it produces.
- **Configurable appearance:** Choose the highlight color used for BiS entries; red is the default.
- **Comparison-aware placement:** The panel moves away from visible equipped-item comparison tooltips when space permits. If neither side is clear, it temporarily hides and returns when the comparison closes.

### Custom item lists

Create and maintain your own account-wide equipment lists alongside the generated BiS guides.

- **Class and faction profiles:** Assign each list a supported class and either Alliance or Horde. The current character's faction is detected automatically and used as the default. You can choose the other faction for a list intended for a different character. There is no race selector.
- **List management:** Create, rename, duplicate, and delete multiple lists, including multiple lists for the same class.
- **Flexible item entry:** Add items by numeric item ID or pasted item hyperlink, or search by item name.
- **Equipment-aware editing:** Choose an equipment position before searching or adding. Results are filtered against the selected position and class/faction profile. Known-incompatible or unverified entries are not accepted.
- **Asynchronous item details:** When item information is not cached, the addon requests it from the game client and updates the editor when it becomes available.
- **Notes and ordering:** Add an optional note to each item, reorder entries, and remove items.
- **Browse in the main window:** Open saved custom lists from the main BiS browser and inspect them using its slot and item panels.
- **Independent targets:** Select custom lists for notifications and tooltip matches without changing the built-in BiS class/spec targets.

The custom equipment selector uses canonical positions:

- **Main Hand** (including supported daggers and other one-hand weapons)
- **Off Hand** (compatible off-hand weapons, shields, and held-in-off-hand items)
- **Two-Hand**
- **Ranged** (bows, crossbows, guns, and thrown weapons)
- **Wand**
- Class-specific **Idol**, **Libram**, or **Totem** options where supported
- Armor and accessory positions such as Head, Neck, Shoulders, Back, Chest, Wrists, Hands, Waist, Legs, Feet, Rings, and Trinkets

The class/faction profile also accounts for weapon training, level-gated armor proficiency, and categories whose availability varies between characters in the same faction. These profiles are guidance rather than a guarantee that every individual item can be equipped; item-specific restrictions still apply.

**Item search is not a complete WoW database.** Name search covers the addon's bundled BiS item index and item metadata known to the game client, including exact-name lookup where available. The client does not expose a complete enumerable item catalogue to addons. An item that is not found by name can still be entered by its numeric ID or hyperlink.

### Import and export

Move lists between players or accounts using the manager's **Export** and **Import** controls.

- Export a list as a versioned `FBISL:3` text block.
- The format uses Base64 encoding and an Adler-32 checksum to detect incomplete or modified exports.
- Exports preserve the list name, class, faction, item order, equipment positions, and notes.
- Imports validate the data and create a new list; they never overwrite an existing list.
- Legacy `FBISL:2` and `FBISL:1` exports remain supported.

Copy the complete export text and share it through an external channel such as Discord or a website. **There is no automatic in-game list synchronization or addon-message sharing.**

### Loot and quest-reward notifications

Get notified when an item matching your targets appears in group loot or as a quest reward.

- Enable notifications and choose whether to monitor **Group Loot Drops**, **Quest Rewards**, or both.
- Choose **My Class** to monitor every specialization for your character's class, or **Custom Targets** to select whole classes and individual specializations.
- Select one or more **Custom List Targets** independently of the built-in BiS class/spec filters.
- Choose a visual alert, an audio cue, or both. Select from the available game sounds and use the test control to preview the sound.
- Configure automatic alert closing and the time before an alert closes.
- Adjust alert opacity while in combat.

Alerts identify the matching item and its relevant class/spec/slot or custom-list membership. Multiple matches are combined into one alert rather than producing repeated popups for the same item event. Turn-in and token sources can also match their resulting items where mappings are available.

## Quick access

- `/fbis`, `/bis`, or `/bislists` — open or close the BiS browser.
- `/biscustom` or `/fbis custom` — open the Custom Lists manager.
- `/fbis options` or `/fbis config` — open the addon settings.
- `/fbis all` — show every ranked recommendation in item tooltips.
- `/fbis top` — restore the default top-three and BiS-only tooltip filter.

The draggable minimap button opens the BiS browser with a left-click. Right-click it for quick access to the browser and options. The button can be moved around the minimap or hidden from the options.

## Data source

Built-in item recommendations and acquisition information are based on the [Wowhead World of Warcraft: Forever class guides](https://www.wowhead.com/forever/guides/classes). The addon displays the last-updated date reported for the selected guide.

## Installation

Install through the CurseForge app, or download a release package and extract the `ForeverBetterBisLists` folder into:

`World of Warcraft/_forever_/Interface/AddOns/`

Reload the game with `/reload` if it is already running.

## Credits

Based on the original [Forever BiS Lists](https://github.com/sorrow8/forever-bis-lists) addon by [sorrow8](https://github.com/sorrow8). This project extends that foundation with expanded class/spec browsing, independent tooltip panels, custom item lists, notifications, and additional management features.

Source code: https://github.com/mihailfox/forever-better-bis-lists
