-- The catch of a beaten dungeon boss (pure): the first win leaves a pending catch that survives a reload and a closed
-- window, the catch happens once (also after a release), the boss joins as a boss with its dungeon as origin, and the
-- stored marks are checked on load.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

local function win(addon, key, index, at)
    return addon.DungeonRun.Finish(addon.Dungeons.DialogNpc(key, index, "enUS"), "a", at or NOW)
end


local function fakeFrame()
    local frame = { scripts = {}, shown = true, alpha = 1, scale = 1, enabled = true }
    return setmetatable(frame, { __index = function(_, key)
        if key == "SetScript" then return function(self, name, handler) self.scripts[name] = handler end end
        if key == "Show" then return function(self) self.shown = true end end
        if key == "Hide" then return function(self)
            local was = self.shown
            self.shown = false
            if was and self.scripts.OnHide then self.scripts.OnHide(self) end
        end end
        if key == "IsShown" then return function(self) return self.shown end end
        if key == "SetText" then return function(self, text) self.text = text end end
        if key == "SetAlpha" then return function(self, alpha) self.alpha = alpha end end
        if key == "SetScale" then return function(self, scale) self.scale = scale end end
        if key == "Enable" then return function(self) self.enabled = true end end
        if key == "Disable" then return function(self) self.enabled = false end end
        if key == "CreateTexture" or key == "CreateFontString" then return function() return fakeFrame() end end
        return function() end
    end })
end

-- loads UI/DungeonCatch.lua on fake frames; tweens wait until the test runs them
local function withWindow(harness, body)
    local addon = fresh(harness)
    addon.FRAME_PREFIX = "GuildGames"
    local printed, frames, tweens, fired = {}, {}, {}, {}
    local client = { combat = false, duelOpen = false }
    addon.Print = function(text) printed[#printed + 1] = tostring(text) end
    addon.Api = { InCombat = function() return client.combat end, PlaySound = function() end, SoundKitFor = function() return 0 end }
    addon.PetView = { Shape = function() return fakeFrame() end,
        Portrait = function() return { frame = fakeFrame(), ring = fakeFrame(), view = { frame = fakeFrame() } } end }
    addon.ModelView = { PAW_ICON = "paw", TypeIcon = function() return "type" end, SetFallbackIcon = function() end,
        Show = function(view, creature) view.shown = creature end }
    local orbits = {}
    addon.Animate = { FadeIn = function(region) region:Show() end, Ring = function() end, Burst = function() end, Pulse = function() end,
        Flash = function() end, orbits = orbits,
        Orbit = function(key, layer, anchor) orbits[key] = anchor end, StopOrbit = function(key) orbits[key] = nil end,
        Tween = function(key, duration, onStep, onDone) tweens[key] = { duration = duration, onStep = onStep, onDone = onDone } end,
        FinishTween = function(key)
            local tween = tweens[key]
            if not tween then return end
            tweens[key] = nil
            tween.onStep(tween.duration)
            if tween.onDone then tween.onDone() end
        end }
    addon.UIHelpers = { AddBorder = function() end, FrameLevel = function() return 1 end, SetTextureOr = function() end, MakeRound = function() end }
    addon.UI = { Widgets = { CreateIconButton = function() local button = fakeFrame(); frames.close = button; return button end } }
    addon.DuelView = { IsOpen = function() return client.duelOpen end }
    addon.Events = { Fire = function(name) fired[#fired + 1] = name end }
    local globals = {
        CreateFrame = function() local frame = fakeFrame(); frames[#frames + 1] = frame; return frame end,
        UIParent = fakeFrame(), UISpecialFrames = {}, GameTooltip = false,
    }
    local saved = {}
    for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
    local ok, failure = pcall(function()
        assert(loadfile("UI/DungeonCatch.lua"))("GuildGames", addon)
        local function runTweens()
            for _ = 1, 10 do
                local key = next(tweens)
                if not key then return end
                addon.Animate.FinishTween(key)
            end
        end
        body(addon, client, printed, frames, runTweens, fired, tweens)
    end)
    for key in pairs(globals) do rawset(_G, key, saved[key]) end
    assert(ok, failure)
end

return {
    ["dungeon catch: the first win leaves the boss pending; the catch happens once and adds the boss as a boss"] = function(harness)
        local addon = fresh(harness)
        local Run, AzeCaught = addon.DungeonRun, addon.AzeCaught
        harness.equal(Run.PendingCatch("ragefire", 1), false, "not beaten yet")
        harness.equal(select(2, AzeCaught.DungeonCatch("ragefire", 1, ME, NOW)), "notbeaten")
        win(addon, "ragefire", 1)
        harness.equal(Run.PendingCatch("ragefire", 1), true)
        harness.equal(Run.PendingCatch("ragefire", 2), false, "the next boss is not beaten")
        harness.equal(select(2, AzeCaught.DungeonCatch("ragefire", 9, ME, NOW)), "boss")

        local result, reason = AzeCaught.DungeonCatch("ragefire", 1, ME, NOW + 10)
        harness.equal(reason, nil)
        harness.equal(result.caught, true); harness.equal(result.npc, 11517); harness.equal(result.dungeon, "ragefire")
        harness.truthy(result.uid, "a companion was made")
        local entry = AzeCaught.State().collection[11517]
        harness.equal(entry.cls, "worldboss"); harness.equal(entry.n, "Oggleflint"); harness.equal(entry.caught, 1)
        harness.equal(entry.st.type, addon.Dungeons.Creature(11517).ty)
        local companion = AzeCaught.Companion(result.uid)
        local at, map, dungeon = AzeCaught.CatchOrigin(companion)
        harness.equal(at, NOW + 10); harness.equal(map, nil); harness.equal(dungeon, "ragefire")
        harness.equal(result.companion, true, "the first companion becomes the active one")
        harness.truthy(result.reward > 0, "a catch pays like a trap catch")

        harness.equal(Run.PendingCatch("ragefire", 1), false)
        harness.equal(select(2, AzeCaught.DungeonCatch("ragefire", 1, ME, NOW + 20)), "caught")
        harness.equal(AzeCaught.State().collection[11517].caught, 1, "once only")
        local lines = AzeCaught.JournalLines(20, "dungeon.catch")
        harness.truthy(#lines >= 1, "journaled")
    end,

    ["dungeon catch: a reload keeps the pending catch; a release never brings it back; read-only catches nothing"] = function(harness)
        local addon = fresh(harness)
        local Run, AzeCaught = addon.DungeonRun, addon.AzeCaught
        win(addon, "ragefire", 1)
        -- a reload: the saved data is checked and the pending catch stays
        AzeCaught.SanitizePersisted(AzeCaught.State())
        harness.equal(Run.PendingCatch("ragefire", 1), true, "pending after a reload")

        addon.Store.db.readonly = true
        harness.equal(select(2, AzeCaught.DungeonCatch("ragefire", 1, ME, NOW)), "readonly")
        harness.equal(Run.PendingCatch("ragefire", 1), true, "still pending")
        addon.Store.db.readonly = false

        local result = AzeCaught.DungeonCatch("ragefire", 1, ME, NOW + 1)
        AzeCaught.SanitizePersisted(AzeCaught.State())
        harness.equal(AzeCaught.State().dungeons.ragefire.got[11517], NOW + 1, "the done catch survives a reload")
        harness.equal(select(3, AzeCaught.CatchOrigin(AzeCaught.Companion(result.uid))), "ragefire", "and the origin too")
        AzeCaught.Release(result.uid)
        harness.equal(Run.PendingCatch("ragefire", 1), false, "released: no second catch")
        harness.equal(select(2, AzeCaught.DungeonCatch("ragefire", 1, ME, NOW + 2)), "caught")
    end,

    ["dungeon catch: a boss beaten before catches existed is pending; broken marks and origins are dropped"] = function(harness)
        local addon = fresh(harness)
        local Run, AzeCaught = addon.DungeonRun, addon.AzeCaught
        local caught = AzeCaught.State()
        caught.dungeons = { ragefire = { beaten = { [11517] = NOW, [11520] = NOW } } }   -- data of the build before catches
        harness.equal(Run.PendingCatch("ragefire", 1), true); harness.equal(Run.PendingCatch("ragefire", 2), true)

        caught.dungeons.ragefire.got = { [11517] = NOW, bad = NOW, [11520] = "x" }
        caught.dungeons.wailing = { beaten = {}, got = { [3653] = NOW } }   -- a catch without a win: nothing to keep
        harness.equal(Run.SanitizePersisted(caught), true)
        harness.equal(caught.dungeons.ragefire.got[11517], NOW)
        harness.equal(caught.dungeons.ragefire.got.bad, nil); harness.equal(caught.dungeons.ragefire.got[11520], nil)
        harness.equal(caught.dungeons.wailing, nil)
        harness.equal(Run.PendingCatch("ragefire", 1), false); harness.equal(Run.PendingCatch("ragefire", 2), true)
        caught.dungeons.ragefire.got = "broken"
        harness.equal(Run.SanitizePersisted(caught), true)
        harness.equal(caught.dungeons.ragefire.got, nil); harness.equal(caught.dungeons.ragefire.beaten[11517], NOW)

        harness.equal(AzeCaught.CleanInfo({ dg = "ragefire" }).dg, "ragefire")
        harness.equal(AzeCaught.CleanInfo({ dg = "Rage Fire" }), nil, "not a dungeon key")
        harness.equal(AzeCaught.CleanInfo({ dg = 5, at = NOW }).dg, nil)
        harness.equal(AzeCaught.CleanInfo({ dg = ("a"):rep(40) }), nil, "too long")
    end,
    ["dungeon catch: the window's close button, title, portrait and rope never overlap and stay inside"] = function(harness)
        local layout = harness.addon().Model.DungeonCatchLayout()
        local rects = { close = layout.close, title = layout.title, rope = layout.rope,
            -- the portrait with its outline and glow (11 px around it)
            portrait = { left = layout.portrait.left - 11, right = layout.portrait.right + 11, top = layout.portrait.top - 11, bottom = layout.portrait.bottom + 11 },
            -- the rope with its glow (9 px) and click margin
            ropeGlow = { left = layout.rope.left - 9, right = layout.rope.right + 9, top = layout.rope.top - 9, bottom = layout.rope.bottom + 9 } }
        for name, rect in pairs(rects) do
            harness.truthy(rect.left >= 0 and rect.top >= 0 and rect.right <= layout.width and rect.bottom <= layout.height, name .. " inside")
        end
        local function apart(a, b) return a.right <= b.left or b.right <= a.left or a.bottom <= b.top or b.bottom <= a.top end
        for _, pair in ipairs({ { "close", "title" }, { "close", "portrait" }, { "title", "portrait" }, { "portrait", "ropeGlow" }, { "title", "rope" } }) do
            harness.truthy(apart(rects[pair[1]], rects[pair[2]]), pair[1] .. " and " .. pair[2] .. " apart")
        end
        -- every state: the rects it shows stay inside and apart; the book sits in the aura's middle
        for state, names in pairs(layout.states) do
            for _, name in ipairs(names) do
                local rect = rects[name] or layout[name]
                harness.truthy(rect.left >= 0 and rect.top >= 0 and rect.right <= layout.width and rect.bottom <= layout.height, state .. ": " .. name .. " inside")
            end
            for first = 1, #names do
                for second = first + 1, #names do
                    local a, b = rects[names[first]] or layout[names[first]], rects[names[second]] or layout[names[second]]
                    harness.truthy(apart(a, b), state .. ": " .. names[first] .. " and " .. names[second] .. " apart")
                end
            end
        end
        harness.equal(layout.book.left - layout.aura.left, layout.aura.right - layout.book.right)
        harness.equal(layout.book.top - layout.aura.top, layout.aura.bottom - layout.book.bottom)
        -- the aura's sparkles (radius 52, 16 px) stay inside the aura rect
        harness.truthy(52 + 8 <= (layout.aura.right - layout.aura.left) / 2, "the sparkles stay inside the aura")
    end,

    ["dungeon catch window: waits for the duel view, a click catches once with the animation, closing keeps it pending"] = function(harness)
        withWindow(harness, function(addon, client, printed, frames, runTweens, fired, tweens)
            local Window = addon.DungeonCatch
            win(addon, "ragefire", 1); win(addon, "ragefire", 2)
            -- after the duel: waits while the duel view is open
            client.duelOpen = true
            Window.OpenWhenFree("ragefire", 1)
            local waiting = frames[1]
            waiting.scripts.OnUpdate(waiting, 0.1)
            harness.equal(Window.Shown(), nil, "not on top of the duel view")
            client.duelOpen = false
            waiting.scripts.OnUpdate(waiting, 0.1)
            harness.equal(Window.Shown(), "ragefire", "open once the duel view closed")
            harness.equal(waiting.shown, false, "the wait ended")

            -- closed without a click: still pending, opens again
            Window.Close("button")
            harness.equal(Window.Shown(), nil)
            harness.equal(addon.DungeonRun.PendingCatch("ragefire", 1), true, "closing keeps the catch")
            harness.equal(Window.Open("ragefire", 1), true)

            -- the click: stored at once with the book, then the rope flies, the boss shrinks, the celebration, the book
            harness.equal(Window.Throw(), true)
            harness.equal(addon.DungeonRun.PendingCatch("ragefire", 1), false, "stored before the animation")
            harness.equal(addon.Items.Count("tomeHeadbutt"), 1, "the book is in the bags before the animation")
            harness.truthy(tweens["dungeonCatch.fly"], "the rope flies")
            harness.equal(Window.Throw(), false, "a second click while it plays does nothing")
            harness.equal(Window.Shown(), "ragefire", "open while it plays")
            harness.equal(Window.Stage(), "playing")
            runTweens()
            harness.equal(Window.Shown(), "ragefire", "the book waits for its click")
            harness.equal(Window.Stage(), "reveal")
            harness.truthy(addon.Animate.orbits["dungeonCatch:aura"], "the holy aura circles the book")
            harness.equal(Window.Throw(), false, "no second catch from the reveal")
            harness.truthy(printed[1]:find("Oggleflint", 1, true), "a chat line names the boss")
            local beforeReceive = #printed
            Window.Receive()
            harness.equal(Window.Stage(), "received")
            harness.equal(addon.Animate.orbits["dungeonCatch:aura"], nil, "the aura stops")
            harness.truthy(printed[beforeReceive + 1]:find("^You received .*Headbutt.*%.$"), printed[beforeReceive + 1])
            runTweens()
            harness.equal(Window.Shown(), nil, "closes by itself after the big text")
            harness.equal(#printed, beforeReceive + 1, "the chat line once")
            harness.equal(addon.Items.Count("tomeHeadbutt"), 1, "one book")
            harness.equal(addon.AzeCaught.State().collection[11517].caught, 1)
            local sawCaught = false
            for _, name in ipairs(fired) do if name == "CAUGHT_CHANGED" then sawCaught = true end end
            harness.truthy(sawCaught, "the panels hear of the catch")

            -- the next boss: Escape during the animation still leaves it caught, once, with its book and chat line
            harness.equal(Window.Open("ragefire", 2), true)
            Window.Throw()
            local window = frames[2]
            local beforeEscape = #printed
            window:Hide()
            harness.equal(Window.Shown(), nil)
            harness.equal(addon.DungeonRun.PendingCatch("ragefire", 2), false)
            harness.equal(next(tweens), nil, "no animation left running")
            harness.equal(next(addon.Animate.orbits), nil, "no aura left running")
            harness.equal(addon.Items.Count("tomeSearingClaw"), 1)
            harness.truthy(printed[#printed]:find("^You received "), "the chat line also when closed early")
            harness.truthy(#printed > beforeEscape)

            -- refusals: a caught boss does not open; combat closes before the click; no window in combat
            local before = #printed
            harness.equal(Window.Open("ragefire", 1), false)
            harness.equal(printed[before + 1], "This boss is already caught.")
            win(addon, "ragefire", 3)
            Window.Open("ragefire", 3)
            window.scripts.OnEvent(window, "PLAYER_REGEN_DISABLED")
            harness.equal(Window.Shown(), nil, "combat closes it")
            harness.equal(addon.DungeonRun.PendingCatch("ragefire", 3), true)
            client.combat = true
            harness.equal(Window.Open("ragefire", 3), false, "not in combat")
        end)
    end,

    ["dungeon catch window: the book reveal: closed during the reveal, a full stack, a boss without a book, the preview"] = function(harness)
        withWindow(harness, function(addon, client, printed, frames, runTweens, fired, tweens)
            local Window, Items = addon.DungeonCatch, addon.Items
            win(addon, "ragefire", 1); win(addon, "ragefire", 2); win(addon, "ragefire", 3)
            -- the close button during the reveal: the book stays, the chat line prints once, the aura stops
            Window.Open("ragefire", 1); Window.Throw(); runTweens()
            harness.equal(Window.Stage(), "reveal")
            local before = #printed
            Window.Close("button")
            harness.equal(Window.Shown(), nil)
            harness.equal(#printed, before + 1); harness.truthy(printed[#printed]:find("^You received "))
            harness.equal(next(addon.Animate.orbits), nil); harness.equal(next(tweens), nil)
            harness.equal(Items.Count("tomeHeadbutt"), 1)
            harness.equal(Window.Stage(), nil)

            -- a full stack: the catch still happens, no reveal, an honest chat line
            Items.Inventory()["tomeSearingClaw"] = Items.MAXIMUM_STACK
            Window.Open("ragefire", 2)
            harness.equal(Window.Throw(), true)
            harness.truthy(printed[#printed]:find("not received, your stack is full", 1, true), printed[#printed])
            runTweens()
            harness.equal(Window.Shown(), nil, "closes after the celebration")
            harness.equal(Items.Count("tomeSearingClaw"), Items.MAXIMUM_STACK)
            harness.equal(addon.DungeonRun.PendingCatch("ragefire", 2), false, "caught anyway")

            -- combat during the reveal closes the window; the book is kept
            Window.Open("ragefire", 3); Window.Throw(); runTweens()
            harness.equal(Window.Stage(), "reveal")
            local window
            for _, frame in ipairs(frames) do if frame.scripts.OnEvent then window = frame end end
            window.scripts.OnEvent(window, "PLAYER_REGEN_DISABLED")
            harness.equal(Window.Shown(), nil, "a fight closes the reveal")
            harness.equal(Items.Count(addon.Items.BookID(addon.DuelAbilities.BossSkill(addon.Dungeons.Bosses("ragefire")[3].npc).id)), 1)

            -- the preview: any boss, nothing caught, nothing given, the whole reveal plays
            local fourth = addon.Dungeons.Bosses("ragefire")[4]
            local bookID = Items.BookID(addon.DuelAbilities.BossSkill(fourth.npc).id)
            harness.equal(Window.Preview("ragefire", 4), true)
            harness.equal(Window.Throw(), true)
            runTweens()
            harness.equal(Window.Stage(), "reveal")
            Window.Receive()
            harness.truthy(printed[#printed]:find("(preview)", 1, true), printed[#printed])
            Window.Receive()   -- a second click closes at once
            harness.equal(Window.Shown(), nil)
            harness.equal(Items.Count(bookID), 0, "the preview gives nothing")
            harness.equal(addon.AzeCaught.State().collection[fourth.npc], nil, "the preview catches nothing")
            harness.equal(addon.DungeonRun.Progress("ragefire").beaten, 3)

            -- a boss without a skill: no reveal, the window closes after the celebration
            local bossSkill = addon.DuelAbilities.BossSkill
            addon.DuelAbilities.BossSkill = function() return nil end
            Window.Preview("ragefire", 4); Window.Throw(); runTweens()
            addon.DuelAbilities.BossSkill = bossSkill
            harness.equal(Window.Shown(), nil); harness.equal(Window.Stage(), nil)
        end)
    end,

    ["boss books: the catch gives the book of the boss's skill once, the win none; a full stack still catches; the flavor names boss and dungeon"] = function(harness)
        local addon = fresh(harness)
        local Items, DuelAbilities, AzeCaught = addon.Items, addon.DuelAbilities, addon.AzeCaught
        local result = win(addon, "ragefire", 1)
        harness.equal(result.book, nil, "the win gives no book")
        harness.equal(Items.Count("tomeHeadbutt"), 0)
        local caught = AzeCaught.DungeonCatch("ragefire", 1, ME, NOW)
        harness.equal(caught.book, "tomeHeadbutt"); harness.equal(caught.bookFull, nil)
        harness.equal(Items.Count("tomeHeadbutt"), 1)
        harness.equal(AzeCaught.DungeonCatch("ragefire", 1, ME, NOW), nil, "a second catch is refused")
        harness.equal(Items.Count("tomeHeadbutt"), 1, "one book only")
        Items.Inventory()["tomeSearingClaw"] = Items.MAXIMUM_STACK
        harness.equal(win(addon, "ragefire", 2).first, true)
        local full = AzeCaught.DungeonCatch("ragefire", 2, ME, NOW)
        harness.truthy(full and full.caught, "a full stack: the catch still happens")
        harness.equal(full.book, nil); harness.equal(full.bookFull, "tomeSearingClaw")
        harness.equal(Items.Count("tomeSearingClaw"), Items.MAXIMUM_STACK)
        local journal = AzeCaught.JournalLines(20, "dungeon.beaten")
        harness.truthy(#journal >= 2)

        local move = DuelAbilities.BossMove(11517)
        harness.equal(DuelAbilities.Flavor(move, "enUS"), "Learned from Oggleflint in Ragefire Chasm.")
        harness.equal(DuelAbilities.Flavor(DuelAbilities.Get("rake"), "enUS"), nil, "only boss moves")
        harness.equal(DuelAbilities.Flavor(nil), nil)
        addon.Locale.SetInterfaceLanguage("deDE")
        harness.truthy(DuelAbilities.Flavor(move, "deDE"):find("^Erlernt von Flintauge in "), DuelAbilities.Flavor(move, "deDE"))
        addon.Locale.SetInterfaceLanguage("enUS")
        -- a boss the shipped data lost: its short name, never an empty name
        local lost = { boss = 999999, dungeon = "nowhere", shortName = "Somebody" }
        harness.equal(DuelAbilities.Flavor(lost, "enUS"), "Learned from Somebody in nowhere.")
    end,
}
