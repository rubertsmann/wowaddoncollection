-- GuildGames' own code syncs only on GUILD: no addon whisper is sent or handled, and no whisper-only part of the library
-- (asked names, realm copies, offline drops) is reached. The library keeps those for addons without guildOnly; this scan
-- covers the addon's own files only (not Libs/).
local FORBIDDEN = { '"WHISPER"', "RecipientOffline", "DropWhispersTo", "RecordUnderAskedName", "AskNames", "peerRealm",
    'via = "GUILD"', "whisperedAt" }

-- Words that describe the sync as whispering (comments and locale strings); the player's own chat whispers do not use them.
local SYNC_WHISPER_PHRASES = { "via=", "sync whisper", "addon whisper", "by whisper", "over whisper", "via whisper",
    "whispered answer", "whisper answer", "whispers the answer", "whisper fallback", "asked name", "realm copy" }

-- Duels with players outside the guild have their own channel, which does use addon whispers: only these files may name
-- them. The guild channel stays as it is (the tests below).
local OUTSIDE_FILES = { ["Core/Net/OutsideChannel.lua"] = true, ["UI/DuelDev.lua"] = true,
    ["UI/SelfTest.lua"] = true }   -- the last two: dev probes
local WHISPER_TARGET_FILES = { ["Core/Net/OutsideChannel.lua"] = true, ["Core/Game/Api.lua"] = true, ["UI/DuelDev.lua"] = true,
    ["UI/SelfTest.lua"] = true }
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
    ["no sync whispers: the addon's own files never name a whisper channel or a whisper-only library part"] = function(harness)
        local files = addonFiles()
        harness.truthy(#files > 20, "found only " .. #files .. " files")
        local findings = {}
        for _, path in ipairs(files) do
            local handle = assert(io.open(path, "rb"))
            local source = handle:read("*a"); handle:close()
            for _, word in ipairs(FORBIDDEN) do
                if source:find(word, 1, true) and not (word == '"WHISPER"' and OUTSIDE_FILES[path]) then findings[#findings + 1] = path .. ": " .. word end
            end
        end
        harness.equal(#findings, 0, table.concat(findings, "; "))
    end,

    ["no sync whispers: no comment or locale string describes sync by whisper, no code calls Utility.WhisperTarget"] = function(harness)
        local findings = {}
        for _, path in ipairs(addonFiles()) do
            local handle = assert(io.open(path, "rb"))
            local source = handle:read("*a"); handle:close()
            if source:find("Utility.WhisperTarget", 1, true) and not WHISPER_TARGET_FILES[path] then findings[#findings + 1] = path .. ": Utility.WhisperTarget" end
            local texts = {}
            for line in source:gmatch("[^\n]+") do texts[#texts + 1] = line:match("%-%-(.*)$") end
            if path:match("^Locales/") then
                for text in source:gmatch('"([^"\n]*)"') do texts[#texts + 1] = text end
            end
            for _, text in ipairs(texts) do
                local lower = text:lower()
                for _, phrase in ipairs(SYNC_WHISPER_PHRASES) do
                    if lower:find(phrase, 1, true) and not (OUTSIDE_FILES[path] and (phrase == "addon whisper" or phrase == "by whisper")) then findings[#findings + 1] = path .. ": " .. phrase end
                end
            end
        end
        harness.equal(#findings, 0, table.concat(findings, "; "))
    end,
    ["no sync whispers: the channel and the engine are built guild-only"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Communication.options.guildOnly, true)
        local sync = addon.Sync.New({ send = function() end, now = function() return 1 end, random = function() return 0 end,
            me = "A-R", onChange = function() end })
        harness.equal(sync.environment.guildOnly, true)
    end,

    ["no sync whispers: a WHISPER from a guild member is rejected, GUILD is accepted"] = function(harness)
        local addon = harness.addon()
        local roster = { ["B-R"] = true }
        local accepted, reason = addon.Guard.Accept("WHISPER", "B-R", roster, addon.Communication.options.guildOnly)
        harness.equal(accepted, false); harness.equal(reason, "whisper")
        harness.equal((addon.Guard.Accept("GUILD", "B-R", roster, true)), true)
    end,

    ["no sync whispers: a 1.x peer cannot sync with protocol 2 (both sides get the update notice)"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.PROTOCOL_MAJOR, 2)
        addon.PROTOCOL_MAJOR, addon.PROTOCOL = 1, 1
        local olderWire = addon.Codec.Encode({ t = "HELLO", rev = 0 })
        addon.PROTOCOL_MAJOR, addon.PROTOCOL = 2, 2
        harness.equal((addon.Codec.Decode(olderWire)), nil, "a 1.x message is refused")
        harness.truthy(addon.Codec.Decode(addon.Codec.Encode({ t = "HELLO", rev = 0 })), "a 2.x message is read")
        harness.equal(addon.Codec.Compatibility(1, 10), "older")
        harness.equal(addon.Codec.Compatibility(3, 0), "newer")
    end,
}
