-- NodoArmory: "Enchants" tab of a slot. Every enchant, arcanum and armor kit that gives a healer
-- something on that slot, with reagents and prices from the last auction house scan.
--   BiS        = most healing-equivalent, whatever it costs (utility-only slot: Wowhead's pick)
--   Best value = most healing-equivalent per gold (complete prices first)
-- Recipes, reagents and enchant ids: Wowhead WoW Forever, patch 1.60.1. "Wowhead guide" line:
-- "Restoration Shaman Enchants & Consumables - WoW: Forever". Weights are estimates that follow
-- Wowhead's stat priority (healing > crit > haste > Intellect > Spirit > mp5).
local _, ns = ...
local guidePick -- below

local FEE = 0   -- pseudo item id: gold fee to a quest giver

ns.ENCHANT_WEIGHTS = { heal = 1, int = 0.7, spi = 0.3, mp5 = 2.5, crit = 12, haste = 10, mana = 0.7 / 15 }
ns.INSIGHT_UPTIME = 0.2   -- Insight: +100% Spirit, about 20% of the time (Wowhead guide)

-- s = slot key: "1".."17" inventory slot, "2h" two-hand weapons, "shield", "arc" head+legs,
-- "kit" chest/legs/hands/feet, "3" shoulders. av = false: not obtainable in WoW: Forever.
local L = {
{s="5",n="Enchant Chest - Minor Intellect",e="+2 Intellect",st={int=2},m={{10938,1}},src="Vendor",ench=24,wh="spell=7443"},
{s="9",n="Enchant Bracer - Minor Spirit",e="+3 Spirit",st={spi=3},m={{10938,1}},src="Drop / Fishing / Treasure",ench=243,wh="spell=7766"},
{s="5",n="Enchant Chest - Lesser Intellect",e="+3 Intellect",st={int=3},m={{10938,2}},src="Drop",ench=246,wh="spell=7776"},
{s="2h",n="Enchant 2H Weapon - Lesser Intellect",e="+5 Intellect",st={int=5},m={{10938,4}},src="Vendor",ench=723,wh="spell=7793"},
{s="9",n="Enchant Bracer - Lesser Spirit",e="+4 Spirit",st={spi=4},m={{10998,1}},src="Drop",ench=8203,wh="spell=7859"},
{s="2h",n="Enchant 2H Weapon - Lesser Spirit",e="+5 Spirit",st={spi=5},m={{10998,1},{10940,3}},src="Drop",ench=851,wh="spell=13380"},
{s="shield",n="Enchant Shield - Lesser Spirit",e="+3 Spirit",st={spi=3},m={{10998,1},{10940,2}},src="Trainer",ench=255,wh="spell=13485"},
{s="5",n="Enchant Chest - Intellect",e="+4 Intellect",st={int=4},m={{11082,1}},src="Trainer",ench=843,wh="spell=13607"},
{s="9",n="Enchant Bracer - Lesser Intellect",e="+3 Intellect",st={int=3},m={{11082,1}},src="Trainer",ench=8734,wh="spell=13622"},
{s="5",n="Enchant Chest - Minor Stats",e="+1 all stats",st={int=1,spi=1},m={{10998,1},{11083,1},{11084,1}},src="Trainer",ench=847,wh="spell=13626"},
{s="9",n="Enchant Bracer - Spirit",e="+5 Spirit",st={spi=5},m={{11134,1}},src="Trainer",ench=851,wh="spell=13642"},
{s="shield",n="Enchant Shield - Spirit",e="+5 Spirit",st={spi=5},m={{11134,1},{11137,1}},src="Trainer",wh="spell=13659"},
{s="5",n="Enchant Chest - Greater Intellect",e="+6 Intellect",st={int=6},m={{11134,1}},src="Trainer",wh="spell=13663"},
{s="8",n="Enchant Boots - Lesser Spirit",e="+4 Spirit",st={spi=4},m={{11134,2}},src="Drop",wh="spell=13687"},
{s="5",n="Enchant Chest - Lesser Stats",e="+2 all stats",st={int=2,spi=2},m={{11135,1},{11137,1},{11139,1}},src="Trainer",wh="spell=13700"},
{s="15",n="Enchant Cloak - Greater Defense",e="+60 armor",m={{11137,1}},src="Trainer",wh="spell=13746"},
{s="9",n="Enchant Bracer - Intellect",e="+5 Intellect",st={int=5},m={{11174,1}},src="Trainer",wh="spell=13822"},
{s="9",n="Enchant Bracer - Greater Spirit",e="+7 Spirit",st={spi=7},m={{11174,1},{11137,1}},src="Drop / Fishing",wh="spell=13846"},
{s="8",n="Enchant Boots - Minor Speed",e="+4% movement speed",m={{11177,1},{7909,1},{11174,1}},src="Trainer",wh="spell=13890"},
{s="shield",n="Enchant Shield - Greater Spirit",e="+7 Spirit",st={spi=7},m={{11174,2},{11176,1}},src="Trainer",wh="spell=13905"},
{s="5",n="Enchant Chest - Superior Intellect",e="+8 Intellect",st={int=8},m={{11175,1}},src="Trainer",wh="spell=13917"},
{s="5",n="Enchant Chest - Stats",e="+3 all stats",st={int=3,spi=3},m={{11178,1},{11176,1},{11175,1}},src="Trainer",wh="spell=13941"},
{s="10",n="Enchant Gloves - Minor Haste",e="+1% attack and casting speed",st={haste=1},m={{11178,1},{8153,1}},src="Trainer",wh="spell=13948"},
{s="9",n="Enchant Bracer - Greater Intellect",e="+7 Intellect",st={int=7},m={{16202,2}},src="Drop",wh="spell=20008"},
{s="9",n="Enchant Bracer - Superior Spirit",e="+9 Spirit",st={spi=9},m={{16202,2},{11176,7}},src="Drop",wh="spell=20009"},
{s="15",n="Enchant Cloak - Greater Resistance",e="+5 all resistances",m={{16202,1},{7077,1},{7075,1},{7079,1},{7081,1},{7972,1}},src="Drop",ench=1888,wh="spell=20014"},
{s="15",n="Enchant Cloak - Superior Defense",e="+70 armor",m={{16204,8}},src="Drop / Vendor",ench=1889,wh="spell=20015"},
{s="shield",n="Enchant Shield - Superior Spirit",e="+9 Spirit",st={spi=9},m={{16203,2},{16204,4}},src="Drop",ench=1890,wh="spell=20016"},
{s="shield",n="Enchant Shield - Greater Stamina",e="+9 Stamina",m={{11176,6}},src="Vendor",ench=1886,wh="spell=20017"},
{s="8",n="Enchant Boots - Spirit",e="+5 Spirit",st={spi=5},m={{16203,2},{16202,1}},src="Drop / Fishing",ench=851,wh="spell=20024"},
{s="5",n="Enchant Chest - Greater Stats",e="+4 all stats",st={int=4,spi=4},m={{14344,4},{16204,15},{16203,10}},src="Drop",ench=1891,wh="spell=20025"},
{s="5",n="Enchant Chest - Major Intellect",e="+10 Intellect",st={int=10},m={{16203,3},{14343,1}},src="Drop",ench=1893,wh="spell=20028"},
{s="2h",n="Enchant 2H Weapon - Major Spirit",e="+9 Spirit",st={spi=9},m={{16203,12},{14344,2}},src="Drop",wh="spell=20035"},
{s="2h",n="Enchant 2H Weapon - Major Intellect",e="+9 Intellect",st={int=9},m={{16203,12},{14344,2}},src="Drop",wh="spell=20036"},
{s="16",n="Enchant Weapon - Healing Power",e="+55 healing, +19 spell damage",st={heal=55},m={{14344,4},{16203,8},{12803,6},{7080,6},{12811,1}},src="Drop",ench=2505,wh="spell=22750"},
{s="9",n="Enchant Bracer - Mana Regeneration",e="+4 mana per 5 sec",st={mp5=4},m={{16204,16},{16203,4},{7080,2}},src="Vendor",ench=2565,wh="spell=23801"},
{s="9",n="Enchant Bracer - Healing Power",e="+24 healing, +8 spell damage",st={heal=24},m={{14344,2},{16204,20},{16203,4},{12803,6}},src="Vendor",ench=2566,wh="spell=23802"},
{s="16",n="Enchant Weapon - Mighty Spirit",e="+22 Spirit",st={spi=22},m={{14344,10},{16203,8},{16204,15}},src="Vendor",wh="spell=23803"},
{s="16",n="Enchant Weapon - Mighty Intellect",e="+22 Intellect",st={int=22},m={{14344,15},{16203,12},{16204,20}},src="Vendor",ench=2568,wh="spell=23804"},
{s="10",n="Enchant Gloves - Healing Power",e="+35 healing, +12 spell damage",st={heal=35},m={{20725,3},{14344,8},{12811,1}},src="Drop",av=false,why="Formula drops in Ahn'Qiraj - not in WoW: Forever yet (Wowhead guide)",ench=2617,wh="spell=25079"},
{s="17",n="Enchant Off-Hand - Superior Intellect",e="+9 Intellect",st={int=9},m={{20725,2},{16204,18},{7082,2}},src="Quest",ench=7659,wh="spell=1219577"},
{s="17",n="Enchant Off-Hand - Excellent Spirit",e="+12 Spirit",st={spi=12},m={{20725,2},{16204,18},{7080,2}},src="Quest",ench=7660,wh="spell=1219578"},
{s="17",n="Enchant Off-Hand - Wisdom",e="+6 Intellect, +5 Spirit",st={int=6,spi=5},m={{14344,6},{16204,18},{7082,1},{7080,1}},src="Vendor",ench=7661,wh="spell=1219579"},
{s="2h",n="Enchant 2H Weapon - Spellblasting",e="+65 spell power",st={heal=65},m={{20725,3},{16204,24},{12938,1},{8831,6}},src="Vendor",wh="spell=1219580"},
{s="shield",n="Enchant Shield - Excellent Stamina",e="+12 Stamina",m={{14344,6},{16204,18},{7076,2}},src="Quest",ench=7663,wh="spell=1219581"},
{s="shield",n="Enchant Shield - Critical Strike",e="+1% critical strike chance",st={crit=1},m={{14344,5},{16204,15},{12938,1}},src="Quest",ench=7664,wh="spell=1220623"},
{s="9",n="Enchant Bracer - Greater Spellpower",e="+16 spell power",st={heal=16},m={{16203,3},{16204,9},{12808,12},{8831,2}},src="Vendor",wh="spell=1220624"},
{s="16",n="Enchant Weapon - Grand Sorcerer",e="Chance on spellcast: 350-450 mana and +70 spell power for 20 sec",m={{14344,6},{12811,3},{20725,2},{12938,1}},src="none",av=false,why="No source in WoW: Forever",ench=7942,wh="spell=1231164"},
{s="9",n="Enchant Bracer - Minor Intellect",e="+3 Intellect",st={int=3},m={{10938,1}},src="Drop",wh="spell=1248458"},
{s="9",n="Enchant Bracer - Minor Healing Power",e="+8 healing, +3 spell damage",st={heal=8},m={{10938,2}},src="Drop",wh="spell=1248459"},
{s="9",n="Enchant Bracer - Lesser Healing Power",e="+16 healing, +6 spell damage",st={heal=16},m={{11134,2}},src="Quest / Vendor",ench=8209,wh="spell=1248498"},
{s="2h",n="Enchant 2H Weapon - Mighty Spell Power",e="+55 healing and spell damage",st={heal=55},m={{248819,2},{16203,6},{7076,4},{12808,4},{20725,2},{248820,2}},src="Vendor",wh="spell=1248607"},
{s="2h",n="Enchant 2H Weapon - Mighty Healing Power",e="+100 healing, +34 spell damage",st={heal=100},m={{248819,4},{16203,6},{249726,4},{249274,4},{20725,4},{248820,4}},src="Vendor",ench=8212,wh="spell=1248636"},
{s="9",n="Enchant Bracer - Superior Intellect",e="+9 Intellect",st={int=9},m={{16203,10}},src="Vendor",wh="spell=1248661"},
{s="16",n="Enchant Weapon - Insight",e="Chance on spellcast: +100% Spirit for 10 sec (about 20% uptime)",insight=true,m={{10940,10},{11084,4},{11082,4},{249391,4},{249399,4}},src="Vendor",ench=8216,wh="spell=1248757"},
{s="2",n="Enchant Necklace - Spell Power",e="+6 healing and spell damage",st={heal=6},m={{11175,5},{11178,2},{11176,8},{249409,2},{249430,2}},src="Vendor",ench=8218,wh="spell=1249057"},
{s="2",n="Enchant Necklace - Healing Power",e="+11 healing, +4 spell damage",st={heal=11},m={{11175,3},{11178,2},{11176,4},{249391,4},{249424,4}},src="Vendor (needs Friendly reputation)",ench=8219,wh="spell=1249058"},
{s="8",n="Enchant Boots - Speed",e="+8% movement speed",m={{11178,2},{11176,8},{11175,2},{12361,1}},src="Vendor",ench=8737,wh="spell=1328948"},
{s="arc",k="Arcanum",n="Arcanum of Focus",e="+8 healing and spell damage",st={heal=8},m={{18333,1},{18335,1},{14344,4},{12753,2}},src="Libram of Focus - quest at Lorekeeper Lydros, Dire Maul",ench=2544,wh="item=18330"},
{s="arc",k="Arcanum",n="Arcanum of Rapidity",e="+1% haste",st={haste=1},m={},src="Libram of Rapidity - quest at Lorekeeper Lydros, Dire Maul",wh="item=18329",note="Quest components not priced: see Wowhead."},
{s="arc",k="Arcanum",n="Lesser Arcanum of Voracity (Intellect)",e="+8 Intellect",st={int=8},m={{11737,1},{11754,1},{11951,4},{11563,4},{FEE,30}},src="Libram of Voracity - quest",ench=1509,wh="item=11648"},
{s="arc",k="Arcanum",n="Lesser Arcanum of Voracity (Spirit)",e="+8 Spirit",st={spi=8},m={{11737,1},{11754,1},{11951,4},{11563,4},{FEE,30}},src="Libram of Voracity - quest",ench=1510,wh="item=11649"},
{s="arc",k="Arcanum",n="Lesser Arcanum of Rumination",e="+150 mana",st={mana=150},m={{11732,1},{11754,1},{11752,1},{8424,1},{FEE,30}},src="Libram of Rumination - quest",ench=1483,wh="item=11622"},
{s="kit",k="Armor kit",n="Mystic Rugged Armor Kit",e="+6 spell power, +40 armor",st={heal=6},m={{252487,1}},src="Leatherworking / AH",ench=8492,wh="item=252487"},
{s="kit",k="Armor kit",n="Mystic Thick Armor Kit",e="+5 spell power, +32 armor",st={heal=5},m={{252462,1}},src="Leatherworking / AH",wh="item=252462"},
{s="kit",k="Armor kit",n="Mystic Heavy Armor Kit",e="+4 spell power, +24 armor",st={heal=4},m={{252452,1}},src="Leatherworking / AH",wh="item=252452"},
{s="kit",k="Armor kit",n="Mystic Medium Armor Kit",e="+2 spell power, +16 armor",st={heal=2},m={{252436,1}},src="Leatherworking / AH",wh="item=252436"},
{s="3",k="Shoulder",n="Zandalar Signet of Serenity",e="+33 healing",st={heal=33},m={},av=false,why="Needs Exalted with the Zandalar Tribe (Zul'Gurub) - not in WoW: Forever",wh="item=20078"},
{s="3",k="Shoulder",n="Resilience of the Scourge",e="+31 healing, +5 mana per 5 sec",st={heal=31,mp5=5},m={},av=false,why="Drops from Sapphiron (Naxxramas) - not in WoW: Forever",wh="item=23547"},
{s="3",k="Shoulder",n="Zandalar Signet of Mojo",e="+18 healing and spell damage",st={heal=18},m={},av=false,why="Needs Exalted with the Zandalar Tribe (Zul'Gurub) - not in WoW: Forever",wh="item=20076"},
{s="3",k="Shoulder",n="Power of the Scourge",e="+15 healing and spell damage, +1% spell crit",st={heal=15,crit=1},m={},av=false,why="Drops from Sapphiron (Naxxramas) - not in WoW: Forever",wh="item=23545"},
}

-- Wowhead guide pick per slot (shown as a line; BiS for slots without any healing option)
local GUIDE = { [1] = "Arcanum of Focus", [2] = "Enchant Necklace - Healing Power", [5] = "Enchant Chest - Greater Stats",
  [7] = "Arcanum of Focus", [8] = "Enchant Boots - Speed", [9] = "Enchant Bracer - Healing Power",
  [10] = "Mystic Rugged Armor Kit", [15] = "Enchant Cloak - Greater Resistance", [16] = "Enchant Weapon - Insight",
  [17] = "Enchant Off-Hand - Wisdom" }
local GUIDE_2H = "Enchant 2H Weapon - Mighty Healing Power"

local NAMES = { [10938]="Lesser Magic Essence",[10998]="Lesser Astral Essence",[10940]="Strange Dust",[11082]="Greater Astral Essence",
  [11083]="Soul Dust",[11084]="Large Glimmering Shard",[11134]="Lesser Mystic Essence",[11137]="Vision Dust",[11135]="Greater Mystic Essence",
  [11139]="Large Glowing Shard",[11174]="Lesser Nether Essence",[11177]="Small Radiant Shard",[7909]="Aquamarine",[11176]="Dream Dust",
  [11175]="Greater Nether Essence",[11178]="Large Radiant Shard",[8153]="Wildvine",[16202]="Lesser Eternal Essence",[7077]="Heart of Fire",
  [7075]="Core of Earth",[7079]="Globe of Water",[7081]="Breath of Wind",[7972]="Ichor of Undeath",[16204]="Illusion Dust",
  [16203]="Greater Eternal Essence",[14344]="Large Brilliant Shard",[14343]="Small Brilliant Shard",[12803]="Living Essence",
  [7080]="Essence of Water",[12811]="Righteous Orb",[20725]="Nexus Crystal",[7082]="Essence of Air",[12938]="Blood of Heroes",
  [8831]="Purple Lotus",[7076]="Essence of Earth",[12808]="Essence of Undeath",[248819]="Fel Crystal",[248820]="Torbernite",
  [249726]="Azerothium Bar",[249274]="Stranglevine",[249391]="Pyrite",[249399]="Frilled Lichen",[249409]="Cerulean Dye",
  [249430]="Magenta Dye",[249424]="Rosecap",[12361]="Blue Sapphire",[252436]="Mystic Medium Armor Kit",[252452]="Mystic Heavy Armor Kit",
  [252462]="Mystic Thick Armor Kit",[252487]="Mystic Rugged Armor Kit",[18333]="Libram of Focus",[18335]="Pristine Black Diamond",
  [12753]="Skin of Shadow",[11737]="Libram of Voracity",[11754]="Black Diamond",[11951]="Whipper Root Tuber",[11563]="Crystal Force",
  [11732]="Libram of Rumination",[11752]="Black Blood of the Tormented",[8424]="Gizzard Gum" }

-- the healer list plus the enchants for the other roles (NodoArmory_EnchantsRoles.lua): the healer
-- entries get the stats other roles need (Stamina, spell damage ...) from the parsed recipe text
local have = {}
for _, e in ipairs(L) do
  have[e.wh] = true
  local more = ns.ENCHANT_STATS and ns.ENCHANT_STATS[e.wh]
  if more and not e.insight then
    e.st = e.st or {}
    for k, v in pairs(more) do if e.st[k] == nil then e.st[k] = v end end
  end
end
for _, e in ipairs(ns.ENCHANT_EXTRA or {}) do
  if not have[e.wh] then L[#L + 1] = e; have[e.wh] = true end
end

-- key each entry, default kind/availability, roles it is shown to
ns.ENCHANTS = {}
for i, e in ipairs(L) do
  e.key = i
  e.k = e.k or "Enchant"
  e.st = e.st or {}
  if e.av == nil then e.av = true end
  if e.roles then
    local r = {}
    for w in e.roles:gmatch("%a+") do r[w] = true end
    e.roleSet = r
  end
  ns.ENCHANTS[i] = e
end

-- which entries fit an inventory slot ("kit" = chest, legs, hands, feet; "arc" = head, legs)
local FITS = { [1] = { "arc" }, [2] = { "2" }, [3] = { "3" }, [5] = { "5", "kit" }, [7] = { "arc", "kit" },
  [8] = { "8", "kit" }, [9] = { "9" }, [10] = { "10", "kit" }, [15] = { "15" }, [16] = { "16" }, [17] = { "17" }, [18] = { "18" } }

function ns.is2HEquipped()
  local id = GetInventoryItemID("player", 16)
  if not id then return false end
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
  return equipLoc == "INVTYPE_2HWEAPON"
end

function ns.isShield(slot)
  local id = GetInventoryItemID("player", slot)
  if not id then return false end
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
  return equipLoc == "INVTYPE_SHIELD"
end

function ns.enchantSlotKnown(slot) return FITS[slot] ~= nil end

function ns.reagentName(id)
  if id == FEE then return "Fee to the quest giver" end
  return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or NAMES[id] or ("item " .. id)
end

-- crafted enchant items (armor kits, spikes, counterweight, scope) and the kits they are made from:
-- recipes from wowhead.com/forever (Created by)
ns.CRAFT = {
  [252487] = { prof = "Leatherworking", skill = 235, m = { { 15564, 1 }, { 11176, 2 }, { 13444, 2 }, { 249429, 1 }, { 248824, 1 } } },
  [252488] = { prof = "Leatherworking", skill = 235, m = { { 15564, 1 }, { 11176, 2 }, { 9206, 2 }, { 249429, 1 }, { 248824, 1 } } },
  [252462] = { prof = "Leatherworking", skill = 185, m = { { 8173, 1 }, { 11137, 2 }, { 3827, 2 } } },
  [252452] = { prof = "Leatherworking", skill = 135, m = { { 4265, 1 }, { 11083, 2 }, { 3385, 2 } } },
  [252436] = { prof = "Leatherworking", skill = 80, m = { { 2313, 1 }, { 10940, 2 }, { 2455, 2 } } },
  [15564] = { prof = "Leatherworking", skill = 225, m = { { 8170, 5 } } },
  [8173] = { prof = "Leatherworking", skill = 175, m = { { 4304, 5 }, { 4291, 1 } } },
  [4265] = { prof = "Leatherworking", skill = 125, m = { { 4234, 5 }, { 2321, 1 } } },
  [2313] = { prof = "Leatherworking", skill = 75, m = { { 2319, 4 }, { 2320, 1 } } },
  [6043] = { prof = "Blacksmithing", skill = 140, m = { { 3575, 4 }, { 3478, 2 }, { 1705, 1 } } },
  [7967] = { prof = "Blacksmithing", skill = 215, m = { { 3860, 4 }, { 6037, 2 }, { 7966, 4 } } },
  [12645] = { prof = "Blacksmithing", skill = 275, m = { { 12359, 4 }, { 12644, 4 }, { 7076, 2 } } },
  [279272] = { prof = "Engineering", skill = 300, m = { { 251290, 1 }, { 251291, 12 } } },
}
for id, name in pairs({ [15564] = "Rugged Armor Kit", [8173] = "Thick Armor Kit", [4265] = "Heavy Armor Kit",
  [2313] = "Medium Armor Kit", [13444] = "Major Mana Potion", [249429] = "Pristine Scale", [248824] = "Fel Hide",
  [9206] = "Elixir of Greater Strength", [3827] = "Mana Potion", [3385] = "Lesser Mana Potion", [2455] = "Minor Mana Potion",
  [8170] = "Rugged Leather", [4304] = "Thick Leather", [4291] = "Silken Thread", [4234] = "Heavy Leather",
  [2321] = "Fine Thread", [2319] = "Medium Leather", [2320] = "Coarse Thread", [3575] = "Iron Bar",
  [3478] = "Coarse Grinding Stone", [1705] = "Lesser Moonstone", [3860] = "Mithril Bar", [6037] = "Truesilver Bar",
  [7966] = "Solid Grinding Stone", [12359] = "Thorium Bar", [12644] = "Dense Grinding Stone", [251290] = "Legionite Bar",
  [251291] = "Heavy Thorium Bar", [252488] = "Forceful Rugged Armor Kit", [6043] = "Iron Counterweight",
  [7967] = "Mithril Shield Spike", [12645] = "Thorium Shield Spike", [279272] = "SAF-T Ultra Precision Scope" }) do
  NAMES[id] = NAMES[id] or name
end

-- materials cost of crafting an item (copper), each material bought or - when cheaper or not
-- listed - crafted itself; second value: names of materials without a price
function ns.craftCost(id, depth)
  local r = ns.CRAFT[id]
  if not r then return nil, {} end
  local total, missing = 0, {}
  for _, m in ipairs(r.m) do
    local p = ns.unitPrice(m[1], (depth or 0) + 1)
    if p then total = total + p * m[2] else missing[#missing + 1] = ns.reagentName(m[1]) end
  end
  return total, missing
end

-- price of one item: the AH price, or the crafting cost when that is lower or there is no listing
function ns.unitPrice(id, depth)
  local ah = ns.ahPrice and ns.ahPrice(id)
  if (depth or 0) < 3 and ns.CRAFT[id] then
    local c, miss = ns.craftCost(id, depth)
    if c and #miss == 0 and (not ah or c < ah) then return c, "craft" end
  end
  return ah, ah and "ah" or nil
end

-- total in copper (nil when there is nothing to price) and the names of unlisted reagents
function ns.enchantCost(e)
  if #e.m == 0 then return nil, {} end
  local total, missing = 0, {}
  for _, m in ipairs(e.m) do
    local id, n = m[1], m[2]
    if id == FEE then total = total + n * 10000
    else
      local p = ns.ahPrice and ns.ahPrice(id)
      if not p and ns.CRAFT[id] then
        local c, miss = ns.craftCost(id)
        if c and #miss == 0 then p = c end
      end
      if p then total = total + p * n else missing[#missing + 1] = ns.reagentName(id) end
    end
  end
  return total, missing
end

local function roleKey()
  for k, r in pairs(ns.ROLES or {}) do if r == ns.role then return k end end
  return "heal"
end
ns.enchantRoleKey = roleKey

-- your spirit; the client can hand it out as a secret value (in combat), which addons may not
-- calculate with: then the last readable value is used
function ns.playerSpirit()
  local v = UnitStat and select(2, UnitStat("player", 5))
  if type(v) == "number" and not ns.secret(v) then
    NodoArmoryDB.spirit = v
    return v
  end
  return NodoArmoryDB.spirit or 0
end

function ns.enchantScore(e)
  local role = roleKey()
  if role ~= "heal" then
    if e.insight then return 0 end
    local w, school = ns.roleWeights()
    local s = 0
    for stat, v in pairs(e.st) do
      if stat:sub(1, 3) == "sp_" then
        if role == "caster" and school and stat == "sp_" .. school then s = s + (w.sp or 0) * v end
      else
        s = s + (w[stat] or 0) * v
      end
    end
    return s
  end
  local W = ns.ENCHANT_WEIGHTS
  if e.insight then
    return ns.INSIGHT_UPTIME * ns.playerSpirit() * W.spi
  end
  local s = 0
  for stat, v in pairs(e.st) do s = s + (W[stat] or 0) * v end
  return s
end

-- Wowhead guide pick of the spec (healer lists without their own guide table: the resto shaman guide)
guidePick = function(slot)
  local g = ns.spec and ns.spec.list and ns.ENCHANT_GUIDES and ns.ENCHANT_GUIDES[ns.spec.list]
  if g then
    if slot == 16 and ns.is2HEquipped() then return g["2h"] or g[16] end
    return g[slot]
  end
  return (slot == 16 and ns.is2HEquipped()) and GUIDE_2H or GUIDE[slot]
end

-- all options of a slot, sorted: obtainable by healing-equivalent, then price; unobtainable last
-- returns list, bis, best, partial, guideName
function ns.enchantOptions(slot)
  local fits = FITS[slot]
  if not fits then return {} end
  local want = {}
  for _, k in ipairs(fits) do want[k] = true end
  if slot == 16 and ns.is2HEquipped() then want["2h"] = true end
  if slot == 17 and ns.isShield(17) then want["shield"] = true end
  local guide = guidePick(slot)
  local role = roleKey()
  local list = {}
  for _, e in ipairs(ns.ENCHANTS) do
    if want[e.s] and (not e.roleSet or e.roleSet[role]) then
      e.score = ns.enchantScore(e)
      -- shown: what helps this role, utility (speed, resistances, procs without a stat value), the guide pick
      local utility = true
      for k in pairs(e.st) do if k ~= "res" then utility = false end end
      if e.score > 0 or utility or e.n == guide then
        local cost, miss = ns.enchantCost(e)
        e.cost, e.miss = cost, miss
        list[#list + 1] = e
      end
    end
  end
  table.sort(list, function(a, b)
    if a.av ~= b.av then return a.av end
    if math.abs(a.score - b.score) > 0.01 then return a.score > b.score end
    return (a.cost or math.huge) < (b.cost or math.huge)
  end)
  -- BiS: most healing-equivalent among obtainable options; without any, the guide pick
  local bis
  for _, e in ipairs(list) do
    if e.av and e.score > 0 and (not bis or e.score > bis.score) then bis = e end
  end
  if not bis then for _, e in ipairs(list) do if e.av and e.n == guide then bis = e end end end
  -- best value: most healing-equivalent per gold; complete prices first
  local best, partial
  for _, allowPartial in ipairs({ false, true }) do
    local bestV
    for _, e in ipairs(list) do
      if e.av and e.score > 0 and e.cost and e.cost > 0 and (allowPartial or #e.miss == 0) then
        local v = e.score / (e.cost / 10000)
        if not bestV or v > bestV then best, bestV = e, v end
      end
    end
    if best then partial = allowPartial break end
  end
  return list, bis, best, partial, guide
end

-- enchant id and readable text of what is on the item now
function ns.currentEnchant(slot)
  local link = GetInventoryItemLink("player", slot)
  if not link then return nil end
  local id = tonumber(link:match("item:%d+:(%d*)") or "") or 0
  if id == 0 then return 0, nil end
  local text
  for _, e in ipairs(ns.ENCHANTS) do if e.ench == id then text = e.n end end
  if not text and C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
    local info = C_TooltipInfo.GetInventoryItem("player", slot)
    for _, line in ipairs(info and info.lines or {}) do
      local t = line.leftText and line.leftText:match("^Enchanted: (.+)")
      if t then text = t break end
    end
  end
  return id, text or ("enchant #" .. id)
end

-- does entry e sit on the item? By enchant id when we know it, else by its effect text: the tooltip
-- says "Spell Power +5 and Armor +32" where we have "+5 spell power, +32 armor", so both are reduced
-- to their numbers and words. A match is remembered, so next time the id alone decides.
local KEYWORD = {}
for w in ([[stamina intellect spirit strength agility armor health mana healing spell power damage attack defense
  dodge haste hit critical crit resistance fire frost shadow nature arcane stat speed run movement block parry
  skinning mining herbalism fishing threat mounted]]):gmatch("%a+") do KEYWORD[w] = true end
local function signature(text)
  text = text:lower():gsub("piece of %a* ?armor", ""):gsub("chest armor", "")
  local nums, words = {}, {}
  for n in text:gmatch("%d+") do nums[#nums + 1] = n end
  for word in text:gmatch("%a+") do
    local w = (word == "crit") and "critical" or word:gsub("s$", "")
    if KEYWORD[w] or KEYWORD[w .. "s"] then words[#words + 1] = w end
  end
  table.sort(nums); table.sort(words)
  return table.concat(nums, ",") .. "|" .. table.concat(words, " ")
end

function ns.isCurrentEnchant(e, curID, curText)
  if not curID or curID == 0 then return false end
  NodoArmoryDB.enchIds = NodoArmoryDB.enchIds or {}
  local known = e.ench or NodoArmoryDB.enchIds[e.wh or e.n]
  if known then return known == curID end
  if curText and e.e and signature(curText) == signature(e.e) then
    NodoArmoryDB.enchIds[e.wh or e.n] = curID
    return true
  end
  return false
end

function ns.coins(copper)
  if not copper then return "|cff9d9d9dno price|r" end
  local f = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString
  if f then return f(math.floor(copper + 0.5)) end
  return ("%.2f g"):format(copper / 10000)
end

function ns.enchantURL(e) return "https://www.wowhead.com/forever/" .. e.wh end
