-- Where am I in relation to the Classic dungeons: inside one (instance map id), at its meeting stone (world position),
-- whether the stone can be used; the client reads behind it (hidden values) and the dev command /ggd dungeon.

local RAGEFIRE_STONE = { keys = { "ragefire" }, continent = 1, x = 1800, y = -4400, map = 1454 }
local DEADMINES_STONE = { keys = { "deadmines" }, continent = 0, x = -11000, y = 1500, map = 1436 }
local STONES = { RAGEFIRE_STONE, DEADMINES_STONE }

local function outside(x, y, continent, map)
    return { instance = { kind = "none" }, position = { x = x, y = y, continent = continent }, map = map, combat = false }
end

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

    ["dungeons: the nearest stone on my continent and map, its distance; at the stone within the range"] = function(harness)
        local Dungeons = harness.addon().Dungeons
        local stone, distance = Dungeons.NearestStone(outside(1810, -4400, 1, 1454), STONES)
        harness.equal(stone, RAGEFIRE_STONE)
        harness.equal(distance, 10)
        local place = Dungeons.Where(outside(1810, -4400, 1, 1454), STONES)
        harness.equal(place.stone, RAGEFIRE_STONE)
        place = Dungeons.Where(outside(1900, -4400, 1, 1454), STONES)
        harness.equal(place.stone, nil, "100 yd away")
        harness.equal(place.nearest, RAGEFIRE_STONE)
        harness.equal(place.distance, 100)
        place = Dungeons.Where(outside(1800 + Dungeons.STONE_RANGE, -4400, 1, 1454), STONES)
        harness.equal(place.stone, RAGEFIRE_STONE, "exactly at the range counts")
        -- the same world numbers on the other continent are not this stone
        harness.equal(Dungeons.NearestStone(outside(1800, -4400, 0, 1454), STONES), nil)
        -- another uiMap at the same spot (a floor above or below) is not this stone; an unknown map does not refuse
        harness.equal(Dungeons.NearestStone(outside(1800, -4400, 1, 85), STONES), nil)
        harness.equal(Dungeons.NearestStone(outside(1800, -4400, 1, nil), STONES), RAGEFIRE_STONE)
        harness.equal(next(Dungeons.Where(outside(1800, -4400, 1, 1454), {})), nil, "no stones known")
        harness.equal(Dungeons.NearestStone({ position = { x = "1", y = 2 } }, STONES), nil)
        harness.equal(Dungeons.NearestStone({}, STONES), nil)
        -- inside wins over any position
        local inside = Dungeons.Where({ instance = { kind = "party", id = 389 }, position = { x = 1800, y = -4400, continent = 1 } }, STONES)
        harness.equal(inside.inside, "ragefire")
        harness.equal(inside.stone, nil)
    end,

    ["dungeons: the stone can be used only outside, out of combat, with a position, near a stone"] = function(harness)
        local Dungeons = harness.addon().Dungeons
        local usable, stone = Dungeons.CanUseStone(outside(1805, -4400, 1, 1454), STONES)
        harness.equal(usable, true)
        harness.equal(stone, RAGEFIRE_STONE)
        local facts = outside(1805, -4400, 1, 1454)
        facts.combat = true
        harness.equal(select(2, Dungeons.CanUseStone(facts, STONES)), "combat")
        facts = outside(1805, -4400, 1, 1454)
        facts.instance = { kind = "party", id = 389 }
        harness.equal(select(2, Dungeons.CanUseStone(facts, STONES)), "instance")
        harness.equal(select(2, Dungeons.CanUseStone({ instance = { kind = "none" } }, STONES)), "position")
        harness.equal(select(2, Dungeons.CanUseStone(outside(0, 0, 1, 1454), STONES)), "far")
        harness.equal(select(2, Dungeons.CanUseStone(nil, STONES)), "position")
        harness.equal(select(2, Dungeons.CanUseStone(outside(1805, -4400, 1, 1454))), "far", "no shipped stone there")
    end,

    ["dungeons: the shipped stones: known keys, unique, and the recorded Blackrock Spire point is usable"] = function(harness)
        local Dungeons = harness.addon().Dungeons
        local known = {}
        for _, key in pairs(Dungeons.INSTANCES) do known[key] = true end
        for _, stone in ipairs(Dungeons.STONES) do
            harness.truthy(type(stone.continent) == "number" and type(stone.x) == "number" and type(stone.y) == "number")
            for _, key in ipairs(stone.keys) do harness.truthy(known[key], "a stone for an unknown dungeon: " .. tostring(key)) end
        end
        -- where the stone was recorded in game (Burning Steppes uiMap, the Blackrock Mountain stone)
        local usable, stone = Dungeons.CanUseStone(outside(-1186.4, -7960.8, 0, 1428))
        harness.equal(usable, true)
        harness.equal(stone.keys[1], "blackrockspire")
        harness.equal(select(2, Dungeons.CanUseStone(outside(-1186.4 + 40, -7960.8, 0, 1428))), "far")
    end,

    ["dungeons: a stone point from where I stand; bad keys and no position give none"] = function(harness)
        local Dungeons = harness.addon().Dungeons
        local point = Dungeons.StonePoint("ragefire", outside(1800.04, -4399.96, 1, 1454))
        harness.equal(point.keys[1], "ragefire")
        harness.equal(point.x, 1800)
        harness.equal(point.y, -4400)
        harness.equal(point.continent, 1)
        harness.equal(point.map, 1454)
        harness.equal(Dungeons.StonePoint("aq20", outside(1, 2, 1, 1)).keys[1], "aq20")
        harness.equal(Dungeons.StonePoint("Rage Fire", outside(1, 2, 1, 1)), nil)
        harness.equal(Dungeons.StonePoint("", outside(1, 2, 1, 1)), nil)
        harness.equal(Dungeons.StonePoint("ragefire", { instance = { kind = "none" } }), nil)
        -- a recorded point is found again as the stone
        harness.equal(Dungeons.Where(outside(1800, -4400, 1, 1454), { point }).stone, point)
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
            harness.equal(Dungeons.CanUseStone(facts, STONES), true)
            local zone, subzone = Api.ZoneTexts()
            harness.equal(zone, "Orgrimmar")
            harness.equal(subzone, nil, "a secret subzone reads nil")
            harness.equal(Api.DungeonEntrances(1454), nil, "no C_EncounterJournal on this stub")
            state.inside = true
            facts = Api.DungeonFacts()
            harness.equal(facts.position, nil, "no world position inside")
            harness.equal(Dungeons.Inside(facts), "ragefire")
            harness.equal(Api.InstanceInfo().name, "Ragefire Chasm")
            harness.equal(select(2, Dungeons.CanUseStone(facts, STONES)), "instance")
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

    ["dungeons: /ggd dungeon prints where I am, records a stone and probes hovered objects without errors"] = function(harness)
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
            harness.truthy(text:find("stone none known", 1, true) and text:find("usable false (far)", 1, true), text)
            printed = {}
            addon.SlashCommands.dungeon("stone Ragefire")
            harness.truthy(printed[1]:find("stone ragefire: continent 1 world 1805.0, -4400.0; uiMap 1454", 1, true), printed[1])
            local stoneLines = addon.AzeCaught.JournalLines(5, "dungeon.stone")
            harness.truthy(#stoneLines >= 1, "the stone is in the journal")
            printed = {}
            addon.SlashCommands.dungeon("stone")
            harness.truthy(printed[1]:find("no point", 1, true), printed[1])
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
            harness.truthy(printed[1]:find("dungeon [stone", 1, true), printed[1])
        end)
        for key in pairs(globals) do rawset(_G, key, saved[key]) end
        assert(ok, failure)
    end,
}
