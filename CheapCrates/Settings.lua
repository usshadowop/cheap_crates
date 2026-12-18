--[[
	Cheap Crates - the settings, in two places that match exactly (S5 in wow_addon_notes,
	research/OPTIONS-MENUS.md): the settings window opened by the cog by the X (or /crates settings), and
	the page under Options > AddOns > Cheap Crates. Both are built by BuildControls from the one OPTIONS
	list below: same options, same order, same sections, a "?" help icon by every option. A new option goes
	in OPTIONS and appears in both. The version is shown at the top of the settings window, and nowhere else.
]]

local ADDON_NAME, ns = ...

function ns.Version()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	return (get and get(ADDON_NAME, "Version")) or "?"
end

local function db() return ns.db end

-- every setter runs as the player's own act: its chat line answers even with the window closed (S20)
local function Changed()
	if ns.UpdateUI then ns.UpdateUI(true) end
	if ns.ApplyWheelBinding then ns.ApplyWheelBinding() end
end

local OPTIONS = {
	{ header = "Pause" },
	{ key = "paused", label = "Pause Cheap Crates",
		help = "Turns the whole addon off until you untick this: no scanning, no buying, the BUY key and the scroll wheel do nothing, and the window does not open. No /reload needed. While paused, the minimap button and /crates open these settings. Also /crates pause.",
		get = function() return ns.paused end, set = function(v) ns.SetPaused(v) end, default = false },

	{ header = "Prices and plans" },
	{ key = "useBags", label = "Use bags + bank",
		help = "Count crates and fill materials you already own. What you own is used first and costs nothing, so the planner buys only what is missing. Same as the tick box on the main window.",
		get = function() return db().useBags end, set = function(v) db().useBags = v; Changed() end, default = true },
	{ key = "useBank", label = "Count the bank too",
		help = "Include what is in your bank in what you own. Untick to count your bags only (the tick box above then reads \"Use bag items\"). Also /crates bank on|off.",
		get = function() return db().useBank ~= false end, set = function(v) db().useBank = v; Changed() end, default = true },
	{ key = "bestOnly", label = "Best fill only",
		help = "On the Crates tab, show one row per crate with its cheapest bundle, instead of every crate + bundle.",
		get = function() return db().bestOnly end, set = function(v) db().bestOnly = v; Changed() end, default = false },
	{ key = "respectLevel", label = "Leave out crates above your level",
		help = "Crates you are too low to use are shown in grey and left out of plans. Also /crates levels on|off.",
		get = function() return db().respectLevel end, set = function(v) db().respectLevel = v; Changed() end, default = true },
	{ key = "stackCheck", label = "Leave out bundles bigger than one stack",
		help = "Crates are reported to need the whole bundle in a single stack, so a bundle bigger than the item's stack size is shown in red and left out of plans. Untick if the crates do accept two stacks. Also /crates stackcheck on|off.",
		get = function() return db().stackCheck end, set = function(v) db().stackCheck = v; Changed() end, default = true },
	{ key = "tolerance", kind = "number", label = "Price may rise by (%)", min = 0, max = 100,
		help = "How far an item's price may rise above the planned price before BUY stops and asks you to accept the new price. 0 to 100, default 5. Also /crates tolerance <percent>.",
		get = function() return db().tolerance or 5 end, set = function(v) db().tolerance = v; Changed() end, default = 5 },

	{ header = "Buying" },
	{ key = "wheel", label = "Scroll = BUY",
		help = "While a shopping list is active at the auction house and the Cheap Crates window is open, every mouse wheel tick presses BUY. The wheel never accepts a price that rose above the plan: that needs a click. Same as the tick box on the main window.",
		get = function() return db().wheel end, set = function(v) ns.SetWheel(v) end, default = true },

	{ header = "Window" },
	{ key = "autoShow", label = "Open with the auction house",
		help = "Open the Cheap Crates window by itself when the auction house opens. Off by default: open it from the minimap button or /crates. Also /crates autoshow on|off.",
		get = function() return db().autoShow end, set = function(v) db().autoShow = v end, default = false },
	{ key = "minimap", label = "Show minimap button",
		help = "Show the Cheap Crates button on the minimap. Left-click opens the window, right-click the Bags & bank tab. Also /crates minimap on|off.",
		get = function() return not db().minimap.hide end, set = function(v) ns.SetMinimapShown(v) end, default = true },
}
ns.OPTIONS = OPTIONS

local refreshers = {}

local function Help(q, o)
	q:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(o.label, 1, 1, 1)
		GameTooltip:AddLine(o.help, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	q:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- lays out every section, control and "?" icon from OPTIONS; returns its Refresh and the height used
local function BuildControls(parent, x, y)
	local top = y
	local controls = {}
	for _, o in ipairs(OPTIONS) do
		if o.header then
			if y ~= top then y = y - 6 end
			local h = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			h:SetPoint("TOPLEFT", x, y)
			h:SetText(o.header)
			y = y - 22
		else
			local label, anchor
			if o.kind == "number" then
				local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
				eb:SetSize(40, 20)
				eb:SetPoint("TOPLEFT", x + 8, y)
				eb:SetAutoFocus(false)
				eb:SetNumeric(true)
				eb:SetMaxLetters(3)
				local function Apply(self)
					local v = tonumber(self:GetText())
					if v then
						v = math.max(o.min or v, math.min(o.max or v, math.floor(v)))
						ns.Ask(o.set, v)
					end
					self:SetText(tostring(o.get()))
					ns.RefreshOptions()
				end
				eb:SetScript("OnEnterPressed", function(self) Apply(self); self:ClearFocus() end)
				eb:SetScript("OnEditFocusLost", Apply)
				eb:SetScript("OnEscapePressed", function(self) self:SetText(tostring(o.get())); self:ClearFocus() end)
				label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				label:SetPoint("LEFT", eb, "RIGHT", 6, 0)
				controls[#controls + 1] = { o = o, edit = eb }
			else
				local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
				cb:SetSize(24, 24)
				cb:SetPoint("TOPLEFT", x, y)
				cb:SetScript("OnClick", function(self)
					ns.Ask(o.set, self:GetChecked() and true or false)
					ns.RefreshOptions()
				end)
				label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
				controls[#controls + 1] = { o = o, check = cb }
			end
			label:SetText(o.label)
			local q = CreateFrame("Button", nil, parent)
			q:SetSize(14, 14)
			q:SetPoint("LEFT", label, "RIGHT", 4, 0)
			q:SetNormalTexture("Interface\\Common\\help-i")
			q._helpIcon = true
			Help(q, o)
			controls[#controls].help = q
			y = y - 26
		end
	end
	local function Refresh()
		if not ns.db then return end
		for _, c in ipairs(controls) do
			if c.check then c.check:SetChecked(c.o.get() and true or false) end
			if c.edit and not c.edit:HasFocus() then c.edit:SetText(tostring(c.o.get())) end
		end
	end
	refreshers[#refreshers + 1] = Refresh
	return Refresh, top - y, controls
end

-- a scrolling list (S17): the controls go into a scroll child, so a long list never runs off the screen
local function ScrollArea(parent, name, topY, width)
	local sf = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 8, topY)
	sf:SetPoint("BOTTOMRIGHT", -28, 8)
	local content = CreateFrame("Frame", nil, sf)
	content:SetSize(width, 10)
	sf:SetScrollChild(content)
	return sf, content
end

function ns.RefreshOptions()
	for _, r in ipairs(refreshers) do r() end
end

-------------------------------------------------------------------------------
-- The settings window (the cog by the X)
-------------------------------------------------------------------------------

local SW, CHROME = 380, 64 -- width; title bar + version line + bottom edge

local win = CreateFrame("Frame", "CheapCratesSettings", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
ns.settingsFrame = win
win:SetSize(SW, 400)
win:SetFrameStrata("HIGH")
win:SetMovable(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetClampedToScreen(true)
win:Hide()
if win.SetBackdrop then
	win:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	win:SetBackdropColor(0, 0, 0, 1)
end
ns.Solidify(win)
win:SetScript("OnDragStart", function(self) self:Raise(); self:StartMoving() end)
win:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relPoint, x, y = self:GetPoint()
	ns.db.settingsPos = { point, relPoint, x, y }
end)
if UISpecialFrames then table.insert(UISpecialFrames, "CheapCratesSettings") end -- Escape closes it (S21)

local stitle = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
stitle:SetPoint("TOPLEFT", 12, -10)
stitle:SetText("Cheap Crates settings")

local sclose = CreateFrame("Button", nil, win, "UIPanelCloseButton")
sclose:SetPoint("TOPRIGHT", 2, 2)
sclose:SetScript("OnClick", function() win:Hide() end)

local version = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
version:SetPoint("TOPLEFT", 12, -30)
ns.settingsVersionText = version

ns.AddMinimize(win, "settings", sclose, 28, { stitle, sclose }, function() if win.FitHeight then win.FitHeight() end end)

local _, winContent = ScrollArea(win, "CheapCratesSettingsScroll", -46, SW - 40)
local winRefresh, listH = BuildControls(winContent, 4, -4)
winContent:SetHeight(listH + 8)

-- at most about 85% of the screen's height; the list scrolls past that (S17)
local function FitHeight()
	if win.collapsed then return end
	local maxH = (UIParent:GetHeight() or 768) * 0.85
	win:SetHeight(math.min(listH + 8 + CHROME, maxH))
end
win.FitHeight = FitHeight
ns.SettingsMaxHeight = function() return (UIParent:GetHeight() or 768) * 0.85 end

win:SetScript("OnShow", function(self)
	self:Raise()
	version:SetText("Version " .. ns.Version())
	FitHeight()
	winRefresh()
	if ns.RefreshMinimizeAll then ns.RefreshMinimizeAll() end
end)
win:SetScript("OnHide", function() if ns.RefreshMinimizeAll then ns.RefreshMinimizeAll() end end)

function ns.ShowSettings()
	if not ns.db then return end
	win:ClearAllPoints()
	local p = ns.db.settingsPos
	if p then
		win:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	elseif ns.frame and ns.frame:IsShown() then
		win:SetPoint("TOPLEFT", ns.frame, "TOPRIGHT", 4, 0)
	else
		win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	end
	win:Show()
	win:Raise()
end

function ns.ToggleSettings()
	if win:IsShown() then win:Hide() else ns.ShowSettings() end
end

-------------------------------------------------------------------------------
-- The page under Options > AddOns (a canvas page built by the same BuildControls)
-------------------------------------------------------------------------------

function ns.InitOptions()
	if ns.optionsCategory or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local page = CreateFrame("Frame", "CheapCratesOptionsPage")
	page:Hide()
	local head = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	head:SetPoint("TOPLEFT", 16, -16)
	head:SetText("Cheap Crates")
	local _, content = ScrollArea(page, "CheapCratesOptionsScroll", -44, 560)
	local refresh, h = BuildControls(content, 8, -4)
	content:SetHeight(h + 8)
	page.OnRefresh = refresh
	page.OnDefault = function()
		for _, o in ipairs(OPTIONS) do
			if o.set and o.default ~= nil then ns.Ask(o.set, o.default) end
		end
		ns.RefreshOptions()
	end
	page:SetScript("OnShow", refresh)
	local category = Settings.RegisterCanvasLayoutCategory(page, "Cheap Crates")
	Settings.RegisterAddOnCategory(category)
	ns.optionsCategory = category
	ns.optionsPage = page
end
