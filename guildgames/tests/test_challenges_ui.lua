-- Challenges UI (banner, countdown, run HUD, panel, progress overlay) against a recording widget stub. It proves the
-- logic around the widgets (queue, toggles, rows, buttons), not how anything looks: that is the simulator's job.
local W50 = 1796601600   -- 2026-12-07 00:00 UTC, Monday of 2026-W50
local ME = "Me-R"

local function newWidget(world, kind)
    local widget = { kind = kind, scripts = {}, text = "", shown = true, enabled = true }
    local methods = {}
    function methods:SetScript(name, handler) self.scripts[name] = handler end
    function methods:SetText(text) self.text = text end
    function methods:GetText() return self.text end
    function methods:Show() self.shown = true end
    function methods:Hide() self.shown = false end
    function methods:SetShown(shown) self.shown = shown and true or false end
    function methods:IsShown() return self.shown end
    function methods:SetAlpha(alpha) self.alpha = alpha end
    function methods:SetEnabled(enabled) self.enabled = enabled and true or false end
    function methods:SetValue(value) self.value = value end
    function methods:SetTexture(path) self.texture = path; return true end
    function methods:GetStringWidth() return 40 end
    function methods:GetFrameLevel() return 1 end
    function methods:CreateTexture() return newWidget(world, "Texture") end
    function methods:CreateFontString() return newWidget(world, "FontString") end
    return setmetatable(widget, { __index = function(_, key)
        if methods[key] then return methods[key] end
        return function(self) return self end
    end })
end

local function setup(harness, now)
    local world = { fired = {}, sounds = 0, clock = 100, handlers = {}, countdowns = 0 }
    local saved = { CreateFrame = rawget(_G, "CreateFrame"), UIParent = rawget(_G, "UIParent") }
    rawset(_G, "CreateFrame", function(kind) return newWidget(world, kind) end)
    rawset(_G, "UIParent", newWidget(world, "Frame"))
    local addon = harness.addon({ now = now or W50 + 3600 })
    addon.Store.db.me = ME
    addon.Events = {
        On = function(name, handler) world.handlers[name] = world.handlers[name] or {}; table.insert(world.handlers[name], handler) end,
        Fire = function(name, ...)
            world.fired[#world.fired + 1] = name
            for _, handler in ipairs(world.handlers[name] or {}) do handler(...) end
        end,
    }
    addon.Api = { Clock = function() return world.clock end, PlaySound = function() world.sounds = world.sounds + 1 end,
        PlaySoundNamed = function() world.sounds = world.sounds + 1 end, IsGrouped = function() return false end }
    addon.ChallengeTracker = { BeginCountdown = function() world.countdowns = world.countdowns + 1 return true end }
    addon.UI = { Widgets = {
        ROW_HEIGHT = 20,
        CreateFontString = function() return newWidget(world, "FontString") end,
        CreateButton = function(_, label, _, _, onClick)
            local button = newWidget(world, "Button"); button.text = label; button.scripts.OnClick = onClick
            return button
        end,
        CreateIconButton = function(_, _, _, tooltip, onClick)
            local button = newWidget(world, "Button"); button.tooltip = tooltip; button.scripts.OnClick = onClick
            return button
        end,
        CreateScrollList = function(_, _, _, createRow, fillRow)
            local list = newWidget(world, "List")
            function list:SetData(entries)
                self.entries, self.rows = entries, {}
                for _, entry in ipairs(entries) do local row = createRow(self); fillRow(row, entry); self.rows[#self.rows + 1] = row end
            end
            return list
        end,
    } }
    for _, path in ipairs({ "UI/Helpers.lua", "UI/ChallengeBanner.lua", "UI/ChallengesView.lua" }) do
        assert(loadfile(path))("GuildGames", addon)
    end
    world.restore = function() for key, value in pairs(saved) do rawset(_G, key, value) end end
    return addon, world
end

local function withSetup(harness, now, body)
    local addon, world = setup(harness, now)
    local ok, errorMessage = pcall(body, addon, world)
    world.restore()
    if not ok then error(errorMessage, 0) end
end

-- every banner text shown while the clock runs `seconds` further
local function drain(addon, world, seconds)
    local shown = {}
    for _ = 1, seconds * 2 do
        world.clock = world.clock + 0.5
        local text = addon.ChallengeBanner.Update(world.clock)
        if text then shown[#shown + 1] = text end
    end
    return shown
end

return {
    ["challenges ui: 30 completions at once: one banner per 5 s, 10 queued, the rest summed"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local Banner = addon.ChallengeBanner
            local first
            for index = 1, 30 do
                local text = Banner.Push("member " .. index)
                if index == 1 then first = text end
            end
            harness.equal(first, "member 1", "the first banner shows at once")
            local shown = drain(addon, world, 120)
            harness.equal(#shown, 11)
            harness.equal(shown[1], "member 2"); harness.equal(shown[10], "member 11")
            harness.equal(shown[11], "+19 more")
            harness.equal(#drain(addon, world, 30), 0, "nothing left")
        end)
    end,

    ["challenges ui: other members' completions make a banner with an escaped name; the toggle silences it"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            addon.Events.Fire("CHALLENGE_PEER", { { name = "Bad|cffff0000Guy-Realm", id = "bugs20", week = "2026-W50", kind = "goal" } })
            local text = addon.ChallengeBanner.widgets.text.text
            harness.truthy(text:find("Kill 20 spiders or scorpids", 1, true), text)
            harness.truthy(text:find("Bad||cffff0000Guy", 1, true), "the peer name is escaped: " .. text)
            harness.truthy(not text:find("Realm", 1, true), "the realm is cut")
            harness.equal(world.sounds, 1)
            addon.Challenges.Settings().banner = false
            addon.Challenges.Settings().sound = false
            world.clock = world.clock + 10
            addon.Events.Fire("CHALLENGE_PEER", { { name = "Other-Realm", id = "talk15", week = "2026-W50", kind = "goal" } })
            harness.truthy(not addon.ChallengeBanner.widgets.text.text:find("Talk to 15", 1, true), "banner off")
            harness.equal(world.sounds, 1, "sound off")
        end)
    end,

    ["challenges ui: the countdown shows 3, 2, 1, Go and hides on nil"] = function(harness)
        withSetup(harness, nil, function(addon)
            local Banner = addon.ChallengeBanner
            addon.Events.Fire("CHALLENGE_COUNTDOWN", 3)
            harness.equal(Banner.widgets.countdown.text, "3"); harness.equal(Banner.widgets.countdown.shown, true)
            addon.Events.Fire("CHALLENGE_COUNTDOWN", 0)
            harness.equal(Banner.widgets.countdown.text, "Go!")
            addon.Events.Fire("CHALLENGE_COUNTDOWN", nil)
            harness.equal(Banner.widgets.countdown.shown, false)
        end)
    end,

    ["challenges ui: the run HUD shows the time left and the score while a run is on"] = function(harness)
        withSetup(harness, nil, function(addon)
            local Challenges, now = addon.Challenges, addon.Utility.Now()
            addon.ChallengeBanner.RefreshHud(now)
            harness.equal(addon.ChallengeBanner.widgets.hud.shown, false)
            Challenges.Start(ME, now, false)
            Challenges.Note(ME, "kills", 1, {}, now + 1, 1, false)
            addon.ChallengeBanner.RefreshHud(now + 48)
            local hud = addon.ChallengeBanner.widgets.hudText.text
            harness.equal(addon.ChallengeBanner.widgets.hud.shown, true)
            harness.truthy(hud:find("4:12", 1, true) and hud:find("1", 1, true) and hud:find("Kill rush", 1, true), hud)
        end)
    end,

    ["challenges ui: the panel lists the week's tasks; a task opens every member's progress; Start begins the countdown"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local View = addon.ChallengesView
            View.Build(newWidget(world, "Frame"))
            addon.Challenges.Week("2026-W50").progress.bugs20 = 14
            View.Refresh()
            harness.equal(#View.widgets.taskRows, 4)
            local bugs
            for _, row in ipairs(View.widgets.taskRows) do if row.taskID == "bugs20" then bugs = row end end
            harness.truthy(bugs, "the bugs task has a row")
            harness.equal(bugs.progress.text, "14 / 20")
            bugs.scripts.OnMouseUp(bugs)
            harness.equal(View.widgets.overlay.shown, true)
            harness.equal(View.widgets.content.shown, false, "the task list is hidden under the overlay")
            harness.equal(View.state.progressID, "bugs20")
            View.OpenProgress(nil)
            harness.equal(View.widgets.overlay.shown, false)
            harness.equal(View.widgets.content.shown, true)
            View.widgets.activeCard.scripts.OnMouseUp(View.widgets.activeCard)
            harness.equal(View.state.progressID, addon.Challenges.Week("2026-W50").active, "the active card opens its ranking")
            View.OpenProgress(nil)
            View.widgets.startButton.scripts.OnClick()
            harness.equal(world.countdowns, 1)
        end)
    end,

    ["challenges ui: while grouped the active card shows that the run counts only solo"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            addon.Api.IsGrouped = function() return true end
            local View = addon.ChallengesView
            View.Build(newWidget(world, "Frame"))
            View.Refresh()
            harness.equal(View.widgets.startButton.enabled, false)
            harness.truthy(View.widgets.activeStatus.text:find("solo", 1, true), View.widgets.activeStatus.text)
        end)
    end,

    ["challenges ui: the run HUD comes back when the challenges change (a /reload mid-run)"] = function(harness)
        withSetup(harness, nil, function(addon)
            local Challenges, now = addon.Challenges, addon.Utility.Now()
            Challenges.Start(ME, now, false)
            addon.Events.Fire("CHALLENGES_CHANGED")
            harness.equal(addon.ChallengeBanner.widgets.hud and addon.ChallengeBanner.widgets.hud.shown, true)
        end)
    end,

    ["challenges ui: a multikill in progress shows its count and a draining countdown, then hides"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local Banner = addon.ChallengeBanner
            local state = { count = 3, left = 0.6, window = 1, best = 4 }
            addon.Challenges.MultikillState = function(clock) return clock <= 100.6 and state or nil end
            addon.Events.Fire("CHALLENGE_MULTIKILL", state)
            harness.equal(Banner.widgets.multikill.shown, true)
            harness.truthy(Banner.widgets.multikillText.text:find("Multikill x3", 1, true), Banner.widgets.multikillText.text)
            harness.truthy(Banner.widgets.multikillText.text:find("4", 1, true), "the best to beat")
            harness.truthy(math.abs(Banner.widgets.multikillBar.fraction - 0.6) < 1e-9, tostring(Banner.widgets.multikillBar.fraction))
            Banner.UpdateMultikill(100.7)
            harness.equal(Banner.widgets.multikill.shown, true, "a broken chain fades out instead of vanishing")
            harness.truthy(Banner.widgets.multikillText.text:find("Multikill x3", 1, true), "the last count stays while it fades")
            harness.equal(Banner.widgets.multikillBar.fraction, 0, "the bar is empty while it fades")
            Banner.UpdateMultikill(101.7)
            local alpha = Banner.widgets.multikill.alpha
            harness.truthy(alpha and alpha > 0 and alpha < 1, tostring(alpha))
            Banner.UpdateMultikill(101.8)
            harness.truthy(Banner.widgets.multikill.alpha < alpha, "it keeps fading")
            Banner.UpdateMultikill(100.7 + 5)
            harness.equal(Banner.widgets.multikill.shown, false, "gone once the fade is over")
        end)
    end,

    ["challenges ui: a new multikill during the fade shows at full strength again"] = function(harness)
        withSetup(harness, nil, function(addon)
            local Banner = addon.ChallengeBanner
            local current = { count = 2, left = 0.5, window = 1, best = 2 }
            addon.Challenges.MultikillState = function() return current end
            addon.Events.Fire("CHALLENGE_MULTIKILL", current)
            current = nil
            Banner.UpdateMultikill(101.5)
            Banner.UpdateMultikill(102.5)
            harness.truthy(Banner.widgets.multikill.alpha < 1)
            current = { count = 1, left = 1, window = 1, best = 2 }
            addon.Events.Fire("CHALLENGE_MULTIKILL", current)
            harness.equal(Banner.widgets.multikill.alpha, 1)
            harness.equal(Banner.widgets.multikill.shown, true)
            harness.truthy(Banner.widgets.multikillText.text:find("Multikill x1", 1, true), Banner.widgets.multikillText.text)
        end)
    end,
}
