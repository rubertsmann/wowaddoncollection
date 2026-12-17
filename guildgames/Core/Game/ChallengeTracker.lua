local addonName, addon = ...

-- The client side of Challenges (Core/Data/Challenges.lua): reads what happens in the world and forwards it. Kills come
-- from Catcher.CheckKill (ENEMY_KILLED, the kills AZEcaught counts), NPC dialogs from their open events, kisses and
-- dances from a hook on DoEmote and C_ChatInfo.PerformEmote, won NPC duels from DUEL_CHANGED, fishing catches from LOOT_OPENED, jumps from a hook on JumpOrAscendStart, the end of a kill streak from PLAYER_DEAD, the distance on foot (in total and per map)
-- and swimming from a position sample every 0.5 s, a circle attempt from its own sample every 0.1 s while it runs. Also the active run's countdown, the run end on a group join, the record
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

Tracker.foot = {}            -- FootStep's last sample on foot
Tracker.swim = {}            -- FootStep's last sample swimming
Tracker.afterLoading = true  -- the next position sample follows a loading screen
Tracker.countdown = nil      -- { started = clock } while "3, 2, 1" runs
Tracker.circle = nil         -- my circle attempt: { started, shown } in its countdown, then { attempt = CircleAttempt }
Tracker.circleResult = nil   -- the last attempt's end: { value?, reason?, best, text, clock }
Tracker.chatQueue = {}
Tracker.lastChat = -math.huge
Tracker.seen = {}            -- PeerCompletions' memory
Tracker.dirty = false        -- progress changed and is not in my record yet
Tracker.emoteProbe = nil     -- dev: called with every emote the hook sees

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
    local book = event.kind == "completed" and Challenges.BookFor(event.week, event.id)
    if book then
        addon.Print(Format(Text["You got {book}. Teach it in AZEcaught > Abilities."],
            { book = addon.Items.Get(addon.Items.BookID(book.id)).name }))
        addon.Events.Fire("ITEMS_CHANGED")
    end
    local entry = Challenges.BY_ID[event.id]
    if event.items and entry and entry.items then
        local item = addon.Items.Get(entry.items.id)
        local line = event.items < entry.items.count
            and Text["You got {n} of {due} {item}: your bags hold no more."] or Text["You got {n} {item}."]
        addon.Print("|cff66ff66" .. Format(line, { n = event.items, due = entry.items.count, item = item and item.name or entry.items.id }) .. "|r")
        addon.Events.Fire("ITEMS_CHANGED")
    end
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

-- A kill AZEcaught counted: the NPC's type, family and classification come from its collection entry, its level as it
-- showed while it fought me (`hidden` for "??"), my level is read now.
---@param npcID integer
---@param clock number
---@param level? integer
---@param hidden? boolean
function Tracker.OnKill(npcID, clock, level, hidden)
    local entry = addon.AzeCaught.State().collection[npcID or 0]
    local stats = entry and type(entry.st) == "table" and entry.st or {}
    local details = { type = stats.type, family = stats.family, cls = entry and entry.cls or nil,
        level = type(level) == "number" and level or nil, hidden = hidden == true or nil, myLevel = Api.PlayerLevel(),
        healthPct = Api.HealthPercent("player") }
    handle(Challenges.Note(me(), "kills", 1, details, now(), clock or Api.Clock(), Api.IsGrouped()))
    local multikill = Challenges.MultikillState(Api.Clock())
    if multikill then addon.Events.Fire("CHALLENGE_MULTIKILL", multikill) end
end

-- A dialog with an NPC opened (players and objects do not count).
function Tracker.OnDialog()
    local npcID = Api.NpcID("npc")
    if npcID then handle(Challenges.Note(me(), "npcTalk", 1, { npc = npcID }, now(), Api.Clock(), Api.IsGrouped())) end
end

-- Emote tokens that count, and their metric.
local EMOTE_METRICS = { KISS = "kiss", DANCE = "dance" }

-- I used an emote (DoEmote): a plain /kiss or /dance on a targeted NPC counts once per NPC and week. An emote with a
-- name after it ("/kiss Name") or without an NPC target does not count.
---@param token any
---@param target any
---@param source? string the hooked function that saw it
function Tracker.OnEmote(token, target, source)
    if Tracker.emoteProbe then Tracker.emoteProbe(token, target, source) end
    local metric = type(token) == "string" and EMOTE_METRICS[token:upper()]
    if not metric or (target ~= nil and target ~= "") then return end
    local npcID = Api.NpcID("target")
    if not npcID then return end
    addon.AzeCaught.Journal("DEBUG", "challenge." .. metric, "an emote on an NPC", { npc = npcID })
    handle(Challenges.Note(me(), metric, 1, { npc = npcID }, now(), Api.Clock(), Api.IsGrouped()))
end

-- My group changed: a group stops the countdown, the run, a circle attempt and the kill streak.
function Tracker.OnGroupChanged()
    if not Api.IsGrouped() then return end
    Challenges.EndStreak(now())
    if Tracker.circle then Tracker.AbortCircle("group") end
    if Tracker.countdown then
        Tracker.countdown = nil
        addon.Print(Text["Challenge start cancelled: you joined a group."])
        addon.Events.Fire("CHALLENGE_COUNTDOWN", nil)
    end
    checkRun()
end

-- One position sample on the way to a distance on foot and one swimming (each with its own last sample, by the same
-- rules); the yards on foot also count for the map I walk in (its uiMapID: a zone, a city or a smaller map such as a
-- cave).
function Tracker.Sample()
    local x, y, mapID = Api.PlayerPosition()
    local movement = Api.MovementState()
    local afterLoading = Tracker.afterLoading
    local yards, broken = Challenges.FootStep(Tracker.foot, { x = x, y = y, map = mapID, clock = Api.Clock(),
        onFoot = movement.onFoot, afterLoading = afterLoading })
    local swum = Challenges.FootStep(Tracker.swim, { x = x, y = y, map = mapID, clock = Api.Clock(),
        onFoot = movement.swimming, afterLoading = afterLoading })
    Tracker.afterLoading = false
    if yards > 0 or broken then
        handle(Challenges.Note(me(), "footDistance", yards, { broken = broken }, now(), Api.Clock(), Api.IsGrouped()))
    end
    local zone = yards > 0 and Api.PlayerMapID()
    if zone then handle(Challenges.Note(me(), "zones", yards, { zone = zone }, now(), Api.Clock(), Api.IsGrouped())) end
    if swum > 0 then handle(Challenges.Note(me(), "swimDistance", swum, nil, now(), Api.Clock(), Api.IsGrouped())) end
end

-- A companion duel changed: once it has ended with a winner my input plays against an NPC, that NPC counts as beaten.
-- A loss, a draw, an end without a winner (combat, timeout in the pick) and a duel against a player count nothing.
---@param session table
function Tracker.OnDuelChanged(session)
    if type(session) ~= "table" or session.phase ~= "ended" or session.challengeNoted then return end
    session.challengeNoted = true
    local npc, winner = session.npc, session.winner
    if type(npc) ~= "table" or (winner ~= "a" and winner ~= "b") or not addon.Duels.mySides[winner] then return end
    addon.AzeCaught.Journal("DEBUG", "challenge.duel", "a won NPC duel", { npc = npc.npc })
    handle(Challenges.Note(me(), "duelWins", 1, { npc = npc.npc }, now(), Api.Clock(), Api.IsGrouped()))
end

-- A loot window opened: one the client marks as a fishing catch counts (junk and an empty catch too); corpses, chests
-- and herbs do not.
function Tracker.OnLoot()
    if Api.IsFishingLoot() then handle(Challenges.Note(me(), "fish", 1, nil, now(), Api.Clock(), Api.IsGrouped())) end
end

-- I pressed jump: it counts for a jumps run when I am on foot and walked HOP_YARDS since the last counted jump.
function Tracker.OnJump()
    handle(Challenges.Note(me(), "jumps", 1, { onFoot = Api.MovementState().onFoot }, now(), Api.Clock(), Api.IsGrouped()))
end

-- I died: the kill streak ends.
function Tracker.OnDeath()
    addon.AzeCaught.Journal("DEBUG", "challenge.streak", "the kill streak ended by a death")
    Challenges.EndStreak(now())
end

------------------------------------------------------------------ the active run

-- Starts "3, 2, 1" before this week's run. Refused while grouped or when the week's run is on or used.
---@return boolean ok
---@return "grouped"|"running"|"done"|"countdown"|"circle"|nil reason
function Tracker.BeginCountdown()
    if Tracker.countdown then return false, "countdown" end
    if Tracker.circle then addon.Print(Text["Your circle attempt is already on."]) return false, "circle" end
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

------------------------------------------------------------------ the perfect circle

local CIRCLE_REFUSALS = {
    absent = Text["The perfect circle is not one of this week's tasks."],
    grouped = Text["Leave your group to start the challenge: it counts only solo."],
    position = Text["Your position is hidden here: walk a circle outdoors."],
    foot = Text["Get off your mount and walk: the circle counts only on foot."],
    run = Text["Not during your challenge run."],
    circle = Text["Your circle attempt is already on."],
}
local CIRCLE_ABORTS = {
    position = Text["Circle aborted: your position is hidden here."],
    map = Text["Circle aborted: you changed the zone."],
    foot = Text["Circle aborted: only on foot."],
    jump = Text["Circle aborted: you were moved too far at once."],
    group = Text["Circle aborted: you joined a group."],
    loading = Text["Circle aborted: a loading screen."],
    stopped = Text["Circle aborted before it began."],
}
local CIRCLE_MISSES = {
    none = Text["No circle: you never walked around the spot."],
    loop = Text["No circle: the loop was not closed."],
    small = Text["No circle: walk at least 2 yards from the spot."],
}

local function circleChanged() addon.Events.Fire("CIRCLE_CHANGED") end

local function stopCircleTicker()
    local ticker = Tracker.circleTicker
    if type(ticker) == "table" and ticker.Cancel then ticker:Cancel() end
    Tracker.circleTicker = nil
end

-- Whether I may start a circle attempt now: only in a week with the task, solo, outdoors on foot, not during the active
-- run or its countdown and not during another attempt.
---@return boolean ok
---@return "absent"|"grouped"|"position"|"foot"|"run"|"circle"|nil reason
function Tracker.CanStartCircle()
    if Tracker.circle then return false, "circle" end
    if not Challenges.InWeek(now(), "circle") then return false, "absent" end
    if Api.IsGrouped() then return false, "grouped" end
    if Tracker.countdown or Challenges.Running() then return false, "run" end
    if not Api.PlayerPosition() then return false, "position" end
    if not Api.MovementState().onFoot then return false, "foot" end
    return true, nil
end

-- Starts "3, 2, 1" before a circle attempt; the spot where I stand at "Go!" is the centre.
---@return boolean ok
---@return string|nil reason
function Tracker.BeginCircle()
    local ok, reason = Tracker.CanStartCircle()
    if not ok then
        addon.Print(CIRCLE_REFUSALS[reason])
        return false, reason
    end
    Tracker.circle = { started = Api.Clock(), shown = Challenges.COUNTDOWN }
    Tracker.circleResult = nil
    addon.Events.Fire("CHALLENGE_COUNTDOWN", Challenges.COUNTDOWN)
    if C_Timer and C_Timer.NewTicker then
        stopCircleTicker()
        Tracker.circleTicker = C_Timer.NewTicker(addon.Circle.SAMPLE, function()
            addon.Log.Protected("challenge.circle", "the circle sample failed", Tracker.CircleTick)
        end)
    end
    circleChanged()
    return true, nil
end

---@param result { value: integer|nil, reason: string|nil, best: boolean, text: string }
local function endCircle(result)
    stopCircleTicker()
    local during = Tracker.circle
    Tracker.circle = nil
    if during and not during.attempt then addon.Events.Fire("CHALLENGE_COUNTDOWN", nil) end
    result.clock = Api.Clock()
    Tracker.circleResult = result
    addon.AzeCaught.Journal("INFORMATION", "challenge.circle", "a circle attempt ended",
        { value = result.value, reason = result.reason, best = result.best })
    circleChanged()
end

-- Ends the attempt without a score (`reason` one of CIRCLE_ABORTS).
---@param reason string
function Tracker.AbortCircle(reason)
    if not Tracker.circle then return end
    local text = CIRCLE_ABORTS[reason] or CIRCLE_ABORTS.stopped
    addon.Print(text)
    endCircle({ reason = reason, best = false, text = text })
end

-- Scores the attempt; a value above my best is recorded and published at once.
function Tracker.FinishCircle()
    local during = Tracker.circle
    if not during or not during.attempt then Tracker.AbortCircle("stopped") return end
    local value, reason = addon.Circle.Finish(during.attempt)
    if not value then
        addon.Print(CIRCLE_MISSES[reason])
        endCircle({ reason = reason, best = false, text = CIRCLE_MISSES[reason] })
        return
    end
    local week = Challenges.Week(addon.Games.PeriodKey(now()))
    local old = week and week.progress.circle or 0
    handle(Challenges.Note(me(), "circle", value, nil, now(), Api.Clock(), Api.IsGrouped()))
    local best = (week and week.progress.circle or 0) > old
    if best then Tracker.Publish(true) end
    local text = Challenges.ValueText("circle", value)
    text = best and Format(Text["Circle: {value}, a new best!"], { value = text }) or Format(Text["Circle: {value}"], { value = text })
    addon.Print(text)
    endCircle({ value = value, best = best, text = text })
end

-- The Stop button: scores a running attempt, cancels one still in its countdown.
function Tracker.StopCircle()
    if not Tracker.circle then return end
    if Tracker.circle.attempt then Tracker.FinishCircle() else Tracker.AbortCircle("stopped") end
end

-- One 0.1 s step of the attempt: the countdown, then a position sample, the end at Circle.TIME.
function Tracker.CircleTick()
    local during = Tracker.circle
    if not during then stopCircleTicker() return end
    if Api.IsGrouped() then Tracker.AbortCircle("group") return end
    local clock = Api.Clock()
    local x, y, mapID = Api.PlayerPosition()
    local onFoot = Api.MovementState().onFoot
    if not during.attempt then
        local left = Challenges.COUNTDOWN - math.floor(clock - during.started)
        if left > 0 then
            if left ~= during.shown then during.shown = left; addon.Events.Fire("CHALLENGE_COUNTDOWN", left) end
            return
        end
        if not x then Tracker.AbortCircle("position") return end
        if not onFoot then Tracker.AbortCircle("foot") return end
        during.attempt = addon.Circle.New({ x = x, y = y, map = mapID }, clock)
        addon.Events.Fire("CHALLENGE_COUNTDOWN", 0)
        circleChanged()
        return
    end
    local reason = addon.Circle.Step(during.attempt, { x = x, y = y, map = mapID, clock = clock, onFoot = onFoot })
    if reason then Tracker.AbortCircle(reason) return end
    if clock - during.attempt.started >= addon.Circle.TIME then Tracker.FinishCircle() return end
    circleChanged()
end

-- What the live display shows: the attempt's state, or nil when none runs.
---@return CircleLive|nil
function Tracker.CircleLive()
    local during = Tracker.circle
    return during and during.attempt and addon.Circle.Live(during.attempt, Api.Clock()) or nil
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
function onEvent.PLAYER_ENTERING_WORLD()
    Tracker.afterLoading = true
    if Tracker.circle then Tracker.AbortCircle("loading") end
end
function onEvent.PLAYER_REGEN_ENABLED() Tracker.FlushChat() end
function onEvent.LOOT_OPENED() Tracker.OnLoot() end
function onEvent.PLAYER_DEAD() Tracker.OnDeath() end

-- Subscribes and starts the sampler (PLAYER_LOGIN). A run left running by a logout ends now when its time is up or I
-- am grouped; otherwise it resumes.
function Tracker.Start()
    if Tracker.started then return end
    Tracker.started = true
    Tracker.startedAt = Api.Clock()
    addon.Events.On("ENEMY_KILLED", function(npcID, clock, level, hidden)
        addon.Log.Protected("challenge.kill", "counting a kill failed", Tracker.OnKill, npcID, clock, level, hidden)
    end)
    addon.Events.On("DUEL_CHANGED", function(session)
        addon.Log.Protected("challenge.duel", "counting a duel win failed", Tracker.OnDuelChanged, session)
    end)
    addon.Events.On("DATA_CHANGED", function() addon.Log.Protected("challenge.peers", "checking other members' challenges failed", Tracker.CheckPeers) end)
    Tracker.emoteHooks = Api.HookEmote(function(token, target, source)
        addon.Log.Protected("challenge.kiss", "counting an emote failed", Tracker.OnEmote, token, target, source)
    end)
    addon.AzeCaught.Journal("INFORMATION", "challenge.kiss", "emote hooks", { hooked = table.concat(Tracker.emoteHooks, ",") })
    Tracker.jumpHooked = Api.HookJump(function()
        addon.Log.Protected("challenge.jump", "counting a jump failed", Tracker.OnJump)
    end)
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
