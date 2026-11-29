-- Chat of Azeroth by DinX: the window. Left: rooms (like Discord channels),
-- unread counts in bold, no blinking. Middle: the messages of the room you
-- picked. Bottom: Blizzard's own input box, set to that room, so you still
-- type and send every line yourself. "+ New tab" makes your own filtered tab.
local _, ns = ...
local ChA = ns.ChA
local L = ChA.L
local S = ChA.Style
local St = ChA.Store
local Safe, IsSecret = ChA.Safe, ChA.IsSecret

local W = ChA:NewModule("Window")

local HEAD, INPUT, ROW, PAD = 24, 26, 20, 4
local hider = CreateFrame("Frame")
hider:Hide()

-- fixed rooms, in this order; group rooms only when you are in one (or they have messages)
local FIXED = {
	{ key = "all", label = "All" },
	{ key = "system", label = "System" },
	{ key = "loot", label = "Loot" },
	{ key = "local", label = "Say and emotes" },
	{ key = "combatlog", label = "Combat log", need = function() return (_G.COMBATLOG or _G.ChatFrame2) ~= nil end },
	{ key = "guild", label = "Guild", need = function() return IsInGuild and IsInGuild() end },
	{ key = "party", label = "Party", need = function() return IsInGroup() end },
	{ key = "raid", label = "Raid", need = function() return IsInRaid() end },
	{ key = "instance", label = "Instance", need = function() return IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) end },
}
local KIND_LABEL = { system = "System", loot = "Loot", ["local"] = "Say and emotes", guild = "Guild", party = "Party",
	raid = "Raid", instance = "Instance", channels = "Channels", whispers = "Whispers" }
W.KIND_LABEL = KIND_LABEL

local function cfg() return ChA.char end

---------------------------------------------------------------------------
-- Where your typing goes: Blizzard's input box, set to the room you picked
---------------------------------------------------------------------------
local function editBox()
	return (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox) or _G.ChatFrame1EditBox
end

local function targetFor(key)
	if key == "local" then return "SAY" end
	if key == "guild" then return "GUILD" end
	if key == "party" then return "PARTY" end
	if key == "raid" then return "RAID" end
	if key == "instance" then return "INSTANCE_CHAT" end
	local ch = key:match("^ch:(.+)$")
	if ch and GetChannelList then
		-- the number of the channel you are in now with this name (any zone)
		local list = { GetChannelList() }
		for i = 1, #list, 3 do
			if type(list[i + 1]) == "string" and St.BaseName(list[i + 1]) == ch and tonumber(list[i]) then
				return "CHANNEL", tonumber(list[i])
			end
		end
	end
	if ch and GetChannelName then
		local id = GetChannelName(ch)
		if id and id > 0 then return "CHANNEL", id end
	end
	local who = key:match("^dm:(.+)$")
	if who and who ~= "?" then return "WHISPER", who end
end

local function aimInput(key)
	local eb = editBox()
	local kind, target = targetFor(key)
	if not (eb and kind) then return end
	eb:SetAttribute("chatType", kind)
	if kind == "CHANNEL" then eb:SetAttribute("channelTarget", target) end
	if kind == "WHISPER" then eb:SetAttribute("tellTarget", target) end
	W.aiming = true
	if ChatEdit_UpdateHeader then pcall(ChatEdit_UpdateHeader, eb) end
	W.aiming = false
end
W.EditBox, W.TargetFor = editBox, targetFor

---------------------------------------------------------------------------
-- Blizzard's chat windows out of sight (their input box moves into ours)
---------------------------------------------------------------------------
local BLIZZARD_BITS = { "GeneralDockManager", "CombatLogQuickButtonFrame_Custom", "ChatFrameMenuButton", "ChatFrameChannelButton",
	"ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton" }

function W:HideBlizzard()
	if not cfg().hideBlizzard then return end
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf then
			cf:SetAlpha(0)
			cf:EnableMouse(false)
			if cf.EnableMouseWheel then cf:EnableMouseWheel(false) end
		end
		local tab = _G["ChatFrame" .. i .. "Tab"]
		if tab then tab:SetAlpha(0) tab:EnableMouse(false) end
		local bg = _G["ChatFrame" .. i .. "ButtonFrame"]
		if bg then bg:SetAlpha(0) end
	end
	for _, n in ipairs(BLIZZARD_BITS) do
		local f = _G[n]
		if f then f:SetAlpha(0) if f.EnableMouse then f:EnableMouse(false) end end
	end
end

function W:PlaceInput()
	local eb = editBox()
	if not (eb and self.frame) then return end
	eb:SetParent(self.frame)
	eb:ClearAllPoints()
	eb:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", cfg().sidebar + PAD, 2)
	eb:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -PAD, 2)
	eb:SetHeight(INPUT - 4)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function roomLabel(key)
	for _, r in ipairs(FIXED) do if r.key == key then return L[r.label] end end
	local ch = key:match("^ch:(.+)$")
	if ch then return "# " .. ch end
	local who = key:match("^dm:(.+)$")
	if who then return "@ " .. who end
	local n = tonumber(key:match("^tab:(%d+)$"))
	if n and ChA.db.tabs[n] then return "+ " .. ChA.db.tabs[n].name end
	return key
end
W.RoomLabel = roomLabel

function W:Build()
	local c = cfg()
	local f = CreateFrame("Frame", "ChatOfAzerothWindow", UIParent, "BackdropTemplate")
	S:Backdrop(f, 0.85)
	f:SetSize(c.width, c.height)
	f:SetFrameStrata("LOW")
	self.frame = f

	-- sidebar
	local side = CreateFrame("Frame", nil, f, "BackdropTemplate")
	side:SetPoint("TOPLEFT", 1, -1)
	side:SetPoint("BOTTOMLEFT", 1, 1)
	side:SetWidth(c.sidebar)
	side:SetBackdrop({ bgFile = S.flat })
	side:SetBackdropColor(0.06, 0.07, 0.10, 0.95)
	side:EnableMouseWheel(true)
	side:SetScript("OnMouseWheel", function(_, d)
		W.sideOffset = math.max(0, (W.sideOffset or 0) - d)
		W:RenderSidebar()
	end)
	self.side = side
	self.buttons = {}

	-- header: the room you are in
	self.title = S:Font(f, 13)
	self.title:SetPoint("TOPLEFT", c.sidebar + 10, -6)
	self.title:SetTextColor(unpack(S.colors.accent))
	self.topic = S:Font(f, 10)
	self.topic:SetPoint("LEFT", self.title, "RIGHT", 8, 0)
	self.topic:SetTextColor(unpack(S.colors.muted))
	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(unpack(S.colors.edge))
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", c.sidebar + 1, -HEAD)
	line:SetPoint("TOPRIGHT", -1, -HEAD)

	-- messages
	local smf = CreateFrame("ScrollingMessageFrame", nil, f)
	smf:SetPoint("TOPLEFT", c.sidebar + 8, -HEAD - 4)
	smf:SetPoint("BOTTOMRIGHT", -8, INPUT + 6) -- the last line stays clear of the input box
	smf:SetFont(S.font, c.fontSize, S.flags)
	smf:SetShadowColor(0, 0, 0, 1)
	smf:SetShadowOffset(1, -1)
	smf:SetJustifyH("LEFT")
	-- a little air between lines, and long lines wrap indented: no lines on top of each other
	if smf.SetSpacing then smf:SetSpacing(2) end
	if smf.SetIndentedWordWrap then smf:SetIndentedWordWrap(true) end
	smf:SetFading(false)
	smf:SetMaxLines(500)
	smf:SetHyperlinksEnabled(true)
	smf:EnableMouseWheel(true)
	smf:SetScript("OnMouseWheel", function(self, d)
		if IsShiftKeyDown() then
			if d > 0 then self:ScrollToTop() else self:ScrollToBottom() end
		elseif d > 0 then self:ScrollUp() else self:ScrollDown() end
		local ok, bottom = pcall(self.AtBottom, self)
		if ok and bottom and W.NewLines then W:NewLines(0) end
	end)
	smf:SetScript("OnHyperlinkClick", function(self, link, text, button)
		local url = link:match("^url:(.+)$")
		if url then return W:CopyBox(url, L["Web address: Ctrl+C to copy, Esc to close"]) end
		if SetItemRef then SetItemRef(link, text, button, DEFAULT_CHAT_FRAME) end
	end)
	smf:SetScript("OnHyperlinkEnter", function(self, link)
		local kind = link:match("^(%a+):")
		if kind == "item" or kind == "spell" or kind == "quest" or kind == "achievement" or kind == "enchant" then
			GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
			pcall(GameTooltip.SetHyperlink, GameTooltip, link)
			GameTooltip:Show()
		end
	end)
	smf:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
	self.messages = smf

	-- input area background (Blizzard's input box sits on it)
	local inp = f:CreateTexture(nil, "BORDER")
	inp:SetColorTexture(0, 0, 0, 0.35)
	inp:SetPoint("BOTTOMLEFT", c.sidebar + 1, 1)
	inp:SetPoint("BOTTOMRIGHT", -1, 1)
	inp:SetHeight(INPUT)

	-- settings, always one click away
	local gear = CreateFrame("Button", nil, f)
	gear:SetHeight(18)
	gear:SetPoint("TOPRIGHT", -20, -3)
	gear.text = S:Font(gear, 10)
	gear.text:SetPoint("RIGHT")
	gear.text:SetText(L["Settings"])
	gear.text:SetTextColor(unpack(S.colors.muted))
	gear:SetWidth(gear.text:GetStringWidth() + 6)
	gear:SetScript("OnClick", function() ChA:ToggleConfig() end)
	gear:SetScript("OnEnter", function(b) b.text:SetTextColor(unpack(S.colors.accent)) end)
	gear:SetScript("OnLeave", function(b) b.text:SetTextColor(unpack(S.colors.muted)) end)

	-- the chat sits at the bottom of the screen: its grip is top-right and it grows upward
	local sizing = S:Sizing(f, "chat", { min = { 360, 140 }, max = { 1600, 900 }, apply = function(w, h)
		c.width, c.height = w or 560, h or 230
		f:SetSize(c.width, c.height)
		W:RenderSidebar()
	end })
	sizing.up = true
	S:RegisterMover(f, "chat", L["Chat"], function(fr)
		fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 8, 8)
	end, nil, sizing)
end

-- one sidebar entry
local function button(i)
	local b = W.buttons[i]
	if b then return b end
	b = CreateFrame("Button", nil, W.side)
	b:SetHeight(ROW)
	b:SetPoint("LEFT", 2, 0)
	b:SetPoint("RIGHT", -2, 0)
	b.hl = b:CreateTexture(nil, "BACKGROUND")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(0.41, 0.80, 0.94, 0.18)
	b.hl:Hide()
	b.text = S:Font(b, 12)
	b.text:SetPoint("LEFT", 8, 0)
	b.text:SetPoint("RIGHT", -26, 0)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(false)
	b.count = S:Font(b, 10)
	b.count:SetPoint("RIGHT", -6, 0)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, btn)
		if self.header then
			if self.group then
				cfg().collapsed[self.group] = not cfg().collapsed[self.group] or nil
				W:RenderSidebar()
			end
			return
		end
		if self.key == "newtab" then return W:OpenTabEditor() end
		if self.key == "join" then return W:JoinChannel() end
		if self.key == "morewhispers" then W.allWhispers = not W.allWhispers return W:RenderSidebar() end
		if btn == "RightButton" and self.key then return W:RoomMenu(self.key) end
		W:Select(self.key)
	end)
	b:SetScript("OnEnter", function(self)
		if self.header then
			if W.dragSection and self.group then self.hl:Show() end
			return
		end
		self.text:SetTextColor(1, 1, 1)
		-- dragging a tab: the row it would land on lights up
		if (W.dragTab and self.key and (self.key:match("^tab:%d+$") or self.key == "newtab"))
			or (W.dragRoom and self.key and self.section == W.dragRoom.section) then self.hl:Show() end
	end)
	b:SetScript("OnLeave", function() W:RenderSidebar() end)
	-- your own tabs: drag one onto another to move it there (onto "+ New tab": to the end)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function(self)
		local n = self.key and tonumber(self.key:match("^tab:(%d+)$"))
		if n then
			W.dragTab = n
		elseif self.header and self.group then
			W.dragSection = self.group
		elseif self.key and (self.section == "chat" or (self.section == "channels" and self.key:match("^ch:"))) then
			W.dragRoom = { section = self.section, key = self.key }
		else
			return
		end
		self.text:SetTextColor(unpack(S.colors.accent))
	end)
	b:SetScript("OnDragStop", function()
		local tab, sec, room = W.dragTab, W.dragSection, W.dragRoom
		W.dragTab, W.dragSection, W.dragRoom = nil, nil, nil
		local over
		for _, o in ipairs(W.buttons) do if o:IsShown() and o:IsMouseOver() then over = o end end
		if not over then return W:RenderSidebar() end
		if tab then
			local to = over.key and (tonumber(over.key:match("^tab:(%d+)$")) or (over.key == "newtab" and #ChA.db.tabs)) or nil
			if to then return W:MoveTab(tab, to) end
		elseif sec then
			-- onto a heading, or onto a room of that section
			local to = (over.header and over.group) or over.section
			if to then return W:MoveSection(sec, to) end
		elseif room and over.key and over.section == room.section then
			return W:MoveRoom(room.section, room.key, over.key)
		end
		W:RenderSidebar()
	end)
	W.buttons[i] = b
	return b
end

-- move your tab n to place m; unread counts and the open tab go along
function W:MoveTab(n, m)
	local tabs = ChA.db.tabs
	if not (tabs[n] and m >= 1 and m <= #tabs) or n == m then return self:RenderSidebar() end
	local unread, cur = {}, cfg().current
	for i = 1, #tabs do unread[i] = St.unread["tab:" .. i] or false St.unread["tab:" .. i] = nil end -- false: no holes
	local tab, count = table.remove(tabs, n), table.remove(unread, n)
	table.insert(tabs, m, tab)
	table.insert(unread, m, count)
	for i = 1, #tabs do St.unread["tab:" .. i] = unread[i] or nil end
	-- the tab you are looking at keeps being the one you look at
	local open = type(cur) == "string" and tonumber(cur:match("^tab:(%d+)$"))
	if open then
		if open == n then open = m
		elseif n < open and m >= open then open = open - 1
		elseif n > open and m <= open then open = open + 1 end
		cfg().current = "tab:" .. open
	end
	self:Select(cfg().current)
end

-- the channels you are in now, by name (zone channels once)
local function joined()
	local chans, seen = {}, {}
	if GetChannelList then
		local list = { GetChannelList() }
		for i = 1, #list, 3 do
			local name = St.BaseName(list[i + 1])
			if type(name) == "string" and not seen[name] then seen[name] = true chans[#chans + 1] = name end
		end
	end
	return chans
end
W.Joined = joined

-- the entries: { key, label, header = true for section titles (group = foldable) }
-- the sections in your order (drag a heading onto another): any new one last
local SECTIONS = { "chat", "channels", "whispers", "tabs" }
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function W:SectionOrder()
	local saved, out, seen = cfg().sections, {}, {}
	for _, k in ipairs(type(saved) == "table" and saved or {}) do
		if has(SECTIONS, k) and not seen[k] then seen[k] = true out[#out + 1] = k end
	end
	for _, k in ipairs(SECTIONS) do if not seen[k] then out[#out + 1] = k end end
	return out
end

-- rooms of a section in your order (dragged); the rest keep their own order after them
local function ordered(section, keys)
	local saved = cfg().roomOrder and cfg().roomOrder[section]
	if type(saved) ~= "table" or #saved == 0 then return keys end
	local rank = {}
	for i, k in ipairs(saved) do rank[k] = i end
	local idx = {}
	for i, k in ipairs(keys) do idx[k] = i end
	local out = {}
	for i, k in ipairs(keys) do out[i] = k end
	table.sort(out, function(a, b)
		local ra, rb = rank[a], rank[b]
		if ra and rb then return ra < rb end
		if ra or rb then return ra ~= nil end
		return idx[a] < idx[b]
	end)
	return out
end

function W:Entries()
	local out = {}
	local fold = cfg().collapsed
	local group
	local function add(key, label, header, muted)
		if header then
			group = key
			out[#out + 1] = { label = label, header = true, group = key, items = 0, unread = 0 }
		else
			local h = group and out[#out]
			for i = #out, 1, -1 do if out[i].header then h = out[i] break end end
			if h and h.group then
				h.items = h.items + 1
				h.unread = h.unread + (key and not cfg().muted[key] and St.unread[key] or 0)
			end
			if not (group and fold[group]) then out[#out + 1] = { key = key, label = label, muted = muted, section = group } end
		end
	end
	local build = {}
	function build.chat()
		add("chat", L["Chat"], true)
		local keys, label = {}, {}
		for _, r in ipairs(FIXED) do
			if not r.need or r.need() or (St.rooms[r.key] and #St.rooms[r.key] > 0) then keys[#keys + 1] = r.key label[r.key] = L[r.label] end
		end
		for _, k in ipairs(ordered("chat", keys)) do add(k, label[k]) end
	end
	function build.channels()
		-- channels you are in; muted ones last
		add("channels", L["Channels"], true)
		local keys = {}
		for _, ch in ipairs(joined()) do keys[#keys + 1] = "ch:" .. ch end
		keys = ordered("channels", keys)
		for _, k in ipairs(keys) do if not cfg().muted[k] then add(k, "# " .. k:sub(4)) end end
		for _, k in ipairs(keys) do if cfg().muted[k] then add(k, "# " .. k:sub(4), nil, true) end end
		add("join", L["+ Join channel"])
	end
	function build.whispers()
		-- whispers, the most recent first
		local dms = {}
		for key in pairs(St.rooms) do if key:match("^dm:") then dms[#dms + 1] = key end end
		table.sort(dms, function(a, b) return (St.seen[a] or 0) > (St.seen[b] or 0) end)
		if #dms == 0 then return end
		add("whispers", L["Whispers"], true)
		local max = self.allWhispers and #dms or math.min(8, #dms)
		for i = 1, max do add(dms[i], "@ " .. dms[i]:sub(4), nil, cfg().muted[dms[i]]) end
		if #dms > 8 then add("morewhispers", self.allWhispers and L["Fewer"] or L["+ %d more"]:format(#dms - 8)) end
	end
	function build.tabs()
		add("tabs", L["Your tabs"], true)
		for i, t in ipairs(ChA.db.tabs) do add("tab:" .. i, t.name) end
		add("newtab", L["+ New tab"])
	end
	for _, sec in ipairs(self:SectionOrder()) do build[sec]() end
	return out
end

-- drag a heading onto another heading: that section moves there
function W:MoveSection(from, to)
	local order = self:SectionOrder()
	local i, j
	for n, k in ipairs(order) do
		if k == from then i = n end
		if k == to then j = n end
	end
	if not (i and j) or i == j then return self:RenderSidebar() end
	table.insert(order, j, table.remove(order, i))
	cfg().sections = order
	self:RenderSidebar()
end

-- drag a room onto another of the same section (Chat, Channels): it moves there
function W:MoveRoom(section, from, to)
	local keys = {}
	for _, e in ipairs(self:Entries()) do
		if e.section == section and e.key and (e.key:match("^ch:") or section == "chat") then keys[#keys + 1] = e.key end
	end
	local i, j
	for n, k in ipairs(keys) do
		if k == from then i = n end
		if k == to then j = n end
	end
	if not (i and j) or i == j then return self:RenderSidebar() end
	table.insert(keys, j, table.remove(keys, i))
	cfg().roomOrder = type(cfg().roomOrder) == "table" and cfg().roomOrder or {}
	cfg().roomOrder[section] = keys
	self:RenderSidebar()
end

function W:RenderSidebar()
	if not self.side then return end
	local entries = self:Entries()
	local fit = math.max(1, math.floor((self.frame:GetHeight() - 8) / ROW))
	self.sideOffset = math.min(self.sideOffset or 0, math.max(0, #entries - fit))
	local cur = cfg().current
	local n = 0
	for i = self.sideOffset + 1, math.min(#entries, self.sideOffset + fit) do
		local e = entries[i]
		n = n + 1
		local b = button(n)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", W.side, "TOPLEFT", 2, -4 - (n - 1) * ROW)
		b:SetPoint("TOPRIGHT", W.side, "TOPRIGHT", -2, -4 - (n - 1) * ROW)
		b.key, b.header, b.group, b.section = e.key, e.header, e.group, e.section
		local unread = e.key and not cfg().muted[e.key] and St.unread[e.key]
		if e.header then
			-- a foldable group: "-" open, "+" folded (with its unread total)
			local folded = e.group and cfg().collapsed[e.group]
			b.text:SetText(e.group and ((folded and "+ " or "- ") .. e.label) or e.label)
			S:ApplyFont(b.text, 10)
			b.text:SetTextColor(unpack(S.colors.muted))
			b.count:SetText(folded and e.unread > 0 and e.unread or "")
			b.hl:Hide()
		else
			b.text:SetText(e.label)
			S:ApplyFont(b.text, 12, unread and "OUTLINE" or nil)
			if e.key == cur then b.text:SetTextColor(unpack(S.colors.accent))
			elseif e.muted then b.text:SetTextColor(0.45, 0.48, 0.52)
			elseif unread then b.text:SetTextColor(1, 1, 1)
			else b.text:SetTextColor(unpack(S.colors.text)) end
			b.count:SetText(unread and (unread > 99 and "99+" or unread) or "")
			b.hl:SetShown(e.key == cur)
		end
		b:Show()
	end
	for i = n + 1, #self.buttons do self.buttons[i]:Hide() end
end

-- add one message to the view (shown as is when Blizzard hides its text)
local function show(m)
	local smf = W.messages
	local line = St.Format(m)
	local r, g, b = St.Color(m)
	if line then
		smf:AddMessage(line, r, g, b)
	else
		pcall(smf.AddMessage, smf, m.text, r, g, b)
	end
end

-- Combat log: addons can't read it here, so Blizzard's own combat log window
-- is shown in our message area while you are in that room
local function combatLogFrame() return _G.COMBATLOG or _G.ChatFrame2 end
local qbParent -- where Blizzard keeps the filter bar, to give it back

function W:ShowCombatLog(on)
	local cl = combatLogFrame()
	local qb = _G.CombatLogQuickButtonFrame_Custom
	if not cl then return end
	if on then
		cl:ClearAllPoints()
		cl:SetPoint("TOPLEFT", self.messages, "TOPLEFT", 0, qb and -22 or 0)
		cl:SetPoint("BOTTOMRIGHT", self.messages, "BOTTOMRIGHT", 0, 0)
		cl:SetAlpha(1)
		-- same text as the rest of our chat (not saved in Blizzard's chat settings)
		pcall(cl.SetFont, cl, S.font, cfg().fontSize, S.flags)
		-- crafting messages belong in the chat, not the combat log
		if ChatFrame_RemoveMessageGroup and not self.craftOut then
			self.craftOut = true
			pcall(ChatFrame_RemoveMessageGroup, cl, "TRADESKILLS")
		end
		cl:EnableMouse(true)
		if cl.EnableMouseWheel then cl:EnableMouseWheel(true) end
		if not cl:IsShown() then cl:Show() end
		-- the filter bar (Me / What did I do / ...): Blizzard only shows it when its
		-- own combat log tab is picked, so we show it above the log ourselves
		if qb then
			qbParent = qbParent or qb:GetParent()
			qb:SetParent(self.frame)
			qb:ClearAllPoints()
			qb:SetPoint("BOTTOMLEFT", cl, "TOPLEFT", 0, 2)
			qb:SetPoint("BOTTOMRIGHT", cl, "TOPRIGHT", 0, 2)
			qb:SetAlpha(1)
			qb:EnableMouse(true)
			qb:Show()
		end
		self.messages:Hide()
	else
		if cfg().hideBlizzard then
			cl:SetAlpha(0)
			cl:EnableMouse(false)
			if cl.EnableMouseWheel then cl:EnableMouseWheel(false) end
			if qb then qb:SetAlpha(0) qb:EnableMouse(false) end
		end
		if qb and qbParent and qb:GetParent() == self.frame then qb:SetParent(qbParent) end
		self.messages:Show()
	end
end

function W:Select(key)
	local c = cfg()
	c.current = key or "all"
	St:Read(c.current)
	self.title:SetText(roomLabel(c.current))
	self:ShowCombatLog(c.current == "combatlog")
	if c.current == "combatlog" then
		self.topic:SetText(L["Blizzard's own combat log"])
		return self:RenderSidebar()
	end
	local kind, target = targetFor(c.current)
	self.topic:SetText(kind and L["typing goes here"] or "")
	self.messages:Clear()
	for _, m in ipairs(St:List(c.current)) do show(m) end
	self.messages:ScrollToBottom()
	if self.NewLines then self:NewLines(0) end
	aimInput(c.current)
	if self.UpdateTopic then self:UpdateTopic() end
	self:RenderSidebar()
end

function W:OnMessage(m)
	local cur = cfg().current
	local inView = (cur == "all" and not St.HiddenFromAll(m)) or m.room == cur
	local n = type(cur) == "string" and tonumber(cur:match("^tab:(%d+)$"))
	if n then inView = St.Matches(ChA.db.tabs[n], m) end
	if inView then
		show(m)
		-- scrolled up: a quiet "new messages" bar instead of jumping
		local ok, bottom = pcall(self.messages.AtBottom, self.messages)
		if self.NewLines and ok and bottom == false then self:NewLines((self.newCount or 0) + 1) end
	end
	self:RenderSidebar()
end

-- our chat off (or "hide Blizzard's" off): their windows and input box come back
function W:RestoreBlizzard()
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf then cf:SetAlpha(1) cf:EnableMouse(true) if cf.EnableMouseWheel then cf:EnableMouseWheel(true) end end
		local tab = _G["ChatFrame" .. i .. "Tab"]
		if tab then tab:SetAlpha(1) tab:EnableMouse(true) end
		local bg = _G["ChatFrame" .. i .. "ButtonFrame"]
		if bg then bg:SetAlpha(1) end
	end
	for _, n in ipairs(BLIZZARD_BITS) do
		local f = _G[n]
		if f then f:SetAlpha(1) if f.EnableMouse then f:EnableMouse(true) end end
	end
	local eb = editBox()
	if eb and _G.ChatFrame1 and eb:GetParent() == self.frame then
		eb:SetParent(_G.ChatFrame1)
		eb:ClearAllPoints()
		eb:SetPoint("TOPLEFT", _G.ChatFrame1, "BOTTOMLEFT", -5, -2)
		eb:SetPoint("TOPRIGHT", _G.ChatFrame1, "BOTTOMRIGHT", 5, -2)
	end
end

function W:Apply()
	local c = cfg()
	if not self.frame then return end
	self.frame:SetShown(c.enabled)
	if not c.enabled or not c.hideBlizzard then self:RestoreBlizzard() end
	if c.enabled then
		self:HideBlizzard()
		self:PlaceInput()
		self.messages:SetFont(S.font, c.fontSize, S.flags)
		self:Select(c.current)
	end
end

-- Your own tabs: the editor is in TabEditor.lua, the filter in Filters.lua

-- "+ Join channel": type a name, you join it (Blizzard's own join)
function W:JoinChannel()
	StaticPopupDialogs.CHATOFAZEROTH_JOIN = StaticPopupDialogs.CHATOFAZEROTH_JOIN or { button1 = OKAY, button2 = CANCEL,
		hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
	local p = StaticPopupDialogs.CHATOFAZEROTH_JOIN
	p.text = L["Which channel do you want to join?"]
	local function join(popup)
		local box = popup.editBox or popup.EditBox
		local name = box and box:GetText()
		if not name or name:match("^%s*$") then return end
		name = name:gsub("^#", ""):gsub("%s", "")
		if JoinPermanentChannel then JoinPermanentChannel(name) elseif JoinChannelByName then JoinChannelByName(name) end
		C_Timer.After(1, function() W:Select("ch:" .. name) end)
	end
	p.OnAccept = join
	p.EditBoxOnEnterPressed = function(box) join(box:GetParent()) box:GetParent():Hide() end
	StaticPopup_Show("CHATOFAZEROTH_JOIN")
end

-- right-click on your tab: the room menu (Menus.lua)
function W:TabMenu(key) return self:RoomMenu(key) end

function W:OnEnable()
	self:Build()
	ChA:Listen("MESSAGE", function(m) local ok = pcall(W.OnMessage, W, m) end)
	ChA:Listen("SETTINGS", function(group) if group == "chat" then pcall(W.Apply, W) end end)
	ChA:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(1, function() pcall(W.Apply, W) end) end)
	ChA:On("UPDATE_CHAT_WINDOWS", function() C_Timer.After(0.5, function()
		if not cfg().enabled then return end
		pcall(W.HideBlizzard, W)
		if cfg().current == "combatlog" then pcall(W.ShowCombatLog, W, true) end
	end) end)
	ChA:On("GROUP_ROSTER_UPDATE", function() pcall(W.RenderSidebar, W) end)
	ChA:On("CHANNEL_UI_UPDATE", function() pcall(W.RenderSidebar, W) end)
	pcall(W.Apply, W)
end
