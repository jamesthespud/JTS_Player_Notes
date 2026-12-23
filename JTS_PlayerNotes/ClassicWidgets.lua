local _, ns = ...

--[[
    The Classic skin: the same functions as Widgets.lua, made from the game's own templates, so the
    windows look and behave like the rest of the game's UI. Anything missing here is shared.
]]

local UI = {};
ns.UI.AddSkin("Classic", UI);

UI.name = "Classic";
UI.classic = true;

UI.TEXT = { r = 1, g = 1, b = 1 };
UI.MUTED = { r = 0.85, g = 0.85, b = 0.85 };
UI.LABEL = { r = 1, g = 0.82, b = 0 };
UI.HEAD = UI.LABEL;
UI.TITLE = UI.LABEL;
UI.WARN = { r = 1, g = 0.13, b = 0.13 };

-- A small panel with a dialog border (the nearby warning).
function UI.Panel(frame)
    local border = CreateFrame("Frame", nil, frame, "DialogBorderDarkTemplate");
    border:SetAllPoints();
    border:SetFrameLevel(frame:GetFrameLevel()); -- behind the frame's own text
end

local function makeMovable(frame)
    frame:SetToplevel(true);
    frame:SetClampedToScreen(true);
    frame:EnableMouse(true);
    frame:SetMovable(true);
    frame:RegisterForDrag("LeftButton");
    frame:SetScript("OnDragStart", frame.StartMoving);
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing);
    frame:Hide();
end

-- dialog: a popup like the game's own questions, instead of a window with a portrait.
function UI.Window(name, width, height, dialog)
    local frame;

    if dialog then
        frame = CreateFrame("Frame", name, UIParent);
        frame:SetFrameStrata("DIALOG");
        UI.Panel(frame);

        local header = CreateFrame("Frame", nil, frame, "DialogHeaderTemplate");
        function frame:SetHeading(text) header:Setup(text) end

        frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButton");
        frame.close:SetPoint("TOPRIGHT", -3, -3);
    else
        frame = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate");
        frame:SetFrameStrata("HIGH");
        frame:SetPortraitToAsset(ns.UI.ICON);
        function frame:SetHeading(text) self:SetTitle(text) end
        frame.close = frame.CloseButton;
    end

    frame.close:SetScript("OnClick", function() frame:Hide() end);
    frame:SetSize(width, height);
    makeMovable(frame);
    return frame;
end

function UI.Button(parent, label, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate");
    button:SetSize(width, 22);
    button:SetText(label);
    button.label = button:GetFontString();
    button:SetScript("OnClick", function(self)
        ns.UI.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON");
        onClick(self);
    end);
    return button;
end

function UI.PlaceInTitle(button, frame)
    button:SetHeight(19);
    button:SetPoint("TOPRIGHT", -26, -1);
    -- Above the metal border, like the close button.
    button:SetFrameLevel(frame.close:GetFrameLevel());
end

function UI.Check(parent, label, width, onClick, radio)
    local size = radio and 16 or 24;
    local check = CreateFrame("CheckButton", nil, parent, radio and "UIRadioButtonTemplate" or "UICheckButtonTemplate");
    check:SetSize(size, size);
    check:SetHitRectInsets(0, size - width, 0, 0); -- the words can be clicked too

    check.label = ns.UI.Text(check, 12, UI.TEXT);
    check.label:SetPoint("LEFT", check, "RIGHT", radio and 8 or 4, 0);
    check.label:SetWidth(width - size - 8);
    check.label:SetText(label or "");

    check:SetScript("OnClick", function(self)
        ns.UI.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON");
        if onClick then onClick(self:GetChecked() and true or false) end
    end);
    return check;
end

function UI.Input(parent, width, hint, search)
    local box = CreateFrame("EditBox", nil, parent, search and "SearchBoxTemplate" or "InputBoxTemplate");
    box:SetSize(width, 20);
    box:SetAutoFocus(false);

    if search then
        box.Instructions:SetText(hint);
    elseif hint then
        box.hint = ns.UI.Text(box, 12, { r = 0.5, g = 0.5, b = 0.5 });
        box.hint:SetPoint("LEFT", 2, 0);
        box.hint:SetText(hint);
    end

    -- Added to what the template does, which shows its own hint and clear button.
    box:HookScript("OnTextChanged", function(self)
        if self.hint then self.hint:SetShown(self:GetText() == "") end
        if self.onChange then self.onChange(self:GetText()) end
    end);
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus();
        if self.onEnter then self.onEnter() end
    end);
    return box;
end

-- The arrows sit outside the bar's ends, 16 high each. step: how far they move it.
function UI.ScrollBar(parent, onScroll, step)
    local bar = CreateFrame("Slider", nil, parent, "UIPanelScrollBarTemplate");
    bar.scrollStep = step;
    bar:SetScript("OnValueChanged", function(_, value) onScroll(value) end);
    bar:SetMinMaxValues(0, 0);
    bar:SetValue(0);
    return bar;
end

function UI.TextAreaBox(parent)
    local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate");
    holder:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    });
    holder:SetBackdropColor(0, 0, 0, 0.6);
    holder:SetBackdropBorderColor(0.6, 0.6, 0.6);
    return holder, 28, 22;
end

-- ---------------------------------------------------------------------------
-- The table, like the Who list
-- ---------------------------------------------------------------------------

function UI.Header(parent, title, width)
    local header = CreateFrame("Button", nil, parent, "ColumnDisplayButtonNoScriptsTemplate");
    header:SetSize(width, 24);
    header:SetText(title);
    header.label = header:GetFontString();
    header.arrow = header:CreateTexture(nil, "ARTWORK");
    function header:SetActive() end -- the arrow says enough
    return header;
end

function UI.RowLook(row)
    local hover = row:CreateTexture(nil, "HIGHLIGHT");
    hover:SetAllPoints();
    hover:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight");
    hover:SetBlendMode("ADD");
end

function UI.HeaderLine() end

-- ---------------------------------------------------------------------------
-- Tabs and dropdowns
-- ---------------------------------------------------------------------------

-- Tabs along the bottom. onClick(index). Returns select(index) and setLabel(index, text).
function UI.Tabs(frame, titles, onClick)
    frame.Tabs = frame.Tabs or {};
    for i, title in ipairs(titles) do
        local tab = CreateFrame("Button", nil, frame, "PanelTabButtonTemplate");
        frame.Tabs[i] = tab;
        tab:SetID(i);
        tab:SetText(title);
        if i == 1 then tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 5, 2) end
        tab:SetScript("OnClick", function()
            ns.UI.Sound("IG_CHARACTER_INFO_TAB");
            onClick(i);
        end);
        PanelTemplates_TabResize(tab, 0);
    end
    PanelTemplates_SetNumTabs(frame, #titles);

    local function setLabel(i, text)
        frame.Tabs[i]:SetText(text);
        PanelTemplates_TabResize(frame.Tabs[i], 0);
    end
    return function(i) PanelTemplates_SetTab(frame, i) end, setLabel;
end

-- items: { { title = "Heading" } or { value, text } }. get() and set(value) read and store the pick.
-- Returns the dropdown and a function that shows the current pick.
function UI.Dropdown(parent, width, items, get, set)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate");
    dropdown:SetWidth(width);

    local function isPicked(value) return get() == value end

    dropdown:SetupMenu(function(_, root)
        for _, item in ipairs(items) do
            if item.title then
                root:CreateTitle(item.title);
            else
                root:CreateRadio(item[2], isPicked, set, item[1]);
            end
        end
    end);

    return dropdown, function() dropdown:GenerateMenu() end;
end

-- Reads and sets page.class. Returns a function that shows the current one.
function UI.ClassPicker(page)
    local items = { { "", "Not known" } };
    for _, token in ipairs(ns.CLASSES) do
        items[#items + 1] = { token, ("|c%s%s|r"):format(ns.ClassHex(token), ns.ClassName(token)) };
    end

    local dropdown, show = UI.Dropdown(page, 180, items,
        function() return page.class or "" end,
        function(token) page.class = token ~= "" and token or nil end);
    dropdown:SetPoint("TOPLEFT", 0, -186);
    return show;
end

-- ---------------------------------------------------------------------------
-- Where things go: inside the game's window, whose inset is 60 from the top and 26 from the bottom
-- ---------------------------------------------------------------------------

UI.LAYOUT = {
    height = 482,
    toolbar = { 66, -30, -12 },
    table = { 10, -65, -12, 30 },
    footer = 6,
    rowsTop = -26, barTop = -42, barBottom = 17,
    page = { 18, -14, -14, 4 },
    pageTitle = { 50, -14 }, pageSubtitle = { 50, -31 },
    fieldInset = 6,
    prompt = { question = -32, rows = -54, bottom = 50 },
};
