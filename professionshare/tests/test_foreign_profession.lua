-- A profession window can show another player's professions (chat link, guild member) or an NPC's: nothing in it is mine.
local GLOBALS = { "C_TradeSkillUI", "GetProfessions", "GetProfessionInfo", "GetNumTradeSkills", "GetTradeSkillLine",
    "GetTradeSkillInfo", "GetTradeSkillRecipeLink", "GetTradeSkillNumReagents", "GetTradeSkillCooldown",
    "IsTradeSkillLinked", "IsTradeSkillGuild", "UnitName", "UnitClass", "UnitLevel" }

local MY_PROFESSIONS = { { "Leatherworking", 250, 300, 165 }, { "Skinning", 300, 300, 393 } }

-- window: { name, rank, max, recipes = { recipe ids }, flag = the C_TradeSkillUI function that answers true }
local function openWindow(window)
    C_TradeSkillUI = {
        GetAllRecipeIDs = function() return window.recipes end,
        GetTradeSkillLine = function() return 1, window.name, window.rank, window.max end,
        GetRecipeInfo = function(recipeID) return { learned = true, name = "recipe " .. recipeID } end,
        GetRecipeCooldown = function() return 500 end,
    }
    if window.flag then C_TradeSkillUI[window.flag] = function() return true end end
end

local function withScanner(harness, fn)
    local saved = {}
    for _, name in ipairs(GLOBALS) do saved[name] = _G[name]; _G[name] = nil end
    local ok, errorMessage = pcall(function()
        local addon = harness.addon()
        assert(loadfile("Core/Game/Api.lua"))("ProfessionShare", addon)
        assert(loadfile("Core/Data/Scanner.lua"))("ProfessionShare", addon)
        addon.Api.GetPlayerInformation = function() return { name = "Me", class = "SHAMAN", level = 60 } end
        GetProfessions = function() return 1, 2 end
        GetProfessionInfo = function(index)
            local profession = MY_PROFESSIONS[index]
            return profession[1], 1, profession[2], profession[3], 0, 0, profession[4]
        end
        addon.Api.open.tradeskill = true
        openWindow({ name = "Leatherworking", rank = 250, max = 300, recipes = { 11, 12 } })
        addon.Scanner.Refresh(1000)
        fn(addon, function() return addon.Store.GetCharacter("Me") end)
    end)
    for _, name in ipairs(GLOBALS) do _G[name] = saved[name] end
    if not ok then error(errorMessage, 0) end
end

-- a record as an older version stored it after its owner looked at someone else's Enchanting
local function pollutedRecord()
    return { name = "Me", class = "SHAMAN", level = 60, rev = 900, professions = {
        Leatherworking = { name = "Leatherworking", id = 165, loc = "enUS", rank = 250, max = 300, recipes = { [11] = true } },
        Enchanting = { name = "Enchanting", loc = "enUS", rank = 300, max = 300, recipes = { [21] = true, [22] = true } } } }
end

local FOREIGN_FLAGS = { "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }

return {
    ["foreign profession: my own window is still scanned"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            local leatherworking = myRecord().professions.Leatherworking
            harness.truthy(leatherworking.recipes[11] and leatherworking.recipes[12])
            harness.equal(leatherworking.id, 165)
            harness.equal(addon.Api.OpenWindowHasRecipe(11), true)
            harness.equal(#addon.Api.OpenWindowCooldownRecipes(), 2)
        end)
    end,

    ["foreign profession: another player's profession is not added to my record"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            for _, flag in ipairs(FOREIGN_FLAGS) do
                openWindow({ name = "Enchanting", rank = 300, max = 300, recipes = { 21, 22, 23 }, flag = flag })
                harness.equal(addon.Scanner.Refresh(2000), false, flag .. ": my record must not change")
                harness.equal(myRecord().professions.Enchanting, nil, flag)
            end
        end)
    end,

    ["foreign profession: another player's window of a profession I have keeps my recipes and rank"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            for _, flag in ipairs(FOREIGN_FLAGS) do
                openWindow({ name = "Leatherworking", rank = 300, max = 300, recipes = { 12, 13 }, flag = flag })
                harness.equal(addon.Scanner.Refresh(2000), false, flag .. ": my record must not change")
                local leatherworking = myRecord().professions.Leatherworking
                harness.truthy(leatherworking.recipes[11], flag .. ": my recipe was lost")
                harness.equal(leatherworking.recipes[13], nil, flag); harness.equal(leatherworking.rank, 250)
            end
        end)
    end,

    ["foreign profession: a window of a profession I do not have is refused without any ownership function"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            openWindow({ name = "Enchanting", rank = 300, max = 300, recipes = { 21, 22, 23 } })
            harness.equal(addon.Scanner.Refresh(2000), false)
            harness.equal(myRecord().professions.Enchanting, nil)
        end)
    end,

    ["foreign profession: a record that already holds a foreign profession is cleaned by the next scan"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            local record = addon.Utility.DeepCopy(myRecord())
            record.professions.Enchanting = { name = "Enchanting", rank = 300, max = 300, loc = "enUS", recipes = { [21] = true } }
            record.rev = 1500
            addon.Store.PutCharacter(record)
            openWindow({ name = "Enchanting", rank = 300, max = 300, recipes = { 21 }, flag = "IsTradeSkillLinked" })
            harness.equal(addon.Scanner.Refresh(2000), true, "the cleaned record is sent to the guild")
            harness.equal(myRecord().professions.Enchanting, nil)
            harness.truthy(myRecord().professions.Leatherworking.recipes[11])
        end)
    end,

    ["foreign profession: no craft button and no cooldown readings from another player's window"] = function(harness)
        withScanner(harness, function(addon)
            openWindow({ name = "Leatherworking", rank = 300, max = 300, recipes = { 11, 12 }, flag = "IsTradeSkillLinked" })
            harness.equal(addon.Api.OpenWindowHasRecipe(11), false)
            harness.equal(#addon.Api.OpenWindowCooldownRecipes(), 0)
        end)
    end,

    ["foreign profession: /psd owner tells my window from another player's"] = function(harness)
        withScanner(harness, function(addon)
            addon.IS_DEVELOPMENT_BUILD = true
            assert(loadfile("UI/DevProbe.lua"))("ProfessionShare", addon)
            local lines
            addon.Print = function(line) lines[#lines + 1] = line end
            local function run() lines = {}; addon.SlashCommands.owner(); return table.concat(lines, "\n") end

            harness.truthy(run():find("treated as MINE, 2 recipes", 1, true))
            openWindow({ name = "Leatherworking", rank = 300, max = 300, recipes = { 12, 13, 14 }, flag = "IsTradeSkillLinked" })
            local output = run()
            harness.truthy(output:find("someone else's window", 1, true))
            harness.truthy(output:find("stored after: 250/300, 2 recipes (unchanged)", 1, true))
            addon.Api.open.tradeskill = false
            harness.truthy(run():find("no profession window open", 1, true))
        end)
    end,

    ["foreign profession: a received record loses the profession without a skill line id, the rest stays"] = function(harness)
        local addon = harness.addon()
        local clean, skipped = addon.Store.SanitizeCharacter(pollutedRecord())
        harness.equal(clean.professions.Enchanting, nil)
        harness.truthy(clean.professions.Leatherworking.recipes[11])
        harness.equal(clean.rev, 900, "a received record keeps its revision")
        harness.equal(skipped, 1)
    end,

    ["foreign profession: a record without any skill line id is kept (nothing to compare with)"] = function(harness)
        local addon = harness.addon()
        local record = pollutedRecord()
        record.professions.Leatherworking.id = nil
        local clean, skipped = addon.Store.SanitizeCharacter(record)
        harness.truthy(clean.professions.Leatherworking and clean.professions.Enchanting)
        harness.equal(skipped, 0)
    end,

    ["foreign profession: saved data is cleaned on load, once, with a newer revision so the guild gets the correction"] = function(harness)
        local addon = harness.addon()
        local saved = { schema = addon.Store.SCHEMA, chars = { Me = pollutedRecord() } }
        addon.Store.Init(saved)
        local record = addon.Store.GetCharacter("Me")
        harness.equal(record.professions.Enchanting, nil)
        harness.truthy(record.professions.Leatherworking.recipes[11])
        harness.equal(record.rev, 901)
        addon.Store.Init(addon.Store.db)
        harness.equal(addon.Store.GetCharacter("Me").rev, 901, "a clean record keeps its revision")
    end,

    ["books: clear empties only my recipe lists under a newer revision, my open window fills them again"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            addon.Store.PutCharacter(harness.character("Other", 5, { 1, 2 }))
            local before = myRecord().rev
            harness.equal(addon.Scanner.RenewMyRecord(before, true), true)
            local record = myRecord()
            harness.equal(record.rev, before + 1)
            harness.equal(next(record.professions.Leatherworking.recipes), nil)
            harness.equal(record.professions.Leatherworking.rank, 250); harness.equal(record.professions.Leatherworking.id, 165)
            harness.truthy(addon.Store.GetCharacter("Other").professions.Cooking.recipes[1], "other players' data stays")
            harness.equal(addon.Scanner.Refresh(3000), true)
            harness.truthy(myRecord().professions.Leatherworking.recipes[11])
        end)
    end,

    ["books: send keeps the recipes and only raises the revision; without a record nothing happens"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            harness.equal(addon.Scanner.RenewMyRecord(5000, false), true)
            harness.equal(myRecord().rev, 5000)
            harness.truthy(myRecord().professions.Leatherworking.recipes[11])
            addon.Store.db.me = "Nobody"
            harness.equal(addon.Scanner.RenewMyRecord(6000, true), false)
        end)
    end,

    ["books reset: my lists are emptied once, listed until opened, and never reset again"] = function(harness)
        withScanner(harness, function(addon, myRecord)
            addon.Store.PutCharacter(harness.character("Other", 5, { 1, 2 }))
            local before = myRecord().rev
            addon.Api.open.tradeskill = false
            C_TradeSkillUI = nil
            harness.equal(addon.Scanner.ResetBooksOnce(2000), true)
            harness.truthy(myRecord().rev > before)
            harness.equal(next(myRecord().professions.Leatherworking.recipes), nil)
            harness.truthy(addon.Store.GetCharacter("Other").professions.Cooking.recipes[1], "other players' data stays")
            addon.Scanner.Refresh(2001)
            harness.equal(table.concat(addon.Scanner.UnreadBooks(), ","), "Leatherworking", "Skinning had no recipes before")

            addon.Store.Init(addon.Store.db)   -- the next login: still listed, not reset again
            harness.equal(addon.Scanner.ResetBooksOnce(2500), false)
            harness.equal(#addon.Scanner.UnreadBooks(), 1)

            openWindow({ name = "Leatherworking", rank = 250, max = 300, recipes = { 11, 12 } })
            addon.Scanner.Refresh(3000)
            harness.equal(#addon.Scanner.UnreadBooks(), 0)
            harness.equal(addon.Scanner.ResetBooksOnce(4000), false)
            harness.truthy(myRecord().professions.Leatherworking.recipes[11])
        end)
    end,

    ["books reset: a character without a record has nothing to reset, now or after its first scan"] = function(harness)
        withScanner(harness, function(addon)
            addon.Store.db.me = "New Alt"
            harness.equal(addon.Scanner.ResetBooksOnce(2000), false)
            addon.Store.PutCharacter(harness.character("New Alt", 2100, { 1 }))
            harness.equal(addon.Scanner.ResetBooksOnce(2200), false)
            harness.truthy(addon.Store.GetCharacter("New Alt").professions.Cooking.recipes[1])
        end)
    end,
}
