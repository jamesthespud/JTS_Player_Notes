local _, ns = ...

--[[
    Minimap button: left-click opens the list, right-click adds your target, drag moves it.
    Uses LibDBIcon when another addon provides it, so button bags can hold it; otherwise draws its own.
]]

local NAME = "JTS_PlayerNotes";

local dbIcon, button;

local function onClick(mouseButton)
    if mouseButton == "RightButton" then JTS_PlayerNotes_AddTarget() else JTS_PlayerNotes_Toggle() end
end

local function fillTooltip(tooltip)
    tooltip:AddLine("|cff33ff99JTS Player Notes|r");
    tooltip:AddLine(("%d Kill on Sight, %d notes, %d suggested"):format(ns:Count(), ns:Count("notes"), ns:Count("suggested")), 0.8, 0.8, 0.8);
    tooltip:AddLine("|cffffffffLeft-click|r  Open / close the window", 0.8, 0.8, 0.8);
    tooltip:AddLine("|cffffffffRight-click|r  Add your target to Kill on Sight", 0.8, 0.8, 0.8);
    tooltip:AddLine("|cffffffffDrag|r  Move this button", 0.8, 0.8, 0.8);
end

local function place()
    local angle = math.rad(tonumber(ns.settings.minimap.minimapPos) or 215);
    local x, y = math.cos(angle), math.sin(angle);
    local radius = Minimap:GetWidth() / 2 + 5;

    if type(GetMinimapShape) == "function" and GetMinimapShape() == "SQUARE" then
        local scale = 1 / math.max(math.abs(x), math.abs(y));
        x, y = x * scale, y * scale;
        radius = Minimap:GetWidth() / 2 + 2;
    end

    button:ClearAllPoints();
    button:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius);
end

local function createButton()
    button = CreateFrame("Button", "JTS_PlayerNotesMinimapButton", Minimap);
    button:SetSize(31, 31);
    button:SetFrameStrata("MEDIUM");
    button:SetFrameLevel(8);
    button:RegisterForClicks("AnyUp");
    button:RegisterForDrag("LeftButton");
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight");

    local background = button:CreateTexture(nil, "BACKGROUND");
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background");
    background:SetSize(20, 20);
    background:SetPoint("CENTER", 0, 1);

    local icon = button:CreateTexture(nil, "ARTWORK");
    icon:SetTexture(ns.UI.ICON);
    icon:SetSize(18, 18);
    icon:SetPoint("CENTER", 0, 1);

    local border = button:CreateTexture(nil, "OVERLAY");
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder");
    border:SetSize(53, 53);
    border:SetPoint("TOPLEFT");

    button:SetScript("OnClick", function(_, mouseButton) onClick(mouseButton) end);
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT");
        fillTooltip(GameTooltip);
        GameTooltip:Show();
    end);
    button:SetScript("OnLeave", function() GameTooltip:Hide() end);
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide();
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter();
            local scale = Minimap:GetEffectiveScale();
            local cx, cy = GetCursorPosition();
            ns.settings.minimap.minimapPos = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360;
            place();
        end);
    end);
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end);
end

function ns:UpdateMinimapButton()
    local hide = ns.settings.minimap.hide;

    if dbIcon then
        if hide then dbIcon:Hide(NAME) else dbIcon:Show(NAME) end
    elseif hide then
        if button then button:Hide() end
    else
        if not button then createButton() end
        place();
        button:Show();
    end
end

local ready = false;
ns.On("PLAYER_ENTERING_WORLD", function()
    if ready then return end
    ready = true;

    local ldb = LibStub and LibStub("LibDataBroker-1.1", true);
    local icons = LibStub and LibStub("LibDBIcon-1.0", true);
    if ldb and icons then
        local launcher = ldb:NewDataObject(NAME, {
            type = "launcher", label = "JTS Player Notes", icon = ns.UI.ICON,
            OnClick = function(_, mouseButton) onClick(mouseButton) end,
            OnTooltipShow = fillTooltip,
        });
        if launcher and pcall(icons.Register, icons, NAME, launcher, ns.settings.minimap) then dbIcon = icons end
    end

    ns:UpdateMinimapButton();
end);
