# NodoArmory

<img src="docs/logo.jpg" alt="NodoArmory" width="160" align="right">

[![Release](https://img.shields.io/github/v/release/schweigerchristian/wow-forever-nodoarmory)](../../releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![WoW Forever](https://img.shields.io/badge/WoW%20Forever-16001-orange)

Gear and enchant guide right on your character frame for **WoW Forever** (Interface 16001) – for every class and spec.

![Items](docs/items.png)

- Right-click a slot on the character frame: every item of your spec's gear list for that slot, best first, compared with what you wear
- Source per item (boss, quest, profession …), a click opens it in Forever Dungeon Journal or AtlasLoot
- Crafted items with recipe status and materials (what you have, what it costs)
- Enchants tab: every enchant, arcanum and armor kit with stats, source and cost; BiS and best value per gold marked
- **While levelling:** the upgrades you can get now or soon - drops, quest rewards, vendor and crafted items from ForeverDB up to your level + *Max. levels above me* (default +10), only what your class can use and what beats your gear
- **Random suffixes** ("… of the Owl"): learned from tooltips, bags, loot and the auction house scan; each variant is listed with its own stats and scan price
- **Upgrades here:** a side tab at the bottom of the character frame lists every upgrade in the dungeon, raid or zone you are in, from all slots, with the boss, quest or vendor
- Loot window and roll frames: the stat changes next to items that would be an upgrade
- Optional: a green arrow on items in your bags that would be an upgrade now (off by default)
- **Own auction house scan:** a "NodoArmory Scan" button at the auction house reads every listing (lowest price and quantity per item, 14-day history)
- AH prices from the newest of that scan, Goonberg Terminal (incl. Goonberg Data) and MarketSync
- **Gearscore** as an extra indicator for every spec: total bottom right on the character frame, a GS column with the change against what you wear, and in the tooltip. Same formula as TacoTip, so the numbers match (`/na gs` turns it off)
- Pre-BiS badges on the character frame (the guides' best in slot before raids), a comparison line on item tooltips

![Enchants](docs/enchants.png)

![Craft or buy](docs/craft-or-buy.png)

## Requirements

- **[ForeverDB](https://www.curseforge.com/wow/addons/forever-db)** (forever-db) - where items come from. The CurseForge app installs it with NodoArmory. It loads only when NodoArmory needs it. Note: ForeverDB includes a collector that records data the database is missing and shares it; `/dbc off` turns it off.
- Optional: Forever Dungeon Journal and AtlasLoot Classic (source links, and places ForeverDB doesn't know yet), Goonberg Terminal / MarketSync (more AH prices)

## Install

**Release zip:** download `NodoArmory-x.y.z.zip` from the [latest release](../../releases/latest) and extract it into
`World of Warcraft\_forever_\Interface\AddOns\`.

**Git:** clone straight into the AddOns folder. The folder must be named `NodoArmory`:

```
cd "World of Warcraft\_forever_\Interface\AddOns"
git clone https://github.com/schweigerchristian/wow-forever-nodoarmory.git NodoArmory
```

## Settings

Options → AddOns → NodoArmory, or the gear button in the window: spec, scale, max. levels above me (levelling), Gearscore, Gearscore in tooltips, upgrade arrows in bags, tooltip line, badges, right-click, scan button.

## Commands

| Command | Action |
| --- | --- |
| `/na` | Show / hide the window |
| `/na scan` | Scan the auction house (auction house open; same as the Scan button) |
| `/na scanbutton` | Scan button at the auction house on / off |
| `/na gs` | Gearscore on / off |
| `/na tooltip` | Comparison line on item tooltips on / off |
| `/na scale 1.2` | Window scale (0.6 – 1.6), also in the settings |

## Data

The gear and enchant lists (`NodoArmory_GuideRoles.lua`, `NodoArmory_EnchantsRoles.lua`) are generated from the WoW Forever class guides on Wowhead and the game's item and spell data. Treat them as a starting point.

Where items drop, which quest rewards them and who sells them comes from ForeverDB at runtime; NodoArmory ships none of that data.

## License

MIT © Nodormi

## Credits

The Gearscore formula and its constants follow [TacoTip](https://www.curseforge.com/wow/addons/tacotip-gearscore) (GearScoreLite formula), MIT License, Copyright (C) kebabstorm (original TacoTip), Copyright (C) 2026 AcidBomb. Item sources come from [ForeverDB](https://www.curseforge.com/wow/addons/forever-db) at runtime.
