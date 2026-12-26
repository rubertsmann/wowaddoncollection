-- The quest screen read inside an instance, where the quest giver's GUID can come back as a secret string.
-- plain Lua cannot make a string match raise, so the secret GUID is a well-formed one: read by mistake, it gives an npc id
local SECRET_GUID = "Creature-0-1-2-3-9999-0000AB"
local GLOBALS = { "GetQuestID", "UnitGUID", "issecretvalue", "C_Map", "GetNumQuestRewards", "GetNumQuestChoices",
    "GetNumQuestItems", "GetQuestItemLink", "GetQuestItemInfo", "GetQuestMoneyToGet" }

---@param guids table<string, string|nil> unit -> GUID
local function questScreen(harness, guids, kind)
    local saved = {}
    for _, key in ipairs(GLOBALS) do saved[key] = _G[key] end
    local ok, result = pcall(function()
        local addon = harness.addon()
        C_Map, GetQuestItemInfo = nil, function() return "Item", 1, 3 end
        GetQuestID = function() return 20 end
        UnitGUID = function(unit) return guids[unit] end
        issecretvalue = function(value) return value == SECRET_GUID end
        GetNumQuestRewards = function() return 1 end
        GetNumQuestChoices = function() return 0 end
        GetNumQuestItems = function() return 1 end
        GetQuestMoneyToGet = function() return 50 end
        GetQuestItemLink = function() return "|Hitem:2589::|h[Linen]|h" end
        assert(loadfile("Core/Game/Api.lua"))("ProfessionShare", addon)
        return addon.Api.QuestScreen(kind)
    end)
    for _, key in ipairs(GLOBALS) do _G[key] = saved[key] end
    if not ok then error(result, 0) end
    return result
end

return {
    ["quest secrets: a hidden quest giver is left out, the rest of the screen is read"] = function(harness)
        local guids = { questnpc = SECRET_GUID, npc = SECRET_GUID }
        for _, kind in ipairs({ "detail", "complete" }) do
            local screen = questScreen(harness, guids, kind)
            harness.equal(screen.questID, 20)
            harness.equal(screen.who, nil, kind .. ": the hidden GUID is not read")
            harness.equal(screen.reward[1], 2589)
        end
        local screen = questScreen(harness, guids, "progress")
        harness.equal(screen.who, nil)
        harness.equal(screen.need[1][2], 3); harness.equal(screen.money, 50)
    end,

    ["quest secrets: a readable quest giver is still read"] = function(harness)
        harness.equal(questScreen(harness, { questnpc = "Creature-0-1-2-3-3365-0000AB" }, "detail").who.npc, 3365)
        harness.equal(questScreen(harness, { npc = "GameObject-0-1-2-3-77-0000AB" }, "detail").who.object, 77)
    end,
}
