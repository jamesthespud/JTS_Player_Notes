local _, ns = ...

--[[
    The people you group with.

      - Someone you have a note on joins: you are told, once per group.
      - Everyone else goes in Suggested, newest first, so you can write a note later.

    Battleground groups are left out: that would be dozens of strangers a match.
    Inside dungeons the game can hide names, so people are read as they join and tried again when a name
    wasn't readable. Once they are known, the dungeon's name is added without reading anything again.
]]

local Str, Bool, Try = ns.Str, ns.Bool, ns.Try;

local SAME_RUN = 1800;     -- seen again within this many seconds: still the same time you grouped
local MAX_SUGGESTED = 150;

local members = {};        -- entries of the people in the group now
local told = {};           -- who you have been told about in this group

local function dropOldest()
    local list = ns:GetSorted(nil, "lastGrouped", true, "suggested");
    for i = MAX_SUGGESTED + 1, #list do ns:Remove(list[i]) end
end

local function currentPlace()
    local _, kind = Try(IsInInstance);
    local place = (kind == "party" or kind == "raid") and Str((Try(GetInstanceInfo)));
    return place or nil, kind;
end

local function touch(entry, place)
    local now = time();
    if not entry.lastGrouped or now - entry.lastGrouped > SAME_RUN then
        entry.times = (entry.times or 0) + 1;
        entry.zone = nil;
    end
    entry.lastGrouped = now;
    -- The dungeon says more than the zone you happened to meet in.
    if place then entry.zone = place elseif not entry.zone then entry.zone = Str((Try(GetRealZoneText))) end
end

-- Returns true when someone's name could not be read yet.
local function scan()
    if not Bool((Try(IsInGroup))) then
        members, told = {}, {};
        return false;
    end

    local place, kind = currentPlace();
    if kind == "pvp" or kind == "arena" then return false end

    local raid = Bool((Try(IsInRaid)));
    local count = ns.Num((Try(GetNumGroupMembers))) or 0;
    local now, unread, added = {}, false, false;

    for i = 1, raid and count or count - 1 do
        local unit = (raid and "raid" or "party") .. i;
        local info = ns.ReadUnit(unit);

        if info then
            ns:UpdateSeen(info);
            local entry = ns:Find(info.name, info.surname, "notes");

            if entry then
                local key = ns.DisplayName(info);
                if ns.settings.groupAlert and not told[key] then ns:NoteAlert(entry) end
                told[key] = true;
            elseif ns.settings.suggest and (ns.settings.suggestGuild or not Bool((Try(UnitIsInMyGuild, unit)))) then
                entry = ns:Find(info.name, info.surname, "suggested");
                if not entry then
                    info.guid = nil;
                    entry = ns:Add(info, "suggested");
                    added = true;
                end
            end

            if entry then
                touch(entry, place);
                now[entry] = true;
            end
        elseif Bool((Try(UnitIsPlayer, unit))) and not Bool((Try(UnitIsUnit, unit, "player"))) then
            unread = true;
        end
    end

    -- Those we can't read right now are probably still here.
    if unread then
        for entry in pairs(members) do
            if not now[entry] then
                touch(entry, place);
                now[entry] = true;
            end
        end
    end
    members = now;

    if added then dropOldest() end
    ns:Changed();
    return unread;
end

-- Joining sends a burst of events, and names can take a moment to load.
local waiting = false;

local function scanSoon(tries)
    if waiting then return end
    waiting = true;
    C_Timer.After(tries == 1 and 1 or 5, function()
        waiting = false;
        if scan() and tries < 4 then scanSoon(tries + 1) end
    end);
end

ns.On("GROUP_ROSTER_UPDATE", function() scanSoon(1) end);
ns.On("PLAYER_ENTERING_WORLD", function() scanSoon(1) end);
