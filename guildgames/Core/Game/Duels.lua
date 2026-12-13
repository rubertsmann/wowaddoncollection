local addonName, addon = ...

-- The client side of companion duels: holds the one running session (Core/Minigames/DuelSession.lua), runs its timers
-- once a second, gives bots their thinking time (C_Timer) and ends the duel when I enter combat. One duel at a time.
-- Messages to and from the opponent go through Duels.endpoint (Core/Minigames/DuelRemote.lua) on the guild channel.
-- Internal events: DUEL_ACTION(session, side, action, events) after every accepted action, DUEL_CHANGED(session).
---@class DuelsModule
local Duels = {}
addon.Duels = Duels

---@type DuelSessionObject|nil
Duels.session = nil
---@type table<string, boolean> the sides I control in the running session
Duels.mySides = {}
-- Who answers my seat's prompts: handlers per need ("accept", "pick", "turn", "replace", or "*" for every need), added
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
-- duel icon at a targeted NPC (both default on).
---@return { allow: boolean, npcIcon: boolean }
function Duels.Settings()
    local ui = addon.Store.db.ui
    local settings = type(ui.duels) == "table" and ui.duels or {}
    ui.duels = { allow = settings.allow ~= false, npcIcon = settings.npcIcon ~= false }
    return ui.duels
end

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

local function tick()
    local session = Duels.session
    if not session or session.phase == "ended" then stopTicker() return end
    session:Tick(addon.Utility.Now())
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
                    { id = session.id, why = session.why, winner = session.winner or "-", turn = session.state and session.state.turn or 0 })
            end
            addon.Events.Fire("DUEL_CHANGED", session)
        end,
        log = addon.Log,
    }
end

-- True while a duel (invite, pick or fight) runs.
---@return boolean
function Duels.Busy() return Duels.session ~= nil and Duels.session.phase ~= "ended" end

-- True when an invite must be declined as busy: a duel, combat, or a Survivor / Survivor Dash / runner run.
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
---@param options { id: string, seats: table, mySides: table<string, boolean>, phase?: string, npc?: DialogNpc }
---@return DuelSessionObject|nil
---@return string|nil reason
function Duels.Start(options)
    if Duels.Busy() then return nil, "busy" end
    if addon.Api.InCombat() then return nil, "combat" end
    local session = addon.DuelSession.New({ id = options.id, seats = options.seats, phase = options.phase,
        environment = Duels.Environment() })
    Duels.session, Duels.mySides = session, options.mySides or {}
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

-- Entering combat ends the duel (pick or fight) without a winner.
local combatFrame = CreateFrame("Frame")
pcall(combatFrame.RegisterEvent, combatFrame, "PLAYER_REGEN_DISABLED")
combatFrame:SetScript("OnEvent", function()
    addon.Log.Protected("duel.combat", "ending the duel on combat failed", Duels.End, "combat")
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
