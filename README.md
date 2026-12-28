# Forever BiS Lists

BiS addons tend to be hard to read and take a lot of memory.

Forever BiS Lists shows the ranked Best in Slot gear lists from the Wowhead class guides in one small window, and writes BiS 1, BiS 2 or BiS 3 into the item's tooltip. Built for **World of Warcraft: Forever**.

![The BiS Lists window](docs/screenshot.png)

- Browse all 9 classes and every guide build; the window opens on your current class and active specialization
- Every slot in the guide's own order, with where each item comes from: boss and dungeon, quest, reputation, profession or vendor
- Item tooltips say "BiS 1", "BiS 2", "BiS 3", and mark everything the guide calls BiS, so a top item doesn't get sold by mistake
- Tier tokens, Head of Onyxia and other items you hand in show the BiS places of what they turn into
- The window marks what you wear and what is in your bags
- Only items your faction can get
- Pre-raid lists by default; switch to Phase 1 in the window to add the loot of Onyxia's Lair, Hyjal Summit and the Barrow Deeps where the guides list it
- Class and specialization selections are saved per character; the notification filter remains independently configurable
- Tooltip highlight color is configurable (red by default)
- Optional visual and audio alerts when a selected BiS item appears in group loot or as a quest reward
- Alerts default to every spec for your class; custom mode supports multiple classes and specs
- A draggable minimap button opens the lists and settings
- Open it with `/fbis` (`/bis` works too, unless another addon such as Forever Leveling BiS takes it)

The lists are the ones from the [Wowhead class guides](https://www.wowhead.com/forever/guides/classes) for WoW: Forever. Each tab shows the date its guide was last updated.

**Download:** [CurseForge](https://www.curseforge.com/wow/addons/forever-bis-lists) or the [latest GitHub release](https://github.com/mihailfox/forever-bis-lists/releases/latest).

**Install:** unzip the `ForeverBisLists` folder into `World of Warcraft/_forever_/Interface/AddOns/`. If the game is already running, type `/reload`.

## Maintaining the data

The Wowhead guide data can be refreshed from GitHub Actions. The [Refresh BiS Data workflow](.github/workflows/refresh-bis-data.yml) runs weekly and can also be started manually. It validates the generated data and opens or updates a pull request; it never commits generated data directly to `master`. See [the data refresh guide](docs/data-refresh.md) for the process and force-refresh option.

---

**RU:** списки лучших вещей (BiS) по каждому слоту из гайдов Wowhead для всех классов, в одном небольшом окне. В подсказке предмета пишет «BiS 1», «BiS 2», «BiS 3», чтобы не продать нужную вещь. Показывает только то, что доступно твоей фракции; по умолчанию пре-рейд. Открыть: `/fbis`.
