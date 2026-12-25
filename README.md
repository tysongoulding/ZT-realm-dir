# ProfDir v0.7.0 (WoW: Forever — Interface `16001`)

`ProfDir` is a modern 3-column professions directory addon for **WoW: Forever** (`## Interface: 16001`) featuring the **complete WoW: Forever Build `1.60.1.71619` Recipe Catalog (2,376 recipes across all 7 professions)**, **Level Range Filter (`1-60`) & Rarity Dropdown**, **Real In-Game Item/Spell Links & Mouseover Tooltips (`GameTooltip`)**, **Auctionator API v1 Connector with Live Active Pricing & One-Click Shopping List Creation**, **Private Tip & Creation Tracker (Crafts, Enchants, Spikes/Kits & Mail CoD) + Admin-Only Shard Tip Economy**, **NIST SP 800-208 / RFC 8554 Post-Quantum LMS Signed Spotlights & 24/7 Zero-Trust Peer Relay**, a **Dedicated Settings Page**, **60 FPS virtual scrolling**, **Right-click-to-whisper crafter list**, **8 isolated ServerType x Faction shards**, and **signed external `ProfDirSnapshot` imports**.

## Features
- **Full WoW: Forever Recipe Catalog (`RecipesCatalog.lua`, 2,376 Recipes)**:
  - All 7 professions are immediately browsable and searchable by recipe name, crafting material, or player name: **Alchemy (196)**, **Blacksmithing (487)**, **Enchanting (261)**, **Engineering (276)**, **Leatherworking (571)**, **Tailoring (453)**, and **Cooking (132)**.
  - Smart ranking surfaces recipes with online spotlighted crafters and online crafters first, followed by total crafters and the full WoW: Forever catalog (`minSkill` / A-Z).
  - Catalog-assisted backfill automatically populates missing `reagents`, per-reagent `itemID`s, `profession`, `spellID`, `itemID`, `reqLevel`, `effectiveLevel`, and `quality` when linking recipes (`/profdir link`), ingesting `REC:` packets, or passively parsing Trade chat.
- **Level Range Filter (`Level 1 - 60`)**:
  - Compact filter bar directly below the `+ Link Recipe` row lets you narrow recipes by effective level (`1` to `60`) with numeric inputs, automatic min/max clamping, and a one-click `Reset` button.
- **Real In-Game Item/Spell Links, Reagent Icon Tiles & Native `GameTooltip` Mouseovers (`Connectors.lua`)**:
  - Recipe rows and headers are color-coded by WoW item quality (`NS.QUALITY_COLORS`) with `Lv X` tags and a compact `20x20` quality-bordered crafted item icon beside the selected recipe header.
  - Selected recipes render all reagents in a compact **2-column reagent icon tile grid** (`18x18` cropped WoW item icon + `1px` quality-colored border + `have/need Name`, colored emerald green when you have enough in bags/bank).
  - Hovering any recipe row, selected recipe header, or individual reagent tile displays the native WoW item/spell tooltip (`SetItemByID` / `SetSpellByID` / `SetHyperlink`) plus ProfDir profession, level, and live Auctionator pricing lines.
  - **Shift-click** any recipe row, header, or reagent tile (or click the **Link** button) to insert a real clickable `|Hitem:` / `|Henchant:` link straight into chat.
- **Auctionator Connector (`Connectors.lua`, `## OptionalDeps: Auctionator`)**:
  - Automatically detects Auctionator's `Auctionator.API.v1` and displays `To Craft:` and `Profit:` with native WoW gold/silver/copper coin icons (`UI-GoldIcon`, `UI-SilverIcon`, `UI-CopperIcon`) on the selected recipe card and mouseover tooltips.
  - Bottom **`Create Auctionator Shopping List`** button creates (or updates via `AlterShoppingList`) an exact-match Auctionator shopping list with exact reagent quantities and your configurable prefix (default `"ProfDir: "`).
- **Private Tip & Creation Tracker (`Tips.lua`) + Admin-Only Shard Tip Economy**:
  - Tracks per-character **Items Created** (`ProfDirCharDB.createdByRecipe`, `ProfDirCharDB.craftedLog` — both free/zero-tip and tipped crafts) and **Tips Earned** (`ProfDirCharDB.tips`) across **Slot 7 Enchants**, **Slot 7 Shield Spikes / Weapon Chains / Counterweights / Spurs / Armor Kits / Scopes**, **1-Trade & 2-Trade Crafted Item Sessions** (including upfront tips + delivery linking), **Mail / CoD payments**, and **`(via ProfDir)` whisper attribution**.
  - Strict false-positive guard commits trade tips only on confirmed `ERR_TRADE_COMPLETE` with a verified crafting signal (ignoring cancelled trades, plain friend gold trades, and Auction House mail).
  - Accessible via the top-right **Tips** pill button or `/profdir tips` with Today / 7d / All-Time totals, `via ProfDir` gold, Items Created stats, Top Recipes, and a scrollable Recent Tip Ledger with one-click `X` false-positive deletion.
  - **Strict Privacy Telemetry (`TIP:`)**: Compact `<= 200` byte `TIP:` reports are NEVER broadcast to `GUILD` or `CHANNEL` — they queue offline in a bounded FIFO outbox (`pendingTipReports`) and flush strictly via private `WHISPER` only to verified online shard admins, who get an exclusive **`Shard Economy (Admin)`** sub-tab (never created or visible for regular users, and never exported in `ProfDirSnapshot`).
- **Dedicated Settings Page**:
  - Accessible via the top-right **Settings** pill button or `/profdir settings`.
  - **Auctionator Connector**: live connection badge, connector toggle, active pricing toggle, configurable shopping list prefix, and `Test Connector` button.
  - **General & Sync**: Item/Spell Tooltips toggle, Minimap Button show/hide toggle, Auto-Join `ProfDirectory` toggle, and Passive Trade Parser toggle.
- **Modern Dark-Slate 3-Column UI (`/profdir` or `/pd`, `900x540`)**:
  - **Top Header Bar**: Shard badge, version indicator, **My Profs** quick-launch secure pill buttons (combat-lockdown safe), **Settings** pill, and close (`X`).
  - **Left Column**: `All Professions` reset button, 7 profession buttons with cropped WoW icons, and dynamic bottom-left **Per-Profession Player Spotlight** card.
  - **Center Column**: Unified **Search Scope Dropdown** (`All`, `Recipes`, `Players`, `Crafting Materials`), **Filter Options** bar (`Online Only`, `Sort`, `+ Link Recipe`, shard-admin-only `Admin`), **Level Range Filter (`1-60`)**, **Virtual-Scrolled Recipes Card** (`4` visible rows with yellow auto-hiding scrollbar), and **Selected Recipe + Crafters Card** (`3` visible rows, green/amber/grey status dots, right-click to whisper, interactive reagent pills, active pricing line, and bottom `Create Auctionator Shopping List` + `Link` bar).
  - **Right Column**: Top-right **Sync** button, **Spot Light - New Recipes** card, and **Main Spot Light #1, #2, #3** cards.
- **NIST SP 800-208 / RFC 8554 Post-Quantum LMS Spotlight Protection (`Crypto.lua`) & 24/7 Zero-Trust Peer Relay (Spotlights ONLY)**:
  - Pure-Lua 5.1 FIPS 180-4 SHA-256 + RFC 8554 `LMS_SHA256_M32_H10` (`0x00000006`, 1,024 signatures) + `LMOTS_SHA256_N32_W4` (`0x00000003`) verifier with zero external libraries and zero bit-library dependencies.
  - Only the 56-byte public key lives in `Config.lua` inside a locked read-only metatable (`NS.SPOTLIGHT_PUBLIC_KEY`); offline private key state never enters the addon or repository.
  - Chunked `SPOTSC:` packets (`<= 200` bytes each, up to 64 chunks) are verified mathematically against the active shard, monotonic version, and expiry timestamp — enabling **24/7 Zero-Trust Peer Relay** where any online peer safely relays verified Spotlights on `REQ:` even when all 8 shard admins are offline.
  - Regular recipes (`REC:`/`MAT:`), heartbeats (`HB:`), Trade chat discovery, and manual linking remain completely unencumbered (Spotlights ONLY).
  - Flip `NS.REQUIRE_SIGNED_SPOTLIGHTS = true` in `Config.lua` to strictly reject unsigned `SPOT:`/`SPOTC:` packets even from admin senders.
- **8 Isolated Shards, Zero-Spam Rate-Limited Sync & Signed Snapshots**:
  - Strict per-shard admin isolation (`NS.ADMINS_BY_SHARD`, read-only metatable protected) across all 8 `ServerType x Faction` shards.
  - Compact `<= 200` byte packets, `0.35s` rate-limited outbound queue, hash-deduped `HB:`/`NEED:`/`REC:`/`MAT:` sync, `BYE:` logout, `GUILD_ROSTER_UPDATE` reconciliation, and pure-Lua 32-bit FNV-1a signed `ProfDirSnapshot` imports.

## Installation & Configuration
1. Copy `/ProfDir/` into `<WoW Forever Root>/Interface/AddOns/ProfDir/`:
   ```text
   ProfDir/
   ├── ProfDir.toc
   ├── Config.lua
   ├── Crypto.lua
   ├── RecipesCatalog.lua
   ├── Connectors.lua
   ├── Snapshot.lua
   ├── Sync.lua
   ├── Tips.lua
   └── UI.lua
   ```
2. Open `Config.lua` and update:
   - `NS.REALM_SERVER_TYPES` with your exact normalized WoW: Forever realm names (lowercase, spaces removed).
   - `RAW_ADMINS_BY_SHARD` with your admin `character-realm` keys for each of the 8 shards.

## Slash Commands
- `/profdir` or `/pd` — Toggle the 3-column ProfDir window.
- `/profdir tips` — Open the private Tips & Creations tracker (plus Admin Shard Economy view for shard admins).
- `/profdir settings` — Open the ProfDir Settings page.
- `/profdir link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]` — Manually link a recipe & materials into `ProfDirCharDB` (auto-backfilling from `RecipesCatalog.lua` when omitted) and publish a compact delta.
- `/profdir unlink <name>` — Remove a manually linked recipe.
- `/profdir scan` — Rescan open profession, refresh `ProfDirCharDB`, and send `HB:` + `REQ:`.
- `/profdir join` — Join or rejoin the `ProfDirectory` channel.
- `/profdir spot signed <version>|<expires>|<sigB64>|<entries>` — Verify a NIST SP 800-208 LMS signed Spotlight blob locally, apply Spotlights, and broadcast via chunked `SPOTSC:` (also available in the Admin Hub paste box).
- `/profdir spot main <1-3> <player> <prof> [top | note]` — *(Shard Admin only)* Set & broadcast a Main Spotlight.
- `/profdir spot prof <prof> <player> [note]` — *(Shard Admin only)* Set & broadcast a Per-Profession Spotlight.
- `/profdir spot new <recipe1, recipe2>` — *(Shard Admin only)* Set & broadcast New Recipes Spotlight.
- `/profdir spot broadcast` — *(Shard Admin only)* Broadcast current structured spotlights.

## Verification
```bash
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Config.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Crypto.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/RecipesCatalog.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Connectors.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Snapshot.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Sync.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/Tips.lua
luac -p /home/tyson/.gemini/antigravity/scratch/ProfDir/UI.lua
lua /home/tyson/.gemini/antigravity/scratch/ProfDir/tests/test_profdir.lua
```
