-- NodoArmory settings in Blizzard's options (Options -> AddOns -> NodoArmory).
-- The gear button in the NodoArmory window opens them.
local ADDON, ns = ...

local category

local function onOff(key, offByDefault)   -- "anything but false is on", or "only true is on"
  if offByDefault then
    return function() return NodoArmoryDB[key] == true end,
      function(v) NodoArmoryDB[key] = v and true or false; ns.refresh(); if ns.updateBagArrows then ns.updateBagArrows() end end
  end
  return function() return NodoArmoryDB[key] ~= false end,
    function(v) NodoArmoryDB[key] = v and true or false; ns.refresh(); if ns.updateBagArrows then ns.updateBagArrows() end end
end

local function register()
  if category or not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting) then return end
  category = Settings.RegisterVerticalLayoutCategory("NodoArmory")

  local function checkbox(key, name, tooltip, offByDefault)
    local get, set = onOff(key, offByDefault)
    local s = Settings.RegisterProxySetting(category, "NodoArmory_" .. key, Settings.VarType.Boolean, name,
      not offByDefault, get, set)
    Settings.CreateCheckbox(category, s, tooltip)
  end

  -- spec: which gear list and stat weights are used (per character)
  local function specOptions()
    local c = Settings.CreateControlTextContainer()
    for _, sp in ipairs((ns.classSpecs())) do
      c:Add(sp.key, sp.name .. (sp.list and "" or " (no list yet)"))
    end
    return c:GetData()
  end
  local first = (ns.classSpecs())[1]
  local spec = Settings.RegisterProxySetting(category, "NodoArmory_spec", Settings.VarType.String, "Spec",
    first and first.key or "",
    function() return ns.spec and ns.spec.key or (first and first.key) or "" end,
    function(v) if ns.chooseSpec then ns.chooseSpec(v) end end)
  Settings.CreateDropdown(category, spec, specOptions, "Whose gear list and stat weights NodoArmory uses for this character.")

  local scale = Settings.RegisterProxySetting(category, "NodoArmory_scale", Settings.VarType.Number, "Scale", 1,
    function() return NodoArmoryDB.scale or 1 end,
    function(v)
      NodoArmoryDB.scale = v
      if NodoArmoryPanel then NodoArmoryPanel:SetScale(v) end
    end)
  local o = Settings.CreateSliderOptions(0.6, 1.6, 0.05)
  o:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return math.floor(v * 100 + 0.5) .. "%" end)
  Settings.CreateSlider(category, scale, o, "Size of the NodoArmory window.")

  local above = Settings.RegisterProxySetting(category, "NodoArmory_maxAbove", Settings.VarType.Number,
    "Max. levels above me", 10,
    function() return NodoArmoryDB.maxAbove or 10 end,
    function(v) NodoArmoryDB.maxAbove = math.floor(v + 0.5); ns.refresh() end)
  local ao = Settings.CreateSliderOptions(0, 60, 1)
  ao:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return "+" .. math.floor(v + 0.5) end)
  Settings.CreateSlider(category, above, ao,
    "While levelling: show items up to your level plus this many levels (e.g. +10 at level 5: items up to level 15).")

  checkbox("gearScore", "Gearscore", "Gearscore on the character frame and in the GS column (TacoTip formula). Off: no Gearscore anywhere.")
  checkbox("gsTooltip", "Gearscore in tooltips", "The line \"Gearscore: 123\" below the enchant, and the GS change in the comparison line.")
  checkbox("bagArrows", "Upgrade arrows in bags", "A green arrow on items in your bags that would be an upgrade for you now.", true)
  checkbox("tooltip", "Item tooltip line", "Guide rank and the comparison with what you wear in item tooltips.")
  checkbox("badges", "Badges on the character frame", "Pre-BiS, check mark or arrow on your equipped items.")
  checkbox("rightClick", "Right-click opens NodoArmory", "Right-click an item on the character frame to open its slot.")
  local get, set = onOff("scanButton")
  local sb = Settings.RegisterProxySetting(category, "NodoArmory_scanButton", Settings.VarType.Boolean,
    "Scan button at the auction house", true, get, function(v)
      if (NodoArmoryDB.scanButton ~= false) ~= v then ns.toggleScanButton() end
    end)
  Settings.CreateCheckbox(category, sb, "The NodoArmory Scan button below the auction house window.")

  Settings.RegisterAddOnCategory(category)
end

function ns.openSettings()
  if InCombatLockdown() then
    print("|cffffd100NodoArmory:|r settings can't be opened in combat")
    return
  end
  register()
  if category then Settings.OpenToCategory(category:GetID()) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() register() end)
