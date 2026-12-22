-- Small settings window: /bw, or right-click a window's title bar.
local _, ns = ...

local panel
local rows = {}

local function Refresh()
	for _, row in ipairs(rows) do row.refresh() end
end

local function Label(parent, text, y)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT", 18, y)
	label:SetText(text)
end

local function Slider(text, y, key, lo, hi, apply)
	Label(panel, text, y)
	local s = CreateFrame("Slider", nil, panel)
	s:SetOrientation("HORIZONTAL")
	s:SetPoint("TOPLEFT", 130, y + 3)
	s:SetSize(170, 20)
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(5)
	s:SetObeyStepOnDrag(true)
	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT") track:SetPoint("RIGHT") track:SetHeight(4)
	track:SetColorTexture(0.35, 0.27, 0.16, 1)
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	local value = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	value:SetPoint("LEFT", s, "RIGHT", 10, 0)
	s:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v / 5 + 0.5) * 5
		value:SetText(v .. "%")
		if math.abs(ns.db[key] * 100 - v) > 0.5 then
			ns.db[key] = v / 100
			apply()
		end
	end)
	rows[#rows + 1] = { refresh = function()
		s:SetValue(ns.db[key] * 100)
		value:SetText(math.floor(ns.db[key] * 100 + 0.5) .. "%")
	end }
end

local function Check(text, y, key, apply)
	Label(panel, text, y)
	local c = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	c:SetPoint("TOPLEFT", 126, y + 7)
	c:SetSize(28, 28)
	c:SetScript("OnClick", function(self)
		ns.db[key] = self:GetChecked() and true or false
		apply()
	end)
	rows[#rows + 1] = { refresh = function() c:SetChecked(ns.db[key]) end }
end

local function Button(text, width)
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetSize(width, 26)
	b:SetText(text)
	return b
end

local function Create()
	panel = CreateFrame("Frame", "BukLasuWindowsSettings", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetSize(370, 290)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("DIALOG")
	panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	panel:SetBackdropColor(0.09, 0.05, 0.03, 0.97)
	panel:SetBackdropBorderColor(0.48, 0.35, 0.19, 1)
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
	title:SetPoint("TOP", 0, -12)
	title:SetText("BukLasu Windows")
	CreateFrame("Button", nil, panel, "UIPanelCloseButton"):SetPoint("TOPRIGHT", 2, 2)

	Slider("Window size", -52, "size", 50, 200, ns.ApplyAll)
	Slider("Font size", -88, "font", 80, 170, ns.ApplyFonts)

	Label(panel, "Font", -124)
	local face = Button("", 170)
	face:SetPoint("TOPLEFT", 130, -118)
	face:SetScript("OnClick", function()
		ns.db.face = ns.db.face == "game" and "clear" or "game"
		ns.ApplyFonts()
		Refresh()
	end)
	rows[#rows + 1] = { refresh = function()
		for _, f in ipairs(ns.FACES) do
			if f.key == ns.db.face then face:SetText(f.label) end
		end
	end }

	Check("Text outline", -160, "outline", ns.ApplyFonts)
	Check("Always show edge", -196, "edge", function()
		for frame in pairs(ns.windows) do ns.Glow(frame) end
	end)

	local reset = Button("Reset everything", 170)
	reset:SetPoint("BOTTOM", 0, 16)
	reset:SetScript("OnClick", function() ns.ResetAll() Refresh() end)
end

function ns.ToggleSettings()
	if not panel then Create() end
	panel:SetShown(not panel:IsShown())
end

SLASH_BUKLASUWINDOWS1 = "/bw"
SLASH_BUKLASUWINDOWS2 = "/buklasuwindows"
SlashCmdList.BUKLASUWINDOWS = function() if ns.db then ns.ToggleSettings() end end
