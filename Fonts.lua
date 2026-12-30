-- Font size, face and outline, through the text styles the game windows share.
local addon, ns = ...

ns.FACES = {
	{ key = "game", label = "Game style" },
	{ key = "clear", label = "Easy to read", file = "Interface\\AddOns\\" .. addon .. "\\fonts\\FiraSansCondensed-Medium.ttf" },
	{ key = "arial", label = "Arial Narrow", file = "Fonts\\ARIALN.TTF" },
	{ key = "morpheus", label = "Morpheus", file = "Fonts\\MORPHEUS.TTF" },
	{ key = "skurri", label = "Skurri", file = "Fonts\\skurri.ttf" },
}

local STYLES = {
	"GameFontNormal", "GameFontHighlight", "GameFontDisable", "GameFontGreen", "GameFontRed", "GameFontWhite", "GameFontBlack",
	"GameFontNormalSmall", "GameFontHighlightSmall", "GameFontDisableSmall", "GameFontDarkGraySmall", "GameFontGreenSmall",
	"GameFontRedSmall", "GameFontHighlightSmallOutline", "GameFontNormalSmallLeft", "GameFontHighlightSmallLeft", "GameFontHighlightSmallRight",
	"GameFontNormalLeft", "GameFontNormalRight", "GameFontHighlightLeft", "GameFontHighlightRight", "GameFontHighlightCenter",
	"GameFontNormalMed1", "GameFontNormalMed2", "GameFontNormalMed3", "GameFontHighlightMedium",
	"GameFontNormalLarge", "GameFontHighlightLarge", "GameFontDisableLarge", "GameFontNormal_NoShadow",
	"GameFontHighlight_NoShadow", "GameFontNormalSmall2", "GameFontHighlightSmall2", "GameFontNormalTiny", "GameFontHighlightExtraSmall",
	"SubSpellFont", "SpellFont_Small", "NumberFontNormal", "NumberFontNormalSmall", "NumberFontNormalYellow",
	"QuestFont", "QuestFontNormalSmall", "QuestFontHighlight", "ItemTextFontNormal", "MailTextFontNormal",
}

local original
local touched = false

function ns.ApplyFonts()
	local db = ns.db
	local changed = db.font ~= 1 or db.face ~= "game" or db.line ~= "none" or db.quest ~= 1
	-- With default settings the game's text is left completely alone.
	if not changed and not touched then return end

	-- Read every style before changing any: some of them inherit from others.
	if not original then
		original = {}
		for _, name in ipairs(STYLES) do
			local font = _G[name]
			if type(font) == "table" and font.GetFont then
				local file, size, flags = font:GetFont()
				if file and size and size > 0 then original[name] = { file, size, flags or "" } end
			end
		end
	end

	local file
	for _, face in ipairs(ns.FACES) do
		if face.key == db.face then file = face.file end
	end
	for name, o in pairs(original) do
		local flags = o[3]
		-- Outlined dark text on parchment turns into blobs.
		local parchment = name:find("^Quest") or name:find("^ItemText") or name:find("^MailText") or name:find("Black")
		if db.line ~= "none" and flags == "" and not parchment then flags = db.line == "thick" and "THICKOUTLINE" or "OUTLINE" end
		local paper = name:find("^Quest") or name:find("^ItemText") or name:find("^MailText")
		_G[name]:SetFont(file or o[1], o[2] * db.font * (paper and db.quest or 1), flags)
	end
	touched = true
end
