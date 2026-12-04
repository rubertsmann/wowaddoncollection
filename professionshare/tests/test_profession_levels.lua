-- Misc Items, Professions mode: every member's professions with their skill (Model rows, filter choices, the column table).
local BIG = 1700000000

local function character(name, professions, level)
    return { name = name, class = "MAGE", level = level or 60, rev = BIG, professions = professions }
end

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    local chars = addon.Store.db.chars
    chars["Me-R"] = character("Me-R", {
        Cooking = { name = "Cooking", id = 185, rank = 225, max = 300, recipes = { [1] = true, [2] = true } },
        Tailoring = { name = "Tailoring", id = 197, rank = 300, max = 300, recipes = { [3] = true } },
    })
    chars["Anna-R"] = character("Anna-R", {
        Kochkunst = { name = "Kochkunst", id = 185, rank = 300, max = 300, recipes = {} },
    }, 42)
    chars["Ben-R"] = character("Ben-R", {
        Tailoring = { name = "Tailoring", rank = 150, max = 225, recipes = { [3] = true, [4] = true, [5] = true } },
    })
    return addon
end

local function byKey(rows)
    local out, count = {}, 0
    for _, row in ipairs(rows) do out[row.key] = row; count = count + 1 end
    return out, count
end

return {
    ["profession levels: one row per member and profession, rank, max, recipe count, level"] = function(harness)
        local addon = fresh(harness)
        local rows, count = byKey(addon.Model.BuildProfessionLevelRows(addon.Store, { me = "Me-R" }))
        harness.equal(count, 4)
        local mine = rows["Me-R#185"]
        harness.equal(mine.playerName, addon.Utility.Escape(addon.Utility.ShortName("Me-R") or "Me-R")); harness.equal(mine.profession, "Cooking")
        harness.equal(mine.rank, 225); harness.equal(mine.max, 300); harness.equal(mine.recipeCount, 2)
        harness.equal(mine.level, 60); harness.truthy(mine.mine)
        harness.equal(rows["Anna-R#185"].profession, "Cooking", "a German name key: same profession, viewer's language")
        harness.equal(rows["Anna-R#185"].level, 42); harness.equal(rows["Anna-R#185"].mine, false)
        harness.equal(rows["Ben-R#197"].recipeCount, 3, "no id stored: the name finds the skill line")
    end,

    ["profession levels: player and profession filters combine, empty means everything"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local _, all = byKey(Model.BuildProfessionLevelRows(addon.Store, { me = "Me-R", players = {}, professions = {} }))
        harness.equal(all, 4)
        local _, cooking = byKey(Model.BuildProfessionLevelRows(addon.Store, { professions = { [185] = true } }))
        harness.equal(cooking, 2)
        local rows, both = byKey(Model.BuildProfessionLevelRows(addon.Store,
            { players = { ["Me-R"] = true, ["Ben-R"] = true }, professions = { [197] = true } }))
        harness.equal(both, 2); harness.truthy(rows["Me-R#197"]); harness.truthy(rows["Ben-R#197"])
        local _, twoPlayers = byKey(Model.BuildProfessionLevelRows(addon.Store, { players = { ["Me-R"] = true, ["Anna-R"] = true } }))
        harness.equal(twoPlayers, 3)
    end,

    ["profession levels: a filter on a player or profession nobody has any more does not hide everything"] = function(harness)
        local addon = fresh(harness)
        local _, count = byKey(addon.Model.BuildProfessionLevelRows(addon.Store,
            { players = { ["Gone-R"] = true }, professions = { [171] = true } }))
        harness.equal(count, 4)
        local _, stillFiltered = byKey(addon.Model.BuildProfessionLevelRows(addon.Store,
            { players = { ["Gone-R"] = true, ["Anna-R"] = true } }))
        harness.equal(stillFiltered, 1, "the stale key is ignored, the live one still filters")
    end,

    ["profession levels: search words match player and profession"] = function(harness)
        local addon = fresh(harness)
        local _, count = byKey(addon.Model.BuildProfessionLevelRows(addon.Store, { text = "tailor ben" }))
        harness.equal(count, 1)
        local _, none = byKey(addon.Model.BuildProfessionLevelRows(addon.Store, { text = "alchemy" }))
        harness.equal(none, 0)
    end,

    ["profession levels: peer names are escaped, a record without ranks or professions does not fail"] = function(harness)
        local addon = fresh(harness)
        local chars = addon.Store.db.chars
        chars["Ev|cffff0000il-R"] = character("Ev|cffff0000il-R", { Fishing = { name = "Fishing", recipes = {} } })
        chars["Empty-R"] = { name = "Empty-R", rev = BIG }
        local rows = addon.Model.BuildProfessionLevelRows(addon.Store, {})
        local evil
        for _, row in ipairs(rows) do if row.who == "Ev|cffff0000il-R" then evil = row end end
        harness.truthy(evil)
        harness.truthy(evil.playerName:find("||cff", 1, true), "the colour code is escaped")
        harness.equal(evil.playerName, addon.Utility.Escape(addon.Utility.ShortName(evil.who) or evil.who))
        harness.equal(evil.rank, 0); harness.equal(evil.max, 0); harness.equal(evil.recipeCount, 0)
    end,

    ["profession levels: filter choices list players and canonical professions once, sorted by name"] = function(harness)
        local addon = fresh(harness)
        local choices = addon.Model.ProfessionLevelChoices(addon.Store)
        harness.equal(#choices.players, 3)
        harness.equal(choices.players[1].name, addon.Utility.ShortName("Anna-R") or "Anna-R"); harness.equal(choices.players[1].key, "Anna-R")
        harness.equal(#choices.professions, 2, "Cooking and Kochkunst are one profession")
        harness.equal(choices.professions[1].name, "Cooking"); harness.equal(choices.professions[1].key, 185)
        harness.equal(choices.professions[1].count, 2)
        harness.equal(choices.professions[2].key, 197)
    end,

    ["profession levels: the Misc mode, its columns and default sort (skill, highest first)"] = function(harness)
        local addon = fresh(harness)
        local MiscTables = addon.MiscTables
        local settings = {}
        MiscTables.SetMode(settings, "professions")
        harness.equal(MiscTables.GetMode(settings), "professions")
        harness.equal(MiscTables.ModeLabel("professions"), "Professions")
        local columnTable = MiscTables.Table("professions")
        harness.truthy(columnTable ~= MiscTables.Table("offers"))
        local rows = addon.Model.BuildProfessionLevelRows(addon.Store, {})
        columnTable.Sort(rows, columnTable.GetSort(settings))
        harness.equal(rows[1].rank, 300); harness.equal(rows[#rows].rank, 150)
        harness.equal(columnTable.ColumnShown(settings, "level"), false, "character level is optional, hidden by default")
        harness.equal(columnTable.ColumnShown(settings, "rank"), true)
        columnTable.ClickHeader(settings, "profession")
        columnTable.Sort(rows, columnTable.GetSort(settings))
        harness.equal(rows[1].profession, "Cooking")
    end,
}
