local addonName, addon = ...

-- DEV BUILD ONLY: where am I in relation to the Classic dungeons, and what the client tells about it.
--   /ggd dungeon               which dungeon I am in (instance id) plus the raw facts: instance info, uiMap, map and
--                              world position, zone texts, the dungeon entrance pins of this map
--   /ggd dungeon hover         for 60 s, prints what the tooltip of a hovered world object (the meeting stone) shows
--   /ggd dungeon models [key]  shows every shipped boss (of dungeon <key>, else of all dungeons) in a small model view,
--                              once by its display id and once by its npc id alone, and counts which ones the client
--                              draws (about 0.4 s per load; the view sits in the screen's middle while it runs)
--   /ggd dungeon state [key]   the boss progress: beaten in order, the next boss, the catches still waiting (all
--                              dungeons with progress, or <key>)
--   /ggd dungeon ring [key]    opens the boss ring of <key> (default: the dungeon I am in, else ragefire) anywhere
--   /ggd dungeon talk [key] [n]  opens the dialogue of boss <n> (default: the next one) anywhere; Fight starts its duel
--   /ggd dungeon beat [key] [n]  marks bosses 1..<n> (default: the next one) beaten in order without a duel (no coins)
--   /ggd dungeon catch [key] [n] opens the catch window of boss <n> (default: the first one waiting to be caught)
--   /ggd dungeon reveal [key] [n]  opens the catch window of boss <n> (default: the first one) as a preview: the rope
--                              click plays the catch and the book reveal, but nothing is caught or given
--   /ggd dungeon reset [key] [catch]  forgets the wins and catches of <key> (with "catch": only the catches)
--   /ggd dungeon moves [key]   every boss of <key> with its boss move: kind, element, power, cooldown, who learns it
--   /ggd dungeon book [key] [n]  puts the spellbook of boss <n>'s move (default: the first boss) into the bags
--   /ggd dungeon record [on | off | list | clear]  notes every creature I target or point at (npc id, name, levels,
--                              classification, type, display id) per instance in the saved variables: the facts a new
--                              dungeon needs. It keeps running after a reload until "off"; "list" prints what it has
-- [key] defaults to the dungeon I am in, else ragefire. /ggd duel win wins a running boss duel at once.
-- Every line also goes to the journal ("dungeon.where", "dungeon.hover", "dungeon.models",
-- "dungeon.dev"), which /reload writes to the saved variables.
if not addon.IS_DEVELOPMENT_BUILD then return end

local Api, Dungeons = addon.Api, addon.Dungeons

local function say(category, text, details)
    addon.Print("dungeon: " .. text)
    addon.AzeCaught.Journal("INFORMATION", category, text, details or {})
end

local function number(value, decimals)
    if type(value) ~= "number" then return "-" end
    return ("%." .. (decimals or 1) .. "f"):format(value)
end

local function where()
    local facts = Api.DungeonFacts()
    local information = Api.InstanceInfo() or {}
    local zone, subzone = Api.ZoneTexts()
    local mapX, mapY = Api.PlayerMapPosition(facts.map)
    local position = facts.position or {}
    say("dungeon.where", ("instance %s %s id %s difficulty %s lfg %s"):format(tostring(facts.instance.kind),
        tostring(information.name), tostring(information.id), tostring(information.difficulty), tostring(information.lfg)))
    say("dungeon.where", ("uiMap %s at %s, %s; world %s, %s on %s; zone %s / %s; combat %s"):format(tostring(facts.map),
        number(mapX, 4), number(mapY, 4), number(position.x), number(position.y), tostring(position.continent),
        tostring(zone), tostring(subzone), tostring(facts.combat)))
    local entrances = Api.DungeonEntrances(facts.map)
    if not entrances then say("dungeon.where", "entrance pins: no API (or it raised)")
    else
        say("dungeon.where", ("entrance pins on this map: %d"):format(#entrances))
        for _, entrance in ipairs(entrances) do
            say("dungeon.where", ("  %s journal %s at %s, %s"):format(tostring(entrance.name), tostring(entrance.journal),
                number(entrance.x, 4), number(entrance.y, 4)))
        end
    end
    local inside = Dungeons.Inside(facts)
    say("dungeon.where", ("inside %s; shipped bosses %d"):format(tostring(inside), inside and #Dungeons.Bosses(inside) or 0))
end

-- the tooltip of a hovered world object: its first lines and, where the client gives it, the tooltip data's type and id
local hoverUntil, hoverHooked, lastHover = 0, false, nil
local function onTooltipShow(tooltip)
    if GetTime() > hoverUntil then return end
    local okUnit, unitName = pcall(tooltip.GetUnit, tooltip)
    if okUnit and unitName ~= nil then return end
    local lines = {}
    for index = 1, 3 do
        local line = _G["GameTooltipTextLeft" .. index]
        local okText, text = pcall(function() return line and line:GetText() end)
        text = okText and Api.NotSecret(text) or nil
        if type(text) == "string" and text ~= "" then lines[#lines + 1] = text end
    end
    local dataType, dataID = "-", "-"
    if tooltip.GetTooltipData then
        local okData, data = pcall(tooltip.GetTooltipData, tooltip)
        if okData and type(data) == "table" then
            dataType, dataID = tostring(Api.NotSecret(data.type)), tostring(Api.NotSecret(data.id))
        end
    end
    local text = ("hover: %s | type %s id %s"):format(table.concat(lines, " | "), dataType, dataID)
    if text ~= lastHover then lastHover = text say("dungeon.hover", text) end
end

local function hover()
    if not hoverHooked and GameTooltip then
        GameTooltip:HookScript("OnShow", function(tooltip) addon.Log.Protected("dungeonDev.hover", "the hover probe failed", onTooltipShow, tooltip) end)
        hoverHooked = true
    end
    hoverUntil, lastHover = GetTime() + 60, nil
    addon.Print("dungeon: hover over the meeting stone (60 s); each new tooltip is printed")
end

-- the model probe: one view, one load after the other; a load counts as drawn when the view reports it rendered
local PROBE_SECONDS = 0.4
local probeView, probing
local function probeModels(key)
    if probing then addon.Print("dungeon: the model probe is still running") return end
    local bosses = {}
    for _, dungeon in ipairs(type(addon.DungeonData) == "table" and addon.DungeonData.DUNGEONS or {}) do
        if key == "" or dungeon.key == key then
            for _, boss in ipairs(Dungeons.Bosses(dungeon.key)) do bosses[#bosses + 1] = { key = dungeon.key, boss = boss } end
        end
    end
    if #bosses == 0 then addon.Print("dungeon: no bosses for '" .. key .. "' (keys: ragefire, blackrockspire, ...)") return end
    if not probeView then
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(160, 160)
        holder:SetPoint("CENTER")
        probeView = addon.ModelView.New(holder, { width = 160, height = 160, area = "dungeonProbe" })
        probeView.frame:SetPoint("CENTER")
        probeView.holder = holder
    end
    probeView.holder:Show()
    probing = true
    local steps, results = {}, { display = 0, npc = 0, failed = {} }
    for _, item in ipairs(bosses) do
        steps[#steps + 1] = { item = item, how = "display", creature = { disp = item.boss.disp } }
        steps[#steps + 1] = { item = item, how = "npc", creature = { npc = item.boss.npc } }
    end
    addon.Print(("dungeon: probing %d boss models (%d loads, about %d s)"):format(#bosses, #steps,
        math.ceil(#steps * PROBE_SECONDS)))
    local index = 0
    local function step()
        if index > 0 then
            local done = steps[index]
            if addon.ModelView.IsRendered(probeView) then results[done.how] = results[done.how] + 1
            else
                results.failed[#results.failed + 1] = ("%s %s %d (%s)"):format(done.how, done.item.key, done.item.boss.npc,
                    addon.CreatureLibrary.Name(done.item.boss, addon.CreatureLibrary.clientLocale))
            end
        end
        index = index + 1
        if index > #steps then
            probing = false
            probeView.Show(nil)
            probeView.holder:Hide()
            say("dungeon.models", ("models drawn: by display id %d/%d, by npc id %d/%d"):format(results.display, #bosses,
                results.npc, #bosses))
            for _, line in ipairs(results.failed) do say("dungeon.models", "  not drawn: " .. line) end
            return
        end
        probeView.Show(steps[index].creature)
        C_Timer.After(PROBE_SECONDS, function() addon.Log.Protected("dungeonDev.models", "the model probe failed", step) end)
    end
    step()
end


-- the dungeon a command means: a known key from the arguments, else the one I am in, else ragefire; then the rest
local function keyAndRest(arguments)
    local first, rest = tostring(arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
    first = (first or ""):lower()
    if first ~= "" and Dungeons.Info(first) then return first, rest or "" end
    local inside = Dungeons.Inside(Api.DungeonFacts())
    local key = inside and #Dungeons.Bosses(inside) > 0 and inside or "ragefire"
    return key, ((first or "") .. " " .. (rest or "")):match("^%s*(.-)%s*$")
end

local function bossName(key, index)
    local npc = Dungeons.DialogNpc(key, index, addon.CreatureLibrary.clientLocale)
    return npc and npc.name or "?"
end

local function state(arguments)
    local keys = {}
    local wanted = tostring(arguments or ""):match("^%s*(%S+)")
    if wanted and Dungeons.Info(wanted:lower()) then keys[1] = wanted:lower()
    else
        for key in pairs(addon.AzeCaught.State().dungeons or {}) do keys[#keys + 1] = key end
        table.sort(keys)
        if #keys == 0 then say("dungeon.dev", "no boss beaten yet (try: dungeon beat ragefire 1)") return end
    end
    for _, key in ipairs(keys) do
        local Run, bosses = addon.DungeonRun, Dungeons.Bosses(key)
        local progress, pending = Run.Progress(key), {}
        for index = 1, progress.beaten do
            if Run.PendingCatch(key, index) then pending[#pending + 1] = index .. " " .. bossName(key, index) end
        end
        local nextIndex = Run.Next(key)
        say("dungeon.dev", ("%s: beaten %d/%d, next %s, to catch: %s"):format(key, progress.beaten, #bosses,
            nextIndex and (nextIndex .. " " .. bossName(key, nextIndex)) or "none (all beaten)",
            #pending > 0 and table.concat(pending, ", ") or "none"))
    end
end

local function beat(arguments)
    local key, rest = keyAndRest(arguments)
    local Run = addon.DungeonRun
    local target = tonumber(rest:match("^(%d+)")) or Run.Next(key)
    if not target then say("dungeon.dev", key .. ": every boss is beaten already") return end
    local count = 0
    for index = 1, math.min(target, #Dungeons.Bosses(key)) do
        if Run.Finish(Dungeons.DialogNpc(key, index, addon.CreatureLibrary.clientLocale), "a", addon.Utility.Now()).first then
            count = count + 1
            addon.Events.Fire("DUNGEON_CHANGED", key, index, true)
        end
    end
    say("dungeon.dev", ("%s: %d boss(es) marked beaten (up to %d)"):format(key, count, target))
    state(key)
end

local function catch(arguments)
    local key, rest = keyAndRest(arguments)
    local Run = addon.DungeonRun
    local index = tonumber(rest:match("^(%d+)"))
    if not index then
        for place = 1, Run.Progress(key).beaten do if Run.PendingCatch(key, place) then index = place break end end
    end
    if not index then say("dungeon.dev", key .. ": no boss waits to be caught (beat one: dungeon beat " .. key .. ")") return end
    say("dungeon.dev", ("%s: catch window for %d %s: %s"):format(key, index, bossName(key, index),
        tostring(addon.DungeonCatch.Open(key, index))))
end

local function reveal(arguments)
    local key, rest = keyAndRest(arguments)
    local index = tonumber(rest:match("^(%d+)")) or 1
    if not Dungeons.Bosses(key)[index] then say("dungeon.dev", ("%s: no boss %d"):format(key, index)) return end
    local move = addon.DuelAbilities.BossSkill(Dungeons.Bosses(key)[index].npc)
    say("dungeon.dev", ("%s: catch preview for %d %s (book: %s): %s"):format(key, index, bossName(key, index),
        move and move.name or "none", tostring(addon.DungeonCatch.Preview(key, index))))
end

local function reset(arguments)
    local key, rest = keyAndRest(arguments)
    local what = rest:lower():match("^catch") and "catch" or nil
    say("dungeon.dev", ("%s: reset %s: %s"):format(key, what or "wins and catches", tostring(addon.DungeonRun.Reset(key, what))))
    addon.Events.Fire("DUNGEON_CHANGED", key, 0, false)
end

local function talk(arguments)
    local key, rest = keyAndRest(arguments)
    local index = tonumber(rest:match("^(%d+)")) or addon.DungeonRun.Next(key) or 1
    say("dungeon.dev", ("%s: dialogue of %d %s: %s"):format(key, index, bossName(key, index),
        tostring(addon.DungeonDialogue.Open(key, index))))
end

local function ring(arguments)
    local key = keyAndRest(arguments)
    addon.DungeonRing.Open(key)
    say("dungeon.dev", ("%s: ring open: %s"):format(key, tostring(addon.DungeonRing.Key() == key)))
end

local function moves(arguments)
    local key = keyAndRest(arguments)
    for index, boss in ipairs(Dungeons.Bosses(key)) do
        local move = addon.DuelAbilities.BossSkill(boss.npc)
        if move then
            say("dungeon.dev", ("%s %d %s: %s (%s, %s, power %d, cooldown %d, learns: %s)"):format(key, index, bossName(key, index),
                move.name, move.boss and "own" or "catalog", move.element, move.power, move.cooldown, table.concat(move.learners or { "all" }, ",")))
        else
            say("dungeon.dev", ("%s %d %s: no boss move"):format(key, index, bossName(key, index)))
        end
    end
end

local function book(arguments)
    local key, rest = keyAndRest(arguments)
    local index = tonumber(rest:match("^(%d+)")) or 1
    local boss = Dungeons.Bosses(key)[index]
    local move = boss and addon.DuelAbilities.BossSkill(boss.npc)
    if not move then say("dungeon.dev", ("%s: no boss move for boss %d"):format(key, index)) return end
    local count = addon.Items.Give(addon.Items.BookID(move.id), "dev") and addon.Items.Count(addon.Items.BookID(move.id))
    addon.Events.Fire("ITEMS_CHANGED")
    say("dungeon.dev", ("%s: the book of %s: %s"):format(key, move.name, count and ("now " .. count .. " in the bags") or "not given (full or read-only)"))
end

-- the recorder: db.dungeonRecord = { on, places = { [instance id] = { name, npcs = { [npc id] = facts } } } }
local recorder
local function records()
    local database = addon.Store.db
    if type(database.dungeonRecord) ~= "table" then database.dungeonRecord = { on = false, places = {} } end
    return database.dungeonRecord
end

---@param unit string
local function noteUnit(unit)
    local record = records()
    if not record.on then return end
    local place = Api.InstanceInfo() or {}
    local placeID = place.id or 0
    local snapshot = Api.UnitSnapshot(unit)
    if not (snapshot and snapshot.npc) then return end
    record.places[placeID] = record.places[placeID] or { name = place.name, npcs = {} }
    local npcs = record.places[placeID].npcs
    local isNew = npcs[snapshot.npc] == nil
    local facts = npcs[snapshot.npc] or {}
    npcs[snapshot.npc] = facts
    facts.name, facts.classification = snapshot.name or facts.name, snapshot.classification
    if snapshot.level and not snapshot.hiddenLevel then
        facts.lo, facts.hi = math.min(facts.lo or snapshot.level, snapshot.level), math.max(facts.hi or snapshot.level, snapshot.level)
    end
    facts.hidden = snapshot.hiddenLevel or facts.hidden
    local okType, creatureType = pcall(function() return Api.NotSecret((UnitCreatureType(unit))) end)
    if okType and type(creatureType) == "string" then facts.type = creatureType end
    if not facts.display then facts.display = addon.Catcher.CaptureDisplay(unit) end
    if isNew then
        say("dungeon.record", ("noted npc %d %s L%s %s %s display %s in %s"):format(snapshot.npc, tostring(facts.name),
            tostring(facts.hidden and "??" or facts.lo), tostring(facts.classification), tostring(facts.type), tostring(facts.display),
            tostring(placeID)), { npc = snapshot.npc, place = placeID, display = facts.display })
    end
end

local function listenForUnits()
    if recorder then return end
    recorder = CreateFrame("Frame")
    recorder:RegisterEvent("PLAYER_TARGET_CHANGED")
    recorder:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    recorder:SetScript("OnEvent", function(_, event)
        addon.Log.Protected("dungeonDev.record", "the creature recorder failed", noteUnit,
            event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or "target")
    end)
end

local function record(arguments)
    local word = tostring(arguments or ""):match("^%s*(%S*)"):lower()
    if addon.Store.db.readonly then say("dungeon.record", "the saved data is read-only: nothing is recorded") return end
    local kept = records()
    if word == "on" or word == "off" then
        kept.on = word == "on"
        if kept.on then listenForUnits() noteUnit("target") end
    elseif word == "clear" then
        kept.places = {}
    elseif word == "list" then
        for _, placeID in ipairs(addon.Utility.SortedKeys(kept.places)) do
            local place = kept.places[placeID]
            say("dungeon.record", ("instance %s %s:"):format(tostring(placeID), tostring(place.name)))
            for _, npcID in ipairs(addon.Utility.SortedKeys(place.npcs)) do
                local facts = place.npcs[npcID]
                say("dungeon.record", ("  %d %s L%s-%s%s %s %s display %s"):format(npcID, tostring(facts.name), tostring(facts.lo), tostring(facts.hi),
                    facts.hidden and " (??)" or "", tostring(facts.classification), tostring(facts.type), tostring(facts.display)))
            end
        end
    end
    local places, creatures = 0, 0
    for _, place in pairs(kept.places) do
        places = places + 1
        for _ in pairs(place.npcs) do creatures = creatures + 1 end
    end
    say("dungeon.record", ("recorder %s: %d creature(s) in %d place(s)"):format(kept.on and "on" or "off", creatures, places))
end

-- the saved data is not loaded yet while this file runs
if type(C_Timer) == "table" and CreateFrame then
    C_Timer.After(2, function()
        local kept = addon.Store.db and addon.Store.db.dungeonRecord
        if type(kept) == "table" and kept.on then listenForUnits() end
    end)
end

local DEV_COMMANDS = { record = record, state = state, beat = beat, catch = catch, reveal = reveal, reset = reset, talk = talk, ring = ring, moves = moves, book = book }

addon.SlashCommands.dungeon = function(arguments)
    addon.Log.Protected("dungeonDev.command", "the dungeon command failed", function()
        local word, rest = tostring(arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
        word = (word or ""):lower()
        if word == "" then where()
        elseif word == "hover" then hover()
        elseif word == "models" then probeModels((rest or ""):lower())
        elseif DEV_COMMANDS[word] then DEV_COMMANDS[word](rest)
        else addon.Print("dungeon [hover | models [key] | state [key] | ring [key] | talk [key] [n] | beat [key] [n] | catch [key] [n] | reveal [key] [n] | reset [key] [catch] | moves [key] | book [key] [n] | record [on|off|list|clear]]") end
    end)
end
