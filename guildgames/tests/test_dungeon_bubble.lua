-- The dungeon bubble: which dungeon shows one, its saved spot (kept on the screen), the tooltip and chat texts, and
-- UI/DungeonBubble.lua on fake frames: shown inside, hidden outside and in combat, back after combat, the drag saved.

-- a fake frame or texture: records scripts, events, points and its shown state; every other method does nothing
local function fakeFrame(log)
    local frame = { scripts = {}, events = {}, shown = true, left = 0, top = 0 }
    return setmetatable(frame, { __index = function(_, key)
        if key == "SetScript" then return function(self, name, handler) self.scripts[name] = handler end end
        if key == "RegisterEvent" then return function(self, name) self.events[name] = true end end
        if key == "Show" then return function(self) self.shown = true end end
        if key == "Hide" then return function(self) self.shown = false end end
        if key == "IsShown" then return function(self) return self.shown end end
        if key == "SetPoint" then return function(self, point, _, relative, x, y) self.point = { point, relative, x, y } end end
        if key == "GetLeft" then return function(self) return self.left end end
        if key == "GetTop" then return function(self) return self.top end end
        if key == "CreateTexture" or key == "CreateMaskTexture" then return function() return fakeFrame(log) end end
        if key == "StartMoving" then return function() log.moving = true end end
        return function() end
    end })
end

local function inside(id, combat)
    return { instance = { kind = "party", id = id }, combat = combat or false }
end

-- loads UI/DungeonBubble.lua on fake frames; `facts` and `combat` steer what the client reports
local function withBubble(harness, body)
    local addon = harness.addon()
    addon.db = addon.Store.db
    addon.FRAME_PREFIX = "GuildGames"
    local log, printed, frames = {}, {}, {}
    local client = { facts = { instance = { kind = "none" } }, combat = false }
    addon.Print = function(text) printed[#printed + 1] = tostring(text) end
    addon.Api = { DungeonFacts = function() return client.facts end, InCombat = function() return client.combat end }
    addon.PetView = { Shape = function() return fakeFrame(log) end }
    addon.Animate = { Pulse = function() end, FadeIn = function() end }
    addon.UIHelpers = { Settings = function() return addon.db.ui end, MakeRound = function() end }
    local globals = {
        CreateFrame = function() local frame = fakeFrame(log); frames[#frames + 1] = frame; return frame end,
        UIParent = { GetWidth = function() return 1000 end, GetHeight = function() return 800 end },
        C_Timer = { After = function(_, callback) callback() end }, GameTooltip = false,
        IsControlKeyDown = function() return client.control end,
    }
    local saved = {}
    for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
    local ok, failure = pcall(function()
        assert(loadfile("UI/DungeonBubble.lua"))("GuildGames", addon)
        local listener = frames[1]
        local function fire(gameEvent) listener.scripts.OnEvent(listener, gameEvent) end
        body(addon, client, fire, printed, frames)
    end)
    for key in pairs(globals) do rawset(_G, key, saved[key]) end
    assert(ok, failure)
end

return {
    ["dungeon bubble: only inside a dungeon with shipped bosses; raids without data and the open world show none"] = function(harness)
        local Dungeons = harness.addon().Dungeons
        harness.equal(Dungeons.BubbleDungeon(inside(229)), "blackrockspire")
        harness.equal(Dungeons.BubbleDungeon(inside(389)), "ragefire")
        harness.equal(Dungeons.BubbleDungeon({ instance = { kind = "raid", id = 409 } }), nil, "Molten Core has no data")
        harness.equal(Dungeons.BubbleDungeon(inside(9999)), nil, "an unknown instance")
        harness.equal(Dungeons.BubbleDungeon({ instance = { kind = "none" } }), nil)
        harness.equal(Dungeons.BubbleDungeon(nil), nil)
    end,

    ["dungeon bubble: the saved spot is cleaned and kept on the screen; the default is the lower middle"] = function(harness)
        local Model = harness.addon().Model
        local size = Model.DUNGEON_BUBBLE_SIZE
        local left, top = Model.DungeonBubbleSpot(Model.DungeonBubbleSettings(nil), size, 1000, 800)
        harness.equal(left, (1000 - size) / 2)
        harness.equal(top, Model.DUNGEON_BUBBLE_TOP)
        harness.equal(next(Model.DungeonBubbleSettings({ left = "1", top = 2 })), nil, "a text spot is dropped")
        harness.equal(next(Model.DungeonBubbleSettings({ left = 0 / 0, top = 2 })), nil, "NaN is dropped")
        local clean = Model.DungeonBubbleSettings({ left = 5000, top = -300, extra = true })
        harness.equal(clean.extra, nil)
        left, top = Model.DungeonBubbleSpot(clean, size, 1000, 800)
        harness.equal(left, 1000 - size, "dragged off the right edge")
        harness.equal(top, size, "dragged below the bottom")
    end,

    ["dungeon bubble: the tooltip names the dungeon and its boss count; the chat list keeps the fighting order"] = function(harness)
        local addon = harness.addon()
        local title, lines = addon.Model.DungeonBubbleLines("ragefire", "enUS")
        harness.equal(title, "Ragefire Chasm")
        harness.equal(lines[1].text, "4 bosses, fought in order")
        local list = addon.Model.DungeonBossListText("ragefire", "enUS")
        harness.equal(list, "Ragefire Chasm: 1. Oggleflint, 2. Taragaman the Hungerer, 3. Jergosh the Invoker, 4. Bazzalan")
        addon.Locale.SetInterfaceLanguage("deDE")
        title, lines = addon.Model.DungeonBubbleLines("blackrockspire", "deDE")
        harness.equal(title, "Blackrockspitze")
        harness.equal(lines[1].text, "14 Bosse, der Reihe nach")
    end,

    ["dungeon bubble: shown inside, hidden in combat and outside, the drag saved, a click lists the bosses in chat"] = function(harness)
        withBubble(harness, function(addon, client, fire, printed, frames)
            harness.equal(addon.DungeonBubble.Key(), nil, "nothing before an event")
            client.facts = inside(389)
            fire("PLAYER_ENTERING_WORLD")
            harness.equal(addon.DungeonBubble.Key(), "ragefire", "shown after the loading screen")
            fire("PLAYER_REGEN_DISABLED")
            harness.equal(addon.DungeonBubble.Key(), nil, "hidden when combat starts")
            fire("ZONE_CHANGED_NEW_AREA")
            harness.equal(addon.DungeonBubble.Key(), "ragefire", "the lockdown flag is off: shown again")
            client.combat = true
            fire("ZONE_CHANGED_NEW_AREA")
            harness.equal(addon.DungeonBubble.Key(), nil, "in combat by the client's flag")
            client.combat = false
            fire("PLAYER_REGEN_ENABLED")
            harness.equal(addon.DungeonBubble.Key(), "ragefire", "back after combat")
            -- the bubble is the second frame made (the listener is the first): a drag off the screen is saved kept on it
            local frame = frames[2]
            frame.left, frame.top = 5000, -40
            frame.scripts.OnDragStop(frame)
            local spot = addon.db.ui.dungeonBubble
            harness.equal(spot.left, 1000 - addon.Model.DUNGEON_BUBBLE_SIZE)
            harness.equal(spot.top, addon.Model.DUNGEON_BUBBLE_SIZE)
            frame.scripts.OnClick(frame)
            harness.truthy(printed[#printed]:find("1. Oggleflint, 2. Taragaman the Hungerer", 1, true), printed[#printed])
            -- Ctrl-click hides it for this visit: combat's end keeps it hidden, entering again brings it back
            client.control = true
            frame.scripts.OnClick(frame)
            client.control = false
            harness.equal(addon.DungeonBubble.Key(), nil, "hidden by a Ctrl-click")
            fire("PLAYER_REGEN_ENABLED")
            harness.equal(addon.DungeonBubble.Key(), nil, "still hidden in the same dungeon")
            client.facts = { instance = { kind = "none" } }
            fire("PLAYER_ENTERING_WORLD")
            client.facts = inside(389)
            fire("PLAYER_ENTERING_WORLD")
            harness.equal(addon.DungeonBubble.Key(), "ragefire", "back on the next visit")
            client.facts = { instance = { kind = "none" } }
            fire("PLAYER_ENTERING_WORLD")
            harness.equal(addon.DungeonBubble.Key(), nil, "hidden outside")
            fire("PLAYER_REGEN_ENABLED")
            harness.equal(addon.DungeonBubble.Key(), nil, "still hidden outside after combat")
        end)
    end,
}
