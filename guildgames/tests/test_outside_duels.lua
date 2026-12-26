-- The rules for duels with players outside the guild (Core/Minigames/OutsideDuels.lua): limits, mutes, the block list,
-- the opponents and the daily reward.

---@param stats? table
---@return table fighter
local function fighter(stats)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, ab = "strike", atk = 100, def = 100, spd = 100, vit = 100, tl = 10,
        mv = {} }
    for key, value in pairs(stats or {}) do result[key] = value end
    return result
end

return {
    ["outside duels: off until answered, off with a read-only database, the setting keeps its three states"] = function(harness)
        local addon = harness.addon()
        local Outside = addon.OutsideDuels
        harness.truthy(Outside.IsUnasked()); harness.truthy(not Outside.IsOn())
        Outside.SetOn(false)
        harness.truthy(not Outside.IsUnasked()); harness.truthy(not Outside.IsOn())
        Outside.SetOn(true)
        harness.truthy(Outside.IsOn())
        addon.Store.db.readonly = true
        harness.truthy(not Outside.IsOn()); harness.truthy(not Outside.IsUnasked())
        addon.Store.db.readonly = nil
        addon.Store.db.ui.duels.outside = nil
        addon.Store.db.readonly = true
        harness.truthy(not Outside.IsUnasked(), "no question that could not be remembered")
        addon.Store.db.readonly = nil
    end,

    ["outside duels: seen players expire, the list is bounded, questions are limited per player and in total"] = function(harness)
        local Outside = harness.addon().OutsideDuels
        harness.truthy(Outside.NoteSeen("Ann", "1.0.0", 1, 1000))
        harness.equal(Outside.Seen("Ann", 1000).c, 1)
        harness.equal(Outside.Seen("Ann", 1000 + Outside.SEEN_SECONDS), nil)
        harness.truthy(not Outside.NoteSeen("Ann", nil, 1, 1000)); harness.truthy(not Outside.NoteSeen("A|cff", "1", 1, 1000))
        for index = 1, 3 * Outside.SEEN_LIMIT do Outside.NoteSeen("P" .. index, "1", "x", 1000 + index) end
        local count = 0
        for _ in pairs(Outside.memory.seen) do count = count + 1 end
        harness.equal(count, Outside.SEEN_LIMIT)
        harness.truthy(Outside.Seen("P" .. 3 * Outside.SEEN_LIMIT, 1700), "the newest stays")
        harness.truthy(Outside.TakeAsk("Bob", 2000)); harness.truthy(not Outside.TakeAsk("Bob", 2030))
        harness.truthy(Outside.HasAsked("Bob", 2030)); harness.truthy(not Outside.HasAsked("Cid", 2030))
        for index = 2, Outside.ASKS_PER_MINUTE do harness.truthy(Outside.TakeAsk("Q" .. index, 2001)) end
        harness.truthy(not Outside.TakeAsk("Late", 2002), "six a minute for all together")
        harness.truthy(Outside.TakeAsk("Late", 2062))
        harness.truthy(Outside.TakeAnswer(3000)); harness.truthy(not Outside.TakeAnswer(3059)); harness.truthy(Outside.TakeAnswer(3060))
        harness.truthy(Outside.TakeWhisperAnswer("Bob", 3000)); harness.truthy(Outside.TakeWhisperAnswer("Cid", 3000))
        harness.truthy(not Outside.TakeWhisperAnswer("Bob", 3010))
    end,

    ["outside duels: a flooding player is muted for a while, my opponent never, many senders share one limit"] = function(harness)
        local Outside = harness.addon().OutsideDuels
        for _ = 1, Outside.MESSAGES_PER_COUNT do harness.truthy(Outside.Admit("Ann", 100, false)) end
        harness.equal(select(2, Outside.Admit("Ann", 100, false)), "spam")
        harness.equal(select(2, Outside.Admit("Ann", 500, false)), "muted")
        harness.truthy(Outside.Admit("Bob", 100, false), "others are still heard")
        harness.truthy(Outside.Admit("Ann", 100 + Outside.MUTE_SECONDS, false), "the mute ends by itself")
        Outside.Reset()
        for _ = 1, Outside.OPPONENT_MESSAGES_PER_COUNT do harness.truthy(Outside.Admit("Ann", 100, true)) end
        harness.equal(select(2, Outside.Admit("Ann", 100, true)), "opponent")
        harness.truthy(not Outside.IsMuted("Ann", 100))
        Outside.Reset()
        local refusal
        for index = 1, Outside.TOTAL_PER_COUNT + 1 do refusal = select(2, Outside.Admit("P" .. index, 100, false)) end
        harness.equal(refusal, "crowd")
        harness.truthy(Outside.Admit("Opponent", 100, true), "the opponent is never lost in the crowd")
        harness.truthy(Outside.TakeAsk("Bob", 100)); harness.truthy(Outside.Admit("Bob", 100, false), "nor an answer I asked for")
        Outside.Reset()
        for index = 1, Outside.PUBLIC_PER_COUNT + 1 do refusal = select(2, Outside.Admit("P" .. index, 100, false, true)) end
        harness.equal(refusal, "crowd")
        harness.truthy(Outside.Admit("Cid", 100, false), "a full hidden channel leaves room for invites")
    end,

    ["outside duels: one window for all strangers, a waiting time after a refusal, one automatic answer"] = function(harness)
        local Outside = harness.addon().OutsideDuels
        harness.truthy(Outside.MayInvite("Ann", 100))
        Outside.NoteWindow(100)
        harness.equal(select(2, Outside.MayInvite("Bob", 101)), "window")
        Outside.NoteRefused("Ann", 110)
        harness.equal(select(2, Outside.MayInvite("Ann", 100 + Outside.WINDOW_EVERY)), "cooldown")
        harness.truthy(Outside.MayInvite("Bob", 100 + Outside.WINDOW_EVERY))
        harness.truthy(Outside.MayInvite("Ann", 110 + Outside.INVITE_COOLDOWN))
        harness.truthy(Outside.TakeReply("Ann", 100)); harness.truthy(not Outside.TakeReply("Ann", 200))
        harness.truthy(Outside.TakeReply("Ann", 100 + Outside.REPLY_EVERY))
    end,

    ["outside duels: the block list is saved, bounded, sorted and cleaned"] = function(harness)
        local addon = harness.addon()
        local Outside = addon.OutsideDuels
        Outside.NoteSeen("Bob", "1", 1, 100)
        harness.truthy(Outside.Block("Bob", 100)); harness.truthy(Outside.Block("Ann", 101))
        harness.truthy(not Outside.Block("X|T", 102))
        harness.equal(Outside.Seen("Bob", 100), nil, "no duel button for a blocked player")
        harness.equal(table.concat(Outside.Blocks(), ","), "Ann,Bob")
        Outside.Unblock("Ann")
        harness.truthy(not Outside.IsBlocked("Ann")); harness.truthy(Outside.IsBlocked("Bob"))
        for index = 1, Outside.BLOCK_LIMIT + 20 do Outside.Block("P" .. index, 200 + index) end
        harness.equal(#Outside.Blocks(), Outside.BLOCK_LIMIT); harness.truthy(not Outside.IsBlocked("Bob"), "the oldest goes")
        local saved = { duelBlocks = { Ann = 5, ["B|c"] = 5, Cid = "x", [7] = 5 } }
        Outside.SanitizeBlocks(saved)
        harness.equal(saved.duelBlocks.Ann, 5); harness.equal(addon.Utility.Count(saved.duelBlocks), 1)
    end,

    ["outside duels: the opponents survive a login with both teams, nickname and name apart"] = function(harness)
        local addon = harness.addon()
        harness.load(addon, nil, "Me-R")
        local Outside = addon.OutsideDuels
        local teams = { mine = { fighter() }, theirs = { fighter({ nk = "Fluffy" }) } }
        Outside.NoteDuel("Ann", "Other Guild", true, teams, { theirs = { team = { { hp = 0 } } } }, 500)
        Outside.NoteDuel("Ann", "Other Guild", false, teams, {}, 600)
        Outside.NoteDuel("Bob", "", true, teams, {}, 550)
        addon.AzeCaught.State().outsideDuels.Bad = { w = 1 }
        harness.load(addon, addon.Store.db, "Me-R")
        local rows = Outside.Opponents()
        harness.equal(#rows, 2); harness.equal(rows[1].name, "Ann"); harness.equal(rows[1].guild, "Other Guild")
        harness.equal(rows[1].won, 1); harness.equal(rows[1].lost, 1)
        harness.equal(rows[1].last.b[1].nk, "Fluffy"); harness.equal(rows[1].last.b[1].n, "Wolf")
        for index = 1, Outside.OPPONENT_LIMIT + 5 do Outside.NoteDuel("P" .. index, "", true, teams, {}, 1000 + index) end
        harness.equal(Outside.OpponentCount(), Outside.OPPONENT_LIMIT)
    end,

    ["outside duels: a stranger's creature gets my name for it; its nickname follows the option, mine always shows"] = function(harness)
        local addon = harness.addon()
        local Outside, ShownName = addon.OutsideDuels, addon.AzeCaught.ShownName
        local team = Outside.OwnNames({ fighter({ npc = 99999999, n = "an insult", nk = "Fluffy" }) })
        harness.equal(team[1].n, addon.Text["Companion"])
        team[1].isForeign = true
        harness.equal(ShownName(team[1]), "Fluffy")
        Outside.SetShowsNicknames(false)
        harness.equal(ShownName(team[1]), addon.Text["Companion"]); harness.truthy(not addon.AzeCaught.HasNickname(team[1]))
        harness.equal(ShownName({ n = "Wolf", nk = "Rex" }), "Rex")
        harness.equal(Outside.CleanGuild("A|cffB"), nil); harness.equal(Outside.CleanGuild(("x"):rep(200)), nil); harness.equal(Outside.CleanGuild(""), "")
    end,

    ["outside duels: the first win of a day pays once, a surrender never"] = function(harness)
        local addon = harness.addon()
        harness.load(addon, nil, "Me-R")
        local Outside, day = addon.OutsideDuels, 86400
        local now = 20000 * day + 100
        harness.equal(Outside.PayWin("Me-R", "Ann", "forfeit", now), 0)
        harness.truthy(Outside.IsRewardOpen(now))
        local before = addon.Wallet.Balance("Me-R")
        harness.equal(Outside.PayWin("Me-R", "Ann", "ko", now), Outside.REWARD)
        harness.equal(addon.Wallet.Balance("Me-R") - before, Outside.REWARD)
        harness.equal(Outside.PayWin("Me-R", "Bob", "ko", now + 60), 0)
        harness.equal(Outside.PayWin("Me-R", "Bob", "turns", now + day), Outside.REWARD)
    end,
}
