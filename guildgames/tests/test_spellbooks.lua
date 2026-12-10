-- Spellbooks: one item per duel ability, teaching it to a companion in place of one of its 4 moves.
local NOW = 1794873600

-- an addon with two caught critters (type 8); returns addon and the roster
local function withCritters(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "A-R"
    local entry = addon.AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 8 } }, NOW)
    entry.caught = 2
    assert(addon.AzeCaught.Select(100, NOW))
    return addon, addon.AzeCaught.Roster()
end

return {
    ["spellbooks: one unlisted book per ability, ids stable, priced by rarity"] = function(harness)
        local addon = harness.addon()
        local Items, DuelAbilities = addon.Items, addon.DuelAbilities
        local books = 0
        for _, item in ipairs(Items.CATALOG) do
            if item.kind == "spellbook" then
                books = books + 1
                local ability = DuelAbilities.Get(item.ability)
                harness.truthy(ability, item.id .. ": ability")
                harness.equal(item.id, Items.BookID(ability.id))
                harness.equal(item.group, "spellbooks"); harness.equal(item.unlisted, true)
                harness.equal(item.price, DuelAbilities.RARITIES[ability.rarity].bookPrice * 10000)
                harness.equal(item.icon, ability.icon)
            end
        end
        harness.equal(books, #DuelAbilities.LIST)
        harness.equal(Items.BookID("flameLash"), "tomeFlameLash")
        harness.truthy(Items.Get("tomeEmberSpit"), "a book by its stable id")
        harness.equal(Items.BuyRefusal("tomeEmberSpit", "A-R"), "unlisted", "not sold in the Shop list")
    end,

    ["spellbooks: teach replaces the slot, uses the book up, and nothing comes back"] = function(harness)
        local addon, roster = withCritters(harness)
        local Items = addon.Items
        local uid = roster[1].uid
        harness.equal(Items.Give("tomeRake", "test"), 1)
        local ok, result = Items.Use("tomeRake", { teach = { uid = uid, slot = 2 } })
        harness.truthy(ok, tostring(result))
        harness.equal(result.old, "block"); harness.equal(result.new, "rake")
        harness.equal(table.concat(addon.AzeCaught.Companion(uid).mv, ","), "attack,rake,guard,focus")
        harness.equal(Items.Count("tomeRake"), 0, "the book is used up")
        harness.equal(table.concat(addon.DuelAbilities.MovesOf(roster[2]), ","), "attack,block,guard,focus", "the other one is untouched")
        local character = addon.Store.Character()
        character.caught = addon.Utility.DeepCopy(character.caught)
        addon.AzeCaught.SanitizePersisted(character, "A-R")
        harness.equal(table.concat(addon.AzeCaught.Companion(uid).mv, ","), "attack,rake,guard,focus", "kept across a load")
    end,

    ["spellbooks: teach refused for the wrong type, a known move, a bad slot, a duel; the book is kept (RF3, RF5)"] = function(harness)
        local addon, roster = withCritters(harness)
        local Items, DuelAbilities = addon.Items, addon.DuelAbilities
        local uid = roster[1].uid
        Items.Give("tomeDragonfire", "test"); Items.Give("tomeRake", "test")
        local function refused(id, context, reason)
            local ok, why = Items.Use(id, context)
            harness.equal(ok, nil); harness.equal(why, reason)
        end
        refused("tomeDragonfire", { teach = { uid = uid, slot = 1 } }, "type")
        harness.equal(Items.Count("tomeDragonfire"), 1, "a bound book stays for a fitting companion later")
        refused("tomeRake", { teach = { uid = uid, slot = 1 }, busy = true }, "busy")
        refused("tomeRake", { teach = { uid = uid, slot = 5 } }, "slot")
        refused("tomeRake", { teach = { uid = uid, slot = 0.5 } }, "slot")
        refused("tomeRake", { teach = { uid = "u999", slot = 1 } }, "companion")
        refused("tomeRake", {}, "teach")
        assert(Items.Use("tomeRake", { teach = { uid = uid, slot = 1 } }))
        Items.Give("tomeRake", "test")
        refused("tomeRake", { teach = { uid = uid, slot = 3 } }, "known")
        harness.equal(Items.Count("tomeRake"), 1)
        harness.equal(DuelAbilities.TeachRefusal(roster[1], 1, "nova"), "unknown")
        harness.equal(table.concat(DuelAbilities.MovesOf(roster[1]), ","), "rake,block,guard,focus", "refusals change nothing")
        -- a retired ability: its book stays in the inventory, it teaches no more (RF2)
        DuelAbilities.Get("headbutt").retired = true
        Items.Give("tomeHeadbutt", "test")
        refused("tomeHeadbutt", { teach = { uid = uid, slot = 2 } }, "retired")
        Items.SanitizePersisted(addon.AzeCaught.State())
        harness.equal(Items.Count("tomeHeadbutt"), 1)
    end,

    ["spellbooks: damage check and the base moves can be replaced"] = function(harness)
        local DuelAbilities = harness.addon().DuelAbilities
        harness.equal(DuelAbilities.HasDamage({ "attack", "block", "guard", "focus" }), true)
        harness.equal(DuelAbilities.HasDamage({ "block", "guard", "focus", "toughenHide" }), false)
        local companion = { st = { type = 1 }, mv = { "block", "guard", "focus", "toughenHide" } }
        harness.equal(DuelAbilities.Teach(companion, 1, "rake"), "block")
        harness.equal(DuelAbilities.TypeOf(companion), 1)
        harness.equal(DuelAbilities.TypeOf({}), 0)
    end,

    ["spellbooks: a roster companion's creature type comes from its NPC's seen-list entry"] = function(harness)
        local addon, roster = withCritters(harness)
        local DuelAbilities = addon.DuelAbilities
        harness.equal(roster[1].st, nil, "a roster entry keeps no stats")
        harness.equal(DuelAbilities.TypeOf(roster[1]), 8, "critter, not unknown")
        harness.equal(DuelAbilities.TypeName(DuelAbilities.TypeOf(roster[1])), "critter")
        local onlyOthers
        for _, entry in ipairs(DuelAbilities.LIST) do
            if entry.learnerIDs and not entry.learnerIDs[8] and not entry.retired then onlyOthers = entry break end
        end
        local critterOnly
        for _, entry in ipairs(DuelAbilities.LIST) do
            if entry.learnerIDs and entry.learnerIDs[8] and not entry.retired then critterOnly = entry break end
        end
        if onlyOthers then harness.equal(DuelAbilities.TeachRefusal(roster[1], 1, onlyOthers.id), "type") end
        if critterOnly then harness.equal(DuelAbilities.TeachRefusal(roster[1], 1, critterOnly.id), nil, "a type-bound ability it may learn") end
        harness.equal(DuelAbilities.TypeOf({ npc = 424242 }), 0, "an NPC never seen: unknown")
    end,
}
