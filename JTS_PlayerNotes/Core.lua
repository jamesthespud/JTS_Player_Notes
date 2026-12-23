local ADDON, ns = ...

--[[
    JTS Player Notes: shared helpers.

    WoW Forever runs on the modern client, so two rules shape this addon:
      - The combat log is closed to addons. The killer comes from the game's death recap instead.
      - Some values can be "secret": using one in a comparison is an error. Everything read from the
        game goes through ns.Str / ns.Num / ns.Bool, which turn secret values into nil.
]]

ns.VERSION = "1.0.0";
ns.GREEN = { r = 0.2, g = 1, b = 0.6 };

BINDING_HEADER_JTS_PLAYERNOTES = "JTS Player Notes";
BINDING_NAME_JTS_PLAYERNOTES_TOGGLE = "Open / close the window";
BINDING_NAME_JTS_PLAYERNOTES_ADDTARGET = "Add target to Kill on Sight"
BINDING_NAME_JTS_PLAYERNOTES_NOTETARGET = "Write a note on your target";

function ns.Say(message)
    print("|cff33ff99JTS Player Notes:|r " .. message);
end

-- ---------------------------------------------------------------------------
-- Safe reads
-- ---------------------------------------------------------------------------

local function plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value;
end

function ns.Str(value)
    value = plain(value);
    if type(value) == "string" and value ~= "" then return value end
end

function ns.Num(value)
    value = plain(value);
    if type(value) == "number" then return value end
end

function ns.Bool(value)
    return plain(value) == true;
end

-- Calls fn; returns its results, or nothing if it is missing or errors.
function ns.Try(fn, ...)
    if type(fn) ~= "function" then return end

    local function finish(ok, ...)
        if ok then return ... end
    end

    return finish(pcall(fn, ...));
end

-- Reads table[key], where the table or the value may be secret.
function ns.Field(t, key)
    if plain(t) == nil or type(t) ~= "table" then return nil end
    return plain((ns.Try(function() return t[key] end)));
end

function ns.Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""));
end

-- Names, guilds and notes are drawn in the game's font, where | starts a colour or a link.
function ns.Clean(text, maxLength)
    text = ns.Trim((tostring(text or ""):gsub("|", ""):gsub("[%c]", " ")));
    if text == "" then return nil end
    if maxLength and #text > maxLength then
        text = text:sub(1, maxLength);
        -- Don't leave half of a multi-byte letter at the end.
        text = text:gsub("[\192-\255][\128-\191]*$", "");
    end
    return text;
end

-- ---------------------------------------------------------------------------
-- Names
--
-- On WoW Forever a character is "First Last", unique in the region. The game hands it over as two values
-- (the last name sits where other versions put the realm), or as one: "First Last" or "First-Last".
-- ---------------------------------------------------------------------------

local function squash(text) return (text:gsub("[%s%-']", ""):lower()) end

local function isRealm(text)
    for _, fn in ipairs({ GetRealmName, GetNormalizedRealmName }) do
        local realm = ns.Str((ns.Try(fn)));
        if realm and squash(realm) == squash(text) then return true end
    end
    return false;
end

-- One part of a name: letters (accents and other alphabets are multi-byte) and apostrophes.
function ns.ValidName(name)
    return type(name) == "string" and #name >= 2 and #name <= 48 and name:gsub("[%a'\128-\255]", "") == "";
end

-- "First Last", "First-Last" or "First" -> first, last
function ns.SplitName(full)
    local name, surname = ns.Trim(full):match("^([^%s%-]+)[%s%-]+([^%s%-]+)");
    if name then return name, surname end
    return ns.Trim(full), nil;
end

-- The one or two values the game gave for a player -> first, last. Nothing if it isn't a player's name.
function ns.ReadName(a, b)
    a, b = ns.Str(a), ns.Str(b);
    if not a or a == UNKNOWNOBJECT then return nil end

    local name, surname = ns.SplitName(a);
    surname = surname or b;
    if surname and (isRealm(surname) or not ns.ValidName(surname)) then surname = nil end
    if ns.ValidName(name) then return name, surname end
end

-- "gANKER" -> "Ganker", the way the game writes names. Mixed case is left as typed.
function ns.FixCase(name)
    if not name or name:find("[\128-\255]") then return name end
    if name ~= name:lower() and name ~= name:upper() and name:find("^%u") then return name end
    return name:sub(1, 1):upper() .. name:sub(2):lower();
end

function ns.DisplayName(entry)
    return entry.surname and (entry.name .. " " .. entry.surname) or entry.name;
end

-- ---------------------------------------------------------------------------
-- Classes and races: stored by the game's internal name (MAGE, NightElf), shown in your language
-- ---------------------------------------------------------------------------

ns.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" };

function ns.ClassName(token)
    if not token then return nil end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token])
        or (token:sub(1, 1) .. token:sub(2):lower());
end

function ns.ResolveClass(text)
    text = ns.Clean(text, 30);
    if not text then return nil end

    local wanted = text:upper():gsub("%s", "");
    for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
        for token, name in pairs(names) do
            if token == wanted or name:upper():gsub("%s", "") == wanted then return token end
        end
    end
    for _, token in ipairs(ns.CLASSES) do
        if token == wanted then return token end
    end
end

function ns.ClassColor(token)
    local color = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token];
    if color then return color.r, color.g, color.b end
    return 0.914, 0.925, 0.937;
end

function ns.ClassHex(token)
    local r, g, b = ns.ClassColor(token);
    return ("ff%02x%02x%02x"):format(r * 255, g * 255, b * 255);
end

local raceByText, raceNames;

local function loadRaces()
    if raceByText then return end
    raceByText, raceNames = {}, {};

    if not C_CreatureInfo then return end
    for id = 1, 90 do
        local info = ns.Try(C_CreatureInfo.GetRaceInfo, id);
        local token, name = ns.Str(ns.Field(info, "clientFileString")), ns.Str(ns.Field(info, "raceName"));
        if token and name and not raceNames[token] then
            raceNames[token] = name;
            raceByText[token:lower()] = token;
            local key = name:lower():gsub("%s", "");
            raceByText[key] = raceByText[key] or token;
        end
    end
end

function ns.RaceName(token)
    loadRaces();
    return token and (raceNames[token] or token);
end

function ns.ResolveRace(text)
    text = ns.Clean(text, 40);
    if not text then return nil end
    loadRaces();
    return raceByText[(text:lower():gsub("%s", ""))] or text;
end

-- ---------------------------------------------------------------------------
-- Text for a player
-- ---------------------------------------------------------------------------

-- The game reports -1 (a skull) for enemies ten or more levels above you.
function ns.LevelText(level)
    if not level then return nil end
    return level < 0 and "??" or tostring(level);
end

function ns.Describe(info)
    local parts = {};
    if info.level then parts[#parts + 1] = "Level " .. ns.LevelText(info.level) end
    if info.race then parts[#parts + 1] = ns.RaceName(info.race) end
    if info.class then parts[#parts + 1] = ns.ClassName(info.class) end

    local text = table.concat(parts, " ");
    if info.guild then text = text .. (text ~= "" and "  " or "") .. "<" .. info.guild .. ">" end
    return text ~= "" and text or "No details yet";
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

local handlers = {};
local events = CreateFrame("Frame");

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {};
        events:RegisterEvent(event);
    end
    table.insert(handlers[event], fn);
end

events:SetScript("OnEvent", function(_, event, ...)
    if not ns.db and event ~= "ADDON_LOADED" then return end
    for _, fn in ipairs(handlers[event]) do fn(...) end
end);

ns.On("ADDON_LOADED", function(name)
    if name == ADDON then ns:LoadDB() end
end);
