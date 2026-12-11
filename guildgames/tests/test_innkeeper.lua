-- Healing at an innkeeper (pure): recognising the dialog, the conversation about my companions, the parade order.
local NOW = 1794873600

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    return addon
end

-- the options of an Undercity innkeeper's dialog as the client gave them (docs/api-findings.md)
local INN_OPTIONS = { { icon = 132053, id = 96511 }, { icon = 132052, id = 96513 }, { icon = 132060, id = 142299 } }
local VENDOR_OPTIONS = { { icon = 132060, id = 142300 }, { icon = 132053, id = 96000 } }
local INNKEEPER = { npc = 6741, name = "Innkeeper Norman" }

return {
    ["innkeeper: the hearthstone option marks an innkeeper; vendors, empty and garbage lists do not"] = function(harness)
        local addon = fresh(harness)
        local Innkeeper = addon.Innkeeper
        harness.equal(Innkeeper.IsInnkeeper(INN_OPTIONS), true)
        harness.equal(Innkeeper.IsInnkeeper({ { icon = 132052, id = 96314 } }), true, "another innkeeper's option id")
        harness.equal(Innkeeper.IsInnkeeper(VENDOR_OPTIONS), false)
        harness.equal(Innkeeper.IsInnkeeper({}), false)
        harness.equal(Innkeeper.IsInnkeeper(nil), false)
        harness.equal(Innkeeper.IsInnkeeper("132052"), false)
        harness.equal(Innkeeper.IsInnkeeper({ "x", 132052, { icon = "132052" }, { id = 132052 } }), false)
    end,

    ["innkeeper: hurt, fainted and well conversations; placeholders filled; replies"] = function(harness)
        local addon = fresh(harness)
        local Innkeeper, Data = addon.Innkeeper, addon.NpcDialogueData.INNKEEPER
        harness.equal(Innkeeper.Kind({ wounded = 0, fainted = 0 }), "well")
        harness.equal(Innkeeper.Kind({ wounded = 2, fainted = 0 }), "hurt")
        harness.equal(Innkeeper.Kind({ wounded = 2, fainted = 1 }), "fainted")
        for _, case in ipairs({ { kind = "hurt", summary = { wounded = 2, fainted = 0 } },
            { kind = "fainted", summary = { wounded = 3, fainted = 1 } }, { kind = "well", summary = { wounded = 0, fainted = 0 } } }) do
            for seed = 0, #Data.GENERIC[case.kind] - 1 do
                local conversation = Innkeeper.Conversation(INNKEEPER, case.summary, "Me-R", seed)
                harness.equal(conversation.kind, case.kind)
                harness.equal(conversation.special, false)
                harness.equal(#conversation.pages, #Data.GENERIC[case.kind][seed + 1])
                for _, page in ipairs(conversation.pages) do
                    harness.truthy(not page:find("{%w+}"), "every placeholder filled: " .. page)
                end
                if case.kind == "well" then
                    harness.equal(#conversation.replies, 1); harness.equal(conversation.replies[1].id, "leave")
                    harness.equal(conversation.replies[1].text, Data.REPLIES.well)
                else
                    harness.equal(#conversation.replies, 2)
                    harness.equal(conversation.replies[1].id, "heal"); harness.equal(conversation.replies[1].text, Data.REPLIES.heal)
                    harness.equal(conversation.replies[2].id, "leave")
                end
            end
        end
        local fainted = Innkeeper.Conversation({ npc = 1, name = "Inn|keeper" }, { wounded = 3, fainted = 1 }, "Me-Realm", 1)
        local text = table.concat(fainted.pages, " ")
        harness.truthy(text:find("3 hurt", 1, true) and text:find("1 out cold", 1, true), text)
    end,

    ["innkeeper: an innkeeper's own lines win; a missing kind falls back to the generic one; the data check covers it"] = function(harness)
        local addon = fresh(harness)
        local Innkeeper, NpcDialogue = addon.Innkeeper, addon.NpcDialogue
        addon.NpcDialogueData.INNKEEPER.NPCS[6741] = { name = "Innkeeper Norman", hurt = { { "{name} sees {wounded} hurt, {player}." } } }
        local own = Innkeeper.Conversation(INNKEEPER, { wounded = 2, fainted = 0 }, "Me-R", 5)
        harness.equal(own.special, true)
        harness.equal(own.pages[1], "Innkeeper Norman sees 2 hurt, Me.")
        harness.equal(Innkeeper.Conversation(INNKEEPER, { wounded = 0, fainted = 0 }, "Me-R", 0).special, false)
        harness.equal(#NpcDialogue.Check(), 0, table.concat(NpcDialogue.Check(), " | "))
        local problems = table.concat(NpcDialogue.Check({ REPLIES = {}, GENERIC = {}, NPCS = {}, INNKEEPER = {
            REPLIES = { heal = "Heal {team}", odd = "x" },
            GENERIC = { hurt = { { "{wounded} and {fainted} at {name}" } }, fainted = {}, well = { { "a|b" } } },
            NPCS = { [7] = { hurt = { {} }, colour = 1 } } } }), " | ")
        for _, expected in ipairs({ "INNKEEPER.REPLIES.heal: unknown placeholder {team}", "INNKEEPER.REPLIES.leave: not a text",
            "INNKEEPER.REPLIES: unknown reply odd", "INNKEEPER.GENERIC.fainted: no dialogue",
            "INNKEEPER.GENERIC.well dialogue 1 page 1: holds a \"|\"", "INNKEEPER.NPCS[7]: unknown field colour",
            "INNKEEPER.NPCS[7].hurt dialogue 1: no page" }) do
            harness.truthy(problems:find(expected, 1, true), "missing \"" .. expected .. "\" in: " .. problems)
        end
        harness.truthy(not problems:find("{wounded}", 1, true), "the innkeeper placeholders are allowed")
        harness.truthy(table.concat(NpcDialogue.Check({ REPLIES = {}, GENERIC = {}, NPCS = {} }), " | "):find("INNKEEPER: missing", 1, true))
    end,

    ["innkeeper: the parade shows the most wounded first, at most six, and counts the rest"] = function(harness)
        local addon = fresh(harness)
        local Innkeeper, Wounds = addon.Innkeeper, addon.Wounds
        local roster = {}
        for index = 1, 8 do
            roster[index] = { uid = "c" .. index }
            Wounds.Set(roster[index], index * 10, 0)
        end
        roster[9] = { uid = "full" }
        local parade = Innkeeper.Parade(Wounds.HealAll(roster, 0))
        harness.equal(#parade.steps, Innkeeper.PARADE_MAX)
        harness.equal(parade.more, 2)
        harness.equal(parade.steps[1].uid, "c1", "the most wounded first")
        harness.equal(parade.steps[6].uid, "c6")
        for _, companion in ipairs(roster) do harness.equal(Wounds.Pct(companion, 0), Wounds.FULL) end
        local few = Innkeeper.Parade({ { companion = roster[1], pct = 0 } })
        harness.equal(#few.steps, 1); harness.equal(few.more, 0)
        harness.equal(#Innkeeper.Parade({}).steps, 0)
        harness.truthy(Innkeeper.PARADE_SECONDS <= 1 and Innkeeper.RISE_SECONDS < Innkeeper.PARADE_SECONDS)
        harness.truthy(Innkeeper.Seed(6741, NOW) ~= Innkeeper.Seed(6741, NOW + 3600), "the next hour may pick another dialogue")
    end,
}
