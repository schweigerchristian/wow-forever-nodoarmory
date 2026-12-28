-- NodoArmory random suffixes ("… of the Owl"): neither ForeverDB nor the client says which suffixes
-- an item can roll, so NodoArmory learns them from the game itself - every item link it sees
-- (tooltips, bags, loot, the auction house scan) with a suffix is remembered per item, account wide,
-- in NodoArmoryDB.variants[itemID][key] = { link, seen }. The client works out the stats of such a
-- link, so the slot lists can rate each variant like any other item, with its own AH price.
local ADDON, ns = ...

local function today() return date("%Y-%m-%d") end

-- the parts of an item link that make the variant: the suffix field and the bonus IDs (Forever
-- writes its suffixes as bonus IDs). Enchant, gems, unique ID, level and spec are cleared, so
-- every copy of one variant gives the same link.
-- returns the cleaned link and a key ("suffix|bonus:bonus"), or nil for a plain item
function ns.variantOf(link)
  if type(link) ~= "string" or (ns.secret and ns.secret(link)) then return nil end
  local body = link:match("|Hitem:([^|]+)|h") or link:match("^item:(.+)$")
  if not body then return nil end
  local f = {}
  for v in (body .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
  local id = tonumber(f[1])
  if not id then return nil end
  local suffix = tonumber(f[7]) or 0
  local nBonus = tonumber(f[13]) or 0
  local bonus = {}
  for i = 1, nBonus do bonus[#bonus + 1] = f[13 + i] or "" end
  if suffix == 0 and nBonus == 0 then return nil end
  local clean = { f[1], "", "", "", "", "", f[7] or "", "", "", "", f[11] or "", f[12] or "", f[13] or "" }
  for _, b in ipairs(bonus) do clean[#clean + 1] = b end
  return "item:" .. table.concat(clean, ":"), suffix .. "|" .. table.concat(bonus, ":"), id
end

local function wearable(id)
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
  return equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc ~= "INVTYPE_BAG"
end

-- remember the variant of a link (no-op for plain items)
function ns.learnLink(link)
  local clean, key, id = ns.variantOf(link)
  if not clean or not wearable(id) then return end
  NodoArmoryDB.variants = NodoArmoryDB.variants or {}
  local v = NodoArmoryDB.variants[id] or {}
  NodoArmoryDB.variants[id] = v
  if not v[key] then
    v[key] = { link = clean, seen = today() }
    if ns.clearVariantCache then ns.clearVariantCache() end
  else
    v[key].seen = today()
  end
end

-- the variant key of what you wear of this item (nil: plain, or not worn)
function ns.wornVariantKey(id)
  for slot = 1, 19 do
    if GetInventoryItemID("player", slot) == id then
      local _, key = ns.variantOf(GetInventoryItemLink("player", slot))
      return key
    end
  end
end

-- the learned variants of an item: { { link, key }, … }
function ns.variantsOf(id)
  local v = NodoArmoryDB.variants and NodoArmoryDB.variants[id]
  if not v then return nil end
  local out = {}
  for key, x in pairs(v) do out[#out + 1] = { link = x.link, key = key } end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

-- an entry for one variant of a list entry: same item and source, own link and key
function ns.variantEntry(e, var)
  local c = {}
  for k, v in pairs(e) do c[k] = v end
  c.link, c.vkey = var.link, var.key
  return c
end

-- AH price of a variant: the scan keeps the cheapest buyout per suffix (from the search's item key)
function ns.variantPrice(id, key)
  local suffix = tonumber((key or ""):match("^(%-?%d+)|"))
  local items = ns.marketItemsNow and ns.marketItemsNow()
  local m = items and items[id]
  local p = suffix and suffix ~= 0 and m and m.sfx and m.sfx[suffix]
  if p and p > 0 then return p, nil, nil, "AH scan" end
end

---------------------------------------------------------------------------
-- Where links are seen: tooltips, bags, loot
---------------------------------------------------------------------------
if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
    if not tooltip.GetItem then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if ok and link then pcall(ns.learnLink, link) end
  end)
end

local function learnBags()
  if not C_Container then return end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local link = C_Container.GetContainerItemLink(bag, slot)
      if link then pcall(ns.learnLink, link) end
    end
  end
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    if link then pcall(ns.learnLink, link) end
  end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "LOOT_OPENED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "LOOT_OPENED" then
    for i = 1, (GetNumLootItems() or 0) do
      local link = GetLootSlotLink(i)
      if link then pcall(ns.learnLink, link) end
    end
  else
    learnBags()
  end
end)
