local _, ns = ...

--[[
    Import and export as plain text: CSV, one player per line, which opens in any text editor or
    spreadsheet. The game doesn't let addons open files, so the text goes through copy and paste.
]]

-- Column titles, and how to write each one.
local BASE = {
    { "First Name", function(e) return e.name end },
    { "Last Name", function(e) return e.surname end },
    { "Level", function(e) return ns.LevelText(e.level) end },
    { "Class", function(e) return ns.ClassName(e.class) end },
    { "Race", function(e) return ns.RaceName(e.race) end },
    { "Guild", function(e) return e.guild end },
};

local function stamp(when) return when and date("%Y-%m-%d %H:%M", when) end

local EXTRA = {
    players = {
        { "Killed You", function(e) return e.kills or 0 end },
        { "Last Killed", function(e) return stamp(e.lastKilled) end },
    },
    notes = {
        { "Reason", function(e) return ns.ReasonText(e.reason) end },
        { "Times Grouped", function(e) return e.times or 0 end },
        { "Last Grouped", function(e) return stamp(e.lastGrouped) end },
    },
};

local LAST = {
    { "Zone", function(e) return e.zone end },
    { "Note", function(e) return e.note end },
};

local HEADER_FIELDS = {
    ["first name"] = "name", first = "name", firstname = "name",
    ["last name"] = "surname", last = "surname", lastname = "surname", surname = "surname",
    name = "name", player = "name", character = "name",
    level = "level", lvl = "level",
    class = "class", race = "race",
    guild = "guild", ["guild name"] = "guild",
    ["killed you"] = "kills", kills = "kills", ["last killed"] = "lastKilled",
    reason = "reason", ["times grouped"] = "times", ["last grouped"] = "lastGrouped",
    zone = "zone", note = "note", notes = "note",
};

local DEFAULT_FIELDS = { "name", "level", "class", "race", "guild" };

local function quote(value)
    value = tostring(value or "");
    if value:find('[,;"\t]') then return '"' .. value:gsub('"', '""') .. '"' end
    return value;
end

function ns:Export(list)
    list = list or "players";
    local columns = {};
    for _, group in ipairs({ BASE, EXTRA[list], LAST }) do
        for _, column in ipairs(group) do columns[#columns + 1] = column end
    end

    local titles = {};
    for i, column in ipairs(columns) do titles[i] = column[1] end
    local lines = { table.concat(titles, ",") };

    local sort = ns.settings.sort[list];
    for _, entry in ipairs(ns:GetSorted(nil, sort.by, sort.descending, list)) do
        local cells = {};
        for i, column in ipairs(columns) do cells[i] = quote(column[2](entry)) end
        lines[#lines + 1] = table.concat(cells, ",");
    end

    return table.concat(lines, "\n");
end

local function splitLine(line, separator)
    local cells, i = {}, 1;

    while true do
        local cell;
        if line:sub(i, i) == '"' then
            local out = {};
            i = i + 1;
            while i <= #line do
                local ch = line:sub(i, i);
                if ch == '"' then
                    if line:sub(i + 1, i + 1) == '"' then
                        i = i + 1;
                    else
                        break;
                    end
                end
                out[#out + 1] = ch;
                i = i + 1;
            end
            cell = table.concat(out);
            i = line:find(separator, i, true);
        else
            local stop = line:find(separator, i, true);
            cell = line:sub(i, stop and stop - 1 or #line);
            i = stop;
        end

        cells[#cells + 1] = ns.Trim(cell);
        if not i then return cells end
        i = i + 1;
    end
end

local function parseDate(text)
    local y, m, d, hh, mm = (text or ""):match("^(%d%d%d%d)-(%d%d?)-(%d%d?)%s*(%d*):?(%d*)");
    if not y then return nil end
    return ns.Num((ns.Try(time, {
        year = tonumber(y), month = tonumber(m), day = tonumber(d),
        hour = tonumber(hh) or 12, min = tonumber(mm) or 0,
    })));
end

local function parseLevel(text)
    if text == "??" then return -1 end
    local level = tonumber(text);
    if level and level >= 1 and level <= 100 then return math.floor(level) end
end

local function parseCount(text)
    local count = tonumber(text);
    if count and count >= 0 and count < 100000 then return math.floor(count) end
end

-- Returns a list of players and how many lines could not be read.
function ns:ParseText(text)
    local players, bad = {}, 0;
    local separator, fields;

    text = tostring(text or ""):gsub("^\239\187\191", ""):gsub("\r\n?", "\n");

    for line in text:gmatch("[^\n]+") do
        line = ns.Trim(line);

        if line ~= "" and line:sub(1, 1) ~= "#" then
            local isHeader = false;

            if not separator then
                separator = (line:find("\t", 1, true) and "\t") or (line:find(",", 1, true) and ",")
                    or (line:find(";", 1, true) and ";") or nil;
            end

            local cells = splitLine(line, separator or ",");

            if not fields then
                local found, hasName = {}, false;
                for i, cell in ipairs(cells) do
                    found[i] = HEADER_FIELDS[cell:lower()];
                    hasName = hasName or found[i] == "name";
                end
                isHeader = hasName;
                fields = hasName and found or DEFAULT_FIELDS;
            end

            if not isHeader then
                local raw = {};
                for i, cell in ipairs(cells) do
                    if fields[i] and cell ~= "" then raw[fields[i]] = cell end
                end

                -- The last name can have its own column or share one with the first ("First Last").
                local name, surname = ns.SplitName(raw.name or "");
                surname = raw.surname or surname;
                if ns.ValidName(name) and (not surname or ns.ValidName(surname)) then
                    players[#players + 1] = {
                        name = ns.FixCase(name),
                        surname = ns.FixCase(surname),
                        level = parseLevel(raw.level),
                        class = ns.ResolveClass(raw.class),
                        race = ns.ResolveRace(raw.race),
                        guild = ns.Clean(raw.guild, 60),
                        note = ns.Clean(raw.note, 200),
                        zone = ns.Clean(raw.zone, 60),
                        kills = parseCount(raw.kills),
                        lastKilled = parseDate(raw.lastKilled),
                        reason = ns.ResolveReason(raw.reason),
                        times = parseCount(raw.times),
                        lastGrouped = parseDate(raw.lastGrouped),
                    };
                else
                    bad = bad + 1;
                end
            end
        end
    end

    return players, bad;
end

-- Returns a one-line summary, and whether anything was read.
function ns:Import(text, list)
    local players, bad = ns:ParseText(text);
    if #players == 0 then
        return "No players found. Paste a list with one player per line.", false;
    end

    local count, incomplete = { added = 0, updated = 0, same = 0 }, 0;
    for _, info in ipairs(players) do
        local result = ns:Merge(info, list);
        count[result] = count[result] + 1;
        if not info.surname then incomplete = incomplete + 1 end
    end
    ns:Changed();

    local summary = ("Imported: %d added, %d updated, %d already up to date"):format(count.added, count.updated, count.same);
    if bad > 0 then summary = summary .. (", %d line%s skipped"):format(bad, bad == 1 and "" or "s") end
    summary = summary .. ".";
    if incomplete > 0 then
        summary = summary .. (" %d without a last name: add it, or they can't be recognised."):format(incomplete);
    end
    return summary, true;
end
