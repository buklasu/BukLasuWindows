-- Two small things MoveAny did on the Steam Deck: the game's own buff icons are hidden
-- (EllesmereUI shows them), and the red warnings are big enough to read.
local _, ns = ...

local WARNING_SCALE, WARNING_Y = 1.45, -140

local hooked
local function HideBuffs()
	for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
		local frame = _G[name]
		if frame then
			if ns.db.hideBuffs then frame:Hide() elseif hooked then frame:Show() end
		end
	end
end

function ns.ApplyBuffs()
	if ns.db.hideBuffs and not hooked then
		hooked = true
		for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
			local frame = _G[name]
			-- The game shows them again by itself now and then.
			if frame then
				hooksecurefunc(frame, "Show", function(self) if ns.db.hideBuffs then self:Hide() end end)
				hooksecurefunc(frame, "SetShown", function(self, on) if on and ns.db.hideBuffs then self:Hide() end end)
			end
		end
	end
	HideBuffs()
end

local before
function ns.ApplyWarnings()
	local frame = UIErrorsFrame
	if not frame then return end
	if ns.db.bigWarnings then
		if not before then before = { scale = frame:GetScale(), point = { frame:GetPoint(1) } } end
		frame:SetScale(WARNING_SCALE)
		frame:ClearAllPoints()
		frame:SetPoint("TOP", UIParent, "TOP", 0, WARNING_Y)
	elseif before then
		frame:SetScale(before.scale)
		if before.point[1] then
			frame:ClearAllPoints()
			frame:SetPoint(unpack(before.point))
		end
		before = nil
	end
end

function ns.ApplyExtras()
	pcall(ns.ApplyBuffs)
	pcall(ns.ApplyWarnings)
end
