# ZT-realm-dir v1.0.0 (WoW: Forever — Interface `16001`)

`ZT-realm-dir` is a modern 3-column **Professions & Services Hub** directory addon for **WoW: Forever** (`## Interface: 16001`) featuring a top-level **`[ Professions ] | [ Services ]`** mode switcher, **12 Player Service Categories with 1-Click Presets, Role Filtering (`All`/`Tank`/`Healer`/`DPS`) & Compact `SVC:`/`SVCD:` P2P Sync**, the **complete WoW: Forever Build `1.60.1.71619` Recipe Catalog (2,376 recipes across all 7 professions)**, **Scalable `Player A -> Player B -> Player C` Transitive Directory Relay + Anti-Noise Distributed Sync** engineered for **thousands of concurrent players**, **Persistent & User-Locked "Seen in Trade" Discovery**, **Zero-Noise Version Check piggybacked on `HB:`**, **Level Range Filter (`1-60`) & Rarity Dropdown**, **Real In-Game Item/Spell Links & Mouseover Tooltips (`GameTooltip`)**, **Auctionator API v1 Connector with Live Active Pricing & One-Click Shopping List Creation**, **Private Tip & Creation Tracker (Crafts, Enchants, Spikes/Kits, Services & Mail CoD) + Admin-Only Shard Tip Economy**, **NIST SP 800-208 / RFC 8554 Post-Quantum LMS Signed Spotlights (Professions & Services, enforced by default) & Cross-Guild Epidemic Relay**, a **Dedicated Settings Page**, **60 FPS virtual scrolling**, **Right-click-to-whisper crafter & service provider lists**, **8 isolated ServerType x Faction shards**, and **signed external `ZTRealmDirSnapshot` imports**.

## Features
- **Professions & Services Hub (`Services.lua`, `UI_Main.lua`, `UI_Panels.lua`)**:
  - Top-level **`[ Professions ] | [ Services ]`** segmented mode switcher in the left sidebar switches seamlessly between Crafting Professions and all **12 Player Service Categories**: **Dungeons**, **Raids**, **Portals**, **Water (55)**, **Summons**, **Keys**, **Lockpicking**, **World Buffs**, **Quests & Mounts**, **Boosts & Carries**, **Cooldowns**, and **Escorts & Guard**.
  - Scrollable Services sidebar (`All Services` + 12 categories with real cropped WoW icons and sleek `6px` yellow right-aligned scrollbar) and dynamic bottom-left **Per-Category Spotlight** card supporting NIST SP 800-208 `P~<Category>~...` Spotlights for both Professions and Services.
  - Virtual-scrolled Service Listings with **Role Filter (`All`/`Tank`/`Healer`/`DPS`)**, `Online Only`, `Sort`, free-text search (title, category, player, role, fee, note, or zone), vivid green online dots (**Right-click to whisper** with `(via ZT-realm-dir)` tip attribution), and muted grey offline dots (right-click blocked).
  - **`+ List My Service` Overlay Panel**: category selector, **1-click Preset Chips** per category, Role selector, Title/Fee/Note inputs, persistent per-character `ZTRealmDirCharDB.myServices` auto-hydrated on login, and compact `<= 200`-byte `SVC:` / `SVCD:` P2P sync (with owner-only `SVCD:` spoof protection and `Player A -> B -> C` offline relay).
- **Full WoW: Forever Recipe Catalog (`RecipesCatalog.lua`, 2,376 Recipes)**:
  - All 7 professions are immediately browsable and searchable by recipe name, crafting material, or player name: **Alchemy (196)**, **Blacksmithing (487)**, **Enchanting (261)**, **Engineering (276)**, **Leatherworking (571)**, **Tailoring (453)**, and **Cooking (132)**.
  - Smart ranking surfaces recipes with online spotlighted crafters and online crafters first, followed by total crafters and the full WoW: Forever catalog (`minSkill` / A-Z).
  - Catalog-assisted backfill automatically populates missing `reagents`, per-reagent `itemID`s, `profession`, `spellID`, `itemID`, `reqLevel`, `effectiveLevel`, and `quality` when linking recipes (`/ztrd link`), ingesting `REC:` packets, or passively parsing Trade chat.
- **Persistent & User-Locked "Seen in Trade" Crafters (`Sync.lua`, `Snapshot.lua`, `UI_Main.lua`)**:
  - Passively learns crafting links advertised in Trade chat (`source = "trade"`, `localOnly = true`).
  - **Persistent locally**: Trade-discovered crafters are **never deleted** after `TRADE_WINDOW` (`20 min`) — they transition from amber `Seen in Trade` (whisperable) to muted grey `Offline (Trade)` (non-whisperable, permanently retained in your personal `ZTRealmDirDB` so your local directory grows more complete over time).
  - **Strictly user-locked**: Trade-discovered crafters are **never relayed over P2P** (`CREC:` / `DREQ:` replies) and **never exported** in `ZTRealmDirSnapshot`. If a Trade crafter later installs `ZT-realm-dir` and sends `HB:` / `REC:` / `CREC:`, they cleanly upgrade to verified `source = "addon"`.
- **Level Range Filter (`Level 1 - 60`)**:
  - Compact filter bar directly below the `+ Link Recipe` row lets you narrow recipes by effective level (`1` to `60`) with numeric inputs, automatic min/max clamping, and a one-click `Reset` button.
- **Real In-Game Item/Spell Links, Reagent Icon Tiles & Native `GameTooltip` Mouseovers (`Connectors.lua`)**:
  - Recipe rows and headers are color-coded by WoW item quality (`NS.QUALITY_COLORS`) with `Lv X` tags and a compact `20x20` quality-bordered crafted item icon beside the selected recipe header.
  - Selected recipes render all reagents in a compact **2-column reagent icon tile grid** (`18x18` cropped WoW item icon + `1px` quality-colored border + `have/need Name`, colored emerald green when you have enough in bags/bank).
  - Hovering any recipe row, selected recipe header, or individual reagent tile displays the native WoW item/spell tooltip (`SetItemByID` / `SetSpellByID` / `SetHyperlink`) plus `ZT-realm-dir` profession, level, and live Auctionator pricing lines.
  - **Shift-click** any recipe row, header, or reagent tile (or click the **Link** button) to insert a real clickable `|Hitem:` / `|Henchant:` link straight into chat.
- **Auctionator Connector (`Connectors.lua`, `## OptionalDeps: Auctionator`)**:
  - Automatically detects Auctionator's `Auctionator.API.v1` and displays `To Craft:` and `Profit:` with native WoW gold/silver/copper coin icons (`UI-GoldIcon`, `UI-SilverIcon`, `UI-CopperIcon`) on the selected recipe card and mouseover tooltips.
  - Bottom **`Create Auctionator Shopping List`** button creates (or updates via `AlterShoppingList`) an exact-match Auctionator shopping list with exact reagent quantities and your configurable prefix (default `"ZT-realm-dir: "`).
- **Private Tip & Creation Tracker (`Tips.lua`) + Admin-Only Shard Tip Economy**:
  - Tracks per-character **Items Created** (`ZTRealmDirCharDB.createdByRecipe`, `ZTRealmDirCharDB.craftedLog` — both free/zero-tip and tipped crafts) and **Tips Earned** (`ZTRealmDirCharDB.tips`) across **Slot 7 Enchants**, **Slot 7 Shield Spikes / Weapon Chains / Counterweights / Spurs / Armor Kits / Scopes**, **1-Trade & 2-Trade Crafted Item Sessions** (including upfront tips + delivery linking), **Mail / CoD payments**, and **`(via ZT-realm-dir)`** (plus legacy `(via ProfDir)`) whisper attribution.
  - Strict false-positive guard commits trade tips only on confirmed `ERR_TRADE_COMPLETE` with a verified crafting signal (ignoring cancelled trades, plain friend gold trades, and Auction House mail).
  - Accessible via the top-right **Tips** pill button or `/ztrd tips` with Today / 7d / All-Time totals, `via ZT-realm-dir` gold, Items Created stats, Top Recipes, and a scrollable Recent Tip Ledger with one-click `X` false-positive deletion.
  - **Strict Privacy Telemetry (`TIP:`)**: Compact `<= 200` byte `TIP:` reports are NEVER broadcast to `GUILD` or `CHANNEL` — they queue offline in a bounded FIFO outbox (`pendingTipReports`) and flush strictly via private `WHISPER` only to verified online shard admins, who get an exclusive **`Shard Economy (Admin)`** sub-tab (never created or visible for regular users, and never exported in `ZTRealmDirSnapshot`).
- **Dedicated Settings Page**:
  - Accessible via the top-right **Settings** pill button or `/ztrd settings`.
  - **Auctionator Connector**: live connection badge, connector toggle, active pricing toggle, configurable shopping list prefix, and `Test Connector` button.
  - **General & Sync**: Item/Spell Tooltips toggle, Minimap Button show/hide toggle, Auto-Join `ZTRealmDir` toggle, and Passive Trade Parser toggle.
- **Modern Dark-Slate 3-Column UI (`/ztrealmdir`, `/ztrd`, `/rd`, `900x540`)**:
  - **Top Header Bar**: Shard badge, zero-noise version / update indicator, **My Profs** quick-launch secure pill buttons (combat-lockdown safe), **Tips** pill, **Settings** pill, and close (`X`).
  - **Left Column**: `All Professions` reset button, 7 profession buttons with cropped WoW icons, and dynamic bottom-left **Per-Profession Player Spotlight** card.
  - **Center Column**: Unified **Search Scope Dropdown** (`All`, `Recipes`, `Players`, `Crafting Materials`), **Filter Options** bar (`Online Only`, `Sort`, `+ Link Recipe`, shard-admin-only `Admin`), **Level Range Filter (`1-60`)**, **Virtual-Scrolled Recipes Card** (`4` visible rows with yellow auto-hiding scrollbar), and **Selected Recipe + Crafters Card** (`3` visible rows, green/amber/grey status dots, right-click to whisper, interactive reagent pills, active pricing line, and bottom `Create Auctionator Shopping List` + `Link` bar).
  - **Right Column**: Top-right **Sync** button, **Spot Light - New Recipes** card, and **Main Spot Light #1, #2, #3** cards.
- **Scalable `Player A -> Player B -> Player C` Transitive Relay & Large-Realm Anti-Noise Sync (`Sync.lua`, `RecipesCatalog.lua`)**:
  - **Transitive Offline Crafter Relay**: When Player A scans/syncs recipes and logs off (`BYE:`), and a brand-new Player C logs in later, online Player B privately whispers Player A's cached verified-addon recipes (and the latest verified NIST SP 800-208 Spotlight!) directly to Player C — Player C sees Player A with full reagents and an Offline (grey dot) indicator even while Player A and all 8 admins are offline.
  - **Zero-Noise Version Check**: Piggybacks `NS.VERSION` as an optional 6th field on `HB:` (`HB:<mapID>:<x>:<y>:<hash>:<rev>:<version>`, ~42 bytes, zero extra packets, zero chat spam). If a peer advertises a strictly higher SemVer, the header bar subtly displays `v0.8.0 (Update: vX.Y.Z)`.
  - **Base62 Catalog-ID Compression (`CREC:` / `CRECN:`)**: Fixed 2-character Base62 (`0-9A-Za-z`, capacity `3,844` IDs) packs up to ~70 catalog recipes per crafter into ONE single `<= 200`-byte `CREC:` packet, with ZERO `MAT:` packets needed because every client resolves exact reagents, profession, spellID, itemID, level, and quality locally in O(1) from `RecipesCatalog.lua` (`NS.GetCatalogIdByName` / `NS.GetCatalogRecipeById`). Rare non-catalog recipes fall back cleanly to `CRECN:`.
  - **Trickle Backoff + `DCLAIM:` Storm Suppression**: On login settle, Player C broadcasts one tiny `DREQ:<crafterCount>:<spotVer>` packet. Eligible peers wait a random Trickle jitter (`1.5s..7.0s`); the FIRST peer to fire broadcasts ONE `DCLAIM:<target>` packet (jumped to head of queue) that immediately cancels every other peer's pending timer — so **1 peer replies instead of 2,000!**
  - **Adaptive Heartbeat Interval Scaling**: Tracks active peers seen (pruned at `1200s`) and automatically scales heartbeat cadence (`<50` peers: `300s`, `50-249`: `600s`, `250+`: `900s`) with jitter while scaling `NS.GetEffectiveOnlineWindow()` (`max(600, interval * 2.2)` -> `660s` / `1320s` / `1980s`) so online dots stay accurate on mega-realms.
  - **Cross-Guild Epidemic Spotlight Relay (Bounded Once-Per-Guild)**: When a guilded peer receives a brand-new verified NIST PQC `SPOTSC:` via `WHISPER` or `CHANNEL`, it schedules a Trickle jitter timer (`2.0s..6.0s`) to relay `SPOTSC:` **once** to `GUILD` — cancelled immediately if any guildmate broadcasts that version first.
  - **Invisible Background `ZTRealmDir` Channel + `PARTY`/`RAID` Bonus Transport**: Automatically strips `ZTRealmDir` from all chat tabs (`ChatFrame_RemoveChannel`) and suppresses join/leave/notice spam via `ChatFrame_AddMessageEventFilter`, while opportunistically broadcasting over `"RAID"` / `"PARTY"` alongside `"GUILD"` and `"CHANNEL"` using addon prefix `"ZTRDIR"`.
  - **Anti-Clobber, Per-Sender Debounce & Queue Caps**: Stale `CREC:` packets never clobber fresher online crafter state; duplicate `DREQ:`/`REQ:`/`NEED:` per sender are debounced for `60s`; relay batches cap at `MAX_RELAY_CRAFTERS = 25` freshest crafters; outbound queue enforces `MAX_SEND_QUEUE = 120` while never dropping high-priority `HB:`/`BYE:`/`DCLAIM:` packets.
- **NIST SP 800-208 / RFC 8554 Post-Quantum LMS Spotlight Protection (`Crypto.lua`), Multi-Key Rotation & 24/7 Zero-Trust Peer Relay (Spotlights ONLY)**:
  - Pure-Lua 5.1 FIPS 180-4 SHA-256 + RFC 8554 `LMS_SHA256_M32_H10` (`0x00000006`, 1,024 signatures) + `LMOTS_SHA256_N32_W4` (`0x00000003`) verifier with zero external libraries and zero bit-library dependencies.
  - Only the 56-byte public keys live in `Config.lua` inside locked read-only metatables (`NS.SPOTLIGHT_PUBLIC_KEY` and multi-key rotation table `NS.SPOTLIGHT_PUBLIC_KEYS` with `k<id>:` signature prefix support); offline private key state never enters the addon or repository.
  - **`/ztrd spotpaste` Multi-Line `Ctrl+V` Modal**: Floating dark-slate + warm gold dialog accepting 10,000+ character NIST PQC blobs (bypassing WoW's 255-character chat editbox limit) with live character counter and one-click **Verify & Broadcast**.
  - Chunked `SPOTSC:` packets (`<= 200` bytes each, up to 64 chunks) are verified mathematically against the active shard, monotonic version, and expiry timestamp — enabling **24/7 Zero-Trust Peer Relay** where any online peer safely relays verified Spotlights on `REQ:` or `DREQ:` even when all 8 shard admins are offline.
  - Regular recipes (`REC:`/`CREC:`/`MAT:`), heartbeats (`HB:`), Trade chat discovery, and manual linking remain completely unencumbered (Spotlights ONLY).
  - **`NS.REQUIRE_SIGNED_SPOTLIGHTS = true` is enabled by default in `Config.lua`** — production builds strictly reject unsigned `SPOT:`/`SPOTC:` packets even from admin senders and ONLY accept NIST SP 800-208 signed Spotlights (`SPOTSC:` / `/ztrd spot signed`).
- **8 Isolated Shards, Zero-Spam Rate-Limited Sync & Signed Snapshots**:
  - Strict per-shard admin isolation (`NS.ADMINS_BY_SHARD`, read-only metatable protected) across all 8 `ServerType x Faction` shards.
  - Compact `<= 200` byte packets, `0.35s` rate-limited outbound queue, hash-deduped `HB:`/`NEED:`/`REC:`/`MAT:` sync, `BYE:` logout, `GUILD_ROSTER_UPDATE` reconciliation, and pure-Lua 32-bit FNV-1a signed `ZTRealmDirSnapshot` imports.

## Installation & Configuration
1. Clone directly into your WoW: Forever AddOns folder:
   ```bash
   git clone https://github.com/tysongoulding/ZT-realm-dir.git "P:\Games\World of Warcraft\_forever_\Interface\AddOns\ZT-realm-dir"
   ```
   Directory layout:
   ```text
   ZT-realm-dir/
   ├── ZT-realm-dir.toc
   ├── Config.lua
   ├── Crypto.lua
   ├── RecipesCatalog.lua
   ├── Connectors.lua
   ├── Snapshot.lua
   ├── Sync.lua
   ├── Services.lua
   ├── Tips.lua
   ├── UI_Widgets.lua
   ├── UI_Main.lua
   └── UI_Panels.lua
   ```
2. Open `Config.lua` and verify:
   - `NS.REALM_SERVER_TYPES` with your exact normalized WoW: Forever realm names (lowercase, spaces removed).
   - `RAW_ADMINS_BY_SHARD` with your admin `character-realm` keys for each of the 8 shards.

## Slash Commands
All commands work with `/ztrealmdir`, `/ztrd`, `/rd` (plus backward-compatible aliases `/profdir` and `/pd`):
- `/ztrealmdir` or `/ztrd` or `/rd` — Toggle the 3-column ZT-realm-dir window.
- `/ztrd services` — Open the ZT-realm-dir window directly to the Services Hub.
- `/ztrd service <category> | <title> [| <role> | <fee> [| <note>]]` — Publish a service listing to `ZTRealmDirCharDB.myServices` and broadcast via compact `SVC:`.
- `/ztrd unservice <id or title>` — Remove one of your active service listings and broadcast `SVCD:`.
- `/ztrd tips` — Open the private Tips & Creations tracker (plus Admin Shard Economy view for shard admins).
- `/ztrd settings` — Open the ZT-realm-dir Settings page.
- `/ztrd link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]` — Manually link a recipe & materials into `ZTRealmDirCharDB` (auto-backfilling from `RecipesCatalog.lua` when omitted) and publish a compact delta.
- `/ztrd unlink <name>` — Remove a manually linked recipe.
- `/ztrd scan` — Rescan open profession, refresh `ZTRealmDirCharDB`, and send `HB:` + `REQ:`.
- `/ztrd join` — Join or rejoin the hidden `ZTRealmDir` channel.
- `/ztrd spotpaste` — Open the floating multi-line `Ctrl+V` modal to paste, verify, and broadcast a full 3,500+ char NIST SP 800-208 LMS signed Spotlight blob (bypasses WoW's 255-char chat box limit).
- `/ztrd spot signed <version>|<expires>|<sigB64>|<entries>` — Verify a NIST SP 800-208 LMS signed Spotlight blob locally, apply Spotlights, and broadcast via chunked `SPOTSC:` (also available via `/ztrd spotpaste` or the Admin Hub).
- `/ztrd spot main <1-3> <player> <prof> [top | note]` — *(Shard Admin only)* Set & broadcast a Main Spotlight.
- `/ztrd spot prof <prof> <player> [note]` — *(Shard Admin only)* Set & broadcast a Per-Profession Spotlight.
- `/ztrd spot new <recipe1, recipe2>` — *(Shard Admin only)* Set & broadcast New Recipes Spotlight.
- `/ztrd spot broadcast` — *(Shard Admin only)* Broadcast current structured spotlights.

## Verification
```bash
for f in Config.lua Crypto.lua RecipesCatalog.lua Connectors.lua Snapshot.lua Sync.lua Services.lua Tips.lua UI_Widgets.lua UI_Main.lua UI_Panels.lua; do
  luac -p "$f"
done
luac -p tests/test_zt_realm_dir.lua
lua tests/test_zt_realm_dir.lua
```
