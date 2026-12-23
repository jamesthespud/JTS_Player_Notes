local _, ns = ...

--[[
    Watching the world.

      - Every player you can see (target, mouseover, nameplates) is remembered for this session with
        their level, class, race and guild. The death recap only gives a name and an id, so this is
        where the killer's guild and usually their level come from.
      - When you die, the game's death recap says who hit you. Newest hit first, so entry 1 killed you.
      - People already on the list set off the alert.
]]

local Str, Num, Bool, Try = ns.Str, ns.Num, ns.Bool, ns.Try;

local ALERT_EVERY = 120;      -- seconds between alerts for the same player
local TARGETING_WINDOW = 15;  -- someone who targeted you this recently may have killed you
local MAX_SEEN = 400;

local seen = {};              -- lower case full name -> { info, at, targetedMe }
local seenByGUID = {};
local lastAlert = {};

local function seenKey(info)
    return ns.DisplayName(info):lower();
end

local function isPlayerGUID(guid)
    return guid ~= nil and guid:sub(1, 7) == "Player-";
end

-- ---------------------------------------------------------------------------
-- Reading players
-- ---------------------------------------------------------------------------

local function readUnit(unit)
    if not Bool((Try(UnitIsPlayer, unit))) or Bool((Try(UnitIsUnit, unit, "player"))) then return nil end

    local first, last = Try(UnitName, unit);
    -- A hidden last name leaves only the first, which could be anyone's.
    if issecretvalue and issecretvalue(last) then return nil end
    local name, surname = ns.ReadName(first, last);
    if not name then return nil end

    local _, class = Try(UnitClass, unit);
    local _, race = Try(UnitRace, unit);
    local level = Num((Try(UnitLevel, unit)));

    return {
        name = name,
        surname = surname,
        guid = Str((Try(UnitGUID, unit))),
        level = level ~= 0 and level or nil,
        class = Str(class),
        race = Str(race),
        guild = Str((Try(GetGuildInfo, unit))),
    };
end

local function readGUID(guid)
    local _, class, _, race, _, first, last, level = Try(GetPlayerInfoByGUID, guid);
    local name, surname = ns.ReadName(first, last);
    level = Num(level);
    if not name then return nil end

    return {
        name = name, surname = surname, guid = guid,
        class = Str(class), race = Str(race), level = level and level ~= 0 and level or nil,
    };
end

-- Adds whatever else we know about someone to info, in place. Returns info.
function ns:Enrich(info)
    local known = (info.guid and seenByGUID[info.guid]) or seen[seenKey(info)];
    local sources = { known and known.info or {}, info.guid and readGUID(info.guid) or {} };

    for _, source in ipairs(sources) do
        for _, field in ipairs({ "surname", "guid", "class", "race", "guild" }) do
            if info[field] == nil then info[field] = source[field] end
        end
        -- A real level beats a skull.
        if source.level and (not info.level or info.level < 0) then info.level = source.level end
    end

    return info;
end

local function forgetOld()
    local count = 0;
    for _ in pairs(seen) do count = count + 1 end
    if count <= MAX_SEEN then return end

    local cutoff = GetTime() - 600;
    for key, record in pairs(seen) do
        if record.at < cutoff then
            seen[key] = nil;
            if record.info.guid then seenByGUID[record.info.guid] = nil end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Alert
-- ---------------------------------------------------------------------------

local banner;
local banners = {}; -- one per skin

-- heading: what this is about. details: a second line.
local function showBanner(entry, heading, details)
    if banner then banner:Hide() end
    banner = banners[ns.UI.name];
    if not banner then
        banner = CreateFrame("Frame", nil, UIParent);
        banners[ns.UI.name] = banner;
        banner:SetSize(420, 58);
        banner:SetPoint("TOP", 0, -190);
        banner:SetFrameStrata("HIGH");
        ns.UI.Panel(banner, 0.9);

        local icon = banner:CreateTexture(nil, "ARTWORK");
        icon:SetTexture(ns.UI.ICON);
        icon:SetSize(34, 34);
        icon:SetPoint("LEFT", 14, 0);

        banner.name = ns.UI.Text(banner, 16);
        banner.name:SetPoint("TOPLEFT", 60, -11);
        banner.name:SetPoint("RIGHT", banner, "RIGHT", -14, 0);
        banner.details = ns.UI.Text(banner, 12, ns.UI.MUTED);
        banner.details:SetPoint("TOPLEFT", 60, -33);
        banner.details:SetPoint("RIGHT", banner, "RIGHT", -14, 0);
    end

    banner.name:SetText(("%s |c%s%s|r"):format(heading, ns.ClassHex(entry.class), ns.DisplayName(entry)));
    banner.details:SetText(details);
    banner:Show();

    banner.serial = (banner.serial or 0) + 1;
    local shown, serial = banner, banner.serial;
    C_Timer.After(6, function()
        if shown.serial == serial then shown:Hide() end
    end);
end

function ns:Alert(entry)
    showBanner(entry, "|cffff8040Kill on Sight:|r", ns.Describe(entry));
    if ns.settings.alertSound then ns.UI.Sound("RAID_WARNING") end
    ns.Say(("|c%s%s|r is nearby! %s"):format(ns.ClassHex(entry.class), ns.DisplayName(entry), ns.Describe(entry)));
end

-- Someone you have a note on is in your group.
function ns:NoteAlert(entry)
    local bad, reason = ns.ReasonKind(entry.reason) == "bad", ns.ReasonText(entry.reason);
    local color = bad and "ffff8040" or "ff33ff99";
    local details = (reason or "") .. (reason and entry.note and ": " or "") .. (entry.note or "");
    if details == "" then details = "No reason written down" end

    showBanner(entry, "|c" .. color .. "In your group:|r", details);
    if bad and ns.settings.alertSound then ns.UI.Sound("RAID_WARNING") end
    ns.Say(("|c%s%s|r is in your group. |c%s%s|r"):format(ns.ClassHex(entry.class), ns.DisplayName(entry), color, details));
end

-- ---------------------------------------------------------------------------
-- Seeing someone
-- ---------------------------------------------------------------------------

local function observe(unit)
    local info = readUnit(unit);
    if not info then return nil end

    local key, now = seenKey(info), GetTime();
    local record = seen[key];
    if record then
        -- Details can be missing on a given look (a guild not loaded yet): keep the ones we had.
        for _, field in ipairs({ "guid", "level", "class", "race", "guild" }) do
            if info[field] == nil then info[field] = record.info[field] end
        end
        record.info, record.at = info, now;
    else
        record = { info = info, at = now };
        seen[key] = record;
        forgetOld();
    end
    if info.guid then seenByGUID[info.guid] = record end

    if Bool((Try(UnitIsUnit, unit .. "target", "player"))) and Bool((Try(UnitCanAttack, unit, "player"))) then
        record.targetedMe = now;
    end

    local entry = ns:UpdateSeen(info);
    if entry and ns.settings.alert and not Bool((Try(UnitIsDeadOrGhost, "player"))) then
        if not lastAlert[key] or now - lastAlert[key] > ALERT_EVERY then ns:Alert(entry) end
        lastAlert[key] = now; -- only again once they have been out of sight for a while
    end

    return info;
end

ns.On("PLAYER_TARGET_CHANGED", function() observe("target") end);
ns.On("UPDATE_MOUSEOVER_UNIT", function() observe("mouseover") end);
ns.On("NAME_PLATE_UNIT_ADDED", function(unit) observe(Str(unit) or "target") end);

local function scan()
    observe("target");
    for i = 1, 40 do
        local unit = "nameplate" .. i;
        if Bool((Try(UnitExists, unit))) then observe(unit) end
    end
end

-- In combat, look twice a second for who is targeting you.
local ticker;
ns.On("PLAYER_REGEN_DISABLED", function()
    if not ticker then ticker = C_Timer.NewTicker(0.5, scan) end
end);
ns.On("PLAYER_REGEN_ENABLED", function()
    if ticker then ticker:Cancel(); ticker = nil end
end);

function ns:ReadTarget() return readUnit("target") end
ns.ReadUnit = readUnit;

-- ---------------------------------------------------------------------------
-- Dying
-- ---------------------------------------------------------------------------

local function isRecent(stamp)
    -- Which clock the recap uses isn't documented, so accept any that fits.
    for _, clock in ipairs({ time, GetServerTime, GetTime }) do
        local now = Num((Try(clock)));
        if now and math.abs(now - stamp) < 30 then return true end
    end
    return false;
end

-- The hits that killed you, newest first, or nil when the game has none for this death (yet).
local function readRecap()
    if not C_DeathRecap or not Bool((Try(C_DeathRecap.HasRecapEvents))) then return nil end
    local events = Try(C_DeathRecap.GetRecapEvents);

    local hits = {};
    for i = 1, 50 do
        local event = ns.Field(events, i);
        if event == nil then break end

        local stamp = Num(ns.Field(event, "timestamp"));
        if i == 1 and stamp and not isRecent(stamp) then return nil end -- still the last death's

        hits[i] = { name = Str(ns.Field(event, "sourceName")), guid = Str(ns.Field(event, "sourceGUID")) };
    end

    return #hits > 0 and hits or nil;
end

-- The player behind a hit, or nil when it was a creature, a pet or the environment.
local function playerFromHit(hit)
    if not hit.name and not hit.guid then return nil end
    if hit.guid and (not isPlayerGUID(hit.guid) or hit.guid == Str((Try(UnitGUID, "player")))) then return nil end

    local info = hit.guid and readGUID(hit.guid);
    local name, surname = ns.ReadName(hit.name);
    if info then
        info.surname = info.surname or surname;
    else
        if not name then return nil end
        info = { name = name, surname = surname, guid = hit.guid };
        -- Without an id, only a name we have seen on a player counts: it could be a creature.
        if not hit.guid and not seen[seenKey(info)] then return nil end
    end

    return info and ns:Enrich(info);
end

-- Works out who to ask about, most likely first.
local function findSuspects(hits, targeters, zone)
    local suspects, have = {}, {};

    local function add(info, role, killer)
        local key = seenKey(info);
        if have[key] then return end
        have[key] = true;
        suspects[#suspects + 1] = { info = info, role = role, killer = killer, zone = zone };
    end

    for i, hit in ipairs(hits or {}) do
        local info = playerFromHit(hit);
        if info then add(info, i == 1 and "blow" or "hit", i == 1) end
    end

    -- Those who only targeted you matter when the game couldn't name a player who killed you, such as
    -- when a pet did it. Without any player among the hits, a mob killing you is not a gank.
    local sure = suspects[1] and suspects[1].killer;
    local mobKill = hits and hits[1].guid and not isPlayerGUID(hits[1].guid) and hits[1].guid:sub(1, 4) ~= "Pet-";
    if not sure and not (mobKill and #suspects == 0) then
        for _, info in ipairs(targeters) do add(info, "target", false) end
    end

    return suspects;
end

local function handleDeath(hits, targeters, zone)
    local suspects = findSuspects(hits, targeters, zone);
    local ask = {};

    for _, suspect in ipairs(suspects) do
        local entry = ns:Find(suspect.info.name, suspect.info.surname);

        if entry then
            ns:UpdateSeen(suspect.info);
            if suspect.killer then
                ns:CountKill(entry, zone);
                ns.Say(("|c%s%s|r killed you again (%d so far)."):format(
                    ns.ClassHex(entry.class), ns.DisplayName(entry), entry.kills));
            end
        elseif ns.settings.onDeath == "add" and suspect.killer then
            entry = ns:Add(suspect.info);
            ns:CountKill(entry, zone);
            ns.Say(("|c%s%s|r killed you and is now on your list. %s"):format(
                ns.ClassHex(entry.class), ns.DisplayName(entry), ns.Describe(entry)));
        else
            ask[#ask + 1] = suspect;
        end
    end

    -- Once the killer is dealt with, don't ask about everyone else who was there.
    local killerDone = suspects[1] and suspects[1].killer and (not ask[1] or not ask[1].killer);
    if #ask > 0 and not killerDone then
        ns:ShowPrompt(ask);
        -- The server can take a moment to send someone's class and race.
        C_Timer.After(1, function() ns:RefreshPrompt() end);
        C_Timer.After(3, function() ns:RefreshPrompt() end);
    end
end

local deaths = 0;

ns.On("PLAYER_DEAD", function()
    if ns.settings.onDeath == "off" then return end
    local _, instance = Try(IsInInstance);
    if (instance == "pvp" or instance == "arena") and not ns.settings.battlegrounds then return end

    -- Look around now: the killer may be gone in a second.
    Try(scan);
    local now, recent = GetTime(), {};
    for _, record in pairs(seen) do
        if record.targetedMe and now - record.targetedMe <= TARGETING_WINDOW then recent[#recent + 1] = record end
    end
    table.sort(recent, function(a, b) return a.targetedMe > b.targetedMe end);
    local targeters = {};
    for i, record in ipairs(recent) do targeters[i] = CopyTable(record.info) end

    local zone = Str((Try(GetRealZoneText)));
    deaths = deaths + 1;
    local death, tries = deaths, 0;

    -- The recap can arrive a little after the death.
    local function attempt()
        if death ~= deaths then return end
        tries = tries + 1;
        local hits = readRecap();
        if hits or tries >= 10 then
            handleDeath(hits, targeters, zone);
        else
            C_Timer.After(0.5, attempt);
        end
    end
    C_Timer.After(0.3, attempt);
end);

-- ---------------------------------------------------------------------------
-- Tooltip line
-- ---------------------------------------------------------------------------

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
        if tooltip ~= GameTooltip or not ns.db then return end
        local info = readUnit("mouseover");
        if not info then return end

        local about = ns:Find(info.name, info.surname, "notes");
        if about then
            local bad = ns.ReasonKind(about.reason) == "bad";
            tooltip:AddLine(ns.ReasonText(about.reason) or "You have a note on them", bad and 1 or 0.2, bad and 0.5 or 1, bad and 0.25 or 0.6);
            if about.note then tooltip:AddLine(about.note, 0.8, 0.8, 0.8, true) end
        end

        local entry = ns:Find(info.name, info.surname);
        if not entry then return end

        local kills = entry.kills or 0;
        tooltip:AddLine("Kill on Sight" .. (kills > 0 and ("  (killed you %d time%s)"):format(kills, kills == 1 and "" or "s") or ""), 1, 0.5, 0.25);
        if entry.note then tooltip:AddLine(entry.note, 0.8, 0.8, 0.8, true) end
    end);
end
