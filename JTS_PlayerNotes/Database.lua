local _, ns = ...

--[[
    The lists, saved account-wide in JTS_PlayerNotesDB. Each is a table of players:

      players:    Kill on Sight. { ..., kills, lastKilled, zone }
      notes:      people you have written a note about. { ..., reason, times, lastGrouped, zone }
      suggested:  people you grouped with and have no note on. { ..., times, lastGrouped, zone }

    Everyone has { name, surname, level, class, race, guild, note, added }. name is the first name and
    surname the last. The key is both, in lower case: first names are shared by many characters, so only
    the full name says who someone is.
]]

ns.DEFAULTS = {
    skin = "Classic",         -- "Classic" (the game's own look) or "Modern"
    onDeath = "ask",          -- "ask", "add" (no question) or "off"
    battlegrounds = false,    -- also in battlegrounds and arenas
    alert = true,             -- warn when someone on the list is nearby
    alertSound = true,
    minimap = { hide = false, minimapPos = 215 },
    suggest = true,           -- fill Suggested with the people you group with
    suggestGuild = false,     -- guild members too
    groupAlert = true,        -- say so when someone you have a note on joins your group
    sort = {
        players = { by = "name", descending = false },
        notes = { by = "name", descending = false },
        suggested = { by = "lastGrouped", descending = true },
    },
};

ns.LISTS = { "players", "notes", "suggested" };

function ns:LoadDB()
    if type(JTS_PlayerNotesDB) ~= "table" then JTS_PlayerNotesDB = {} end

    local db = JTS_PlayerNotesDB;
    db.version = 1;
    for _, list in ipairs(ns.LISTS) do db[list] = type(db[list]) == "table" and db[list] or {} end
    db.settings = type(db.settings) == "table" and db.settings or {};

    for key, default in pairs(ns.DEFAULTS) do
        if type(db.settings[key]) ~= type(default) then
            db.settings[key] = type(default) == "table" and CopyTable(default) or default;
        end
    end

    for list, default in pairs(ns.DEFAULTS.sort) do
        if type(db.settings.sort[list]) ~= "table" then db.settings.sort[list] = CopyTable(default) end
    end

    ns.db, ns.settings = db, db.settings;
    ns.UI.Use(db.settings.skin);
end

-- ---------------------------------------------------------------------------
-- Finding
-- ---------------------------------------------------------------------------

local function makeKey(name, surname)
    return ns.DisplayName({ name = name, surname = surname }):lower();
end

-- list is "players" (Kill on Sight) unless given. Returns entry, key.
function ns:Find(name, surname, list)
    local players = ns.db[list or "players"];
    local key = makeKey(name, surname);
    if players[key] then return players[key], key end
end

-- ---------------------------------------------------------------------------
-- Changing
-- ---------------------------------------------------------------------------

local FIELDS = { "level", "class", "race", "guild", "note", "zone", "reason", "times", "lastGrouped" };

function ns:Changed()
    if ns.RefreshWindow then ns:RefreshWindow() end
end

local function store(entry, oldKey, list)
    if oldKey then ns.db[list][oldKey] = nil end
    ns.db[list][makeKey(entry.name, entry.surname)] = entry;
end

-- Adds a player, or updates them when they are already listed. Returns entry, isNew.
-- What the game shows us is newer than what we have, so it replaces it.
function ns:Add(info, list)
    list = list or "players";
    local entry, key = ns:Find(info.name, info.surname, list);
    local isNew = entry == nil;
    entry = entry or { kills = list == "players" and 0 or nil, added = time() };

    entry.name = info.name;
    entry.surname = info.surname or entry.surname;
    for _, field in ipairs(FIELDS) do
        if info[field] ~= nil then entry[field] = info[field] end
    end

    -- A note on someone who was suggested: keep when you grouped, and stop suggesting them.
    if list == "notes" then
        local suggested, suggestedKey = ns:Find(info.name, info.surname, "suggested");
        if suggested then
            for _, field in ipairs(FIELDS) do
                if entry[field] == nil then entry[field] = suggested[field] end
            end
            ns.db.suggested[suggestedKey] = nil;
        end
    end

    store(entry, key, list);
    ns:Changed();
    return entry, isNew;
end

-- Updates someone from what we can see of them now, in every list they are on.
-- Returns their Kill on Sight entry, if any.
function ns:UpdateSeen(info)
    local changed = false;

    for _, list in ipairs(ns.LISTS) do
        local entry = ns:Find(info.name, info.surname, list);
        for _, field in ipairs(entry and { "level", "class", "race", "guild" } or {}) do
            local value = info[field];
            -- A skull says less than a level we already know.
            local worse = field == "level" and value == -1 and entry.level;
            if value ~= nil and not worse and entry[field] ~= value then
                entry[field] = value;
                changed = true;
            end
        end
    end

    if changed then ns:Changed() end
    return (ns:Find(info.name, info.surname));
end

function ns:CountKill(entry, zone)
    entry.kills = (entry.kills or 0) + 1;
    entry.lastKilled = time();
    entry.zone = zone or entry.zone;
    ns:Changed();
end

-- Saves the edit form. Returns true, or nil and why not.
function ns:Edit(entry, info, list)
    list = list or "players";
    local clash = ns:Find(info.name, info.surname, list);
    if clash and clash ~= entry then
        return nil, ns.DisplayName(info) .. " is already on the list.";
    end

    local oldKey;
    for key, other in pairs(ns.db[list]) do
        if other == entry then oldKey = key end
    end

    entry.name, entry.surname = info.name, info.surname;
    -- The form shows every one of these, so an emptied box means clear it.
    for _, field in ipairs({ "level", "class", "race", "guild", "note", "reason" }) do entry[field] = info[field] end

    store(entry, oldKey, list);
    ns:Changed();
    return true;
end

function ns:Remove(entry)
    for _, list in ipairs(ns.LISTS) do
        for key, other in pairs(ns.db[list]) do
            if other == entry then
                ns.db[list][key] = nil;
                ns:Changed();
                return true;
            end
        end
    end
end

-- Import: fills in what is missing and never throws away what this list already knows.
-- Returns "added", "updated" or "same".
function ns:Merge(info, list)
    list = list or "players";
    local entry = ns:Find(info.name, info.surname, list);

    if not entry then
        entry = ns:Add(info, list);
        if list == "players" then
            entry.kills = info.kills or 0;
            entry.lastKilled = info.lastKilled;
        end
        return "added";
    end

    local changed = false;
    for _, field in ipairs(FIELDS) do
        if entry[field] == nil and info[field] ~= nil then
            entry[field] = info[field];
            changed = true;
        end
    end
    if info.level and entry.level and info.level > entry.level then entry.level = info.level; changed = true end
    for _, field in ipairs(list == "players" and { "kills", "lastKilled" } or { "times", "lastGrouped" }) do
        if (info[field] or 0) > (entry[field] or 0) then entry[field] = info[field]; changed = true end
    end

    return changed and "updated" or "same";
end

-- ---------------------------------------------------------------------------
-- Sorting and searching
-- ---------------------------------------------------------------------------

local SORT_VALUE = {
    name = function(e) return e.name:lower() end,
    level = function(e) return e.level and (e.level < 0 and 999 or e.level) end,
    surname = function(e) return e.surname and e.surname:lower() end,
    class = function(e) return e.class and ns.ClassName(e.class):lower() end,
    race = function(e) return e.race and ns.RaceName(e.race):lower() end,
    guild = function(e) return e.guild and e.guild:lower() end,
    kills = function(e) return e.kills or 0 end,
    lastKilled = function(e) return e.lastKilled end,
    reason = function(e) return e.reason and ns.ReasonText(e.reason):lower() end,
    note = function(e) return e.note and e.note:lower() end,
    times = function(e) return e.times or 0 end,
    lastGrouped = function(e) return e.lastGrouped end,
};

function ns:GetSorted(search, sortBy, descending, listName)
    local list, values = {}, {};
    local valueOf = SORT_VALUE[sortBy] or SORT_VALUE.name;

    -- Every word has to match something, so "undead rogue" works.
    local words = {};
    for word in (search or ""):lower():gmatch("%S+") do words[#words + 1] = word end

    for _, entry in pairs(ns.db[listName or "players"]) do
        local matches = true;
        if #words > 0 then
            local all = table.concat({
                ns.DisplayName(entry), ns.LevelText(entry.level) or "", ns.ClassName(entry.class) or "",
                ns.RaceName(entry.race) or "", entry.guild or "", entry.note or "",
                ns.ReasonText(entry.reason) or "", entry.zone or "",
            }, "\n"):lower();
            for _, word in ipairs(words) do
                if not all:find(word, 1, true) then matches = false; break end
            end
        end
        if matches then
            list[#list + 1] = entry;
            values[entry] = valueOf(entry);
        end
    end

    table.sort(list, function(a, b)
        local x, y = values[a], values[b];
        if x ~= y then
            -- Unknown values go last whichever way the column is sorted.
            if x == nil then return false elseif y == nil then return true end
            if descending then return x > y end
            return x < y;
        end
        return ns.DisplayName(a):lower() < ns.DisplayName(b):lower();
    end);

    return list;
end

function ns:Count(list)
    local count = 0;
    for _ in pairs(ns.db[list or "players"]) do count = count + 1 end
    return count;
end
