-- Survivor pick menus (Survivor.View, generated from survivor/src/view): the icon table, the menu each run state shows,
-- the layout in the WoW arena, and the parity fixture the web build is held to (survivor/scripts/golden.mjs).
local Bots = dofile("tests/survivor_bots.lua")
local fixture = dofile("tests/fixtures/survivor_menus.lua")

local ARENA_WIDTH, ARENA_HEIGHT, HUD_TOP, FOOTER_TOP = 290, 200, 141, 182

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

local function apart(a, b, gap)
    return a.right + gap <= b.left or b.right + gap <= a.left or a.bottom + gap <= b.top or b.bottom + gap <= a.top
end

local function readText(path)
    local handle = assert(io.open(path, "rb"))
    local text = handle:read("*a")
    handle:close()
    return text
end

-- every locale key a part list uses (titles, "New!", "Lv {n}", "Element")
local function collectKeys(part, keys)
    if part.kind == "key" then
        keys[part.key] = true
        for _, param in pairs(part.params or {}) do collectKeys(param, keys) end
    end
end

-- a menu view of `count` cards of `kind` (only the count and kind matter to the layout)
local function viewOf(kind, count)
    local cards = {}
    for index = 1, count do cards[index] = { index = index } end
    return { kind = kind, back = kind == "target" or kind == "path", cards = cards, title = { kind = "raw", text = "" } }
end

return {
    ["survivor menus: every ability, path, element and the heal card has a WoW icon and a web glyph"] = function(harness)
        local Survivor = harness.addon().Survivor
        local View = Survivor.View
        harness.equal(#View.MissingIcons(), 0, "missing: " .. table.concat(View.MissingIcons(), ", "))
        for _, item in ipairs(Survivor.ITEMS) do harness.equal(View.ItemIcon(item.key).wow, item.icon, item.key) end
        harness.equal(View.ItemIcon("heal").glyph, "heart")
        for _, path in ipairs(Survivor.PATHS) do
            harness.equal(View.ItemIcon(path.key).wow, Survivor.ITEM_BY_KEY[path.of].icon, path.key .. " shows its ability")
        end
        for _, element in ipairs(Survivor.ELEMENTS) do harness.equal(View.ElementIcon(element.key).wow, element.icon, element.key) end
    end,

    ["survivor menus: the numbers around the arena: clock, bars, owned abilities by row, defenses"] = function(harness)
        local Survivor = harness.addon().Survivor
        local View = Survivor.View
        harness.equal(View.Clock(0), "0:00")
        harness.equal(View.Clock(65.9), "1:05")
        harness.equal(View.Clock(600), "10:00")
        harness.equal(View.Clock(-3), "0:00")
        local run = Survivor.NewRun("Bot", 0, seeded(5))
        local view = View.Hud(run)
        harness.equal(view.health, 1)
        harness.equal(view.minute, 0)
        harness.equal(view.paid, false)
        harness.equal(view.barrier, 0)
        harness.equal(view.frost, 0)
        harness.equal(#view.items, 0)
        run.hp, run.time = -5, Survivor.MAXIMUM_SECONDS + 1
        run.xp = run.xpNext * 2
        local first = {}
        for _, item in ipairs(Survivor.ITEMS) do
            if not first[item.kind] then first[item.kind] = item.key; run.items[item.key] = 2 end
        end
        run.items.thorns = 1
        view = View.Hud(run)
        harness.equal(view.health, 0)
        harness.equal(view.experience, 1)
        harness.equal(view.minute, 1)
        harness.equal(view.paid, true)
        harness.equal(view.thorns, true)
        local rows = {}
        for _, owned in ipairs(view.items) do
            rows[owned.kind] = (rows[owned.kind] or 0) + 1
            harness.equal(owned.index, rows[owned.kind], owned.key .. " takes the next place in its row")
            harness.equal(owned.level, run.items[owned.key])
        end
        harness.equal(view.items[1].key, first[view.items[1].kind])
    end,

    ["survivor menus: first pick, level-up and heal cards: titles, names, groups, pips and text lines"] = function(harness)
        local Survivor = harness.addon().Survivor
        local View = Survivor.View
        local run = Survivor.NewRun("Bot", 0, seeded(5))
        local view = View.BuildMenu(run)
        harness.equal(view.kind, "item")
        harness.equal(view.title.key, "Pick your first item")
        harness.equal(view.back, false)
        harness.equal(#view.cards, #run.choices)
        for index, card in ipairs(view.cards) do
            local item = Survivor.ITEM_BY_KEY[card.key]
            harness.equal(card.index, index)
            harness.equal(card.key, run.choices[index].key)
            harness.equal(card.group, item.kind)
            harness.equal(card.owned, 0)
            harness.equal(card.maximum, item.maximum)
            harness.equal(card.lines[1].parts[1].kind, "ability")
            harness.equal(card.lines[2].parts[3].key, "New!", "a new ability shows its group slot")
            harness.equal(card.lines[2].parts[4].text, " 1/" .. Survivor.MAXIMUM[item.kind])
        end
        assert(Survivor.Choose(run, 1))
        run.choices = Survivor.Offer(run)
        view = View.BuildMenu(run)
        harness.equal(view.title.key, "Level up! Pick an item")
        for _, card in ipairs(view.cards) do
            if (run.items[card.key] or 0) > 0 then
                harness.equal(card.lines[2].parts[3].key, "Lv {n}", "an owned ability shows its next level")
                harness.equal(card.owned, run.items[card.key])
            end
        end
        run.choices = { { key = "heal", level = 0 } }
        view = View.BuildMenu(run)
        local heal = view.cards[1]
        harness.equal(heal.pick, "heal")
        harness.equal(heal.maximum, 0, "the heal card has no pips")
        harness.equal(heal.group, nil)
        harness.equal(heal.icon.glyph, "heart")
        harness.equal(#heal.lines, 2, "name and what it does, no group line")
        run.choices = nil
        harness.equal(View.BuildMenu(run), nil, "no menu while nothing is to pick")
    end,

    ["survivor menus: element menu: orbs, then ability cards ringed in the element colour with Back, and Back again"] = function(harness)
        local Survivor = harness.addon().Survivor
        local View = Survivor.View
        local run = Survivor.NewRun("Bot", 0, seeded(9))
        run.elementDue = 1
        assert(Survivor.Choose(run, Bots.PICKS["weapon-first"](run)))
        local view = View.BuildMenu(run)
        harness.equal(view.kind, "element")
        harness.equal(view.title.key, "Pick an element")
        harness.equal(view.back, false)
        local element = view.cards[1].key
        harness.equal(view.cards[1].rim, Survivor.ELEMENT_BY_KEY[element].color)
        harness.equal(view.cards[1].lines[2].parts[1].key, "Element")
        assert(Survivor.Choose(run, 1))
        view = View.BuildMenu(run)
        harness.equal(view.kind, "target")
        harness.equal(view.title.key, "Pick an ability for {element}")
        harness.equal(view.title.params.element.key, element)
        harness.equal(view.back, true)
        for _, card in ipairs(view.cards) do
            harness.equal(card.element, element)
            harness.equal(card.ring, Survivor.ELEMENT_BY_KEY[element].color)
            harness.equal(card.rim, View.GROUP_COLORS[card.group])
            harness.equal(card.lines[3].parts[1].on, Survivor.ElementTargetType(card.key))
        end
        assert(Survivor.ElementBack(run))
        harness.equal(View.BuildMenu(run).kind, "element", "Back shows the same element cards")
    end,

    ["survivor menus: path menu: owned abilities with paths, then Ability - Path cards with Back"] = function(harness)
        local Survivor = harness.addon().Survivor
        local View = Survivor.View
        local run = Survivor.NewRun("Bot", 0, seeded(3))
        run.items.fireball, run.items.vitality = 2, 1
        run.pathDue = 1
        run.choices = { { key = "might", level = 1 } }
        assert(Survivor.Choose(run, 1))
        local view = View.BuildMenu(run)
        harness.equal(view.kind, "pathAbility")
        harness.equal(view.title.key, "Choose a path")
        harness.equal(view.back, false)
        harness.equal(#view.cards, 2)
        local fireball
        for _, card in ipairs(view.cards) do
            harness.equal(card.ring, View.PATH_COLOR)
            harness.equal(#card.lines, 2 + #Survivor.ITEM_BY_KEY[card.key].paths, "name, group, one line per path")
            if card.key == "fireball" then fireball = card end
        end
        harness.equal(fireball.owned, 2)
        assert(Survivor.Choose(run, fireball.index))
        view = View.BuildMenu(run)
        harness.equal(view.kind, "path")
        harness.equal(view.title.key, "{ability}: choose its path")
        harness.equal(view.title.params.ability.key, "fireball")
        harness.equal(view.back, true)
        for index, card in ipairs(view.cards) do
            harness.equal(card.key, Survivor.ITEM_BY_KEY.fireball.paths[index])
            harness.equal(card.name.key, "fireball")
            harness.equal(card.name.path, card.key, "named Ability - Path")
            harness.equal(card.icon.wow, Survivor.ITEM_BY_KEY.fireball.icon)
        end
        assert(Survivor.PathBack(run))
        harness.equal(View.BuildMenu(run).kind, "pathAbility")
    end,

    ["survivor menus: every locale key the menus use has a German line"] = function(harness)
        local Survivor = harness.addon().Survivor
        local View = Survivor.View
        local keys = {}
        for _, bot in ipairs(Bots.ORDER) do
            for seed = 1, 3 do
                local run = Survivor.NewRun("Bot", 0, seeded(seed))
                for step = 1, 30 do
                    run.choices = run.choices or Survivor.Offer(run)
                    local view = View.BuildMenu(run)
                    collectKeys(view.title, keys)
                    for _, card in ipairs(view.cards) do
                        for _, line in ipairs(card.lines) do
                            for _, part in ipairs(line.parts) do collectKeys(part, keys) end
                        end
                    end
                    if step % 3 == 0 then run.elementDue = run.elementDue + 1 end
                    if step % 5 == 0 then run.pathDue = run.pathDue + 1 end
                    Survivor.Choose(run, Bots.PICKS[bot](run))
                end
            end
        end
        for _, key in ipairs({ "Pick your first item", "Level up! Pick an item", "Pick an element", "New!", "Lv {n}",
            "Element" }) do
            harness.truthy(keys[key], "the walk uses " .. key)
        end
        local listed = {}
        for _, key in ipairs(View.MENU_KEYS) do listed[key] = true end
        local german = readText("Locales/deDE.lua")   -- English is the key itself
        for key in pairs(keys) do
            harness.truthy(listed[key], key .. " is in View.MENU_KEYS (the locale check reads that list)")
            harness.truthy(german:find("[" .. string.format("%q", key) .. "]", 1, true), "deDE has " .. key)
        end
    end,

    ["survivor menus: layout: 1..10 cards of every kind, Back and the map button keep apart, inside the arena and off the HUD rows and footer"] = function(harness)
        local View = harness.addon().Survivor.View
        for _, kind in ipairs({ "item", "target", "pathAbility", "path" }) do
            for count = 1, 10 do
                local label = kind .. " " .. count
                local layout = View.MenuLayout(viewOf(kind, count), ARENA_WIDTH, ARENA_HEIGHT, HUD_TOP)
                harness.equal(#layout.cards, count, label)
                local rects = { layout.title, layout.text, layout.map }
                if layout.back then rects[#rects + 1] = layout.back end
                harness.equal(layout.back ~= nil, kind == "target" or kind == "path", label .. ": Back")
                for _, card in ipairs(layout.cards) do rects[#rects + 1] = card end
                local floor = layout.hideHud and FOOTER_TOP or HUD_TOP
                for index, rect in ipairs(rects) do
                    harness.truthy(rect.left >= 4 and rect.top >= 2 and rect.right <= ARENA_WIDTH - 4 and rect.bottom <= floor,
                        label .. ": rect " .. index .. " inside (" .. rect.left .. "," .. rect.top .. "," .. rect.right .. "," .. rect.bottom .. ")")
                    for other = index + 1, #rects do
                        harness.truthy(apart(rect, rects[other], 2), label .. ": rects " .. index .. " / " .. other)
                    end
                end
                harness.equal(layout.hideHud, count > 5, label .. ": two rows only past five cards")
                local first = layout.cards[1]
                local rowEnd = layout.cards[layout.rows[1]]
                harness.truthy(math.abs((first.left + rowEnd.right) / 2 - ARENA_WIDTH / 2) <= 1, label .. ": the top row is centred")
                harness.truthy(layout.rows[1] >= (layout.rows[2] or 0), label .. ": the top row is the longer one")
                local face = layout.face
                local parts = { face.name, face.icon, face.pips }
                for index, rect in ipairs(parts) do
                    harness.truthy(rect.left >= 2 and rect.top >= 2 and rect.right <= first.right - first.left - 2
                        and rect.bottom <= first.bottom - first.top - 2, label .. ": face part " .. index .. " inside the card")
                    for other = index + 1, #parts do harness.truthy(apart(rect, parts[other], 1), label .. ": face " .. index .. " / " .. other) end
                end
                harness.truthy(face.icon.right - face.icon.left >= 20, label .. ": the icon stays readable")
            end
        end
        local orbs = View.MenuLayout(viewOf("element", 3), ARENA_WIDTH, ARENA_HEIGHT, HUD_TOP)
        harness.equal(#orbs.cards, 0, "the element orbs have their own layout")
        harness.equal(orbs.hideHud, false)
    end,

    ["survivor menus: the Lua build walks the recorded menus (the web build is held to the same hashes)"] = function(harness)
        local View = harness.addon().Survivor.View
        harness.equal(#fixture, #Bots.ORDER * 20, "one recorded walk per bot and seed (tools/survivor_menus.lua)")
        for _, recorded in ipairs(fixture) do
            local lines = View.ParityLines(Bots.PICKS[recorded.bot], recorded.seed)
            harness.equal(#lines, recorded.steps)
            harness.equal(View.Fnv(table.concat(lines, "\n")), recorded.hash,
                recorded.bot .. " seed " .. recorded.seed .. ": re-record with luajit tools/survivor_menus.lua after an intended change")
        end
    end,
}
