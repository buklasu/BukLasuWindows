-- Notes which addon moves or rescales a window, for finding conflicts. Off until it is
-- switched on in the settings; saved with /reload.
local addon, ns = ...

local LIMIT = 400
local log

function ns.StartLog()
	if not ns.db.debug then
		log, ns.db.log = nil, nil
		return
	end
	log = { started = date("%Y-%m-%d %H:%M:%S"), offhand = ns.OffhandActive() }
	ns.db.log = log
end

-- Some values are hidden from addons; they must not be read or saved.
local function Text(v)
	if issecretvalue and issecretvalue(v) then return "secret" end
	if type(v) == "number" then return string.format("%.2f", v) end
	if type(v) == "table" then return v.GetName and v:GetName() or "frame" end
	return tostring(v)
end

local function Write(frame, what, ...)
	local info = ns.windows[frame]
	if info.busy then return end
	local source = "game"
	for name, file, line in debugstack(4, 20, 0):gmatch("AddOns[/\\]([^/\\]+)[/\\]([^:%]]+)[^%d]*(%d*)") do
		if name ~= addon then source = name .. "/" .. file .. ":" .. line break end
	end
	local parts = {}
	for i = 1, select("#", ...) do parts[i] = Text((select(i, ...))) end
	local entry = info.name .. " | " .. what .. " | " .. source .. " | " .. table.concat(parts, ", ")
	local last = log[#log]
	if last and last.entry == entry then
		last.count = last.count + 1
		return
	end
	if #log >= LIMIT then table.remove(log, 1) end
	log[#log + 1] = { time = date("%H:%M:%S"), entry = entry, count = 1 }
end

function ns.Log(frame, what, ...)
	if not log then return end
	local ok, err = pcall(Write, frame, what, ...)
	if not ok then log.error = tostring(err) end
end

-- Which windows the addon has picked up this session.
function ns.LogManaged(name)
	if not log then return end
	log.managed = log.managed or {}
	log.managed[name] = true
end
