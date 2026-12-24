-- luacheck config for EkWaitList (WoW Lua 5.1). Run: luacheck Compat.lua localization.lua EkWaitList.lua MinimapButton.lua Rotation.lua Sync.lua
std = "lua51"
max_line_length = false
unused = false
redefined = false
allow_defined_top = true
read_globals = {
	"strlower", "strupper", "strsub", "strlen", "strfind", "strmatch", "format", "gsub",
	"tinsert", "tremove", "sort", "wipe", "floor", "ceil", "date", "time", "strlenutf8",
	"SlashCmdList", "DEFAULT_CHAT_FRAME", "GameTooltip", "GameTooltip_SetDefaultAnchor",
	"FauxScrollFrame_GetOffset", "FauxScrollFrame_Update", "GetChannelName", "GetGameTime",
	"GetGuildInfo", "GetGuildRosterInfo", "GetNumGroupMembers", "GetNumGuildMembers",
	"GetNumSubgroupMembers", "GuildControlGetNumRanks", "GuildControlGetRankFlags",
	"GuildControlSetRank", "HideUIPanel", "ShowUIPanel", "IsControlKeyDown", "IsShiftKeyDown",
	"IsInGuild", "IsInRaid", "NORMAL_FONT_COLOR", "PanelTemplates_SetNumTabs",
	"PanelTemplates_SetTab", "PanelTemplates_Tab_OnClick", "PanelTemplates_UpdateTabs",
	"PlaySound", "SOUNDKIT", "ReloadUI", "UIDropDownMenu_AddButton", "UIDropDownMenu_Initialize",
	"UIDropDownMenu_SetSelectedID", "UIDropDownMenu_SetText", "UIDropDownMenu_SetWidth",
	"UIParent", "UISpecialFrames", "UnitExists", "UnitName", "WhoFrameEditBox",
	"C_GuildInfo", "C_FriendList", "C_PartyInfo", "C_ChatInfo", "C_CVar", "C_EventUtils",
	"ChatFrameUtil", "issecretvalue", "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WOW_PROJECT_CAMELOT",
	"GetCVar", "SetCVar", "GuildRoster", "SetGuildRosterShowOffline", "GetGuildRosterShowOffline",
	"SendWho", "InviteUnit", "InviteByName", "ChatFrame_SendTell", "SendChatMessage",
	"ChatFrame_AddMessageEventFilter", "Minimap", "CreateFrame", "GameFontNormal", "GetCursorPosition",
	"LOCALIZED_CLASS_NAMES_MALE", "CLASS_SORT_ORDER", "C_CreatureInfo",
	"GetServerTime", "UnitInRaid", "UnitInParty", "UnitGroupRolesAssigned", "BACKDROP_DIALOG_32_32", "Ambiguate", "GetTime", "EkCanOfficerChat",
	"EkCheck_RegisterAddon", "EkImport_Get_Attendance1", "EkImport_Get_ImportDate", "EkImport_UIPercent",
}
