local addonName, addon = ...

-- DEV BUILD ONLY: companion duels without a second player (/ggd duel ...). The team pick has its window
-- (UI/DuelPick.lua), the fight its battle view (UI/DuelView.lua); the chat lines and answers below stay as a dev aid:
--   bot     me (side a) against a bot that picks from copies of my own companions
--   both    I play both sides (each prompt says which side is asked)
--   watch   bot against bot, at the bot's normal thinking time
--   loop    I invite a bot over an in-memory guild channel (real messages, codec, checksums; no guild needed)
--   loop in the bot invites me over that channel (answer with accept or decline)
--   stop    ends the running duel ("abort"), status  prints the state
--   moves   lists my companions (roster numbers) with their 4 moves
--   learn <n> <slot> <ability id>   puts an ability into a move slot of companion n (no book; the type must allow it)
--   learn <n> random                 gives companion n 4 random abilities its type may learn
--   book <ability id> | random | all   gives me spellbooks (all: one of each; random: 5 random ones) to test teaching
--   icons   checks that every ability, element, status and Abilities view icon exists in this client
--   probe on|off   sends one guild addon message (own prefix: no member's addon reads it) when I enter combat and 3 s
--           later, and prints and journals what the client answered (can a paused duel tell the opponent in combat?)
--   outside        prints the state of the duels with other guilds: hidden channel, who is known, what the client says
--           about my target (both name parts, guild)
--   outside send   sends one test message on the hidden channel, by whisper to my target, SAY and YELL (own prefix) and
--           prints each result code; every dev client in reach prints what arrives, with its chat type and raw sender
-- /ggd books [+n | -n | 0 | legendary]  previews the spellbook shop n days ahead (the Shop shows that day; 0 back to
--   today; legendary: the next legendary day) and lists its offers; a buy then counts for the previewed day
-- /ggd shop [books]  opens the Shop window without an innkeeper (books: on the Spellbooks section)
-- The bot seat gives each of its companions 4 random abilities its type may learn.
-- Answers: accept, decline, pick [roster numbers ...] (none: the first six), <move id> (attack, block, guard, focus),
-- switch <slot>, replace <slot>, forfeit, win (the other side forfeits: my side wins the running fight at once, with
-- its normal end: records, rewards, dungeon progress). Plain English on purpose: dev-only, not localized.
-- While the dev build runs, a real guild member's invite is answered in chat too (Duels.localSeatFor).
if not addon.IS_DEVELOPMENT_BUILD then return end

---@class DuelDevModule
local DuelDev = {}
addon.DuelDev = DuelDev

local Duels, Duel, DuelMoves, DuelBot, DuelSession = addon.Duels, addon.Duel, addon.DuelMoves, addon.DuelBot, addon.DuelSession

local USAGE = "usage: duel bot | both | watch | loop [in] | stop | status | accept | decline | pick [n ...] | <move> | switch <slot>"
    .. " | replace <slot> | forfeit | win | moves | learn <n> <slot> <ability> | learn <n> random | book <ability> | book random | book all | icons"
    .. " | probe on|off | outside [send]"
local LOOP_NAME = "Bot-Loop"   -- the loop bot's name (no guild member has a name with this realm)
local SIDE_NAMES = { a = "A", b = "B" }

local function say(text) addon.Print("duel: " .. text) end

---@param fighter table
---@return string
local function fighterName(fighter) return tostring(fighter.nk or fighter.n or "?") end

---@param session DuelSessionObject
---@param side "a"|"b"
---@param slot integer
---@return string
local function duelistText(session, side, slot)
    local duelist = session.state.sides[side].team[slot]
    return ("%s%d %s %d/%d"):format(SIDE_NAMES[side], slot, fighterName(duelist.f), duelist.hp, duelist.mhp)
end

---@param session DuelSessionObject
---@param side "a"|"b"
---@return string
local function teamText(session, side)
    local parts = {}
    for slot in ipairs(session.state.sides[side].team) do
        local marker = slot == session.state.sides[side].active and "*" or ""
        parts[#parts + 1] = marker .. duelistText(session, side, slot)
    end
    return table.concat(parts, "  ")
end

---@param event table
---@param session DuelSessionObject
---@return string|nil
local function eventText(session, event)
    local state = session.state
    if event.k == "move" then
        local entry = DuelMoves.MOVES[event.mv]
        return ("%s %s uses %s"):format(SIDE_NAMES[event.s], fighterName(Duel.Active(state, event.s).f), entry and entry.name or event.mv)
    elseif event.k == "hit" then
        return ("  -> %s -%d (%d left)%s"):format(SIDE_NAMES[event.t], event.d, event.hp, event.blocked and " blocked" or "")
    elseif event.k == "boost" then
        return ("  -> %s %s %+d (now %+d)"):format(SIDE_NAMES[event.t], event.stat, event.st, event.now)
    elseif event.k == "block" then
        return ("  -> %s blocks the next hit"):format(SIDE_NAMES[event.s])
    elseif event.k == "faint" then
        return ("  %s%d faints"):format(SIDE_NAMES[event.s], event.slot)
    elseif event.k == "switch" then
        return ("%s sends in %s"):format(SIDE_NAMES[event.s], duelistText(session, event.s, event.slot))
    elseif event.k == "heal" or event.k == "revive" then
        return ("  -> %s%d %s to %d"):format(SIDE_NAMES[event.s], event.slot, event.k, event.hp)
    elseif event.k == "item" then
        return ("%s uses item %s"):format(SIDE_NAMES[event.s], tostring(event.id))
    elseif event.k == "order" then
        return ("%s acts first (%s): speed A %d, B %d"):format(SIDE_NAMES[event.s], tostring(event.why), event.a or 0, event.b or 0)
    elseif event.k == "lost" then
        return ("%s loses %s (%s)"):format(SIDE_NAMES[event.s], tostring(event.mv or event.id or "its action"), tostring(event.why))
    end
    return nil
end

addon.Events.On("DUEL_ACTION", function(session, side, action, events)
    if session ~= Duels.session then return end
    if action.k == "team" then
        say(("%s sends a team of %d"):format(SIDE_NAMES[side], #action.f))
        if session.phase == "fighting" then
            say("fight starts, both sides choose")
            say(teamText(session, "a")); say(teamText(session, "b"))
        end
    elseif action.k == "accept" then
        say("B accepts")
    elseif action.k == "decline" then
        say("B declines: " .. tostring(action.why))
    elseif action.k == "chosen" then
        say(SIDE_NAMES[side] .. " has chosen")
    end
    for _, event in ipairs(events or {}) do
        local line = eventText(session, event)
        if line then say(line) end
    end
    if session.phase == "ended" then
        say(("over: %s (%s)%s"):format(session.winner and ("winner " .. (SIDE_NAMES[session.winner] or session.winner)) or "no winner",
            tostring(session.why), session.state and (", round " .. session.state.round) or ""))
    end
end)

-- The prompt of a side I play, in chat.
---@param session DuelSessionObject
---@param side "a"|"b"
---@param need string
local function prompt(session, side, need)
    if session ~= Duels.session or not Duels.mySides[side] then return end
    local who = SIDE_NAMES[side]
    if need == "accept" then
        local remote = addon.DuelRemote.RemoteSeat(session)
        say(("[%s] %s invites you to a duel: /ggd duel accept | decline (%ds)"):format(who,
            remote and addon.Utility.Escape(remote.opponent) or "?", DuelSession.TIMERS.accept))
    elseif need == "pick" then
        local names = {}
        for index, fighter in ipairs(Duels.MyFighters()) do names[#names + 1] = index .. " " .. fighterName(fighter) end
        say(("[%s] pick up to %d: /ggd duel pick 1 2 3 (none: the first six). Roster: %s"):format(who, Duel.TEAM_LIMIT,
            table.concat(names, ", ")))
    elseif need == "choose" then
        local duelist = Duel.Active(session.state, side)
        local usable = {}
        for _, id in ipairs(duelist.moves) do
            local refusal = Duel.Refusal(session.state, side, { k = "move", id = id })
            usable[#usable + 1] = refusal and (id .. " (" .. refusal .. ")") or id
        end
        say(("[%s] round %d, %s: %s | switch <slot> | forfeit (%ds)"):format(who, session.state.round,
            duelistText(session, side, session.state.sides[side].active), table.concat(usable, ", "),
            DuelSession.TIMERS.choose))
    elseif need == "replace" then
        say(("[%s] pick a replacement: /ggd duel replace <slot>. %s"):format(who, teamText(session, side)))
    end
end

-- every prompt of my seat also goes to chat (real invites from guild members too)
Duels.AddPromptHandler("*", prompt)

---@return DuelController
local function localSeat() return Duels.LocalSeat() end

---@return DuelController
local function botSeat()
    local roster = Duels.MyFighters()
    local random = Duel.Random(Duel.Seed(addon.Utility.Me()), addon.Utility.Now())
    for _, fighter in ipairs(roster) do
        fighter.nk = "Bot " .. fighterName(fighter)
        fighter.mv = addon.DuelAbilities.RandomLoadout(fighter.ty, random)
    end
    return DuelBot.Controller({ roster = roster })
end

-- The side my next answer is for: the one of mine that is asked something now.
---@return "a"|"b"|nil
local function askedSide()
    local session = Duels.session
    if not Duels.Busy() then return nil end
    local needs = session:Needs()
    for _, side in ipairs({ "a", "b" }) do if Duels.mySides[side] and needs[side] then return side end end
    return nil
end

DuelDev.BotSeat = botSeat   -- for the self tests

---@param mode string
local function start(mode)
    if #Duels.MyFighters() == 0 then say("no companion with a fighter: catch one first") return end
    local seats, mine
    if mode == "bot" then seats, mine = { a = localSeat(), b = botSeat() }, { a = true }
    elseif mode == "both" then seats, mine = { a = localSeat(), b = localSeat() }, { a = true, b = true }
    else seats, mine = { a = botSeat(), b = botSeat() }, {} end
    local id = addon.Utility.Me() .. "#" .. addon.Utility.Now()
    say(("%s starts (%s)"):format(mode, id))
    local session, reason = Duels.Start({ id = id, seats = seats, mySides = mine, phase = "picking" })
    if not session then say("not started: " .. tostring(reason)) end
end

-- The loop: my endpoint and a bot endpoint joined in memory, flushed every 0.2 s.
local loop
local function stopLoop()
    if loop and loop.ticker then loop.ticker:Cancel() end
    loop, DuelDev.loop = nil, nil
    addon.Duels.chatPick = nil
end

---@param incoming boolean the bot invites me
local function startLoop(incoming)
    if Duels.Busy() then say("a duel runs: /ggd duel stop first") return end
    if #Duels.MyFighters() == 0 then say("no companion with a fighter: catch one first") return end
    stopLoop()
    local channel, botHolder = addon.DuelRemote.Loopback(), {}
    local now, version = addon.Utility.Now, addon.VERSION
    local mine = addon.DuelRemote.Endpoint({ me = addon.Utility.Me, now = now, version = version, send = function() end,
        busy = Duels.Occupied, current = function() return Duels.session end,
        start = function(options) return Duels.Start(options) end,
        localSeat = function() return localSeat() end, pauseOnCombat = Duels.PauseOnCombat, log = addon.Log })
    local bot = addon.DuelRemote.Endpoint({ me = function() return LOOP_NAME end, now = now, version = version, send = function() end,
        busy = function() return botHolder.session ~= nil and botHolder.session.phase ~= "ended" end,
        current = function() return botHolder.session end,
        start = function(options)
            local environment = Duels.Environment()
            environment.onAction, environment.onChange = nil, nil   -- only my own session talks to the UI
            botHolder.session = DuelSession.New({ id = options.id, seats = options.seats, phase = options.phase, environment = environment,
                pause = options.pause })
            botHolder.session:Refresh()
            return botHolder.session
        end,
        localSeat = function() return botSeat() end, pauseOnCombat = Duels.PauseOnCombat, log = addon.Log })
    mine.environment.send = channel.Join(addon.Utility.Me(), mine)
    bot.environment.send = channel.Join(LOOP_NAME, bot)
    loop = { channel = channel, bot = bot, holder = botHolder }
    DuelDev.loop = loop   -- read by the load test
    addon.Duels.chatPick = true   -- my side picks with the chat command, as in a real duel before the party picked itself
    loop.ticker = C_Timer.NewTicker(0.2, function()
        addon.Log.Protected("duelDev.loop", "the duel loop failed", function()
            channel.Flush()
            if botHolder.session then botHolder.session:Tick(now()) end
            local myDone = not Duels.Busy()
            local botDone = not botHolder.session or botHolder.session.phase == "ended"
            if myDone and botDone and #channel.queue == 0 then stopLoop() end
        end)
    end)
    say(incoming and "loop in starts: the bot invites you" or "loop starts: you invite the bot")
    local session, reason
    if incoming then
        session, reason = bot:Invite(addon.Utility.Me(), botSeat())
    else
        session, reason = mine:Invite(LOOP_NAME, localSeat())
    end
    if not session then stopLoop() say("not started: " .. tostring(reason)) end
end

---@param side "a"|"b"
---@param action table
local function submit(side, action)
    local seat = Duels.session.seats[side]
    local ok, reason = Duels.session:Submit(side, action, seat)
    if not ok then say(("%s refused: %s"):format(SIDE_NAMES[side], tostring(reason))) end
end

local commands = {}
function commands.bot() start("bot") end
function commands.both() start("both") end
function commands.watch() start("watch") end
function commands.loop(rest) startLoop(tostring(rest or ""):match("^%s*in") ~= nil) end
function commands.accept()
    local side = askedSide()
    if not side or Duels.session.phase ~= "invite" then say("no invite waits") return end
    submit(side, { k = "accept" })
end
function commands.decline()
    local side = askedSide()
    if not side or Duels.session.phase ~= "invite" then say("no invite waits") return end
    submit(side, { k = "decline", why = "declined" })
end
function commands.stop()
    if not Duels.Busy() then say("no duel runs") return end
    Duels.End("abort")
end
function commands.status()
    local session = Duels.session
    if not session then say("no duel yet") return end
    local needs = session:Needs()
    say(("%s phase %s, asked: a=%s b=%s, winner %s (%s)"):format(session.id, session.phase, tostring(needs.a), tostring(needs.b),
        tostring(session.winner), tostring(session.why)))
    if session.state then say(teamText(session, "a")); say(teamText(session, "b")) end
end
function commands.pick(rest)
    local side = askedSide()
    if not side or Duels.session.phase ~= "picking" then say("no pick is asked") return end
    local roster, team = Duels.MyFighters(), {}
    for word in tostring(rest or ""):gmatch("%d+") do
        local fighter = roster[tonumber(word)]
        if fighter and #team < Duel.TEAM_LIMIT then team[#team + 1] = fighter end
    end
    if #team == 0 then for index = 1, math.min(Duel.TEAM_LIMIT, #roster) do team[index] = roster[index] end end
    submit(side, { k = "count", c = #team })
    submit(side, { k = "team", f = team })
end
local function slotCommand(kind)
    return function(rest)
        local side = askedSide()
        if not side then say("nothing is asked of my side") return end
        submit(side, { k = kind, slot = tonumber(tostring(rest or ""):match("%d+")) })
    end
end
commands.switch, commands.replace = slotCommand("switch"), slotCommand("replace")
-- my roster companions in roster order (the numbers of pick, moves and learn)
local function myCompanions()
    local result = {}
    for _, companion in ipairs(addon.AzeCaught.Roster()) do
        if addon.Arena.Fighter(companion) then result[#result + 1] = companion end
    end
    return result
end

function commands.moves()
    for index, companion in ipairs(myCompanions()) do
        local fighter = addon.Arena.Fighter(companion)
        local names = {}
        for slot, id in ipairs(addon.DuelAbilities.MovesOf(companion)) do
            local entry = DuelMoves.MOVES[id]
            names[slot] = ("%s [%s]"):format(entry and entry.name or id, id)
        end
        say(("%d %s (type %s): %s"):format(index, fighterName(fighter), tostring(addon.DuelAbilities.TypeName(fighter.ty) or fighter.ty),
            table.concat(names, ", ")))
    end
end

function commands.learn(rest)
    if Duels.Busy() then say("not during a duel") return end
    local number, slot, id = tostring(rest or ""):match("^(%d+)%s+(%S+)%s*(%S*)")
    local companion = myCompanions()[tonumber(number or "")]
    if not companion then say("learn <n> <slot> <ability id> | learn <n> random (n from: duel moves)") return end
    local typeID = addon.Arena.Fighter(companion).ty
    if slot == "random" then
        companion.mv = addon.DuelAbilities.RandomLoadout(typeID, Duel.Random(Duel.Seed(companion.uid), addon.Utility.Now()))
    else
        slot = tonumber(slot)
        if not (slot and slot >= 1 and slot <= DuelMoves.SLOTS) then say("slot 1-4") return end
        if not addon.DuelAbilities.CanLearn(id, typeID) then say(id .. ": unknown, or this type can't learn it") return end
        local moves = addon.DuelAbilities.MovesOf(companion)
        for index, known in ipairs(moves) do if known == id and index ~= slot then say("it knows " .. id .. " already") return end end
        moves[slot] = id
        companion.mv = addon.DuelAbilities.CleanMoves(moves, typeID)
    end
    commands.moves()
end

function commands.book(rest)
    local word = tostring(rest or ""):match("^(%S+)")
    local ids = {}
    if word == "all" then
        for _, entry in ipairs(addon.DuelAbilities.LIST) do ids[#ids + 1] = entry.id end
    elseif word == "random" then
        local random = Duel.Random(Duel.Seed("books"), addon.Utility.Now())
        for _ = 1, 5 do
            local list = addon.DuelAbilities.LIST
            ids[#ids + 1] = list[math.min(#list, 1 + math.floor(random() * #list))].id
        end
    elseif addon.DuelAbilities.Get(word) then
        ids[1] = word
    else
        say("book <ability id> | book random | book all") return
    end
    local given = 0
    for _, id in ipairs(ids) do
        if addon.Items.Give(addon.Items.BookID(id), "dev") then given = given + 1 end
    end
    addon.Events.Fire("ITEMS_CHANGED")
    say(("%d spellbooks given (%s)"):format(given, #ids <= 5 and table.concat(ids, ", ") or "every ability"))
end

function commands.icons()
    if type(GetFileIDFromPath) ~= "function" then say("this client has no GetFileIDFromPath: check the icons by eye") return end
    local missing, checked = {}, 0
    local function check(name, path)
        checked = checked + 1
        if not GetFileIDFromPath(path) then missing[#missing + 1] = name end
    end
    for _, entry in ipairs(addon.DuelAbilities.LIST) do check(entry.id, entry.icon) end
    for element, info in pairs(addon.DuelAbilities.ELEMENT_INFO) do check("element " .. element, info.icon) end
    for kind, path in pairs(addon.DuelView.STATUS_ICONS) do check("status " .. kind, path) end
    for kind, path in pairs(addon.AbilitiesView.ICONS) do check("abilities " .. kind, path) end
    for _, key in ipairs({ "STAR_ICON", "CLOCK_ICON", "SOLD_ICON", "FIT_ICON" }) do check("book shop " .. key, addon.BookShopView[key]) end
    check("npc duel icon", addon.DuelInvite.ICON)
    say(("%d icons checked, %d missing%s"):format(checked, #missing, #missing > 0 and (": " .. table.concat(missing, ", ")) or ""))
end

function commands.forfeit()
    local side = askedSide() or (Duels.mySides.a and "a") or (Duels.mySides.b and "b")
    if not side or not Duels.Busy() then say("no duel of mine runs") return end
    submit(side, { k = "forfeit" })
end

function commands.win()
    local session = Duels.session
    local mine = (Duels.mySides.a and "a") or (Duels.mySides.b and "b")
    if not mine or not Duels.Busy() then say("no duel of mine runs") return end
    if session.phase ~= "fighting" then say("the fight has not started yet: pick the teams first") return end
    local other = mine == "a" and "b" or "a"
    if Duels.mySides[other] then say("both sides are mine: forfeit the side that should lose") return end
    submit(other, { k = "forfeit" })
end

------------------------------------------------------------------ combat send probe

local PROBE_PREFIX = "GGamesProbe"
local combatProbe = { on = false }

-- One guild addon message on the probe prefix; prints and journals the client's answer.
---@param moment string
local function probeSend(moment)
    local Channel = LibStub("LibGuildSync-1.0").Channel
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PROBE_PREFIX, "probe " .. moment, "GUILD")
    local delivered, reason = Channel.InterpretResult(ok, result)
    local instance = addon.Api.InInstance() and "instance" or "open world"
    local line = ("send probe %s (%s, combat %s): %s"):format(moment, instance, tostring(addon.Api.InCombat()),
        delivered and "sent" or tostring(reason))
    say(line)
    addon.Log.Information("duelDev.probe", line, { delivered = delivered and 1 or 0, reason = reason, instance = instance })
end

local probeFrame = CreateFrame("Frame")
probeFrame:SetScript("OnEvent", function()
    if not combatProbe.on then return end
    addon.Log.Protected("duelDev.probe", "the send probe failed", probeSend, "at combat start")
    C_Timer.After(3, function()
        if combatProbe.on then addon.Log.Protected("duelDev.probe", "the send probe failed", probeSend, "3 s into combat") end
    end)
end)

function commands.probe(rest)
    local word = tostring(rest or ""):match("^(%a+)")
    if word ~= "on" and word ~= "off" then say("probe " .. (combatProbe.on and "on" or "off") .. ": /ggd duel probe on|off") return end
    combatProbe.on = word == "on"
    if combatProbe.on then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, PROBE_PREFIX)
        pcall(probeFrame.RegisterEvent, probeFrame, "PLAYER_REGEN_DISABLED")
        probeSend("out of combat")
    else
        pcall(probeFrame.UnregisterEvent, probeFrame, "PLAYER_REGEN_DISABLED")
    end
    say("probe " .. word)
end

------------------------------------------------------------------ duels with other guilds: what this client can do

-- Text of any client value; a secret one is only named.
---@param value any
---@return string
local function rawText(value)
    if value ~= nil and addon.Api.NotSecret(value) == nil then return "<secret>" end
    return type(value) == "string" and ('"' .. addon.Utility.Escape(value) .. '"') or tostring(value)
end

---@param reader function|nil
---@param ... any
---@return string
local function rawRead(reader, ...)
    if not reader then return "<no such function>" end
    local results = { pcall(reader, ...) }
    if not results[1] then return "<error>" end
    return rawText(results[2]) .. ", " .. rawText(results[3])
end

local outsideListener
local function listenOutside()
    if outsideListener then return end
    addon.Api.RegisterAddonPrefix(PROBE_PREFIX)
    outsideListener = CreateFrame("Frame")
    pcall(outsideListener.RegisterEvent, outsideListener, "CHAT_MSG_ADDON")
    outsideListener:SetScript("OnEvent", function(_, _, prefix, text, chatType, sender)
        if addon.Api.NotSecret(prefix) ~= PROBE_PREFIX then return end
        say(("arrived by %s from %s: %s"):format(rawText(chatType), rawText(sender), rawText(text)))
    end)
end
listenOutside()

---@param chatType string
---@param target string|number|nil
local function sendOutsideProbe(chatType, target)
    say(("send %s: %s"):format(chatType, rawRead(C_ChatInfo.SendAddonMessage, PROBE_PREFIX, "outside " .. chatType, chatType, target)))
end

function commands.outside(rest)
    local OutsideChannel, OutsideDuels, Api = addon.OutsideChannel, addon.OutsideDuels, addon.Api
    local now = addon.Utility.Now()
    local number = Api.ChannelNumber(OutsideChannel.CHAT_CHANNEL)
    local facts = Api.PlayerFacts("target", Api.InCombat())
    say(("other guilds: %s%s, hidden channel %s, own message came back: %s, deaf: %s"):format(OutsideDuels.IsOn() and "on" or "off",
        OutsideDuels.IsUnasked() and " (not asked yet)" or "", number and ("no. " .. number) or "not joined",
        tostring(OutsideChannel.hasEcho), tostring(OutsideChannel.isDeaf)))
    if facts.isPlayer then
        say(("target: UnitName %s | GetGuildInfo %s | read as %s"):format(rawRead(UnitName, "target"), rawRead(GetGuildInfo, "target"),
            tostring(facts.exactName)))
        local seen = facts.exactName and OutsideDuels.Seen(facts.exactName, now)
        say(("target takes duels: %s, blocked: %s"):format(seen and "yes" or "not known",
            tostring(facts.exactName ~= nil and OutsideDuels.IsBlocked(facts.exactName))))
    end
    if tostring(rest or ""):match("^send") then
        if number then sendOutsideProbe("CHANNEL", number) else say("send CHANNEL: not joined") end
        if facts.exactName then
            sendOutsideProbe("WHISPER", addon.Utility.WhisperTarget(facts.exactName) or facts.exactName)
        else say("send WHISPER: target a player first") end
        sendOutsideProbe("SAY")
        sendOutsideProbe("YELL")
    end
end

addon.SlashCommands.duel = function(arguments)
    local word, rest = tostring(arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local command = commands[word]
    if not command and DuelMoves.MOVES[word] then
        local side = askedSide()
        if not side then say("nothing is asked of my side") return end
        command = function() submit(side, { k = "move", id = word }) end
    end
    if not command then say(USAGE) return end
    addon.Log.Protected("duelDev." .. word, "a duel dev command failed", command, rest)
end

addon.SlashCommands.books = function(arguments)
    addon.Log.Protected("duelDev.books", "a book shop dev command failed", function()
        local BookShop = addon.BookShop
        local word = tostring(arguments or ""):match("^%s*(%S*)")
        local today = math.floor(addon.Utility.Now() / 86400)
        if word == "legendary" then
            for day = today + BookShop.devOffset + 1, today + 400 do
                if BookShop.IsLegendaryDay(day) then BookShop.devOffset = day - today break end
            end
        elseif tonumber(word) then
            BookShop.devOffset = math.floor(tonumber(word) or 0)
        end
        local day = BookShop.Today(addon.Utility.Now())
        local names = {}
        for _, offer in ipairs(BookShop.Offers(day)) do
            names[#names + 1] = ("%d %s [%s, %s]%s"):format(offer.slot, offer.ability.name, offer.ability.id, offer.ability.rarity,
                BookShop.Sold(day, offer.slot) and " sold" or "")
        end
        addon.Print(("books: day %d (today %+d)%s: %s"):format(day, BookShop.devOffset, BookShop.IsLegendaryDay(day) and " legendary" or "",
            table.concat(names, "; ")))
        addon.Print("books: usage /ggd books [+n | -n | 0 | legendary]")
        addon.ShopView.Refresh("shop")
        addon.InnkeeperTab.UpdateStar()
    end)
end

addon.SlashCommands.shop = function(arguments)
    addon.Log.Protected("duelDev.shop", "the shop dev command failed", function()
        if tostring(arguments or ""):lower():match("^%s*books") then addon.ShopView.SelectSection("books") end
        addon.ShopWindow.Open()
    end)
end

-- /ggd creatures probe  checks which client calls can list or describe creatures (pet journal, encounter journal,
--   mount journal, creature info, creature hyperlinks) and how much each returns
local function probeCreatureCalls()
    local function say(text)
        addon.Print("creatures: " .. text)
        addon.AzeCaught.Journal("INFORMATION", "creatures.probe", text, {})
    end
    local function try(label, call, ...)
        if type(call) ~= "function" then say(label .. ": absent") return nil end
        local results = { pcall(call, ...) }
        if not results[1] then say(label .. ": error " .. tostring(results[2])) return nil end
        local shown = {}
        for index = 2, math.min(#results, 13) do shown[#shown + 1] = tostring(results[index]) end
        say(label .. ": " .. table.concat(shown, ", "))
        return unpack(results, 2)
    end
    local pets = rawget(_G, "C_PetJournal")
    if type(pets) == "table" then
        try("pet journal count", pets.GetNumPets)
        local found, displays = 0, 0
        for species = 1, 4000 do
            local ok, name, _, _, companion, _, _, _, _, _, _, _, display = pcall(pets.GetPetInfoBySpeciesID, species)
            if ok and name then
                found = found + 1
                if (tonumber(display) or 0) > 0 then displays = displays + 1 end
                if found <= 2 then say(("pet species %d: %s npc %s display %s"):format(species, tostring(name), tostring(companion), tostring(display))) end
            end
        end
        say(("pet species 1-4000: %d with a name, %d with a display"):format(found, displays))
    else
        say("C_PetJournal: absent")
    end
    local tiers = try("encounter journal tiers", rawget(_G, "EJ_GetNumTiers"))
    if tiers and tiers > 0 then
        pcall(EJ_SelectTier, 1)
        local instance = try("first instance", rawget(_G, "EJ_GetInstanceByIndex"), 1, false)
        if instance then
            pcall(EJ_SelectInstance, instance)
            local ok, _, _, encounterID = pcall(EJ_GetEncounterInfoByIndex, 1, instance)
            if ok and encounterID then try("first boss creature", rawget(_G, "EJ_GetCreatureInfo"), 1, encounterID) end
        end
    end
    local mounts = rawget(_G, "C_MountJournal")
    if type(mounts) == "table" then
        local ok, ids = pcall(mounts.GetMountIDs)
        say("mount journal ids: " .. (ok and type(ids) == "table" and #ids or "error"))
        if ok and type(ids) == "table" and ids[1] then try("first mount display", mounts.GetMountInfoExtraByID, ids[1]) end
    else
        say("C_MountJournal: absent")
    end
    local info = rawget(_G, "C_CreatureInfo")
    if type(info) == "table" then
        local names = {}
        for key, value in pairs(info) do if type(value) == "function" then names[#names + 1] = key end end
        table.sort(names)
        say("C_CreatureInfo: " .. table.concat(names, ", "))
    else
        say("C_CreatureInfo: absent")
    end
    local tooltipInfo = rawget(_G, "C_TooltipInfo")
    for _, npc in ipairs({ 5300, 1907, 299, 123456 }) do
        local link = ("unit:Creature-0-0-0-0-%d-0000000000"):format(npc)
        if type(tooltipInfo) == "table" and tooltipInfo.GetHyperlink then
            local ok, data = pcall(tooltipInfo.GetHyperlink, link)
            local line = ok and type(data) == "table" and data.lines and data.lines[1] and data.lines[1].leftText
            say(("hyperlink npc %d: %s"):format(npc, ok and tostring(line) or "error"))
        else
            local tip = rawget(_G, "GameTooltip")
            local ok = tip and pcall(function() tip:SetOwner(UIParent, "ANCHOR_NONE"); tip:SetHyperlink(link) end)
            local left = rawget(_G, "GameTooltipTextLeft1")
            say(("tooltip npc %d: %s"):format(npc, ok and left and tostring(left:GetText()) or "error"))
            if tip then tip:Hide() end
        end
    end
    -- a model by npc id alone: unseen ids too? and how fast over a range (the scan's candidate)
    for _, npc in ipairs({ 5300, 3, 6, 69, 299, 1000, 2000, 15000, 999999 }) do
        local display, _, tries = addon.Catcher.CreatureDisplay(npc)
        say(("model by npc %d: display %s (%d loads)"):format(npc, tostring(display), tries))
    end
    local clock = rawget(_G, "debugprofilestop")
    local started, withDisplay = clock and clock() or 0, 0
    for npc = 1, 500 do
        local model = addon.Catcher.CreatureDisplay
        local display = model(npc)
        if display then withDisplay = withDisplay + 1 end
    end
    say(("model by npc 1-500: %d with a display, %.0f ms"):format(withDisplay, clock and (clock() - started) or -1))
    say("client " .. tostring(select(1, GetBuildInfo())) .. " build " .. tostring(select(2, GetBuildInfo())))
end

-- /ggd creatures live  what the client tells about the creatures around me now: target, mouseover, focus, the NPC of
--   an open dialog window, every nameplate (one line each; the full dump of the target goes to the journal)
local function liveCreatures()
    local function say(text)
        addon.Print("creatures: " .. text)
        addon.AzeCaught.Journal("INFORMATION", "creatures.live", text, {})
    end
    local Api = addon.Api
    local units = { "target", "mouseover", "focus", "npc" }
    for index = 1, 40 do units[#units + 1] = "nameplate" .. index end
    local seen, shown, plates = {}, 0, 0
    for _, unit in ipairs(units) do
        local guid = Api.UnitGuid(unit)
        if guid then
            if unit:match("^nameplate") then plates = plates + 1 end
            if not seen[guid] then
                seen[guid] = true
                local dump = Api.UnitDump(unit)
                local look = Api.GenderProbe(unit)
                shown = shown + 1
                if shown <= 12 then
                    say(("%s npc %s %s L%s/%s %s %s/%s sex %s hp %s react %s attack %s display %s/%s map %s"):format(unit, dump.npc,
                        tostring(dump.name), tostring(dump.level), tostring(dump.effectiveLevel), tostring(dump.classification),
                        tostring(dump.creatureType), tostring(dump.family), tostring(dump.sex), tostring(dump.healthMax),
                        tostring(dump.reaction), tostring(dump.canAttack), tostring(look["unit.display"]), tostring(look["npc.display"]),
                        tostring(dump.mapID)))
                end
                if unit == "target" then
                    addon.AzeCaught.Journal("INFORMATION", "creatures.live", "everything read about the target", dump)
                    local identity = Api.IdentityProbe(unit)
                    local hidden = {}
                    for key, value in pairs(identity) do if tostring(value):find("true") then hidden[#hidden + 1] = key .. "=" .. tostring(value) end end
                    table.sort(hidden)
                    say("target secret checks: " .. (#hidden > 0 and table.concat(hidden, ", ") or "none hidden"))
                end
            end
        end
    end
    say(("%d different units, %d nameplates (target, mouseover, focus, dialog npc, nameplates)"):format(shown, plates))
end

-- /ggd creatures stats  the creature library: shipped count, fieldable per creature type and level band, learned count
-- /ggd creatures <npc id>  one creature: shipped and learned entry, and a fighter of it at its highest level
local function libraryStats()
    local Library = addon.CreatureLibrary
    local function say(text) addon.Print("creatures: " .. text) end
    local all, pool = Library.All(), Library.Pool()
    say(("shipped data version %d: %d creatures (%d dropped as broken), %d can be fielded; learned on this account: %d")
        :format(Library.Version(), #all, Library.Dropped(), #pool, addon.Utility.Count(Library.Learned())))
    local byType, byBand = {}, {}
    for _, entry in ipairs(pool) do
        byType[entry.ty] = (byType[entry.ty] or 0) + 1
        local band = math.floor((entry.hi - 1) / 10) * 10 + 1
        byBand[band] = (byBand[band] or 0) + 1
    end
    local typeNames = {}
    for key, typeID in pairs(addon.DuelAbilities.CREATURE_TYPES) do typeNames[typeID] = addon.DuelAbilities.TYPE_TEXTS[key] end
    local parts = {}
    for _, typeID in ipairs(addon.Utility.SortedKeys(byType)) do
        parts[#parts + 1] = ("%s %d"):format(typeNames[typeID] or ("type " .. typeID), byType[typeID])
    end
    say("by type: " .. table.concat(parts, ", "))
    parts = {}
    for _, band in ipairs(addon.Utility.SortedKeys(byBand)) do parts[#parts + 1] = ("%d-%d: %d"):format(band, band + 9, byBand[band]) end
    say("by level: " .. table.concat(parts, ", "))
end

local function libraryEntry(npc)
    local Library = addon.CreatureLibrary
    local function say(text) addon.Print("creatures: " .. text) end
    local function describe(label, entry)
        if not entry then say(label .. ": none") return end
        local names = {}
        for locale, name in pairs(entry.n or {}) do names[#names + 1] = locale .. "=" .. name end
        table.sort(names)
        say(("%s: L%d-%d %s display %s type %s sex %s power %s class %s names %s"):format(label, entry.lo, entry.hi, entry.cls,
            tostring(entry.disp), tostring(entry.ty), tostring(entry.sex), tostring(entry.pw), tostring(entry.cb), table.concat(names, " ")))
    end
    local shippedEntry = Library.Get(npc)
    describe("shipped " .. npc, shippedEntry)
    describe("learned " .. npc, Library.Learned()[npc])
    local fighter = shippedEntry and Library.Fighter(shippedEntry, shippedEntry.hi, addon.Duel.Random(npc, 1),
        { locale = Library.clientLocale })
    if fighter then
        say(("fighter at L%d DLvl%d: %s atk %d def %d spd %d vit %d moves %s"):format(fighter.tl, addon.Arena.DuelLevel(fighter), fighter.n, fighter.atk, fighter.def,
            fighter.spd, fighter.vit, table.concat(fighter.mv, ", ")))
    end
end

addon.SlashCommands.creatures = function(arguments)
    local word = tostring(arguments or ""):match("^%s*(%S*)")
    if word == "stats" or word == "" then
        addon.Log.Protected("duelDev.creatures", "the creature stats failed", libraryStats)
    elseif tonumber(word) then
        addon.Log.Protected("duelDev.creatures", "the creature entry failed", libraryEntry, math.floor(tonumber(word)))
    elseif word == "probe" then
        addon.Log.Protected("duelDev.creatures", "the creature probe failed", probeCreatureCalls)
    elseif word == "live" then
        addon.Log.Protected("duelDev.creatures", "the live creature read failed", liveCreatures)
    else
        addon.Print("creatures: usage /ggd creatures [stats] | <npc id> | probe | live")
    end
end

-- /ggd npcdialog [<npc id>]  opens the NPC duel dialogue of an NPC from Core/Data/NpcDialogueData.lua (or any npc id:
--   its generic dialogue) without the NPC nearby; no id: my target's, else the list of ids with own lines
addon.SlashCommands.npcdialog = function(arguments)
    addon.Log.Protected("duelDev.npcdialog", "the NPC dialogue dev command failed", function()
        local NpcDialogue = addon.NpcDialogue
        local npcID = tonumber(tostring(arguments or ""):match("^%s*(%d+)"))
        local npc
        if npcID then
            local entry = NpcDialogue.Entry(npcID)
            npc = addon.NpcDuels.Clean({ npc = npcID, level = 60, map = 0, name = entry and entry.name or ("NPC " .. npcID),
                classification = entry and entry.class or nil })
        else
            npc = addon.Api.NpcInfo("target")
        end
        if not npc then
            local listed = {}
            for _, id in ipairs(NpcDialogue.SpecialIds()) do listed[#listed + 1] = ("%d %s"):format(id, tostring(NpcDialogue.Entry(id).name or "?")) end
            addon.Print("npcdialog: target an NPC or /ggd npcdialog <npc id>; own lines: " .. table.concat(listed, ", "))
            return
        end
        addon.NpcDialogueView.Open(npc)
    end)
end

-- /ggd npcduel [<npc id> <level> [map] [classification]]  shows the tier, fight level, boss slot and team of the dialog NPC,
--   the target or the given NPC and starts a duel against it (the target works without a dialog window: for testing far
--   from vendors; a classification such as worldboss tries the tiers)
addon.SlashCommands.npcduel = function(arguments)
    addon.Log.Protected("duelDev.npcduel", "the NPC duel dev command failed", function()
        local npcID, level, map, class = tostring(arguments or ""):match("^%s*(%d+)%s+(%d+)%s*(%d*)%s*(%a*)")
        local npc
        if npcID then
            npc = addon.NpcDuels.Clean({ npc = tonumber(npcID), level = tonumber(level), map = tonumber(map) or 0, name = "NPC " .. npcID,
                classification = class ~= "" and class or nil })
        else
            npc = addon.Api.NpcInfo("npc") or addon.Api.NpcInfo("target")
        end
        if not npc then addon.Print("npcduel: open an NPC dialog, target an NPC, or /ggd npcduel <npc id> <level> [map]") return end
        local names = {}
        local team = addon.NpcDuels.Team(npc, addon.CreatureLibrary.clientLocale)
        for _, fighter in ipairs(team) do
            names[#names + 1] = ("%s L%d AL%d DLvl%d %s [%s]"):format(fighter.n, fighter.tl, fighter.al, addon.Arena.DuelLevel(fighter),
                fighter.cls, table.concat(fighter.mv, ","))
        end
        local lead = team[#team] and team[#team].npc == npc.npc
        addon.Print(("npcduel: %s (%s) tier %s, fight level %d%s, boss fights %s, class %s, reward %d"):format(tostring(npc.name),
            addon.NpcDuels.SeedText(npc), addon.NpcDuels.Tier(npc), addon.NpcDuels.FightLevel(npc), npc.hidden and " (??)" or "",
            lead and "last" or "no", tostring(npc.stats and npc.stats.classBase), addon.NpcDuels.RewardCoins(npc) / 10000))
        addon.Print("npcduel: team: " .. table.concat(names, "; "))
        local session, reason = addon.Duels.StartNpc(npc)
        if not session then addon.Print("npcduel: not started: " .. tostring(reason)) end
    end)
end

-- /ggd innprobe [label]  what this client tells an addon about an NPC dialog, to find out whether an innkeeper (the
--   hearthstone NPC) can be recognised: the dialog options with every field, the old option list, the NPC's tooltip
--   lines, resting and the home inn, and how the dialog frame is built. With a dialog open it reads at once; else it
--   waits for the next dialog (or a vendor window that opens without one). Each line goes to chat and to the journal
--   ("innprobe"), which /reload writes to the saved variables. The label (inn, fm, vendor, inn2) marks the NPC.
local innProbeFrame, innProbeLabel

local function probeValue(value, depth)
    if type(value) ~= "table" then return tostring(value) end
    if (depth or 0) >= 2 then return "{...}" end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, key in ipairs(keys) do
        local inner = value[key]
        if type(inner) == "table" and inner.GetObjectType then inner = "<" .. tostring(inner:GetObjectType()) .. ">" end
        parts[#parts + 1] = tostring(key) .. "=" .. (type(inner) == "string" and inner or probeValue(inner, (depth or 0) + 1))
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function runInnProbe(trigger)
    local label = innProbeLabel or "npc"
    local function say(text)
        addon.Print("innprobe " .. label .. ": " .. text)
        addon.AzeCaught.Journal("INFORMATION", "innprobe", label .. ": " .. text, {})
    end
    local gossip, tooltips = rawget(_G, "C_GossipInfo"), rawget(_G, "C_TooltipInfo")
    say(("trigger %s; C_GossipInfo %s, GetGossipOptions %s, C_TooltipInfo %s, GetBindLocation %s, IsResting %s"):format(trigger,
        tostring(gossip ~= nil), tostring(rawget(_G, "GetGossipOptions") ~= nil), tostring(tooltips ~= nil),
        tostring(rawget(_G, "GetBindLocation") ~= nil), tostring(rawget(_G, "IsResting") ~= nil)))
    local guid = rawget(_G, "UnitGUID") and UnitGUID("npc")
    say(("npc id %s, guid %s, name %s"):format(tostring(addon.Api.NpcID("npc")), tostring(guid),
        tostring(rawget(_G, "UnitName") and UnitName("npc"))))
    if gossip and gossip.GetOptions then
        local ok, options = pcall(gossip.GetOptions)
        if not ok then say("GetOptions error " .. tostring(options))
        else
            say("options: " .. tostring(type(options) == "table" and #options or options))
            for index, option in ipairs(type(options) == "table" and options or {}) do say(("option %d: %s"):format(index, probeValue(option))) end
        end
        for _, name in ipairs({ "GetNumOptions", "GetText", "GetNumAvailableQuests", "GetNumActiveQuests" }) do
            if gossip[name] then local okCall, result = pcall(gossip[name]) say(name .. ": " .. (okCall and probeValue(result) or "error")) end
        end
    end
    local legacy = rawget(_G, "GetGossipOptions")
    if legacy then say("GetGossipOptions: " .. probeValue({ pcall(legacy) })) end
    if tooltips and tooltips.GetUnit then
        local ok, data = pcall(tooltips.GetUnit, "npc")
        local lines = {}
        for index, line in ipairs(ok and type(data) == "table" and data.lines or {}) do lines[#lines + 1] = index .. " " .. tostring(line.leftText) end
        say("tooltip: " .. (ok and table.concat(lines, " | ") or "error"))
    end
    say(("resting %s, home %s"):format(tostring(rawget(_G, "IsResting") and IsResting()), tostring(rawget(_G, "GetBindLocation") and GetBindLocation())))
    local frame = rawget(_G, "GossipFrame")
    if frame then
        local children = {}
        for key, child in pairs(frame) do
            if type(child) == "table" and child.GetObjectType then children[#children + 1] = tostring(key) .. ":" .. child:GetObjectType() end
        end
        table.sort(children)
        say(("GossipFrame shown %s, %dx%d; children %s"):format(tostring(frame:IsShown()), frame:GetWidth(), frame:GetHeight(), table.concat(children, ", ")))
        local panel = frame.GreetingPanel
        if panel then
            local parts = {}
            for key, child in pairs(panel) do
                if type(child) == "table" and child.GetObjectType then parts[#parts + 1] = tostring(key) .. ":" .. child:GetObjectType() end
            end
            table.sort(parts)
            say("GreetingPanel children " .. table.concat(parts, ", "))
        end
    else
        say("GossipFrame: absent")
    end
    innProbeLabel = nil
end

addon.SlashCommands.innprobe = function(arguments)
    addon.Log.Protected("duelDev.innprobe", "the innkeeper probe failed", function()
        local label = tostring(arguments or ""):match("^%s*(%S+)")
        innProbeLabel = label or "npc"
        local frame = rawget(_G, "GossipFrame")
        if frame and frame:IsShown() then runInnProbe("open dialog") return end
        if not innProbeFrame then
            innProbeFrame = CreateFrame("Frame")
            innProbeFrame:SetScript("OnEvent", function(_, event)
                if not innProbeLabel then return end
                addon.Log.Protected("duelDev.innprobe", "the innkeeper probe failed", runInnProbe, event)
            end)
            innProbeFrame:RegisterEvent("GOSSIP_SHOW")
            innProbeFrame:RegisterEvent("MERCHANT_SHOW")
        end
        addon.Print(("innprobe %s: talk to the NPC; the probe runs when its window opens"):format(innProbeLabel))
    end)
end

-- /ggd wounds [set <n> <pct> | random | heal]: lists the roster's health; sets companion n (roster order) to pct,
-- gives everyone a random share (one fainted), or heals everyone, to try every view without fighting.
---@param arguments string|nil
---@return string[] lines
function addon.DevWounds(arguments)
    local Wounds, AzeCaught = addon.Wounds, addon.AzeCaught
    local words = {}
    for word in tostring(arguments or ""):gmatch("%S+") do words[#words + 1] = word:lower() end
    local roster = AzeCaught.Roster()
    local lines = {}
    if words[1] == "set" then
        local index, pct = tonumber(words[2]), tonumber(words[3])
        local companion = index and roster[index]
        if not (companion and pct and pct >= 0 and pct <= 100) then return { "usage: /ggd wounds set <n> <0-100>" } end
        Wounds.Set(companion, pct)
    elseif words[1] == "random" then
        for index, companion in ipairs(roster) do Wounds.Set(companion, index == #roster and 0 or math.random(5, 95)) end
    elseif words[1] == "heal" then
        Wounds.HealAll(roster)
    elseif words[1] then
        return { "usage: /ggd wounds [set <n> <pct> | random | heal]" }
    end
    for index, companion in ipairs(roster) do
        lines[#lines + 1] = ("%d. %s: %s"):format(index, AzeCaught.ShownName(companion), addon.Model.HealthView(companion).line)
    end
    if #lines == 0 then lines[1] = "no companions" end
    if words[1] then addon.Events.Fire("CAUGHT_CHANGED") end
    return lines
end

addon.SlashCommands.wounds = function(arguments)
    addon.Log.Protected("duelDev.wounds", "the wounds command failed", function()
        for _, line in ipairs(addon.DevWounds(arguments)) do addon.Print("wounds: " .. line) end
    end)
end

-- /ggd innheal [wound]: the innkeeper's conversation without an innkeeper (the target's, else a stand-in one);
-- "wound" first gives every companion a random wound (one fainted), so healing and the parade can be tried.
addon.SlashCommands.innheal = function(arguments)
    addon.Log.Protected("duelDev.innheal", "the innkeeper dev command failed", function()
        if tostring(arguments or ""):lower():match("^%s*wound") then addon.DevWounds("random") end
        local npc = addon.Api.NpcInfo("target") or { npc = 6741, name = "Innkeeper" }
        addon.InnkeeperTab.Open(npc)
    end)
end
