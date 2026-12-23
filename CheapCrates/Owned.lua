--[[
	Cheap Crates - the crates you already own: fill them, or sell them and get the Favor another way?

	For each crate in your bags and bank, two ways to end up with the Favor it pays:
	  Fill it   the crate's sale (given up) + its cheapest bundle
	  Sell it   the same Favor from the cheapest OTHER crate, bought on the auction house with its bundle
	            (that combo's cost per Favor x the Favor of your crate)
	Selling wins when  sale + bundle > other way.  The gap is what choosing right saves you.

	Everything you own (a crate, materials) counts at what it would bring: the lowest listing less the auction
	house cut. What you have to buy counts at its listings. All of it runs on one set of ladders, so your
	materials are used once and every further crate climbs the price ladder.
	Always counts bags and bank, like the Bags & bank tab.
]]

local _, ns = ...

ns.AH_CUT = 0.05 -- what the faction auction houses keep of a sale

-- the next q units of a ladder: value (yours at what they would sell for, the rest bought), gold to spend,
-- whether yours are in it, whether the price is an estimate. nil when they cannot be priced.
local function Value(l, q)
	local own = math.min(q, math.max(0, l.have - l.pos))
	local kept = 0
	if own > 0 then
		local lowest = l:Floor()
		if lowest then kept = own * lowest * (1 - ns.AH_CUT)
		elseif not l.scanned then return nil end
	end
	local buy = l:Cost(l.pos + own, l.pos + q)
	if not buy then return nil end
	return kept + buy, buy, own > 0, l.est and q - own > 1
end

-- the cheapest bundle for a crate at the ladders' depth: { fill, takes, value, buy, own, est }, or nil
local function CheapestFill(L, crate)
	local best
	local function try(fill)
		local takes, crafts = ns.Takes(L, fill)
		if fill.recipe and crafts == 0 then return end -- you hold it finished: the plain bundle covers it
		local f = { fill = fill, takes = takes, value = 0, buy = 0 }
		for _, t in ipairs(takes) do
			local v, buy, own, est = Value(L(t.item), t.qty)
			if not v then return end
			f.value, f.buy = f.value + v, f.buy + buy
			f.own, f.est = f.own or own, f.est or est
		end
		if not best or f.value < best.value then best = f end
	end
	for _, o in ipairs(crate.fills) do
		try(o)
		local cv = ns.CraftVariant(o)
		if cv then try(cv) end
	end
	return best
end

local function Unscanned(crate)
	for _, o in ipairs(crate.fills) do if not ns.db.book[o.item] then return true end end
	return false
end

-------------------------------------------------------------------------------
-- Item Sniper's sell list (optional): the Sell tick on My crates is Item Sniper's own Bags tick for auto post,
-- ItemSniper.AutoPost.pick and ItemSniper.Flip.db().autoItems (ADDON-MAP.md section 3 in wow_addon_notes)
-------------------------------------------------------------------------------

local function Sniper()
	local IS = rawget(_G, "ItemSniper")
	if type(IS) ~= "table" or not (IS.AutoPost and IS.AutoPost.pick and IS.Flip and IS.Flip.db) then return nil end
	local ok, f = pcall(IS.Flip.db)
	if not ok or type(f) ~= "table" or type(f.autoItems) ~= "table" then return nil end
	return IS, f.autoItems
end

function ns.CanSell() return Sniper() ~= nil end

function ns.OnSellList(id)
	local IS, items = Sniper()
	return IS ~= nil and items[id] ~= nil
end

-- puts a crate on Item Sniper's sell list or takes it off; a crate is ticked to fill or to sell, never both
function ns.SetSell(id, on)
	local IS, items = Sniper()
	if not IS or (items[id] ~= nil) == on then return end
	local _, link = ns.ItemInfo(id)
	IS.AutoPost.pick(id, on, ns.ItemName(id), link)
	if IS.Sell and IS.Sell.refresh then IS.Sell.refresh() end
	if not on then
		ns.Print("%s taken off Item Sniper's sell list.", ns.ItemName(id))
	elseif items[id] then -- (nil: Item Sniper refused it, an item you always keep; it says so itself)
		ns.S.ticked[id] = nil
		ns.Print("%s is on Item Sniper's sell list (its Bags tab, ticked).%s", ns.ItemName(id),
			IS.AutoPost.on and not IS.AutoPost.on() and " Auto post is off there: tick it, or post from the row." or "")
	end
end

-- opts.all: every crate is filled, whatever the verdict (Fill all; the ones on the sell list are left out); opts.only: just these crates, { [crate ID] = true }.
-- Returns rows, sum.
-- row: { crate, count, bank, favor, levelBlocked, units = { unit, ... }, fillN, sellN }
-- unit: { fill, sale, other = { crate, fill, per }, otherCost, gain, breakEven, verdict }
--   gain > 0: selling is that much better; < 0: filling is. nil when a side has no price.
--   breakEven: the listing price of the crate above which selling wins
--   verdict: "fill" | "sell" | nil (cannot tell)
-- sum: { count, fillN, sellN, unknown, buy, favor } (buy, favor: of the crates that get filled)
function ns.OwnedCrates(opts)
	opts = opts or {}
	local L = ns.NewLadderSet("all")
	local toBuy = {} -- crates to buy instead: their own ladders, without the ones you hold
	for _, c in ipairs(ns.CRATES) do toBuy[c.id] = ns.NewLadder(c.id, 0) end

	local ranking -- every crate you could buy and fill, cheapest per Favor first; nil = the ladders moved
	local function Other(notThis)
		if not ranking then
			ranking = {}
			for _, c in ipairs(ns.CRATES) do
				local favor = ns.FavorFor(c)
				local cost = favor > 0 and not ns.LevelBlocked(c) and toBuy[c.id]:Peek(1)
				local f = cost and CheapestFill(L, c)
				if f then ranking[#ranking + 1] = { crate = c, fill = f, cost = cost, favor = favor, per = (cost + f.value) / favor } end
			end
			table.sort(ranking, function(a, b) return a.per < b.per end)
		end
		for _, o in ipairs(ranking) do if o.crate ~= notThis then return o end end
	end
	local owed = 0 -- Favor of the crates sold so far that no bought crate covers yet
	local function TakeOther(o, favor)
		owed = owed + favor
		while owed > 0 do
			local l = toBuy[o.crate.id]
			if not l:Peek(1) then break end
			l.pos = l.pos + 1
			ns.MoveTakes(L, o.fill.takes, 1)
			owed = owed - o.favor
			ranking = nil
			o = Other(nil)
			if not o then break end
		end
	end

	local rows = {}
	local sum = { count = 0, fillN = 0, sellN = 0, unknown = 0, buy = 0, favor = 0 }
	for _, c in ipairs(ns.CRATES) do
		local bags, bank = ns.ItemCounts(c.id)
		local count = bags + bank
		if count > 0 and (not opts.only or opts.only[c.id]) and not (opts.all and not opts.only and ns.OnSellList(c.id)) then
			local row = { crate = c, count = count, bank = bank, favor = ns.FavorFor(c), levelBlocked = ns.LevelBlocked(c), units = {}, fillN = 0, sellN = 0 }
			local lowest = L(c.id):Floor()
			local sale = lowest and lowest * (1 - ns.AH_CUT)
			for i = 1, count do
				local f = CheapestFill(L, c)
				local other = not opts.all and Other(c) or nil
				local u = { fill = f, sale = sale, other = other, otherCost = other and other.per * row.favor }
				if f and other then
					u.breakEven = math.max(0, (u.otherCost - f.value) / (1 - ns.AH_CUT))
					if sale then u.gain = sale + f.value - u.otherCost end
				end
				if row.levelBlocked then
					u.verdict = not opts.all and "sell" or nil
				elseif not f then
					-- nothing listed can fill it: sell, unless that is only because nothing was scanned
					u.unscanned = Unscanned(c)
					u.verdict = not opts.all and not u.unscanned and "sell" or nil
				elseif opts.all or not other or f.value + (sale or 0) <= u.otherCost then
					u.verdict = "fill"
				else
					u.verdict = "sell"
				end
				if u.verdict == "fill" then
					ns.MoveTakes(L, f.takes, 1)
					ranking = nil
					row.fillN = row.fillN + 1
					sum.buy, sum.favor = sum.buy + f.buy, sum.favor + row.favor
				elseif u.verdict == "sell" then
					row.sellN = row.sellN + 1
					if other and not row.levelBlocked then TakeOther(other, row.favor) end
				else
					sum.unknown = sum.unknown + 1
				end
				row.units[i] = u
			end
			sum.count = sum.count + count
			sum.fillN, sum.sellN = sum.fillN + row.fillN, sum.sellN + row.sellN
			rows[#rows + 1] = row
		end
	end
	-- the choices that matter most first
	table.sort(rows, function(a, b)
		local ga, gb = math.abs(a.units[1].gain or 0), math.abs(b.units[1].gain or 0)
		if ga ~= gb then return ga > gb end
		return a.crate.name < b.crate.name
	end)
	return rows, sum
end

-- the crates ticked on the My crates tab that you still own: { [crate ID] = true } and how many crates that is
function ns.TickedCrates()
	local set, count = {}, 0
	for id in pairs(ns.S.ticked) do
		local bags, bank = ns.ItemCounts(id)
		if bags + bank > 0 and not ns.LevelBlocked(ns.CRATE_BY_ID[id]) then set[id] = true; count = count + bags + bank end
	end
	return set, count
end

-- the crates to fill, for the shopping list: which = "all" | "worth" (only the ones marked Fill) | { [crate ID] = true }.
-- Returns units { {crate, fill}, ... } and how many crates were left out (no price, or above your level).
function ns.OwnedFillUnits(which)
	local rows, sum = ns.OwnedCrates({ all = which ~= "worth", only = type(which) == "table" and which or nil })
	local units = {}
	for _, row in ipairs(rows) do
		for _, u in ipairs(row.units) do
			if u.verdict == "fill" and (which ~= "worth" or not ns.OnSellList(row.crate.id)) then units[#units + 1] = { crate = row.crate, fill = u.fill.fill } end
		end
	end
	return units, sum.unknown
end
