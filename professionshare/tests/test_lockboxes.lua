-- Lockboxes: the built-in box list, the skill a set of boxes needs, the rogue dropdown order

return {
    ["lockboxes: a known box has a skill, anything else none"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Lockboxes.Skill(4632), 1)
        harness.equal(addon.Lockboxes.Skill(4638), 225)
        harness.equal(addon.Lockboxes.Skill(2589), nil)        -- linen cloth
        harness.equal(addon.Lockboxes.Skill("4632"), nil)
        harness.truthy(addon.Lockboxes.IsLockbox(16885))
        harness.equal(addon.Lockboxes.IsLockbox(2589), false)
    end,

    ["lockboxes: the highest box decides; one unknown item makes the set not a lockbox set"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Lockboxes.RequiredSkill({ 4632, 4634, 4633 }), 70)
        harness.equal(addon.Lockboxes.RequiredSkill({ 4632, 2589 }), nil)
        harness.equal(addon.Lockboxes.RequiredSkill({}), nil)
    end,

    ["lockboxes: a skill read from the tooltip wins over the list and adds unknown boxes"] = function(harness)
        local addon = harness.addon()
        harness.truthy(addon.Lockboxes.Learn(4638, 200))
        harness.equal(addon.Lockboxes.Skill(4638), 200)
        harness.truthy(addon.Lockboxes.Learn(99999, 300))
        harness.truthy(addon.Lockboxes.IsLockbox(99999))
        harness.equal(addon.Lockboxes.Learn(99998, 0), false)
        harness.equal(addon.Lockboxes.Learn(99998, 5000), false)
        addon.Lockboxes.learned[4638], addon.Lockboxes.learned[99999] = nil, nil
    end,

    ["lockboxes: can open is true, false or nil for an unknown skill"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Lockboxes.CanOpen(100, { 4634 }), true)
        harness.equal(addon.Lockboxes.CanOpen(69, { 4634 }), false)
        harness.equal(addon.Lockboxes.CanOpen(nil, { 4634 }), nil)
        harness.equal(addon.Lockboxes.CanOpen(300, { 2589 }), false)
    end,

    ["lockboxes: dropdown: able first (online, then last seen), unknown skill next, too low last, me left out"] = function(harness)
        local addon = harness.addon()
        local ranked = addon.Lockboxes.RankRogues({
            { name = "Low-R", skill = 50, online = true },
            { name = "Unknown-R", online = true },
            { name = "Offline-R", skill = 200, online = false, lastSeen = 500 },
            { name = "Older-R", skill = 200, online = false, lastSeen = 100 },
            { name = "Online-R", skill = 100, online = true },
            { name = "Me-R", skill = 300, online = true },
        }, { 4634 }, "Me-R")
        local names = {}
        for index, rogue in ipairs(ranked) do names[index] = rogue.name end
        harness.equal(table.concat(names, ","), "Online-R,Offline-R,Older-R,Unknown-R,Low-R")
        harness.equal(ranked[1].canOpen, true); harness.equal(ranked[4].canOpen, nil); harness.equal(ranked[5].canOpen, false)
        harness.equal(ranked[5].needed, 70)
    end,
}
