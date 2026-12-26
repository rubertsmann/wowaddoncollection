-- RotationHelperExtreme: the slash command. Settings are loaded at login (Main.lua).
local ADDON_NAME, addon = ...

local function help()
    local slash = "/" .. addon.SLASH
    addon.Print(addon.VERSION .. (addon.IS_DEVELOPMENT_BUILD and " (dev build)" or ""))
    addon.Print(slash .. " - the rule editor (profiles, rules, conditions)")
    addon.Print(slash .. " show | hide | lock | unlock - the next-spell window")
    addon.Print(slash .. " check - live validation panel; " .. slash .. " minimap - show or hide the minimap button")
    addon.Print(slash .. " profile [name] - list or switch profiles; " .. slash .. " fights - recorded fights")
    addon.Print(slash .. " scan [from] [to] - build the spell catalogue (default ids 1-500000); " .. slash .. " find - open it")
    addon.Print(slash .. " next [0-" .. addon.Store.MAX_NEXT_COUNT .. "] - how many small icons follow the big one")
    addon.Print(slash .. " spells - the spells you know with their ids (highest rank)")
    addon.Print(slash .. " test - test mode: treat buffs as hidden outside combat too")
    addon.Print(slash .. " probe [seconds] | probe stop | report | drop - client probe")
end

local key = ADDON_NAME:upper():gsub("[^%w]", "")   -- ROTATIONHELPEREXTREME or ROTATIONHELPEREXTREMEDEV: one entry per build
_G["SLASH_" .. key .. "1"] = "/" .. addon.SLASH
SlashCmdList[key] = function(message)
    local word, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if not addon.db then addon.Print("not loaded yet"); return end
    if word == "probe" then
        rest = rest:lower()
        if rest == "stop" then addon.Probe.Stop("stopped by you")
        elseif rest == "report" then addon.Probe.Report()
        elseif rest == "drop" then addon.Probe.ShowDropBox()
        elseif rest == "" or tonumber(rest) then addon.Probe.Start(tonumber(rest))
        else help() end
    elseif word == "show" or word == "hide" then addon.Display.SetShown(word == "show")
    elseif word == "lock" or word == "unlock" then addon.Display.SetLocked(word == "lock")
    elseif word == "check" then addon.Validation.Toggle()
    elseif word == "minimap" then addon.Minimap.Toggle()
    elseif word == "profile" then
        if rest ~= "" and addon.Store.SetActive(rest) then addon.Print("profile: " .. rest)
        else addon.Print("profiles: " .. table.concat(addon.Store.ProfileNames(), ", ") .. " (active: " .. (addon.Store.Active()) .. ")") end
    elseif word == "fights" then addon.Validation.ShowFights()
    elseif word == "scan" then
        local from, to = rest:match("^(%d*)%s*(%d*)$")
        addon.Picker.Open()
        addon.Picker.Scan(tonumber(from or ""), tonumber(to or ""))
    elseif word == "find" then addon.Picker.Open()
    elseif word == "next" then
        if tonumber(rest) then addon.Display.SetNextCount(tonumber(rest)) end
        addon.Print(("up next: %d icons after the big one (0-%d)"):format(addon.Store.NextCount(), addon.Store.MAX_NEXT_COUNT))
    elseif word == "spells" then
        local spells = addon.Api.SpellbookSpells()
        local parts = {}
        for _, spell in ipairs(spells) do parts[#parts + 1] = spell.id .. " " .. spell.name end
        addon.Print(("spellbook: %d spells (highest rank): %s"):format(#spells, table.concat(parts, "; ")))
    elseif word == "test" then
        addon.Main.SetHideAuras(not addon.Main.HidesAuras())
        addon.Print("test mode (buffs treated as hidden): " .. (addon.Main.HidesAuras() and "on" or "off"))
    elseif word == "" or word == "config" or word == "edit" then addon.Editor.Toggle()
    else help() end
end
