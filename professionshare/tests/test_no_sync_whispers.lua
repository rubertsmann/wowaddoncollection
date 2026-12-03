-- ProfessionShare's own code syncs only on GUILD: no addon whisper is sent or handled, and no whisper-only part of the
-- library (asked names, realm copies, offline drops) is reached. The library keeps those for addons without guildOnly;
-- this scan covers the addon's own files only (not Libs/). The player's own chat whispers (ChatFrame_SendTell) and mail
-- recipient names are not sync and stay.
local FORBIDDEN = { '"WHISPER"', "RecipientOffline", "DropWhispersTo", "RecordUnderAskedName", "AskNames", "peerRealm",
    'via = "GUILD"', "whisperedAt" }

---@return string[]
local function addonFiles()
    local files = {}
    local listing = io.popen('dir /s /b Core\\*.lua UI\\*.lua Locales\\*.lua 2>nul || find Core UI Locales -name "*.lua"')
    for line in listing:lines() do
        local path = line:gsub("\\", "/"):gsub("\r", "")
        local relative = path:match("(Core/.+)$") or path:match("(UI/.+)$") or path:match("(Locales/.+)$")
        if relative then files[#files + 1] = relative end
    end
    listing:close()
    return files
end

return {
    ["no sync whispers: the addon's own files never name a whisper channel or a whisper-only library part (R8)"] = function(harness)
        local files = addonFiles()
        harness.truthy(#files > 20, "found only " .. #files .. " files")
        local findings = {}
        for _, path in ipairs(files) do
            local handle = assert(io.open(path, "rb"))
            local source = handle:read("*a"); handle:close()
            for _, word in ipairs(FORBIDDEN) do
                if source:find(word, 1, true) then findings[#findings + 1] = path .. ": " .. word end
            end
        end
        harness.equal(#findings, 0, table.concat(findings, "; "))
    end,

    ["no sync whispers: the channel and the engine are built guild-only"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Communication.options.guildOnly, true)
        local sync = addon.Sync.New({ send = function() end, now = function() return 1 end, random = function() return 0 end,
            store = addon.Store, orders = addon.Orders.New(function() return 1 end, {}), me = "A-R", onChange = function() end })
        harness.equal(sync.environment.guildOnly, true)
    end,
}
