-- QuestLines: the steps of one class and faction, the shared item allow-list, an item's source (a known recipe and
-- its crafters before the scraped kind), and where a quest starts and ends.
local BIG = 1700000000
local CLASSIC_ALCHEMY = 2937
local OIL, OIL_RECIPE, DROP, VENDOR_ITEM, UNKNOWN = 13423, 17551, 22338, 12810, 99999

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    addon.QuestLineDataset = {
        version = 1,
        lines = {
            { key = "sample_line", title = { enUS = "Sample line", deDE = "Beispielreihe" }, parts = {
                { steps = {
                    { quests = { { id = 10, side = "A", class = "SHAMAN" }, { id = 11, side = "H", class = "SHAMAN" },
                        { id = 12, side = "H", class = "MAGE" } } },
                    { quests = { { id = 20 } } },
                } },
                { steps = {
                    { quests = { { id = 30, side = "H" }, { id = 31 }, { id = 32, class = "MAGE" } } },
                    { quests = { { id = 40, side = "A" } } },
                } },
            }, sets = { SHAMAN = { 500, 501 } } },
        },
        quests = {
            [11] = { side = "H", zone = 440, giver = { npc = 1, zone = 440, x = 52.4, y = 27.2 }, need = { { OIL, 10 } } },
            [20] = { zone = 139, giver = { npc = 2 }, ender = { npc = 3, zone = 2017 }, need = { { DROP, 25 }, { OIL, 1 } }, money = 400000 },
            [30] = { giver = { item = 9200 }, need = { { VENDOR_ITEM, 20 } } },
            [31] = { zone = 1537, ender = { npc = 4, zone = 1537, x = 43.4, y = 52.2 } },
        },
        sources = { [OIL] = "d", [DROP] = "d", [VENDOR_ITEM] = "v" },
    }
    return addon
end

-- the client's answers for the view: names only for some ids, quest 11 done, my counts
local function lookups(state)
    state = state or {}
    return {
        questName = function(id) return ({ [20] = "Components" })[id] end,
        questState = function(id) return (state.quests or { [11] = "done", [20] = "log" })[id] or "open" end,
        areaName = function(id) return ({ [440] = "Tanaris", [2017] = "Stratholme" })[id] end,
        creatureName = function(id) return ({ [1] = "Bodley" })[id] end,
        itemName = function(id) return ({ [OIL] = "Stonescale Oil" })[id] end,
        held = function(id) return (state.held or { [OIL] = 4, [DROP] = 30 })[id] or 0 end,
    }
end

return {
    ["quest lines: a class quest replaces the open ones of its step, other sides and classes are left out"] = function(harness)
        local addon = fresh(harness)
        local steps = addon.QuestLines.Steps("sample_line", "SHAMAN", "H")
        harness.equal(#steps, 3, "part 2 step 2 is Alliance only")
        harness.equal(steps[1].quests[1], 11); harness.equal(#steps[1].quests, 1)
        harness.equal(steps[2].quests[1], 20)
        harness.equal(table.concat(steps[3].quests, ","), "30,31")
        harness.equal(steps[3].part, 2); harness.equal(steps[3].n, 1)
        local mage = addon.QuestLines.Steps("sample_line", "MAGE", "H")
        harness.equal(table.concat(mage[3].quests, ","), "32", "the mage quest wins in part 2 step 1")
        harness.equal(#addon.QuestLines.Steps("no_such_line", "MAGE", "H"), 0)
        harness.equal(addon.QuestLines.SideOf("Horde"), "H"); harness.equal(addon.QuestLines.SideOf("Neutral"), nil)
        harness.equal(addon.QuestLines.Set("sample_line", "SHAMAN")[2], 501)
        harness.equal(#addon.QuestLines.Set("sample_line", "WARRIOR"), 0)
    end,

    ["quest lines: only items a line needs are tracked, rebuilt when the dataset changes"] = function(harness)
        local addon = fresh(harness)
        harness.truthy(addon.QuestLines.IsTracked(OIL)); harness.truthy(addon.QuestLines.IsTracked(VENDOR_ITEM))
        harness.equal(addon.QuestLines.IsTracked(500), false, "a reward is not tracked")
        harness.equal(addon.QuestLines.IsTracked("13423"), false, "only number ids")
        addon.QuestLineDataset = { lines = {}, quests = { [1] = { need = { { UNKNOWN, 1 } } } }, sources = {} }
        harness.truthy(addon.QuestLines.IsTracked(UNKNOWN)); harness.equal(addon.QuestLines.IsTracked(OIL), false)
    end,

    ["quest lines: a known recipe makes an item crafted, with its crafters; else the scraped kind"] = function(harness)
        local addon = fresh(harness)
        harness.equal(addon.QuestLines.Source(OIL).kind, "d", "no index yet: the scraped kind")
        addon.RecipeIndex.Begin("1.60.1.1", "enUS", BIG)
        addon.RecipeIndex.Put(OIL_RECIPE, { n = "Stonescale Oil", s = CLASSIC_ALCHEMY, o = OIL, g = { 13422, 1 } })
        addon.RecipeIndex.version = addon.RecipeIndex.version + 1
        local source = addon.QuestLines.Source(OIL)
        harness.equal(source.kind, "c"); harness.equal(source.recipes[1], OIL_RECIPE); harness.equal(#source.crafters, 0)
        addon.Store.db.chars["Low-R"] = harness.character("Low-R", 1, { OIL_RECIPE }, 250)
        addon.Store.db.chars["High-R"] = harness.character("High-R", 1, { OIL_RECIPE }, 300)
        addon.Store.db.chars["Other-R"] = harness.character("Other-R", 1, { 1 }, 300)
        source = addon.QuestLines.Source(OIL)
        harness.equal(#source.crafters, 2); harness.equal(source.crafters[1].name, "High-R")
        harness.equal(addon.QuestLines.Source(VENDOR_ITEM).kind, "v")
        harness.equal(addon.QuestLines.Source(UNKNOWN).kind, nil)
    end,

    ["quest lines: places fall back to the quest zone, the ender to the giver"] = function(harness)
        local addon = fresh(harness)
        local giver = addon.QuestLines.Place(20, "giver")
        harness.equal(giver.npc, 2); harness.equal(giver.zone, 139); harness.equal(giver.x, nil)
        harness.equal(addon.QuestLineDataset.quests[20].giver.zone, nil, "the dataset is not changed")
        harness.equal(addon.QuestLines.Place(20, "ender").zone, 2017)
        harness.equal(addon.QuestLines.Place(11, "ender").x, 52.4, "no ender: the giver")
        harness.equal(addon.QuestLines.Place(30, "giver").item, 9200)
        harness.equal(addon.QuestLines.Place(30, "giver").zone, nil, "an item starts it anywhere")
        harness.equal(addon.QuestLines.Place(31, "giver"), nil, "offered automatically")
        harness.equal(addon.QuestLines.Place(31, "ender").npc, 4)
        harness.equal(addon.QuestLines.Place(999, "giver"), nil)
    end,

    ["quest lines: the shipped dataset tracks the Shaman items of the first line"] = function(harness)
        local addon = harness.addon()
        for _, itemID in ipairs({ 16006, 16203, 13423, 11371, 12810, 14342, 15407, 14344, 20520, 13512 }) do
            harness.truthy(addon.QuestLines.IsTracked(itemID), "tracks " .. itemID)
        end
        harness.truthy(#addon.QuestLines.Steps(addon.QuestLines.Lines()[1].key, "SHAMAN", "H") >= 20)
    end,

    ["quest line view: headers in order; a done quest is closed, an open one shows its places and items"] = function(harness)
        local addon = fresh(harness)
        local view = addon.QuestLineView.Build("sample_line", { class = "SHAMAN", side = "H", me = "Me-R" }, lookups())
        harness.equal(view.title, "Sample line"); harness.equal(view.quests, 4); harness.equal(view.done, 1)
        local kinds = {}
        for _, row in ipairs(view.rows) do kinds[#kinds + 1] = row.kind .. ":" .. row.questID end
        harness.equal(table.concat(kinds, " "),
            "quest:11 quest:20 place:20 place:20 item:20 item:20 quest:30 place:30 item:30 quest:31 place:31")
        local done = view.rows[1]
        harness.equal(done.label, "1.1"); harness.equal(done.state, "done"); harness.equal(done.open, false)
        harness.equal(done.name, "Quest 11", "no name from the client: the id")
        harness.equal(done.needs, 1); harness.equal(done.ready, 0, "4 of 10 oil")
        local components = view.rows[2]
        harness.equal(components.name, "Components"); harness.equal(components.label, "1.2"); harness.equal(components.money, 400000)
        harness.equal(components.needs, 2); harness.equal(components.ready, 2, "30 of 25 drops and 4 of 1 oil")
        harness.equal(view.rows[3].role, "giver"); harness.equal(view.rows[3].place.text, "Zone 139", "unknown NPC and zone name")
        harness.equal(view.rows[4].role, "ender"); harness.equal(view.rows[4].place.text, "Stratholme")
        local drop = view.rows[5]
        harness.equal(drop.itemID, DROP); harness.equal(drop.name, "item:" .. DROP); harness.equal(drop.need, 25)
        harness.equal(drop.have, 30); harness.equal(drop.enough, true); harness.equal(drop.sourceText, "Drop")
        harness.equal(view.rows[6].name, "Stonescale Oil"); harness.equal(view.rows[6].need, 1); harness.equal(view.rows[6].enough, true)
        harness.equal(view.rows[8].place.text, "from the item item:9200")
        harness.equal(view.rows[9].sourceText, "Vendor")
        harness.equal(view.rows[11].role, "ender", "offered automatically: only where it ends")
    end,

    ["quest line view: toggles open a done quest and close an open one"] = function(harness)
        local addon = fresh(harness)
        local view = addon.QuestLineView.Build("sample_line", { class = "SHAMAN", side = "H" }, lookups(), { [11] = true, [20] = false })
        harness.equal(view.rows[1].open, true); harness.equal(view.rows[2].kind, "place")
        harness.equal(view.rows[2].place.text, "Bodley, Tanaris (52.4, 27.2)")
        harness.equal(view.rows[3].kind, "item"); harness.equal(view.rows[4].questID, 20)
        harness.equal(view.rows[4].open, false); harness.equal(view.rows[5].questID, 30, "quest 20 has no body rows")
        harness.equal(addon.QuestLineView.Build("no_such_line", {}, lookups()), nil)
    end,

    ["quest line view: holders leave me out, crafters come from the recipe data"] = function(harness)
        local addon = fresh(harness)
        addon.QuestItems.Put({ name = "Me-R", rev = 1, items = { [OIL] = { bag = 4 } } })
        addon.QuestItems.Put({ name = "B-R", rev = 1, items = { [OIL] = { bank = 12 } } })
        addon.RecipeIndex.Begin("1.60.1.1", "enUS", BIG)
        addon.RecipeIndex.Put(OIL_RECIPE, { n = "Stonescale Oil", s = CLASSIC_ALCHEMY, o = OIL, g = { 13422, 1 } })
        addon.RecipeIndex.version = addon.RecipeIndex.version + 1
        addon.Store.db.chars["Alc-R"] = harness.character("Alc-R", 1, { OIL_RECIPE }, 300)
        local view = addon.QuestLineView.Build("sample_line", { class = "SHAMAN", side = "H", me = "Me-R" }, lookups(), { [11] = true })
        local oil = view.rows[3]
        harness.equal(oil.itemID, OIL); harness.equal(oil.source, "c"); harness.equal(oil.sourceText, "Crafted")
        harness.equal(#oil.crafters, 1); harness.equal(oil.crafters[1].name, "Alc-R")
        harness.equal(oil.recipes[1], OIL_RECIPE)
        harness.equal(#oil.holders, 1); harness.equal(oil.holders[1].who, "B-R"); harness.equal(oil.holders[1].bank, 12)
    end,

    ["quest line view: line rows count the viewer's quests, filter by title, and fall back for titles"] = function(harness)
        local addon = fresh(harness)
        local rows = addon.QuestLineView.LineRows({ class = "SHAMAN", side = "H" }, "", lookups())
        harness.equal(#rows, 1); harness.equal(rows[1].title, "Sample line")
        harness.equal(rows[1].quests, 4); harness.equal(rows[1].done, 1); harness.equal(rows[1].items, 3)
        harness.equal(#addon.QuestLineView.LineRows({ class = "SHAMAN", side = "H" }, "sample", lookups()), 1)
        harness.equal(#addon.QuestLineView.LineRows({ class = "SHAMAN", side = "H" }, "tier", lookups()), 0)
        local line = addon.QuestLines.Get("sample_line")
        harness.equal(addon.QuestLineView.Title(line, "deDE"), "Beispielreihe")
        harness.equal(addon.QuestLineView.Title(line, "frFR"), "Sample line", "no French title: English")
        harness.equal(addon.QuestLineView.Title({ key = "bare" }), "bare")
        harness.equal(addon.QuestLineView.SourceText(nil), "Unknown source")
    end,

    ["quest line view: popup cells stay inside their row and never overlap, at every width"] = function(harness)
        local QuestLineView = fresh(harness).QuestLineView
        local layout = QuestLineView.LAYOUT
        for _, width in ipairs({ 100, layout.minimumWidth, 516, 900 }) do
            local inner = math.max(width, layout.minimumWidth)
            for _, kind in ipairs({ "quest", "place", "item" }) do
                local cells, height = QuestLineView.RowCells(kind, width), layout[kind].height
                for index, a in ipairs(cells) do
                    local where = kind .. "@" .. width .. ":" .. a.key
                    harness.truthy(a.width > 0 and a.height > 0, where .. " has a size")
                    harness.truthy(a.left >= 0 and a.left + a.width <= inner, where .. " inside the width")
                    harness.truthy(a.top >= 0 and a.top + a.height <= height, where .. " inside the height")
                    for other = index + 1, #cells do
                        local b = cells[other]
                        local apart = a.left + a.width <= b.left or b.left + b.width <= a.left
                            or a.top + a.height <= b.top or b.top + b.height <= a.top
                        harness.truthy(apart, where .. " and " .. b.key .. " do not overlap")
                    end
                end
            end
            local name = QuestLineView.RowCells("quest", width)[4]
            harness.equal(name.key, "name"); harness.truthy(name.width >= 150, "the quest name keeps room at " .. width)
        end
        local tops, height = QuestLineView.Stack({ { kind = "quest" }, { kind = "place" }, { kind = "item" } })
        harness.equal(tops[2], layout.quest.height + layout.rowGap)
        harness.equal(height, layout.quest.height + layout.place.height + layout.item.height + 2 * layout.rowGap)
    end,

    ["quest line view: the item details name crafters and holders, cut after a few"] = function(harness)
        local QuestLineView = fresh(harness).QuestLineView
        harness.equal(QuestLineView.DetailsText({ crafters = {}, holders = {} }, 3), "Nobody in the guild crafts or holds it.")
        local text = QuestLineView.DetailsText({ crafters = { { name = "Alc-R" } },
            holders = { { who = "A-R", total = 12 }, { who = "B-R", total = 3 }, { who = "C-R", total = 1 } } }, 2)
        local short = harness.addon().Utility.ShortName
        harness.equal(text, ("Can craft: %s   Held by: %s (12), %s (3), +1 more"):format(short("Alc-R"), short("A-R"), short("B-R")))
    end,

    ["quest line view: the item menu orders or buys the missing count, greyed out without a recipe"] = function(harness)
        local QuestLineView = fresh(harness).QuestLineView
        local menu = QuestLineView.ItemMenu({ recipes = { 17551, 99 }, need = 5, have = 2 }, true)
        harness.equal(menu.recipeID, 17551); harness.equal(menu.quantity, 3)
        harness.equal(#menu.entries, 3)
        harness.equal(menu.entries[1].key, "order"); harness.equal(menu.entries[2].key, "buyItem"); harness.equal(menu.entries[3].key, "buyMats")
        for _, entry in ipairs(menu.entries) do harness.truthy(entry.enabled, entry.key .. " is enabled with a recipe") end
        harness.equal(QuestLineView.ItemMenu({ recipes = { 1 }, need = 2, have = 9 }, true).quantity, 1)
        harness.equal(QuestLineView.ItemMenu({ recipes = { 1 }, need = 500, have = 0 }, true).quantity, 99)
        local noAuctionator = QuestLineView.ItemMenu({ recipes = { 1 }, need = 1, have = 0 }, false)
        harness.equal(#noAuctionator.entries, 1); harness.equal(noAuctionator.entries[1].key, "order")
        local noRecipe = QuestLineView.ItemMenu({ recipes = {}, need = 1, have = 0 }, true)
        harness.equal(noRecipe.recipeID, nil)
        for _, entry in ipairs(noRecipe.entries) do harness.truthy(not entry.enabled, entry.key .. " is greyed out without a recipe") end
    end,
}
