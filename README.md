# ProfDir v0.3.0 (WoW: Forever — Interface `16001`)

`ProfDir` is a 3-column professions directory addon for **WoW: Forever** (`## Interface: 16001`) with **8 isolated ServerType × Faction shards**, **unified search across Players, Recipes, and Crafting Materials**, **reagent-aware profession scanning & manual Shift-click recipe linking**, **rate-limited delta sync**, **structured Spotlight cards**, and **signed external `ProfDirSnapshot` imports**.

## Features
- **Wireframe-Exact 3-Column UI (`/profdir`, `860x520`)**:
  - **Left Column**: `Professions` header (reset to All), 7 profession buttons (`Alchemy`, `Blacksmithing`, `Enchanting`, `Engineering`, `Leatherworking`, `Tailoring`, `Cooking`), and a dynamic bottom-left **Per-Profession Player Spotlight** card.
  - **Center Column**: Attached **Search Scope Dropdown** (`All ▾`, `Recipes ▾`, `Players ▾`, `Crafting Materials ▾`) seamlessly paired to the left of the top **Search** box, **Filter Options** bar (`Online Only` default OFF so offline crafters stay visible & grayed out, `Sort` cycle, `+ Link Recipe` Shift-click panel, and shard-admin-only `Admin` panel), matching **Recipes** list, and **Selected Recipe → All Crafters** list (bright online crafters with green `●`, amber `●` Seen in Trade, and clearly grayed-out offline crafters with disabled Whisper).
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
   ├── Snapshot.lua
   ├── Sync.lua
   └── UI.lua
   ```
2. Open `Config.lua` and update:
   - `NS.REALM_SERVER_TYPES` with your exact normalized WoW: Forever realm names (lowercase, spaces removed).
   - `RAW_ADMINS_BY_SHARD` with your admin `character-realm` keys for each of the 8 shards.

## Slash Commands
- `/profdir` — Toggle the 3-column ProfDir window.
- `/profdir link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]` — Manually link a recipe & materials into `ProfDirCharDB` and publish a compact delta.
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
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Snapshot.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Sync.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/UI.lua
lua /home/tyson/.gemini/antigravity/scratch/ProfDir/tests/test_profdir.lua
```
