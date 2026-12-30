-- The invisible edges and the title strip that the mouse can grab.
local _, ns = ...

local COLOR = { 1, 0.89, 0.63 } -- until the settings are read

local function Cursor()
	local x, y = GetCursorPosition()
	local s = UIParent:GetEffectiveScale()
	return x / s, y / s
end

local function StopDrag(frame)
	local info = ns.windows[frame]
	if not info.dragging then return end
	info.dragging = nil
	info.ui:SetScript("OnUpdate", nil)
	if ns.OffhandActive(frame) then ns.OffhandDragEnd(frame, info.moved) end
	info.moved = nil
	ns.Apply(frame)
	if info.tip then ns.ApplyTips() end
	ns.RefreshBar()
	ns.Glow(frame, info.hover)
	info.text:Hide()
end

-- Remember where the window stands before the first change.
local function Begin(frame)
	if ns.db.lock then return end
	if ns.Locked(frame) then
		UIErrorsFrame:AddMessage("This window can be changed after combat.", 1, 0.3, 0.3)
		return
	end
	local x, y, ratio = ns.GetTopLeft(frame)
	if not x then return end
	local cx, cy = Cursor()
	return { x = x, y = y, cx = cx, cy = cy, ratio = ratio, w = frame:GetWidth() * ratio, h = frame:GetHeight() * ratio }
end

local function Place(frame, x, y)
	local info = ns.windows[frame]
	info.moved = true
	if ns.OffhandActive(frame) then
		ns.Apply(frame)
		info.busy = true
		ns.PlaceAt(frame, x, y)
		info.busy = false
	else
		local saved = ns.Saved(info.name)
		saved.x, saved.y = x, y
		ns.Apply(frame)
	end
	info.text:SetFormattedText("%d%%", info.shown * 100 + 0.5)
end

local function StartDrag(frame, step)
	local info = ns.windows[frame]
	info.dragging = true
	if ns.OffhandActive(frame) then ns.OffhandDragBegin(frame) end
	info.ui:SetScript("OnUpdate", function()
		if ns.Locked(frame) or not IsMouseButtonDown("LeftButton") then StopDrag(frame) return end
		step()
	end)
end

local function StartMove(frame)
	local o = Begin(frame)
	if not o then return end
	StartDrag(frame, function()
		local cx, cy = Cursor()
		-- A plain click must not pin the window.
		if o.moved or math.abs(cx - o.cx) + math.abs(cy - o.cy) > 3 then
			o.moved = true
			Place(frame, o.x + cx - o.cx, o.y + cy - o.cy)
		end
	end)
end

-- dx, dy: which side is pulled (-1 left/bottom, 1 right/top, 0 none).
local function StartResize(frame, dx, dy)
	local o = Begin(frame)
	if not o then return end
	local info = ns.windows[frame]
	local saved = ns.Saved(info.name)
	local by = info.tip and 1 or ns.db.size
	local from = info.shown or 1
	info.text:SetShown(ns.db.percent)
	info.text:SetFormattedText("%d%%", from * 100 + 0.5)
	StartDrag(frame, function()
		local cx, cy = Cursor()
		if not o.moved and math.abs(cx - o.cx) + math.abs(cy - o.cy) <= 3 then return end
		o.moved = true
		local px, py = dx * (cx - o.cx) / o.w, dy * (cy - o.cy) / o.h
		local grow = (dx ~= 0 and dy ~= 0) and (px + py) / 2 or (px + py)
		local want = from * (1 + grow)
		local snap = ns.db.snap / 100
		if snap > 0 then want = math.floor(want / snap + 0.5) * snap end
		local scale = ns.FitScale(frame, want)
		saved.scale = scale / by
		-- The opposite side stays where it is.
		local k = scale / from
		Place(frame, dx < 0 and o.x + o.w * (1 - k) or o.x, dy > 0 and o.y - o.h * (1 - k) or o.y)
	end)
end

local function ResetScale(frame)
	if ns.Locked(frame) then return end
	local info = ns.windows[frame]
	if info.tip then
		ns.Saved(info.name).scale = nil
		ns.ApplyTips()
	else
		ns.Saved(info.name).scale = 1 / ns.db.size
		ns.Apply(frame)
	end
	ns.RefreshBar()
end

function ns.Glow(frame, on)
	local info = ns.windows[frame]
	local alpha = ((on and not ns.db.lock) or info.dragging or ns.edgesOn or ns.db.edge) and 1 or 0
	for _, line in ipairs(info.lines) do line:SetAlpha(alpha * ns.db.edgeAlpha) end
	for _, dot in ipairs(info.dots) do dot:SetAlpha(alpha * math.min(1, ns.db.edgeAlpha * 1.8)) end
end

local SIDES = {
	{ 0, 1 }, { 0, -1 }, { -1, 0 }, { 1, 0 },
	{ -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 },
}

-- With Offhand a game window is dragged by Offhand's own title grip, so ours only
-- comes over it while Shift is held.
function ns.UpdateTitle(frame)
	ns.windows[frame].title:SetShown(not ns.OffhandActive(frame) or IsShiftKeyDown() and true or false)
end

local keys = CreateFrame("Frame")
keys:RegisterEvent("MODIFIER_STATE_CHANGED")
keys:SetScript("OnEvent", function()
	for frame, info in pairs(ns.windows) do
		if info.title and not info.dragging and frame:IsShown() then ns.UpdateTitle(frame) end
	end
end)

function ns.CreateHandles(frame)
	local info = ns.windows[frame]
	local ui = CreateFrame("Frame", nil, frame)
	ui.ignoreInLayout = true
	ui:SetAttribute("nodeignore", true) -- keep the ConsolePort cursor off it
	-- Old style windows have empty space around the art; the hit rect skips it.
	local l, r, t, b = frame:GetHitRectInsets()
	-- Looking for Group still reports its old, smaller outline; its art fills the whole frame.
	if info.name == "LFGParentFrame" then l, r, t, b = 0, 0, 0, 0 end
	ui:SetPoint("TOPLEFT", l or 0, -(t or 0))
	ui:SetPoint("BOTTOMRIGHT", -(r or 0), b or 0)
	info.ui, info.grips, info.lines, info.dots = ui, {}, {}, {}

	local function Texture(alpha)
		local tex = ui:CreateTexture(nil, "OVERLAY")
		tex:SetColorTexture(COLOR[1], COLOR[2], COLOR[3], 1)
		tex:SetAlpha(alpha)
		return tex
	end
	for i = 1, 4 do info.lines[i] = Texture(0) end
	for i = 1, 3 do info.dots[i] = Texture(0) end
	info.lines[1]:SetPoint("TOPLEFT") info.lines[1]:SetPoint("TOPRIGHT")
	info.lines[2]:SetPoint("BOTTOMLEFT") info.lines[2]:SetPoint("BOTTOMRIGHT")
	info.lines[3]:SetPoint("TOPLEFT") info.lines[3]:SetPoint("BOTTOMLEFT")
	info.lines[4]:SetPoint("TOPRIGHT") info.lines[4]:SetPoint("BOTTOMRIGHT")

	info.text = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	info.text:SetPoint("BOTTOM", 0, 14)
	info.text:Hide()

	local title = CreateFrame("Frame", nil, ui)
	title:SetAttribute("nodeignore", true)
	if info.tip then
		title:SetAllPoints() -- an item window is grabbed anywhere
	else
		title:SetPoint("TOPLEFT", 60, 0)
		title:SetPoint("TOPRIGHT", -32, 0)
		title:SetHeight(22)
	end
	title:EnableMouse(true)
	title:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		if IsShiftKeyDown() and ns.db.bar then ns.ToggleBar(frame) else StartMove(frame) end
	end)
	title:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then ns.ToggleBar(frame) else StopDrag(frame) end
	end)
	info.title = title
	ns.UpdateTitle(frame)

	for i, side in ipairs(SIDES) do
		local dx, dy = side[1], side[2]
		local grip = CreateFrame("Frame", nil, ui)
		grip:SetAttribute("nodeignore", true)
		grip.dx, grip.dy = dx, dy
		grip:EnableMouse(true)
		grip:SetScript("OnEnter", function() info.hover = true ns.Glow(frame, true) end)
		grip:SetScript("OnLeave", function() info.hover = false ns.Glow(frame, false) end)
		grip:SetScript("OnMouseDown", function(self, button)
			if button ~= "LeftButton" then return end
			if IsShiftKeyDown() and ns.db.bar then ns.ToggleBar(frame) return end
			local now = GetTime()
			if ns.db.double and not ns.db.lock and self.last and now - self.last < 0.35 then
				self.last = nil
				ResetScale(frame)
				return
			end
			self.last = now
			StartResize(frame, dx, dy)
		end)
		grip:SetScript("OnMouseUp", function() StopDrag(frame) end)
		info.grips[i] = grip
	end

	ui:SetScript("OnHide", function()
		info.hover = false
		StopDrag(frame)
		ns.BarWindowHidden(frame)
	end)
	ns.UpdateHandles(frame)
end

function ns.UpdateHandles(frame)
	local info = ns.windows[frame]
	local ui = info.ui
	local px = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	local level = math.min(frame:GetFrameLevel() + 600, 9000)
	ui:SetFrameLevel(level)
	info.title:SetFrameLevel(level + 1)
	local close = info.tip and (frame.CloseButton or _G[info.name .. "CloseButton"] or _G.ItemRefCloseButton)
	if close then close:SetFrameLevel(level + 10) end

	for _, grip in ipairs(info.grips) do
		local dx, dy = grip.dx, grip.dy
		local corner = dx ~= 0 and dy ~= 0
		local size = (corner and ns.db.grab + 10 or ns.db.grab) * px
		grip:SetFrameLevel(level + (corner and 3 or 2))
		grip:ClearAllPoints()
		if corner then
			grip:SetSize(size, size)
			grip:SetPoint("CENTER", ui, (dy > 0 and "TOP" or "BOTTOM") .. (dx > 0 and "RIGHT" or "LEFT"))
		elseif dx ~= 0 then
			local side = dx > 0 and "RIGHT" or "LEFT"
			grip:SetWidth(size)
			grip:SetPoint("TOP", ui, "TOP" .. side)
			grip:SetPoint("BOTTOM", ui, "BOTTOM" .. side)
		else
			local side = dy > 0 and "TOP" or "BOTTOM"
			grip:SetHeight(size)
			grip:SetPoint("LEFT", ui, side .. "LEFT")
			grip:SetPoint("RIGHT", ui, side .. "RIGHT")
		end
	end

	local color = ns.db.edgeColor == "gold" and COLOR or ns.ACCENT[ns.db.edgeColor] or COLOR
	for i, line in ipairs(info.lines) do
		if i <= 2 then line:SetHeight(px * ns.db.edgeWidth) else line:SetWidth(px * ns.db.edgeWidth) end
		line:SetColorTexture(color[1], color[2], color[3], 1)
	end
	for i, dot in ipairs(info.dots) do
		dot:SetColorTexture(color[1], color[2], color[3], 1)
		dot:SetSize((1 + ns.db.edgeWidth) * px, (1 + ns.db.edgeWidth) * px)
		dot:ClearAllPoints()
		dot:SetPoint("BOTTOMRIGHT", (i == 2 and -9 or -4) * px, (i == 3 and 9 or 4) * px)
	end
	ns.Glow(frame, info.hover)
end

-- After a change of the edges in the settings.
function ns.RefreshHandles()
	for frame in pairs(ns.windows) do ns.UpdateHandles(frame) end
end
