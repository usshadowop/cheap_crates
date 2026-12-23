--[[
	Cheap Crates - the Crafting tab: what to craft once the base materials are bought.

	When a shopping list that crafts some of its bundles is finished, its crafts go on a list that is saved
	(ns.db.craftJobs = { { item, left }, ... }), so you can log out or walk to a forge first. Each line has a Craft
	button: it opens the profession when its window is closed, and the next press makes as many as are left and your
	bags allow, in one C_TradeSkillUI.CraftRecipe call. A craft is counted off when UNIT_SPELLCAST_SUCCEEDED names a
	recipe that makes the item, also when it was started in the game's own window.

	Same calls as Crafting Buddy's Crafter.lua. Its queue is not used: it holds crafts that do not sell at a profit
	and buys and plans materials for its own recipes, both wrong for a bundle that goes into a crate.
]]

local _, ns = ...
local IsSecret = ns.IsSecret

local BATCH_IDLE = 4 -- seconds without a cast after which a batch counts as over

local windowOpen = false -- a profession window is open
local batch              -- { item, n, done, at } the batch we started

function ns.CraftJobs() return ns.db and ns.db.craftJobs or {} end

local function JobFor(item)
	for i, j in ipairs(ns.CraftJobs()) do if j.item == item then return j, i end end
end

-- puts a finished plan's crafts on the list; true when it had any
function ns.AddCraftJobs(plan)
	local crafts, order = {}, {}
	for _, u in ipairs(plan and plan.units or {}) do
		if (u.crafts or 0) > 0 and not u.dropped then -- dropped: its crate could not be bought (Buy.lua)
			local item = u.fill.item
			if not crafts[item] then order[#order + 1] = item end
			crafts[item] = (crafts[item] or 0) + u.crafts
		end
	end
	for _, item in ipairs(order) do
		local j = JobFor(item)
		if not j then table.insert(ns.db.craftJobs, { item = item, left = crafts[item] })
		-- a plan that uses what you own already counted the materials waiting for this line
		elseif plan.useBags then j.left = math.max(j.left, crafts[item])
		else j.left = j.left + crafts[item] end
	end
	return #order > 0
end

function ns.ClearCraftJobs()
	ns.db.craftJobs = {}
	ns.UpdateUI(true)
end

-- how many crafts the materials in your bags allow, and the first material that is short
function ns.CraftsInBags(recipe)
	local can, short = math.huge, nil
	for _, m in ipairs(recipe.mats) do
		local n = math.floor(ns.BagCount(m.item) / m.qty)
		if n < can then can = n; if n == 0 then short = m end end
	end
	return can, short
end

local function OutputOf(recipeID)
	local T = C_TradeSkillUI
	if not (T and T.GetRecipeSchematic) then return nil end
	local ok, s = pcall(T.GetRecipeSchematic, recipeID, false)
	return ok and type(s) == "table" and s.outputItemID or nil
end

-- the learned recipe for an item in the open profession window
local function OpenRecipeFor(item)
	local T = C_TradeSkillUI
	if not (windowOpen and T and T.GetRecipeInfo) then return nil end
	local ids = T.GetAllRecipeIDs and T.GetAllRecipeIDs()
	if (not ids or #ids == 0) and T.GetFilteredRecipeIDs then ids = T.GetFilteredRecipeIDs() end
	for _, id in ipairs(ids or {}) do
		if OutputOf(id) == item then
			local info = T.GetRecipeInfo(id)
			if info and info.learned then return id end
		end
	end
end

local function OpenProfession(prof)
	local T = C_TradeSkillUI
	if not (T and T.OpenTradeSkill and GetProfessions) then return false end
	for _, idx in pairs({ GetProfessions() }) do
		local name, _, _, _, _, _, line = GetProfessionInfo(idx)
		if name == prof and tonumber(line) then
			local ok, opened = pcall(T.OpenTradeSkill, line)
			return ok and opened ~= false
		end
	end
	return false
end

-- a second CraftRecipe between two casts of a batch would stop the batch
local function Busy()
	if UnitCastingInfo and UnitCastingInfo("player") then return true end
	return batch ~= nil and batch.done < batch.n and GetTime() - batch.at < BATCH_IDLE
end

-- the Craft button of a line
function ns.CraftPress(item)
	local j = JobFor(item)
	if not j or ns.paused then return end
	local name, r = ns.ItemName(item), ns.RECIPES[item]
	if InCombatLockdown and InCombatLockdown() then ns.Print("Not in combat."); return end
	if Busy() then ns.Print("Still crafting; press again when it is done."); return end
	local can, short = ns.CraftsInBags(r)
	if can < 1 then
		local _, bank = ns.ItemCounts(short.item)
		ns.Print("%s: not enough %s in your bags%s.", name, ns.ItemName(short.item), bank > 0 and (" (%d in your bank)"):format(bank) or "")
		return
	end
	local id = OpenRecipeFor(item)
	if id then
		local n = math.min(j.left, can)
		batch = { item = item, n = n, done = 0, at = GetTime() }
		C_TradeSkillUI.CraftRecipe(id, n)
		ns.Print("Crafting %d x %s.%s", n, name, r.prof == "Mining" and " (Smelting needs a forge nearby.)" or "")
	elseif OpenProfession(r.prof) then
		ns.Print("Opening %s: press Craft again to make %d x %s.", r.prof, math.min(j.left, can), name)
	else
		ns.Print("Open your %s window, then press Craft again.", r.prof)
	end
end

function ns.OnTradeSkill(open) windowOpen = open end

function ns.OnCastDone(unit, spellID)
	if unit ~= "player" or #ns.CraftJobs() == 0 or IsSecret(spellID) then return end
	local item = OutputOf(spellID)
	local j, i = JobFor(item)
	if not j then return end
	if batch and batch.item == item then batch.done, batch.at = batch.done + 1, GetTime() end
	j.left = j.left - 1
	if j.left <= 0 then
		table.remove(ns.db.craftJobs, i)
		ns.Print("|cff00ff00Done:|r every %s is made.%s", ns.ItemName(item), #ns.db.craftJobs == 0 and " Fill your crates: right-click each one with its bundle in your bags." or "")
	end
	ns.UpdateUI()
end
