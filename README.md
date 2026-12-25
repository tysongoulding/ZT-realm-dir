# ProfDir v0.4.2 (WoW: Forever — Interface `16001`)

`ProfDir` is a modern 3-column professions directory addon for **WoW: Forever** (`## Interface: 16001`) featuring the **complete WoW: Forever Build `1.60.1.71619` Recipe Catalog (2,376 recipes across all 7 professions)**, **60 FPS virtual scrolling**, **Right-click-to-whisper crafter list (vivid green dot online, amber Seen in Trade, muted grey dot offline)**, **8 isolated ServerType × Faction shards**, **unified search across Players, Recipes, and Crafting Materials**, **catalog-assisted reagent/profession auto-backfill**, **rate-limited delta sync**, **structured Spotlight cards**, and **signed external `ProfDirSnapshot` imports**.

## Features
- **Full WoW: Forever Recipe Catalog (`RecipesCatalog.lua`, 2,376 Recipes)**:
  - All 7 professions are immediately browsable and searchable by recipe name, crafting material, or player name: **Alchemy (196)**, **Blacksmithing (487)**, **Enchanting (261)**, **Engineering (276)**, **Leatherworking (571)**, **Tailoring (453)**, and **Cooking (132)**.
  - Smart ranking surfaces recipes with online spotlighted crafters and online crafters first, followed by total crafters and the full WoW: Forever catalog (`minSkill` / A–Z).
  - Catalog-assisted backfill automatically populates missing `reagents`, `profession`, `spellID`, and `itemID` when linking recipes (`/profdir link`), ingesting `REC:` packets, or passively parsing Trade chat.
- **Modern Dark-Slate 3-Column UI (`/profdir` or `/pd`, `900x540`)**:
  - **Top Header Bar**: Shard badge, version indicator, and **My Profs** quick-launch secure pill buttons for the logged-in character's learned non-gathering crafting professions (detects via `GetProfessions`, auto-expanded `GetNumSkillLines`, modern `C_SpellBook`/`C_Spell`, legacy spellbook, and cached scans; one click opens the in-game profession window and auto-scans recipes across Classic `TradeSkill`, `Craft`, and modern `C_TradeSkillUI` with `TRADE_SKILL_UPDATE`/`CRAFT_UPDATE` retries; combat-lockdown safe).
  - **Left Column**: `All Professions` reset button, 7 profession buttons with cropped WoW icons, and a dynamic bottom-left **Per-Profession Player Spotlight** card.
  - **Center Column**: Attached **Search Scope Dropdown** (`All`, `Recipes`, `Players`, `Crafting Materials`), **Filter Options** bar (`Online Only` default OFF so offline crafters stay visible & grayed out, `Sort` cycle, `+ Link Recipe` Shift-click panel, and shard-admin-only `Admin` panel), **Virtual-Scrolled Recipes Card** (`Recipes (1-5 of 487)` with crisp non-overlapping 36px rows, mouse-wheel scrolling, and a sleek yellow/gold right-aligned auto-hiding scrollbar), and **Selected Recipe → All Crafters** list (also with a sleek yellow/gold auto-hiding scrollbar):
    - **Online crafters**: vivid green dot, crisp white name, gold star if spotlighted, zone/distance, **Right-click row (or click `Whisper`) to open a prefilled whisper**.
    - **Seen in Trade crafters**: amber dot, **Right-click row (or click `Whisper`) to whisper**.
    - **Offline crafters**: muted grey dot, grayed-out text (`|cff777777`), disabled whisper (Right-click does nothing).
  - **Right Column**: Top-right **Sync** button, **Spot Light — New Recipes** card (curated or auto-fallback to newest shard recipes), and **Main Spot Light #1, #2, #3** cards (`Player`, `Profession`, `Top Recipes`).
- **8 Isolated Shards & Strict Per-Shard Admin Authority**:
  - Shards cover `normal`, `pvp`, `rp`, `hardcore` × `alliance`, `horde` (`ProfDirDB.shards[shardKey]`).
  - Read-only metatable-protected `NS.ADMINS_BY_SHARD` (`__metatable = false`, never in `_G` or `ProfDirDB`) prevents an admin on one shard from modifying another shard.
- **Zero-Spam Rate-Limited Sync (`<= 200` bytes/packet)**:
  - `PLAYER_ENTERING_WORLD` imports verified `ProfDirSnapshot` (if present), hydrates per-character `ProfDirCharDB` immediately, sends compact `HB:<mapID>:<x>:<y>:<catalogHash>:<rev>` and debounced `REQ:<spotVersion>`.
  - Hash mismatches trigger targeted `WHISPER` `NEED:<normName>` pulls; outbound queue drains at `0.35s` intervals with deduplication.
  - `PLAYER_LOGOUT` sends `BYE:` and `GUILD_ROSTER_UPDATE` reconciles live guild online/offline state.
- **Tier-2 Signed Snapshot Hook (`Snapshot.lua`)**:
  - Validates shard match, shard-admin authorization, monotonic version, and pure-Lua 32-bit FNV-1a checksum (`NS.HashString`) while preserving fresher live online state.

## Installation & Configuration
1. Copy `/ProfDir/` into `<WoW Forever Root>/Interface/AddOns/ProfDir/`:
   ```text
   ProfDir/
   ├── ProfDir.toc
   ├── Config.lua
   ├── RecipesCatalog.lua
   ├── Snapshot.lua
   ├── Sync.lua
   └── UI.lua
   ```
2. Open `Config.lua` and update:
   - `NS.REALM_SERVER_TYPES` with your exact normalized WoW: Forever realm names (lowercase, spaces removed).
   - `RAW_ADMINS_BY_SHARD` with your admin `character-realm` keys for each of the 8 shards.

## Slash Commands
- `/profdir` or `/pd` — Toggle the 3-column ProfDir window.
- `/profdir link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]` — Manually link a recipe & materials into `ProfDirCharDB` (auto-backfilling reagents/profession from `RecipesCatalog.lua` when omitted) and publish a compact delta.
- `/profdir unlink <name>` — Remove a manually linked recipe.
- `/profdir scan` — Rescan open profession, refresh `ProfDirCharDB`, and send `HB:` + `REQ:`.
- `/profdir join` — Join or rejoin the `ProfDirectory` channel.
- `/profdir spot main <1-3> <player> <prof> [top | note]` — *(Shard Admin only)* Set & broadcast a Main Spotlight.
- `/profdir spot prof <prof> <player> [note]` — *(Shard Admin only)* Set & broadcast a Per-Profession Spotlight.
- `/profdir spot new <recipe1, recipe2>` — *(Shard Admin only)* Set & broadcast New Recipes Spotlight.
- `/profdir spot broadcast` — *(Shard Admin only)* Broadcast current structured spotlights.

## Verification
```bash
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Config.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/RecipesCatalog.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Snapshot.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Sync.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/UI.lua
lua /home/tyson/.gemini/antigravity/scratch/ProfDir/tests/test_profdir.lua
```
