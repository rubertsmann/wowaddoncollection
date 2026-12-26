local addonName, addon = ...

-- The client side of companion duels: holds the one running session (Core/Minigames/DuelSession.lua), runs its timers
-- once a second, gives bots their thinking time (C_Timer) and pauses the duel while I am in combat (or ends it, by the
-- duel's rule: the inviter's option, or mine against an NPC or a bot). One duel at a time.
-- Messages to and from the opponent go through Duels.endpoint (Core/Minigames/DuelRemote.lua) on the guild channel.
-- Internal events: DUEL_ACTION(session, side, action, events) after every accepted action, DUEL_CHANGED(session).
---@class DuelsModule
local Duels = {}
addon.Duels = Duels

---@type DuelSessionObject|nil
Duels.session = nil
---@type table<string, boolean> the sides I control in the running session
Duels.mySides = {}
-- Who answers my seat's prompts: handlers per need ("accept", "pick", "choose", "replace", or "*" for every need), added
-- by the screens that ask (the invite prompt, the team pick, the battle view; the dev build's chat commands use "*").
---@type table<string, fun(session: DuelSessionObject, side: "a"|"b", need: string)[]>
Duels.promptHandlers = {}
---@type boolean|nil the dev build's duel loop runs: my side picks with the chat command (UI/DuelPick.lua)
Duels.chatPick = nil

-- Adds a handler for `need` ("*": every need).
---@param need string
---@param handler fun(session: DuelSessionObject, side: "a"|"b", need: string)
function Duels.AddPromptHandler(need, handler)
    Duels.promptHandlers[need] = Duels.promptHandlers[need] or {}
    table.insert(Duels.promptHandlers[need], handler)
end

-- My seat: the session's prompts go to the handlers of their need; the screens answer with session:Submit(side, action,
-- seat).
---@return DuelController
function Duels.LocalSeat()
    return addon.DuelSession.Local({ onPrompt = function(session, side, need)
        for _, key in ipairs({ need, "*" }) do
            for _, handler in ipairs(Duels.promptHandlers[key] or {}) do
                addon.Log.Protected("duel.prompt", "a duel prompt failed", handler, session, side, need)
            end
        end
    end })
end

-- The duel settings (db.ui.duels, shared by the account's characters): `allow` = take duel invites, `npcIcon` = the
-- duel icon at a targeted NPC (both default on), `combat` = what combat does to the duels I start: "pause" (default)
-- or "end", `outside` = duels with other guilds (nil: not asked yet), `nicknames` = false hides the nicknames of other
-- players' creatures.
---@return { allow: boolean, npcIcon: boolean, combat: "pause"|"end", outside?: boolean, nicknames?: false }
function Duels.Settings()
    local ui = addon.Store.db.ui
    local settings = type(ui.duels) == "table" and ui.duels or {}
    ui.duels = { allow = settings.allow ~= false, npcIcon = settings.npcIcon ~= false,
        combat = settings.combat == "end" and "end" or "pause", nicknames = settings.nicknames == false and false or nil }
    if type(settings.outside) == "boolean" then ui.duels.outside = settings.outside end
    return ui.duels
end

-- True when combat pauses the duels I start (my option).
---@return boolean
function Duels.PauseOnCombat() return Duels.Settings().combat ~= "end" end

-- My seat for an incoming invite, or nil to decline it (invites turned off, or nobody can show the prompt).
---@type fun(side: "a"|"b", opponent: string): DuelController|nil
Duels.localSeatFor = function()
    if not Duels.Settings().allow or not Duels.promptHandlers.accept then return nil end
    return Duels.LocalSeat()
end

local ticker

local function stopTicker()
    if ticker then ticker:Cancel() end
    ticker = nil
end

-- The opponent of a guild duel is in my group and the client shows them in combat, but their own word ("pz", or the
-- end of a duel that does not pause) has not come: in a dungeon the client may refuse it until their fight is over.
-- Pauses their side (their "rs" resumes it) or ends the duel ("combat"), as their client does, so their silence never
-- runs out as "left". A side that resumed less than OPPONENT_RESUME_QUIET seconds ago is left alone: the group unit can
-- still show the fight that just ended.
local OPPONENT_RESUME_QUIET = 5

---@param session DuelSessionObject
---@param now number
function Duels.WatchOpponent(session, now)
    if session.phase ~= "picking" and session.phase ~= "fighting" then return end
    local remote = addon.DuelRemote.RemoteSeat(session)
    if not remote or session.paused[remote.side] then return end
    if now - (session.resumedAt[remote.side] or -math.huge) < OPPONENT_RESUME_QUIET then return end
    if addon.Api.GroupMemberInCombat(remote.opponent, remote.endpoint.environment.isOutside) ~= true then return end
    if session.pause then
        session:Pause(remote.side, now)
        addon.Log.Information("duel.pause", "the duel paused: my opponent is in combat (group)", { id = session.id })
    else
        Duels.End("combat")
    end
end

local function tick()
    local session = Duels.session
    if not session or session.phase == "ended" then stopTicker() return end
    local now = addon.Utility.Now()
    Duels.WatchOpponent(session, now)
    if session.phase == "ended" then return end
    session:Tick(now)
    if Duels.endpoint then Duels.endpoint:Tick() end
end

---@return DuelSessionEnvironment
function Duels.Environment()
    return {
        now = addon.Utility.Now,
        schedule = function(delaySeconds, callback)
            C_Timer.After(delaySeconds, function()
                addon.Log.Protected("duel.schedule", "a delayed duel answer failed", callback)
            end)
        end,
        onAction = function(session, side, action, events) addon.Events.Fire("DUEL_ACTION", session, side, action, events) end,
        onChange = function(session)
            if session.phase == "ended" and not session.closed then
                session.closed = true
                stopTicker()
                addon.Log.Information("duel.over", "a duel ended",
                    { id = session.id, why = session.why, winner = session.winner or "-", round = session.state and session.state.round or 0 })
                addon.Log.Protected("duel.outside", "noting a duel with another guild failed", Duels.OnOutsideEnded, session)
            end
            addon.Events.Fire("DUEL_CHANGED", session)
        end,
        log = addon.Log,
    }
end

-- True while a duel (invite, pick or fight) runs.
---@return boolean
function Duels.Busy() return Duels.session ~= nil and Duels.session.phase ~= "ended" end

-- True when an invite must be declined as busy: a duel, combat, or a Survivor / Companion Surfer / runner run.
---@return boolean
function Duels.Occupied()
    if Duels.Busy() or addon.Api.InCombat() then return true end
    for _, view in ipairs({ addon.SurvivorArena, addon.LaneRunnerView, addon.RunnerView }) do
        if type(view) == "table" and type(view.state) == "table" and view.state.run then return true end
    end
    return false
end

-- My party as duel fighters (arena snapshots with their 4 moves), in party order.
---@return table[]
function Duels.MyFighters()
    local fighters = {}
    for _, companion in ipairs(addon.AzeCaught.Party()) do
        local fighter = addon.Arena.Fighter(companion)
        if fighter then
            fighter.mv = addon.DuelAbilities.MovesOf(companion)
            fighters[#fighters + 1] = fighter
        end
    end
    return fighters
end

-- Starts a session with the given seats; `mySides` names the sides my own input plays. Refused while one runs.
---@param options { id: string, seats: table, mySides: table<string, boolean>, phase?: string, npc?: DialogNpc, pause?: boolean, outside?: { name: string, guild?: string } }
---@return DuelSessionObject|nil
---@return string|nil reason
function Duels.Start(options)
    if Duels.Busy() then return nil, "busy" end
    if addon.Api.InCombat() then return nil, "combat" end
    local pause = options.pause
    if pause == nil then pause = Duels.PauseOnCombat() end
    local session = addon.DuelSession.New({ id = options.id, seats = options.seats, phase = options.phase,
        environment = Duels.Environment(), pause = pause })
    Duels.session, Duels.mySides = session, options.mySides or {}
    session.outside = options.outside   -- the opponent is not in my guild
    session.npc = options.npc   -- before the first prompt: the pick of an NPC duel shows wounds
    stopTicker()
    ticker = C_Timer.NewTicker(1, function() addon.Log.Protected("duel.tick", "the duel timer failed", tick) end)
    addon.Log.Information("duel.start", "a duel session started", { id = options.id, a = options.seats.a.kind, b = options.seats.b.kind })
    session:Refresh()
    addon.Events.Fire("DUEL_CHANGED", session)
    return session
end

-- Starts a duel against an NPC (Core/Minigames/NpcDuels.lua): my seat picks as usual, the bot fields the NPC's team
-- in its order under the NPC's name. Returns the session, or nil and why not (NpcDuels.Refusal, or Start's reasons).
---@param npc DialogNpc
---@return DuelSessionObject|nil
---@return string|nil reason
function Duels.StartNpc(npc)
    local NpcDuels = addon.NpcDuels
    local reason = NpcDuels.Refusal(npc, { fighters = #Duels.MyFighters(), boxed = #addon.AzeCaught.Boxed(),
        ready = addon.Wounds.Summary(addon.AzeCaught.Party()).ready,
        busy = Duels.Occupied(), combat = addon.Api.InCombat() })
    if reason then return nil, reason end
    local team = NpcDuels.Team(npc, addon.CreatureLibrary.clientLocale)
    if #team == 0 then return nil, "team" end
    local bot = addon.DuelBot.Controller({ roster = team, count = #team, ordered = true, name = npc.name or "?" })
    local id = NpcDuels.SeedText(npc) .. "#" .. math.floor(addon.Utility.Now())
    local session, startReason = Duels.Start({ id = id, seats = { a = Duels.LocalSeat(), b = bot }, mySides = { a = true },
        phase = "picking", npc = npc })
    if not session then return nil, startReason end
    addon.Log.Information("duel.npc", "a duel against an NPC started", { npc = npc.npc, level = npc.level, map = npc.map, team = #team })
    return session
end

-- Ends the running duel from my side (`why`: abort, combat, ...). Nothing happens without one.
---@param why string
function Duels.End(why)
    local session = Duels.session
    if not Duels.Busy() then return end
    local side = Duels.mySides.a and "a" or Duels.mySides.b and "b" or "a"
    session:Submit(side, { k = "end", why = why })
    addon.Log.Information("duel.end", "a duel ended from here", { id = session.id, why = why })
end

-- I entered (`inCombat` true) or left combat. A duel whose rule pauses (in its pick or fight) pauses my sides and
-- tells the opponent; every other running duel ends without a winner when I enter combat.
---@param inCombat boolean
function Duels.OnCombat(inCombat)
    local session = Duels.session
    if not Duels.Busy() then return end
    local now = addon.Utility.Now()
    if inCombat then
        if not (session.pause and (session.phase == "picking" or session.phase == "fighting")) then Duels.End("combat") return end
        for side in pairs(Duels.mySides) do session:Pause(side, now) end
        addon.Log.Information("duel.pause", "the duel paused: I am in combat", { id = session.id })
    else
        local changed = false
        for side in pairs(Duels.mySides) do changed = session:Resume(side, now) or changed end
        if not changed then return end
        addon.Log.Information("duel.resume", "I left combat", { id = session.id, paused = session:IsPaused() and 1 or 0 })
    end
    local remote = addon.DuelRemote.RemoteSeat(session)
    if remote then remote.endpoint:SendState(session) end
end

local combatFrame = CreateFrame("Frame")
pcall(combatFrame.RegisterEvent, combatFrame, "PLAYER_REGEN_DISABLED")
pcall(combatFrame.RegisterEvent, combatFrame, "PLAYER_REGEN_ENABLED")
combatFrame:SetScript("OnEvent", function(_, event)
    addon.Log.Protected("duel.combat", "the duel's combat handling failed", Duels.OnCombat, event == "PLAYER_REGEN_DISABLED")
end)

-- The guild-channel door of my duels.
Duels.endpoint = addon.DuelRemote.Endpoint({
    me = addon.Utility.Me,
    now = addon.Utility.Now,
    version = addon.VERSION,
    send = function(message) addon.Communication.Send(message, "GUILD") end,
    busy = Duels.Occupied,
    current = function() return Duels.session end,
    start = function(options) return Duels.Start(options) end,
    localSeat = function(side, opponent) return Duels.localSeatFor and Duels.localSeatFor(side, opponent) or nil end,
    isOnline = function(name) return addon.Api.IsOnline(name) end,
    pauseOnCombat = function() return Duels.PauseOnCombat() end,
    log = addon.Log,
})

-- A DUEL message from the guild channel (Core/Net/Sync.lua). Drops are journaled at debug level.
---@param message table
---@param sender string
function Duels.OnMessage(message, sender)
    local status, reason = Duels.endpoint:OnMessage(message, sender)
    if status ~= "ok" then
        addon.Log.Debug("duel.message", "a duel message was not used", { status = status, reason = tostring(reason), k = tostring(message.k) })
    end
end

-- Invites a guild member to a duel; `seat` plays my side. Returns the session or nil and why not.
---@param opponent string
---@param seat DuelController
---@return DuelSessionObject|nil
---@return string|nil reason
function Duels.Invite(opponent, seat) return Duels.endpoint:Invite(opponent, seat) end

------------------------------------------------------------------ players outside my guild

-- Whether `name` of `guild` belongs to my guild (then the guild channel is the only way to duel).
---@param name string
---@param guild string|nil
---@return boolean
function Duels.IsSameGuild(name, guild)
    if (addon.Communication.roster or {})[name] then return true end
    local mine = addon.Api.GuildName("player")
    return mine ~= nil and guild == mine
end

-- The opponent of my running duel (or invite) when they are not in my guild, else nil.
---@return string|nil
function Duels.OutsideOpponent()
    local session = Duels.session
    return Duels.Busy() and session.outside and session.outside.name or nil
end

-- The door for players outside my guild: the same duel, carried by Core/Net/OutsideChannel.lua.
Duels.outsideEndpoint = addon.DuelRemote.Endpoint({
    isOutside = true,
    me = function() return addon.OutsideChannel.Me() end,
    nameOf = addon.Utility.ExactName,
    now = addon.Utility.Now,
    version = addon.VERSION,
    send = function(message) addon.OutsideChannel.SendDuel(message) end,
    busy = Duels.Occupied,
    current = function() return Duels.session end,
    start = function(options)
        options.outside = { name = options.opponent, guild = options.guild }
        return Duels.Start(options)
    end,
    localSeat = function(side, opponent) return Duels.localSeatFor and Duels.localSeatFor(side, opponent) or nil end,
    pauseOnCombat = function() return Duels.PauseOnCombat() end,
    guildName = function() return addon.Api.GuildName("player") end,
    ownNames = addon.OutsideDuels.OwnNames,
    mayReply = function(name) return addon.OutsideDuels.TakeReply(name, addon.Utility.Now()) end,
    log = addon.Log,
})

-- Invites a player outside my guild. Returns the session or nil and why not.
---@param opponent string
---@param guild string|nil
---@param seat DuelController
---@return DuelSessionObject|nil
---@return string|nil reason
function Duels.InviteOutside(opponent, guild, seat)
    if not addon.OutsideDuels.IsOn() then return nil, "off" end
    if Duels.IsSameGuild(opponent, guild) then return nil, "guild" end
    return Duels.outsideEndpoint:Invite(opponent, seat, guild)
end

-- A duel message of a player outside my guild. Returns "ok", "ignored" or "dropped" and a reason.
---@param message table
---@param sender string
---@return string status
---@return string|nil reason
function Duels.OnOutsideMessage(message, sender)
    local OutsideDuels, now = addon.OutsideDuels, addon.Utility.Now()
    local isInvite = message.k == "inv"
    if isInvite then
        message.g = addon.Api.GuildOfPlayer(sender) or message.g   -- what the client says beats what they send
        if Duels.IsSameGuild(sender, message.g) then return "dropped", "a guild member" end
        local isCrossed = Duels.OutsideOpponent() == sender   -- we invited each other: neither is a request to refuse
        if not isCrossed then
            local allowed, refusal = OutsideDuels.MayInvite(sender, now)
            if not allowed then return "dropped", refusal end
        end
    end
    local status, reason = Duels.outsideEndpoint:OnMessage(message, sender)
    local session = Duels.session
    if isInvite and status == "ok" and session and session.id == message.id and session.phase == "invite" then
        OutsideDuels.NoteWindow(now)
    end
    return status, reason
end

-- The client says my opponent is gone.
function Duels.OutsideOpponentLeft()
    local remote = Duels.OutsideOpponent() and addon.DuelRemote.RemoteSeat(Duels.session)
    if remote then Duels.session:Submit(remote.side, { k = "end", why = "left" }, remote) end
end

-- Blocks a player outside my guild and ends what runs with them.
---@param name string
function Duels.Block(name)
    addon.OutsideDuels.Block(name, addon.Utility.Now())
    if Duels.OutsideOpponent() == name then
        local session = Duels.session
        if session.phase == "invite" and Duels.mySides.b then
            session:Submit("b", { k = "decline", why = "declined" }, session.seats.b)
        else
            Duels.End("abort")
        end
    end
    addon.Log.Information("outside.block", "a player was blocked", {})
    addon.Events.Fire("OUTSIDE_SEEN", name)
end

-- An outside duel ended: a refused invite starts the waiting time, a fought duel goes into the list of opponents and
-- the first win of the day is paid. Once per duel.
---@param session DuelSessionObject
function Duels.OnOutsideEnded(session)
    if not session.outside or session.phase ~= "ended" or session.isNoted then return end
    session.isNoted = true
    local OutsideDuels, now = addon.OutsideDuels, addon.Utility.Now()
    local name, guild = session.outside.name, session.outside.guild
    local mySide = Duels.mySides.a and "a" or "b"
    if mySide == "b" and not session.teams.a and (session.why == "declined" or session.why == "expired") then
        OutsideDuels.NoteRefused(name, now)
    end
    if session.winner ~= "a" and session.winner ~= "b" then return end
    if Duels.IsSameGuild(name, guild) then return end
    local theirSide = mySide == "a" and "b" or "a"
    local isWon = session.winner == mySide
    local sides = session.state and session.state.sides or {}
    OutsideDuels.NoteDuel(name, guild, isWon, { mine = session.teams[mySide], theirs = session.teams[theirSide] },
        { mine = sides[mySide], theirs = sides[theirSide] }, now)
    if isWon then
        session.paid = OutsideDuels.PayWin(addon.Utility.Me(), name, session.why, now)
        if session.paid > 0 then
            addon.Print(addon.Locale.Format(addon.Text["First win of the day against another guild: {coins}."],
                { coins = addon.Model.MoneyText(session.paid) }))
        end
    end
    addon.Events.Fire("CAUGHT_CHANGED")
end
