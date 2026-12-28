-- NodoArmory auction house scan.
-- At the auction house a "NodoArmory Scan" button reads every listing (or /na scan). Per item it
-- keeps the lowest buyout, how many are on sale and a short daily history, per realm and faction,
-- in NodoArmoryDB.market. NodoArmory's prices use it together with Goonberg and MarketSync
-- (the newest price wins).
--
-- Two ways to read the auction house, whichever the client has:
--   browse     the normal search with an empty search text, page by page: cheapest price and
--              quantity of every listed item (no median). Default, because the full download
--              (replicate) stopped answering in Forever in December 2026.
--   replicate  the full download of all single auctions (/na scan full), with median and 25 %.
--   getall     the old classic API (QueryAuctionItems getAll), for clients without C_AuctionHouse.
local ADDON, ns = ...

local HISTORY_DAYS = 14
local BUTTON_TEXT = "NodoArmory Scan"

local function say(msg) print("|cffffd100NodoArmory:|r " .. msg) end
local function secret(v) return issecretvalue and issecretvalue(v) end
local function today() return date("%Y-%m-%d") end

-- GetRealmName() can be empty on Forever; fall back to the other realm sources
-- (same order as NodoLink, so the keys of scans taken over from it match)
local function realmName()
  local r = GetRealmName()
  if r and r ~= "" then return r end
  r = GetNormalizedRealmName and GetNormalizedRealmName()
  if r and r ~= "" then return r end
  local _, r2 = UnitFullName("player")
  if r2 and r2 ~= "" then return r2 end
end

ns.realmName = realmName

function ns.marketKey() return (realmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?") end

local function db()
  NodoArmoryDB.market = NodoArmoryDB.market or {}
  return NodoArmoryDB
end

local scan      -- { items = { [itemID] = { units, qty, auctions } }, mode = ... } while running
local scanBtn

local function scanStatus(text, busy)
  if scanBtn then
    scanBtn:SetText(text)
    scanBtn:SetEnabled(not busy)
  end
end

function ns.scanRunning() return scan ~= nil end
-- for other addons (NodoLink waits with its reload until a scan is done)
function NodoArmory_ScanRunning() return scan ~= nil end

local function addAuction(itemID, name, count, buyout)
  if not itemID or not buyout or buyout <= 0 or not count or count <= 0 then return end
  if secret(itemID) or secret(buyout) or secret(count) then return end
  local e = scan.items[itemID]
  if not e then e = { name = name, units = {}, qty = 0, auctions = 0 }; scan.items[itemID] = e end
  local unit = math.floor(buyout / count)
  for _ = 1, math.min(count, 50) do table.insert(e.units, unit) end  -- weight by quantity
  e.qty, e.auctions = e.qty + count, e.auctions + 1
  if not e.name and name and not secret(name) then e.name = name end
end

local function finishScan()
  local d = db()
  local key = ns.marketKey()
  local market = d.market[key] or { items = {} }
  d.market[key] = market
  local day, n, entries, total = today(), 0, 0, 0
  for id, e in pairs(scan.items) do
    entries = entries + (e.auctions or 0)   -- browse: item variants; replicate: single auctions
    total = total + (e.qty or 0)            -- pieces on sale
    table.sort(e.units)
    local cnt = #e.units
    local min = e.units[1]
    local median, p25
    if not e.minOnly then  -- a browse scan only knows the cheapest price per item
      median = e.units[math.ceil(cnt / 2)]
      p25 = e.units[math.max(1, math.ceil(cnt / 4))]
    end
    local item = market.items[id] or { history = {} }
    market.items[id] = item
    item.name = e.name or item.name
    item.min, item.p25, item.median, item.qty, item.auctions = min, p25, median, e.qty, e.auctions
    item.sfx = e.sfx
    item.seen = day
    -- one history entry per day, the latest scan of the day wins
    item.history = item.history or {}
    local h = item.history
    if h[#h] and h[#h].d == day then table.remove(h) end
    table.insert(h, { d = day, min = min, med = median, qty = e.qty })
    while #h > HISTORY_DAYS do table.remove(h, 1) end
    n = n + 1
  end
  -- items no longer listed keep their history; mark them as not seen in this scan
  for id, item in pairs(market.items) do
    if not scan.items[id] then item.qty, item.auctions = 0, 0 end
  end
  market.lastScan, market.lastScanDate = time(), date("%Y-%m-%d %H:%M:%S")
  market.lastScanMode = scan.mode
  market.lastScanItems = n
  market.lastScanEntries, market.lastScanPieces = entries, total
  local what = scan.mode == "browse" and "listings" or "auctions"
  say(("auction house scan done: %d items, %d %s, %d pieces on sale"):format(n, entries, what, total))
  scan = nil
  scanStatus(("Done: %d items"):format(n), false)
  C_Timer.After(15, function() if not scan then scanStatus(BUTTON_TEXT, false) end end)
  if ns.onMarketChanged then ns.onMarketChanged() end
end

-- process results in chunks so the game doesn't freeze
local function processChunks(total, getOne)
  local i = 0
  local function step()
    if not scan then return end
    local stop = math.min(total, i + 500)
    for k = i + 1, stop do
      local ok, itemID, name, count, buyout = pcall(getOne, k)
      if ok then addAuction(itemID, name, count, buyout) end
    end
    i = stop
    local pct = total > 0 and math.floor(i * 100 / total) or 100
    scanStatus(("Evaluating %d%%"):format(pct), true)
    if i < total then C_Timer.After(0, step) else finishScan() end
  end
  step()
end

---------------------------------------------------------------------------
-- Browse scan
---------------------------------------------------------------------------
local function browseQuery()
  local sorts = {}
  if Enum and Enum.AuctionHouseSortOrder then
    sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } }
  end
  local filters = {}
  if AUCTION_HOUSE_DEFAULT_FILTERS then
    for k, v in pairs(AUCTION_HOUSE_DEFAULT_FILTERS) do if v then filters[#filters + 1] = k end end
  end
  return { searchString = "", sorts = sorts, filters = filters, itemClassFilters = {} }
end

local function browseCount()
  local ok, r = pcall(C_AuctionHouse.GetBrowseResults)
  return ok and r and #r or 0
end

local function browseFinish()
  local d = db()
  local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
  results = ok and results or {}
  for _, r in ipairs(results) do
    local id = r.itemKey and r.itemKey.itemID
    local price, qty = r.minPrice, r.totalQuantity
    if id and price and price > 0 and not secret(id) and not secret(price) then
      local e = scan.items[id]
      if not e then e = { units = {}, qty = 0, auctions = 0, minOnly = true }; scan.items[id] = e end
      table.insert(e.units, price)         -- one entry per item variant (item level, suffix)
      -- random suffix ("… of the Owl"): its own cheapest price, and NodoArmory learns the variant
      local suffix = r.itemKey.itemSuffix
      if type(suffix) == "number" and suffix ~= 0 and not secret(suffix) then
        e.sfx = e.sfx or {}
        if not e.sfx[suffix] or price < e.sfx[suffix] then e.sfx[suffix] = price end
        if ns.learnLink then pcall(ns.learnLink, ("item:%d:0:0:0:0:0:%d"):format(id, suffix)) end
      end
      e.qty = e.qty + ((qty and not secret(qty)) and qty or 0)
      e.auctions = e.auctions + 1
      if not e.name then e.name = C_Item.GetItemNameByID(id) end
    end
  end
  d.scanInfo.received = #results
  -- sanity check against the last complete scan: far fewer entries means pages were lost
  local last = d.lastBrowseReceived
  if last and #results < last * 0.85 then
    say(("warning: only %d entries this time (last scan %d) – the scan may be incomplete, scan again")
      :format(#results, last))
    d.scanInfo.incomplete = true
  end
  if not d.scanInfo.incomplete then d.lastBrowseReceived = #results end
  scan.processing = true
  finishScan()
end

-- exactly one page request at a time: a page answers with UPDATED and/or ADDED, and asking
-- again before the answer is in can make the server skip a page
local function browseMore()
  if not scan or scan.mode ~= "browse" or scan.processing or scan.pending then return end
  if C_AuctionHouse.HasFullBrowseResults() then browseFinish(); return end
  if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
    C_Timer.After(0.25, browseMore)   -- the server allows only a few requests at a time
    return
  end
  scan.pending, scan.requestedAt, scan.pages = true, GetTime(), (scan.pages or 1) + 1
  C_AuctionHouse.RequestMoreBrowseResults()
  -- no answer within 10 s: allow the next request again
  local asked = scan.requestedAt
  C_Timer.After(10, function()
    if scan and scan.pending and scan.requestedAt == asked then scan.pending = false; browseMore() end
  end)
end

local function onBrowseResults()
  if not scan or scan.mode ~= "browse" or scan.processing then return end
  local n = browseCount()
  if n == scan.lastCount and scan.pending then return end   -- duplicate event for the same page
  scan.lastCount, scan.pending = n, false
  local info = db().scanInfo
  info.received, info.via, info.pages = n, "browse", scan.pages or 1
  scanStatus(("Reading AH … %d items"):format(n), true)
  C_Timer.After(0.05, browseMore)
end

---------------------------------------------------------------------------
-- Full download (replicate) and classic getAll
---------------------------------------------------------------------------
local function onReplicateReady()
  if not scan or scan.mode ~= "replicate" or scan.processing then return end
  scan.processing = true
  local total = C_AuctionHouse.GetNumReplicateItems()
  local info = db().scanInfo
  info.mode, info.received = "replicate", total
  say(("received %d auctions, evaluating …"):format(total))
  processChunks(total, function(k)
    local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID =
      C_AuctionHouse.GetReplicateItemInfo(k - 1)
    if ns.learnLink and C_AuctionHouse.GetReplicateItemLink then
      pcall(ns.learnLink, C_AuctionHouse.GetReplicateItemLink(k - 1))
    end
    return itemID, name, count, buyout
  end)
end

local function onGetAllReady()
  if not scan or scan.mode ~= "getall" or scan.processing then return end
  scan.processing = true
  local total = GetNumAuctionItems("list")
  local info = db().scanInfo
  info.mode, info.received = "getall", total
  say(("received %d auctions, evaluating …"):format(total))
  processChunks(total, function(k)
    local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = GetAuctionItemInfo("list", k)
    if ns.learnLink and GetAuctionItemLink then pcall(ns.learnLink, GetAuctionItemLink("list", k)) end
    return itemID, name, count, buyout
  end)
end

local function ahOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
end

function ns.startScan(full)
  if scan then say("scan already running"); return end
  if not ahOpen() then say("open the auction house first"); return end
  local d = db()
  d.scanInfo = { started = date("%Y-%m-%d %H:%M:%S") }
  local startedAt = GetTime()
  -- besides waiting for REPLICATE_ITEM_LIST_UPDATE, look at the replicate list directly: when the
  -- event does not arrive, the data may still be there. Process once the count is stable for 3 s.
  local lastN, stable = -1, 0
  local function tick()
    if not scan or scan.processing then return end
    local secs = math.floor(GetTime() - startedAt)
    d.scanInfo.waited = secs
    if scan.mode == "browse" then
      if browseCount() == 0 then scanStatus(("Waiting for AH … %ds"):format(secs), true) end
      C_Timer.After(1, tick)
      return
    end
    scanStatus(("Waiting for AH … %ds"):format(secs), true)
    if scan.mode == "replicate" and C_AuctionHouse.GetNumReplicateItems then
      local ok, n = pcall(C_AuctionHouse.GetNumReplicateItems)
      n = ok and n or 0
      d.scanInfo.polled = n
      if n > 0 and n == lastN then stable = stable + 1 else stable = 0 end
      lastN = n
      if stable >= 3 then
        d.scanInfo.via = "poll"
        onReplicateReady()
        return
      end
    end
    C_Timer.After(1, tick)
  end
  if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery and not full then
    scan = { items = {}, mode = "browse" }
    d.scanInfo.mode = "browse"
    C_AuctionHouse.SendBrowseQuery(browseQuery())
    say("reading the auction house page by page – leave the auction house window alone until it is done …")
  elseif C_AuctionHouse and C_AuctionHouse.ReplicateItems then
    scan = { items = {}, mode = "replicate" }
    C_AuctionHouse.ReplicateItems()
    say("scanning the auction house …")
  elseif QueryAuctionItems and CanSendAuctionQuery then
    local _, canAll = CanSendAuctionQuery()
    if not canAll then
      say("a full scan is only possible about every 15 minutes – try again later")
      scanStatus("Try again later", false)
      return
    end
    scan = { items = {}, mode = "getall" }
    QueryAuctionItems("", nil, nil, 0, nil, nil, true)
    say("scanning the auction house …")
  else
    say("no auction house scan available in this client")
    return
  end
  C_Timer.After(0, tick)
  C_Timer.After(90, function()
    if scan and not scan.processing and (scan.mode ~= "browse" or browseCount() == 0) then
      say("no answer from the auction house yet – keep the window open, or try again in 15 minutes")
    end
  end)
end

-- the auction house was closed mid-scan: drop the half-read scan
local function abortScan()
  if scan and not scan.processing then
    scan = nil
    say("auction house closed – scan stopped")
    scanStatus(BUTTON_TEXT, false)
  end
end

---------------------------------------------------------------------------
-- Scan button below the auction house window
---------------------------------------------------------------------------
local function showScanButton()
  local parent
  for _, f in ipairs({ AuctionHouseFrame, AuctionFrame }) do
    if f and f:IsShown() then parent = f; break end
  end
  if not parent or NodoArmoryDB.scanButton == false then return end
  if not scanBtn then
    scanBtn = CreateFrame("Button", "NodoArmoryScanButton", parent, "UIPanelButtonTemplate")
    scanBtn:SetSize(170, 22)
    scanBtn:SetScript("OnClick", function() ns.startScan() end)
    scanBtn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("NodoArmory")
      GameTooltip:AddLine("Reads every listing: lowest price and quantity per item, for the prices in NodoArmory.", 1, 1, 1, true)
      local m = NodoArmoryDB.market and NodoArmoryDB.market[ns.marketKey()]
      if m and m.lastScanDate then
        GameTooltip:AddLine(("Last scan: %s (%d items)"):format(m.lastScanDate, m.lastScanItems or 0), 0.7, 0.7, 0.7)
      end
      GameTooltip:Show()
    end)
    scanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  if not scan then scanStatus(BUTTON_TEXT, false) end
  scanBtn:SetParent(parent)
  -- below the window, right side, above its artwork
  scanBtn:SetFrameStrata(parent:GetFrameStrata())
  scanBtn:SetFrameLevel(parent:GetFrameLevel() + 100)
  scanBtn:ClearAllPoints()
  scanBtn:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", -4, -2)
  scanBtn:Show()
end

function ns.toggleScanButton()
  NodoArmoryDB.scanButton = NodoArmoryDB.scanButton == false
  if scanBtn then scanBtn:SetShown(NodoArmoryDB.scanButton) end
  if NodoArmoryDB.scanButton then showScanButton() end
  say("scan button at the auction house " .. (NodoArmoryDB.scanButton and "on" or "off"))
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
  "AUCTION_ITEM_LIST_UPDATE", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- scans made with NodoLink before the scan moved here (0.12.0): take them over once
    local d = db()
    if not next(d.market) and type(NodoLinkDB) == "table" and type(NodoLinkDB.market) == "table" then
      d.market = NodoLinkDB.market
      d.lastBrowseReceived = d.lastBrowseReceived or NodoLinkDB.lastBrowseReceived
    end
  elseif event == "AUCTION_HOUSE_SHOW" then
    showScanButton()
    C_Timer.After(0.2, showScanButton)
  elseif event == "AUCTION_HOUSE_CLOSED" then
    abortScan()
  elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
    local info = NodoArmoryDB.scanInfo
    if scan and info then info.via = info.via or "event" end
    onReplicateReady()
  elseif event == "AUCTION_ITEM_LIST_UPDATE" then
    onGetAllReady()
  else
    onBrowseResults()
  end
end)
