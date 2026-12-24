--[[
--
--  EkWaitList compatibility layer.
--
--  One code path for World of Warcraft retail (Midnight, 12.x) and
--  World of Warcraft: Forever (1.60.x). Both run the Mainline UI code
--  family, so the guards below test for each API rather than for the
--  client: the C_ namespaced API is preferred, and the old global is
--  used only when the namespaced one is missing.
--
--  Loaded from EkWaitList.xml before EkWaitList.lua.
--
--]]

local Compat = {};
EkWaitList_Compat = Compat;

local C_GuildInfo = C_GuildInfo;
local C_FriendList = C_FriendList;
local C_PartyInfo = C_PartyInfo;
local C_ChatInfo = C_ChatInfo;
local C_CVar = C_CVar;
local C_EventUtils = C_EventUtils;

-- ------
-- Game flavor (informational; behavior is driven by API presence).
-- ------
Compat.IsRetail = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE);
Compat.IsForever = (WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT);

-- ------
-- Secret values (Midnight and Forever). Chat event payloads such as the
-- CHAT_MSG_WHISPER text and sender are secret while chat messaging is
-- locked down (e.g. in instance encounters). Tainted addon code cannot
-- compare or pattern-match them, so callers must skip them.
-- ------
function Compat.IsSecret(value)
	if (issecretvalue) then
		return issecretvalue(value) and true or false;
	end
	return false;
end

-- ------
-- Events
-- ------
function Compat.RegisterEventIfValid(frame, event)
	-- Events removed from the client (e.g. PARTY_MEMBERS_CHANGED) are skipped.
	if (C_EventUtils and C_EventUtils.IsEventValid) then
		if (not C_EventUtils.IsEventValid(event)) then
			return false;
		end
		frame:RegisterEvent(event);
		return true;
	end
	return pcall(frame.RegisterEvent, frame, event);
end

-- ------
-- Guild
-- ------
function Compat.GuildRoster()
	if (C_GuildInfo and C_GuildInfo.GuildRoster) then
		return C_GuildInfo.GuildRoster();
	elseif (GuildRoster) then
		return GuildRoster();
	end
end

function Compat.SetGuildRosterShowOffline(offline)
	-- Returns true if the client has this function (and so will fire GUILD_ROSTER_UPDATE).
	if (C_GuildInfo and C_GuildInfo.SetGuildRosterShowOffline) then
		C_GuildInfo.SetGuildRosterShowOffline(offline);
		return true;
	elseif (SetGuildRosterShowOffline) then
		SetGuildRosterShowOffline(offline);
		return true;
	end
	return false;
end

function Compat.GetGuildRosterShowOffline()
	if (C_GuildInfo and C_GuildInfo.GetGuildRosterShowOffline) then
		return C_GuildInfo.GetGuildRosterShowOffline();
	elseif (GetGuildRosterShowOffline) then
		return GetGuildRosterShowOffline();
	end
	return true;
end

function Compat.GuildControlGetRankFlags(rankOrder)
	-- rankOrder: 1 == guild master. Returns an array of booleans.
	if (C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags) then
		return C_GuildInfo.GuildControlGetRankFlags(rankOrder) or {};
	elseif (GuildControlGetRankFlags and GuildControlSetRank) then
		GuildControlSetRank(rankOrder);
		local flags = { GuildControlGetRankFlags() };
		for i = 1, #flags do
			flags[i] = (flags[i] == 1 or flags[i] == true);
		end
		return flags;
	end
	return {};
end

-- ------
-- Who / invite / whisper
-- ------
function Compat.SendWho(filter)
	if (C_FriendList and C_FriendList.SendWho) then
		return C_FriendList.SendWho(filter);
	elseif (SendWho) then
		return SendWho(filter);
	end
end

function Compat.InviteUnit(name)
	if (C_PartyInfo and C_PartyInfo.InviteUnit) then
		return C_PartyInfo.InviteUnit(name);
	elseif (InviteUnit) then
		return InviteUnit(name);
	elseif (InviteByName) then
		return InviteByName(name);
	end
end

function Compat.SendTell(name)
	if (ChatFrameUtil and ChatFrameUtil.SendTell) then
		return ChatFrameUtil.SendTell(name);
	elseif (ChatFrame_SendTell) then
		return ChatFrame_SendTell(name);
	end
end

-- ------
-- Chat
-- ------
function Compat.SendChatMessage(msg, chatType, languageID, target)
	if (chatType) then
		chatType = string.upper(chatType);
	end
	if (C_ChatInfo and C_ChatInfo.SendChatMessage) then
		return C_ChatInfo.SendChatMessage(msg, chatType, languageID, target);
	elseif (SendChatMessage) then
		return SendChatMessage(msg, chatType, languageID, target);
	end
end

function Compat.AddMessageEventFilter(event, filter)
	-- filter(chatFrame, event, ...) returns true to hide the message.
	if (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) then
		ChatFrameUtil.AddMessageEventFilter(event, filter);
	elseif (ChatFrame_AddMessageEventFilter) then
		ChatFrame_AddMessageEventFilter(event, filter);
	end
end

-- ------
-- CVars
-- ------
function Compat.GetCVar(name)
	if (C_CVar and C_CVar.GetCVar) then
		return C_CVar.GetCVar(name);
	end
	return GetCVar(name);
end

function Compat.SetCVar(name, value)
	if (value ~= nil) then
		value = tostring(value);
	end
	if (C_CVar and C_CVar.SetCVar) then
		return C_CVar.SetCVar(name, value);
	end
	return SetCVar(name, value);
end
