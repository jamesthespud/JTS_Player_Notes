local _, ns = ...

--[[
    "Add them to your Kill on Sight list?", shown after a player kills you.

    Shows up to four players: the one who killed you (ticked), then others who had a hand in it (not
    ticked, unless we couldn't tell who landed the killing blow).
]]

local UI = ns.UI; -- the skin in use
local MAX_ROWS, ROW_HEIGHT = 4, 40;

local frame;
local frames = {}; -- one per skin
local shown = {}; -- the suspects on screen

local function closePrompt() frame:Hide() end

local function addTicked()
    local added = 0;
    for i, suspect in ipairs(shown) do
        if frame.rows[i].check:GetChecked() then
            if suspect.test then
                frame:Hide();
                return ns.Say("that was only a test, so nobody was added.");
            end
            local entry = ns:Add(ns:Enrich(suspect.info));
            if suspect.killer or suspect.unsure then ns:CountKill(entry, suspect.zone) end
            ns.Say(("|c%s%s|r is now on your Kill on Sight list."):format(ns.ClassHex(entry.class), ns.DisplayName(entry)));
            added = added + 1;
        end
    end
    if added > 0 then frame:Hide() end
end

local function build()
    local layout = UI.LAYOUT.prompt;
    frame = UI.Window("JTS_PlayerNotesPrompt" .. (UI.classic and "Classic" or ""), 400, 200, true);
    frame.layout = layout;
    frame:SetPoint("CENTER", 0, -20);
    frame:SetHeading("You were killed");

    frame.question = UI.Text(frame, 13, UI.MUTED);
    frame.question:SetPoint("TOPLEFT", 18, layout.question);
    frame.question:SetPoint("RIGHT", frame, "RIGHT", -18, 0);

    frame.rows = {};
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, frame);
        row:SetSize(364, ROW_HEIGHT);
        row:SetPoint("TOPLEFT", 18, layout.rows - (i - 1) * ROW_HEIGHT);

        row.check = UI.Check(row, "", 364, function() frame:UpdateAdd() end);
        row.check:SetPoint("TOPLEFT", 0, 0);
        row.role = UI.Text(row, 11, UI.MUTED, "RIGHT");
        row.role:SetPoint("TOPRIGHT", 0, -5);
        row.details = UI.Text(row, 11, UI.MUTED);
        row.details:SetPoint("TOPLEFT", 26, -22);
        row.details:SetPoint("RIGHT", row, "RIGHT", 0, 0);
        frame.rows[i] = row;
    end

    frame.add = UI.Button(frame, "Add to list", 130, addTicked, true);
    frame.add:SetPoint("BOTTOMRIGHT", -18, 16);
    local no = UI.Button(frame, "Not now", 90, closePrompt);
    no:SetPoint("RIGHT", frame.add, "LEFT", -8, 0);

    function frame:UpdateAdd()
        local any = false;
        for i = 1, #shown do any = any or self.rows[i].check:GetChecked() end
        self.add:SetEnabled(any and true or false);
        -- The game greys its own buttons.
        if not UI.classic then self.add:SetAlpha(any and 1 or 0.4) end
    end
end

local ROLES = { blow = "Killing blow", hit = "Also hit you", target = "Was targeting you" };

-- Fills in the names. Also runs when we learn more about someone (their class can arrive late).
local function fill()
    for i, row in ipairs(frame.rows) do
        local suspect = shown[i];
        row:SetShown(suspect ~= nil);
        if suspect then
            local info = ns:Enrich(suspect.info);
            row.check.label:SetText(ns.DisplayName(info));
            row.check.label:SetTextColor(ns.ClassColor(info.class));
            row.details:SetText(ns.Describe(info));
            row.role:SetText(ROLES[suspect.role] or "");
        end
    end
end

-- suspects: { { info, role = "blow" | "hit" | "target", killer = bool, zone } }, most likely first.
function ns:ShowPrompt(suspects)
    frame = frames[UI.name];
    if not frame then
        build();
        frames[UI.name] = frame;
    end

    -- Still open from your last death: keep those people, after the new ones.
    local list, seen = {}, {};
    local function take(from)
        for _, suspect in ipairs(from) do
            local key = ns.DisplayName(suspect.info);
            if #list < MAX_ROWS and not seen[key] then
                seen[key] = true;
                list[#list + 1] = suspect;
            end
        end
    end
    take(suspects);
    if frame:IsShown() then take(shown) end
    shown = list;

    -- When we couldn't tell, whoever gets ticked is the one who killed you.
    local sure = suspects[1].killer;
    for _, suspect in ipairs(suspects) do if suspect.unsure == nil then suspect.unsure = not sure end end
    frame.question:SetText(sure and "Add them to your Kill on Sight list?"
        or "No clear killing blow. Was it one of these players?");
    for i, row in ipairs(frame.rows) do
        row.check:SetChecked(shown[i] ~= nil and (shown[i].killer or (not sure and #shown == 1)) or false);
    end

    fill();
    frame:UpdateAdd();
    frame:SetHeight(-frame.layout.rows + #shown * ROW_HEIGHT + frame.layout.bottom);
    frame:Show();
    frame:Raise();
end

-- The skin changed: ask again in the new one if we were asking.
function ns:ReskinPrompt()
    if not frame or not frame:IsShown() then return end
    local ticked = {};
    for i, row in ipairs(frame.rows) do ticked[i] = row.check:GetChecked() end
    frame:Hide();
    ns:ShowPrompt(shown);
    for i, row in ipairs(frame.rows) do row.check:SetChecked(ticked[i] and true or false) end
    frame:UpdateAdd();
end

function ns:RefreshPrompt()
    if frame and frame:IsShown() then fill() end
end
