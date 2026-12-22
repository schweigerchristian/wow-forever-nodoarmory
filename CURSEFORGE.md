Gear and enchant guide right on your character frame for **WoW Forever** – for every class and spec.

![Items](https://raw.githubusercontent.com/schweigerchristian/wow-forever-nodoarmory/main/docs/items.png)

## Features

- **Upgrades per slot:** right-click a slot on the character frame to see the items that fit it, best first, compared with what you wear (stat differences per column) - at level 60 your spec's gear list from the class guides
- **While levelling:** the upgrades you can get now or soon - drops, quest rewards, vendor and crafted items from ForeverDB up to your level + a few levels (setting *Max. levels above me*, default +10), only what your class can use and what beats your gear
- **Your role's stats:** healer, caster, melee, hunter and tank columns and weights – choose the spec in the settings (gear button)
- **Where it drops:** source icon per item (boss, quest, profession, world drop …); a click opens it in *Forever Dungeon Journal* or *AtlasLoot*
- **Crafted items:** profession, whether you know the recipe, the materials with what you have and what they cost
- **Enchants tab:** every enchant, arcanum and armor kit for the slot with its stats, source and cost; BiS and best value per gold are marked, the one on your item is framed
- **Craft or buy:** armor kits, spikes, counterweights and scopes show the AH price and the materials to make them
- **Own auction house scan:** the *NodoArmory Scan* button at the auction house reads every listing - lowest price and quantity of each item
- **AH prices** from whichever is newest: that scan, *Goonberg Terminal* (incl. *Goonberg Data*'s daily Blizzard prices) or *MarketSync*
- **Upgrades here:** a side tab at the bottom of the character frame shows every upgrade you can get in the dungeon, raid or zone you are in - from all slots, best gain first, with the boss (and drop chance), quest or vendor
- **Loot and rolls:** items that would be an upgrade show the stat changes right next to them in the loot window and the roll frames
- **Gearscore** on top, for every spec: total bottom right on the character frame, a *GS* column with the change against what you wear, and in the tooltip. Same formula as TacoTip, so the numbers match
- **Badges** on the character frame: see at a glance which of your items are already pre-raid best in slot (*Pre-BiS*, as the class guides rate them; from level 50)
- **Tooltips:** a comparison line on every item, and "Enchanted:" set apart in gold

![Enchants](https://raw.githubusercontent.com/schweigerchristian/wow-forever-nodoarmory/main/docs/enchants.png)

![Craft or buy](https://raw.githubusercontent.com/schweigerchristian/wow-forever-nodoarmory/main/docs/craft-or-buy.png)

## Requirements

- **ForeverDB** (forever-db) - where items come from; installed automatically by the CurseForge app, loaded only when NodoArmory needs it. ForeverDB includes a collector that records data the database is missing and shares it - `/dbc off` turns it off.
- Optional: *Forever Dungeon Journal* and *AtlasLoot Classic* fill in places ForeverDB doesn't know yet; *Goonberg Terminal* or *MarketSync* for more AH prices.

## Settings

Options → AddOns → NodoArmory, or the gear button in the window: spec, scale, max. levels above me (levelling), Gearscore, Gearscore in tooltips, tooltip line, badges, right-click, scan button.

## Commands

| Command | Action |
| --- | --- |
| `/na` | Show / hide the window |
| `/na scan` | Scan the auction house (auction house open; same as the Scan button) |
| `/na scanbutton` | Scan button at the auction house on / off |
| `/na gs` | Gearscore on / off |
| `/na tooltip` | Comparison line on item tooltips on / off |
| `/na scale 1.2` | Window scale (0.6 – 1.6), also in the settings |

## In the window

| Click | Action |
| --- | --- |
| Source icon | Open the source in Dungeon Journal / AtlasLoot |
| Item / enchant icon | Wowhead link to copy |
| Shift-click | Link the item in chat |
| Ctrl-click | Try it on |

## Notes

The gear and enchant lists are built from the WoW Forever class guides on Wowhead and the item and spell data of the game. Treat them as a starting point, not as the law – your raid and your playstyle decide. Item sources come from ForeverDB.

What changed in each version is in the file changelog.

## Feedback

Found a bug or have an idea? Leave a comment on this page or open an issue on [GitHub](https://github.com/schweigerchristian/wow-forever-nodoarmory/issues), where you also find the source code.

## Credits

The Gearscore formula and its constants follow [TacoTip](https://www.curseforge.com/wow/addons/tacotip-gearscore) (GearScoreLite formula, MIT License, © kebabstorm, © 2026 AcidBomb). Item sources come from [ForeverDB](https://www.curseforge.com/wow/addons/forever-db) (forever-db by Fatedfr).

## License

MIT © Nodormi
