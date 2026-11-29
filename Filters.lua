-- Chat of Azeroth by DinX: what your own tabs show, as finely as Blizzard's chat
-- settings. Every kind of message is an item (Say, Emote, Guild, Officer,
-- Whisper, Party, Raid warning, NPC talk, Loot, Money, Experience, ...); a tab
-- ticks items, all channels or some channels, and can ask for a word or the
-- absence of one. "Whispers in every tab" adds whispers to all your tabs.
-- Your tabs can also be made from Blizzard's own chat tabs in one go.
-- Old tabs (coarse kinds: guild, party, system, ...) are turned into items the
-- first time they are used.
local _, ns = ...
local ChA = ns.ChA
local St = ChA.Store

local F = ChA:NewModule("Filters")

-- the items, in groups as the tab editor shows them; events without CHAT_MSG_
F.GROUPS = {
	{ label = "Chat", items = {
		{ key = "say", label = "Say", events = { "SAY" } },
		{ key = "emote", label = "Emotes", events = { "EMOTE", "TEXT_EMOTE" } },
		{ key = "yell", label = "Yell", events = { "YELL" } },
		{ key = "guild", label = "Guild", events = { "GUILD" } },
		{ key = "officer", label = "Officer", events = { "OFFICER" } },
		{ key = "guildach", label = "Guild achievements", events = { "GUILD_ACHIEVEMENT" } },
		{ key = "whisper", label = "Whispers", events = { "WHISPER", "WHISPER_INFORM" } },
		{ key = "bnwhisper", label = "Battle.net whispers", events = { "BN_WHISPER", "BN_WHISPER_INFORM" } },
		{ key = "party", label = "Party", events = { "PARTY", "PARTY_LEADER" } },
		{ key = "raid", label = "Raid", events = { "RAID", "RAID_LEADER" } },
		{ key = "raidwarning", label = "Raid warnings", events = { "RAID_WARNING" } },
		{ key = "instance", label = "Instance", events = { "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" } },
	} },
	{ label = "Creatures and rewards", items = {
		{ key = "npc", label = "NPCs talking", events = { "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_PARTY" } },
		{ key = "npcwhisper", label = "NPC whispers", events = { "MONSTER_WHISPER" } },
		{ key = "boss", label = "Boss emotes", events = { "RAID_BOSS_EMOTE", "RAID_BOSS_WHISPER" } },
		{ key = "loot", label = "Loot", events = { "LOOT" } },
		{ key = "money", label = "Money", events = { "MONEY" } },
		{ key = "currency", label = "Currency", events = { "CURRENCY" } },
		{ key = "xp", label = "Experience", events = { "COMBAT_XP_GAIN" } },
		{ key = "honor", label = "Honor", events = { "COMBAT_HONOR_GAIN" } },
		{ key = "rep", label = "Reputation", events = { "COMBAT_FACTION_CHANGE" } },
		{ key = "skill", label = "Skill-ups", events = { "SKILL" } },
		{ key = "tradeskill", label = "Crafting", events = { "TRADESKILLS" } },
		{ key = "achievement", label = "Achievements", events = { "ACHIEVEMENT" } },
	} },
	{ label = "System", items = {
		{ key = "system", label = "System messages", events = { "SYSTEM", "RESTRICTED", "FILTERED", "IGNORED", "CHANNEL_NOTICE" } },
		{ key = "afk", label = "AFK and DND", events = { "AFK", "DND" } },
		{ key = "bg", label = "Battleground", events = { "BG_SYSTEM_NEUTRAL", "BG_SYSTEM_ALLIANCE", "BG_SYSTEM_HORDE" } },
		{ key = "opening", label = "Opening", events = { "OPENING" } },
		{ key = "petinfo", label = "Pet info", events = { "PET_INFO" } },
	} },
}

-- event -> item key
F.EVENT_ITEM = {}
for _, g in ipairs(F.GROUPS) do
	for _, it in ipairs(g.items) do
		for _, ev in ipairs(it.events) do F.EVENT_ITEM[ev] = it.key end
	end
end

-- the old coarse kinds, as items
F.KIND_ITEMS = {
	["local"] = { "say", "emote", "yell", "npc" },
	guild = { "guild", "officer", "guildach" },
	party = { "party" },
	raid = { "raid", "raidwarning" },
	instance = { "instance" },
	loot = { "loot", "money", "currency" },
	system = { "system", "xp", "honor", "rep", "skill", "tradeskill", "opening", "petinfo", "achievement", "bg", "afk" },
	whispers = { "whisper", "bnwhisper", "npcwhisper" },
	boss = { "boss" },
}

-- an old tab (kinds) becomes items once; channels stay as they were
function F.Upgrade(tab)
	if type(tab) ~= "table" or type(tab.items) == "table" then return tab end
	tab.items = {}
	for kind, on in pairs(type(tab.kinds) == "table" and tab.kinds or {}) do
		if on then
			if kind == "channels" then tab.allChannels = true end
			for _, key in ipairs(F.KIND_ITEMS[kind] or {}) do tab.items[key] = true end
		end
	end
	tab.channels = type(tab.channels) == "table" and tab.channels or {}
	tab.kinds = nil
	return tab
end

local function hasWord(text, word)
	return type(text) == "string" and text:lower():find(word:lower(), 1, true) ~= nil
end

-- does this message belong in your tab?
function F.Matches(tab, m)
	if type(tab) ~= "table" or type(m) ~= "table" then return false end
	F.Upgrade(tab)
	local item = F.EVENT_ITEM[m.event]
	local yes = item and tab.items[item]
	if not yes and m.kind == "channels" and m.channel then
		yes = tab.allChannels or tab.channels[m.channel]
	end
	-- "Whispers in every tab"
	if not yes and ChA.db.whispersEverywhere and (item == "whisper" or item == "bnwhisper") then return true end
	if not yes then return false end
	local word = tab.word
	if type(word) == "string" and word ~= "" then
		if m.secret or not hasWord(m.text, word) then return false end
	end
	local nope = tab.notWord
	if type(nope) == "string" and nope ~= "" and not m.secret and hasWord(m.text, nope) then return false end
	return true
end
St.Matches = F.Matches -- the store, the window and the unread counts all use this

-- the channels you are in, by name
function F.Channels()
	local out, seen = {}, {}
	if GetChannelList then
		local list = { GetChannelList() }
		for i = 1, #list, 3 do
			local name = St.BaseName and St.BaseName(list[i + 1]) or list[i + 1]
			if type(name) == "string" and not seen[name] then seen[name] = true out[#out + 1] = name end
		end
	end
	return out
end

-- Blizzard's message groups (as GetChatWindowMessages names them) that are not an event of ours
local BLIZZ_ALIAS = {
	BG_HORDE = "bg", BG_ALLIANCE = "bg", BG_NEUTRAL = "bg",
	MONSTER_BOSS_EMOTE = "boss", MONSTER_BOSS_WHISPER = "boss", ERRORS = "system",
}

-- your tabs from Blizzard's chat tabs (General, Guild, ...): items and channels as
-- ticked there. A tab of yours with the same name is replaced. Returns the number made.
function F:FromBlizzard()
	if not (GetChatWindowInfo and GetChatWindowMessages) then return 0 end
	local made = 0
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local ok, name, _, _, _, _, _, shown, _, docked = pcall(GetChatWindowInfo, i)
		local isLog = (i == 2) or (name == (COMBAT_LOG or "Combat Log"))
		if ok and type(name) == "string" and name ~= "" and (shown or docked) and not isLog then
			local tab = { name = name, items = {}, channels = {}, allChannels = false }
			for _, group in ipairs({ GetChatWindowMessages(i) }) do
				local key = BLIZZ_ALIAS[group] or F.EVENT_ITEM[group]
				if key then tab.items[key] = true end
			end
			if GetChatWindowChannels then
				local list = { GetChatWindowChannels(i) }
				for k = 1, #list, 2 do
					local ch = St.BaseName and St.BaseName(list[k]) or list[k]
					if type(ch) == "string" and ch ~= "" then tab.channels[ch] = true end
				end
			end
			if next(tab.items) or next(tab.channels) then
				local replaced = false
				for n, t in ipairs(ChA.db.tabs) do
					if t.name == name then ChA.db.tabs[n] = tab replaced = true break end
				end
				if not replaced then table.insert(ChA.db.tabs, tab) end
				made = made + 1
			end
		end
	end
	return made
end

function F:OnInit()
	if ChA.db.whispersEverywhere == nil then ChA.db.whispersEverywhere = false end
	for _, tab in ipairs(ChA.db.tabs) do F.Upgrade(tab) end
end
