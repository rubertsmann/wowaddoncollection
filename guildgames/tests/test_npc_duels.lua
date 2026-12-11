-- Companion duels against NPCs: the seeded team, refusals, a whole fight against the NPC bot, records and the
-- one-time reward.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

-- an addon with `count` caught beasts (level 40) on the roster; returns addon and their uids
local function withCompanions(harness, count)
    local addon = fresh(harness)
    local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 40, classification = "normal", display = 3210,
        stats = { type = 1 } }, NOW)
    entry.caught = count
    assert(addon.AzeCaught.Select(5300, NOW))
    local uids = {}
    for _, companion in ipairs(addon.AzeCaught.Roster()) do uids[#uids + 1] = companion.uid end
    return addon, uids
end

local INNKEEPER = { npc = 6740, name = "Gastwirtin", level = 30, map = 1453, classification = "normal" }

return {
    ["npc duels: same NPC, same team on every client; size by level; levels near the NPC's; legal moves"] = function(harness)
        local first, second = fresh(harness), fresh(harness)
        local team, again = first.NpcDuels.Team(INNKEEPER, "deDE"), second.NpcDuels.Team(INNKEEPER, "deDE")
        harness.equal(#team, 3, "level 30: 1 + 30 / 12")
        for index, fighter in ipairs(team) do
            for _, key in ipairs({ "npc", "tl", "atk", "def", "spd", "vit", "disp", "ty" }) do harness.equal(fighter[key], again[index][key], key) end
            harness.equal(table.concat(fighter.mv, ","), table.concat(again[index].mv, ","))
            harness.truthy(fighter.tl >= 28 and fighter.tl <= 31, "level near 30: " .. fighter.tl)
            harness.truthy(first.DuelAbilities.ValidMoves(fighter.mv, fighter.ty))
            harness.truthy(first.Arena.SanitizeFighter(fighter), "a valid fighter")
        end
        local elsewhere = first.NpcDuels.Team({ npc = 6740, name = "x", level = 30, map = 1454 }, "deDE")
        local higher = first.NpcDuels.Team({ npc = 6740, name = "x", level = 31, map = 1453 }, "deDE")
        local differs = false
        for index = 1, 3 do
            if elsewhere[index].npc ~= team[index].npc or higher[index].npc ~= team[index].npc or elsewhere[index].atk ~= team[index].atk then differs = true end
        end
        harness.truthy(differs, "another map or level gives another team")
        harness.equal(#first.NpcDuels.Team({ npc = 1, level = 1, map = 0 }), 1)
        harness.equal(#first.NpcDuels.Team({ npc = 2, level = 100, map = 0 }), 6, "at most six")
        harness.equal(first.NpcDuels.TeamSize(11), 1); harness.equal(first.NpcDuels.TeamSize(12), 2)
        -- an elite NPC may field elites; a normal one only normal creatures (when the library has enough)
        for _, fighter in ipairs(team) do harness.equal(fighter.cls, "normal") end
    end,

    ["npc duels: a clean dialog NPC; refusals"] = function(harness)
        local addon = fresh(harness)
        local NpcDuels = addon.NpcDuels
        harness.equal(NpcDuels.Clean({ npc = "x", level = 3 }), nil)
        harness.equal(NpcDuels.Clean({ npc = 5, level = 0 / 0 }), nil)
        local clean = NpcDuels.Clean({ npc = 5, level = 500, map = -3, classification = "boss", name = ("x"):rep(300) })
        harness.equal(clean.level, NpcDuels.MAXIMUM_LEVEL); harness.equal(clean.map, 0); harness.equal(clean.classification, "normal")
        harness.equal(clean.name, nil)
        harness.equal(NpcDuels.Refusal(nil, {}), "npc")
        harness.equal(NpcDuels.Refusal(INNKEEPER, { fighters = 0 }), "companion")
        harness.equal(NpcDuels.Refusal(INNKEEPER, { fighters = 1, combat = true }), "combat")
        harness.equal(NpcDuels.Refusal(INNKEEPER, { fighters = 1, busy = true }), "busy")
        harness.equal(NpcDuels.Refusal(INNKEEPER, { fighters = 1 }), nil)
        addon.CreatureData = { DATA_VERSION = 1, ENTRIES = {} }
        addon.CreatureLibrary.Reload()
        harness.equal(NpcDuels.Refusal(INNKEEPER, { fighters = 1 }), "team")
        harness.equal(#NpcDuels.Team(INNKEEPER), 0)
    end,

    ["npc duels: a whole fight against the NPC bot fields its team in order and ends with a winner"] = function(harness)
        local addon = fresh(harness)
        local team = addon.NpcDuels.Team({ npc = 6740, level = 40, map = 1 }, "deDE")
        local mine = addon.NpcDuels.Team({ npc = 99, level = 40, map = 1 }, "deDE")
        local bot = addon.DuelBot.Controller({ roster = team, count = #team, ordered = true, name = "Gastwirtin", delay = 0 })
        local me = addon.DuelBot.Controller({ roster = mine, count = 2, delay = 0 })
        harness.equal(bot.name, "Gastwirtin")
        local session = addon.DuelSession.New({ id = "npc:6740:1:40#1", seats = { a = me, b = bot }, phase = "picking",
            environment = { now = function() return 1000 end, onChange = function() end } })
        session:Refresh()
        harness.equal(session.phase, "ended")
        harness.truthy(session.winner == "a" or session.winner == "b")
        harness.equal(#session.teams.b, #team)
        for index, fighter in ipairs(session.teams.b) do harness.equal(fighter.npc, team[index].npc, "in the NPC's order") end
    end,

    ["npc duels: records found/lost/won in the library; the first win pays XP and coins once per character"] = function(harness)
        local addon, uids = withCompanions(harness, 2)
        local NpcDuels, Arena = addon.NpcDuels, addon.Arena
        NpcDuels.NoteFound(INNKEEPER); NpcDuels.NoteFound(INNKEEPER)
        harness.equal(NpcDuels.Record(6740).f, 2)
        harness.equal(addon.CreatureLibrary.Learned()[6740].n.enUS ~= nil or addon.CreatureLibrary.Learned()[6740].n ~= nil, true, "the NPC is in the library")
        local before = addon.Wallet.Balance(ME)
        local lost = NpcDuels.Finish(INNKEEPER, "b", uids, ME, NOW)
        harness.equal(lost.counted, true); harness.equal(lost.paid, 0)
        harness.equal(NpcDuels.Record(6740).l, 1)
        harness.equal(NpcDuels.Finish(INNKEEPER, nil, uids, ME, NOW).counted, false, "no winner counts nothing")
        harness.equal(NpcDuels.Finish(INNKEEPER, "draw", uids, ME, NOW).counted, false)
        local xpBefore = Arena.Progress(addon.AzeCaught.Companion(uids[1])).xp
        local won = NpcDuels.Finish(INNKEEPER, "a", uids, ME, NOW)
        harness.equal(won.paid, NpcDuels.Coins(30)); harness.equal(won.paid, (5 + 7) * 10000)
        harness.equal(won.xp, Arena.XP_ENTER + Arena.XP_KNOCKOUT)
        harness.equal(addon.Wallet.Balance(ME), before + won.paid)
        harness.equal(Arena.Progress(addon.AzeCaught.Companion(uids[1])).xp, xpBefore + won.xp)
        harness.equal(Arena.Progress(addon.AzeCaught.Companion(uids[2])).xp, xpBefore + won.xp)
        harness.equal(NpcDuels.Rewarded(6740), true)
        local again = NpcDuels.Finish(INNKEEPER, "a", uids, ME, NOW + 86400 * 3)
        harness.equal(again.won, true); harness.equal(again.paid, 0); harness.equal(again.xp, 0)
        harness.equal(addon.Wallet.Balance(ME), before + won.paid, "paid once")
        local record = NpcDuels.Record(6740)
        harness.equal(record.w, 2); harness.equal(record.l, 1); harness.equal(record.f, 2)
        -- the Collection's Duels section: NPCs fought, newest fight first; met-only NPCs are not listed
        local other = { npc = 6741, name = "Schmied", level = 20, map = 1453, classification = "normal", display = 1234 }
        NpcDuels.NoteFound({ npc = 6742, name = "Nur getroffen", level = 5, map = 1 })
        NpcDuels.Finish(other, "b", uids, ME, NOW + 86400 * 5)
        local fought = NpcDuels.Fought("deDE")
        harness.equal(#fought, 2)
        harness.equal(fought[1].npc, 6741, "newest first"); harness.equal(fought[1].lost, 1); harness.equal(fought[1].disp, 1234)
        harness.equal(fought[1].rewarded, false); harness.equal(fought[1].name, "Schmied")
        harness.equal(fought[2].npc, 6740); harness.equal(fought[2].won, 2); harness.equal(fought[2].rewarded, true)
        -- where it stands: kept from the dialog (map, x, y), the newest sighting wins; unknown without a position
        harness.equal(NpcDuels.Location(6741), nil)
        NpcDuels.NoteFound({ npc = 6741, name = "Schmied", level = 20, map = 1453, x = 0.4523, y = 0.6187 })
        local map, x, y = NpcDuels.Location(6741)
        harness.equal(map, 1453); harness.equal(x, 0.4523); harness.equal(y, 0.6187)
        NpcDuels.NoteFound({ npc = 6741, name = "Schmied", level = 20, map = 1453 })   -- no position this time: kept
        harness.equal(select(1, NpcDuels.Location(6741)), 1453)
        harness.equal(NpcDuels.Fought("deDE")[1].map, 1453); harness.equal(NpcDuels.Fought("deDE")[1].x, 0.4523)
        harness.equal(NpcDuels.Clean({ npc = 1, level = 1, x = 1.5, y = -1 }).x, nil, "positions outside the map are dropped")
        -- the teams of the last duel: kept with who was knocked out; a draw keeps nothing; garbage is dropped
        harness.equal(NpcDuels.LastTeams(6741), nil)
        local npcTeam = NpcDuels.Team(other, "deDE")
        local mine = { { npc = 3100, n = "Wolf", nk = "Fang", tl = 22, ty = 1, atk = 70, def = 50, mv = { "rake", "nope" } } }
        NpcDuels.NoteTeams(other, "draw", { a = mine, b = npcTeam }, nil, NOW)
        harness.equal(NpcDuels.LastTeams(6741), nil, "a draw keeps no teams")
        NpcDuels.NoteTeams(other, "b", { a = mine, b = npcTeam }, { a = { team = { { hp = 0 } } }, b = { team = {} } }, NOW + 9)
        local last = NpcDuels.LastTeams(6741)
        harness.equal(last.r, "l"); harness.equal(last.t, NOW + 9)
        harness.equal(#last.b, #npcTeam); harness.equal(last.b[1].n, npcTeam[1].n); harness.equal(#last.b[1].mv, #npcTeam[1].mv)
        harness.equal(last.a[1].n, "Fang", "my companion by its nickname"); harness.equal(last.a[1].ko, true)
        harness.equal(#last.a[1].mv, 1, "unknown abilities are dropped")
        harness.equal(last.a[1].dl, 25, "the duel level from atk/def is kept"); harness.equal(last.a[1].l, 22)
        harness.equal(last.b[1].dl, addon.Arena.DuelLevel(npcTeam[1]))
        local old = NpcDuels.SanitizeLast({ r = "w", a = { { npc = 3100, n = "Wolf", l = 22, ty = 1, mv = {} } }, b = last.b })
        harness.equal(old.a[1].dl, nil, "an entry kept before the duel level shows no level")
        harness.equal(NpcDuels.SanitizeLast(last).a[1].dl, 25, "a kept duel level survives the clean")
        harness.equal(NpcDuels.SanitizeLast({ r = "w", a = { { npc = 1 } }, b = last.b }), nil, "a team without a valid fighter")
        harness.equal(NpcDuels.SanitizeLast({ r = "x", a = last.a, b = last.b }), nil)
        harness.equal(#NpcDuels.SanitizeLast(last).b, #npcTeam)
        -- the ledger names the NPC
        local rows = addon.Model.WalletHistory(ME, 5)
        local named = false
        for _, row in ipairs(rows) do if tostring(row.text or row.label or ""):find("Gastwirtin", 1, true) then named = true end end
        harness.truthy(named, "the wallet history names the NPC")
    end,

    ["npc duels: the nameplate icon hides for attackable, unknown, dead, instance, open duel and off; greys with a reason"] = function(harness)
        local addon = fresh(harness)
        local function facts(changes)
            local base = { npc = 6740, shown = true, hostile = false, inRange = true, fighters = 1 }
            for key, value in pairs(changes or {}) do base[key] = value end
            return base
        end
        local CanChallenge = addon.NpcDuels.CanChallenge
        harness.equal(CanChallenge(facts()), "ready")
        local cases = {
            { { npc = "unknown" }, "hidden", "npc" }, { { shown = false }, "hidden", "off" },
            { { hostile = true }, "hidden", "hostile" }, { { hostile = "unknown" }, "hidden", "hostile" },
            { { dead = true }, "hidden", "dead" }, { { inInstance = true }, "hidden", "instance" },
            { { duelOpen = true }, "hidden", "open" },
            { { meInCombat = true, inRange = "unknown" }, "grey", "combat" }, { { targetInCombat = true }, "grey", "combat" },
            { { inRange = false }, "grey", "range" }, { { inRange = "unknown" }, "grey", "range" },
            { { fighters = 0 }, "grey", "companion" }, { { busy = true }, "grey", "busy" }, { { poolEmpty = true }, "grey", "team" },
        }
        for _, case in ipairs(cases) do
            local built = facts(case[1])   -- "unknown" stands for a nil read
            for key, value in pairs(case[1]) do if value == "unknown" then built[key] = nil end end
            local state, reason = CanChallenge(built)
            harness.equal(state, case[2], case[3]); harness.equal(reason, case[3])
        end
    end,

    ["npc duels: stored records and reward marks are checked on load; read-only counts nothing"] = function(harness)
        local addon = fresh(harness)
        local saved = { creatures = { learned = { [6740] = { lo = 30, hi = 30, duel = { f = 3, l = "x", w = -1, m = 1453, x = 4523, y = 6187 } },
            [6741] = { lo = 1, hi = 1, duel = { f = 1, m = 1453, x = 20000 } } } } }
        addon.CreatureLibrary.SanitizePersisted(saved)
        local duel = saved.creatures.learned[6740].duel
        harness.equal(duel.f, 3); harness.equal(duel.l, 0); harness.equal(duel.w, 0)
        harness.equal(duel.m, 1453); harness.equal(duel.x, 4523)
        harness.equal(saved.creatures.learned[6741].duel.m, nil, "a broken position is dropped whole")
        local caught = { npcDuels = { [6740] = true, [7] = "yes", x = true } }
        addon.NpcDuels.SanitizePersisted(caught)
        harness.equal(caught.npcDuels[6740], true); harness.equal(caught.npcDuels[7], nil); harness.equal(caught.npcDuels.x, nil)
        addon.Store.db.readonly = true
        harness.equal(addon.NpcDuels.Finish(INNKEEPER, "a", {}, ME, NOW).counted, false)
    end,
}
