-- NodoArmory in the bags: a green arrow on items that would be an upgrade for you right now
-- (usable, your level, better than what you wear by your spec's stat weights).
local ADDON, ns = ...

local function arrow(btn)
  local t = btn.nodoUpgrade
  if not t then
    t = btn:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(14, 14)
    t:SetPoint("TOPLEFT", 1, -1)
    if not pcall(t.SetAtlas, t, "bags-greenarrow", false) or not t:GetAtlas() then
      t:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
      t:SetRotation(math.pi)
    end
    btn.nodoUpgrade = t
  end
  return t
end

local function isUpgrade(bag, slot)
  local link = C_Container.GetContainerItemLink(bag, slot)
  if not link or (ns.secret and ns.secret(link)) then return false end
  local req = select(5, C_Item.GetItemInfo(link))
  if req and req > (UnitLevel("player") or 60) then return false end
  local ok, text, gain = pcall(ns.upgradeText, link)
  return ok and text ~= nil and (gain or 0) > 0
end

local function markButton(btn)
  if not btn or not btn.GetBagID then return end
  local on = NodoArmoryDB.bagArrows == true and isUpgrade(btn:GetBagID(), btn:GetID())
  if on then arrow(btn):Show() elseif btn.nodoUpgrade then btn.nodoUpgrade:Hide() end
end

local function eachFrame(fn)
  local frames = { ContainerFrameCombinedBags }
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
  for _, f in ipairs(frames) do
    if f and f:IsShown() and f.EnumerateValidItems then
      for _, btn in f:EnumerateValidItems() do fn(btn) end
    end
  end
end

local pending
function ns.updateBagArrows()
  if pending then return end
  pending = true
  C_Timer.After(0.2, function()
    pending = false
    if InCombatLockdown() then return end
    eachFrame(markButton)
  end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED",
  "PLAYER_REGEN_ENABLED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function() ns.updateBagArrows() end)

-- bags opened: mark them
local function hookFrames()
  local frames = { ContainerFrameCombinedBags }
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
  for _, f in ipairs(frames) do
    if f and not f.nodoHooked then
      f:HookScript("OnShow", ns.updateBagArrows)
      f.nodoHooked = true
    end
  end
end
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", hookFrames)
