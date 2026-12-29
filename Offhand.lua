-- Works together with Offhand: it moves and remembers windows, we only resize them.
local _, ns = ...

-- frame: item windows are never Offhand's.
function ns.OffhandActive(frame)
	if frame and ns.windows[frame] and ns.windows[frame].tip then return false end
	local o = _G.Offhand
	return type(o) == "table" and o.db and o.db.enabled and o.Canvas and o.Canvas.OnPanelDragStop
		and o.CanvasFrameState and o.CanvasFrameState.SetDragging and true or false
end

-- Offhand leaves a window alone while it is marked as dragged.
function ns.OffhandDragBegin(frame)
	pcall(_G.Offhand.CanvasFrameState.SetDragging, frame, true)
end

-- Hand the final place over, exactly as if the window was dropped there by hand.
function ns.OffhandDragEnd(frame, moved)
	if moved and frame:IsShown() and not InCombatLockdown() then
		pcall(_G.Offhand.Canvas.OnPanelDragStop, frame, true)
	end
	pcall(_G.Offhand.CanvasFrameState.SetDragging, frame, false)
end
