-- NodoArmory recipes: which items this character can craft.
-- Read whenever a profession window is open (TRADE_SKILL_* and, for classic Enchanting, CRAFT_*)
-- and kept per character in NodoArmoryDB.recipes["Realm-Name"][profession] = { time, items }.
-- Professions are stored under their English name (the guide's), matched through the
-- profession spell, so this works in every client language.
local ADDON, ns = ...

local PROF_SPELL = {
  Alchemy = 2259, Blacksmithing = 2018, Enchanting = 7411, Engineering = 4036,
  Leatherworking = 2108, Tailoring = 3908, Cooking = 2550, ["First Aid"] = 3273,
  Mining = 2575, Fishing = 7620,
}

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and n then return n end
  end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

-- localized profession name -> English name
local english
local function toEnglish(loc)
  if not english then
    english = {}
    for en, id in pairs(PROF_SPELL) do
      local n = spellName(id)
      if n then english[n:lower()] = en end
      english[en:lower()] = en
    end
  end
  return loc and english[loc:lower()] or loc
end

local function charKey()
  local name = UnitName("player")
  if not name then return nil end
  return (ns.realmName and ns.realmName() or "?") .. "-" .. name
end

local function store(prof, items)
  if not prof or not next(items) then return end
  local key = charKey()
  if not key then return end
  NodoArmoryDB.recipes = NodoArmoryDB.recipes or {}
  local mine = NodoArmoryDB.recipes[key] or {}
  NodoArmoryDB.recipes[key] = mine
  mine[toEnglish(prof)] = { time = time(), items = items }
  if ns.refreshSoon then ns.refreshSoon() end
end

local function itemIdFromLink(link)
  return link and tonumber(link:match("item:(%d+)"))
end

local function readClassic()
  if not GetNumTradeSkills or not GetTradeSkillLine then return false end
  local prof = GetTradeSkillLine()
  if not prof or prof == "UNKNOWN" then return false end
  local items = {}
  for i = 1, GetNumTradeSkills() do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind ~= "header" and kind ~= "subheader" then
      local id = itemIdFromLink(GetTradeSkillItemLink(i))
      if id then items[id] = true end
    end
  end
  store(prof, items)
  return true
end

local function readModern()
  local T = C_TradeSkillUI
  if not T or not T.GetAllRecipeIDs or not T.GetBaseProfessionInfo then return false end
  local base = T.GetBaseProfessionInfo()
  local prof = base and base.professionName
  if not prof or prof == "" then return false end
  local items = {}
  for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
    local info = T.GetRecipeInfo(id)
    if info and info.learned then
      local s = T.GetRecipeSchematic and T.GetRecipeSchematic(id, false)
      if s and s.outputItemID then items[s.outputItemID] = true end
    end
  end
  store(prof, items)
  return true
end

-- classic Enchanting (and Beast Training) uses the craft window
local function readCraft()
  if not GetNumCrafts or not GetCraftDisplaySkillLine then return end
  local prof = GetCraftDisplaySkillLine()
  if not prof then return end
  local items = {}
  for i = 1, GetNumCrafts() do
    local name, _, kind = GetCraftInfo(i)
    if name and kind ~= "header" then
      local id = itemIdFromLink(GetCraftItemLink and GetCraftItemLink(i))
      if id then items[id] = true end
    end
  end
  store(prof, items)
end

local function readTradeSkill()
  local ok, done = pcall(readClassic)
  if ok and done then return end
  pcall(readModern)
end

-- does this character have the profession at all?
local function hasProf(prof)
  local loc = PROF_SPELL[prof] and spellName(PROF_SPELL[prof])
  if not loc then return nil end
  loc = loc:lower()
  if GetNumSkillLines then
    for i = 1, GetNumSkillLines() do
      local name, isHeader = GetSkillLineInfo(i)
      if not isHeader and name and name:lower() == loc then return true end
    end
    return false
  elseif GetProfessions then
    for _, idx in pairs({ GetProfessions() }) do
      local name = idx and GetProfessionInfo(idx)
      if name and name:lower() == loc then return true end
    end
    return false
  end
end

-- recipes NodoLink stored before 0.12.0 (only when NodoArmory hasn't read that profession yet)
local function fromNodoLink(itemID, prof)
  local db = NodoLinkDB
  if type(db) ~= "table" or type(db.chars) ~= "table" then return nil end
  local key = charKey()
  local c = key and db.chars[key]
  if not c then
    local me = UnitName("player")
    for _, ch in pairs(db.chars) do if ch.name == me then c = ch; break end end
  end
  if not c or not c.recipes then return nil end
  for p, list in pairs(c.recipes) do
    if not prof or toEnglish(p) == prof then
      for _, r in ipairs(list.list or {}) do if r.item == itemID then return true end end
      if prof then return false end
    end
  end
end

-- true: known; false: not known; nil: profession window not opened yet
function ns.recipeKnown(itemID, prof)
  local mine = NodoArmoryDB.recipes and NodoArmoryDB.recipes[charKey() or ""]
  if mine then
    if prof and mine[prof] then return mine[prof].items[itemID] == true end
    if not prof then
      for _, p in pairs(mine) do if p.items[itemID] then return true end end
    end
  end
  local old = fromNodoLink(itemID, prof)
  if old ~= nil then return old end
  if mine and not prof and next(mine) then return false end
end

-- status of the recipe for a crafted item: text, and whether buying the recipe is worth showing
function ns.recipeStatus(itemID, prof)
  if prof and not PROF_SPELL[prof] then prof = nil end   -- "Crafted": the guide doesn't say which
  if prof and hasProf(prof) == false then
    return "|cff999999not your profession|r", false
  end
  local known = ns.recipeKnown(itemID, prof)
  if known then return "|cff40ff40recipe known|r", false end
  if known == false then return "|cffff5050recipe missing|r", true end
  return "|cff999999open " .. (prof or "your profession") .. " once to check the recipe|r", false
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
  if event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
    pcall(readCraft)
  else
    readTradeSkill()
  end
end)
