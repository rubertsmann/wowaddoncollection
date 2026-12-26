-- The names players see: AzeCaught (the addon and its companion game), Companion Survivor and Companion Surfer. Ids keep
-- their old words (saved data, messages, frames, key bindings), so only shown text is checked, never identifiers.

local function slurp(path)
    local handle = assert(io.open(path, "rb"), path)
    local text = handle:read("*a"); handle:close()
    return (text:gsub("\r\n", "\n"))
end

-- the addon's own shipped files; the change log keeps the names each version had
local function sourceFiles()
    local files = {}
    for line in (slurp("GuildGames.toc") .. "\n"):gmatch("([^\n]*)\n") do
        local path = line:match("^(%S+%.lua)%s*$")
        path = path and path:gsub("\\", "/")
        if path and not path:find("^Libs/") and path ~= "Core/Data/ChangeLog.lua" then files[#files + 1] = path end
    end
    return files
end

-- strings with the word GuildGames that players do not read as the addon's name
local INTERNAL = { ["GuildGames"] = true, ["GuildGamesDev"] = true, ["GuildGamesProbeTip"] = true, ["GuildGamesProbeTipTextLeft"] = true }

-- What is wrong with a shown text, nil when it uses today's names.
---@param text string
---@return string|nil
local function oldName(text)
    if text:find("AZEcaught", 1, true) then return "AZEcaught" end
    if text:lower():find("aze[ _%-]?catch") then return "AzeCatch" end
    if text:find("GuildGames", 1, true) or text:find("Guild Games", 1, true) then return "GuildGames" end
    if text:find("Überleben", 1, true) then return "Überleben" end
    local rest = text:gsub("Companion[ %-]Survivor", ""):gsub("Survivor[ %-]Bomb", "")
    if rest:lower():find("survivor", 1, true) then return "Survivor without Companion" end
end

return {
    ["names: the check itself finds every old name and accepts the new ones"] = function(harness)
        for _, text in ipairs({ "Open AZEcaught", "AzeCatch", "aze-catch", "a newer GuildGames", "Survivor", "Survivor Dash", "coins, survivor",
            "Überleben-Lauf", "Companion Survivor and Survivor Dash" }) do harness.truthy(oldName(text), text) end
        for _, text in ipairs({ "AzeCaught > Arena", "Companion Survivor", "Companion-Survivor-Lauf", "Companion Surfer", "Survivor Bomb",
            "Survivor-Bombe", "Companion Dash" }) do harness.equal(oldName(text), nil, text) end
    end,

    ["names: every translated text uses the new names, in English and German"] = function(harness)
        local addon, found, count = harness.addon(), {}, 0
        local function check(text, where)
            count = count + 1
            local problem = oldName(text)
            if problem then found[#found + 1] = where .. " [" .. problem .. "] " .. text end
        end
        for _, path in ipairs(sourceFiles()) do
            for key in slurp(path):gmatch('%f[%w_]Text%["(.-)"%]') do check(key, path) end
        end
        for key, translation in pairs(addon.Locale.strings.deDE) do check(key, "deDE key"); check(translation, "deDE") end
        for _, board in ipairs(addon.Boards.LIST) do check(board.name, "Boards") end
        for _, game in ipairs(addon.Model.CAPPED_GAMES) do check(game.name, "CAPPED_GAMES") end
        harness.truthy(count > 1000, "found too few texts: the pattern is broken")
        table.sort(found)
        harness.equal(#found, 0, table.concat(found, "\n     "))
    end,

    ["names: no other string in the source carries an old product name"] = function(harness)
        local found = {}
        for _, path in ipairs(sourceFiles()) do
            for line in (slurp(path) .. "\n"):gmatch("([^\n]*)\n") do
                if not line:find("^%s*%-%-") then
                    for text in line:gmatch('"([^"]*)"') do
                        local old = text:find("AZEcaught", 1, true) or text:find("Survivor Dash", 1, true)
                            or (text:find("GuildGames", 1, true) and not INTERNAL[text] and not text:find("GuildGames-Dev.toc", 1, true)
                                and path ~= "UI/TestChecks.lua")   -- the check texts name the saved data file and the dev folder
                        if old then found[#found + 1] = path .. ": " .. text end
                    end
                end
            end
        end
        harness.equal(#found, 0, table.concat(found, "\n     "))
    end,

    ["names: the addon list says AzeCaught; the saved data keeps its name"] = function(harness)
        local toc = slurp("GuildGames.toc")
        harness.equal(toc:match("\n## Title: ([^\n]+)"), "AzeCaught")
        harness.equal(toc:match("\n## SavedVariables: ([^\n]+)"), "GuildGamesDB")
        harness.equal(oldName(toc:match("\n## Notes: ([^\n]+)")), nil)
    end,

    ["names: ids of boards and games are not renamed"] = function(harness)
        local addon, ids = harness.addon(), {}
        for _, board in ipairs(addon.Boards.LIST) do ids[board.id] = board.name end
        harness.equal(ids.survivor, "Companion Survivor"); harness.equal(ids.subway, "Companion Surfer")
        harness.truthy(addon.Games.KINDS.survivor); harness.equal(addon.Model.CAPPED_GAMES[2].key, "dash")
    end,
}
