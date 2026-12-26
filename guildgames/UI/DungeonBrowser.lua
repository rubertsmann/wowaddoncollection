local addonName, addon = ...

-- The dungeon browser: a full-screen map with every dungeon as one icon, in level order, and the raids without data
-- as locked icons. A drag moves the map (it stops softly at its edges and springs back). A click on a dungeon shows
-- its boss ring around the icon, drawn by DungeonRing's ring body without clicks: the browser only shows results, it
-- never starts a dialogue, a duel or a catch. One ring at a time: a click on another dungeon switches to it, a click
-- on the open one or on empty map closes it. Escape, the close button and combat close the browser. The layout comes
-- from Model.DungeonBrowserLayout.
---@class DungeonBrowserModule
local DungeonBrowser = {}
addon.DungeonBrowser = DungeonBrowser
local Model, Text = addon.Model, addon.Text

local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local LOCK_ICON = "Interface\\Buttons\\LockButton-Locked-Up"
local ROPE_ICON = "Interface\\Icons\\INV_Misc_Rope_01"
local CROWN_ICON = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local CHECK_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local GOLD = { 1, 0.82, 0.2 }
local RING_TWEEN, PAN_TWEEN = "dungeonBrowser.fly", "dungeonBrowser.pan"
local CLICK_SLOP = 5        -- pixels the cursor may move between press and release and still count as a click
local PAN_SECONDS = 0.25
local ICON_COLORS = { complete = { GOLD[1], GOLD[2], GOLD[3], 1 }, started = { 0.35, 0.9, 0.35, 0.95 },
    none = { 0.55, 0.55, 0.55, 0.9 }, raid = { 0.3, 0.3, 0.3, 0.8 } }

---@type { frame?: table, view?: table, canvas?: table, ring?: table, body?: table, title?: table, summary?: table, close?: table, cells: table[] }
local widgets = { cells = {} }
---@type { x: number, y: number, open?: integer, drag?: table, entries: table[], layout?: table, pan: integer }
local state = { x = 0, y = 0, entries = {}, pan = 0 }

local function hideTooltip()
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

-- The cursor in UIParent's coordinates (y up).
local function cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if not scale or scale <= 0 then scale = 1 end
    return (x or 0) / scale, (y or 0) / scale
end

local function viewSize()
    local view = widgets.view
    return math.max(1, view:GetWidth() or 1), math.max(1, view:GetHeight() or 1)
end

local function placeCanvas()
    widgets.canvas:ClearAllPoints()
    widgets.canvas:SetPoint("TOPLEFT", widgets.view, "TOPLEFT", -state.x, state.y)
end

-- Moves the map so the view's top left corner reaches `x`, `y` in `seconds` (eased; 0: at once).
local function panTo(x, y, seconds)
    state.pan = state.pan + 1
    local token, fromX, fromY = state.pan, state.x, state.y
    if not seconds or seconds <= 0 then
        state.x, state.y = x, y
        placeCanvas()
        return
    end
    addon.Animate.Tween(PAN_TWEEN, seconds, function(elapsed)
        if token ~= state.pan then return end
        local share = math.max(0, math.min(1, elapsed / seconds))
        local eased = 1 - (1 - share) ^ 3
        state.x, state.y = fromX + (x - fromX) * eased, fromY + (y - fromY) * eased
        placeCanvas()
    end)
end

local function springBack()
    local width, height = viewSize()
    local x, y = Model.DungeonBrowserClamp(state.x, state.y, state.layout, width, height)
    if x ~= state.x or y ~= state.y then panTo(x, y, PAN_SECONDS) end
end

------------------------------------------------------------------ the open ring

local function stopRing()
    if widgets.body then addon.DungeonRing.StopBody(widgets.body) end
end

-- With a ring open on cell `open`: the icons under its disc hide, the others dim; nil shows every icon again.
local function dimIcons(open)
    local covered = open and Model.DungeonBrowserCovered(state.layout, open, state.entries[open].total) or {}
    for index, cell in ipairs(widgets.cells) do
        if state.entries[index] then
            local hidden = covered[index] == true
            cell.button:SetShown(not hidden); cell.crown:SetShown(not hidden and state.entries[index].complete)
            cell.name:SetShown(not hidden); cell.count:SetShown(not hidden)
            cell.button:SetAlpha(open and index ~= open and 0.6 or 1)
        end
    end
end

-- Closes the open ring (nothing when none is open).
function DungeonBrowser.CloseRing()
    if not state.open then return end
    local key = state.entries[state.open] and state.entries[state.open].key
    state.open = nil
    stopRing()
    widgets.ring:Hide()
    dimIcons(nil)
    addon.Log.Information("dungeon.browser", "the ring closed", { key = key })
end

-- Shows the boss ring of entry `index` around its icon and moves the map so the ring is on screen.
---@param index integer
function DungeonBrowser.OpenRing(index)
    local entry, cell = state.entries[index], state.layout and state.layout.cells[index]
    if not (entry and cell) or entry.raid or entry.total == 0 then return end
    if state.open then DungeonBrowser.CloseRing() end
    local key = entry.key
    local progress = addon.DungeonRing.Progress(key)
    local states = Model.DungeonRingStates(entry.total, progress.beaten, addon.DungeonRing.Pending(key, progress.beaten))
    state.open = index
    widgets.ring:ClearAllPoints()
    widgets.ring:SetPoint("CENTER", widgets.canvas, "TOPLEFT", cell.cx, -cell.cy)
    addon.DungeonRing.ShowBody(widgets.body, key, states, entry.beaten .. " / " .. entry.total)
    widgets.ring:Show()
    dimIcons(index)
    local width, height = viewSize()
    local x, y = Model.DungeonBrowserFocus(state.layout, index, width, height)
    panTo(x, y, PAN_SECONDS)
    addon.Log.Information("dungeon.browser", "a ring opened", { key = key, beaten = entry.beaten, caught = entry.caught })
end

-- The key of the dungeon whose ring is open, or nil.
---@return string|nil
function DungeonBrowser.OpenKey()
    return state.open and state.entries[state.open] and state.entries[state.open].key or nil
end

------------------------------------------------------------------ drag and click

-- A press on the map, an icon or a portrait starts a drag; its release without movement is a click on `target`.
local function startDrag()
    local x, y = cursor()
    state.pan = state.pan + 1   -- a running pan stops where it is
    state.drag = { cursorX = x, cursorY = y, x = state.x, y = state.y, moved = false }
end

local function moveDrag()
    local drag = state.drag
    if not drag then return end
    local x, y = cursor()
    local dx, dy = x - drag.cursorX, y - drag.cursorY
    if not drag.moved and math.abs(dx) + math.abs(dy) < CLICK_SLOP then return end
    drag.moved = true
    local width, height = viewSize()
    local lowX, highX = Model.DungeonBrowserRange(state.layout.width, width)
    local lowY, highY = Model.DungeonBrowserRange(state.layout.height, height)
    state.x = Model.DungeonBrowserRubber(drag.x - dx, lowX, highX)
    state.y = Model.DungeonBrowserRubber(drag.y + dy, lowY, highY)
    placeCanvas()
end

---@param target { kind: "icon"|"map"|"portrait", index?: integer }
local function endDrag(target)
    local drag = state.drag
    if not drag then return end
    moveDrag()
    state.drag = nil
    if drag.moved then springBack() return end
    if target.kind == "icon" then
        local entry = state.entries[target.index]
        if not entry or entry.raid then return end
        if state.open == target.index then DungeonBrowser.CloseRing() else DungeonBrowser.OpenRing(target.index) end
    elseif target.kind == "map" and state.open then
        local x, y = cursor()
        local left, top = widgets.view:GetLeft(), widgets.view:GetTop()
        local onDisc = left and top and Model.DungeonBrowserOnDisc(state.layout, state.open, state.entries[state.open].total,
            x - left + state.x, top - y + state.y)
        if not onDisc then DungeonBrowser.CloseRing() end
    end
end

------------------------------------------------------------------ tooltips

local function bossTooltip(body, slot)
    if not (body.key and slot.index) then return end
    local index, locale = slot.index, addon.CreatureLibrary.clientLocale
    local boss = body.bosses[index]
    local progress = addon.DungeonRing.Progress(body.key)
    local caught = addon.DungeonRun.Caught(body.key)[boss.npc]
    local move = addon.DuelAbilities.BossSkill(boss.npc)
    local title, lines = Model.DungeonRingBossLines(boss, body.states[index], { browse = true, locale = locale,
        day = tonumber(progress.at[index]) and date("%Y-%m-%d", progress.at[index]) or nil,
        caughtDay = caught and date("%Y-%m-%d", caught) or nil, move = move and move.name or nil,
        previous = body.bosses[index - 1] })
    addon.DungeonRing.ShowLines(slot.button, title, lines)
end

local function iconTooltip(cell)
    local entry = state.entries[cell.index]
    if not entry then return end
    local title, lines = Model.DungeonBrowserIconLines(entry)
    if state.open == cell.index then lines[#lines] = nil end   -- its ring is open: no "click" line
    addon.DungeonRing.ShowLines(cell.button, title, lines)
end

------------------------------------------------------------------ building

local function placeRect(region, rect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", widgets.canvas, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end

-- The icon of place `index`, made once and reused: the round emblem in a coloured ring, a lock for the raids, a rope
-- badge while a catch waits, a crown when every boss is caught, the name and the count below.
local function cellAt(index)
    local cell = widgets.cells[index]
    if cell then return cell end
    local size = Model.DUNGEON_BROWSER_ICON
    local button = CreateFrame("Button", nil, widgets.canvas)
    button:SetSize(size, size)
    button:EnableMouse(true)
    local ring = addon.PetView.Shape(button, TEXTURES .. "Ring", size + 8, ICON_COLORS.none, "BORDER")
    local emblem = button:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(size - 6, size - 6); emblem:SetPoint("CENTER"); emblem:SetTexture(addon.DungeonBubble.ICON)
    addon.UIHelpers.MakeRound(emblem, button)
    local lock = button:CreateTexture(nil, "OVERLAY")
    lock:SetSize(22, 22); lock:SetPoint("CENTER"); lock:SetTexture(LOCK_ICON)
    local rope = button:CreateTexture(nil, "OVERLAY")
    rope:SetSize(20, 20); rope:SetPoint("TOPRIGHT", 4, 4); rope:SetTexture(ROPE_ICON)
    addon.UIHelpers.MakeRound(rope, button)
    local crown = widgets.canvas:CreateTexture(nil, "OVERLAY")
    crown:SetTexture(CROWN_ICON)
    local name = widgets.canvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetJustifyH("CENTER"); name:SetWordWrap(false)
    local count = widgets.canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetJustifyH("CENTER"); count:SetWordWrap(false)
    cell = { index = index, button = button, ring = ring, emblem = emblem, lock = lock, rope = rope, crown = crown, name = name, count = count }
    button:SetScript("OnMouseDown", startDrag)
    button:SetScript("OnMouseUp", function() endDrag({ kind = "icon", index = cell.index }) end)
    button:SetScript("OnEnter", function() addon.Log.Protected("dungeon.browser", "the dungeon tooltip failed", iconTooltip, cell) end)
    button:SetScript("OnLeave", hideTooltip)
    widgets.cells[index] = cell
    return cell
end

local function dressCell(cell, entry, rect)
    placeRect(cell.button, rect.icon)
    placeRect(cell.crown, rect.crown)
    placeRect(cell.name, rect.name)
    placeRect(cell.count, rect.count)
    local color = entry.raid and ICON_COLORS.raid or entry.complete and ICON_COLORS.complete
        or entry.beaten > 0 and ICON_COLORS.started or ICON_COLORS.none
    cell.ring:SetVertexColor(color[1], color[2], color[3], color[4])
    pcall(cell.emblem.SetDesaturated, cell.emblem, entry.raid == true)
    cell.emblem:SetAlpha(entry.raid and 0.5 or 1)
    if entry.raid then cell.lock:Show() else cell.lock:Hide() end
    if entry.pending > 0 then cell.rope:Show() else cell.rope:Hide() end
    if entry.complete then cell.crown:Show() else cell.crown:Hide() end
    cell.name:SetText(addon.Utility.Escape(entry.name))
    if entry.raid then cell.name:SetTextColor(0.55, 0.55, 0.55) else cell.name:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    cell.count:SetText(entry.raid and "" or (entry.beaten .. " / " .. entry.total))
    cell.button:SetAlpha(1)
    cell.button:Show(); cell.name:Show(); cell.count:Show()
end

local function build()
    if widgets.frame then return widgets.frame end
    local frameName = addon.FRAME_PREFIX .. "DungeonBrowser"
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetAllPoints(UIParent)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    local shade = frame:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(frame); shade:SetColorTexture(0.02, 0.02, 0.04, 0.94)

    -- the title bar: the emblem and title on the left, the totals in the middle, the close button on the right
    local bar = Model.DUNGEON_BROWSER_BAR
    local emblem = frame:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(bar - 8, bar - 8); emblem:SetPoint("TOPLEFT", 8, -4); emblem:SetTexture(addon.DungeonBubble.ICON)
    addon.UIHelpers.MakeRound(emblem, frame)
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", emblem, "RIGHT", 8, 0); title:SetWidth(240); title:SetJustifyH("LEFT"); title:SetWordWrap(false)
    title:SetText(Text["Dungeons"])
    local summary = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    summary:SetPoint("TOP", frame, "TOP", 0, -10); summary:SetWidth(320); summary:SetJustifyH("CENTER"); summary:SetWordWrap(false)
    local summaryHover = CreateFrame("Frame", nil, frame)
    summaryHover:SetAllPoints(summary)
    summaryHover:EnableMouse(true)
    summaryHover:SetScript("OnEnter", function(self)
        local totals = Model.DungeonBrowserSummary(state.entries)
        addon.DungeonRing.ShowLines(self, Text["Dungeons"], {
            { text = Text["Your dungeon results, and which dungeons are supported."] },
            { text = Text["Bosses beaten"] .. ": " .. totals.beaten .. " / " .. totals.total, color = { 0.35, 0.9, 0.35 } },
            { text = Text["Bosses caught"] .. ": " .. totals.caught .. " / " .. totals.total, color = { 0.35, 0.9, 0.35 } },
            { text = Text["Drag: move the map. Click a dungeon: its bosses."], color = { 0.7, 0.7, 0.7 } } })
    end)
    summaryHover:SetScript("OnLeave", hideTooltip)
    local close = addon.UI.Widgets.CreateIconButton(frame, "decline", 24, Text["Close"], function() DungeonBrowser.Close("button") end)
    close:SetPoint("TOPRIGHT", -8, -6)

    -- the map: a clipped view below the bar and the canvas inside it, moved by drags
    local view = CreateFrame("Frame", nil, frame)
    view:SetPoint("TOPLEFT", 0, -bar); view:SetPoint("BOTTOMRIGHT", 0, 0)
    pcall(view.SetClipsChildren, view, true)
    view:EnableMouse(true)
    view:SetScript("OnMouseDown", startDrag)
    view:SetScript("OnMouseUp", function() endDrag({ kind = "map" }) end)
    view:SetScript("OnUpdate", function() if state.drag then addon.Log.Protected("dungeon.browser", "dragging the map failed", moveDrag) end end)
    local canvas = CreateFrame("Frame", nil, view)
    canvas:SetSize(1, 1)

    -- the open ring, above the icons
    local ring = CreateFrame("Frame", nil, canvas)
    ring:SetFrameLevel((canvas:GetFrameLevel() or 1) + 20)
    ring:EnableMouse(false)   -- only its portraits take the mouse: a drag on the disc moves the map
    ring:Hide()

    widgets.frame, widgets.view, widgets.canvas, widgets.ring = frame, view, canvas, ring
    widgets.title, widgets.summary, widgets.close = title, summary, close
    widgets.body = addon.DungeonRing.NewBody(ring, { area = "dungeonBrowser", tween = RING_TWEEN, tooltip = bossTooltip,
        onMouseDown = startDrag, onMouseUp = function() endDrag({ kind = "portrait" }) end })

    table.insert(UISpecialFrames, frameName)
    frame:SetScript("OnHide", function()
        addon.Log.Protected("dungeon.browser", "closing the dungeon browser failed", DungeonBrowser.Close, "escape")
    end)
    frame:Hide()
    return frame
end

-- Reads the entries again and places every icon.
function DungeonBrowser.Refresh()
    if not widgets.frame then return end
    state.entries = Model.DungeonBrowserEntries(addon.CreatureLibrary.clientLocale)
    state.layout = Model.DungeonBrowserLayout(state.entries)
    widgets.canvas:SetSize(state.layout.width, state.layout.height)
    for index, entry in ipairs(state.entries) do dressCell(cellAt(index), entry, state.layout.cells[index]) end
    for index = #state.entries + 1, #widgets.cells do
        local cell = widgets.cells[index]
        cell.button:Hide(); cell.crown:Hide(); cell.name:Hide(); cell.count:Hide()
    end
    local totals = Model.DungeonBrowserSummary(state.entries)
    widgets.summary:SetText(("|T%s:14|t %d / %d    |T%s:14|t %d / %d"):format(CHECK_ICON, totals.beaten, totals.total,
        ROPE_ICON, totals.caught, totals.total))
end

-- Whether the browser is open.
---@return boolean
function DungeonBrowser.IsOpen() return widgets.frame ~= nil and widgets.frame:IsShown() == true end

-- Opens the browser (not in combat): centred on the dungeon I am inside, whose ring opens, else on the dungeon of my
-- level.
function DungeonBrowser.Open()
    if addon.Api.InCombat() then return end
    local frame = build()
    if addon.DungeonRing.Key() then addon.DungeonRing.Close("browser") end
    frame:Show()
    DungeonBrowser.Refresh()
    local inside = addon.Dungeons.BubbleDungeon(addon.Api.DungeonFacts())
    local index, open = Model.DungeonBrowserStart(state.entries, inside, addon.Api.PlayerLevel())
    local width, height = viewSize()
    local x, y = Model.DungeonBrowserFocus(state.layout, index, width, height)
    panTo(x, y, 0)
    if open then DungeonBrowser.OpenRing(index) end
    addon.Log.Information("dungeon.browser", "the dungeon browser opened", { inside = inside, dungeons = #state.entries })
end

-- Closes the browser (nothing when closed). `by` names the cause for the journal.
---@param by? string "button"|"escape"|"combat"|"toggle"
function DungeonBrowser.Close(by)
    if not (widgets.frame and widgets.frame:IsShown()) and not state.open then return end
    DungeonBrowser.CloseRing()
    state.drag = nil
    state.pan = state.pan + 1
    hideTooltip()
    if widgets.frame:IsShown() then widgets.frame:Hide() end
    addon.Log.Information("dungeon.browser", "the dungeon browser closed", { by = by or "?" })
end

-- Opens the browser, or closes it when open.
function DungeonBrowser.Toggle()
    if DungeonBrowser.IsOpen() then DungeonBrowser.Close("toggle") else DungeonBrowser.Open() end
end

local listener = CreateFrame("Frame")
pcall(listener.RegisterEvent, listener, "PLAYER_REGEN_DISABLED")
listener:SetScript("OnEvent", function()
    if DungeonBrowser.IsOpen() then DungeonBrowser.Close("combat") end
end)
