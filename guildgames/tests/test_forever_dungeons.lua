-- The dungeons WoW Forever added (Core/Data/ForeverDungeonData.lua): every boss can field, has its lines and exactly one move.
local DEVELOPMENT = { development = true }

local function planned(addon)
    return addon.ForeverDungeonData.DUNGEONS
end

return {
    ["forever dungeons: a release and the dev build both have all nine"] = function(harness)
        for _, addon in ipairs({ harness.addon(), harness.addon(DEVELOPMENT) }) do
            local bosses = 0
            for _, dungeon in ipairs(planned(addon)) do
                bosses = bosses + #dungeon.bosses
                harness.truthy(addon.Dungeons.Info(dungeon.key), dungeon.key)
                harness.equal(addon.Dungeons.INSTANCES[dungeon.instance], dungeon.key)
            end
            harness.equal(#addon.DungeonData.DUNGEONS, 19 + 9)
            harness.equal(bosses, 67)
        end
    end,

    ["forever dungeons: the release zip has the data file"] = function(harness)
        local file = assert(io.open("tools/pipeline.json", "rb"))
        local settings = file:read("*a")
        file:close()
        harness.equal(settings:find("ForeverDungeonData", 1, true), nil, "tools/pipeline.json, dev > only")
    end,

    ["forever dungeons: a checked dungeon holds no guessed boss"] = function(harness)
        for _, dungeon in ipairs(planned(harness.addon(DEVELOPMENT))) do
            for _, boss in ipairs(dungeon.bosses) do
                harness.truthy(not (dungeon.checked and boss.guess), dungeon.key .. ": " .. boss.n.enUS .. " is a stand-in")
            end
        end
    end,

    ["forever dungeons: every boss can field, is new, and is named in both languages"] = function(harness)
        local addon = harness.addon()
        local seen = {}
        for _, dungeon in ipairs(planned(addon)) do
            harness.truthy(dungeon.n.enUS and dungeon.n.deDE and dungeon.lo <= dungeon.hi and dungeon.hi <= 63, dungeon.key)
            harness.equal(#addon.Dungeons.Bosses(dungeon.key), #dungeon.bosses)
            for _, boss in ipairs(dungeon.bosses) do
                local name = boss.n.enUS
                harness.truthy(not seen[boss.npc], name .. " twice")
                seen[boss.npc] = true
                harness.truthy(boss.n.deDE and boss.n.deDE ~= "", name .. ": no German name")
                harness.truthy(addon.CreatureLibrary.CanField(addon.Dungeons.Creature(boss.npc)), name .. " cannot field")
                harness.equal(addon.Dungeons.BossOf(boss.npc), dungeon.key, name)
            end
        end
    end,

    ["forever dungeons: the last two bosses have an own move for their creature type, the others a free skill once per dungeon"] = function(harness)
        local addon = harness.addon(DEVELOPMENT)
        local catalog = addon.DuelAbilities
        for _, dungeon in ipairs(planned(addon)) do
            local own, skills = 0, {}
            for _, boss in ipairs(dungeon.bosses) do
                local name = boss.n.enUS
                harness.truthy((boss.move == nil) ~= (boss.skill == nil), name .. ": one of skill and move")
                local skill = catalog.BossSkill(boss.npc)
                harness.truthy(skill, name .. " teaches nothing")
                if boss.move then
                    own = own + 1
                    harness.equal(skill.id, "boss" .. boss.npc); harness.equal(skill.name, boss.move.name)
                    harness.equal(catalog.CREATURE_TYPES[skill.learners[1]], boss.ty, name .. ": learners")
                    harness.truthy(addon.Items.Get("tomeBoss" .. boss.npc), name .. ": no book")
                else
                    harness.equal(skill.id, boss.skill)
                    harness.truthy(not skill.boss and not skill.learners and skill.rarity ~= "legendary", name .. ": " .. boss.skill)
                    harness.truthy(not skills[boss.skill], dungeon.key .. ": " .. boss.skill .. " twice")
                    skills[boss.skill] = true
                end
            end
            harness.equal(own, 2, dungeon.key .. ": own moves")
        end
        local names = {}
        for _, ability in ipairs(catalog.LIST) do
            if not ability.replaced then
                harness.truthy(not names[ability.name], "two abilities are called " .. ability.name)
                names[ability.name] = true
            end
        end
    end,

    ["forever dungeons: every boss has its own lines and the dialogue check finds no problem"] = function(harness)
        local addon = harness.addon(DEVELOPMENT)
        local problems = addon.NpcDialogue.Check()
        harness.equal(#problems, 0, table.concat(problems, " | "))
        for _, dungeon in ipairs(planned(addon)) do
            for _, boss in ipairs(dungeon.bosses) do
                local entry = addon.NpcDialogue.Entry(boss.npc)
                harness.equal(entry and entry.name, boss.n.enUS)
                harness.truthy(#entry.dialogues >= 1 and entry.fight and entry.leave and entry.won[1] and entry.lost[1], entry.name)
            end
        end
    end,

    ["forever dungeons: a boss can be challenged whether or not it is there: only the bosses before it count"] = function(harness)
        local addon = harness.addon(DEVELOPMENT)
        local Run = addon.DungeonRun
        for _, dungeon in ipairs(planned(addon)) do
            for index, boss in ipairs(dungeon.bosses) do
                harness.equal(Run.Refusal(dungeon.key, index), nil, boss.n.enUS)
                harness.equal(Run.Refusal(dungeon.key, index + 1), dungeon.bosses[index + 1] and "locked" or "boss")
                Run.Finish(addon.Dungeons.DialogNpc(dungeon.key, index), "a", 1000 + index)
            end
            harness.equal(Run.Next(dungeon.key), nil, dungeon.key)
        end
    end,

    ["forever dungeons: the browser map keeps all 28 dungeons apart, the largest ring fits"] = function(harness)
        local Model = harness.addon(DEVELOPMENT).Model
        for _, locale in ipairs({ "enUS", "deDE" }) do
            local entries = Model.DungeonBrowserEntries(locale)
            local layout, rects = Model.DungeonBrowserLayout(entries), {}
            for index, cell in ipairs(layout.cells) do
                for _, name in ipairs({ "crown", "icon", "name", "count" }) do rects[#rects + 1] = cell[name] end
                if entries[index].total > 0 then
                    local half = Model.DungeonRingLayout(entries[index].total).width / 2
                    harness.truthy(cell.cx >= half and cell.cx + half <= layout.width and cell.cy >= half and cell.cy + half <= layout.height,
                        entries[index].name)
                end
            end
            for a = 1, #rects do
                for b = a + 1, #rects do
                    local one, two = rects[a], rects[b]
                    harness.truthy(one.right <= two.left or two.right <= one.left or one.bottom <= two.top or two.bottom <= one.top, a .. " / " .. b)
                end
            end
        end
    end,

    ["forever dungeons: a boss duel works in every one of them: without known trash the boss fights alone"] = function(harness)
        local addon = harness.addon(DEVELOPMENT)
        for _, dungeon in ipairs(planned(addon)) do
            for index, boss in ipairs(dungeon.bosses) do
                local npc = addon.Dungeons.DialogNpc(dungeon.key, index)
                local team = addon.DungeonRun.Team(npc)
                harness.equal(#team, 1, dungeon.key .. " boss " .. index)
                harness.equal(team[1].npc, boss.npc)
            end
        end
    end,
}
