local _, ns = ...

-- /jtsnotes and /kos, the key bindings and the addon menu by the minimap.

function JTS_PlayerNotes_Toggle() ns:ToggleWindow() end

function JTS_PlayerNotes_AddTarget()
    local info = ns:ReadTarget();
    if not info then return ns.Say("target a player first.") end

    local entry, isNew = ns:Add(info);
    ns.Say(("|c%s%s|r %s"):format(ns.ClassHex(entry.class), ns.DisplayName(entry),
        isNew and "is now on your Kill on Sight list." or "was already on your Kill on Sight list. Details updated."));
end

function JTS_PlayerNotes_NoteTarget()
    local info = ns:ReadTarget();
    if not info then return ns.Say("target a player first.") end
    ns:WriteNote(info);
end

-- Shows the window you get when someone kills you, with made-up players.
local function test()
    ns:ShowPrompt({
        { test = true, role = "blow", killer = true, zone = "Stranglethorn Vale",
          info = { name = "Ganker", surname = "Example", level = 60, class = "ROGUE", race = "Scourge", guild = "Example Guild" } },
        { test = true, role = "hit", killer = false,
          info = { name = "Helper", surname = "Example", level = 58, class = "MAGE", race = "Troll", guild = "Example Guild" } },
    });
end

local HELP = {
    "|cffffffff/jtsnotes|r  open or close the window",
    "|cffffffff/jtsnotes note First Last|r  write a note on someone, or |cffffffffnote target|r",
    "|cffffffff/jtsnotes kos First Last|r  add someone to Kill on Sight, or |cffffffffkos target|r",
    "|cffffffff/jtsnotes remove First Last|r  take someone off Kill on Sight",
    "|cffffffff/jtsnotes export|r, |cffffffffimport|r, |cffffffffsettings|r  open that page",
    "|cffffffff/jtsnotes test|r  show the window you get when someone kills you",
    "|cffffffff/kos|r  open Kill on Sight. |cffffffff/kos First Last|r and |cffffffff/kos target|r add to it",
};

-- "first last" -> First, Last, or nothing after saying what is wrong.
local function readFullName(text)
    local name, surname = ns.SplitName(text);
    if ns.ValidName(name) and ns.ValidName(surname) then return ns.FixCase(name), ns.FixCase(surname) end
    ns.Say("type the first and last name, like: First Last");
end

local function addToKillOnSight(text)
    if text:lower() == "target" then return JTS_PlayerNotes_AddTarget() end
    local name, surname = readFullName(text);
    if not name then return end
    local entry, isNew = ns:Add({ name = name, surname = surname });
    ns.Say(ns.DisplayName(entry) .. (isNew and " is now on your Kill on Sight list." or " was already on your Kill on Sight list."));
end

SLASH_JTS_PLAYERNOTES1 = "/jtsnotes";
SlashCmdList.JTS_PLAYERNOTES = function(message)
    local command, rest = ns.Trim(message):match("^(%S*)%s*(.-)$");
    command = command:lower();

    if command == "" then
        ns:ToggleWindow();
    elseif command == "kos" then
        if rest == "" then ns:ShowList("players") else addToKillOnSight(rest) end
    elseif command == "note" then
        if rest == "" then return ns:ShowList("notes") end
        if rest:lower() == "target" then return JTS_PlayerNotes_NoteTarget() end
        local name, surname = readFullName(rest);
        if name then ns:WriteNote({ name = name, surname = surname }) end
    elseif command == "remove" then
        local name, surname = readFullName(rest);
        if not name then return end
        local entry = ns:Find(name, surname);
        if entry then ns:Remove(entry) end
        ns.Say(name .. " " .. surname .. (entry and " is off your Kill on Sight list." or " isn't on your Kill on Sight list."));
    elseif command == "export" or command == "import" or command == "settings" then
        ns:OpenPage(command);
    elseif command == "test" then
        test();
    else
        for _, line in ipairs(HELP) do print(line) end
    end
end;

SLASH_JTS_PLAYERNOTES_KOS1 = "/kos";
SlashCmdList.JTS_PLAYERNOTES_KOS = function(message)
    message = ns.Trim(message);
    if message == "" then ns:ShowList("players") else addToKillOnSight(message) end
end;
