-- The dungeon browser: the entries with their results (and broken stored progress), the map layout (nothing overlaps,
-- every ring fits), the bounded pan, where it starts, the tooltip texts, and UI/DungeonBrowser.lua on fake frames: a
-- click opens one ring at a time, a drag only pans, and nothing in it starts a dialogue, a duel or a catch.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

local function entryOf(entries, key)
    for index, entry in ipairs(entries) do
        if entry.key == key then return entry, index end
    end
end

local function overlaps(a, b, gap)
    return a.left < b.right + gap and b.left < a.right + gap and a.top < b.bottom + gap and b.top < a.bottom + gap
end

local function fakeFrame()
    local frame = { scripts = {}, events = {}, shown = true, alpha = 1 }
    return setmetatable(frame, { __index = function(_, key)
        if key == "SetScript" then return function(self, name, handler) self.scripts[name] = handler end end
        if key == "HookScript" then return function(self, name, handler) self.scripts[name] = handler end end
        if key == "RegisterEvent" then return function(self, name) self.events[name] = true end end
        if key == "Show" then return function(self) self.shown = true end end
        if key == "Hide" then return function(self)
            local was = self.shown
            self.shown = false
            if was and self.scripts.OnHide then self.scripts.OnHide(self) end
        end end
        if key == "IsShown" then return function(self) return self.shown end end
        if key == "SetAlpha" then return function(self, alpha) self.alpha = alpha end end
        if key == "SetText" then return function(self, text) self.text = text end end
        if key == "GetWidth" then return function(self) return rawget(self, "width") end end
        if key == "GetHeight" then return function(self) return rawget(self, "height") end end
        if key == "SetPoint" then return function(self, point, relative, relativePoint, x, y) self.point = { point, relative, relativePoint, x, y } end end
        if key == "CreateTexture" or key == "CreateFontString" then return function() return fakeFrame() end end
        return function() end
    end })
end

-- loads UI/DungeonRing.lua and UI/DungeonBrowser.lua on fake frames; the test steers the cursor and combat
local function withBrowser(harness, body)
    local addon = fresh(harness)
    addon.FRAME_PREFIX = "GuildGames"
    local calls, frames, tweens = {}, {}, {}
    local client = { combat = false, facts = { instance = { kind = "none" } }, level = 30, cursor = { 0, 0 } }
    addon.Api = { InCombat = function() return client.combat end, DungeonFacts = function() return client.facts end,
        PlayerLevel = function() return client.level end }
    addon.PetView = {
        Shape = function() return fakeFrame() end,
        Portrait = function() return { frame = fakeFrame(), ring = fakeFrame(), view = { frame = fakeFrame() } } end,
    }
    addon.ModelView = { PAW_ICON = "paw", TypeIcon = function() return "type" end, SetFallbackIcon = function() end,
        Show = function(view, creature) view.shown = creature end }
    addon.Animate = { Pulse = function() end, Burst = function() end,
        Tween = function(key, duration, onStep) tweens[key] = { duration = duration, onStep = onStep } end,
        FinishTween = function(key)
            local tween = tweens[key]
            tweens[key] = nil
            if tween then tween.onStep(tween.duration) end
        end }
    addon.UIHelpers = { MakeRound = function() end, SetTextureOr = function() end }
    addon.UI = { Widgets = { CreateIconButton = function(_, _, _, _, onClick) local button = fakeFrame(); button.onClick = onClick; return button end } }
    addon.DungeonBubble = { ICON = "icon" }
    -- anything that would start something records it: the browser must never reach these
    addon.DungeonDialogue = { Open = function(...) calls[#calls + 1] = { "dialogue", ... } end }
    addon.DungeonCatch = { Open = function(...) calls[#calls + 1] = { "catch", ... } end }
    addon.NpcDuels = setmetatable({}, { __index = function(_, name) return function() calls[#calls + 1] = { "npcDuels." .. name } end end })
    local globals = {
        CreateFrame = function() local frame = fakeFrame(); frames[#frames + 1] = frame; return frame end,
        UIParent = fakeFrame(), UISpecialFrames = {}, GameTooltip = false,
        GetCursorPosition = function() return client.cursor[1], client.cursor[2] end,
    }
    local saved = {}
    for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
    local ok, failure = pcall(function()
        assert(loadfile("UI/DungeonRing.lua"))("GuildGames", addon)
        assert(loadfile("UI/DungeonBrowser.lua"))("GuildGames", addon)
        body(addon, client, calls, frames, tweens)
    end)
    for key in pairs(globals) do rawset(_G, key, saved[key]) end
    assert(ok, failure)
end

return {
    ["dungeon browser: every dungeon by level, the raids last and locked, results from the stored progress"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local entries = Model.DungeonBrowserEntries("enUS")
        harness.equal(#entries, #addon.Dungeons.List() + #addon.Dungeons.RAIDS, "every dungeon and raid once")
        for index = 2, #entries do
            if not entries[index].raid then
                harness.truthy(not entries[index - 1].raid, "raids come last")
                harness.truthy(entries[index - 1].lo <= entries[index].lo, "by level: " .. entries[index].key)
            end
        end
        local raid = entryOf(entries, "moltencore")
        harness.equal(raid.raid, true); harness.equal(raid.total, 0); harness.equal(raid.name, "Molten Core")
        local maraudon = entryOf(entries, "maraudon")
        harness.equal(maraudon.total, 8); harness.equal(maraudon.beaten, 0); harness.equal(maraudon.confirmed, false)
        harness.equal(entryOf(entries, "ragefire").confirmed, true, "389 was read in game")
        harness.equal(entryOf(Model.DungeonBrowserEntries("deDE"), "moltencore").name, "Geschmolzener Kern")

        -- two beaten, the second still to catch
        local bosses = addon.Dungeons.Bosses("ragefire")
        addon.AzeCaught.State().dungeons = { ragefire = { beaten = { [bosses[1].npc] = NOW, [bosses[2].npc] = NOW + 60 },
            got = { [bosses[1].npc] = NOW + 5 } } }
        local ragefire = entryOf(Model.DungeonBrowserEntries("enUS"), "ragefire")
        harness.equal(ragefire.beaten, 2); harness.equal(ragefire.caught, 1); harness.equal(ragefire.pending, 1)
        harness.equal(ragefire.complete, false)
        harness.equal(addon.DungeonRun.Caught("ragefire")[bosses[1].npc], NOW + 5)
        -- every boss beaten and caught
        local all = { beaten = {}, got = {} }
        for _, boss in ipairs(bosses) do all.beaten[boss.npc], all.got[boss.npc] = NOW, NOW end
        addon.AzeCaught.State().dungeons = { ragefire = all }
        ragefire = entryOf(Model.DungeonBrowserEntries("enUS"), "ragefire")
        harness.equal(ragefire.complete, true); harness.equal(ragefire.caught, #bosses)
        local summary = Model.DungeonBrowserSummary(Model.DungeonBrowserEntries("enUS"))
        harness.equal(summary.beaten, #bosses); harness.equal(summary.caught, #bosses)
        harness.truthy(summary.total >= 150, "every shipped boss counted")
    end,

    ["dungeon browser: broken or stale stored progress counts as nothing"] = function(harness)
        local addon = fresh(harness)
        addon.AzeCaught.State().dungeons = { ragefire = "x", deadmines = { beaten = { [999999] = NOW, foo = "bar" }, got = 7 },
            wailing = { beaten = "y" }, gone = { beaten = { [1] = NOW } } }
        local entries = addon.Model.DungeonBrowserEntries("enUS")
        for _, key in ipairs({ "ragefire", "deadmines", "wailing" }) do
            local entry = entryOf(entries, key)
            harness.equal(entry.beaten, 0, key); harness.equal(entry.caught, 0, key); harness.equal(entry.pending, 0, key)
        end
        harness.equal(next(addon.DungeonRun.Caught("deadmines")), nil)
        harness.equal(next(addon.DungeonRun.Caught("ragefire")), nil)
        harness.equal(entryOf(entries, "gone"), nil, "an unknown stored key is not a dungeon")
    end,

    ["dungeon browser: icons, names and counts never touch, every ring opened on its icon stays on the map"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local function check(entries, label)
            local layout = Model.DungeonBrowserLayout(entries)
            harness.equal(#layout.cells, #entries, label)
            local rects = {}
            for index, cell in ipairs(layout.cells) do
                for _, name in ipairs({ "crown", "icon", "name", "count" }) do
                    local rect = cell[name]
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                        label .. " " .. index .. " " .. name .. " inside")
                    rects[#rects + 1] = { rect = rect, label = index .. " " .. name }
                end
                harness.truthy(cell.crown.bottom + 2 <= cell.icon.top and cell.icon.bottom + 2 <= cell.name.top
                    and cell.name.bottom + 2 <= cell.count.top, label .. " " .. index .. " stack")
                local total = entries[index].total
                if total > 0 then
                    local ring = Model.DungeonRingLayout(total)
                    harness.truthy(cell.cx - ring.width / 2 >= 0 and cell.cx + ring.width / 2 <= layout.width
                        and cell.cy - ring.height / 2 >= 0 and cell.cy + ring.height / 2 <= layout.height, label .. " ring " .. index .. " fits")
                end
            end
            for a = 1, #rects do
                for b = a + 1, #rects do
                    harness.truthy(not overlaps(rects[a].rect, rects[b].rect, 2), label .. ": " .. rects[a].label .. " / " .. rects[b].label)
                end
            end
            return layout
        end
        local entries = Model.DungeonBrowserEntries("enUS")
        local layout = check(entries, "all")
        -- a winding path: the second row runs right to left
        local columns = Model.DUNGEON_BROWSER_COLUMNS
        harness.truthy(layout.cells[columns + 1].cx > layout.cells[columns + 2].cx, "the second row goes back")
        harness.equal(layout.cells[columns + 1].cx, layout.cells[columns].cx, "below the row's last")
        check({ entries[1] }, "one")
        check({ (entryOf(entries, "moltencore")) }, "only a raid")
        -- the longest German names fit their box by truncation, never by growing it
        check(Model.DungeonBrowserEntries("deDE"), "deDE")
    end,

    ["dungeon browser: the pan stays inside the map, a small map is centred, a drag past the edge gives a little"] = function(harness)
        local Model = fresh(harness).Model
        local layout = { width = 1400, height = 860, cells = { { cx = 257, cy = 257 }, { cx = 1143, cy = 603 } } }
        local x, y = Model.DungeonBrowserClamp(-500, 9999, layout, 1000, 600)
        harness.equal(x, 0); harness.equal(y, 260)
        x, y = Model.DungeonBrowserClamp(9999, -3, layout, 1000, 600)
        harness.equal(x, 400); harness.equal(y, 0)
        x, y = Model.DungeonBrowserClamp(50, 50, layout, 2000, 1000)
        harness.equal(x, -300, "a map narrower than the view is centred"); harness.equal(y, -70)
        x, y = Model.DungeonBrowserClamp("x", nil, layout, 1000, 600)
        harness.equal(x, 0); harness.equal(y, 0)
        harness.equal(Model.DungeonBrowserRubber(50, 0, 400), 50)
        harness.equal(Model.DungeonBrowserRubber(-30, 0, 400), -10, "a third of the excess")
        harness.equal(Model.DungeonBrowserRubber(-3000, 0, 400), -Model.DUNGEON_BROWSER_OVERSHOOT, "at most the overshoot")
        harness.equal(Model.DungeonBrowserRubber(430, 0, 400), 410)
        x, y = Model.DungeonBrowserFocus(layout, 1, 1000, 600)
        harness.equal(x, 0); harness.equal(y, 0)
        x, y = Model.DungeonBrowserFocus(layout, 2, 1000, 600)
        harness.equal(x, 400); harness.equal(y, 260)
    end,

    ["dungeon browser: the open ring hides the icons under its disc, a click on the disc keeps it open"] = function(harness)
        local Model = fresh(harness).Model
        local entries = Model.DungeonBrowserEntries("enUS")
        local layout = Model.DungeonBrowserLayout(entries)
        local _, open = entryOf(entries, "blackrockdepths")
        local total = entries[open].total
        local covered = Model.DungeonBrowserCovered(layout, open, total)
        harness.equal(covered[open], nil, "its own icon stays")
        local disc = Model.DungeonBrowserDisc(total)
        local hidden = 0
        for index, cell in ipairs(layout.cells) do
            local distance = math.sqrt((cell.cx - layout.cells[open].cx) ^ 2 + (cell.cy - layout.cells[open].cy) ^ 2)
            if index ~= open then
                harness.equal(covered[index] == true, distance < disc + Model.DUNGEON_BROWSER_ICON / 2 + 2, "cell " .. index)
                if covered[index] then hidden = hidden + 1 end
            end
        end
        harness.truthy(hidden > 0 and hidden < #entries - 1, "some neighbours hide, the far ones stay clickable")
        local centre = layout.cells[open]
        harness.equal(Model.DungeonBrowserOnDisc(layout, open, total, centre.cx + disc - 1, centre.cy), true)
        harness.equal(Model.DungeonBrowserOnDisc(layout, open, total, centre.cx + disc + 1, centre.cy), false)
        harness.equal(Model.DungeonBrowserOnDisc(layout, 99, total, 0, 0), false)
        harness.equal(Model.DungeonBrowserOnDisc(layout, open, total, nil, 0), false)
        harness.equal(next(Model.DungeonBrowserCovered(layout, 99, total)), nil)
    end,

    ["dungeon browser: starts at the dungeon I am inside (its ring opens), else at my level"] = function(harness)
        local Model = fresh(harness).Model
        local entries = Model.DungeonBrowserEntries("enUS")
        local index, open = Model.DungeonBrowserStart(entries, "maraudon", 10)
        harness.equal(entries[index].key, "maraudon"); harness.equal(open, true)
        index, open = Model.DungeonBrowserStart(entries, nil, 49)
        harness.truthy(entries[index].lo <= 49 and 49 <= entries[index].hi, "a dungeon of my level"); harness.equal(open, false)
        index = Model.DungeonBrowserStart(entries, "moltencore", 60)
        harness.equal(entries[index].raid, nil, "never a raid")
        index = Model.DungeonBrowserStart(entries, nil, 1)
        harness.equal(index, 1, "below every range: the first")
        index = Model.DungeonBrowserStart(entries, nil, "x")
        harness.equal(index, 1)
    end,

    ["dungeon browser: the icon and boss tooltips say the results, and never 'Click' on a boss"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local entries = Model.DungeonBrowserEntries("enUS")
        local title, lines = Model.DungeonBrowserIconLines(entryOf(entries, "maraudon"))
        harness.equal(title, "Maraudon")
        harness.equal(lines[1].text, "Level 47-51")
        harness.equal(lines[2].text, "Bosses beaten: 0/8")
        harness.equal(lines[3].text, "Bosses caught: 0/8")
        harness.equal(lines[4].text, "Not checked in game yet.")
        _, lines = Model.DungeonBrowserIconLines(entryOf(entries, "naxxramas"))
        harness.equal(lines[1].text, "Level 60"); harness.equal(lines[2].text, "Not supported yet."); harness.equal(#lines, 2)

        local bosses = addon.Dungeons.Bosses("ragefire")
        for _, state in ipairs({ "beaten", "catch", "next", "locked" }) do
            local _, bossLines = Model.DungeonRingBossLines(bosses[2], state, { browse = true, previous = bosses[1], locale = "enUS",
                day = "2026-12-11", caughtDay = "2026-12-12", move = "Taragaman's Cataclysm" })
            for _, line in ipairs(bossLines) do harness.truthy(not line.text:find("Click"), state .. ": " .. line.text) end
            harness.equal(bossLines[2].text, "Boss move: Taragaman's Cataclysm", state)
        end
        local _, bossLines = Model.DungeonRingBossLines(bosses[1], "beaten", { browse = true, day = "2026-12-11", caughtDay = "2026-12-12" })
        harness.equal(bossLines[2].text, "Beaten on 2026-12-11."); harness.equal(bossLines[3].text, "Caught on 2026-12-12.")
        _, bossLines = Model.DungeonRingBossLines(bosses[1], "catch", { browse = true })
        harness.equal(bossLines[3].text, "Not caught yet: catch it in the dungeon.")
        addon.Locale.SetInterfaceLanguage("deDE")
        _, bossLines = Model.DungeonRingBossLines(bosses[1], "next", { browse = true })
        harness.equal(bossLines[2].text, "Als Nächstes zu besiegen.")
    end,

    ["dungeon browser: a click opens one ring at a time, a drag only pans, nothing starts a fight or a catch"] = function(harness)
        withBrowser(harness, function(addon, client, calls, frames, tweens)
            local Browser = addon.DungeonBrowser
            harness.equal(#frames, 2, "the ring's and the browser's event listeners only")
            Browser.Open()
            harness.equal(Browser.IsOpen(), true)
            harness.equal(Browser.OpenKey(), nil, "outside a dungeon no ring opens")
            -- made on the first open: frame, summary hover, view, canvas, ring, then the icons (button each)
            local view, ring = frames[5], frames[7]
            local icons = {}
            for index = 8, #frames do icons[#icons + 1] = frames[index] end
            local entries = addon.Model.DungeonBrowserEntries("enUS")
            harness.equal(#icons, #entries, "one button per dungeon and raid, no portraits yet")

            local function click(frame)
                frame.scripts.OnMouseDown(frame); frame.scripts.OnMouseUp(frame)
            end
            local _, maraudon = entryOf(entries, "maraudon")
            click(icons[maraudon])
            harness.equal(Browser.OpenKey(), "maraudon")
            harness.equal(ring.shown, true)
            local afterFirst = #frames
            -- another dungeon while the first one's portraits still fly in: it switches
            harness.truthy(tweens["dungeonBrowser.fly"] ~= nil, "the fly-in runs")
            local _, deadmines = entryOf(entries, "deadmines")
            click(icons[deadmines])
            harness.equal(Browser.OpenKey(), "deadmines", "switched")
            -- the same two again: no new frames (the portraits are reused per size)
            click(icons[maraudon]); click(icons[deadmines]); click(icons[maraudon])
            local afterSwitches = #frames
            click(icons[deadmines])
            harness.equal(#frames, afterSwitches, "switching makes no new frames")
            harness.truthy(afterFirst <= afterSwitches, "portraits made once")
            -- every portrait of every dungeon: pressed and released, nothing starts
            for index, entry in ipairs(entries) do
                if not entry.raid then
                    click(icons[index])
                    harness.equal(Browser.OpenKey(), entry.key, entry.key)
                    for slotIndex = afterFirst - 0, #frames do
                        local frame = frames[slotIndex]
                        if frame.scripts.OnClick then frame.scripts.OnClick(frame) end
                        if frame.scripts.OnMouseDown and frame.scripts.OnMouseUp then click(frame) end
                    end
                end
            end
            harness.equal(#calls, 0, "no dialogue, catch or duel from the browser")
            harness.truthy(#frames - afterFirst <= 2 * (8 + 12 + 19), "at most one portrait set per size (button + cover each)")
            -- the open dungeon's icon closes its ring, a raid opens none
            local open = select(2, entryOf(entries, Browser.OpenKey()))
            click(icons[open])
            harness.equal(Browser.OpenKey(), nil, "the open dungeon's icon closes its ring")
            click(icons[#icons])
            harness.equal(Browser.OpenKey(), nil, "a raid opens nothing")
            -- a drag that ends on an icon only pans
            client.cursor = { 100, 100 }
            icons[maraudon].scripts.OnMouseDown(icons[maraudon])
            client.cursor = { 60, 140 }
            view.scripts.OnUpdate(view)
            icons[maraudon].scripts.OnMouseUp(icons[maraudon])
            harness.equal(Browser.OpenKey(), nil, "a drag opens no ring")
            -- a click on empty map closes the open ring
            click(icons[maraudon])
            client.cursor = { 0, 0 }
            click(view)
            harness.equal(Browser.OpenKey(), nil, "empty map closes the ring")
            -- Escape hides the browser; combat closes it and it does not open in combat
            click(icons[maraudon])
            frames[3]:Hide()
            harness.equal(Browser.IsOpen(), false, "Escape closes it")
            harness.equal(Browser.OpenKey(), nil, "and its ring")
            Browser.Open()
            client.combat = true
            frames[2].scripts.OnEvent(frames[2], "PLAYER_REGEN_DISABLED")
            harness.equal(Browser.IsOpen(), false, "combat closes it")
            Browser.Open()
            harness.equal(Browser.IsOpen(), false, "not in combat")
            -- inside a dungeon it opens on that dungeon's ring
            client.combat = false
            client.facts = { instance = { kind = "party", id = 349 } }
            Browser.Open()
            harness.equal(Browser.OpenKey(), "maraudon")
            harness.equal(#calls, 0)
        end)
    end,

    ["dungeon browser: the browser's code never calls what starts a fight or a catch"] = function(harness)
        local handle = assert(io.open("UI/DungeonBrowser.lua", "rb"))
        local source = handle:read("*a"); handle:close()
        for _, name in ipairs({ "DungeonDialogue", "DungeonCatch", "NpcDuels", "DuelSession", "DungeonRing.Challenge",
            "DungeonRing.Catch", "DungeonRing.Open", "onClick" }) do
            harness.truthy(not source:find(name, 1, true), "UI/DungeonBrowser.lua mentions " .. name)
        end
    end,
}
