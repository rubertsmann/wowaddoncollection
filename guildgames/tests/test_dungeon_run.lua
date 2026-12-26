-- The dungeon boss duels (pure): the order and progress per character, the boss's team from its dungeon, the end of
-- a duel, the stored progress check, the NPC duel tier "dungeon" (boss coins, trophy) and the balance of a first boss.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

-- the power of the catalog's heaviest hits (epic and legendary nukes; a multi-hit move counts all its hits); those may
-- knock out a fighter at full health on both sides, as in every duel
local HEAVY_POWER = 85

-- The most power a move brings in one use: every hit, and what a prepared move adds at its moment.
local function fullPower(move)
    local power, hits, strikes = move.power or 0, 1, 0
    for _, effect in ipairs(move.effects or {}) do
        if effect.type == "multiHit" then hits = effect.maximum end
        if effect.type == "scale" then strikes = strikes + effect.add * effect.most end
        if effect.type == "bolts" then strikes = strikes + effect.power * effect.most end
        if effect.type == "when" then
            power = math.max(power, effect.power or 0)
            for _, inner in ipairs(effect.effects or {}) do if inner.type == "strike" then strikes = strikes + inner.power end end
        end
    end
    return power * hits + strikes
end

local function boss(addon, key, index) return addon.Dungeons.DialogNpc(key, index, "enUS") end

return {
    ["dungeon run: bosses open one after another; a win beats the open boss once; losses and gaps change nothing"] = function(harness)
        local addon = fresh(harness)
        local Run = addon.DungeonRun
        harness.equal(Run.Progress("ragefire").beaten, 0); harness.equal(Run.Next("ragefire"), 1)
        harness.equal(Run.Refusal("ragefire", 1), nil); harness.equal(Run.Refusal("ragefire", 2), "locked")
        harness.equal(Run.Refusal("ragefire", 9), "boss"); harness.equal(Run.Refusal("nowhere", 1), "boss")
        harness.equal(Run.Next("nowhere"), nil)

        harness.equal(Run.Finish(boss(addon, "ragefire", 1), "b", NOW).first, false, "a loss")
        harness.equal(Run.Finish(boss(addon, "ragefire", 1), "draw", NOW).first, false)
        harness.equal(Run.Finish(boss(addon, "ragefire", 2), "a", NOW).first, false, "a locked boss")
        harness.equal(addon.AzeCaught.State().dungeons, nil, "nothing stored yet")
        local won = Run.Finish(boss(addon, "ragefire", 1), "a", NOW + 5)
        harness.equal(won.first, true); harness.equal(won.next, 2)
        harness.equal(Run.Progress("ragefire").beaten, 1); harness.equal(Run.Progress("ragefire").at[1], NOW + 5)
        harness.equal(Run.Refusal("ragefire", 1), "beaten"); harness.equal(Run.Refusal("ragefire", 2), nil)
        harness.equal(Run.Finish(boss(addon, "ragefire", 1), "a", NOW + 9).first, false, "beaten once only")
        harness.equal(Run.Progress("ragefire").at[1], NOW + 5, "the first time stays")
        harness.equal(Run.Finish({ npc = 11517, level = 16, map = 0 }, "a", NOW).first, false, "not a dungeon boss")

        -- a gap (an older build, an edit): only the bosses in a row from the first count
        addon.AzeCaught.State().dungeons.ragefire.beaten[11518] = NOW
        harness.equal(Run.Progress("ragefire").beaten, 1)
        for index = 2, 4 do Run.Finish(boss(addon, "ragefire", index), "a", NOW + index) end
        harness.equal(Run.Progress("ragefire").beaten, 4); harness.equal(Run.Next("ragefire"), nil)
        harness.equal(Run.Progress("wailing").beaten, 0, "each dungeon on its own")

        addon.Store.db.readonly = true
        harness.equal(Run.Finish(boss(addon, "wailing", 1), "a", NOW).first, false, "read-only counts nothing")
    end,

    ["dungeon run: the boss fights last in a team of its dungeon's trash, boosted, at its level, the same every time"] = function(harness)
        local addon = fresh(harness)
        local Run, Duel, NpcDuels = addon.DungeonRun, addon.Duel, addon.NpcDuels
        local npc = boss(addon, "ragefire", 1)
        harness.equal(NpcDuels.Tier(npc), "dungeon")
        local team = NpcDuels.Team(npc, "enUS")
        harness.equal(#team, Duel.TEAM_LIMIT)
        local base = 1 + math.floor(16 / NpcDuels.LEVELS_PER_ARENA_LEVEL)
        local lead = team[#team]
        harness.equal(lead.npc, 11517); harness.equal(lead.n, "Oggleflint"); harness.equal(lead.cls, "elite", "its own rank")
        harness.equal(lead.al, base + Run.BOSS_BOOST); harness.equal(lead.tl, 16)
        harness.equal(#lead.mv, 4)
        local trash = {}
        for _, id in ipairs(addon.Dungeons.Info("ragefire").trash) do trash[id] = true end
        for index = 1, #team - 1 do
            harness.truthy(trash[team[index].npc], "from the dungeon's trash: " .. team[index].npc)
            harness.equal(team[index].al, base + Run.TEAM_BOOST); harness.equal(team[index].tl, 16); harness.equal(team[index].cls, "elite")
        end
        local again = NpcDuels.Team(npc, "enUS")
        for index, fighter in ipairs(team) do
            harness.equal(again[index].npc, fighter.npc); harness.equal(table.concat(again[index].mv, ","), table.concat(fighter.mv, ","))
        end
        harness.equal(NpcDuels.Team(boss(addon, "ragefire", 1), "deDE")[Duel.TEAM_LIMIT].n, "Flintauge")
    end,

    ["dungeon run: every boss fights itself with at least one creature of its dungeon, alone where the trash is not known"] = function(harness)
        local addon = fresh(harness)
        local checked = 0
        local alone = {}
        for _, dungeon in ipairs(addon.ForeverDungeonData.DUNGEONS) do alone[dungeon.key] = true end
        for _, dungeon in ipairs(addon.DungeonData.DUNGEONS) do
            for index, entry in ipairs(addon.Dungeons.Bosses(dungeon.key)) do
                local team = addon.NpcDuels.Team(boss(addon, dungeon.key, index), "enUS")
                harness.truthy(#dungeon.trash == 0 and alone[dungeon.key] and #team == 1 or #team >= 2, dungeon.key .. " boss " .. index .. ": a team")
                harness.equal(team[#team].npc, entry.npc, dungeon.key .. " boss " .. index .. " leads its team")
                checked = checked + 1
            end
        end
        harness.truthy(checked >= 100, "bosses checked: " .. checked)
    end,

    ["dungeon run: a dungeon boss pays the boss coins and its trophy; its team is noted as found"] = function(harness)
        local addon = fresh(harness)
        local NpcDuels = addon.NpcDuels
        local npc = boss(addon, "ragefire", 1)
        harness.equal(NpcDuels.IsBoss(npc), true)
        harness.equal(NpcDuels.RewardCoins(npc), NpcDuels.Coins(16) * NpcDuels.BOSS_COIN_FACTOR)
        local result = NpcDuels.Finish(npc, "a", {}, ME, NOW)
        harness.equal(result.trophy, true); harness.equal(result.paid, NpcDuels.RewardCoins(npc))
        harness.equal(NpcDuels.HasTrophy(11517), NOW)
        harness.equal(addon.CreatureLibrary.Learned()[11517].cls, "elite", "the library keeps its real rank")
        local team = NpcDuels.Team(npc, "enUS")
        addon.DungeonRun.NoteTeam(team, "enUS")
        for _, fighter in ipairs(team) do
            harness.truthy(addon.CreatureLibrary.Learned()[fighter.npc], "found: " .. fighter.npc)
        end
        harness.equal(NpcDuels.Tier({ npc = 1, level = 10, map = 0, classification = "worldboss" }), "boss", "world bosses stay bosses")
    end,

    ["dungeon run: stored progress is checked on load"] = function(harness)
        local addon = fresh(harness)
        local caught = { dungeons = { ragefire = { beaten = { [11517] = NOW, [11518] = "x", x = NOW }, other = 1 },
            ["Bad Key"] = { beaten = { [1] = NOW } }, wailing = "x", deadmines = { beaten = {} } } }
        harness.equal(addon.DungeonRun.SanitizePersisted(caught), true)
        harness.equal(caught.dungeons.ragefire.beaten[11517], NOW)
        harness.equal(caught.dungeons.ragefire.beaten[11518], nil); harness.equal(caught.dungeons.ragefire.other, nil)
        harness.equal(caught.dungeons["Bad Key"], nil); harness.equal(caught.dungeons.wailing, nil)
        harness.equal(caught.dungeons.deadmines, nil, "empty progress is dropped")
        local broken = { dungeons = "x" }
        harness.equal(addon.DungeonRun.SanitizePersisted(broken), true); harness.equal(next(broken.dungeons), nil)
        local none = {}
        harness.equal(addon.DungeonRun.SanitizePersisted(none), false); harness.equal(none.dungeons, nil)
    end,

    ["dungeon run: a trained team of the dungeon's level can beat Ragefire Chasm's first boss; only the heaviest moves one-shot"] = function(harness)
        local addon = fresh(harness)
        local Duel, DuelBot, Library = addon.Duel, addon.DuelBot, addon.CreatureLibrary
        local bossTeam = addon.NpcDuels.Team(boss(addon, "ragefire", 1), "enUS")
        local pool = Library.Pool({ lo = 12, hi = 20 })
        local wins, games, oneShots = 0, 60, 0
        for game = 1, games do
            local random = Duel.Random(Duel.Seed("mine#" .. game), 0)
            local mine = {}
            for index, entry in ipairs(Library.Pick(pool, random, Duel.TEAM_LIMIT)) do
                mine[#mine + 1] = Library.Fighter(entry, 16, Duel.Random(Duel.Seed("mine#" .. game), index), { arenaLevel = 4 })
            end
            local state = assert(Duel.New(mine, bossTeam, "dungeonbalance#" .. game))
            local step = 0
            while state.phase ~= "ended" and step < 2000 do
                step = step + 1
                local function choose(side)
                    return DuelBot.Choose(state, side, Duel.Random(state.seed + step, side == "a" and 1 or 2)) or { k = "forfeit" }
                end
                local before, boosted = {}, {}
                for _, name in ipairs({ "a", "b" }) do
                    local active = state.sides[name].team[state.sides[name].active]
                    before[name] = active and { hp = active.hp, mhp = active.mhp }
                    -- the rule is about a move on its own, not about one prepared by earlier boosts
                    boosted[name] = active and ((active.stages.atk or 0) > 0 or next(active.status) ~= nil)
                end
                local after, events
                if state.phase == "replace" then
                    local side = state.replace.a and "a" or "b"
                    after, events = Duel.Apply(state, side, choose(side))
                else
                    after, events = Duel.ResolveRound(state, { a = Duel.MustChoose(state, "a") and choose("a") or nil,
                        b = Duel.MustChoose(state, "b") and choose("b") or nil })
                end
                assert(after, events)
                for _, event in ipairs(events or {}) do
                    local target = event.k == "hit" and before[event.t]
                    local move = event.mv and addon.DuelAbilities.Get(event.mv)
                    local heavy = move and fullPower(move) >= HEAVY_POWER
                    if target and target.hp == target.mhp and (event.hp or 1) <= 0 and not heavy and not boosted[event.s] then oneShots = oneShots + 1 end
                    -- an earlier hit or burn of the same round counts too
                    if (event.t or event.s) and event.hp and before[event.t or event.s] then before[event.t or event.s].hp = event.hp end
                end
                state = after
            end
            if state.winner == "a" then wins = wins + 1 end
        end
        harness.truthy(wins >= games / 6, ("the trained team wins at least one in six: %d of %d"):format(wins, games))
        harness.truthy(wins < games, "the boss is no pushover")
        harness.equal(oneShots, 0, "below the epic heavy hitters no fighter falls from full health in one hit")
    end,
}
