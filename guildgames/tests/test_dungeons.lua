-- Which Classic dungeon am I in (instance map id); the client reads behind it (hidden values) and the dev command
-- /ggd dungeon.

-- loads Core/Game/Api.lua on stubbed client globals; `globals` overrides them, a value `secret` reads as hidden
local function withClient(harness, globals, body)
    local addon = harness.addon()
    local secret = setmetatable({}, { __index = function() error("indexed a secret") end,
        __lt = function() error("compared a secret") end, __eq = function() error("compared a secret") end })
    local all = { issecretvalue = function(value) return value == secret end }
    for key, value in pairs(globals(secret)) do all[key] = value end
    local saved = {}
    for key, value in pairs(all) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
    local ok, failure = pcall(function()
        assert(loadfile("Core/Game/Api.lua"))("GuildGames", addon)
        body(addon)
    end)
    for key in pairs(all) do rawset(_G, key, saved[key]) end
    assert(ok, failure)
end

return {
    ["dungeons: inside a known instance by its map id; unknown ids, the open world and garbage are no dungeon"] = function(harness)
        local Dungeons = harness.addon().Dungeons
        harness.equal(Dungeons.Inside({ instance = { kind = "party", id = 389 } }), "ragefire")
        harness.equal(Dungeons.Inside({ instance = { kind = "raid", id = 409 } }), "moltencore")
        harness.equal(Dungeons.Inside({ instance = { kind = "party", id = 999999 } }), nil, "unknown id")
        harness.equal(Dungeons.Inside({ instance = { kind = "party" } }), nil, "hidden id")
        harness.equal(Dungeons.Inside({ instance = { kind = "none", id = 389 } }), nil, "not an instance")
        harness.equal(Dungeons.Inside({ instance = { kind = "pvp", id = 389 } }), nil, "a battleground is no dungeon")
        harness.equal(Dungeons.Inside(nil), nil)
        harness.equal(Dungeons.Inside({ instance = "party" }), nil)
        harness.equal(Dungeons.Inside({ instance = { kind = "party", id = "389" } }), nil, "a string id")
        local keys = {}
        for id, key in pairs(Dungeons.INSTANCES) do
            harness.truthy(type(id) == "number" and key:match("^%l+%d*$"), tostring(key))
            harness.equal(keys[key], nil, "one instance per key: " .. key)
            keys[key] = true
        end
    end,

    ["dungeons: the client facts outside, inside (position hidden) and with every value secret"] = function(harness)
        local state = { inside = false }
        withClient(harness, function(secret)
            return {
                IsInInstance = function() return state.inside, state.inside and "party" or "none" end,
                GetInstanceInfo = function()
                    if state.secret then return secret, secret, secret, secret, 5, 0, false, secret, 5, secret end
                    if state.inside then return "Ragefire Chasm", "party", 1, "Normal", 5, 0, false, 389, 5, 0 end
                    return "Kalimdor", "none", 0, "", 5, 0, false, 1, 0, 0
                end,
                UnitPosition = function() return -4400, 1805, 0, 1 end,
                C_Map = { GetBestMapForUnit = function() return 1454 end },
                InCombatLockdown = function() return false end,
                GetRealZoneText = function() return "Orgrimmar" end, GetSubZoneText = function() return secret end,
            }
        end, function(addon)
            local Api, Dungeons = addon.Api, addon.Dungeons
            local facts = Api.DungeonFacts()
            harness.equal(facts.instance.kind, "none")
            harness.equal(facts.position.x, 1805)
            harness.equal(facts.position.y, -4400)
            harness.equal(facts.position.continent, 1)
            harness.equal(facts.map, 1454)
            harness.equal(facts.combat, false)
            local zone, subzone = Api.ZoneTexts()
            harness.equal(zone, "Orgrimmar")
            harness.equal(subzone, nil, "a secret subzone reads nil")
            harness.equal(Api.DungeonEntrances(1454), nil, "no C_EncounterJournal on this stub")
            state.inside = true
            facts = Api.DungeonFacts()
            harness.equal(facts.position, nil, "no world position inside")
            harness.equal(Dungeons.Inside(facts), "ragefire")
            harness.equal(Api.InstanceInfo().name, "Ragefire Chasm")
            state.secret = true
            local information = Api.InstanceInfo()
            harness.equal(information.id, nil)
            harness.equal(information.name, nil)
            harness.equal(Dungeons.Inside(Api.DungeonFacts()), nil, "a hidden id is no known dungeon")
        end)
    end,

    ["dungeons: entrance pins are read with hidden parts left out; a raising API gives nil"] = function(harness)
        local mode = "ok"
        withClient(harness, function(secret)
            local position = { GetXY = function() return 0.52, secret end }
            return { C_EncounterJournal = { GetDungeonEntrancesForMap = function(map)
                if mode == "raise" then error("no such map") end
                return { { name = "Ragefire Chasm", journalInstanceID = 226, position = position, areaPoiID = 1 },
                    "garbage", { name = secret, journalInstanceID = secret } }
            end } }
        end, function(addon)
            local list = addon.Api.DungeonEntrances(1454)
            harness.equal(#list, 2)
            harness.equal(list[1].name, "Ragefire Chasm")
            harness.equal(list[1].journal, 226)
            harness.equal(list[1].x, 0.52)
            harness.equal(list[1].y, nil)
            harness.equal(list[2].name, nil)
            harness.equal(addon.Api.DungeonEntrances(nil), nil)
            mode = "raise"
            harness.equal(addon.Api.DungeonEntrances(1454), nil)
        end)
    end,

    ["dungeons: /ggd dungeon prints where I am, probes hovered objects and runs the progress helpers without errors"] = function(harness)
        local addon = harness.addon()
        addon.IS_DEVELOPMENT_BUILD = true
        addon.Store.db.me = "Me-R"
        local printed, hooked = {}, nil
        addon.Print = function(text) printed[#printed + 1] = tostring(text) end
        local lines = { "Meeting Stone", "Ragefire Chasm" }
        local probeFrame = { SetSize = function() end, SetPoint = function() end, Show = function() end, Hide = function() end }
        local globals = {
            IsInInstance = function() return false, "none" end,
            GetInstanceInfo = function() return "Kalimdor", "none", 0, "", 5, 0, false, 1, 0, 0 end,
            UnitPosition = function() return -4400, 1805, 0, 1 end,
            C_Map = { GetBestMapForUnit = function() return 1454 end,
                GetPlayerMapPosition = function() return { GetXY = function() return 0.52, 0.49 end } end },
            InCombatLockdown = function() return false end, GetTime = function() return 100 end,
            GetRealZoneText = function() return "Orgrimmar" end, GetSubZoneText = function() return "Cleft of Shadow" end,
            GameTooltip = { HookScript = function(_, _, handler) hooked = handler end,
                GetUnit = function() return nil end, GetTooltipData = function() return { type = 3, id = 178824 } end },
            GameTooltipTextLeft1 = { GetText = function() return lines[1] end },
            GameTooltipTextLeft2 = { GetText = function() return lines[2] end },
            CreateFrame = function() return probeFrame end, C_Timer = { After = function(_, callback) callback() end },
        }
        local saved = {}
        for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
        local ok, failure = pcall(function()
            assert(loadfile("Core/Game/Api.lua"))("GuildGames-Dev", addon)
            assert(loadfile("UI/DungeonDev.lua"))("GuildGames-Dev", addon)
            addon.SlashCommands.dungeon("")
            local text = table.concat(printed, "\n")
            harness.truthy(text:find("instance none", 1, true), text)
            harness.truthy(text:find("uiMap 1454 at 0.5200, 0.4900; world 1805.0, -4400.0 on 1", 1, true), text)
            harness.truthy(text:find("entrance pins: no API", 1, true), text)
            harness.truthy(text:find("inside nil; shipped bosses 0", 1, true), text)
            addon.SlashCommands.dungeon("hover")
            harness.truthy(hooked ~= nil, "the tooltip is hooked")
            printed = {}
            hooked(rawget(_G, "GameTooltip"))
            hooked(rawget(_G, "GameTooltip"))
            harness.equal(#printed, 1, "the same tooltip is printed once")
            harness.truthy(printed[1]:find("hover: Meeting Stone | Ragefire Chasm | type 3 id 178824", 1, true), printed[1])
            -- the model probe: a stub view that draws every load by display id and none by npc id but Oggleflint's
            local view = { frame = probeFrame }
            function view.Show(creature) view.drawn = creature and (creature.disp ~= nil or creature.npc == 11517) end
            addon.ModelView = { New = function() return view end, IsRendered = function(shown) return shown.drawn end }
            printed = {}
            addon.SlashCommands.dungeon("models ragefire")
            local probe = table.concat(printed, "\n")
            harness.truthy(probe:find("models drawn: by display id 4/4, by npc id 1/4", 1, true), probe)
            harness.truthy(probe:find("not drawn: npc ragefire 11520 (Taragaman the Hungerer)", 1, true), probe)
            harness.equal(#addon.AzeCaught.JournalLines(10, "dungeon.models"), 4, "the summary and three misses")
            printed = {}
            addon.SlashCommands.dungeon("models nowhere")
            harness.truthy(printed[1]:find("no bosses for 'nowhere'", 1, true), printed[1])
            printed = {}
            addon.SlashCommands.dungeon("nonsense")
            harness.truthy(printed[1]:find("dungeon [hover", 1, true), printed[1])
            -- the recorder: nothing while off, each creature once with its level span, kept in the saved data
            local seen = { npc = 9001, name = "Hall Guard", level = 12, classification = "elite" }
            addon.Api.UnitSnapshot = function() return seen end
            addon.Catcher = { CaptureDisplay = function() return 777 end }
            local onEvent
            probeFrame.RegisterEvent = function() end
            probeFrame.SetScript = function(_, _, handler) onEvent = handler end
            printed = {}
            addon.SlashCommands.dungeon("record")
            harness.truthy(printed[1]:find("recorder off: 0 creature(s) in 0 place(s)", 1, true), printed[1])
            addon.SlashCommands.dungeon("record on")
            seen.level = 14
            onEvent(nil, "UPDATE_MOUSEOVER_UNIT")
            local noted = addon.Store.db.dungeonRecord.places[1].npcs[9001]
            harness.equal(noted.lo .. "-" .. noted.hi .. " " .. noted.display .. " " .. noted.classification, "12-14 777 elite")
            printed = {}
            addon.SlashCommands.dungeon("record list")
            harness.truthy(table.concat(printed, "\n"):find("9001 Hall Guard L12-14 elite nil display 777", 1, true), table.concat(printed, "\n"))
            addon.SlashCommands.dungeon("record off")
            seen.npc = 9002
            onEvent(nil, "PLAYER_TARGET_CHANGED")
            harness.equal(addon.Store.db.dungeonRecord.places[1].npcs[9002], nil, "off: nothing is noted")
            addon.SlashCommands.dungeon("record clear")
            harness.equal(next(addon.Store.db.dungeonRecord.places), nil)
            -- the progress helpers: state, beat, catch, reset (outside a dungeon the key defaults to ragefire)
            addon.Store.db.me = "Me-R"
            local opened = {}
            addon.Events = { Fire = function() end }
            addon.DungeonCatch = { Open = function(key, index) opened[#opened + 1] = key .. " " .. index return true end,
                Preview = function(key, index) opened[#opened + 1] = "preview " .. key .. " " .. index return true end }
            printed = {}
            addon.SlashCommands.dungeon("state")
            harness.truthy(printed[1]:find("no boss beaten yet", 1, true), printed[1])
            printed = {}
            addon.SlashCommands.dungeon("catch")
            harness.truthy(printed[1]:find("no boss waits to be caught", 1, true), printed[1])
            printed = {}
            addon.SlashCommands.dungeon("beat 2")
            harness.truthy(printed[1]:find("ragefire: 2 boss(es) marked beaten (up to 2)", 1, true), printed[1])
            harness.truthy(printed[2]:find("ragefire: beaten 2/4, next 3 ", 1, true), printed[2])
            harness.truthy(printed[2]:find("to catch: 1 Oggleflint, 2 Taragaman the Hungerer", 1, true), printed[2])
            addon.SlashCommands.dungeon("catch ragefire")
            harness.equal(opened[1], "ragefire 1", "the first one waiting")
            addon.SlashCommands.dungeon("catch 2")
            harness.equal(opened[2], "ragefire 2")
            printed = {}
            addon.SlashCommands.dungeon("reveal ragefire 2")
            harness.equal(opened[3], "preview ragefire 2", "a preview of any boss, caught or not")
            harness.truthy(printed[1]:find("catch preview for 2 Taragaman the Hungerer (book: Searing Claw): true", 1, true), printed[1])
            addon.SlashCommands.dungeon("reveal ragefire 9")
            harness.truthy(printed[2]:find("no boss 9", 1, true), printed[2])
            printed = {}
            addon.SlashCommands.dungeon("reset ragefire")
            harness.truthy(printed[1]:find("reset wins and catches: true", 1, true), printed[1])
            harness.equal(addon.DungeonRun.Progress("ragefire").beaten, 0)
            addon.SlashCommands.dungeon("beat wailing 1")
            addon.AzeCaught.DungeonCatch("wailing", 1, "Me-R", 1794873600)
            harness.equal(addon.DungeonRun.PendingCatch("wailing", 1), false)
            addon.SlashCommands.dungeon("reset wailing catch")
            harness.equal(addon.DungeonRun.PendingCatch("wailing", 1), true, "only the catch was forgotten")
            -- the boss moves and their books
            printed = {}
            addon.SlashCommands.dungeon("moves ragefire")
            harness.equal(#printed, 4)
            harness.truthy(printed[1]:find("ragefire 1 Oggleflint: Headbutt (catalog, physical, power 40", 1, true), printed[1])
            printed = {}
            addon.SlashCommands.dungeon("book ragefire 2")
            harness.truthy(printed[1]:find("the book of Searing Claw: now 1 in the bags", 1, true), printed[1])
            harness.equal(addon.Items.Count(addon.Items.BookID(addon.DuelAbilities.BossSkill(11520).id)), 1, "the win (beat) gives none, the catch would")
        end)
        for key in pairs(globals) do rawset(_G, key, saved[key]) end
        assert(ok, failure)
    end,
}
