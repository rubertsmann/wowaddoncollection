-- The creature library: the shipped part (generated from real player data), its load checks and team pool, fighters
-- built from it, and the account's learned part.

local function fresh(harness)
    local addon = harness.addon()
    addon.Store.db.me = "Me-R"
    return addon
end

local function slurp(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

-- swaps the shipped data for `entries` (the module checks it again on next use)
local function withData(addon, entries, version)
    addon.CreatureData = { DATA_VERSION = version or 7, ENTRIES = entries }
    addon.CreatureLibrary.Reload()
end

return {
    ["creature library: the shipped file loads, sorted by npc id, every entry clean, enough to field teams"] = function(harness)
        local addon = fresh(harness)
        local Library = addon.CreatureLibrary
        local all = Library.All()
        harness.truthy(#all >= 150, "the shipped library has the live and dev creatures: " .. #all)
        harness.equal(Library.Dropped(), 0, "no broken entry in the shipped file")
        harness.truthy(Library.Version() >= 1)
        for index = 2, #all do harness.truthy(all[index - 1].npc < all[index].npc, "sorted") end
        local pool = Library.Pool()
        harness.truthy(#pool >= 100, "fieldable creatures: " .. #pool)
        for _, entry in ipairs(pool) do
            harness.truthy(entry.disp and entry.ty and entry.lo <= entry.hi, "fieldable " .. entry.npc)
        end
        harness.truthy(#Library.Pool({ lo = 40, hi = 45 }) > 10, "creatures around level 40-45")
    end,

    ["creature library: the shipped file holds game data only (no character names, counts, dates)"] = function(harness)
        local text = slurp("Core/Data/CreatureData.lua")
        for _, word in ipairs({ "caught", "seen", "kills", "cnt", "last", "thr", "got", "roster", "characters", "Me%-R" }) do
            harness.truthy(not text:find("[%s{,]" .. word .. " = "), "no field " .. word)
        end
        local fields = { npc = true, lo = true, hi = true, cls = true, disp = true, ty = true, sex = true, pw = true, cb = true,
            hl = true, n = true, fam = true, deDE = true, enUS = true, enGB = true, frFR = true, esES = true, esMX = true, ruRU = true,
            itIT = true, ptBR = true, koKR = true, zhCN = true, zhTW = true, DATA_VERSION = true, ENTRIES = true,
            addon = true, CreatureData = true }   -- the file's header lines
        for key in text:gmatch("([%w_]+) = ") do harness.truthy(fields[key], "allowed field " .. key) end
        -- the client's placeholder for a name it has not loaded yet is never a creature's name
        for _, placeholder in ipairs({ "Unknown", "Unbekannt" }) do
            harness.truthy(not text:find('"' .. placeholder .. '"', 1, true), "placeholder name " .. placeholder)
        end
    end,

    ["creature library: broken entries are dropped alone, order and duplicates do not matter, names by language"] = function(harness)
        local addon = fresh(harness)
        local Library = addon.CreatureLibrary
        withData(addon, {
            { npc = 30, lo = 12, hi = 10, cls = "elite", disp = 5, ty = 1, n = { deDE = "Wolf DE", enUS = "Wolf" } },
            { npc = 20, lo = 5, hi = 6, cls = "bogus", disp = 9, ty = 7, n = { xxXX = "nope", deDE = "Nur DE" } },
            { npc = 10, lo = 1, hi = 2, disp = 3 },                -- no type: known, never fielded
            { npc = 40, lo = 3, hi = 3, ty = 4 },                  -- no look: known, never fielded
            { npc = 50, lo = 3, hi = 3, ty = 11, disp = 2 },       -- a totem: never fielded
            { npc = 20, lo = 99, hi = 99, ty = 1, disp = 1 },      -- a second npc 20: dropped
            { npc = "x", lo = 1, hi = 1 }, { npc = 60 }, "garbage", { npc = 70, lo = 1, hi = 1e9 },
        })
        harness.equal(#Library.All(), 5)
        harness.equal(Library.Dropped(), 5)
        harness.equal(Library.All()[1].npc, 10)
        local wolf = Library.Get(30)
        harness.equal(wolf.lo, 10); harness.equal(wolf.hi, 12, "a swapped range is put right")
        harness.equal(Library.Get(20).cls, "normal", "an unknown classification reads normal")
        harness.equal(Library.Get(20).n.xxXX, nil, "an unknown language is dropped")
        harness.equal(Library.Name(wolf, "deDE"), "Wolf DE"); harness.equal(Library.Name(wolf, "frFR"), "Wolf", "English next")
        harness.equal(Library.Name(Library.Get(20), "enUS"), "Nur DE", "any language last")
        harness.equal(Library.Name(Library.Get(10)), "?")
        local pool = Library.Pool()
        harness.equal(#pool, 2); harness.equal(pool[1].npc, 20); harness.equal(pool[2].npc, 30)
        harness.equal(#Library.Pool({ lo = 11, hi = 40 }), 1, "level window")
        harness.equal(#Library.Pool({ types = { [7] = true } }), 1, "type filter")
        harness.equal(#Library.Pool({ classes = { elite = true } }), 1, "classification filter")
        -- the same entries in another order give the same pool
        withData(addon, {
            { npc = 50, lo = 3, hi = 3, ty = 11, disp = 2 }, { npc = 30, lo = 12, hi = 10, cls = "elite", disp = 5, ty = 1 },
            { npc = 20, lo = 5, hi = 6, disp = 9, ty = 7 },
        })
        local again = Library.Pool()
        harness.equal(again[1].npc, 20); harness.equal(again[2].npc, 30)
        withData(addon, nil)
        harness.equal(#Library.All(), 0, "no data: an empty library, no error")
        harness.equal(#Library.Pick(Library.Pool(), function() return 0.5 end, 3), 0)
    end,

    ["creature library: a fighter is the same for the same entry, level and random; legal moves; sane stats"] = function(harness)
        local addon = fresh(harness)
        local Library, Duel = addon.CreatureLibrary, addon.Duel
        local pool = Library.Pool({ lo = 35, hi = 45 })
        local picked = Library.Pick(pool, Duel.Random(Duel.Seed("pick"), 1), 4)
        local again = Library.Pick(pool, Duel.Random(Duel.Seed("pick"), 1), 4)
        harness.equal(#picked, 4)
        for index, entry in ipairs(picked) do
            harness.equal(entry.npc, again[index].npc, "same pick")
            local fighter = Library.Fighter(entry, 40, Duel.Random(Duel.Seed("f" .. index), 1), { locale = "deDE" })
            local twin = Library.Fighter(entry, 40, Duel.Random(Duel.Seed("f" .. index), 1), { locale = "deDE" })
            harness.truthy(addon.Arena.SanitizeFighter(fighter), "a valid arena fighter")
            for _, key in ipairs({ "atk", "def", "spd", "vit", "disp", "ty", "n" }) do harness.equal(fighter[key], twin[key], key) end
            harness.equal(table.concat(fighter.mv, ","), table.concat(twin.mv, ","), "same moves")
            harness.truthy(addon.DuelAbilities.ValidMoves(fighter.mv, fighter.ty), "moves its type may know")
            local stronger = Library.Fighter(entry, 50, Duel.Random(Duel.Seed("f" .. index), 1))
            harness.truthy(stronger.atk > fighter.atk, "a higher level is stronger")
        end
        local duel = Duel.New({ Library.Fighter(picked[1], 40, Duel.Random(1, 1)) }, { Library.Fighter(picked[2], 40, Duel.Random(2, 1)) }, "x#1")
        harness.truthy(duel, "the engine takes library fighters")
        harness.equal(Library.Fighter({ npc = 5, lo = 1, hi = 1 }, 5, Duel.Random(1, 1)), nil, "no look or type: no fighter")
    end,

    ["creature library: learned part fills gaps, widens levels, keeps languages; read-only; sanitized on load"] = function(harness)
        local addon = fresh(harness)
        local Library = addon.CreatureLibrary
        harness.equal(Library.Learn({ npc = 77, name = "Bär", level = 30, classification = "normal",
            stats = { type = 1, sex = 2, power = 1, family = "Bär" } }, "deDE", "WARRIOR"), true)
        harness.equal(Library.Learn({ npc = 77, name = "Bear", level = 28, display = 400, classification = "elite" }, "enUS"), true)
        harness.equal(Library.Learn({ npc = 77, name = "Bär", level = 29 }, "deDE"), false, "nothing new")
        local entry = Library.Learned()[77]
        harness.equal(entry.lo, 28); harness.equal(entry.hi, 30); harness.equal(entry.cls, "elite"); harness.equal(entry.disp, 400)
        harness.equal(entry.n.deDE, "Bär"); harness.equal(entry.n.enUS, "Bear"); harness.equal(entry.fam.deDE, "Bär")
        harness.equal(entry.cb, "WARRIOR"); harness.equal(entry.ty, 1)
        harness.equal(Library.Learn({ npc = 78, level = 3 }, "deDE", "warrior"), true)
        harness.equal(Library.Learned()[78].cb, nil, "only an upper-case class token")
        harness.equal(Library.Learn({ npc = 0, level = 3 }), false); harness.equal(Library.Learn({ npc = 79 }), false, "no level")
        harness.equal(Library.Get(77), nil, "learned creatures never join the shipped part")
        addon.Store.db.readonly = true
        harness.equal(Library.Learn({ npc = 80, level = 3 }), false, "read-only")
        addon.Store.db.readonly = false
        Library.MAXIMUM_LEARNED = 2
        harness.equal(Library.Learn({ npc = 81, level = 3 }), false, "full")
        Library.MAXIMUM_LEARNED = 5000
        -- load checks
        local saved = { creatures = { learned = {
            [77] = { lo = 28, hi = 30, cls = "elite", disp = 400, ty = 1, n = { deDE = ("x"):rep(300), enUS = "Bear", qqQQ = "y",
                frFR = "|cffff0000Ours|r" }, junk = true },
            [78] = "garbage", ["9"] = { lo = 1, hi = 1 }, [-4] = { lo = 1, hi = 1 }, [82] = { hi = 3 },
        } } }
        harness.equal(Library.SanitizePersisted(saved), 4)
        local clean = saved.creatures.learned[77]
        harness.equal(clean.junk, nil); harness.equal(clean.npc, nil); harness.equal(clean.n.qqQQ, nil)
        harness.equal(clean.n.deDE, nil, "a too long name is dropped"); harness.equal(clean.n.frFR, nil, "no escape sequences")
        harness.equal(clean.n.enUS, "Bear")
        local broken = { creatures = "nope" }
        harness.equal(Library.SanitizePersisted(broken), 1); harness.equal(broken.creatures, nil)
        harness.equal(Library.SanitizePersisted({}), 0)
    end,

    ["creature library: a found NPC is learned with the client language and class; the seen list is unchanged"] = function(harness)
        local addon = fresh(harness)
        addon.CreatureLibrary.clientLocale = "deDE"
        addon.AzeCaught.NoteFound({ npc = 5300, name = "Fransenfederhippogryph", level = 44, classification = "normal", display = 3210,
            stats = { type = 1, typeName = "Wildtier", sex = 2, power = 1, classBase = "WARRIOR" } }, 1000)
        local learned = addon.CreatureLibrary.Learned()[5300]
        harness.equal(learned.n.deDE, "Fransenfederhippogryph"); harness.equal(learned.cb, "WARRIOR"); harness.equal(learned.disp, 3210)
        local seen = addon.AzeCaught.State().collection[5300]
        harness.equal(seen.st.classBase, nil, "the class token is not kept in the seen list")
        -- a later sighting without a look: the learned part keeps the one from the seen list
        addon.AzeCaught.NoteFound({ npc = 5300, name = "Fransenfederhippogryph", level = 46 }, 1100)
        harness.equal(addon.CreatureLibrary.Learned()[5300].hi, 46)
    end,
}
