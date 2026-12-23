local _, ns = ...

--[[
    Why someone has a note. An entry's reason is one of these keys (the # keeps them apart from what
    people type), or whatever you typed yourself.
]]

ns.REASONS = {
    { key = "#ninja", text = "Loot ninja", kind = "bad" },
    { key = "#needsall", text = "Needs on everything", kind = "bad" },
    { key = "#left", text = "Left mid-run", kind = "bad" },
    { key = "#afk", text = "AFK or not helping", kind = "bad" },
    { key = "#toxic", text = "Rude or toxic", kind = "bad" },
    { key = "#pulls", text = "Pulls before we're ready", kind = "bad" },
    { key = "#tactics", text = "Ignores tactics", kind = "bad" },
    { key = "#kicks", text = "Kicks people unfairly", kind = "bad" },
    { key = "#scammer", text = "Scammer", kind = "bad" },
    { key = "#great", text = "Great player", kind = "good" },
    { key = "#tank", text = "Great tank", kind = "good" },
    { key = "#healer", text = "Great healer", kind = "good" },
    { key = "#friendly", text = "Friendly and helpful", kind = "good" },
};

local byKey, byText = {}, {};
for _, reason in ipairs(ns.REASONS) do
    byKey[reason.key] = reason;
    byText[reason.text:lower()] = reason.key;
end

function ns.ReasonText(reason)
    return reason and (byKey[reason] and byKey[reason].text or reason);
end

-- "bad", "good", or nil for one you typed yourself.
function ns.ReasonKind(reason)
    return byKey[reason] and byKey[reason].kind;
end

function ns.IsOwnReason(reason) return reason ~= nil and byKey[reason] == nil end

-- From typed or imported text: a key when it is one of ours, or the text itself.
function ns.ResolveReason(text)
    text = ns.Clean(text, 60);
    return text and (byText[text:lower()] or text);
end

-- For the dropdown. "" is no reason and "own" shows the box to type your own.
function ns.ReasonItems()
    local items = { { "", "No reason" } };
    for _, kind in ipairs({ "bad", "good" }) do
        items[#items + 1] = { title = kind == "bad" and "Complaints" or "Good to have around" };
        for _, reason in ipairs(ns.REASONS) do
            if reason.kind == kind then items[#items + 1] = { reason.key, reason.text } end
        end
    end
    items[#items + 1] = { title = "Something else" };
    items[#items + 1] = { "own", "Write my own..." };
    return items;
end
