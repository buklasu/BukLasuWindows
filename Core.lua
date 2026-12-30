-- Keeps the scale and position of every managed window.
local _, ns = ...
BukLasuWindowsAPI = ns -- the BukLasu menu at the map edits these settings

ns.MIN, ns.MAX = 0.5, 2.5
ns.windows = {} -- [frame] = { base = original scale, name = frame name }

-- Windows that fill the screen or have their own size logic.
local SKIP = {
	WorldMapFrame = true, GameMenuFrame = true, SettingsPanel = true,
	InterfaceOptionsFrame = true, VideoOptionsFrame = true, AddonList = true,
	EditModeManagerFrame = true, CinematicFrame = true, MovieFrame = true,
	HelpFrame = true, StoreFrame = true,
	-- Moving or scaling these from an addon breaks parts of them.
	PVEFrame = true, CommunitiesFrame = true, PVPMatchScoreboard = true, PVPMatchResults = true,
}

-- Hooked by name too, in case the game opens them without ShowUIPanel.
local KNOWN = {
	"CharacterFrame", "PlayerTalentFrame", "PlayerSpellsFrame", "ClassTalentFrame",
	"SpellBookFrame", "SkillFrame", "ProfessionsFrame", "ProfessionsBookFrame",
	"LFGParentFrame", -- Looking for Group
}

local DEFAULTS = { size = 1, font = 1, face = "game", outline = false, edge = false, tip = 0.7, tipArt = true, debug = false,
	lock = false, edgeColor = "gold", edgeAlpha = 0.45, edgeWidth = 1, grab = 8, snap = 0, double = true, bar = true, percent = true,
	cmp = 1, quest = 1 }
local TIPLOOK = { metal = "bronze", stone = "grey", rivets = true, light = 0.3, alpha = 0.9, metalSize = 1 }

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
ns.clamp = clamp

function ns.Saved(name)
	local all = ns.db.windows
	if not all[name] then all[name] = {} end
	return all[name]
end

-- Protected windows cannot be touched in combat; they are updated right after it.
local pending = {}
function ns.Locked(frame)
	return InCombatLockdown() and frame:IsProtected()
end

function ns.UserScale(frame)
	local info = ns.windows[frame]
	local saved = ns.db.windows[info.name]
	-- The item window follows the item window size, not the one for game windows.
	if info.tip then return saved and saved.scale or ns.db.tip end
	return (saved and saved.scale or 1) * ns.db.size
end

-- Never let a window grow taller or wider than the screen.
function ns.FitScale(frame, scale)
	local info = ns.windows[frame]
	local parent = frame:GetParent()
	local unit = info.base * (parent and parent:GetEffectiveScale() or 1) / UIParent:GetEffectiveScale()
	local w, h = frame:GetSize()
	if w > 0 and h > 0 then
		scale = math.min(scale, UIParent:GetWidth() / (w * unit), UIParent:GetHeight() / (h * unit))
	end
	return clamp(scale, ns.MIN, ns.MAX)
end

-- Positions are stored as the top left corner in UIParent units.
function ns.GetTopLeft(frame)
	local left, top = frame:GetLeft(), frame:GetTop()
	if not left or not top then return end
	local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return left * ratio, top * ratio, ratio
end

function ns.PlaceAt(frame, x, y)
	local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / ratio, y / ratio)
end

-- Another addon changed the scale: put ours back, but never argue in a loop.
local function ScaleChanged(frame)
	local info = ns.windows[frame]
	if info.busy or info.dragging or info.queued then return end
	if math.abs(ns.UserScale(frame) - 1) < 0.001 then return end
	local now = GetTime()
	if now - (info.retryStart or -10) > 5 then info.retryStart, info.retries = now, 0 end
	if info.retries >= 3 then return end
	info.retries = info.retries + 1
	info.queued = true
	C_Timer.After(0, function()
		info.queued = nil
		if frame:IsShown() and not info.dragging then ns.Apply(frame) end
	end)
end

function ns.Apply(frame)
	local info = ns.windows[frame]
	if not info or info.busy then return end
	if ns.Locked(frame) then pending[frame] = true return end
	info.busy = true

	local scale = ns.FitScale(frame, ns.UserScale(frame))
	info.shown = scale
	local x, y = ns.GetTopLeft(frame)
	local rescaled = math.abs(frame:GetScale() - info.base * scale) > 0.001
	if rescaled then frame:SetScale(info.base * scale) end

	local saved = ns.db.windows[info.name]
	if info.tip then frame:SetClampedToScreen(false) end
	if ns.OffhandActive(frame) then
		-- Offhand owns positions. Only undo the shift that rescaling causes.
		if rescaled and x then ns.PlaceAt(frame, x, y) end
	elseif saved and saved.x then
		local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local w, h = frame:GetWidth() * ratio, frame:GetHeight() * ratio
		-- Keep the title bar reachable.
		local x = clamp(saved.x, 100 - w, UIParent:GetWidth() - 100)
		local low = info.tip and math.min(h, UIParent:GetHeight()) or 60
		local y = clamp(saved.y, low, UIParent:GetHeight())
		ns.PlaceAt(frame, x, y)
	end

	local alpha = saved and saved.alpha or 1
	if alpha ~= 1 or info.faded then
		frame:SetAlpha(alpha)
		info.faded = alpha ~= 1
	end

	info.busy = false
	if ns.UpdateHandles then ns.UpdateHandles(frame) end
end

function ns.ApplyAll()
	for frame in pairs(ns.windows) do
		if frame:IsShown() then ns.Apply(frame) end
	end
end

-- Windows that can already be resized keep their own way of doing it.
local function HasOwnResize(frame, name)
	for _, known in ipairs(KNOWN) do
		if name == known then return false end
	end
	return name:find("QuestLog") or name:find("QuestMap")
		or (frame.IsResizable and frame:IsResizable())
		or frame.ResizeButton or frame.ResizeHandle or frame.ResizeGrip or frame.resizeButton
end

-- tip: an item window. Offhand does not keep the place of those, so this addon does.
function ns.Manage(frame, tip)
	if type(frame) ~= "table" or not frame.GetName or ns.windows[frame] then return end
	if frame:IsForbidden() then return end
	local name = frame:GetName()
	if not name or SKIP[name] or (not tip and HasOwnResize(frame, name)) then return end

	ns.windows[frame] = { base = tip and 1 or frame:GetScale(), name = name, tip = tip }
	ns.CreateHandles(frame)
	ns.LogManaged(name)
	frame:HookScript("OnShow", ns.Apply)
	-- The game puts its panels back in place now and then; ours wins once the user moved one.
	hooksecurefunc(frame, "SetScale", function(self, scale)
		ns.Log(self, "SetScale", scale)
		ScaleChanged(self)
	end)
	hooksecurefunc(frame, "SetPoint", function(self, ...)
		ns.Log(self, "SetPoint", ...)
		if ns.OffhandActive(self) then return end
		local info = ns.windows[self]
		local saved = ns.db.windows[info.name]
		if not info.busy and not info.dragging and saved and saved.x then ns.Apply(self) end
	end)
	if frame:IsShown() then ns.Apply(frame) end
end

local function ManageKnown()
	for _, name in ipairs(KNOWN) do
		if _G[name] then ns.Manage(_G[name]) end
	end
end

function ns.ResetAll()
	wipe(ns.db.windows)
	for key, value in pairs(DEFAULTS) do ns.db[key] = value end
	ns.db.tip, ns.db.line = ns.defaultTip, "none"
	ns.db.look = CopyTable(TIPLOOK)
	wipe(ns.db.spots)
	if ns.onDeck or ns.HasOwnAuras() then
		ns.db.spots.buffs, ns.db.spots.debuffs = { hide = true }, { hide = true }
	end
	for frame, info in pairs(ns.windows) do
		if ns.Locked(frame) then pending[frame] = true
		else frame:SetScale(info.base) end
	end
	ns.ApplyFonts()
	ns.ApplyAll()
	ns.ApplyTips()
	ns.ApplyExtras()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		local fresh = type(BukLasuWindowsDB) ~= "table"
		if fresh then BukLasuWindowsDB = {} end
		ns.db = BukLasuWindowsDB
		-- On a Steam Deck sized screen item windows start at their full, readable size.
		local tall = 1440
		if GetPhysicalScreenSize then tall = select(2, GetPhysicalScreenSize()) or tall end
		ns.defaultTip = tall <= 800 and 1 or DEFAULTS.tip
		if ns.db.tip == nil then ns.db.tip = ns.defaultTip end
		ns.onDeck = tall <= 800
		if fresh and ns.onDeck then ns.db.hideBuffs, ns.db.bigWarnings = true, true end
		ns.LoadSpots()
		for key, value in pairs(DEFAULTS) do
			if ns.db[key] == nil then ns.db[key] = value end
		end
		ns.db.windows = ns.db.windows or {}
		if ns.db.line == nil then ns.db.line = ns.db.outline and "thin" or "none" end
		ns.db.look = ns.db.look or {}
		for key, value in pairs(TIPLOOK) do
			if ns.db.look[key] == nil then ns.db.look[key] = value end
		end
		-- First start on a Steam Deck sized screen: readable from the first login.
		if fresh and GetPhysicalScreenSize then
			local _, height = GetPhysicalScreenSize()
			if height and height <= 800 then
				ns.db.size, ns.db.font, ns.db.face, ns.db.line = 1.15, 1.1, "clear", "thin"
			end
		end
		ns.StartLog()
		ns.ApplyFonts()
		ManageKnown()
		ns.StartTips()
		ns.ApplyExtras()
		if ShowUIPanel then hooksecurefunc("ShowUIPanel", function(frame) ns.Manage(frame) end) end
	elseif event == "ADDON_LOADED" then
		if ns.db then ManageKnown() end
	elseif event == "PLAYER_REGEN_ENABLED" and ns.db then
		for frame in pairs(pending) do
			pending[frame] = nil
			ns.Apply(frame)
		end
	end
end)

---------------------------------------------------------------
-- For the menu: one window by its name, open or not
---------------------------------------------------------------
local function OffhandPlace(name)
	local db = _G.Offhand and _G.Offhand.db
	return db and db.savedMainPositions and db.savedMainPositions[name]
end

-- Where a window stands (its middle, 0 to 100 of the screen) and how much of the screen it takes.
function ns.WhereIs(name, w, h)
	local frame, saved = _G[name], ns.db.windows[name]
	local W, H = UIParent:GetWidth(), UIParent:GetHeight()
	local x, y
	local scale = (saved and saved.scale or 1) * ns.db.size
	if frame and frame.GetSize then
		local fw, fh = frame:GetSize()
		if fw > 50 and fh > 50 then w, h = fw, fh end
		if frame:IsShown() then x, y = ns.GetTopLeft(frame) end
	end
	w, h = w * scale, h * scale
	if not x and saved and saved.x and not ns.OffhandActive() then x, y = saved.x, saved.y end
	if not x and ns.OffhandActive() then
		local p = OffhandPlace(name)
		if p then x, y = p.x, p.y end
	end
	if not x then x, y = 16, H - 116 end -- the game's own first place
	return (x + w / 2) / W * 100, (y - h / 2) / H * 100, w / W, h / H
end

-- Puts its middle there. False when it cannot be done now.
function ns.PutAt(name, px, py, w, h)
	local frame, W, H = _G[name], UIParent:GetWidth(), UIParent:GetHeight()
	local _, _, sw, sh = ns.WhereIs(name, w, h)
	local x, y = W * px / 100 - W * sw / 2, H * py / 100 + H * sh / 2
	local info = frame and ns.windows[frame]
	if info and frame:IsShown() then
		if ns.Locked(frame) then return false end
		if ns.OffhandActive(frame) then
			ns.OffhandDragBegin(frame)
			info.busy = true
			ns.PlaceAt(frame, x, y)
			info.busy = false
			ns.OffhandDragEnd(frame, true)
			return true
		end
	elseif ns.OffhandActive() then
		-- Offhand remembers the place of closed windows; without one it opens in the game's own place.
		local p = OffhandPlace(name)
		if not p then return false end
		p.x, p.y = x, y
		return true
	end
	local saved = ns.Saved(name)
	saved.x, saved.y = x, y
	if info then ns.Apply(frame) end
	return true
end

function ns.SetWindow(name, key, value)
	ns.Saved(name)[key] = value
	local frame = _G[name]
	if frame and ns.windows[frame] and frame:IsShown() then ns.Apply(frame) end
end

function ns.ResetWindow(name)
	ns.db.windows[name] = nil
	local frame = _G[name]
	if frame and ns.windows[frame] then ns.Apply(frame) end
	if name == "ItemRefTooltip" then ns.ApplyTips() end
end
