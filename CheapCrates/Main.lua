--[[
	Cheap Crates - events, the per-frame driver, Buy / Plan entry points and slash commands.
]]

local ADDON_NAME, ns = ...
local S = ns.S

-------------------------------------------------------------------------------
-- Buy one combo / plan a Favor goal
-------------------------------------------------------------------------------

local function QueueBusy()
	if S.pendingCommodity or S.pendingItem then
		ns.Print("A purchase is still being processed; try again in a moment.")
		return true
	end
	return false
end

-- A scan is running: do `again` when it finishes. Returns true when the caller should stop.
local function WaitForScan(again)
	local sc = S.scan
	if not sc then return false end
	if sc.mode == "plan" then
		ns.Print("Still reading prices for the last request; one moment.")
	else
		sc.afterScan = again
		ns.Print("Will do that as soon as the scan finishes.")
	end
	return true
end

-- items a plan buys more than one of whose price is only the key pass's floor
local function EstimatedBuys(plan)
	local ids = {}
	for _, bu in ipairs(plan.buys) do
		local b = ns.db.book[bu.itemID]
		if b and b.est and bu.qty > 1 then ids[#ids + 1] = bu.itemID end
	end
	return ids
end

-- the plan counts on items in your bank: say what to take out
local function PrintFromBank(plan)
	if not plan.fromBank or #plan.fromBank == 0 then return end
	local parts = {}
	for _, f in ipairs(plan.fromBank) do parts[#parts + 1] = ("%d x %s"):format(f.qty, ns.ItemName(f.itemID)) end
	ns.Print("|cff66ccffTake from your bank:|r %s (already yours, so not bought).", table.concat(parts, ", "))
end

-- explicit crates + bundles -> shopping list (exact prices read first, when needed)
local function BuyUnits(list, title, useBags, exact)
	if QueueBusy() then return end
	if WaitForScan(function() BuyUnits(list, title, useBags, exact) end) then return end
	local plan = ns.PlanUnits(list, useBags)
	if not exact and S.ahOpen then
		local est = EstimatedBuys(plan)
		if #est > 0 then
			ns.StartRefine(est, function() BuyUnits(list, title, useBags, true) end)
			return
		end
	end
	if S.queue and not S.queue.finished then ns.Print("Replaced the previous shopping list.") end
	if plan.short then
		ns.Print("|cffffff00Not enough listed for %s at the last scan.|r The list will buy what is there; scan again for fresh prices.", title)
	end
	ns.StartQueue(plan, title)
	PrintFromBank(plan)
	ns.PrintCrafts(plan)
	ns.offset = 0
end

function ns.BuyCombo(combo)
	local fill = combo.via == "craft" and combo.craftFill or combo.fill
	BuyUnits({ { crate = combo.crate, fill = fill } },
		("%s + %d %s%s"):format(combo.crate.short, combo.fill.qty, ns.ItemName(combo.fill.item), combo.via == "craft" and " (craft)" or ""), ns.db.useBags)
end

-- Bags & bank tab: buy what is missing so every crate you own gets a bundle and every
-- complete bundle gets a crate (always counts your bags and bank, whatever the settings say,
-- so it matches the counts on that tab)
function ns.BuyMissing(row)
	local units = {}
	for _, p in ipairs(row.parts) do
		if p.n > 0 then units[#units + 1] = { crate = row.crate, fill = p.craft and ns.CraftVariant(p.fill) or p.fill, count = p.n } end
	end
	local extra = row.crates - row.bundles
	if extra > 0 then
		local best
		for _, r in ipairs(ns.Combos()) do
			if r.crate == row.crate and r.fillCost and (not best or r.fillCost < best.fillCost) then best = r end
		end
		if not best then
			ns.Print("No bundle for %s is priced: scan the auction house first.", row.crate.short)
			return
		end
		units[#units + 1] = { crate = row.crate, fill = best.via == "craft" and best.craftFill or best.fill, count = extra }
	end
	if #units == 0 then return end
	BuyUnits(units, ("Complete %s"):format(row.crate.short), "all")
end

-- My crates tab: a shopping list that fills the crates you own. which = "all" | "worth" (only the ones where
-- filling beats selling) | { [crate ID] = true }. The bundles are chosen again after the exact prices are read.
function ns.FillOwned(which, exact)
	if QueueBusy() then return end
	if WaitForScan(function() ns.FillOwned(which, exact) end) then return end
	local units, left = ns.OwnedFillUnits(which)
	if #units == 0 then
		if left > 0 then
			ns.Print("None of your crates can be filled: no bundle is priced (scan the auction house first), or they are above your level.")
		else
			ns.Print(which == "worth" and "No crate of yours is worth filling at these prices." or "No Waylaid Crates to fill in your bags or bank (the ones ticked to sell are left out).")
		end
		return
	end
	local plan = ns.PlanUnits(units, "all")
	exact = exact or 0
	if S.ahOpen and exact < 4 then
		local est = EstimatedBuys(plan)
		if #est > 0 then
			if exact == 0 then ns.Print("Reading exact prices for your crates' bundles...") end
			ns.StartRefine(est, function() ns.FillOwned(which, exact + 1) end)
			return
		end
	end
	if S.queue and not S.queue.finished then ns.Print("Replaced the previous shopping list.") end
	if left > 0 then ns.Print("|cffffff00%d of your crates left out:|r no bundle priced, or above your level.", left) end
	local oneKind = type(which) == "table" and next(which, next(which)) == nil
	local title = oneKind and ("Fill %d x %s"):format(#units, units[1].crate.short)
		or ("Fill %d of my crates (%d Favor)"):format(#units, plan.favor)
	if ns.StartQueue(plan, title) then
		if type(which) == "table" then for id in pairs(which) do ns.SetSell(id, false) end end -- filled, so not sold
		S.ticked = {}
	end
	PrintFromBank(plan)
	ns.PrintCrafts(plan)
	ns.offset = 0
end

function ns.PlanGoal(n, exact)
	if not n or n <= 0 then
		ns.Print("Enter how much Merchant's Favor you need, e.g. /crates goal 200")
		return
	end
	n = math.floor(n)
	if QueueBusy() then return end
	if not ns.db.lastScan and not next(ns.db.book) then
		ns.Print("No prices yet: open the auction house and press Scan first.")
		return
	end
	if WaitForScan(function() ns.PlanGoal(n, exact) end) then return end
	ns.db.goal = n
	local plan = ns.PlanFavor(n, ns.db.useBags)
	if #plan.units == 0 then
		ns.Print("No crate can be filled from the current prices (none listed, or all above your level). Scan again later.")
		return
	end
	-- read exact prices for what the plan buys, then plan again (the plan can change when an
	-- estimate turns out dearer); a few rounds at most
	exact = exact or 0
	if S.ahOpen and exact < 4 then
		local est = EstimatedBuys(plan)
		if #est > 0 then
			if exact == 0 then ns.Print("Reading exact prices for the plan...") end
			ns.StartRefine(est, function() ns.PlanGoal(n, exact + 1) end)
			return
		end
	end
	if plan.short then
		ns.Print("|cffff4444Only %d of %d Favor can be bought|r from what is listed (%d crates for %s).", plan.favor, n, #plan.units, ns.CoinsFull(plan.cost))
	else
		ns.Print("Cheapest way to %d Favor: %d crate%s worth %d Favor for %s (%s per Favor):", n, #plan.units,
			#plan.units == 1 and "" or "s", plan.favor, ns.CoinsFull(plan.cost), ns.CoinsFull(plan.cost / math.max(1, plan.favor)))
		if plan.kept > 0 then
			ns.Print("  It also uses items you own worth %s: %s per Favor with those counted.", ns.CoinsFull(plan.kept), ns.CoinsFull((plan.cost + plan.kept) / math.max(1, plan.favor)))
		end
	end
	for _, g in ipairs(plan.groups) do
		ns.Print("  %dx %s with %d %s each%s: %s", g.count, g.crate.short, g.fill.qty, ns.ItemName(g.fill.item), g.fill.recipe and (" " .. ns.CRAFT_TAG) or "", ns.CoinsFull(g.cost))
	end
	ns.StartQueue(plan, ("Goal: %d Favor"):format(n))
	PrintFromBank(plan)
	ns.PrintCrafts(plan)
	ns.offset = 0
end

-------------------------------------------------------------------------------
-- Driver
-------------------------------------------------------------------------------

local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function()
	if ns.paused then return end
	if not ns.db then return end
	if S.ahOpen and ns.Awake() then -- asleep (S20): nothing goes to the auction house with the window closed
		ns.SettleEmptyAnswer()
		ns.BuyPump()
		ns.ScanPump()
	end
	ns.DrawIfDirty()
end)

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

local handlers = {}

function handlers.ADDON_LOADED(name)
	if name ~= ADDON_NAME then return end
	CheapCratesDB = CheapCratesDB or {}
	local db = CheapCratesDB
	for k, v in pairs(ns.DEFAULTS) do
		if db[k] == nil then
			if type(v) == "table" then db[k] = {} else db[k] = v end
		end
	end
	-- settings migrations
	if (db.settingsVersion or 1) < 2 then
		db.autoShow = false -- the window no longer opens with the auction house (minimap button instead)
		db.settingsVersion = 2
	end
	if (db.settingsVersion or 1) < 3 then
		db.tolerance = nil -- any price above the estimate now asks first (the 5% tolerance is gone)
		db.settingsVersion = 3
	end
	if (db.settingsVersion or 1) < 4 then
		db.stackCheck = nil -- bundles of several stacks are fine: the stack check is gone
		db.settingsVersion = 4
	end
	ns.db = db
	ns.paused = db.paused and true or false
	ns.MinimapInit()
	ns.ApplyCollapsed()
	if ns.InitOptions then ns.InitOptions() end
	ns.UpdateUI(true)
end

function handlers.PLAYER_ENTERING_WORLD()
	if ns.paused then
		ns.Say("is paused: nothing runs until Pause is unticked (the minimap button opens the settings; /crates pause off).")
	end
end

function handlers.PLAYER_LOGIN()
	-- warm the item cache: names, stack sizes and item levels (for auction keys)
	if C_Item and C_Item.RequestLoadItemDataByID then
		for _, id in ipairs(ns.ALL_ITEMS) do C_Item.RequestLoadItemDataByID(id) end
	end
end

function handlers.AUCTION_HOUSE_SHOW()
	S.ahOpen = true
	S.boughtAuctions = {}
	S.commodityAsked = nil
	for _, r in pairs(ns.R) do r.freshAt = nil; r.awaiting = nil; r.emptyAt = nil end
	if S.queue and not S.queue.finished then
		local st = ns.CurrentStep()
		if st and st.status ~= "done" then st.status = "pending" end
	end
	-- with the window closed the addon stays asleep and quiet (S20); the minimap tooltip shows a list in progress
	if ns.db.autoShow then ns.Show() end
	ns.ApplyWheelBinding()
	ns.UpdateUI(true)
end

function handlers.AUCTION_HOUSE_CLOSED()
	S.ahOpen = false
	if S.scan then
		local sc = S.scan
		if sc.mode == "avg" then
			ns.Print("Auction house closed: scan stopped after %d sample%s.", sc.pass, sc.pass == 1 and "" or "s")
		else
			ns.Print("Auction house closed: scan stopped (%d items priced).", sc.done)
		end
		S.scan = nil
	end
	ns.HidePricePopup()
	S.pendingCommodity, S.pendingItem = nil, nil
	local st = ns.CurrentStep()
	if st and (st.status == "checking" or st.status == "buying" or st.status == "ready") then st.status = "pending" end
	ns.ApplyWheelBinding()
	ns.UpdateUI(true)
end

-- the tabs added in 0.10.0 are not saved as the open one: an older build cannot draw them after a roll back
function handlers.PLAYER_LOGOUT()
	if ns.db and (ns.db.view == "own" or ns.db.view == "craft") then ns.db.view = "bags" end
end
function handlers.TRADE_SKILL_SHOW() ns.OnTradeSkill(true) end
function handlers.TRADE_SKILL_CLOSE() ns.OnTradeSkill(false) end
function handlers.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID) ns.OnCastDone(unit, spellID) end
function handlers.PLAYER_REGEN_ENABLED() ns.ApplyWheelBinding() end
function handlers.BAG_UPDATE_DELAYED() ns.UpdateUI() end
function handlers.BANKFRAME_OPENED() ns.UpdateUI() end
function handlers.BANKFRAME_CLOSED() ns.UpdateUI() end
function handlers.PLAYERBANKSLOTS_CHANGED() ns.UpdateUI() end
function handlers.CURRENCY_DISPLAY_UPDATE() ns.UpdateUI() end
function handlers.PLAYER_LEVEL_UP() ns.UpdateUI() end
function handlers.GET_ITEM_INFO_RECEIVED() ns.UpdateUI() end
function handlers.ITEM_KEY_ITEM_INFO_RECEIVED() ns.UpdateUI() end

-- search results
function handlers.COMMODITY_SEARCH_RESULTS_UPDATED(itemID) ns.OnCommodityResults(itemID) end
function handlers.COMMODITY_SEARCH_RESULTS_ADDED(itemID) ns.OnCommodityResults(itemID) end
function handlers.COMMODITY_SEARCH_RESULTS_RECEIVED() ns.OnCommodityReceived() end
function handlers.ITEM_SEARCH_RESULTS_UPDATED(itemKey) ns.OnItemResults(itemKey) end
function handlers.ITEM_SEARCH_RESULTS_ADDED(itemKey) ns.OnItemResults(itemKey) end
function handlers.AUCTION_HOUSE_BROWSE_RESULTS_UPDATED() ns.OnBrowseResults() end
function handlers.AUCTION_HOUSE_BROWSE_RESULTS_ADDED() ns.OnBrowseResults() end

-- throttle: send the next request the moment the gate opens
function handlers.AUCTION_HOUSE_THROTTLED_SYSTEM_READY()
	ns.BuyPump()
	ns.ScanPump()
end
function handlers.AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED()
	-- the request was thrown away: ask again
	local sc = S.scan
	if sc then
		if sc.batch then sc.batch.sent = false end
		if sc.inflight then sc.inflight.t = -math.huge end
	end
	local st = ns.CurrentStep()
	if st and st.status == "checking" then st.status = "pending" end
	-- a dropped purchase request: nothing was bought, the next press can try again
	if st and st.status == "buying" and (S.pendingCommodity or S.pendingItem) and GetTime() - (st.buyAt or 0) < 1 then
		if S.pendingItem then S.boughtAuctions[S.pendingItem.auctionID] = nil end
		S.pendingCommodity, S.pendingItem = nil, nil
		st.status = "ready"
		ns.Print("The auction house dropped that purchase request (too many requests); press BUY again.")
	end
	ns.UpdateUI(true)
end

-- purchases
function handlers.COMMODITY_PRICE_UPDATED(unitPrice, totalPrice) ns.OnPriceQuote(unitPrice, totalPrice) end
function handlers.COMMODITY_PRICE_UNAVAILABLE() ns.OnPriceUnavailable() end
function handlers.COMMODITY_PURCHASE_SUCCEEDED() ns.OnCommodityBought() end
function handlers.COMMODITY_PURCHASE_FAILED() ns.OnCommodityFailed() end
function handlers.AUCTION_HOUSE_PURCHASE_COMPLETED(auctionID) ns.OnItemBought(auctionID) end
function handlers.AUCTION_HOUSE_SHOW_ERROR(err) ns.OnAuctionError(err) end
function handlers.SKILL_LINES_CHANGED() ns.RefreshProfessions(); ns.UpdateUI() end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
	if ns.paused and not ns.PAUSE_OK[event] then return end
	local h = handlers[event]
	if h then h(...) end
end)
for event in pairs(handlers) do
	-- an event this client does not know must not stop the addon from loading
	pcall(ev.RegisterEvent, ev, event)
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------

local function OnOff(v) return v == "on" or v == "1" or v == "true" or v == "yes" end

-- /crates craft: show what crafting is doing, switch it, or override a profession
function ns.CraftCommand(rest)
	local db = ns.db
	local word, state = rest:lower():match("^(%S*)%s*(%S*)")
	if word == "on" or word == "off" then
		db.useCrafting = word == "on"
	elseif word ~= "" then
		local prof
		for _, p in ipairs(ns.CRAFT_PROFESSIONS) do if p:lower() == word then prof = p end end
		if not prof or (state ~= "on" and state ~= "off" and state ~= "auto") then
			ns.Print("Usage: /crates craft on|off   or   /crates craft <%s> on|off|auto", table.concat(ns.CRAFT_PROFESSIONS, "|"):lower())
			return
		end
		db.craftProf[prof] = state ~= "auto" and state or nil
	end
	ns.RefreshProfessions()
	ns.Print("Crafting is %s. A bundle you can craft from base materials is priced that way when it is cheaper.", db.useCrafting == false and "|cffff4444off|r" or "|cff00ff00on|r")
	for _, p in ipairs(ns.CRAFT_PROFESSIONS) do
		local o = db.craftProf[p]
		local has = ns.KnowsProfession(p)
		ns.Print("  %s: %s%s", p, has and "|cff00ff00used|r" or "|cff888888not used|r", o and (" (set by you: " .. o .. ")") or (has and " (found on your character)" or " (not found on your character; /crates craft " .. p:lower() .. " on forces it)"))
	end
	ns.UpdateUI(true)
end

local function Help()
	ns.Print("Commands (/crates or /cheapcrates):")
	ns.Print("  /crates  open or close the window")
	ns.Print("  /crates settings  open or close the settings (also the cog by the X, and Options > AddOns)")
	ns.Print("  /crates pause [on|off]  pause the whole addon (now %s)", ns.paused and "paused" or "running")
	ns.Print("  /crates windows minimize | expand | close  every open window down to its title bar, back, or closed")
	ns.Print("  /crates version  the version you are running")
	ns.Print("  /crates scan  average the prices of every crate and material over %d seconds, ignoring outliers", ns.AVG_WINDOW)
	ns.Print("  /crates scan full  every listing of every item (about a minute; also shift-click Scan)")
	ns.Print("  /crates goal <favor>  cheapest way to that much Merchant's Favor, as a shopping list")
	ns.Print("  /crates mine  the crates you own: fill each one, or sell it and get the Favor another way?")
	ns.Print("  /crates fill [worth]  shopping list that fills every crate you own (worth: only where filling beats selling)")
	ns.Print("  /crates top [n]  the n cheapest crates per Favor in chat")
	ns.Print("  /crates buy  press BUY (same as the button / key binding)")
	ns.Print("  /crates skip | cancel  skip the current item / drop the shopping list")
	ns.Print("  /crates bags on|off  count crates and materials you already own (also a tick box)")
	ns.Print("  /crates bank on|off  include your bank in what you own (now %s)", ns.db.useBank == false and "off" or "on")
	ns.Print("  /crates wheel on|off  mouse wheel presses BUY while a shopping list is active")
	ns.Print("  /crates favor <tier> <raw|crafted> <n> | favor reset  set the Favor a crate pays")
	ns.Print("  /crates levels on|off  leave out crates above your level (now %s)", ns.db.respectLevel and "on" or "off")
	ns.Print("  /crates craft [on|off | <profession> on|off|auto]  price bolts and bars you could craft (now %s)", ns.db.useCrafting == false and "off" or "on")
	ns.Print("  /crates key <KEY>  bind the BUY key, e.g. /crates key F10")
	ns.Print("  /crates minimap on|off  show or hide the minimap button")
	ns.Print("  /crates autoshow on|off  open the window when the auction house opens (now %s)", ns.db.autoShow and "on" or "off")
	ns.Print("  /crates reset  put the window back next to the auction house")
end

local function Top(n)
	local list = ns.Combos()
	local best = {}
	for _, r in ipairs(list) do if r.eligible and r.bestOfCrate then best[#best + 1] = r end end
	table.sort(best, function(a, b) return a.per < b.per end)
	if #best == 0 then ns.Print("No prices yet: press Scan at the auction house."); return end
	ns.Print("Cheapest crates per Merchant's Favor (prices from %s ago):", ns.Age(ns.db.lastScan))
	for i = 1, math.min(n, #best) do
		local r = best[i]
		ns.Print("  %d. %s + %d %s%s: %s for %d Favor = %s each", i, r.crate.short, r.fill.qty, ns.ItemName(r.fill.item), r.via == "craft" and (" " .. ns.CRAFT_TAG) or "",
			ns.CoinsFull(r.total), r.favor, ns.CoinsFull(r.per))
	end
end

local TIER_ALIASES = { apprentice = "Apprentice", journeyman = "Journeyman", expert = "Expert", artisan = "Artisan" }
local KIND_ALIASES = { raw = "gathered", gathered = "gathered", crafted = "crafted" }

SLASH_CHEAPCRATES1 = "/crates"
SLASH_CHEAPCRATES2 = "/cheapcrates"
local Slash
SlashCmdList.CHEAPCRATES = function(msg) ns.Ask(Slash, msg) end -- the player asked: lines answer even while asleep

local PAUSED_OK_WORDS = { pause = true, settings = true, options = true, config = true, help = true, ["?"] = true, version = true }

Slash = function(msg)
	if not ns.db then return end
	msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	local db = ns.db
	if ns.paused and not PAUSED_OK_WORDS[cmd] then
		if cmd == "" then ns.ShowSettings(); return end
		ns.Print("paused. /crates pause off (or untick Pause in the settings) resumes it.")
		return
	end
	if cmd == "pause" then
		ns.PauseCommand(rest)
	elseif cmd == "settings" or cmd == "options" or cmd == "config" then
		ns.ToggleSettings()
	elseif cmd == "version" then
		ns.Print("version %s", ns.Version() or "?")
	elseif cmd == "windows" then
		local a = rest:lower()
		if a == "minimize" or a == "min" then ns.MinimizeAll(false)
		elseif a == "expand" then ns.MinimizeAll(true)
		elseif a == "close" then ns.CloseAll()
		else ns.Print("Usage: /crates windows minimize | expand | close") end
	elseif cmd == "" or cmd == "show" or cmd == "toggle" then
		if cmd == "show" then ns.Show() else ns.Toggle() end
	elseif cmd == "hide" then
		ns.Hide()
	elseif cmd == "help" or cmd == "?" then
		Help()
	elseif cmd == "scan" then
		if S.scan then ns.StopScan() else ns.StartScan(rest:lower() == "full" and "full" or "avg") end
	elseif cmd == "stop" then
		ns.StopScan()
	elseif cmd == "goal" or cmd == "plan" then
		ns.PlanGoal(tonumber(rest))
		if CheapCratesGoalEdit and tonumber(rest) then CheapCratesGoalEdit:SetText(tostring(math.floor(tonumber(rest)))) end
	elseif cmd == "mine" then
		db.view, ns.offset = "own", 0
		ns.Show()
	elseif cmd == "fill" then
		ns.FillOwned(rest:lower() == "worth" and "worth" or "all")
	elseif cmd == "top" then
		Top(tonumber(rest) or 5)
	elseif cmd == "buy" then
		ns.Press("key")
	elseif cmd == "skip" then
		ns.SkipStep()
	elseif cmd == "cancel" then
		ns.CancelQueue()
	elseif cmd == "bags" then
		db.useBags = OnOff(rest:lower())
		ns.Print("Counting what you own %s.", db.useBags and "on" or "off")
		ns.UpdateUI(true)
	elseif cmd == "bank" then
		db.useBank = OnOff(rest:lower())
		ns.Print("Your bank %s what you own for prices and plans.", db.useBank and "counts toward" or "no longer counts toward")
		ns.UpdateUI(true)
	elseif cmd == "wheel" then
		ns.SetWheel(OnOff(rest:lower()))
	elseif cmd == "favor" then
		local a, b, c = rest:match("^(%S+)%s*(%S*)%s*(%S*)$")
		if a and a:lower() == "reset" then
			db.favor = {}
			ns.Print("Favor values reset to the defaults.")
		else
			local tier = a and TIER_ALIASES[a:lower()]
			local kind = b and KIND_ALIASES[b:lower()]
			local n = tonumber(c)
			if not (tier and kind and n and n >= 0) then
				ns.Print("Usage: /crates favor <apprentice|journeyman|expert|artisan> <raw|crafted> <amount>   or   /crates favor reset")
				for _, t in ipairs({ "Apprentice", "Journeyman", "Expert", "Artisan" }) do
					local g = ns.FavorFor({ tier = t, kind = "gathered" })
					local cr = ns.FavorFor({ tier = t, kind = "crafted" })
					ns.Print("  %s: raw %d, crafted %d%s", t, g, cr, ns.FAVOR_ESTIMATED[t] and not db.favor[t .. ":gathered"] and " (estimated)" or "")
				end
				return
			end
			db.favor[tier .. ":" .. kind] = n
			ns.Print("%s %s crates now count as %d Favor.", tier, kind == "gathered" and "raw" or "crafted", n)
		end
		ns.UpdateUI(true)
	elseif cmd == "levels" then
		db.respectLevel = OnOff(rest:lower())
		ns.Print("Crates above your level are %s.", db.respectLevel and "left out of plans" or "included")
		ns.UpdateUI(true)
	elseif cmd == "craft" then
		ns.CraftCommand(rest)
	elseif cmd == "key" then
		local key = rest:upper()
		if key == "" then ns.Print("Usage: /crates key F10"); return end
		if InCombatLockdown and InCombatLockdown() then ns.Print("Not in combat."); return end
		if SetBinding(key, "CHEAPCRATES_BUY") then
			if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
			ns.Print("%s now presses BUY.", key)
		else
			ns.Print("Could not bind %s.", key)
		end
	elseif cmd == "minimap" then
		ns.SetMinimapShown(rest == "" and ns.db.minimap.hide or OnOff(rest:lower()))
	elseif cmd == "autoshow" then
		db.autoShow = OnOff(rest:lower())
		ns.Print("The window %s when the auction house opens.", db.autoShow and "opens by itself" or "stays closed")
	elseif cmd == "reset" then
		db.pos = nil
		ns.Show()
	else
		Help()
	end
end

BINDING_HEADER_CHEAPCRATES = "Cheap Crates"
BINDING_NAME_CHEAPCRATES_BUY = "Cheap Crates: BUY next item on the shopping list"
BINDING_NAME_CHEAPCRATES_TOGGLE = "Cheap Crates: open / close the window"
