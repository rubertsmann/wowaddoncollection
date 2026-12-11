local addonName, addon = ...

-- DEV BUILD ONLY: where am I in relation to the Classic dungeons, and what the client tells about it.
--   /ggd dungeon               which dungeon I am in (instance id), the nearest recorded meeting stone and whether it
--                              can be used, plus the raw facts: instance info, uiMap, map and world position, zone
--                              texts, the dungeon entrance pins of this map
--   /ggd dungeon stone <key>   records where I stand as the meeting stone of dungeon <key> (e.g. ragefire)
--   /ggd dungeon hover         for 60 s, prints what the tooltip of a hovered world object (the meeting stone) shows
--   /ggd dungeon models [key]  shows every shipped boss (of dungeon <key>, else of all dungeons) in a small model view,
--                              once by its display id and once by its npc id alone, and counts which ones the client
--                              draws (about 0.4 s per load; the view sits in the screen's middle while it runs)
-- Every line also goes to the journal ("dungeon.where", "dungeon.stone", "dungeon.hover", "dungeon.models"), which
-- /reload writes to the saved variables.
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
    local place = Dungeons.Where(facts)
    local usable, stoneOrReason = Dungeons.CanUseStone(facts)
    local stone = place.stone or place.nearest
    say("dungeon.where", ("inside %s; stone %s at %s yd; usable %s%s"):format(tostring(place.inside),
        stone and table.concat(stone.keys, "+") or "none known", number(place.distance), tostring(usable),
        usable and "" or (" (" .. tostring(stoneOrReason) .. ")")))
end

local function recordStone(key)
    local point = Dungeons.StonePoint(key, Api.DungeonFacts())
    if not point then say("dungeon.stone", "no point: give a key like ragefire, and stand outside an instance") return end
    local zone, subzone = Api.ZoneTexts()
    local mapX, mapY = Api.PlayerMapPosition(point.map)
    say("dungeon.stone", ("stone %s: continent %s world %s, %s; uiMap %s at %s, %s (%s / %s)"):format(key,
        tostring(point.continent), number(point.x), number(point.y), tostring(point.map), number(mapX, 4), number(mapY, 4),
        tostring(zone), tostring(subzone)),
        { key = key, continent = point.continent, x = point.x, y = point.y, map = point.map, mapX = mapX, mapY = mapY })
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

addon.SlashCommands.dungeon = function(arguments)
    addon.Log.Protected("dungeonDev.command", "the dungeon command failed", function()
        local word, rest = tostring(arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
        word = (word or ""):lower()
        if word == "" then where()
        elseif word == "stone" then recordStone((rest or ""):lower())
        elseif word == "hover" then hover()
        elseif word == "models" then probeModels((rest or ""):lower())
        else addon.Print("dungeon [stone <key> | hover | models [key]]") end
    end)
end
