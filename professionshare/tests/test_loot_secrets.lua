-- Api loot reads inside an instance, where unit GUIDs and names can come back as secret strings.
local GUID = "Creature-0-1-2-3-1853-0000AB"
-- plain Lua cannot make a string comparison raise, so a secret is a marked value: read correctly, it is never compared
-- and never stored
local SECRET = "\0secret"
local GLOBALS = { "GetNumLootItems", "GetLootSlotLink", "GetLootSourceInfo", "GetItemInfoInstant", "UnitGUID", "UnitName",
    "IsFishingLoot", "issecretvalue" }

-- `unitGuid` / `unitName` give what the client hands out for the target; `secretFromUnitGUID` marks the GUID string that
-- UnitGUID returns as secret (the same text as the loot source, which stays readable)
local function withLoot(harness, options, fn)
    local saved = {}
    for _, key in ipairs(GLOBALS) do saved[key] = _G[key] end
    local ok, err = pcall(function()
        local addon = harness.addon()
        local unitGuidSecret = false
        GetNumLootItems = function() return 1 end
        GetLootSlotLink = function() return "|cff1eff00|Hitem:14468::|h[Pattern]|h|r" end
        GetLootSourceInfo = function() return GUID, 1 end
        GetItemInfoInstant = function(itemID) return itemID, "", "", "", 1, addon.Offers.RECIPE_CLASS, 2 end
        IsFishingLoot = function() return false end
        UnitGUID = function(unit)
            if unit ~= "target" then return nil end
            unitGuidSecret = options.secretFromUnitGUID == true
            return options.unitGuid
        end
        UnitName = function(unit)
            options.namesRead = (options.namesRead or 0) + 1
            if unit == "target" then return options.unitName end
        end
        issecretvalue = function(value)
            if value == SECRET then return true end
            local secret = unitGuidSecret and value == GUID
            unitGuidSecret = false
            return secret
        end
        assert(loadfile("Core/Game/Api.lua"))("ProfessionShare", addon)
        fn(addon)
    end)
    for _, key in ipairs(GLOBALS) do _G[key] = saved[key] end
    if not ok then error(err, 0) end
end

return {
    ["loot secrets: a secret target GUID is not compared, the drop stays without a name"] = function(harness)
        local options = { unitGuid = GUID, secretFromUnitGUID = true, unitName = "Gandling" }
        withLoot(harness, options, function(addon)
            local looted = addon.Api.LootRecipeItems()
            harness.equal(#looted, 1)
            harness.equal(looted[1].fromID, 1853)
            harness.equal(looted[1].name, nil)
            harness.equal(options.namesRead, nil, "the name of a unit whose GUID is secret is not read")
        end)
    end,

    ["loot secrets: a secret target name is left out"] = function(harness)
        withLoot(harness, { unitGuid = GUID, unitName = SECRET }, function(addon)
            local looted = addon.Api.LootRecipeItems()
            harness.equal(#looted, 1)
            harness.equal(looted[1].name, nil)
        end)
    end,

    ["loot secrets: a secret loot source is skipped without an error"] = function(harness)
        local options = { unitGuid = GUID, unitName = "Gandling" }
        withLoot(harness, options, function(addon)
            GetLootSourceInfo = function() return SECRET, 1 end
            harness.equal(#addon.Api.LootRecipeItems(), 0)
        end)
    end,

    ["loot secrets: a readable target still names the drop"] = function(harness)
        withLoot(harness, { unitGuid = GUID, unitName = "Gandling" }, function(addon)
            harness.equal(addon.Api.LootRecipeItems()[1].name, "Gandling")
        end)
    end,
}
