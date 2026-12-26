-- Games tab and animation helpers against a recording widget stub (L3: R1, R3, R4 fallback, RF3, RF6).
-- It proves the logic around the widgets (button state, store-before-animate, fallbacks), not how anything looks.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC

-- A widget that records state. Unknown methods are accepted and return the widget (so layout calls chain).
local function newWidget(world, kind)
    local widget = { kind = kind, scripts = {}, text = "", shown = true, enabled = true, alpha = 1, width = 0 }
    local methods = {}
    function methods:SetScript(name, handler) self.scripts[name] = handler end
    function methods:GetScript(name) return self.scripts[name] end
    function methods:SetText(text) self.text = text end
    function methods:GetText() return self.text end
    function methods:Show() self.shown = true end
    function methods:Hide() self.shown = false end
    function methods:SetShown(shown) self.shown = shown and true or false end
    function methods:IsShown() return self.shown end
    function methods:IsMouseOver() return self.mouseOver == true end
    function methods:Enable() self.enabled = true end
    function methods:Disable() self.enabled = false end
    function methods:SetEnabled(enabled) self.enabled = enabled and true or false end
    function methods:IsEnabled() return self.enabled end
    function methods:SetAlpha(alpha) self.alpha = alpha end
    function methods:GetAlpha() return self.alpha end
    function methods:SetWidth(width) self.width = width end
    function methods:SetPoint(...) local list = rawget(self, "anchors") or {}; list[#list + 1] = { ... }; self.anchors = list; return self end
    function methods:ClearAllPoints() self.anchors = {}; return self end
    function methods:SetTexture(path) self.texture = path; return true end
    function methods:GetStringWidth() return 40 end
    function methods:GetFrameLevel() return 1 end
    function methods:GetFontString() return nil end
    function methods:CreateTexture() return newWidget(world, "Texture") end
    function methods:CreateFontString() return newWidget(world, "FontString") end
    function methods:CreateLine() return newWidget(world, "Line") end
    function methods:CreateAnimationGroup()
        local group = newWidget(world, "AnimationGroup")
        group.animations, group.playCount, group.stopCount = {}, 0, 0
        function group:CreateAnimation(animationType)
            if world.refusedTypes[animationType] then error("Unknown animation type " .. animationType) end
            local animation = newWidget(world, animationType)
            self.animations[#self.animations + 1] = animation
            return animation
        end
        function group:Play() self.playCount = self.playCount + 1; world.played[#world.played + 1] = self end
        function group:Stop() self.stopCount = self.stopCount + 1 end
        return group
    end
    return setmetatable(widget, { __index = function(_, key)
        if methods[key] then return methods[key] end
        return function(self) return self end
    end })
end

-- an addon with the pure modules plus UI/Animate.lua and UI/GamesTab.lua on stubbed widgets (no Window)
local function setup(harness, options)
    local world = { refusedTypes = (options and options.refusedTypes) or {}, played = {}, fired = {}, sounds = 0 }
    local saved = { CreateFrame = _G.CreateFrame, BreakUpLargeNumbers = _G.BreakUpLargeNumbers }
    world.frames = {}
    _G.CreateFrame = function(kind)
        local frame = newWidget(world, kind)
        world.frames[#world.frames + 1] = frame
        return frame
    end
    _G.BreakUpLargeNumbers = nil
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    addon.Events = { Fire = function(name, ...) world.fired[#world.fired + 1] = name end, On = function() end }
    addon.Api = { Random = function() return world.random or 0.1 end, CoinSoundKit = function() return 120 end,
        PlaySound = function() world.sounds = world.sounds + 1 end, PlaySoundNamed = function() end }
    addon.UI = { Widgets = {
        ROW_HEIGHT = 20,
        CreateFontString = function() return newWidget(world, "FontString") end,
        CreateButton = function(_, label, _, _, onClick)
            local button = newWidget(world, "Button"); button.text = label; button.scripts.OnClick = onClick
            return button
        end,
        CreateIconButton = function(_, kind, _, tooltip, onClick)
            local button = newWidget(world, "Button"); button.kind, button.tooltip = kind, tooltip; button.scripts.OnClick = onClick
            function button:SetKind(newKind) self.kind = newKind end
            function button:SetLabel(text) self.tooltip = text end
            return button
        end,
        CreateScrollList = function(_, _, _, createRow, fillRow)
            local list = newWidget(world, "List")
            function list:SetData(entries)
                self.entries = entries
                self.rows = {}
                for index, entry in ipairs(entries) do self.rows[index] = createRow(self); fillRow(self.rows[index], entry) end   -- exercises the row code
            end
            return list
        end,
        TimeAgo = function() return "1m" end,
    } }
    addon.AzeCaughtPanel = { Build = function() end, Refresh = function() end }   -- not loaded here (tests/test_load.lua builds it)
    addon.ChallengesView = { Build = function() end, Refresh = function() world.challengeRefreshes = (world.challengeRefreshes or 0) + 1 end }
    for _, path in ipairs({ "UI/Helpers.lua", "UI/Animate.lua", "UI/GamesTab.lua", "UI/SlotMachine.lua", "UI/ModelView.lua", "UI/SurvivorArena.lua", "UI/SurvivorMap.lua", "UI/RunnerView.lua", "UI/LaneRunnerView.lua" }) do assert(loadfile(path))("GuildGames", addon) end
    world.restore = function() for key, value in pairs(saved) do _G[key] = value end end
    return addon, world
end

-- runs the tween driver until no tween is left (or a step limit)
local function runTweens(addon, seconds)
    local steps = math.ceil((seconds or 5) / 0.05)
    for _ = 1, steps do
        addon.Animate._onUpdate(nil, 0.05)
    end
end

local function withSetup(harness, options, body)
    local addon, world = setup(harness, options)
    local ok, errorMessage = pcall(body, addon, world)
    world.restore()
    if not ok then error(errorMessage, 0) end
end

return {
    ["games ui: models are framed by their size and framed again after the window scaled"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local ModelView, Arena = addon.ModelView, addon.SurvivorArena
            -- a drawn model whose client camera fits it at `distance`
            local distance, calls = 12, { refresh = 0, default = 0 }
            local view = ModelView.New(newWidget(world, "Frame"), { width = 64, height = 64 })
            local model = view.frame
            model.SetDisplayInfo = function() end
            model.GetModelFileID = function() return 99 end
            model.GetCameraDistance = function() return distance end
            model.GetCameraTarget = function() return 0, 0, 0.5 end
            model.SetCamera = function() calls.default = calls.default + 1 end
            model.RefreshCamera = function() calls.refresh = calls.refresh + 1 end
            harness.truthy(view.Show({ npc = 1, disp = 5 }))
            local height, _, _, tz, fitted = Arena.TopCamera(view)
            harness.truthy(fitted); harness.equal(tz, 0.5)
            -- fitted distance x1.15, x1.25 further back, x2 for the padded frame
            local scale = 1.15 * 1.25 * 2
            harness.truthy(math.abs(height - 12 * scale) < 1e-9, "the top camera follows the fitted distance: " .. height)
            distance = 3
            harness.truthy(math.abs(Arena.TopCamera(view) - 12 * scale) < 1e-9, "measured once per creature")
            view.Show({ npc = 2, disp = 6 })
            harness.truthy(math.abs(Arena.TopCamera(view) - 3 * scale) < 1e-9, "a new creature is measured again")
            distance = 500
            view.Show({ npc = 3, disp = 7 })
            harness.equal(Arena.TopCamera(view), 80 * 1.25 * 2, "clamped")
            -- nothing usable from the client: the fixed height
            distance = 0 / 0
            model.GetCameraPosition = function() return "secret" end
            view.Show({ npc = 4, disp = 8 })
            local fallbackHeight, _, _, _, fallbackFitted = Arena.TopCamera(view)
            harness.equal(fallbackHeight, 8, "the old fixed height, padded"); harness.equal(fallbackFitted, false)
            -- a padded frame: larger by the padding, the camera further out by it, the creature drawn at the same size
            local padded = ModelView.New(newWidget(world, "Frame"), { width = 64, height = 64, pad = 2, camera = 1.5 })
            local cameraScale
            padded.frame.SetDisplayInfo = function() end
            padded.frame.SetCamDistanceScale = function(_, value) cameraScale = value end
            padded.Show({ npc = 1, disp = 5 })
            harness.equal(cameraScale, 3)
            -- the window scaled: shown loaded views are framed again, hidden ones wait for their OnShow
            ModelView.RefreshAll()
            harness.equal(calls.refresh, 1)
            model.shown = false
            ModelView.RefreshAll()
            harness.equal(calls.refresh, 1, "a hidden model is left alone")
        end)
    end,

    ["games ui: a model's stand-in icon shows until the model is drawn (OnModelLoaded or a model file)"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local ModelView = addon.ModelView
            local fileID = 0
            local view = ModelView.New(newWidget(world, "Frame"), { width = 64, height = 64, fallback = { icon = "x", size = 10 } })
            view.frame.SetDisplayInfo = function() end
            view.frame.GetModelFileID = function() return fileID end
            local shown
            view.fallback.SetShown = function(_, value) shown = value end
            harness.truthy(view.Show({ npc = 1, disp = 5 }), "the client took the display id")
            harness.equal(view.IsRendered(), false); harness.equal(shown, true, "the icon stands in")
            fileID = 123
            harness.equal(view.IsRendered(), true, "a model file means it is drawn")
            view.Show({ npc = 2, disp = 6 })
            harness.equal(view.rendered, true, "the same file id still counts for the new creature")
            fileID = 0; view.rendered = false
            view.Show({ npc = 3, disp = 7 })
            harness.equal(shown, true, "a new creature shows the icon until it is drawn")
            view.frame.scripts.OnModelLoaded(view.frame)
            harness.equal(shown, false, "OnModelLoaded: drawn")
            view.Show(nil)
            harness.equal(view.loaded, false)
        end)
    end,

    ["games ui: a survivor run locks the selector, pauses for item cards, and is booked when it ends or is given up"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 17
            world.random = nil
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena = addon.GamesTab, addon.SurvivorArena
            addon.UIHelpers.Settings().survivorTarget = 2   -- a saved bet target from before is ignored
            GamesTab.Build(newWidget(world, "Frame"))
            local failures = {}
            local protected = addon.Log.Protected
            addon.Log.Protected = function(area, message, handler, ...)
                local ok, errorMessage = pcall(handler, ...)
                if not ok then failures[#failures + 1] = area .. ": " .. tostring(errorMessage) end
            end
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            harness.equal(GamesTab.state.game, "survivor"); harness.equal(GamesTab.widgets.playsHeader.text, "Reward")
            local widgets = Arena.widgets
            -- no bet target to pick: every run is endless, the hint says the rule
            harness.equal(widgets.targetDropdown, nil); harness.equal(widgets.targetMenu, nil)
            harness.truthy(widgets.hintText.text:find("10:00", 1, true), "the hint names the cap: " .. tostring(widgets.hintText.text))
            harness.equal(widgets.startButton.kind, "start")
            widgets.stake.Write(4 * 10000)
            local run = assert(Arena.Start())
            -- the tower starts empty: the first cards are open at once, with at least one attack, and the run waits
            harness.equal(next(run.items), nil, "no fire bolt to start with")
            harness.truthy(run.choices and widgets.cards[1].shown, "the first cards show at the start")
            harness.equal(widgets.cardTitle.text, "Pick your first item")
            local attackOffered = false
            for _, choice in ipairs(run.choices) do attackOffered = attackOffered or addon.Survivor.ITEM_BY_KEY[choice.key].kind == "active" end
            harness.truthy(attackOffered, "at least one attack on the first cards")
            Arena.Update(1)
            harness.equal(run.time, 0, "nothing moves before the first pick")
            harness.equal(addon.Store.Character().survivorPending.c, 4 * 10000, "the stake is pending while the run is open")
            harness.equal(widgets.startButton.kind, "giveup"); harness.equal(widgets.startButton.tooltip, "Give up")
            harness.equal(GamesTab.widgets.gameButtons.coin.enabled, false, "selector locked during the run")
            local sawCards, frames = false, 0
            while Arena.state.run and frames < 20000 do
                frames = frames + 1
                Arena.Update(0.05)
                addon.Animate._onUpdate(nil, 0.05)
                if run.choices then
                    harness.truthy(widgets.cards[1].shown, "cards are shown for a choice"); sawCards = true
                    widgets.cards[1].scripts.OnClick()
                end
            end
            harness.equal(Arena.state.run, nil, "the run ended")
            harness.truthy(sawCards, "a level-up showed cards")
            harness.equal(#failures, 0, table.concat(failures, "; "))
            harness.equal(addon.Store.Character().survivorPending, nil)
            local section = addon.Games.Get("Me-R").tower
            harness.equal(section.total.wins + section.total.losses, 1)
            harness.equal(widgets.startButton.kind, "start"); harness.equal(GamesTab.widgets.gameButtons.coin.enabled, true)
            harness.equal(#GamesTab.widgets.leaderboardList.entries, 1, "my run is on the survivor board")
            -- give up: the same button ends an open run as a loss
            assert(Arena.Start())
            for _ = 1, 10 do Arena.Update(0.05) end
            harness.equal(Arena.Start(), nil)
            harness.equal(Arena.state.run, nil)
            harness.equal(addon.Games.Get("Me-R").tower.total.losses, section.total.losses + 1)
            harness.equal(#failures, 0, table.concat(failures, "; "))
            -- every weapon draws (projectile styles, blasts, zaps) without errors
            local armed = assert(Arena.Start())
            for _, item in ipairs(addon.Survivor.ITEMS) do armed.items[item.key] = math.min(3, item.maximum) end
            armed.shield = addon.Survivor.DefenseStats(armed).shield
            for _ = 1, 120 do
                armed.hp = armed.maxHp
                Arena.Update(0.05)
                if armed.choices then widgets.cards[1].scripts.OnClick() end
            end
            harness.equal(#failures, 0, table.concat(failures, "; "))
            Arena.Start()   -- give up
            -- the button cashes out once 1:00 was reached; the timer turns gold, no percent is shown
            local endless = assert(Arena.Start())
            for _ = 1, 1300 do
                endless.hp, endless.maxHp = 1e9, 1e9   -- unkillable: only the clock matters
                Arena.Update(0.05)
                if endless.choices then widgets.cards[1].scripts.OnClick() end
            end
            harness.truthy(endless.time >= 60, "a minute passed"); harness.equal(widgets.startButton.kind, "cashout")
            harness.equal(widgets.percentText, nil, "no live payout percent")
            harness.equal(widgets.startButton.anchors[1][2], widgets.stake.warningButton, "the start icon sits on the stake line")
            local before = addon.Games.Get("Me-R").tower.total.won
            Arena.Start()
            harness.equal(Arena.state.run, nil)
            harness.equal(addon.Games.Get("Me-R").tower.total.won, before + 10000, "105% of 4 AzeCoin is less than one: a win pays at least 1 AzeCoin")
            harness.equal(#failures, 0, table.concat(failures, "; "))
            addon.Log.Protected = protected
        end)
    end,

    ["games ui: survivor shows three rows of at most five abilities; cards show the group icon, the tooltip the slots; the heal card"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 9
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena, Survivor = addon.GamesTab, addon.SurvivorArena, addon.Survivor
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            for _, group in ipairs(Survivor.GROUPS) do harness.equal(#widgets.itemSlots[group], 5, group .. " row") end
            widgets.stake.Write(0)
            local run = assert(Arena.Start())
            run.items, run.choices = { bolt = 2, cleave = 1, thorns = 1, might = 1 }, nil
            -- a new attack: "3/5" (two attacks owned), a new upgrade "2/5"; a level of an owned one: no slots
            local Update = Arena.Update
            run.xp = run.xpNext
            local offer = Survivor.Offer
            Survivor.Offer = function() return { { key = "nova", level = 1 }, { key = "siphon", level = 1 }, { key = "bolt", level = 3 } } end
            Update(0.05)
            Survivor.Offer = offer
            harness.truthy(#widgets.cards >= Survivor.MAXIMUM.active + Survivor.MAXIMUM.passive, "a card per owned skill fits")
            harness.truthy(widgets.cards[1].shown, "cards shown")
            harness.equal(widgets.cards[4].shown, false, "three choices: card 4 on hidden")
            harness.equal(widgets.timerText.shown, false, "the title row takes the timer's place while the menu is open")
            harness.equal(widgets.bombButton.shown, false, "no bomb while a menu is open")
            harness.truthy(widgets.cards[1].rimColor == Survivor.View.GROUP_COLORS.active, "the rim shows the group")
            harness.truthy(widgets.cards[2].rimColor == Survivor.View.GROUP_COLORS.upgrade)
            -- the face is name, icon and level pips (filled up to the level the card leads to)
            harness.equal(widgets.cards[3].pips[3].shown, true); harness.equal(widgets.cards[3].pips[Survivor.ITEM_BY_KEY.bolt.maximum + 1], nil)
            -- slots, level and description are in the text box while the card is under the mouse
            local lines = widgets.cards[1].lines
            harness.equal(lines[1].text, Arena.ITEM_TEXT.nova.name)
            harness.equal(lines[2].text, "Attack  New! 3/5")
            harness.equal(lines[3].text, Arena.ITEM_TEXT.nova.description)
            harness.equal(#lines, 3, "the per-level numbers are the web page's only")
            harness.equal(widgets.cards[2].lines[2].text, "Upgrade  New! 2/5")
            harness.equal(widgets.cards[3].lines[2].text, "Attack  Lv 3", "an owned ability fills no slot")
            harness.truthy(widgets.textBox.shown and widgets.textBox.text.text == "", "the text box waits for a card")
            widgets.cards[1].scripts.OnEnter(widgets.cards[1])
            harness.truthy(widgets.textBox.lines == widgets.cards[1].lines)
            harness.truthy(widgets.textBox.text.text:find(Arena.ITEM_TEXT.nova.description, 1, true), "the box shows the description")
            widgets.cards[1].scripts.OnLeave(widgets.cards[1])
            harness.equal(widgets.textBox.text.text, "")
            widgets.cards[2].scripts.OnClick()
            harness.equal(run.items.siphon, 1)
            Update(0.05)
            local shown = 0
            for _, slot in ipairs(widgets.itemSlots.upgrade) do if slot.shown then shown = shown + 1 end end
            harness.equal(shown, 2, "might and siphon in the upgrade row")
            harness.equal(widgets.timerText.shown, true, "the timer is back once the menu closed")
            harness.equal(widgets.textBox.shown, false)
            -- everything maxed: the heal card, no group corner
            for _, item in ipairs(Survivor.ITEMS) do run.items[item.key] = item.maximum end
            run.hp, run.xp = 10, run.xpNext
            Update(0.05)
            harness.truthy(run.choices and run.choices[1].key == "heal", "the heal card is offered")
            harness.equal(widgets.cards[1].nameText.text, "Heal"); harness.equal(widgets.cards[1].pips[1].shown, false, "no pips")
            harness.equal(#widgets.cards[1].lines, 2, "heal: name and description, no group line")
            widgets.cards[1].scripts.OnClick()
            harness.truthy(run.hp > 10, "healed"); harness.equal(run.items.heal, nil)
            Arena.Start()   -- give up
        end)
    end,

    ["games ui: survivor element orbs: layout apart, inside, above the HUD rows; the vortex starts at the tower and lands on the row"] = function(harness)
        withSetup(harness, nil, function(addon)
            local Arena = addon.SurvivorArena
            local function apart(a, b, gap)
                return a.right + gap <= b.left or b.right + gap <= a.left or a.bottom + gap <= b.top or b.bottom + gap <= a.top
            end
            local hudTop = 200 - 42 - 15
            local menu = addon.Survivor.View.MenuLayout({ kind = "element", back = false, cards = {}, title = { kind = "raw", text = "" } },
                290, 200, 141)
            menu.title.name, menu.text.name = "title", "text box"
            for count = 1, addon.Survivor.ELEMENT_OFFER do
                local layout = Arena.OrbLayout(count)
                local rects = { menu.title, menu.text }
                for index = 1, count do rects[#rects + 1] = layout.orbs[index]; rects[#rects + 1] = layout.labels[index] end
                for index, rect in ipairs(rects) do
                    harness.truthy(rect.left >= 4 and rect.top >= 2 and rect.right <= 286, count .. " orbs: " .. rect.name .. " inside")
                    harness.truthy(rect.bottom <= hudTop - 2, count .. " orbs: " .. rect.name .. " above the HUD rows")
                    for other = index + 1, #rects do
                        harness.truthy(apart(rect, rects[other], 2), count .. " orbs: " .. rect.name .. " / " .. rects[other].name)
                    end
                end
                local middle = (layout.orbs[1].left + layout.orbs[count].right) / 2
                harness.truthy(math.abs(middle - 145) <= 1, count .. " orbs are centred")
                for index = 1, count do
                    local rect = layout.orbs[index]
                    local start = Arena.OrbPose(index, count, 0, 0)
                    harness.equal(start.alpha, 0, "hidden before its turn")
                    local early = Arena.OrbPose(index, count, (index - 1) * 0.12 + 0.05, 0)
                    harness.truthy(early.size < 20 and math.abs(early.x - 145) < 40 and math.abs(early.y - 100) < 40, "starts small near the tower")
                    local landed = Arena.OrbPose(index, count, (index - 1) * 0.12 + 0.9, 0)
                    harness.truthy(landed.landed, "landed after the spin")
                    harness.truthy(math.abs(landed.x - (rect.left + rect.right) / 2) < 0.5 and math.abs(landed.y - (rect.top + rect.bottom) / 2) < 0.5,
                        "lands on its place")
                    harness.truthy(landed.glow > 0.9, "glows when it lands")
                    local swinging = Arena.OrbPose(index, count, (index - 1) * 0.12 + 1.0, 0)
                    harness.truthy(math.abs(swinging.rotation) > 0.1, "swings after landing")
                    local still = Arena.OrbPose(index, count, 30, 0)
                    harness.truthy(math.abs(still.x - (rect.left + rect.right) / 2) < 3 and still.glow < 0.5, "settles to a slight sway")
                    local lifted = Arena.OrbPose(index, count, 30, 1)
                    harness.truthy(lifted.y < still.y - 5 and lifted.size > still.size and lifted.label == 1 and still.label == 0, "hover lifts and names")
                end
            end
        end)
    end,

    ["games ui: survivor element menu: element orbs, ability cards with the element line, Back, the HUD ring; give up while open"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 21
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena, Survivor = addon.GamesTab, addon.SurvivorArena, addon.Survivor
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            widgets.stake.Write(0)
            local run = assert(Arena.Start())
            run.items, run.choices = { bolt = 2, cleave = 1, thorns = 1, deflect = 1 }, nil
            run.level, run.xp = 4, run.xpNext
            Arena.Update(0.05)
            harness.equal(run.level, 5)
            widgets.cards[1].scripts.OnClick()   -- the level-up card, then the element menu
            harness.truthy(run.elementPrompt, "the element menu is open")
            harness.equal(widgets.cardTitle.text, "Pick an element")
            local first = run.choices[1].key
            harness.equal(widgets.cards[1].shown, false, "the element menu shows orbs, not cards")
            harness.equal(#widgets.orbs, 3)
            harness.truthy(widgets.orbs[1].shown and widgets.orbs[3].shown, "three element orbs")
            harness.equal(widgets.orbs[1].label.text, Arena.ELEMENT_TEXT[first].name)
            harness.equal(widgets.orbs[1].icon.texture, Survivor.ELEMENT_BY_KEY[first].icon)
            harness.equal(widgets.orbs[1].lines[2].text, "Element")
            widgets.orbs[1].scripts.OnEnter(widgets.orbs[1])
            harness.truthy(widgets.textBox.lines == widgets.orbs[1].lines, "an orb reads in the text box")
            harness.truthy(widgets.orbLayer.scripts.OnUpdate, "the orbs animate")
            widgets.orbLayer.scripts.OnUpdate(widgets.orbLayer, 0.5)
            widgets.orbs[1].scripts.OnLeave(widgets.orbs[1])
            widgets.orbLayer.scripts.OnUpdate(widgets.orbLayer, 2)
            harness.equal(widgets.orbs[1].label.alpha, 0, "the name hides when not hovered")
            widgets.orbs[1].scripts.OnEnter(widgets.orbs[1])
            widgets.orbLayer.scripts.OnUpdate(widgets.orbLayer, 0.5)
            harness.equal(widgets.orbs[1].label.alpha, 1, "the name shows on hover")
            widgets.orbs[1].scripts.OnClick()
            harness.equal(widgets.orbs[1].shown, false, "the orbs make room for the cards")
            harness.equal(widgets.orbLayer.scripts.OnUpdate, nil, "the orb animation stops")
            local count = #run.choices
            harness.truthy(count >= 1 and widgets.cards[1].shown and widgets.backButton.shown, "ability cards and Back shown")
            harness.equal(widgets.cards[count + 1].shown, false)
            harness.equal(widgets.cardTitle.text, "Pick an ability for " .. Arena.ELEMENT_TEXT[first].name)
            local key = run.choices[1].key
            local lines = widgets.cards[1].lines
            harness.equal(lines[1].text, Arena.ITEM_TEXT[key].name)
            harness.equal(lines[2].text, Arena.ELEMENT_TEXT[first].name)
            harness.equal(lines[3].text, Arena.ELEMENT_TEXT[first][Survivor.ElementTargetType(key)])
            harness.equal(widgets.cards[1].ring.shown, true, "the element ring on the card")
            widgets.backButton.scripts.OnClick()
            harness.equal(run.elementPrompt.element, nil, "Back to the element orbs")
            harness.truthy(widgets.orbs[1].shown and not widgets.cards[1].shown and not widgets.backButton.shown)
            widgets.orbs[1].scripts.OnClick()
            widgets.cards[1].scripts.OnClick()
            harness.equal(run.elements[key], first)
            harness.equal(run.choices, nil); harness.equal(widgets.cards[1].shown, false); harness.equal(widgets.cardTitle.shown, false)
            Arena.Update(0.05)
            local ringed = false
            for _, slots in pairs(widgets.itemSlots) do
                for _, slot in ipairs(slots) do
                    if slot.shown and slot.key == key then
                        ringed = slot.ring.shown
                        slot.scripts.OnEnter(slot)
                        harness.truthy(slot.tooltipLines[3] and slot.tooltipLines[3].text:find(Arena.ELEMENT_TEXT[first].name, 1, true),
                            "the slot tooltip names the element")
                    end
                end
            end
            harness.truthy(ringed, "the HUD slot wears the element ring")
            -- give up while the menu is open: the run ends cleanly, the menu goes away
            run.elementDue = 1
            run.items.nova = 1
            run.choices = { { key = "might", level = 1 } }
            Arena.Choose(1)
            harness.truthy(run.elementPrompt and widgets.orbs[1].shown, "a second menu")
            widgets.orbs[1].scripts.OnClick()
            Arena.Start()
            harness.equal(widgets.orbs[1].shown, false)
            harness.equal(Arena.state.run, nil)
            harness.equal(widgets.cards[1].shown, false); harness.equal(widgets.backButton.shown, false)
            harness.equal(widgets.cardTitle.shown, false); harness.equal(widgets.textBox.shown, false)
        end)
    end,

    ["games ui: survivor path menu: ten skill cards wrap to two rows and hide the HUD rows while open"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 41
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena, Survivor = addon.GamesTab, addon.SurvivorArena, addon.Survivor
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            widgets.stake.Write(0)
            local run = assert(Arena.Start())
            run.choices, run.items = nil, {}
            local skills = {}
            for _, item in ipairs(Survivor.ITEMS) do
                if item.kind ~= "upgrade" then skills[#skills + 1] = { key = item.key, level = 1, pick = "pathAbility" } end
                if #skills == Survivor.MAXIMUM.active + Survivor.MAXIMUM.passive then break end
            end
            for _, skill in ipairs(skills) do run.items[skill.key] = 1 end
            Arena.Update(0.05)
            for _, slot in ipairs(widgets.itemSlots.active) do harness.truthy(slot.shown or not slot.key, "HUD rows shown before") end
            local offer = Survivor.Offer
            Survivor.Offer = function() return skills end   -- the widest menu: one card per owned skill
            run.xp = run.xpNext
            Arena.Update(0.05)
            Survivor.Offer = offer
            local view, layout = Arena.Menu(run)
            harness.equal(#layout.rows, 2); harness.equal(layout.hideHud, true)
            harness.truthy(widgets.cards[#skills].shown, "every skill has a card")
            for _, slots in pairs(widgets.itemSlots) do
                for _, slot in ipairs(slots) do harness.equal(slot.shown, false, "the HUD rows hide under two rows of cards") end
            end
            harness.equal(view.kind, "pathAbility")
        end)
    end,

    ["games ui: survivor path menu: ability cards, path cards named Base - Path, Back, the pick and the skip X"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 33
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena, Survivor = addon.GamesTab, addon.SurvivorArena, addon.Survivor
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            widgets.stake.Write(0)
            local run = assert(Arena.Start())
            run.items, run.choices = { armor = 1, vitality = 2, undying = 1 }, nil
            run.elementDue, run.elementBank, run.pathDue = 0, 0, 1
            run.choices = { { key = "might", level = 1 } }
            Arena.Choose(1)
            harness.truthy(run.pathPrompt, "the path menu is open")
            harness.equal(widgets.cardTitle.text, "Choose a path")
            harness.equal(#run.choices, 2)
            harness.truthy(widgets.cards[1].shown and widgets.cards[2].shown and not widgets.cards[3].shown, "a card per ability with paths")
            harness.equal(widgets.backButton.shown, false, "no Back on the first step")
            harness.equal(widgets.cards[1].ring.shown, true, "the path ring")
            local lines = widgets.cards[1].lines
            harness.equal(lines[1].text, Arena.ITEM_TEXT.vitality.name)
            harness.equal(lines[3].text, Arena.PATH_TEXT.heartwood.name, "the card names the paths")
            harness.equal(lines[4].text, Arena.PATH_TEXT.colossus.name)
            widgets.cards[1].scripts.OnClick()
            harness.equal(run.pathPrompt.ability, "vitality")
            harness.equal(widgets.cardTitle.text, "Vitality: choose its path")
            harness.truthy(widgets.cards[1].shown and widgets.cards[2].shown and widgets.backButton.shown, "path cards and Back")
            harness.equal(widgets.cards[3].shown, false)
            harness.equal(widgets.cards[1].nameText.text, "Vitality - Heartwood")
            harness.equal(widgets.cards[1].icon.texture, Survivor.ITEM_BY_KEY.vitality.icon, "the card shows the ability it changes")
            harness.equal(widgets.cards[1].lines[1].text, "Vitality - Heartwood")
            harness.equal(widgets.cards[1].lines[3].text, Arena.PATH_TEXT.heartwood.description)
            widgets.backButton.scripts.OnClick()
            harness.equal(run.pathPrompt.ability, nil, "Back to the abilities")
            harness.truthy(widgets.cards[1].shown and not widgets.backButton.shown)
            harness.equal(widgets.cardTitle.text, "Choose a path")
            widgets.cards[1].scripts.OnClick()
            widgets.cards[1].scripts.OnClick()
            harness.equal(run.paths.vitality, "heartwood")
            harness.equal(run.choices, nil); harness.equal(widgets.cards[1].shown, false); harness.equal(widgets.cardTitle.shown, false)
            Arena.Update(0.05)
            -- from now on the ability shows as its path: level-up card, its hover text and the HUD slot
            run.choices = { { key = "vitality", level = 3 } }
            Arena.Choose(0)   -- nothing chosen: only redraw
            local card = Survivor.View.BuildMenu(run).cards[1]
            harness.equal(Arena.CardLines(card)[1].text, "Vitality - Heartwood")
            harness.equal(Arena.CardLines(card)[3].text, Arena.PATH_TEXT.heartwood.description)
            harness.equal(Arena.AbilityName(run, "vitality"), "Vitality - Heartwood")
            harness.equal(Arena.AbilityName(run, "bolt"), Arena.ITEM_TEXT.bolt.name)
            local named = false
            for _, slots in pairs(widgets.itemSlots) do
                for _, slot in ipairs(slots) do
                    if slot.shown and slot.key == "vitality" then
                        slot.scripts.OnEnter(slot)
                        named = slot.tooltipLines[1].text == "Vitality - Heartwood"
                    end
                end
            end
            harness.truthy(named, "the HUD slot names the path")
            -- a path menu with no ability left: skipped with the red X over the tower
            run.items.undying, run.choices = nil, nil
            run.pathDue = 1
            run.choices = { { key = "might", level = 2 } }
            Arena.Choose(1)
            harness.equal(run.pathPrompt, nil, "skipped")
            Arena.Update(0.05)
            harness.truthy(widgets.skipLines and widgets.skipLines[1].shown and widgets.skipLines[2].shown, "the X is drawn")
            harness.truthy(widgets.skipTitle.shown, "the notice names the menu")
            harness.equal(widgets.skipTitle.text, "Choose a path")
            harness.equal(widgets.skipText.text, "No abilities with a path left")
            local heldAt = run.time
            Arena.Update(0.5)
            harness.equal(run.time, heldAt, "the run holds while the notice shows")
            for _ = 1, 30 do addon.Animate.FinishTween("survivorPathSkip") end
            harness.equal(widgets.skipLines[1].shown, false, "the X goes away")
            harness.equal(widgets.skipTitle.shown, false, "the notice goes away")
            for _ = 1, 40 do Arena.Update(0.05) end
            harness.truthy(run.time > heldAt, "the run goes on by itself")
            Arena.Start()
            harness.equal(Arena.state.run, nil)
        end)
    end,

    ["games ui: survivor fireball paths: napalm ground and the flamesnake are drawn, then go out"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 7
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena = addon.GamesTab, addon.SurvivorArena
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            widgets.stake.Write(0)
            local function shown(pool)
                local count = 0
                for _, texture in ipairs(pool) do if texture.shown then count = count + 1 end end
                return count
            end
            for _, path in ipairs({ "napalm", "flamesnake" }) do
                local run = assert(Arena.Start())
                run.items, run.paths, run.choices = { fireball = 3 }, { fireball = path }, nil
                run.elementDue, run.pathDue = 0, 0
                local drawnGround, drawnSnake = 0, false
                for _ = 1, 400 do
                    Arena.Update(0.05)
                    if run.choices then Arena.Choose(1) end
                    if not Arena.state.run then break end
                    drawnGround = math.max(drawnGround, shown(widgets.zonePool))
                    for _, texture in ipairs(widgets.boltPool) do
                        if texture.shown and texture.weapon == "snake" then drawnSnake = true end
                    end
                    if drawnGround > 0 and (path == "napalm" or drawnSnake) then break end
                end
                harness.truthy(drawnGround > 0, path .. ": burning ground is drawn")
                if path == "flamesnake" then harness.truthy(drawnSnake, "the flamesnake is drawn") end
                if path == "napalm" then harness.truthy(shown(widgets.flamePool) > 0, "napalm flames turn inside the patch") end
                if Arena.state.run then
                    Arena.state.run.zones = {}
                    Arena.Update(0.01)
                    harness.equal(shown(widgets.zonePool), 0, path .. ": ground that went out is no longer drawn")
                    Arena.Start()
                end
            end
        end)
    end,

    ["games ui: survivor shadow bolt paths: imps, the black hole and its count pips are drawn, then go"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 7
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena = addon.GamesTab, addon.SurvivorArena
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            widgets.stake.Write(0)
            local function shown(pool)
                local count = 0
                for _, texture in ipairs(pool) do if texture.shown then count = count + 1 end end
                return count
            end
            local run = assert(Arena.Start())
            run.items, run.paths, run.choices = { shadow = 3 }, { shadow = "imps" }, nil
            run.elementDue, run.pathDue = 0, 0
            run.imps = { { id = 1, x = 40, y = 0, damage = 1, radius = 25, life = 3 } }
            Arena.Update(0.01)
            harness.truthy(shown(widgets.impPool) >= 2, "an imp is drawn")
            harness.equal(shown(widgets.voidPips), 0, "no count pips without the void path")
            run.paths.shadow, run.imps, run.voidKills = "void", {}, 3
            local field = addon.Survivor.Motion.Open(run, "void", -60, 20, 1)
            field.damage, field.core, field.tickIn = 1, 25, 0.5
            Arena.Update(0.01)
            harness.equal(shown(widgets.impPool), 0, "a gone imp is no longer drawn")
            harness.equal(shown(widgets.holePool), 4, "the black hole is drawn")
            harness.equal(shown(widgets.voidPips), addon.Survivor.VOID_KILLS, "the count pips show with the void path")
            harness.equal(widgets.voidPips[3].alpha, 1, "filled pips are lit")
            harness.truthy(widgets.voidPips[4].alpha < 1, "pips still to fill are dim")
            run.fields = {}
            Arena.Update(0.01)
            harness.equal(shown(widgets.holePool), 0, "a closed hole is no longer drawn")
        end)
    end,

    ["games ui: survivor thorns paths: vines on rooted monsters, the poison jump is drawn"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 9
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena = addon.GamesTab, addon.SurvivorArena
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            local widgets = Arena.widgets
            widgets.stake.Write(0)
            local function shown(pool)
                local count = 0
                for _, texture in ipairs(pool) do if texture.shown then count = count + 1 end end
                return count
            end
            local run = assert(Arena.Start())
            run.items, run.paths, run.choices = { thorns = 2 }, { thorns = "bramble" }, nil
            run.elementDue, run.pathDue = 0, 0
            run.enemies = {}
            Arena.Update(0.01)
            harness.truthy(widgets.thornsAura.shown, "the thorns ring shows")
            run.enemies = {
                { id = 1, kind = "spider", x = 60, y = 0, hp = 50, maxHp = 50, radius = 8, speed = 0, damage = 0, flash = 0,
                    slow = 0, root = 0.3, rooted = true },
                { id = 2, kind = "spider", x = -60, y = 0, hp = 50, maxHp = 50, radius = 8, speed = 0, damage = 0, flash = 0, slow = 0 },
            }
            Arena.Update(0.01)
            harness.equal(shown(widgets.vinePool), 1, "only the rooted monster wears vines")
            run.enemies[1].root = 0
            Arena.Update(0.01)
            harness.equal(shown(widgets.vinePool), 0, "the vines go when the root ends")
            run.paths.thorns = "venom"
            run.events[#run.events + 1] = { kind = "poisonjump", points = { { 60, 0 }, { -60, 0 } } }
            Arena.Update(0.01)
            harness.truthy(widgets.thornsAura.shown, "the venom ring shows")
        end)
    end,

    ["games ui: survivor barrier paths: the pulse, the whole-hit flash, sparks and the gold blast are drawn"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 9
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena = addon.GamesTab, addon.SurvivorArena
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            Arena.widgets.stake.Write(0)
            local run = assert(Arena.Start())
            run.items, run.paths, run.choices = { barrier = 2 }, { barrier = "bulwark" }, nil
            run.elementDue, run.pathDue = 0, 0
            run.enemies = {}
            run.events[#run.events + 1] = { kind = "shieldfull" }
            run.events[#run.events + 1] = { kind = "shieldbreak" }
            run.events[#run.events + 1] = { kind = "shieldblock" }
            Arena.Update(0.01)
            run.paths.barrier = "retribution"
            run.events[#run.events + 1] = { kind = "shieldspark", points = { { 0, 0 }, { 40, 10 } } }
            run.events[#run.events + 1] = { kind = "blast", x = 0, y = 0, radius = 55, weapon = "retribution" }
            Arena.Update(0.01)
            harness.equal(#run.events, 0, "every barrier event is taken and drawn without an error")
        end)
    end,

    ["games ui: survivor draws every alive monster; the draw pool is the alive cap"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local seed = 5
            addon.Api.Random = function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
            local GamesTab, Arena, Survivor = addon.GamesTab, addon.SurvivorArena, addon.Survivor
            harness.equal(Arena.MAXIMUM_DRAWN_ENEMIES, Survivor.MAXIMUM_ENEMIES, "the draw pool is the alive cap")
            GamesTab.Build(newWidget(world, "Frame"))
            GamesTab.widgets.gameButtons.survivor.scripts.OnClick()
            Arena.widgets.stake.Write(0)
            local run = assert(Arena.Start())
            run.items, run.time, run.choices = {}, 300, nil   -- no weapons, the fastest spawns: monsters pile up to the cap
            local frames = 0
            while run.backlog == 0 and frames < 2000 do
                frames = frames + 1
                run.hp, run.maxHp = 1e9, 1e9
                Arena.Update(0.05)
            end
            harness.equal(#run.enemies, Survivor.MAXIMUM_ENEMIES, "the cap is reached")
            harness.truthy(run.backlog > 0, "more spawns wait")
            local shown = 0
            for _, texture in ipairs(Arena.widgets.enemyPool) do if texture.shown then shown = shown + 1 end end
            harness.equal(shown, #run.enemies, "every alive monster is drawn")
            Arena.Start()   -- give up
        end)
    end,

    ["games ui: an unsupported animation type applies the end state and calls onDone once (RF6)"] = function(harness)
        withSetup(harness, { refusedTypes = { Alpha = true, Scale = true, Translation = true } }, function(addon, world)
            local Animate = addon.Animate
            local region = newWidget(world, "FontString"); region.alpha = 0
            local doneCount = 0
            Animate.FadeIn(region, 0.3, function() doneCount = doneCount + 1 end)
            harness.equal(doneCount, 1); harness.equal(region.alpha, 1); harness.truthy(region.shown)
            local glow = newWidget(world, "Texture")
            Animate.Glow(glow, 2, function() doneCount = doneCount + 1 end)
            harness.equal(doneCount, 2); harness.equal(glow.alpha, 0); harness.equal(glow.shown, false)
            Animate.Pulse(region, 1.2, 0.2, function() doneCount = doneCount + 1 end)
            Animate.Shake(region, 4, 4, function() doneCount = doneCount + 1 end)
            harness.equal(doneCount, 4); harness.equal(#world.played, 0)
            harness.equal(Animate.Supported("Alpha"), false); harness.equal(Animate.Supported("Rotation"), true)
        end)
    end,

    ["games ui: effects reuse one group per region, stop before replay and finish through OnFinished (K3, K7)"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local Animate = addon.Animate
            local region = newWidget(world, "FontString")
            local doneCount = 0
            Animate.FadeIn(region, 0.3, function() doneCount = doneCount + 1 end)
            local group = world.played[1]
            harness.truthy(group); harness.equal(doneCount, 0)
            Animate.FadeIn(region, 0.3, function() doneCount = doneCount + 10 end)
            harness.truthy(world.played[2] == group, "the same group is replayed"); harness.equal(group.stopCount, 2)
            harness.equal(#group.animations, 1, "built once")
            group.scripts.OnFinished(group)
            harness.equal(doneCount, 10, "only the latest run's onDone"); harness.equal(region.alpha, 1)
            group.scripts.OnFinished(group)
            harness.equal(doneCount, 10, "onDone runs once per run")
        end)
    end,

    ["games ui: an orbit circles its anchor from fixed pools until stopped; a new one with the same key replaces it"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local Animate = addon.Animate
            local layer, anchor = newWidget(world, "Frame"), newWidget(world, "Frame")
            layer.children = {}
            function layer:CreateTexture() local texture = newWidget(world, "Texture"); self.children[#self.children + 1] = texture; return texture end
            Animate.Orbit("aura", layer, anchor, { count = 10, motes = 4, ring = { path = "ring", size = 120 } })
            harness.equal(Animate.Orbiting("aura"), true)
            runTweens(addon, 1)
            harness.equal(Animate.Orbiting("aura"), true, "runs until stopped")
            local function created() return #layer.children end
            local textures = created()
            Animate.Orbit("aura", layer, anchor, { count = 10, motes = 4, ring = { path = "ring", size = 120 } })
            harness.equal(created(), textures, "the same key reuses its textures")
            Animate.Orbit("big", layer, anchor, { count = 999, motes = 999 })
            harness.truthy(created() - textures <= 24 + 12, "the counts are capped")
            Animate.StopOrbit("aura"); Animate.StopOrbit("big")
            harness.equal(Animate.Orbiting("aura"), false)
            for _, child in ipairs(layer.children) do harness.equal(child.shown, false, "every aura texture is hidden") end
            Animate.StopOrbit("aura")   -- stopping twice does nothing
        end)
    end,

    ["games ui: shake offsets add up to zero"] = function(harness)
        withSetup(harness, nil, function(addon)
            for _, count in ipairs({ 2, 3, 4, 7 }) do
                local sum = 0
                for _, offset in ipairs(addon.Animate.ShakeOffsets(4, count)) do sum = sum + offset end
                harness.equal(sum, 0, "count " .. count)
                harness.equal(#addon.Animate.ShakeOffsets(4, count), count)
            end
        end)
    end,

    ["games ui: a tween with the same key replaces the old one; a failing step ends the tween (RF3)"] = function(harness)
        withSetup(harness, nil, function(addon)
            local Animate = addon.Animate
            local calls = {}
            Animate.Tween("coin", 1, function() calls[#calls + 1] = "a" end, function() calls[#calls + 1] = "doneA" end)
            Animate._onUpdate(nil, 0.1)
            Animate.Tween("coin", 0.2, function(elapsed) calls[#calls + 1] = elapsed end, function() calls[#calls + 1] = "doneB" end)
            runTweens(addon, 1)
            harness.equal(calls[1], "a"); harness.equal(calls[#calls], "doneB")
            for _, call in ipairs(calls) do harness.truthy(call ~= "doneA", "the replaced tween's onDone must not run") end
            harness.equal(Animate.IsTweening("coin"), false)
            local ended = 0
            Animate.Tween("broken", 5, function() error("boom") end, function() ended = ended + 1 end)
            Animate._onUpdate(nil, 0.05)
            harness.equal(ended, 1); harness.equal(Animate.IsTweening("broken"), false)
        end)
    end,

    ["games ui: the tab builds, a click on a pick icon stores the flip before the coin moves; clicks are locked meanwhile"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            harness.truthy(widgets.coinButton and widgets.faceButtons and widgets.leaderboardList and widgets.feedList and widgets.coin)
            harness.equal(widgets.flipButton, nil, "no Flip button"); harness.equal(widgets.headsButton, nil, "no Heads button")
            harness.equal(widgets.coinBox.text, "1", "one AzeCoin, a single box")
            widgets.coinBox.text = "2"
            widgets.faceButtons.H.scripts.OnClick()
            local stored = addon.Games.Get("Me-R")
            harness.truthy(stored, "stored at the click, before any animation frame"); harness.equal(stored.total.won, 20000)
            harness.equal(GamesTab.state.pick, "H")
            harness.equal(widgets.coinButton.enabled, false); harness.equal(widgets.faceButtons.T.enabled, false)
            harness.truthy(GamesTab.state.flipping)
            harness.equal(world.fired[#world.fired], "GAMES_CHANGED")
            harness.equal(addon.db.ui.lastStakeCopper, 20000)
            -- a second click while the coin flies does nothing (and does not change the pick)
            harness.equal(GamesTab.Flip(), nil)
            widgets.faceButtons.T.scripts.OnClick()
            harness.equal(GamesTab.state.pick, "H", "the pick stays while the coin flies")
            harness.equal(addon.Games.Get("Me-R").total.wins + addon.Games.Get("Me-R").total.losses, 1)
            -- the leaderboard waits for the landing
            harness.equal(#widgets.leaderboardList.entries, 0)
            GamesTab.Refresh()
            harness.equal(#widgets.leaderboardList.entries, 0); harness.truthy(GamesTab.state.refreshPending)
            runTweens(addon, addon.CoinFlip.DURATION + 0.2)
            harness.equal(widgets.coinButton.enabled, true); harness.equal(widgets.faceButtons.H.enabled, true)
            harness.equal(GamesTab.state.flipping, false)
            harness.equal(#widgets.leaderboardList.entries, 1); harness.equal(#widgets.feedList.entries, 1)
            harness.equal(GamesTab.state.face, "H", "landed on heads (random 0.1)")
            local parts = widgets.coinParts
            harness.truthy(parts.emblem.H.shown and parts.rim.H.shown, "heads face shown")
            harness.truthy(not parts.emblem.T.shown and not parts.rim.T.shown, "tails face hidden")
            harness.truthy(widgets.resultText.text:find("2|r" .. addon.Model.COIN_MARKUP, 1, true), widgets.resultText.text); harness.equal(world.sounds, 1, "coin sound on a win")
        end)
    end,

    ["games ui: a refused flip shows the reason and starts no animation (R2, RF3)"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            for _, text in ipairs({ "100001", "-1" }) do
                widgets.coinBox.text = text
                harness.equal(GamesTab.Flip(), nil)
                harness.truthy(widgets.resultText.text:find("100000", 1, true), "error names the limit: " .. widgets.resultText.text)
            end
            harness.equal(addon.Animate.IsTweening("coin"), false); harness.equal(widgets.coinButton.enabled, true)
            harness.equal(addon.Games.Get("Me-R"), nil)
            addon.Store.db.readonly = true
            widgets.coinBox.text = "10"
            harness.equal(GamesTab.Flip(), nil)
            harness.truthy(widgets.resultText.text:find("read-only", 1, true))
        end)
    end,

    ["games ui: a loss shakes the coin and plays no sound; Today and This week switch the guild board"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local GamesTab = addon.GamesTab
            world.random = 0.9   -- tails
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            widgets.coinBox.text = "4"
            harness.equal(GamesTab.Flip().won, false)
            -- mid-flight both faces take turns: count the swaps the coin shows
            local swaps, previousFace = 0, GamesTab.state.face
            for _ = 1, 40 do
                addon.Animate._onUpdate(nil, addon.CoinFlip.DURATION / 40)
                if GamesTab.state.face ~= previousFace then swaps = swaps + 1; previousFace = GamesTab.state.face end
            end
            harness.truthy(swaps >= 3, "the coin shows both faces while it spins (" .. swaps .. " swaps)")
            runTweens(addon, 2)
            harness.equal(GamesTab.state.face, "T"); harness.truthy(widgets.coinParts.emblem.T.shown)
            harness.equal(world.sounds, 0)
            local shaken = false
            for _, group in ipairs(world.played) do
                if group.animations[1] and group.animations[1].kind == "Translation" then shaken = true end
            end
            harness.truthy(shaken, "a Translation (shake) group played")
            harness.equal(GamesTab.state.scope, "day"); harness.equal(widgets.dayButton.enabled, false); harness.equal(widgets.weekButton.enabled, true)
            harness.equal(#widgets.leaderboardList.entries, 0, "a loss is no streak"); harness.truthy(widgets.emptyText.shown)
            -- a streak from yesterday is on this week's board, not on today's
            local yesterday = addon.Utility.Now() - 86400
            local monday = addon.Boards.WeekKey(yesterday) == addon.Boards.WeekKey(addon.Utility.Now())
            addon.Boards.Submit("Me-R", "coin", 3, yesterday)
            GamesTab.Refresh()
            harness.equal(#widgets.leaderboardList.entries, 0)
            widgets.weekButton.scripts.OnClick()
            harness.equal(GamesTab.state.scope, "week"); harness.equal(addon.db.ui.gamesScope, "week")
            harness.equal(widgets.weekButton.enabled, false)
            harness.equal(#widgets.leaderboardList.entries, monday and 1 or 0)
        end)
    end,

    ["games ui: the game selector shows one panel and that game's own board; it is locked while a game runs"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            harness.truthy(widgets.panels.coin.shown and not widgets.panels.slots.shown, "the coin flip is the default game")
            harness.truthy(addon.SlotMachine.widgets.leverKnob, "the slot machine was built")
            harness.equal(addon.SlotMachine.widgets.spinButton, nil, "no Spin button: the knob spins")
            addon.Games.Flip("Me-R", 10000, "H", NOW, function() return 0.1 end)
            widgets.gameButtons.slots.scripts.OnClick()
            harness.equal(GamesTab.state.game, "slots"); harness.equal(addon.db.ui.gameKey, "slots")
            harness.truthy(widgets.panels.slots.shown and not widgets.panels.coin.shown)
            harness.equal(widgets.gameButtons.slots.enabled, false); harness.equal(widgets.gameButtons.coin.enabled, true)
            harness.equal(#widgets.leaderboardList.entries, 0, "the slot board does not list coin flips")
            harness.equal(widgets.netHeader.text, "Best"); harness.equal(widgets.playsHeader.text, "Reward")
            harness.equal(widgets.feedTitle.text, "Recent spins")
            addon.SlotMachine.widgets.stake.Write(5 * 10000)
            local spin = assert(addon.SlotMachine.Spin())
            harness.equal(widgets.gameButtons.coin.enabled, false, "selector locked while the reels turn")
            GamesTab.SelectGame("coin")
            harness.equal(GamesTab.state.game, "slots", "no switch mid-spin")
            runTweens(addon, addon.Slots.SpinDuration() + 0.2)
            harness.equal(widgets.gameButtons.coin.enabled, true)
            harness.equal(#widgets.leaderboardList.entries, spin.multiplier > 0 and 1 or 0,
                "a winning spin is on the slot board after the reels stopped")
        end)
    end,

    ["games ui: a spin is stored before the reels move, the reels land on the result and a win lights its lines"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local SlotMachine = addon.SlotMachine
            -- the same stop on every reel: every row line pays
            local stop
            for candidate = 1, #addon.Slots.STRIP do
                if addon.Slots.SymbolAt(candidate) == "bag" then stop = candidate break end
            end
            world.random = (stop - 0.5) / #addon.Slots.STRIP
            addon.GamesTab.Build(newWidget(world, "Frame"))
            addon.GamesTab.SelectGame("slots")
            local widgets = SlotMachine.widgets
            widgets.stake.Write(2 * 10000)
            local result = assert(SlotMachine.Spin())
            harness.truthy(addon.Games.Get("Me-R").slots, "stored at the click")
            harness.equal(widgets.leverKnob.enabled, false); harness.truthy(SlotMachine.state.spinning)
            harness.equal(SlotMachine.Spin(), nil, "no second spin while the reels turn")
            harness.equal(addon.Games.Get("Me-R").slots.total.wins + addon.Games.Get("Me-R").slots.total.losses, 1)
            -- halfway: reels are moving (motion blur visible on the first reel)
            for _ = 1, 10 do addon.Animate._onUpdate(nil, 0.05) end
            harness.truthy(widgets.reels[1].blur.alpha > 0, "motion blur while fast")
            runTweens(addon, addon.Slots.SpinDuration() + 0.2)
            harness.equal(widgets.leverKnob.enabled, true); harness.equal(SlotMachine.state.spinning, false)
            for reel = 1, 3 do
                for row = 1, 3 do
                    harness.equal(widgets.reels[reel].symbols[row].symbol, result.grid[row][reel], "cell " .. row .. "," .. reel)
                end
                harness.equal(widgets.reels[reel].blur.alpha, 0)
            end
            harness.truthy(result.multiplier > 0)
            runTweens(addon, 6)   -- the line cycle ends with every winning line shown
            for _, lineWin in ipairs(result.lines) do harness.truthy(widgets.paylines[lineWin.line].shown, "line " .. lineWin.line) end
            harness.truthy(widgets.cellGlows[1].shown == false or widgets.cellGlows[1].alpha >= 0)
            harness.truthy(widgets.resultText.text:find(addon.Model.COIN_MARKUP, 1, true), widgets.resultText.text)
            harness.equal(widgets.multiplierText.text, "x" .. result.multiplier)
            -- the next spin clears the old effects first
            world.random = 0.37
            SlotMachine.Spin()
            for _, line in ipairs(widgets.paylines) do harness.equal(line.shown, false) end
            harness.equal(widgets.multiplierText.text, "")
        end)
    end,

    ["games ui: a refused spin shows the reason and starts no reels"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            addon.GamesTab.Build(newWidget(world, "Frame"))
            local widgets = addon.SlotMachine.widgets
            widgets.stake.coinBox.text = "100001"
            harness.equal(addon.SlotMachine.Spin(), nil)
            harness.truthy(widgets.resultText.text:find("100000", 1, true), widgets.resultText.text)
            harness.equal(addon.Animate.IsTweening("slotReels"), false); harness.equal(widgets.leverKnob.enabled, true)
            harness.equal(addon.Games.Get("Me-R"), nil)
        end)
    end,

    ["games ui: landing and win effects run without errors (sparkles, ring, floating result, trail, reel flash)"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local failures = {}
            local realLog = addon.Log
            addon.Log = setmetatable({
                Protected = function(area, _, func, ...)
                    local ok, errorMessage = pcall(func, ...)
                    if not ok then failures[#failures + 1] = area .. ": " .. tostring(errorMessage) end
                    return ok
                end,
                Warning = function(area, _, details) failures[#failures + 1] = area .. ": " .. tostring(details and details.error) end,
            }, { __index = realLog })
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            for _, randomValue in ipairs({ 0.1, 0.9 }) do   -- a win, then a loss
                world.random = randomValue
                widgets.coinBox.text = "1"
                assert(GamesTab.Flip())
                for _ = 1, 10 do addon.Animate._onUpdate(nil, 0.05) end
                local ghosts = 0
                for _, ghost in ipairs(widgets.trail) do if ghost.shown then ghosts = ghosts + 1 end end
                harness.truthy(ghosts > 0, "the trail follows the coin in the air")
                runTweens(addon, addon.CoinFlip.DURATION)
                local expected = randomValue < 0.5 and "+" or "-"
                harness.equal(widgets.floatText.text:sub(1, 1), expected, "floating result " .. widgets.floatText.text)
                runTweens(addon, 3)
                harness.equal(widgets.floatText.shown, false, "the floating result fades out")
                for _, ghost in ipairs(widgets.trail) do harness.equal(ghost.shown, false) end
            end
            -- a slot win with every row paying
            local stop
            for candidate = 1, #addon.Slots.STRIP do
                if addon.Slots.SymbolAt(candidate) == "bag" then stop = candidate break end
            end
            world.random = (stop - 0.5) / #addon.Slots.STRIP
            GamesTab.SelectGame("slots")
            addon.SlotMachine.widgets.stake.Write(2 * 10000)
            assert(addon.SlotMachine.Spin())
            runTweens(addon, addon.Slots.SpinDuration() + 0.1)
            harness.equal(addon.SlotMachine.widgets.floatText.text:sub(1, 1), "+")
            runTweens(addon, 6)
            harness.equal(#failures, 0, "effect errors: " .. table.concat(failures, " | "))
            addon.Log = realLog
        end)
    end,

    ["games ui: the choice buttons are marked selected (flat buttons) and the board can be revealed"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local selected = {}
            local createButton = addon.UI.Widgets.CreateButton
            addon.UI.Widgets.CreateButton = function(...)
                local button = createButton(...)
                button.SetSelected = function(self, value) selected[self] = value end
                return button
            end
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            harness.equal(widgets.faceButtons.H.selected, true); harness.equal(widgets.faceButtons.T.selected, false)
            harness.equal(widgets.faceButtons.T.ring.shown, false, "only the picked face has its ring")
            harness.equal(selected[widgets.dayButton], true); harness.equal(selected[widgets.weekButton], false)
            harness.equal(selected[widgets.gameButtons.coin], true)
            widgets.faceButtons.T.scripts.OnClick()
            harness.equal(widgets.faceButtons.H.selected, false); harness.equal(widgets.faceButtons.T.selected, true)
            harness.equal(GamesTab.state.pick, "T")
            harness.truthy(GamesTab.state.flipping, "a pick icon flips right away")
            runTweens(addon, addon.CoinFlip.DURATION + 0.2)
            widgets.coinButton.scripts.OnClick()
            harness.truthy(GamesTab.state.flipping, "the coin flips again on the same pick"); harness.equal(GamesTab.state.pick, "T")
            runTweens(addon, addon.CoinFlip.DURATION + 0.2)
            widgets.gameButtons.slots.scripts.OnClick()
            harness.equal(selected[widgets.gameButtons.slots], true); harness.equal(selected[widgets.gameButtons.coin], false)
            GamesTab.RevealBoard()   -- stub lists have no rows: nothing to reveal, no error
        end)
    end,

    ["games ui: the pool's hover explains the daily win limit; a stake the limit would cut shows a warning"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local savedTooltip = _G.GameTooltip
            local shown = {}
            _G.GameTooltip = { SetOwner = function() end, Hide = function() end, Show = function() shown.visible = true end,
                SetText = function(_, text) shown.title, shown.lines = text, {} end,
                AddLine = function(_, text) shown.lines[#shown.lines + 1] = text end }
            local ok, problem = pcall(function()
                local GamesTab = addon.GamesTab
                GamesTab.Build(newWidget(world, "Frame"))
                local widgets = GamesTab.widgets
                harness.equal(widgets.limitText, nil, "no limit line in the header any more")
                widgets.balanceHover.scripts.OnEnter(widgets.balanceHover)
                harness.truthy(shown.title:find("Money pool", 1, true), shown.title)
                local text = table.concat(shown.lines, "\n")
                harness.truthy(text:find("Daily win limit", 1, true)); harness.truthy(text:find("Survivor: 0/500", 1, true), text)
                harness.equal(text:find("Coin flip:", 1, true), nil, "coin flip has no limit")
                harness.truthy(text:find("00:00 UTC", 1, true))
                -- a coin stake never warns about a limit; a survivor stake does once the limit is used up
                local row = widgets.coinStake
                row.Write(10 * 10000)
                harness.equal(row.UpdateWarning(), nil); harness.equal(row.warningButton.shown, false)
                local survivorRow = GamesTab.CreateStakeRow(newWidget(world, "Frame"), 0, 0, function() end,
                    function() return "survivor", 105, 105 end)
                survivorRow.Write(10 * 10000)
                harness.equal(survivorRow.UpdateWarning(), nil)
                addon.Wallet.Ledger().earned = 10000 * 10000
                addon.Wallet.BookCasino("Me-R", 500 * 10000, addon.Utility.Now(), "survivor")
                GamesTab.RefreshBalance()
                harness.equal(row.warningButton.shown, false, "coin flip has no limit")
                row = survivorRow
                harness.equal(row.warningButton.shown, true, "the balance refresh re-checks the stake")
                harness.equal(row.warningButton.warning.level, "warning")
                row.warningButton.scripts.OnEnter(row.warningButton)
                harness.equal(shown.title, "Daily win limit reached")
                -- free play and more than the pool
                row.Write(0)
                harness.equal(row.UpdateWarning().level, "note")
                row.Write(addon.Games.MAXIMUM_STAKE)
                addon.Wallet.Ledger().spent = addon.Wallet.Ledger().earned
                harness.equal(row.UpdateWarning().level, "error")
            end)
            _G.GameTooltip = savedTooltip
            if not ok then error(problem, 0) end
        end)
    end,
    ["games ui: a click on the money pool opens the wallet history, newest first; a second click closes it"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local widgets = GamesTab.widgets
            local now = addon.Utility.Now()
            assert(addon.Games.Flip("Me-R", 2 * 10000, "H", now - 300, function() return 0.1 end))
            assert(addon.Items.Buy("dashShield", "Me-R", now - 200))
            addon.Wallet.Earn("Me-R", 40 * 10000, "board", now - 100, "coin " .. addon.Boards.DayKey(now - 86400) .. " #2")
            harness.equal(widgets.wallet.shown, false)
            widgets.balanceHover.scripts.OnMouseUp(widgets.balanceHover)
            harness.equal(widgets.wallet.shown, true)
            local rows = widgets.walletList.entries
            harness.equal(#rows, 3); harness.equal(widgets.walletEmpty.shown, false)
            harness.equal(rows[1].text, "Daily guild board Coin flip: place 2"); harness.equal(rows[1].amount, 40 * 10000)
            local shown
            local savedLines = GamesTab.ShowLinesTooltip
            GamesTab.ShowLinesTooltip = function(_, title) shown = title end
            widgets.walletList.rows[1].scripts.OnEnter(widgets.walletList.rows[1])
            GamesTab.ShowLinesTooltip = savedLines
            harness.equal(shown, "Daily guild board Coin flip: place 2", "the hover shows a line that is cut off in the list")
            harness.equal(rows[2].text, "Shop: Dash Shield"); harness.equal(rows[2].amount, -3 * 10000)
            harness.equal(rows[3].text, "Coin flip"); harness.equal(rows[3].amount, 2 * 10000)
            widgets.balanceHover.scripts.OnMouseUp(widgets.balanceHover)
            harness.equal(widgets.wallet.shown, false)
        end)
    end,

    ["games ui: the runner makes no protected keyboard call in combat and hands the keys to the game when a fight starts"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local RunnerView = addon.RunnerView
            local combatFrame = RunnerView.combatFrame
            harness.truthy(combatFrame and combatFrame.scripts.OnEvent, "the runner listens to combat events")
            RunnerView.Build(newWidget(world, "Frame"))
            local area = RunnerView.widgets.area
            harness.truthy(area, "the play area was built")
            local calls, locked = {}, false
            area.EnableKeyboard = function(_, enabled)
                if locked then error("blocked: EnableKeyboard in combat") end
                calls[#calls + 1] = "keyboard " .. tostring(enabled)
            end
            area.SetPropagateKeyboardInput = function(_, passOn)
                if locked then error("blocked: SetPropagateKeyboardInput in combat") end
                calls[#calls + 1] = "propagate " .. tostring(passOn)
            end
            local savedLockdown = _G.InCombatLockdown
            _G.InCombatLockdown = function() return locked end
            local ok, problem = pcall(function()
                RunnerView.state.run = {}
                area.scripts.OnKeyDown(area, "SPACE")
                harness.equal(calls[#calls], "propagate false", "out of combat a jump key is kept from the game")
                -- the fight starts: the handler runs before the lockdown and passes every key on
                combatFrame.scripts.OnEvent(combatFrame, "PLAYER_REGEN_DISABLED")
                harness.equal(calls[#calls], "propagate true", "a fight hands the keys back to the game")
                locked = true
                local before = #calls
                area.scripts.OnKeyDown(area, "SPACE")
                harness.truthy(RunnerView.state.input.jump, "the run still sees the jump key in combat")
                area.scripts.OnKeyDown(area, "B")
                RunnerView.state.run = nil
                area.scripts.OnKeyDown(area, "SPACE")
                harness.equal(#calls, before, "no protected call in combat")
                -- the fight ends without an open run: the area stops listening
                locked = false
                combatFrame.scripts.OnEvent(combatFrame, "PLAYER_REGEN_ENABLED")
                harness.equal(calls[#calls], "keyboard false")
            end)
            _G.InCombatLockdown = savedLockdown
            RunnerView.state.run = nil
            if not ok then error(problem, 0) end
        end)
    end,
    ["games ui: Companion Surfer makes no protected keyboard call in combat; a run still gets its keys (RF1)"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local View, LaneRunner = addon.LaneRunnerView, addon.LaneRunner
            local combatFrame = View.combatFrame
            harness.truthy(combatFrame and combatFrame.scripts.OnEvent, "Companion Surfer listens to combat events")
            View.Build(newWidget(world, "Frame"))
            local area = View.widgets.area
            harness.truthy(area, "the play area was built")
            local calls, locked = {}, false
            area.EnableKeyboard = function(_, enabled)
                if locked then error("blocked: EnableKeyboard in combat") end
                calls[#calls + 1] = "keyboard " .. tostring(enabled)
            end
            area.SetPropagateKeyboardInput = function(_, passOn)
                if locked then error("blocked: SetPropagateKeyboardInput in combat") end
                calls[#calls + 1] = "propagate " .. tostring(passOn)
            end
            local savedLockdown = _G.InCombatLockdown
            _G.InCombatLockdown = function() return locked end
            local ok, problem = pcall(function()
                View.state.run = LaneRunner.New(1)
                area.scripts.OnKeyDown(area, "D")
                harness.equal(calls[#calls], "propagate false", "out of combat a lane key is kept from the game")
                harness.equal(View.state.run.queue[1], "right")
                area.scripts.OnKeyDown(area, "B")
                harness.equal(calls[#calls], "propagate true", "other keys pass through")
                combatFrame.scripts.OnEvent(combatFrame, "PLAYER_REGEN_DISABLED")
                harness.equal(calls[#calls], "propagate true", "a fight hands the keys back to the game")
                locked = true
                local before = #calls
                area.scripts.OnKeyDown(area, "W")
                harness.equal(View.state.run.queue[2], "jump", "the run still sees the jump key in combat")
                View.Update(0.05)
                View.Start()   -- gives up: the run ends in combat without a protected call
                harness.equal(View.state.run, nil)
                harness.equal(#calls, before, "no protected call in combat")
                locked = false
                combatFrame.scripts.OnEvent(combatFrame, "PLAYER_REGEN_ENABLED")
                harness.equal(calls[#calls], "keyboard false", "after the fight the area stops listening")
            end)
            _G.InCombatLockdown = savedLockdown
            View.state.run = nil
            if not ok then error(problem, 0) end
        end)
    end,

    ["games ui: both dash games start from an icon that turns into give up; the stats are two lines"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local Lanes, LaneRunner, Runner, RunnerView = addon.LaneRunnerView, addon.LaneRunner, addon.Runner, addon.RunnerView
            Lanes.Build(newWidget(world, "Frame"))
            RunnerView.Build(newWidget(world, "Frame"))
            -- Companion Surfer: the icon sits on the stake line and shows give up while a run is open
            local lanes = Lanes.widgets
            harness.equal(lanes.startButton.kind, "start")
            harness.equal(lanes.startButton.anchors[1][2], lanes.stake.warningButton, "the start icon sits on the stake line")
            harness.truthy(lanes.statsText.text:find("\n", 1, true), "two stats lines: " .. lanes.statsText.text)
            harness.truthy(lanes.statsText.text:find("^Best: 0 m\nToday: ") ~= nil, lanes.statsText.text)
            Lanes.state.run = LaneRunner.New(1)
            Lanes.Refresh()
            harness.equal(lanes.startButton.kind, "giveup"); harness.equal(lanes.startButton.tooltip, "Give up")
            Lanes.Start()
            harness.equal(Lanes.state.run, nil); harness.equal(lanes.startButton.kind, "start")
            -- Companion Dash: the same icon between the item toggles; during a run it gives up and books the distance
            local runner = RunnerView.widgets
            harness.equal(runner.startButton.kind, "start")
            harness.equal(runner.itemButtons[1].anchors[1][2], runner.startButton, "an item toggle left of the icon")
            harness.truthy(runner.statsText.text:find("\n", 1, true), "two stats lines: " .. runner.statsText.text)
            local run = Runner.New(Runner.BuildPool({}), 7, {})
            RunnerView.state.run = run
            runner.startButton:SetKind("giveup")
            run.distance = 120
            runner.startButton.scripts.OnClick()
            harness.equal(RunnerView.state.run, nil, "the icon gave up the run")
            harness.equal(runner.startButton.kind, "start"); harness.equal(runner.startButton.tooltip, "Run again")
            harness.equal(Runner.State().n, 1, "the given-up run is booked")
        end)
    end,

    ["games ui: Companion Surfer loads obstacle models ahead of view; an undrawn piece is never shown"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local View, LaneRunner = addon.LaneRunnerView, addon.LaneRunner
            local frame, actors = 0, {}
            world.loadFrames = 3
            -- a ModelScene whose actors are drawn `world.loadFrames` frames after they were made (the tram car's box as the client
            -- reports it: 3.4 m long once fitted)
            local savedCreate = _G.CreateFrame
            _G.CreateFrame = function(kind, ...)
                local widget = savedCreate(kind, ...)
                if kind ~= "ModelScene" then return widget end
                function widget:CreateActor()
                    local actor = { alpha = 1, made = frame }
                    function actor:GetActiveBoundingBox()
                        if frame - self.made < world.loadFrames then return nil end
                        return { x = -9.18, y = -5.68, z = -16.88 }, { x = 9.18, y = 5.68, z = 0.51 }
                    end
                    function actor:SetAlpha(value) self.alpha = value end
                    actors[#actors + 1] = actor
                    return actor
                end
                return widget
            end
            addon.Api.Clock = function() return frame / 60 end
            local ok, problem = pcall(function()
                View.Build(newWidget(world, "Frame"))
                _G.CreateFrame = savedCreate
                harness.truthy(View.widgets.propLoader and View.widgets.propScenes, "the prop scenes were built")
                for _ = 1, 10 do frame = frame + 1; View.PreloadProps() end
                -- the idle track warms the free scenes, a few loads a frame
                for _ = 1, 120 do frame = frame + 1; View.Update(1 / 60) end
                local warmed = 0
                for _, scene in ipairs(View.widgets.propScenes.free) do
                    if scene.Warm(197751, false) then warmed = warmed + 1 end
                end
                harness.equal(warmed, #View.widgets.propScenes.free, "every free scene holds a drawn train car")
                local speed = LaneRunner.MAXIMUM_SPEED
                LaneRunner.Step = function(stepped, seconds)
                    stepped.distance = stepped.distance + speed * seconds
                    LaneRunner.Extend(stepped.course, stepped.distance + LaneRunner.LOOKAHEAD)
                end
                -- the start, the staked distances and the densest course (shortest gaps), each at the top speed
                for _, stretch in ipairs({ { seed = 7, from = 0 }, { seed = 4, from = 3000 }, { seed = 1, from = 12000 } }) do
                    local run = LaneRunner.New(stretch.seed)
                    run.distance = stretch.from
                    LaneRunner.Extend(run.course, run.distance + LaneRunner.LOOKAHEAD)
                    View.state.run = run
                    View.ResetStats()
                    local shownUndrawn, ahead = 0, 0
                    for _ = 1, 60 * 40 do
                        frame = frame + 1
                        View.Update(1 / 60)
                        for _, obstacle in ipairs(run.course.obstacles) do
                            if obstacle.z - run.distance > LaneRunner.VISIBLE_DEPTH + 1
                                and View.widgets.propScenes.byKey[obstacle.id .. ":1:1"] then ahead = ahead + 1 end
                        end
                        for _, actor in ipairs(actors) do
                            if actor.alpha > 0 and actor.placed and frame - actor.made < world.loadFrames then shownUndrawn = shownUndrawn + 1 end
                        end
                    end
                    local stats, label = View.stats, "from " .. stretch.from .. " m: "
                    harness.equal(shownUndrawn, 0, label .. "no piece is shown before its model is drawn")
                    harness.truthy(ahead > 0, label .. "pieces beyond view hold a scene before they come into view")
                    harness.equal(stats.poolEmpty, 0, label .. ("the pool never ran dry (peak %d of %d)"):format(stats.peak, stats.scenes))
                    harness.equal(stats.late, 0, label .. ("no obstacle came into view before its models (late %d, %d frames)")
                        :format(stats.late, stats.lateFrames))
                    world.peak = math.max(world.peak or 0, stats.peak)
                    View.state.run = nil
                    View.Update(1 / 60)
                end
                local stats = View.stats
                -- the run ended: every piece's scene is free again
                harness.equal(#View.widgets.propScenes.free, stats.scenes, "all scenes are free after the run")
            end)
            _G.CreateFrame = savedCreate
            View.state.run = nil
            if not ok then error(problem, 0) end
            print(("    lane prefetch: peak %d scenes"):format(world.peak or -1))
        end)
    end,

    ["games ui: the Challenges game shows this week's run ranking in the sidebar, without day/week buttons"] = function(harness)
        withSetup(harness, nil, function(addon, world)
            local GamesTab = addon.GamesTab
            GamesTab.Build(newWidget(world, "Frame"))
            local weekKey = addon.Games.PeriodKey(addon.Utility.Now())
            local active = addon.Challenges.Week(weekKey).active
            addon.Games.AllRecords = function()
                return { ["A-R"] = { challenges = { [weekKey] = { run = { id = active, s = 30, f = 0 } } } },
                    ["Me-R"] = { challenges = { [weekKey] = { run = { id = active, s = 12, f = 1 } } } } }
            end
            GamesTab.SelectGame("challenges")
            local rows = GamesTab.widgets.leaderboardList.entries
            harness.equal(#rows, 2)
            harness.equal(rows[1].nameRaw, "A-R"); harness.equal(rows[1].text, "30 (running)")
            harness.equal(rows[1].reward, addon.Challenges.BY_ID[active].rewards[1])
            harness.equal(rows[2].mine, true); harness.equal(rows[2].text, "12")
            harness.equal(GamesTab.widgets.dayButton.shown, false)
            harness.truthy((world.challengeRefreshes or 0) >= 1, "the panel was refreshed")
            GamesTab.SelectGame("coin")
            harness.equal(GamesTab.widgets.dayButton.shown, true)
        end)
    end,
}
