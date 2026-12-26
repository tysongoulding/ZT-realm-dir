# <img src="Media/Icon-512.png" width="32" align="absmiddle" alt="ZT Yellow Pages" /> ZT Yellow Pages

**Professions & Services Directory for World of Warcraft: Forever**

Find crafters, specializations, missing recipes, and player services across your realm without spamming Trade chat.

[CurseForge](https://www.curseforge.com/wow/addons/zt-yellow-pages) · [Download Latest Release](https://github.com/tysongoulding/zt-yellow-pages/releases/latest) · Interface `16001` · Slash commands: `/yp`, `/yellowpages`

---

## What It Does

- **Full Crafting Directory** — Browse all 2,376 WoW: Forever recipes across 7 crafting professions, filter by item, material, level, quality, or specialization, and whisper online crafters in one click.
- **Crafter Stock ("My Stock")** — Optionally advertise recipes you have mats or premade items on hand to sell with a master ON/OFF switch, per-recipe volume caps, and optional pricing. Buyers can filter by **In Stock**, spot emerald `[Stock: N]` badges and Spotlight **On-Hand** counts, and click **Buy** to whisper directly.
- **Live Materials & Mailbox Tracking** — Tracks crafting mats across your bags, bank, and mailbox in real time. Cycle the filter between **Have Mats** and **In Stock** to instantly see what you can have crafted right now.
- **My Progress & Missing Recipes** — Click any of your ranked profession icons in the header to view specialization-aware 5-tier completion %, filter missing recipes by rarity or source, and see WoW: Forever drops, vendors, quests, and AH prices.
- **Services Hub** — Switch to the **Services** tab to find or list player services across 5 categories (Dungeons & Raids, Travel & Water, Keys & Lockpicking, Cooldowns, and Quests & Escorts) with role filters and 1-click presets.
- **Context-Aware Whispers & Spotlights** — Smart `[via zt-yp]` whispers adapt to your selected recipe (auto-adding `(have mats)` or stock pricing), service, or current zone, with direct **Whisper** and **Prof Link / Listings** buttons on every Spotlight card.
- **Auctionator Integration** — Displays live craft cost and profit on selected recipes with a 1-click **Create Auctionator Shopping List** button.
- **Quiet Background Sync, Tip Log & Guided Tour** — Automatically scans open professions, syncs silently across your faction and realm with zero chat spam, privately tracks your crafts and tips per character, and welcomes new users with an interactive 7-step first-run tour.

---

## Install

1. Download the latest `.zip` from [CurseForge](https://www.curseforge.com/wow/addons/zt-yellow-pages) or [Releases](https://github.com/tysongoulding/zt-yellow-pages/releases/latest).
2. Extract the `zt-yellow-pages` folder into:
   ```text
   <WoW Folder>\_forever_\Interface\AddOns\zt-yellow-pages
   ```
3. Launch WoW: Forever, open your profession window once to scan your recipes, and type `/yp`.

<details>
<summary>Install via Git</summary>

```powershell
git clone https://github.com/tysongoulding/zt-yellow-pages.git "<WoW Folder>\_forever_\Interface\AddOns\zt-yellow-pages"
```

Update anytime with `git -C "<WoW Folder>\_forever_\Interface\AddOns\zt-yellow-pages" pull`.

</details>

---

## Commands

| Command | Description |
|---|---|
| `/yp` | Toggle the Yellow Pages window (aliases: `/yellowpages`, `/ztyp`, `/ztyellowpages`) |
| `/yp tour` | Replay the interactive 7-step guided tour |
| `/yp stock` | Open **My Crafter Stock** to manage opt-in inventory, caps, and prices |
| `/yp progress` | Open your profession progress & missing recipes modal |
| `/yp services` | Open directly to the Services tab |
| `/yp tips` | Open your personal crafting & tip log |
| `/yp settings` | Open Settings (Auctionator, tooltips, minimap, sync) |
| `/yp scan` | Rescan your open profession and sync |
| `/yp debug` | Print diagnostic info to chat |
