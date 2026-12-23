local _, ns = ...

--[[
    The parts the windows are made of, in two skins with the same functions:

      Modern:  the JTS look, in this file. Dark rounded panels and the green accent, our own shapes.
      Classic: the game's own templates, in ClassicWidgets.lua.

    ns.UI hands out whichever skin is in use, so the windows are built the same way for both. Nothing
    here touches Blizzard's frames, so it can all be used in combat.
]]

local UI = {};
local skins = { Modern = UI };
local current = UI;

ns.UI = setmetatable({}, { __index = function(_, key)
    local value = current[key];
    if value == nil then value = UI[key] end
    return value;
end });

function UI.AddSkin(name, skin) skins[name] = skin end

function UI.Use(name)
    current = skins[name] or skins.Classic;
end

UI.name = "Modern";
UI.classic = false;

local TEX = "Interface\\AddOns\\JTS_PlayerNotes\\Textures\\";

UI.TEXT = { r = 0.914, g = 0.925, b = 0.937 };
UI.MUTED = { r = 0.604, g = 0.631, b = 0.663 };
UI.LABEL = UI.MUTED;   -- names of fields and columns
UI.HEAD = ns.GREEN;    -- titles and whatever is active
UI.TITLE = UI.TEXT;
UI.WARN = { r = 1, g = 0.5, b = 0.25 };
UI.ICON = "Interface\\AddOns\\JTS_PlayerNotes\\Icon";

local function rounded(texture, file, margin)
    texture:SetTexture(TEX .. file);
    if texture.SetTextureSliceMargins then
        texture:SetTextureSliceMargins(margin, margin, margin, margin);
        if texture.SetTextureSliceMode then texture:SetTextureSliceMode(0) end
    end
end

function UI.Sound(name)
    if SOUNDKIT and SOUNDKIT[name] then ns.Try(PlaySound, SOUNDKIT[name]) end
end

function UI.Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal");
    local path, _, flags = fs:GetFont();
    if path then fs:SetFont(path, size, flags) end
    color = color or UI.TEXT;
    fs:SetTextColor(color.r, color.g, color.b);
    fs:SetJustifyH(justify or "LEFT");
    fs:SetWordWrap(false);
    return fs;
end

function UI.Panel(frame, alpha)
    local bg = frame:CreateTexture(nil, "BACKGROUND");
    bg:SetAllPoints();
    rounded(bg, "Round8", 8);
    bg:SetVertexColor(0.067, 0.078, 0.094, alpha or 0.97);

    local border = frame:CreateTexture(nil, "BORDER");
    border:SetAllPoints();
    rounded(border, "Round8Border", 8);
    border:SetVertexColor(1, 1, 1, 0.14);
    frame.bg = bg;
end

-- A top-level window you can drag by any empty part.
function UI.Window(name, width, height)
    local frame = CreateFrame("Frame", name, UIParent);
    frame:SetSize(width, height);
    frame:SetFrameStrata("DIALOG");
    frame:SetToplevel(true);
    frame:SetClampedToScreen(true);
    frame:EnableMouse(true);
    frame:SetMovable(true);
    frame:RegisterForDrag("LeftButton");
    frame:SetScript("OnDragStart", frame.StartMoving);
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing);
    frame:Hide();
    UI.Panel(frame);

    local icon = frame:CreateTexture(nil, "ARTWORK");
    icon:SetTexture(UI.ICON);
    icon:SetSize(28, 28);
    icon:SetPoint("TOPLEFT", 16, -12);

    local title = UI.Text(frame, 17, ns.GREEN);
    title:SetPoint("LEFT", icon, "RIGHT", 10, 0);
    function frame:SetHeading(text) title:SetText(text) end

    local close = UI.Button(frame, "x", 24, function() frame:Hide() end);
    close:SetPoint("TOPRIGHT", -12, -14);
    frame.close = close;

    return frame;
end

-- primary: green, for the main action of a window.
function UI.Button(parent, label, width, onClick, primary)
    local button = CreateFrame("Button", nil, parent);
    button:SetSize(width, 24);

    local bg = button:CreateTexture(nil, "BACKGROUND");
    bg:SetAllPoints();
    rounded(bg, "Round4", 4);

    local text = UI.Text(button, 12, nil, "CENTER");
    text:SetPoint("CENTER", 0, 0);
    text:SetText(label);
    button.label = text;
    -- The font's black shadow smudges dark text.
    if primary then text:SetShadowOffset(0, 0) end

    local function paint(hover)
        if primary then
            bg:SetVertexColor(0.2, hover and 1 or 0.85, 0.52, 1);
            text:SetTextColor(0.04, 0.09, 0.06);
        else
            bg:SetVertexColor(1, 1, 1, hover and 0.2 or 0.1);
            text:SetTextColor(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b);
        end
    end
    paint(false);

    button:SetScript("OnEnter", function() paint(true) end);
    button:SetScript("OnLeave", function() paint(false) end);
    button:SetScript("OnClick", function(self)
        UI.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON");
        onClick(self);
    end);

    return button;
end

function UI.Check(parent, label, width, onClick)
    local check = CreateFrame("CheckButton", nil, parent);
    check:SetSize(width, 22);

    local box = check:CreateTexture(nil, "BACKGROUND");
    box:SetSize(18, 18);
    box:SetPoint("LEFT", 0, 0);
    rounded(box, "Round4", 4);
    box:SetVertexColor(1, 1, 1, 0.14);

    local mark = check:CreateTexture(nil, "ARTWORK");
    mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check");
    mark:SetSize(24, 24);
    mark:SetPoint("CENTER", box, "CENTER", 0, 0);
    check:SetCheckedTexture(mark);

    check.label = UI.Text(check, 13);
    check.label:SetPoint("LEFT", box, "RIGHT", 8, 0);
    check.label:SetPoint("RIGHT", check, "RIGHT", 0, 0);
    check.label:SetText(label or "");

    check:SetScript("OnClick", function(self)
        UI.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON");
        if onClick then onClick(self:GetChecked() and true or false) end
    end);

    return check;
end

local function fieldBackground(frame)
    local bg = frame:CreateTexture(nil, "BACKGROUND");
    bg:SetAllPoints();
    rounded(bg, "Round4", 4);
    bg:SetVertexColor(0, 0, 0, 0.45);
end

-- Puts a button next to the close button.
function UI.PlaceInTitle(button, frame)
    button:SetPoint("RIGHT", frame.close, "LEFT", -8, 0);
end

function UI.Input(parent, width, hint)
    local box = CreateFrame("EditBox", nil, parent);
    box:SetSize(width, 24);
    box:SetAutoFocus(false);
    box:SetFontObject("GameFontHighlight");
    box:SetTextInsets(8, 8, 0, 0);
    fieldBackground(box);

    if hint then
        box.hint = UI.Text(box, 12, UI.MUTED);
        box.hint:SetPoint("LEFT", 8, 0);
        box.hint:SetText(hint);
    end

    box:SetScript("OnTextChanged", function(self)
        if self.hint then self.hint:SetShown(self:GetText() == "") end
        if self.onChange then self.onChange(self:GetText()) end
    end);
    box:SetScript("OnEscapePressed", box.ClearFocus);
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus();
        if self.onEnter then self.onEnter() end
    end);

    return box;
end

-- A thin scroll bar. onScroll(value) runs when it is dragged.
function UI.ScrollBar(parent, onScroll, step)
    local bar = CreateFrame("Slider", nil, parent);
    bar:SetOrientation("VERTICAL");
    bar:SetWidth(8);
    bar:SetMinMaxValues(0, 0);
    bar:SetValue(0);

    local track = bar:CreateTexture(nil, "BACKGROUND");
    track:SetAllPoints();
    track:SetColorTexture(1, 1, 1, 0.05);

    local thumb = bar:CreateTexture(nil, "ARTWORK");
    thumb:SetColorTexture(ns.GREEN.r, ns.GREEN.g, ns.GREEN.b, 0.6);
    thumb:SetSize(8, 40);
    bar:SetThumbTexture(thumb);

    bar:SetScript("OnValueChanged", function(_, value) onScroll(value) end);
    return bar;
end

-- The background of a big text box, how wide its scroll bar is and how far the bar stays from the ends.
function UI.TextAreaBox(parent)
    local holder = CreateFrame("Frame", nil, parent);
    fieldBackground(holder);
    return holder, 20, 8;
end

-- A big box of text that scrolls. Shared by both skins.
function UI.TextArea(parent)
    local holder, barSpace, barInset = ns.UI.TextAreaBox(parent);

    local scroll = CreateFrame("ScrollFrame", nil, holder);
    scroll:SetPoint("TOPLEFT", 8, -8);
    scroll:SetPoint("BOTTOMRIGHT", -barSpace, 8);
    scroll:EnableMouseWheel(true);

    local box = CreateFrame("EditBox", nil, scroll);
    box:SetMultiLine(true);
    box:SetAutoFocus(false);
    box:SetMaxLetters(0);
    box:SetFontObject("GameFontHighlight");
    box:SetWidth(600);
    box:SetHeight(100);
    scroll:SetScrollChild(box);
    scroll:SetScript("OnSizeChanged", function(_, width) box:SetWidth(width) end);

    local bar = ns.UI.ScrollBar(holder, function(value) scroll:SetVerticalScroll(value) end, 40);
    bar:SetPoint("TOPRIGHT", -6, -barInset);
    bar:SetPoint("BOTTOMRIGHT", -6, barInset);

    scroll:SetScript("OnScrollRangeChanged", function(_, _, range)
        range = range or 0;
        bar:SetMinMaxValues(0, range);
        bar:SetShown(range > 1);
    end);
    scroll:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * 40) end);

    -- Keep the cursor in view while typing.
    box:SetScript("OnCursorChanged", function(_, _, y, _, height)
        y = -y;
        local top, view = scroll:GetVerticalScroll(), scroll:GetHeight();
        if y < top then
            bar:SetValue(y);
        elseif y + height > top + view then
            bar:SetValue(y + height - view);
        end
    end);
    box:SetScript("OnEscapePressed", box.ClearFocus);

    holder:EnableMouse(true);
    holder:SetScript("OnMouseDown", function() box:SetFocus() end);
    holder.box = box;
    return holder;
end

-- ---------------------------------------------------------------------------
-- The table
-- ---------------------------------------------------------------------------

-- A column title: a button with .label and .arrow. SetActive marks the sorted column.
function UI.Header(parent, title, width)
    local header = CreateFrame("Button", nil, parent);
    header:SetSize(width, 20);
    header.label = UI.Text(header, 12, UI.MUTED);
    header.label:SetPoint("LEFT", 6, 0);
    header.label:SetText(title);

    header.arrow = header:CreateTexture(nil, "ARTWORK");
    header.arrow:SetVertexColor(ns.GREEN.r, ns.GREEN.g, ns.GREEN.b);

    function header:SetActive(active)
        local color = active and UI.HEAD or UI.MUTED;
        self.label:SetTextColor(color.r, color.g, color.b);
    end

    return header;
end

-- The background of one row of the table.
function UI.RowLook(row, index)
    if index % 2 == 0 then
        local stripe = row:CreateTexture(nil, "BACKGROUND");
        stripe:SetAllPoints();
        stripe:SetColorTexture(1, 1, 1, 0.03);
    end
    local hover = row:CreateTexture(nil, "HIGHLIGHT");
    hover:SetAllPoints();
    hover:SetColorTexture(0.2, 1, 0.6, 0.1);
end

-- The line under the column titles.
function UI.HeaderLine(holder)
    local line = holder:CreateTexture(nil, "ARTWORK");
    line:SetPoint("TOPLEFT", 0, -21);
    line:SetPoint("TOPRIGHT", 0, -21);
    line:SetHeight(1);
    line:SetColorTexture(1, 1, 1, 0.12);
end

-- ---------------------------------------------------------------------------
-- Tabs and dropdowns
-- ---------------------------------------------------------------------------

-- Tabs next to the title. onClick(index). Returns select(index) and setLabel(index, text).
function UI.Tabs(frame, titles, onClick)
    local tabs = {};

    for i, title in ipairs(titles) do
        local tab = CreateFrame("Button", nil, frame);
        tab:SetSize(128, 26);
        tab:SetPoint("TOPLEFT", 240 + (i - 1) * 132, -14);
        tab.label = UI.Text(tab, 13, UI.MUTED, "CENTER");
        tab.label:SetPoint("CENTER", 0, 0);
        tab.label:SetText(title);
        tab.underline = tab:CreateTexture(nil, "OVERLAY");
        tab.underline:SetPoint("BOTTOMLEFT", 8, 0);
        tab.underline:SetPoint("BOTTOMRIGHT", -8, 0);
        tab.underline:SetHeight(2);
        tab.underline:SetColorTexture(ns.GREEN.r, ns.GREEN.g, ns.GREEN.b, 1);

        function tab:Paint(hover)
            local color = self.selected and UI.HEAD or hover and UI.TEXT or UI.MUTED;
            self.label:SetTextColor(color.r, color.g, color.b);
            self.underline:SetShown(self.selected and true or false);
        end
        tab:SetScript("OnEnter", function(self) self:Paint(true) end);
        tab:SetScript("OnLeave", function(self) self:Paint(false) end);
        tab:SetScript("OnClick", function()
            UI.Sound("IG_CHARACTER_INFO_TAB");
            onClick(i);
        end);
        tabs[i] = tab;
    end

    local function select(index)
        for i, tab in ipairs(tabs) do
            tab.selected = i == index;
            tab:Paint(false);
        end
    end
    return select, function(i, text) tabs[i].label:SetText(text) end;
end

-- items: { { title = "Heading" } or { value, text } }. get() and set(value) read and store the pick.
-- Returns the dropdown and a function that shows the current pick.
function UI.Dropdown(parent, width, items, get, set)
    local menu;
    local button = UI.Button(parent, "", width, function() menu:SetShown(not menu:IsShown()) end);
    button.label:ClearAllPoints();
    button.label:SetPoint("LEFT", 8, 0);
    button.label:SetPoint("RIGHT", -20, 0);
    button.label:SetJustifyH("LEFT");
    local arrow = button:CreateTexture(nil, "ARTWORK");
    arrow:SetTexture("Interface\\Buttons\\UI-SortArrow");
    arrow:SetTexCoord(0, 0.5625, 0, 1);
    arrow:SetSize(9, 8);
    arrow:SetPoint("RIGHT", -8, -1);

    menu = CreateFrame("Frame", nil, button);
    menu:SetFrameStrata("FULLSCREEN_DIALOG");
    menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2);
    menu:SetSize(width, #items * 20 + 12);
    menu:SetClampedToScreen(true);
    menu:EnableMouse(true);
    menu:Hide();
    UI.Panel(menu, 1);

    local function show()
        menu:Hide();
        for _, item in ipairs(items) do
            if item[1] == get() then button.label:SetText(item[2]) end
        end
    end

    for i, item in ipairs(items) do
        local row = CreateFrame("Button", nil, menu);
        row:SetSize(width - 12, 20);
        row:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 20);
        local label = UI.Text(row, item.title and 11 or 12, item.title and UI.HEAD or UI.TEXT);
        label:SetPoint("LEFT", item.title and 2 or 10, 0);
        label:SetText(item.title or item[2]);
        if not item.title then
            local hover = row:CreateTexture(nil, "HIGHLIGHT");
            hover:SetAllPoints();
            hover:SetColorTexture(0.2, 1, 0.6, 0.15);
            row:SetScript("OnClick", function()
                UI.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON");
                set(item[1]);
                show();
            end);
        end
    end

    button:SetScript("OnHide", function() menu:Hide() end);
    return button, show;
end

-- ---------------------------------------------------------------------------
-- Where things go
-- ---------------------------------------------------------------------------

UI.LAYOUT = {
    height = 520,
    toolbar = { 18, -54, -18 },          -- left, top, right
    table = { 18, -92, -18, 42 },        -- left, top, right, bottom
    footer = 12,
    rowsTop = -23, barTop = -23, barBottom = 0,
    page = { 18, -54, -18, 16 },
    pageTitle = { 0, -2 }, pageSubtitle = { 0, -24 },
    fieldInset = 0,                      -- how far the art of a text box sticks out on the left
    prompt = { question = -50, rows = -72, bottom = 52 },
};
