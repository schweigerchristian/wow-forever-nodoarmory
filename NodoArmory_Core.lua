-- NodoArmory core: slots, stat parsing, comparisons, AH prices (from NodoLink), tooltip line
local ADDON, ns = ...

local function secret(v) return issecretvalue and issecretvalue(v) end
ns.secret = secret

---------------------------------------------------------------------------
-- Slots: inventory slot → label, guide list, paper doll button
---------------------------------------------------------------------------
ns.SLOTS = {
  { id = 1,  label = "Head",      g = "head",     frame = "CharacterHeadSlot" },
  { id = 2,  label = "Neck",      g = "neck",     frame = "CharacterNeckSlot" },
  { id = 3,  label = "Shoulders", g = "shoulder", frame = "CharacterShoulderSlot" },
  { id = 15, label = "Back",      g = "back",     frame = "CharacterBackSlot" },
  { id = 5,  label = "Chest",     g = "chest",    frame = "CharacterChestSlot" },
  { id = 9,  label = "Wrist",     g = "wrist",    frame = "CharacterWristSlot" },
  { id = 10, label = "Hands",     g = "hands",    frame = "CharacterHandsSlot" },
  { id = 6,  label = "Waist",     g = "waist",    frame = "CharacterWaistSlot" },
  { id = 7,  label = "Legs",      g = "legs",     frame = "CharacterLegsSlot" },
  { id = 8,  label = "Feet",      g = "feet",     frame = "CharacterFeetSlot" },
  { id = 11, label = "Ring 1",    g = "finger",   frame = "CharacterFinger0Slot" },
  { id = 12, label = "Ring 2",    g = "finger",   frame = "CharacterFinger1Slot" },
  { id = 13, label = "Trinket 1", g = "trinket",  frame = "CharacterTrinket0Slot" },
  { id = 14, label = "Trinket 2", g = "trinket",  frame = "CharacterTrinket1Slot" },
  { id = 16, label = "Main hand", g = "mainhand", frame = "CharacterMainHandSlot" },
  { id = 17, label = "Off hand",  g = "offhand",  frame = "CharacterSecondaryHandSlot" },
  { id = 18, label = "Totem",     g = "relic",    frame = "CharacterRangedSlot" },
}
ns.slotById = {}
for _, s in ipairs(ns.SLOTS) do ns.slotById[s.id] = s end

-- item equip location → inventory slots it can go into
local EQUIP_SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 }, INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_SHIELD = { 17 }, INVTYPE_RELIC = { 18 },
}

-- guide lookup: item ID → { g = guide slot, entry = { rank, … } }
---------------------------------------------------------------------------
-- Specs: which gear list and which stat profile (role) are used. Detected from the class,
-- changeable with the gear button. role: heal, caster, melee, hunter, tank.
-- school: the spell school whose "+damage" also counts for a caster.
---------------------------------------------------------------------------
ns.SPECS = {
  WARRIOR = { { key = "arms", name = "Arms", list = "WARRIOR_ARMS", role = "melee" },
              { key = "fury", name = "Fury", list = "WARRIOR_FURY", role = "melee" },
              { key = "prot", name = "Protection", list = "WARRIOR_PROT", role = "tank" } },
  PALADIN = { { key = "holy", name = "Holy", list = "PALADIN", role = "heal" },
              { key = "prot", name = "Protection", list = "PALADIN_PROT", role = "tank" },
              { key = "ret", name = "Retribution", list = "PALADIN_RET", role = "melee" } },
  HUNTER  = { { key = "bm", name = "Beast Mastery", list = "HUNTER_BM", role = "hunter" },
              { key = "mm", name = "Marksmanship", list = "HUNTER_MM", role = "hunter" },
              { key = "sv", name = "Survival", list = "HUNTER_SV", role = "hunter" } },
  ROGUE   = { { key = "assa", name = "Assassination", list = "ROGUE_ASSA", role = "melee" },
              { key = "combat", name = "Combat", list = "ROGUE_COMBAT", role = "melee" },
              { key = "sub", name = "Subtlety", list = "ROGUE_SUB", role = "melee" } },
  PRIEST  = { { key = "holy", name = "Holy", list = "PRIEST", role = "heal" },
              { key = "disc", name = "Discipline", list = "PRIEST_DISC", role = "heal" },
              { key = "shadow", name = "Shadow", list = "PRIEST_SHADOW", role = "caster", school = "SHADOW" } },
  SHAMAN  = { { key = "resto", name = "Restoration", list = "SHAMAN", role = "heal" },
              { key = "ele", name = "Elemental", list = "SHAMAN_ELE", role = "caster", school = "NATURE" },
              { key = "enh", name = "Enhancement", list = "SHAMAN_ENH", role = "melee" } },
  MAGE    = { { key = "arcane", name = "Arcane", list = "MAGE_ARCANE", role = "caster", school = "ARCANE" },
              { key = "fire", name = "Fire", list = "MAGE_FIRE", role = "caster", school = "FIRE" },
              { key = "frost", name = "Frost", list = "MAGE_FROST", role = "caster", school = "FROST" } },
  WARLOCK = { { key = "aff", name = "Affliction", list = "WARLOCK_AFF", role = "caster", school = "SHADOW" },
              { key = "demo", name = "Demonology", list = "WARLOCK_DEMO", role = "caster", school = "SHADOW" },
              { key = "destro", name = "Destruction", list = "WARLOCK_DESTRO", role = "caster", school = "SHADOW" } },
  DRUID   = { { key = "resto", name = "Restoration", list = "DRUID", role = "heal" },
              { key = "balance", name = "Balance", list = "DRUID_BALANCE", role = "caster", school = "NATURE" },
              { key = "cat", name = "Feral (Cat)", list = "DRUID_CAT", role = "melee" },
              { key = "bear", name = "Feral (Bear)", list = "DRUID_BEAR", role = "tank" } },
}
local RELIC_LABEL = { SHAMAN = "Totem", PALADIN = "Libram", DRUID = "Idol", PRIEST = "Wand", MAGE = "Wand", WARLOCK = "Wand",
  HUNTER = "Ranged", ROGUE = "Ranged", WARRIOR = "Ranged" }

local function charKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "") end

function ns.classSpecs()
  local _, classFile = UnitClass("player")
  return ns.SPECS[classFile] or {}, classFile
end

-- the spec in use: saved choice of this character, else the first one with a gear list
function ns.currentSpec()
  local specs = ns.classSpecs()
  local saved = NodoArmoryDB and NodoArmoryDB.spec and NodoArmoryDB.spec[charKey()]
  for _, sp in ipairs(specs) do if sp.key == saved then return sp end end
  for _, sp in ipairs(specs) do if sp.list then return sp end end
  return specs[1]
end

local EMPTY = setmetatable({}, { __index = function() return {} end })
ns.guide, ns.guideIndex = EMPTY, {}

function ns.setSpec(key)
  if key then
    NodoArmoryDB.spec = NodoArmoryDB.spec or {}
    NodoArmoryDB.spec[charKey()] = key
  end
  local sp, classFile = ns.currentSpec(), select(2, ns.classSpecs())
  ns.spec = sp
  ns.applyRole(sp, classFile)
  ns.guide = (sp and sp.list and ns.guides[sp.list]) or EMPTY
  ns.hasList = ns.guide ~= EMPTY
  ns.guideIndex = {}
  for g, list in pairs(ns.guide) do
    for _, e in ipairs(list) do ns.guideIndex[e.id] = { g = g, entry = e } end
  end
  if ns.slotById[18] then ns.slotById[18].label = RELIC_LABEL[classFile] or "Relic" end
  if ns.clearItems then ns.clearItems(); ns.clearEquipped() end
end
ns.SRC = { craft = "Crafted", drop = "Drop", quest = "Quest", vendor = "Vendor", pvp = "PvP", rep = "Reputation", boe = "World drop (BoE)" }

-- icon per source; crafted items show the icon of their profession
local SRC_ICON = {
  quest  = "Interface\\GossipFrame\\ActiveQuestIcon",
  drop   = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
  vendor = "Interface\\GossipFrame\\VendorGossipIcon",
  pvp    = "Interface\\TargetingFrame\\UI-PVP-Horde",
  rep    = "Interface\\GossipFrame\\TabardGossipIcon",
  boe    = "Interface\\Icons\\INV_Misc_Bag_10",
}
local PROF_ICON = {
  Leatherworking = "Interface\\Icons\\Trade_LeatherWorking", Tailoring = "Interface\\Icons\\Trade_Tailoring",
  Enchanting = "Interface\\Icons\\Trade_Engraving", Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
}
function ns.sourceIcon(e)
  if e.src == "craft" then return PROF_ICON[e.prof] or "Interface\\Icons\\INV_Misc_Note_01" end
  -- the data with IDs knows better than the guide's text (e.g. a boss drop the guide calls a world drop)
  local r = ns.knownSources and ns.knownSources(e.id)[1]
  if r then return SRC_ICON[({ d = "drop", q = "quest", v = "vendor", o = "drop" })[r[1]]] or SRC_ICON[e.src] end
  return SRC_ICON[e.src] or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Can this character wear/wield it? Proficiencies per class (classIDs of UnitClass), the level for
-- mail/plate, and the "Classes:" line of class-locked items (read with the client's own string, so
-- it works in every language).
-- armor subclass: 0 misc, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7 libram, 8 idol, 9 totem
-- weapon subclass: 0/1 axe 1H/2H, 2 bow, 3 gun, 4/5 mace 1H/2H, 6 polearm, 7/8 sword 1H/2H, 10 staff,
--   13 fist, 14 misc, 15 dagger, 16 thrown, 18 crossbow, 19 wand, 20 fishing pole
local function set(...) local t = {} for _, v in ipairs({ ... }) do t[v] = true end return t end
local PROF = {
  [1]  = { armor = set(0, 1, 2, 3, 4, 6), weapon = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 14, 15, 16, 18, 20) }, -- Warrior
  [2]  = { armor = set(0, 1, 2, 3, 4, 6, 7), weapon = set(0, 1, 4, 5, 6, 7, 8, 14, 20) },                        -- Paladin
  [3]  = { armor = set(0, 1, 2, 3), weapon = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 14, 15, 16, 18, 20) },            -- Hunter
  [4]  = { armor = set(0, 1, 2), weapon = set(2, 3, 4, 7, 13, 14, 15, 16, 18, 20) },                             -- Rogue
  [5]  = { armor = set(0, 1), weapon = set(4, 10, 14, 15, 19, 20) },                                             -- Priest
  [7]  = { armor = set(0, 1, 2, 3, 6, 9), weapon = set(0, 1, 4, 5, 10, 13, 14, 15, 20) },                        -- Shaman
  [8]  = { armor = set(0, 1), weapon = set(7, 10, 14, 15, 19, 20) },                                             -- Mage
  [9]  = { armor = set(0, 1), weapon = set(7, 10, 14, 15, 19, 20) },                                             -- Warlock
  [11] = { armor = set(0, 1, 2, 8), weapon = set(4, 5, 10, 13, 14, 15, 20) },                                    -- Druid
}
-- mail for hunters and shamans, plate for warriors and paladins only from level 40
local LATE_ARMOR = { [3] = { [3] = 40 }, [7] = { [3] = 40 }, [1] = { [4] = 40 }, [2] = { [4] = 40 } }

local classesPattern = ITEM_CLASSES_ALLOWED and ("^" .. ITEM_CLASSES_ALLOWED:gsub("%%s", "(.+)")) or "^Classes: (.+)"

local usable = {}
function ns.canUse(id)
  if usable[id] ~= nil then return usable[id] end
  local _, _, _, _, _, classID, subID = C_Item.GetItemInfoInstant(id)
  local myName, _, myClass = UnitClass("player")
  local prof = PROF[myClass]
  if prof and subID then
    if classID == 4 and not prof.armor[subID] then return false end
    if classID == 2 and not prof.weapon[subID] then return false end
    local late = classID == 4 and LATE_ARMOR[myClass] and LATE_ARMOR[myClass][subID]
    if late and UnitLevel("player") < late then return false end  -- not cached: may change with level
  end
  if C_TooltipInfo then
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    local lines = ok and ns.textLines(data)
    if not lines then return true end            -- not cached yet: show it, decide later
    for _, t in ipairs(lines) do
      local classes = t:match(classesPattern)
      if classes and myName and not classes:find(myName, 1, true) then usable[id] = false; return false end
    end
  end
  if not (classID == 4 and LATE_ARMOR[myClass] and LATE_ARMOR[myClass][subID]) then usable[id] = true end
  return true
end

---------------------------------------------------------------------------
-- Stats: from the client's item stat API (GetItemStats) - the same numbers the tooltip shows,
-- in every client language, without set bonuses, procs or on-use effects
---------------------------------------------------------------------------
-- Item stat keys of GetItemStats per stat. "div": rating per 1 % (the column shows %): checked on
-- Forever items - "+1.1% to hit" is 11 hit rating, "+1% crit" is 14 crit rating; the others use the
-- same level-60 conversion (spell hit 8, haste 10, dodge 12, parry 20, block 5, expertise 10 per %,
-- defense 1.5 rating per skill point).
local STAT_KEYS = {
  heal  = { "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_SPELL_POWER_SHORT" },   -- healing, or damage and healing
  sp    = { "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_SPELL_POWER_SHORT" },    -- spell damage (+ school, see applyRole)
  int   = { "ITEM_MOD_INTELLECT_SHORT" },
  spi   = { "ITEM_MOD_SPIRIT_SHORT" },
  sta   = { "ITEM_MOD_STAMINA_SHORT" },
  str   = { "ITEM_MOD_STRENGTH_SHORT" },
  agi   = { "ITEM_MOD_AGILITY_SHORT" },
  mp5   = { "ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_POWER_REGEN0_SHORT" },
  ap    = { "ITEM_MOD_ATTACK_POWER_SHORT" },
  rap   = { "ITEM_MOD_RANGED_ATTACK_POWER_SHORT" },
  dps   = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" },
  armor = { "RESISTANCE0_NAME" },
  bv    = { "ITEM_MOD_BLOCK_VALUE_SHORT" },
  -- spell crit (melee crit does nothing for a caster or healer)
  crit  = { "ITEM_MOD_SPELL_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_SPELL_RATING_SHORT" },
  mcrit = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_MELEE_RATING_SHORT", "ITEM_MOD_CRIT_RANGED_RATING_SHORT" },
  hit   = { "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_MELEE_RATING_SHORT", "ITEM_MOD_HIT_RANGED_RATING_SHORT" },
  shit  = { "ITEM_MOD_SPELL_HIT_RATING_SHORT", "ITEM_MOD_HIT_SPELL_RATING_SHORT" },
  haste = { "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_HASTE_MELEE_RATING_SHORT", "ITEM_MOD_HASTE_SPELL_RATING_SHORT" },
  exp   = { "ITEM_MOD_EXPERTISE_RATING_SHORT" },
  def   = { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT" },
  dodge = { "ITEM_MOD_DODGE_RATING_SHORT" },
  parry = { "ITEM_MOD_PARRY_RATING_SHORT" },
  block = { "ITEM_MOD_BLOCK_RATING_SHORT", "ITEM_MOD_BLOCK_CHANCE_RATING_SHORT" },
}
local DIV = { crit = 14, mcrit = 14, hit = 10, shit = 8, haste = 10, exp = 10, dodge = 12, parry = 20, block = 5, def = 1.5 }
ns.PCT = { crit = true, mcrit = true, hit = true, shit = true, haste = true, exp = true, dodge = true, parry = true, block = true }
local getStats = (C_Item and C_Item.GetItemStats) or GetItemStats
local schoolKey -- "ITEM_MOD_<SCHOOL>_DAMAGE_DONE_SHORT" of the spec, counted as spell damage

---------------------------------------------------------------------------
-- Roles: the stat columns and the value that sorts items ("better" = higher value).
-- Weights are rough points per stat (a healer's +healing = 1), built from the stat priorities
-- of the spec guides on wowhead.com/forever; they rank items, they are no simulation.
---------------------------------------------------------------------------
ns.ROLES = {
  heal   = { name = "healer", main = "healing",
             cols = { { "heal", "Heal" }, { "int", "Int" }, { "spi", "Spi" }, { "mp5", "MP5" }, { "crit", "Crit" }, { "sta", "Sta" } },
             w = { heal = 1, int = 0.01 } },   -- healing first, intellect as tie-breaker (as before)
  caster = { name = "caster", main = "spell damage",
             cols = { { "sp", "SP" }, { "shit", "Hit" }, { "crit", "Crit" }, { "int", "Int" }, { "spi", "Spi" }, { "sta", "Sta" } },
             w = { sp = 1, shit = 12, crit = 9, haste = 8, int = 0.3, spi = 0.05, sta = 0.05 } },
  melee  = { name = "melee", main = "attack power",
             cols = { { "str", "Str" }, { "agi", "Agi" }, { "ap", "AP" }, { "hit", "Hit" }, { "mcrit", "Crit" }, { "sta", "Sta" } },
             w = { str = 2, agi = 1.2, ap = 1, hit = 20, mcrit = 20, haste = 15, mhaste = 15, exp = 15, dps = 14, wdmg = 4.5, sta = 0.05 } },
  hunter = { name = "hunter", main = "ranged attack power",
             cols = { { "agi", "Agi" }, { "ap", "AP" }, { "rap", "RAP" }, { "hit", "Hit" }, { "mcrit", "Crit" }, { "sta", "Sta" } },
             w = { agi = 2, ap = 1, rap = 1, hit = 20, mcrit = 20, rcrit = 20, haste = 15, int = 0.1, sta = 0.05 } },
  tank   = { name = "tank", main = "survival",
             cols = { { "sta", "Sta" }, { "armor", "Armor" }, { "def", "Def" }, { "dodge", "Dodge" }, { "parry", "Parry" }, { "block", "Block" } },
             w = { sta = 1.5, armor = 0.05, def = 1.5, dodge = 15, parry = 12, block = 6, bv = 0.3, str = 0.4, agi = 0.6, hit = 4, exp = 4,
                   ap = 0.1, mhaste = 2, wdmg = 0.5 } },
}
-- class tweaks of the weights
local CLASS_W = {
  ROGUE  = { melee = { str = 1, agi = 2 } },
  DRUID  = { melee = { str = 2, agi = 1.8 }, tank = { agi = 1, parry = 0, block = 0, bv = 0 } },
  HUNTER = { melee = { agi = 2 } },
}
ns.role = ns.ROLES.heal
ns.STATS = ns.role.cols
local weights = ns.role.w

function ns.applyRole(sp, classFile)
  local role = ns.ROLES[sp and sp.role or "heal"] or ns.ROLES.heal
  ns.role, ns.STATS = role, role.cols
  weights = {}
  for k, v in pairs(role.w) do weights[k] = v end
  local tweak = CLASS_W[classFile] and CLASS_W[classFile][sp and sp.role]
  if tweak then for k, v in pairs(tweak) do weights[k] = v end end
  schoolKey = sp and sp.school and ("ITEM_MOD_" .. sp.school .. "_DAMAGE_DONE_SHORT") or nil
end

-- the weights of the current role (class tweaks applied) and the spell school of the spec
function ns.roleWeights() return weights, schoolKey and ns.spec and ns.spec.school end

-- the value items are sorted and compared by (-1 = unknown)
function ns.value(st)
  if not st then return -1 end
  local v = 0
  for k, w in pairs(weights) do v = v + (st[k] or 0) * w end
  return v
end

local function textLines(data)
  if not data or not data.lines then return nil end
  local out = {}
  for _, ln in ipairs(data.lines) do
    local t = ln.leftText
    if t and not secret(t) then out[#out + 1] = t end
  end
  if #out == 0 or (out[1] or ""):find(RETRIEVING_ITEM_INFO or "Retrieving item information", 1, true) then return nil end
  return out
end
ns.textLines = textLines

-- stats of an item link (nil while the item is not loaded yet)
local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
function ns.linkStats(link)
  if not link or secret(link) or not getStats then return nil end
  if not getInfo(link) then return nil end           -- not cached yet: GetItemStats would be empty
  local ok, raw = pcall(getStats, link)
  if not ok or type(raw) ~= "table" then return nil end
  local s = {}
  for k, keys in pairs(STAT_KEYS) do
    local v = 0
    for _, key in ipairs(keys) do
      local x = raw[key]
      if type(x) == "number" and not secret(x) then v = v + x end
    end
    s[k] = DIV[k] and (v / DIV[k]) or v
  end
  if schoolKey then
    local x = raw[schoolKey]
    if type(x) == "number" and not secret(x) then s.sp = s.sp + x end
  end
  return s
end

local cache = {}  -- key → stats (cleared for equipped slots when gear changes)

function ns.itemStats(id)
  local key = "i" .. id
  if cache[key] then return cache[key] end
  local s = ns.linkStats("item:" .. id)
  if not s and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  cache[key] = s
  return s
end

function ns.equippedStats(slot)
  local key = "e" .. slot
  if cache[key] then return cache[key] end
  local link = GetInventoryItemLink("player", slot)
  if not link then
    local empty = {}
    for k in pairs(STAT_KEYS) do empty[k] = 0 end
    cache[key] = empty
    return cache[key]
  end
  local s = ns.linkStats(link)
  cache[key] = s
  return s
end

-- guide entry of an item (for its source), nil when not in the list
function ns.guideEntry(id)
  if not id then return nil end
  for _, list in pairs(ns.guide) do
    for _, e in ipairs(list) do if e.id == id then return e end end
  end
end

function ns.clearEquipped() for _, s in ipairs(ns.SLOTS) do cache["e" .. s.id] = nil end end
function ns.clearItems() for k in pairs(cache) do if k:sub(1, 1) == "i" then cache[k] = nil end end end

function ns.delta(a, b, k)
  if not a or not b then return nil end
  return (b[k] or 0) - (a[k] or 0)
end

-- what a candidate item is compared with: the equipped item of its slot (the weaker one for rings
-- and trinkets, main + off hand for two-handers)
function ns.compareBase(equipLoc)
  local slots = EQUIP_SLOTS[equipLoc]
  if not slots then return nil end
  if equipLoc == "INVTYPE_2HWEAPON" then
    local a, b = ns.equippedStats(16), ns.equippedStats(17)
    if not a or not b then return nil end
    local s = {}
    for k in pairs(a) do s[k] = (a[k] or 0) + (b[k] or 0) end
    return s, 16
  end
  -- a one-hander or off hand against a worn two-hander is no fair comparison (see the weapon sets view)
  if slots[1] == 16 or slots[1] == 17 then
    local mh = GetInventoryItemID("player", 16)
    if mh and select(4, C_Item.GetItemInfoInstant(mh)) == "INVTYPE_2HWEAPON" then return nil end
  end
  if #slots == 1 then return ns.equippedStats(slots[1]), slots[1] end
  local a, b = ns.equippedStats(slots[1]), ns.equippedStats(slots[2])
  if not a then return b, slots[2] end
  if not b then return a, slots[1] end
  if ns.value(a) <= ns.value(b) then return a, slots[1] end
  return b, slots[2]
end
ns.EQUIP_SLOTS = EQUIP_SLOTS

---------------------------------------------------------------------------
-- Rank of what you wear
---------------------------------------------------------------------------
function ns.equippedRank(slot)
  local s = ns.slotById[slot]
  local id = GetInventoryItemID("player", slot)
  if not s or not id or not ns.hasList then return nil end
  local hit = ns.guideIndex[id]
  if hit and hit.g == s.g then return (hit.entry.rank:gsub(" 2H", "")) end
  return "up"
end

---------------------------------------------------------------------------
-- Prices and recipes from NodoLink's last sync (if installed)
---------------------------------------------------------------------------
local function marketItems()
  local db = NodoLinkDB
  if type(db) ~= "table" or type(db.market) ~= "table" then return nil end
  local faction = UnitFactionGroup("player") or ""
  local fallback
  for key, m in pairs(db.market) do
    if type(m) == "table" and m.items then
      if key:sub(-#faction - 1) == "-" .. faction then return m.items, m.lastScanDate, m end
      fallback = fallback or m
    end
  end
  if fallback then return fallback.items, fallback.lastScanDate, fallback end
end

-- Price sources, newest wins: NodoLink's own scan (lowest buyout), and, when installed,
-- Goonberg Terminal (own scans + guildmates' scans + Goonberg Data's daily Blizzard prices;
-- its market price = average of the cheapest 15 % of units) and MarketSync (own + guild sync).
-- Both are read through their own functions; a failing call is ignored.
-- NodoLink stores the day an item was last seen ("YYYY-MM-DD"); the scan time when that is the
-- day of the last scan, else noon of that day
local function dayTime(day, market)
  if type(day) ~= "string" then return nil end
  if market and market.lastScan and date("%Y-%m-%d", market.lastScan) == day then return market.lastScan end
  local y, mo, d = day:match("^(%d+)-(%d+)-(%d+)")
  if y then return time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = 12 }) end
end

local function fromNodoLink(id)
  local items, _, market = marketItems()
  local m = items and items[id]
  if m and m.min and m.min > 0 then return m.min, m.qty or 0, dayTime(m.seen, market) end
end

local function fromGoonberg(id)
  local G = _G.GoonbergTerminal
  if type(G) ~= "table" or type(G.Price) ~= "function" then return nil end
  local ok, p = pcall(G.Price, G, id)
  if not ok or type(p) ~= "number" or p <= 0 then return nil end
  local t, qty, label
  if type(G.Item) == "function" then
    local ok2, it = pcall(G.Item, G, id)
    if ok2 and type(it) == "table" then
      t = math.max(tonumber(it.packT) or 0, tonumber(it.seen) or 0, tonumber(it.imported) or 0)
      qty = tonumber(it.qty)
      -- the price comes from Goonberg Data (Blizzard's daily AH data) when that is newer than the scans
      if it.src == "Blizzard" then label = "Goonberg Data" end
    end
  end
  return p, qty, (t and t > 0) and t or nil, label
end

local function fromMarketSync(id)
  local M = _G.MarketSync
  if type(M) ~= "table" or type(M.GetItemPriceAndScanInfo) ~= "function" then return nil end
  local ok, info = pcall(M.GetItemPriceAndScanInfo, id)
  if not ok or type(info) ~= "table" or type(info.price) ~= "number" or info.price <= 0 then return nil end
  local t = tonumber(info.scanTime)
  if not t and tonumber(info.ageDays) then t = time() - info.ageDays * 86400 end
  return info.price, nil, t
end

ns.PRICE_SOURCES = {
  { key = "nodolink", name = "NodoLink scan", get = fromNodoLink },
  { key = "goonberg", name = "Goonberg", get = fromGoonberg },
  { key = "marketsync", name = "MarketSync", get = fromMarketSync },
}

-- price (copper), quantity listed (if known), time seen (if known), source name
function ns.ahPrice(id)
  if not id then return nil end
  local bp, bq, bt, bn
  for _, src in ipairs(ns.PRICE_SOURCES) do
    local p, q, t, label = src.get(id)
    if p and (not bp or (t or 0) > (bt or 0)) then bp, bq, bt, bn = p, q, t, label or src.name end
  end
  if bp then return bp, bq or 0, bt, bn end
end

-- a material's name; one the client hasn't loaded yet is requested (GET_ITEM_INFO_RECEIVED then
-- redraws the window) and shown as "..." meanwhile
function ns.matName(id)
  local n = C_Item.GetItemNameByID(id)
  if n then return n end
  pcall(C_Item.RequestLoadItemDataByID, id)
  return "|cff808080...|r"
end

function ns.ahScanDate() local _, d = marketItems(); return d end

-- footer: which price sources are there and how fresh they are (short: it shares the line with the hints)
function ns.priceSourcesText()
  local parts = {}
  local scan = ns.ahScanDate()
  if scan then
    local _, mo, d, h, mi = tostring(scan):match("(%d+)-(%d+)-(%d+)%s+(%d+):(%d+)")
    parts[#parts + 1] = "NodoLink " .. (d and (d .. "." .. mo .. ". " .. h .. ":" .. mi) or scan)
  else
    parts[#parts + 1] = "|cff808080no NodoLink scan|r"
  end
  local G = _G.GoonbergTerminal
  if type(G) == "table" then
    local ok, t = pcall(function() return G.Pack.packs.home.data.t end)
    parts[#parts + 1] = (ok and tonumber(t)) and ("Goonberg Data " .. date("%d.%m. %H:%M", t))
      or "Goonberg |cff808080(no data)|r"
  end
  if type(_G.MarketSync) == "table" then parts[#parts + 1] = "MarketSync" end
  return "AH: " .. table.concat(parts, " · ") .. (ns.fdb() and "   |cff808080Item sources: ForeverDB|r"
    or "   |cffff8040Item sources: install ForeverDB|r")
end

-- the recipe item ("Pattern: X", "Plans: X", "Formula: X") in the AH, looked up by name
local recipeByName
function ns.recipeOffer(itemName)
  if not itemName then return nil end
  if not recipeByName then
    recipeByName = {}
    local items = marketItems()
    for id, m in pairs(items or {}) do
      local n = type(m) == "table" and m.name
      if n then
        local base = n:match("^Pattern: (.+)") or n:match("^Plans: (.+)") or n:match("^Formula: (.+)")
          or n:match("^Schematic: (.+)") or n:match("^Recipe: (.+)")
        if base then recipeByName[base] = { id = id, name = n, min = m.min, qty = m.qty } end
      end
    end
  end
  return recipeByName[itemName]
end

local knownCache
function ns.recipeKnown(itemID)
  if not knownCache then
    knownCache = {}
    local db = NodoLinkDB
    local me = UnitName("player")
    if type(db) == "table" and db.chars then
      for _, c in pairs(db.chars) do
        if c.name == me and c.recipes then
          for _, prof in pairs(c.recipes) do
            for _, r in ipairs(prof.list or {}) do if r.item then knownCache[r.item] = true end end
          end
        end
      end
    end
  end
  return knownCache[itemID] or false
end

---------------------------------------------------------------------------
-- Item info helpers
---------------------------------------------------------------------------
function ns.info(id)
  local name, link, quality, _, reqLevel, _, _, _, equipLoc, icon = getInfo(id)
  if not name then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
  end
  return { name = name, link = link, q = quality, req = reqLevel, equipLoc = equipLoc, icon = icon }
end

function ns.qualityColor(q)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  return c and c.hex or "|cffffffff"
end

-- "3h ago", "2d ago"
function ns.age(t)
  local d = time() - t
  if d < 3600 then return math.max(1, math.floor(d / 60)) .. "m ago" end
  if d < 86400 then return math.floor(d / 3600) .. "h ago" end
  return math.floor(d / 86400) .. "d ago"
end

function ns.money(copper)
  if not copper then return "" end
  if copper >= 10000 then copper = math.floor(copper / 100 + 0.5) * 100 end  -- no copper for gold sums
  return GetCoinTextureString and GetCoinTextureString(copper) or (math.floor(copper / 10000) .. "g")
end

function ns.fmtDelta(d, k)
  if not d or d == 0 then return "|cff555555·|r" end
  if ns.PCT[k] or k == "def" then
    if math.abs(d) < 0.05 then return "|cff555555·|r" end
  end
  local txt = ns.PCT[k] and string.format("%+.1f%%", d) or (k == "def") and string.format("%+.0f", d)
    or string.format("%+d", math.floor(d + (d > 0 and 0.5 or -0.5)))
  return (d > 0 and "|cff40ff40" or "|cffff5050") .. txt .. "|r"
end

---------------------------------------------------------------------------
-- Tooltip line on every equippable item
---------------------------------------------------------------------------
local function addTooltipLines(tooltip, data)
  if not NodoArmoryDB or NodoArmoryDB.tooltip == false then return end
  if InCombatLockdown() then return end
  if not data or not data.id or secret(data.id) then return end
  local id = data.id
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
  if not equipLoc or not EQUIP_SLOTS[equipLoc] then return end

  local hit = ns.guideIndex[id]
  local slotInfo = ns.slotById[EQUIP_SLOTS[equipLoc][1]]
  if hit then
    local r = hit.entry.rank
    local col = r:find("BiS") and "|cffff8000" or (r:find("Great") and "|cff1eff00" or "|cffaaaaaa")
    tooltip:AddLine("|cffffd100NodoArmory:|r " .. col .. r .. "|r for " .. (slotInfo and slotInfo.label or "?")
      .. " |cff999999- " .. (ns.SRC[hit.entry.src] or "") .. ", " .. hit.entry.where .. "|r", 1, 1, 1, true)
  end

  -- compare with what you wear (skip when this is the item you wear)
  local base, baseSlot = ns.compareBase(equipLoc)
  if not base then return end
  local _, link = tooltip:GetItem()
  for _, sl in ipairs(EQUIP_SLOTS[equipLoc]) do          -- the item you wear (in either ring/trinket slot)
    local worn = GetInventoryItemLink("player", sl)
    if link and worn and link == worn then return end
  end
  local cand = ns.linkStats(link) or ns.itemStats(id)
  if not cand then return end
  local parts = {}
  for _, st in ipairs(ns.STATS) do
    local d = ns.delta(base, cand, st[1])
    if d and d ~= 0 then parts[#parts + 1] = ns.fmtDelta(d, st[1]) .. " " .. st[2] end
  end
  if #parts == 0 then return end
  local wornID = baseSlot and GetInventoryItemID("player", baseSlot)
  local wornName = wornID and C_Item.GetItemNameByID(wornID)
  if equipLoc == "INVTYPE_2HWEAPON" and GetInventoryItemID("player", 17) then
    wornName = (wornName or "?") .. " + " .. (C_Item.GetItemNameByID(GetInventoryItemID("player", 17)) or "?")
  end
  tooltip:AddLine((hit and "  " or "|cffffd100NodoArmory:|r ") .. table.concat(parts, "  ")
    .. (wornName and (" |cff999999vs. " .. wornName .. "|r") or ""), 1, 1, 1, true)
end

-- "Enchanted: ..." stands out from the green equip lines: an empty line before and after it, the word in
-- Blizzard's gold (the rest stays green)
local ENCH_PREFIX = ((ENCHANTED_TOOLTIP_LINE or "Enchanted: %s"):match("^(.-)%%s")) or "Enchanted: "
local function markEnchantLine(tooltip)
  local name = tooltip.GetName and tooltip:GetName()
  if not name or not tooltip.NumLines then return end
  for i = 2, tooltip:NumLines() do
    local fs = _G[name .. "TextLeft" .. i]
    local text = fs and fs:GetText()
    if text and text:sub(1, #ENCH_PREFIX) == ENCH_PREFIX then
      fs:SetText("\n|cffffd100" .. ENCH_PREFIX .. "|r" .. text:sub(#ENCH_PREFIX + 1) .. "\n ")
      return
    end
  end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    pcall(markEnchantLine, tooltip)
    local ok = pcall(addTooltipLines, tooltip, data)
    if not ok then return end
  end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local pending
function ns.refreshSoon()
  if pending then return end
  pending = true
  C_Timer.After(0.25, function()
    pending = nil
    if ns.refresh then ns.refresh() end
  end)
end

---------------------------------------------------------------------------
-- Where items come from: ForeverDB (the forever-db library, curseforge.com/wow/addons/forever-db)
-- is the source. It loads on demand (LoadOnDemand) the first time a source is needed. Its rows
-- name a creature, object, vendor or quest and where it is:
--   world spawns  -> instance map IDs (what GetInstanceInfo returns as 8th value)
--   map spots     -> uiMap IDs (C_Map.GetBestMapForUnit)
--   ind           -> area IDs (Forever's new places), converted to the instance map when known
-- Our rows: { kind ("d" drop, "q" quest, "v" vendor), place (0), id, name, chance in %,
--   inst = { [mapID] = true }, maps = { [uiMap] = true }, areas = { [areaID] = true }, world = many sources }
-- ForeverDungeonJournal and AtlasLoot (below) only fill in when ForeverDB knows nothing.
---------------------------------------------------------------------------
local areaName = {}            -- area ID -> name in this client (false: unknown)
local function nameOfArea(id)
  if areaName[id] == nil then
    local n = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id)
    if (type(n) ~= "string" or n == "") and type(ForeverDB) == "table" and ForeverDB.area and ForeverDB.area[id] then
      n = ForeverDB.area[id][1]
    end
    areaName[id] = (type(n) == "string" and n ~= "") and n or false
  end
  return areaName[id] or nil
end
ns.areaName = nameOfArea

-- lower case, typographic apostrophe as ', without a leading "the " ("The Hall of Thanes" = "Hall of Thanes")
local function norm(s)
  if not s then return nil end
  s = s:lower():gsub("\226\128\153", "'")
  return (s:gsub("^the ", ""))
end

local fdbState                 -- nil: not tried, false: not installed / failed, true: loaded
function ns.fdb()
  if fdbState == nil then
    if not _G.ForeverDBAPI then
      local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
      if load and not InCombatLockdown() then pcall(load, "ForeverDB") end
    end
    fdbState = _G.ForeverDBAPI ~= nil
    if not fdbState and not InCombatLockdown() then fdbState = false end
  end
  return fdbState and _G.ForeverDBAPI or nil
end

local instName                 -- instance map ID -> area name, from ForeverDB's area table
local function nameOfInstance(map)
  if not instName then
    instName = {}
    local D = type(ForeverDB) == "table" and ForeverDB or {}
    local area = D.area or {}
    -- the dungeon list names instances best; other areas of the map only when no dungeon does
    for id in pairs(D.dng or {}) do
      local a = area[id]
      if type(a) == "table" and type(a[2]) == "number" and a[2] > 0 and not instName[a[2]] then instName[a[2]] = id end
    end
    for id, a in pairs(area) do
      if type(a) == "table" and type(a[2]) == "number" and a[2] > 0 and not instName[a[2]]
        and type(a[1]) == "string" and not a[1]:find("UNUSED") then instName[a[2]] = id end
    end
  end
  local a = instName[map]
  return a and nameOfArea(a) or nil
end

-- where "c123" / "o45" is
local CONTINENT = { [0] = true, [1] = true }   -- Eastern Kingdoms, Kalimdor: spawns there are world coordinates
local function placesOf(key)
  local A, D = _G.ForeverDBAPI, _G.ForeverDB
  local p = { inst = {}, maps = {}, areas = {}, cont = {} }
  local s = A.Spots(key)
  if s then
    for _, w in pairs(s.world or {}) do
      if type(w) == "table" and w[1] then
        if CONTINENT[w[1]] then
          if #p.cont < 6 then p.cont[#p.cont + 1] = { w[1], w[2], w[3] } end
        else p.inst[w[1]] = true end
      end
    end
    for uiMap in pairs(s.map or {}) do p.maps[uiMap] = true end
  end
  for _, a in ipairs(D.ind and D.ind[key] or {}) do
    p.areas[a] = true
    local inst = D.area and D.area[a] and D.area[a][2]
    if type(inst) == "number" and inst > 0 then p.inst[inst] = true end
  end
  return p
end

local function npcName(id)
  local n = _G.ForeverDBAPI.GetNPC(id)
  if not n then return "" end
  return (n.sub and n.sub ~= "") and (n.name .. ", " .. n.sub) or n.name
end

local srcCache = {}
-- every source of an item, from ForeverDB (an empty table when it knows none, nil without ForeverDB)
function ns.fdbSources(id)
  local A = ns.fdb()
  if not A then return nil end
  if srcCache[id] then return srcCache[id] end
  local out = {}
  local s = A.GetSources(id)
  if s then
    local many = #(s.drops or {}) > 8               -- a world drop: from too many creatures to be a place
    for _, d in ipairs(s.drops or {}) do
      local kind, num = d.source:match("^(%a)(%d+)$")
      num = tonumber(num)
      if num and (kind == "c" or kind == "o") then
        local name = kind == "c" and npcName(num) or ((A.GetObject(num) or {}).name or "")
        local r = { kind == "o" and "o" or "d", 0, num, name, d.chance and math.floor(d.chance * 1000 + 0.5) / 10 or 0 }
        local p = placesOf(kind .. num)
        r.inst, r.maps, r.areas, r.cont, r.world = p.inst, p.maps, p.areas, p.cont, many
        out[#out + 1] = r
      end
    end
    for _, v in ipairs(s.vendors or {}) do
      local num = tonumber(type(v) == "string" and v:match("%d+") or v)
      if num then
        local r = { "v", 0, num, npcName(num) }
        local p = placesOf("c" .. num)
        r.inst, r.maps, r.areas, r.cont = p.inst, p.maps, p.areas, p.cont
        out[#out + 1] = r
      end
    end
    for _, q in ipairs(s.quests or {}) do
      local qd = A.GetQuest(q)
      if qd then
        local f = qd.flags or {}
        local r = { "q", 0, qd.id, qd.title or "", f.allianceOnly and 1 or f.hordeOnly and 2 or 3 }
        r.inst, r.maps, r.areas, r.cont = {}, {}, {}, {}
        for _, g in ipairs(qd.givers or {}) do         -- the quest is where its givers are
          local p = placesOf(type(g) == "string" and g or ("c" .. g))
          for k in pairs(p.inst) do r.inst[k] = true end
          for k in pairs(p.maps) do r.maps[k] = true end
          for k in pairs(p.areas) do r.areas[k] = true end
          for _, c in ipairs(p.cont) do r.cont[#r.cont + 1] = c end
        end
        out[#out + 1] = r
      end
    end
  end
  srcCache[id] = out
  return out
end

-- World coordinates (continent, x, y as the server databases store them) to a zone map position.
-- Which of the two coordinates the map API expects first is worked out once against where you
-- stand (UnitPosition vs. C_Map.GetPlayerMapPosition), so nothing is guessed.
local CONT_MAP = { [0] = 1415, [1] = 1414 }    -- uiMaps of Eastern Kingdoms and Kalimdor
local swapXY                                    -- nil: not known yet
local function calibrate()
  if swapXY ~= nil or not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D and UnitPosition) then return end
  local a, b, _, cont = UnitPosition("player")
  local m = C_Map.GetBestMapForUnit("player")
  local pos = m and C_Map.GetPlayerMapPosition(m, "player")
  if not (a and cont and CONT_MAP[cont] and pos) then return end
  local px, py = pos:GetXY()
  local function err(x, y)
    local ok, _, mp = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(x, y), m)
    if not ok or not mp then return 9 end
    local mx, my = mp:GetXY()
    return math.abs(mx - px) + math.abs(my - py)
  end
  local e1, e2 = err(a, b), err(b, a)
  if math.min(e1, e2) < 0.01 then swapXY = e2 < e1 end
end
local function worldToMap(cont, x, y, uiMap)
  calibrate()
  if swapXY == nil then return nil end
  if swapXY then x, y = y, x end
  local ok, _, mp = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(x, y), uiMap)
  if not ok or not mp then return nil end
  local mx, my = mp:GetXY()
  return mx, my
end
-- the zone a world spawn lies in (uiMap, name), via the continent map
local function zoneOfSpawn(c)
  local cm = CONT_MAP[c[1]]
  if not cm then return nil end
  local mx, my = worldToMap(c[1], c[2], c[3], cm)     -- both values: "cm and f()" would keep only the first
  if not mx or not my or mx < 0 or mx > 1 or my < 0 or my > 1 then return nil end
  local info = C_Map.GetMapInfoAtPosition and C_Map.GetMapInfoAtPosition(cm, mx, my)
  return info and info.mapID, info and info.name
end
ns.zoneOfSpawn = zoneOfSpawn

-- the place you are in
function ns.here()
  local names, shown, maps = {}, nil, {}
  local inInstance = IsInInstance()
  if inInstance then
    local n = GetInstanceInfo()
    if n and n ~= "" then names[norm(n)] = true; shown = n end
  end
  for _, f in ipairs({ GetRealZoneText, GetZoneText }) do
    local n = f and f()
    if n and n ~= "" then names[norm(n)] = true; shown = shown or n end
  end
  if C_Map and C_Map.GetBestMapForUnit then
    local id, guard = C_Map.GetBestMapForUnit("player"), 0
    while id and id > 0 and guard < 6 do
      local info = C_Map.GetMapInfo(id)
      if not info or (Enum and Enum.UIMapType and info.mapType <= Enum.UIMapType.Continent) then break end
      maps[id] = true
      names[norm(info.name)] = true
      id = info.parentMapID; guard = guard + 1
    end
  end
  local instanceID = inInstance and select(8, GetInstanceInfo()) or nil
  local zoneMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local cont = not inInstance and UnitPosition and select(4, UnitPosition("player")) or nil
  return { name = shown or "?", names = names, maps = maps, instance = inInstance, instanceID = instanceID, areas = {},
    zoneMap = zoneMap, continent = cont }
end

-- is a ForeverDB row at this place?
local function fdbHere(r, here)
  if r.world then return false end
  if here.instanceID and r.inst and r.inst[here.instanceID] then return true end
  if not here.instance then
    for m in pairs(r.maps or {}) do if here.maps[m] then return true end end
    -- spawns in world coordinates: inside the zone you are in?
    for _, c in ipairs(r.cont or {}) do
      if c[1] == here.continent and here.zoneMap then
        local mx, my = worldToMap(c[1], c[2], c[3], here.zoneMap)
        if mx and mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then return true end
      end
    end
  end
  for a in pairs(r.areas or {}) do
    local n = nameOfArea(a)
    if n and here.names[norm(n)] then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- More sources from addons you have installed (read at runtime, nothing of theirs is shipped):
--   ForeverDungeonJournal: bosses with NPC IDs and their loot, quest rewards per dungeon
--   AtlasLoot Classic (Forever): loot per boss for every dungeon and raid
-- Rows look like ns.SOURCES rows plus .place = the instance name they belong to (lower case,
-- without a wing: "dire maul: east" -> "dire maul"), so they can be matched by name as well.
---------------------------------------------------------------------------
local ext, extFDJ, extAtlas            -- item ID -> rows; each addon's part is added once its data is there
local function plain(s)
  if type(s) ~= "string" then return nil end
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s*%b()%s*$", "")
  return s:lower():gsub("\226\128\153", "'"):match("^%s*(.-)%s*$")
end
local function base(name)
  local n = plain(name)
  n = n and (n:match("^(.-):") or n)
  return n and (n:gsub("^the ", ""))
end
local function addRow(id, row)
  id = tonumber(id)
  if not id then return end
  ext[id] = ext[id] or {}
  ext[id][#ext[id] + 1] = row
end

local function fromFDJ()
  local F = _G.ForeverDungeonJournal_NS
  if type(F) ~= "table" or type(F.DB) ~= "table" then return end
  local byInstance = {}
  for instID, name in pairs(type(F.INSTANCE_ID_TO_DUNGEON) == "table" and F.INSTANCE_ID_TO_DUNGEON or {}) do
    byInstance[name] = instID
  end
  for name, d in pairs(F.DB) do
    if type(d) == "table" then
      local place, inst = base(name), byInstance[name]
      for _, b in ipairs(type(d.bosses) == "table" and d.bosses or {}) do
        for _, it in ipairs(type(b.loot) == "table" and b.loot or {}) do
          local r = { "d", 0, tonumber(b.npcID) or 0, b.name or "", 0 }
          r.place, r.inst, r.placeName = place, inst, name
          addRow(it[1], r)
        end
      end
      for _, q in ipairs(type(d.quests) == "table" and d.quests or {}) do
        local side = q.faction == "Alliance" and 1 or q.faction == "Horde" and 2 or 3
        for _, it in ipairs(type(q.rewardItems) == "table" and q.rewardItems or {}) do
          local r = { "q", 0, tonumber(q.id) or 0, q.name or "", side }
          r.place, r.inst, r.placeName = place, inst, name
          addRow(it[1], r)
        end
      end
    end
  end
end

local ATLAS_MOD = "AtlasLootClassic_DungeonsAndRaids"
local function fromAtlas()
  local AL = _G.AtlasLoot
  local st = AL and AL.ItemDB and AL.ItemDB.Storage and AL.ItemDB.Storage[ATLAS_MOD]
  if type(st) ~= "table" then return false end
  for _, c in pairs(st) do
    if type(c) == "table" and type(c.items) == "table" then
      local place, area = base(c.name), tonumber(c.MapID) or 0
      for _, boss in pairs(c.items) do
        if type(boss) == "table" then
          local bossName = plain(boss.name) and boss.name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or ""
          local seen = {}
          for dif, list in pairs(boss) do
            if type(dif) == "number" and type(list) == "table" then
              for _, it in ipairs(list) do
                local id = type(it) == "table" and tonumber(it[2])
                if id and not seen[id] then
                  seen[id] = true
                  local r = { "d", area, tonumber(boss.npcID) or 0, bossName, 0 }
                  r.place, r.placeName = place, c.name and c.name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                  addRow(id, r)
                end
              end
            end
          end
        end
      end
    end
  end
  return true
end

-- builds the index; AtlasLoot loads its data on demand, so that part follows when it's there
function ns.extSources()
  ext = ext or {}
  if not extFDJ then
    local F = _G.ForeverDungeonJournal_NS
    if type(F) == "table" and type(F.DB) == "table" then extFDJ = true; pcall(fromFDJ) end
  end
  if not extAtlas and _G.AtlasLoot and _G.AtlasLoot.Loader and not InCombatLockdown() then
    extAtlas = "loading"
    local function done()
      local ok, built = pcall(fromAtlas)
      extAtlas = (ok and built) and true or false
      if extAtlas and ns.refreshSoon then ns.refreshSoon() end
    end
    local ok, r = pcall(_G.AtlasLoot.Loader.LoadModule, _G.AtlasLoot.Loader, ATLAS_MOD, done)
    if not ok or (r ~= nil and r ~= true) then extAtlas = nil end   -- try again next time
  end
  return ext
end

-- does an extra row belong to this place?
function ns.extHere(r, here)
  if r[2] and r[2] > 0 and here.areas[r[2]] then return true end
  if r.inst and here.instanceID and r.inst == here.instanceID then return true end
  return r.place ~= nil and here.names[r.place] == true
end

-- the sources of an item at this place: ForeverDB first; the installed addons only when ForeverDB
-- has nothing for the item (or isn't there)
function ns.sourcesHere(id, here)
  local out, seen = {}, {}
  local faction = UnitFactionGroup("player")
  local function sideOK(r)
    return r[1] ~= "q" or not r[5] or r[5] == 3 or r[5] == 0
      or (r[5] == 1 and faction == "Alliance") or (r[5] == 2 and faction == "Horde")
  end
  local function add(r)
    local key = r[1] .. ":" .. (r[3] ~= 0 and r[3] or (r[4] or ""))
    if not seen[key] and sideOK(r) then seen[key] = true; out[#out + 1] = r end
  end
  local rows = ns.fdbSources(id)
  for _, r in ipairs(rows or {}) do if fdbHere(r, here) then add(r) end end
  if not rows or #rows == 0 or #out == 0 then
    for _, r in ipairs(ns.extSources()[id] or {}) do if ns.extHere(r, here) then add(r) end end
  end
  return out
end

-- every known source of an item, wherever it is: ForeverDB, or the installed addons when it has none
function ns.knownSources(id)
  local rows = ns.fdbSources(id)
  if rows and #rows > 0 then return rows end
  return ns.extSources()[id] or {}
end

-- the place of a source row, in the client's language when it can
function ns.sourcePlace(r)
  if r.world then return nil end
  for a in pairs(r.areas or {}) do local n = nameOfArea(a); if n then return n end end
  for m in pairs(r.inst or {}) do local n = nameOfInstance(m); if n then return n end end
  for m in pairs(r.maps or {}) do
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    if info and info.name then return info.name end
  end
  for _, c in ipairs(r.cont or {}) do
    local _, name = zoneOfSpawn(c)
    if name then return name end
  end
  return r.placeName
end

-- one line for a source row
function ns.sourceText(r, withPlace)
  local t = ns.sourceTextOnly(r)
  local place = withPlace and ns.sourcePlace(r)
  return place and (t .. ", " .. place) or t
end

function ns.sourceTextOnly(r)
  local k = r[1]
  if k == "d" and r.world then return "World drop" end
  if k == "d" then
    local pct = r[5] or 0
    local chance = pct >= 1 and string.format("%d%%", math.floor(pct + 0.5)) or pct > 0 and string.format("%.1f%%", pct) or nil
    return "Drop: " .. ((r[4] and r[4] ~= "") and r[4] or "trash mobs") .. (chance and (" |cff9d9d9d(" .. chance .. ")|r") or "")
  elseif k == "q" then return "Quest: " .. r[4]
  elseif k == "v" then return "Vendor: " .. r[4]
  elseif k == "o" then return "Object: " .. r[4] end
  return r[4] or "?"
end

---------------------------------------------------------------------------
-- An item you could get (loot, roll): is it better than what you wear, and by how much?
-- Returns the stat changes as text ("+17 Heal  +3 Int") and the gain in your role's value.
---------------------------------------------------------------------------
function ns.upgradeText(link)
  if not link or (secret and secret(link)) then return nil end
  local id = C_Item.GetItemInfoInstant(link)
  if not id or not ns.canUse(id) then return nil end
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(link)
  if not equipLoc or not EQUIP_SLOTS[equipLoc] then return nil end
  for _, sl in ipairs(EQUIP_SLOTS[equipLoc]) do
    if GetInventoryItemLink("player", sl) == link then return nil end
  end
  local base = ns.compareBase(equipLoc) or {}           -- empty slot: everything is a gain
  local cand = ns.linkStats(link) or ns.itemStats(id)
  if not cand then return nil end
  local gain = ns.value(cand) - ns.value(base)
  if gain <= 0 then return nil end
  local parts = {}
  for _, st in ipairs(ns.STATS) do
    local d = ns.delta(base, cand, st[1])
    if d and d ~= 0 then parts[#parts + 1] = ns.fmtDelta(d, st[1]) .. " " .. st[2] end
  end
  local hit = ns.guideIndex[id]
  local tag = hit and hit.entry.rank:find("BiS") and not hit.entry.rank:find("Pre") and "|cffff8000BiS|r  " or ""
  return tag .. table.concat(parts, "  "), gain
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, arg)
  if event == "ADDON_LOADED" and arg == ADDON then
    NodoArmoryDB = NodoArmoryDB or {}
    if NodoArmoryDB.open == nil then NodoArmoryDB.open = true end
    if NodoArmoryDB.tooltip == nil then NodoArmoryDB.tooltip = true end
  elseif event == "PLAYER_LOGIN" then
    ns.setSpec()
    -- warm the item cache for every guide item and material
    for _, list in pairs(ns.guide) do
      for _, e in ipairs(list) do
        pcall(C_Item.RequestLoadItemDataByID, e.id)
        for _, m in ipairs(e.mats or {}) do pcall(C_Item.RequestLoadItemDataByID, m[1]) end
      end
    end
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    self:RegisterEvent("BAG_UPDATE_DELAYED")
    self:RegisterEvent("PLAYER_LEVEL_UP")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    self:RegisterEvent("ZONE_CHANGED")
    self:RegisterEvent("ZONE_CHANGED_INDOORS")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    if ns.init then ns.init() end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    ns.clearEquipped(); ns.refreshSoon()
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if ns.guideIndex[arg] then cache["i" .. arg] = nil end
    ns.refreshSoon()
  else
    ns.refreshSoon()
  end
end)

SLASH_NODOARMORY1 = "/na"
SLASH_NODOARMORY2 = "/nodoarmory"
SlashCmdList.NODOARMORY = function(arg)
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  local sc = arg:match("^scale%s+([%d%.]+)")
  if sc then
    NodoArmoryDB.scale = math.max(0.6, math.min(1.6, tonumber(sc)))
    if NodoArmoryPanel then NodoArmoryPanel:SetScale(NodoArmoryDB.scale) end
    print("|cffffd100NodoArmory:|r scale " .. NodoArmoryDB.scale)
    return
  end
  if arg == "ej" then ns.probeJournal(); return end
  if arg == "dump" then
    if not (CharacterFrame and CharacterFrame:IsShown()) then
      print("|cffffd100NodoArmory:|r open your character frame first, then /na dump")
    else
      ns.dump("char")
    end
    return
  end
  if arg == "tooltip" then
    NodoArmoryDB.tooltip = not NodoArmoryDB.tooltip
    print("|cffffd100NodoArmory:|r tooltip line " .. (NodoArmoryDB.tooltip and "on" or "off"))
  else
    if ns.toggle then ns.toggle() end
  end
end

---------------------------------------------------------------------------
-- Click on an item: open where it comes from.
--   1. Dungeon Journal (ForeverDungeonJournal) when a boss drops it
--   2. AtlasLoot: the loot table that contains it
--   3. Dungeon Journal for any other source it knows (dungeon quests)
---------------------------------------------------------------------------
local function fdj()
  local f = _G.ForeverDungeonJournal_NS
  return (f and f.OpenItemSource) and f or nil
end

-- loot table of an item in one loaded AtlasLoot module: content, boss index, difficulty
local function alFind(id, mod)
  local AL = _G.AtlasLoot
  local st = AL.ItemDB.Storage and AL.ItemDB.Storage[mod]
  if type(st) ~= "table" then return end
  local gv = AL.db and AL.db.GUI and AL.db.GUI.selectedGameVersion
  local fallback
  for content, c in pairs(st) do
    if type(c) == "table" and type(c.items) == "table" then
      for bi, boss in pairs(c.items) do
        if type(bi) == "number" and type(boss) == "table" then
          for dif, list in pairs(boss) do
            if type(dif) == "number" and type(list) == "table" then
              for _, it in ipairs(list) do
                if type(it) == "table" and tonumber(it[2]) == id then
                  if not c.gameVersion or c.gameVersion == 0 or c.gameVersion == gv then return content, bi, dif end
                  fallback = fallback or { content, bi, dif }
                end
              end
            end
          end
        end
      end
    end
  end
  if fallback then return fallback[1], fallback[2], fallback[3] end
end

local function alOpen(mod, content, boss, dif)
  local AL = _G.AtlasLoot
  local f = AL.GUI and AL.GUI.frame
  if not f then return false end
  if not f:IsShown() then f:Show() end
  local sel = AL.db.GUI.selected
  sel[2] = content                       -- the module switch keeps this content selected
  f.moduleSelect:SetSelected(mod)
  C_Timer.After(0, function()
    pcall(f.subCatSelect.SetSelected, f.subCatSelect, content)
    pcall(f.boss.SetSelected, f.boss, boss)
    if f.difficulty then pcall(f.difficulty.SetSelected, f.difficulty, dif) end
  end)
  return true
end

local function alSearch(id, done, prefer)
  local AL = _G.AtlasLoot
  if not (AL and AL.Loader and AL.ItemDB and AL.GUI and AL.GUI.frame and AL.db) then return done(false) end
  local mods = {}
  local list = AL.Loader:GetLootModuleList() or {}
  for _, group in ipairs({ list.module or {}, list.custom or {} }) do
    for _, m in ipairs(group) do mods[#mods + 1] = m.addonName end
  end
  -- dungeons and raids first, they hold the boss drops
  table.sort(mods, function(a, b)
    local key = prefer or "Dungeon"
    local pa, pb = a:find(key) and 0 or 1, b:find(key) and 0 or 1
    if pa ~= pb then return pa < pb end
    return a < b
  end)
  local i = 0
  local function nextMod()
    i = i + 1
    local mod = mods[i]
    if not mod then return done(false) end
    local function check()
      local ok, c, b, d = pcall(alFind, id, mod)
      if ok and c then done(alOpen(mod, c, b, d)) else nextMod() end
    end
    local r = AL.Loader:LoadModule(mod, check)
    if r ~= nil and r ~= true then nextMod() end   -- disabled, missing or in combat: skip
  end
  nextMod()
end

function ns.sourceTargets()
  local t = {}
  if fdj() then t[#t + 1] = "Dungeon Journal" end
  if _G.AtlasLoot and _G.AtlasLoot.GUI then t[#t + 1] = "AtlasLoot" end
  return t
end

-- an enchant's source: an item (kit, arcanum, mantle ...) like any item; a recipe in AtlasLoot's
-- crafting tables, which list enchants by their spell
function ns.openEnchantSource(e)
  local kind, id = (e.wh or ""):match("^(%a+)=(%d+)")
  id = tonumber(id)
  if not id then return end
  if kind == "item" then return ns.openSource(id) end
  alSearch(id, function(found)
    if not found then
      print("|cffffd100NodoArmory:|r " .. e.n .. " is not in AtlasLoot's crafting tables - here is the Wowhead link.")
      ns.copyURL(ns.enchantURL(e))
    end
  end, "Crafting")
end

function ns.openSource(id)
  if not id then return end
  local f = fdj()
  if f and f.BossDropSource and f.BossDropSource(id) then
    local ok, opened = pcall(f.OpenItemSource, id)
    if ok and opened then return end
  end
  alSearch(id, function(found)
    if found then return end
    if f and f.GetItemSource and f.GetItemSource(id) then
      local ok, opened = pcall(f.OpenItemSource, id)
      if ok and opened then return end
    end
    print("|cffffd100NodoArmory:|r no loot table for this item in Dungeon Journal or AtlasLoot - here is the Wowhead link.")
    ns.copyLink(id)
  end)
end

-- "/na dump": records how frames of this client are built (side tabs of the character
-- frame, loot window, roll frames), so new UI fits in. Written to NodoArmoryDB.dump (SavedVariables).

local function regionInfo(r)
  local t = { type = r:GetObjectType(), name = r:GetName(), layer = r.GetDrawLayer and r:GetDrawLayer() or nil,
    shown = r:IsShown(), w = math.floor((r:GetWidth() or 0) + 0.5), h = math.floor((r:GetHeight() or 0) + 0.5) }
  if t.type == "Texture" then
    t.atlas = r.GetAtlas and r:GetAtlas() or nil
    t.tex = r.GetTexture and r:GetTexture() or nil
    t.coords = r.GetTexCoord and { r:GetTexCoord() } or nil
    t.blend = r.GetBlendMode and r:GetBlendMode() or nil
    local cr, cg, cb, ca = r:GetVertexColor()
    t.color = { cr, cg, cb, ca }
  elseif t.type == "FontString" then
    t.text = r:GetText()
  end
  t.points = {}
  for i = 1, r:GetNumPoints() do
    local p, rel, rp, x, y = r:GetPoint(i)
    t.points[i] = { p, rel and (rel.GetName and rel:GetName() or tostring(rel)) or nil, rp, x, y }
  end
  return t
end

local function frameInfo(f, depth)
  local t = regionInfo(f)
  t.level = f.GetFrameLevel and f:GetFrameLevel() or nil
  t.strata = f.GetFrameStrata and f:GetFrameStrata() or nil
  local l, b = f:GetLeft(), f:GetBottom()
  t.abs = { l and math.floor(l) or nil, b and math.floor(b) or nil }
  if f.GetID then t.id = f:GetID() end
  t.regions = {}
  for _, r in ipairs({ f:GetRegions() }) do t.regions[#t.regions + 1] = regionInfo(r) end
  for _, key in ipairs({ "Icon", "icon", "IconTexture", "Name", "Text", "Border", "Highlight" }) do
    if type(f[key]) == "table" and f[key].GetObjectType then t["key_" .. key] = f[key]:GetObjectType() end
  end
  if depth > 0 then
    t.children = {}
    for _, c in ipairs({ f:GetChildren() }) do t.children[#t.children + 1] = frameInfo(c, depth - 1) end
  end
  return t
end

local function globalsLike(pattern)
  local out = {}
  for k, v in pairs(_G) do
    if type(k) == "string" and k:find(pattern) then out[#out + 1] = k .. "=" .. type(v) end
  end
  table.sort(out)
  return out
end

local armed = false
function ns.dump(what)
  NodoArmoryDB.dump = NodoArmoryDB.dump or {}
  local d = NodoArmoryDB.dump
  if what == "char" then
    d.time = date("%Y-%m-%d %H:%M:%S")
    d.build = { GetBuildInfo() }
    d.charFrame = frameInfo(CharacterFrame, 1)
    if PaperDollFrame then d.paperDoll = frameInfo(PaperDollFrame, 1) end
    d.tabs = {}
    for i = 1, 10 do
      local tab = _G["CharacterFrameTab" .. i]
      if tab then d.tabs[i] = frameInfo(tab, 2) end
    end
    -- everything to the right of the character frame (the side tab column)
    d.rightOf = {}
    local cfRight = CharacterFrame:GetRight() or 0
    local function scan(parent, path)
      for _, c in ipairs({ parent:GetChildren() }) do
        local l = c:GetLeft()
        if l and l >= cfRight - 80 and c ~= ns.panelFrame() then
          local info = frameInfo(c, 2); info.path = path
          d.rightOf[#d.rightOf + 1] = info
        end
      end
    end
    scan(CharacterFrame, "CharacterFrame")
    if PaperDollFrame then scan(PaperDollFrame, "PaperDollFrame") end
    d.tabGlobals = globalsLike("Tab")
    d.instance = { GetInstanceInfo() }
    d.zone = { GetRealZoneText(), GetZoneText(), GetSubZoneText(), C_Map and C_Map.GetBestMapForUnit("player") }
    d.ej = { EJ_GetLootInfoByIndex = type(EJ_GetLootInfoByIndex), C_EncounterJournal = type(C_EncounterJournal),
      GetLootInfoByIndex = C_EncounterJournal and type(C_EncounterJournal.GetLootInfoByIndex) or nil,
      GetAreaInfo = C_Map and type(C_Map.GetAreaInfo) or nil }
    armed = true
    print("|cffffd100NodoArmory:|r character frame recorded. Now loot something (and, if you can, roll on an item), then /reload.")
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("LOOT_OPENED")
f:RegisterEvent("START_LOOT_ROLL")
f:SetScript("OnEvent", function(_, event, rollID)
  if not armed then return end
  C_Timer.After(0.3, function()
    local d = NodoArmoryDB.dump
    if event == "LOOT_OPENED" and not d.loot then
      d.loot = LootFrame and frameInfo(LootFrame, 4) or "no LootFrame"
      d.lootGlobals = globalsLike("^Loot")
      d.lootItems = {}
      for i = 1, GetNumLootItems() do d.lootItems[i] = GetLootSlotLink(i) or "?" end
      print("|cffffd100NodoArmory:|r loot window recorded.")
    elseif event == "START_LOOT_ROLL" and not d.roll then
      d.roll = {}
      for i = 1, 4 do
        local g = _G["GroupLootFrame" .. i]
        if g then d.roll[i] = frameInfo(g, 3) end
      end
      d.rollGlobals = globalsLike("GroupLoot")
      d.rollID = rollID
      print("|cffffd100NodoArmory:|r roll frame recorded.")
    end
  end)
end)

-- "/na ej": does this client's own Encounter Journal know the loot of dungeons and raids?
-- Records tiers, instances, encounters and how many loot items each has (NodoArmoryDB.ej).
function ns.probeJournal()
  local out = { time = date("%Y-%m-%d %H:%M:%S"), tiers = {}, api = {
    EJ_GetNumTiers = type(EJ_GetNumTiers), EJ_GetInstanceByIndex = type(EJ_GetInstanceByIndex),
    EJ_GetNumLoot = type(EJ_GetNumLoot), GetLootInfoByIndex = C_EncounterJournal and type(C_EncounterJournal.GetLootInfoByIndex),
    SetSlotFilter = C_EncounterJournal and type(C_EncounterJournal.SetSlotFilter), EJ_SetLootFilter = type(EJ_SetLootFilter) } }
  if not (EJ_GetInstanceByIndex and EJ_SelectInstance) then
    NodoArmoryDB.ej = out; print("|cffffd100NodoArmory:|r no Encounter Journal API in this client"); return
  end
  pcall(EJ_SetLootFilter, 0, 0)
  if C_EncounterJournal and C_EncounterJournal.SetSlotFilter and Enum and Enum.ItemSlotFilterType then
    pcall(C_EncounterJournal.SetSlotFilter, Enum.ItemSlotFilterType.NoFilter)
  end
  local tiers = (EJ_GetNumTiers and EJ_GetNumTiers()) or 1
  local totalLoot = 0
  for tier = 1, tiers do
    if EJ_SelectTier then pcall(EJ_SelectTier, tier) end
    local t = { tier = tier, name = EJ_GetTierInfo and EJ_GetTierInfo(tier) or nil, instances = {} }
    for _, raid in ipairs({ false, true }) do
      for i = 1, 100 do
        local ok, instID, name = pcall(EJ_GetInstanceByIndex, i, raid)
        if not ok or not instID then break end
        pcall(EJ_SelectInstance, instID)
        local inst = { id = instID, name = name, raid = raid, encounters = {} }
        local mapID = select(10, EJ_GetInstanceInfo(instID))
        inst.mapID = mapID
        for e = 1, 40 do
          local okE, encName, _, encID = pcall(EJ_GetEncounterInfoByIndex, e, instID)
          if not okE or not encName then break end
          pcall(EJ_SelectEncounter, encID)
          local n = EJ_GetNumLoot and EJ_GetNumLoot() or 0
          local sample = {}
          for k = 1, math.min(n, 3) do
            local info = C_EncounterJournal and C_EncounterJournal.GetLootInfoByIndex and C_EncounterJournal.GetLootInfoByIndex(k)
            if info then sample[#sample + 1] = (info.itemID or "?") .. ":" .. (info.name or "") end
          end
          local _, _, _, _, _, _, npcID = EJ_GetCreatureInfo and EJ_GetCreatureInfo(1, encID)
          inst.encounters[#inst.encounters + 1] = { id = encID, name = encName, loot = n, sample = sample, npc = npcID }
          totalLoot = totalLoot + n
        end
        t.instances[#t.instances + 1] = inst
      end
    end
    out.tiers[#out.tiers + 1] = t
  end
  out.totalLoot = totalLoot
  NodoArmoryDB.ej = out
  print(("|cffffd100NodoArmory:|r Encounter Journal: %d loot entries recorded - /reload to save"):format(totalLoot))
end
