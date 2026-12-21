local _, addon = ...

-- Survivor relation map ("who affects what") in WoW: the map button at the top right of a pick menu opens it over the
-- arena. It draws Survivor.View.Relations (generated from survivor/src/view/relations.ts, the same graph the skills
-- page draws): the three groups with their family boxes, every ability and path bubble, the links between them as short
-- lines along their curves. The run's own abilities light up with their level and element; the links between them
-- glow and carry moving dots in the source's colour. Names show on hover (no labels on the map, so nothing overlaps).
-- Closes by the map button, its close button, Escape, or a pick. It never pauses or resumes the run (the menu does).
---@class SurvivorMapModule
local SurvivorMap = {}
addon.SurvivorMap = SurvivorMap

local Text = addon.Text
local Relations = addon.Survivor.View.Relations

local MAP_WIDTH = 480          -- the map's width on screen; the graph scales to it
local PAD, TITLE_ROW, CLOSE_SIZE = 10, 24, 16
local SEGMENTS = 8             -- short lines per link
local DOTS, DOT_SIZE, DOT_SPEED = 60, 7, 0.45   -- moving dots on lit links (at most), size, curve lengths a second
local FLASH_GAP = 0.3          -- seconds: one node flashes at most this often
local LEVEL_WIDTH, LEVEL_HEIGHT = 12, 10
local DIM_LINK = { 0.6, 0.55, 0.45, 0.13 }

-- where everything sits in the overlay (top-left origin, pixels): the frame, the title, the close button, the column
-- heads, the family boxes, the nodes and the level badges. Pure, so the offline tests check that nothing overlaps.
---@param graph table Relations.BuildGraph(true)
---@return table
function SurvivorMap.Layout(graph)
    local scale = MAP_WIDTH / graph.width
    local width = MAP_WIDTH + 2 * PAD
    local top = PAD + TITLE_ROW
    local layout = {
        scale = scale, top = top, left = PAD, width = width, height = top + graph.height * scale + PAD,
        title = { left = PAD, top = PAD, right = width - PAD - CLOSE_SIZE - 6, bottom = PAD + 14 },
        close = { left = width - PAD - CLOSE_SIZE, top = PAD - 1, right = width - PAD, bottom = PAD - 1 + CLOSE_SIZE },
        heads = {}, boxes = {}, nodes = {}, levels = {},
    }
    for index, column in ipairs(graph.columns) do
        layout.heads[index] = { group = column.group, left = PAD + column.x * scale, right = PAD + (column.x + column.w) * scale,
            top = top + 6, bottom = top + 18 }
    end
    for index, box in ipairs(graph.boxes) do
        layout.boxes[index] = { left = PAD + box.x * scale, top = top + box.y * scale, right = PAD + (box.x + box.w) * scale,
            bottom = top + (box.y + box.h) * scale, group = box.group }
    end
    for index, node in ipairs(graph.nodes) do
        local x, y, r = PAD + node.x * scale, top + node.y * scale, node.r * scale
        layout.nodes[index] = { key = node.key, x = x, y = y, r = r }
        if not node.path then   -- the level, at the node's lower right
            layout.levels[node.key] = { left = x + r * 0.45, top = y + r * 0.35, right = x + r * 0.45 + LEVEL_WIDTH,
                bottom = y + r * 0.35 + LEVEL_HEIGHT }
        end
    end
    return layout
end

---@type table built frames and the shown state (nil fields until Build ran)
local parts = {}
SurvivorMap.parts = parts

local function groupColor(group) return addon.Survivor.View.GROUP_COLORS[group] end

-- the hover tooltip of one node: its name in its group's colour, then what it does
---@param self table the node's hit frame
local function showTooltip(self)
    if not GameTooltip then return end
    local Arena = addon.SurvivorArena
    local path = addon.Survivor.PATH_BY_KEY[self.key]
    local item = path and path.of or self.key
    local name, description
    if path then
        local text = Arena.PATH_TEXT[self.key]
        name = Arena.ITEM_TEXT[item].name .. " - " .. (text and text.name or self.key)
        description = text and text.description
    else
        name, description = Arena.ITEM_TEXT[item].name, Arena.ITEM_TEXT[item].description
    end
    local color = path and addon.Survivor.View.PATH_COLOR or groupColor(addon.Survivor.ITEM_BY_KEY[item].kind)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(name, color[1], color[2], color[3])
    if description then GameTooltip:AddLine(description, 1, 1, 1, true) end
    GameTooltip:Show()
end

---@param texture table
---@param frame table
---@param x number
---@param y number
---@param size number
local function placeAt(texture, frame, x, y, size)
    texture:ClearAllPoints()
    texture:SetSize(size, size)
    texture:SetPoint("CENTER", frame, "TOPLEFT", x, -y)
end

-- Builds the overlay (hidden) on `panel`, over `arena`.
---@param panel table
---@param arena table
function SurvivorMap.Build(panel, arena)
    local Widgets, Helpers, GamesTab = addon.UI.Widgets, addon.UIHelpers, addon.GamesTab
    local graph = Relations.BuildGraph(true)
    local layout = SurvivorMap.Layout(graph)
    parts.graph, parts.layout = graph, layout

    local frame = CreateFrame("Frame", nil, panel)
    frame:SetSize(layout.width, layout.height)
    frame:SetPoint("TOP", arena, "TOP", 0, 24)
    if frame.SetFrameStrata then frame:SetFrameStrata("DIALOG") end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:EnableMouse(true)   -- clicks on the map stay on it
    frame:Hide()
    parts.frame = frame
    local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1); edge:SetColorTexture(0.55, 0.42, 0.2, 0.9)
    local plate = frame:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(0.06, 0.05, 0.03, 0.97)

    parts.title = Widgets.CreateFontString(frame, "GameFontNormal", "LEFT")
    parts.title:SetPoint("TOPLEFT", frame, "TOPLEFT", layout.title.left, -layout.title.top)
    parts.title:SetWidth(layout.title.right - layout.title.left); parts.title:SetWordWrap(false)
    parts.title:SetText(Text["Who affects what"])
    parts.close = Widgets.CreateIconButton(frame, "decline", CLOSE_SIZE, Text["Close"], function() SurvivorMap.Hide() end)
    parts.close:SetPoint("TOPLEFT", frame, "TOPLEFT", layout.close.left, -layout.close.top)

    for _, head in ipairs(layout.heads) do
        local label = Widgets.CreateFontString(frame, "GameFontNormalSmall", "CENTER")
        label:SetPoint("TOPLEFT", frame, "TOPLEFT", head.left, -head.top)
        label:SetWidth(head.right - head.left); label:SetWordWrap(false)
        label:SetText(addon.SurvivorArena.GROUP_STYLE[head.group].name)
        local color = groupColor(head.group)
        label:SetTextColor(color[1], color[2], color[3])
    end
    for _, box in ipairs(layout.boxes) do
        local color = groupColor(box.group)
        local fill = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        fill:SetPoint("TOPLEFT", frame, "TOPLEFT", box.left, -box.top)
        fill:SetSize(box.right - box.left, box.bottom - box.top)
        fill:SetColorTexture(color[1], color[2], color[3], 0.06)
    end

    -- the links: SEGMENTS short lines along each curve (a client without Line regions shows the nodes only)
    parts.links = {}
    pcall(function()
        for index, link in ipairs(graph.edges) do
            local lines, previous = {}, nil
            for step = 0, SEGMENTS do
                local point = Relations.CurvePoint(link.curve, step / SEGMENTS)
                local x, y = PAD + point[1] * layout.scale, layout.top + point[2] * layout.scale
                if previous then
                    local line = frame:CreateLine(nil, "BORDER")
                    line:SetStartPoint("TOPLEFT", frame, previous[1], -previous[2])
                    line:SetEndPoint("TOPLEFT", frame, x, -y)
                    lines[#lines + 1] = line
                end
                previous = { x, y }
            end
            parts.links[index] = lines
        end
    end)

    -- the nodes: a disc in the group's colour (the element's once it has one), the ability icon, a flash glow, the level
    parts.nodes = {}
    for _, spot in ipairs(layout.nodes) do
        local path = addon.Survivor.PATH_BY_KEY[spot.key]
        local node = { key = spot.key, path = path ~= nil }
        node.ring = frame:CreateTexture(nil, "ARTWORK", nil, 1)
        placeAt(node.ring, frame, spot.x, spot.y, 2 * spot.r + 4)
        GamesTab.MaskCircle(frame, node.ring)
        node.icon = frame:CreateTexture(nil, "ARTWORK", nil, 2)
        placeAt(node.icon, frame, spot.x, spot.y, 2 * spot.r)
        Helpers.SetTextureOr(node.icon, addon.Survivor.View.ItemIcon(spot.key).wow, { 0.5, 0.5, 0.5 })
        if node.icon.SetTexCoord then node.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        GamesTab.MaskCircle(frame, node.icon)
        node.glow = frame:CreateTexture(nil, "OVERLAY", nil, 1)
        placeAt(node.glow, frame, spot.x, spot.y, 4 * spot.r)
        node.glow:SetTexture(GamesTab.GLOW_TEXTURE); pcall(node.glow.SetBlendMode, node.glow, "ADD")
        node.glow:SetAlpha(0); node.glow:Hide()
        local level = layout.levels[spot.key]
        if level then
            node.level = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "CENTER")
            node.level:SetPoint("TOPLEFT", frame, "TOPLEFT", level.left, -level.top)
            node.level:SetSize(LEVEL_WIDTH, LEVEL_HEIGHT)
        end
        local hit = CreateFrame("Frame", nil, frame)
        hit:SetSize(2 * spot.r, 2 * spot.r); hit:SetPoint("CENTER", frame, "TOPLEFT", spot.x, -spot.y)
        hit:EnableMouse(true)
        hit.key = spot.key
        hit:SetScript("OnEnter", showTooltip)
        hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        node.flashedAt = -FLASH_GAP
        parts.nodes[spot.key] = node
    end

    -- the moving dots, one pool for every lit link
    parts.dots = {}
    for index = 1, DOTS do
        local dot = frame:CreateTexture(nil, "OVERLAY", nil, 2)
        dot:SetSize(DOT_SIZE, DOT_SIZE); dot:SetTexture(GamesTab.GLOW_TEXTURE); pcall(dot.SetBlendMode, dot, "ADD")
        dot:Hide()
        parts.dots[index] = dot
    end
    parts.lit, parts.clock = {}, 0

    -- Escape closes the map; every other key goes on to the game
    frame:SetScript("OnKeyDown", function(self, key)
        Helpers.PropagateKeys(self, key == "ESCAPE")
        if key == "ESCAPE" then SurvivorMap.Hide() end
    end)
    frame:SetScript("OnShow", function(self) Helpers.SetKeyboard(self, true) end)
    frame:SetScript("OnHide", function(self)
        Helpers.SetKeyboard(self, false)
        if GameTooltip then GameTooltip:Hide() end
    end)
    frame:SetScript("OnUpdate", function(_, elapsedSeconds) SurvivorMap.Update(elapsedSeconds) end)
end

-- Paints the map for `run`: owned nodes bright with their level and element, the rest dim, open path choices half lit,
-- links between owned nodes in the source's colour (a link the path dropped: red).
---@param run SurvivorRun|nil
function SurvivorMap.Refresh(run)
    if not parts.frame then return end
    local Survivor = addon.Survivor
    local view = Relations.LiveState(parts.graph, run and run.items or {}, run and run.paths or {}, run and run.elements or {})
    for key, node in pairs(parts.nodes) do
        local shown = view.nodes[key]
        local item = Survivor.ITEM_BY_KEY[key] or Survivor.ITEM_BY_KEY[Survivor.PATH_BY_KEY[key].of]
        local color = node.path and Survivor.View.PATH_COLOR or groupColor(item.kind)
        local element = shown.element and Survivor.ELEMENT_BY_KEY[shown.element]
        if element then color = element.color end
        local alpha = not shown.on and 0.3 or (shown.open and 0.65 or 1)
        node.ring:SetColorTexture(color[1], color[2], color[3], alpha); node.icon:SetAlpha(alpha)
        if node.icon.SetDesaturated then node.icon:SetDesaturated(not shown.on) end
        if node.level then node.level:SetText(shown.level > 0 and tostring(shown.level) or "") end
    end
    local lit = {}
    for index, lines in ipairs(parts.links) do
        local link, on = parts.graph.edges[index], view.lit[index]
        local color = on and Relations.EdgeColor(link) or DIM_LINK
        if on and link.kind == "fork" then color = Survivor.View.PATH_COLOR end
        for _, line in ipairs(lines) do
            line:SetColorTexture(color[1], color[2], color[3], on and 0.9 or DIM_LINK[4])
            line:SetThickness(on and 2 or 1)
        end
        if on and link.kind ~= "fork" then lit[#lit + 1] = index end
    end
    parts.lit = lit
end

-- Moves the dots along the lit links (one or two per link, at most DOTS); runs only while the map is shown.
---@param elapsedSeconds number
function SurvivorMap.Update(elapsedSeconds)
    parts.clock = parts.clock + elapsedSeconds
    local lit, layout = parts.lit, parts.layout
    local perLink = #lit > 0 and math.max(1, math.min(2, math.floor(DOTS / #lit))) or 0
    local count = math.min(DOTS, #lit * perLink)
    for index, dot in ipairs(parts.dots) do
        if index <= count then
            local linkIndex = lit[(index - 1) % #lit + 1]
            local link = parts.graph.edges[linkIndex]
            local phase = math.floor((index - 1) / #lit) / perLink
            local t = (parts.clock * DOT_SPEED + phase + linkIndex * 0.137) % 1
            local point = Relations.CurvePoint(link.curve, t)
            local color = Relations.EdgeColor(link)
            placeAt(dot, parts.frame, PAD + point[1] * layout.scale, layout.top + point[2] * layout.scale, DOT_SIZE)
            dot:SetVertexColor(color[1], color[2], color[3])
            dot:SetAlpha(math.sin(t * math.pi))   -- fades in at the source, out at the target
            dot:Show()
        else
            dot:Hide()
        end
    end
end

-- A run event: the striking ability (or its path) flashes, at most once per FLASH_GAP.
---@param event SurvivorEvent
---@param run SurvivorRun
function SurvivorMap.Ping(event, run)
    if not SurvivorMap.IsShown() then return end
    local key = Relations.PingKey(event, run.paths or {})
    local node = key and parts.nodes[key]
    if not node or parts.clock - node.flashedAt < FLASH_GAP then return end
    node.flashedAt = parts.clock
    addon.Animate.Flash("survivorMap:" .. key, node.glow, 0.9, 0.4)
end

---@return boolean
function SurvivorMap.IsShown() return parts.frame ~= nil and parts.frame:IsShown() and true or false end

---@param run SurvivorRun|nil
function SurvivorMap.Show(run)
    if not parts.frame then return end
    SurvivorMap.Refresh(run)
    parts.frame:Show()
    addon.Animate.FadeIn(parts.frame, 0.15)
    addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_ON" })
end

function SurvivorMap.Hide()
    if parts.frame and parts.frame:IsShown() then parts.frame:Hide() end
end

-- The menu's map button: opens the map for `run`, or closes it.
---@param run SurvivorRun|nil
function SurvivorMap.Toggle(run)
    if SurvivorMap.IsShown() then SurvivorMap.Hide() else SurvivorMap.Show(run) end
end
