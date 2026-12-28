-- NodoArmory panel: a wing on the right of the character frame (right of its side tabs).
-- Right-click an item on your character to pick the slot. Two tabs per slot: Items and Enchants.
-- Slot view: every wearable item of the spec's guide for that slot, sorted by the role's stat value, with all stat differences, source, recipe,
-- materials and AH prices. Badges on the paper doll show BiS / guide item / upgrade available.
local _, ns = ...

local panel, toggleBtn
local selected = 1        -- inventory slot (view) shown; restored from NodoArmoryDB.slot
local mode = "gear"       -- "gear" (slot view) or "ench" (enchants tab); restored from NodoArmoryDB.mode
local rows = {}
local WIDTH = 924
local STATW = 52          -- width of one stat column
local TOP = 58            -- y offset of the pinned rows (below the title bar and column headers)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function showItemTooltip(owner, id, slot, link)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if slot then GameTooltip:SetInventoryItem("player", slot)
  elseif link then GameTooltip:SetHyperlink(link)
  else GameTooltip:SetItemByID(id) end
  local targets = ns.sourceTargets()
  if #targets > 0 then
    GameTooltip:AddLine("Click: open in " .. table.concat(targets, " / "), 0.6, 0.8, 1)
  end
  GameTooltip:Show()
end

local function clickItem(id, slot, vlink)
  local link = slot and GetInventoryItemLink("player", slot) or (vlink and select(2, C_Item.GetItemInfo(vlink)))
    or select(2, C_Item.GetItemInfo(id))
  if link and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(link)
  elseif link and IsModifiedClick("DRESSUP") then DressUpItemLink(link)
  else ns.openSource(id) end
end

-- WoW cannot write the clipboard itself: show the link selected in a box, Ctrl+C copies it
StaticPopupDialogs["NODOARMORY_LINK"] = {
  text = "Wowhead link - press Ctrl+C to copy:",
  button1 = CLOSE or "Close",
  hasEditBox = true,
  editBoxWidth = 340,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self, data)
    local eb = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
    local url = data or self.data
    eb.nodoURL = url
    eb:SetText(url or ""); eb:SetFocus(); eb:HighlightText()
  end,
  EditBoxOnTextChanged = function(eb)   -- keep the link intact, whatever is typed
    if eb.nodoURL and eb:GetText() ~= eb.nodoURL then eb:SetText(eb.nodoURL); eb:HighlightText() end
  end,
  EditBoxOnEnterPressed = function(eb) eb:GetParent():Hide() end,
  EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

function ns.copyURL(url) StaticPopup_Show("NODOARMORY_LINK", nil, nil, url) end
function ns.copyLink(id) ns.copyURL("https://www.wowhead.com/forever/item=" .. id) end

local function rankText(rank)
  local col = rank:find("BiS") and "|cffff8000" or rank:find("Great") and "|cff1eff00"
    or (rank:find("Alt") or rank:find("Good")) and "|cff66bbff" or rank:find("List") and "|cffdddddd" or "|cffaaaaaa"
  return col .. ns.rankLabel(rank) .. "|r"
end

-- value used for sorting and "next step": the weighted stats of the spec's role (see ns.ROLES)
local function value(s) return ns.value(s) end

-- Rings and trinkets are one view (both slots together); weapons: the main hand view keeps the
-- handedness you wield, the "1H + Off hand vs 2H" tab compares whole weapon sets.
local GROUP = { [11] = { 11, 12 }, [12] = { 11, 12 }, [13] = { 13, 14 }, [14] = { 13, 14 } }
local GROUP_LABEL = { [11] = "Rings", [13] = "Trinkets" }
local weaponTab = false   -- slot views 16/17: false = this slot only, true = 1H + off hand vs 2H

local function viewSlot(id) return GROUP[id] and GROUP[id][1] or id end
ns.viewSlot = viewSlot
local function selectSlot(id)
  selected = viewSlot(id); weaponTab = false
  NodoArmoryDB.slot = selected
end
local function slotsOf(id) return GROUP[id] or { id } end
local function is2H(id)
  return id and select(4, C_Item.GetItemInfoInstant(id)) == "INVTYPE_2HWEAPON" or false
end
local function wornSet(slot)
  local t = {}
  for _, s in ipairs(slotsOf(slot)) do
    local id = GetInventoryItemID("player", s)
    if id then t[id] = true end
  end
  return t
end
local function sumStats(a, b)
  if not a and not b then return nil end
  local s = {}
  for _, st in ipairs(ns.STATS) do s[st[1]] = (a and a[st[1]] or 0) + (b and b[st[1]] or 0) end
  if (not a or a.gs) and (not b or b.gs) then s.gs = (a and a.gs or 0) + (b and b.gs or 0) end
  return s
end

-- what a view compares with: the item in the slot; for rings/trinkets the weaker of the two
local function viewBase(slot)
  if GROUP[slot] then return (ns.compareBase(slot == 11 and "INVTYPE_FINGER" or "INVTYPE_TRINKET")) end
  return ns.equippedStats(slot)
end

-- usable guide entries of a view with their stats (unusable items, e.g. plate, are left out);
-- main hand: only the handedness you wield now (1H, or 2H when you wield a two-hander)
-- levelling: at most this many extra items (from ForeverDB) per view, the best upgrades
local LEVEL_MAX = 30

local function entriesFor(slot, want2H)
  local s = ns.slotById[slot]
  if want2H == nil and slot == 16 then want2H = is2H(GetInventoryItemID("player", 16)) end
  local list, seen = {}, {}
  local cap = ns.levelCap()
  local function fits(id)
    return ns.canUse(id) and (slot ~= 16 or is2H(id) == want2H)
  end
  -- an entry and its learned random suffix variants ("… of the Owl", NodoArmory_Suffixes.lua)
  local function withVariants(e)
    local out = { { e = e, stats = ns.itemStats(e.id), info = ns.info(e.id) } }
    for _, var in ipairs(ns.variantsOf(e.id) or {}) do
      local st = ns.linkStats(var.link)
      if st then out[#out + 1] = { e = ns.variantEntry(e, var), stats = st, info = ns.info(var.link) } end
    end
    return out
  end
  for _, e in ipairs(ns.guide[s.g]) do
    -- left out: what this character can't use, items whose only source is the other faction's,
    -- and items more than "max. levels above me" over your level
    local req = ns.reqLevel(e.id)
    if fits(e.id) and (not e.faction or e.faction == UnitFactionGroup("player")) and (req or 60) <= cap then
      for _, x in ipairs(withVariants(e)) do list[#list + 1] = x end
      seen[e.id] = true
    end
  end
  -- below level 60: everything from ForeverDB up to the level cap that beats what you wear
  local extra = ns.levelEntries(s.g)
  if #extra > 0 then
    local baseValue = value(viewBase(slot) or {})
    local ups = {}
    for _, e in ipairs(extra) do
      if not seen[e.id] and fits(e.id) then
        -- stats are nil until the client has the item; asked for then
        for _, x in ipairs(withVariants(e)) do
          if x.stats and value(x.stats) > baseValue then ups[#ups + 1] = x end
        end
      end
    end
    table.sort(ups, function(a, b) return value(a.stats) > value(b.stats) end)
    for i = 1, math.min(LEVEL_MAX, #ups) do list[#list + 1] = ups[i] end
  end
  return list
end

local function byValue(list)
  table.sort(list, function(a, b)
    local va, vb = value(a.stats), value(b.stats)
    if va ~= vb then return va > vb end
    return (a.e and a.e.id or 0) < (b.e and b.e.id or 0)
  end)
  return list
end

---------------------------------------------------------------------------
-- Row widgets (items and enchants share one layout)
--   column 1: the icon, as big as on the character (both lines high), tooltip on hover
--   line 1:   source icon (click: Dungeon Journal / AtlasLoot), name, level, stat columns, AH
--   line 2:   from the source column to the right edge: dungeon + boss, profession, recipe, materials
---------------------------------------------------------------------------
local ICON = 40
local DX = { icon = 4, src = 52, name = 78, req = 296, stats = 326, gs = 648, price = 692 }
local GS_W = 40
local PRICE_W = 192
local LINE1 = -3          -- y of line 1
local LINE2 = -24         -- y of line 2

local function fontString(parent, template, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function place(fs, x, y, w, text)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", x, y); fs:SetWidth(w); fs:SetText(text or ""); fs:Show()
end

-- a big icon with a quality border, like a slot of the character frame
local function bigIcon(row)
  local b = CreateFrame("Button", nil, row)
  b:SetSize(ICON, ICON)
  b.tex = b:CreateTexture(nil, "ARTWORK")
  b.tex:SetAllPoints()
  b.frame = b:CreateTexture(nil, "OVERLAY")
  b.frame:SetAllPoints()
  b.frame:SetTexture("Interface\\Common\\WhiteIconFrame")
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.badge = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")   -- "Pre-BiS", top right
  b.badge:SetPoint("TOPRIGHT", 2, 1)
  b.badge:SetJustifyH("RIGHT")
  b.check = b:CreateTexture(nil, "OVERLAY", nil, 2)                       -- worn / on your item
  b.check:SetSize(16, 16)
  b.check:SetPoint("BOTTOMRIGHT", 3, -3)
  b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  b:SetScript("OnLeave", GameTooltip_Hide)
  return b
end

local function srcButton(row)
  local b = CreateFrame("Button", nil, row)
  b:SetSize(20, 20)
  b.tex = b:CreateTexture(nil, "ARTWORK")
  b.tex:SetAllPoints()
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.srcText or "Source")
    local t = ns.sourceTargets()
    GameTooltip:AddLine(#t > 0 and ("Click: open in " .. table.concat(t, " / ")) or "Dungeon Journal / AtlasLoot not installed",
      0.6, 0.8, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  b:SetScript("OnClick", function(self) if self.open then self.open() end end)
  return b
end

local function newRow(i, parent)
  local r = CreateFrame("Frame", nil, parent)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
  r.hl = r:CreateTexture(nil, "BORDER")
  r.hl:SetAllPoints()
  r.hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  r.hl:SetBlendMode("ADD")
  r.hl:SetAlpha(0.35)
  r.hl:Hide()
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self) self.hl:Show() end)
  r:SetScript("OnLeave", function(self) self.hl:Hide() end)
  -- frame around the whole row: the item you wear / the enchant on your item
  r.box = CreateFrame("Frame", nil, r, "BackdropTemplate")
  r.box:SetPoint("TOPLEFT", -1, 1); r.box:SetPoint("BOTTOMRIGHT", 1, -1)
  r.box:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  r.box:SetBackdropBorderColor(0.25, 1, 0.25, 0.9)
  r.box:Hide()
  r.icons, r.srcs, r.names = {}, {}, {}
  for k = 1, 2 do
    r.icons[k] = bigIcon(r)
    r.srcs[k] = srcButton(r)
    r.names[k] = fontString(r, "GameFontNormal")
  end
  r.req = fontString(r, nil, "CENTER")
  r.vals = {}
  for k = 1, 8 do r.vals[k] = fontString(r, nil, "RIGHT") end
  r.price = fontString(r, nil, "RIGHT")
  r.gs = fontString(r, nil, "RIGHT")
  r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.sub:SetTextColor(0.82, 0.8, 0.74)
  r.sub:SetJustifyH("LEFT"); r.sub:SetJustifyV("TOP"); r.sub:SetWordWrap(true)
  return r
end

local function resetRow(r)
  r:ClearAllPoints()
  r:SetAlpha(1)
  r.box:Hide()
  for _, fs in ipairs({ r.req, r.price, r.gs, r.sub }) do fs:SetText(""); fs:Hide() end
  for _, fs in ipairs(r.vals) do fs:SetText(""); fs:Hide() end
  for k = 1, 2 do r.icons[k]:Hide(); r.srcs[k]:Hide(); r.names[k]:Hide() end
end

local function getRow(i)
  rows[i] = rows[i] or newRow(i, panel.content)
  resetRow(rows[i])
  return rows[i]
end

-- icon k of a row: an item
local function setItemIcon(r, k, id, slot, y, badge, checked, link)
  local b = r.icons[k]
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", DX.icon, y)
  b.itemID, b.slot, b.itemLink = id, slot, link
  local info = id and ns.info(link or id) or {}
  b.tex:SetTexture(id and (C_Item.GetItemIconByID(id) or 134400) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
  local c = info.q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.q]
  b.frame:SetVertexColor(c and c.r or 0.4, c and c.g or 0.4, c and c.b or 0.4)
  b.frame:SetShown(id ~= nil)
  b.badge:SetText(badge or "")
  b.check:Hide()
  b:SetScript("OnEnter", function(self) if self.itemID then showItemTooltip(self, self.itemID, self.slot, self.itemLink) end end)
  b:SetScript("OnClick", function(self) if self.itemID then clickItem(self.itemID, self.slot, self.itemLink) end end)
  b:Show()
  return info
end

local function setSource(r, k, y, icon, text, open)
  local s = r.srcs[k]
  s:ClearAllPoints(); s:SetPoint("TOPLEFT", DX.src, y)
  s.tex:SetTexture(icon); s.srcText = text; s.open = open
  s:SetShown(icon ~= nil)
end

local function setName(r, k, y, text)
  local fs = r.names[k]
  place(fs, DX.name, y - 3, DX.req - DX.name - 6, text)
end

local function statText(v, k)
  return ns.PCT[k] and string.format("%.1f", v) or tostring(math.floor(v + 0.5))
end

-- the column headers above the pinned rows
local function headerText(cols)
  for i, fs in ipairs(panel.heads) do
    local c = cols[i]
    fs:ClearAllPoints()
    if c then
      fs:SetPoint("TOPLEFT", panel.headBar, "TOPLEFT", c[2], 0)
      fs:SetWidth(c[3]); fs:SetJustifyH(c[4] or "LEFT"); fs:SetText(c[1]); fs:Show()
    else
      fs:Hide()
    end
  end
end

local function statHeaders(first, last, noGS)
  local cols = { { first, DX.icon - 6, ICON + 12, "CENTER" }, { "Source", DX.src - 2, 60 }, { "Lvl", DX.req, 30, "CENTER" } }
  for k, st in ipairs(ns.STATS) do cols[#cols + 1] = { st[2], DX.stats + (k - 1) * STATW, STATW, "RIGHT" } end
  if not noGS then cols[#cols + 1] = { "GS", DX.gs, GS_W, "RIGHT" } end
  cols[#cols + 1] = { last, DX.price, PRICE_W, "RIGHT" }
  headerText(cols)
end

-- second line, spanning from the source column to the right edge; returns the row height
local function setSub(r, y, text)
  place(r.sub, DX.src, y, (WIDTH - 34) - DX.src - 8, text)
  r.sub:SetWordWrap(true)
  return math.max(-y + r.sub:GetStringHeight() + 6, ICON + 6)
end

---------------------------------------------------------------------------
-- Slot view
---------------------------------------------------------------------------
-- source / recipe / materials text of one entry
local function sourceLines(e, info, lines)
  if e.src == "craft" then
    local status, wantRecipe = ns.recipeStatus(e.id, e.prof)
    local offer = wantRecipe and ns.recipeOffer(info.name or e.name)
    local recipe = e.prof .. "  |  " .. status
    if wantRecipe then
      recipe = recipe .. (offer and ("  |  " .. offer.name .. ": " .. ns.money(offer.min) .. " |cff999999(" .. (offer.qty or 0) .. " in AH)|r")
        or "  |  |cff999999recipe not in AH|r")
    end
    lines[#lines + 1] = recipe
    if e.mats then
      local total, complete, parts = 0, true, {}
      for _, m in ipairs(e.mats) do
        local mid, need = m[1], m[2]
        local have = C_Item.GetItemCount(mid, true) or 0
        local p = ns.ahPrice(mid)
        if p then total = total + p * need else complete = false end
        parts[#parts + 1] = string.format("%dx %s%s%s", need, ns.matName(mid),
          have > 0 and ((have >= need and " |cff40ff40(" or " |cffffd100(") .. have .. ")|r") or "",
          p and (" " .. ns.money(p * need)) or "")
      end
      lines[#lines + 1] = table.concat(parts, ",  ")
      lines[#lines + 1] = "Materials: " .. (complete and "" or ">= ") .. ns.money(total)
    end
  elseif #ns.knownSources(e.id) > 0 then
    -- the sources with IDs (bosses, quests, vendors) - two at most, with their place
    local rows, parts, drops = ns.knownSources(e.id), {}, 0
    for _, r in ipairs(rows) do
      if r.world then drops = drops + 1
      elseif #parts < 2 then parts[#parts + 1] = ns.sourceText(r, true) end
    end
    if drops > 0 then parts[#parts + 1] = "World drop |cff9d9d9d(" .. drops .. " creatures)|r" end
    local shown = math.min(2, #rows - drops) + (drops > 0 and drops or 0)
    lines[#lines + 1] = table.concat(parts, "   ") .. (#rows > shown and ("   |cff9d9d9d+" .. (#rows - shown) .. " more|r") or "")
  else
    local label = ns.SRC[e.src] or e.src
    -- "World drop (BoE): World drop" says it twice
    lines[#lines + 1] = (e.where and e.where ~= "" and not label:find(e.where, 1, true)) and (label .. ": " .. e.where) or label
  end
  if e.guide == "L" then -- levelling item from ForeverDB: no guide to name
  elseif e.guide == "W" then lines[#lines] = lines[#lines] .. "   |cff99aabb(found via Wowhead item search)|r"
  elseif e.guide ~= "R" and not (ns.spec and e.guide == ns.spec.list) then lines[#lines] = lines[#lines] .. "   |cff66bbff(" .. (ns.guideNames[e.guide] or "") .. " guide)|r" end
end

local function itemSource(r, k, y, e, id)
  if e then
    setSource(r, k, y, ns.sourceIcon(e), (ns.SRC[e.src] or e.src or "") .. (e.where and (": " .. e.where) or ""),
      function() ns.openSource(id) end)
  else
    setSource(r, k, y, id and "Interface\\Icons\\INV_Misc_QuestionMark" or nil, "Not in the guide lists",
      function() ns.openSource(id) end)
  end
end

local function nameOf(id, e)
  local info = ns.info(e and e.link or id)     -- a suffix variant: its own name ("… of the Owl")
  return ns.qualityColor(info.q) .. (info.name or (e and e.name) or ("item " .. id)) .. "|r"
end

local function isBiS(e)
  return e and e.rank and ns.ranksShown() and e.rank:find("BiS") and not e.rank:find("Pre") and not e.rank:find("Alt")
end

-- pinned row: what you wear, with its real stats (never scrolls)
local PIN_GAP = 10
local function fillPin(i, y, id, slot, stats, label)
  local p = panel.pinRows[i]
  if not p then p = newRow(i, panel.pin); panel.pinRows[i] = p end
  resetRow(p)
  p:SetPoint("TOPLEFT", 0, -y); p:SetPoint("RIGHT", panel.pin, "RIGHT")
  local e = id and ns.guideEntry(id)
  if slot ~= false then
    setItemIcon(p, 1, id, slot, -2, isBiS(e) and "|cffff8000Pre-BiS|r" or nil, false)
    itemSource(p, 1, LINE1, e, id)
    setName(p, 1, LINE1, id and nameOf(id, e) or "|cff9d9d9dnothing equipped|r")
    local wi = id and ns.info(id) or {}
    place(p.req, DX.req, LINE1 - 3, 30, (wi.req and wi.req > 0) and ("|cffcccccc" .. wi.req .. "|r") or "")
  end
  for k, st in ipairs(ns.STATS) do
    local v = stats and stats[st[1]]
    local txt = (slot ~= false and not id) and "" or (not stats) and "|cff555555?|r"
      or (v and v ~= 0) and ("|cffffffff" .. statText(v, st[1]) .. "|r") or "|cff555555-|r"
    place(p.vals[k], DX.stats + (k - 1) * STATW, LINE1 - 3, STATW, txt)
  end
  -- GearScore of what you wear (in its colour), the sum row: the sum
  local gs = stats and stats.gs
  place(p.gs, DX.gs, LINE1 - 3, GS_W, (gs and (slot == false or id)) and (ns.gsItemColor(gs) .. gs .. "|r") or "")
  local wp = id and ns.ahPrice(id)
  place(p.price, DX.price, LINE1 - 3, PRICE_W, wp and ns.money(wp) or "")
  local lines = { "|cffffd100" .. label .. "|r" }
  if e then sourceLines(e, ns.info(id), lines) end
  local h = setSub(p, LINE2, table.concat(lines, "   "))
  p:SetHeight(h)
  p:Show()
  return h
end

local function setPins(n, h)
  for i = n + 1, #panel.pinRows do panel.pinRows[i]:Hide() end
  panel.pinH = h + PIN_GAP
  panel.pin:SetHeight(panel.pinH)
  panel.pin:Show()
end

-- AH price of a list entry: a suffix variant only has its own (the plain item's would mislead)
local function priceOf(e)
  if e.vkey then return ns.variantPrice(e.id, e.vkey) end
  return ns.ahPrice(e.id)
end

-- one list row: one item, or a pair (main hand + off hand) shown one under the other
local function listRow(n, y, x, base, worn, level, subText)
  local r = getRow(n)
  r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", panel.content, "RIGHT")
  local parts = x.pair or { x }
  local req, isWorn, price, priced, anyWorn = 0, true, 0, true, false
  for i, p in ipairs(parts) do
    local top = -(i - 1) * (ICON + 4)
    -- worn: the same item, and the same suffix variant (or both plain)
    local w = worn[p.e.id] and ns.wornVariantKey(p.e.id) == p.e.vkey
    -- top right: Pre-BiS, and "BoP" in gold for what can't be bought (e.g. crafted, no profession)
    local tags = {}
    if isBiS(p.e) then tags[#tags + 1] = "|cffff8000Pre-BiS|r" end
    if not w and ns.isBoP(p.e.id) then tags[#tags + 1] = "|cffffd100BoP|r" end
    setItemIcon(r, i, p.e.id, nil, top - 2, #tags > 0 and table.concat(tags, "\n") or nil, w, p.e.link)
    itemSource(r, i, top + LINE1, p.e, p.e.id)
    setName(r, i, top + LINE1, nameOf(p.e.id, p.e))
    req = math.max(req, p.info.req or 0)
    if w then anyWorn = true end
    if not w then
      isWorn = false
      local pr = priceOf(p.e)
      if pr then price = price + pr else priced = false end
    end
  end
  place(r.req, DX.req, LINE1 - 3, 30, req > 0 and ((req > level and "|cffff5050" or "|cffcccccc") .. req .. "|r") or "")
  for k, st in ipairs(ns.STATS) do
    local txt
    if isWorn then txt = (k == 1) and "|cffffd100= worn|r" or ""
    elseif x.stats and base then
      local d = ns.delta(base, x.stats, st[1])
      txt = (d and d ~= 0) and ns.fmtDelta(d, st[1]) or ""   -- equal value: empty
    else txt = "|cff555555?|r" end
    place(r.vals[k], DX.stats + (k - 1) * STATW, LINE1 - 3, STATW, txt)
  end
  -- GearScore: change against what you wear
  local gsTxt = ""
  if not isWorn and x.stats and x.stats.gs and base and base.gs then gsTxt = ns.gsDeltaText(x.stats.gs - base.gs)
  elseif not isWorn and x.stats and x.stats.gs and not base then gsTxt = ns.gsItemColor(x.stats.gs) .. x.stats.gs .. "|r" end
  place(r.gs, DX.gs, LINE1 - 3, GS_W, gsTxt)
  -- AH: price and how many are listed (or where the price comes from when it isn't the own scan)
  local _, qty, seenAt, srcName
  if not x.pair then _, qty, seenAt, srcName = priceOf(x.e) end
  local note = (srcName and srcName ~= "AH scan") and (srcName .. (seenAt and (", " .. ns.age(seenAt)) or ""))
    or ((qty and qty > 0) and (qty .. " in AH")) or nil
  place(r.price, DX.price, LINE1 - 3, PRICE_W, (isWorn or price == 0) and "|cff555555-|r"
    or (priced and ns.money(price) or (">= " .. ns.money(price))) .. (note and ("  |cffaaaaaa" .. note .. "|r") or ""))

  local lines = { subText }
  for _, p in ipairs(subText and {} or parts) do
    local before = #lines
    sourceLines(p.e, p.info, lines)
    if x.pair then lines[before + 1] = "|cffffd100" .. (p.e == parts[1].e and "Main:" or "Off:") .. "|r " .. lines[before + 1] end
  end
  local h = setSub(r, (#parts - 1) * -(ICON + 4) + LINE2, table.concat(lines, "\n"))
  r:SetHeight(h)
  -- not better than what you wear: dimmed
  if not isWorn and x.stats and base and value(x.stats) <= value(base) then r:SetAlpha(0.5) end
  r.box:SetShown(anyWorn)
  r:Show()
  return h + 4
end

-- weapon sets: every 2H against your main + off hand in sum, and the best 1H + off hand pairs
local function weaponSets()
  panel.title2:SetText("Weapon sets - 1H + off hand vs. 2H, compared in sum")
  statHeaders("Item", "AH")
  local mh, oh = GetInventoryItemID("player", 16), GetInventoryItemID("player", 17)
  local smh, soh = ns.equippedStats(16), ns.equippedStats(17)
  local base = (smh and (oh and soh or not oh)) and sumStats(smh, oh and soh or nil) or nil
  local h = fillPin(1, 0, mh, 16, smh, "Worn")
  h = h + fillPin(2, h, oh, 17, oh and soh or nil, is2H(mh) and "(2H)" or "Worn")
  h = h + fillPin(3, h, nil, false, base, "Sum")
  setPins(3, h)

  local level = UnitLevel("player")
  local worn = { }
  if mh then worn[mh] = true end
  if oh then worn[oh] = true end
  local list = {}
  for _, x in ipairs(entriesFor(16, true)) do list[#list + 1] = x end
  -- 1H + off hand pairs: best main hands × best off hands, the 10 strongest sets
  local ones, offs = byValue(entriesFor(16, false)), byValue(entriesFor(17))
  local pairs_ = {}
  for i = 1, math.min(6, #ones) do
    for j = 1, math.min(6, #offs) do
      local a, b = ones[i], offs[j]
      if a.stats and b.stats then
        pairs_[#pairs_ + 1] = { pair = { a, b }, stats = sumStats(a.stats, b.stats) }
      end
    end
  end
  byValue(pairs_)
  for i = 1, math.min(10, #pairs_) do list[#list + 1] = pairs_[i] end
  byValue(list)
  local y, n = 0, 0
  for _, x in ipairs(list) do
    n = n + 1
    y = y + listRow(n, y, x, base, worn, level)
  end
  return n, y
end

local function detail()
  local s = ns.slotById[selected]
  local isWeapon = selected == 16 or selected == 17
  panel.tabs:SetShown(isWeapon)
  if isWeapon then
    panel.tabSlot.label:SetText(s.label .. " only")
    ns.setTabActive(panel.tabSlot, not weaponTab); ns.setTabActive(panel.tabSets, weaponTab)
  end
  panel.title2:ClearAllPoints()
  panel.title2:SetPoint("LEFT", panel.modeEnch, "RIGHT", 12, 0)
  panel.title2:SetPoint("RIGHT", isWeapon and panel.tabs or panel.gear, "LEFT", -8, 0)
  if isWeapon and weaponTab then return weaponSets() end
  statHeaders("Item", "AH")

  local label = GROUP_LABEL[selected] or s.label
  local extra = (selected == 16) and (is2H(GetInventoryItemID("player", 16)) and " (two-handers)" or " (one-handers)") or ""
  local levelling = (UnitLevel("player") or 60) < 60
  panel.title2:SetText(ns.hasList and (label .. extra .. (levelling
      and (" - upgrades up to level " .. ns.levelCap() .. ", best " .. ns.role.main .. " first")
      or (" - every wearable item of the " .. (ns.spec and ns.spec.name or "") .. " guide, best " .. ns.role.main .. " first")))
    or ("|cffff8040No gear list for " .. (ns.spec and ns.spec.name or "this spec") .. " (gear button: settings, choose your spec)|r"))

  local base = viewBase(selected)
  local worn = wornSet(selected)
  local slots = slotsOf(selected)
  local h = 0
  for i, sl in ipairs(slots) do
    h = h + fillPin(i, h, GetInventoryItemID("player", sl), sl, ns.equippedStats(sl), "Worn")
  end
  setPins(#slots, h)

  local level = UnitLevel("player")
  local y, n = 0, 0
  for _, x in ipairs(byValue(entriesFor(selected))) do
    n = n + 1
    y = y + listRow(n, y, x, base, worn, level)
  end
  return n, y
end

---------------------------------------------------------------------------
-- Badges and right-click on the paper doll slots
---------------------------------------------------------------------------
local function updateBadges()
  for _, s in ipairs(ns.SLOTS) do
    local f = _G[s.frame]
    if f then
      if not f.nodoBadge then
        local b = CreateFrame("Frame", nil, f)
        b:SetSize(16, 16)
        b:SetPoint("TOPRIGHT", 3, 3)
        b:SetFrameLevel(f:GetFrameLevel() + 5)
        b.tex = b:CreateTexture(nil, "OVERLAY")
        b.tex:SetAllPoints()
        b.text = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        b.text:SetPoint("TOPRIGHT", 0, 0)
        f.nodoBadge = b
        -- right-click an equipped item: show every option for that slot
        f:HookScript("OnClick", function(_, button)
          if button == "RightButton" and NodoArmoryDB.rightClick ~= false then
            ns.showSlot(s.id)      -- also leaves the "Here" view
          end
        end)
      end
      local b = f.nodoBadge
      local rank = NodoArmoryDB.badges ~= false and ns.equippedRank(s.id) or nil
      b.tex:SetTexture(nil); b.tex:SetVertexColor(1, 1, 1); b.text:SetText("")
      if rank == "BiS" then
        b.text:SetText("|cffff8000Pre-BiS|r")
      elseif rank and rank ~= "up" then
        b.tex:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
      elseif rank == "up" then
        b.tex:SetTexture("Interface\\Buttons\\Arrow-Up-Up"); b.tex:SetVertexColor(0.3, 1, 0.3)
      end
      b:SetShown(rank ~= nil)
    end
  end
  -- your GearScore: bottom right of the character frame, level with the weapon slots
  local right, weapons = CharacterTrinket1Slot, CharacterSecondaryHandSlot
  if right and weapons then
    local box = ns.gsBox
    if not box then
      box = CreateFrame("Frame", nil, right:GetParent())
      box:SetSize(90, 20)
      box.text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
      box.text:SetPoint("RIGHT")
      box:EnableMouse(true)
      box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Gearscore " .. (self.gs or "?"))
        GameTooltip:AddLine("Average item level " .. (self.ilvl or "?"), 1, 1, 1)
        GameTooltip:AddLine("Item level, quality and slot of your gear (TacoTip formula) - says nothing about your spec's stats.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
      end)
      box:SetScript("OnLeave", GameTooltip_Hide)
      ns.gsBox = box
    end
    local gs, ilvl
    if NodoArmoryDB.gearScore ~= false then gs, ilvl = ns.playerGS() end
    box.gs, box.ilvl = gs, ilvl
    local wb, rb = weapons:GetBottom(), right:GetBottom()
    box:ClearAllPoints()
    box:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, (wb and rb) and (wb - rb) or -46)
    box.text:SetText(gs and ("GS " .. ns.gsTotalColor(gs) .. gs .. "|r") or "")
    box:SetShown(gs ~= nil)
  end
end

---------------------------------------------------------------------------
-- Position: right of the character frame AND of anything sticking out of it (the side tabs)
---------------------------------------------------------------------------
local function rightEdge()
  local cfRight = CharacterFrame:GetRight()
  if not cfRight then return 4 end
  local maxRight = cfRight
  local function scan(parent)
    for _, child in ipairs({ parent:GetChildren() }) do
      if child ~= panel and child ~= toggleBtn and child:IsShown() then
        local l, r = child:GetLeft(), child:GetRight()
        if l and r and r > maxRight and l >= cfRight - 60 and r - cfRight < 120 then maxRight = r end
      end
    end
  end
  scan(CharacterFrame)
  if PaperDollFrame then scan(PaperDollFrame) end
  for i = 1, 8 do
    local tab = _G["CharacterFrameTab" .. i]
    if tab and tab:IsShown() and tab:GetRight() and tab:GetLeft() and tab:GetLeft() >= cfRight - 60 then
      maxRight = math.max(maxRight, tab:GetRight())
    end
  end
  return (maxRight - cfRight) + 6
end

local function reposition()
  if not panel then return end
  local dx = rightEdge()
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", dx, 0)
  panel:SetPoint("BOTTOMLEFT", CharacterFrame, "BOTTOMRIGHT", dx, 0)
  toggleBtn:ClearAllPoints()
  toggleBtn:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", dx, -28)
end

---------------------------------------------------------------------------
-- Enchants tab of the selected slot: same layout as the items - icon, source, stats, cost;
-- the current enchant pinned on top; BiS, best value and the one on your item marked
---------------------------------------------------------------------------
local ENCH_SRC = {
  { "Trainer", "Interface\\GossipFrame\\TrainerGossipIcon" },
  { "Libram", "Interface\\GossipFrame\\ActiveQuestIcon" },
  { "Quest", "Interface\\GossipFrame\\ActiveQuestIcon" },
  { "reputation", "Interface\\GossipFrame\\TabardGossipIcon" },
  { "Vendor", "Interface\\GossipFrame\\VendorGossipIcon" },
  { "Drop", "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" },
  { "Leatherworking", "Interface\\Icons\\Trade_LeatherWorking" },
}
local KIND_ICON = {
  ["Armor kit"] = "Interface\\Icons\\Trade_LeatherWorking", Counterweight = "Interface\\Icons\\Trade_BlackSmithing",
  ["Shield spike"] = "Interface\\Icons\\Trade_BlackSmithing", Scope = "Interface\\Icons\\Trade_Engineering",
}
local function enchSourceIcon(e)
  if KIND_ICON[e.k] then return KIND_ICON[e.k] end
  for _, x in ipairs(ENCH_SRC) do if (e.src or ""):find(x[1]) then return x[2] end end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function enchIcon(e)
  local kind, id = (e.wh or ""):match("^(%a+)=(%d+)")
  id = tonumber(id)
  if kind == "item" and id then return C_Item.GetItemIconByID(id) or 134400 end
  if kind == "spell" and id then
    local t = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or (GetSpellTexture and GetSpellTexture(id))
    if t then return t end
  end
  return "Interface\\Icons\\Trade_Engraving"
end

-- the materials of a crafted reagent (armor kit, spike ...); a material that is crafted itself
-- (the plain kit inside a Mystic kit) gets its own materials below it
-- the rule above a sum, like on an invoice: a thin grey line in the price column
local function addSumRule()
  GameTooltip:AddDoubleLine(" ", "|TInterface\\Buttons\\WHITE8X8:1:110:0:0:8:8:0:8:0:8:150:150:150|t")
end

local function addCraftLines(id, count, indent, depth)
  local r = ns.CRAFT[id]
  for _, m in ipairs(r.m) do
    local need = m[2] * count
    local have = C_Item.GetItemCount and C_Item.GetItemCount(m[1], true) or 0
    local p, how = ns.unitPrice(m[1], depth)
    GameTooltip:AddDoubleLine(indent .. need .. "x " .. ns.reagentName(m[1])
        .. (have > 0 and ("  " .. (have >= need and "|cff40ff40" or "|cffffd100") .. "(have " .. have .. ")|r") or ""),
      p and (ns.coins(p * need) .. (how == "craft" and " |cff9d9d9d(craft)|r" or "")) or "|cffff4040no listing|r",
      0.8, 0.8, 0.8, 1, 1, 1)
    if ns.CRAFT[m[1]] and depth < 2 then addCraftLines(m[1], need, indent .. "    ", depth + 1) end
  end
end

local function addCraftBlock(id, count)
  local r = ns.CRAFT[id]
  if not r then return end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine("Craft it: " .. r.prof .. " (" .. r.skill .. ")", (ns.recipeStatus(id, r.prof)), 1, 1, 1)
  addCraftLines(id, count, "", 1)
  local c, miss = ns.craftCost(id)
  if c then
    addSumRule()
    GameTooltip:AddDoubleLine("Materials" .. (#miss > 0 and " (incomplete)" or ""), ns.coins(c * count), 1, 0.82, 0, 1, 1, 1)
  end
end

local function enchTooltip(owner, e)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if e.av then GameTooltip:AddLine(e.n, 0.12, 1, 0) else GameTooltip:AddLine(e.n, 0.62, 0.62, 0.62) end
  GameTooltip:AddLine(e.k, 1, 1, 1)
  if not e.av then GameTooltip:AddLine(e.why, 1, 0.25, 0.25, true) end
  GameTooltip:AddLine("Source: " .. (e.src or "?"), 0.62, 0.62, 0.62, true)
  GameTooltip:AddLine("Use: " .. e.e, 0.12, 1, 0, true)
  if #e.m > 0 then
    GameTooltip:AddLine(" ")
    local crafted = false
    for _, m in ipairs(e.m) do if m[1] ~= 0 and ns.CRAFT[m[1]] then crafted = true end end
    if crafted then GameTooltip:AddDoubleLine("Buy it:", "Auction House", 1, 1, 1, 0.62, 0.62, 0.62)
    else GameTooltip:AddLine("Reagents", 1, 1, 1) end
    for _, m in ipairs(e.m) do
      local id, n = m[1], m[2]
      if id == 0 then
        GameTooltip:AddDoubleLine(ns.reagentName(id), ns.coins(n * 10000), 0.8, 0.8, 0.8, 1, 1, 1)
      else
        local p = ns.ahPrice(id)
        local have = C_Item.GetItemCount and C_Item.GetItemCount(id, true) or 0
        GameTooltip:AddDoubleLine(n .. "x " .. ns.reagentName(id) .. (have > 0 and ("  |cff9d9d9d(have " .. have .. ")|r") or ""),
          p and ns.coins(p * n) or "|cffff4040no listing|r", 0.8, 0.8, 0.8, 1, 1, 1)
      end
    end
    if e.cost then
      addSumRule()
      GameTooltip:AddDoubleLine("Total" .. (#(e.miss or {}) > 0 and " (incomplete)" or ""), ns.coins(e.cost), 1, 0.82, 0, 1, 1, 1)
    end
    for _, m in ipairs(e.m) do if m[1] ~= 0 and ns.CRAFT[m[1]] then addCraftBlock(m[1], m[2]) end end
  end
  if e.note then GameTooltip:AddLine(e.note, 0.62, 0.62, 0.62, true) end
  GameTooltip:AddLine("Click: Wowhead link", 0.6, 0.8, 1)
  GameTooltip:Show()
end

local function setEnchIcon(r, y, e, badge, checked)
  local b = r.icons[1]
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", DX.icon, y)
  b.tex:SetTexture(e and enchIcon(e) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
  b.tex:SetDesaturated(e and not e.av or false)
  b.frame:SetVertexColor(0.12, 1, 0); b.frame:SetShown(e ~= nil)
  b.badge:SetText(badge or "")
  b.check:Hide()
  b:SetScript("OnEnter", function(self) if e then enchTooltip(self, e) end end)
  b:SetScript("OnClick", function() if e then ns.copyURL(ns.enchantURL(e)) end end)
  b:Show()
end

local function enchStats(r, e)
  for k, st in ipairs(ns.STATS) do
    local v = e and e.st and e.st[st[1]]
    place(r.vals[k], DX.stats + (k - 1) * STATW, LINE1 - 3, STATW,
      (v and v ~= 0) and ("|cff1eff00+" .. statText(v, st[1]) .. "|r") or "")
  end
end

local function enchName(e)
  local col = not e.av and "|cff808080" or (e.k == "Armor kit" and "|cff0070dd" or "|cff1eff00")
  return col .. e.n .. "|r"
end

local function enchantView()
  statHeaders("Enchant", "Cost (AH)", true)
  panel.title2:ClearAllPoints()
  panel.title2:SetPoint("LEFT", panel.modeEnch, "RIGHT", 12, 0)
  panel.title2:SetPoint("RIGHT", panel.gear, "LEFT", -8, 0)
  local label = GROUP_LABEL[selected] or ns.slotById[selected].label
  panel.title2:SetText(label .. " - all enchants for " .. (ns.spec and ns.spec.name or "") .. ". BiS = most " .. ns.role.main
    .. ", Best value = most per gold.")

  local link = GetInventoryItemLink("player", selected)
  local curID, curText = ns.currentEnchant(selected)
  local list, bis, best, partial, guide = {}, nil, nil, false, nil
  local blocked
  if not ns.hasList then blocked = "No gear list for this spec (gear button: settings, choose your spec)."
  elseif not ns.enchantSlotKnown(selected) then blocked = "This slot cannot be enchanted."
  elseif not link then blocked = "Nothing equipped in this slot."
  else list, bis, best, partial, guide = ns.enchantOptions(selected) end

  -- pinned: the enchant on your item now
  local cur
  for _, e in ipairs(list) do if not cur and ns.isCurrentEnchant(e, curID, curText) then cur = e end end
  local p = panel.pinRows[1]
  if not p then p = newRow(1, panel.pin); panel.pinRows[1] = p end
  resetRow(p)
  p:SetPoint("TOPLEFT", 0, 0); p:SetPoint("RIGHT", panel.pin, "RIGHT")
  setEnchIcon(p, -2, cur, cur and cur == bis and "|cffff8000BiS|r" or nil, false)
  if not cur then
    local b = p.icons[1]
    b.tex:SetTexture(curText and "Interface\\Icons\\Trade_Engraving" or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    b.frame:SetShown(curText ~= nil)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(curText or "Not enchanted"); GameTooltip:Show()
    end)
    b:SetScript("OnClick", nil)
  end
  if cur then setSource(p, 1, LINE1, enchSourceIcon(cur), cur.src, function() ns.openEnchantSource(cur) end) end
  setName(p, 1, LINE1, cur and enchName(cur) or curText and ("|cff1eff00" .. curText .. "|r") or "|cff9d9d9dnot enchanted|r")
  enchStats(p, cur)
  local sub = { "|cffffd100Now on " .. (link or "|cff9d9d9dnothing equipped|r") .. "|r" }
  if guide then sub[#sub + 1] = "|cff9d9d9dWowhead guide pick:|r " .. guide end
  if blocked then sub[#sub + 1] = "|cffff8040" .. blocked .. "|r" end
  local ph = setSub(p, LINE2, table.concat(sub, "   "))
  p:SetHeight(ph)
  p:Show()
  setPins(1, ph)

  local y = 0
  for i, e in ipairs(list) do
    local r = getRow(i)
    r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", panel.content, "RIGHT")
    local isB, isV = e == bis, e == best
    local applied = e == cur
    setEnchIcon(r, -2, e, isB and "|cffff8000BiS|r" or nil, applied)
    setSource(r, 1, LINE1, enchSourceIcon(e), e.src, function() ns.openEnchantSource(e) end)
    setName(r, 1, LINE1, enchName(e))
    enchStats(r, e)
    place(r.price, DX.price, LINE1 - 3, PRICE_W, e.cost and ((#e.miss > 0 and "|cffff4040+ ?|r  " or "") .. ns.coins(e.cost))
      or "|cff9d9d9dno price|r")
    local tags = {}
    if isB then tags[#tags + 1] = "|cffff8000BiS|r" end
    if isV then tags[#tags + 1] = "|cffffd100Best value" .. (partial and " *" or "") .. "|r" end
    local info
    if not e.av then info = "|cffff4040" .. e.why .. "|r"
    elseif e.score > 0 then
      info = (ns.role == ns.ROLES.heal and "healing-eq %.1f" or "value %.1f"):format(e.score)
        .. ((e.cost and e.cost > 0) and ("  ·  %.2f per gold"):format(e.score / (e.cost / 10000)) or "")
    else info = e.note or ("no " .. ns.role.main .. " value") end
    local line = (#tags > 0 and (table.concat(tags, " + ") .. "   ") or "") .. "|cff9d9d9d" .. e.k .. " · " .. (e.src or "?")
      .. "|r   " .. (e.av and e.e or ("|cff808080" .. e.e .. "|r")) .. "   |cff9d9d9d" .. info .. "|r"
    local h = setSub(r, LINE2, line)
    r:SetHeight(h)
    r:SetAlpha(e.av and 1 or 0.6)
    r.box:SetShown(applied)
    r:Show()
    y = y + h + 4
  end
  return #list, y
end


---------------------------------------------------------------------------
-- "Here": every upgrade you can get where you are (dungeon, raid or the zone on the world map) -
-- from all slots, best gain first; the line below names the slot and the boss, quest or vendor
---------------------------------------------------------------------------
local VIEW_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 13, 16, 17, 18 }

local function zoneView()
  statHeaders("Item", "AH")
  panel.title2:ClearAllPoints()
  panel.title2:SetPoint("LEFT", panel.modeEnch, "RIGHT", 12, 0)
  panel.title2:SetPoint("RIGHT", panel.gear, "LEFT", -8, 0)
  setPins(0, 0)
  local here = ns.here()
  local found = {}
  if ns.hasList then
    for _, slot in ipairs(VIEW_ORDER) do
      local base = viewBase(slot) or {}
      local worn = wornSet(slot)
      local label = GROUP_LABEL[slot] or ns.slotById[slot].label
      for _, x in ipairs(entriesFor(slot)) do
        if not worn[x.e.id] and x.stats and value(x.stats) > value(base) then
          local src = ns.sourcesHere(x.e.id, here, x.e)
          if #src > 0 then
            local texts = {}
            for i = 1, math.min(3, #src) do texts[#texts + 1] = ns.sourceText(src[i]) end
            found[#found + 1] = { x = x, base = base, worn = worn, gain = value(x.stats) - value(base),
              sub = "|cffffd100" .. label .. "|r   " .. table.concat(texts, "   ") }
          end
        end
      end
    end
  end
  table.sort(found, function(a, b) return a.gain > b.gain end)
  panel.title2:SetText(("Here: |cffffffff%s|r - %d upgrade%s for %s, best gain first"):format(here.name, #found,
    #found == 1 and "" or "s", ns.spec and ns.spec.name or "?"))
  local level = UnitLevel("player")
  local y = 0
  for n, f in ipairs(found) do y = y + listRow(n, y, f.x, f.base, f.worn, level, f.sub) end
  if #found == 0 then
    local r = getRow(1)
    r:SetPoint("TOPLEFT", 0, 0); r:SetPoint("RIGHT", panel.content, "RIGHT")
    place(r.names[1], DX.icon + 8, -12, 600, "|cff9d9d9dNothing here is better than what you wear.|r")
    r:SetHeight(40); r:Show()
    return 1, 40
  end
  return #found, y
end

-- the side tab at the bottom of the character frame's tab column (looks like the others:
-- atlas common-sidetab, 55 x 55, 2 px apart)
local zoneTab
local function atlasOK(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end
local function updateZoneTab()
  if zoneTab then zoneTab.selected:SetShown(panel and panel:IsShown() and mode == "zone" or false) end
end
local function buildZoneTab()
  local holder = _G.CharacterFrameModeTabs
  if not holder or zoneTab then return end
  local last
  for i = 1, 12 do
    local t = _G["CharacterFrameModeTab" .. i]
    if t then last = t end
  end
  zoneTab = CreateFrame("Frame", "NodoArmoryZoneTab", holder)
  zoneTab:SetSize(55, 55)
  if last then zoneTab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2) else zoneTab:SetPoint("TOPLEFT") end
  local function layer(lvl, atlas, w, h)
    local t = zoneTab:CreateTexture(nil, lvl)
    t:SetSize(w, h); t:SetPoint("CENTER")
    if atlasOK(atlas) then t:SetAtlas(atlas) end
    return t
  end
  layer("BACKGROUND", "common-sidetab", 55, 60)
  local icon = zoneTab:CreateTexture(nil, "ARTWORK")
  icon:SetSize(50, 50); icon:SetPoint("CENTER", -4, 0)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
  icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
  if atlasOK("common-sidetab-mask") then
    local mask = zoneTab:CreateMaskTexture()
    mask:SetAtlas("common-sidetab-mask"); mask:SetSize(55, 60); mask:SetPoint("CENTER")
    icon:AddMaskTexture(mask)
  end
  zoneTab.selected = layer("OVERLAY", "common-sidetab-selected", 55, 60)
  zoneTab.selected:Hide()
  layer("HIGHLIGHT", "common-sidetab-hover", 55, 60)
  zoneTab:EnableMouse(true)
  zoneTab:SetScript("OnMouseUp", function() ns.toggleZone() end)
  zoneTab:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Upgrades here")
    GameTooltip:AddLine("NodoArmory: what you can get in this dungeon, raid or zone", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  zoneTab:SetScript("OnLeave", GameTooltip_Hide)
end

function ns.toggleZone()
  if not panel then return end
  if panel:IsShown() and mode == "zone" then panel:Hide()
  else
    mode = "zone"; NodoArmoryDB.mode = "zone"
    if panel:IsShown() then ns.refresh() else panel:Show() end
  end
  updateZoneTab()
end

---------------------------------------------------------------------------
-- Loot window and roll frames: for an item that would be an upgrade, the stat changes next to it
---------------------------------------------------------------------------
local function tagOn(frame)
  if not frame.nodoTag then
    local t = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    t:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    t:SetBackdropColor(0.05, 0.05, 0.05, 0.92); t:SetBackdropBorderColor(0.25, 0.8, 0.25, 0.9)
    t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.text:SetPoint("LEFT", 8, 0)
    t:SetFrameLevel(frame:GetFrameLevel() + 5)
    frame.nodoTag = t
  end
  return frame.nodoTag
end

local function setTag(frame, link, anchorTo)
  local text = ns.upgradeText(link)
  if not text then if frame.nodoTag then frame.nodoTag:Hide() end return end
  local t = tagOn(frame)
  t.text:SetText(text)
  t:SetSize(t.text:GetStringWidth() + 16, 22)
  t:ClearAllPoints(); t:SetPoint("LEFT", anchorTo or frame, "RIGHT", 6, 0)
  t:Show()
end

local function slotOf(card)
  local d = card.GetElementData and card:GetElementData()
  return (type(d) == "table" and (d.slotIndex or d.slot)) or card.slotIndex or (card.GetSlotIndex and card:GetSlotIndex())
end

function ns.decorateLoot()
  local sb = LootFrame and LootFrame.ScrollBox
  if not (sb and sb.ForEachFrame) then return end
  sb:ForEachFrame(function(card)
    local slot = slotOf(card)
    setTag(card, slot and GetLootSlotLink(slot), LootFrame)
    if card.nodoTag then card.nodoTag:ClearAllPoints(); card.nodoTag:SetPoint("LEFT", card, "RIGHT", 22, 0) end
  end)
end

function ns.decorateRoll(rollID)
  for i = 1, 4 do
    local g = _G["GroupLootFrame" .. i]
    if g and g:IsShown() and g.rollID == rollID then setTag(g, GetLootRollItemLink(rollID)) end
  end
end

local lootEv = CreateFrame("Frame")
lootEv:RegisterEvent("LOOT_OPENED")
lootEv:RegisterEvent("LOOT_SLOT_CHANGED")
lootEv:RegisterEvent("START_LOOT_ROLL")
lootEv:SetScript("OnEvent", function(_, event, arg)
  if event == "START_LOOT_ROLL" then
    C_Timer.After(0.1, function() pcall(ns.decorateRoll, arg) end)
  else
    C_Timer.After(0, function() pcall(ns.decorateLoot) end)
  end
end)

local function setMode(m)
  mode = m
  NodoArmoryDB.mode = m
  ns.refresh()
end

function ns.refresh()
  if CharacterFrame and CharacterFrame:IsShown() then updateBadges() end
  if not panel or not panel:IsShown() then return end
  reposition()
  ns.setTabActive(panel.modeGear, mode == "gear"); ns.setTabActive(panel.modeEnch, mode == "ench")
  panel.tabs:SetShown(false)
  local view = mode == "zone" and zoneView or mode == "ench" and enchantView or detail
  local ok, n, h = pcall(view)
  if not ok then
    -- never leave the rows of the previous view standing: empty list, the error to the error handler
    local err = n
    n, h = 0, 0
    panel.title2:SetText("|cffff5050NodoArmory: this view failed - please report the Lua error|r")
    if geterrorhandler then geterrorhandler()(err) end
  end
  updateZoneTab()
  panel.scroll:SetPoint("TOPLEFT", 6, -(TOP + panel.pinH))
  for i = n + 1, #rows do rows[i]:Hide() end
  panel.content:SetHeight(math.max(1, h))
  panel.foot:SetText(ns.priceSourcesText())
end

-- tabs in the style of the quest log's zone headers: a dark bar with the name in gold; the active
-- one lit up, a soft highlight on hover
local function headerTab(parent, text, w, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, 22)
  b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                  edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.label:SetPoint("CENTER", 0, 0)
  b.label:SetText(text)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  hl:SetBlendMode("ADD"); hl:SetAlpha(0.5)
  b:SetScript("OnClick", onClick)
  ns.setTabActive(b, false)
  return b
end

function ns.setTabActive(b, on)
  if on then
    b:SetBackdropColor(0.28, 0.22, 0.13, 1); b:SetBackdropBorderColor(0.52, 0.42, 0.24, 1)
    b.label:SetTextColor(1, 0.93, 0.62)
  else
    b:SetBackdropColor(0.11, 0.09, 0.07, 1); b:SetBackdropBorderColor(0.3, 0.25, 0.17, 1)
    b.label:SetTextColor(0.72, 0.58, 0.28)
  end
end

local function build()
  panel = CreateFrame("Frame", "NodoArmoryPanel", PaperDollFrame or CharacterFrame, "BackdropTemplate")
  panel:SetWidth(WIDTH)
  panel:EnableMouse(true)
  panel:SetScale(NodoArmoryDB.scale or 1)
  -- solid background so nothing of the world shines through
  panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                      edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  panel:SetBackdropColor(0.055, 0.05, 0.045, 0.98)
  panel:SetBackdropBorderColor(0.55, 0.45, 0.25, 1)
  local head = panel:CreateTexture(nil, "ARTWORK")
  head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT")
  head:SetHeight(32)
  head:SetAtlas("ui-damagemeters-header-bar")

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 10, -9)
  title:SetText("NodoArmory")
  panel.modeGear = headerTab(panel, "Items", 84, function() setMode("gear") end)
  panel.modeGear:SetPoint("LEFT", title, "RIGHT", 12, 0)
  panel.modeEnch = headerTab(panel, "Enchants", 96, function() setMode("ench") end)
  panel.modeEnch:SetPoint("LEFT", panel.modeGear, "RIGHT", 4, 0)
  panel.title2 = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.title2:SetPoint("LEFT", panel.modeEnch, "RIGHT", 10, 0)
  panel.title2:SetTextColor(0.7, 0.7, 0.7)
  panel.title2:SetWordWrap(false)
  panel.title2:SetJustifyH("LEFT")

  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButtonNoScripts")
  close:SetPoint("TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() panel:Hide() end)

  panel.headBar = CreateFrame("Frame", nil, panel)
  panel.headBar:SetPoint("TOPLEFT", 6, -(TOP - 18))
  panel.headBar:SetPoint("TOPRIGHT", -28, -(TOP - 18))
  panel.headBar:SetHeight(14)
  panel.heads = {}
  for i = 1, 12 do
    local fs = panel.headBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetTextColor(0.8, 0.65, 0.2)
    panel.heads[i] = fs
  end

  -- pinned rows (worn item / current enchant) + divider: they never scroll
  panel.pin = CreateFrame("Frame", nil, panel)
  panel.pin:SetPoint("TOPLEFT", 6, -TOP)
  panel.pin:SetPoint("TOPRIGHT", -28, -TOP)
  panel.pin:SetHeight(40)
  local pbg = panel.pin:CreateTexture(nil, "BACKGROUND")
  pbg:SetPoint("TOPLEFT"); pbg:SetPoint("BOTTOMRIGHT", 0, 8)
  pbg:SetColorTexture(1, 0.82, 0, 0.07)
  local line = panel.pin:CreateTexture(nil, "ARTWORK")
  line:SetPoint("BOTTOMLEFT", 0, 2); line:SetPoint("BOTTOMRIGHT", 0, 2)
  line:SetHeight(2)
  line:SetColorTexture(0.75, 0.6, 0.25, 0.9)
  panel.pinRows, panel.pinH = {}, 40
  panel.pin:Hide()

  -- gear button: NodoArmory's settings (spec, scale, GearScore …) in Blizzard's options
  panel.gear = CreateFrame("Button", nil, panel)
  panel.gear:SetSize(18, 18)
  panel.gear:SetPoint("TOPRIGHT", -30, -7)
  panel.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  panel.gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  panel.gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Spec: " .. (ns.spec and ns.spec.name or "?"))
    GameTooltip:AddLine("Click: settings - spec, size, Gearscore …", 1, 1, 1)
    GameTooltip:Show()
  end)
  panel.gear:SetScript("OnLeave", GameTooltip_Hide)
  panel.gear:SetScript("OnClick", function() ns.openSettings() end)

  -- weapon tabs (slot views of main hand / off hand only)
  panel.tabs = CreateFrame("Frame", nil, panel)
  panel.tabs:SetSize(310, 22)
  panel.tabs:SetPoint("RIGHT", panel.gear, "LEFT", -6, 0)
  local function tab(text, sets)
    return headerTab(panel.tabs, text, sets and 170 or 130, function() weaponTab = sets; ns.refresh() end)
  end
  panel.tabSlot = tab("Main hand only", false)
  panel.tabSets = tab("1H + Off hand vs 2H", true)
  panel.tabSets:SetPoint("RIGHT", panel.tabs, "RIGHT")
  panel.tabSlot:SetPoint("RIGHT", panel.tabSets, "LEFT", -4, 0)
  panel.tabs:Hide()

  panel.scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  panel.scroll:SetPoint("TOPLEFT", 6, -TOP)
  panel.scroll:SetPoint("BOTTOMRIGHT", -28, 22)
  panel.content = CreateFrame("Frame", nil, panel.scroll)
  panel.content:SetSize(WIDTH - 34, 1)
  panel.scroll:SetScrollChild(panel.content)

  panel.foot = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  panel.foot:SetPoint("BOTTOMLEFT", 8, 6)
  local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMRIGHT", -10, 6)
  hint:SetText("Source: Journal / AtlasLoot  ·  Icon: Wowhead  ·  Shift: link  ·  Ctrl: try on")
  panel.foot:SetPoint("RIGHT", hint, "LEFT", -12, 0)
  panel.foot:SetJustifyH("LEFT"); panel.foot:SetWordWrap(false)

  panel:SetScript("OnShow", function() ns.refresh() end)
  panel:HookScript("OnHide", function() updateZoneTab() end)

  toggleBtn = CreateFrame("Button", "NodoArmoryToggle", PaperDollFrame or CharacterFrame)
  toggleBtn:SetSize(28, 28)
  toggleBtn:SetNormalTexture("Interface\\Icons\\INV_Helmet_32")
  toggleBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  toggleBtn:SetScript("OnClick", function() NodoArmoryDB.open = true; toggleBtn:Hide(); panel:Show() end)
  toggleBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("NodoArmory")
    GameTooltip:AddLine("Gear guide and upgrades for your slots", 1, 1, 1)
    GameTooltip:Show()
  end)
  toggleBtn:SetScript("OnLeave", GameTooltip_Hide)

  reposition()
  -- no automatic window: the panel opens only on a right-click on a slot (or /na)
  panel:Hide()
  toggleBtn:Hide()
  CharacterFrame:HookScript("OnShow", function() ns.refreshSoon() end)
  CharacterFrame:HookScript("OnHide", function() panel:Hide() end)
  CharacterFrame:HookScript("OnSizeChanged", function() reposition() end)
  updateBadges()
end

function ns.init()
  if not CharacterFrame then return end
  selected = viewSlot(ns.slotById[NodoArmoryDB.slot or 1] and NodoArmoryDB.slot or 1)
  mode = (NodoArmoryDB.mode == "ench" or NodoArmoryDB.mode == "zone") and NodoArmoryDB.mode or "gear"
  build()
  buildZoneTab()
end

function ns.toggle()
  if not panel then return end
  if not CharacterFrame:IsShown() then
    if ToggleCharacter then ToggleCharacter("PaperDollFrame") else CharacterFrame:Show() end
    panel:Show()
  else
    panel:SetShown(not panel:IsShown())
  end
end

local function chooseSpec(key)
  if ns.spec and ns.spec.key == key then return end
  ns.setSpec(key)
  selected = viewSlot(selected)
  ns.refresh()
  print("|cffffd100NodoArmory:|r gear list for " .. (ns.spec and ns.spec.name or "?")
    .. (ns.hasList and "" or " - no list for this spec yet"))
end

ns.chooseSpec = chooseSpec

function ns.panelFrame() return panel end

-- open the panel on one slot (what right-clicking that item on the character does)
function ns.showSlot(id)
  if not panel then return end
  selectSlot(id)
  if mode == "zone" then mode = "gear"; NodoArmoryDB.mode = "gear" end
  panel:Show()
  ns.refresh()
end
