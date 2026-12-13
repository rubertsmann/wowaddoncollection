local addonName, addon = ...

-- NPC companion duels at the duel icon (UI/DuelInvite.lua shows it right of a targeted NPC's nameplate, like for a
-- guild member): the facts for NpcDuels.CanChallenge, the tooltip lines (the NPC's team, my record, the reward), the
-- refusal sentences and the click (Duels.StartNpc). At the duel's end the record is counted and the first win
-- rewarded (Core/Minigames/NpcDuels.lua).
---@class NpcDuelButtonModule
local NpcDuelButton = {}
addon.NpcDuelButton = NpcDuelButton
local Text, Format = addon.Text, addon.Locale.Format

-- Why the duel cannot start, as text.
---@param reason string|nil
---@return string
function NpcDuelButton.RefusalText(reason)
    if reason == "companion" then return Text["Catch a companion first."] end
    if reason == "noparty" then return Text["Your party is empty: take companions out of the box at an innkeeper."] end
    if reason == "combat" then return Text["Not in combat."] end
    if reason == "busy" then return Text["A duel or a game is running."] end
    if reason == "team" then return Text["No creatures for a team in this version."] end
    if reason == "fainted" then return Text["Your companions need rest at an innkeeper."] end
    if reason == "range" then return Text["Too far away: come closer (about 28 yards)."] end
    return Text["Only NPCs can be challenged."]
end

---@type integer|nil the NPC counted as found while it stays targeted (a new targeting counts again)
NpcDuelButton.foundNpc = nil
---@type DialogNpc|nil my targeted NPC, read once per NPC (its look goes through the capture model)
NpcDuelButton.current = nil

-- The facts about my target for NpcDuels.CanChallenge (no NPC: facts.npc is nil).
---@return NpcChallengeFacts
function NpcDuelButton.Facts()
    local Api = addon.Api
    local meInCombat = Api.InCombat()
    local target = Api.TargetNpcFacts(meInCombat)
    if not target.npc then return {} end
    local instance = Api.InInstance()
    return { npc = target.npc, shown = addon.Duels.Settings().npcIcon, hostile = target.hostile, dead = target.dead,
        inInstance = instance ~= nil and instance ~= "none", duelOpen = addon.Duels.Busy(), meInCombat = meInCombat,
        targetInCombat = target.inCombat, inRange = target.inRange, fighters = #addon.Duels.MyFighters(),
        boxed = #addon.AzeCaught.Boxed(), ready = addon.Wounds.Summary(addon.AzeCaught.Party()).ready,
        busy = addon.Duels.Occupied(), poolEmpty = #addon.CreatureLibrary.Pool() == 0 }
end

-- The targeted NPC (`npcID`) for the tooltip and the click, read again only when the target changes; counts it as
-- found the first time it shows in range.
---@param npcID integer
---@param reason string|nil
---@return DialogNpc|nil
function NpcDuelButton.Target(npcID, reason)
    if not (NpcDuelButton.current and NpcDuelButton.current.npc == npcID) then NpcDuelButton.current = addon.Api.NpcInfo("target") end
    local npc = NpcDuelButton.current
    if npc and npc.npc == npcID and reason ~= "range" and NpcDuelButton.foundNpc ~= npcID then
        NpcDuelButton.foundNpc = npcID
        addon.NpcDuels.NoteFound(npc)
    end
    return npc and npc.npc == npcID and npc or nil
end

-- No NPC targeted (or its icon hidden): the next targeting reads it again and counts as a new meeting.
function NpcDuelButton.Forget()
    NpcDuelButton.current, NpcDuelButton.foundNpc = nil, nil
end

-- Fills the open tooltip with the NPC's lines.
---@param npc DialogNpc
---@param reason string|nil
function NpcDuelButton.FillTooltip(npc, reason)
    GameTooltip:SetText(Format(Text["Companion duel with {name}"], { name = addon.Utility.Escape(npc.name or "?") }), 1, 0.82, 0)
    for _, line in ipairs(NpcDuelButton.TooltipLines(npc, reason)) do
        local color = line.color or { 1, 1, 1 }
        GameTooltip:AddLine(line.text, color[1], color[2], color[3], true)
    end
end

-- A click on the ready icon: starts the duel, or prints why not.
---@param npc DialogNpc
---@return boolean started
function NpcDuelButton.Start(npc)
    local session, reason = addon.Duels.StartNpc(npc)
    if not session then addon.Print(NpcDuelButton.RefusalText(reason)) end
    return session ~= nil
end

-- The NPC's line after a duel it `npcWon`, in chat as "<NPC> says: ..." (only NPCs with own lines have one).
---@param npc DialogNpc
---@param npcWon boolean
---@return string|nil line the printed line
function NpcDuelButton.SayAfter(npc, npcWon)
    local record = addon.NpcDuels.Record(npc.npc)
    local line = addon.NpcDialogue.AfterLine(npc, npcWon, addon.NpcDuels.Team(npc, addon.CreatureLibrary.clientLocale),
        addon.Utility.Me(), addon.NpcDialogue.Seed(npc.npc, record.w + record.l))
    if not line then return nil end
    local text = Format(Text["{name} says: {text}"], { name = addon.Utility.Escape(npc.name or "?"), text = line })
    addon.Print(text)
    return text
end

-- The tooltip lines for `npc`: its team, my record, the reward, why not (pure, for the tooltip and the tests).
---@param npc DialogNpc
---@param reason string|nil
---@return { text: string, color?: number[] }[]
function NpcDuelButton.TooltipLines(npc, reason)
    local NpcDuels, DuelAbilities = addon.NpcDuels, addon.DuelAbilities
    local lines = {}
    local team = NpcDuels.Team(npc, addon.CreatureLibrary.clientLocale)
    local tier = NpcDuels.Tier(npc)
    if tier ~= "normal" then   -- the tier, its boost, a boss fighting last in its own team
        local tierText = tier == "boss" and Text["Boss"] or tier == "rare" and Text["Rare"] or Text["Elite"]
        lines[#lines + 1] = { text = Format(Text["{tier}: elite creatures, +{levels} arena levels"], { tier = tierText,
            levels = NpcDuels.BOOST[tier] }), color = { 1, 0.5, 0 } }
        if team[#team] and team[#team].npc == npc.npc then
            lines[#lines + 1] = { text = Text["Fights last in its own team."], color = { 1, 0.5, 0 } }
        end
    end
    local DuelLevel = addon.Arena.DuelLevel
    local lowest, highest = math.huge, 0
    for _, fighter in ipairs(team) do lowest, highest = math.min(lowest, DuelLevel(fighter)), math.max(highest, DuelLevel(fighter)) end
    if #team > 0 then
        lines[#lines + 1] = { text = Format(Text["Team: {count} creatures, DLvl {low}-{high}"], { count = #team, low = lowest, high = highest }) }
        for _, fighter in ipairs(team) do
            local typeKey = DuelAbilities.TypeName(fighter.ty)
            lines[#lines + 1] = { text = ("  %s (%s) %s"):format(addon.Utility.Escape(fighter.n),
                Format(Text["DLvl {n}"], { n = DuelLevel(fighter) }),
                typeKey and DuelAbilities.TYPE_TEXTS[typeKey] or ""), color = { 0.85, 0.85, 0.85 } }
        end
    end
    local record = NpcDuels.Record(npc.npc)
    lines[#lines + 1] = { text = Format(Text["Met {found} times, won {won}, lost {lost}"], { found = record.f, won = record.w, lost = record.l }),
        color = { 0.7, 0.7, 0.7 } }
    local boss = tier == "boss"
    if NpcDuels.Rewarded(npc.npc) then
        lines[#lines + 1] = { text = Text["Reward taken: further wins count, but pay nothing."], color = { 0.6, 0.6, 0.6 } }
    else
        local coins = addon.Model.MoneyText(NpcDuels.RewardCoins(npc))
        lines[#lines + 1] = { text = Format(boss and Text["First win: {coins}, XP for your team and its trophy (once)."]
            or Text["First win: {coins} and XP for your team (once)."], { coins = coins }), color = { 0.4, 1, 0.4 } }
    end
    if boss and NpcDuels.HasTrophy(npc.npc) then
        lines[#lines + 1] = { text = Text["Trophy won."], color = { 1, 0.82, 0.2 } }
    elseif boss and NpcDuels.Rewarded(npc.npc) then
        lines[#lines + 1] = { text = Text["Win once more for its trophy."], color = { 1, 0.82, 0.2 } }
    end
    if reason then lines[#lines + 1] = { text = NpcDuelButton.RefusalText(reason), color = { 1, 0.4, 0.3 } } end
    return lines
end

-- The end of a duel against a dungeon boss (after the NPC duel's record and reward): its team counts as found, a first
-- win marks the boss beaten and names the next one, the boss says its line, and DUNGEON_CHANGED fires.
---@param npc DialogNpc a dungeon boss (Dungeons.DialogNpc)
---@param session table the ended duel session
function NpcDuelButton.FinishDungeon(npc, session)
    local DungeonRun, locale = addon.DungeonRun, addon.CreatureLibrary.clientLocale
    DungeonRun.NoteTeam(session.teams and session.teams.b, locale)
    local result = DungeonRun.Finish(npc, session.winner, addon.Utility.Now())
    if result.first then
        local nextBoss = result.next and addon.Dungeons.DialogNpc(npc.dungeon, result.next, locale)
        if nextBoss then
            addon.Print(Format(Text["The way is open: next is {boss}."], { boss = addon.Utility.Escape(nextBoss.name or "?") }))
        else
            addon.Print(Format(Text["You beat every boss of {dungeon}."], { dungeon = addon.Utility.Escape(addon.Dungeons.Name(npc.dungeon, locale)) }))
        end
        if result.book then
            local item = addon.Items.Get(result.book)
            addon.Print("|cffff8000" .. Format(Text["{boss} dropped a book: {book}."], { boss = addon.Utility.Escape(npc.name or "?"),
                book = addon.Utility.Escape(item and item.name or result.book) }) .. "|r")
        end
        -- the first win catches the boss: its catch window opens once the duel view has closed
        addon.DungeonCatch.OpenWhenFree(npc.dungeon, npc.index)
    end
    if session.winner == "a" or session.winner == "b" then addon.DungeonDialogue.SayAfter(npc.dungeon, npc.index, session.winner == "b") end
    addon.Events.Fire("DUNGEON_CHANGED", npc.dungeon, npc.index, result.first)
end

-- the end of an NPC duel: record, reward once, one chat line
addon.Events.On("DUEL_CHANGED", function(session)
    if not (session and session.npc and session.phase == "ended") or session.npcFinished then return end
    session.npcFinished = true
    addon.Log.Protected("duel.npc.finish", "finishing an NPC duel failed", function()
        local npc = session.npc
        if (session.winner == "a" or session.winner == "b") and session.state and session.myUids and session.myUids.a then
            local stored = addon.Wounds.AfterDuel(session.myUids.a, session.state.sides.a.team)
            addon.Log.Information("duel.wounds", "the team's health after an NPC duel was kept", { id = session.id, stored = stored })
            addon.Events.Fire("CAUGHT_CHANGED")
        end
        addon.NpcDuels.NoteTeams(npc, session.winner, session.teams, session.state and session.state.sides, addon.Utility.Now())
        local result = addon.NpcDuels.Finish(npc, session.winner, session.myUids and session.myUids.a or {},
            addon.Utility.Me(), addon.Utility.Now())
        local name = addon.Utility.Escape(npc.name or "?")
        if result.trophy then addon.Print(Format(Text["You won the trophy of {name}."], { name = name })) end
        if result.won and result.paid > 0 then
            addon.Print(Format(Text["You beat {name}: {coins} and {xp} XP for each companion of your team."],
                { name = name, coins = addon.Model.MoneyText(result.paid), xp = result.xp }))
        elseif result.won then
            addon.Print(Format(Text["You beat {name} again (the reward is given once)."], { name = name }))
        elseif result.counted then
            addon.Print(Format(Text["{name} won the duel."], { name = name }))
        end
        if npc.dungeon then
            NpcDuelButton.FinishDungeon(npc, session)
        elseif session.winner == "a" or session.winner == "b" then
            NpcDuelButton.SayAfter(npc, session.winner == "b")
        end
    end)
end)
