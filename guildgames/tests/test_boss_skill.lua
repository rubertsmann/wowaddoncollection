-- The skill a boss fights with and gives (BossSkillData, DuelAbilities.BossSkill): dungeon bosses and the open world.

local ME, NOW = "Me-R", 1760000000

local function overworld(npc, class) return { npc = npc, name = "Somebody", level = 60, map = 1, classification = class or "worldboss", stats = { type = 7 } } end
local function win(addon, index) return addon.DungeonRun.Finish(addon.Dungeons.DialogNpc("ragefire", index, "enUS"), "a", NOW) end

return {
    ["boss skill: every assigned skill is a free catalog ability, used once per dungeon"] = function(harness)
        local addon = harness.addon()
        local catalog = addon.DuelAbilities
        local added = {}   -- the WoW Forever dungeons: a boss with a catalog skill never had a move of its own
        for _, dungeon in ipairs(addon.ForeverDungeonData.DUNGEONS) do added[dungeon.key] = true end
        for npc, id in pairs(addon.BossSkillData) do
            local ability = catalog.Get(id)
            harness.truthy(ability, npc .. ": no ability " .. tostring(id))
            harness.truthy(not ability.boss and not ability.retired and not ability.learners and ability.rarity ~= "legendary",
                npc .. ": " .. id .. " is open to every creature type and no legendary")
            harness.equal(catalog.BossSkill(npc).id, id)
        end
        for _, dungeon in ipairs(addon.DungeonData.DUNGEONS) do
            local seen, own = {}, 0
            for _, boss in ipairs(addon.Dungeons.Bosses(dungeon.key)) do
                local skill = catalog.BossSkill(boss.npc)
                harness.truthy(skill, boss.npc .. " has a skill")
                harness.truthy(not seen[skill.id], dungeon.key .. " uses " .. skill.id .. " twice"); seen[skill.id] = true
                if skill.boss then own = own + 1 end
                local move = catalog.BossMove(boss.npc)
                if not added[dungeon.key] then harness.truthy(move, boss.npc .. " has a move of its own") end
                if move then harness.equal(move.replaced, not skill.boss or nil, boss.npc .. " own move replaced") end
            end
            harness.equal(own, math.min(2, #dungeon.bosses), dungeon.key .. ": the last two bosses have an own move")
        end
    end,

    ["boss skill: a boss leads with its skill, in a dungeon and in the open world, the same every time"] = function(harness)
        local addon = harness.addon()
        local function lead(npc)
            local team = addon.NpcDuels.Team(npc, "enUS")
            harness.equal(team[#team].npc, npc.npc, "the boss fights last")
            harness.equal(#team[#team].mv, addon.DuelMoves.SLOTS)
            return team[#team].mv
        end
        for _, dungeon in ipairs(addon.DungeonData.DUNGEONS) do
            for index, boss in ipairs(addon.Dungeons.Bosses(dungeon.key)) do
                local npc = addon.Dungeons.DialogNpc(dungeon.key, index)
                harness.equal(lead(npc)[1], addon.DuelAbilities.BossSkill(boss.npc).id, "boss " .. boss.npc)
            end
        end
        local thrall = lead(overworld(4949))
        harness.equal(thrall[1], "chainLightning")
        harness.equal(table.concat(lead(overworld(4949)), ","), table.concat(thrall, ","))
    end,

    ["boss skill: neither own move nor assigned skill: a themed loadout, no book, no error"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.DuelAbilities.BossSkill(999999), nil)
        harness.equal(addon.DuelAbilities.BossSkill(nil), nil)
        local team = addon.NpcDuels.Team(overworld(999999), "enUS")
        harness.equal(#team[#team].mv, addon.DuelMoves.SLOTS)

        addon.BossSkillData[11517] = nil
        local move = addon.DuelAbilities.BossMove
        addon.DuelAbilities.BossMove = function() return nil end
        win(addon, 1)
        local result = addon.AzeCaught.DungeonCatch("ragefire", 1, ME, NOW)
        addon.DuelAbilities.BossMove = move
        harness.truthy(result and result.caught)
        harness.equal(result.book, nil); harness.equal(result.bookFull, nil)
    end,

    ["boss skill: the catch gives the skill's book; a full stack of it keeps the catch"] = function(harness)
        local addon = harness.addon()
        local Items = addon.Items
        win(addon, 1); win(addon, 2)
        harness.equal(addon.AzeCaught.DungeonCatch("ragefire", 1, ME, NOW).book, "tomeHeadbutt")
        harness.equal(Items.Count("tomeHeadbutt"), 1); harness.equal(Items.Count("tomeBoss11517"), 0)
        Items.Inventory().tomeSearingClaw = Items.MAXIMUM_STACK
        local full = addon.AzeCaught.DungeonCatch("ragefire", 2, ME, NOW)
        harness.truthy(full and full.caught, "caught anyway")
        harness.equal(full.book, nil); harness.equal(full.bookFull, "tomeSearingClaw")
    end,

    ["boss skill: a replaced own move: the shop never offers it, a book of it still teaches, a companion keeps it"] = function(harness)
        local addon = harness.addon()
        local catalog = addon.DuelAbilities
        local own = 0
        for _, dungeon in ipairs(addon.DungeonData.DUNGEONS) do own = own + math.min(2, #dungeon.bosses) end
        harness.equal(#catalog.BossMoves(), own)
        for _, entry in ipairs(catalog.BossMoves()) do harness.truthy(not entry.replaced, entry.id) end
        harness.truthy(catalog.Get("boss11517").replaced)
        local companion = { st = { type = 7 } }
        harness.equal(catalog.TeachRefusal(companion, 1, "boss11517"), nil)
        catalog.Teach(companion, 1, "boss11517")
        harness.equal(catalog.CleanMoves(companion.mv, 7)[1], "boss11517")
        harness.truthy(addon.Items.Get("tomeBoss11517"))
    end,
}
