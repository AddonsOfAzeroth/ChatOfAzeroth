-- Chat of Azeroth by DinX: the editor of your own tab. A name, then tick what it
-- shows in three columns (Chat / Creatures and rewards / System), all channels
-- or some, and optionally a word it must have or must not have. "All" and
-- "None" per column; "From Blizzard's tabs" makes your tabs from Blizzard's.
local _, ns = ...
local ChA = ns.ChA
local L = ChA.L
local S = ChA.Style
local St = ChA.Store
local W = ChA.Window
local F = ChA.Filters

local E = ChA:NewModule("TabEditor")

local COL_W, ROW_H, PAD = 190, 22, 12
local MAX_CHANNELS = 10

local function check(parent, x, y, label)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	cb:SetPoint("TOPLEFT", x, y)
	cb.label = S:Font(parent, 11)
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetText(label)
	return cb
end

local function button(parent, label, w, fn)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	S:Backdrop(b, 1)
	b:SetSize(w, 22)
	b.text = S:Font(b, 11)
	b.text:SetPoint("CENTER")
	b.text:SetText(label)
	b:SetScript("OnClick", fn)
	b:SetScript("OnEnter", function() b:SetBackdropBorderColor(unpack(S.colors.accent)) end)
	b:SetScript("OnLeave", function() b:SetBackdropBorderColor(0, 0, 0, 1) end)
	return b
end

local function edit(parent, x, y, w)
	local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	S:Backdrop(e, 1)
	e:SetSize(w, 22)
	e:SetPoint("TOPLEFT", x, y)
	e:SetFont(S.font, 12, "")
	e:SetTextInsets(6, 6, 0, 0)
	e:SetAutoFocus(false)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	return e
end

local function label(parent, x, y, text, accent)
	local l = S:Font(parent, accent and 12 or 11)
	l:SetPoint("TOPLEFT", x, y)
	l:SetText(text)
	if accent then l:SetTextColor(unpack(S.colors.accent)) else l:SetTextColor(unpack(S.colors.muted)) end
	return l
end

function E:Build()
	local d = CreateFrame("Frame", "ChatOfAzerothTabEditor", UIParent, "BackdropTemplate")
	S:Backdrop(d, 0.97)
	S:Scaled(d)
	d:SetFrameStrata("DIALOG")
	d:EnableMouse(true)
	d:SetMovable(true)
	d:RegisterForDrag("LeftButton")
	d:SetScript("OnDragStart", d.StartMoving)
	d:SetScript("OnDragStop", d.StopMovingOrSizing)
	d:SetClampedToScreen(true)
	tinsert(UISpecialFrames, "ChatOfAzerothTabEditor")
	local width = PAD * 2 + COL_W * 3
	d.title = label(d, PAD, -10, L["Your own tab"], true)
	d.import = button(d, L["From Blizzard's tabs"], 170, function() E:Import() end)
	d.import:SetPoint("TOPRIGHT", -PAD, -8)

	label(d, PAD, -36, L["Name"])
	d.name = edit(d, PAD + 50, -32, 220)

	-- three columns of items, each with All / None
	d.items = {}
	local top = -66
	local deepest = top
	for c, g in ipairs(F.GROUPS) do
		local x = PAD + (c - 1) * COL_W
		label(d, x, top, L[g.label], true)
		local all = button(d, L["All"], 40, function() E:SetGroup(g, true) end)
		all:SetPoint("TOPLEFT", x + 120, top + 3)
		local none = button(d, L["None"], 40, function() E:SetGroup(g, false) end)
		none:SetPoint("LEFT", all, "RIGHT", 4, 0)
		local y = top - 22
		for _, it in ipairs(g.items) do
			local cb = check(d, x, y, L[it.label])
			cb.key = it.key
			d.items[it.key] = cb
			y = y - ROW_H
		end
		deepest = math.min(deepest, y)
	end

	-- channels: all, or only the ones ticked
	local cy = deepest - 8
	label(d, PAD, cy, L["Channels"], true)
	d.allChannels = check(d, PAD, cy - 20, L["All channels"])
	d.channelNote = label(d, PAD + COL_W, cy - 16, L["or only these:"])
	d.channels = {}
	for i = 1, MAX_CHANNELS do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local cb = check(d, PAD + col * COL_W, cy - 44 - row * ROW_H, "")
		d.channels[i] = cb
	end
	local wy = cy - 44 - math.ceil(MAX_CHANNELS / 3) * ROW_H - 8

	-- words
	label(d, PAD, wy, L["Only messages with this word (optional)"])
	d.word = edit(d, PAD, wy - 16, COL_W * 1.5 - 10)
	label(d, PAD + COL_W * 1.5, wy, L["Never messages with this word (optional)"])
	d.notWord = edit(d, PAD + COL_W * 1.5, wy - 16, COL_W * 1.5 - 10)
	d.everywhere = check(d, PAD, wy - 46, L["Whispers in every tab (all your tabs)"])

	local save = button(d, L["Save"], 130, function() E:Save() end)
	save:SetPoint("BOTTOMLEFT", PAD, PAD)
	local cancel = button(d, L["Cancel"], 130, function() d:Hide() end)
	cancel:SetPoint("LEFT", save, "RIGHT", 10, 0)
	d.status = S:Font(d, 11)
	d.status:SetPoint("LEFT", cancel, "RIGHT", 12, 0)
	d.status:SetTextColor(unpack(S.colors.muted))

	d:SetSize(width, -(wy - 46) + 22 + PAD * 2 + 22)
	d:SetPoint("CENTER")
	self.frame = d
end

function E:SetGroup(g, on)
	for _, it in ipairs(g.items) do self.frame.items[it.key]:SetChecked(on) end
end

function E:Open(index)
	if not self.frame then self:Build() end
	local d = self.frame
	local tab = index and ChA.db.tabs[index]
	if tab then F.Upgrade(tab) end
	d.index = index
	d.name:SetText(tab and tab.name or "")
	d.word:SetText(tab and tab.word or "")
	d.notWord:SetText(tab and tab.notWord or "")
	for key, cb in pairs(d.items) do cb:SetChecked(tab and tab.items[key] or false) end
	d.allChannels:SetChecked(tab and tab.allChannels or false)
	-- the channels you are in, and any the tab already ticks
	local chans, seen = {}, {}
	for _, ch in ipairs(F.Channels()) do if not seen[ch] then seen[ch] = true chans[#chans + 1] = ch end end
	for ch in pairs(tab and tab.channels or {}) do if not seen[ch] then seen[ch] = true chans[#chans + 1] = ch end end
	for i, cb in ipairs(d.channels) do
		local ch = chans[i]
		cb.channel = ch
		cb:SetShown(ch ~= nil)
		cb.label:SetShown(ch ~= nil)
		cb.label:SetText(ch and ("# " .. ch) or "")
		cb:SetChecked(ch and tab and tab.channels[ch] or false)
	end
	d.channelNote:SetShown(#chans > 0)
	d.everywhere:SetChecked(ChA.db.whispersEverywhere and true or false)
	d.status:SetText("")
	d:Show()
	if not tab then d.name:SetFocus() end
end

function E:Save()
	local d = self.frame
	local name = d.name:GetText()
	if not name or name:match("^%s*$") then
		d.status:SetText(L["Give the tab a name."])
		return
	end
	local tab = { name = name, items = {}, channels = {}, allChannels = d.allChannels:GetChecked() and true or false,
		word = d.word:GetText(), notWord = d.notWord:GetText() }
	for key, cb in pairs(d.items) do if cb:GetChecked() then tab.items[key] = true end end
	for _, cb in ipairs(d.channels) do
		if cb:IsShown() and cb.channel and cb:GetChecked() then tab.channels[cb.channel] = true end
	end
	ChA.db.whispersEverywhere = d.everywhere:GetChecked() and true or false
	if d.index and ChA.db.tabs[d.index] then
		ChA.db.tabs[d.index] = tab
	else
		table.insert(ChA.db.tabs, tab)
		d.index = #ChA.db.tabs
	end
	d:Hide()
	W:Select("tab:" .. d.index)
end

-- your tabs from Blizzard's chat tabs
function E:Import()
	local n = F:FromBlizzard()
	local d = self.frame
	if n > 0 then
		d:Hide()
		ChA:Print(L["%d tab(s) made from Blizzard's chat tabs."]:format(n))
		W:Select("tab:1")
	else
		d.status:SetText(L["No Blizzard chat tabs found."])
	end
end

-- the window and the menus open this editor
function W:OpenTabEditor(index) E:Open(index) end
