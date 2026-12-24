--[[
--
--  EkWaitList shared officer list (2026).
--
--  Officers running EkWaitList keep one wait list, and its bench history,
--  in step through addon messages on the guild channel (prefix "EKWL1").
--
--  * Who may send: a guild member whose rank can speak in officer chat
--    (checked on every received message against the guild roster). Others
--    can receive and view the shared list but never change it.
--  * Conflicts: every wait list entry carries a modified time and author.
--    Removed entries leave a tombstone for 14 days. When two officers change
--    the list at the same time, each entry keeps the newest change, so both
--    edits survive unless they touched the same player. Bench records merge
--    the same way.
--  * Midnight limits: nothing is sent while chat messaging is locked down
--    (C_ChatInfo.InChatMessagingLockdown, e.g. during instance encounters);
--    changes are sent after the lockdown ends.
--
--  Commands:
--    /ekwl sync        show sync status
--    /ekwl sync on|off turn sharing on or off
--    /ekwl sync now    send the full list to the other officers
--
--]]

EkWaitList_SyncEnabled = 1;  -- Saved: 1 == share the list with officers.
EkWaitList_SyncData = nil;   -- Saved: { entries = {[key] = entry}, lastFrom = name, lastTime = t }

EkWaitList_Sync = {};
local Y = EkWaitList_Sync;

local PREFIX = "EKWL1";
local FS, RS, GS = "\031", "\030", "\029";  -- field, record and group separators
local CHUNK = 230;
local TOMBSTONE_DAYS = 14;

local applying = false;      -- true while a received list is being written into the wait list
local pendingSend = nil;     -- time at which to broadcast local changes
local lastSent = 0;
local status = "Sharing: starting";
local inbound = {};          -- [sender .. id] = { total, parts = {}, count }

local function Now()
	return EkWaitList_Rotation and EkWaitList_Rotation.Now() or time();
end

local function Me()
	return (UnitName("player"));
end

local function Clean(text)
	text = tostring(text or "");
	return (string.gsub(text, "[%z\029\030\031]", ""));
end

local function ShortName(sender)
	if (Ambiguate) then
		return Ambiguate(sender, "short") or sender;
	end
	return (string.match(sender, "^[^-]+") or sender);
end

-- ------
-- Permission
-- ------
function Y.IAmOfficer()
	if (not IsInGuild()) then
		return false;
	end
	if (C_GuildInfo and C_GuildInfo.IsGuildOfficer and C_GuildInfo.IsGuildOfficer()) then
		return true;
	end
	return EkCanOfficerChat() and true or false;
end

function Y.SenderIsOfficer(sender)
	local name = ShortName(sender);
	local pos = EkWaitList_IsNameInGuild(name);
	if (not pos or pos <= 0) then
		return false;
	end
	local grec = EkWaitList_GuildInfo[pos];
	local rankIndex = grec and grec["rankIndex"];
	if (rankIndex == nil) then
		return false;
	end
	return EkCanOfficerChat(rankIndex) and true or false;
end

-- ------
-- Entries: the shared form of the wait list
-- ------
local function Data()
	if (type(EkWaitList_SyncData) ~= "table") then
		EkWaitList_SyncData = {};
	end
	EkWaitList_SyncData.entries = EkWaitList_SyncData.entries or {};
	return EkWaitList_SyncData;
end

local function EntryFromRec(rec)
	return {
		name = rec.name or "", class = rec.class or "", alt = rec.altname or "",
		comment = rec.comment or "", added = rec.local_time or 0,
	};
end

local function SameContent(a, b)
	return a.name == b.name and a.class == b.class and a.alt == b.alt and a.comment == b.comment;
end

function Y.CaptureLocal()
	-- Compare the wait list with the last shared state and stamp what changed.
	-- Returns true if anything changed.
	if (applying) then
		return false;
	end
	local entries = Data().entries;
	local now, me = Now(), Me();
	local changed = false;
	local seen = {};
	for i = 1, #EkWaitList_WaitList do
		local rec = EkWaitList_WaitList[i];
		local key = string.lower(rec.name or "");
		if (key ~= "") then
			seen[key] = true;
			local e = entries[key];
			local fresh = EntryFromRec(rec);
			if (not e or e.del or not SameContent(e, fresh)) then
				fresh.mod, fresh.by = now, me;
				if (e and not e.del and e.added and e.added > 0) then
					fresh.added = e.added;
				end
				entries[key] = fresh;
				changed = true;
			end
		end
	end
	for key, e in pairs(entries) do
		if (not seen[key] and not e.del) then
			e.del, e.mod, e.by = true, now, me;
			changed = true;
		end
		if (e.del and (now - (e.mod or 0)) > TOMBSTONE_DAYS * 86400) then
			entries[key] = nil;
		end
	end
	return changed;
end

local function Newer(a, b)
	-- Is entry a newer than entry b?
	if (not b) then
		return true;
	end
	if ((a.mod or 0) ~= (b.mod or 0)) then
		return (a.mod or 0) > (b.mod or 0);
	end
	return (a.by or "") > (b.by or "");
end

function Y.ApplyToWaitList()
	-- Write the shared entries into the wait list, keeping existing records
	-- (and their local fields) for players who are still listed.
	local entries = Data().entries;
	local byKey = {};
	for i = 1, #EkWaitList_WaitList do
		local rec = EkWaitList_WaitList[i];
		byKey[string.lower(rec.name or "")] = rec;
	end
	local newList = {};
	for key, e in pairs(entries) do
		if (not e.del) then
			local rec = byKey[key];
			if (not rec) then
				rec = EkWaitList_WaitFrame_NewPlayer(0, e.name, e.class, e.alt, e.comment, 0, nil);
				if (e.added and e.added > 0) then
					rec.local_time = e.added;
				end
				rec["percent"] = EkWaitList_WaitFrame_LookupPercent(e.name);
			else
				rec["class"], rec["altname"], rec["comment"] = e.class, e.alt, e.comment;
			end
			table.insert(newList, rec);
		end
	end
	table.sort(newList, function(a, b) return (a.local_time or 0) < (b.local_time or 0); end);
	applying = true;
	wipe(EkWaitList_WaitList);
	for i = 1, #newList do
		newList[i]["pos"] = i;
		EkWaitList_WaitList[i] = newList[i];
	end
	EkWaitList_WaitFrame_Sort(EkWaitList_WaitFrame_Order);
	applying = false;
	EkWaitList_WaitFrame_Refresh_List();
	if (EkWaitList_Rotation) then
		EkWaitList_Rotation.Reconcile();
		EkWaitList_Rotation.UpdatePanel();
	end
end

-- ------
-- Serialization
-- ------
local function Serialize()
	local parts = {};
	for key, e in pairs(Data().entries) do
		table.insert(parts, table.concat({
			Clean(e.name), Clean(e.class), Clean(e.alt), Clean(e.comment),
			tostring(e.added or 0), tostring(e.mod or 0), Clean(e.by), e.del and "1" or "0",
		}, FS));
	end
	local bench = {};
	for key, b in pairs(EkWaitList_Bench) do
		table.insert(bench, table.concat({
			Clean(key), Clean(b.name), tostring(math.floor(b.owed or 0)), tostring(b.since or 0),
			tostring(b.played or 0), tostring(math.floor(b.total or 0)), Clean(b.role or ""), tostring(b.mod or 0),
		}, FS));
	end
	return table.concat(parts, RS) .. GS .. table.concat(bench, RS);
end

local function Split(text, sep)
	local out = {};
	if (text == nil or text == "") then
		return out;
	end
	local start = 1;
	while true do
		local i = string.find(text, sep, start, true);
		if (not i) then
			table.insert(out, string.sub(text, start));
			break;
		end
		table.insert(out, string.sub(text, start, i - 1));
		start = i + 1;
	end
	return out;
end

local function Merge(payload, sender)
	local groups = Split(payload, GS);
	local entries = Data().entries;
	local changed = false;
	for _, line in ipairs(Split(groups[1], RS)) do
		local f = Split(line, FS);
		if (#f >= 8 and f[1] ~= "") then
			local e = {
				name = f[1], class = f[2], alt = f[3], comment = f[4],
				added = tonumber(f[5]) or 0, mod = tonumber(f[6]) or 0, by = f[7], del = (f[8] == "1") or nil,
			};
			local key = string.lower(e.name);
			if (Newer(e, entries[key])) then
				entries[key] = e;
				changed = true;
			end
		end
	end
	for _, line in ipairs(Split(groups[2], RS)) do
		local f = Split(line, FS);
		if (#f >= 8 and f[1] ~= "") then
			local mod = tonumber(f[8]) or 0;
			local cur = EkWaitList_Bench[f[1]];
			if (not cur or mod > (cur.mod or 0)) then
				local since = tonumber(f[4]) or 0;
				EkWaitList_Bench[f[1]] = {
					name = f[2], owed = tonumber(f[3]) or 0, since = (since > 0) and since or nil,
					played = tonumber(f[5]) or 0, total = tonumber(f[6]) or 0,
					role = (f[7] ~= "") and f[7] or nil, mod = mod,
				};
			end
		end
	end
	Data().lastFrom, Data().lastTime = ShortName(sender), Now();
	return changed;
end

-- ------
-- Sending (throttled: a burst of 8, then 1 message a second)
-- ------
local queue, budget = {}, 8;

local function CanSend()
	if (EkWaitList_SyncEnabled ~= 1 or not IsInGuild()) then
		return false;
	end
	if (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
		return false;
	end
	return true;
end

local function Queue(msg, channel, target)
	table.insert(queue, { msg = msg, channel = channel or "GUILD", target = target });
end

function Y.Broadcast()
	if (not Y.IAmOfficer()) then
		return;
	end
	local payload = Serialize();
	local id = tostring(Now()) .. tostring(math.random(100, 999));
	-- Cut into chunks without splitting a UTF-8 character.
	local chunks, pos = {}, 1;
	while (pos <= #payload) do
		local stop = math.min(#payload, pos + CHUNK - 1);
		while (stop < #payload and stop > pos) do
			local nextByte = string.byte(payload, stop + 1);
			if (nextByte < 128 or nextByte >= 192) then
				break;
			end
			stop = stop - 1;
		end
		table.insert(chunks, string.sub(payload, pos, stop));
		pos = stop + 1;
	end
	if (#chunks == 0) then
		chunks[1] = "";
	end
	local total = #chunks;
	for i = 1, total do
		Queue("S" .. FS .. id .. FS .. i .. FS .. total .. FS .. chunks[i]);
	end
	lastSent = Now();
	status = "Sharing: sent list at " .. date("%H:%M");
end

local function Receive(text, channel, sender)
	if (ShortName(sender) == Me()) then
		return;
	end
	local f = Split(text, FS);
	local kind = f[1];
	if (kind == "H") then
		-- Another officer came online: send them our list if we have one.
		if (Y.IAmOfficer() and next(Data().entries) and (Now() - lastSent) > 30) then
			pendingSend = GetTime() + 2 + math.random() * 4;
		end
		return;
	end
	if (kind ~= "S" or #f < 5) then
		return;
	end
	if (not Y.SenderIsOfficer(sender)) then
		return;  -- Only officers may change the shared list.
	end
	local id, seq, total = f[2], tonumber(f[3]), tonumber(f[4]);
	local chunk = table.concat(f, FS, 5);
	if (not seq or not total or total > 500 or seq < 1 or seq > total) then
		return;
	end
	local k = sender .. id;
	local buf = inbound[k];
	if (not buf) then
		buf = { total = total, parts = {}, count = 0, started = GetTime() };
		inbound[k] = buf;
	end
	if (not buf.parts[seq]) then
		buf.parts[seq] = chunk;
		buf.count = buf.count + 1;
	end
	if (buf.count >= buf.total) then
		inbound[k] = nil;
		Y.CaptureLocal();  -- stamp our own unsent edits first so they can win
		if (Merge(table.concat(buf.parts), sender)) then
			Y.ApplyToWaitList();
		end
		status = "Sharing: updated from " .. ShortName(sender) .. " at " .. date("%H:%M");
		EkWaitList_Print("Wait list updated from " .. ShortName(sender) .. ".");
	end
end

function Y.StatusText()
	if (EkWaitList_SyncEnabled ~= 1) then
		return "Sharing: off";
	end
	if (not IsInGuild()) then
		return "Sharing: not in a guild";
	end
	if (not Y.IAmOfficer()) then
		return "Sharing: view only (not an officer)";
	end
	return status;
end

function Y.Command(command, rest)
	if (command ~= "sync") then
		return false;
	end
	local arg = string.lower(string.match(rest or "", "^%s*(%S*)") or "");
	if (arg == "on") then
		EkWaitList_SyncEnabled = 1;
		Queue("H");
	elseif (arg == "off") then
		EkWaitList_SyncEnabled = 0;
	elseif (arg == "now") then
		Y.CaptureLocal();
		Y.Broadcast();
	end
	EkWaitList_Print(Y.StatusText());
	return true;
end

-- ------
-- Events and timer
-- ------
local frame = CreateFrame("Frame");
frame:RegisterEvent("PLAYER_LOGIN");
frame:RegisterEvent("CHAT_MSG_ADDON");
frame.elapsed, frame.scan = 0, 0;
frame:SetScript("OnEvent", function(self, event, ...)
	if (event == "PLAYER_LOGIN") then
		if (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then
			C_ChatInfo.RegisterAddonMessagePrefix(PREFIX);
		end
		Y.CaptureLocal();
		self.hello = GetTime() + 10;
	elseif (event == "CHAT_MSG_ADDON") then
		local prefix, text, channel, sender = ...;
		if (prefix == PREFIX and channel == "GUILD" and EkWaitList_SyncEnabled == 1
			and type(text) == "string" and type(sender) == "string") then
			Receive(text, channel, sender);
		end
	end
end);
frame:SetScript("OnUpdate", function(self, elapsed)
	self.elapsed = self.elapsed + elapsed;
	if (self.elapsed < 0.25) then
		return;
	end
	local step = self.elapsed;
	self.elapsed = 0;
	local t = GetTime();

	budget = math.min(8, budget + step);

	if (self.hello and t >= self.hello and CanSend()) then
		self.hello = nil;
		Queue("H");
	end

	-- Look for local edits every 3 seconds; send them 3 seconds later.
	self.scan = self.scan + step;
	if (self.scan >= 3) then
		self.scan = 0;
		if (EkWaitList_VarsLoaded and Y.CaptureLocal() and Y.IAmOfficer()) then
			pendingSend = t + 3;
		end
		for k, buf in pairs(inbound) do
			if (t - buf.started > 60) then
				inbound[k] = nil;  -- incomplete transfer
			end
		end
	end

	if (pendingSend and t >= pendingSend and CanSend()) then
		pendingSend = nil;
		Y.Broadcast();
	end

	while (#queue > 0 and budget >= 1 and CanSend()) do
		local m = table.remove(queue, 1);
		local result = C_ChatInfo.SendAddonMessage(PREFIX, m.msg, m.channel, m.target);
		if (result == 3 or result == 8) then  -- AddonMessageThrottle / ChannelThrottle: retry later
			table.insert(queue, 1, m);
			budget = 0;
			break;
		end
		budget = budget - 1;
	end
end);
