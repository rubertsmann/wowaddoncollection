local addonName, addon = ...

-- The client side of Challenges (Core/Data/Challenges.lua): reads what happens in the world and forwards it. Kills come
-- from Catcher.CheckKill (ENEMY_KILLED, the kills AZEcaught counts), NPC dialogs from their open events, the distance on
-- foot from a position sample every 0.5 s. Also the active run's countdown, the run end on a group join, the record
-- writes, the weekly payout and my guild chat line. WoW reads go through Core/Game/Api.lua; the counting rules stay pure.
-- It loads before Core/Game/Events.lua, so it subscribes in Start (PLAYER_LOGIN), not at load.
---@class ChallengeTrackerModule
local Tracker = {}
addon.ChallengeTracker = Tracker

local Challenges, Api = addon.Challenges, addon.Api
local Text, Format = addon.Text, addon.Locale.Format
local me, now = addon.Utility.Me, addon.Utility.Now

local DIALOG_EVENTS = { "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "MERCHANT_SHOW", "TRAINER_SHOW" }
local GROUP_EVENTS = { "GROUP_ROSTER_UPDATE", "GROUP_JOINED" }
local CHAT_GAP = 10          -- seconds between two of my guild chat lines
local PAYOUT_EVERY = 60      -- seconds between two payout and peer checks
local PAYOUT_FIRST = 60      -- seconds after login before the first payout (the first records arrive meanwhile)
local PEER_QUIET = 120       -- seconds after login in which other members' records only set the baseline (old news)

Tracker.foot = {}            -- FootStep's last sample
Tracker.afterLoading = true  -- the next position sample follows a loading screen
Tracker.countdown = nil      -- { started = clock } while "3, 2, 1" runs
Tracker.chatQueue = {}
Tracker.lastChat = -math.huge
Tracker.seen = {}            -- PeerCompletions' memory
Tracker.dirty = false        -- progress changed and is not in my record yet

------------------------------------------------------------------ my announcements

---@param event ChallengeEvent
---@return string|nil
local function chatLine(event)
    local entry = Challenges.BY_ID[event.id]
    if not entry then return nil end
    local name = (me() or "?"):match("^([^%-]+)") or "?"
    if event.kind == "runEnded" then
        return Format(Text["[GuildGames] {name} finished {task}: {score}!"], { name = name, task = entry.name, score = event.value })
    end
    return Format(Text["[GuildGames] {name} completed {task}!"], { name = name, task = entry.name })
end

-- Sends the oldest held chat line when out of combat and CHAT_GAP after the last one.
function Tracker.FlushChat()
    local line = Tracker.chatQueue[1]
    if not line or Api.InCombat() or Api.Clock() - Tracker.lastChat < CHAT_GAP then return end
    table.remove(Tracker.chatQueue, 1)
    if Api.SendGuildChat(line) then Tracker.lastChat = Api.Clock() end
end

-- A completion or a finished run of mine: record at once, chat line (toggle), event for the banner and the panel.
---@param event ChallengeEvent
local function announce(event)
    if Challenges.Settings().chat then
        local line = chatLine(event)
        if line then Tracker.chatQueue[#Tracker.chatQueue + 1] = line end
        Tracker.FlushChat()
    end
    addon.AzeCaught.Journal("INFORMATION", "challenge.done", "a challenge was completed",
        { id = event.id, week = event.week, kind = event.kind, value = event.value })
    addon.Events.Fire("CHALLENGE_COMPLETED", event)
end

-- Writes my section when needed (at once with `force`); fires GAMES_CHANGED for a new revision.
---@param force boolean
function Tracker.Publish(force)
    if not force and not Tracker.dirty then return end
    if Challenges.Publish(me(), now(), force) then
        Tracker.dirty = false
        addon.Events.Fire("GAMES_CHANGED")
    end
end

---@param events ChallengeEvent[]
---@param changed boolean
local function handle(events, changed)
    if changed then Tracker.dirty = true end
    for _, event in ipairs(events) do announce(event) end
    if #events > 0 then Tracker.Publish(true) elseif changed then Tracker.Publish(false) end
    if changed or #events > 0 then addon.Events.Fire("CHALLENGES_CHANGED") end
end

-- Ends a running run when its time is up or I am grouped.
local function checkRun()
    local ended = Challenges.Tick(now(), Api.IsGrouped())
    if ended then handle({ ended }, true) end
end

------------------------------------------------------------------ what happens in the world

-- A kill AZEcaught counted: the NPC's type, family and classification come from its collection entry.
---@param npcID integer
---@param clock number
function Tracker.OnKill(npcID, clock)
    local entry = addon.AzeCaught.State().collection[npcID or 0]
    local stats = entry and type(entry.st) == "table" and entry.st or {}
    local details = { type = stats.type, family = stats.family, cls = entry and entry.cls or nil }
    handle(Challenges.Note(me(), "kills", 1, details, now(), clock or Api.Clock(), Api.IsGrouped()))
    local multikill = Challenges.MultikillState(Api.Clock())
    if multikill then addon.Events.Fire("CHALLENGE_MULTIKILL", multikill) end
end

-- A dialog with an NPC opened (players and objects do not count).
function Tracker.OnDialog()
    local npcID = Api.NpcID("npc")
    if npcID then handle(Challenges.Note(me(), "npcTalk", 1, { npc = npcID }, now(), Api.Clock(), Api.IsGrouped())) end
end

-- My group changed: a group stops the countdown and the run.
function Tracker.OnGroupChanged()
    if not Api.IsGrouped() then return end
    if Tracker.countdown then
        Tracker.countdown = nil
        addon.Print(Text["Challenge start cancelled: you joined a group."])
        addon.Events.Fire("CHALLENGE_COUNTDOWN", nil)
    end
    checkRun()
end

-- One position sample on the way to a distance on foot.
function Tracker.Sample()
    local x, y, mapID = Api.PlayerPosition()
    local yards, broken = Challenges.FootStep(Tracker.foot, { x = x, y = y, map = mapID, clock = Api.Clock(),
        onFoot = Api.MovementState().onFoot, afterLoading = Tracker.afterLoading })
    Tracker.afterLoading = false
    if yards > 0 or broken then
        handle(Challenges.Note(me(), "footDistance", yards, { broken = broken }, now(), Api.Clock(), Api.IsGrouped()))
    end
end

------------------------------------------------------------------ the active run

-- Starts "3, 2, 1" before this week's run. Refused while grouped or when the week's run is on or used.
---@return boolean ok
---@return "grouped"|"running"|"done"|"countdown"|nil reason
function Tracker.BeginCountdown()
    if Tracker.countdown then return false, "countdown" end
    local ok, reason = Challenges.CanStart(now(), Api.IsGrouped())
    if not ok then
        local refusal = { grouped = Text["Leave your group to start the challenge: it counts only solo."],
            running = Text["Your challenge run is already on."], done = Text["You already ran this week's challenge."] }
        addon.Print(refusal[reason])
        return false, reason
    end
    Tracker.countdown = { started = Api.Clock(), shown = Challenges.COUNTDOWN }
    addon.Events.Fire("CHALLENGE_COUNTDOWN", Challenges.COUNTDOWN)
    return true, nil
end

local function countdownTick()
    local countdown = Tracker.countdown
    if not countdown then return end
    if Api.IsGrouped() then Tracker.OnGroupChanged() return end
    local left = Challenges.COUNTDOWN - math.floor(Api.Clock() - countdown.started)
    if left > 0 then
        if left ~= countdown.shown then countdown.shown = left; addon.Events.Fire("CHALLENGE_COUNTDOWN", left) end
        return
    end
    Tracker.countdown = nil
    if Challenges.Start(me(), now(), Api.IsGrouped()) then
        addon.Events.Fire("CHALLENGE_COUNTDOWN", 0)
        Tracker.Publish(true)
        addon.Events.Fire("CHALLENGES_CHANGED")
    else
        addon.Events.Fire("CHALLENGE_COUNTDOWN", nil)
    end
end

------------------------------------------------------------------ payout and other members

-- Settles the ended weeks (best-of tasks, my run) and prints each podium place.
function Tracker.RunPayout()
    local total = 0
    for _, payment in ipairs(Challenges.Payout(me(), addon.Games.StoredRecords(), now())) do
        if payment.amount > 0 then
            total = total + payment.amount
            addon.Print("|cff66ff66" .. Format(Text["Challenge {name}: place {rank}, {gold} added to your pool."],
                { name = Challenges.BY_ID[payment.id].name, rank = payment.rank, gold = addon.Model.MoneyWords(payment.amount) }) .. "|r")
        end
    end
    if total > 0 then addon.Events.Fire("CAUGHT_CHANGED") end
end

-- Other members' new completions of this week (from their synced records): one event for the banner. In the first
-- PEER_QUIET seconds after login the records catch up on what happened while I was away: remembered, not announced.
-- The dev build also reads the simulated members (UI/ChallengeDev.lua); the live build only real records.
function Tracker.CheckPeers()
    local records = addon.IS_DEVELOPMENT_BUILD and addon.Games.AllRecords() or addon.Games.StoredRecords()
    local found = Challenges.PeerCompletions(records, me(), Tracker.seen, addon.Games.PeriodKey(now()))
    if #found > 0 and not Tracker.InQuiet() then addon.Events.Fire("CHALLENGE_PEER", found) end
end

-- true in the first PEER_QUIET seconds after login, when other members' records only catch up.
---@return boolean
function Tracker.InQuiet() return Api.Clock() - (Tracker.startedAt or 0) < PEER_QUIET end

------------------------------------------------------------------ ticker and events

function Tracker.OnTick()
    local clock = Api.Clock()
    addon.Log.Protected("challenge.sample", "a position sample failed", Tracker.Sample)
    countdownTick()
    checkRun()
    Tracker.FlushChat()
    if Tracker.dirty then Tracker.Publish(false) end
    if clock - Tracker.startedAt >= PAYOUT_FIRST and clock - (Tracker.lastPayout or -math.huge) >= PAYOUT_EVERY then
        Tracker.lastPayout = clock
        addon.Log.Protected("challenge.payout", "the challenge payout failed", Tracker.RunPayout)
        addon.Log.Protected("challenge.peers", "checking other members' challenges failed", Tracker.CheckPeers)
    end
end

local onEvent = {}
for _, eventName in ipairs(DIALOG_EVENTS) do onEvent[eventName] = Tracker.OnDialog end
for _, eventName in ipairs(GROUP_EVENTS) do onEvent[eventName] = Tracker.OnGroupChanged end
function onEvent.PLAYER_ENTERING_WORLD() Tracker.afterLoading = true end
function onEvent.PLAYER_REGEN_ENABLED() Tracker.FlushChat() end

-- Subscribes and starts the sampler (PLAYER_LOGIN). A run left running by a logout ends now when its time is up or I
-- am grouped; otherwise it resumes.
function Tracker.Start()
    if Tracker.started then return end
    Tracker.started = true
    Tracker.startedAt = Api.Clock()
    addon.Events.On("ENEMY_KILLED", function(npcID, clock)
        addon.Log.Protected("challenge.kill", "counting a kill failed", Tracker.OnKill, npcID, clock)
    end)
    addon.Events.On("DATA_CHANGED", function() addon.Log.Protected("challenge.peers", "checking other members' challenges failed", Tracker.CheckPeers) end)
    local frame = CreateFrame("Frame")
    for eventName in pairs(onEvent) do pcall(frame.RegisterEvent, frame, eventName) end
    frame:SetScript("OnEvent", function(_, eventName, ...)
        addon.Log.Protected("challenge.event", "a challenge event failed", onEvent[eventName], ...)
    end)
    checkRun()
    -- progress of the last seconds before the logout may not be in my record yet
    local mine = addon.Games.Mine(me())
    if Challenges.Behind(mine and mine.challenges, now()) then Tracker.Publish(true) end
    -- a run resumed after a /reload: the HUD and the panel show it
    if Challenges.Running() then addon.Events.Fire("CHALLENGES_CHANGED") end
    if C_Timer and C_Timer.NewTicker then
        Tracker.ticker = C_Timer.NewTicker(Challenges.FOOT_SAMPLE, function()
            addon.Log.Protected("challenge.tick", "the challenge tick failed", Tracker.OnTick)
        end)
    end
end
