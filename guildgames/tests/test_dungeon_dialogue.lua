-- The dungeon boss dialogue: the boss as a dialogue NPC, its lines (generic dungeon lines, else its own), the
-- placeholders, the data check of the DUNGEON section, and UI/DungeonDialogue.lua with the window and the ring stubbed.
local NOW = 1794873600

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    return addon
end

local function noRawPlaceholder(harness, text)
    harness.truthy(not tostring(text):find("{%w*}"), "every placeholder filled: " .. tostring(text))
end

return {
    ["dungeon dialogue: a boss is a dialogue NPC with its dungeon, level, look and place; BossOf finds its dungeon"] = function(harness)
        local addon = fresh(harness)
        local Dungeons = addon.Dungeons
        local npc = Dungeons.DialogNpc("ragefire", 1, "enUS")
        harness.equal(npc.npc, 11517); harness.equal(npc.name, "Oggleflint"); harness.equal(npc.level, 16)
        harness.equal(npc.classification, "elite"); harness.equal(npc.display, 11611)
        harness.equal(npc.dungeon, "ragefire"); harness.equal(npc.index, 1); harness.equal(npc.map, 0)
        harness.equal(Dungeons.DialogNpc("ragefire", 1, "deDE").name, "Flintauge")
        harness.equal(Dungeons.DialogNpc("ragefire", 99, "enUS"), nil)
        harness.equal(Dungeons.DialogNpc("nowhere", 1, "enUS"), nil)
        harness.equal(Dungeons.BossOf(11517), "ragefire")
        harness.equal(Dungeons.BossOf(11318), nil, "trash is no boss")
        harness.equal(Dungeons.BossOf(nil), nil)
        harness.equal(addon.NpcDuels.FightLevel(npc), 16, "fights at its own level")
    end,

    ["dungeon dialogue: generic lines fill name, player, level and the dungeon; every variant is filled; own lines win"] = function(harness)
        local addon = fresh(harness)
        local NpcDialogue, data = addon.NpcDialogue, addon.NpcDialogueData
        local npc = addon.Dungeons.DialogNpc("ragefire", 1, "enUS")
        local seen = {}
        for seed = 0, #data.DUNGEON.dialogues - 1 do
            local built = NpcDialogue.BuildDungeon(npc, "Ragefire Chasm", "Me-Realm", seed)
            harness.equal(built.special, false)
            harness.equal(built.fight, data.DUNGEON.fight); harness.equal(built.leave, data.DUNGEON.leave)
            harness.truthy(#built.pages >= 1 and #built.pages <= NpcDialogue.MAX_PAGES)
            for _, page in ipairs(built.pages) do noRawPlaceholder(harness, page); harness.truthy(not page:find("Realm", 1, true)) end
            seen[built.pages[1]] = true
        end
        local variants = 0
        for _ in pairs(seen) do variants = variants + 1 end
        harness.equal(variants, #data.DUNGEON.dialogues, "the seed picks each variant")
        local filled = NpcDialogue.Fill("{name} {player} {level} {dungeon}", NpcDialogue.DungeonValues(npc, "Ragefire|Chasm", "Me-Realm"))
        harness.equal(filled, "Oggleflint Me 16 Ragefire||Chasm", "names escaped, no realm")
        local values = NpcDialogue.DungeonValues(npc, nil, nil)
        harness.equal(values.team, nil); harness.equal(values.count, nil); harness.equal(values.dungeon, "?")

        data.NPCS[11517] = { name = "Oggleflint", dialogues = { { "{name} guards {dungeon}." } }, fight = "Go!", won = { "Ha, {player}." } }
        local own = NpcDialogue.BuildDungeon(npc, "Ragefire Chasm", "Me-R", 3)
        harness.equal(own.special, true); harness.equal(own.pages[1], "Oggleflint guards Ragefire Chasm.")
        harness.equal(own.fight, "Go!"); harness.equal(own.leave, data.DUNGEON.leave, "a reply it leaves out is the dungeon one")
        harness.equal(NpcDialogue.DungeonAfterLine(npc, true, "Ragefire Chasm", "Me-R", 0), "Ha, Me.")
        local lost = NpcDialogue.DungeonAfterLine(npc, false, "Ragefire Chasm", "Me-R", 0)
        harness.equal(lost, NpcDialogue.Fill(data.DUNGEON.lost[1], NpcDialogue.DungeonValues(npc, "Ragefire Chasm", "Me-R")),
            "a kind it leaves out is the generic one")
        data.NPCS[11517] = nil
        for seed = 0, 3 do
            for _, won in ipairs({ true, false }) do
                local line = NpcDialogue.DungeonAfterLine(npc, won, "Ragefire Chasm", "Me-R", seed)
                harness.truthy(line and line ~= "", "a line after every duel"); noRawPlaceholder(harness, line)
            end
        end
    end,

    ["dungeon dialogue: Check wants the DUNGEON section and allows {dungeon} only for dungeon bosses"] = function(harness)
        local addon = fresh(harness)
        local data = addon.NpcDialogueData
        local function check(changes)
            local source = {}
            for key, value in pairs(data) do source[key] = value end
            for key, value in pairs(changes) do source[key] = value end
            return table.concat(addon.NpcDialogue.Check(source), " | ")
        end
        harness.truthy(check({ DUNGEON = false }):find("DUNGEON: missing", 1, true))
        local text = check({ DUNGEON = { dialogues = { { "{team} of {name}" } }, won = {}, lost = { "{count}" }, fight = "{dungeon}!", colour = 1 } })
        for _, expected in ipairs({ "DUNGEON dialogue 1 page 1: unknown placeholder {team}", "DUNGEON.won: no line",
            "DUNGEON.lost 1: unknown placeholder {count}", "DUNGEON: unknown field colour" }) do
            harness.truthy(text:find(expected, 1, true), "missing \"" .. expected .. "\" in: " .. text)
        end
        harness.truthy(not text:find("{dungeon}", 1, true), "{dungeon} is fine in the DUNGEON section: " .. text)
        local npcs = { [6740] = { dialogues = { { "Welcome to {dungeon}." } } },
            [11517] = { dialogues = { { "Welcome to {dungeon}, {player}." } }, lost = { "{team}" } } }
        text = check({ NPCS = npcs })
        harness.truthy(text:find("NPCS[6740] dialogue 1 page 1: unknown placeholder {dungeon}", 1, true), text)
        harness.truthy(text:find("NPCS[11517].lost 1: unknown placeholder {team}", 1, true), text)
        harness.truthy(not text:find("NPCS[11517] dialogue", 1, true), "a dungeon boss may name its dungeon: " .. text)
        harness.equal(#addon.NpcDialogue.Check(), 0, table.concat(addon.NpcDialogue.Check(), " | "))
    end,

    ["dungeon dialogue: the ring's click opens the window; Fight starts the duel of the open boss only; leaving starts nothing"] = function(harness)
        local addon = fresh(harness)
        local printed, opened, closed, starts = {}, {}, {}, {}
        local combat, startResult = false, nil
        addon.Print = function(text) printed[#printed + 1] = tostring(text) end
        addon.Api = { InCombat = function() return combat end }
        addon.DungeonRing = { Close = function(by) closed[#closed + 1] = by end }
        addon.NpcDialogueView = { OpenConversation = function(conversation, built) opened[#opened + 1] = { conversation = conversation, built = built } end }
        addon.Duels = { StartNpc = function(npc) starts[#starts + 1] = npc; return startResult, "busy" end }
        addon.NpcDuelButton = { RefusalText = function(reason) return "refused: " .. reason end }
        addon.DuelInvite = { Refresh = function() end }
        assert(loadfile("UI/DungeonDialogue.lua"))("GuildGames", addon)
        local Dialogue = addon.DungeonDialogue

        harness.equal(Dialogue.Open("ragefire", 99), false, "no such boss")
        combat = true
        harness.equal(Dialogue.Open("ragefire", 1), false, "not in combat")
        combat = false
        harness.equal(#opened, 0); harness.equal(#closed, 0)

        harness.equal(Dialogue.Open("ragefire", 1), true)
        harness.equal(closed[1], "dialogue", "the ring closes")
        local conversation = opened[1].conversation
        harness.equal(conversation.npc.npc, 11517); harness.equal(conversation.npc.display, 11611)
        harness.truthy(#conversation.pages >= 1)
        for _, page in ipairs(conversation.pages) do noRawPlaceholder(harness, page) end
        harness.equal(conversation.replies[1].id, "fight"); harness.equal(conversation.replies[1].style, "fight")
        harness.equal(conversation.replies[2].id, "leave")

        harness.equal(conversation.onReply("leave"), false)
        harness.equal(#printed, 0, "leaving starts nothing"); harness.equal(#starts, 0)
        harness.equal(conversation.onReply("fight"), false, "the duel did not start")
        harness.equal(printed[1], "refused: busy")
        harness.equal(starts[1].npc, 11517); harness.equal(starts[1].dungeon, "ragefire"); harness.equal(starts[1].index, 1)
        startResult = {}
        harness.equal(conversation.onReply("fight"), true)
        harness.equal(#printed, 1)
        harness.equal(Dialogue.Fight("ragefire", 2), false, "a locked boss")
        harness.equal(printed[2], "Beat the bosses before it first."); harness.equal(#starts, 2)
        addon.AzeCaught.State().dungeons = { ragefire = { beaten = { [11517] = NOW } } }
        harness.equal(Dialogue.Fight("ragefire", 1), false, "a beaten boss")
        harness.equal(printed[3], "You already beat this boss.")
        harness.equal(Dialogue.Fight("ragefire", 2), true, "the next one is open now"); harness.equal(#starts, 3)

        local line = Dialogue.SayAfter("ragefire", 1, false)
        harness.truthy(line and line:find("^Oggleflint says: "), tostring(line))
        harness.equal(printed[#printed], line)
        harness.equal(Dialogue.SayAfter("ragefire", 99, true), nil)
    end,
}
