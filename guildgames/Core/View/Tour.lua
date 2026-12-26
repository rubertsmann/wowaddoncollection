local addonName, addon = ...

-- The first steps tour: a red arrow with a short note leads through every part of the addon, one step after the other;
-- one-time tips explain the things that only show up while playing. This file holds the steps, the tips, what is
-- remembered and where arrow and note go. Pure: no frames, no clock (UI/TourArrow.lua drives it).
---@class TourModule
local Tour = {}
addon.Tour = Tour

local Text = addon.Text

---@alias TourSide "above"|"below"|"left"|"right"

---@class TourStep
---@field key string saved in the settings
---@field place "pet"|"full" the minimal view or the full window
---@field game string|nil the game of the switch that is opened for it
---@field view string|nil the AzeCaught tab that is opened for it
---@field side TourSide the preferred side of the target
---@field text fun(): string

---@type TourStep[]
Tour.STEPS = {
    { key = "pet", place = "pet", side = "left",
        text = function() return Text["Your companion lives here. Without one, a click opens AzeCaught, where you catch your first."] end },
    { key = "switch", place = "pet", side = "above", text = function() return Text["This opens the full window with all games."] end },
    { key = "caught", place = "full", game = "caught", side = "above",
        text = function() return Text["AzeCaught: catch creatures in the world, raise them and let them fight."] end },
    { key = "companion", place = "full", game = "caught", view = "companion", side = "above",
        text = function() return Text["Your companion: feed it, play with it, train it and watch it grow."] end },
    { key = "abilities", place = "full", game = "caught", view = "abilities", side = "above",
        text = function() return Text["Abilities: choose the moves your companion uses in duels."] end },
    { key = "collection", place = "full", game = "caught", view = "collection", side = "above",
        text = function() return Text["Collection: every creature you met, your party and its box, and your duels."] end },
    { key = "dungeons", place = "full", game = "caught", view = "collection", side = "above",
        text = function() return Text["Dungeons: which bosses you can duel and catch, and what they teach."] end },
    { key = "arena", place = "full", game = "caught", view = "arena", side = "above",
        text = function() return Text["Arena: send your companions against those of your guild, with a wager if you like."] end },
    { key = "inventory", place = "full", game = "caught", view = "inventory", side = "above",
        text = function() return Text["Inventory: use what you bought or found."] end },
    { key = "coin", place = "full", game = "coin", side = "above",
        text = function() return Text["Coin flip: heads or tails for your stake."] end },
    { key = "slots", place = "full", game = "slots", side = "above",
        text = function() return Text["Slot machine: set a stake and spin."] end },
    { key = "survivor", place = "full", game = "survivor", side = "above",
        text = function() return Text["Companion Survivor: hold out against the waves and pick a new ability at each level."] end },
    { key = "runner", place = "full", game = "runner", side = "above",
        text = function() return Text["Companion Dash: run and jump with your companion. The distance counts for your guild's board."] end },
    { key = "lanes", place = "full", game = "lanes", side = "above",
        text = function() return Text["Companion Surfer: change lanes, jump and duck to run as far as you can."] end },
    { key = "challenges", place = "full", game = "challenges", side = "above",
        text = function() return Text["Challenges: weekly tasks in the world and timed runs against your guild."] end },
    { key = "wallet", place = "full", side = "below",
        text = function() return Text["Your AzeCoin. You win and spend them here only; they are not real gold."] end },
    { key = "leaderboard", place = "full", side = "above",
        text = function() return Text["The leaderboard: how your guild does in the open game."] end },
    { key = "changelog", place = "full", side = "below", text = function() return Text["What is new in each version."] end },
    { key = "grip", place = "full", side = "below",
        text = function() return Text["Drag this corner to make the window larger or smaller."] end },
    { key = "minimal", place = "full", side = "above",
        text = function() return Text["Back to the small view with your companion's portrait."] end },
    { key = "finish", place = "full", game = "caught", side = "above",
        text = function() return Text["That is all! Now catch a creature: weaken an enemy, click the rope icon above it, then finish it."] end },
}

---@class TourTip
---@field key string
---@field side TourSide
---@field anywhere boolean|nil also shown in combat and in dungeons
---@field text fun(): string

-- Things that only show up while playing, each explained once, the first of the list first.
---@type TourTip[]
Tour.TIPS = {
    { key = "bag", side = "above", anywhere = true,
        text = function() return Text["Your catch items: use one to make the catch easier."] end },
    { key = "bubble", side = "above", anywhere = true,
        text = function() return Text["Something about this dungeon. Click to read it."] end },
    { key = "npcduel", side = "above",
        text = function() return Text["This NPC has companions too. Click to challenge it to a duel."] end },
    { key = "playerduel", side = "above",
        text = function() return Text["This player has companions too. Click to challenge them to a duel."] end },
    { key = "rest", side = "right", text = function() return Text["An innkeeper heals your wounded companions."] end },
    { key = "box", side = "right", text = function() return Text["The companion box: choose who travels with you."] end },
    { key = "shop", side = "right",
        text = function() return Text["The shop: catch items, care items and spellbooks for your AzeCoin."] end },
    { key = "party", side = "above", text = function() return Text["Your party: change its order, or look into the box."] end },
    { key = "care", side = "left",
        text = function() return Text["The rings show what your companion needs. Click one to care for it."] end },
    { key = "train", side = "right", text = function() return Text["Train your companion here to make it stronger."] end },
    { key = "carousel", side = "below", text = function() return Text["The arrows switch between your companions."] end },
}

-- Shown at the way back to the current step while the player looks at something else.
---@return string
function Tour.ReturnText() return Text["Click here to go on with the tour."] end

local stepIndex, tipByKey = {}, {}
for index, step in ipairs(Tour.STEPS) do stepIndex[step.key] = index end
for _, tip in ipairs(Tour.TIPS) do tipByKey[tip.key] = tip end

Tour.DONE = "done"

------------------------------------------------------------------ what is remembered (db.ui.tour)

-- The saved state inside the window settings `ui`, repaired: `step` = the current step's key, "done", or nil while
-- it is not decided whether this player needs the tour; `tips` = the tips already seen.
---@param ui table
---@return { step: string|nil, tips: table<string, boolean> }
function Tour.State(ui)
    if type(ui.tour) ~= "table" then ui.tour = {} end
    local state = ui.tour
    if state.step ~= Tour.DONE and not stepIndex[state.step or ""] then state.step = nil end
    if type(state.tips) ~= "table" then state.tips = {} end
    return state
end

-- Decides once: a new player gets the tour, someone who already played does not (`/gg tour` shows it anyway).
---@param ui table
---@param hasPlayed boolean
function Tour.Decide(ui, hasPlayed)
    local state = Tour.State(ui)
    if state.step then return end
    if hasPlayed then Tour.EndTips(ui); state.step = Tour.DONE
    else state.step = Tour.STEPS[1].key end
end

-- From the first step, with every tip again.
---@param ui table
function Tour.Start(ui)
    local state = Tour.State(ui)
    state.step, state.tips = Tour.STEPS[1].key, {}
end

---@param ui table
function Tour.End(ui) Tour.State(ui).step = Tour.DONE end

---@param ui table
---@return TourStep|nil
function Tour.Current(ui)
    local index = stepIndex[Tour.State(ui).step or ""]
    return index and Tour.STEPS[index] or nil
end

-- The nearest step before (-1) or after (1) the current one.
---@param ui table
---@param direction 1|-1
---@return TourStep|nil
function Tour.Neighbour(ui, direction)
    local index = stepIndex[Tour.State(ui).step or ""]
    return index and Tour.STEPS[index + direction] or nil
end

-- One step on or back. After the last step the tour is done; before the first it stays.
---@param ui table
---@param direction 1|-1
---@return TourStep|nil the new current step
function Tour.Move(ui, direction)
    local state = Tour.State(ui)
    if not stepIndex[state.step or ""] then return nil end
    local step = Tour.Neighbour(ui, direction)
    if step then state.step = step.key elseif direction > 0 then state.step = Tour.DONE end
    return Tour.Current(ui)
end

-- The full window is open while a step in the minimal view waits: go on with the first step of the full window.
---@param ui table
function Tour.SkipPetSteps(ui)
    local step = Tour.Current(ui)
    while step and step.place == "pet" do step = Tour.Move(ui, 1) end
end

---@param ui table
---@return string "3/22"
function Tour.Counter(ui)
    return (stepIndex[Tour.State(ui).step or ""] or #Tour.STEPS) .. "/" .. #Tour.STEPS
end

---@param ui table
---@param key string
---@return boolean
function Tour.IsTipSeen(ui, key) return Tour.State(ui).tips[key] == true end

---@param ui table
---@param key string
function Tour.MarkTip(ui, key)
    if tipByKey[key] then Tour.State(ui).tips[key] = true end
end

---@param ui table
function Tour.EndTips(ui)
    for _, tip in ipairs(Tour.TIPS) do Tour.MarkTip(ui, tip.key) end
end

---@param ui table
---@return boolean
function Tour.HasTips(ui)
    for _, tip in ipairs(Tour.TIPS) do if not Tour.IsTipSeen(ui, tip.key) then return true end end
    return false
end

------------------------------------------------------------------ the note and where it goes

Tour.NOTE_WIDTH, Tour.NOTE_PADDING, Tour.NOTE_BUTTON = 220, 8, 18
Tour.ARROW_SIZE, Tour.ARROW_SWING = 26, 9
Tour.SCREEN_MARGIN = 4

-- The note's rectangles for a text of `textHeight` pixels (from its top left, y down). A tour step has a counter, back
-- and next; a tip only its tick; both the cross.
---@param textHeight number
---@param isTip boolean
---@return { width: number, height: number, rects: table[] }
function Tour.NoteLayout(textHeight, isTip)
    local width, padding, size = Tour.NOTE_WIDTH, Tour.NOTE_PADDING, Tour.NOTE_BUTTON
    local textBottom = padding + math.max(12, math.ceil(textHeight))
    local top = textBottom + 6
    local bottom = top + size
    local rects = { { name = "text", layer = "note", left = padding, right = width - padding, top = padding, bottom = textBottom } }
    local function button(name, fromRight)
        local right = width - padding - fromRight * (size + 8)
        rects[#rects + 1] = { name = name, layer = "note", left = right - size, right = right, top = top, bottom = bottom }
    end
    button("close", 0); button("next", 1)
    if not isTip then
        button("back", 2)
        rects[#rects + 1] = { name = "counter", layer = "note", left = padding, right = padding + 60, top = top, bottom = bottom }
    end
    return { width = width, height = bottom + padding, rects = rects }
end

---@class TourRect
---@field left number
---@field right number
---@field bottom number
---@field top number y up, as the client measures the screen

local OPPOSITE = { above = "below", below = "above", left = "right", right = "left" }
local OTHERS = { above = { "right", "left" }, below = { "right", "left" }, left = { "above", "below" }, right = { "above", "below" } }

local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

---@param target TourRect
---@param side TourSide
---@return number room between the target and the screen's edge
local function room(target, side, screenWidth, screenHeight)
    if side == "above" then return screenHeight - target.top end
    if side == "below" then return target.bottom end
    if side == "left" then return target.left end
    return screenWidth - target.right
end

-- Where the arrow and the note go around `target`: on `side`, or on another one when the screen has no room there.
-- nil when the target is off the screen.
---@param target TourRect
---@param side TourSide
---@param noteWidth number
---@param noteHeight number
---@param screenWidth number
---@param screenHeight number
---@return { side: TourSide, arrow: { x: number, y: number }, note: TourRect }|nil arrow = its centre at rest
function Tour.Place(target, side, noteWidth, noteHeight, screenWidth, screenHeight)
    local centerX, centerY = (target.left + target.right) / 2, (target.bottom + target.top) / 2
    if centerX < 0 or centerX > screenWidth or centerY < 0 or centerY > screenHeight then return nil end
    local margin = Tour.SCREEN_MARGIN
    local gap = Tour.ARROW_SIZE + Tour.ARROW_SWING + 4
    local function fits(candidate)
        local size = (candidate == "above" or candidate == "below") and noteHeight or noteWidth
        return room(target, candidate, screenWidth, screenHeight) >= gap + size + margin
    end
    local chosen
    for _, candidate in ipairs({ side, OPPOSITE[side], OTHERS[side][1], OTHERS[side][2] }) do
        if not chosen and fits(candidate) then chosen = candidate end
    end
    if not chosen then
        chosen = side
        for candidate in pairs(OPPOSITE) do
            if room(target, candidate, screenWidth, screenHeight) > room(target, chosen, screenWidth, screenHeight) then chosen = candidate end
        end
    end
    local left, bottom, arrowX, arrowY
    local half = Tour.ARROW_SIZE / 2 + 2
    if chosen == "above" or chosen == "below" then
        left = centerX - noteWidth / 2
        bottom = chosen == "above" and target.top + gap or target.bottom - gap - noteHeight
        arrowX, arrowY = centerX, chosen == "above" and target.top + half or target.bottom - half
    else
        left = chosen == "right" and target.right + gap or target.left - gap - noteWidth
        bottom = centerY - noteHeight / 2
        arrowX, arrowY = chosen == "right" and target.right + half or target.left - half, centerY
    end
    left = clamp(left, margin, math.max(margin, screenWidth - margin - noteWidth))
    bottom = clamp(bottom, margin, math.max(margin, screenHeight - margin - noteHeight))
    return { side = chosen, arrow = { x = arrowX, y = arrowY },
        note = { left = left, right = left + noteWidth, bottom = bottom, top = bottom + noteHeight } }
end
