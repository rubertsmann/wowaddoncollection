-- The companion box and the party: party = the active list, box = every other companion (frozen); moves between
-- them, the catch rule, the innkeeper's rest, the one-time introduction, the box window's layout and drop targets, the
-- NPC duel refusal without a party.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.again, addon.AzeCaught.forceNextCatch = {}, false
    addon.AzeCaught.State().firstCatchDone = true
    return addon
end

local function catch(addon, npc, serial, classification)
    local AzeCaught = addon.AzeCaught
    local guid = ("Creature-0-1-2-3-%d-%08X"):format(npc, serial)
    AzeCaught.lastThrowAt = nil
    assert(AzeCaught.Throw({ guid = guid, health = 0.1, name = "Npc" .. npc, level = 10 + serial, classification = classification }, 10, serial * 10, NOW))
    AzeCaught.forceNextCatch = true
    local result = assert(AzeCaught.OnDeath(guid, ME, serial * 10 + 1, NOW + serial, function() return 0.99 end))
    assert(result.caught, "caught")
    return result, AzeCaught.Companion(result.uid)
end

-- `count` companions; the first `party` stay in the party, the rest go into the box. Returns them in catch order.
local function setup(addon, count, party)
    local list = {}
    for index = 1, count do
        local _, companion = catch(addon, 100 + index, index)
        list[index] = companion
    end
    for index = party + 1, count do
        if addon.AzeCaught.IsActive(list[index].uid) then assert(addon.AzeCaught.MoveToBox(list[index].uid, NOW)) end
    end
    return list
end

local function uids(list)
    local out = {}
    for index, companion in ipairs(list) do out[index] = companion.uid end
    return table.concat(out, ",")
end

return {
    ["box: a box companion fills a free socket at the end; the shown one stays shown"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = setup(addon, 4, 2)
        harness.equal(uids(AzeCaught.Party()), uids({ list[1], list[2] }))
        harness.truthy(AzeCaught.IsBoxed(list[3].uid) and not AzeCaught.IsBoxed(list[1].uid))
        harness.truthy(list[3].restAt ~= nil, "a boxed companion is frozen")
        local companion = assert(AzeCaught.MoveToParty(list[4].uid, 6, NOW))
        harness.truthy(companion == list[4])
        harness.equal(uids(AzeCaught.Party()), uids({ list[1], list[2], list[4] }), "any free socket adds at the end")
        harness.truthy(AzeCaught.Shown() == list[1], "the shown one stays")
        harness.equal(list[4].restAt, nil, "it wakes up")
    end,

    ["box: dropping on a party member swaps them; a shown one is replaced as the shown one; a training stops"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Arena = addon.AzeCaught, addon.Arena
        local list = setup(addon, 3, 2)
        Arena.State().trainings = { [list[1].uid] = { stat = "atk", done = NOW + 600 } }
        local companion, refusal, trainingCancelled = AzeCaught.MoveToParty(list[3].uid, 1, NOW)
        harness.truthy(companion == list[3], tostring(refusal))
        harness.truthy(trainingCancelled, "the swapped-out companion's training stopped")
        harness.equal(uids(AzeCaught.Party()), uids({ list[3], list[2] }), "it takes the same place")
        harness.truthy(AzeCaught.IsBoxed(list[1].uid) and list[1].restAt ~= nil, "the other one is in the box, frozen")
        harness.truthy(AzeCaught.Shown() == list[3], "the shown one was swapped: the new one is shown")
        harness.equal(Arena.TrainingOf(list[1].uid), nil)
    end,

    ["box: the first of the party is the main companion; a new first one is shown, paging does not change it"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = setup(addon, 5, 4)
        local function main(companion, shown, label)
            harness.truthy(AzeCaught.Main() == companion, label .. ": main")
            harness.truthy(AzeCaught.Shown() == shown, label .. ": shown")
        end
        main(list[1], list[1], "start")
        AzeCaught.SetShown(list[3].uid); main(list[1], list[3], "paging keeps the main one")
        assert(AzeCaught.ReorderParty(list[2].uid, 4)); main(list[1], list[3], "an order behind the first place")
        assert(AzeCaught.ReorderParty(list[2].uid, 1)); main(list[2], list[2], "a new first one by swap")
        AzeCaught.SetShown(list[3].uid)
        assert(AzeCaught.ReorderParty(list[2].uid, 6)); main(AzeCaught.Party()[1], AzeCaught.Party()[1], "the first one moved to the end")
        AzeCaught.SetShown(list[3].uid)
        assert(AzeCaught.MoveToParty(list[5].uid, 1, NOW)); main(list[5], list[5], "from the box to place 1")
        AzeCaught.SetShown(AzeCaught.Party()[3].uid)
        local second = AzeCaught.Party()[2]
        assert(AzeCaught.MoveToBox(list[5].uid, NOW)); main(second, second, "the main one left")
        AzeCaught.SetShown(AzeCaught.Party()[2].uid)
        local loaded = harness.load(harness.addon({ now = NOW }), { schema = 3, games = {}, me = ME, caught = AzeCaught.State() }).caught
        harness.equal(loaded.shownID, second.uid, "a login shows the main companion")
        for _, companion in ipairs(AzeCaught.Party()) do assert(AzeCaught.MoveToBox(companion.uid, NOW)) end
        main(nil, nil, "an empty party")
    end,

    ["box: reorder swaps two places, a free place moves to the end; storing takes one out; refusals"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = setup(addon, 5, 4)
        assert(AzeCaught.ReorderParty(list[4].uid, 1))
        harness.equal(uids(AzeCaught.Party()), uids({ list[4], list[2], list[3], list[1] }), "the two swap")
        assert(AzeCaught.ReorderParty(list[4].uid, 6))
        harness.equal(uids(AzeCaught.Party()), uids({ list[2], list[3], list[1], list[4] }), "a free place = the last one, the others close up")
        assert(AzeCaught.ReorderParty(list[1].uid, 1))
        harness.equal(uids(AzeCaught.Party()), uids({ list[1], list[3], list[2], list[4] }))
        harness.truthy(AzeCaught.Shown() == list[1], "the main companion is shown")
        harness.equal(select(2, AzeCaught.ReorderParty(list[4].uid, 4)), "same")
        harness.equal(select(2, AzeCaught.ReorderParty(list[5].uid, 1)), "boxed")
        harness.equal(select(2, AzeCaught.MoveToBox(list[5].uid, NOW)), "boxed")
        harness.equal(select(2, AzeCaught.MoveToParty("u999", 1, NOW)), "unknown")
        harness.equal(select(2, AzeCaught.MoveToParty(list[5].uid, 0, NOW)), "slot")
        harness.equal(select(2, AzeCaught.MoveToParty(list[5].uid, "x", NOW)), "slot")
        assert(AzeCaught.MoveToBox(list[2].uid, NOW))
        harness.equal(uids(AzeCaught.Party()), uids({ list[1], list[3], list[4] }))
        -- the party empty: allowed; nothing is shown then
        for _, companion in ipairs(AzeCaught.Party()) do assert(AzeCaught.MoveToBox(companion.uid, NOW)) end
        harness.equal(#AzeCaught.Party(), 0); harness.equal(AzeCaught.Shown(), nil)
        harness.equal(#AzeCaught.Boxed(), 5)
        assert(AzeCaught.MoveToParty(list[5].uid, 3, NOW))
        harness.truthy(AzeCaught.Shown() == list[5], "the first one back is shown")
        -- read-only saved data: nothing moves
        addon.Store.db.readonly = true
        harness.equal(select(2, AzeCaught.MoveToParty(list[1].uid, 1, NOW)), "readonly")
        harness.equal(select(2, AzeCaught.MoveToBox(list[5].uid, NOW)), "readonly")
    end,

    ["box: a full party sends a catch and a restore code into the box"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        setup(addon, AzeCaught.MAXIMUM_ACTIVE, AzeCaught.MAXIMUM_ACTIVE)
        local result, companion = catch(addon, 900, 9)
        harness.truthy(result.boxed and not result.companion)
        harness.truthy(AzeCaught.IsBoxed(companion.uid) and companion.restAt ~= nil)
        local restored = assert(AzeCaught.Restore("GGR1;6500;55;elite;19;5;0;89;83;89;100;40;1;0;10;1;0;0;Tyrant Saur", NOW))
        harness.truthy(AzeCaught.IsBoxed(restored.uid), "a restore with a full party waits in the box")
        harness.equal(#AzeCaught.Party(), AzeCaught.MAXIMUM_ACTIVE)
    end,

    ["box: the sorts (newest, level, rarity, type) are stable; NextBoxSort cycles"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = setup(addon, 5, 1)
        list[2].lvl, list[3].lvl, list[4].lvl, list[5].lvl = 30, 10, 30, 20
        list[3].cls = "worldboss"
        list[2].ty, list[3].ty, list[4].ty, list[5].ty = 7, 1, 1, 2
        harness.equal(uids(AzeCaught.Boxed("new")), uids({ list[5], list[4], list[3], list[2] }), "newest catch first")
        harness.equal(uids(AzeCaught.Boxed()), uids(AzeCaught.Boxed("new")), "the default is newest")
        local function duelLevel(companion) return addon.Arena.DuelLevel(addon.Arena.Fighter(companion)) end
        local function newer(left, right) return (left.info and left.info.at or 0) >= (right.info and right.info.at or 0) end
        local byLevel = AzeCaught.Boxed("level")
        harness.equal(#byLevel, 4)
        for index = 2, #byLevel do
            local before, after = byLevel[index - 1], byLevel[index]
            harness.truthy(duelLevel(before) > duelLevel(after) or (duelLevel(before) == duelLevel(after) and newer(before, after)),
                "highest DLvl first, ties newest first: " .. uids(byLevel))
        end
        harness.equal(AzeCaught.Boxed("rarity")[1].uid, list[3].uid, "the boss first")
        local byType = AzeCaught.Boxed("type")
        harness.equal(byType[#byType].uid, list[2].uid, "by type: the type 7 one last")
        harness.equal(byType[3].uid, list[5].uid, "type 2 after type 1")
        harness.truthy(duelLevel(byType[1]) >= duelLevel(byType[2]), "within a type the higher DLvl first")
        harness.equal(AzeCaught.NextBoxSort("new"), "level"); harness.equal(AzeCaught.NextBoxSort("type"), "new")
        harness.equal(AzeCaught.NextBoxSort("junk"), "new")
    end,

    ["box: the innkeeper's rest heals the party and fills every need; the box is not touched"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Wounds = addon.AzeCaught, addon.Wounds
        local list = setup(addon, 3, 2)
        list[1].hunger, list[1].thirst, list[1].asleep, list[1].starve = 5, 0, 30, 12
        list[1].zones.hunger, list[1].zones.thirst = "critical", "empty"
        Wounds.Set(list[2], 40, NOW)
        list[3].hunger = 10
        Wounds.Set(list[3], 10, NOW)
        local rested = addon.Innkeeper.RestParty(AzeCaught.Party(), NOW)
        harness.equal(#rested, 2, "both party members show in the parade")
        harness.truthy(rested[1].companion == list[2], "the wounded one first")
        for index = 1, 2 do
            for _, need in ipairs(AzeCaught.NEEDS) do harness.equal(list[index][need], 100, need) end
            harness.equal(list[index].zones.hunger, "ok")
            harness.equal(Wounds.Pct(list[index], NOW), Wounds.FULL)
        end
        harness.equal(list[1].asleep, nil, "it wakes up"); harness.equal(list[1].starve, 0)
        harness.equal(list[3].hunger, 10, "the box keeps its needs"); harness.equal(Wounds.Pct(list[3], NOW), 10, "and its wounds")
        harness.equal(#addon.Innkeeper.RestParty(AzeCaught.Party(), NOW), 0, "nothing to do: an empty parade")
    end,

    ["box: the introduction runs once per character, with the counts"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        setup(addon, 4, 1)
        local counts = AzeCaught.BoxIntroduction()
        harness.truthy(counts and counts.party == 1 and counts.box == 3)
        harness.equal(AzeCaught.BoxIntroduction(), nil, "only once")
        local loaded = harness.load(harness.addon({ now = NOW }), { schema = 3, games = {}, me = ME, caught = AzeCaught.State() })
        harness.equal(loaded.caught.boxHintShown, true, "the flag survives a reload")
        for uid, companion in pairs(loaded.caught.roster) do
            harness.equal(companion.uid, uid)
        end
        harness.equal(#loaded.caught.activeIDs, 1, "no new roster fields: the party is the active list")
    end,

    ["box: the window layout has no overlap at 0, 1, a full page and many pages"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local cases = {}
        for _, mode in ipairs({ "box", "look", "party" }) do
            for _, case in ipairs({ { 0, 1 }, { 1, 1 }, { 12, 1 }, { 13, 2 }, { 250, 21 }, { 250, 99 } }) do
                cases[#cases + 1] = { case[1], case[2], mode }
            end
        end
        for _, case in ipairs(cases) do
            local layout = Model.CompanionBoxLayout(case[1], case[2], case[3])
            local label = case[3] .. ": " .. case[1] .. " boxed, page " .. case[2]
            harness.equal(#layout.sockets, addon.AzeCaught.MAXIMUM_ACTIVE, label)
            harness.truthy(#layout.slots <= Model.BOX_PER_PAGE, label)
            local hud = {}
            for _, rect in ipairs(layout.rects) do
                harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                    label .. ": " .. rect.name .. " inside the window")
                if rect.layer == "hud" then hud[#hud + 1] = rect end
            end
            for first = 1, #hud do
                for second = first + 1, #hud do
                    local a, b = hud[first], hud[second]
                    local apart = a.right + 2 <= b.left or b.right + 2 <= a.left or a.bottom + 2 <= b.top or b.bottom + 2 <= a.top
                    harness.truthy(apart, label .. ": " .. a.name .. " and " .. b.name .. " overlap")
                end
            end
            for _, slot in ipairs(layout.slots) do
                local ring = layout.byName.ring
                harness.truthy(slot.left >= ring.left and slot.right <= ring.right and slot.top >= ring.top and slot.bottom <= ring.bottom, label .. ": slot on the ring")
            end
        end
        harness.equal(Model.CompanionBoxLayout(250, 99).page, 21, "the page is clamped")
        harness.equal(Model.CompanionBoxLayout(13, 2).first, 12)
        harness.equal(#Model.CompanionBoxLayout(13, 2).slots, 1)
        harness.equal(Model.CompanionBoxLayout(12, 1).byName.previous, nil, "one page: no page buttons")
    end,

    ["box: the party view is the box's upper part; looking into the box keeps the header and the belt in place"] = function(harness)
        local Model = fresh(harness).Model
        local full, look, party = Model.CompanionBoxLayout(30, 2), Model.CompanionBoxLayout(30, 2, "look"), Model.CompanionBoxLayout(30, 2, "party")
        harness.equal(party.height, Model.BOX_PARTY_HEIGHT); harness.equal(look.height, full.height)
        for _, name in ipairs({ "icon", "close", "belt", "partyCount", "socket1", "socket6" }) do
            for _, side in ipairs({ "left", "top", "right", "bottom" }) do
                harness.equal(party.byName[name][side], full.byName[name][side], name); harness.equal(look.byName[name][side], full.byName[name][side], name)
            end
        end
        harness.equal(party.byName.fold.left, look.byName.fold.left, "the fold button stays under the cursor")
        harness.equal(full.byName.fold, nil, "none at the innkeeper")
        for _, name in ipairs({ "ring", "centre", "sort", "previous", "next", "page" }) do
            harness.equal(party.byName[name], nil, name); harness.truthy(look.byName[name], name)
        end
        harness.equal(#party.slots, 0); harness.equal(#look.slots, Model.BOX_PER_PAGE)
        -- where the ring and the gate would be, nothing answers; the sockets do
        harness.equal(Model.CompanionBoxDrop(party, "party", full.cx, full.cy), nil)
        harness.equal(Model.CompanionBoxDrop(party, "party", full.slots[4].left + 5, full.slots[4].top + 5), nil)
        harness.equal(Model.CompanionBoxDrop(party, "party", party.sockets[2].left + 5, party.sockets[2].top + 5).slot, 2)
        -- away from an innkeeper only the order changes
        harness.equal(Model.CompanionBoxAction("party", { kind = "party", slot = 1 }, 3, 2, true), "order")
        harness.equal(Model.CompanionBoxAction("party", { kind = "box" }, 3, 1, true), nil)
        harness.equal(Model.CompanionBoxAction("party", { kind = "release" }, 3, 1, true), nil)
        harness.equal(Model.CompanionBoxAction("box", { kind = "party", slot = 1 }, 3, nil, true), nil)
        harness.equal(Model.CompanionBoxAction("box", { kind = "party", slot = 5 }, 3, nil, true), nil)
        harness.equal(Model.CompanionBoxAction("box", { kind = "release" }, 3, nil, true), nil)
    end,

    ["box: drop targets and what a drop does"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local layout = Model.CompanionBoxLayout(20, 1)
        local socket = layout.sockets[3]
        local sx, sy = (socket.left + socket.right) / 2, (socket.top + socket.bottom) / 2
        harness.equal(Model.CompanionBoxDrop(layout, "box", sx, sy).slot, 3)
        harness.equal(Model.CompanionBoxDrop(layout, "box", socket.left - 5, sy).slot, 3, "a few pixels around it count")
        harness.equal(Model.CompanionBoxDrop(layout, "box", layout.cx, layout.cy).kind, "release")
        harness.equal(Model.CompanionBoxDrop(layout, "party", layout.cx, layout.cy).kind, "release")
        local onRing = layout.slots[4]
        local rx, ry = (onRing.left + onRing.right) / 2, (onRing.top + onRing.bottom) / 2
        harness.equal(Model.CompanionBoxDrop(layout, "party", rx, ry).kind, "box", "a party member onto the ring: store it")
        harness.equal(Model.CompanionBoxDrop(layout, "box", rx, ry), nil, "a box member onto the ring: nothing")
        harness.equal(Model.CompanionBoxDrop(layout, "party", 5, layout.height - 5), nil, "a corner: nothing")
        harness.equal(Model.CompanionBoxDrop(layout, "party", nil, 3), nil)
        harness.equal(Model.CompanionBoxAction("box", { kind = "party", slot = 2 }, 3), "swap")
        harness.equal(Model.CompanionBoxAction("box", { kind = "party", slot = 5 }, 3), "join")
        harness.equal(Model.CompanionBoxAction("party", { kind = "party", slot = 1 }, 3, 2), "order")
        harness.equal(Model.CompanionBoxAction("party", { kind = "party", slot = 2 }, 3, 2), nil, "its own socket: nothing")
        harness.equal(Model.CompanionBoxAction("party", { kind = "party", slot = 6 }, 3, 3), nil, "the last one past the end: nothing")
        harness.equal(Model.CompanionBoxAction("party", { kind = "box" }, 3, 1), "store")
        harness.equal(Model.CompanionBoxAction("box", { kind = "box" }, 3), nil)
        harness.equal(Model.CompanionBoxAction("box", { kind = "release" }, 3), "release")
        harness.equal(Model.CompanionBoxAction("box", nil, 3), nil)
    end,

    ["box: an NPC duel without a party is refused noparty"] = function(harness)
        local addon = fresh(harness)
        local NpcDuels = addon.NpcDuels
        local npc = { npc = 6740, name = "Innkeeper", level = 30, map = 1 }
        harness.equal(NpcDuels.Refusal(npc, { fighters = 0, boxed = 3, busy = false, combat = false }), "noparty")
        harness.equal(NpcDuels.Refusal(npc, { fighters = 0, boxed = 0, busy = false, combat = false }), "companion")
        harness.equal(select(2, NpcDuels.CanChallenge({ npc = 6740, shown = true, hostile = false, inRange = true, fighters = 0, boxed = 2 })), "noparty")
    end,
}
