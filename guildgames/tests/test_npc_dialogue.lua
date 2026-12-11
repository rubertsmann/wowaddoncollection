-- The NPC duel dialogue (pure): the data file's check, the pick per meeting, placeholders and the line after a duel.
local NOW = 1794873600

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    return addon
end

local VENDOR = { npc = 6740, name = "Innkeeper", level = 30, map = 1453, classification = "normal" }

return {
    ["npc dialogue: the shipped data file has no problems; Sylvanas and Archimonde have own lines"] = function(harness)
        local addon = fresh(harness)
        local problems = addon.NpcDialogue.Check()
        harness.equal(#problems, 0, table.concat(problems, " | "))
        local ids = addon.NpcDialogue.SpecialIds()
        harness.truthy(#ids >= 2)
        harness.equal(addon.NpcDialogue.Entry(10181).name, "Lady Sylvanas Windrunner")
        harness.equal(addon.NpcDialogue.Entry(17968).name, "Archimonde")
        harness.equal(addon.NpcDialogue.Entry(6740), nil)
    end,

    ["npc dialogue: Check reports unknown placeholders, long pages, pipes, empty dialogues, bad ids and fields"] = function(harness)
        local addon = fresh(harness)
        local long = ("x"):rep(addon.NpcDialogue.MAX_PAGE_CHARS + 1)
        local pages = {}
        for index = 1, addon.NpcDialogue.MAX_PAGES + 1 do pages[index] = "p" .. index end
        local problems = addon.NpcDialogue.Check({
            REPLIES = { fight = ("y"):rep(41), other = "x" },
            GENERIC = { normal = { { "Hello {teem}." } }, elite = {}, rare = { { long } }, boss = { pages } },
            NPCS = { [5] = { dialogues = { { "a|cffff0000red" } }, won = "not a list", colour = 1 }, ["x"] = { dialogues = { {} } } },
        })
        local text = table.concat(problems, " | ")
        for _, expected in ipairs({ "GENERIC.normal dialogue 1 page 1: unknown placeholder {teem}", "GENERIC.elite: no dialogue",
            "GENERIC.rare dialogue 1 page 1: 201 characters", "GENERIC.boss dialogue 1: 6 pages", "REPLIES.fight: 41 characters",
            "REPLIES: unknown reply other", "NPCS[5] dialogue 1 page 1: holds a \"|\"", "NPCS[5].won: not a list",
            "NPCS[5]: unknown field colour", "NPCS[x]: the key is no npc id", "NPCS[x] dialogue 1: no page" }) do
            harness.truthy(text:find(expected, 1, true), "missing \"" .. expected .. "\" in: " .. text)
        end
    end,

    ["npc dialogue: Fill keeps unknown placeholders; names escaped; a boss lead is not in its team; empty team"] = function(harness)
        local addon = fresh(harness)
        local NpcDialogue = addon.NpcDialogue
        harness.equal(NpcDialogue.Fill("{name} meets {player} {teem} 100%", { name = "A", player = "B" }), "A meets B {teem} 100%")
        harness.equal(NpcDialogue.JoinNames({}), "no one"); harness.equal(NpcDialogue.JoinNames({ "A" }), "A")
        harness.equal(NpcDialogue.JoinNames({ "A", "B" }), "A and B"); harness.equal(NpcDialogue.JoinNames({ "A", "B", "C" }), "A, B and C")
        local boss = { npc = 4949, name = "Thr|cffall", level = 63, map = 0, classification = "worldboss" }
        local values = NpcDialogue.Values(boss, { { npc = 1, n = "Wolf|r" }, { npc = 2, n = "Bear" }, { npc = 4949, n = "Thrall" } }, "Me-Realm")
        harness.equal(values.name, "Thr||cffall"); harness.equal(values.team, "Wolf||r and Bear")
        harness.equal(values.count, "2"); harness.equal(values.player, "Me")
        harness.equal(values.level, tostring(addon.NpcDuels.FightLevel(boss)))
        local alone = NpcDialogue.Values(boss, { { npc = 4949, n = "Thrall" } }, nil)
        harness.equal(alone.team, "no one"); harness.equal(alone.count, "0"); harness.equal(alone.player, "?")
        local built = NpcDialogue.Build(boss, {}, "Me-R", 0)
        for _, page in ipairs(built.pages) do harness.truthy(not page:find("{%w+}"), "every placeholder filled: " .. page) end
    end,

    ["npc dialogue: own lines for an entry, the generic of the tier otherwise; the seed picks the variant"] = function(harness)
        local addon = fresh(harness)
        local NpcDialogue, Data = addon.NpcDialogue, addon.NpcDialogueData
        local sylvanas = { npc = 10181, name = "Lady Sylvanas Windrunner", level = 63, map = 0, classification = "elite" }
        local first, second = NpcDialogue.Build(sylvanas, {}, "Me-R", NpcDialogue.Seed(10181, 0)), NpcDialogue.Build(sylvanas, {}, "Me-R", NpcDialogue.Seed(10181, 1))
        harness.truthy(first.special and second.special)
        harness.truthy(first.pages[1] ~= second.pages[1], "the next meeting picks the other dialogue")
        harness.equal(first.fight, Data.NPCS[10181].fight); harness.equal(first.leave, Data.NPCS[10181].leave)
        harness.truthy((table.concat(first.pages, " ") .. table.concat(second.pages, " ")):find("I am Sylvanas Windrunner", 1, true))
        local plain = NpcDialogue.Build(VENDOR, {}, "Me-R", 0)
        harness.truthy(not plain.special); harness.equal(plain.fight, Data.REPLIES.fight); harness.equal(plain.leave, Data.REPLIES.leave)
        for _, tier in ipairs(NpcDialogue.TIERS) do
            local class = ({ normal = "normal", elite = "elite", rare = "rare", boss = "worldboss" })[tier]
            local npc = { npc = 7, name = "X", level = 20, map = 0, classification = class }
            for seed = 0, #Data.GENERIC[tier] - 1 do
                local raw, entry = NpcDialogue.Pick(npc, seed)
                harness.equal(entry, nil)
                harness.equal(raw, Data.GENERIC[tier][seed + 1], tier .. " seed " .. seed)
            end
        end
        local archimonde = NpcDialogue.Build({ npc = 17968, name = "Archimonde", level = 63, map = 0, classification = "worldboss" },
            { { npc = 1, n = "Doomguard" }, { npc = 2, n = "Infernal" } }, "Me-R", 0)
        harness.truthy(archimonde.pages[3]:find("Doomguard and Infernal", 1, true), archimonde.pages[3])
    end,

    ["npc dialogue: the line after a duel, only for NPCs with own lines; in chat with the name"] = function(harness)
        local addon = fresh(harness)
        local NpcDialogue, Data = addon.NpcDialogue, addon.NpcDialogueData
        local sylvanas = { npc = 10181, name = "Lady Sylvanas Windrunner", level = 63, map = 0 }
        harness.equal(NpcDialogue.AfterLine(sylvanas, true, {}, "Me-R", 0), Data.NPCS[10181].won[1])
        harness.equal(NpcDialogue.AfterLine(sylvanas, false, {}, "Me-R", 1), "Hm. Perhaps you are worth watching after all, Me.")
        harness.equal(NpcDialogue.AfterLine(VENDOR, true, {}, "Me-R", 0), nil)
    end,
}
