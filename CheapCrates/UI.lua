--[[
	Cheap Crates - the window.

	  [Scan]  status                    [x] Use bags + bank  [ ] Best fill only  [x] Scroll = BUY  [x] Include crafting
	  [Crates] [Shopping list] [Bags & bank] [My crates] [Crafting]                              Merchant's Favor: 123
	  Crate             Fill with         Crate    Fill    Total  Favor  Per Favor  Actual  Act/Favor
	  ...rows (Buy button on each)...
	  Favor needed: [ 200 ] [Plan]   summary of the cheapest plan
	  [ BUY 20 Silverleaf ] [Skip] [Cancel]   current step
	  what the colours on this tab mean
]]

local _, ns = ...
local S = ns.S

local W = 912
local ROW_H = 18
local ROWS = 14
local ROW_Y = -98
local H = 466

local COLS = {
	{ key = "name", x = 10, w = 184, align = "LEFT" },
	{ key = "fill", x = 198, w = 150, align = "LEFT" },
	{ key = "crate", x = 352, w = 62, align = "RIGHT" },
	{ key = "fillc", x = 418, w = 94, align = "RIGHT" },
	{ key = "total", x = 516, w = 68, align = "RIGHT" },
	{ key = "favor", x = 588, w = 44, align = "RIGHT" },
	{ key = "per", x = 636, w = 64, align = "RIGHT" },
	{ key = "actual", x = 704, w = 68, align = "RIGHT" },
	{ key = "actualper", x = 776, w = 64, align = "RIGHT" },
}
local HEADERS = {
	crates = { name = "Crate", fill = "Fill with (any one)", crate = "Crate", fillc = "Fill", total = "Total", favor = "Favor", per = "Per Favor", actual = "Actual", actualper = "Act/Favor" },
	shop = { name = "Item", fill = "Buy", crate = "Owned", fillc = "", total = "Planned", favor = "Status", per = "Paid" },
	bags = { name = "Crate", fill = "Fill materials (bags + bank)", crate = "Crates", fillc = "Bundles", total = "Can fill", favor = "Favor", per = "Missing" },
	own = { name = "Fill Sell  Crate you own", fill = "Cheapest fill", crate = "Sells for", fillc = "Fill cost", total = "Other way", favor = "Favor", per = "Act/Favor", actual = "Better by", actualper = "Do" },
	craft = { name = "Craft", fill = "From", crate = "To make", fillc = "Bags allow", total = "", favor = "", per = "Skill" },
}
-- the line at the bottom of the window: what the colours on each tab mean
local WHITE, ORANGE, GREEN, BLUE, GREY, RED, YELLOW = "|cffffffff", "|cffffa500", "|cff00ff00", "|cff66ccff", "|cff888888", "|cffff4444", "|cffffff00"
local LEGEND = {
	crates = WHITE .. "White|r price: you buy all of it.  " .. ORANGE .. "Orange|r price (Actual): includes items you own, at what they would sell for.  "
		.. ORANGE .. "(craft)|r you make the fill from base materials.\n"
		.. GREEN .. "Green|r name: cheapest per Favor.  " .. GREEN .. "bags|r / " .. BLUE .. "bank|r you have it there.  " .. GREEN .. "(2)|r crates your materials fill.  "
		.. GREY .. "Grey|r above your level.  " .. RED .. "none|r not listed.  ~ estimate.",
	own = GREEN .. "Fill|r cheaper to fill this crate.  " .. YELLOW .. "Sell|r cheaper to sell it and get the Favor from the Other way (hover a row to see which crate).\n"
		.. ORANGE .. "Orange|r cost: uses materials you own, at what they would sell for.  " .. WHITE .. "White|r cost: you buy all of it.  " .. ORANGE .. "(craft)|r made from base materials.  ~ estimate.",
	bags = GREEN .. "Green|r name: you can fill at least one.  " .. GREY .. "Grey|r not a full bundle yet, or above your level.  " .. BLUE .. "*|r some of it is in your bank.  " .. ORANGE .. "(craft)|r has to be crafted first.",
	shop = ORANGE .. "(craft)|r you make the fill from base materials.  " .. BLUE .. "Blue|r take it out of your bank.  " .. GREEN .. "ready|r press BUY.  " .. YELLOW .. "price!|r above the estimate: click BUY to review.",
	craft = GREEN .. "Green|r your bags hold the materials for all of them.  " .. YELLOW .. "Yellow|r for some.  " .. RED .. "Red|r for none.",
}
local SORTABLE = { name = "name", total = "total", favor = "favor", per = "per", actual = "actual", actualper = "actualPer" }

local function Tip(widget, text)
	widget:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(text) == "function" and text() or text, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Age(t)
	if not t then return "never" end
	local d = math.max(0, time() - t)
	if d < 90 then return d .. "s" end
	if d < 5400 then return math.floor(d / 60 + 0.5) .. "m" end
	if d < 129600 then return math.floor(d / 3600 + 0.5) .. "h" end
	return math.floor(d / 86400 + 0.5) .. "d"
end
ns.Age = Age

-- "45 in bags, 12 in bank"
local function OwnedText(bags, bank)
	if bags > 0 and bank > 0 then return ("%d in bags, %d in bank"):format(bags, bank) end
	if bank > 0 then return ("%d in bank"):format(bank) end
	return ("%d in bags"):format(bags)
end
ns.OwnedText = OwnedText

-------------------------------------------------------------------------------
-- Window helpers: opaque and in front (S12), minimize to the title bar (S11), Minimize all (S16)
-------------------------------------------------------------------------------

local windowCount = 0
-- a solid fill under everything, raised when shown or clicked, a frame level of its own
function ns.Solidify(win)
	windowCount = windowCount + 1
	if win.SetToplevel then win:SetToplevel(true) end
	if win.SetFrameLevel then win:SetFrameLevel(10 + windowCount * 40) end
	local fill = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	fill:SetPoint("TOPLEFT", 3, -3)
	fill:SetPoint("BOTTOMRIGHT", -3, 3)
	fill:SetColorTexture(0.05, 0.05, 0.06, 1)
	win.solidFill = fill
	win:HookScript("OnMouseDown", function(self) self:Raise() end)
end

local NOSHOW = function() end
local BACKDROP_PARTS = { "Center", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge",
	"TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }
ns.windows = {} -- every window with a minimize button, for Minimize all

local function SetMinTexture(btn, collapsed)
	local art = collapsed and "Plus" or "Minus"
	btn:SetNormalTexture("Interface\\Buttons\\UI-" .. art .. "Button-Up")
	btn:SetPushedTexture("Interface\\Buttons\\UI-" .. art .. "Button-Down")
	btn:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
end

local function TitleButton(win, anchor, gap, tip)
	local b = CreateFrame("Button", nil, win)
	b:SetSize(16, 16)
	b:SetPoint("RIGHT", anchor, "LEFT", -gap, 0)
	SetMinTexture(b, false)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(tip) == "function" and tip() or tip, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- Minimize to the title bar: every child and region but the title bar's is hidden, and Show on each is
-- replaced by a do-nothing function while folded so a redraw cannot make it blink. Never by clipping.
-- keep: the title bar's widgets. onRestore: the window's redraw.
function ns.AddMinimize(win, key, anchor, titleH, keep, onRestore)
	local btn = TitleButton(win, anchor, 4, function()
		return win.collapsed and "Expand the window" or "Minimize the window to its title bar"
	end)
	win.minBtn = btn
	win.keep = { [btn] = true }
	for _, k in ipairs(keep or {}) do win.keep[k] = true end
	if win.solidFill then win.keep[win.solidFill] = true end
	for _, k in ipairs(BACKDROP_PARTS) do if win[k] then win.keep[win[k]] = true end end
	win.collapsed = false
	function win.SetCollapsed(self, on)
		on = on and true or false
		if self.collapsed == on then return end
		self.collapsed = on
		if on then
			self.fullH = self:GetHeight()
			self.wasShown = {}
			for _, list in ipairs({ { self:GetChildren() }, { self:GetRegions() } }) do
				for _, o in ipairs(list) do
					if not self.keep[o] then
						if o:IsShown() then self.wasShown[o] = true; o:Hide() end
						o.Show = NOSHOW
					end
				end
			end
			self:SetHeight(titleH)
		else
			for _, list in ipairs({ { self:GetChildren() }, { self:GetRegions() } }) do
				for _, o in ipairs(list) do
					if not self.keep[o] then o.Show = nil end
				end
			end
			for o in pairs(self.wasShown or {}) do o:Show() end
			self.wasShown = nil
			if self.fullH then self:SetHeight(self.fullH) end
			if onRestore then onRestore() end
		end
		SetMinTexture(btn, on)
		if ns.db then ns.db.collapsed[key] = on or nil end
		if ns.RefreshMinimizeAll then ns.RefreshMinimizeAll() end
	end
	btn:SetScript("OnClick", function() win:SetCollapsed(not win.collapsed) end)
	ns.windows[#ns.windows + 1] = { win = win, key = key }
	return btn
end

-- after the saved settings load: fold each window the way it was left
function ns.ApplyCollapsed()
	for _, w in ipairs(ns.windows) do
		if ns.db.collapsed[w.key] then w.win:SetCollapsed(true) end
	end
	ns.RefreshMinimizeAll()
end

-- Minimize all (S16): every open window down to its title bar; + expands them all once all are down
local function AllCollapsed()
	local any = false
	for _, w in ipairs(ns.windows) do
		if w.win:IsShown() then
			any = true
			if not w.win.collapsed then return false end
		end
	end
	return any
end

function ns.MinimizeAll(expand)
	if expand == nil then expand = AllCollapsed() end
	for _, w in ipairs(ns.windows) do
		if w.win:IsShown() then w.win:SetCollapsed(not expand) end
	end
	ns.RefreshMinimizeAll()
end

-- (0.9.0) Close all (S29): every open window closes, the main one too, as one press of Escape does (S21); the addon
-- then sleeps (S20)
function ns.CloseAll()
	for _, w in ipairs(ns.windows) do w.win:Hide() end
end

-------------------------------------------------------------------------------
-- Frame
-------------------------------------------------------------------------------

local frame = CreateFrame("Frame", "CheapCratesFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
ns.frame = frame
frame:SetSize(W, H)
frame:SetFrameStrata("HIGH")
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetClampedToScreen(true)
frame:Hide()
if frame.SetBackdrop then
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(0, 0, 0, 1)
end
ns.Solidify(frame)
frame:SetScript("OnDragStart", function(self) self:Raise(); self:StartMoving() end)
frame:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relPoint, x, y = self:GetPoint()
	ns.db.pos = { point, relPoint, x, y }
end)
if UISpecialFrames then table.insert(UISpecialFrames, "CheapCratesFrame") end -- Escape closes it

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 12, -10)
title:SetText("Cheap Crates") -- the version is shown in the settings window only (S7)

local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
subtitle:SetPoint("LEFT", title, "RIGHT", 8, 0)
subtitle:SetText("Waylaid Crates by cost per Merchant's Favor")

local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", 2, 2)
closeBtn:SetScript("OnClick", function() frame:Hide() end)

-- the cog: opens the settings window (Settings.lua), 4 px left of the X
local cog = CreateFrame("Button", "CheapCratesCogButton", frame)
cog:SetSize(16, 16)
cog:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
cog:SetNormalTexture("Interface\\AddOns\\CheapCrates\\media\\Gear")
cog:SetHighlightTexture("Interface\\AddOns\\CheapCrates\\media\\Gear", "ADD")
if cog.GetHighlightTexture and cog:GetHighlightTexture() then cog:GetHighlightTexture():SetAlpha(0.4) end
cog:SetScript("OnClick", function() if ns.ToggleSettings then ns.ToggleSettings() end end)
Tip(cog, "Options")

-- minimize to the title bar, and Minimize all 20 px left of it, tinted gold
local minAll
local minBtn = ns.AddMinimize(frame, "main", cog, 28, { title, subtitle, closeBtn, cog }, function() ns.UpdateUI(true) end)
minAll = TitleButton(frame, minBtn, 20, function()
	return AllCollapsed() and "Expand every Cheap Crates window" or "Minimize all: every open Cheap Crates window down to its title bar (they stay open)"
end)
frame.keep[minAll] = true
minAll:SetScript("OnClick", function() ns.MinimizeAll() end)
function ns.RefreshMinimizeAll()
	SetMinTexture(minAll, AllCollapsed())
	local t = minAll.GetNormalTexture and minAll:GetNormalTexture()
	if t then t:SetVertexColor(1, 0.82, 0) end
end
ns.RefreshMinimizeAll()

-- Close all, 20 px left of Minimize all: the X's art, tinted gold so it is told from the window's own X
local closeAll = TitleButton(frame, minAll, 20, "Close all: every open Cheap Crates window closes, this one too (what Escape does). Also /crates windows close.")
closeAll:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
closeAll:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
closeAll:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
	local t = closeAll[get] and closeAll[get](closeAll)
	if t then t:SetVertexColor(1, 0.82, 0) end
end
closeAll:SetScript("OnClick", function() ns.CloseAll() end)
frame.keep[closeAll] = true
ns.closeAllBtn = closeAll

-- toolbar ------------------------------------------------------------------------------------

local scanBtn = CreateFrame("Button", "CheapCratesScanButton", frame, "UIPanelButtonTemplate")
scanBtn:SetSize(76, 22)
scanBtn:SetPoint("TOPLEFT", 10, -30)
scanBtn:SetText("Scan")
scanBtn:SetScript("OnClick", function()
	if S.scan then ns.StopScan() else ns.StartScan(IsShiftKeyDown() and "full" or "avg") end
end)
Tip(scanBtn, function()
	if not S.ahOpen then return "Scan is grey because the auction house is not open: prices can only be read at the auction house. (It is open but still grey? Close and reopen it: the addon learns it is open when the auction house opens, so a /reload while standing at it is missed.)" end
	local q = S.queue
	if q and not q.finished and not S.scan then return "Scan is grey because a shopping list is active: buying and scanning share the auction house's request limit. Finish the list or press Cancel, then scan." end
	return "Click: scan for about 35 seconds. It reads the lowest price of all 126 crates and materials every 5 seconds, leaves out samples that are far from the others (outliers) and averages the rest, so one odd moment does not set a price. Buy and Plan read the exact listings before buying.\n\nShift-click: full scan, every listing of every item (about a minute: the server allows ~100 requests a minute).\n\nClick again to stop."
end)

local scanText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
scanText:SetPoint("LEFT", scanBtn, "RIGHT", 8, 0)
scanText:SetWidth(230)
scanText:SetJustifyH("LEFT")
ns.scanText = scanText

local function Check(name, label, x, tip, onClick)
	local cb = CreateFrame("CheckButton", name, frame, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	cb:SetPoint("TOPLEFT", x, -30)
	local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", cb, "RIGHT", 0, 0)
	fs:SetText(label)
	cb:SetScript("OnClick", function(self)
		onClick(self:GetChecked() and true or false)
		if ns.RefreshOptions then ns.RefreshOptions() end -- the settings window and page show the same value
	end)
	Tip(cb, tip)
	cb.label = fs
	return cb
end

local bagsCheck = Check("CheapCratesBagsCheck", "Use bags + bank", 352,
	"Count crates and fill materials you already own, in your bags and your bank. What you own is used first and costs nothing, so a bundle you already hold makes that crate only cost the crate, and a plan buys only what you are missing. Plan itself counts what you own at its lowest auction house price when it picks crates (the shopping list says what to take out of the bank). /crates bank off counts your bags only.",
	function(on) ns.db.useBags = on; ns.UpdateUI(true) end)
local bestCheck = Check("CheapCratesBestCheck", "Best fill only", 472,
	"Show only the cheapest bundle for each crate instead of every crate + bundle combination.",
	function(on) ns.db.bestOnly = on; ns.UpdateUI(true) end)
local wheelCheck = Check("CheapCratesWheelCheck", "Scroll = BUY", 588,
	"While a shopping list is active at the auction house, every mouse wheel tick presses BUY (over the game world, this window, or anything that does not scroll). One tick = one purchase. The wheel never approves a price above the estimate: that needs a click on the pop-up. The wheel goes back to normal when the list is done or the auction house closes.",
	function(on) ns.SetWheel(on) end)
local craftCheck = Check("CheapCratesCraftCheck", "Include crafting", 696,
	"Price bundles you could craft from base materials, when that is cheaper: Bolt of Linen Cloth from Linen Cloth (Tailoring), bars from ore (Mining). Only for professions you have; /crates craft shows which were found and lets you force one on or off. The Fill column marks such a bundle (craft) in orange, and Buy puts the materials on the shopping list instead of the finished item.",
	function(on) ns.db.useCrafting = on; ns.UpdateUI(true) end)

-- tabs ---------------------------------------------------------------------------------------

local function Tab(text, view, x, width)
	local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	b:SetSize(width, 20)
	b:SetPoint("TOPLEFT", x, -58)
	b:SetText(text)
	b:SetScript("OnClick", function() ns.db.view = view; ns.offset = 0; ns.UpdateUI(true) end)
	return b
end
local cratesTab = Tab("Crates", "crates", 10, 80)
local shopTab = Tab("Shopping list", "shop", 92, 116)
local bagsTab = Tab("Bags & bank", "bags", 210, 112)
local ownTab = Tab("My crates", "own", 324, 100)
local craftTab = Tab("Crafting", "craft", 426, 96)
Tip(bagsTab, "How many crates you can fill with the crates and fill materials in your bags and bank (and how many right now: filling needs the items in your bags).")

Tip(ownTab, "The crates you already own: is it cheaper to fill each one, or to sell it and get the same Favor from another crate?")
Tip(craftTab, "What is left to craft for your crates. Filled in when a shopping list that crafts its bundles is finished; each line has a Craft button.")

-- the button right of the tabs: Fill all on My crates, Clear on Crafting
local tabBtn = CreateFrame("Button", "CheapCratesTabButton", frame, "UIPanelButtonTemplate")
tabBtn:SetSize(120, 20)
tabBtn:SetPoint("LEFT", craftTab, "RIGHT", 10, 0)
tabBtn:SetScript("OnClick", function()
	if ns.db.view == "own" then
		local ticked, n = ns.TickedCrates()
		ns.FillOwned(IsShiftKeyDown() and "worth" or n > 0 and ticked or "all")
	elseif ns.db.view == "craft" then ns.ClearCraftJobs() end
end)
Tip(tabBtn, function()
	if ns.db.view == "craft" then return "Empty this list. Nothing in your bags is touched." end
	return "Click: a shopping list with the cheapest bundle for every crate you ticked, or for every crate you own (bags and bank) when none is ticked, using materials you already have first. Then press BUY once per item.\n\nShift-click: only the crates marked Fill, where filling beats selling."
end)

local favorText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
favorText:SetPoint("TOPRIGHT", -14, -62)
favorText:SetJustifyH("RIGHT")

local viewHint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
viewHint:SetPoint("LEFT", craftTab, "RIGHT", 10, 0)
viewHint:SetWidth(214)
viewHint:SetJustifyH("LEFT")

-- column headers -----------------------------------------------------------------------------

local headers = {}
for _, col in ipairs(COLS) do
	local h = CreateFrame("Button", nil, frame)
	h:SetSize(col.w, 16)
	h:SetPoint("TOPLEFT", col.x + 8 - 8, -82)
	h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	h.text:SetAllPoints()
	h.text:SetJustifyH(col.align)
	h.key = col.key
	h:SetScript("OnClick", function(self)
		if ns.db.view ~= "crates" or not SORTABLE[self.key] then return end
		local k = SORTABLE[self.key]
		if ns.db.sortKey == k then ns.db.sortDesc = not ns.db.sortDesc else ns.db.sortKey, ns.db.sortDesc = k, false end
		ns.UpdateUI(true)
	end)
	headers[col.key] = h
end

-- the Actual headers explain themselves (crates view only)
local ACTUAL_TIPS = {
	actual = "Actual cost: Total counts what you own as free. This prices what you own at its lowest auction house price instead, because using it means not selling it.\n\nOrange: using your own items gives up sales. If you would rather have that gold than the Favor, sell them instead of using them. Hover a row for the breakdown. Click to sort.",
	actualper = "Actual cost per Favor: the Actual column divided by the Favor the crate pays. Per Favor counts what you own as free; this counts it at its lowest auction house price, so it is the fair way to compare crates that pay different Favor.\n\nOrange: using your own items gives up sales. Click to sort.",
}
-- the My crates headers do too
local OWN_TIPS = {
	crate = "What one of these crates brings: its lowest listing less the 5% auction house cut. \"none\": nobody had one listed when it was last read.",
	fillc = "The cheapest bundle that fills it. Materials you own count at what they would sell for (orange).",
	total = "What the same Favor costs from the cheapest other crate, bought with its fill. Hover a row to see which crate.",
	per = "Actual cost per Favor if you fill it: (Sells for + Fill cost) / Favor. The sale counts, because a filled crate cannot be sold.",
	actual = "How much cheaper the choice under Do is: Sells for + Fill cost, against Other way.",
	actualper = "Fill: filling is the cheaper way to the Favor. Sell: selling it and buying the Other way is.",
}
for _, col in ipairs(COLS) do
	local key = col.key
	headers[key]:SetScript("OnEnter", function(self)
		local tips = ns.db.view == "crates" and ACTUAL_TIPS or ns.db.view == "own" and OWN_TIPS
		local text = tips and tips[key]
		if not text then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(text, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	headers[key]:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- rows ---------------------------------------------------------------------------------------

local rows = {}
ns.rows = rows

local function FillText(f)
	return ("%d %s"):format(f.fill.qty, ns.ItemName(f.fill.item)) .. (f.fill.recipe and (" " .. ns.CRAFT_TAG) or "")
end

-- My crates tab: the sum behind Fill or Sell, for one crate
local function OwnTooltip(o)
	local u, c = o.units[1], o.crate
	local function pair(a, b, r, g, bl) GameTooltip:AddDoubleLine(a, b, 0.8, 0.8, 0.8, r or 1, g or 1, bl or 1) end
	GameTooltip:AddLine(c.name)
	pair("You own", OwnedText(o.count - o.bank, o.bank))
	pair("Merchant's Favor each", tostring(o.favor) .. (ns.FavorIsEstimate(c) and " (estimated)" or ""))
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Fill it", 0.3, 1, 0.3)
	if u.fill then
		pair("  " .. FillText(u.fill), ns.CoinsFull(u.fill.value))
		if u.fill.own then pair("  of that, gold you spend", ns.CoinsFull(u.fill.buy)) end
	else
		pair("  Fill", u.unscanned and "not scanned" or "none listed")
	end
	pair("  The sale you give up", u.sale and ns.CoinsFull(u.sale) or "none listed: no price")
	if u.fill and u.sale then pair("  Fill it: total", ns.CoinsFull(u.fill.value + u.sale), 0.3, 1, 0.3) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Sell it, get the Favor another way", 1, 1, 0.3)
	if u.other then
		pair("  Cheapest other crate", u.other.crate.short)
		pair("  filled with", FillText(u.other.fill))
		pair("  crate + fill", ("%s for %d Favor"):format(ns.CoinsFull(u.other.cost + u.other.fill.value), u.other.favor))
		pair(("  The same %d Favor"):format(o.favor), ns.CoinsFull(u.otherCost), 1, 1, 0.3)
	else
		pair("  Other crates", "none priced")
	end
	GameTooltip:AddLine(" ")
	if o.levelBlocked then GameTooltip:AddLine(("You need level %d to fill this crate."):format(c.level), 1, 0.4, 0.4, true)
	elseif u.gain then
		GameTooltip:AddLine(("%s is better by %s."):format(u.gain > 0 and "Selling" or "Filling", ns.CoinsFull(math.abs(u.gain))), 1, 0.82, 0, true)
	end
	if u.breakEven and not o.levelBlocked then
		if u.breakEven > 0 then GameTooltip:AddLine(("Selling wins when this crate lists above %s."):format(ns.CoinsFull(u.breakEven)), 1, 1, 1, true)
		else GameTooltip:AddLine("The fill alone costs more than the other way: do not fill it at any crate price.", 1, 1, 1, true) end
	end
	if o.count > 1 and o.fillN > 0 and o.sellN > 0 then
		GameTooltip:AddLine(("Of your %d: fill %d, sell %d (each further bundle costs more). The figures are for the first."):format(o.count, o.fillN, o.sellN), 1, 1, 1, true)
	end
	GameTooltip:AddLine(("What you own counts at its lowest listing less the %d%% auction house cut. A crate that does not sell also loses its deposit."):format(ns.AH_CUT * 100), 0.7, 0.7, 0.7, true)
end

local function CraftTooltip(j)
	local r = ns.RECIPES[j.item]
	GameTooltip:AddLine(ns.ItemName(j.item))
	for _, m in ipairs(r.mats) do
		local bags, bank = ns.ItemCounts(m.item)
		GameTooltip:AddDoubleLine(("%d %s"):format(m.qty * j.left, ns.ItemName(m.item)), OwnedText(bags, bank), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:AddLine(("Craft opens %s when its window is closed; press again to make them all.%s"):format(r.prof, r.prof == "Mining" and " Smelting needs a forge nearby." or ""), 0.7, 0.7, 0.7, true)
end

local function RowTooltip(row)
	local d = row.data
	if not d then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if d.kind == "combo" then
		local c = d.combo.crate
		GameTooltip:AddLine(c.name)
		GameTooltip:AddDoubleLine("Type", ("%s %s (%s goods)"):format(c.tier, c.cat, c.kind == "crafted" and "crafted" or "raw"), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Merchant's Favor", tostring(d.combo.favor) .. (d.combo.favorEst and " (estimated)" or ""), 0.8, 0.8, 0.8, 1, 1, 1)
		local lr, lg = 1, 1
		if ns.PlayerLevel() < c.level then lr, lg = 1, 0.3 end
		GameTooltip:AddDoubleLine("Requires level", tostring(c.level), 0.8, 0.8, 0.8, lr, lg, lg)
		local cl = d.combo.crateLadder
		local b = ns.db.book[c.id]
		local crateLine
		local cBags, cBank = ns.ItemCounts(c.id)
		if cl.have > 0 then crateLine = OwnedText(cBags, cBank)
		elseif d.combo.crateCost then crateLine = ns.CoinsFull(d.combo.crateCost) .. ((b and b.listed) and ("  (%d listed)"):format(b.listed) or "")
		elseif d.combo.crateMissing == "unscanned" then crateLine = "not scanned"
		else crateLine = "|cffff4444none listed|r" end
		GameTooltip:AddDoubleLine("Crate", crateLine, 0.8, 0.8, 0.8, 1, 1, 1)
		if d.combo.ownedBundles > 0 then
			GameTooltip:AddDoubleLine("Your materials fill", ("%d of these (%d from your bags alone)"):format(d.combo.ownedBundles, d.combo.bagBundles),
				0.8, 0.8, 0.8, 0.3, 1, 0.3)
		end
		if cBags + cBank > 0 and cl.have == 0 then
			GameTooltip:AddDoubleLine("Crates you own", OwnedText(cBags, cBank), 0.8, 0.8, 0.8, 1, 1, 1)
		end
		local cb = d.combo
		if cb.keptTotal and (cb.keptTotal > 0 or cb.crateNoPrice or cb.fillNoPrice) then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Using what you own gives up:", 1, 0.82, 0)
			if cb.crateKept > 0 then
				GameTooltip:AddDoubleLine("Your crate would sell for", ns.CoinsFull(cb.crateKept), 1, 1, 1, 1, 0.65, 0)
			elseif cb.crateNoPrice then
				GameTooltip:AddDoubleLine("Your crate", "none listed: no price", 1, 1, 1, 0.6, 0.6, 0.6)
			end
			local used = math.min(cb.fill.qty, cb.fillLadder.have)
			if cb.fillKept > 0 then
				GameTooltip:AddDoubleLine(("Your %d %s would sell for"):format(used, ns.ItemName(cb.fill.item)), ns.CoinsFull(cb.fillKept), 1, 1, 1, 1, 0.65, 0)
			elseif cb.fillNoPrice then
				GameTooltip:AddDoubleLine(("Your %d %s"):format(used, ns.ItemName(cb.fill.item)), "none listed: no price", 1, 1, 1, 0.6, 0.6, 0.6)
			end
			GameTooltip:AddDoubleLine("To buy (Total)", ns.CoinsFull(cb.total), 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:AddDoubleLine("Actual cost", ns.CoinsFull(cb.actual), 0.8, 0.8, 0.8, 1, 0.65, 0)
			GameTooltip:AddDoubleLine("Favor for turning it in", ("%d%s"):format(cb.favor, cb.favorEst and " (estimated)" or ""), 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:AddDoubleLine("Actual per Favor", ns.CoinsFull(cb.actualPer), 0.8, 0.8, 0.8, 1, 0.65, 0)
			GameTooltip:AddLine("Lowest auction house price, before the auction house cut. If you would rather have that gold than the Favor, sell them instead of using them.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Fill with any one of:", 1, 0.82, 0)
		for _, r in ipairs(ns.lastCombos or {}) do
			if r.crate == c then
				local fb = ns.db.book[r.fill.item]
				local left = ("%d %s"):format(r.fill.qty, ns.ItemName(r.fill.item))
				local right
				if r.via == "craft" then right = (r.fillCost == 0 and "|cff00ff00owned|r" or ns.CoinsFull(r.fillCost)) .. " " .. ns.CRAFT_TAG
				elseif r.fillLadder.have >= r.fill.qty then right = "|cff00ff00owned|r"
				elseif r.fillCost then right = ns.CoinsFull(r.fillCost)
				elseif r.fillMissing == "unscanned" then right = "not scanned"
				elseif r.fillMissing == "short" then right = ("only %d listed"):format(fb and fb.listed or 0)
				else right = "none listed" end
				local fBags, fBank = ns.ItemCounts(r.fill.item)
				if fBags + fBank > 0 then left = left .. "  |cffaaaaaa(" .. OwnedText(fBags, fBank) .. ")|r" end
				local cr, cg, cb = 1, 1, 1
				if r == d.combo then cr, cg, cb = 0.3, 1, 0.3 end
				GameTooltip:AddDoubleLine(left, right, cr, cg, cb, 1, 1, 1)
			end
		end
		local cx = d.combo
		if cx.craft and cx.craft.crafts > 0 then
			GameTooltip:AddLine(" ")
			local prof = ns.RECIPES[cx.fill.item].prof
			if cx.via == "craft" then
				GameTooltip:AddLine(("Craft it (%s): %d craft%s make %d %s"):format(prof, cx.craft.crafts, cx.craft.crafts == 1 and "" or "s", cx.craft.crafts * ns.RECIPES[cx.fill.item].yield, ns.ItemName(cx.fill.item)), 1, 0.65, 0)
			else
				GameTooltip:AddLine(("You could craft it instead (%s), but buying it is cheaper:"):format(prof), 1, 0.65, 0)
			end
			for _, t in ipairs(cx.craft.takes) do
				local right = t.ladder.have >= t.qty and "|cff00ff00owned|r" or (cx.craft.missing and "not priced" or ns.CoinsFull(t.ladder:Cost(0, t.qty) or 0))
				GameTooltip:AddDoubleLine(("  %d %s"):format(t.qty, ns.ItemName(t.item)), right, 1, 1, 1, 1, 1, 1)
			end
			GameTooltip:AddDoubleLine("Crafting costs", cx.craft.cost and ns.CoinsFull(cx.craft.cost) or "not priced", 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:AddDoubleLine("Buying it finished costs", cx.buyCost and ns.CoinsFull(cx.buyCost) or "none listed", 0.8, 0.8, 0.8, 1, 1, 1)
		end
		if d.combo.levelBlocked then
			GameTooltip:AddLine(("You need level %d for this crate, so plans leave it out (/crates levels off to include it)."):format(c.level), 1, 0.4, 0.4, true)
		end
		if d.combo.est then
			GameTooltip:AddLine("~ = an estimate: the scan's average lowest price times the bundle size. The real price walks up the listings, so it can be higher. Buy and Plan read the exact price first.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click Buy to put this crate and bundle on the shopping list.", 0.7, 0.7, 0.7, true)
	elseif d.kind == "step" then
		local st = d.step
		GameTooltip:AddLine(ns.ItemName(st.itemID))
		GameTooltip:AddDoubleLine("To buy", tostring(st.qty), 0.8, 0.8, 0.8, 1, 1, 1)
		if (st.have or 0) > 0 then
			local sb, sk = ns.ItemCounts(st.itemID)
			GameTooltip:AddDoubleLine("Already own", ("%d  (%s)"):format(st.have, OwnedText(sb, sk)), 0.8, 0.8, 0.8, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("Planned", ns.CoinsFull(st.planned), 0.8, 0.8, 0.8, 1, 1, 1)
		if st.budget ~= st.planned then GameTooltip:AddDoubleLine("Accepted", ns.CoinsFull(st.budget), 0.8, 0.8, 0.8, 1, 1, 1) end
		if st.got > 0 then GameTooltip:AddDoubleLine("Bought", ("%d for %s"):format(st.got, ns.CoinsFull(st.paid)), 0.8, 0.8, 0.8, 1, 1, 1) end
		if st.note then GameTooltip:AddLine(st.note, 1, 0.82, 0, true) end
	elseif d.kind == "group" then
		local g = d.group
		GameTooltip:AddLine(("%d x %s"):format(g.count, g.crate.name))
		GameTooltip:AddLine(("Filled with %d %s each"):format(g.fill.qty, ns.ItemName(g.fill.item)) .. (g.fill.recipe and (" " .. ns.CRAFT_TAG) or ""), 1, 1, 1)
		if g.fill.recipe then GameTooltip:AddLine(("Crafted with your %s skill from the materials on this list."):format(g.fill.recipe.prof), 1, 0.65, 0, true) end
		GameTooltip:AddDoubleLine("Favor", tostring(g.favor), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Cost", ns.CoinsFull(g.cost), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Per Favor", ns.CoinsFull(g.cost / math.max(1, g.favor)), 0.8, 0.8, 0.8, 1, 1, 1)
	elseif d.kind == "bag" then
		local b = d.bag
		local c = b.crate
		GameTooltip:AddLine(c.name)
		GameTooltip:AddDoubleLine("Empty crates", b.crates > 0 and OwnedText(b.crates - b.cratesBank, b.cratesBank) or "none", 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Fill materials:", 1, 0.82, 0)
		if #b.parts == 0 then GameTooltip:AddLine("none", 0.6, 0.6, 0.6) end
		for _, p in ipairs(b.parts) do
			local right
			if p.n > 0 then right = ("%d bundle%s"):format(p.n, p.n == 1 and "" or "s") .. ((p.have % p.fill.qty > 0) and (" + %d spare"):format(p.have % p.fill.qty) or "")
			else right = ("%d more for a bundle"):format(p.fill.qty - p.have) end
			if p.craft then right = right .. " " .. ns.CRAFT_TAG end
			GameTooltip:AddDoubleLine(("%d %s (bundle of %d)  |cffaaaaaa%s|r"):format(p.have, ns.ItemName(p.fill.item), p.fill.qty, OwnedText(p.bags, p.bank)), right, 1, 1, 1, 1, 1, 1)
			if p.craft and p.recipe then
				GameTooltip:AddLine(("    craft %d (%s) from your %s"):format(p.crafts, p.recipe.prof, (function() local m = {}; for _, x in ipairs(p.recipe.mats) do m[#m + 1] = ns.ItemName(x.item) end; return table.concat(m, " + ") end)()), 1, 0.65, 0, true)
			end
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine("Can fill (bags + bank)", ("%d (%d Favor)"):format(b.can, b.favor), 0.8, 0.8, 0.8, 0.3, 1, 0.3)
		GameTooltip:AddDoubleLine("Right now, from your bags", tostring(b.canNow), 0.8, 0.8, 0.8, 1, 1, 1)
		if b.can > b.canNow then GameTooltip:AddLine("Take the rest out of your bank to fill them: filling needs the items in your bags.", 0.4, 0.8, 1, true) end
		if b.levelBlocked then GameTooltip:AddLine(("Needs level %d."):format(c.level), 1, 0.4, 0.4) end
		if b.spareBundles > 0 then
			GameTooltip:AddLine(("%d bundle%s without a crate: Buy gets the crate%s."):format(b.spareBundles, b.spareBundles == 1 and "" or "s", b.spareBundles == 1 and "" or "s"), 0.7, 0.7, 0.7, true)
		elseif b.spareCrates > 0 then
			GameTooltip:AddLine(("%d crate%s without a bundle: Buy gets the cheapest bundle for each."):format(b.spareCrates, b.spareCrates == 1 and "" or "s"), 0.7, 0.7, 0.7, true)
		end
	elseif d.kind == "own" then
		OwnTooltip(d.own)
	elseif d.kind == "craft" then
		CraftTooltip(d.job)
	else
		GameTooltip:Hide()
		return
	end
	GameTooltip:Show()
end

local function GetRow(i)
	local row = rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, frame)
	row:SetSize(W - 34, ROW_H)
	row:SetPoint("TOPLEFT", 8, ROW_Y - (i - 1) * ROW_H)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.cols = {}
	for _, col in ipairs(COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", col.x - 8, 0)
		fs:SetWidth(col.w)
		fs:SetJustifyH(col.align)
		if fs.SetWordWrap then fs:SetWordWrap(false) end
		row.cols[col.key] = fs
	end
	row.buy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.buy:SetSize(44, 16)
	row.buy:SetPoint("RIGHT", -2, 0)
	row.buy:SetText("Buy")
	row.buy:SetScript("OnClick", function(self)
		local d = self:GetParent().data
		if d and d.kind == "combo" then ns.BuyCombo(d.combo)
		elseif d and d.kind == "bag" then ns.BuyMissing(d.bag)
		elseif d and d.kind == "own" then ns.FillOwned({ [d.own.crate.id] = true })
		elseif d and d.kind == "craft" then ns.CraftPress(d.job.item) end
	end)
	-- My crates: tick the crates to fill, then press the Fill button by the tabs
	row.tick = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.tick:SetSize(18, 18)
	row.tick:SetPoint("LEFT", 0, 0)
	row.tick:SetScript("OnClick", function(self)
		local d = self:GetParent().data
		if d and d.kind == "own" then
			local on = self:GetChecked() and true or nil
			S.ticked[d.own.crate.id] = on
			if on then ns.SetSell(d.own.crate.id, false) end
		end
		ns.UpdateUI(true)
	end)
	Tip(row.tick, "Tick the crates you want to fill, then press Fill ticked. All of this kind that you own are filled.")
	row.tick:Hide()
	row.sell = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.sell:SetSize(18, 18)
	row.sell:SetPoint("LEFT", 22, 0)
	row.sell:SetScript("OnClick", function(self)
		local d = self:GetParent().data
		if d and d.kind == "own" then ns.SetSell(d.own.crate.id, self:GetChecked() and true or false) end
		ns.UpdateUI(true)
	end)
	Tip(row.sell, "Put this crate on Item Sniper's sell list: the same as ticking it in the Bags tab of its selling window, and unticking here takes it off again. Item Sniper posts it at its own price. All of this kind in your bags are sold (not your bank).")
	row.sell:Hide()
	row:SetScript("OnEnter", RowTooltip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = row
	return row
end
for i = 1, ROWS do GetRow(i) end

-- scroll bar ---------------------------------------------------------------------------------

ns.offset = 0
local slider = CreateFrame("Slider", "CheapCratesSlider", frame)
slider:SetOrientation("VERTICAL")
slider:SetWidth(14)
slider:SetPoint("TOPRIGHT", -8, ROW_Y)
slider:SetHeight(ROWS * ROW_H)
slider:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
if slider.GetThumbTexture and slider:GetThumbTexture() then slider:GetThumbTexture():SetSize(14, 22) end
local sliderBg = slider:CreateTexture(nil, "BACKGROUND")
sliderBg:SetAllPoints()
sliderBg:SetColorTexture(1, 1, 1, 0.08)
slider:SetMinMaxValues(0, 0)
slider:SetValueStep(1)
if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
slider:SetValue(0)
local syncing = false
slider:SetScript("OnValueChanged", function(self, value)
	if syncing then return end
	local v = math.floor((value or 0) + 0.5)
	if v ~= ns.offset then ns.offset = v; ns.UpdateUI(true) end
end)

frame:EnableMouseWheel(true)
frame:SetScript("OnMouseWheel", function(self, delta)
	if ns.WheelActive() then ns.Press("wheel"); return end
	ns.offset = math.max(0, ns.offset - (delta or 0) * 3)
	ns.UpdateUI(true)
end)

-- goal row -----------------------------------------------------------------------------------

local goalLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
goalLabel:SetPoint("TOPLEFT", 12, -364)
goalLabel:SetText("Favor needed:")

local goalEdit = CreateFrame("EditBox", "CheapCratesGoalEdit", frame, "InputBoxTemplate")
goalEdit:SetSize(56, 20)
goalEdit:SetPoint("TOPLEFT", 104, -359)
goalEdit:SetAutoFocus(false)
goalEdit:SetNumeric(true)
goalEdit:SetMaxLetters(6)
goalEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus(); ns.PlanGoal(tonumber(self:GetText())) end)
goalEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
Tip(goalEdit, "How much Merchant's Favor you need. Plan finds the cheapest mix of crates and bundles that adds up to at least this much, and turns it into a shopping list. With \"Use bags + bank\" ticked, your own crates and materials count at their lowest auction house price (the Act/Favor column), so they are used only where that is the cheapest way.")

local planBtn = CreateFrame("Button", "CheapCratesPlanButton", frame, "UIPanelButtonTemplate")
planBtn:SetSize(56, 22)
planBtn:SetPoint("LEFT", goalEdit, "RIGHT", 6, 0)
planBtn:SetText("Plan")
planBtn:SetScript("OnClick", function() goalEdit:ClearFocus(); ns.PlanGoal(tonumber(goalEdit:GetText())) end)

local planText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
planText:SetPoint("LEFT", planBtn, "RIGHT", 10, 0)
planText:SetWidth(W - 250)
planText:SetJustifyH("LEFT")

-- buy bar ------------------------------------------------------------------------------------

local buyBtn = CreateFrame("Button", "CheapCratesBuyButton", frame, "UIPanelButtonTemplate")
buyBtn:SetSize(240, 28)
buyBtn:SetPoint("TOPLEFT", 10, -392)
buyBtn:SetText("BUY")
buyBtn:SetScript("OnClick", function() ns.Press("click") end)
Tip(buyBtn, "Buys the next item on the shopping list. One click, key press (Key Bindings > AddOns > Cheap Crates) or wheel tick per purchase. If the price is even a copper above the estimate, nothing is bought: a pop-up shows the new price and asks you to Accept or Cancel.")

local skipBtn = CreateFrame("Button", "CheapCratesSkipButton", frame, "UIPanelButtonTemplate")
skipBtn:SetSize(56, 22)
skipBtn:SetPoint("LEFT", buyBtn, "RIGHT", 6, 0)
skipBtn:SetText("Skip")
skipBtn:SetScript("OnClick", function() ns.SkipStep() end)
Tip(skipBtn, "Skip this item and go to the next one. Skipping a crate also drops the fill materials that were meant for it.")

local cancelBtn = CreateFrame("Button", "CheapCratesCancelButton", frame, "UIPanelButtonTemplate")
cancelBtn:SetSize(64, 22)
cancelBtn:SetPoint("LEFT", skipBtn, "RIGHT", 4, 0)
cancelBtn:SetText("Cancel")
cancelBtn:SetScript("OnClick", function() ns.CancelQueue() end)

local stepText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
stepText:SetPoint("LEFT", cancelBtn, "RIGHT", 10, 0)
stepText:SetWidth(W - 400)
stepText:SetJustifyH("LEFT")

local glow = frame:CreateTexture(nil, "BACKGROUND")
glow:SetPoint("TOPLEFT", buyBtn, "TOPLEFT", -4, 4)
glow:SetPoint("BOTTOMRIGHT", buyBtn, "BOTTOMRIGHT", 4, -4)
glow:SetColorTexture(0, 0.8, 0, 0.35)
glow:Hide()

local legend = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
legend:SetPoint("TOPLEFT", 12, -428)
legend:SetWidth(W - 24)
legend:SetJustifyH("LEFT")
ns.legend = legend

-------------------------------------------------------------------------------
-- Scroll wheel = BUY
-------------------------------------------------------------------------------

-- A wheel tick is a hardware event, so it may run the restricted purchase calls. While a
-- shopping list is active at the auction house, MOUSEWHEELUP/DOWN are override-bound to click
-- this (invisible) button; frames that scroll (lists, chat) still take the wheel first.
local wheelBtn = CreateFrame("Button", "CheapCratesWheelButton", UIParent)
wheelBtn:SetSize(1, 1)
wheelBtn:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50, 50)
wheelBtn:EnableMouse(false)
wheelBtn:SetScript("OnClick", function() ns.Press("wheel") end)

local bindOwner = CreateFrame("Frame")

-- only while the window is open: a hidden shopping list never buys on a stray scroll
function ns.WheelActive()
	return ns.db and not ns.paused and ns.db.wheel and S.ahOpen and frame:IsShown() and S.queue ~= nil and not S.queue.finished
end

function ns.ApplyWheelBinding()
	if not SetOverrideBindingClick or not ClearOverrideBindings then return end
	if InCombatLockdown and InCombatLockdown() then return end
	ClearOverrideBindings(bindOwner)
	if ns.WheelActive() then
		SetOverrideBindingClick(bindOwner, true, "MOUSEWHEELDOWN", "CheapCratesWheelButton")
		SetOverrideBindingClick(bindOwner, true, "MOUSEWHEELUP", "CheapCratesWheelButton")
	end
end

function ns.SetWheel(on)
	ns.db.wheel = on and true or false
	wheelCheck:SetChecked(ns.db.wheel)
	ns.ApplyWheelBinding()
	ns.Print("Scroll = BUY %s.", ns.db.wheel and "on: while a shopping list is active at the auction house, each wheel tick buys the next item" or "off")
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

local function SortCombos(list)
	local key, desc = ns.db.sortKey or "per", ns.db.sortDesc
	local function val(r)
		if key == "name" then return r.crate.name .. ":" .. ns.ItemName(r.fill.item) end
		if key == "favor" then return r.favor end
		return r[key]
	end
	table.sort(list, function(a, b)
		-- usable rows first, then priced but blocked, then unpriced
		local ra = a.eligible and 0 or (a.total and 1 or 2)
		local rb = b.eligible and 0 or (b.total and 1 or 2)
		if ra ~= rb then return ra < rb end
		local va, vb = val(a), val(b)
		if va == nil or vb == nil then
			if va ~= vb then return va ~= nil end
			return a.crate.name < b.crate.name
		end
		if va ~= vb then
			if desc then return va > vb end
			return va < vb
		end
		return (a.total or 0) < (b.total or 0)
	end)
end

local function CostCell(cost, ladder, need, missing, itemID)
	-- covered by what you own: say where it is
	if ladder.have >= need then
		if ns.BagCount(itemID) >= need then return "|cff00ff00bags|r" end
		return "|cff66ccffbank|r"
	end
	-- a key-pass price is exact for one unit and a floor for more
	if cost then
		local s = ns.Coins(cost)
		if ladder.est and need - ladder.have > 1 then s = "~" .. s end
		return s
	end
	if missing == "unscanned" then return "|cff888888?|r" end
	if missing == "short" then return "|cffff8800short|r" end
	return "|cffff4444none|r"
end

-- the Fill column of a crate row; a bundle that has to be crafted gets an orange (craft) next to
-- where the materials are (bags / bank) or what they cost
local function FillCell(r)
	if r.via ~= "craft" then return CostCell(r.fillCost, r.fillLadder, r.fill.qty, r.fillMissing, r.fill.item) end
	local s
	if r.fillCost == 0 then
		s = r.craft.inBags and "|cff00ff00bags|r" or "|cff66ccffbank|r"
	else
		s = (r.est and "~" or "") .. ns.Coins(r.fillCost)
	end
	return s .. " " .. ns.CRAFT_TAG
end
ns.FillCell = FillCell

local OLD_PRICES = 3600 -- seconds after which My crates says its prices are old

local function BuildData()
	local data = {}
	if ns.db.view == "crates" then
		local list = ns.Combos()
		ns.lastCombos = list
		local shown = {}
		for _, r in ipairs(list) do
			if not ns.db.bestOnly or r.bestOfCrate then shown[#shown + 1] = r end
		end
		SortCombos(shown)
		for _, r in ipairs(shown) do data[#data + 1] = { kind = "combo", combo = r } end
	elseif ns.db.view == "bags" then
		local rows, sum = ns.BagFill()
		local text
		if #rows == 0 then
			text = "|cff888888No Waylaid Crates or fill materials in your bags or bank.|r"
		else
			text = ("|cffffd100Can fill:|r |cff00ff00%d crate%s|r (%d Favor), %d from your bags right now"):format(sum.can, sum.can == 1 and "" or "s", sum.favor, sum.canNow)
			if sum.spareBundles > 0 then text = text .. ("   |cffaaaaaa%d bundle%s need a crate|r"):format(sum.spareBundles, sum.spareBundles == 1 and "" or "s") end
			if sum.spareCrates > 0 then text = text .. ("   |cffaaaaaa%d crate%s need a bundle|r"):format(sum.spareCrates, sum.spareCrates == 1 and "" or "s") end
		end
		data[1] = { kind = "text", text = text }
		for _, r in ipairs(rows) do data[#data + 1] = { kind = "bag", bag = r } end
		if #rows > 0 then data[#data + 1] = { kind = "text", text = "|cff66ccff* some in your bank|r  |cff888888(take them out to fill: filling needs the items in your bags)|r" } end
	elseif ns.db.view == "own" then
		local rows, sum = ns.OwnedCrates()
		if sum.count == 0 then
			data[1] = { kind = "text", text = "|cff888888No Waylaid Crates in your bags or bank.|r" }
			return data
		end
		local ticked, tickedN = ns.TickedCrates()
		local _, all = ns.OwnedCrates({ all = true, only = tickedN > 0 and ticked or nil })
		local text = ("|cffffd100You own %d crate%s:|r |cff00ff00fill %d|r, |cffffff00sell %d|r"):format(sum.count, sum.count == 1 and "" or "s", sum.fillN, sum.sellN)
		if sum.unknown > 0 then text = text .. (", |cff888888%d not priced (scan first)|r"):format(sum.unknown) end
		if all.fillN > 0 then text = text .. ("   |cffaaaaaa%s: %d crate%s, %d Favor, about %s to buy|r"):format(tickedN > 0 and "Ticked" or "Fill all", all.fillN, all.fillN == 1 and "" or "s", all.favor, ns.Coins(all.buy)) end
		data[1] = { kind = "text", text = text }
		if ns.db.lastScan and time() - ns.db.lastScan > OLD_PRICES then
			data[2] = { kind = "text", text = ("|cffff8800These prices are %s old, so Fill or Sell may be wrong: press Scan%s.|r"):format(Age(ns.db.lastScan), S.ahOpen and "" or " at the auction house") }
		end
		for _, r in ipairs(rows) do data[#data + 1] = { kind = "own", own = r } end
	elseif ns.db.view == "craft" then
		for _, j in ipairs(ns.CraftJobs()) do data[#data + 1] = { kind = "craft", job = j } end
		if #data == 0 then data[1] = { kind = "text", text = "|cff888888Nothing to craft. When a shopping list buys base materials for a bundle, what to craft shows up here.|r" } end
	else
		local q = S.queue
		if not q then
			data[1] = { kind = "text", text = "|cff888888No shopping list. Press Buy on a crate in the Crates tab, or enter the Favor you need below and press Plan.|r" }
		else
			if q.plan and #q.plan.groups > 0 then
				data[#data + 1] = { kind = "text", text = ("|cffffd100Crates to fill|r  (%d crate%s, %d Favor)"):format(#q.plan.units, #q.plan.units == 1 and "" or "s", q.plan.favor) }
				for _, g in ipairs(q.plan.groups) do data[#data + 1] = { kind = "group", group = g } end
			end
			if q.plan and q.plan.fromBank and #q.plan.fromBank > 0 then
				data[#data + 1] = { kind = "text", text = "|cffffd100Take from your bank|r  (already yours, so not bought)" }
				for _, f in ipairs(q.plan.fromBank) do
					data[#data + 1] = { kind = "text", text = ("    |cff66ccff%d x %s|r"):format(f.qty, ns.ItemName(f.itemID)) }
				end
			end
			if q.plan and q.plan.crafts and #q.plan.crafts > 0 then
				data[#data + 1] = { kind = "text", text = "|cffffa500Craft|r  (after buying: use your profession)" }
				for _, e in ipairs(q.plan.crafts) do
					local mats = {}
					for _, m in ipairs(e.recipe.mats) do mats[#mats + 1] = ("%d %s"):format(m.qty * e.crafts, ns.ItemName(m.item)) end
					data[#data + 1] = { kind = "text", text = ("    |cffffa500%d x %s|r  |cffaaaaaa(%s, %d made) from %s|r"):format(e.crafts, ns.ItemName(e.item), e.recipe.prof, e.makes, table.concat(mats, ", ")) }
				end
			end
			data[#data + 1] = { kind = "text", text = #q.steps > 0 and "|cffffd100To buy|r  (one BUY press each)" or "|cff00ff00Nothing to buy: you already have everything in your bags.|r" }
			for i, st in ipairs(q.steps) do data[#data + 1] = { kind = "step", step = st, index = i, current = (i == q.idx and not q.finished) } end
		end
	end
	return data
end

local STATUS = {
	pending = "|cff888888waiting|r", checking = "|cffccccccchecking|r", ready = "|cff00ff00ready|r",
	price = "|cffffff00price!|r", buying = "|cffffffffbuying|r", done = "|cff00ff00done|r",
	skipped = "|cff888888skipped|r", failed = "|cffff4444failed|r",
}

local function DrawOwn(c, o)
	local u = o.units[1]
	c.name:SetText((o.levelBlocked and "|cff888888" or "|cffffffff") .. o.crate.short .. "|r" .. (o.count > 1 and (" x" .. o.count) or "") .. (o.bank > 0 and "|cff66ccff*|r" or ""))
	c.crate:SetText(u.sale and ns.Coins(u.sale) or "|cffff4444none|r")
	if u.fill then
		c.fill:SetText(FillText(u.fill))
		c.fillc:SetText((u.fill.est and "~" or "") .. ns.Coins(u.fill.value))
		if u.fill.own then c.fillc:SetTextColor(1, 0.65, 0) end
		if u.sale then c.per:SetText(ns.Coins((u.fill.value + u.sale) / math.max(1, o.favor))) end
	else
		c.fillc:SetText(u.unscanned and "|cff888888?|r" or "|cffff4444none|r")
	end
	c.total:SetText(u.otherCost and ns.Coins(u.otherCost) or "-")
	c.favor:SetText(tostring(o.favor))
	c.actual:SetText(u.gain and not o.levelBlocked and ns.Coins(math.abs(u.gain)) or "-")
	local verdict
	if o.fillN > 0 and o.sellN > 0 then verdict = ("|cff00ff00Fill %d|r/|cffffff00%d|r"):format(o.fillN, o.sellN)
	elseif o.fillN > 0 then verdict = "|cff00ff00Fill|r"
	elseif o.sellN > 0 then verdict = "|cffffff00Sell|r"
	else verdict = "|cff888888?|r" end
	c.actualper:SetText(verdict)
end

local function DrawCraft(c, j)
	local r = ns.RECIPES[j.item]
	local can = ns.CraftsInBags(r)
	local mats = {}
	for _, m in ipairs(r.mats) do mats[#mats + 1] = ("%d %s"):format(m.qty * j.left, ns.ItemName(m.item)) end
	c.name:SetText(ns.ItemName(j.item))
	c.fill:SetText(table.concat(mats, ", "))
	c.crate:SetText(tostring(j.left))
	c.fillc:SetText((can >= j.left and "|cff00ff00" or can > 0 and "|cffffff00" or "|cffff4444") .. math.min(can, j.left) .. "|r")
	c.per:SetText(r.prof)
end

local ROW_BUTTON = { own = "Fill", craft = "Craft" } -- every other row's button says Buy

local function DrawRow(row, d)
	row.data = d
	local c = row.cols
	for _, col in ipairs(COLS) do c[col.key]:SetText(""); c[col.key]:SetWidth(col.w) end
	c.fillc:SetTextColor(1, 1, 1)
	c.actual:SetTextColor(1, 1, 1)
	c.actualper:SetTextColor(1, 1, 1)
	row.bg:SetColorTexture(0, 0, 0, 0)
	row.buy:Hide()
	row.buy:SetText(ROW_BUTTON[d.kind] or "Buy")
	row.tick:SetShown(d.kind == "own")
	row.sell:SetShown(d.kind == "own" and ns.CanSell())
	c.name:ClearAllPoints()
	c.name:SetPoint("LEFT", d.kind == "own" and 44 or 2, 0) -- room for the tick boxes
	if d.kind == "combo" then
		local r = d.combo
		local nameColor = r.levelBlocked and "|cff888888" or (r.cheapest and "|cff00ff00" or "|cffffffff")
		-- (N): how many of this crate the fill materials in your bags and bank can fill
		c.name:SetText(nameColor .. r.crate.short .. "|r" .. (r.ownedBundles > 0 and (" |cff00ff00(%d)|r"):format(r.ownedBundles) or ""))
		c.fill:SetText(("%d %s"):format(r.fill.qty, ns.ItemName(r.fill.item)))
		c.crate:SetText(CostCell(r.crateCost, r.crateLadder, 1, r.crateMissing, r.crate.id))
		c.fillc:SetText(FillCell(r))
		c.total:SetText(r.total and ((r.est and "~" or "") .. ns.Coins(r.total)) or "-")
		c.favor:SetText(tostring(r.favor) .. (r.favorEst and "|cff888888*|r" or ""))
		c.per:SetText(r.per and ns.Coins(r.per) or "-")
		-- Actual (and per Favor): what you own priced at its lowest auction house price; orange
		-- when using your own items gives up sales
		if r.actual then
			c.actual:SetText((r.est and "~" or "") .. ns.Coins(r.actual))
			c.actualper:SetText(ns.Coins(r.actualPer))
			if r.keptTotal and r.keptTotal > 0 then
				c.actual:SetTextColor(1, 0.65, 0)
				c.actualper:SetTextColor(1, 0.65, 0)
			end
		else
			local unknown = r.total and "|cff888888?|r" or "-"
			c.actual:SetText(unknown)
			c.actualper:SetText(unknown)
		end
		row.buy:SetShown(true)
		row.buy:SetEnabled(r.total ~= nil)
		if r.cheapest then row.bg:SetColorTexture(0, 0.6, 0, 0.18)
		elseif r.bestOfCrate and not ns.db.bestOnly and r.eligible then row.bg:SetColorTexture(1, 1, 1, 0.04) end
	elseif d.kind == "group" then
		local g = d.group
		c.name:SetWidth(470)
		c.name:SetText(("  %dx %s  |cffaaaaaawith %d %s each|r"):format(g.count, g.crate.short, g.fill.qty, ns.ItemName(g.fill.item)) .. (g.fill.recipe and (" " .. ns.CRAFT_TAG) or ""))
		c.total:SetText(ns.Coins(g.cost))
		c.favor:SetText("+" .. g.favor)
		c.per:SetText("")
	elseif d.kind == "bag" then
		local b = d.bag
		local color = b.levelBlocked and "|cff888888" or (b.can > 0 and "|cff00ff00" or "|cffffffff")
		c.name:SetText(color .. b.crate.short .. "|r")
		local parts = {}
		for _, p in ipairs(b.parts) do
			local name = ns.ItemName(p.fill.item)
			if p.n > 0 then
				local fromBank = p.n - p.nBags
				parts[#parts + 1] = ("%dx %s"):format(p.n, name) .. (fromBank > 0 and (" |cff66ccff(%d bank)|r"):format(fromBank) or "") .. (p.craft and (" " .. ns.CRAFT_TAG) or "")
			else parts[#parts + 1] = ("|cff888888%d/%d %s|r"):format(p.have, p.fill.qty, name) end
		end
		c.fill:SetText(#parts > 0 and table.concat(parts, ", ") or "|cff888888none|r")
		c.crate:SetText(tostring(b.crates) .. (b.cratesBank > 0 and "|cff66ccff*|r" or ""))
		c.fillc:SetText(tostring(b.bundles) .. (b.bundlesBank > 0 and "|cff66ccff*|r" or ""))
		c.total:SetText(b.can > 0 and ("|cff00ff00%d|r"):format(b.can) or "0")
		c.favor:SetText(b.favor > 0 and tostring(b.favor) or "")
		if b.spareBundles > 0 then
			c.per:SetText(("+%d crate%s"):format(b.spareBundles, b.spareBundles == 1 and "" or "s"))
		elseif b.spareCrates > 0 then
			c.per:SetText(("+%d bundle%s"):format(b.spareCrates, b.spareCrates == 1 and "" or "s"))
		end
		row.buy:SetShown(true)
		row.buy:SetEnabled(not b.levelBlocked and (b.spareBundles > 0 or b.spareCrates > 0))
		if b.can > 0 then row.bg:SetColorTexture(0, 0.6, 0, 0.12) end
	elseif d.kind == "own" then
		DrawOwn(c, d.own)
		c.name:SetWidth(COLS[1].w - 42)
		local canFill = not d.own.levelBlocked and d.own.units[1].fill ~= nil
		row.buy:SetShown(true)
		row.buy:SetEnabled(canFill)
		row.tick:SetEnabled(canFill)
		row.sell:SetEnabled(d.own.count > d.own.bank)
		row.sell:SetChecked(ns.OnSellList(d.own.crate.id))
		row.tick:SetChecked(canFill and S.ticked[d.own.crate.id] or false)
		if d.own.fillN > 0 then row.bg:SetColorTexture(0, 0.6, 0, 0.12) end
	elseif d.kind == "craft" then
		DrawCraft(c, d.job)
		row.buy:SetShown(true)
		row.buy:SetEnabled(true)
	elseif d.kind == "step" then
		local st = d.step
		local crate = ns.CRATE_BY_ID[st.itemID]
		c.name:SetText((crate and "Crate: " .. crate.short) or ns.ItemName(st.itemID))
		c.fill:SetText(tostring(st.qty) .. ((st.got > 0 and st.got < st.qty) and (" (%d bought)"):format(st.got) or ""))
		c.crate:SetText((st.have or 0) > 0 and tostring(st.have) or "")
		c.total:SetText(ns.Coins(st.budget))
		c.favor:SetText(STATUS[st.status] or st.status)
		c.per:SetText(st.paid > 0 and ns.Coins(st.paid) or "")
		if d.current then row.bg:SetColorTexture(1, 0.82, 0, 0.15) end
	else
		c.name:SetWidth(W - 60)
		c.name:SetText(d.text or "")
	end
end

local lastDraw, dirty = 0, false

local function Draw()
	if frame.collapsed then dirty = true; return end -- folded: redraw on expand
	lastDraw, dirty = GetTime(), false
	local db = ns.db
	if not db then return end
	local view = db.view or "crates"

	bagsCheck:SetChecked(db.useBags)
	bestCheck:SetChecked(db.bestOnly)
	wheelCheck:SetChecked(db.wheel)
	craftCheck:SetChecked(db.useCrafting ~= false)
	cratesTab:SetEnabled(view ~= "crates")
	shopTab:SetEnabled(view ~= "shop")
	bagsTab:SetEnabled(view ~= "bags")
	ownTab:SetEnabled(view ~= "own")
	craftTab:SetEnabled(view ~= "craft")
	local owned, jobs = 0, #ns.CraftJobs()
	for _, c in ipairs(ns.CRATES) do
		local bags, bank = ns.ItemCounts(c.id)
		owned = owned + bags + bank
	end
	ownTab:SetText(owned > 0 and ("My crates (%d)"):format(owned) or "My crates")
	craftTab:SetText(jobs > 0 and ("Crafting (%d)"):format(jobs) or "Crafting")
	tabBtn:SetShown(view == "own" or view == "craft")
	local _, ticked = ns.TickedCrates()
	tabBtn:SetText(view == "craft" and "Clear list" or ticked > 0 and ("Fill ticked (%d)"):format(ticked) or "Fill all my crates")
	tabBtn:SetEnabled(view == "own" and owned > 0 or view == "craft" and jobs > 0)
	legend:SetText(LEGEND[view] or "")
	local _, bagSum = ns.BagFill()
	bagsTab:SetText(bagSum.can > 0 and ("Bags & bank (%d)"):format(bagSum.can) or "Bags & bank")
	bagsCheck.label:SetText(db.useBank == false and "Use bag items" or "Use bags + bank")
	local q = S.queue
	shopTab:SetText((q and not q.finished) and ("Shopping list (%d)"):format(#q.steps - q.idx + 1) or "Shopping list")

	-- scan status
	scanBtn:SetText(S.scan and "Stop" or "Scan")
	scanBtn:SetEnabled(S.ahOpen and not (q and not q.finished) or S.scan ~= nil)
	local progress = ns.ScanProgress()
	if progress then
		scanText:SetText("|cffffff00" .. progress .. "|r")
	elseif S.ahOpen and q and not q.finished then
		scanText:SetText("|cffff8800List active: Cancel it to scan|r")
	elseif db.lastScan then
		scanText:SetText(("Prices from %s ago"):format(Age(db.lastScan)) .. (S.ahOpen and "" or "  |cff888888(AH closed)|r"))
	else
		scanText:SetText(S.ahOpen and "Not scanned yet: press Scan" or "|cff888888Open the auction house and press Scan|r")
	end

	local favor = ns.CurrentFavor()
	favorText:SetText(favor and ("Merchant's Favor: |cffffffff%d|r"):format(favor) or "")

	if view == "crates" then
		viewHint:SetText(ns.db.bestOnly and "Cheapest bundle per crate" or "Every crate + bundle, cheapest per Favor first")
	elseif view == "bags" then
		viewHint:SetText("Buy gets what is missing to pair them up")
	elseif view == "own" or view == "craft" then
		viewHint:SetText("") -- the button is there
	else
		viewHint:SetText(q and q.title or "")
	end

	for _, col in ipairs(COLS) do
		local text = HEADERS[view][col.key] or ""
		if view == "crates" and SORTABLE[col.key] == (db.sortKey or "per") then
			text = text .. (db.sortDesc and " v" or " ^")
		end
		headers[col.key].text:SetText(text)
	end

	-- rows
	local data = BuildData()
	local maxOffset = math.max(0, #data - ROWS)
	if ns.offset > maxOffset then ns.offset = maxOffset end
	if view == "shop" and q and not q.finished and ns.followedIdx ~= q.idx then
		-- bring the current step into view when the list moves on (scrolling stays free otherwise)
		ns.followedIdx = q.idx
		for i, d in ipairs(data) do
			if d.current then
				if i <= ns.offset then ns.offset = math.max(0, i - 2)
				elseif i > ns.offset + ROWS then ns.offset = math.min(maxOffset, i - ROWS + 1) end
				break
			end
		end
	end
	for i = 1, ROWS do
		local row = rows[i]
		local d = data[ns.offset + i]
		if d then DrawRow(row, d); row:Show() else row.data = nil; row:Hide() end
	end
	syncing = true
	slider:SetMinMaxValues(0, maxOffset)
	slider:SetValue(ns.offset)
	syncing = false
	slider:SetShown(maxOffset > 0)

	-- plan summary
	if q and q.plan and q.plan.target then
		local p = q.plan
		if p.short then
			planText:SetText(("|cffff4444Only %d Favor can be bought right now|r (%d crates, %s)."):format(p.favor, #p.units, ns.Coins(p.cost)))
		else
			planText:SetText(("%d Favor from %d crate%s for %s%s  (%s per Favor)"):format(p.favor, #p.units, #p.units == 1 and "" or "s",
				ns.Coins(p.cost), p.kept > 0 and (" + |cffffa500%s of your own items|r"):format(ns.Coins(p.kept)) or "", ns.Coins((p.cost + p.kept) / math.max(1, p.favor))))
		end
	elseif q and q.plan then
		planText:SetText(("Shopping list: %s"):format(q.title or ""))
	else
		planText:SetText("|cff888888Type the Favor you need and press Plan for the cheapest way to get it.|r")
	end

	-- buy bar
	local st = ns.CurrentStep()
	buyBtn:SetText(ns.BuyButtonText())
	buyBtn:SetEnabled(st ~= nil and S.ahOpen and (st.status == "ready" or st.status == "price"))
	skipBtn:SetEnabled(st ~= nil and st.status ~= "buying")
	cancelBtn:SetEnabled(q ~= nil)
	if st then
		local stepNo = ("|cff888888%d/%d|r  "):format(q.idx, #q.steps)
		stepText:SetText(stepNo .. ns.StepText(st) .. (S.ahOpen and "" or "  |cff888888(open the auction house)|r"))
	elseif q and q.finished then
		stepText:SetText(("|cff00ff00Done.|r Spent %s."):format(ns.Coins(q.spent)))
	else
		stepText:SetText("")
	end
	glow:SetShown(st ~= nil and S.ahOpen and st.status == "ready")
end

-- force = draw now; otherwise at most ~6 times a second
function ns.UpdateUI(force)
	if not frame:IsShown() then dirty = true; return end
	if force or GetTime() - lastDraw > 0.15 then Draw() else dirty = true end
end

function ns.DrawIfDirty()
	if dirty and frame:IsShown() and GetTime() - lastDraw > 0.15 then Draw() end
end

frame:SetScript("OnShow", function(self)
	if ns.paused then self:Hide(); return end -- paused: no window opens (Pause.lua)
	self:Raise()
	ns.followedIdx = nil; Draw(); ns.ApplyWheelBinding()
	if ns.RefreshMinimizeAll then ns.RefreshMinimizeAll() end
end)
-- the window closing puts the addon to sleep (S20): what ran at the auction house stops
frame:SetScript("OnHide", function()
	if S.scan and not ns.paused then
		ns.StopScan(true)
		ns.Say("window closed: scan stopped.")
	end
	local st = ns.CurrentStep and ns.CurrentStep()
	if st and st.status == "checking" then st.status = "pending" end
	if ns.HidePricePopup then ns.HidePricePopup() end -- its Accept would do nothing while asleep
	ns.ApplyWheelBinding()
	if ns.RefreshMinimizeAll then ns.RefreshMinimizeAll() end
end)

function ns.Show()
	if ns.paused then if ns.ShowSettings then ns.ShowSettings() end; return end
	frame:ClearAllPoints()
	if ns.db.pos then
		frame:SetPoint(ns.db.pos[1], UIParent, ns.db.pos[2], ns.db.pos[3], ns.db.pos[4])
	elseif AuctionHouseFrame and S.ahOpen then
		frame:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 4, 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
	end
	frame:Show()
	Draw()
end

function ns.Hide() frame:Hide() end

function ns.Toggle()
	if frame:IsShown() then frame:Hide() else ns.Show() end
end
function CheapCrates_Toggle()
	if ns.paused then if ns.ShowSettings then ns.ShowSettings() end; return end -- paused: the key opens the settings
	if ns.db then ns.Toggle() end
end
