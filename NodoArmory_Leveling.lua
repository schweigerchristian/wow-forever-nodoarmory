-- NodoArmory while levelling: below the level cap the class guides' end-game lists don't help, so
-- every slot also gets the items you can get from ForeverDB (forever-db): drops, quest rewards,
-- vendors and crafted items up to "your level + max. levels above me" (setting, default 10),
-- that you can use and that are better than what you wear. The guide ranks (Pre-BiS …) only show
-- from level 50.
local ADDON, ns = ...

ns.RANKS_FROM_LEVEL = 50

-- inventory type (Enum.InventoryType, ForeverDB's item slot) -> NodoArmory slot group(s)
local INVTYPE_G = {
  [1] = { "head" }, [2] = { "neck" }, [3] = { "shoulder" }, [5] = { "chest" }, [20] = { "chest" },
  [6] = { "waist" }, [7] = { "legs" }, [8] = { "feet" }, [9] = { "wrist" }, [10] = { "hands" },
  [11] = { "finger" }, [12] = { "trinket" }, [16] = { "back" },
  [13] = { "mainhand", "offhand1h" }, [21] = { "mainhand" }, [17] = { "mainhand" },
  [22] = { "offhand1h" }, [14] = { "offhand" }, [23] = { "offhand" },
  [15] = { "relic" }, [25] = { "relic" }, [26] = { "relic" }, [28] = { "relic" },
}
-- classes that can wield a one-hander in the off hand (classic: rogues from the start,
-- warriors and hunters from level 20)
local DUAL = { ROGUE = 1, WARRIOR = 20, HUNTER = 20 }

function ns.ranksShown() return (UnitLevel("player") or 0) >= ns.RANKS_FROM_LEVEL end

-- highest required level shown: your level + the setting
function ns.levelCap()
  local above = NodoArmoryDB.maxAbove or 10
  return math.min(60, (UnitLevel("player") or 1) + above)
end

-- the level from which an item is worth looking at: its required level. Items without one (the
-- tier 0.5 sets) or with one far below their item level (new Forever items listed as level 1,
-- e.g. Greatflank Flayer, item level 60) count from their item level - 5, the usual gap between
-- item level and required level. ForeverDB first, else the client.
local MAX_GAP = 15
local function effectiveLevel(req, ilvl)
  if ilvl and ilvl > 0 and (not req or req <= 0 or ilvl - req > MAX_GAP) then
    return math.min(60, math.max(1, req or 0, ilvl - 5))   -- never above the level cap
  end
  return req
end

-- quest rewards: the level from which the quest can be taken (ForeverDB's quest table:
-- name, level, minimum level), the lowest of the item's reward quests
local function questLevel(D, id)
  local best
  for _, q in ipairs(D.rew and D.rew[id] or {}) do
    local row = D.quest and D.quest[q]
    local lv = row and (row[3] or row[2])
    if type(lv) == "number" and lv > 0 and (not best or lv < best) then best = lv end
  end
  return best
end

-- an item's level for the list: a quest reward counts from its quest's minimum level (the
-- game gates many new Forever rewards only through the quest), anything else from its
-- required level, or from item level - 5 where that is missing or implausible
local function levelOf(D, id, r)
  local q = questLevel(D, id)
  if q then return math.min(60, math.max(r[3] or 0, q)) end
  return effectiveLevel(r[3], r[4])
end

function ns.reqLevel(id)
  if ns.fdb then ns.fdb() end
  local D = _G.ForeverDB
  local r = D and D.item and D.item[id]
  if r then return levelOf(D, id, r) end
  local _, _, _, ilvl, req = C_Item.GetItemInfo(id)
  return effectiveLevel(req, ilvl)
end

---------------------------------------------------------------------------
-- Index: every wearable item ForeverDB knows a source for, per slot group
---------------------------------------------------------------------------
local index

local function obtainable(D, id)
  return (D.drop and D.drop[id]) or (D.odrop and D.odrop[id]) or (D.idrop and D.idrop[id])
    or (D.vend and D.vend[id]) or (D.rew and D.rew[id]) or (D.rmade and D.rmade[id])
end

-- an item that only comes from quests of the other faction is left out
local function otherFactionOnly(D, id)
  if (D.drop and D.drop[id]) or (D.odrop and D.odrop[id]) or (D.idrop and D.idrop[id])
    or (D.vend and D.vend[id]) or (D.rmade and D.rmade[id]) then return false end
  local mine = UnitFactionGroup("player") == "Horde" and "H" or "A"
  local other = mine == "H" and "A" or "H"
  for _, q in ipairs(D.rew and D.rew[id] or {}) do
    local f = D.qflag and D.qflag[q] or ""
    if not f:find(other, 1, true) then return false end
  end
  return true
end

local function buildIndex()
  if not ns.fdb() then return nil end
  local D = _G.ForeverDB
  if not (D and D.item) then return nil end
  index = {}
  for id, r in pairs(D.item) do
    local quality, req, class, slot = r[2], r[3], r[5], r[7]
    local groups = INVTYPE_G[slot]
    if groups and (class == 2 or class == 4) and type(quality) == "number" and quality >= 1 and quality <= 5
      and obtainable(D, id) and not (r[1] or ""):find("^OLD") then
      for _, g in ipairs(groups) do
        index[g] = index[g] or {}
        table.insert(index[g], { id = id, req = levelOf(D, id, r) or 1, name = r[1] })
      end
    end
  end
  return index
end

-- source kind for the row label; the row's own source lines come from ForeverDB anyway
local function srcOf(D, id)
  if D.rew and D.rew[id] then return "quest" end
  if D.vend and D.vend[id] then return "vendor" end
  if D.rmade and D.rmade[id] then return "craft" end
  return "drop"
end

local PROF_BY_SKILL = { [164] = "Blacksmithing", [165] = "Leatherworking", [197] = "Tailoring",
  [202] = "Engineering", [171] = "Alchemy", [333] = "Enchanting" }

local function profOf(id)
  local api = _G.ForeverDBAPI
  if not api then return nil end
  for _, spell in ipairs(api.RecipesFor(id) or {}) do
    local rc = api.GetRecipe(spell)
    if rc and PROF_BY_SKILL[rc.skill] then return PROF_BY_SKILL[rc.skill] end
  end
end

-- levelling entries of a slot group: { id, name, src, prof, guide = "L", req }, cached per
-- level, setting, faction and class
local cache = {}
function ns.clearLevelEntries() cache = {} end

function ns.levelEntries(g)
  if (UnitLevel("player") or 60) >= 60 then return {} end
  local cap, level = ns.levelCap(), UnitLevel("player") or 1
  local _, classFile = UnitClass("player")
  if g == "offhand" and DUAL[classFile] and level >= DUAL[classFile] then
    -- shields / off-hand items and one-handers
    local a, b = ns.levelEntries("offhandOnly"), ns.levelEntries("offhand1h")
    local out = {}
    for _, e in ipairs(a) do out[#out + 1] = e end
    for _, e in ipairs(b) do out[#out + 1] = e end
    return out
  end
  local group = g == "offhandOnly" and "offhand" or g
  local key = group .. ":" .. cap .. ":" .. level
  if cache[key] then return cache[key] end
  local idx = index or buildIndex()
  if not idx then return {} end
  local D = _G.ForeverDB
  local out = {}
  local low = math.max(1, level - 12)   -- much older gear is never an upgrade any more
  for _, c in ipairs(idx[group] or {}) do
    if c.req <= cap and c.req >= low and not otherFactionOnly(D, c.id) then
      local src = srcOf(D, c.id)
      out[#out + 1] = { id = c.id, name = c.name, src = src, prof = src == "craft" and profOf(c.id) or nil,
        guide = "L", req = c.req }
    end
  end
  cache[key] = out
  return out
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function() ns.clearLevelEntries() end)
