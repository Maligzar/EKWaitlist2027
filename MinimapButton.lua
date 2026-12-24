--[[
--
--  EkWaitList minimap button and addon compartment entry (2026).
--
--  Left-click: toggle the EkWaitList window.  Right-click: options.
--  Drag: move the button around the minimap.
--  /ekwl minimap   -- show/hide the button
--  /ekwl autoopen  -- turn opening the window at login on/off
--
--  The "EK" on the button is drawn with the game's own font (GameFontNormal).
--
--]]

-- Saved variables (defaults; the saved values replace these at load).
EkWaitList_MinimapAngle = 225;  -- Degrees around the minimap (0 == right, 90 == top).
EkWaitList_MinimapHide = 0;     -- 1 == hide the minimap button.
EkWaitList_OpenOnLogin = 1;     -- 1 == open the window when you log in.

EkWaitList_TEXT_Minimap_Tooltip1 = "Left-click: open/close the wait list";
EkWaitList_TEXT_Minimap_Tooltip2 = "Right-click: options";
EkWaitList_TEXT_Minimap_Tooltip3 = "Drag: move this button";
EkWaitList_TEXT_Minimap_Hidden = "Minimap button hidden. Type /ekwl minimap to show it again.";
EkWaitList_TEXT_Minimap_Shown = "Minimap button shown.";
EkWaitList_TEXT_AutoOpen_On = "The window will open when you log in.";
EkWaitList_TEXT_AutoOpen_Off = "The window will no longer open when you log in.";

local button;

local function UpdatePosition()
	if (not button) then
		return;
	end
	local angle = math.rad(EkWaitList_MinimapAngle or 225);
	local radius = (Minimap:GetWidth() / 2) + 10;
	button:ClearAllPoints();
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius);
end

local function OnDragUpdate(self)
	local mx, my = Minimap:GetCenter();
	local scale = Minimap:GetEffectiveScale();
	local cx, cy = GetCursorPosition();
	cx, cy = cx / scale, cy / scale;
	EkWaitList_MinimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360;
	UpdatePosition();
end

function EkWaitList_MinimapButton_Create()
	if (button or not Minimap) then
		return;
	end

	button = CreateFrame("Button", "EkWaitList_MinimapButton", Minimap);
	button:SetSize(31, 31);
	button:SetFrameStrata("MEDIUM");
	button:SetFrameLevel(Minimap:GetFrameLevel() + 8);
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp");
	button:RegisterForDrag("LeftButton");
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight");

	local bg = button:CreateTexture(nil, "BACKGROUND");
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background");
	bg:SetSize(20, 20);
	bg:SetPoint("CENTER", 0, 1);
	bg:SetVertexColor(0, 0, 0, 0.8);

	local text = button:CreateFontString(nil, "ARTWORK", "GameFontNormal");
	local font = GameFontNormal:GetFont();
	text:SetFont(font, 11, "OUTLINE");
	text:SetPoint("CENTER", 0, 1);
	text:SetText("EK");
	button.Text = text;

	local border = button:CreateTexture(nil, "OVERLAY");
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder");
	border:SetSize(53, 53);
	border:SetPoint("TOPLEFT");

	button:SetScript("OnClick", function(self, mouseButton)
		if (mouseButton == "RightButton") then
			EkWaitList_UIToggleOptions();
		else
			EkWaitList_UIToggle();
		end
	end);
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", OnDragUpdate);
	end);
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil);
	end);
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT");
		GameTooltip:SetText("EkWaitList " .. (EkWaitList_Version or ""));
		GameTooltip:AddLine(EkWaitList_TEXT_Minimap_Tooltip1, 1, 1, 1);
		GameTooltip:AddLine(EkWaitList_TEXT_Minimap_Tooltip2, 1, 1, 1);
		GameTooltip:AddLine(EkWaitList_TEXT_Minimap_Tooltip3, 1, 1, 1);
		GameTooltip:Show();
	end);
	button:SetScript("OnLeave", function(self)
		GameTooltip:Hide();
	end);

	UpdatePosition();
	button:SetShown(EkWaitList_MinimapHide ~= 1);
end

function EkWaitList_MinimapButton_Toggle()
	if (EkWaitList_MinimapHide == 1) then
		EkWaitList_MinimapHide = 0;
		EkWaitList_Print(EkWaitList_TEXT_Minimap_Shown);
	else
		EkWaitList_MinimapHide = 1;
		EkWaitList_Print(EkWaitList_TEXT_Minimap_Hidden);
	end
	if (button) then
		button:SetShown(EkWaitList_MinimapHide ~= 1);
	end
end

function EkWaitList_AutoOpen_Toggle()
	if (EkWaitList_OpenOnLogin == 1) then
		EkWaitList_OpenOnLogin = 0;
		EkWaitList_Print(EkWaitList_TEXT_AutoOpen_Off);
	else
		EkWaitList_OpenOnLogin = 1;
		EkWaitList_Print(EkWaitList_TEXT_AutoOpen_On);
	end
end

-- Addon compartment (the add-ons button by the minimap). Named in the TOC.
function EkWaitList_OnAddonCompartmentClick(addonName, mouseButton)
	if (mouseButton == "RightButton") then
		EkWaitList_UIToggleOptions();
	else
		EkWaitList_UIToggle();
	end
end
