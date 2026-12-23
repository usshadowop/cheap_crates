--[[
	Cheap Crates - the Pause switch (S13 in wow_addon_notes, research/OFF-SWITCH.md).

	Ticked, the addon does nothing and its window does not open, until it is unticked: no event reaches a
	handler (except the ones in PAUSE_OK), the per-frame driver stops, the BUY key and the scroll wheel do
	nothing. The settings window, the Options > AddOns page, the minimap button (it opens the settings) and
	/crates pause | settings | help | version keep working. No /reload, nothing changed in the AddOns list.
	The value is saved, so a paused addon stays paused over a /reload and says so at login.
]]

local _, ns = ...
local S = ns.S

ns.paused = false
-- events a paused addon still takes: loading and saving, and the game saying a window closed
ns.PAUSE_OK = { ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_LOGOUT = true,
	AUCTION_HOUSE_CLOSED = true, BANKFRAME_CLOSED = true, TRADE_SKILL_SHOW = true, TRADE_SKILL_CLOSE = true }

-- every top-level window of the addon but the settings window
ns.PAUSE_WINDOWS = { "CheapCratesFrame" }

local held = {} -- open when the pause began, opened again when it ends

-- what the addon was in the middle of stops, the way its own Stop does
local function StopWork()
	if ns.StopScan then ns.StopScan(true) end
	if S.pendingCommodity and C_AuctionHouse and C_AuctionHouse.CancelCommoditiesPurchase then
		C_AuctionHouse.CancelCommoditiesPurchase()
	end
	S.pendingCommodity, S.pendingItem = nil, nil
	if ns.HidePricePopup then ns.HidePricePopup() end
	local st = ns.CurrentStep and ns.CurrentStep()
	if st and (st.status == "checking" or st.status == "buying" or st.status == "ready") then st.status = "pending" end
end

function ns.SetPaused(on, quiet)
	on = on and true or false
	if ns.db then ns.db.paused = on end
	if ns.paused == on then
		if ns.RefreshOptions then ns.RefreshOptions() end
		return
	end
	if on then
		StopWork()
		held = {}
		for _, name in ipairs(ns.PAUSE_WINDOWS) do
			local f = _G[name]
			if f and f:IsShown() then held[#held + 1] = f end
		end
		ns.paused = true
		for _, f in ipairs(held) do f:Hide() end
		if ns.ApplyWheelBinding then ns.ApplyWheelBinding() end
		if not quiet then ns.Say("paused: nothing runs and the window does not open until Pause is unticked (the settings, or /crates pause off).") end
	else
		ns.paused = false
		for _, f in ipairs(held) do f:Show() end
		held = {}
		if ns.ApplyWheelBinding then ns.ApplyWheelBinding() end
		if ns.UpdateUI then ns.UpdateUI(true) end
		if not quiet then ns.Say("resumed.") end
	end
	if ns.RefreshOptions then ns.RefreshOptions() end
	if ns.MinimapRefresh then ns.MinimapRefresh() end
end

-- the slash word
function ns.PauseCommand(rest)
	local a = (rest or ""):lower():match("^%s*(%S*)")
	if a == "on" then ns.SetPaused(true)
	elseif a == "off" then ns.SetPaused(false)
	elseif a == "" then ns.SetPaused(not ns.paused)
	else ns.Say("/crates pause [on | off] (now %s)", ns.paused and "paused" or "running") end
end
