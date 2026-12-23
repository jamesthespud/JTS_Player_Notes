local _, ns = ...

--[[
    The window: three tabs (Kill on Sight, Player Notes, Suggested), each a sortable, searchable table,
    with pages over them for adding or editing a player, import, export and settings.
]]

local UI = ns.UI; -- the skin in use

local WIDTH = 850;
local ROWS, ROW_HEIGHT = 15, 24;

local function day(when) return when and date("%b %d, %Y", when) end

local COLUMN = {
    name = { title = "First Name", get = function(e) return e.name end },
    surname = { title = "Last Name", get = function(e) return e.surname end },
    level = { title = "Level", get = function(e) return ns.LevelText(e.level) end, bigFirst = true },
    class = { title = "Class", get = function(e) return ns.ClassName(e.class) end },
    race = { title = "Race", get = function(e) return ns.RaceName(e.race) end },
    guild = { title = "Guild", get = function(e) return e.guild end },
    kills = { title = "Killed You", get = function(e) return (e.kills or 0) > 0 and e.kills or nil end, bigFirst = true },
    lastKilled = { title = "Last Killed", get = function(e) return day(e.lastKilled) end, bigFirst = true },
    reason = { title = "Reason", get = function(e) return ns.ReasonText(e.reason) end },
    note = { title = "Note", get = function(e) return e.note end },
    times = { title = "Grouped", get = function(e) return e.times end, bigFirst = true },
    lastGrouped = { title = "Last Grouped", get = function(e) return day(e.lastGrouped) end, bigFirst = true },
};

-- The tabs, in order. columns: { key, width }, adding up to 800.
local TABS = {
    {
        list = "players", title = "Kill on Sight",
        columns = { { "name", 104 }, { "surname", 120 }, { "level", 58 }, { "class", 88 }, { "race", 92 }, { "guild", 156 }, { "kills", 82 }, { "lastKilled", 100 } },
        hint = "Click a column to sort. Click a player to edit or remove.",
        empty = "Nobody here yet.\n\nWhen a player kills you, you'll be asked if you want to add them.\nYou can also press Add Player, or target someone and press Add Target.",
        add = "Add Player", edit = "Edit Player", noteHint = "Why are they on the list?",
        help = "Only the first and last name are needed. Anything you leave empty fills in by itself when you see them.",
    },
    {
        list = "notes", title = "Player Notes",
        columns = { { "name", 100 }, { "surname", 112 }, { "level", 56 }, { "class", 80 }, { "guild", 126 }, { "reason", 146 }, { "note", 180 } },
        hint = "Click a column to sort. Click a player to edit or remove.",
        empty = "No notes yet.\n\nPick someone you grouped with from Suggested, press Add Player,\nor target someone and press Add Target.",
        add = "Add Note", edit = "Edit Note", noteHint = "What happened?",
        help = "Pick a reason or write your own. You'll be told when someone with a note joins your group.",
    },
    {
        list = "suggested", title = "Suggested",
        columns = { { "name", 104 }, { "surname", 120 }, { "level", 58 }, { "class", 88 }, { "race", 92 }, { "guild", 152 }, { "times", 80 }, { "lastGrouped", 106 } },
        hint = "People you've grouped with. Click someone to write a note about them.",
        empty = "Nobody to suggest yet.\n\nPeople you group with show up here, so you can write a note about them.",
        edit = "Add Note", noteHint = "What happened?",
        help = "Pick a reason or write your own, then save to move them to Player Notes.",
    },
};

local frame;
local tab = 1;             -- which of TABS is showing
local current;             -- its table: { headers, rows, bar, empty }
local list, offset = {}, 0;
local pages = {};
local views = {};         -- the window and its pages, one per skin
local openPage;           -- the name of the page over the table, if any

-- ---------------------------------------------------------------------------
-- The table
-- ---------------------------------------------------------------------------

local function drawRows()
    for i, row in ipairs(current.rows) do
        local entry = list[offset + i];
        row.entry = entry;
        row:SetShown(entry ~= nil);
        if entry then
            for c, column in ipairs(current.columns) do
                local value = column.get(entry);
                local cell = row.cells[c];
                cell:SetText(value and tostring(value) or "-");
                if not value then
                    cell:SetTextColor(0.4, 0.42, 0.45);
                elseif column.key == "name" or column.key == "surname" or column.key == "class" then
                    cell:SetTextColor(ns.ClassColor(entry.class));
                elseif column.key == "reason" and ns.ReasonKind(entry.reason) == "bad" then
                    cell:SetTextColor(1, 0.5, 0.25);
                elseif column.key == "reason" and ns.ReasonKind(entry.reason) == "good" then
                    cell:SetTextColor(0.2, 1, 0.6);
                else
                    cell:SetTextColor(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b);
                end
            end
        end
    end
end

local function drawHeaders()
    local sort = ns.settings.sort[TABS[tab].list];
    for _, header in ipairs(current.headers) do
        local active = header.key == sort.by;
        header:SetActive(active);
        header.arrow:SetShown(active);
        -- The game's arrow points down; flipped, it points up.
        if sort.descending then header.arrow:SetTexCoord(0, 0.5625, 0, 1) else header.arrow:SetTexCoord(0, 0.5625, 1, 0) end
    end
end

function ns:RefreshWindow()
    if not frame or not frame:IsShown() then return end

    local shown = TABS[tab];
    local sort = ns.settings.sort[shown.list];
    list = ns:GetSorted(frame.search:GetText(), sort.by, sort.descending, shown.list);
    local most = math.max(0, #list - ROWS);
    offset = math.min(offset, most);

    current.bar:SetMinMaxValues(0, most);
    current.bar:SetValue(offset);
    current.bar:SetShown(most > 0);

    local total = ns:Count(shown.list);
    frame.count:SetText(#list == total and ("%d player%s"):format(total, total == 1 and "" or "s") or ("%d of %d players"):format(#list, total));
    frame.hint:SetText(shown.hint);
    current.empty:SetShown(#list == 0);
    current.empty:SetText(total == 0 and shown.empty or "Nobody matches your search.");

    local suggested = ns:Count("suggested");
    frame.setTabLabel(3, suggested > 0 and ("Suggested (%d)"):format(suggested) or "Suggested");

    drawHeaders();
    drawRows();
end

local function rowTooltip(row)
    local e = row.entry;
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR_RIGHT");
    GameTooltip:AddLine(ns.DisplayName(e), ns.ClassColor(e.class));
    GameTooltip:AddLine(ns.Describe(e), 0.8, 0.8, 0.8);
    if e.lastKilled then
        GameTooltip:AddLine("Last killed you " .. date("%b %d, %Y at %H:%M", e.lastKilled) .. (e.zone and (" in " .. e.zone) or ""), 0.8, 0.8, 0.8);
    end
    if e.lastGrouped then
        local times = e.times or 1;
        GameTooltip:AddLine(("Grouped %d time%s, last on %s%s"):format(times, times == 1 and "" or "s",
            date("%b %d, %Y", e.lastGrouped), e.zone and (" in " .. e.zone) or ""), 0.8, 0.8, 0.8);
    end
    if e.reason then GameTooltip:AddLine(ns.ReasonText(e.reason), 1, 1, 1, true) end
    if e.note then GameTooltip:AddLine(e.note, 1, 0.82, 0, true) end
    GameTooltip:AddLine(TABS[tab].list == "suggested" and "Click to write a note" or "Click to edit or remove", 0.2, 1, 0.6);
    GameTooltip:Show();
end

local function buildTable(definition)
    local holder = CreateFrame("Frame", nil, frame);
    local layout = UI.LAYOUT;
    holder:SetPoint("TOPLEFT", layout.table[1], layout.table[2]);
    holder:SetPoint("BOTTOMRIGHT", layout.table[3], layout.table[4]);
    local built = { holder = holder, headers = {}, rows = {}, columns = {} };

    local x = 0;
    for i, place in ipairs(definition.columns) do
        local column = CopyTable(COLUMN[place[1]]);
        column.key, column.width = place[1], place[2];
        built.columns[i] = column;

        local header = UI.Header(holder, column.title, column.width);
        header.key = column.key;
        header:SetPoint("TOPLEFT", x, 0);
        header.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow");
        header.arrow:SetSize(9, 8);
        header.arrow:SetPoint("LEFT", header.label, "RIGHT", 4, -1);

        header:SetScript("OnClick", function()
            local sort = ns.settings.sort[definition.list];
            if sort.by == column.key then
                sort.descending = not sort.descending;
            else
                sort.by = column.key;
                -- Numbers and dates are most useful biggest first.
                sort.descending = column.bigFirst or false;
            end
            offset = 0;
            UI.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON");
            ns:RefreshWindow();
        end);

        built.headers[i] = header;
        x = x + column.width;
    end

    UI.HeaderLine(holder);

    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, holder);
        row:SetSize(x, ROW_HEIGHT);
        row:SetPoint("TOPLEFT", 0, layout.rowsTop - (i - 1) * ROW_HEIGHT);

        UI.RowLook(row, i);

        row.cells = {};
        local cx = 0;
        for c, column in ipairs(built.columns) do
            local cell = UI.Text(row, 12);
            cell:SetPoint("LEFT", cx + 6, 0);
            cell:SetWidth(column.width - 10);
            row.cells[c] = cell;
            cx = cx + column.width;
        end

        row:SetScript("OnClick", function(self) if self.entry then ns:OpenPage("player", self.entry) end end);
        row:SetScript("OnEnter", rowTooltip);
        row:SetScript("OnLeave", function() GameTooltip:Hide() end);
        built.rows[i] = row;
    end

    built.bar = UI.ScrollBar(holder, function(value)
        if current ~= built then return end -- also fires while the window is being made
        offset = math.floor(value + 0.5);
        drawRows();
    end, 3);
    built.bar:SetPoint("TOPRIGHT", 0, layout.barTop);
    built.bar:SetPoint("BOTTOMRIGHT", 0, layout.barBottom);

    holder:EnableMouseWheel(true);
    holder:SetScript("OnMouseWheel", function(_, delta) built.bar:SetValue(offset - delta * 3) end);

    built.empty = UI.Text(holder, 13, UI.MUTED, "CENTER");
    built.empty:SetPoint("CENTER", 0, 10);
    return built;
end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

-- Shows one page, or the table when name is nil.
local function showPage(name)
    openPage = name;
    for key, page in pairs(pages) do page:SetShown(key == name) end
    for i, built in ipairs(frame.tables) do built.holder:SetShown(name == nil and i == tab) end
    frame.toolbar:SetShown(name == nil);
    frame.footer:SetShown(name == nil);
    for _, button in ipairs(frame.listButtons) do button:SetShown(TABS[tab].list ~= "suggested") end
    frame.clear:SetShown(TABS[tab].list == "suggested");
    frame.clear.sure = nil;
    frame.clear.label:SetText("Clear All");
    if name == nil then ns:RefreshWindow() end
end

local function newPage(name, title, subtitle)
    local page = CreateFrame("Frame", nil, frame);
    local layout = UI.LAYOUT;
    page:SetPoint("TOPLEFT", layout.page[1], layout.page[2]);
    page:SetPoint("BOTTOMRIGHT", layout.page[3], layout.page[4]);
    page:Hide();

    page.title = UI.Text(page, 15, UI.TITLE);
    page.title:SetPoint("TOPLEFT", layout.pageTitle[1], layout.pageTitle[2]);
    page.title:SetText(title);
    page.subtitle = UI.Text(page, 12, UI.MUTED);
    page.subtitle:SetPoint("TOPLEFT", layout.pageSubtitle[1], layout.pageSubtitle[2]);
    page.subtitle:SetPoint("RIGHT", page, "RIGHT", 0, 0);
    page.subtitle:SetText(subtitle);

    page.back = UI.Button(page, "Back", 90, function() showPage(nil) end);
    page.back:SetPoint("BOTTOMLEFT", 0, 0);
    page.status = UI.Text(page, 12, UI.WARN, "RIGHT");

    page.boxes = {}; -- text boxes whose text moves along when the skin changes
    pages[name] = page;
    return page;
end

-- Add / edit -----------------------------------------------------------------

local function buildPlayerPage()
    local page = newPage("player", "", "");

    local function field(label, x, y, width, hint)
        local text = UI.Text(page, 12, UI.LABEL);
        text:SetPoint("TOPLEFT", x, y);
        text:SetText(label);
        local inset = UI.LAYOUT.fieldInset;
        local box = UI.Input(page, width - inset, hint);
        box:SetPoint("TOPLEFT", x + inset, y - 18);
        page.boxes[#page.boxes + 1] = box;
        return box, text;
    end

    page.name = field("First Name", 0, -58, 180);
    page.surname = field("Last Name", 200, -58, 180);
    page.level = field("Level", 400, -58, 80);
    page.race = field("Race", 500, -58, 170);
    page.guild = field("Guild", 0, -114, 380);

    -- Reason: a pick from the dropdown, or "own" with the text in its own box.
    local reasonLabel = UI.Text(page, 12, UI.LABEL);
    reasonLabel:SetPoint("TOPLEFT", 400, -114);
    reasonLabel:SetText("Reason");
    page.ownReason, page.ownLabel = field("Your Own Reason", 610, -114, 204);
    local dropdown, showReason = UI.Dropdown(page, 196, ns.ReasonItems(),
        function() return page.reason or "" end,
        function(value)
            page.reason = value ~= "" and value or nil;
            page.showReason();
            if value == "own" then page.ownReason:SetFocus() end
        end);
    dropdown:SetPoint("TOPLEFT", 400, UI.classic and -130 or -132);
    page.showReason = function()
        local wanted = page.list ~= "players";
        reasonLabel:SetShown(wanted);
        dropdown:SetShown(wanted);
        page.ownReason:SetShown(wanted and page.reason == "own");
        page.ownLabel:SetShown(wanted and page.reason == "own");
        showReason();
    end

    local classLabel = UI.Text(page, 12, UI.LABEL);
    classLabel:SetPoint("TOPLEFT", 0, -170);
    classLabel:SetText("Class");

    page.classButtons = {};
    if UI.ClassPicker then
        page.showClass = UI.ClassPicker(page);
    end
    local function paintClasses()
        if page.showClass then return page.showClass() end
        for _, button in ipairs(page.classButtons) do
            button:SetAlpha((page.class == nil or page.class == button.token) and 1 or 0.4);
            button.mark:SetShown(page.class == button.token);
        end
    end
    for i, token in ipairs(UI.ClassPicker and {} or ns.CLASSES) do
        local button = UI.Button(page, ns.ClassName(token), 86, function(self)
            -- A second click clears it.
            page.class = page.class ~= self.token and self.token or nil;
            paintClasses();
        end);
        button.token = token;
        button:SetPoint("TOPLEFT", (i - 1) * 91, -188);
        button.mark = button:CreateTexture(nil, "OVERLAY");
        button.mark:SetPoint("BOTTOMLEFT", 6, 1);
        button.mark:SetPoint("BOTTOMRIGHT", -6, 1);
        button.mark:SetHeight(2);
        button.mark:SetColorTexture(ns.GREEN.r, ns.GREEN.g, ns.GREEN.b, 1);
        button:HookScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end);
        button:HookScript("OnLeave", function(self) self.label:SetTextColor(ns.ClassColor(token)) end);
        button.label:SetTextColor(ns.ClassColor(token));
        page.classButtons[i] = button;
    end

    page.note = field("Note", 0, -226, 814, " ");

    local function save()
        -- Both names typed or pasted into the first box works too.
        local name, second = ns.SplitName(page.name:GetText());
        local surname = ns.Trim(page.surname:GetText());
        if surname == "" then surname = second end
        if not ns.ValidName(name) or (surname and not ns.ValidName(surname)) then
            return page.status:SetText("Names can only have letters in them.");
        end
        -- Someone the game showed without a last name can stay that way.
        if not surname and not (page.entry and not page.entry.surname) then
            return page.status:SetText("Type the last name too. Lots of players share a first name.");
        end

        local levelText = ns.Trim(page.level:GetText());
        local level = levelText == "??" and -1 or tonumber(levelText);
        if levelText ~= "" and not (level and (level == -1 or (level >= 1 and level <= 100))) then
            return page.status:SetText("The level has to be a number, or ?? for a skull.");
        end

        local info = {
            name = ns.FixCase(name), surname = ns.FixCase(surname),
            level = level and math.floor(level), class = page.class, race = ns.ResolveRace(page.race:GetText()),
            guild = ns.Clean(page.guild:GetText(), 60), note = ns.Clean(page.note:GetText(), 200),
        };
        if page.list ~= "players" then
            info.reason = page.reason;
            if page.reason == "own" then info.reason = ns.ResolveReason(page.ownReason:GetText()) end
            if not info.reason and not info.note then
                return page.status:SetText("Pick a reason or write a note first.");
            end
        end

        if page.list == "suggested" then
            -- Moves them to Player Notes. Under a corrected name, the suggestion itself still goes.
            ns:Add(info, "notes");
            ns:Remove(page.entry);
        elseif page.entry then
            local ok, why = ns:Edit(page.entry, info, page.list);
            if not ok then return page.status:SetText(why) end
        else
            local entry, isNew = ns:Add(info, page.list);
            if not isNew then ns.Say(ns.DisplayName(entry) .. " was already on your list. Details updated.") end
        end
        showPage(nil);
    end

    page.save = UI.Button(page, "Save", 110, save, true);
    page.save:SetPoint("BOTTOMRIGHT", 0, 0);
    page.status:SetPoint("RIGHT", page.save, "LEFT", -12, 0);

    page.remove = UI.Button(page, "Remove", 130, function(self)
        if not self.sure and page.list ~= "suggested" then
            self.sure = true;
            self.label:SetText("Sure? Click again");
            return;
        end
        ns:Remove(page.entry);
        showPage(nil);
    end);
    page.remove:SetPoint("LEFT", page.back, "RIGHT", 8, 0);

    -- Tab goes to the next box, Enter saves.
    local order = { page.name, page.surname, page.level, page.race, page.guild, page.ownReason, page.note };
    for i, box in ipairs(order) do
        box.onEnter = save;
        box:SetScript("OnTabPressed", function()
            local step = IsShiftKeyDown() and -1 or 1;
            local at = i;
            repeat at = (at - 1 + step) % #order + 1 until order[at]:IsShown();
            order[at]:SetFocus();
        end);
    end

    page.paint = function()
        paintClasses();
        page.showReason();
    end;
    -- entry: who to edit, or nil to add someone. preset: details to start a new one with.
    page.open = function(entry, preset)
        local definition = TABS[tab];
        local from = entry or preset;
        page.entry, page.list = entry, definition.list;
        page.class = from and from.class;
        page.reason = from and from.reason;
        local own = ns.IsOwnReason(page.reason);
        page.ownReason:SetText(own and page.reason or "");
        if own then page.reason = "own" end
        page.title:SetText(entry and definition.edit or definition.add);
        page.subtitle:SetText(definition.help);
        page.note.hint:SetText(definition.noteHint);
        page.name:SetText(from and from.name or "");
        page.surname:SetText(from and from.surname or "");
        page.level:SetText(from and ns.LevelText(from.level) or "");
        page.race:SetText(from and ns.RaceName(from.race) or "");
        page.guild:SetText(from and from.guild or "");
        page.note:SetText(from and from.note or "");
        page.status:SetText("");
        page.remove:SetShown(entry ~= nil);
        page.remove.sure = nil;
        page.remove.label:SetText(page.list == "suggested" and "Dismiss" or "Remove");
        paintClasses();
        page.showReason();
        if not from then page.name:SetFocus() end
    end
end

-- Export ---------------------------------------------------------------------

local function buildExportPage()
    local page = newPage("export", "Export", "Press Ctrl+C to copy, then paste it into a text file and save it. As a .csv file it also opens in a spreadsheet.");

    local area = UI.TextArea(page);
    area:SetPoint("TOPLEFT", 0, -48);
    area:SetPoint("BOTTOMRIGHT", 0, 36);
    page.box = area.box;

    -- It is for copying, so typing in it changes nothing.
    page.box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            self:SetText(page.text or "");
            self:HighlightText();
        end
    end);

    local all = UI.Button(page, "Select All", 110, function()
        page.box:SetFocus();
        page.box:HighlightText();
    end, true);
    all:SetPoint("BOTTOMRIGHT", 0, 0);

    page.open = function()
        page.title:SetText("Export " .. TABS[tab].title);
        page.text = ns:Export(TABS[tab].list);
        page.box:SetText(page.text);
        page.box:SetFocus();
        page.box:HighlightText();
    end
end

-- Import ---------------------------------------------------------------------

local function buildImportPage()
    local page = newPage("import", "Import", "Paste a list from a text file with Ctrl+V: an export from here, or one full name per line. Nobody already on your list is lost.");

    local area = UI.TextArea(page);
    area:SetPoint("TOPLEFT", 0, -48);
    area:SetPoint("BOTTOMRIGHT", 0, 36);
    page.box = area.box;
    page.boxes[1] = area.box;

    local go = UI.Button(page, "Import", 110, function()
        local summary, ok = ns:Import(page.box:GetText(), TABS[tab].list);
        if ok then
            ns.Say(summary);
            showPage(nil);
        else
            page.status:SetText(summary);
        end
    end, true);
    go:SetPoint("BOTTOMRIGHT", 0, 0);
    page.status:SetPoint("RIGHT", go, "LEFT", -12, 0);

    page.open = function()
        page.title:SetText("Import into " .. TABS[tab].title);
        page.box:SetText("");
        page.status:SetText("");
        page.box:SetFocus();
    end
end

-- Settings -------------------------------------------------------------------

local function buildSettingsPage()
    local page = newPage("settings", "Settings", "Changes are saved right away.");
    local checks = {};

    local function heading(text, y, x)
        local label = UI.Text(page, 13, UI.HEAD);
        label:SetPoint("TOPLEFT", x or 0, y);
        label:SetText(text);
    end

    local function option(label, y, get, set, radio, x)
        local check = UI.Check(page, label, 380, function(value)
            set(value);
            for _, other in ipairs(checks) do other:SetChecked(other.get()) end
        end, radio);
        check:SetPoint("TOPLEFT", (x or 0) + (radio and UI.classic and 8 or 4), y);
        check.get = get;
        checks[#checks + 1] = check;
    end

    heading("When a player kills you", -58);
    for i, choice in ipairs({
        { "ask", "Ask if I want to add them" },
        { "add", "Add them without asking" },
        { "off", "Do nothing" },
    }) do
        option(choice[2], -58 - i * 26,
            function() return ns.settings.onDeath == choice[1] end,
            function() ns.settings.onDeath = choice[1] end, true);
    end
    option("Also in battlegrounds and arenas", -162,
        function() return ns.settings.battlegrounds end,
        function(value) ns.settings.battlegrounds = value end);

    heading("When someone on Kill on Sight is nearby", -202);
    option("Show a warning", -228,
        function() return ns.settings.alert end,
        function(value) ns.settings.alert = value end);
    option("Play a sound with it", -254,
        function() return ns.settings.alertSound end,
        function(value) ns.settings.alertSound = value end);

    local RIGHT = 420;
    heading("When I group with people", -58, RIGHT);
    option("Suggest them for a note", -84,
        function() return ns.settings.suggest end,
        function(value) ns.settings.suggest = value end, false, RIGHT);
    option("Suggest guild members too", -110,
        function() return ns.settings.suggestGuild end,
        function(value) ns.settings.suggestGuild = value end, false, RIGHT);
    option("Tell me when someone I have a note on joins", -136,
        function() return ns.settings.groupAlert end,
        function(value) ns.settings.groupAlert = value end, false, RIGHT);

    heading("Other", -202, RIGHT);
    option("Show the minimap button", -228,
        function() return not ns.settings.minimap.hide end,
        function(value)
            ns.settings.minimap.hide = not value;
            ns:UpdateMinimapButton();
        end, false, RIGHT);

    page.open = function()
        for _, check in ipairs(checks) do check:SetChecked(check.get()) end
    end
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function build()
    local layout = UI.LAYOUT;
    local name = "JTS_PlayerNotesFrame" .. (UI.classic and "Classic" or "");
    pages = {};
    frame = UI.Window(name, WIDTH, layout.height);
    views[UI.name] = { frame = frame, pages = pages };
    frame:SetPoint("CENTER");
    frame:SetHeading("JTS Player Notes");

    -- The skin switch, named for the skin it takes you to.
    local other = UI.classic and "Modern" or "Classic";
    UI.PlaceInTitle(UI.Button(frame, other .. " Skin", 104, function() ns:SetSkin(other) end), frame);

    -- Esc closes it.
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, name) end

    frame.toolbar = CreateFrame("Frame", nil, frame);
    frame.toolbar:SetPoint("TOPLEFT", layout.toolbar[1], layout.toolbar[2]);
    frame.toolbar:SetPoint("TOPRIGHT", layout.toolbar[3], layout.toolbar[2]);
    frame.toolbar:SetHeight(24);

    frame.search = UI.Input(frame.toolbar, 250, "Search name, class, guild...", true);
    frame.search:SetPoint("LEFT", layout.fieldInset, 0);
    frame.search.onChange = function()
        offset = 0;
        ns:RefreshWindow();
    end;

    local settings = UI.Button(frame.toolbar, "Settings", 80, function() ns:OpenPage("settings") end);
    settings:SetPoint("RIGHT", 0, 0);
    local export = UI.Button(frame.toolbar, "Export", 74, function() ns:OpenPage("export") end);
    export:SetPoint("RIGHT", settings, "LEFT", -6, 0);
    local import = UI.Button(frame.toolbar, "Import", 74, function() ns:OpenPage("import") end);
    import:SetPoint("RIGHT", export, "LEFT", -6, 0);
    local target = UI.Button(frame.toolbar, "Add Target", 96, function()
        if TABS[tab].list == "notes" then JTS_PlayerNotes_NoteTarget() else JTS_PlayerNotes_AddTarget() end
    end);
    target:SetPoint("RIGHT", import, "LEFT", -6, 0);
    local add = UI.Button(frame.toolbar, "Add Player", 96, function() ns:OpenPage("player") end, true);
    add:SetPoint("RIGHT", target, "LEFT", -6, 0);

    frame.listButtons = { add, target, import, export };

    frame.clear = UI.Button(frame.toolbar, "Clear All", 130, function(self)
        if not self.sure then
            self.sure = true;
            self.label:SetText("Sure? Click again");
            return;
        end
        ns.db.suggested = {};
        showPage(nil);
    end);
    frame.clear:SetPoint("RIGHT", settings, "LEFT", -6, 0);

    frame.footer = CreateFrame("Frame", nil, frame);
    frame.footer:SetPoint("BOTTOMLEFT", 18, layout.footer);
    frame.footer:SetPoint("BOTTOMRIGHT", -18, layout.footer);
    frame.footer:SetHeight(18);
    frame.count = UI.Text(frame.footer, 12, UI.MUTED);
    frame.count:SetPoint("LEFT", 0, 0);
    frame.hint = UI.Text(frame.footer, 12, UI.MUTED, "RIGHT");
    frame.hint:SetPoint("RIGHT", 0, 0);

    local titles = {};
    frame.tables = {};
    for i, definition in ipairs(TABS) do
        titles[i] = definition.title;
        frame.tables[i] = buildTable(definition);
    end
    current = frame.tables[tab];
    frame.selectTab, frame.setTabLabel = UI.Tabs(frame, titles, function(i) ns:ShowList(TABS[i].list) end);

    buildPlayerPage();
    buildExportPage();
    buildImportPage();
    buildSettingsPage();
end

-- Makes the window of the skin in use the current one, building it the first time.
local function prepare()
    local view = views[UI.name];
    if view then
        frame, pages = view.frame, view.pages;
    else
        build();
    end
    current = frame.tables[tab];
    frame.selectTab(tab);
end

-- Opens the window on a list: "players", "notes" or "suggested".
function ns:ShowList(name)
    for i, definition in ipairs(TABS) do
        if definition.list == name and i ~= tab then tab, offset = i, 0 end
    end
    prepare();
    frame:Show();
    showPage(nil);
end

-- The form for a note on someone: their note if there is one, or a new one with what we know.
function ns:WriteNote(info)
    ns:ShowList("notes");
    local entry = ns:Find(info.name, info.surname, "notes");
    ns:OpenPage("player", entry, not entry and (ns:Find(info.name, info.surname, "suggested") or info) or nil);
end

function ns:ToggleWindow()
    prepare();
    if frame:IsShown() then return frame:Hide() end
    frame:Show();
    showPage(nil);
end

-- page: "player" (with an entry to edit, or none to add), "export", "import" or "settings".
function ns:OpenPage(page, entry, preset)
    prepare();
    frame:Show();
    showPage(page);
    GameTooltip:Hide();
    pages[page].open(entry, preset);
end

-- Switches between "Classic" and "Modern". An open window stays where it is, on the same page, with
-- whatever you were typing.
function ns:SetSkin(name)
    local old, oldPages, page = frame, pages, openPage;
    local wasShown = old and old:IsShown();
    local search = old and old.search:GetText();

    ns.settings.skin = name;
    UI.Use(name);
    ns:ReskinPrompt();
    if not wasShown then return end

    local x, y = old:GetCenter();
    old:Hide();
    prepare();
    if x and y then
        frame:ClearAllPoints();
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y);
    end
    frame.search:SetText(search);

    if page then
        ns:OpenPage(page, oldPages[page].entry);
        for i, box in ipairs(oldPages[page].boxes) do pages[page].boxes[i]:SetText(box:GetText()) end
        if pages[page].paint then
            pages[page].class, pages[page].reason = oldPages[page].class, oldPages[page].reason;
            pages[page].paint();
        end
    else
        frame:Show();
        showPage(nil);
    end
end
