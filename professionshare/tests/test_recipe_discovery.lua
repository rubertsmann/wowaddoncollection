-- Recipe discovery: the client recipe index, the found facts (only new ones, limits, validation, dataset pruning),
-- the item -> recipe match, the sync of found records, the "Not learned" recipe rows and the found history rows.
local BIG = 1700000000

local LEATHER, CLASSIC_LEATHER = 165, 2945
local ARMOR_RECIPE, BRACER_RECIPE, OTHER_RECIPE = 9058, 9059, 9060
local TRAINER, VENDOR, RECIPE_ITEM = 4588, 4589, 7451

local function fresh(harness, me)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = me or "Me-R"
    addon.RecipeDataset = { version = 0, recipes = {}, items = {}, npcs = {} }   -- independent of the shipped dataset
    return addon
end

-- an index with three leatherworking recipes
local function withIndex(addon)
    local RecipeIndex = addon.RecipeIndex
    RecipeIndex.Begin("1.60.1.1", "enUS", BIG)
    RecipeIndex.Put(ARMOR_RECIPE, { n = "Rugged Armor", s = CLASSIC_LEATHER, o = 5001, g = { 2318, 4 }, i = 134400 })
    RecipeIndex.Put(BRACER_RECIPE, { n = "Green Whelp Bracers", s = CLASSIC_LEATHER, o = 5002, g = { 2319, 2, 4234, 1 } })
    RecipeIndex.Put(OTHER_RECIPE, { n = "Shiny Belt", s = 2938, o = 5003, g = { 2840, 6 } })
    RecipeIndex.Finish(BIG)
    return RecipeIndex
end

local function peer(harness, bus, name, seed)
    local addon = fresh(harness, name)
    local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
    local rng = seed
    local p = { name = name, addon = addon }
    p.sync = addon.Sync.New({
        send = function(msg, dist, target) bus.queue[#bus.queue + 1] = { from = name, msg = msg, dist = dist, target = target } end,
        now = function() return harness.clock end,
        random = function() rng = (rng * 1103515245 + 12345) % 2147483648; return rng / 2147483648 end,
        store = addon.Store, orders = orders, me = name, onChange = function() end,
    })
    bus.peers[name] = p
    return p
end

local function pump(bus)
    local guard = 0
    while #bus.queue > 0 and guard < 2000 do
        guard = guard + 1
        local it = table.remove(bus.queue, 1)
        bus.sent[#bus.sent + 1] = it
        local wire = bus.peers[it.from].addon.Codec.Encode(it.msg)
        for name, p in pairs(bus.peers) do
            if it.dist == "GUILD" and name ~= it.from then p.sync:OnMessage(assert(p.addon.Codec.Decode(wire)), it.from) end
        end
    end
end

local function advance(harness, bus, seconds)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, p in pairs(bus.peers) do p.sync:Tick(harness.clock) end
        pump(bus)
    end
end

return {
    ["recipe index: entries are validated, looked up by name and crafted item, and counted per profession"] = function(harness)
        local addon = fresh(harness)
        local RecipeIndex = withIndex(addon)
        harness.equal(RecipeIndex.Put(1, { n = "No craft", s = CLASSIC_LEATHER }), false, "neither item nor reagents")
        harness.equal(RecipeIndex.Put(2, { n = "Bad|name", s = CLASSIC_LEATHER, o = 1 }), false, "a | in a name")
        harness.equal(RecipeIndex.Put(3, { n = "Odd", s = CLASSIC_LEATHER, g = { 1, 2, 3 } }), false, "reagent pairs")
        harness.equal(RecipeIndex.FindByName("green-whelp  BRACERS")[1], BRACER_RECIPE, "names fold case, spaces and dashes")
        harness.equal(RecipeIndex.FindByCraftedItem(5003)[1], OTHER_RECIPE)
        local status = RecipeIndex.Status()
        harness.equal(status.count, 3); harness.equal(status.byProfession[LEATHER], 2); harness.equal(status.byProfession[164], 1)
        harness.truthy(status.complete)
        local entry = RecipeIndex.AsCatalogEntry(BRACER_RECIPE)
        harness.equal(entry.reagents[2].itemID, 4234); harness.equal(entry.reagents[1].count, 2); harness.equal(entry.produces, 5002)
        harness.equal(RecipeIndex.NeedsScan("1.60.1.1", "enUS"), false)
        harness.equal(RecipeIndex.NeedsScan("1.60.1.2", "enUS"), true, "a new build reads again")
        harness.equal(RecipeIndex.NeedsScan("1.60.1.1", "deDE"), true, "another language reads again")
    end,

    ["recipe index: an unfinished read resumes; persisted data is re-validated"] = function(harness)
        local addon = fresh(harness)
        local RecipeIndex = addon.RecipeIndex
        harness.equal(RecipeIndex.Begin("b", "enUS", BIG), 1)
        RecipeIndex.Put(ARMOR_RECIPE, { n = "Rugged Armor", s = CLASSIC_LEATHER, o = 5001 })
        RecipeIndex.Advance(20001)
        harness.equal(RecipeIndex.Begin("b", "enUS", BIG), 20001, "same build: resume")
        harness.truthy(RecipeIndex.Get(ARMOR_RECIPE))
        local saved = { recipeIndex = { build = "b", loc = "enUS", nextID = 20001, recipes = {
            [ARMOR_RECIPE] = { n = "Rugged Armor", s = CLASSIC_LEATHER, o = 5001 }, [5] = { n = "x" }, bad = {} } } }
        harness.equal(RecipeIndex.SanitizePersisted(saved), 2)
        harness.truthy(saved.recipeIndex.recipes[ARMOR_RECIPE]); harness.equal(saved.recipeIndex.complete, false)
        local broken = { recipeIndex = { build = 5, recipes = {} } }
        RecipeIndex.SanitizePersisted(broken)
        harness.equal(broken.recipeIndex, nil)
        RecipeIndex.Begin("c", "enUS", BIG)
        harness.equal(RecipeIndex.Get(ARMOR_RECIPE), nil, "another build starts empty")
    end,

    ["discovery: fact keys round-trip and malformed keys are refused"] = function(harness)
        local Discovery = fresh(harness).Discovery
        harness.equal(Discovery.Key(9058, "t", 4588), "9058:t:4588"); harness.equal(Discovery.Key(9058, "g"), "9058:g")
        local recipeID, kind, ref = Discovery.ParseKey("9058:i:7451")
        harness.equal(recipeID, 9058); harness.equal(kind, "i"); harness.equal(ref, 7451)
        for _, bad in ipairs({ "9058:g:1", "9058:t", "9058:x:1", "0:t:1", "a:t:1", 9058, "9058:t:-1" }) do
            harness.equal(Discovery.ParseKey(bad), nil, "refused: " .. tostring(bad))
        end
    end,

    ["discovery: only new facts are recorded; the dataset and other records count as known"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        addon.RecipeDataset.recipes[ARMOR_RECIPE] = { l = 100, s = { "t:" .. TRAINER } }
        local place = { [TRAINER] = { m = 1458, x = 70.4, y = 57.9, n = "Arthur", loc = "enUS" } }
        local added = Discovery.Record(addon.Store, "Me-R", {
            { recipeID = ARMOR_RECIPE, kind = "t", ref = TRAINER, l = 100 },    -- in the dataset
            { recipeID = BRACER_RECIPE, kind = "t", ref = TRAINER, l = 125 },   -- new
            { recipeID = ARMOR_RECIPE, kind = "g" },                             -- the recipe is proven already
        }, place, BIG)
        harness.equal(added, 1)
        local record = Discovery.Get("Me-R")
        harness.truthy(record.f[BRACER_RECIPE .. ":t:" .. TRAINER]); harness.equal(record.p[TRAINER].n, "Arthur")
        local revision = record.rev
        harness.equal(Discovery.Record(addon.Store, "Me-R", { { recipeID = BRACER_RECIPE, kind = "t", ref = TRAINER } }, place, BIG + 5), 0,
            "the same fact again is nothing new")
        harness.equal(Discovery.Get("Me-R").rev, revision, "no new revision without a new fact")
        -- another member's record already holds it
        Discovery.Put({ name = "Other-R", rev = BIG, f = { [OTHER_RECIPE .. ":v:" .. VENDOR] = { at = BIG } }, p = {} })
        harness.equal(Discovery.Record(addon.Store, "Me-R", { { recipeID = OTHER_RECIPE, kind = "v", ref = VENDOR } }, nil, BIG + 6), 0)
        -- a member who knows the recipe proves it: "g" adds nothing
        addon.Store.PutCharacter(harness.character("Crafter-R", BIG, { OTHER_RECIPE }))
        harness.equal(Discovery.Record(addon.Store, "Me-R", { { recipeID = OTHER_RECIPE, kind = "g" } }, nil, BIG + 7), 0)
    end,

    ["discovery: a record keeps the newest facts; sanitize refuses oversized or malformed records"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        local facts = {}
        for index = 1, Discovery.MAXIMUM_FACTS + 20 do facts[index] = { recipeID = 100000 + index, kind = "i", ref = 1 } end
        harness.equal(Discovery.Record(addon.Store, "Me-R", facts, nil, BIG), Discovery.MAXIMUM_FACTS + 20)
        local count = 0
        for _ in pairs(Discovery.Get("Me-R").f) do count = count + 1 end
        harness.equal(count, Discovery.MAXIMUM_FACTS)
        harness.truthy(Discovery.Sanitize(Discovery.Get("Me-R")), "a full record is still valid")
        local tooMany = { name = "X-R", rev = 1, f = {} }
        for index = 1, Discovery.MAXIMUM_FACTS + 1 do tooMany.f[index .. ":g"] = { at = 1 } end
        harness.equal(addon.Utility.Count(Discovery.Sanitize(tooMany).f), Discovery.MAXIMUM_FACTS, "too many: cut")
        harness.equal(Discovery.Sanitize({ name = "X-R", rev = 1, f = { ["1:t:2"] = { at = 1, x = 101 } } }), nil, "x over 100")
        harness.equal(Discovery.Sanitize({ name = "X-R", rev = 1, f = { ["1:t:2"] = { at = BIG * 2 } } }), nil, "time from the future")
        harness.equal(Discovery.Sanitize({ name = "X-R", rev = 1, f = {}, p = { [2] = { n = "a|cff" } } }), nil, "| in an npc name")
        harness.equal(Discovery.Sanitize({ name = "X|R", rev = 1, f = {} }), nil)
    end,

    ["discovery: facts a newer dataset covers are dropped on load and on receipt"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        local saved = { found = { ["Me-R"] = { name = "Me-R", rev = BIG, p = { [TRAINER] = { n = "Arthur" } },
            f = { [ARMOR_RECIPE .. ":t:" .. TRAINER] = { at = BIG }, [BRACER_RECIPE .. ":i:" .. RECIPE_ITEM] = { at = BIG } } },
            ["Liar-R"] = { name = "Someone-R", rev = BIG, f = {} } } }
        addon.RecipeDataset.recipes[ARMOR_RECIPE] = { s = { "t:" .. TRAINER } }
        harness.equal(Discovery.SanitizePersisted(saved), 1, "a record filed under another name is dropped")
        local record = saved.found["Me-R"]
        harness.equal(record.f[ARMOR_RECIPE .. ":t:" .. TRAINER], nil, "covered by the dataset")
        harness.truthy(record.f[BRACER_RECIPE .. ":i:" .. RECIPE_ITEM])
        harness.equal(record.p[TRAINER], nil, "a place no fact uses any more is dropped")
        harness.truthy(Discovery.Put({ name = "Peer-R", rev = 5, p = {}, f = { [ARMOR_RECIPE .. ":t:" .. TRAINER] = { at = 1 } } }))
        harness.equal(next(Discovery.Get("Peer-R").f), nil)
        harness.equal(Discovery.Put({ name = "Peer-R", rev = 5, p = {}, f = {} }), false, "not newer")
    end,

    ["discovery: a recipe item is matched by dataset, name, crafted item and profession, never guessed"] = function(harness)
        local addon = fresh(harness)
        local Discovery = addon.Discovery
        withIndex(addon)
        local function noItemName() return nil end
        harness.equal(Discovery.MatchRecipeItem(RECIPE_ITEM, "Pattern: Green-Whelp Bracers", LEATHER, noItemName), BRACER_RECIPE)
        addon.RecipeDataset.items[RECIPE_ITEM] = ARMOR_RECIPE
        local recipeID, how = Discovery.MatchRecipeItem(RECIPE_ITEM, "anything", nil, noItemName)
        harness.equal(recipeID, ARMOR_RECIPE); harness.equal(how, "dataset")
        -- the recipe has another name than its item: the crafted item's name decides
        local itemNames = { [5003] = "Shiny Waistband" }
        recipeID, how = Discovery.MatchRecipeItem(1, "Plans: Shiny Waistband", nil, function(itemID) return itemNames[itemID] end)
        harness.equal(recipeID, OTHER_RECIPE); harness.equal(how, "crafted item")
        -- two recipes with the same name: the profession decides, none given -> no guess
        addon.RecipeIndex.Put(9100, { n = "Rugged Armor", s = 2948, o = 6000, g = { 1, 1 } })
        recipeID, how = Discovery.MatchRecipeItem(2, "Pattern: Rugged Armor", nil, noItemName)
        harness.equal(recipeID, nil); harness.equal(how, "ambiguous")
        harness.equal(Discovery.MatchRecipeItem(2, "Pattern: Rugged Armor", 197, noItemName), 9100)
        harness.equal(select(2, Discovery.MatchRecipeItem(3, "Pattern: Nothing Like It", LEATHER, noItemName)), "none")
    end,

    ["discovery: sources list dataset, found facts and members; history is newest first"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        addon.RecipeDataset.recipes[BRACER_RECIPE] = { l = 125, s = { "v:" .. VENDOR } }
        addon.RecipeDataset.npcs[VENDOR] = { m = 1458, x = 70, y = 58, names = { enUS = "Joseph" } }
        Discovery.Record(addon.Store, "Me-R", { { recipeID = BRACER_RECIPE, kind = "t", ref = TRAINER, l = 120 } },
            { [TRAINER] = { m = 1458, x = 70.4, y = 57.9, n = "Arthur", loc = "enUS" } }, BIG)
        Discovery.Record(addon.Store, "Me-R", { { recipeID = ARMOR_RECIPE, kind = "i", ref = RECIPE_ITEM } }, nil, BIG + 10)
        addon.Store.PutCharacter(harness.character("Crafter-R", BIG, { BRACER_RECIPE }))
        local sources = Discovery.Sources(addon.Store, BRACER_RECIPE)
        harness.equal(#sources, 3)
        harness.equal(sources[1].kind, "t"); harness.equal(sources[1].place.n, "Arthur"); harness.equal(sources[1].finder, "Me-R")
        harness.equal(sources[2].kind, "v"); harness.equal(sources[2].place.n, "Joseph"); harness.truthy(sources[2].fromDataset)
        harness.equal(sources[3].kind, "k"); harness.equal(sources[3].names[1], "Crafter-R")
        harness.equal(Discovery.SkillToLearn(sources), 120)
        harness.equal(Discovery.SkillMap()[BRACER_RECIPE], 120)
        local history = Discovery.History()
        harness.equal(#history, 2); harness.equal(history[1].recipeID, ARMOR_RECIPE, "newest first")
        local lines = addon.Model.RecipeSourceLines(addon.Store, BRACER_RECIPE, nil, function() return "Undercity" end)
        harness.equal(#lines, 2)
        harness.equal(lines[1], "Trainer Arthur (Undercity 70.4, 57.9), skill 120")
    end,

    ["discovery: Not learned adds proven recipes nobody in scope knows, greyed, by profession and Mine only"] = function(harness)
        local addon = fresh(harness, "Me-R")
        withIndex(addon)
        local myRecord = harness.character("Me-R", BIG, {})
        myRecord.professions = { Leatherworking = { name = "Leatherworking", id = LEATHER, rank = 100, max = 300, recipes = { [ARMOR_RECIPE] = true } } }
        addon.Store.PutCharacter(myRecord)
        local otherRecord = harness.character("Other-R", BIG, {})
        otherRecord.professions = { Leatherworking = { name = "Leatherworking", id = LEATHER, rank = 100, max = 300, recipes = { [BRACER_RECIPE] = true } } }
        addon.Store.PutCharacter(otherRecord)
        addon.RecipeDataset.recipes[OTHER_RECIPE] = { s = { "t:1" } }   -- blacksmithing, proven
        addon.RecipeDataset.recipes[777] = { s = { "t:1" } }            -- not in this client's index: skipped
        local function ids(rows, learned)
            local list = {}
            for _, row in ipairs(rows) do if row.learned == learned then list[#list + 1] = row.recipeID end end
            table.sort(list)
            return table.concat(list, ",")
        end
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", me = "Me-R" })
        harness.equal(ids(rows, false), "", "off by default")
        rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", me = "Me-R", notLearned = true })
        harness.equal(ids(rows, true), ARMOR_RECIPE .. "," .. BRACER_RECIPE); harness.equal(ids(rows, false), tostring(OTHER_RECIPE))
        harness.equal(rows[1].recipeID == OTHER_RECIPE and rows[1].profession or "Blacksmithing", "Blacksmithing")
        rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", me = "Me-R", notLearned = true, mineOnly = true })
        harness.equal(ids(rows, false), tostring(BRACER_RECIPE), "Mine only: my professions, recipes I do not know")
        rows = addon.Model.BuildRecipeRows(addon.Store, { text = "belt", me = "Me-R", notLearned = true })
        harness.equal(ids(rows, false), tostring(OTHER_RECIPE), "search works on index names")
        local detail = addon.Model.RecipeDetail(addon.Store, OTHER_RECIPE)
        harness.equal(detail.name, "Shiny Belt"); harness.equal(#detail.reagents, 1); harness.equal(#detail.crafters, 0)
    end,

    ["discovery: found rows search recipe, source and finder"] = function(harness)
        local addon = fresh(harness, "Me-R")
        withIndex(addon)
        addon.Discovery.Record(addon.Store, "Me-R", { { recipeID = BRACER_RECIPE, kind = "t", ref = TRAINER, l = 120 } },
            { [TRAINER] = { m = 1458, x = 70.4, y = 57.9, n = "Arthur", loc = "enUS" } }, BIG)
        addon.Discovery.Put({ name = "Other-R", rev = BIG, p = {}, f = { [OTHER_RECIPE .. ":g"] = { at = BIG + 1, m = 1 } } })
        local rows = addon.Model.FoundRecipeRows(addon.Store, "", nil, function() return "Town" end)
        harness.equal(#rows, 2); harness.equal(rows[1].finderRaw, "Other-R")
        harness.equal(rows[2].source, "Trainer Arthur, skill 120"); harness.equal(rows[2].place, "Town 70.4, 57.9")
        harness.equal(rows[2].profession, "Leatherworking")
        harness.equal(#addon.Model.FoundRecipeRows(addon.Store, "arthur whelp"), 1)
        harness.equal(#addon.Model.FoundRecipeRows(addon.Store, "other"), 1)
    end,

    ["discovery: found records sync (HELLO drev -> WANTD -> FOUND); nobody writes another's record"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {} }
        local a = peer(harness, bus, "A-R", 7)
        local c = peer(harness, bus, "C-R", 11)
        a.addon.Discovery.Record(a.addon.Store, "A-R", { { recipeID = BRACER_RECIPE, kind = "t", ref = TRAINER, l = 120 } },
            { [TRAINER] = { m = 1458, x = 70.4, y = 57.9, n = "Arthur", loc = "enUS" } }, harness.clock)
        a.sync:Hello(true); c.sync:Hello(true)
        pump(bus); advance(harness, bus, 30)
        local got = c.addon.Discovery.Get("A-R")
        harness.truthy(got, "C pulled A's found record")
        harness.equal(got.f[BRACER_RECIPE .. ":t:" .. TRAINER].l, 120); harness.equal(got.p[TRAINER].n, "Arthur")
        local seen = {}
        for _, it in ipairs(bus.sent) do seen[it.msg.t] = true end
        harness.truthy(seen.WANTD and seen.FOUND)
        local forged = { v = 3, t = "FOUND", found = { name = "Victim-R", rev = BIG * 1, f = { ["1:g"] = { at = 1 } } } }
        c.sync:OnMessage(forged, "Evil-R")
        harness.equal(c.addon.Discovery.Get("Victim-R"), nil)
    end,

    ["discovery: clean wipes found records and the index; a version reset keeps mine and the index"] = function(harness)
        local addon = fresh(harness, "Me-R")
        withIndex(addon)
        addon.Discovery.Record(addon.Store, "Me-R", { { recipeID = 1, kind = "g" } }, nil, BIG)
        addon.Discovery.Put({ name = "Other-R", rev = BIG, p = {}, f = { ["2:g"] = { at = BIG } } })
        addon.Store.ResetPeerData("Me-R")
        harness.truthy(addon.Discovery.Get("Me-R")); harness.equal(addon.Discovery.Get("Other-R"), nil)
        harness.equal(addon.RecipeIndex.Status().count, 3)
        addon.Store.Clean()
        harness.equal(addon.Discovery.Get("Me-R"), nil); harness.equal(addon.RecipeIndex.Status().present, false)
    end,
}
