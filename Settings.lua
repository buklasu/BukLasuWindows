-- Small settings window, used without BukLasu Setup: /bw, or "All windows" on the bar under a window.
local _, ns = ...

local panel
local rows = {}

local function Refresh()
	for _, row in ipairs(rows) do row.refresh() end
end

local function Label(parent, text, y)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT", 24, y)
	label:SetText(text)
	label:SetTextColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3])
end

local function Slider(text, y, key, lo, hi, apply)
	local s = ns.PercentSlider(panel, text, 24, y, 140, 170, lo, hi,
		function() return ns.db[key] * 100 end,
		function(v) ns.db[key] = v / 100 apply() end)
	rows[#rows + 1] = { refresh = s.Refresh }
end

local function Check(text, y, key, apply, own)
	Label(panel, text, y)
	local c = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	c:SetPoint("TOPLEFT", 160, y + 7)
	c:SetSize(28, 28)
	c:SetScript("OnClick", function(self)
		local on = self:GetChecked() and true or false
		if own then own.set(on) else ns.db[key] = on end
		apply()
	end)
	rows[#rows + 1] = { refresh = function() c:SetChecked(own and own.get() or not own and ns.db[key]) end }
end

local function Button(text, width)
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetSize(width, 26)
	b:SetText(text)
	return b
end

local function Create()
	panel = CreateFrame("Frame", "BukLasuWindowsSettings", UIParent)
	panel:SetSize(400, 482)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("DIALOG")
	ns.Dress(panel, 0.5)
	panel:EnableMouse(true)
	panel:SetMovable(true)
	panel:SetClampedToScreen(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	panel:SetScript("OnShow", Refresh)
	panel:Hide()
	tinsert(UISpecialFrames, "BukLasuWindowsSettings") -- closes with Escape

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -20)
	title:SetText("BukLasu Windows")
	title:SetTextColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3])
	CreateFrame("Button", nil, panel, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -10, -10)

	Slider("Window size", -60, "size", 50, 200, ns.ApplyAll)
	Slider("Item window size", -94, "tip", 40, 150, ns.ApplyTips)
	Slider("Font size", -128, "font", 80, 170, ns.ApplyFonts)

	Label(panel, "Font", -164)
	local face = Button("", 170)
	face:SetPoint("TOPLEFT", 164, -158)
	face:SetScript("OnClick", function()
		local at = 1
		for i, f in ipairs(ns.FACES) do if f.key == ns.db.face then at = i end end
		ns.db.face = ns.FACES[at % #ns.FACES + 1].key
		ns.ApplyFonts()
		Refresh()
	end)
	rows[#rows + 1] = { refresh = function()
		for _, f in ipairs(ns.FACES) do
			if f.key == ns.db.face then face:SetText(f.label) end
		end
	end }

	Check("Stone item windows", -200, "tipArt", ns.ApplyTips)
	local outline = { get = function() return ns.db.line ~= "none" end, set = function(on) ns.db.line = on and "thin" or "none" end }
	local function hide(id) return { get = function() return ns.GetSpot(id, "hide") end, set = function(on) ns.SetSpot(id, "hide", on) end } end
	Check("Text outline", -234, "line", ns.ApplyFonts, outline)
	Check("Show edges", -268, "edge", function()
		for frame in pairs(ns.windows) do ns.Glow(frame) end
	end)
	Check("Hide game buffs", -302, "buffs", ns.ApplyExtras, hide("buffs"))
	Check("Hide game debuffs", -336, "debuffs", ns.ApplyExtras, hide("debuffs"))
	Check("Window log", -370, "debug", ns.StartLog)

	local reset = Button("Reset everything", 170)
	reset:SetPoint("BOTTOM", 0, 26)
	reset:SetScript("OnClick", function() ns.ResetAll() Refresh() end)
end

-- With BukLasu Setup everything is in the big menu; this small window is for when it is missing.
function ns.ToggleSettings()
	if BukLasuMenu then BukLasuMenu.Open("windows") return end
	if not panel then Create() end
	panel:SetShown(not panel:IsShown())
end

SLASH_BUKLASUWINDOWS1 = "/bw"
SLASH_BUKLASUWINDOWS2 = "/buklasuwindows"
SlashCmdList.BUKLASUWINDOWS = function() if ns.db then ns.ToggleSettings() end end
