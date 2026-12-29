-- The bar under a window, with sliders for that window alone.
-- Shift + left click on a title bar or an edge, or right click on a title bar.
local _, ns = ...

local bar, target
local sliders = {}

local function Anchor()
	local tip = ns.windows[target].tip
	bar:SetFrameStrata(tip and "TOOLTIP" or "DIALOG")
	bar:SetFrameLevel(200)
	bar:ClearAllPoints()
	bar:SetPoint("TOP", ns.windows[target].ui, "BOTTOM", 0, -10)
end

-- While a slider moves, the window changes size; the bar must not run away from the mouse.
local function Hold()
	local x, y = bar:GetLeft(), bar:GetTop()
	if not x or not y then return end
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local function Refresh()
	if not target or not bar:IsShown() then return end
	for _, s in ipairs(sliders) do s.Refresh() end
end
ns.RefreshBar = Refresh

local function Locked()
	if not ns.Locked(target) then return false end
	UIErrorsFrame:AddMessage("This window can be changed after combat.", 1, 0.3, 0.3)
	return true
end

local function Slider(...)
	local s = ns.PercentSlider(...)
	s:SetScript("OnMouseDown", Hold)
	s:SetScript("OnMouseUp", function()
		if not target then return end
		Anchor()
		Refresh()
	end)
	sliders[#sliders + 1] = s
end

local function Button(text, width, run)
	local b = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetText(text)
	b:SetScript("OnClick", run)
	return b
end

local function Create()
	bar = CreateFrame("Frame", "BukLasuWindowsBar", UIParent)
	bar:SetSize(360, 124)
	bar:EnableMouse(true)
	bar:SetClampedToScreen(true)
	bar:Hide()
	ns.Dress(bar, 0.36)
	tinsert(UISpecialFrames, "BukLasuWindowsBar") -- closes with Escape

	Slider(bar, "Size", 24, -24, 70, 190, 50, 200, function()
		local info = ns.windows[target]
		return (info.shown or 1) * 100
	end, function(v)
		if Locked() then return end
		local info = ns.windows[target]
		ns.Saved(info.name).scale = v / 100 / (info.tip and 1 or ns.db.size)
		ns.Apply(target)
		if info.tip then ns.ApplyTips() end
	end)
	Slider(bar, "Opacity", 24, -54, 70, 190, 30, 100, function()
		return (ns.Saved(ns.windows[target].name).alpha or 1) * 100
	end, function(v)
		if Locked() then return end
		ns.Saved(ns.windows[target].name).alpha = v / 100
		ns.Apply(target)
	end)

	local reset = Button("Reset", 90, function()
		if Locked() then return end
		local info = ns.windows[target]
		ns.db.windows[info.name] = nil
		ns.Apply(target)
		if info.tip then ns.ApplyTips() end
		Refresh()
	end)
	reset:SetPoint("BOTTOMLEFT", 24, 16)
	Button("All windows", 110, function() ns.ToggleSettings() end):SetPoint("BOTTOM", 0, 16)
	Button("Close", 90, function() bar:Hide() end):SetPoint("BOTTOMRIGHT", -24, 16)
end

function ns.ToggleBar(frame)
	if not bar then Create() end
	if bar:IsShown() and target == frame then bar:Hide() return end
	target = frame
	Anchor()
	bar:Show()
	Refresh()
end

function ns.BarWindowHidden(frame)
	if bar and target == frame then bar:Hide() end
end
