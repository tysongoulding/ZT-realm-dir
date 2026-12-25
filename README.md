# <img src="Media/Icon-512.png" width="32" align="absmiddle" alt="ZT-realm-dir" /> ZT-realm-dir

**Professions & Services Directory for World of Warcraft: Forever**

Find crafters, specializations, and player services across your realm without spamming Trade chat.

[Download Latest Release](https://github.com/tysongoulding/ZT-realm-dir/releases/latest) · Interface `16001` · Slash command: `/ztrd`

---

## What It Does

- **Full Crafting Directory** — Browse all 2,376 WoW: Forever recipes across 7 crafting professions, filter by item, material, level, quality, or specialization, and right-click online crafters to whisper.
- **Services Hub** — Switch to the **Services** tab to find or list player services across 12 categories (Dungeons, Raids, Portals, Water 55, Summons, Keys, Lockpicking, World Buffs, Quests & Mounts, Boosts & Carries, Cooldowns, and Escorts) with role filters and 1-click presets.
- **Auctionator Integration** — Displays live craft cost and profit on selected recipes with a 1-click **Create Auctionator Shopping List** button.
- **Quiet Background Sync** — Automatically scans your professions when you open them and syncs changes silently in the background across your faction and realm with zero chat spam.
- **Personal Tip & Craft Log** — Privately tracks the items you craft and tips you earn per character.
- **Clean Modern UI** — Dark-slate interface with Lucide profession & specialization icons, native item/spell tooltips, and Shift-click chat links.

---

## Install

1. Download the latest `.zip` from [Releases](https://github.com/tysongoulding/ZT-realm-dir/releases/latest).
2. Extract the `ZT-realm-dir` folder into:
   ```text
   <WoW Folder>\_forever_\Interface\AddOns\ZT-realm-dir
   ```
3. Launch WoW: Forever, open your profession window once to scan your recipes, and type `/ztrd`.

<details>
<summary>Install via Git</summary>

```powershell
git clone https://github.com/tysongoulding/ZT-realm-dir.git "<WoW Folder>\_forever_\Interface\AddOns\ZT-realm-dir"
```

Update anytime with `git -C "<WoW Folder>\_forever_\Interface\AddOns\ZT-realm-dir" pull`.

</details>

---

## Commands

| Command | Description |
|---|---|
| `/ztrd` | Toggle the directory window |
| `/ztrd services` | Open directly to the Services tab |
| `/ztrd tips` | Open your personal crafting & tip log |
| `/ztrd settings` | Open Settings (Auctionator, tooltips, minimap, sync) |
| `/ztrd scan` | Rescan your open profession and sync |
| `/ztrd debug` | Print diagnostic info to chat |
