-- NodoArmory GearScore: an extra, spec-independent indicator next to NodoArmory's stat values.
-- Same formula and constants as TacoTip (the GearScoreLite formula, with its table for classic
-- epics below item level 100 and the WoW Forever colour bands of 200 points), so the numbers
-- match what TacoTip users see.
--
-- Formula and constants after TacoTip, MIT License:
--   Copyright (C) kebabstorm (original TacoTip)
--   Copyright (C) 2026 AcidBomb
--   https://www.curseforge.com/wow/addons/tacotip-gearscore
local ADDON, ns = ...

local SCALE = 1.8618
local BRACKET = 200          -- WoW Forever / Classic: level 60, classic item levels
local ITEM_BAND_SCALE = 11.25  -- an item's colour comes from its score × 11.25 (bands are sized for totals)

local SLOT_MOD = {
  INVTYPE_RELIC = 0.3164, INVTYPE_TRINKET = 0.5625, INVTYPE_2HWEAPON = 2.0,
  INVTYPE_WEAPONMAINHAND = 1.0, INVTYPE_WEAPONOFFHAND = 1.0, INVTYPE_RANGED = 0.3164,
  INVTYPE_THROWN = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_SHIELD = 1.0, INVTYPE_WEAPON = 1.0,
  INVTYPE_HOLDABLE = 1.0, INVTYPE_HEAD = 1.0, INVTYPE_NECK = 0.5625, INVTYPE_SHOULDER = 0.75,
  INVTYPE_CHEST = 1.0, INVTYPE_ROBE = 1.0, INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1.0, INVTYPE_FEET = 0.75,
  INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75, INVTYPE_FINGER = 0.5625, INVTYPE_CLOAK = 0.5625,
  INVTYPE_BODY = 0,
}

-- (item level − A) / B per quality: A for high item levels, B for classic ones, C for epics below 100
local FORMULA = {
  A = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73.0, 1.0 } },
  B = { [4] = { 26.0, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8.0, 2.0 }, [1] = { 0.0, 2.25 } },
  C = { [4] = { 0.25, 1.6275 } },
}

local BANDS = {
  { 0.50, 0.50, 0.50 }, -- trash
  { 1.00, 1.00, 1.00 }, -- common
  { 0.12, 0.81, 0.04 }, -- uncommon
  { 0.12, 0.40, 0.83 }, -- superior
  { 0.63, 0.20, 0.83 }, -- epic
  { 1.00, 0.63, 0.00 }, -- legendary
  { 0.92, 0.10, 0.10 }, -- artifact
}

local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function band(score)
  score = math.min(score or 0, BRACKET * 7)
  for i = 0, 6 do
    if score > i * BRACKET and score <= (i + 1) * BRACKET then return BANDS[i + 1] end
  end
  return BANDS[1]
end

local function hex(c)
  local function b(v) return math.floor(v * 255 + 0.5) end
  return ("|cff%02x%02x%02x"):format(b(c[1]), b(c[2]), b(c[3]))
end

-- colour code for an item score / a character total
function ns.gsItemColor(score) return hex(band((score or 0) * ITEM_BAND_SCALE)) end
function ns.gsTotalColor(score) return hex(band(score)) end

-- score of one item (link or ID), as TacoTip computes it
local function rawScore(quality, ilvl, equipLoc)
  local mod = SLOT_MOD[equipLoc]
  if not quality or not ilvl or not mod then return nil end
  local qscale = 1
  if quality == 5 then qscale, quality = 1.3, 4
  elseif quality == 1 or quality == 0 then qscale, quality = 0.005, 2
  elseif quality == 7 then quality, ilvl = 3, 187.05 end
  local t
  if ilvl < 100 and quality == 4 then t = FORMULA.C
  elseif (ilvl < 168 and quality == 4) or (ilvl < 148 and quality == 3) or (ilvl < 138 and quality == 2)
    or ilvl <= 120 then t = FORMULA.B
  else t = FORMULA.A end
  local f = t[quality]
  if not f or quality < 2 or quality > 4 then return 0 end
  return math.max(0, math.floor((ilvl - f[1]) / f[2] * mod * SCALE * qscale))
end

local MELEE = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true,
  INVTYPE_WEAPON = true, INVTYPE_HOLDABLE = true }
local RANGED = { INVTYPE_RANGEDRIGHT = true, INVTYPE_RANGED = true, INVTYPE_THROWN = true }

-- GearScore of an item for you: hunters weigh melee weapons less and ranged weapons more (TacoTip's
-- hunter score), so the comparison matches the total
function ns.itemGS(item)
  if not item or (ns.secret and ns.secret(item)) then return nil end
  local _, _, quality, ilvl, _, _, _, _, equipLoc = getInfo(item)
  if not quality then return nil end
  local s = rawScore(quality, ilvl, equipLoc)
  if not s or s == 0 then return s end
  if select(2, UnitClass("player")) == "HUNTER" then
    if MELEE[equipLoc] then s = math.floor(s * 0.3164)
    elseif RANGED[equipLoc] then s = math.floor(s * 5.3224) end
  end
  return s
end

-- your total GearScore and average item level (slots 1–18 without the shirt; a two-hander next
-- to an off hand counts half, like TacoTip's Titan Grip rule)
function ns.playerGS()
  local total, count, levels, missing = 0, 0, 0, false
  local mh, oh = GetInventoryItemLink("player", 16), GetInventoryItemLink("player", 17)
  local function loc(link) return link and select(9, getInfo(link)) end
  for slot = 1, 18 do
    if slot ~= 4 then
      local link = GetInventoryItemLink("player", slot)
      if link then
        local s = ns.itemGS(link)
        if s == nil then missing = true
        else
          if (slot == 16 and oh and loc(mh) == "INVTYPE_2HWEAPON")
            or (slot == 17 and loc(oh) == "INVTYPE_2HWEAPON") then s = s * 0.5 end
          total = total + s
          count = count + 1
          levels = levels + (select(4, getInfo(link)) or 0)
        end
      end
    end
  end
  if count == 0 then return nil end
  return math.max(1, math.floor(total)), math.floor(levels / count), missing
end

-- "+12" / "-7" for the GS column (nothing when equal)
function ns.gsDeltaText(d)
  if not d or d == 0 then return "" end
  return (d > 0 and "|cff40ff40+" or "|cffff5050") .. d .. "|r"
end
