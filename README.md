# <img src="Media/Icon-512.png" width="32" align="absmiddle" alt="ZT-yellowpages" /> ZT-yellowpages (Yellow Pages)

**Professions & Services Directory for World of Warcraft: Forever**

Find crafters, specializations, missing recipes, and player services across your realm without spamming Trade chat.

[Download Latest Release](https://github.com/tysongoulding/ZT-yellowpages/releases/latest) · Interface `16001` · Slash commands: `/yp`, `/yellowpages`

---

## What It Does

- **Full Crafting Directory** — Browse all 2,376 WoW: Forever recipes across 7 crafting professions, filter by item, material, level, quality, or specialization, and right-click online crafters to whisper.
- **My Progress & Missing Recipes** — Click any of your ranked profession icons in the header to view your specialization-aware 5-tier completion %, filter missing recipes by rarity or source, and see exact WoW: Forever boss drops, vendors, quests, and AH prices.
- **Services Hub** — Switch to the **Services** tab to find or list player services across 5 categories (Dungeons & Raids, Travel & Water, Keys & Lockpicking, Cooldowns, and Quests & Escorts) with role filters and 1-click presets.
- **Auctionator Integration** — Displays live craft cost and profit on selected recipes with a 1-click **Create Auctionator Shopping List** button.
- **Quiet Background Sync** — Automatically scans your professions when you open them and syncs changes silently in the background across your faction and realm with zero chat spam.
- **Personal Tip & Craft Log** — Privately tracks the items you craft and tips you earn per character.
- **Clean Modern UI** — Dark-slate interface with Lucide profession & specialization icons, native item/spell tooltips, and Shift-click chat links.

---

## Install

1. Download the latest `.zip` from [Releases](https://github.com/tysongoulding/ZT-yellowpages/releases/latest).
2. Extract the `ZT-yellowpages` folder into:
   ```text
   <WoW Folder>\_forever_\Interface\AddOns\ZT-yellowpages
   ```
3. Launch WoW: Forever, open your profession window once to scan your recipes, and type `/yp`.

<details>
<summary>Install via Git</summary>

```powershell
git clone https://github.com/tysongoulding/ZT-yellowpages.git "<WoW Folder>\_forever_\Interface\AddOns\ZT-yellowpages"
```

Update anytime with `git -C "<WoW Folder>\_forever_\Interface\AddOns\ZT-yellowpages" pull`.

</details>

---

## Commands

| Command | Description |
|---|---|
| `/yp` | Toggle the Yellow Pages window (aliases: `/yellowpages`, `/ztyp`, `/ztyellowpages`) |
| `/yp progress` | Open your profession progress & missing recipes modal |
| `/yp services` | Open directly to the Services tab |
| `/yp tips` | Open your personal crafting & tip log |
| `/yp settings` | Open Settings (Auctionator, tooltips, minimap, sync) |
| `/yp scan` | Rescan your open profession and sync |
| `/yp debug` | Print diagnostic info to chat |
