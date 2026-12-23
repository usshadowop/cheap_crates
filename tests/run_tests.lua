local HARNESS, ADDON = ...
local W = assert(loadfile(HARNESS .. "/wow_stub.lua"))()

-- load the addon the way the game does: the files in .toc order, each chunk gets (addonName, namespace)
local ns = {}
local files = {}
for line in io.lines(ADDON .. "/CheapCrates.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:match("^#") then files[#files + 1] = line end
end
for line in io.lines(ADDON .. "/CheapCrates.toc") do
	local k, v = line:gsub("\r", ""):match("^## (%w+): (.+)$")
	if k then W.meta[k] = v end -- what C_AddOns.GetAddOnMetadata returns
end
for _, f in ipairs(files) do assert(loadfile(ADDON .. "/" .. f))("CheapCrates", ns) end

local failures = 0
local function check(cond, msg)
	if cond then print("  ok   " .. msg) else failures = failures + 1; print("  FAIL " .. msg) end
end
local function lastChat(pat)
	for i = #W.chat, 1, -1 do if W.chat[i]:find(pat) then return W.chat[i] end end
end
local function countCalls(name)
	local n = 0
	for _, c in ipairs(W.calls) do if c == name then n = n + 1 end end
	return n
end
local function click(btn) btn:GetScript("OnClick")(btn, "LeftButton") end
local function press(btn) W.press(function() click(btn) end) end
local function findCombo(list, crateID, fillID)
	for _, r in ipairs(list) do if r.crate.id == crateID and r.fill.item == fillID then return r end end
end

-- every crate and fill item exists in the fake client
for _, c in ipairs(ns.CRATES) do W.items[c.id] = { name = c.name, ilvl = 10 } end
for id, name in pairs(ns.ITEM_NAMES) do
	if not ns.CRATE_BY_ID[id] then W.items[id] = { name = name, commodity = true, ilvl = 5 } end
end
W.items[2589].stack = 20      -- Linen Cloth stacks to 20: the 40-Linen bundle is two stacks, and the crate takes it
W.items[765].infoLevel = 1    -- Silverleaf: the client's item level differs from the key the server files it under

-- crate IDs used below
local HERBS, FABRICS, TEXTILES, JHERBS, EHERBS = 248682, 248702, 248684, 248686, 248690
local SILVERLEAF, BRIAR, PEACE, MAGE = 765, 2450, 2447, 785
local HIDE, BOLT, LINEN, LLEATHER, BRUISE, FADE = 4231, 2996, 2589, 2318, 2453, 3818

local function Listings()
	W.ah.listings = {}
	ns.S.boughtAuctions = {} -- the fixture reuses auction IDs; on a real server every listing has a new one
	W.ah.setItems(HERBS, { { auctionID = 1001, buyout = 4000, quantity = 1 }, { auctionID = 1002, buyout = 6000, quantity = 1 } })
	W.ah.setCommodity(SILVERLEAF, { { unitPrice = 20, quantity = 15 }, { unitPrice = 30, quantity = 100 } })
	W.ah.setCommodity(BRIAR, { { unitPrice = 40, quantity = 10 } })
	W.ah.setCommodity(PEACE, { { unitPrice = 50, quantity = 200 } })
	W.ah.setCommodity(MAGE, { { unitPrice = 100, quantity = 50 } })
	W.ah.setItems(FABRICS, { { auctionID = 2001, buyout = 5000, quantity = 1 }, { auctionID = 2002, buyout = 5500, quantity = 1 }, { auctionID = 2003, buyout = 9000, quantity = 1 } })
	W.ah.setCommodity(HIDE, { { unitPrice = 1000, quantity = 3 }, { unitPrice = 2000, quantity = 10 } })
	W.ah.setCommodity(BOLT, { { unitPrice = 200, quantity = 100 } })
	W.ah.setItems(TEXTILES, { { auctionID = 3001, buyout = 1000, quantity = 1 } })
	W.ah.setCommodity(LINEN, { { unitPrice = 70, quantity = 500 } })
	W.ah.setCommodity(LLEATHER, { { unitPrice = 100, quantity = 40 } })
	W.ah.setCommodity(BRUISE, { { unitPrice = 30, quantity = 100 } })     -- Journeyman Herbs: no crate listed
	W.ah.setItems(EHERBS, { { auctionID = 4001, buyout = 100, quantity = 1 } }) -- level 20 crate
	W.ah.setCommodity(FADE, { { unitPrice = 1, quantity = 100 } })
end
W.level = 15

-- runs a scan to the end; returns the game time it took
local function Rescan(mode)
	W.shift = (mode == "full")
	click(CheapCratesScanButton)
	W.shift = false
	local t0 = W.now
	for _ = 1, 2400 do
		W.tick(0.05)
		if not ns.S.scan then break end
	end
	return W.now - t0
end
local function DetailCalls()
	return countCalls("SendSearchQuery") + countCalls("RefreshCommoditySearchResults") + countCalls("RefreshItemSearchResults")
end
local function RunUntil(cond, seconds)
	for _ = 1, math.floor((seconds or 10) / 0.05) do
		if cond() then return true end
		W.tick(0.05)
	end
	return cond()
end

print("== load")
CheapCratesDB = { autoShow = true, useBags = true, tolerance = 5 } -- saved by 0.2.0, which opened with the auction house
W.fire("ADDON_LOADED", "CheapCrates")
W.fire("PLAYER_LOGIN")
check(CheapCratesDB and CheapCratesDB.useBags == true and CheapCratesDB.wheel == true, "saved variables initialised with defaults")
check(CheapCratesDB.autoShow == false and CheapCratesDB.settingsVersion == 4 and CheapCratesDB.stackCheck == nil, "older settings migrated: no longer opens with the auction house")
check(CheapCratesDB.tolerance == nil, "the old 5% tolerance setting is dropped: any price above the estimate asks now")
check(#ns.CRATES == 30, "30 crates in the database")
local fills = 0
for _, c in ipairs(ns.CRATES) do fills = fills + #c.fills end
check(fills == 96 and #ns.ALL_ITEMS == 126, "96 fill bundles, 126 distinct items to price")
ns.Show()
check(CheapCratesFrame:IsShown(), "window opens before any scan without errors")

print("== scan needs the auction house")
W.chat = {}
W.slash("scan")
check(lastChat("Open the auction house first") ~= nil and ns.S.scan == nil, "scan refused while the auction house is closed")

print("== scan")
Listings()
ns.Hide()
W.fire("AUCTION_HOUSE_SHOW")
check(not CheapCratesFrame:IsShown(), "opening the auction house does not open the window")
click(CheapCratesMinimapButton)
check(CheapCratesFrame:IsShown(), "the minimap button opens it")
W.calls = {}
local took = Rescan()
check(ns.S.scan == nil and CheapCratesDB.lastScan ~= nil, "scan finished")
check(countCalls("SearchForItemKeys") == 16, "8 samples (one every 5 s for 35 s), two key-pass requests each (" .. countCalls("SearchForItemKeys") .. ")")
check(DetailCalls() == 0, "no listing was read: the average only needs each item's lowest price")
check(took >= 35 and took < 40, ("the scan takes about 35 s (%.1f s of game time)"):format(took))
check(not W.throttleViolations, "never sent while the throttle was closed")
check(#W.violations == 0, "no restricted calls during the scan")
local b = CheapCratesDB.book
check(b[HERBS] and b[HERBS].est and b[HERBS].rows[1].unit == 4000 and b[HERBS].listed == 2, "crate priced at its average lowest price (4000), 2 listed")
check(b[SILVERLEAF] and b[SILVERLEAF].est and #b[SILVERLEAF].rows == 1 and b[SILVERLEAF].rows[1].unit == 20 and b[SILVERLEAF].listed == 115,
	"Silverleaf: average lowest price 20c, 115 listed (server key adopted from the key pass)")
check(ns.R[SILVERLEAF].key.itemLevel == 5, "Silverleaf searched under the server's key, not the client's item level")
check(b[2449] and b[2449].listed == 0, "unlisted fill item recorded as none listed")
check(b[JHERBS] and b[JHERBS].listed == 0, "crate nobody lists is recorded as none listed")
check(lastChat("Scan done") ~= nil and lastChat("8 samples") ~= nil, "scan summary printed, with the number of samples")
check(findCombo(ns.Combos(), HERBS, SILVERLEAF).est, "a bundle of 20 is an estimate, shown with ~")

print("== the scan averages its samples and ignores outliers")
Listings()
local silverRows = { { unitPrice = 20, quantity = 15 }, { unitPrice = 30, quantity = 100 } }
click(CheapCratesScanButton)
check(ns.ScanProgress():find("sample 1 of 8") ~= nil and ns.ScanProgress():find("35s left") ~= nil, "progress: sample 1 of 8, 35 s left")
W.run(7)  -- the samples at 0 s and 5 s are in
check(ns.S.scan.pass == 2 and b[SILVERLEAF].rows[1].unit == 20, "prices appear after the first samples, and Stop would keep them")
-- Earthroot is not listed at the first samples, then appears
W.ah.setCommodity(2449, { { unitPrice = 60, quantity = 30 } })
-- for the 10 s sample only: a stray 1c Silverleaf listing, and Briarthorn at 100x its price
W.ah.setCommodity(SILVERLEAF, { { unitPrice = 1, quantity = 3 }, { unitPrice = 20, quantity = 15 }, { unitPrice = 30, quantity = 100 } })
W.ah.setCommodity(BRIAR, { { unitPrice = 4000, quantity = 10 } })
W.run(5)  -- the 10 s sample is in
W.ah.setCommodity(SILVERLEAF, silverRows)
W.ah.setCommodity(BRIAR, { { unitPrice = 40, quantity = 10 } })
W.run(5.5) -- 17.5 s: the 15 s sample is in
-- a real move (not an outlier): Peacebloom goes from 50c to 100c for the rest of the scan
W.ah.setCommodity(PEACE, { { unitPrice = 100, quantity = 200 } })
check(RunUntil(function() return ns.S.scan == nil end, 60), "scan finished")
check(b[SILVERLEAF].rows[1].unit == 20, "a stray 1c Silverleaf listing in one sample is ignored: 20c (a plain average would be 18c)")
check(b[BRIAR].rows[1].unit == 40, "...and so is a one-sample 100x Briarthorn price: 40c (a plain average would be 540c)")
check(b[2449].listed == 30 and b[2449].rows[1].unit == 60, "an item that was not listed at the first samples but appears later is priced from the samples it was in")
check(b[PEACE].rows[1].unit == 75, "a price that really moved is not an outlier: Peacebloom averages 75c (4 samples at 50c, 4 at 100c)")
check(ns.RobustAverage({ 20, 20, 20, 1 }) == 20 and ns.RobustAverage({ 10, 30 }) == 20 and ns.RobustAverage({ 50 }) == 50 and ns.RobustAverage({}) == nil,
	"RobustAverage: drops a far-off value, plain average of fewer than 3, nothing for nothing")
check(ns.RobustAverage({ 100, 102, 98, 101, 99, 5000 }) < 102 and ns.RobustAverage({ 100, 102, 98, 101, 99, 5000 }) > 98, "RobustAverage: a 5000 among 100s is dropped")
-- stopping keeps what the samples so far learned
Listings()
click(CheapCratesScanButton)
W.run(7)
click(CheapCratesScanButton)
check(ns.S.scan == nil and b[SILVERLEAF].rows[1].unit == 20, "Stop: the scan ends and keeps the prices from the samples taken")
Listings()

print("== full scan (shift-click Scan)")
W.calls = {}
took = Rescan("full")
check(DetailCalls() >= 30 + 10, "reads every crate and every listed material (" .. DetailCalls() .. " reads)")
check(not b[HERBS].est and #b[HERBS].rows == 2 and b[HERBS].rows[1].auctionID == 1001, "crate auctions read with auction IDs")
check(not b[LINEN].est, "the 40-Linen bundle is read in full like any other")
check(took > 15, ("full scan takes longer (%.1f s)"):format(took))

print("== prices per Favor")
CheapCratesDB.useBags = false
local list = ns.Combos()
local herbsBriar = findCombo(list, HERBS, BRIAR)
check(herbsBriar.total == 4400 and herbsBriar.per == 880, "Apprentice Herbs + 10 Briarthorn = 4400 (880 per Favor)")
local herbsSilver = findCombo(list, HERBS, SILVERLEAF)
check(herbsSilver.fillCost == 15 * 20 + 5 * 30, "20 Silverleaf walks up the price ladder (15 at 20c, 5 at 30c)")
local fabHide = findCombo(list, FABRICS, HIDE)
check(fabHide.total == 7000 and fabHide.per == 700 and fabHide.favor == 10, "Apprentice Fabrics + 2 Cured Light Hide = 7000 for 10 Favor")
local texLeather = findCombo(list, TEXTILES, LLEATHER)
check(texLeather.per == 600 and texLeather.cheapest, "Apprentice Textiles + 20 Light Leather is the cheapest per Favor")
local texLinen = findCombo(list, TEXTILES, LINEN)
check(texLinen.eligible and texLinen.fillCost == 40 * 70 and texLinen.per == 760 and not texLinen.cheapest,
	"40 Linen Cloth (stacks to 20) is priced and ranked like any bundle: 40 x 70c, 760 per Favor")
local eHerbs = findCombo(list, EHERBS, FADE)
check(eHerbs.levelBlocked and not eHerbs.eligible, "level 20 crate left out at level 15")
local jHerbs = findCombo(list, JHERBS, BRUISE)
check(jHerbs.total == nil and jHerbs.crateMissing == "none", "crate with nothing listed cannot be priced")
check(herbsBriar.bestOfCrate and not herbsSilver.bestOfCrate, "cheapest bundle of each crate marked")

print("== crates view")
CheapCratesDB.view = "crates"
ns.UpdateUI(true)
check(ns.rows[1].data and ns.rows[1].data.combo.fill.item == LLEATHER, "list sorted: cheapest per Favor first")
check(ns.rows[1].cols.per:GetText() == ns.Coins(600), "per-Favor column shows 6 silver")
CheapCratesBestCheck:SetChecked(true); click(CheapCratesBestCheck)
local shownCrates, dup = {}, false
for i = 1, 14 do
	local d = ns.rows[i].data
	if d and d.kind == "combo" then
		if shownCrates[d.combo.crate.id] then dup = true end
		shownCrates[d.combo.crate.id] = true
	end
end
check(CheapCratesDB.bestOnly and not dup, "best fill only: one row per crate")
CheapCratesBestCheck:SetChecked(false); click(CheapCratesBestCheck)
-- header click sorts by total
local totalHeader
for _, f in ipairs(W.frames) do if f.key == "total" and f._parent == CheapCratesFrame then totalHeader = f end end
click(totalHeader)
check(CheapCratesDB.sortKey == "total" and ns.rows[1].data.combo.total == 3000, "clicking the Total header sorts by total")
CheapCratesDB.sortKey = "per"

print("== the version: in the settings window only (S7)")
check(ns.Version() == W.meta.Version and W.meta.Version:match("^%d+%.%d+%.%d+$"), "ns.Version() reads the TOC version: " .. tostring(ns.Version()))
local titleText
for _, f in ipairs(W.regions or {}) do if f._text == "Cheap Crates" or (type(f._text) == "string" and f._text:find("^Cheap Crates v")) then titleText = f._text end end
check(titleText == "Cheap Crates", "the main window's title has no version: " .. tostring(titleText))

print("== tooltip: the Favor sits between Actual cost and Actual per Favor")
do
	W.bagCount = { [LLEATHER] = 6 }
	CheapCratesDB.useBags = true
	CheapCratesDB.view = "crates"; CheapCratesDB.bestOnly = false
	ns.UpdateUI(true)
	local rowUI
	for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "combo" and d.combo.crate.id == TEXTILES and d.combo.fill.item == LLEATHER then rowUI = ns.rows[i] end end
	rowUI:GetScript("OnEnter")(rowUI)
	local tip = W.tipText()
	local a1 = tip:find("Actual cost", 1, true)
	local f1 = tip:find("Favor for turning it in | 5", 1, true)
	local p1 = tip:find("Actual per Favor", 1, true)
	check(a1 and f1 and p1 and a1 < f1 and f1 < p1, "tooltip lists Actual cost, then the Favor the crate pays (5), then Actual per Favor")
	W.bagCount = {}
	CheapCratesDB.useBags = false
end

print("== a bundle of several stacks")
do
	local saved, fills = {}, 0
	for id, it in pairs(W.items) do saved[id] = it.stack; if not ns.CRATE_BY_ID[id] then it.stack = 1 end end
	for _, c in ipairs(ns.CRATES) do fills = fills + #c.fills end
	local all, bad = ns.Combos(), 0
	for _, r in ipairs(all) do if r.per and not r.levelBlocked and not r.eligible then bad = bad + 1 end end
	check(#all == fills and bad == 0, "every bundle of every crate is listed and usable even if every item stacked to 1 (" .. #all .. " bundles)")
	for id, v in pairs(saved) do W.items[id].stack = v end
end
check(CheapCratesStackCheck == nil and ns.StackBlocked == nil and ns.StackSize == nil, "there is no stack check any more (no tick box, no stack lookups)")
W.bagCount = { [LINEN] = 161 }
CheapCratesDB.useBags = true
list = ns.Combos()
local ownedLinen = findCombo(list, TEXTILES, LINEN)
check(ownedLinen.eligible and ownedLinen.fillCost == 0 and ownedLinen.bestOfCrate and not findCombo(list, TEXTILES, LLEATHER).bestOfCrate,
	"161 Linen owned: the 40-Linen bundle costs nothing, is eligible and is the crate's best fill")
check(ownedLinen.actual and ownedLinen.fillKept == 40 * 70 and ownedLinen.keptTotal >= ownedLinen.fillKept, "...and its Actual cost counts the 40 Linen at their auction house price")
check(ns.OwnedBundles(ownedLinen.crate) == 4, "...and the 161 Linen count as 4 bundles")
local plan = ns.PlanUnits({ { crate = ownedLinen.crate, fill = ownedLinen.fill } }, true)
check(plan.have[LINEN] == 161 and plan.ladders[LINEN].pos == 40, "a plan with the Linen bundle uses 40 of the 161 owned Linen")
local noLinenBuys = true
for _, buy in ipairs(plan.buys) do if buy.itemID == LINEN then noLinenBuys = false end end
check(noLinenBuys, "...and buys no Linen")
local goalPlan = ns.PlanFavor(5, true)
check(goalPlan.groups[1] and goalPlan.groups[1].crate.id == TEXTILES and goalPlan.groups[1].fill.item == LLEATHER and goalPlan.cost == 3000 and goalPlan.kept == 0,
	"the planner counts owned Linen at what it sells for (2800): buying 20 Light Leather (2000) is cheaper, so it does that")
local linenRows = ns.db.book[LINEN].rows
ns.db.book[LINEN].rows = { { unit = 30, qty = 500 } }
goalPlan = ns.PlanFavor(5, true)
check(goalPlan.groups[1].fill.item == LINEN and goalPlan.cost == 1000 and goalPlan.kept == 1200, "Linen at 30c: your own (1200) wins, and only the 1s crate is bought")
ns.db.book[LINEN].rows = {}
goalPlan = ns.PlanFavor(5, true)
check(goalPlan.cost == 1000 and goalPlan.kept == 0, "no Linen listed: no price to count, so yours is used")
ns.db.book[LINEN].rows = linenRows
W.bagCount = {}
CheapCratesDB.useBags = false

print("== crafting: bolts from cloth, bars from ore")
do
	local INGOTS, BRONZE, COPPER_ORE, TIN_ORE = 248703, 2841, 2770, 2771
	local function row(crate, fill) return findCombo(ns.Combos(), crate, fill) end
	Listings(); Rescan("full")
	CheapCratesDB.useBags = false
	W.bagCount, W.bankCount = {}, {}
	W.professions = {}; ns.RefreshProfessions()
	local fb = row(FABRICS, BOLT)
	check(fb.via == nil and fb.craft == nil and fb.fillCost == 20 * 200, "no profession: 20 Bolt of Linen Cloth is priced as bought (4000)")
	check(ns.FillCell(fb):find("craft") == nil, "...and the Fill cell has no (craft)")

	W.professions = { "Tailoring" }; ns.RefreshProfessions()
	fb = row(FABRICS, BOLT)
	check(fb.via == "craft" and fb.fillCost == 40 * 70 and fb.buyCost == 4000 and fb.craft.crafts == 20,
		"Tailoring: 20 bolts crafted from 40 Linen (2800) beat buying them (4000)")
	check(fb.total == fb.crateCost + 2800 and fb.craftFill.recipe.prof == "Tailoring", "...so the row's Total uses the crafted price")
	check(ns.FillCell(fb):find("%(craft%)") and ns.FillCell(fb):find("|cffffa500", 1, true), "Fill cell: the price, then an orange (craft)")
	CheapCratesDB.useCrafting = false
	check(row(FABRICS, BOLT).via == nil, "Include crafting unticked: priced as bought again")
	CheapCratesDB.useCrafting = true
	CheapCratesDB.craftProf = { Tailoring = "off" }
	check(row(FABRICS, BOLT).via == nil, "/crates craft tailoring off: not used even though you have it")
	CheapCratesDB.craftProf = {}
	W.professions = {}; ns.RefreshProfessions()
	CheapCratesDB.craftProf = { Tailoring = "on" }
	check(row(FABRICS, BOLT).via == "craft", "/crates craft tailoring on: used even if the client does not report it")
	CheapCratesDB.craftProf = {}
	W.professions = { "Tailoring" }; ns.RefreshProfessions()

	-- what you own: 15 bolts and plenty of Linen means 5 crafts from 10 Linen and nothing to buy
	CheapCratesDB.useBags = true
	W.bagCount = { [BOLT] = 15, [LINEN] = 161 }
	fb = row(FABRICS, BOLT)
	check(fb.via == "craft" and fb.fillCost == 0 and fb.craft.crafts == 5 and fb.craft.takes[1].item == BOLT and fb.craft.takes[1].qty == 15
		and fb.craft.takes[2].item == LINEN and fb.craft.takes[2].qty == 10, "15 bolts + 161 Linen owned: craft the 5 missing bolts from 10 Linen")
	check(ns.FillCell(fb):find("bags", 1, true) and ns.FillCell(fb):find("%(craft%)"), "Fill cell: bags (craft)")
	check(fb.fillKept == 15 * 200 + 10 * 70, "...Actual still counts the 15 bolts and 10 Linen at their auction house prices (3700)")
	W.bagCount = { [BOLT] = 15 }; W.bankCount = { [LINEN] = 161 }
	check(ns.FillCell(row(FABRICS, BOLT)):find("bank", 1, true), "Linen in the bank: bank (craft)")
	W.bagCount, W.bankCount = {}, {}
	CheapCratesDB.useBags = false

	-- buying the finished item is cheaper: no craft, but the craft price is still known
	W.ah.setCommodity(LINEN, { { unitPrice = 150, quantity = 500 } }); Rescan("full")
	fb = row(FABRICS, BOLT)
	check(fb.via == nil and fb.fillCost == 4000 and fb.craft.cost == 6000, "Linen at 150c: crafting (6000) loses to buying the bolts (4000)")
	-- bolts not listed at all: crafting is the only way
	Listings(); W.ah.setCommodity(BOLT, {}); Rescan("full")
	fb = row(FABRICS, BOLT)
	check(fb.via == "craft" and fb.fillCost == 2800 and fb.fillMissing == nil, "no bolts listed: priced by crafting")
	Listings(); Rescan("full")

	-- a plan buys the materials and says what to craft
	local plan = ns.PlanUnits({ { crate = ns.CRATE_BY_ID[FABRICS], fill = row(FABRICS, BOLT).craftFill } }, false)
	local buys = {}
	for _, b in ipairs(plan.buys) do buys[b.itemID] = b.qty end
	check(buys[LINEN] == 40 and buys[FABRICS] == 1 and buys[BOLT] == nil, "a plan for the crafted bundle buys 40 Linen and the crate, not bolts")
	check(plan.crafts[1] and plan.crafts[1].item == BOLT and plan.crafts[1].crafts == 20 and plan.crafts[1].makes == 20 and plan.cost == 5000 + 2800,
		"...says to craft 20 bolts, for 7800 in all")
	check(plan.groups[1].fill.recipe ~= nil and plan.units[1].takes[1].item == LINEN, "...and the group is marked as crafted")

	-- two crates that use the same Linen count it once: 60 owned, Textiles takes 40, bolts need 40 more
	W.bagCount = { [LINEN] = 60 }
	local shared = ns.PlanUnits({ { crate = ns.CRATE_BY_ID[TEXTILES], fill = row(TEXTILES, LINEN).fill }, { crate = ns.CRATE_BY_ID[FABRICS], fill = row(FABRICS, BOLT).craftFill } }, true)
	local linenBuy = 0
	for _, b in ipairs(shared.buys) do if b.itemID == LINEN then linenBuy = b.qty end end
	check(linenBuy == 20, "60 Linen owned, 40 for Textiles and 40 for the bolts: buys 20, not 0")
	W.bagCount = {}

	-- the planner uses it where it is the cheapest way (no hides or Textiles crates listed)
	W.bagCount = { [FABRICS] = 1, [LINEN] = 161 }
	ns.db.book[HIDE].rows, ns.db.book[TEXTILES].rows = {}, {}
	local goal = ns.PlanFavor(10, true)
	check(goal.cost == 0 and goal.groups[1] and goal.groups[1].crate.id == FABRICS and goal.groups[1].fill.recipe and #goal.buys == 0,
		"Plan: an owned Fabrics crate is filled with bolts crafted from owned Linen, nothing bought")
	local greedy = ns.GreedyPlan(10, true)
	check(greedy.cost == 0 and greedy.groups[1] and greedy.groups[1].fill.recipe ~= nil, "the greedy planner can craft too")
	W.bagCount = {}

	-- the shopping list: the crate fails to buy, so the Linen is dropped with it
	CheapCratesDB.useBags = false
	Listings(); Rescan("full")
	ns.BuyCombo(row(FABRICS, BOLT))
	q = ns.S.queue
	check(q and q.steps[1].itemID == FABRICS and q.steps[2].itemID == LINEN and q.steps[2].qty == 40, "Buy on a crafted bundle lists the crate and 40 Linen")
	check(lastChat("Craft") and lastChat("20 x Bolt of Linen Cloth"), "...and prints what to craft")
	click(CheapCratesSkipButton)
	check(q.steps[2].status == "skipped" and q.steps[2].note == "no crate for it", "skipping the crate drops the Linen too")
	ns.CancelQueue()

	-- two crafted crates, only one is bought: the Linen is cut from 80 to 40
	Listings(); Rescan("full")
	local two = ns.PlanUnits({ { crate = ns.CRATE_BY_ID[FABRICS], fill = row(FABRICS, BOLT).craftFill, count = 2 } }, false)
	ns.StartQueue(two, "two crafted crates")
	q = ns.S.queue
	check(q.steps[1].itemID == FABRICS and q.steps[1].qty == 2 and q.steps[2].itemID == LINEN and q.steps[2].qty == 80, "2 crafted crates: buy 2 crates and 80 Linen")
	q.steps[1].got = 1
	click(CheapCratesSkipButton)
	check(q.steps[2].status ~= "skipped" and q.steps[2].qty == 40, "only 1 of the 2 crates bought: the Linen is cut to 40")
	ns.CancelQueue()

	-- not enough materials listed: the plan says so
	W.ah.setCommodity(LINEN, { { unitPrice = 70, quantity = 10 } }); Rescan("full")
	local fewMats = ns.PlanUnits({ { crate = ns.CRATE_BY_ID[FABRICS], fill = row(FABRICS, BOLT).craftFill } }, false)
	check(fewMats.short == true, "only 10 Linen listed for a 40 Linen craft: the plan is short")
	Listings(); Rescan("full")
	check(ns.PlanUnits({ { crate = ns.CRATE_BY_ID[FABRICS], fill = row(FABRICS, BOLT).craftFill } }, false).short == false, "...and not short when 500 are listed")

	-- the bags & bank tab counts what you could craft
	W.bagCount = { [BOLT] = 15, [LINEN] = 161, [FABRICS] = 1 }
	local rows = ns.BagFill()
	local fr
	for _, r in ipairs(rows) do if r.crate.id == FABRICS then fr = r end end
	local bp
	for _, p in ipairs(fr.parts) do if p.fill.item == BOLT then bp = p end end
	check(bp and bp.n == 4 and bp.craft and bp.nBags == 4 and fr.can == 1, "Bags & bank: 15 bolts + 161 Linen are 4 bundles of 20 bolts (3 need crafting), can fill the 1 crate")
	check(ns.OwnedBundles(fr.crate) == 4, "...and the (N) after the crate name says 4")
	W.professions = {}; ns.RefreshProfessions()
	check(ns.OwnedBundles(fr.crate) == 0, "without the profession the bolts alone are no bundle")
	W.bagCount = {}

	-- smelting: Bronze Bar makes 2 per craft
	W.professions = { "Mining" }; ns.RefreshProfessions()
	W.ah.setCommodity(COPPER_ORE, { { unitPrice = 30, quantity = 300 } })
	W.ah.setCommodity(TIN_ORE, { { unitPrice = 40, quantity = 300 } })
	W.ah.setCommodity(BRONZE, { { unitPrice = 500, quantity = 100 } })
	Rescan("full")
	local br = row(INGOTS, BRONZE)
	check(br.via == "craft" and br.craft.crafts == 5 and br.craft.takes[1].item == COPPER_ORE and br.craft.takes[1].qty == 5
		and br.craft.takes[2].item == TIN_ORE and br.craft.takes[2].qty == 5 and br.fillCost == 5 * 30 + 5 * 40,
		"Mining: 10 Bronze Bar = 5 crafts (2 per craft) from 5 Copper Ore + 5 Tin Ore (350 against 5000)")
	-- the same ore cannot fill two bundles of one crate: 20 Copper Ore + 20 Tin Ore = a Copper bundle and a Tin bundle, no Bronze
	W.bagCount = { [COPPER_ORE] = 20, [TIN_ORE] = 20 }
	check(ns.OwnedBundles(ns.CRATE_BY_ID[INGOTS]) == 2, "20 Copper Ore + 20 Tin Ore: 2 bundles of Apprentice Ingots (20 Copper Bar, 20 Tin Bar), the ore is not counted again for Bronze")
	W.professions = {}; ns.RefreshProfessions()
	Listings(); Rescan("full")
	W.bagCount, W.bankCount = {}, {}
end

print("== crafting in the window and the commands")
do
	local function rowFor(crate, fill)
		for i = 1, 14 do
			local d = ns.rows[i].data
			if d and d.kind == "combo" and d.combo.crate.id == crate and d.combo.fill.item == fill then return ns.rows[i] end
		end
	end
	Listings(); Rescan("full")
	W.professions = { "Tailoring" }; ns.RefreshProfessions()
	CheapCratesDB.useBags = false
	CheapCratesDB.view = "crates"; CheapCratesDB.bestOnly = false; CheapCratesDB.sortKey = "name"; CheapCratesDB.sortDesc = false
	ns.UpdateUI(true)
	check(CheapCratesCraftCheck:GetChecked() == true, "Include crafting tick box starts ticked")
	local fr = rowFor(FABRICS, BOLT)
	check(fr and fr.cols.fillc:GetText():find("%(craft%)") and fr.cols.fillc:GetText():find("|cffffa500", 1, true), "Crates tab: the Fill column of the bolt row ends in an orange (craft)")
	check(rowFor(FABRICS, HIDE).cols.fillc:GetText():find("craft") == nil, "...and the cured hide row (no recipe) does not")
	fr:GetScript("OnEnter")(fr)
	local tip = W.tipText()
	check(tip:find("Craft it (Tailoring)", 1, true) and tip:find("40 Linen Cloth", 1, true) and tip:find("Crafting costs", 1, true) and tip:find("Buying it finished costs", 1, true),
		"tooltip: how it is crafted, the materials, what crafting costs against buying")
	check(tip:find("20 Bolt of Linen Cloth | [^\n]*%(craft%)") ~= nil, "tooltip: the option list marks the crafted bundle (craft)")
	CheapCratesCraftCheck:SetChecked(false); click(CheapCratesCraftCheck)
	check(CheapCratesDB.useCrafting == false and rowFor(FABRICS, BOLT).cols.fillc:GetText():find("craft") == nil, "unticking Include crafting takes (craft) away")
	CheapCratesCraftCheck:SetChecked(true); click(CheapCratesCraftCheck)
	check(CheapCratesDB.useCrafting == true and rowFor(FABRICS, BOLT).cols.fillc:GetText():find("%(craft%)"), "ticking it brings it back")

	-- the shopping list tab
	ns.BuyCombo(findCombo(ns.Combos(), FABRICS, BOLT))
	CheapCratesDB.view = "shop"; ns.UpdateUI(true)
	local groupText, craftHeader, craftLine
	for i = 1, 14 do
		local d, c = ns.rows[i].data, ns.rows[i].cols
		if d and d.kind == "group" then groupText = c.name:GetText() end
		if d and d.kind == "text" then
			if d.text:find("Craft|r", 1, true) then craftHeader = d.text end
			if d.text:find("Bolt of Linen Cloth", 1, true) then craftLine = d.text end
		end
	end
	check(groupText and groupText:find("%(craft%)"), "Shopping list tab: the crate group is marked (craft)")
	check(craftHeader and craftLine and craftLine:find("20 x Bolt of Linen Cloth") and craftLine:find("40 Linen Cloth") and craftLine:find("Tailoring"), "...with a Craft section saying what to make from what")
	ns.CancelQueue()

	-- the Bags & bank tab
	W.bagCount = { [BOLT] = 15, [LINEN] = 161, [FABRICS] = 1 }
	CheapCratesDB.view = "bags"; ns.UpdateUI(true)
	local bagText
	for i = 1, 14 do
		local d = ns.rows[i].data
		if d and d.kind == "bag" and d.bag.crate.id == FABRICS then bagText = ns.rows[i].cols.fill:GetText() end
	end
	check(bagText and bagText:find("4x Bolt of Linen Cloth", 1, true) and bagText:find("%(craft%)"), "Bags & bank tab: the bolt bundles you would craft are marked (craft)")
	W.bagCount = {}
	CheapCratesDB.view = "crates"; ns.UpdateUI(true)

	-- /crates craft
	W.chat = {}
	W.slash("craft")
	check(lastChat("Tailoring: .*used") and lastChat("Mining: .*not used"), "/crates craft lists the professions it found and uses")
	W.slash("craft mining on")
	check(CheapCratesDB.craftProf.Mining == "on" and ns.KnowsProfession("Mining"), "/crates craft mining on forces it")
	W.slash("craft mining auto")
	check(CheapCratesDB.craftProf.Mining == nil and not ns.KnowsProfession("Mining"), "/crates craft mining auto asks the client again")
	W.slash("craft off")
	check(CheapCratesDB.useCrafting == false and findCombo(ns.Combos(), FABRICS, BOLT).via == nil, "/crates craft off")
	ns.UpdateUI(true)
	check(CheapCratesCraftCheck:GetChecked() == false, "...and the tick box follows")
	W.slash("craft on")
	check(CheapCratesDB.useCrafting == true, "/crates craft on")
	W.chat = {}
	W.slash("craft cooking on")
	check(lastChat("Usage") ~= nil and CheapCratesDB.craftProf.Cooking == nil, "an unknown profession shows the usage")
	W.professions = {}; ns.RefreshProfessions()
	CheapCratesDB.sortKey = "per"
end

print("== every recipe uses items the scan already prices")
do
	local priced = {}
	for _, id in ipairs(ns.ALL_ITEMS) do priced[id] = true end
	local bad = 0
	for id, r in pairs(ns.RECIPES) do
		if not priced[id] then bad = bad + 1 end
		for _, m in ipairs(r.mats) do if not priced[m.item] then bad = bad + 1 end end
	end
	check(bad == 0, "outputs and materials of every recipe are crate fills or fill materials the scan prices")
end

print("== bag inventory tick box")
W.bagCount[BRIAR] = 10
W.bagCount[TEXTILES] = 1
CheapCratesBagsCheck:SetChecked(true); click(CheapCratesBagsCheck)
check(CheapCratesDB.useBags == true, "tick box turns bag counting on")
list = ns.Combos()
check(findCombo(list, HERBS, BRIAR).total == 4000, "10 Briarthorn in bags: Apprentice Herbs only costs the crate (4000)")
check(findCombo(list, TEXTILES, LLEATHER).total == 2000, "crate in bags: Textiles only costs the leather")
W.bagCount[BRIAR] = 6
check(findCombo(ns.Combos(), HERBS, BRIAR).total == 4000 + 4 * 40, "6 of 10 Briarthorn in bags: buy the missing 4")
CheapCratesBagsCheck:SetChecked(false); click(CheapCratesBagsCheck)
check(findCombo(ns.Combos(), HERBS, BRIAR).total == 4400, "tick box off: full price again")
W.bagCount = {}

print("== buy one crate + bundle from its row")
CheapCratesDB.view = "crates"
ns.UpdateUI(true)
local fabRow
for i = 1, 14 do
	local d = ns.rows[i].data
	if d and d.kind == "combo" and d.combo.crate.id == FABRICS and d.combo.fill.item == HIDE then fabRow = ns.rows[i] end
end
check(fabRow ~= nil, "Apprentice Fabrics + Cured Light Hide row visible")
W.chat = {}
click(fabRow.buy)
local q = ns.S.queue
check(q and #q.steps == 2 and q.steps[1].itemID == FABRICS and q.steps[1].budget == 5000 and q.steps[2].itemID == HIDE and q.steps[2].qty == 2 and q.steps[2].budget == 2000,
	"shopping list: the crate (5000), then 2 hides (2000)")
check(CheapCratesDB.view == "shop", "switched to the shopping list")
check(W.overrides.MOUSEWHEELDOWN == "CheapCratesWheelButton", "scroll wheel bound to BUY while the list is active")
W.run(1)
check(q.steps[1].status == "ready", "crate price checked and ready")
check(CheapCratesBuyButton:IsEnabled(), "BUY button enabled")
W.calls = {}
press(CheapCratesBuyButton)
check(countCalls("PlaceBid") == 1, "one press, one PlaceBid")
W.run(1)
check(q.steps[1].status == "done" and q.steps[1].paid == 5000, "crate bought for 5000")
check(q.steps[2].status == "ready", "hides checked and ready")
-- a wheel tick buys the next item
W.press(function() click(CheapCratesWheelButton) end)
W.run(1)
check(q.steps[2].status == "done" and q.steps[2].paid == 2000, "wheel tick bought the 2 hides for 2000 (quote auto-confirmed)")
check(q.finished and q.spent == 7000, "list finished, spent 7000")
check(W.overrides.MOUSEWHEELDOWN == nil, "wheel released when the list is done")
check(#W.violations == 0, "every purchase ran inside a hardware event")

print("== a key press with nothing to buy does nothing")
W.calls = {}
W.press(function() CheapCrates_BuyPressed() end)
check(countCalls("PlaceBid") == 0 and countCalls("StartCommoditiesPurchase") == 0, "no purchase")

print("== price rises between the check and the press")
Listings(); Rescan("full")
CheapCratesDB.useBags = false
local herbsSilverCombo = findCombo(ns.Combos(), HERBS, SILVERLEAF)
ns.BuyCombo(herbsSilverCombo)
q = ns.S.queue
W.run(1)
press(CheapCratesBuyButton) -- crate
W.run(1)
check(q.steps[1].status == "done" and q.steps[2].status == "ready" and q.steps[2].budget == 450, "crate bought, 20 Silverleaf ready at 450")
W.ah.setCommodity(SILVERLEAF, { { unitPrice = 40, quantity = 100 } }) -- someone bought the cheap ones
W.chat = {}; W.popups = {}
press(CheapCratesBuyButton)
W.run(1)
check(countCalls("CancelCommoditiesPurchase") >= 1 and q.steps[2].status == "price" and q.steps[2].got == 0, "quote of 800 is over the 450 estimate: cancelled, nothing bought")
check(lastChat("Not bought") ~= nil, "told why")
check(W.popup and W.popup.text:find("higher than the estimate") and W.popup.text:find("20 x Silverleaf")
	and W.popup.text:find(ns.CoinsFull(800), 1, true) and W.popup.text:find(ns.CoinsFull(450), 1, true), "a pop-up shows the new price against the estimate")
check(W.popup.text:find("%+78%%"), "...and how much more it is (+78%)")
W.calls = {}
W.press(function() click(CheapCratesWheelButton) end)
W.run(1)
check(countCalls("StartCommoditiesPurchase") == 0 and q.steps[2].status == "price", "a wheel tick does not approve a higher price")
check(lastChat("will not approve") ~= nil, "wheel tick explains it needs a click")
check(CheapCratesBuyButton:GetText():find("Review") ~= nil, "button reads Review <price>")
W.cancelPopup()
check(q.steps[2].status == "price" and q.steps[2].got == 0 and countCalls("StartCommoditiesPurchase") == 0, "Cancel: nothing bought, the step keeps waiting")
W.popups = {}
press(CheapCratesBuyButton)
check(W.popup ~= nil and #W.popups == 1 and countCalls("StartCommoditiesPurchase") == 0, "clicking BUY again asks again instead of buying")
W.acceptPopup()
W.run(1)
check(q.steps[2].status == "done" and q.steps[2].paid == 800 and q.finished, "Accept in the pop-up buys at the new price")
check(W.popup == nil and #W.violations == 0, "pop-up gone, and the purchase ran inside the Accept click")

print("== any increase asks, even a few copper; a lower price does not")
Listings(); Rescan("full")
CheapCratesDB.useBags = false
ns.S.queue = nil
ns.BuyCombo(findCombo(ns.Combos(), HERBS, SILVERLEAF))
q = ns.S.queue
W.run(1)
press(CheapCratesBuyButton)
W.run(1)
W.ah.setCommodity(SILVERLEAF, { { unitPrice = 20, quantity = 15 }, { unitPrice = 31, quantity = 100 } }) -- 455 instead of 450
W.popups = {}
press(CheapCratesBuyButton)
W.run(1)
check(q.steps[2].status == "price" and #W.popups == 1 and W.popup.text:find(ns.CoinsFull(455), 1, true) and W.popup.text:find("%+1%%"),
	"5 copper (1%) above the estimate still asks first")
W.acceptPopup(); W.run(1)
check(q.steps[2].paid == 455 and q.finished, "bought at 455 after approval")
Listings(); Rescan("full") -- fresh listings: the cheap crate is back
CheapCratesDB.useBags = false
ns.S.queue = nil
ns.BuyCombo(findCombo(ns.Combos(), HERBS, SILVERLEAF))
q = ns.S.queue
W.run(1)
press(CheapCratesBuyButton)
W.run(1)
W.ah.setCommodity(SILVERLEAF, { { unitPrice = 10, quantity = 100 } }) -- cheaper than planned
W.popups = {}
press(CheapCratesBuyButton)
W.run(1)
check(#W.popups == 0 and q.steps[2].paid == 200 and q.finished, "a lower price buys without asking (paid 200 against 450)")

-- already 2% above the estimate when the step is checked (before any press)
Listings(); Rescan("full")
ns.S.queue = nil
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
q = ns.S.queue
W.ah.setItems(FABRICS, { { auctionID = 2001, buyout = 5100, quantity = 1 } }) -- 5100 against 5000
W.run(1)
check(q.steps[1].status == "price" and q.steps[1].offer.cost == 5100, "a crate 2% above the estimate when checked waits for approval")
-- a stray Accept (no pop-up up for this step) buys nothing: put a ready step in front of it
W.ah.setItems(FABRICS, { { auctionID = 2001, buyout = 5000, quantity = 1 } })
W.run(2) -- past the 1.5 s a result counts as fresh, so the next check asks the auction house again
q.steps[1].status = "pending"
W.run(1)
check(q.steps[1].status == "ready", "the crate is back to its estimate: ready")
W.calls = {}; ns.S.popupStep = nil
W.press(function() StaticPopupDialogs.CHEAPCRATES_PRICE.OnAccept() end)
check(countCalls("PlaceBid") == 0, "an Accept with no pop-up for this step buys nothing, even with a ready step waiting")
-- Cancel on the list closes an open pop-up
W.ah.setItems(FABRICS, { { auctionID = 2001, buyout = 5100, quantity = 1 } })
W.run(2)
q.steps[1].status = "pending"
W.run(1)
W.popups = {}
press(CheapCratesBuyButton)
check(W.popup ~= nil, "pop-up open")
click(CheapCratesCancelButton)
check(W.popup == nil and ns.S.queue == nil, "cancelling the shopping list closes the pop-up")

print("== price already higher when the step is checked")
Listings(); Rescan("full")
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
q = ns.S.queue
W.ah.setItems(FABRICS, { { auctionID = 2005, buyout = 9000, quantity = 1 } })
W.run(1)
check(q.steps[1].status == "price" and q.steps[1].offer.cost == 9000, "crate now 9000 against 5000 planned: waits for approval")
check(not CheapCratesBuyButton:GetText():find("BUY") and CheapCratesBuyButton:GetText():find("Review") and CheapCratesBuyButton:IsEnabled(), "button reads Review <price>")
W.popups = {}
W.press(function() CheapCrates_BuyPressed() end)
check(W.popup and W.popup.text:find("higher than the estimate") and W.popup.text:find("Waylaid Crate") , "the BUY key asks too")
click(CheapCratesSkipButton)
check(q.steps[1].status == "skipped" and W.popup == nil, "Skip (and the pop-up closes)")
W.calls = {}
W.press(function() StaticPopupDialogs.CHEAPCRATES_PRICE.OnAccept() end)
check(countCalls("PlaceBid") == 0 and countCalls("StartCommoditiesPurchase") == 0, "a stale Accept does nothing")
check(q.steps[2].status == "skipped" and q.steps[2].note == "no crate for it" and q.finished, "skipping the crate also drops its hides")
check(lastChat("taken off the list") ~= nil, "told the fill materials were dropped")

print("== auction gone at the press: next lot instead")
Listings(); Rescan("full")
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
q = ns.S.queue
W.run(1)
check(q.steps[1].status == "ready" and q.steps[1].offer.lots[1].auctionID == 2001, "ready to buy auction 2001")
table.remove(W.ah.listings[FABRICS], 1) -- someone else bought 2001
W.chat = {}
press(CheapCratesBuyButton)
W.run(1.5)
check(lastChat("Auction house error") ~= nil, "server error reported")
check(q.steps[1].status == "price" and q.steps[1].offer.lots[1].auctionID == 2002 and q.steps[1].offer.cost == 5500, "re-checked: the next auction 2002 is 5500, over the 5000 estimate")
press(CheapCratesBuyButton)
check(W.popup and W.popup.text:find(ns.CoinsFull(5500), 1, true), "BUY asks about it")
W.acceptPopup()
W.run(1)
press(CheapCratesBuyButton)
W.run(1)
check(q.finished and q.steps[1].paid == 5500 and q.steps[2].status == "done", "bought the next auction and the hides")

print("== Favor goal planner")
Listings(); Rescan("full") -- the planner itself, on full listings
CheapCratesDB.useBags = false
local plan = ns.PlanFavor(25, false)
check(plan.favor == 25 and plan.cost == 18500 and not plan.short, "25 Favor: cheapest mix costs 18500")
local g1, g2 = plan.groups[1], plan.groups[2]
check(#plan.groups == 2 and g1.crate.id == TEXTILES and g1.count == 1 and g2.crate.id == FABRICS and g2.count == 2 and g2.fill.item == HIDE,
	"1x Textiles with Light Leather + 2x Fabrics with Cured Light Hide")
plan = ns.PlanFavor(7, false)
check(plan.cost == 7000 and plan.favor == 10 and #plan.units == 1 and plan.units[1].crate.id == FABRICS,
	"7 Favor: one 10-Favor crate (7000) beats two 5-Favor crates (7400)")
plan = ns.PlanFavor(5, false)
check(plan.cost == 3000 and plan.favor == 5, "5 Favor: the single cheapest crate")
plan = ns.PlanFavor(1000, false)
check(plan.short and plan.favor == 5 + 10 + 30 and plan.favor < 1000, "unreachable goal: plans the most Favor available (all listed crates)")
local greedy = ns.GreedyPlan(25, false)
check(greedy.favor >= 25 and greedy.cost >= 18500, "greedy fallback reaches the goal, never cheaper than the exact plan")
CheapCratesDB.useBags = true
W.bagCount[HIDE] = 4
W.bagCount[FABRICS] = 1
plan = ns.PlanFavor(25, true)
check(plan.cost < 18500, "with bag items the same goal costs less (" .. plan.cost .. ")")
local buysHide = false
for _, bu in ipairs(plan.buys) do if bu.itemID == HIDE then buysHide = true end end
check(not buysHide, "4 hides already in bags: none bought")
W.bagCount = {}
CheapCratesDB.useBags = false

print("== goal box -> shopping list -> buy everything with the scroll wheel")
CheapCratesGoalEdit:SetText("25")
click(CheapCratesPlanButton)
RunUntil(function() return ns.S.queue ~= nil and ns.S.queue.plan.target == 25 end, 5)
q = ns.S.queue
check(q and q.plan.target == 25 and #q.steps == 4, "Plan builds a 4-item shopping list")
check(q.steps[1].itemID == TEXTILES and q.steps[2].itemID == FABRICS and q.steps[2].qty == 2 and q.steps[2].budget == 10500
	and q.steps[3].itemID == LLEATHER and q.steps[4].itemID == HIDE and q.steps[4].qty == 4 and q.steps[4].budget == 5000,
	"crates first (Textiles, 2 Fabrics for 10500), then 20 Light Leather and 4 hides (5000)")
ns.UpdateUI(true)
local sawGroup, sawStep = false, false
for i = 1, 14 do
	local d = ns.rows[i].data
	if d and d.kind == "group" then sawGroup = true end
	if d and d.kind == "step" then sawStep = true end
end
check(sawGroup and sawStep, "shopping list shows the crates to fill and the items to buy")
W.calls = {}
for _ = 1, 30 do
	W.press(function() CheapCratesFrame:GetScript("OnMouseWheel")(CheapCratesFrame, -1) end)
	W.run(0.5)
	if q.finished then break end
end
check(q.finished and q.spent == 18500, "scrolling bought everything for exactly the planned 18500")
check(countCalls("PlaceBid") == 3 and countCalls("StartCommoditiesPurchase") == 2, "3 crate auctions + 2 commodity purchases, no extras")
check(#W.violations == 0, "all inside hardware events")
check(lastChat("Fill the crates") ~= nil, "reminds you to fill and hand in")

print("== a crate sells out mid-list: its fill materials shrink")
Listings(); Rescan("full")
ns.S.queue = nil -- the previous list (also 25 Favor) is finished
ns.PlanGoal(25)
RunUntil(function() return ns.S.queue ~= nil and ns.S.queue.plan.target == 25 end, 5)
q = ns.S.queue
W.run(2)
check(q.steps[1].status == "ready", "Textiles crate ready")
W.ah.setItems(FABRICS, { { auctionID = 2001, buyout = 5000, quantity = 1 } }) -- the other Fabrics crates are gone
press(CheapCratesBuyButton)
W.run(1.5)
check(q.steps[2].status == "price" and q.steps[2].offer.short and q.steps[2].offer.qty == 1, "only 1 of 2 Fabrics crates left: asks")
press(CheapCratesBuyButton) -- take the one that is there
check(W.popup and W.popup.text:find("not enough listed") and W.popup.text:find("only 1 are listed"), "the pop-up says only 1 is listed")
W.acceptPopup()
W.run(1.5)
check(q.steps[2].status == "done" and q.steps[2].got == 1, "took the 1 crate")
check(q.steps[4].qty == 2 and q.steps[4].budget == 2000 and q.steps[3].qty == 20, "hides cut from 4 to 2 (one crate's worth); leather unchanged")
for _ = 1, 4 do press(CheapCratesBuyButton); W.run(1) end
check(q.finished and q.steps[4].got == 2, "finished with 2 hides")

for _, variant in ipairs({ "with RECEIVED", "without RECEIVED" }) do
	print("== Forever: the results event comes before the rows (" .. variant .. ")")
	Listings(); Rescan("full")
	W.ah.emptyUpdated = true
	W.ah.noReceived = (variant == "without RECEIVED")
	ns.S.queue = nil
	ns.PlanGoal(25)
	RunUntil(function() return ns.S.queue ~= nil and ns.S.queue.plan.target == 25 end, 5)
	q = ns.S.queue
	W.chat = {}
	for _ = 1, 30 do
		W.press(function() CheapCratesFrame:GetScript("OnMouseWheel")(CheapCratesFrame, -1) end)
		W.run(0.5)
		if q.finished then break end
	end
	local failed = 0
	for _, st in ipairs(q.steps) do if st.status ~= "done" then failed = failed + 1 end end
	check(q.finished and failed == 0 and q.spent == 18500, "an empty first read is not taken as \"none listed\": everything bought")
	check(lastChat("none listed") == nil, "no \"none listed\" message")
	-- an item that really is not listed still fails, after asking twice
	W.ah.listings[HIDE] = {}
	W.run(2) -- the last read of hides is no longer fresh
	ns.S.queue = nil
	ns.StartQueue({ buys = { { itemID = HIDE, qty = 2, budget = 2000 } }, units = {}, groups = {}, have = {} }, "test")
	q = ns.S.queue
	RunUntil(function() return q.finished end, 15)
	check(q.steps[1].status == "failed" and q.steps[1].note == "none listed" and lastChat("asked twice") ~= nil, "a really empty item fails after a second check")
	W.ah.emptyUpdated, W.ah.noReceived = false, false
end

print("== the auction house closes mid-list")
Listings(); Rescan("full")
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
q = ns.S.queue
W.run(1)
W.fire("AUCTION_HOUSE_CLOSED")
check(q.steps[1].status == "pending" and W.overrides.MOUSEWHEELDOWN == nil, "step parked and wheel released")
W.calls = {}
W.press(function() CheapCrates_BuyPressed() end)
check(countCalls("PlaceBid") == 0, "no purchase with the auction house closed")
W.fire("AUCTION_HOUSE_SHOW")
W.run(1)
check(q.steps[1].status == "ready" and W.overrides.MOUSEWHEELDOWN == "CheapCratesWheelButton", "resumes when it opens again")
click(CheapCratesCancelButton)
check(ns.S.queue == nil and W.overrides.MOUSEWHEELDOWN == nil, "Cancel drops the list")

print("== presses respect the shared request gate")
Listings(); Rescan("full")
W.run(0.5) -- let the gate open after the scan's last read
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
q = ns.S.queue
W.run(0.3) -- the price check answered, but the gate (0.4 s) is still shut
check(q.steps[1].status == "ready" and not C_AuctionHouse.IsThrottledMessageSystemReady(), "step ready while the gate is still shut")
W.calls = {}; W.chat = {}
press(CheapCratesBuyButton)
check(countCalls("PlaceBid") == 0 and lastChat("press again") ~= nil, "press with the gate shut: nothing sent, asked to press again")
W.run(0.3)
press(CheapCratesBuyButton)
check(countCalls("PlaceBid") == 1, "next press goes through")
W.run(1)
check(q.steps[2].status == "ready", "hides ready")
press(CheapCratesBuyButton)
W.fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED") -- the server threw the purchase request away
check(q.steps[2].status == "ready" and ns.S.pendingCommodity == nil, "dropped purchase request: back to ready")
W.run(1) -- the stale quote for the dropped request is ignored
check(q.steps[2].got == 0 and countCalls("ConfirmCommoditiesPurchase") == 0, "nothing confirmed for the dropped request")
press(CheapCratesBuyButton)
W.run(1)
check(q.finished and q.steps[2].got == 2, "the next press buys the hides")

print("== after the scan every bundle price is an estimate: Buy and Plan read the exact prices they need")
Listings(); W.calls = {}; Rescan()
check(DetailCalls() == 0, "the scan read no listings (" .. DetailCalls() .. " reads)")
check(b[SILVERLEAF].est and b[HIDE].est, "Silverleaf and Cured Light Hide are estimates")
check(findCombo(ns.Combos(), HERBS, SILVERLEAF).est, "its row is marked ~")
ns.UpdateUI(true)
W.chat = {}
ns.S.queue = nil -- the previous list is finished
ns.BuyCombo(findCombo(ns.Combos(), HERBS, SILVERLEAF))
check(ns.S.queue == nil and ns.S.scan and ns.S.scan.mode == "plan", "Buy first reads the estimated item")
RunUntil(function() return ns.S.queue ~= nil end, 10)
q = ns.S.queue
check(q and q.steps[2].itemID == SILVERLEAF and q.steps[2].budget == 450, "then lists 20 Silverleaf at the exact 450, not the 400 estimate")
ns.CancelQueue()
W.chat = {}
ns.PlanGoal(40)
check(lastChat("Reading exact prices for the plan") ~= nil, "Plan reads exact prices for what it would buy")
RunUntil(function() return ns.S.queue ~= nil end, 30)
q = ns.S.queue
local stillEst = false
for _, st in ipairs(q.steps) do
	local bk = CheapCratesDB.book[st.itemID]
	if bk.est and st.qty > 1 then stillEst = true end
end
check(not stillEst, "every multi-unit item in the plan was read in full")
check(ns.PlanFavor(40, false).cost == q.plan.cost, "the list matches a plan made from the exact prices (" .. q.plan.cost .. ")")
ns.CancelQueue()

print("== Plan pressed while a scan runs waits for it")
Listings()
click(CheapCratesScanButton)
W.run(0.3)
W.chat = {}
ns.PlanGoal(25)
check(ns.S.queue == nil and lastChat("as soon as the scan finishes") ~= nil, "waits for the scan")
RunUntil(function() return ns.S.queue ~= nil end, 90)
check(ns.S.queue and ns.S.queue.plan.target == 25 and ns.S.queue.plan.cost == 18500, "then plans 25 Favor for 18500")
ns.CancelQueue()

print("== Bags & bank tab (bags only)")
Listings(); Rescan("full")
W.bagCount = { [HERBS] = 1, [SILVERLEAF] = 45, [BRIAR] = 10, [MAGE] = 4, [FABRICS] = 2, [LINEN] = 60, [EHERBS] = 1, [FADE] = 10 }
local rows, sum = ns.BagFill()
local function bagRow(id) for _, r in ipairs(rows) do if r.crate.id == id then return r end end end
local hr = bagRow(HERBS)
check(hr and hr.crates == 1 and hr.bundles == 3 and hr.can == 1 and hr.favor == 5 and hr.spareBundles == 2,
	"Apprentice Herbs: 1 crate, 3 bundles (2x Silverleaf, 1x Briarthorn) -> can fill 1, 2 bundles need a crate")
local mage
for _, part in ipairs(hr.parts) do if part.fill.item == MAGE then mage = part end end
check(mage and mage.have == 4 and mage.n == 0, "4/10 Mageroyal shown as not yet a bundle")
local fr = bagRow(FABRICS)
check(fr and fr.crates == 2 and fr.bundles == 0 and fr.can == 0 and fr.spareCrates == 2, "Apprentice Fabrics: 2 crates, no bundle")
local tr = bagRow(TEXTILES)
check(tr and tr.bundles == 1 and tr.parts[1].n == 1, "60 Linen Cloth is one bundle of 40 (two stacks of 20) with 20 spare")
local er = bagRow(EHERBS)
check(er and er.levelBlocked and er.can == 0, "level 20 crate: cannot fill it at level 15")
check(sum.can == 1 and sum.favor == 5 and sum.spareBundles == 3 and sum.spareCrates == 2, "total: 1 crate ready to fill (5 Favor)")
check(bagRow(JHERBS) == nil, "crates with nothing in bags are not listed")
CheapCratesDB.view = "crates"
ns.UpdateUI(true)
local bagsTab
for _, f in ipairs(W.frames) do if f._parent == CheapCratesFrame and f._kind == "Button" and type(f._text) == "string" and f._text:find("^Bags & bank") then bagsTab = f end end
check(bagsTab and bagsTab:GetText() == "Bags & bank (1)", "tab shows how many crates you can fill")
click(bagsTab)
check(CheapCratesDB.view == "bags", "tab opens the bags view")
check(ns.rows[1].data.kind == "text" and ns.rows[1].data.text:find("Can fill") and ns.rows[1].data.text:find("1 crate") and ns.rows[1].data.text:find("1 from your bags right now"), "summary line: can fill 1, 1 right now")
check(ns.rows[2].data.kind == "bag" and ns.rows[2].data.bag.crate.id == HERBS, "crates you can fill listed first")
check(ns.rows[2].cols.total:GetText():find("1") and ns.rows[2].cols.per:GetText() == "+2 crates", "row shows can fill 1, missing +2 crates")
-- Buy on that row: the 2 crates the spare bundles need, nothing else
click(ns.rows[2].buy)
RunUntil(function() return ns.S.queue ~= nil end, 5)
q = ns.S.queue
check(q and #q.steps == 1 and q.steps[1].itemID == HERBS and q.steps[1].qty == 2 and q.steps[1].budget == 10000,
	"Buy gets just the 2 missing crates (4000 + 6000)")
ns.CancelQueue()
CheapCratesDB.view = "bags"; ns.UpdateUI(true)
local fabRowUI
for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "bag" and d.bag.crate.id == FABRICS then fabRowUI = ns.rows[i] end end
click(fabRowUI.buy)
RunUntil(function() return ns.S.queue ~= nil end, 5)
q = ns.S.queue
check(q and #q.steps == 1 and q.steps[1].itemID == HIDE and q.steps[1].qty == 4 and q.steps[1].budget == 5000,
	"2 empty Fabrics crates: Buy gets the cheapest bundle for each (4 Cured Light Hide)")
ns.CancelQueue()
local erUI
CheapCratesDB.view = "bags"; ns.UpdateUI(true)
for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "bag" and d.bag.crate.id == EHERBS then erUI = ns.rows[i] end end
check(erUI and not erUI.buy:IsEnabled(), "nothing to buy for a crate above your level")
W.bagCount = {}
ns.UpdateUI(true)
check(bagsTab:GetText() == "Bags & bank" and ns.rows[1].data.text:find("No Waylaid Crates"), "empty bags: says so")
CheapCratesDB.view = "crates"

print("== the bank counts too")
Listings(); Rescan("full")
CheapCratesDB.useBags = true
W.bagCount = { [LLEATHER] = 10, [SILVERLEAF] = 45 }
W.bankCount = { [LLEATHER] = 30, [BRIAR] = 10, [TEXTILES] = 1 }
local c2 = ns.Combos()
local tl = findCombo(c2, TEXTILES, LLEATHER)
check(tl.ownedBundles == 2 and tl.bagBundles == 0, "Apprentice Textiles: 40 Light Leather (10 bags + 30 bank) fill 2")
check(findCombo(c2, HERBS, SILVERLEAF).ownedBundles == 3, "Apprentice Herbs: 2 bundles of Silverleaf in bags + 1 of Briarthorn in the bank = 3")
check(findCombo(c2, FABRICS, HIDE).ownedBundles == 0, "Apprentice Fabrics: nothing owned")
CheapCratesDB.view = "crates"; CheapCratesDB.bestOnly = false
ns.UpdateUI(true)
local function nameCell(crateID)
	for i = 1, 14 do
		local d = ns.rows[i].data
		if d and d.kind == "combo" and d.combo.crate.id == crateID then return ns.rows[i].cols.name:GetText() end
	end
end
check(nameCell(TEXTILES):find("Apprentice Textiles") and nameCell(TEXTILES):find("%(2%)"), "crates tab: \"Apprentice Textiles (2)\"")
check(nameCell(HERBS):find("%(3%)"), "crates tab: \"Apprentice Herbs (3)\"")
check(not nameCell(FABRICS):find("%("), "no number when you own none of its materials")
check(tl.total == 0, "crate in the bank and leather in bags + bank: Textiles costs nothing")
local tlRow
for i = 1, 14 do
	local d = ns.rows[i].data
	if d and d.kind == "combo" and d.combo.crate.id == TEXTILES and d.combo.fill.item == LLEATHER then tlRow = ns.rows[i] end
end
check(tlRow.cols.fillc:GetText():find("bank") and tlRow.cols.crate:GetText():find("bank"), "price cells say the items are in the bank")
local herbsSilverRow
for i = 1, 14 do
	local d = ns.rows[i].data
	if d and d.kind == "combo" and d.combo.crate.id == HERBS and d.combo.fill.item == SILVERLEAF then herbsSilverRow = ns.rows[i] end
end
check(herbsSilverRow.cols.fillc:GetText():find("bags"), "... or in your bags")
herbsSilverRow:GetScript("OnEnter")(herbsSilverRow)
check(true, "row tooltip with bag and bank counts draws")
W.slash("bank off")
check(CheapCratesDB.useBank == false and findCombo(ns.Combos(), TEXTILES, LLEATHER).total == 1000 + 10 * 100,
	"/crates bank off: only bags count (buy the crate and 10 leather)")
check(findCombo(ns.Combos(), TEXTILES, LLEATHER).ownedBundles == 2, "...but the (2) still counts bags + bank")
check(CheapCratesBagsCheck.label:GetText() == "Use bag items", "tick box reads \"Use bag items\" with the bank off")
W.slash("bank on")
ns.UpdateUI(true)
check(CheapCratesBagsCheck.label:GetText() == "Use bags + bank", "and \"Use bags + bank\" with it on")
-- a plan that uses the bank says what to take out
W.chat = {}
ns.S.queue = nil
ns.BuyCombo(findCombo(ns.Combos(), TEXTILES, LLEATHER))
RunUntil(function() return ns.S.queue ~= nil end, 5)
q = ns.S.queue
check(q and #q.steps == 0 and q.finished, "nothing to buy: the crate and the leather are already yours")
local fb = {}
for _, f in ipairs(q.plan.fromBank) do fb[f.itemID] = f.qty end
check(fb[TEXTILES] == 1 and fb[LLEATHER] == 10 and fb[SILVERLEAF] == nil, "take from the bank: the crate and 10 leather (the other 10 are in your bags)")
check(lastChat("Take from your bank") and lastChat("10 x Light Leather"), "chat says what to take out of the bank")
CheapCratesDB.view = "shop"; ns.UpdateUI(true)
local sawBank = false
for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "text" and d.text:find("Take from your bank") then sawBank = true end end
check(sawBank, "shopping list shows what to take from the bank")
ns.S.queue = nil
-- Bags & bank tab
local brows, bsum = ns.BagFill()
local trow
for _, r in ipairs(brows) do if r.crate.id == TEXTILES then trow = r end end
check(trow and trow.crates == 1 and trow.cratesBank == 1 and trow.bundles == 2 and trow.bundlesBank == 2 and trow.can == 1 and trow.canNow == 0,
	"Textiles: crate in the bank, 2 bundles needing bank leather: can fill 1, none right now from bags")
check(bsum.can == 1 and bsum.canNow == 0, "total: 1 with the bank, 0 right now")
CheapCratesDB.view = "bags"; ns.UpdateUI(true)
check(ns.rows[1].data.text:find("1 crate") and ns.rows[1].data.text:find("0 from your bags right now"), "summary says 1 with the bank, 0 right now")
local trUI
for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "bag" and d.bag.crate.id == TEXTILES then trUI = ns.rows[i] end end
check(trUI.cols.crate:GetText():find("%*") and trUI.cols.fill:GetText():find("bank"), "bank items marked in the row")
trUI:GetScript("OnEnter")(trUI)
CheapCratesMinimapButton:GetScript("OnEnter")(CheapCratesMinimapButton)
check(true, "tooltips draw")
-- Buy on that row uses the bank as well: 1 crate, 2 bundles -> 1 more crate
W.slash("bank off")
click(trUI.buy)
RunUntil(function() return ns.S.queue ~= nil end, 5)
q = ns.S.queue
check(q and #q.steps == 1 and q.steps[1].itemID == TEXTILES and q.steps[1].qty == 1,
	"Buy on the Bags & bank tab counts the bank even with /crates bank off: just 1 more crate")
ns.CancelQueue()
W.slash("bank on")
W.bagCount, W.bankCount = {}, {}
CheapCratesDB.useBags = false
CheapCratesDB.view = "crates"

print("== actual cost: what using your own items gives up")
Listings(); Rescan("full")
CheapCratesDB.useBags = true
CheapCratesDB.view, CheapCratesDB.bestOnly, CheapCratesDB.sortKey, CheapCratesDB.sortDesc = "crates", false, "per", false
W.bagCount, W.bankCount = {}, {}
local EARTH = 2449 -- Earthroot: nothing listed in the fixture
-- reads one combo's Actual cell off the table (scrolling to it), with its tooltip drawn
local function actualCell(crateID, fillID)
	local out
	for off = 0, 120, 7 do
		ns.offset = off; ns.UpdateUI(true)
		for i = 1, 14 do
			local d = ns.rows[i].data
			if d and d.kind == "combo" and d.combo.crate.id == crateID and d.combo.fill.item == fillID then
				local row = ns.rows[i]
				out = { text = row.cols.actual:GetText(), color = row.cols.actual._color, total = row.cols.total:GetText(),
					per = row.cols.per:GetText(), aper = row.cols.actualper:GetText(), aperColor = row.cols.actualper._color }
				row:GetScript("OnEnter")(row)
				break
			end
		end
		if out then break end
	end
	ns.offset = 0; ns.UpdateUI(true)
	return out
end
local function isColor(c, r, g, b) return type(c) == "table" and c[1] == r and c[2] == g and c[3] == b end
local ORANGE = { 1, 0.65, 0 }

local differs = false
for _, r in ipairs(ns.Combos()) do
	if r.total and (r.actual ~= r.total or r.keptTotal ~= 0 or r.actualPer ~= r.per) then differs = true end
end
check(not differs, "owning nothing: Actual equals Total (and per Favor) on every priced row")

W.bagCount = { [BRIAR] = 10 }
local hb = findCombo(ns.Combos(), HERBS, BRIAR)
check(hb.total == 4000 and hb.actual == 4400 and hb.keptTotal == 400 and hb.fillKept == 400 and hb.crateKept == 0,
	"10 Briarthorn in bags: Total is just the crate (4000), Actual adds the 400 they would sell for")
check(hb.per == 800 and hb.actualPer == 880, "...so it is 800 per Favor but really 880")
local hsOther = findCombo(ns.Combos(), HERBS, SILVERLEAF)
check(hsOther.actual == hsOther.total and hsOther.keptTotal == 0, "a bundle you own none of is unchanged")

W.bagCount = { [BRIAR] = 6 }
hb = findCombo(ns.Combos(), HERBS, BRIAR)
check(hb.total == 4000 + 4 * 40 and hb.actual == 4400 and hb.keptTotal == 240, "6 of 10 Briarthorn: the 4 you buy cost the same, the 6 you own count at 40c each")

W.bagCount = { [SILVERLEAF] = 20 }
local hs = findCombo(ns.Combos(), HERBS, SILVERLEAF)
check(hs.total == 4000 and hs.fillKept == 400 and hs.actual == 4400,
	"20 Silverleaf owned: valued at the lowest price (20c each), not at what buying 20 would cost (450c)")

W.bagCount, W.bankCount = { [LLEATHER] = 20 }, { [TEXTILES] = 1 }
local tl2 = findCombo(ns.Combos(), TEXTILES, LLEATHER)
check(tl2.total == 0 and tl2.crateKept == 1000 and tl2.fillKept == 2000 and tl2.actual == 3000 and tl2.actualPer == 600,
	"crate in the bank + leather in bags: free to use, but actually 3000 (the crate would sell for 1000, the leather for 2000)")

W.bagCount, W.bankCount = { [HERBS] = 1 }, {}
local hc = findCombo(ns.Combos(), HERBS, BRIAR)
check(hc.total == 400 and hc.crateKept == 4000 and hc.actual == 4400, "a crate you own is priced at the lowest crate listing (4000)")

W.bagCount = { [EARTH] = 10 }
local he = findCombo(ns.Combos(), HERBS, EARTH)
check(he.total == 4000 and he.fillNoPrice and he.fillKept == 0 and he.actual == 4000,
	"you own it but nothing is listed: no price to give up, counted as 0 and flagged")

local savedBriar = CheapCratesDB.book[BRIAR]
CheapCratesDB.book[BRIAR] = nil
W.bagCount = { [BRIAR] = 10 }
local hu = findCombo(ns.Combos(), HERBS, BRIAR)
check(hu.total == 4000 and hu.actual == nil and hu.keptTotal == nil, "you own it but it has not been scanned: Actual cannot be known")
local cell = actualCell(HERBS, BRIAR)
check(cell and cell.text:find("%?"), "...and the cell says ?")
CheapCratesDB.book[BRIAR] = savedBriar

-- the table
W.bagCount = { [BRIAR] = 10 }
cell = actualCell(HERBS, BRIAR)
check(cell and cell.total == ns.Coins(4000) and cell.text == ns.Coins(4400), "table: Total shows 40s, Actual shows 44s")
check(cell and isColor(cell.color, ORANGE[1], ORANGE[2], ORANGE[3]), "table: orange, since using your own items gives up sales")
check(cell and cell.per == ns.Coins(800) and cell.aper == ns.Coins(880) and isColor(cell.aperColor, ORANGE[1], ORANGE[2], ORANGE[3]),
	"table: Per Favor shows 8s, Act/Favor shows 8s 80c in orange")
cell = actualCell(HERBS, PEACE)
check(cell and cell.text == cell.total and isColor(cell.color, 1, 1, 1), "table: a row that owns nothing shows the same as Total, in white")
check(cell and cell.aper == cell.per and isColor(cell.aperColor, 1, 1, 1), "table: ...and the same Act/Favor as Per Favor, in white")

-- the tooltip breaks it down
local tipLines, realTip = {}, GameTooltip
local function addTip(...) local t = {}; for _, v in ipairs({ ... }) do if type(v) == "string" then t[#t + 1] = v end end; tipLines[#tipLines + 1] = table.concat(t, " | ") end
GameTooltip = setmetatable({}, { __index = function(_, k) return function(_, ...) if k == "AddLine" or k == "AddDoubleLine" or k == "SetText" then addTip(...) end end end })
actualCell(HERBS, BRIAR)
local function tipHas(pat) for _, l in ipairs(tipLines) do if l:find(pat) then return true end end return false end
check(tipHas("Using what you own gives up") and tipHas("10 Briarthorn would sell for") and tipHas("Actual cost") and tipHas("Actual per Favor"),
	"tooltip: what your 10 Briarthorn would sell for, the actual cost and actual per Favor")
tipLines = {}
actualCell(HERBS, PEACE)
check(not tipHas("Using what you own gives up"), "tooltip: nothing extra for a row that owns nothing")
tipLines = {}
local actualHeader
for _, f in ipairs(W.frames) do if f.key == "actual" and f._parent == CheapCratesFrame then actualHeader = f end end
actualHeader:GetScript("OnEnter")(actualHeader)
check(tipHas("Actual cost"), "tooltip: the Actual header explains the column")
tipLines = {}
local actualPerHeader
for _, f in ipairs(W.frames) do if f.key == "actualper" and f._parent == CheapCratesFrame then actualPerHeader = f end end
actualPerHeader:GetScript("OnEnter")(actualPerHeader)
check(tipHas("Actual cost per Favor"), "tooltip: the Act/Favor header explains the column")
GameTooltip = realTip

-- sorting: Total puts the free row first, Actual puts the truly cheapest first
W.bagCount, W.bankCount = { [FABRICS] = 1, [HIDE] = 2 }, {}
CheapCratesDB.sortKey, CheapCratesDB.sortDesc = "total", false
ns.UpdateUI(true)
local freeRow = ns.rows[1].data.combo
check(freeRow.crate.id == FABRICS and freeRow.fill.item == HIDE and freeRow.total == 0 and freeRow.actual == 7000,
	"you own an Apprentice Fabrics crate + 2 hides: sorted by Total it is first (free)...")
click(actualHeader)
check(CheapCratesDB.sortKey == "actual" and not CheapCratesDB.sortDesc, "clicking the Actual header sorts by actual cost")
local truest = ns.rows[1].data.combo
check(truest.crate.id == TEXTILES and truest.fill.item == LLEATHER and truest.actual == 3000, "...sorted by Actual it is Apprentice Textiles + leather (3000), not the 7000 free one")
check(actualHeader.text:GetText() == "Actual ^", "the header shows the sort arrow")
click(actualHeader)
check(CheapCratesDB.sortDesc and ns.rows[1].data.combo.actual >= ns.rows[2].data.combo.actual, "click again: dearest first")
CheapCratesDB.sortKey, CheapCratesDB.sortDesc = "per", false

-- sorting by Act/Favor: crates that pay more Favor can rank first even when they cost more in total
W.bagCount, W.bankCount = {}, {}
W.slash("favor apprentice crafted 100")
click(actualHeader)
check(CheapCratesDB.sortKey == "actual" and ns.rows[1].data.combo.crate.id == TEXTILES, "with Fabrics paying 100 Favor: by Actual the cheapest total (Textiles, 3000) is still first")
click(actualPerHeader)
local bestPer = math.huge
for _, r in ipairs(ns.Combos()) do if r.eligible and r.actualPer < bestPer then bestPer = r.actualPer end end
check(CheapCratesDB.sortKey == "actualPer" and ns.rows[1].data.combo.crate.id == FABRICS and ns.rows[1].data.combo.actualPer == bestPer,
	"...by Act/Favor the 100-Favor Fabrics crate is first (the cheapest per Favor)")
check(actualPerHeader.text:GetText() == "Act/Favor ^", "the Act/Favor header shows the sort arrow")
W.slash("favor reset")
CheapCratesDB.sortKey, CheapCratesDB.sortDesc = "per", false

-- the settings that decide what you own decide Actual too
W.bagCount, W.bankCount = { [BRIAR] = 10 }, {}
CheapCratesBagsCheck:SetChecked(false); click(CheapCratesBagsCheck)
hb = findCombo(ns.Combos(), HERBS, BRIAR)
check(hb.total == 4400 and hb.actual == 4400 and hb.keptTotal == 0, "tick box off: you own nothing, Actual equals Total")
CheapCratesBagsCheck:SetChecked(true); click(CheapCratesBagsCheck)
W.bagCount, W.bankCount = { [LLEATHER] = 20 }, { [TEXTILES] = 1 }
W.slash("bank off")
tl2 = findCombo(ns.Combos(), TEXTILES, LLEATHER)
check(tl2.total == 1000 and tl2.crateKept == 0 and tl2.fillKept == 2000 and tl2.actual == 3000, "/crates bank off: the crate in the bank is not yours, so it is bought (1000)")
W.slash("bank on")

-- the other tabs leave the column empty
W.bagCount, W.bankCount = { [FABRICS] = 1, [HIDE] = 2 }, {}
CheapCratesDB.view = "bags"; ns.UpdateUI(true)
check(ns.rows[2].data.kind == "bag" and ns.rows[2].cols.actual:GetText() == "" and ns.rows[2].cols.actualper:GetText() == ""
	and actualHeader.text:GetText() == "" and actualPerHeader.text:GetText() == "", "Bags & bank tab: no Actual columns")
actualHeader:GetScript("OnEnter")(actualHeader)
actualPerHeader:GetScript("OnEnter")(actualPerHeader)
W.bagCount, W.bankCount = {}, {}
CheapCratesDB.useBags = false
CheapCratesDB.view = "crates"
ns.UpdateUI(true)

print("== minimap button")
local mb = CheapCratesMinimapButton
check(mb:IsShown() and mb:GetParent() == Minimap, "button sits on the minimap")
check(mb.icon:GetTexture() == "Interface\\Icons\\INV_Crate_02" and mb.icon:GetTexture() == W.meta.IconTexture,
	"uses the addon-list icon from the .toc (" .. tostring(mb.icon:GetTexture()) .. ")")
local p = mb._point
check(p and p[1] == "CENTER" and p[2] == Minimap and math.abs(p[4] - math.cos(math.rad(210)) * 75) < 0.01 and math.abs(p[5] - math.sin(math.rad(210)) * 75) < 0.01,
	"placed on the minimap's edge (lower left by default)")
ns.Hide()
click(mb)
check(CheapCratesFrame:IsShown(), "click opens the window")
click(mb)
check(not CheapCratesFrame:IsShown(), "click again closes it")
mb:GetScript("OnClick")(mb, "RightButton")
check(CheapCratesFrame:IsShown() and CheapCratesDB.view == "bags", "right-click opens the In bags tab")
mb:GetScript("OnClick")(mb, "RightButton")
check(not CheapCratesFrame:IsShown(), "right-click again closes it")
mb:GetScript("OnEnter")(mb)
mb:GetScript("OnLeave")(mb)
check(true, "tooltip draws")
-- drag it to the right-hand side of the minimap (centre at 500,500)
mb:GetScript("OnDragStart")(mb)
W.cursorX, W.cursorY = 600, 500
mb:GetScript("OnUpdate")(mb, 0.016)
mb:GetScript("OnDragStop")(mb)
p = mb._point
check(CheapCratesDB.minimap.angle == 0 and math.abs(p[4] - 75) < 0.01 and math.abs(p[5]) < 0.01 and mb:GetScript("OnUpdate") == nil,
	"dragging moves it around the edge and remembers where")
W.slash("minimap off")
check(not mb:IsShown() and CheapCratesDB.minimap.hide, "/crates minimap off hides it")
W.slash("minimap")
check(mb:IsShown() and not CheapCratesDB.minimap.hide, "/crates minimap shows it again")
W.slash("autoshow on")
ns.Hide(); W.fire("AUCTION_HOUSE_CLOSED"); W.fire("AUCTION_HOUSE_SHOW")
check(CheapCratesFrame:IsShown(), "/crates autoshow on: opens with the auction house again")
W.slash("autoshow off")

print("== a hidden window never buys on a scroll")
Listings(); Rescan("full"); W.run(0.5)
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
W.run(1)
check(W.overrides.MOUSEWHEELDOWN == "CheapCratesWheelButton", "window open: the wheel buys")
ns.Hide()
check(W.overrides.MOUSEWHEELDOWN == nil, "window closed: the wheel is released")
W.chat = {}
W.calls = {}
W.fire("AUCTION_HOUSE_CLOSED"); W.fire("AUCTION_HOUSE_SHOW")
W.run(30)
check(not CheapCratesFrame:IsShown() and #W.chat == 0, "asleep (S20): at the auction house with a list waiting, no window and no chat line")
check(#W.calls == 0, "asleep (S20): 30 s at the auction house with the window closed sends nothing (" .. #W.calls .. " calls)")
W.press(function() CheapCrates_BuyPressed() end)
check(#W.calls == 0 and #W.chat == 0, "asleep: the BUY key does nothing, quietly")
click(mb)
W.run(1)
check(#W.calls > 0, "opening the window at the auction house wakes it: the next item's price is checked")
check(W.overrides.MOUSEWHEELDOWN == "CheapCratesWheelButton", "opening the window gives the wheel back to BUY")
ns.CancelQueue()

print("== settings and commands")
W.chat = {}
W.slash("favor artisan crafted 45")
check(ns.FavorFor(ns.CRATE_BY_ID[248711]) == 45 and not ns.FavorIsEstimate(ns.CRATE_BY_ID[248711]), "/crates favor sets a crate's Favor")
W.slash("favor reset")
check(ns.FavorFor(ns.CRATE_BY_ID[248711]) == 40 and ns.FavorIsEstimate(ns.CRATE_BY_ID[248711]), "/crates favor reset")
W.chat = {}
W.slash("tolerance 12")
check(CheapCratesDB.tolerance == nil and lastChat("Commands") ~= nil, "/crates tolerance no longer exists (shows the help)")
W.chat = {}
W.slash("top 3")
check(lastChat("1%. Apprentice Textiles") ~= nil and lastChat("3%. ") ~= nil, "/crates top lists the cheapest crates")
W.slash("wheel off")
check(CheapCratesDB.wheel == false, "/crates wheel off")
W.slash("wheel on")
W.slash("levels off")
check(findCombo(ns.Combos(), EHERBS, FADE).eligible, "/crates levels off includes higher-level crates")
W.slash("levels on")
W.slash("key F10")
check(W.bindings.F10 == "CHEAPCRATES_BUY", "/crates key binds BUY")
W.chat = {}
W.slash("help")
check(#W.chat > 5, "/crates help")
W.slash("goal 10")
RunUntil(function() return ns.S.queue ~= nil end, 5)
check(ns.S.queue and ns.S.queue.plan.target == 10, "/crates goal plans from chat")
ns.CancelQueue()

print("== why the Scan button can be grey")
Listings(); Rescan("full")
ns.UpdateUI(true)
check(CheapCratesScanButton:IsEnabled(), "auction house open, no list: Scan is available")
local tip, realTip2 = {}, GameTooltip
GameTooltip = setmetatable({}, { __index = function(_, k) return function(_, text) if k == "SetText" then tip[#tip + 1] = text end end end })
local function scanTip() tip = {}; CheapCratesScanButton:GetScript("OnEnter")(CheapCratesScanButton); return tip[1] or "" end
W.fire("AUCTION_HOUSE_CLOSED")
check(not CheapCratesScanButton:IsEnabled() and scanTip():find("auction house is not open"), "auction house closed: grey, and the tooltip says why")
check(scanTip():find("reload") or scanTip():find("/reload"), "...and what to try if it is open")
W.fire("AUCTION_HOUSE_SHOW")
check(CheapCratesScanButton:IsEnabled(), "auction house open again: Scan is available")
ns.BuyCombo(findCombo(ns.Combos(), FABRICS, HIDE))
RunUntil(function() return ns.S.queue ~= nil end, 5)
check(not CheapCratesScanButton:IsEnabled() and scanTip():find("shopping list is active"), "shopping list active: grey, and the tooltip says why")
check(ns.scanText:GetText():find("Cancel it to scan"), "...and so does the status text next to it (it no longer says to press Scan)")
ns.CancelQueue()
check(CheapCratesScanButton:IsEnabled(), "list cancelled: Scan is available again")
GameTooltip = realTip2

print("== scan stops when the window closes (asleep, S20)")
ns.Show()
click(CheapCratesScanButton)
W.run(0.5)
check(ns.S.scan ~= nil, "scan running with the window open")
W.chat = {}
ns.Hide()
check(ns.S.scan == nil and lastChat("window closed: scan stopped") ~= nil, "closing the window stops the scan and says so once")
W.calls = {}
W.run(5)
check(#W.calls == 0, "nothing more goes to the auction house")

print("== no whisper sound (S2)")
do
	local found
	for _, f in ipairs(files) do
		local fh = io.open(ADDON .. "/" .. f); local src = fh:read("*a"); fh:close()
		if src:find("TELL_MESSAGE") then found = f end
	end
	check(not found, "no addon file plays SOUNDKIT.TELL_MESSAGE" .. (found and (" (" .. found .. ")") or ""))
end

print("== every handler is guarded by Pause (S13)")
do
	local bad = {}
	for _, f in ipairs(files) do
		if f:match("%.lua$") then
			local lines = {}
			for l in io.lines(ADDON .. "/" .. f) do lines[#lines + 1] = l end
			for i, l in ipairs(lines) do
				if l:find('SetScript%("OnEvent"') or l:find('SetScript%("OnUpdate"') or l:find("hooksecurefunc%(") or l:find("^function CheapCrates_") then
					local ok = l:find("pause%-exempt") ~= nil
					for j = i, math.min(#lines, i + 3) do if lines[j]:find("ns%.paused") then ok = true end end
					if not ok then bad[#bad + 1] = f .. ":" .. i end
				end
			end
		end
	end
	check(#bad == 0, "every OnEvent, OnUpdate, hook and binding function checks ns.paused" .. (#bad > 0 and (" (" .. table.concat(bad, ", ") .. ")") or ""))
end

print("== Pause")
ns.Show()
check(CheapCratesFrame:IsShown(), "window open before pausing")
W.chat = {}
W.slash("pause")
check(ns.paused and CheapCratesDB.paused, "/crates pause pauses, and it is saved")
check(not CheapCratesFrame:IsShown(), "pausing closes the window")
W.calls = {}
W.run(5)
W.press(function() CheapCrates_BuyPressed() end)
W.fire("BAG_UPDATE_DELAYED")
check(#W.calls == 0, "paused: no auction house call, no key press acts")
ns.Show()
check(not CheapCratesFrame:IsShown() and CheapCratesSettings:IsShown(), "paused: opening the window opens the settings instead")
CheapCratesSettings:Hide()
click(mb)
check(not CheapCratesFrame:IsShown() and CheapCratesSettings:IsShown(), "paused: the minimap button opens the settings")
CheapCratesSettings:Hide()
W.chat = {}
W.slash("scan")
check(lastChat("paused%. /crates pause off") ~= nil, "paused: other commands say how to resume")
W.fire("AUCTION_HOUSE_CLOSED")
check(not ns.S.ahOpen, "paused: the auction house closing still gets through")
W.fire("AUCTION_HOUSE_SHOW")
check(not ns.S.ahOpen, "paused: the auction house opening does not")
W.slash("pause off")
check(not ns.paused and not CheapCratesDB.paused and CheapCratesFrame:IsShown(), "/crates pause off resumes and brings the window back")
W.fire("AUCTION_HOUSE_SHOW")

print("== settings in two places (S5, S7)")
CheapCratesSettings:Hide()
click(CheapCratesCogButton)
check(CheapCratesSettings:IsShown(), "the cog opens the settings window")
check(ns.settingsVersionText:GetText() == "Version " .. W.meta.Version, "the settings window shows the version from the .toc (" .. tostring(ns.settingsVersionText:GetText()) .. ")")
click(CheapCratesCogButton)
check(not CheapCratesSettings:IsShown(), "the cog again closes it")
local page = W.settingsPages[1]
check(page and page.registered and page.name == "Cheap Crates", "a page under Options > AddOns")
local function checksUnder(root)
	local list = {}
	local function walk(f)
		for _, c in ipairs(f._children or {}) do
			if c._kind == "CheckButton" or c._kind == "EditBox" then list[#list + 1] = c end
			walk(c)
		end
	end
	walk(root)
	return list
end
local function helpsUnder(root)
	local n = 0
	local function walk(f)
		for _, c in ipairs(f._children or {}) do
			if c._kind == "Button" and c._helpIcon then n = n + 1 end
			walk(c)
		end
	end
	walk(root)
	return n
end
local winControls, pageControls = checksUnder(CheapCratesSettings), checksUnder(page.frame)
local nOptions = 0
for _, o in ipairs(ns.OPTIONS) do if not o.header then nOptions = nOptions + 1 end end
check(#winControls == nOptions and #pageControls == nOptions, ("both places show every option (%d, %d, %d)"):format(#winControls, #pageControls, nOptions))
check(helpsUnder(CheapCratesSettings) == nOptions and helpsUnder(page.frame) == nOptions, "a \"?\" help icon by every option, in both places")
check(ns.OPTIONS[1].header == "Pause" and ns.OPTIONS[2].key == "paused", "Pause is the first option")
local minimapOpt
for _, o in ipairs(ns.OPTIONS) do if o.key == "minimap" then minimapOpt = o end end
check(minimapOpt ~= nil, "a Show minimap button option")
for _, o in ipairs(ns.OPTIONS) do
	if not o.header and not (o.help and #o.help > 20) then check(false, "help text for " .. o.key) end
end
-- tick "Best fill only" in the window: the page and the main window show it
local idx
for i, o in ipairs(ns.OPTIONS) do if o.key == "bestOnly" then idx = i end end
local n = 0
local winBox, pageBox
for i, o in ipairs(ns.OPTIONS) do
	if not o.header then n = n + 1 end
	if i == idx then winBox, pageBox = winControls[n], pageControls[n] end
end
local before = CheapCratesDB.bestOnly
winBox:SetChecked(not before)
click(winBox)
check(CheapCratesDB.bestOnly == not before and pageBox:GetChecked() == not before and CheapCratesBestCheck:GetChecked() == not before,
	"a box ticked in the window shows in the page and on the main window at once")
CheapCratesBestCheck:SetChecked(before)
click(CheapCratesBestCheck) -- untick it from the main window
check(CheapCratesDB.bestOnly == before and winBox:GetChecked() == before and pageBox:GetChecked() == before, "and the other way round")
W.slash("settings")
check(CheapCratesSettings:IsShown(), "/crates settings opens it")
check(CheapCratesSettings:GetHeight() <= UIParent:GetHeight() * 0.85, "the settings window fits in 85% of the screen (S17)")
W.chat = {}
W.slash("version")
check(lastChat("version " .. W.meta.Version:gsub("%.", "%%.")) ~= nil, "/crates version")

print("== minimize, Minimize all (S11, S16)")
ns.Show()
local fullH = CheapCratesFrame:GetHeight()
CheapCratesFrame.minBtn:GetScript("OnClick")(CheapCratesFrame.minBtn)
check(CheapCratesFrame.collapsed and CheapCratesFrame:GetHeight() < 40 and CheapCratesDB.collapsed.main, "minimize folds the window to its title bar, saved")
check(not CheapCratesScanButton:IsShown(), "the body is hidden")
CheapCratesScanButton:Show()
check(not CheapCratesScanButton:IsShown(), "and a redraw cannot show it (no blink)")
check(CheapCratesFrame:IsShown() and ns.Awake(), "a folded window is still open (awake)")
CheapCratesFrame.minBtn:GetScript("OnClick")(CheapCratesFrame.minBtn)
check(not CheapCratesFrame.collapsed and CheapCratesFrame:GetHeight() == fullH and CheapCratesScanButton:IsShown() and not CheapCratesDB.collapsed.main, "restore brings the body back")
W.slash("windows minimize")
check(CheapCratesFrame.collapsed and CheapCratesSettings.collapsed, "/crates windows minimize folds every open window")
W.slash("windows expand")
check(not CheapCratesFrame.collapsed and not CheapCratesSettings.collapsed, "/crates windows expand")
CheapCratesSettings:Hide()
ns.MinimizeAll()
check(CheapCratesFrame.collapsed and not CheapCratesSettings.collapsed, "Minimize all leaves closed windows alone")
ns.MinimizeAll()
check(not CheapCratesFrame.collapsed, "pressed again with everything down, it expands them all")

print("== Escape closes every window (S21), opaque windows (S12)")
local named = {}
for _, n2 in ipairs(UISpecialFrames) do named[n2] = true end
check(named.CheapCratesFrame and named.CheapCratesSettings, "both windows are in UISpecialFrames")
check(CheapCratesFrame.solidFill ~= nil and CheapCratesSettings.solidFill ~= nil, "both windows have a solid fill")
ns.ShowSettings()
for n2 in pairs(named) do if _G[n2] then _G[n2]:Hide() end end
check(not CheapCratesFrame:IsShown() and not CheapCratesSettings:IsShown() and not ns.Awake(), "one Escape closes them all and the addon sleeps")

print("== Close all (S29), and buttons that close what they opened (S30)")
ns.Show(); ns.ShowSettings()
ns.closeAllBtn:GetScript("OnClick")(ns.closeAllBtn)
check(not CheapCratesFrame:IsShown() and not CheapCratesSettings:IsShown() and not ns.Awake(), "the gold X closes both windows and the addon sleeps")
ns.Show()
CheapCratesFrame:SetCollapsed(true)
check(ns.closeAllBtn:IsShown(), "it stays on a folded title bar")
CheapCratesFrame:SetCollapsed(false)
CheapCratesCogButton:GetScript("OnClick")(CheapCratesCogButton)
check(CheapCratesSettings:IsShown(), "the cog opens the settings")
CheapCratesCogButton:GetScript("OnClick")(CheapCratesCogButton)
check(not CheapCratesSettings:IsShown(), "a second click closes them")
ns.ShowSettings()
W.slash("windows close")
check(not CheapCratesFrame:IsShown() and not CheapCratesSettings:IsShown(), "/crates windows close")

print("== My crates: fill it, or sell it and get the Favor another way")
ns.Show()
W.professions = {}; ns.RefreshProfessions()
Listings(); Rescan("full")
W.bankCount = {}
local function near(a, b) return a and math.abs(a - b) < 0.01 end
local function own(id, opts) local r, s = ns.OwnedCrates(opts); for _, x in ipairs(r) do if x.crate.id == id then return x, s end end return nil, s end
-- Herbs: sells for 4000 (3800 after the cut), 10 Briarthorn cost 400. Other way: Textiles 1000 + 20 Light Leather 2000 = 600 per Favor
W.bagCount = { [HERBS] = 1 }
local o, osum = own(HERBS)
local u = o.units[1]
check(near(u.sale, 3800) and u.fill.fill.item == BRIAR and u.fill.value == 400 and u.fill.buy == 400, "Herbs: sells for 3800 after the cut, cheapest fill 400")
check(u.other.crate.id == TEXTILES and near(u.otherCost, 3000), "other way: 5 Favor from Textiles for 3000")
check(u.verdict == "sell" and near(u.gain, 1200) and near(u.breakEven, 2600 / 0.95) and osum.sellN == 1, "4200 to fill against 3000: sell, better by 1200; break-even listing 2737")
-- Textiles is itself the cheapest crate: fill it (2950 against Fabrics at 700 per Favor = 3500)
W.bagCount = { [TEXTILES] = 1 }
u = own(TEXTILES).units[1]
check(u.other.crate.id == FABRICS and u.verdict == "fill" and near(u.gain, -550), "Textiles: fill, better by 550 (never compared with buying itself)")
-- own materials count at what they would sell for, whatever the tick box says
CheapCratesDB.useBags = false
W.bagCount, W.bankCount = { [FABRICS] = 1 }, { [HIDE] = 2 }
u = own(FABRICS).units[1]
check(near(u.fill.value, 1900) and u.fill.buy == 0 and u.fill.own, "2 Cured Light Hide in the bank: nothing to buy, worth 1900 after the cut")
W.bagCount, W.bankCount = { [EHERBS] = 1 }, {}
o = own(EHERBS)
check(o.levelBlocked and o.units[1].verdict == "sell" and own(EHERBS, { all = true }).fillN == 0, "a crate above your level: sell, and Fill all leaves it out")
W.ah.listings[TEXTILES] = nil
W.bagCount = { [JHERBS] = 1 }
u = own(JHERBS).units[1]
check(u.sale == nil and u.gain == nil and u.breakEven and u.verdict == "fill", "a crate nobody lists: no sale price, but a cheap fill still says fill")
-- several of one kind: the price ladder climbs (3 hides at 1000, then 2000)
W.bagCount = { [FABRICS] = 2 }
o = own(FABRICS, { all = true })
check(o.units[1].fill.value == 2000 and o.units[2].fill.value == 3000 and select(2, own(FABRICS, { all = true })).buy == 5000, "two crates: the second bundle costs more")

local scanned = CheapCratesDB.lastScan
CheapCratesDB.view = "own"; ns.UpdateUI(true)
check(ns.rows[2].data.kind == "own", "fresh prices: no warning")
CheapCratesDB.lastScan = scanned - 6 * 86400; ns.UpdateUI(true)
check(ns.rows[2].data.kind == "text" and ns.rows[2].data.text:find("6d old") and ns.rows[3].data.kind == "own", "prices 6 days old: says so above the list")
CheapCratesDB.lastScan = scanned
for _, f in ipairs(W.frames) do if f._parent == CheapCratesFrame and f.key == "per" then f:GetScript("OnEnter")(f) end end

print("== Fill all my crates")
Listings(); Rescan("full")
W.bagCount = { [HERBS] = 1, [TEXTILES] = 1, [EHERBS] = 1, [SILVERLEAF] = 5 }
CheapCratesDB.view = "own"; ns.UpdateUI(true)
check(ns.rows[1].data.text:find("You own 3 crates") and ns.rows[1].data.text:find("Fill all: 2 crates, 10 Favor"), "summary line: 3 owned, 2 can be filled")
for i = 1, 14 do if ns.rows[i].data and ns.rows[i].data.kind == "own" then ns.rows[i]:GetScript("OnEnter")(ns.rows[i]) end end
check(ns.legend:GetText():find("Sell") ~= nil and CheapCratesTabButton:IsShown(), "the tab has its button and its colour line; tooltips draw")
Rescan() -- average prices only: the exact ones are read before the list is made
ns.S.queue = nil
click(CheapCratesTabButton)
RunUntil(function() return ns.S.queue ~= nil end, 20)
q = ns.S.queue
local want = {}
for _, st in ipairs(q and q.steps or {}) do want[st.itemID] = st.qty end
check(q and #q.steps == 2 and want[SILVERLEAF] == 15 and want[LLEATHER] == 20, "one list: 15 Silverleaf (5 are yours) and 20 Light Leather, no crates")
check(q.steps[1].budget + q.steps[2].budget == 300 + 2000, "at the exact prices")
ns.CancelQueue()
W.shift = true; CheapCratesDB.view = "own"; ns.UpdateUI(true); click(CheapCratesTabButton); W.shift = false
RunUntil(function() return ns.S.queue ~= nil end, 20)
q = ns.S.queue
check(q and #q.steps == 1 and q.steps[1].itemID == LLEATHER, "shift-click: only the crate worth filling")
ns.CancelQueue()
CheapCratesDB.view = "own"; ns.UpdateUI(true)
for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "own" and d.own.crate.id == HERBS then
	check(ns.rows[i].cols.actualper:GetText():find("Sell") and ns.rows[i].buy:GetText() == "Fill", "Herbs row: Sell, with a Fill button")
	click(ns.rows[i].buy); break
end end
RunUntil(function() return ns.S.queue ~= nil end, 20)
q = ns.S.queue
check(q and #q.steps == 1 and q.steps[1].itemID == SILVERLEAF, "Fill on a row: that crate only")
ns.CancelQueue()
-- tick boxes: two of the three kinds, in one list
W.bagCount = { [HERBS] = 1, [TEXTILES] = 1, [FABRICS] = 2, [EHERBS] = 1 }
CheapCratesDB.view = "own"; ns.UpdateUI(true)
local function tickOf(id) for i = 1, 14 do local d = ns.rows[i].data; if d and d.kind == "own" and d.own.crate.id == id then return ns.rows[i].tick, ns.rows[i] end end end
local function tickIt(id, on) local t = tickOf(id); t:SetChecked(on); click(t) end
check(tickOf(HERBS):IsShown() and not tickOf(EHERBS):IsEnabled() and CheapCratesTabButton:GetText() == "Fill all my crates", "a box per crate; none for one above your level; nothing ticked: Fill all")
tickIt(HERBS, true); tickIt(FABRICS, true); tickIt(TEXTILES, true); tickIt(TEXTILES, false)
check(CheapCratesTabButton:GetText() == "Fill ticked (3)" and ns.rows[1].data.text:find("Ticked: 3 crates, 25 Favor"), "Herbs and 2 Fabrics ticked: the button and the line above count 3")
click(CheapCratesTabButton)
RunUntil(function() return ns.S.queue ~= nil end, 20)
q = ns.S.queue
want = {}
for _, st in ipairs(q and q.steps or {}) do want[st.itemID] = st.qty end
check(q and #q.steps == 2 and want[BRIAR] == 10 and want[HIDE] == 4, "one list with the fills for the ticked crates only")
check(next(ns.S.ticked) == nil, "ticks cleared once the list is made")
ns.CancelQueue()
-- Sell boxes: Item Sniper's own tick
CheapCratesDB.view = "own"; ns.UpdateUI(true)
check(not select(2, tickOf(HERBS)).sell:IsShown(), "no Sell box without Item Sniper")
local auto = {}
ItemSniper = { Flip = { db = function() return { autoItems = auto } end },
	AutoPost = { on = function() return false end, pick = function(id, on, name) if on and id ~= FABRICS then auto[id] = { name = name } else auto[id] = nil end return on end } }
ns.UpdateUI(true); W.chat = {}
local function sellIt(id, on) local _, r = tickOf(id); r.sell:SetChecked(on); click(r.sell) end
tickIt(HERBS, true)
sellIt(HERBS, true); sellIt(EHERBS, true)
check(auto[HERBS] and auto[HERBS].name:find("Apprentice Herbs") and auto[EHERBS] and lastChat("Auto post is off"), "Sell puts the crate on Item Sniper's list (also one above your level)")
check(ns.S.ticked[HERBS] == nil and select(2, tickOf(HERBS)).sell:GetChecked(), "ticked to sell: no longer ticked to fill")
sellIt(FABRICS, true)
check(not select(2, tickOf(FABRICS)).sell:GetChecked(), "refused by Item Sniper (always keep): the box stays empty")
ns.FillOwned("all"); RunUntil(function() return ns.S.queue ~= nil end, 20)
want = {}
for _, st in ipairs(ns.S.queue.steps) do want[st.itemID] = st.qty end
check(want[BRIAR] == nil and want[SILVERLEAF] == nil and want[HIDE] == 4, "Fill all leaves out the crate ticked to sell")
ns.CancelQueue()
CheapCratesDB.view = "own"; ns.UpdateUI(true)
tickIt(HERBS, true)
check(auto[HERBS] == nil and ns.S.ticked[HERBS], "ticked to fill: off the sell list")
sellIt(EHERBS, false)
check(next(auto) == nil, "unticking Sell takes it off")
ItemSniper = nil; ns.S.ticked = {}
CheapCratesDB.view = "bags"; ns.UpdateUI(true)
check(not ns.rows[2].tick:IsShown(), "no boxes on the other tabs")
W.bagCount = {}; W.chat = {}
W.slash("fill")
check(lastChat("No Waylaid Crates to fill") and ns.S.queue == nil, "/crates fill with no crates says so")

print("== the Crafting tab")
W.professions = { "Tailoring" }; ns.RefreshProfessions(); CheapCratesDB.useCrafting = true
Listings(); W.ah.setCommodity(HIDE, {}); W.ah.setCommodity(LINEN, { { unitPrice = 10, quantity = 500 } }); Rescan("full")
W.bagCount = { [FABRICS] = 1 }
ns.FillOwned("all")
RunUntil(function() return ns.S.queue ~= nil end, 20)
q = ns.S.queue
check(q and #q.steps == 1 and q.steps[1].itemID == LINEN and q.steps[1].qty == 40, "a crafted fill: the list buys 40 Linen Cloth")
RunUntil(function() local st = ns.CurrentStep(); return st and st.status == "ready" and ns.ThrottleReady() end, 10)
press(CheapCratesBuyButton)
RunUntil(function() return ns.S.queue.finished end, 10)
W.bagCount[LINEN] = 30
ns.UpdateUI(true)
local jobs = CheapCratesDB.craftJobs
check(#jobs == 1 and jobs[1].item == BOLT and jobs[1].left == 20 and CheapCratesDB.view == "craft", "list finished: 20 bolts to craft, and the Crafting tab opens")
local cr = ns.rows[1]
check(cr.data.kind == "craft" and cr.buy:GetText() == "Craft" and cr.cols.fillc:GetText():find("15"), "the row: bags allow 15 of the 20")
cr:GetScript("OnEnter")(cr)
press(cr.buy)
check(W.openLine == 197 and #W.crafted == 0, "first press opens Tailoring")
press(cr.buy)
check(#W.crafted == 1 and W.crafted[1].id == 2963 and W.crafted[1].n == 15, "second press crafts the 15 in one call")
press(cr.buy)
check(#W.crafted == 1, "a press during the batch does not break it")
for _ = 1, 15 do W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 2963) end
W.fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 2963)
W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 133)
check(jobs[1].left == 5, "each cast is counted off; other casts are not")
W.bagCount[LINEN] = 0; W.bankCount = { [LINEN] = 10 }; W.chat = {}
press(cr.buy)
check(#W.crafted == 1 and lastChat("10 in your bank"), "out of cloth: says where the rest is")
W.bagCount[LINEN], W.bankCount = 10, {}
press(cr.buy)
for _ = 1, 5 do W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 2963) end
ns.UpdateUI(true)
check(#CheapCratesDB.craftJobs == 0 and lastChat("Fill your crates") and ns.rows[1].data.text:find("Nothing to craft"), "all made: the line goes and chat says to fill the crates")
-- everything already in the bags: no purchase, straight to crafting
W.bagCount = { [FABRICS] = 1, [LINEN] = 40 }
ns.S.queue = nil
ns.FillOwned("all"); RunUntil(function() return ns.S.queue ~= nil end, 20)
ns.FillOwned("all"); W.run(1)
check(#CheapCratesDB.craftJobs == 1 and CheapCratesDB.craftJobs[1].left == 20 and CheapCratesDB.view == "craft", "cloth already yours: straight to the Crafting tab, and planning twice does not double it")
W.fire("PLAYER_LOGOUT")
check(CheapCratesDB.view == "bags" and #CheapCratesDB.craftJobs == 1, "logout: the list is kept, the open tab is one an older build knows")
CheapCratesDB.view = "craft"; ns.UpdateUI(true)
click(CheapCratesTabButton)
check(#CheapCratesDB.craftJobs == 0, "Clear list empties it")
for _, v in ipairs({ "crates", "shop", "bags", "own", "craft" }) do
	CheapCratesDB.view = v; ns.UpdateUI(true)
	local longest = 0
	for line in (ns.legend:GetText() .. "\n"):gmatch("(.-)\n") do longest = math.max(longest, #line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	check(longest > 0 and longest <= 165, ("%s tab: colour line fits (%d characters)"):format(v, longest))
end
W.bagCount, W.bankCount, W.professions = {}, {}, {}; ns.RefreshProfessions()
ns.S.queue = nil
CheapCratesDB.view = "crates"

print("== scan stops when the auction house closes")
ns.Show()
click(CheapCratesScanButton)
W.run(0.5)
W.fire("AUCTION_HOUSE_CLOSED")
check(ns.S.scan == nil, "scan stopped")
check(not W.throttleViolations, "throttle respected throughout")
check(#W.violations == 0, "no restricted call outside a hardware event, all run")

print()
if failures > 0 then
	print(failures .. " TEST(S) FAILED")
	return true
end
print("ALL TESTS PASSED")
return false
