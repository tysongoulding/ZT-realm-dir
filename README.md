# ZT-realm-dir

**Professions & Services Directory for World of Warcraft: Forever (`Interface: 16001`)**

`ZT-realm-dir` (`/ztrd`) is an in-game directory addon that catalogs every crafting recipe and player service on your WoW: Forever realm and faction.

- **The problem:** Finding someone who knows a specific recipe, specialization, dungeon key, portal, summon, or role-for-hire normally requires watching or repeating requests in Trade/LFG chat, with no persistent way to see who offers what when they aren't actively advertising.
- **How it solves it:** The addon ships with the full WoW: Forever crafting catalog (**2,376 recipes** and **149 specialization-locked recipes** from Build `1.60.1.71619`) plus **12 searchable service categories**. When players open a profession window or list a service, their character caches it locally and shares compact deltas quietly in the background over hidden addon comms (`GUILD`, `PARTY`/`RAID`, and a silent faction channel) with peer-to-peer relay so the directory stays populated across the realm without chat spam.

---

## Install

### Option 1 — Download Release Zip (Recommended)
1. Download `ZT-realm-dir-v*.zip` from the [Latest Release](https://github.com/tysongoulding/ZT-realm-dir/releases/latest).
2. Extract the `ZT-realm-dir` folder into your WoW: Forever AddOns directory:
   ```text
   <WoW Folder>\_forever_\Interface\AddOns\ZT-realm-dir
   ```
3. Launch (or restart) WoW: Forever and type `/ztrd`.

### Option 2 — Git Clone (Easy Updates)
```powershell
git clone https://github.com/tysongoulding/ZT-realm-dir.git "<WoW Folder>\_forever_\Interface\AddOns\ZT-realm-dir"
```
Update later with:
```powershell
git -C "<WoW Folder>\_forever_\Interface\AddOns\ZT-realm-dir" pull
```
*(If an update adds new `.tga` icon files under `Media\Icons\`, restart the WoW client rather than just `/reload`.)*

---

## Features

### Professions Directory (`Professions` Tab)
- **Complete WoW: Forever Catalog (`2,376` recipes across 7 crafting professions):** Alchemy (`196`), Blacksmithing (`487`), Enchanting (`261`), Engineering (`276`), Leatherworking (`571`), Tailoring (`453`), and Cooking (`132`).
- **Sky-Blue & Amber Lucide Icons + Full-Name Tooltips:** Recipe rows, detail headers, and `New Recipes` cards display compact 64x64 RGBA Lucide icons (`Media/Icons/*.tga`) — sky blue for the base profession and warm amber for specialization locks. Hovering any recipe displays the native `GameTooltip` plus both icons alongside the full profession and specialization names.
- **Unified Search & Filtering:** Search by **All**, **Recipes**, **Players**, or **Crafting Materials** (supports both full names like `armorsmith` / `tribal` and shorthand codes like `bs`, `as`, `lw`, `tr`, `gn`, `gb`), plus **Level Range (`1–60`)**, **Quality (`Legendary`–`Common`)**, **Online Only**, and **Sort** (`Online First`, `Closest`, `A-Z`).
- **Live Crafter Presence & One-Click Whisper:** Online crafters show a green dot and distance (`Same Zone (X%)` or zone name) with **Right-Click to whisper**; offline crafters remain visible in muted grey. WoW: Forever first-name/surname variants are automatically deduplicated.
- **Reagent Tiles, Item Links & Auctionator Connector (`OptionalDeps: Auctionator`):** Selected recipes display a 2-column reagent icon grid with live `have/need` bag counts, Shift-click links, active Auctionator `To Craft:` / `Profit:` pricing, and a bottom **Create Auctionator Shopping List** button.
- **Automatic Profession Scanning (`My Profs:`):** Opening any profession window (`C_TradeSkillUI` / `ProfessionsFrame` or legacy TradeSkill/Craft) automatically scans learned recipes into `ZTRealmDirCharDB` and re-hydrates on login.

### Services Hub (`Services` Tab)
Switch between **`Professions`** and **`Services`** at the top of the left sidebar:
- **12 Service Categories:** `Dungeons`, `Raids`, `Portals`, `Water (55)`, `Summons`, `Keys`, `Lockpicking`, `World Buffs`, `Quests & Mounts`, `Boosts & Carries`, `Cooldowns`, and `Escorts & Guard`.
- **Role & Live Filters:** Filter by **`Role: All / Tank / Healer / DPS`**, `Online Only`, `Sort`, and free-text search across title, category, player, fee, note, or zone.
- **`+ List My Service` with 1-Click Presets:** Pick a category, click a preset chip (e.g., *Tank for Hire*, *DM North Library / Tribute*, *Summon: DM North*, *UBRS Seal of Ascension*, *Portal: Orgrimmar*), set a fee/note, and publish. Listings persist per character in `ZTRealmDirCharDB.myServices` and sync automatically on login.

### Scalable Peer-to-Peer Sync & Privacy
- **Background Comms, Zero Chat Spam:** Syncs over `GUILD`, `PARTY`/`RAID`, and an auto-silenced `ZTRealmDir` channel (stripped from chat frames with join/leave/notice filters) using addon prefix `ZTRDIR` and strictly `<= 200`-byte rate-limited packets.
- **`Player A -> Player B -> Player C` Transitive Relay:** Newly logged-in players send one `DREQ:` packet; online peers use Trickle backoff + `DCLAIM:` suppression so **1 peer** privately whispers cached Base62-compressed (`CREC:`) crafters, service listings (`SVC:`), and verified Spotlights (`SPOTSC:`) without flooding large realms. Heartbeat intervals adapt automatically (`300s` / `600s` / `900s`) based on active peer count.
- **Persistent Local-Only Trade Chat Discovery:** Passively captures crafting links posted in Trade chat for your local directory (`Seen in Trade` -> `Offline (Trade)` after 20m). Never relayed to other players or exported.
- **8 Isolated Shards:** Separate storage per `ServerType x Faction` (`Normal`, `PvP`, `RP`, `Hardcore` x `Alliance`, `Horde`).
- **Private Tip & Creation Ledger (`/ztrd tips`):** Tracks per-character items crafted and tips received across 1-trade/2-trade crafts, Slot 7 enchants, spikes/kits, services, and mail CoD.
- **Post-Quantum Signed Spotlights (Spotlights Only):** Curated Spotlights (Main `#1–#3`, Per-Profession, Per-Service, New Recipes) are protected by pure-Lua **NIST SP 800-208 / RFC 8554 LMS** (`LMS_SHA256_M32_H10` + `LMOTS_SHA256_N32_W4`) signatures (`NS.REQUIRE_SIGNED_SPOTLIGHTS = true`), enabling 24/7 zero-trust peer relay without spoofing. Regular professions, services, and heartbeats remain open and frictionless.

---

## Profession & Specialization Icons

| Profession (Sky Blue) | Icon | Search Code | Specializations (Amber) | Icon | Search Code |
|---|---|---|---|---|---|
| Alchemy | `flask-conical` | `alc` | — | — | — |
| Blacksmithing | `anvil` | `bs` | Armorsmith / Weaponsmith / Master Axesmith / Master Hammersmith / Master Swordsmith | `shield` / `swords` / `axe` / `hammer` / `sword` | `as` / `ws` / `axe` / `ham` / `swd` |
| Enchanting | `sparkles` | `enc` | — | — | — |
| Engineering | `cog` | `eng` | Gnomish Engineering / Goblin Engineering | `wrench` / `bomb` | `gn` / `gb` |
| Leatherworking | `paw-print` | `lw` | Dragonscale / Elemental / Tribal Leatherworking | `flame` / `zap` / `feather` | `ds` / `el` / `tr` |
| Tailoring | `scissors` | `tail` | — | — | — |
| Cooking | `chef-hat` | `cook` | — | — | — |

---

## Slash Commands

All commands work with `/ztrealmdir`, `/ztrd`, and `/rd` (plus legacy aliases `/profdir`, `/pd`):

| Command | Action |
|---|---|
| `/ztrd` | Toggle the ZT-realm-dir window |
| `/ztrd services` | Open directly to the Services Hub |
| `/ztrd service <cat> \| <title> [\| <role> \| <fee> [\| <note>]]` | Publish a service listing |
| `/ztrd unservice <id or title>` | Remove one of your active services |
| `/ztrd tips` | Open your private Tips & Creations tracker |
| `/ztrd settings` | Open Settings (Auctionator connector, tooltips, minimap, sync) |
| `/ztrd link <link or name> [prof: <Prof>] [mats: <mat xN, ...>]` | Manually link a recipe into your character catalog |
| `/ztrd unlink <name>` | Remove a manually linked recipe |
| `/ztrd scan` | Scan open profession window and trigger sync |
| `/ztrd debug` | Print live API, shard, profession, and scan diagnostics |
| `/ztrd join` | Join or rejoin the silent `ZTRealmDir` channel |
| `/ztrd spotpaste` | Open multi-line modal to paste, verify, and broadcast a NIST LMS signed Spotlight blob |

---

## Project Layout & Verification

```text
ZT-realm-dir/
├── ZT-realm-dir.toc
├── Config.lua           # Shards, Lucide icon & spec registry, normalization, PQC public key
├── Crypto.lua           # Pure-Lua 5.1 SHA-256 & NIST SP 800-208 / RFC 8554 LMS verifier
├── RecipesCatalog.lua   # WoW: Forever 1.60.1.71619 catalog (2,376 recipes, 149 DB2 specs)
├── Connectors.lua       # Auctionator API v1 pricing/shopping lists & native GameTooltip hooks
├── Snapshot.lua         # FNV-1a signed external snapshot import/export
├── Sync.lua             # TradeSkill/ProfessionsFrame scanner, Base62 CREC, Trickle/DCLAIM P2P
├── Services.lua         # 12 service categories, presets, SVC/SVCD codec & relay
├── Tips.lua             # Per-character craft/tip ledger & private admin WHISPER telemetry
├── UI_Widgets.lua       # Dark-slate + gold theme, sleek yellow scrollbars, minimap button
├── UI_Main.lua          # 3-column Professions & Services Hub, virtual scrolling, search index
├── UI_Panels.lua        # Settings, Tips, Link Recipe, List Service, Admin & SpotPaste panels
├── Media/
│   ├── Icon.tga         # Addon & minimap icon (64x64 RGBA)
│   └── Icons/*.tga      # 17 pre-tinted Lucide profession & specialization icons (64x64 RGBA)
└── tests/
    └── test_zt_realm_dir.lua
```

Run the full Lua 5.1 syntax, ASCII, and unit test suite locally:
```bash
for f in Config.lua Crypto.lua RecipesCatalog.lua Connectors.lua Snapshot.lua Sync.lua Services.lua Tips.lua UI_Widgets.lua UI_Main.lua UI_Panels.lua tests/test_zt_realm_dir.lua; do
  luac -p "$f"
done
lua tests/test_zt_realm_dir.lua
```
