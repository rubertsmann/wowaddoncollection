-- The first steps tour (Core/View/Tour.lua): the steps and tips, what is remembered, the note and where it goes.

local function each(list, func) for _, entry in ipairs(list) do func(entry) end end

local function overlaps(first, second)
    return first.left < second.right and second.left < first.right and first.bottom < second.top and second.bottom < first.top
end

-- quoted words of a list in a source file, e.g. `Panel.VIEWS = { "a", "b" }`
local function listed(path, name)
    local handle = assert(io.open(path, "rb"))
    local source = handle:read("*a"); handle:close()
    local body = assert(source:match(name .. " = (%b{})"), name .. " in " .. path)
    local words = {}
    for word in body:gmatch('"([%w]+)"') do words[#words + 1] = word end
    return words
end

return {
    ["tour: a step for every tab of AZEcaught and every game, no key twice, every text short and in German"] = function(harness)
        local addon = harness.addon()
        local Tour = addon.Tour
        local views, games, keys = {}, {}, {}
        each(Tour.STEPS, function(step)
            harness.truthy(not keys[step.key], step.key .. " twice"); keys[step.key] = true
            if step.key == step.view then views[step.view] = true end
            if step.key == step.game then games[step.game] = true end
        end)
        for _, view in ipairs(listed("UI/AzeCaughtPanel.lua", "Panel.VIEWS")) do harness.truthy(views[view], "no step for the tab " .. view) end
        for _, game in ipairs({ "caught", "runner", "lanes", "challenges" }) do harness.truthy(games[game], "no step for " .. game) end
        for _, game in ipairs(addon.Games.ORDER) do harness.truthy(games[game], "no step for " .. game) end
        local tips = {}
        local german = addon.Locale.strings.deDE
        local function check(entry)
            local text = entry.text()
            harness.truthy(#text <= 110, entry.key .. " is too long"); harness.truthy(german[text], "no German for " .. text)
            harness.truthy(#german[text] <= 140, entry.key .. " is too long in German")
        end
        each(Tour.TIPS, function(tip)
            harness.truthy(not tips[tip.key], tip.key .. " twice"); tips[tip.key] = true
            check(tip)
        end)
        each(Tour.STEPS, check)
        harness.truthy(german[Tour.ReturnText()])
    end,

    ["tour: new players get it, others do not, and the choice stays"] = function(harness)
        local Tour = harness.addon().Tour
        local new, veteran = {}, {}
        harness.equal(Tour.State(new).step, nil)
        Tour.Decide(new, false); harness.equal(Tour.Current(new).key, "pet"); harness.truthy(Tour.HasTips(new))
        Tour.Decide(veteran, true); harness.equal(Tour.Current(veteran), nil); harness.truthy(not Tour.HasTips(veteran))
        Tour.Decide(new, true); harness.equal(Tour.Current(new).key, "pet", "decided once")
        Tour.Decide(veteran, false); harness.equal(Tour.Current(veteran), nil)
        Tour.Start(veteran)
        harness.equal(Tour.Current(veteran).key, "pet"); harness.truthy(Tour.HasTips(veteran), "shown again on request")
    end,

    ["tour: on, back and the end"] = function(harness)
        local Tour = harness.addon().Tour
        local ui = {}
        Tour.Start(ui)
        harness.equal(Tour.Counter(ui), "1/" .. #Tour.STEPS)
        harness.equal(Tour.Move(ui, -1).key, "pet", "nothing before the first")
        for index = 2, #Tour.STEPS do harness.equal(Tour.Move(ui, 1).key, Tour.STEPS[index].key) end
        harness.equal(Tour.Neighbour(ui, 1), nil)
        harness.equal(Tour.Move(ui, -1).key, Tour.STEPS[#Tour.STEPS - 1].key); Tour.Move(ui, 1)
        harness.equal(Tour.Move(ui, 1), nil); harness.equal(ui.tour.step, "done")
        harness.equal(Tour.Move(ui, -1), nil, "done stays done"); harness.equal(ui.tour.step, "done")
        Tour.Start(ui); Tour.SkipPetSteps(ui)
        harness.equal(Tour.Current(ui).key, "caught"); Tour.SkipPetSteps(ui); harness.equal(Tour.Current(ui).key, "caught")
    end,

    ["tour: broken saved values are repaired, tips are remembered one by one"] = function(harness)
        local Tour = harness.addon().Tour
        for _, junk in ipairs({ 5, "x", { step = 7, tips = "no" }, { step = "gone" }, { step = {} } }) do
            local ui = { tour = junk }
            harness.equal(Tour.State(ui).step, nil); harness.equal(Tour.Current(ui), nil)
            harness.truthy(not Tour.IsTipSeen(ui, "bag"))
        end
        local ui = {}
        Tour.MarkTip(ui, "bag"); Tour.MarkTip(ui, "unknown")
        harness.truthy(Tour.IsTipSeen(ui, "bag")); harness.truthy(not Tour.IsTipSeen(ui, "box")); harness.equal(ui.tour.tips.unknown, nil)
        Tour.EndTips(ui); harness.truthy(not Tour.HasTips(ui))
    end,

    ["tour: the note's parts never touch, for a step and a tip, short and long texts"] = function(harness)
        local Tour = harness.addon().Tour
        for _, isTip in ipairs({ true, false }) do
            for _, height in ipairs({ 0, 12, 36.4, 90 }) do
                local layout = Tour.NoteLayout(height, isTip)
                harness.equal(#layout.rects, isTip and 3 or 5)
                for index, rect in ipairs(layout.rects) do
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4, rect.name .. " inside")
                    for other = index + 1, #layout.rects do
                        local second = layout.rects[other]
                        harness.truthy(rect.right + 2 <= second.left or second.right + 2 <= rect.left or rect.bottom + 2 <= second.top
                            or second.bottom + 2 <= rect.top, rect.name .. " touches " .. second.name)
                    end
                end
            end
        end
    end,

    ["tour: arrow and note stay on the screen, off the target and off each other, wherever the target is"] = function(harness)
        local Tour = harness.addon().Tour
        local swing, half = Tour.ARROW_SWING, Tour.ARROW_SIZE / 2
        for _, screen in ipairs({ { 1024, 768 }, { 1366, 768 }, { 1844, 768 } }) do
            for _, size in ipairs({ { 14, 14 }, { 26, 20 }, { 120, 120 } }) do
                for _, side in ipairs({ "above", "below", "left", "right" }) do
                    for column = 0, 6 do
                        for row = 0, 6 do
                            local x, y = (screen[1] - size[1]) * column / 6, (screen[2] - size[2]) * row / 6
                            local target = { left = x, right = x + size[1], bottom = y, top = y + size[2] }
                            local spot = Tour.Place(target, side, Tour.NOTE_WIDTH, 80, screen[1], screen[2])
                            local place = ("%s %dx%d at %d,%d"):format(side, size[1], size[2], x, y)
                            local note, arrow = spot.note, spot.arrow
                            harness.truthy(note.left >= 0 and note.right <= screen[1] and note.bottom >= 0 and note.top <= screen[2], "off the screen: " .. place)
                            harness.truthy(not overlaps(note, target), "note over the target: " .. place)
                            for _, push in ipairs({ 0, swing }) do
                                local dx = spot.side == "right" and push or spot.side == "left" and -push or 0
                                local dy = spot.side == "above" and push or spot.side == "below" and -push or 0
                                local rect = { left = arrow.x + dx - half, right = arrow.x + dx + half, bottom = arrow.y + dy - half, top = arrow.y + dy + half }
                                harness.truthy(not overlaps(rect, target), "arrow over the target: " .. place)
                                harness.truthy(not overlaps(rect, note), "arrow over the note: " .. place)
                            end
                        end
                    end
                end
            end
        end
        harness.equal(Tour.Place({ left = -50, right = -10, bottom = 5, top = 20 }, "above", 220, 80, 1024, 768), nil, "off the screen")
        harness.equal(Tour.Place({ left = 500, right = 520, bottom = 400, top = 420 }, "left", 220, 80, 1024, 768).side, "left", "the wanted side when it fits")
    end,
}
