--[[
--
--  EkWaitList fair bench rotation (2026).
--
--  Remembers, across sessions and weeks, how long each player has sat on the
--  wait list since they last got into the raid ("owed" bench time). When a
--  spot opens, the wait list is ranked by:
--    1. the role the raid is short of (tank / healer / damage),
--    2. owed bench time (longest first),
--    3. attendance % (EkImport / EkRaidAttend data, when installed),
--    4. wait list position.
--  The "Next up" panel beside the window shows the top names with a one-click
--  Invite (an invite needs a mouse click) and a "Post status" button that
--  writes a short line to guild chat.
--
--  Bench time is tracked per main character (guild-note main names), so a
--  player's alts share one record.
--
--  Commands:
--    /ekwl role <name> <tank|heal|dps|any>   set a player's role
--    /ekwl need <tanks> <healers>            set the raid's role targets
--    /ekwl bench                             print the bench ranking
--
--]]

-- ------
-- Saved variables (defaults; saved values replace these at load).
-- ------
EkWaitList_Bench = {};  -- [key] = { name, owed, since, played, total, role, mod }
EkWaitList_RoleTargets = { TANK = 2, HEALER = 4 };

EkWaitList_Rotation = {};
local R = EkWaitList_Rotation;

local ROLE_WORDS = {
	tank = "TANK", tanks = "TANK", tanking = "TANK",
	heal = "HEALER", heals = "HEALER", healer = "HEALER", healing = "HEALER",
	dps = "DAMAGER", damage = "DAMAGER", dd = "DAMAGER", melee = "DAMAGER", ranged = "DAMAGER",
	any = "ANY", flex = "ANY",
};
local ROLE_LABEL = { TANK = "tank", HEALER = "healer", DAMAGER = "dps", ANY = "any" };

-- Classes that can only fill the damage role (class file names).
local DPS_ONLY = { HUNTER = true, MAGE = true, ROGUE = true, WARLOCK = true };

local function Now()
	if (GetServerTime) then
		return GetServerTime();
	end
	return time();
end
R.Now = Now;

-- ------
-- Keys and roles
-- ------
function R.Key(name)
	if (not name or name == "") then
		return nil;
	end
	local main = EkWaitList_GetMainName and EkWaitList_GetMainName(name);
	if (main and main ~= "") then
		name = main;
	end
	return string.lower(name);
end

function R.RoleFromText(text)
	if (type(text) ~= "string") then
		return nil;
	end
	for word in string.gmatch(string.lower(text), "%a+") do
		if (ROLE_WORDS[word]) then
			return ROLE_WORDS[word];
		end
	end
	return nil;
end

local function ClassFileFromName(className)
	if (not className) then
		return nil;
	end
	for i = 1, #EkWaitList_ClassList do
		local c = EkWaitList_ClassList[i];
		if (c.name == className) then
			return c.type;
		end
	end
	return nil;
end

function R.RoleOf(rec)
	-- Ledger role (set with /ekwl role), then a role word in the comment,
	-- then damage for damage-only classes; otherwise ANY.
	local b = EkWaitList_Bench[R.Key(rec.name) or ""];
	if (b and b.role) then
		return b.role;
	end
	local fromComment = R.RoleFromText(rec.comment);
	if (fromComment) then
		return fromComment;
	end
	if (DPS_ONLY[ClassFileFromName(rec.class) or ""]) then
		return "DAMAGER";
	end
	return "ANY";
end

-- ------
-- Bench ledger
-- ------
local function Entry(key, name)
	local b = EkWaitList_Bench[key];
	if (not b) then
		b = { name = name, owed = 0, total = 0 };
		EkWaitList_Bench[key] = b;
	end
	return b;
end

function R.Owed(b, now)
	if (not b) then
		return 0;
	end
	local owed = b.owed or 0;
	if (b.since) then
		owed = owed + math.max(0, (now or Now()) - b.since);
	end
	return owed;
end

local function InMyGroup(name)
	if (not name or name == "") then
		return false;
	end
	return (UnitInRaid and UnitInRaid(name)) or (UnitInParty and UnitInParty(name)) or false;
end

function R.Reconcile()
	-- Start the clock for everyone on the wait list; stop it for everyone who
	-- left. Someone who left the list and is now in our group "played": their
	-- owed time is paid off.
	local now = Now();
	local onList = {};
	for i = 1, #EkWaitList_WaitList do
		local rec = EkWaitList_WaitList[i];
		local key = R.Key(rec.name);
		if (key) then
			onList[key] = true;
			local b = Entry(key, rec.name);
			if (not b.since) then
				b.since = now;
				b.mod = now;
			end
		end
	end
	for key, b in pairs(EkWaitList_Bench) do
		if (b.since and not onList[key]) then
			local sat = math.max(0, now - b.since);
			b.total = (b.total or 0) + sat;
			b.since = nil;
			if (InMyGroup(b.name)) then
				b.owed = 0;
				b.played = now;
			else
				b.owed = (b.owed or 0) + sat;
			end
			b.mod = now;
		end
	end
end

function R.Pause()
	-- Bench time only counts while you are online running the list: close the
	-- open intervals at logout; the next Reconcile reopens them.
	local now = Now();
	for key, b in pairs(EkWaitList_Bench) do
		if (b.since) then
			local sat = math.max(0, now - b.since);
			b.owed = (b.owed or 0) + sat;
			b.total = (b.total or 0) + sat;
			b.since = nil;
		end
	end
end

-- ------
-- Role need
-- ------
function R.NeededRole()
	if (not IsInRaid or not IsInRaid()) then
		return nil;
	end
	local have = { TANK = 0, HEALER = 0, DAMAGER = 0 };
	for i = 1, GetNumGroupMembers() do
		local role = UnitGroupRolesAssigned("raid" .. i);
		if (have[role]) then
			have[role] = have[role] + 1;
		end
	end
	local t = EkWaitList_RoleTargets or {};
	if (have.TANK < (t.TANK or 2)) then
		return "TANK";
	elseif (have.HEALER < (t.HEALER or 4)) then
		return "HEALER";
	end
	return "DAMAGER";
end

-- ------
-- Ranking
-- ------
function R.Ranked()
	R.Reconcile();
	local now = Now();
	local need = R.NeededRole();
	local list = {};
	for i = 1, #EkWaitList_WaitList do
		local rec = EkWaitList_WaitList[i];
		local role = R.RoleOf(rec);
		local match = 1;
		if (need) then
			if (role == need) then
				match = 2;
			elseif (role == "ANY") then
				match = 1;
			else
				match = 0;
			end
		end
		local b = EkWaitList_Bench[R.Key(rec.name) or ""];
		table.insert(list, {
			rec = rec, name = rec.name, role = role, match = match,
			owed = R.Owed(b, now), percent = tonumber(rec.percent) or 0, pos = rec.pos or i,
		});
	end
	table.sort(list, function(a, b)
		if (a.match ~= b.match) then return a.match > b.match; end
		if (a.owed ~= b.owed) then return a.owed > b.owed; end
		if (a.percent ~= b.percent) then return a.percent > b.percent; end
		return a.pos < b.pos;
	end);
	return list, need;
end

function R.FormatTime(seconds)
	seconds = math.floor(seconds or 0);
	local d = math.floor(seconds / 86400);
	local h = math.floor((seconds % 86400) / 3600);
	local m = math.floor((seconds % 3600) / 60);
	if (d > 0) then
		return string.format("%dd %dh", d, h);
	elseif (h > 0) then
		return string.format("%dh %dm", h, m);
	end
	return string.format("%dm", m);
end

function R.StatusLine()
	local _, need = R.Ranked();
	local n = #EkWaitList_WaitList;
	local text = string.format("Waitlist: %d waiting", n);
	if (need == "TANK") then
		text = text .. ", need tank";
	elseif (need == "HEALER") then
		text = text .. ", need healer";
	end
	return text;
end

function R.PostStatus()
	-- Called from a button click.
	if (not IsInGuild()) then
		EkWaitList_Print("You are not in a guild.");
		return;
	end
	EkWaitList_Compat.SendChatMessage(R.StatusLine(), "GUILD");
end

function R.Invite(name)
	-- Called from a button click (inviting needs a hardware event).
	if (name and name ~= "") then
		EkWaitList_Compat.InviteUnit(name);
	end
end

-- ------
-- Commands
-- ------
function R.Command(command, rest)
	if (command == "role") then
		local name, word = string.match(rest or "", "^%s*(%S+)%s+(%S+)");
		local role = word and ROLE_WORDS[string.lower(word)];
		if (not name or not role) then
			EkWaitList_Print("Usage: /ekwl role <name> <tank|heal|dps|any>");
			return true;
		end
		local key = R.Key(EkWaitList_NormalizeName(name));
		local b = Entry(key, EkWaitList_NormalizeName(name));
		b.role = (role ~= "ANY") and role or nil;
		b.mod = Now();
		EkWaitList_Print(string.format("%s: role set to %s.", b.name, ROLE_LABEL[role]));
		R.UpdatePanel();
		return true;

	elseif (command == "need") then
		local tanks, heals = string.match(rest or "", "^%s*(%d+)%s+(%d+)");
		if (not tanks) then
			EkWaitList_Print("Usage: /ekwl need <tanks> <healers>");
			return true;
		end
		EkWaitList_RoleTargets = { TANK = tonumber(tanks), HEALER = tonumber(heals) };
		EkWaitList_Print(string.format("Raid targets: %s tanks, %s healers.", tanks, heals));
		R.UpdatePanel();
		return true;

	elseif (command == "bench") then
		local list, need = R.Ranked();
		EkWaitList_Print("Bench ranking" .. (need and (" (raid needs " .. ROLE_LABEL[need] .. ")") or "") .. ":");
		for i = 1, #list do
			local e = list[i];
			EkWaitList_Print(string.format("%d. %s (%s) - owed %s, %d%%", i, e.name, ROLE_LABEL[e.role] or "any",
				R.FormatTime(e.owed), e.percent));
		end
		return true;
	end
	return false;
end

-- ------
-- "Next up" panel
-- ------
local panel;
local ROWS = 3;

function R.CreatePanel()
	if (panel or not EkWaitList_Frame_) then
		return;
	end
	panel = CreateFrame("Frame", "EkWaitList_NextUpFrame", EkWaitList_Frame_, "BackdropTemplate");
	panel:SetSize(230, 200);
	panel:SetPoint("TOPLEFT", EkWaitList_Frame_, "TOPRIGHT", -32, -12);
	panel:SetBackdrop(BACKDROP_DIALOG_32_32);
	panel:EnableMouse(true);

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal");
	title:SetPoint("TOP", 0, -16);
	title:SetText("Next up");
	panel.Title = title;

	local needText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall");
	needText:SetPoint("TOP", title, "BOTTOM", 0, -4);
	panel.Need = needText;

	panel.Rows = {};
	for i = 1, ROWS do
		local row = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall");
		row:SetPoint("TOPLEFT", 18, -46 - (i - 1) * 16);
		row:SetPoint("RIGHT", -18, 0);
		row:SetJustifyH("LEFT");
		panel.Rows[i] = row;
	end

	local invite = CreateFrame("Button", "EkWaitList_NextUpInvite", panel, "UIPanelButtonTemplate");
	invite:SetSize(194, 22);
	invite:SetPoint("TOPLEFT", 18, -100);
	invite:SetScript("OnClick", function(self)
		R.Invite(self.target);
	end);
	panel.Invite = invite;

	local post = CreateFrame("Button", "EkWaitList_NextUpPost", panel, "UIPanelButtonTemplate");
	post:SetSize(194, 22);
	post:SetPoint("TOPLEFT", invite, "BOTTOMLEFT", 0, -4);
	post:SetText("Post status to guild");
	post:SetScript("OnClick", function()
		R.PostStatus();
	end);
	post:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
		GameTooltip:SetText(R.StatusLine(), 1, 1, 1);
		GameTooltip:Show();
	end);
	post:SetScript("OnLeave", function() GameTooltip:Hide(); end);

	local sync = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall");
	sync:SetPoint("BOTTOMLEFT", 18, 16);
	sync:SetPoint("RIGHT", -18, 0);
	sync:SetJustifyH("LEFT");
	panel.Sync = sync;

	panel.elapsed = 0;
	panel:SetScript("OnUpdate", function(self, elapsed)
		self.elapsed = self.elapsed + elapsed;
		if (self.elapsed >= 2) then
			self.elapsed = 0;
			R.UpdatePanel();
		end
	end);
	panel:SetScript("OnShow", function() R.UpdatePanel(); end);
	R.UpdatePanel();
end

function R.UpdatePanel()
	if (not panel or not panel:IsVisible()) then
		return;
	end
	local list, need = R.Ranked();
	if (need) then
		panel.Need:SetText("Raid needs: " .. ROLE_LABEL[need]);
	else
		panel.Need:SetText("Not in a raid");
	end
	for i = 1, ROWS do
		local e = list[i];
		if (e) then
			panel.Rows[i]:SetText(string.format("%d. %s (%s) %s", i, e.name, ROLE_LABEL[e.role] or "any", R.FormatTime(e.owed)));
		else
			panel.Rows[i]:SetText(i == 1 and "Wait list is empty." or "");
		end
	end
	local top = list[1];
	if (top) then
		panel.Invite.target = top.name;
		panel.Invite:SetText("Invite " .. top.name);
		panel.Invite:Enable();
	else
		panel.Invite.target = nil;
		panel.Invite:SetText("Invite");
		panel.Invite:Disable();
	end
	if (EkWaitList_Sync and EkWaitList_Sync.StatusText) then
		panel.Sync:SetText(EkWaitList_Sync.StatusText());
	end
end

-- ------
-- Start-up and timer
-- ------
local ticker = CreateFrame("Frame");
ticker:RegisterEvent("PLAYER_LOGIN");
ticker:RegisterEvent("GROUP_ROSTER_UPDATE");
ticker:RegisterEvent("PLAYER_LOGOUT");
ticker.elapsed = 0;
ticker:SetScript("OnEvent", function(self, event)
	if (event == "PLAYER_LOGOUT") then
		R.Pause();
		return;
	end
	if (event == "PLAYER_LOGIN") then
		R.CreatePanel();
	end
	R.Reconcile();
end);
ticker:SetScript("OnUpdate", function(self, elapsed)
	self.elapsed = self.elapsed + elapsed;
	if (self.elapsed >= 15) then
		self.elapsed = 0;
		R.Reconcile();
	end
end);
