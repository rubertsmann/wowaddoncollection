local addonName, addon = ...

-- DEV BUILD ONLY: the challenge validation helpers (/ggd ch ...). They show the challenge state, reset this week's
-- progress or run in the dev database, shorten runs, let a simulated member complete a task, run the payout at once,
-- and record the tester's verdict per validation step with a state snapshot (db.challengeValidation, read from disk).
-- Plain English strings on purpose: dev-only, not localized. The live build never runs it (no command).
if not addon.IS_DEVELOPMENT_BUILD then return end

---@class ChallengeDevModule
local Dev = {}
addon.ChallengeDev = Dev

local Challenges, Api = addon.Challenges, addon.Api
local me, now = addon.Utility.Me, addon.Utility.Now

local NOTE_BYTES = 200
local USAGE = "usage: ch state | week [<YYYY-Www> | +n] | reset week|run | run short [seconds] | circle | special [now]"
    .. " | add <taskID>|<runID> | emote on|off | probe on|off | peer <taskID>|run | pay | v [<step> ok|fail [note]]"

-- The validation steps (the full text is in the feature's spec); /ggd ch v lists them with their result.
Dev.STEPS = {
    { "V1", "window: 7 icons, balance in the bottom bar, wallet, panel, no Lua error" },
    { "V2", "solo kills count for the week's kill tasks" },
    { "V3", "grouped kills do not count, no catch-up after leaving" },
    { "V4", "gossip, quest, vendor, trainer +1 each; the same NPC again 0" },
    { "V5", "walking about 100 yd counts; mount, taxi, portal add 0" },
    { "V6", "an AoE pull gives multikill >= 2" },
    { "V7", "run: countdown, HUD, kills count, ends at 0:00, card shows the score" },
    { "V8", "run across /reload: HUD returns, keeps counting, ends once" },
    { "V9", "group invite mid-run ends it; Start while grouped refused" },
    { "V10", "chat off by default: nothing posted; turned on: one line (after combat), banner and sound" },
    { "V11", "peer completion banner (/ggd ch peer), +N more with many" },
    { "V12", "toggles off silence chat, banner, sound and stay off after /reload" },
    { "V13", "a second member sees my progress and I see theirs" },
    { "V14", "after the week end /ggd ch pay pays the podium once" },
    { "V15", "deDE client: a spider kill counts for the bugs task" },
    { "V16", "multikill in progress: count and draining countdown after a kill, fades out after the window" },
}
local STEP_IDS = {}
for _, step in ipairs(Dev.STEPS) do STEP_IDS[step[1]] = true end

local function say(text) addon.Print("ch " .. text) end

---@param value any
---@return string
local function yesNo(value) return value and "yes" or "no" end

-- What the client reports right now (grouped, in combat, on foot, position readable).
---@return string
local function clientLine()
    local x = Api.PlayerPosition()
    return ("client: grouped %s, combat %s, on foot %s, position %s"):format(yesNo(Api.IsGrouped()), yesNo(Api.InCombat()),
        yesNo(Api.MovementState().onFoot), yesNo(x ~= nil))
end

---@return string[]
local function stateLines()
    local lines = Challenges.StateLines(now(), addon.Games.StoredRecords(), me())
    local settings = Challenges.Settings()
    lines[#lines + 1] = ("toggles: chat %s, banner %s, sound %s"):format(yesNo(settings.chat), yesNo(settings.banner), yesNo(settings.sound))
    lines[#lines + 1] = clientLine()
    return lines
end

-- Writes my record and tells the panel and the HUD.
local function changed()
    addon.ChallengeTracker.Publish(true)
    addon.Events.Fire("CHALLENGES_CHANGED")
end

local commands = {}

function commands.state()
    for _, line in ipairs(stateLines()) do say(line) end
end

-- /ggd ch week [YYYY-Www | +n]: a week's set, shown only (default: next week).
function commands.week(rest)
    local weekKey
    local offset = rest == "" and 1 or tonumber(rest:match("^%+(%d+)$"))
    if offset then weekKey = addon.Games.PeriodKey(now() + offset * 7 * 86400)
    elseif addon.Games.IsPeriodKey(rest) then weekKey = rest end
    local set = weekKey and Challenges.WeekSet(weekKey)
    if not set then say(USAGE) return end
    say(("%s: %s, run %s"):format(weekKey, table.concat(set.tasks, " "), set.active))
end

function commands.reset(rest)
    local weekKey = addon.Games.PeriodKey(now())
    if rest == "week" then Challenges.ResetWeek(weekKey)
    elseif rest == "run" then Challenges.ResetRun(weekKey)
    else say(USAGE) return end
    changed()
    say(("reset %s of %s (dev database only)"):format(rest, weekKey))
end

-- /ggd ch run short [seconds]: the next runs this session last `seconds` (10-300); without a number the entry's length.
function commands.run(rest)
    local word, seconds = rest:match("^(%S*)%s*(%S*)")
    if word ~= "short" then say(USAGE) return end
    Challenges.devRunSeconds = tonumber(seconds) and addon.Utility.Clamp(math.floor(tonumber(seconds)), 10, 300) or nil
    say(Challenges.devRunSeconds and ("runs last %d s this session"):format(Challenges.devRunSeconds) or "runs last their normal length")
end

-- /ggd ch circle: this week's last task becomes the perfect circle (dev database only), to try it before its week.
function commands.circle()
    local weekKey = addon.Games.PeriodKey(now())
    local week = Challenges.Week(weekKey)
    if Challenges.InWeek(now(), "circle") then say("circle is already a task of " .. weekKey) return end
    local replaced = week.tasks[#week.tasks]
    week.tasks[#week.tasks] = "circle"
    changed()
    say(("circle replaces %s in %s (dev database only)"):format(replaced, weekKey))
end

-- /ggd ch special [now]: lists the special tasks (start, in this week?); "now" moves every special's start to now for
-- this session (memory only), so it joins this week at once.
function commands.special(rest)
    if rest ~= "" and rest ~= "now" then say(USAGE) return end
    local at = now()
    if rest == "now" then
        for _, entry in ipairs(Challenges.SPECIAL) do
            if not entry.retired and entry.from > at then entry.from = at end
        end
    end
    local weekKey = addon.Games.PeriodKey(at)
    Challenges.Week(weekKey, at)
    for _, entry in ipairs(Challenges.SPECIAL) do
        local formatDate = rawget(_G, "date") or (os and os.date)
        say(("%s: starts %s, %s, %s this week"):format(entry.id, formatDate and formatDate("!%Y-%m-%d %H:%M UTC", entry.from) or tostring(entry.from),
            entry.retired and "retired" or (entry.from <= at and "started" or "not started"),
            Challenges.InWeek(at, entry.id) and "in" or "not in"))
    end
    if rest == "now" then changed() end
end

-- /ggd ch add <taskID>|<runID>: adds a weekly or special task to this week's tasks, or makes a run this week's run and
-- clears the week's used run (dev database only), to try it before its week.
function commands.add(rest)
    local entry = Challenges.BY_ID[rest]
    local weekKey = addon.Games.PeriodKey(now())
    local week = Challenges.Week(weekKey)
    if not entry then
        local ids = {}
        for _, pool in ipairs({ Challenges.WEEKLY, Challenges.SPECIAL, Challenges.ACTIVE }) do
            for _, candidate in ipairs(pool) do ids[#ids + 1] = candidate.id end
        end
        say("add: give a weekly task or run id: " .. table.concat(ids, " "))
        return
    end
    if entry.kind == "run" then
        if Challenges.Running() then say("add: not while a run is on") return end
        week.active = rest
        Challenges.ResetRun(weekKey)
        changed()
        say(("%s is the active run of %s, not started yet (dev database only)"):format(rest, weekKey))
        return
    end
    if Challenges.InWeek(now(), rest) then say(rest .. " is already a task of " .. weekKey) return end
    if #week.tasks >= Challenges.MAXIMUM_TASKS then say("add: the week holds the most tasks already") return end
    week.tasks[#week.tasks + 1] = rest
    changed()
    local rows = Challenges.WEEKLY_COUNT + #Challenges.SPECIAL   -- the panel's task rows (ChallengesView.TASK_ROWS)
    say(("%s added to %s (dev database only)%s"):format(rest, weekKey,
        #week.tasks > rows and (": the panel shows only the first %d rows"):format(rows) or ""))
end

-- /ggd ch emote on|off: prints every emote the tracker sees (token, target text, the target's NPC id), also the
-- ones that do not count.
function commands.emote(rest)
    if rest ~= "on" and rest ~= "off" then say(USAGE) return end
    addon.ChallengeTracker.emoteProbe = rest == "on" and function(token, target, source)
        say(("emote (%s): token %s, target text %q, target npc %s"):format(tostring(source), tostring(token), tostring(target),
            tostring(Api.NpcID("target"))))
    end or nil
    local hooks = addon.ChallengeTracker.emoteHooks or {}
    say(("emote probe %s; hooked: %s"):format(rest, #hooks > 0 and table.concat(hooks, ", ") or "nothing (no emote function found)"))
end

------------------------------------------------------------------ client probe for new challenge metrics

local PROBE_LINES = 300
local probe = { on = false }

-- One probe line: printed and kept in db.challengeProbe (newest last, at most PROBE_LINES), read from disk after a logout.
local function probeSay(text)
    say("probe " .. text)
    local database = addon.Store.db
    if type(database.challengeProbe) ~= "table" then database.challengeProbe = {} end
    local lines = database.challengeProbe
    lines[#lines + 1] = ("%d %s"):format(now(), text)
    while #lines > PROBE_LINES do table.remove(lines, 1) end
end

-- A global call that never raises: "missing", "error <text>", or the values with their types.
local function probeCall(name, ...)
    local func = rawget(_G, name)
    if type(func) ~= "function" then return name .. " missing" end
    local results = { pcall(func, ...) }
    if not results[1] then return name .. " error " .. tostring(results[2]) end
    local parts = {}
    for index = 2, math.max(2, #results) do
        local value = results[index]
        local secret = rawget(_G, "issecretvalue")
        local isSecret = type(secret) == "function" and select(2, pcall(secret, value)) == true
        parts[#parts + 1] = isSecret and "secret" or (tostring(value) .. ":" .. type(value))
    end
    return name .. " = " .. table.concat(parts, ", ")
end

local function unitLine(unit)
    return ("npc %s, %s, %s, %s"):format(tostring(Api.NpcID(unit)), probeCall("UnitLevel", unit),
        probeCall("UnitClassification", unit), probeCall("UnitCreatureType", unit))
end

local probeEvents = {}

-- fishing loot or a corpse
function probeEvents.LOOT_OPENED(autoLoot)
    probeSay(("loot opened (auto loot %s): %s, %s"):format(tostring(autoLoot), probeCall("IsFishingLoot"), probeCall("GetNumLootItems")))
end

-- own health in and out of combat, at most once a second
function probeEvents.UNIT_HEALTH(unit)
    if unit ~= "player" then
        if unit == "target" and select(2, pcall(UnitIsDead, "target")) == true and Api.UnitGuid("target") ~= probe.deadTarget then
            probe.deadTarget = Api.UnitGuid("target")
            probeSay("target died: " .. unitLine("target") .. (probe.lastKill and Api.Clock() - probe.lastKill < 1
                and " (ENEMY_KILLED fired)" or " (no ENEMY_KILLED yet)"))
        end
        return
    end
    if Api.Clock() - (probe.lastHealth or 0) < 1 then return end
    probe.lastHealth = Api.Clock()
    probeSay(("health (combat %s): %s, %s"):format(yesNo(Api.InCombat()), probeCall("UnitHealth", "player"),
        probeCall("UnitHealthMax", "player")))
end

function probeEvents.PLAYER_DEAD() probeSay("PLAYER_DEAD, " .. probeCall("UnitIsDeadOrGhost", "player") .. ", " .. probeCall("UnitIsFeignDeath", "player")) end
function probeEvents.PLAYER_ALIVE() probeSay("PLAYER_ALIVE, " .. probeCall("UnitIsDeadOrGhost", "player")) end
function probeEvents.PLAYER_UNGHOST() probeSay("PLAYER_UNGHOST") end

local function probeKill(npcID)
    probe.lastKill = Api.Clock()
    local onTarget = Api.NpcID("target") == npcID
    probeSay(("ENEMY_KILLED npc %s%s"):format(tostring(npcID), onTarget and (", target: " .. unitLine("target")) or ", not the target"))
end

local function probeJump()
    if not probe.on then return end
    probe.jumps = (probe.jumps or 0) + 1
    local x, y = Api.PlayerPosition()
    probeSay(("jump %d at %.2f s: moving %s, %s, position %s"):format(probe.jumps, Api.Clock(),
        yesNo(Api.MovementState().onFoot and (rawget(_G, "GetUnitSpeed") and (select(2, pcall(GetUnitSpeed, "player")) or 0) > 0)),
        probeCall("IsFalling"), x and ("%.1f %.1f"):format(x, y) or "none"))
end

-- /ggd ch probe on|off: prints what this client tells for fishing loot (IsFishingLoot), own health in combat, death
-- events, the jump key and kills of level 1 enemies and critters, and keeps the lines in db.challengeProbe.
function commands.probe(rest)
    if rest ~= "on" and rest ~= "off" then say(USAGE) return end
    probe.on = rest == "on"
    if not probe.frame then
        probe.frame = CreateFrame("Frame")
        probe.frame:SetScript("OnEvent", function(_, eventName, ...)
            if probe.on then addon.Log.Protected("challengeDev.probe", "the challenge probe failed", probeEvents[eventName], ...) end
        end)
        addon.Events.On("ENEMY_KILLED", function(npcID) if probe.on then probeKill(npcID) end end)
        local hook = rawget(_G, "hooksecurefunc")
        probe.jumpHook = type(hook) == "function" and type(rawget(_G, "JumpOrAscendStart")) == "function"
            and pcall(hook, "JumpOrAscendStart", function() addon.Log.Protected("challengeDev.jump", "the jump probe failed", probeJump) end)
    end
    for eventName in pairs(probeEvents) do
        if probe.on then pcall(probe.frame.RegisterEvent, probe.frame, eventName) else probe.frame:UnregisterEvent(eventName) end
    end
    if probe.on then pcall(probe.frame.RegisterUnitEvent or probe.frame.RegisterEvent, probe.frame, "UNIT_HEALTH", "player", "target") end
    probeSay(("%s; jump hook %s; %s; %s"):format(probe.on and "on" or "off", yesNo(probe.jumpHook), probeCall("IsFishingLoot"),
        probeCall("UnitHealth", "player")))
end

Dev.simulatedCount = 0

-- /ggd ch peer <taskID>|run: a new simulated member (memory only) is seen once without, then with the completion, so
-- the tracker's real peer check announces it.
function commands.peer(rest)
    local weekKey = addon.Games.PeriodKey(now())
    local week = Challenges.Week(weekKey)
    local entry = rest == "run" and Challenges.BY_ID[week.active] or Challenges.BY_ID[rest]
    local inWeek = false
    for _, id in ipairs(week.tasks) do if id == rest then inWeek = true end end
    if rest ~= "run" and not (entry and inWeek and entry.kind == "goal") then
        say("peer: give a goal task of this week (" .. table.concat(week.tasks, " ") .. ") or run")
        return
    end
    Dev.simulatedCount = Dev.simulatedCount + 1
    local playerName = "SimCh" .. Dev.simulatedCount .. "-Test"
    local record = { name = playerName, rev = now(), challenges = { [weekKey] = {} } }
    addon.Games.simulated[playerName] = record
    addon.ChallengeTracker.CheckPeers()
    if rest == "run" then
        record.challenges[weekKey].run = { id = entry.id, s = 1 + math.random(40), f = 1 }
    else
        record.challenges[weekKey][entry.id] = entry.target
    end
    record.rev = record.rev + 1
    addon.ChallengeTracker.CheckPeers()
    addon.Events.Fire("DATA_CHANGED", "games-local")
    if addon.ChallengeTracker.InQuiet() then
        say(("%s completed %s, but the first 2 minutes after login are quiet: no banner"):format(playerName, rest))
    else
        say(("%s completed %s (simulated, not stored, not sent)"):format(playerName, rest))
    end
end

function commands.pay()
    local payments = Challenges.Payout(me(), addon.Games.StoredRecords(), now())
    if #payments == 0 then say("pay: nothing to settle (only ended weeks, 10 min after the end)") return end
    for _, payment in ipairs(payments) do
        say(("pay: %s %s rank %s, %d AzeCoin"):format(payment.id, payment.week, tostring(payment.rank or "-"),
            math.floor(payment.amount / addon.Games.COIN)))
    end
    addon.Events.Fire("CAUGHT_CHANGED")
end

---@return { steps: table<string, table> }
local function validation()
    local database = addon.Store.db
    local record = type(database.challengeValidation) == "table" and database.challengeValidation or {}
    if type(record.steps) ~= "table" then record.steps = {} end
    database.challengeValidation = record
    return record
end

-- /ggd ch v: the steps with their result; /ggd ch v <step> ok|fail [note]: records the verdict and a state snapshot.
function commands.v(rest)
    local step, verdict, note = rest:match("^(%S*)%s*(%S*)%s*(.-)%s*$")
    local steps = validation().steps
    if step == "" then
        for _, entry in ipairs(Dev.STEPS) do
            local saved = type(steps[entry[1]]) == "table" and steps[entry[1]] or nil
            local result = saved and tostring(saved.result) or "open"
            local suffix = saved and saved.note and saved.note ~= "" and (" - " .. addon.Utility.Escape(saved.note)) or ""
            say(("%s %s: %s%s"):format(entry[1], result, entry[2], suffix))
        end
        return
    end
    step = step:upper()
    if not STEP_IDS[step] or (verdict ~= "ok" and verdict ~= "fail") then say(USAGE) return end
    steps[step] = { result = verdict, at = now(), note = addon.Utility.TruncateUtf8(note, NOTE_BYTES), state = stateLines() }
    say(("%s recorded: %s (saved at /reload or logout)"):format(step, verdict))
end

addon.SlashCommands.ch = function(arguments)
    local word, rest = tostring(arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local command = commands[word]
    if not command then say(USAGE) return end
    addon.Log.Protected("challengeDev." .. word, "a challenge dev command failed", command, rest)
end
