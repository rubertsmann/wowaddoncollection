-- The dungeons WoW Forever added, Onyxia's Lair and Hyjal Summit (Core/Data/ForeverDungeonData.lua): every boss can field, has its lines and exactly one move.
local DEVELOPMENT = { development = true }

local function planned(addon)
    return addon.ForeverDungeonData.DUNGEONS
end

return {
    ["forever dungeons: a release and the dev build both have all nine, Onyxia's Lair and Hyjal Summit"] = function(harness)
        for _, addon in ipairs({ harness.addon(), harness.addon(DEVELOPMENT) }) do
            local bosses = 0
            for _, dungeon in ipairs(planned(addon)) do
                bosses = bosses + #dungeon.bosses
                harness.truthy(addon.Dungeons.Info(dungeon.key), dungeon.key)
                harness.equal(addon.Dungeons.INSTANCES[dungeon.instance], dungeon.key)
            end
            harness.equal(#addon.DungeonData.DUNGEONS, 19 + 9 + 2)
            harness.equal(bosses, 67 + 1 + 13)
        end
    end,

    ["forever dungeons: the release zip has the data file"] = function(harness)
        local file = assert(io.open("tools/pipeline.json", "rb"))
        local settings = file:read("*a")
        file:close()
        harness.equal(settings:find("ForeverDungeonData", 1, true), nil, "tools/pipeline.json, dev > only")
    end,

    ["forever dungeons: a checked dungeon holds no guessed creature"] = function(harness)
        for _, dungeon in ipairs(planned(harness.addon(DEVELOPMENT))) do
            for _, list in ipairs({ dungeon.bosses, dungeon.trash }) do
                for _, creature in ipairs(list) do
                    harness.truthy(not (dungeon.checked and creature.guess), dungeon.key .. ": " .. creature.n.enUS .. " is a stand-in")
                end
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
            harness.equal(own, math.min(2, #dungeon.bosses), dungeon.key .. ": own moves")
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

    ["forever dungeons: the browser map keeps every dungeon apart, the largest ring fits"] = function(harness)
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

    ["forever dungeons: every boss leads a team of its dungeon's creatures, a full one everywhere but in Onyxia's Lair"] = function(harness)
        local addon = harness.addon(DEVELOPMENT)
        for _, dungeon in ipairs(planned(addon)) do
            local size = dungeon.key == "onyxia" and #dungeon.trash + 1 or addon.Duel.TEAM_LIMIT
            local own = {}
            for _, creature in ipairs(dungeon.trash) do own[creature.npc] = true end
            for index, boss in ipairs(dungeon.bosses) do
                local npc = addon.Dungeons.DialogNpc(dungeon.key, index)
                local team = addon.DungeonRun.Team(npc)
                harness.equal(#team, size, dungeon.key .. " boss " .. index)
                harness.equal(team[size].npc, boss.npc)
                for place = 1, size - 1 do harness.truthy(own[team[place].npc], dungeon.key .. ": " .. team[place].n) end
            end
        end
    end,

    ["forever dungeons: Onyxia's Lair is open in the browser and recognised inside, the other raids stay locked"] = function(harness)
        local addon = harness.addon()
        local Dungeons = addon.Dungeons
        harness.equal(Dungeons.BubbleDungeon({ instance = { kind = "raid", id = 249 } }), "onyxia")
        harness.equal(Dungeons.BubbleDungeon({ instance = { kind = "raid", id = 409 } }), nil)
        local found = 0
        for _, entry in ipairs(addon.Model.DungeonBrowserEntries("enUS")) do
            if entry.key == "onyxia" then
                found = found + 1
                harness.equal(entry.raid, nil); harness.equal(entry.total, 1); harness.equal(entry.name, "Onyxia's Lair")
            end
        end
        harness.equal(found, 1)
        harness.equal(Dungeons.Creature(10184).cls, "worldboss")
        harness.equal(addon.DungeonRun.Refusal("onyxia", 1), nil)
    end,

    ["forever dungeons: Hyjal Summit is open in the browser with 13 bosses, recognised inside, and its fights differ"] = function(harness)
        local addon = harness.addon()
        local Dungeons = addon.Dungeons
        harness.equal(Dungeons.BubbleDungeon({ instance = { kind = "raid", id = 2981 } }), "hyjalsummit")
        harness.truthy(Dungeons.CONFIRMED[2981])
        local found = 0
        for _, entry in ipairs(addon.Model.DungeonBrowserEntries("enUS")) do
            if entry.key == "hyjalsummit" then
                found = found + 1
                harness.equal(entry.raid, nil); harness.equal(entry.total, 13); harness.equal(entry.name, "Hyjal Summit")
            end
        end
        harness.equal(found, 1)
        local teams, faced = {}, {}
        for index = 1, 13 do
            local ids = {}
            for place, creature in ipairs(addon.DungeonRun.Team(Dungeons.DialogNpc("hyjalsummit", index))) do
                harness.truthy(not ids[creature.npc], "twice in the team of boss " .. index)
                ids[place], ids[creature.npc], faced[creature.npc] = creature.npc, true, true
            end
            local key = {}
            for place = 1, #ids - 1 do key[place] = ids[place] end
            key = table.concat(key, " ")
            harness.truthy(not teams[key], "boss " .. index .. " has the team of another boss"); teams[key] = true
        end
        for _, creature in ipairs(addon.ForeverDungeonData.DUNGEONS[#addon.ForeverDungeonData.DUNGEONS].trash) do
            harness.truthy(faced[creature.npc], creature.n.enUS .. " is in no fight")
        end
    end,
}
