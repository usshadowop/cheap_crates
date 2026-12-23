--[[
	Cheap Crates - settings, helpers and the pricing engine.

	Pricing model. Every item (crate or fill material) has a "ladder": the units you already
	own (when "Use bags + bank" is ticked) come first at no cost, then the auction house
	listings from cheapest to dearest. Buying N units costs the next N rungs of the ladder.
	Commodities (stackable goods) are bought by the unit, so a partial row costs only the units
	taken; non-stackable auctions are whole lots, so touching a lot costs its full buyout.

	A "combo" is one crate plus one of its fill bundles. Its cost is the crate's first rung plus
	the bundle's first N rungs; cost per Favor = cost / Favor the sealed crate pays.

	Actual cost (combo.actual) is the same combo with what you own priced at the lowest auction
	house price instead of free: a bundle in your bank costs nothing to use, but if it would sell
	for 5 gold, using it really costs 5 gold. Units you still have to buy are priced as before.

	The Favor goal planner (ns.PlanFavor) finds the cheapest mix of crates and bundles worth at
	least the goal: a cost curve per crate (n crates filled with the n cheapest bundles across
	its options), then a knapsack over the crates. Buying deeper into a price ladder makes that
	crate dearer, so big goals spread across crate types on their own. It compares actual costs:
	what you own counts at its lowest auction house price, not free.
]]

local ADDON_NAME, ns = ...

local CC = {}
ns.CC = CC
_G.CheapCrates = CC
CC.ns = ns

ns.ADDON_NAME = ADDON_NAME

-- the version from CheapCrates.toc (one place to bump), or nil if the client does not say
function ns.Version()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local v = get and get(ADDON_NAME, "Version")
	if type(v) == "string" and v ~= "" then return v end
	return nil
end

ns.DEFAULTS = {
	book = {},           -- itemID -> { t, commodity, est, listed, rows = { {unit, qty, buyout?, auctionID?} } }
	lastScan = nil,      -- time() of the last completed scan
	useBags = true,      -- count crates and materials you already own (the "Use bags + bank" tick box)
	useBank = true,      -- ...including your bank (/crates bank off: bags only)
	useCrafting = true,  -- price bundles you could craft from base materials (needs the profession)
	craftProf = {},      -- per profession override: ["Tailoring"] = "on" | "off" (nothing = ask the client)
	bestOnly = false,    -- crates view: only the cheapest bundle of each crate
	wheel = true,        -- mouse wheel presses BUY while a shopping list is active at the auction house
	favor = {},          -- overrides: ["Artisan:crafted"] = 40
	respectLevel = true, -- leave out crates above your level
	sortKey = "per",
	sortDesc = false,
	goal = nil,
	history = {},
	craftJobs = {},      -- what is left to craft: { { item, left }, ... } (Craft.lua)
	pos = nil,
	autoShow = false,    -- open by itself when the auction house opens (/crates autoshow on)
	minimap = {},        -- minimap button: { hide = bool, angle = degrees }
	view = "crates",
	paused = false,      -- the Pause switch: the whole addon off until unticked (Pause.lua)
	collapsed = {},      -- window name -> true while minimized to its title bar
	settingsPos = nil,   -- where the settings window was dragged to
}

ns.S = {
	ahOpen = false,
	scan = nil,          -- scan in progress (Scan.lua)
	queue = nil,         -- shopping list (Buy.lua)
	pendingCommodity = nil,
	pendingItem = nil,
	boughtAuctions = {},
	ticked = {},         -- My crates tab: crate ID -> true while its box is ticked
	lastSend = 0,
}
ns.R = {} -- per-item runtime: { key, keyConfirmed, isCommodity, freshAt, awaiting }

function ns.RT(itemID)
	local r = ns.R[itemID]
	if not r then
		r = {}
		ns.R[itemID] = r
	end
	return r
end

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

-- Asleep (S20 in wow_addon_notes): with the main window closed the addon sends nothing to the auction
-- house and says nothing in chat on its own. A collapsed window is still open; the settings window does
-- not count. ns.Print stays quiet while asleep unless the line answers the player (inside ns.Ask: a slash
-- command or an option changed); ns.Say always speaks.
ns.asking = 0
function ns.Awake()
	return not ns.paused and ns.frame ~= nil and ns.frame:IsShown() and true or false
end

function ns.Ask(fn, ...)
	ns.asking = ns.asking + 1
	local ok, err = pcall(fn, ...)
	ns.asking = ns.asking - 1
	if not ok then error(err, 0) end
end

function ns.Say(fmt, ...)
	local msg = select("#", ...) > 0 and fmt:format(...) or fmt
	local cf = DEFAULT_CHAT_FRAME or ChatFrame1
	if cf then cf:AddMessage("|cff33ff99CheapCrates|r: " .. msg) end
end

function ns.Print(fmt, ...)
	if ns.asking == 0 and not ns.Awake() then return end
	ns.Say(fmt, ...)
end

function ns.IsSecret(v)
	return issecretvalue and issecretvalue(v) or false
end
local IsSecret = ns.IsSecret

local GOLD, SILVER, COPPER = "|cffffd700g|r", "|cffc7c7cfs|r", "|cffeda55fc|r"

-- compact coins: "12g 34s", "5s 20c", "45c" (copper is dropped above 1 gold)
function ns.Coins(c)
	if c == nil then return "-" end
	if IsSecret(c) then return "?" end
	c = math.floor(c + 0.5)
	local neg = c < 0
	if neg then c = -c end
	local g, s, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out
	if g > 0 then
		out = s > 0 and ("%d%s %d%s"):format(g, GOLD, s, SILVER) or (g .. GOLD)
	elseif s > 0 then
		out = cu > 0 and ("%d%s %d%s"):format(s, SILVER, cu, COPPER) or (s .. SILVER)
	else
		out = cu .. COPPER
	end
	return neg and ("-" .. out) or out
end

-- full precision, for tooltips and chat
function ns.CoinsFull(c)
	if c == nil then return "-" end
	if IsSecret(c) then return "?" end
	c = math.floor(c + 0.5)
	local g, s, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. GOLD end
	if s > 0 or g > 0 then parts[#parts + 1] = s .. SILVER end
	parts[#parts + 1] = cu .. COPPER
	return table.concat(parts, " ")
end

-- plain text (no colour codes), for status lines that get long
function ns.CoinsPlain(c)
	if c == nil then return "-" end
	if IsSecret(c) then return "?" end
	c = math.floor(c + 0.5)
	local g, s, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	if g > 0 then return ("%dg %ds %dc"):format(g, s, cu) end
	if s > 0 then return ("%ds %dc"):format(s, cu) end
	return cu .. "c"
end

local function ItemInfo(id)
	if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
	if GetItemInfo then return GetItemInfo(id) end
end
ns.ItemInfo = ItemInfo

function ns.ItemName(id)
	local name = ItemInfo(id)
	if type(name) == "string" and name ~= "" and not IsSecret(name) then return name end
	return ns.ITEM_NAMES[id] or ("item " .. tostring(id))
end

-- units of an item in your bags (bank not included)
local function Count(id, withBank)
	local n
	if C_Item and C_Item.GetItemCount then
		-- (item, includeBank, includeUses, includeReagentBank, includeAccountBank)
		n = C_Item.GetItemCount(id, withBank, false, withBank, withBank)
	elseif GetItemCount then
		n = GetItemCount(id, withBank)
	end
	if type(n) ~= "number" or IsSecret(n) then return 0 end
	return n
end

-- units of an item in your bags
function ns.BagCount(id) return Count(id, false) end

-- units in your bags, units in your bank
function ns.ItemCounts(id)
	local bags = Count(id, false)
	return bags, math.max(0, Count(id, true) - bags)
end

-- units you own for pricing and plans: bags, plus bank unless /crates bank off
function ns.OwnedCount(id)
	local bags, bank = ns.ItemCounts(id)
	if ns.db and ns.db.useBank == false then return bags end
	return bags + bank
end

-- What your bags and bank hold for each bundle of a crate: the finished items, plus (with the
-- profession) what you could craft from the base materials you own. A material is used for one
-- bundle of the crate only. Returns { {fill, have, bags, bank, n, nBags, craft, crafts, short} },
-- only for bundles you own something toward; n = bundles you can fill (nBags: from your bags alone),
-- craft = some of them have to be crafted first, short = units still missing for the next bundle.
function ns.FillStock(crate)
	local parts = {}
	local poolAll, poolBags = {}, {}
	local function pool(p, id, withBank)
		if p[id] == nil then
			local b, k = ns.ItemCounts(id)
			p[id] = withBank and (b + k) or b
		end
		return p[id]
	end
	for _, o in ipairs(crate.fills) do
		local bags, bank = ns.ItemCounts(o.item)
		local have = bags + bank
		local r = ns.CraftRecipe(o.item)
		local n, nBags, crafts = math.floor(have / o.qty), math.floor(bags / o.qty), 0
		local extra = 0
		if r then
			-- crafted units fill what the finished ones leave over
			local function craftable(p, withBank)
				local c = math.huge
				for _, m in ipairs(r.mats) do c = math.min(c, math.floor(pool(p, m.item, withBank) / m.qty)) end
				return c == math.huge and 0 or c
			end
			local restAll, restBags = have - n * o.qty, bags - nBags * o.qty
			local possible = craftable(poolAll, true)
			local more = math.floor((restAll + possible * r.yield) / o.qty)
			if more > 0 then
				crafts = math.ceil((more * o.qty - restAll) / r.yield)
				for _, m in ipairs(r.mats) do poolAll[m.item] = pool(poolAll, m.item, true) - crafts * m.qty end
				n = n + more
			end
			extra = possible * r.yield
			local possibleBags = craftable(poolBags, false)
			local moreBags = math.floor((restBags + possibleBags * r.yield) / o.qty)
			if moreBags > 0 then
				local craftsBags = math.ceil((moreBags * o.qty - restBags) / r.yield)
				for _, m in ipairs(r.mats) do poolBags[m.item] = pool(poolBags, m.item, false) - craftsBags * m.qty end
				nBags = nBags + moreBags
			end
		end
		if have > 0 or n > 0 or extra > 0 then
			parts[#parts + 1] = { fill = o, have = have, bags = bags, bank = bank, n = n, nBags = nBags,
				craft = crafts > 0, crafts = crafts, extra = extra, recipe = r }
		end
	end
	return parts
end

-- how many crates of this kind the fill materials in your bags and bank can fill (any of its
-- bundles; a bundle may be several stacks, the crate takes the whole quantity)
function ns.OwnedBundles(crate)
	local total, fromBags = 0, 0
	for _, p in ipairs(ns.FillStock(crate)) do
		total = total + p.n
		fromBags = fromBags + p.nBags
	end
	return total, fromBags
end

function ns.PlayerLevel()
	local lvl = UnitLevel and UnitLevel("player")
	if type(lvl) ~= "number" or IsSecret(lvl) then return 999 end
	return lvl
end

function ns.CurrentFavor()
	if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
		local info = C_CurrencyInfo.GetCurrencyInfo(ns.CURRENCY_ID)
		if info and type(info.quantity) == "number" and not IsSecret(info.quantity) then return info.quantity end
	end
	return nil
end

function ns.FavorFor(crate)
	local db = ns.db
	local key = crate.tier .. ":" .. crate.kind
	local v = db and db.favor and db.favor[key]
	if type(v) == "number" then return v end
	return ns.DEFAULT_FAVOR[crate.tier][crate.kind]
end

function ns.FavorIsEstimate(crate)
	local db = ns.db
	if db and db.favor and db.favor[crate.tier .. ":" .. crate.kind] then return false end
	return ns.FAVOR_ESTIMATED[crate.tier] or false
end

function ns.LevelBlocked(crate)
	return ns.db.respectLevel and ns.PlayerLevel() < (crate.level or 0)
end

-------------------------------------------------------------------------------
-- Crafting: a bundle of a crafted item (bolts, bars) can also be made from base materials
-------------------------------------------------------------------------------

-- the professions the client reports (lower case names), asked again every 20 s
function ns.RefreshProfessions()
	local known = {}
	local function add(name)
		if type(name) == "string" and name ~= "" and not IsSecret(name) then known[name:lower()] = true end
	end
	if GetProfessions and GetProfessionInfo then
		pcall(function()
			local a, b, c, d, e, f = GetProfessions()
			for _, idx in pairs({ a, b, c, d, e, f }) do add((GetProfessionInfo(idx))) end
		end)
	end
	if GetNumSkillLines and GetSkillLineInfo then
		pcall(function()
			for i = 1, GetNumSkillLines() do
				local name, header = GetSkillLineInfo(i)
				if not header then add(name) end
			end
		end)
	end
	ns.profs, ns.profsAt = known, GetTime and GetTime() or 0
	return known
end

-- do you have this profession? An override from /crates craft wins over what the client says
function ns.KnowsProfession(prof)
	local o = ns.db and ns.db.craftProf and ns.db.craftProf[prof]
	if o == "on" then return true elseif o == "off" then return false end
	if not ns.profs or (GetTime and GetTime() - (ns.profsAt or 0) > 20) then ns.RefreshProfessions() end
	return ns.profs[prof:lower()] == true
end

-- the recipe for an item when you can use it: crafting is on and you have the profession
function ns.CraftRecipe(itemID)
	local r = ns.RECIPES[itemID]
	if not r or not ns.db or ns.db.useCrafting == false then return nil end
	if not ns.KnowsProfession(r.prof) then return nil end
	return r
end

-- the "craft" version of a bundle, or nil when it cannot be crafted. It is a fill like any other
-- ({ item, qty }) plus .recipe, so plans, the shopping list and the planner treat it the same.
function ns.CraftVariant(fill)
	local r = ns.CraftRecipe(fill.item)
	if not r then return nil end
	local v = fill.craftVariant
	if not v then
		v = { item = fill.item, qty = fill.qty, recipe = r, base = fill }
		fill.craftVariant = v
	end
	v.recipe = r
	return v
end

-- what one bundle takes from the ladders L(id) right now: { {item, qty}, ... }, crafts.
-- A direct bundle takes its own item. A crafted one takes the units of the item you still own
-- first, then the base materials for the rest (a whole number of crafts).
local function Takes(L, fill)
	local r = fill.recipe
	if not r then return { { item = fill.item, qty = fill.qty } }, 0 end
	local xl = L(fill.item)
	local own = math.max(0, math.min(fill.qty, xl.have - xl.pos))
	local crafts = math.ceil((fill.qty - own) / r.yield)
	local takes = {}
	if own > 0 then takes[#takes + 1] = { item = fill.item, qty = own } end
	if crafts > 0 then
		for _, m in ipairs(r.mats) do takes[#takes + 1] = { item = m.item, qty = m.qty * crafts } end
	end
	return takes, crafts
end

ns.Takes = Takes

-- cost of taking `takes` next from the ladders, nil when one of them cannot supply it
local function PeekTakes(L, takes)
	local total = 0
	for _, t in ipairs(takes) do
		local c = L(t.item):Peek(t.qty)
		if not c then return nil end
		total = total + c
	end
	return total
end

local function MoveTakes(L, takes, dir)
	for _, t in ipairs(takes) do
		local l = L(t.item)
		l.pos = l.pos + dir * t.qty
	end
end
ns.MoveTakes = MoveTakes

-------------------------------------------------------------------------------
-- Ladders
-------------------------------------------------------------------------------

local Ladder = {}
Ladder.__index = Ladder

-- have = free units (from bags) that come before the auction house listings
function ns.NewLadder(itemID, have)
	local b = ns.db.book[itemID]
	local rows = b and b.rows or {}
	local l = setmetatable({
		itemID = itemID,
		have = have or 0,
		rows = rows,
		lot = b ~= nil and b.commodity == false,
		est = b ~= nil and b.est or false,
		scanned = b ~= nil,
		pos = 0,
		starts = {},
	}, Ladder)
	local s = l.have
	for i, r in ipairs(rows) do
		l.starts[i] = s
		s = s + (r.qty or 1)
	end
	l.supply = s
	return l
end

-- cost of rungs (a, b]; nil when the ladder does not reach b
function Ladder:Cost(a, b)
	if b <= a then return 0 end
	if b > self.supply then return nil end
	-- your own units: free, or (in the planner) the sale you give up
	local cost = self.ownPrice and math.max(0, math.min(b, self.have) - a) * self.ownPrice or 0
	for i, r in ipairs(self.rows) do
		local s = self.starts[i]
		if s >= b then break end
		if self.lot then
			-- a lot is paid in full when its first unit is taken
			if s >= a then cost = cost + (r.buyout or r.unit * r.qty) end
		else
			local e = s + r.qty
			local lo, hi = math.max(a, s), math.min(b, e)
			if hi > lo then cost = cost + (hi - lo) * r.unit end
		end
	end
	return cost
end

function Ladder:Peek(q) return self:Cost(self.pos, self.pos + q) end

-- lowest listed price of one unit (what a unit of yours would sell for), nil when none is listed
function Ladder:Floor()
	local r = self.rows[1]
	return r and r.unit or nil
end

-- Actual cost of q units: the units you own are priced at the lowest auction house price (the
-- sale you give up by using them instead of selling them), the rest are bought as in Cost.
-- Returns actual, kept (the part of actual that is sales you give up), noPrice (you own units
-- but nothing is listed to price them at, so they count as 0); nil when it cannot be priced
-- (not enough listed, or you own units of an item that has not been scanned).
function Ladder:Actual(q)
	local own = math.min(q, self.have)
	local kept, noPrice = 0, false
	if own > 0 then
		local lowest = self:Floor()
		if lowest then
			kept = own * lowest
		elseif self.scanned then
			noPrice = true
		else
			return nil
		end
	end
	local buy = self:Cost(self.have, q)
	if not buy then return nil end
	return kept + buy, kept, noPrice
end

-- units the auction house must supply to reach position pos
function Ladder:ToBuy(pos)
	return math.max(0, (pos or self.pos) - self.have)
end

-------------------------------------------------------------------------------
-- Combos (crates view)
-------------------------------------------------------------------------------

-- why a combo cannot be priced: "unscanned" | "none" (none listed) | "short" (not enough listed)
local function Missing(l, q)
	if l.supply >= q then return nil end
	if not l.scanned then return "unscanned" end
	if l.supply - l.have <= 0 then return "none" end
	return "short"
end

-- prices a crafted bundle on fresh ladders (what you own counts as the settings say)
local function PriceCraft(v)
	local db = ns.db
	local cache = {}
	local function L(id)
		local l = cache[id]
		if not l then l = ns.NewLadder(id, db.useBags and ns.OwnedCount(id) or 0); cache[id] = l end
		return l
	end
	local takes, crafts = Takes(L, v)
	local info = { takes = takes, crafts = crafts, cost = 0, actual = 0, kept = 0, noPrice = false, est = false, inBags = true }
	for _, t in ipairs(takes) do
		local l = L(t.item)
		t.ladder = l
		local c = l:Cost(0, t.qty)
		local a, k, np = l:Actual(t.qty)
		info.cost = (info.cost and c) and (info.cost + c) or nil
		if info.actual and a then info.actual = info.actual + a; info.kept = info.kept + k else info.actual = nil end
		if np then info.noPrice = true end
		if l.est and (t.qty - l.have) > 1 then info.est = true end
		if ns.BagCount(t.item) < t.qty then info.inBags = false end
		if not c and not info.missing then info.missing = Missing(l, t.qty) end
	end
	return info
end

function ns.Combos()
	local db = ns.db
	local list = {}
	for _, c in ipairs(ns.CRATES) do
		local favor = ns.FavorFor(c)
		local cl = ns.NewLadder(c.id, db.useBags and ns.OwnedCount(c.id) or 0)
		local cc = cl:Cost(0, 1)
		local cAct, cKept, cNoPrice = cl:Actual(1)
		local ownedBundles, bagBundles = ns.OwnedBundles(c)
		local best
		for _, o in ipairs(c.fills) do
			local fl = ns.NewLadder(o.item, db.useBags and ns.OwnedCount(o.item) or 0)
			local fc = fl:Cost(0, o.qty)
			local fAct, fKept, fNoPrice = fl:Actual(o.qty)
			local fEst = fl.est and (o.qty - fl.have) > 1
			local fMissing = Missing(fl, o.qty)
			-- crafting it from base materials (only with the profession): used when it costs less
			local buyCost, via, craft = fc, nil, nil
			local cv = ns.CraftVariant(o)
			if cv then
				craft = PriceCraft(cv)
				if craft.crafts > 0 and craft.cost and (not fc or craft.cost < fc) then
					via, fc = "craft", craft.cost
					fAct, fKept, fNoPrice = craft.actual, craft.kept, craft.noPrice
					fEst, fMissing = craft.est, nil
				end
			end
			local row = {
				crate = c, fill = o, favor = favor,
				crateCost = cc, fillCost = fc,
				total = (cc and fc) and (cc + fc) or nil,
				-- actual cost: what you own counts at its lowest auction house price, not free;
				-- keptTotal = the part of it that is sales you give up by using your own items
				actual = (cAct and fAct) and (cAct + fAct) or nil,
				crateKept = cKept, fillKept = fKept,
				keptTotal = (cAct and fAct) and (cKept + fKept) or nil,
				crateNoPrice = cNoPrice, fillNoPrice = fNoPrice,
				crateLadder = cl, fillLadder = fl,
				crateMissing = Missing(cl, 1), fillMissing = fMissing,
				-- a key-pass price is exact for one unit (the crate) but only a floor for a bundle
				est = fEst,
				-- via = "craft": the cheapest way to get this bundle is to craft it (see craft.takes);
				-- buyCost is the price of buying it finished, craftFill is the fill a plan uses to craft
				via = via, craft = craft, craftFill = cv, buyCost = buyCost,
				levelBlocked = ns.LevelBlocked(c),
				favorEst = ns.FavorIsEstimate(c),
				ownedBundles = ownedBundles, bagBundles = bagBundles,
			}
			row.per = (row.total and favor > 0) and (row.total / favor) or nil
			row.actualPer = (row.actual and favor > 0) and (row.actual / favor) or nil
			row.eligible = row.per ~= nil and not row.levelBlocked
			list[#list + 1] = row
			if row.eligible and (not best or row.total < best.total) then best = row end
		end
		if best then best.bestOfCrate = true end
		-- no eligible bundle: still mark the cheapest priced one so "best only" shows the crate
		if not best then
			for _, row in ipairs(list) do
				if row.crate == c and row.total and (not best or row.total < best.total) then best = row end
			end
			if best then best.bestOfCrate = true end
			if not best then
				for _, row in ipairs(list) do
					if row.crate == c then row.bestOfCrate = true; break end
				end
			end
		end
	end
	local cheapest
	for _, row in ipairs(list) do
		if row.eligible and (not cheapest or row.per < cheapest.per) then cheapest = row end
	end
	if cheapest then cheapest.cheapest = true end
	return list
end

-------------------------------------------------------------------------------
-- What your bags and bank can fill (Bags & bank tab)
-------------------------------------------------------------------------------

-- Counts your bags AND bank. Filling needs the items on you, so canNow says how many your
-- bags alone can fill.
-- rows: one per crate you hold a crate or any fill material for
--   { crate, crates, cratesBank, bundles, bundlesBank, can, canNow, favor,
--     parts = { {fill, have, bags, bank, n, nBags, craft, crafts, extra} } (see FillStock),
--     spareCrates, spareBundles }
-- sum: { can, canNow, favor, spareCrates, spareBundles }
function ns.BagFill()
	local rows = {}
	local sum = { can = 0, canNow = 0, favor = 0, spareCrates = 0, spareBundles = 0 }
	for _, c in ipairs(ns.CRATES) do
		local cratesBags, cratesBank = ns.ItemCounts(c.id)
		local crates = cratesBags + cratesBank
		local bundles, bundlesBags = 0, 0
		local parts = ns.FillStock(c)
		for _, p in ipairs(parts) do
			bundles = bundles + p.n
			bundlesBags = bundlesBags + p.nBags
		end
		if crates > 0 or #parts > 0 then
			local levelBlocked = ns.LevelBlocked(c)
			local can = levelBlocked and 0 or math.min(crates, bundles)
			local canNow = levelBlocked and 0 or math.min(cratesBags, bundlesBags)
			local row = {
				crate = c, crates = crates, cratesBank = cratesBank, bundles = bundles, bundlesBank = bundles - bundlesBags,
				can = can, canNow = canNow, favor = can * ns.FavorFor(c), parts = parts,
				spareCrates = math.max(0, crates - bundles), spareBundles = math.max(0, bundles - crates),
				levelBlocked = levelBlocked,
			}
			rows[#rows + 1] = row
			sum.can = sum.can + can
			sum.canNow = sum.canNow + canNow
			sum.favor = sum.favor + row.favor
			sum.spareCrates = sum.spareCrates + row.spareCrates
			sum.spareBundles = sum.spareBundles + row.spareBundles
		end
	end
	table.sort(rows, function(a, b)
		if a.can ~= b.can then return a.can > b.can end
		if (a.crates + a.bundles) ~= (b.crates + b.bundles) then return (a.crates + a.bundles) > (b.crates + b.bundles) end
		return a.crate.name < b.crate.name
	end)
	return rows, sum
end

-------------------------------------------------------------------------------
-- Plans
-------------------------------------------------------------------------------

-- every combo the planner may use
local function Candidates()
	local out = {}
	for _, c in ipairs(ns.CRATES) do
		local favor = ns.FavorFor(c)
		if favor > 0 and not ns.LevelBlocked(c) then
			for _, o in ipairs(c.fills) do
				out[#out + 1] = { crate = c, fill = o, favor = favor }
				local cv = ns.CraftVariant(o)
				if cv then out[#out + 1] = { crate = c, fill = cv, favor = favor } end
			end
		end
	end
	return out
end

-- useBags: false = own nothing, true = what the settings count, "all" = bags and bank always
-- actual: your own units cost their lowest auction house price, as in the Actual column, instead of nothing
local function NewLadderSet(useBags, actual)
	local set, have, bags = {}, {}, {}
	local function L(id)
		local l = set[id]
		if not l then
			if useBags == "all" then
				local b, k = ns.ItemCounts(id)
				have[id] = b + k
			else
				have[id] = useBags and ns.OwnedCount(id) or 0
			end
			bags[id] = useBags and ns.BagCount(id) or 0
			l = ns.NewLadder(id, have[id])
			if actual then l.ownPrice = l:Floor() end -- none listed: no price, so free
			set[id] = l
		end
		return l
	end
	return L, set, have, bags
end
ns.NewLadderSet = NewLadderSet

-- replays the chosen units on fresh ladders: per-unit cost, groups, totals and purchase list
local function FinishPlan(units, useBags, target, short)
	local L, set, have, bags = NewLadderSet(useBags)
	local plan = { units = units, groups = {}, favor = 0, cost = 0, target = target, short = short, useBags = useBags, have = have, bags = bags, ladders = set }
	local byKey = {}
	plan.crafts = {}      -- crafts to do: { item, recipe, crafts, makes }
	local craftBy = {}
	for _, u in ipairs(units) do
		local cl = L(u.crate.id)
		local cc = cl:Cost(cl.pos, cl.pos + 1) or 0
		cl.pos = cl.pos + 1
		-- what the bundle takes: its own item, or (crafted) your finished units and the materials
		local takes, crafts = Takes(L, u.fill)
		local fc = 0
		for _, t in ipairs(takes) do
			local l = L(t.item)
			fc = fc + (l:Cost(l.pos, l.pos + t.qty) or 0)
			l.pos = l.pos + t.qty
		end
		u.takes, u.crafts = takes, crafts
		u.cost = cc + fc
		plan.favor = plan.favor + u.favor
		plan.cost = plan.cost + u.cost
		local k = u.crate.id .. ":" .. u.fill.item .. (u.fill.recipe and ":craft" or "")
		local g = byKey[k]
		if not g then
			g = { crate = u.crate, fill = u.fill, count = 0, favor = 0, cost = 0, items = {}, crafts = 0 }
			byKey[k] = g
			plan.groups[#plan.groups + 1] = g
		end
		g.count = g.count + 1
		g.favor = g.favor + u.favor
		g.cost = g.cost + u.cost
		g.crafts = g.crafts + crafts
		for _, t in ipairs(takes) do
			local known = false
			for _, id in ipairs(g.items) do if id == t.item then known = true end end
			if not known then g.items[#g.items + 1] = t.item end
		end
		if crafts > 0 then
			local e = craftBy[u.fill.item]
			if not e then
				e = { item = u.fill.item, recipe = u.fill.recipe, crafts = 0, makes = 0 }
				craftBy[u.fill.item] = e
				plan.crafts[#plan.crafts + 1] = e
			end
			e.crafts = e.crafts + crafts
			e.makes = e.makes + crafts * u.fill.recipe.yield
		end
	end
	-- what the plan uses of yours, at its lowest auction house price
	plan.kept = 0
	for _, l in pairs(set) do plan.kept = plan.kept + math.min(l.pos, l.have) * (l:Floor() or 0) end
	-- purchases: crates first (they are the scarce part), then fill materials
	plan.buys = {}
	plan.fromBank = {}
	local seen = {}
	local function add(id, isCrate)
		if seen[id] then return end
		seen[id] = true
		local l = set[id]
		local n = l:ToBuy()
		-- what the plan uses from your bank: anything owned beyond what your bags hold
		local fromBank = math.min(l.pos, l.have) - math.min(l.pos, bags[id] or 0)
		if fromBank > 0 then plan.fromBank[#plan.fromBank + 1] = { itemID = id, qty = fromBank } end
		if n > 0 then
			plan.buys[#plan.buys + 1] = { itemID = id, qty = n, budget = l:Cost(l.have, l.pos) or 0, isCrate = isCrate, have = l.have }
		end
	end
	for _, g in ipairs(plan.groups) do add(g.crate.id, true) end
	for _, g in ipairs(plan.groups) do
		for _, id in ipairs(g.items) do add(id, false) end
	end
	return plan
end
ns.FinishPlan = FinishPlan

-- one or more explicit combos (the Buy button on a crate row): units = { {crate, fill}, ... }
function ns.PlanUnits(list, useBags)
	local units = {}
	for _, u in ipairs(list) do
		for _ = 1, (u.count or 1) do
			units[#units + 1] = { crate = u.crate, fill = u.fill, favor = ns.FavorFor(u.crate) }
		end
	end
	local plan = FinishPlan(units, useBags, nil, false)
	-- an explicit combo the auction house cannot supply (a crate, a bundle or a crafting material)
	for _, l in pairs(plan.ladders) do
		if l.pos > l.supply then plan.short = true end
	end
	return plan
end

-- Greedy fallback (only for goals too large for the exact planner below): adds the combo with
-- the lowest cost per useful Favor at the ladders' current depth, then drops surplus crates.
local function GreedyPlan(target, useBags)
	local L = NewLadderSet(useBags, true)
	local cands = Candidates()
	local units, favor, remaining = {}, 0, target
	local guard = 0
	while remaining > 0 and guard < 4000 do
		guard = guard + 1
		local best, bestScore, bestTotal
		for _, k in ipairs(cands) do
			local cl = L(k.crate.id)
			local cc = cl:Peek(1)
			if cc then
				local fc = PeekTakes(L, (Takes(L, k.fill)))
				if fc then
					local total = cc + fc
					local score = total / math.min(k.favor, remaining)
					if not best or score < bestScore - 1e-9
						or (math.abs(score - bestScore) <= 1e-9 and total < bestTotal) then
						best, bestScore, bestTotal = k, score, total
					end
				end
			end
		end
		if not best then break end
		local cl = L(best.crate.id)
		cl.pos = cl.pos + 1
		local takes = Takes(L, best.fill)
		MoveTakes(L, takes, 1)
		units[#units + 1] = { crate = best.crate, fill = best.fill, favor = best.favor, takes = takes }
		favor = favor + best.favor
		remaining = remaining - best.favor
	end
	local short = remaining > 0

	-- drop crates the goal no longer needs, dearest first (the top rung of each ladder)
	local surplus = favor - target
	while surplus > 0 do
		local bestIdx, bestSave
		local tried = {}
		for i = #units, 1, -1 do
			local u = units[i]
			local k = u.crate.id .. ":" .. u.fill.item .. (u.fill.recipe and ":craft" or "")
			if not tried[k] and u.favor <= surplus then
				tried[k] = true
				local cl = L(u.crate.id)
				local save = cl:Cost(cl.pos - 1, cl.pos) or 0
				for _, t in ipairs(u.takes) do
					local l = L(t.item)
					save = save + (l:Cost(l.pos - t.qty, l.pos) or 0)
				end
				if not bestSave or save > bestSave then bestIdx, bestSave = i, save end
			end
		end
		if not bestIdx then break end
		local u = table.remove(units, bestIdx)
		local cl = L(u.crate.id)
		cl.pos = cl.pos - 1
		MoveTakes(L, u.takes, -1)
		surplus = surplus - u.favor
	end

	return FinishPlan(units, useBags, target, short)
end
ns.GreedyPlan = GreedyPlan

local function gcd(a, b)
	while b ~= 0 do a, b = b, a % b end
	return a
end

-- The cheapest set of crates worth at least `target` Favor. What you own counts at its lowest auction house price
-- (the Act/Favor column), so your own materials are used only where that is still the cheapest way. Exact under the ladder model:
--  1. For each crate, the cost of n of them: the crate's first n rungs plus the n cheapest
--     bundles across its fill options (cheapest next bundle each time; every option's ladder
--     only gets dearer, so this is the cheapest way to fill n crates of that kind).
--  2. A knapsack over the crates: how many of each, to reach the goal for the least gold.
--     Favor is counted in steps of the common divisor of the crate values (5), so a goal of
--     500 Favor is 100 steps. Favor past the goal is worth nothing, so a single 10-Favor crate
--     beats two 5-Favor ones for a 7-Favor goal when it is cheaper.
-- If the goal cannot be reached from what is listed, the plan buys the most Favor available.
local DP_WORK_LIMIT = 4e6

function ns.PlanFavor(target, useBags)
	local groups, byCrate = {}, {}
	for _, k in ipairs(Candidates()) do
		local g = byCrate[k.crate.id]
		if not g then
			g = { crate = k.crate, favor = k.favor, fills = {} }
			byCrate[k.crate.id] = g
			groups[#groups + 1] = g
		end
		g.fills[#g.fills + 1] = k.fill
	end
	if #groups == 0 then return FinishPlan({}, useBags, target, true) end

	local step = 0
	for _, g in ipairs(groups) do step = gcd(step, g.favor) end
	local T = math.ceil(target / step)

	-- 1. cost curves (each crate on its own ladders: crates that share a material, like Linen for
	--    Textiles and for the bolts in Fabrics, are priced separately here; the plan itself is
	--    then replayed on shared ladders, so its real cost counts every material once)
	local work = 0
	for _, g in ipairs(groups) do
		local L = NewLadderSet(useBags, true)
		g.f = g.favor / step
		g.cost, g.choice = { [0] = 0 }, {}
		local cl = L(g.crate.id)
		local total = 0
		for n = 1, math.ceil(T / g.f) do
			local cc = cl:Cost(n - 1, n)
			if not cc then break end
			local bestFill, bestCost, bestTakes
			for _, o in ipairs(g.fills) do
				local takes = Takes(L, o)
				local fc = PeekTakes(L, takes)
				if fc and (not bestCost or fc < bestCost) then bestFill, bestCost, bestTakes = o, fc, takes end
			end
			if not bestFill then break end
			MoveTakes(L, bestTakes, 1)
			total = total + cc + bestCost
			g.cost[n], g.choice[n] = total, bestFill
		end
		g.maxN = #g.choice
		work = work + g.maxN * (T + 1)
	end
	if work > DP_WORK_LIMIT then return GreedyPlan(target, useBags) end

	-- 2. knapsack: best[s] = least gold for s Favor steps (s = T means "T or more")
	local INF = math.huge
	local best = { [0] = 0 }
	for s = 1, T do best[s] = INF end
	local picks = {}
	for gi, g in ipairs(groups) do
		local new, pick = {}, {}
		for s = 0, T do new[s] = best[s] end
		for s = 0, T do
			local b = best[s]
			if b < INF then
				for n = 1, g.maxN do
					local s2 = s + n * g.f
					if s2 > T then s2 = T end
					local c = b + g.cost[n]
					if c < new[s2] then
						new[s2] = c
						pick[s2] = { n = n, from = s }
					end
					if s2 == T then break end -- more crates only cost more
				end
			end
		end
		best, picks[gi] = new, pick
	end

	local final, short = T, false
	if best[T] == INF then
		short = true
		final = 0
		for s = T - 1, 1, -1 do
			if best[s] < INF then final = s; break end
		end
	end

	-- walk back through the choices: how many of each crate
	local counts, s = {}, final
	for gi = #groups, 1, -1 do
		local p = picks[gi][s]
		if p then counts[gi], s = p.n, p.from else counts[gi] = 0 end
	end

	-- units, cheapest crate kinds first (if a crate later cannot be bought, the dearest go first)
	local order = {}
	for gi, g in ipairs(groups) do
		local n = counts[gi]
		if n > 0 then order[#order + 1] = { g = g, n = n, per = g.cost[n] / (n * g.favor) } end
	end
	table.sort(order, function(a, b) return a.per < b.per end)
	local units = {}
	for _, o in ipairs(order) do
		for k = 1, o.n do
			units[#units + 1] = { crate = o.g.crate, fill = o.g.choice[k], favor = o.g.favor }
		end
	end
	return FinishPlan(units, useBags, target, short)
end
