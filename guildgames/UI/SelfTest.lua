local addonName, addon = ...

-- DEV BUILD ONLY: tests that run inside the game with one player.
--   /ggd testoutside   duels with other guilds: is the hidden channel joined, does my own message come back through it,
--                      does an addon whisper to myself arrive, how does the client name the targeted player
--   /ggd testinvite    an invented player of another guild invites me: Accept plays a real duel against a bot, Decline
--                      and Block work as for a real player
--   /ggd testtour      walks through every step of the first steps tour and looks at arrow, note and target
--   /ggd testall       all checks that need no hand: outside, the invite window (declined and blocked), the tour
--   /ggd testclean     forgets the invented player (block list, duel list) and opens today's reward again
-- The invented player goes in where a received message goes in, so nothing is sent for it. What two clients do with each
-- other's messages is not tested here. Every result also goes to the journal ("selftest"), which /reload saves.
if not addon.IS_DEVELOPMENT_BUILD then return end

---@class SelfTestModule
local SelfTest = {}
addon.SelfTest = SelfTest

local Duels, OutsideDuels, OutsideChannel, DuelPrompt = addon.Duels, addon.OutsideDuels, addon.OutsideChannel, addon.DuelPrompt
local Tour, TourArrow, Utility, Api = addon.Tour, addon.TourArrow, addon.Utility, addon.Api

-- a first name and a surname, as this client names players; the key is made when a command runs (the realm is known then)
local RIVAL_NAME = "Testrival Selftest"
SelfTest.RIVAL, SelfTest.RIVAL_GUILD = RIVAL_NAME, "Test Rivals"
SelfTest.STEP_SECONDS = 0.6     -- for the client to lay out what a tour step opened
SelfTest.INVITE_SECONDS = 1.5   -- longer than a second: an invite's id has its second in it
SelfTest.ANSWER_SECONDS = 20    -- for my own messages to come back
local PROBE_PREFIX = "GGamesSelf"
local COLORS = { PASS = "ff40ff40", FAIL = "ffff4040", SKIP = "ffffd040", INFO = "ffa0a0a0" }

------------------------------------------------------------------ running and reporting

---@type { name: string, PASS: integer, FAIL: integer, SKIP: integer, INFO: integer }|nil
local run

---@param result "PASS"|"FAIL"|"SKIP"|"INFO"
---@param text string
local function report(result, text)
    if run then run[result] = run[result] + 1 end
    addon.Print(("test: |c%s%s|r %s"):format(COLORS[result], result, Utility.Escape(text)))
    addon.AzeCaught.Journal("INFORMATION", "selftest", result .. " " .. text, {})
end

---@param isRight any
---@param text string
---@param problem? string added when it failed
---@return boolean
local function check(isRight, text, problem)
    report(isRight and "PASS" or "FAIL", isRight and text or text .. (problem and ": " .. problem or ""))
    return isRight and true or false
end

local function finish()
    if not run then return end
    local ended = run
    run = nil
    SelfTest.last = ended
    local line = ("%s: %d passed, %d failed, %d skipped"):format(ended.name, ended.PASS, ended.FAIL, ended.SKIP)
    report(ended.FAIL > 0 and "FAIL" or "PASS", line)
end

-- Runs a part of the test; an error ends the test with a line instead of leaving it open.
---@param callback fun()
local function guarded(callback)
    local isDone = false
    addon.Log.Protected("selftest", "a self test failed", function() callback(); isDone = true end)
    if not isDone then report("FAIL", "stopped by a Lua error") finish() end
end

---@param seconds number
---@param callback fun()
local function later(seconds, callback)
    C_Timer.After(seconds, function() if run then guarded(callback) end end)
end

-- Runs the parts one after the other; each gets the function that starts the next.
---@param name string
---@param parts (fun(done: fun()))[]
local function start(name, parts)
    if run then addon.Print("test: " .. run.name .. " still runs") return end
    run = { name = name, PASS = 0, FAIL = 0, SKIP = 0, INFO = 0 }
    local index = 0
    local function nextPart()
        index = index + 1
        local part = parts[index]
        if part then part(nextPart) else finish() end
    end
    guarded(nextPart)
end

------------------------------------------------------------------ the hidden channel and whispers

---@type table<string, string> the sender as the client wrote it, by "prefix chat type"
local heard = {}
local listener = CreateFrame("Frame")
pcall(listener.RegisterEvent, listener, "CHAT_MSG_ADDON")
listener:SetScript("OnEvent", function(_, _, prefix, _, chatType, sender)
    prefix, chatType, sender = Api.NotSecret(prefix), Api.NotSecret(chatType), Api.NotSecret(sender)
    if not run or (prefix ~= PROBE_PREFIX and prefix ~= OutsideChannel.PREFIX) then return end
    if type(sender) == "string" and Utility.ExactName(sender) == OutsideChannel.Me() then
        heard[prefix .. " " .. tostring(chatType)] = sender
    elseif prefix == PROBE_PREFIX then
        report("FAIL", ("my own whisper came back under another name: %s, I am %s"):format(tostring(sender), tostring(OutsideChannel.Me())))
    end
end)

local function targetFacts()
    local facts = Api.PlayerFacts("target", Api.InCombat())
    if not facts.isPlayer or facts.isMe then
        report("SKIP", "target: no other player targeted; target one of another guild to test how they are read")
        return
    end
    if not check(facts.exactName, "target: the client tells the name", "it is hidden or unknown") then return end
    local isOutsider = addon.DuelInvite.IsOutsider(facts)
    report("INFO", ("target: read as %s, guild %s, another guild: %s, takes duels: %s"):format(facts.exactName,
        facts.guild ~= "" and facts.guild or "none or not known", isOutsider and "yes" or "no",
        OutsideDuels.Seen(facts.exactName, Utility.Now()) and "yes" or "no answer (they need this addon and version)"))
end

---@param done fun()
local function testOutside(done)
    if not OutsideDuels.IsOn() then
        report("SKIP", "duels with other guilds are off: answer the question with Yes or switch them on in the AZEcaught options")
        return done()
    end
    check(OutsideChannel.channel.active, "channel: started")
    local number = Api.ChannelNumber(OutsideChannel.CHAT_CHANNEL)
    check(number, "channel: joined" .. (number and " as no. " .. number or ""),
        ("not joined after %d tries (it joins %d s after the login; are all channel slots taken?)"):format(
            OutsideChannel.joinTries, OutsideChannel.JOIN_DELAY))
    targetFacts()
    heard = {}
    local isEchoAsked = number ~= nil and Duels.Settings().allow
    if isEchoAsked then
        OutsideChannel.hasEcho, OutsideChannel.isDeaf, OutsideChannel.hiSentAt, OutsideChannel.nextHiAt = false, false, nil, 0
    elseif number then
        report("SKIP", "channel: duel invites are switched off, so nothing is said there")
    end
    Api.RegisterAddonPrefix(PROBE_PREFIX)
    local me = OutsideChannel.Me() or ""
    pcall(C_ChatInfo.SendAddonMessage, PROBE_PREFIX, "self", "WHISPER", Utility.WhisperTarget(me) or me)
    report("INFO", ("waiting up to %d s for my own messages"):format(SelfTest.ANSWER_SECONDS))
    local waited = 0
    local function look()
        waited = waited + 1
        local whisper, echo = heard[PROBE_PREFIX .. " WHISPER"], heard[OutsideChannel.PREFIX .. " CHANNEL"]
        if waited < SelfTest.ANSWER_SECONDS and not (whisper and (echo or not isEchoAsked)) then return later(1, look) end
        check(whisper, "whisper: an addon whisper to myself arrived" .. (whisper and " from " .. whisper or ""), "nothing came")
        if isEchoAsked then
            check(echo and OutsideChannel.hasEcho, "channel: my own message came back" .. (echo and " from " .. echo or ""),
                "nothing came; without it the addon asks players by whisper instead")
        end
        done()
    end
    later(1, look)
end

------------------------------------------------------------------ the invented player

---@type { session: table|nil, queue: string[], endpoint: table, ticker: table|nil }|nil
local rival

local function stopRival()
    if rival and rival.ticker then rival.ticker:Cancel() end
    rival, SelfTest.rival = nil, nil
end

-- What I send to the invented player reaches its endpoint; it never leaves this client.
local sendDuel = OutsideChannel.SendDuel
function OutsideChannel.SendDuel(message)
    if message.to ~= SelfTest.RIVAL then return sendDuel(message) end
    if rival then rival.toRival[#rival.toRival + 1] = addon.Codec.Encode(message) end
end

-- Delivers what waits in both directions and lets the invented player's own session run.
local function flushRival()
    local current = rival
    if not current then return end
    for _ = 1, 50 do
        local encoded = table.remove(current.toRival, 1)
        if encoded then
            current.endpoint:OnMessage(addon.Codec.Decode(encoded), OutsideChannel.Me())
        else
            encoded = table.remove(current.toMe, 1)
            if not encoded then break end
            if OutsideChannel.Accept(SelfTest.RIVAL, "WHISPER") and OutsideChannel.Admit(SelfTest.RIVAL) then
                current.status, current.reason = OutsideChannel.OnMessage(addon.Codec.Decode(encoded), SelfTest.RIVAL)
            else
                current.status, current.reason = "dropped", "not heard"
            end
        end
    end
    if current.session then current.session:Tick(Utility.Now()) end
    local isOver = not current.session or current.session.phase == "ended"
    if isOver and Duels.OutsideOpponent() ~= SelfTest.RIVAL and #current.toMe + #current.toRival == 0 then stopRival() end
end
SelfTest.Flush = flushRival

-- The invented player invites me, as a received whisper would.
local function inviteMe()
    stopRival()
    local current = { toMe = {}, toRival = {} }
    current.endpoint = addon.DuelRemote.Endpoint({ me = function() return SelfTest.RIVAL end, nameOf = Utility.ExactName, now = Utility.Now,
        version = addon.VERSION, isOutside = true, log = addon.Log,
        send = function(message)
            if message.k == "inv" then message.t = "INVITE" end
            current.toMe[#current.toMe + 1] = addon.Codec.Encode(message)
        end,
        busy = function() return current.session ~= nil and current.session.phase ~= "ended" end,
        current = function() return current.session end,
        start = function(options)
            local environment = Duels.Environment()
            environment.onAction, environment.onChange = nil, nil   -- only my own session talks to the UI
            current.session = addon.DuelSession.New({ id = options.id, seats = options.seats, phase = options.phase,
                environment = environment, pause = options.pause })
            current.session:Refresh()
            return current.session
        end,
        localSeat = function() return addon.DuelDev.BotSeat() end,
        guildName = function() return SelfTest.RIVAL_GUILD end })
    rival, SelfTest.rival = current, current
    current.ticker = C_Timer.NewTicker(0.2, function() addon.Log.Protected("selftest.rival", "the invented player failed", flushRival) end)
    current.endpoint:Invite(OutsideChannel.Me(), addon.DuelDev.BotSeat())
    flushRival()
end

-- The waiting times between invites, so a test can be repeated at once.
local function forgetWaits()
    local memory = OutsideDuels.memory
    memory.windowAt, memory.refused[SelfTest.RIVAL], memory.replied[SelfTest.RIVAL] = nil, nil, nil
    memory.counts[SelfTest.RIVAL], memory.muted[SelfTest.RIVAL] = nil, nil
end

-- Whether any invite window is open, whoever it names.
local function isPromptOpen()
    local frame = DuelPrompt.widgets.frame
    return DuelPrompt.current ~= nil and frame ~= nil and frame:IsShown() and true or false
end

local function isAsking() return isPromptOpen() and Duels.OutsideOpponent() == SelfTest.RIVAL end

-- Why no invite can be shown now, or nil.
---@return string|nil
local function whyNoInvite()
    if not OutsideDuels.IsOn() then return "duels with other guilds are off: answer the question with Yes or switch them on in the options" end
    if not Duels.Settings().allow then return "duel invites are switched off in the options" end
    if Duels.Occupied() then return "a duel, a game or combat runs" end
    if #Duels.MyFighters() == 0 then return "no companion with a fighter: catch one first" end
    return nil
end

---@param done fun()
local function testWindow(done)
    local problem = whyNoInvite()
    if problem then report("SKIP", "invite: " .. problem) return done() end
    local wasBlocked = OutsideDuels.IsBlocked(SelfTest.RIVAL)
    OutsideDuels.Unblock(SelfTest.RIVAL)
    local wait, widgets = SelfTest.INVITE_SECONDS, DuelPrompt.widgets
    local function isClosed(text) check(not isPromptOpen() and not Duels.Busy(), text, "the invite is still open") end
    local function invite(isFresh)
        if isFresh then forgetWaits() end
        inviteMe()
    end
    local steps = {
        function() invite(true) end,
        function()
            if check(isAsking(), "invite: the window of the invented player opened", tostring(rival and rival.reason)) then
                check((widgets.guild:GetText() or ""):find(SelfTest.RIVAL_GUILD, 1, true) and widgets.guild:IsShown(), "invite: it shows the guild")
                check(widgets.block:IsShown(), "invite: it shows the Block button")
            end
            DuelPrompt.Answer(false)
            flushRival()
        end,
        function() isClosed("decline: the window closed") invite(false) end,
        function()
            check(not isPromptOpen(), "decline: the next invite is not shown for a while", "the window opened again")
            Duels.End("abort")
        end,
        function() invite(true) end,
        function() check(isAsking(), "block: the window opened", tostring(rival and rival.reason)) DuelPrompt.Block() flushRival() end,
        function()
            isClosed("block: the window closed")
            check(OutsideDuels.IsBlocked(SelfTest.RIVAL), "block: the player is on the block list")
            invite(true)
        end,
        function()
            check(not isPromptOpen(), "block: a blocked player's invite is not shown", "the window opened")
            if Duels.OutsideOpponent() then Duels.End("abort") end
            stopRival(); forgetWaits()
            if not wasBlocked then OutsideDuels.Unblock(SelfTest.RIVAL) end
            addon.Events.Fire("OUTSIDE_SEEN", SelfTest.RIVAL)
        end,
    }
    local function go(index)
        if not steps[index] then return done() end
        steps[index]()
        later(wait, function() go(index + 1) end)
    end
    go(1)
end

------------------------------------------------------------------ the tour

---@param frame table
---@return TourRect|nil
local function rectOf(frame) return TourArrow.ScreenRect(frame) end

-- What is wrong with what the tour shows for `step`, or nil.
---@param step TourStep
---@return string|nil
local function tourProblem(step)
    local pointer, widgets = TourArrow.state.pointer, TourArrow.widgets
    if not pointer then return "nothing to point at: the button is missing or hidden" end
    if pointer.key ~= step.key then return "it shows " .. pointer.key end
    if pointer.isReturn then return "it only points at the way back" end
    if not (widgets.frame:IsShown() and widgets.arrow:IsShown()) then return "arrow and note are hidden: the button is off the screen" end
    local canTell, isCut = pcall(function() return Api.NotSecret(widgets.text:IsTruncated()) end)
    if canTell and isCut == true then return "the note's text is cut off" end
    local note, target = rectOf(widgets.frame), rectOf(pointer.target)
    if not (note and target) then return "the client does not tell where they are" end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if note.left < -1 or note.bottom < -1 or note.right > width + 1 or note.top > height + 1 then return "the note leaves the screen" end
    if note.left < target.right - 1 and target.left < note.right - 1 and note.bottom < target.top - 1 and target.bottom < note.top - 1 then
        return "the note covers what it points at"
    end
    return nil
end

---@param done fun()
local function testTour(done)
    local function isWaiting()
        local isBlocked, isRestricted = TourArrow.Waits()
        return isBlocked or isRestricted
    end
    if isWaiting() then
        local question = addon.OutsideDuelsPrompt.widgets.frame
        report("SKIP", "tour: it waits: " .. (Duels.Busy() and "a duel or an invite is open" or addon.GamesTab.IsBusy() and "a game runs"
            or question and question:IsShown() and "the question about other guilds is open" or "combat or a dungeon"))
        return done()
    end
    local ui = addon.UIHelpers.Settings()
    local saved, wasMinimal = Utility.DeepCopy(ui.tour), addon.PetView.IsShown()
    local good = 0
    addon.UI.SetMode("minimal")
    addon.SlashCommands.tour("")
    local function restore()
        ui.tour = saved
        TourArrow.Look()
        addon.UI.SetMode(wasMinimal and "minimal" or "full")
    end
    local function look(index)
        local step = Tour.STEPS[index]
        if not step then
            check(ui.tour.step == Tour.DONE, "tour: it ends after the last step", "it is at " .. tostring(ui.tour.step))
            report("INFO", ("tour: %d of %d steps point at the right place"):format(good, #Tour.STEPS))
            restore()
            return done()
        end
        if isWaiting() then
            report("SKIP", "tour: stopped at " .. step.key .. ", it waits now (combat or a running game)")
            restore()
            return done()
        end
        TourArrow.Look()
        local problem = tourProblem(step)
        if check(not problem, ("tour: step %d %s"):format(index, step.key), problem) then good = good + 1 end
        local pointer = TourArrow.state.pointer
        if pointer and pointer.key == step.key and not pointer.isReturn then
            TourArrow.Go(1)
        else   -- the button that leads on is missing: go to the next step without it
            local following = Tour.STEPS[index + 1]
            ui.tour.step = following and following.key or Tour.DONE
            TourArrow.Look()
            for _ = 1, 3 do
                local now = TourArrow.state.pointer
                if now and now.isReturn then TourArrow.Go(1) end
            end
        end
        later(SelfTest.STEP_SECONDS, function() look(index + 1) end)
    end
    later(SelfTest.STEP_SECONDS, function() look(1) end)
end

------------------------------------------------------------------ the commands

---@param name string
---@param action fun()
local function command(name, action)
    addon.SlashCommands[name] = function()
        SelfTest.RIVAL = Utility.ExactName(RIVAL_NAME) or RIVAL_NAME
        addon.Log.Protected("selftest." .. name, "a self test could not start", action)
    end
end

command("testoutside", function() start("testoutside", { testOutside }) end)
command("testtour", function() start("testtour", { testTour }) end)
command("testall", function() start("testall", { testOutside, testWindow, testTour }) end)

command("testinvite", function()
    if run then addon.Print("test: " .. run.name .. " still runs") return end
    local problem = whyNoInvite()
    if problem then report("SKIP", "invite: " .. problem) return end
    if OutsideDuels.IsBlocked(SelfTest.RIVAL) then
        inviteMe()
        report(isAsking() and "FAIL" or "PASS", "the invented player is blocked, its invite " .. (isAsking() and "opened anyway" or "was not shown"))
        report("INFO", "unblock it in the AZEcaught options, or /ggd testclean")
        return
    end
    forgetWaits()
    inviteMe()
    if not isAsking() then report("FAIL", "invite: no window opened: " .. tostring(rival and rival.reason)) return end
    report("INFO", "the invented player invites you: Accept, Decline or Block. Today's reward is "
        .. (OutsideDuels.IsRewardOpen(Utility.Now()) and "open" or "already paid (/ggd testclean opens it again)"))
end)

command("testclean", function()
    if run then addon.Print("test: " .. run.name .. " still runs") return end
    if Duels.OutsideOpponent() == SelfTest.RIVAL then Duels.End("abort") end
    stopRival(); forgetWaits()
    OutsideDuels.Unblock(SelfTest.RIVAL)
    OutsideDuels.Unblock("Testrival")   -- its name in an earlier dev build
    local caught = addon.AzeCaught.State()
    if type(caught.outsideDuels) == "table" then caught.outsideDuels[SelfTest.RIVAL] = nil end
    caught.outsidePaid = nil
    addon.Events.Fire("OUTSIDE_SEEN", SelfTest.RIVAL)
    addon.Events.Fire("CAUGHT_CHANGED")
    report("INFO", "the invented player is forgotten and today's reward is open again; coins already paid stay")
end)
