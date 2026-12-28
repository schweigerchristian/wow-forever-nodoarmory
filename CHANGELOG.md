# Changelog

## 0.14.0

- Random suffixes ("… of the Owl"): NodoArmory learns the variants of an item from tooltips, your bags, loot and the auction house scan, and lists each one with its own stats and, from the scan, its own AH price
- Levelling: quest rewards count from the level at which you can take the quest, so they no longer show up too early
- New setting "Upgrade arrows in bags" (off by default): a green arrow on items in your bags that would be an upgrade for you now

## 0.13.3

- "BoP" in gold at the top right of an item's icon when it binds on pickup - you can't buy it on the AH (e.g. crafted items of a profession you don't have)

## 0.13.2

- Levelling: items without a required level (e.g. the tier 0.5 sets) no longer show up at every level; they count from their item level - 5
- The same for new Forever items listed as level 1 although their item level is far higher (e.g. Greatflank Flayer)

## 0.13.1

- Spelled "Gearscore" everywhere (window, tooltips, settings, chat)

## 0.13.0

- Levelling: below level 60 every slot also lists the upgrades you can get now or soon - drops, quest rewards, vendor and crafted items from ForeverDB, up to your level + "Max. levels above me" (setting, default +10), only what your class can use and only what beats your gear. The "Upgrades here" tab uses them too
- The class guides' end-game items only show once they are within that level range; Pre-BiS badges and ranks from level 50

## 0.12.1

- Item tooltips: "Gearscore: 123" in white right below the enchant (without an enchant: in the same place, before durability)
- New setting "Gearscore in tooltips" to turn that line off; "Gearscore" turns it off everywhere

## 0.12.0

- Own auction house scan: a **NodoArmory Scan** button below the auction house window (or `/na scan`) reads every listing - lowest price and quantity per item, with a 14-day history per realm and faction. No other addon needed for AH prices any more
- Prices: the newest of the own scan, Goonberg Terminal (incl. Goonberg Data) and MarketSync
- `/na scanbutton` hides or shows the Scan button; closing the auction house stops a running scan
- Recipes: NodoArmory now notes which recipes you know when you open a profession window (any client language). Crafted items show "recipe known", "recipe missing" (with the recipe's AH price), "not your profession", or a hint to open the profession window once
- The guides' "BiS" is now shown as **Pre-BiS**: the guides rate dungeon and crafted gear, raid items from the item search (Hyjal Summit, Barrow Deeps …) can be better
- Gearscore as an extra, spec-independent indicator: total bottom right on the character frame (hover: average item level), a **GS** column in the slot list (change against what you wear) and in the tooltip comparison. Same formula as TacoTip (GearScoreLite, Forever colour bands), so the numbers match. `/na gs` turns it off
- Settings in Blizzard's options (Options → AddOns → NodoArmory, or the gear button): spec, scale, Gearscore, tooltip line, badges, right-click, scan button. The spec menu is gone
- Fix: the Enchants tab failed in combat (the client hands out your spirit as a secret value there); the last readable value is used

## 0.11.0

- New side tab at the bottom of the character frame: **Upgrades here** - every upgrade you can get in the dungeon, raid or zone you are in, from all slots, best gain first, with the boss, quest or vendor
- Loot window and roll frames: items that would be an upgrade show the stat changes next to them ("+44 Heal +18 Int -9 Spi"), BiS marked
- Item sources now come from **ForeverDB** (forever-db, required): drops with chance, quests and vendors, matched by IDs, so it works in every client language. Forever Dungeon Journal and AtlasLoot fill in where ForeverDB knows no place
- Slot view: the source line uses that data too (e.g. King's Covenant: Valdrus Blackthorne, The Wild King, Hyjal Summit instead of "world drop")
- Fixes: missing material names are loaded, no doubled "World drop", the footer no longer overlaps

## 0.10.0

First public release.

- Gear guide for every class and spec (healer, caster, melee, hunter, tank columns and weights); items of the other faction are left out
- New window layout: large item icon with tooltip, source icon (opens Forever Dungeon Journal / AtlasLoot), level, stat columns and AH price per row, source and recipe details below
- What you wear (and the enchant on it) is pinned on top and never scrolls; the row of your item is framed
- Enchants tab for every role: all enchants, arcana and armor kits with stats, source and cost, BiS and best value marked
- Armor kits, spikes, counterweights and scopes: "Buy it" (AH) and "Craft it" (materials, recipe known or not) in the tooltip
- AH prices from the newest of NodoLink, Goonberg Terminal (incl. Goonberg Data) and MarketSync
- Tabs in quest log style
- Item tooltips: an empty line around "Enchanted:", the word in gold
