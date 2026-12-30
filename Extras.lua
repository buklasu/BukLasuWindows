-- Things of the game's own that stand on the screen: warnings, zone names, buffs, debuffs.
-- Each can get a place and a size of its own, or be hidden. Untouched ones stay as the game has them.
local _, ns = ...

-- point: the corner that keeps its place when the thing grows. x, y: the game's own place, for the
-- menu, from that edge of the screen. keep: always on the screen, so it is shown again after hiding.
ns.SPOTS = {
	{ id = "warn", label = "Red warnings", frame = "UIErrorsFrame", point = "TOP", x = 0, y = -122, w = 420, h = 44, keep = true },
	{ id = "zone", label = "Zone name", frame = "ZoneTextFrame", also = "SubZoneTextFrame", point = "TOP", x = 0, y = -128, w = 420, h = 90 },
	{ id = "raid", label = "Raid warnings", frame = "RaidWarningFrame", point = "TOP", x = 0, y = -182, w = 460, h = 50 },
	{ id = "boss", label = "Boss messages", frame = "RaidBossEmoteFrame", point = "TOP", x = 0, y = -240, w = 460, h = 50 },
	{ id = "buffs", label = "Buffs", frame = "BuffFrame", also = "TemporaryEnchantFrame", point = "TOPRIGHT", x = -230, y = -13, w = 330, h = 80, keep = true },
	{ id = "debuffs", label = "Debuffs", frame = "DebuffFrame", point = "TOPRIGHT", x = -230, y = -145, w = 330, h = 40, keep = true },
}
local byId, state = {}, {}
for _, s in ipairs(ns.SPOTS) do byId[s.id] = s end

local function Saved(id) return ns.db.spots[id] end

-- The corner's place in UIParent units, from the bottom left of the screen.
local function Corner(frame, point)
	local left, right, top = frame:GetLeft(), frame:GetRight(), frame:GetTop()
	if not left or not right or not top then return end
	local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return (point == "TOP" and (left + right) / 2 or right) * k, top * k
end

local waiting = {}
local function Apply(id)
	local spot, saved = byId[id], Saved(id)
	local frame, st = _G[spot.frame], state[id]
	if not frame or (not saved and not st) then return end
	if InCombatLockdown() and frame:IsProtected() then waiting[id] = true return end
	if not st then
		st = { scale = frame:GetScale(), points = {} }
		for i = 1, frame:GetNumPoints() do st.points[i] = { frame:GetPoint(i) } end
		state[id] = st
		-- The game, its Edit Mode or Offhand may put it back: ours returns right after, but never in an endless argument.
		local function again()
			if st.busy or st.queued or not Saved(id) then return end
			local now = GetTime()
			if now - (st.from or -10) > 5 then st.from, st.times = now, 0 end
			if st.times >= 3 then return end
			st.times, st.queued = st.times + 1, true
			C_Timer.After(0, function() st.queued = nil pcall(Apply, id) end)
		end
		-- Frames of the game's Edit Mode have a second, plain version of these.
		for _, name in ipairs({ "SetPoint", "SetPointBase", "SetScale", "SetScaleBase" }) do
			if frame[name] then hooksecurefunc(frame, name, again) end
		end
		for _, name in ipairs({ spot.frame, spot.also }) do
			local f = _G[name]
			if f then
				f:HookScript("OnShow", function(self)
					local s = Saved(id)
					if s and s.hide and not (InCombatLockdown() and self:IsProtected()) then self:Hide() end
				end)
			end
		end
	end
	st.busy = true
	local clear, point = frame.ClearAllPointsBase or frame.ClearAllPoints, frame.SetPointBase or frame.SetPoint
	local scale = saved and saved.scale or 1
	if scale ~= 1 or st.scaled then
		local setScale = frame.SetScaleBase or frame.SetScale
		setScale(frame, st.scale * scale)
		if spot.also and _G[spot.also] and spot.id == "zone" then _G[spot.also]:SetScale(scale) end
		st.scaled = scale ~= 1
	end
	if saved and saved.pos then
		local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		clear(frame)
		point(frame, spot.point, UIParent, "BOTTOMLEFT", saved.pos[1] / k, saved.pos[2] / k)
		st.moved = true
	elseif st.moved then
		st.moved = nil
		clear(frame)
		for _, p in ipairs(st.points) do point(frame, unpack(p)) end
	end
	local hide = saved and saved.hide or false
	if hide ~= (st.hidden or false) then
		st.hidden = hide
		for _, name in ipairs({ spot.frame, spot.also }) do
			local f = _G[name]
			if f then if hide then f:Hide() elseif spot.keep then f:Show() end end
		end
	end
	st.busy = nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
	for id in pairs(waiting) do waiting[id] = nil pcall(Apply, id) end
end)

function ns.GetSpot(id, key)
	local s = Saved(id)
	return s and s[key]
end

-- key: pos ({ x, y }), scale or hide. nil goes back to the game's own.
function ns.SetSpot(id, key, value)
	local s = Saved(id) or {}
	if value == false or (key == "scale" and value == 1) then value = nil end
	s[key] = value
	if s.pos == nil and s.scale == nil and s.hide == nil then s = nil end
	ns.db.spots[id] = s
	if state[id] then state[id].times = 0 end
	pcall(Apply, id)
end

function ns.ResetSpot(id)
	ns.db.spots[id] = nil
	pcall(Apply, id)
end

-- Where it is, or where the game would show it: the corner's x and y, then its size without its scale.
function ns.SpotPlace(id)
	local spot, saved = byId[id], Saved(id)
	local frame = _G[spot.frame]
	local w, h, x, y = spot.w, spot.h, nil, nil
	if frame then
		local fw, fh = frame:GetSize()
		if spot.point == "TOPRIGHT" and fw and fw > 30 and fh > 20 then w, h = fw, fh end
		x, y = Corner(frame, spot.point)
	end
	if saved and saved.pos then x, y = saved.pos[1], saved.pos[2] end
	if not x then
		x = (spot.point == "TOP" and UIParent:GetWidth() / 2 or UIParent:GetWidth()) + spot.x
		y = UIParent:GetHeight() + spot.y
	end
	return x, y, w, h
end

-- Another addon keeps it hidden under a hidden parent (BasicBuffHide does that to the buffs).
function ns.SpotTaken(id)
	local frame = _G[byId[id].frame]
	local parent = frame and frame:GetParent()
	return parent and parent ~= UIParent and not parent:IsShown() or false
end

-- EllesmereUI draws both itself, so the game's own are only in the way.
function ns.HasOwnAuras()
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIUnitFrames") and true or false
end

-- Settings of older versions
function ns.LoadSpots()
	local db = ns.db
	if db.spots then return end
	db.spots = {}
	if db.hideBuffs or ns.HasOwnAuras() then db.spots.buffs, db.spots.debuffs = { hide = true }, { hide = true } end
	if db.bigWarnings then db.spots.warn = { scale = 1.45, pos = { UIParent:GetWidth() / 2, UIParent:GetHeight() - 200 } } end
	db.hideBuffs, db.bigWarnings = nil, nil
end

function ns.ApplyExtras()
	for _, s in ipairs(ns.SPOTS) do pcall(Apply, s.id) end
end

function ns.TestWarning()
	if UIErrorsFrame then UIErrorsFrame:AddMessage("Not enough mana", 1, 0.1, 0.1) end
end
