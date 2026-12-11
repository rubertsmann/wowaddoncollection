-- The dungeon boss ring: its layout for every dungeon size (nothing overlaps, everything inside the frame), the boss
-- states from the progress, the tooltip texts, and UI/DungeonRing.lua on fake frames (open, click, close).

local function fakeFrame()
    local frame = { scripts = {}, events = {}, shown = true, alpha = 1 }
    return setmetatable(frame, { __index = function(_, key)
        if key == "SetScript" then return function(self, name, handler) self.scripts[name] = handler end end
        if key == "RegisterEvent" then return function(self, name) self.events[name] = true end end
        if key == "Show" then return function(self) self.shown = true end end
        if key == "Hide" then return function(self)
            local was = self.shown
            self.shown = false
            if was and self.scripts.OnHide then self.scripts.OnHide(self) end
        end end
        if key == "IsShown" then return function(self) return self.shown end end
        if key == "SetAlpha" then return function(self, alpha) self.alpha = alpha end end
        if key == "SetPoint" then return function(self, point, relative, relativePoint, x, y) self.point = { point, relative, relativePoint, x, y } end end
        if key == "CreateTexture" or key == "CreateFontString" then return function() return fakeFrame() end end
        return function() end
    end })
end

-- loads UI/DungeonRing.lua on fake frames; the test steers combat, the dungeon and the progress
local function withRing(harness, body)
    local addon = harness.addon()
    addon.FRAME_PREFIX = "GuildGames"
    local printed, frames, tween = {}, {}, {}
    local client = { combat = false, facts = { instance = { kind = "party", id = 389 } } }
    addon.Print = function(text) printed[#printed + 1] = tostring(text) end
    addon.Api = { InCombat = function() return client.combat end, DungeonFacts = function() return client.facts end }
    addon.PetView = {
        Shape = function() return fakeFrame() end,
        Portrait = function() return { frame = fakeFrame(), ring = fakeFrame(), view = { shown = nil, frame = fakeFrame() } } end,
    }
    addon.ModelView = { PAW_ICON = "paw", TypeIcon = function() return "type" end, SetFallbackIcon = function() end,
        Show = function(view, creature) view.shown = creature end }
    addon.Animate = { Pulse = function() end, Burst = function() end,
        Tween = function(key, duration, onStep) tween.key, tween.duration, tween.onStep = key, duration, onStep end,
        FinishTween = function(key) if tween.key == key then tween.onStep(tween.duration); tween.key = nil end end }
    addon.UIHelpers = { MakeRound = function() end }
    addon.DungeonBubble = { ICON = "icon" }
    addon.DungeonDialogue = { Open = function(key, index) printed[#printed + 1] = ("dialogue %s %d"):format(key, index) end }
    addon.DungeonCatch = { Open = function(key, index) printed[#printed + 1] = ("catch %s %d"):format(key, index) end }
    local globals = {
        CreateFrame = function() local frame = fakeFrame(); frames[#frames + 1] = frame; return frame end,
        UIParent = fakeFrame(), UISpecialFrames = {}, GameTooltip = false,
    }
    local saved = {}
    for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
    local ok, failure = pcall(function()
        assert(loadfile("UI/DungeonRing.lua"))("GuildGames", addon)
        local listener = frames[1]
        local function fire(gameEvent) listener.scripts.OnEvent(listener, gameEvent) end
        body(addon, client, fire, printed, tween, frames)
    end)
    for key in pairs(globals) do rawset(_G, key, saved[key]) end
    assert(ok, failure)
end

return {
    ["dungeon ring: for 1 to 19 bosses nothing overlaps and everything stays inside the frame"] = function(harness)
        local Model = harness.addon().Model
        for count = 1, 25 do
            local layout = Model.DungeonRingLayout(count)
            local label = count .. " bosses"
            local outline = layout.size + 4
            harness.equal(#layout.slots, count, label)
            harness.equal(layout.width, layout.height, label)
            for index, slot in ipairs(layout.slots) do
                harness.truthy(slot.x - outline / 2 >= 4 and slot.x + outline / 2 <= layout.width - 4, label .. " slot " .. index .. " inside (x)")
                harness.truthy(slot.y - outline / 2 >= 4 and slot.y + outline / 2 <= layout.height - 4, label .. " slot " .. index .. " inside (y)")
                for other = index + 1, count do
                    local distance = math.sqrt((slot.x - layout.slots[other].x) ^ 2 + (slot.y - layout.slots[other].y) ^ 2)
                    harness.truthy(distance >= outline + 2, label .. ": " .. index .. " and " .. other .. " apart")
                end
                -- the glow (22 px larger than the portrait) stays inside the frame too
                harness.truthy(slot.y - (layout.size + 22) / 2 >= 0 and slot.x - (layout.size + 22) / 2 >= 0, label .. " glow inside")
            end
            -- the centre texts and emblem lie within the ring and clear of every portrait
            local inner = layout.radius - outline / 2 - 2
            for _, name in ipairs({ "emblem", "title", "progress" }) do
                local rect = layout[name]
                for _, corner in ipairs({ { rect.left, rect.top }, { rect.right, rect.top }, { rect.left, rect.bottom }, { rect.right, rect.bottom } }) do
                    local distance = math.sqrt((corner[1] - layout.cx) ^ 2 + (corner[2] - layout.cy) ^ 2)
                    harness.truthy(distance <= inner, label .. " " .. name .. " inside the ring")
                end
            end
            harness.truthy(layout.emblem.bottom + 2 <= layout.title.top and layout.title.bottom + 2 <= layout.progress.top, label .. " centre stack")
            -- the first boss stands at the top, the next ones follow clockwise
            harness.truthy(math.abs(layout.slots[1].x - layout.cx) < 1e-9 and layout.slots[1].y < layout.cy, label .. " first at the top")
            if count > 1 then harness.truthy(layout.slots[2].x > layout.cx, label .. " clockwise") end
        end
        harness.truthy(Model.DungeonRingLayout(19).width <= 560, "Blackrock Depths fits a small screen")
    end,

    ["dungeon ring: the beaten bosses, then one next, then locked; the progress is clamped"] = function(harness)
        local Model = harness.addon().Model
        harness.equal(table.concat(Model.DungeonRingStates(4, 0), ","), "next,locked,locked,locked")
        harness.equal(table.concat(Model.DungeonRingStates(4, 2), ","), "beaten,beaten,next,locked")
        harness.equal(table.concat(Model.DungeonRingStates(4, 4), ","), "beaten,beaten,beaten,beaten")
        harness.equal(table.concat(Model.DungeonRingStates(3, 9), ","), "beaten,beaten,beaten")
        harness.equal(table.concat(Model.DungeonRingStates(2, -1), ","), "next,locked")
        harness.equal(table.concat(Model.DungeonRingStates(2, "x"), ","), "next,locked")
        harness.equal(table.concat(Model.DungeonRingStates(4, 2, { true, nil, true }), ","), "catch,beaten,next,locked",
            "a pending catch only on a beaten boss")
    end,

    ["dungeon ring: the boss tooltip names level, rank and state in English and German"] = function(harness)
        local addon = harness.addon()
        local Model, bosses = addon.Model, addon.Dungeons.Bosses("ragefire")
        local title, lines = Model.DungeonRingBossLines(bosses[1], "next", { locale = "enUS" })
        harness.equal(title, "Oggleflint")
        harness.equal(lines[1].text, "Level 16 · Elite")
        harness.equal(lines[2].text, "Next. Click: challenge.")
        _, lines = Model.DungeonRingBossLines(bosses[2], "locked", { previous = bosses[1], locale = "enUS" })
        harness.equal(lines[2].text, "Locked: beat Oggleflint first.")
        _, lines = Model.DungeonRingBossLines(bosses[1], "beaten", { day = "2026-12-11", locale = "enUS" })
        harness.equal(lines[2].text, "Beaten on 2026-12-11.")
        _, lines = Model.DungeonRingBossLines(bosses[1], "beaten", {})
        harness.equal(lines[2].text, "Beaten.")
        _, lines = Model.DungeonRingBossLines(bosses[1], "catch", {})
        harness.equal(lines[2].text, "Beaten, not caught yet. Click: catch.")
        addon.Locale.SetInterfaceLanguage("deDE")
        title, lines = Model.DungeonRingBossLines(bosses[2], "locked", { previous = bosses[1], locale = "deDE" })
        harness.equal(lines[1].text, "Stufe 16 · Elite")
        harness.equal(lines[2].text, "Gesperrt: besiege zuerst Flintauge.")
        harness.truthy(title ~= "", "a German title")
    end,

    ["dungeon ring: opens with the bosses flying in, only the next one answers a click, combat and a dungeon change close it"] = function(harness)
        withRing(harness, function(addon, client, fire, printed, tween, frames)
            local Ring = addon.DungeonRing
            Ring.Toggle("ragefire")
            harness.equal(Ring.Key(), "ragefire", "open")
            harness.equal(tween.key, "dungeonRing.fly", "the fly-in runs")
            harness.truthy(tween.duration > addon.Model.DUNGEON_RING_FLY, "one after another")
            -- made on the first open: the catcher, the ring, then per boss its button and its cover
            local catcher, ring = frames[2], frames[3]
            local function button(index) return frames[4 + (index - 1) * 2] end
            local layout = addon.Model.DungeonRingLayout(4)
            tween.onStep(0)
            harness.equal(button(1).alpha, 0, "every portrait starts hidden in the centre")
            harness.equal(button(1).point[4], layout.cx)
            tween.onStep(addon.Model.DUNGEON_RING_FLY)
            harness.equal(button(1).alpha, 1, "the first one has landed")
            harness.truthy(button(4).alpha < 1, "the last one is still flying")
            tween.onStep(tween.duration)
            for index = 1, 4 do
                harness.equal(button(index).alpha, 1)
                harness.truthy(math.abs(button(index).point[4] - layout.slots[index].x) < 1e-9, "slot " .. index .. " x")
                harness.truthy(math.abs(-button(index).point[5] - layout.slots[index].y) < 1e-9, "slot " .. index .. " y")
            end
            -- a locked boss ignores the click, the next one opens its dialogue
            button(2).scripts.OnClick(button(2))
            harness.equal(#printed, 0, "a locked boss")
            button(1).scripts.OnClick(button(1))
            harness.equal(printed[1], "dialogue ragefire 1")
            -- with progress: two beaten (the second waits to be caught), the third is next
            local progress, pendingCatch = addon.DungeonRun.Progress, addon.DungeonRun.PendingCatch
            addon.DungeonRun.Progress = function() return { beaten = 2, at = { 1, 2 } } end
            addon.DungeonRun.PendingCatch = function(_, index) return index == 2 end
            Ring.Close("test"); Ring.Open("ragefire")
            button(1).scripts.OnClick(button(1))
            harness.equal(#printed, 1, "a beaten and caught boss ignores the click")
            button(3).scripts.OnClick(button(3))
            harness.equal(printed[2], "dialogue ragefire 3")
            Ring.Open("ragefire")
            button(2).scripts.OnClick(button(2))
            harness.equal(printed[3], "catch ragefire 2", "a boss to catch opens the catch window")
            harness.equal(Ring.Key(), nil, "and the ring closes")
            addon.DungeonRun.Progress, addon.DungeonRun.PendingCatch = progress, pendingCatch
            -- Escape hides the ring (the client), a click on the dimmed screen closes it
            ring:Hide()
            harness.equal(Ring.Key(), nil, "Escape closes it")
            harness.equal(catcher.shown, false, "and the dimmed screen")
            Ring.Open("ragefire")
            catcher.scripts.OnClick(catcher)
            harness.equal(Ring.Key(), nil, "a click outside closes it")
            harness.equal(ring.shown, false)
            Ring.Open("ragefire")
            Ring.Toggle("ragefire")
            harness.equal(Ring.Key(), nil, "the bubble's second click closes it")
            harness.equal(tween.key, nil, "no tween left after the close")

            Ring.Open("ragefire")
            client.combat = true
            fire("PLAYER_REGEN_DISABLED")
            harness.equal(Ring.Key(), nil, "combat closes it")
            Ring.Open("ragefire")
            harness.equal(Ring.Key(), nil, "it does not open in combat")
            client.combat = false
            Ring.Open("ragefire")
            fire("ZONE_CHANGED_NEW_AREA")
            harness.equal(Ring.Key(), "ragefire", "still in the same dungeon")
            client.facts = { instance = { kind = "none" } }
            fire("PLAYER_ENTERING_WORLD")
            harness.equal(Ring.Key(), nil, "leaving the dungeon closes it")
            Ring.Open("nowhere")
            harness.equal(Ring.Key(), nil, "no ring for a dungeon without bosses")
            harness.equal(#printed, 3, "no more chat lines")
        end)
    end,
}
