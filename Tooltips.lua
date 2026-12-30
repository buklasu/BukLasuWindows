-- Item windows: the one under the mouse, the ones to compare with, and the one a chat link opens.
local _, ns = ...

local HOVER = { "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3" }
local LINK = { "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }

local tips = {} -- [tooltip] = true: opened by a link, false: by the mouse
local arts = {}

local function Target(tip, linked)
	local size = ns.db.tip * (tip == GameTooltip and 1 or ns.db.cmp)
	if linked then
		local saved = ns.db.windows.ItemRefTooltip
		size = (saved and saved.scale or ns.db.tip) * ns.db.cmp
	end
	-- Some tooltips hang on another parent; the size on screen must be the same.
	local parent = tip:GetParent()
	local alone = tip.IsIgnoringParentScale and tip:IsIgnoringParentScale()
	local over = alone and 1 or (parent and parent:GetEffectiveScale() or 1)
	return size * UIParent:GetEffectiveScale() / over
end

local function Scale(tip)
	if tip:IsForbidden() then return end
	local want = Target(tip, tips[tip])
	if math.abs(tip:GetScale() - want) > 0.005 then tip:SetScale(want) end
end

function ns.ApplyTips()
	for tip in pairs(tips) do pcall(Scale, tip) end
	if ItemRefTooltip and ns.windows[ItemRefTooltip] then ns.Apply(ItemRefTooltip) end
	for _, art in pairs(arts) do
		art.SetShown(ns.db.tipArt)
		art.Look(ns.db.look)
	end
end

local function Add(tip, linked)
	if not tip or tip:IsForbidden() then return end
	if tip ~= ItemRefTooltip then
		tips[tip] = linked
		tip:HookScript("OnShow", function(self) pcall(Scale, self) end)
	end
	arts[tip] = ns.Dress(tip, 0.34, "chat", ns.db.look)
end

-- Text keeps a dark outline, so the darker class colors stand out from the stone. EllesmereUI sets the
-- font of every line each time a tooltip opens; the outline goes in there.
local function Outline(EUI)
	local set = EUI.SetFontFamily
	if type(set) ~= "function" then return end
	local ours = {}
	for tip in pairs(arts) do
		if tip:GetName() then ours[tip:GetName()] = true end
	end
	local known = setmetatable({}, { __mode = "k" }) -- [font string] = is it a line of one of these
	EUI.SetFontFamily = function(line, file, size, flags, ...)
		if line and known[line] == nil then
			local name = line.GetName and line:GetName()
			local tip = type(name) == "string" and (name:match("^(.+)TextLeft%d+$") or name:match("^(.+)TextRight%d+$"))
			known[line] = tip and ours[tip] or false
		end
		if line and known[line] and ns.db.tipArt and (flags == nil or flags == "") then flags = "OUTLINE" end
		return set(line, file, size, flags, ...)
	end
end

-- EllesmereUI can show a player's class in the class color. On once; its own switch stays the user's.
local function ClassLine()
	local db = _G.EllesmereUIDB
	if type(db) ~= "table" or ns.db.classLine then return end
	ns.db.classLine = true
	if db.tooltipClassLineColor == nil then db.tooltipClassLineColor = true end
end

function ns.StartTips()
	-- Offhand sets these back to 100% every time they show, unless they are known to have a
	-- size of their own. Tell it so.
	local bounds = type(_G.Offhand) == "table" and _G.Offhand.PopupBounds
	if type(bounds) == "table" and type(bounds.PreservesTooltipFitScale) == "function" then
		local original = bounds.PreservesTooltipFitScale
		bounds.PreservesTooltipFitScale = function(self, frame)
			if frame and (tips[frame] ~= nil or frame == ItemRefTooltip) then return true end
			return original(self, frame)
		end
	end
	for _, name in ipairs(HOVER) do Add(_G[name], false) end
	for _, name in ipairs(LINK) do Add(_G[name], true) end
	if ItemRefTooltip then
		ns.Manage(ItemRefTooltip, true)
		Add(ItemRefTooltip, true)
		-- It grows with its lines after it opens: keep all of it on the screen.
		local queued
		ItemRefTooltip:HookScript("OnSizeChanged", function(self)
			local info = ns.windows[self]
			if queued or not info or info.busy or info.dragging then return end
			queued = true
			C_Timer.After(0, function()
				queued = nil
				if self:IsShown() and not info.dragging then ns.Apply(self) end
			end)
		end)
	end
	if type(_G.EllesmereUI) == "table" then
		Outline(_G.EllesmereUI)
		ClassLine()
	end
	ns.ApplyTips()
end
