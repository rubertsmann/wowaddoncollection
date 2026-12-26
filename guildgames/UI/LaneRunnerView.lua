local addonName, addon = ...

-- Companion Surfer, the lane runner's panel (rules and numbers: Core/Minigames/LaneRunner.lua).
--   play area: a strip track in perspective (near to far; a crest hides what lies behind it), trains, ramps and
--     barriers as game models (from textures until a model is drawn, or on a client without one), coins as icons, the
--     companion's model seen from behind, a chaser after a stumble. Every model piece has a 3D scene of its own whose
--     camera matches the projection; pieces, icons and textures are ordered by depth through their frame levels (one
--     shared scene does not sort its models reliably)
--   input: A/D or Left/Right switch lanes, W/Up/Space jump, S/Down roll, while a run is open (other keys pass through);
--     mouse: left/right third switch lanes, the middle jumps (top half) or rolls (bottom half)
--   below: the bet target, the stake with the start / give up icon on its line, the best distance and board places
--   (two lines), the last result
-- Without an active companion the panel is locked. A run pauses while the panel is hidden (no OnUpdate).
---@class LaneRunnerViewModule
local LaneRunnerView = {}
addon.LaneRunnerView = LaneRunnerView

local Text, Format = addon.Text, addon.Locale.Format
local LaneRunner = addon.LaneRunner

local AREA_WIDTH, AREA_HEIGHT = 290, 210
-- below the play area (pixels under its bottom edge): the stake row low enough that the start icon centred on it
-- clears the bet button above; the two stats lines and the result under the icon
local START_SIZE, STAKE_BELOW, STATS_BELOW, RESULT_BELOW = 34, 42, 76, 106
local STRIPS = 40
local IDLE_SPEED = 6                  -- meters per second the track scrolls while no run is open
local MODEL_SIZE = 78                 -- the runner's drawing space in pixels (the model has empty margins)
local CHASER_SIZE = 92
local CHASER_DEPTH = -2.4             -- meters: between the camera and the runner
local CHASER = { npc = 448, disp = 0 }   -- Hogger
local OBSTACLE_FRAMES = 24
local PROP_SCENES = 64                -- model pieces drawn or loading at once (a train is several cars, a high barrier three parts)
local PREFETCH_DEPTH = 40             -- meters beyond VISIBLE_DEPTH where pieces get their scene and load unseen (1 s at the top
                                      -- speed against an oncoming train)
local PREFETCH_PER_FRAME = 4          -- pieces ahead of view that may start loading their model in one frame
local PROP_LOAD_SECONDS = 5           -- a model not drawn by then is passed over for the part's next file
local COIN_FRAMES = 40
local COIN_METERS = 0.7
local FAR_FADE = 12                   -- meters before VISIBLE_DEPTH over which objects fade in
local DISC_TEXTURE = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\Disc"
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local RUNNER_ICON = "Interface\\Icons\\Ability_Hunter_Pet_Wolf"
local CHASER_ICON = "Interface\\Icons\\Ability_Hunter_Pet_Boar"
local KEYS = { A = "left", LEFT = "left", D = "right", RIGHT = "right", W = "jump", UP = "jump", SPACE = "jump",
    S = "roll", DOWN = "roll" }
local SKY = { 0.40, 0.58, 0.84 }
-- game models for the obstacles (world doodads by model file id), each fitted into its hitbox: `long` names the side the
-- model's longer side lies on, `turn` turns it further, `x`/`up` move it from the lane's middle (meters). A train is a
-- row of cars, as many as fit its length. `files` instead of `file`: the first one the client draws within
-- PROP_LOAD_SECONDS, else the next.
local PROPS = {
    train = { { file = 197751, fit = { height = LaneRunner.ROOF_HEIGHT, maxWidth = 2.4 }, long = "along" } },   -- Deeprun Tram car
    ramp = { { file = 198670, fit = { length = LaneRunner.RAMP_LENGTH, height = LaneRunner.ROOF_HEIGHT, maxWidth = 2.4 },
        long = "along" } },                                                                              -- wooden stairs
    low = { { file = 198012, fit = { width = 2.2, height = LaneRunner.LOW_TOP }, long = "across" } },     -- inn bench
    high = {   -- a force field (else an iron gate) from 1 to 3 m between two gateposts: duck under it
        { files = { 190680, 189492 }, fit = { width = 2.0, height = LaneRunner.HIGH_TOP - LaneRunner.HIGH_BOTTOM },
            long = "across", up = LaneRunner.HIGH_BOTTOM },
        { file = 189491, fit = { height = LaneRunner.HIGH_TOP + 0.2 }, x = -1.1 },
        { file = 189491, fit = { height = LaneRunner.HIGH_TOP + 0.2 }, x = 1.1 },
    },
}
-- train looks (body, roof, front), one per row
local TRAIN_COLORS = {
    { { 0.55, 0.16, 0.12 }, { 0.70, 0.30, 0.22 }, { 0.42, 0.10, 0.08 } },
    { { 0.16, 0.30, 0.55 }, { 0.30, 0.46, 0.70 }, { 0.10, 0.20, 0.42 } },
    { { 0.20, 0.42, 0.22 }, { 0.36, 0.58, 0.34 }, { 0.12, 0.30, 0.14 } },
    { { 0.40, 0.36, 0.30 }, { 0.58, 0.54, 0.46 }, { 0.28, 0.24, 0.20 } },
}

---@class LaneRunnerViewState
---@field run LaneRunnerRun|nil
---@field scroll number distance shown while idle
---@field cameraX number
---@field targetIndex integer 0: free run
---@field lastResult LaneRunnerResult|nil
---@field flat boolean draw the obstacles from textures even when their models are drawn (dev: `/ggd lane flat`)
---@field scene table|nil a dev scene (`/ggd lane scenes`): a hand-made run drawn frozen instead of the track
LaneRunnerView.state = { run = nil, scroll = 0, cameraX = 0, targetIndex = 0, lastResult = nil, flat = false, scene = nil }
-- dev: while a table, every drawn model piece and coin adds a line (`/ggd lane scenes` journals them)
LaneRunnerView.trace = nil

---@type table widgets (nil fields until Build ran)
local widgets = {}
LaneRunnerView.widgets = widgets

local money = addon.Model.MoneyText

------------------------------------------------------------------ drawing helpers

local function project(distance, depth, x, height)
    local screenX, screenY, scale = LaneRunner.Project(distance, depth, x, height, LaneRunnerView.state.cameraX)
    if not screenX then return nil end
    return { x = AREA_WIDTH / 2 + screenX, y = screenY, scale = scale }
end

-- Draws `texture` as the quad with these corners (upper left, lower left, upper right, lower right): the texture is
-- set to the corners' bounding box and each vertex is moved onto its corner. Clients without vertex offsets get the box.
---@return boolean drawn
local function quad(texture, upperLeft, lowerLeft, upperRight, lowerRight)
    if not (upperLeft and lowerLeft and upperRight and lowerRight) then texture:Hide() return false end
    local left = math.min(upperLeft.x, lowerLeft.x, upperRight.x, lowerRight.x)
    local right = math.max(upperLeft.x, lowerLeft.x, upperRight.x, lowerRight.x)
    local bottom = math.min(upperLeft.y, lowerLeft.y, upperRight.y, lowerRight.y)
    local top = math.max(upperLeft.y, lowerLeft.y, upperRight.y, lowerRight.y)
    if right - left < 0.5 or top - bottom < 0.5 then texture:Hide() return false end
    texture:ClearAllPoints()
    texture:SetPoint("BOTTOMLEFT", widgets.area, "BOTTOMLEFT", left, bottom)
    texture:SetSize(right - left, top - bottom)
    if texture.SetVertexOffset then
        pcall(texture.SetVertexOffset, texture, 1, upperLeft.x - left, upperLeft.y - top)
        pcall(texture.SetVertexOffset, texture, 2, lowerLeft.x - left, lowerLeft.y - bottom)
        pcall(texture.SetVertexOffset, texture, 3, upperRight.x - right, upperRight.y - top)
        pcall(texture.SetVertexOffset, texture, 4, lowerRight.x - right, lowerRight.y - bottom)
    end
    texture:Show()
    return true
end

---@param texture table
---@param color number[]
---@param shade? number
local function paint(texture, color, shade)
    shade = shade or 1
    texture:SetColorTexture(color[1] * shade, color[2] * shade, color[3] * shade, 1)
end

-- far = low: an object's frame level by its depth; the runner is above every object
---@param depth number
---@return integer
local function levelFor(depth)
    local base = addon.UIHelpers.FrameLevel(widgets.objects)
    return base + addon.Utility.Clamp(math.floor(LaneRunner.VISIBLE_DEPTH + 10 - depth), 1, 80)
end

---@param depth number
---@return number alpha
local function fadeFor(depth)
    return addon.Utility.Clamp((LaneRunner.VISIBLE_DEPTH - depth) / FAR_FADE, 0, 1)
end

------------------------------------------------------------------ track

---@param area table
local function buildTrack(area)
    local sky = area:CreateTexture(nil, "BACKGROUND", nil, 0)
    sky:SetAllPoints(); sky:SetColorTexture(SKY[1], SKY[2], SKY[3], 1)
    local glow = area:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetPoint("BOTTOMLEFT", 0, 60); glow:SetPoint("BOTTOMRIGHT", 0, 60); glow:SetHeight(70)
    glow:SetColorTexture(0.92, 0.80, 0.58, 0.45)
    widgets.strips = {}
    for index = 1, STRIPS do
        local strip = {
            ground = area:CreateTexture(nil, "BORDER", nil, index % 8),
            road = area:CreateTexture(nil, "ARTWORK", nil, index % 8),
            lines = { area:CreateTexture(nil, "OVERLAY"), area:CreateTexture(nil, "OVERLAY") },
        }
        widgets.strips[index] = strip
    end
end

local ROAD_HALF_WIDTH = 1.5 * LaneRunner.LANE_SPACING + 0.5

-- near to far; a strip is only drawn above everything nearer (a crest hides what lies behind it)
---@param distance number
local function drawTrack(distance)
    local nearest = -LaneRunner.CAMERA_BACK + LaneRunner.NEAR + 0.2
    local span = LaneRunner.VISIBLE_DEPTH - nearest
    local lowestFree, previous = 0, nil
    for index = 0, STRIPS do
        local depth = nearest + span * (index / STRIPS) ^ 1.8
        local left = project(distance, depth, -ROAD_HALF_WIDTH, 0)
        local right = project(distance, depth, ROAD_HALF_WIDTH, 0)
        local point = { depth = depth, left = left, right = right, y = left.y }
        if previous then
            local strip = widgets.strips[index]
            local bottom, top = math.max(previous.y, lowestFree), point.y
            if top > bottom + 0.01 then
                local band = math.floor((distance + previous.depth) / 3) % 2
                local shade = band == 0 and 1 or 0.88
                strip.ground:ClearAllPoints()
                strip.ground:SetPoint("BOTTOMLEFT", widgets.area, "BOTTOMLEFT", 0, bottom)
                strip.ground:SetSize(AREA_WIDTH, top - bottom)
                strip.ground:SetColorTexture(0.30 * shade, 0.50 * shade, 0.24 * shade, 1)
                strip.ground:Show()
                paint(strip.road, { 0.46, 0.40, 0.34 }, shade)
                quad(strip.road, { x = point.left.x, y = top }, { x = previous.left.x, y = bottom },
                    { x = point.right.x, y = top }, { x = previous.right.x, y = bottom })
                for side, line in ipairs(strip.lines) do
                    local laneEdge = (side * 2 - 3) * LaneRunner.LANE_SPACING / 2
                    local nearLine = project(distance, previous.depth, laneEdge, 0)
                    local farLine = project(distance, depth, laneEdge, 0)
                    local width = math.max(1, nearLine.scale * 0.08)
                    line:SetColorTexture(0.92, 0.90, 0.82, band == 0 and 0.85 or 0.35)
                    quad(line, { x = farLine.x - width / 2, y = top }, { x = nearLine.x - width / 2, y = bottom },
                        { x = farLine.x + width / 2, y = top }, { x = nearLine.x + width / 2, y = bottom })
                end
                lowestFree = top
            else
                strip.ground:Hide(); strip.road:Hide(); strip.lines[1]:Hide(); strip.lines[2]:Hide()
            end
        end
        previous = point
    end
    widgets.crestY = lowestFree
end

------------------------------------------------------------------ objects

---@param parent table
---@return table slot
local function buildObjectSlot(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    local slot = { frame = frame, faces = {} }
    for index = 1, 4 do slot.faces[index] = frame:CreateTexture(nil, "ARTWORK", nil, index) end
    frame:Hide()
    return slot
end

---@param slot table
local function hideSlot(slot)
    slot.id = nil
    slot.frame:Hide()
    for _, face in ipairs(slot.faces) do face:Hide() end
end

-- the near and far end of an object on screen (depths ahead of the runner), nil when nothing of it is visible
---@param distance number
---@param obstacle LaneRunnerObstacle
---@return number|nil near
---@return number|nil far
local function visibleSpan(distance, obstacle)
    local nearest = -LaneRunner.CAMERA_BACK + LaneRunner.NEAR + 0.1
    local near = math.max(obstacle.z - distance, nearest)
    local far = math.min(obstacle.z + obstacle.length - distance, LaneRunner.VISIBLE_DEPTH + 30)
    if far <= near or near > LaneRunner.VISIBLE_DEPTH then return nil, nil end
    return near, far
end

---@param slot table
---@param distance number
---@param obstacle LaneRunnerObstacle
---@param near number
---@param far number
local function drawTrain(slot, distance, obstacle, near, far)
    local colors = TRAIN_COLORS[obstacle.style or 1] or TRAIN_COLORS[1]
    local laneX = LaneRunner.LaneX(obstacle.lane)
    local left, right, roof = laneX - LaneRunner.TRAIN_HALF_WIDTH, laneX + LaneRunner.TRAIN_HALF_WIDTH, LaneRunner.ROOF_HEIGHT
    local front, top, side, window = slot.faces[1], slot.faces[2], slot.faces[3], slot.faces[4]
    -- the side that faces the camera
    local sideX = laneX > LaneRunnerView.state.cameraX + LaneRunner.TRAIN_HALF_WIDTH and left
        or laneX < LaneRunnerView.state.cameraX - LaneRunner.TRAIN_HALF_WIDTH and right or nil
    paint(side, colors[1], 0.8)
    if sideX then
        -- near and far edge are vertical; the far edge lies nearer the middle of the screen
        local nearBottom, nearTop = project(distance, near, sideX, 0), project(distance, near, sideX, roof)
        local farBottom, farTop = project(distance, far, sideX, 0), project(distance, far, sideX, roof)
        if sideX == left then
            quad(side, farTop, farBottom, nearTop, nearBottom)
        else
            quad(side, nearTop, nearBottom, farTop, farBottom)
        end
    else
        side:Hide()
    end
    paint(top, colors[2])
    quad(top, project(distance, far, left, roof), project(distance, near, left, roof),
        project(distance, far, right, roof), project(distance, near, right, roof))
    local frontVisible = obstacle.z - distance >= near - 0.01
    if frontVisible then
        paint(front, colors[3])
        quad(front, project(distance, near, left, roof), project(distance, near, left, 0),
            project(distance, near, right, roof), project(distance, near, right, 0))
        window:SetColorTexture(0.85, 0.92, 1, obstacle.moving and 1 or 0.75)
        if obstacle.moving then window:SetColorTexture(1, 0.92, 0.45, 1) end   -- an oncoming train has its lights on
        quad(window, project(distance, near, left + 0.3, roof - 0.5), project(distance, near, left + 0.3, roof - 1.3),
            project(distance, near, right - 0.3, roof - 0.5), project(distance, near, right - 0.3, roof - 1.3))
    else
        front:Hide(); window:Hide()
    end
end

---@param slot table
---@param distance number
---@param obstacle LaneRunnerObstacle
---@param near number
---@param far number
local function drawRamp(slot, distance, obstacle, near, far)
    local laneX = LaneRunner.LaneX(obstacle.lane)
    local left, right = laneX - LaneRunner.TRAIN_HALF_WIDTH, laneX + LaneRunner.TRAIN_HALF_WIDTH
    local function heightAt(depth)
        return LaneRunner.ROOF_HEIGHT * addon.Utility.Clamp((distance + depth - obstacle.z) / obstacle.length, 0, 1)
    end
    paint(slot.faces[1], { 0.58, 0.42, 0.24 })
    quad(slot.faces[1], project(distance, far, left, heightAt(far)), project(distance, near, left, heightAt(near)),
        project(distance, far, right, heightAt(far)), project(distance, near, right, heightAt(near)))
    -- two rails up the ramp
    for index, railX in ipairs({ left + 0.25, right - 0.25 }) do
        local rail = slot.faces[index + 1]
        rail:SetColorTexture(0.30, 0.22, 0.12, 1)
        quad(rail, project(distance, far, railX - 0.08, heightAt(far) + 0.02), project(distance, near, railX - 0.08, heightAt(near) + 0.02),
            project(distance, far, railX + 0.08, heightAt(far) + 0.02), project(distance, near, railX + 0.08, heightAt(near) + 0.02))
    end
    slot.faces[4]:Hide()
end

---@param slot table
---@param distance number
---@param obstacle LaneRunnerObstacle
---@param near number
local function drawBarrier(slot, distance, obstacle, near)
    local laneX = LaneRunner.LaneX(obstacle.lane)
    local left, right = laneX - LaneRunner.BARRIER_HALF_WIDTH, laneX + LaneRunner.BARRIER_HALF_WIDTH
    local bottom, top = 0, LaneRunner.LOW_TOP
    if obstacle.kind == "high" then bottom, top = LaneRunner.HIGH_BOTTOM, LaneRunner.HIGH_BOTTOM + 0.7 end
    local board, stripe, postLeft, postRight = slot.faces[1], slot.faces[2], slot.faces[3], slot.faces[4]
    board:SetColorTexture(0.85, 0.82, 0.76, 1)
    quad(board, project(distance, near, left, top), project(distance, near, left, bottom),
        project(distance, near, right, top), project(distance, near, right, bottom))
    stripe:SetColorTexture(0.78, 0.16, 0.10, 1)
    local middle = (bottom + top) / 2
    quad(stripe, project(distance, near, left, middle + 0.12), project(distance, near, left, middle - 0.12),
        project(distance, near, right, middle + 0.12), project(distance, near, right, middle - 0.12))
    local postTop = obstacle.kind == "high" and LaneRunner.HIGH_TOP or top
    for index, post in ipairs({ postLeft, postRight }) do
        local postX = index == 1 and left or right - 0.15
        post:SetColorTexture(0.30, 0.28, 0.26, 1)
        quad(post, project(distance, near, postX, postTop), project(distance, near, postX, 0),
            project(distance, near, postX + 0.15, postTop), project(distance, near, postX + 0.15, 0))
    end
end

local loadStarted = {}   -- model file id -> clock of its first request

-- The file a part is drawn from: its `file`, or the first of its `files` the client drew (one still loading within
-- PROP_LOAD_SECONDS holds the later ones back). nil while none is drawn.
---@param part table
---@return integer|nil
local function partFile(part)
    local loader = widgets.propLoader
    if part.file then return loader.Ready(part.file) and part.file or nil end
    local now = addon.Api.Clock()
    for _, file in ipairs(part.files) do
        if loader.Ready(file) then return file end
        loadStarted[file] = loadStarted[file] or now
        if now - loadStarted[file] < PROP_LOAD_SECONDS then return nil end
    end
    return nil
end

-- The yaw that lays a part's longer side as `part.long` says (with `part.turn` added).
---@param part table
---@param file integer
---@return number
local function partYaw(part, file)
    local box = addon.ModelView.propBoxes[file]
    local yaw = part.turn or 0
    if not box or not part.long then return yaw end
    local longerAlongX = box[4] - box[1] >= box[5] - box[2]
    if longerAlongX ~= (part.long == "along") then yaw = yaw + math.pi / 2 end
    return yaw
end

-- The scene that draws the model piece `key` this frame (the one it had last frame when it can), ordered by `depth`.
---@param key string
---@param depth number the piece's near end
---@return table|nil scene
local function pieceScene(key, depth)
    local pool = widgets.propScenes
    local scene = pool.byKey[key]
    if not scene then
        scene = table.remove(pool.free)
        if not scene then return nil end
        scene.key = key
        pool.byKey[key] = scene
    end
    pool.alive[key] = true
    scene.frame:SetFrameLevel(levelFor(depth))
    scene.frame:Show()
    return scene
end

-- Hides the pieces no obstacle drew this frame and frees their scenes.
local function releasePieces()
    local pool = widgets.propScenes
    for key, scene in pairs(pool.byKey) do
        if not pool.alive[key] then
            scene.frame:Hide()
            scene.key = nil
            pool.byKey[key] = nil
            pool.free[#pool.free + 1] = scene
        end
    end
    pool.alive = {}
end

-- dev counters of the current (or last) run, `/ggd lane stats`: obstacles seen as textures although their model files
-- were drawn (`late`), the frames they spent so (`lateFrames`), pieces per frame that found no free scene (`poolEmpty`), the most
-- scenes in use at once (`peak`), pieces that started loading ahead of view (`prefetched`)
LaneRunnerView.stats = { late = 0, lateFrames = 0, poolEmpty = 0, peak = 0, prefetched = 0, scenes = PROP_SCENES }
local lateSeen = {}       -- obstacle id -> true once counted in stats.late
local prefetchBudget = 0  -- new loads ahead of view left this frame

local function resetStats()
    LaneRunnerView.stats = { late = 0, lateFrames = 0, poolEmpty = 0, peak = 0, prefetched = 0, scenes = PROP_SCENES }
    lateSeen = {}
end
LaneRunnerView.ResetStats = resetStats

-- Draws `obstacle` from its game models, one scene per piece, when every piece in view is drawn; otherwise the pieces
-- keep their scenes and load invisibly and false says the caller draws the texture stand-in. Pieces in the prefetch
-- band beyond view load the same way, at most PREFETCH_PER_FRAME new ones a frame.
---@param obstacle LaneRunnerObstacle
---@param distance number
---@param visible boolean some of the obstacle is in view
---@return boolean drawn
local function drawProps(obstacle, distance, visible)
    local loader, parts = widgets.propLoader, PROPS[obstacle.kind]
    if not loader or not parts or LaneRunnerView.state.flat then return false end
    local files = {}
    for index, part in ipairs(parts) do
        files[index] = partFile(part)
        if not files[index] then return false end
    end
    local stats = LaneRunnerView.stats
    local laneX, cameraX = LaneRunner.LaneX(obstacle.lane), LaneRunnerView.state.cameraX
    local pieces, ready = {}, true
    for partIndex, part in ipairs(parts) do
        local file = files[partIndex]
        local yaw = partYaw(part, file) + (obstacle.moving and math.pi or 0)
        local count, step = 1, obstacle.length
        if obstacle.kind == "train" then
            local along = addon.ModelView.PropSize(file, part.fit, yaw) or obstacle.length
            count = math.max(1, math.floor(obstacle.length / math.max(along, 1) + 0.5))
            step = obstacle.length / count
        end
        for index = 1, count do
            local depth = obstacle.z + step * (index - 0.5) - distance
            local nearEnd = depth - step / 2
            if depth + step / 2 > -LaneRunner.CAMERA_BACK + LaneRunner.NEAR and nearEnd < LaneRunner.VISIBLE_DEPTH + PREFETCH_DEPTH then
                local inView = visible and nearEnd < LaneRunner.VISIBLE_DEPTH
                local scene = pieceScene(obstacle.id .. ":" .. partIndex .. ":" .. index, nearEnd)
                if not scene then
                    if inView then ready = false end
                    if stats.poolEmpty == 0 then
                        addon.AzeCaught.Journal("WARNING", "model.lanes", "no free scene for an obstacle piece",
                            { scenes = PROP_SCENES, kind = obstacle.kind })
                    end
                    stats.poolEmpty = stats.poolEmpty + 1
                else
                    local drawn, exists = scene.Warm(file, false)
                    if not exists and (inView or prefetchBudget > 0) then
                        if not inView then prefetchBudget = prefetchBudget - 1; stats.prefetched = stats.prefetched + 1 end
                        drawn, exists = scene.Warm(file, true)
                    end
                    if not drawn and inView then ready = false end
                    if exists then
                        pieces[#pieces + 1] = { scene = scene, file = file, depth = depth, nearEnd = nearEnd, part = part, yaw = yaw,
                            inView = inView }
                    end
                end
            end
        end
    end
    local show = ready and visible
    for _, piece in ipairs(pieces) do
        local scene, part = piece.scene, piece.part
        local forward, right, up = LaneRunner.CameraPoint(distance, piece.depth, laneX + (part.x or 0), part.up or 0, cameraX)
        scene.Begin()
        scene.Put(piece.file, forward, right, up, part.fit, piece.yaw, (show and piece.inView) and 1 or 0)
        scene.Finish()
        local trace = LaneRunnerView.trace
        if trace and show and piece.inView then
            local fitScale, along, across, high = addon.ModelView.FitProp(addon.ModelView.propBoxes[piece.file], part.fit, piece.yaw)
            trace[#trace + 1] = ("%s %s file %d level %d near %.1f | fwd %.2f right %.2f up %.2f | scale %.4f size %.2f x %.2f x %.2f yaw %.2f | fov %.3f lateral %d shift %.3f %.3f")
                :format(obstacle.kind, scene.key, piece.file, scene.frame:GetFrameLevel(), piece.nearEnd, forward, right, up,
                    fitScale, along, across, high, piece.yaw, scene.fieldOfView, scene.lateral, scene.shift[1], scene.shift[2])
        end
    end
    if visible and not show then
        stats.lateFrames = stats.lateFrames + 1
        if not lateSeen[obstacle.id] then lateSeen[obstacle.id] = true; stats.late = stats.late + 1 end
    end
    return show
end

-- Gives free scenes an invisible actor of every obstacle model the loader has drawn, with what is left of this frame's
-- load budget, so a scene handed to a piece (at a run's start too) already holds its model.
local function warmPool()
    local pool = widgets.propScenes
    if not pool or prefetchBudget <= 0 then return end
    for _, scene in ipairs(pool.free) do
        for _, parts in pairs(PROPS) do
            for _, part in ipairs(parts) do
                for _, file in ipairs(part.files or { part.file }) do
                    if addon.ModelView.propBoxes[file] then
                        local _, exists = scene.Warm(file, false)
                        if not exists then
                            scene.Warm(file, true)
                            prefetchBudget = prefetchBudget - 1
                            if prefetchBudget <= 0 then return end
                        end
                    end
                end
            end
        end
    end
end

---@param run table|nil
---@param distance number
local function drawObstacles(run, distance)
    local used = {}
    local free = {}
    for _, slot in ipairs(widgets.obstacleSlots) do
        if slot.id then used[slot.id] = slot else free[#free + 1] = slot end
    end
    prefetchBudget = PREFETCH_PER_FRAME
    local alive = {}
    for _, obstacle in ipairs(run and run.course.obstacles or {}) do
        local near, far = visibleSpan(distance, obstacle)
        if near and drawProps(obstacle, distance, true) then
            local slot = used[obstacle.id]
            if slot then hideSlot(slot); used[obstacle.id] = nil end
        elseif near then
            local slot = used[obstacle.id]
            if not slot then
                slot = table.remove(free)
                if slot then slot.id = obstacle.id; used[obstacle.id] = slot end
            end
            if slot then
                alive[obstacle.id] = true
                slot.frame:Show()
                slot.frame:SetFrameLevel(levelFor(near))
                slot.frame:SetAlpha(fadeFor(near))
                if obstacle.kind == "train" then
                    drawTrain(slot, distance, obstacle, near, far)
                elseif obstacle.kind == "ramp" then
                    drawRamp(slot, distance, obstacle, near, far)
                else
                    drawBarrier(slot, distance, obstacle, near)
                end
            end
        elseif obstacle.z - distance < LaneRunner.VISIBLE_DEPTH + PREFETCH_DEPTH and obstacle.z + obstacle.length - distance > 0 then
            drawProps(obstacle, distance, false)
        end
    end
    for id, slot in pairs(used) do if not alive[id] then hideSlot(slot) end end
    if widgets.propScenes then
        local pool = widgets.propScenes
        local inUse = PROP_SCENES - #pool.free
        if inUse > LaneRunnerView.stats.peak then LaneRunnerView.stats.peak = inUse end
        releasePieces()
        warmPool()
    end
end

-- A coin's frame level: by its depth, but a coin on a train's roof lies above that train (the train is ordered by its
-- near end, which is nearer than the coin).
---@param run table
---@param coin table
---@param depth number
---@return integer
local function coinLevel(run, coin, depth)
    if coin.y >= LaneRunner.ROOF_HEIGHT - 0.2 then
        for _, obstacle in ipairs(run.course.obstacles) do
            if obstacle.kind == "train" and obstacle.lane == coin.lane and obstacle.z <= coin.z
                and coin.z <= obstacle.z + obstacle.length then
                return math.max(levelFor(depth), levelFor(obstacle.z - run.distance) + 1)
            end
        end
    end
    return levelFor(depth)
end

---@param run table|nil
---@param distance number
local function drawCoins(run, distance)
    local index = 0
    local pays = true
    local spin = math.abs(math.cos(((run and run.time) or 0) * 5))
    for _, coin in ipairs(run and run.course.coins or {}) do
        local depth = coin.z - distance
        if not coin.taken and depth > -LaneRunner.CAMERA_BACK + 1 and depth < LaneRunner.VISIBLE_DEPTH and index < COIN_FRAMES then
            local point = project(distance, depth, LaneRunner.LaneX(coin.lane), coin.y)
            if point then
                index = index + 1
                local slot = widgets.coinSlots[index]
                local size = math.max(3, point.scale * COIN_METERS)
                slot.frame:SetFrameLevel(coinLevel(run, coin, depth))
                if LaneRunnerView.trace then
                    LaneRunnerView.trace[#LaneRunnerView.trace + 1] = ("coin lane %d depth %.1f y %.1f level %d")
                        :format(coin.lane, depth, coin.y, slot.frame:GetFrameLevel())
                end
                slot.texture:ClearAllPoints()
                slot.texture:SetPoint("CENTER", widgets.area, "BOTTOMLEFT", point.x, point.y)
                slot.texture:SetSize(size * (0.3 + 0.7 * spin), size)
                slot.texture:SetDesaturated(not pays)
                slot.texture:SetAlpha((pays and 1 or 0.55) * fadeFor(depth))
                slot.frame:Show()
            end
        end
    end
    for rest = index + 1, COIN_FRAMES do widgets.coinSlots[rest].frame:Hide() end
end

------------------------------------------------------------------ runner and chaser

-- Places a (padded) model frame so the creature stands on `point` in a `height` tall space.
---@param model table
---@param point table
---@param height number
local function placeModel(model, point, height)
    model:ClearAllPoints()
    model:SetPoint("CENTER", widgets.area, "BOTTOMLEFT", point.x, point.y - 4 + height / 2)
end

---@param run table|nil
---@param distance number
local function drawRunner(run, distance)
    local x, y = run and run.x or 0, run and run.y or 0
    local rolling = run and run.rolling > 0
    local height = rolling and MODEL_SIZE * 0.62 or MODEL_SIZE
    local feet = project(distance, 0, x, y)
    widgets.runner:SetHeight(height * addon.ModelView.PRESET.actor.pad)
    placeModel(widgets.runner, feet, height)
    local ground = project(distance, 0, x, run and LaneRunner.SurfaceAt(run, x, distance) or 0)
    widgets.runnerShadow:ClearAllPoints()
    widgets.runnerShadow:SetPoint("CENTER", widgets.area, "BOTTOMLEFT", ground.x, ground.y)
    widgets.runnerShadow:SetSize(ground.scale * 1.4, ground.scale * 0.4)
    widgets.runnerShadow:SetAlpha(0.35 * math.max(0.3, 1 - (feet.y - ground.y) / 80))
    local chasing = run and run.stumbleLeft > 0 and not run.finished
    widgets.chaser:SetShown(chasing and true or false)
    if chasing then
        local side = x > 0 and -0.9 or 0.9
        local chaserPoint = project(distance, CHASER_DEPTH, x + side, 0)
        if chaserPoint then placeModel(widgets.chaser, chaserPoint, CHASER_SIZE) end
    end
end

------------------------------------------------------------------ text

---@return string
local function statsText()
    local state = LaneRunner.State()
    return addon.Model.BoardStatsLine("subway", state.b, addon.Utility.Me(), addon.Utility.Now())
end

---@param index integer
---@return string
local function targetLabel(index)
    local target = LaneRunner.TARGETS[index]
    if not target then return Text["Free run (no bet)"] end
    return Format(Text["Bet: reach {meters} m ({pct}%)"], { meters = target.meters, pct = target.pct })
end

---@param run table
local function drawHud(run)
    widgets.distanceText:SetText(Format(Text["{meters} m"], { meters = LaneRunner.Meters(run) }))
    widgets.goldText:SetText(Format(Text["{count} coins"], { count = run.coins }))
    local target = LaneRunner.RunTarget(run)
    if target then
        local color = run.reached and "|cff33ff99" or "|cffffd200"
        widgets.targetText:SetText(color .. Format(Text["Target {meters} m"], { meters = target.meters }) .. (run.reached and " \226\156\147" or "") .. "|r")
    else
        widgets.targetText:SetText("")
    end
    widgets.warningText:SetShown(run.stumbleLeft > 0)
end

local function paintControls()
    local state = LaneRunnerView.state
    local running = state.run ~= nil
    widgets.targetButton:SetText(targetLabel(state.targetIndex))
    widgets.targetButton:SetEnabled(not running)
    local betting = LaneRunner.TARGETS[state.targetIndex] ~= nil
    widgets.stake.coinBox:SetShown(betting)
    widgets.stake.SetEnabled(betting and not running)
    if betting then widgets.stake.UpdateWarning() else widgets.stake.warningButton:Hide() end
    widgets.stake.label:SetShown(betting)
    widgets.stake.coinBox.icon:SetShown(betting)
    widgets.startButton:SetKind(running and "giveup" or "start")
    widgets.startButton:SetLabel(running and Text["Give up"] or (state.lastResult and Text["Run again"] or Text["Start"]))
end

-- The panel's state: locked without a companion, else the stats and the start hint.
function LaneRunnerView.Refresh()
    if not widgets.area then return end
    local state = LaneRunnerView.state
    local companion = addon.AzeCaught.Main()
    local locked = companion == nil
    widgets.lockText:SetShown(locked)
    widgets.startButton:SetEnabled(not locked)
    widgets.statsText:SetText(statsText())
    paintControls()
    if not LaneRunnerView.state.run then
        widgets.hintText:SetShown(not locked)
        if widgets.runnerView.dead and not state.lastResult then widgets.runnerView.Revive() end
        local loaded = widgets.runnerView.Show(companion)
        widgets.runner:SetShown(loaded); widgets.runnerShadow:SetShown(loaded)
        if loaded and not widgets.runnerView.dead then widgets.runnerView.Play("run") end
    end
end

------------------------------------------------------------------ a run

local function setKeyboard(enabled) addon.UIHelpers.SetKeyboard(widgets.area, enabled) end
local function propagate(handled) addon.UIHelpers.PropagateKeys(widgets.area, handled) end

---@param reason string|nil
---@return string|nil
local function endText(reason)
    if reason == "crash" then return Text["Crashed head-on."] end
    if reason == "caught" then return Text["Caught after a second stumble."] end
    if reason == "quit" then return Text["You gave up."] end
    return nil
end

---@param result LaneRunnerResult
---@param run LaneRunnerRun
local function showResult(result, run)
    local lines = { Format(Text["{meters} m"], { meters = result.meters }) }
    if result.best and result.meters > 0 then lines[#lines + 1] = "|cffffd200" .. Text["New best!"] .. "|r" end
    local target = LaneRunner.RunTarget(run)
    if target then
        if result.reached then
            lines[#lines + 1] = "|cff33ff99" .. Format(Text["Target reached: +{gold}"], { gold = money(result.paid) }) .. "|r"
        else
            lines[#lines + 1] = "|cffff5555" .. Format(Text["Target missed: -{gold}"], { gold = money(run.stake) }) .. "|r"
        end
    end
    local reasonText = endText(run.endReason)
    if reasonText then lines[#lines + 1] = "|cff999999" .. reasonText .. "|r" end
    widgets.resultText:SetText(table.concat(lines, "\n"))
    addon.Animate.FadeIn(widgets.resultText, 0.3)
end

---@param run LaneRunnerRun
local function finish(run)
    local state = LaneRunnerView.state
    state.run, state.scroll = nil, run.distance
    setKeyboard(false)
    local result = LaneRunner.Finish(run, addon.Utility.Me(), addon.Utility.Now())
    state.lastResult = result
    if run.endReason == "quit" then widgets.runnerView.Idle("quit") else widgets.runnerView.Play("hurt", { restart = true }) end
    widgets.chaser:Hide()
    if run.endReason ~= "quit" then addon.Animate.Flash("lanesCrash", widgets.crashFlash, 0.35, 0.35) end
    addon.Api.PlaySoundNamed((result.best or result.net > 0) and { "LOOT_WINDOW_COIN_SOUND" } or { "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
    showResult(result, run)
    addon.Log.Debug("games.lanes", "a run ended", { meters = result.meters, best = result.best, net = result.net,
        reason = run.endReason, coins = run.coins })
    local stats = LaneRunnerView.stats
    addon.AzeCaught.Journal("DEBUG", "model.lanes", "a run's obstacle models", { late = stats.late, lateFrames = stats.lateFrames,
        poolEmpty = stats.poolEmpty, peak = stats.peak, scenes = stats.scenes, prefetched = stats.prefetched, meters = result.meters })
    addon.GamesTab.SetBusy(false)
    addon.Events.Fire("GAMES_CHANGED"); addon.Events.Fire("CAUGHT_CHANGED")
    LaneRunnerView.Refresh()
end

-- Starts a run (the start icon, or a click into the idle play area); during a run the same icon gives up. Refused
-- without a companion.
---@return LaneRunnerRun|nil
function LaneRunnerView.Start()
    local state = LaneRunnerView.state
    if not widgets.area then return nil end
    if state.run then
        state.run.finished, state.run.endReason = true, "quit"
        finish(state.run)
        return nil
    end
    local companion = addon.AzeCaught.Main()
    if not companion then return nil end
    local betting = LaneRunner.TARGETS[state.targetIndex] ~= nil
    local stake = betting and widgets.stake.Read() or 0
    local run, refusal = LaneRunner.Begin(addon.Utility.Me(), stake, betting and state.targetIndex or 0, addon.Utility.Now())
    if not run then
        widgets.resultText:SetText("|cffff5555" .. (addon.GamesTab.RefusalText(refusal) or tostring(refusal)) .. "|r")
        widgets.resultText:SetAlpha(1); widgets.resultText:Show()
        return nil
    end
    if betting then addon.UIHelpers.Settings().lastDashStakeCopper = stake end
    state.run, state.cameraX = run, 0
    resetStats()
    widgets.resultText:SetText(""); widgets.hintText:Hide()
    for _, slot in ipairs(widgets.obstacleSlots) do hideSlot(slot) end
    setKeyboard(true)
    widgets.runnerView.Revive()
    widgets.runnerView.Show(companion)
    widgets.runnerView.Play("run", { restart = true })
    widgets.chaserView.Show(CHASER)
    widgets.chaserView.Play("run", { restart = true })
    addon.GamesTab.SetBusy(true)
    paintControls()
    addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_ON" })
    addon.Log.Debug("games.lanes", "a run started", { stake = stake, target = state.targetIndex })
    return run
end

---@param event table
local function handleEvent(event)
    local runnerView = widgets.runnerView
    if event.kind == "jump" then
        runnerView.Play("jump", { restart = true })
    elseif event.kind == "land" then
        runnerView.Play("run", { restart = true })
    elseif event.kind == "roll" then
        runnerView.Play("dodge", { restart = true, back = LaneRunner.ROLL_SECONDS })
    elseif event.kind == "fall" then
        runnerView.Play("jump", { restart = true })
    elseif event.kind == "stumble" then
        runnerView.Play("hurt", { restart = true, back = 0.4 })
        addon.Animate.Flash("lanesCrash", widgets.crashFlash, 0.15, 0.2)
        addon.Animate.FloatText("lanes", widgets.floatText, widgets.runner, 0, 30, Text["Stumble!"], { 1, 0.5, 0.3 })
        addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
    elseif event.kind == "coin" then
        if event.pays then addon.Api.PlaySoundNamed({ "LOOT_WINDOW_COIN_SOUND" }) end
    elseif event.kind == "milestone" then
        addon.Animate.FloatText("lanes", widgets.floatText, widgets.runner, 0, 40, Format(Text["{meters} m"], { meters = event.meters }),
            { 1, 0.85, 0.3 })
    elseif event.kind == "target" then
        addon.Animate.FloatText("lanes", widgets.floatText, widgets.runner, 0, 40, Text["Target reached!"], { 0.3, 1, 0.5 })
        addon.Api.PlaySoundNamed({ "LOOT_WINDOW_COIN_SOUND" })
    elseif event.kind == "crash" or event.kind == "caught" then
        runnerView.Die()
    end
end

---@param distance number
---@param run table|nil
local function drawScene(distance, run)
    drawTrack(distance)
    drawObstacles(run, distance)
    drawCoins(run, distance)
    drawRunner(run, distance)
end

-- One frame: simulate an open run (or scroll the idle track) and draw.
---@param elapsedSeconds number
function LaneRunnerView.Update(elapsedSeconds)
    local state = LaneRunnerView.state
    if state.scene then
        state.cameraX = state.scene.x * 0.5
        drawScene(state.scene.distance, state.scene)
        return
    end
    local run = state.run
    if run then
        LaneRunner.Step(run, elapsedSeconds)
        for _, event in ipairs(LaneRunner.TakeEvents(run)) do handleEvent(event) end
        local follow = math.min(1, math.min(elapsedSeconds, LaneRunner.MAXIMUM_FRAME) * 6)
        state.cameraX = state.cameraX + (run.x * 0.5 - state.cameraX) * follow
        drawScene(run.distance, run)
        drawHud(run)
        if run.finished then finish(run) end
    else
        state.scroll = state.scroll + IDLE_SPEED * math.min(elapsedSeconds, LaneRunner.MAXIMUM_FRAME)
        drawScene(state.scroll, nil)
    end
end

------------------------------------------------------------------ input

---@param area table
local function pressAt(area)
    local run = LaneRunnerView.state.run
    if not run then LaneRunnerView.Start() return end
    local cursorX, cursorY = GetCursorPosition()
    local scale = area:GetEffectiveScale() or 1
    local x = cursorX / scale - (area:GetLeft() or 0)
    local y = cursorY / scale - (area:GetBottom() or 0)
    if x < AREA_WIDTH / 3 then
        LaneRunner.Press(run, "left")
    elseif x > AREA_WIDTH * 2 / 3 then
        LaneRunner.Press(run, "right")
    else
        LaneRunner.Press(run, y > AREA_HEIGHT / 2 and "jump" or "roll")
    end
end

---@param area table
local function bindInput(area)
    area:EnableMouse(true)
    area:SetScript("OnMouseDown", function(self) pressAt(self) end)
    pcall(area.SetScript, area, "OnKeyDown", function(_, key)
        local run = LaneRunnerView.state.run
        local action = KEYS[key]
        if not run or not action then propagate(false) return end
        LaneRunner.Press(run, action)
        propagate(true)
    end)
end

------------------------------------------------------------------ build

---@param panel table
local function buildControls(panel)
    local Widgets = addon.UI.Widgets
    local state = LaneRunnerView.state
    widgets.targetButton = Widgets.CreateButton(panel, "", 200, 22, function()
        if state.run then return end
        state.targetIndex = (state.targetIndex + 1) % (#LaneRunner.TARGETS + 1)
        addon.UIHelpers.Settings().dashTarget = state.targetIndex
        addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_ON" })
        paintControls()
    end)
    widgets.targetButton:SetPoint("TOP", panel, "TOP", 0, -AREA_HEIGHT - 8)
    widgets.stake = addon.GamesTab.CreateStakeRow(panel, 36, -AREA_HEIGHT - STAKE_BELOW, function() LaneRunnerView.Start() end, function()
        local target = LaneRunner.TARGETS[state.targetIndex] or LaneRunner.TARGETS[1]
        return "dash", target.pct, target.pct
    end)
    widgets.stake.Write(addon.UIHelpers.Settings().lastDashStakeCopper or 1000)
    widgets.startButton = Widgets.CreateIconButton(panel, "start", START_SIZE, Text["Start"], function() LaneRunnerView.Start() end)
    widgets.startButton:SetPoint("LEFT", widgets.stake.warningButton, "RIGHT", 8, 0)
    widgets.statsText = Widgets.CreateFontString(panel, "GameFontHighlightSmall", "CENTER")
    widgets.statsText:SetPoint("TOP", panel, "TOP", 0, -AREA_HEIGHT - STATS_BELOW); widgets.statsText:SetWidth(AREA_WIDTH)
    widgets.resultText = Widgets.CreateFontString(panel, "GameFontNormal", "CENTER")
    widgets.resultText:SetPoint("TOP", panel, "TOP", 0, -AREA_HEIGHT - RESULT_BELOW); widgets.resultText:SetWidth(AREA_WIDTH)
    local savedTarget = tonumber(addon.UIHelpers.Settings().dashTarget) or 0
    state.targetIndex = LaneRunner.TARGETS[savedTarget] and savedTarget or 0
end

---@param area table
local function buildActors(area)
    local objects = CreateFrame("Frame", nil, area)
    objects:SetAllPoints(); objects:SetFrameLevel(addon.UIHelpers.FrameLevel(area) + 1)
    widgets.objects = objects
    -- the obstacles' game models: a loader scene (loads each model once, never shows it) and a scene per drawn piece,
    -- each with the camera of the projection; distant pieces fade into the sky through the fog
    local fogNear = LaneRunner.VISIBLE_DEPTH - FAR_FADE + LaneRunner.CAMERA_BACK
    local sceneOptions = { width = AREA_WIDTH, height = AREA_HEIGHT, focal = LaneRunner.FOCAL,
        center = { AREA_WIDTH / 2, LaneRunner.HORIZON_Y },
        fog = { SKY[1], SKY[2], SKY[3], fogNear, LaneRunner.VISIBLE_DEPTH + LaneRunner.CAMERA_BACK } }
    local function newScene(options)
        local scene = addon.ModelView.NewScene(objects, options)
        if scene then scene.frame:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 0, 0) end
        return scene
    end
    local loaderOptions = {}
    for key, value in pairs(sceneOptions) do loaderOptions[key] = value end
    loaderOptions.area = "lanes"
    widgets.propLoader = newScene(loaderOptions)
    if widgets.propLoader then
        widgets.propLoader.frame:SetFrameLevel(addon.UIHelpers.FrameLevel(objects))
        widgets.propScenes = { free = {}, byKey = {}, alive = {} }
        for index = 1, PROP_SCENES do
            local scene = newScene(sceneOptions)
            if not scene then break end
            scene.frame:Hide()
            widgets.propScenes.free[index] = scene
        end
    end
    widgets.obstacleSlots, widgets.coinSlots = {}, {}
    for index = 1, OBSTACLE_FRAMES do widgets.obstacleSlots[index] = buildObjectSlot(objects) end
    for index = 1, COIN_FRAMES do
        local frame = CreateFrame("Frame", nil, objects)
        frame:SetAllPoints(objects)
        local texture = frame:CreateTexture(nil, "ARTWORK")
        addon.UIHelpers.SetTextureOr(texture, COIN_ICON, { 1, 0.82, 0.2 })
        texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        frame:Hide()
        widgets.coinSlots[index] = { frame = frame, texture = texture }
    end
    -- the runner above every object, its shadow below it
    local top = addon.UIHelpers.FrameLevel(objects) + 90
    local shadowFrame = CreateFrame("Frame", nil, objects)
    shadowFrame:SetAllPoints(objects); shadowFrame:SetFrameLevel(top - 1)
    widgets.runnerShadow = shadowFrame:CreateTexture(nil, "ARTWORK")
    addon.UIHelpers.SetTextureOr(widgets.runnerShadow, DISC_TEXTURE, { 0, 0, 0 })
    widgets.runnerShadow:SetVertexColor(0, 0, 0)
    widgets.runnerView = addon.ModelView.New(objects, { width = MODEL_SIZE, height = MODEL_SIZE, preset = "actor",
        facing = addon.ModelView.FACING.behind, idle = "run", area = "lanes", fallback = { icon = RUNNER_ICON, size = 36, y = 6 } })
    widgets.runner = widgets.runnerView.frame
    widgets.runner:SetFrameLevel(top)
    widgets.chaserView = addon.ModelView.New(objects, { width = CHASER_SIZE, height = CHASER_SIZE, preset = "actor",
        facing = addon.ModelView.FACING.behind, idle = "run", area = "laneChaser", fallback = { icon = CHASER_ICON, size = 40, y = 6 } })
    widgets.chaser = widgets.chaserView.frame
    widgets.chaser:SetFrameLevel(top + 2); widgets.chaser:Hide()
    return top
end

-- Starts loading every obstacle model (dev scenes want them drawn before their screenshots).
function LaneRunnerView.PreloadProps()
    if not widgets.propLoader then return end
    for _, parts in pairs(PROPS) do
        for _, part in ipairs(parts) do partFile(part) end
    end
end

-- Dev scenes: draws the hand-made `run` frozen (nil: back to the track) with `label` in the play area, and journals the
-- first frame's model pieces and coins through `report`.
---@param run table|nil
---@param label? string
---@param report? fun(line: string)
function LaneRunnerView.ShowScene(run, label, report)
    LaneRunnerView.state.scene = run
    if widgets.sceneText then widgets.sceneText:SetText(label or ""); widgets.sceneText:SetShown(run ~= nil) end
    if widgets.hintText then widgets.hintText:SetShown(run == nil and LaneRunnerView.state.run == nil) end
    if not run or not widgets.area then return end
    LaneRunnerView.trace = {}
    LaneRunnerView.Update(0)
    local lines = LaneRunnerView.trace
    LaneRunnerView.trace = nil
    if report then
        report(("runner level %d, objects base level %d, area %.0f x %.0f, scale %.2f"):format(widgets.runner:GetFrameLevel(),
            addon.UIHelpers.FrameLevel(widgets.objects), widgets.area:GetWidth(), widgets.area:GetHeight(), widgets.area:GetEffectiveScale()))
        for _, line in ipairs(lines) do report(line) end
    end
end

---@param panel table the Games tab's Companion Surfer panel (300 wide)
function LaneRunnerView.Build(panel)
    local Widgets = addon.UI.Widgets
    widgets.panel = panel
    local area = CreateFrame("Frame", nil, panel)
    area:SetSize(AREA_WIDTH, AREA_HEIGHT); area:SetPoint("TOP", panel, "TOP", 0, -2)
    if area.SetClipsChildren then pcall(area.SetClipsChildren, area, true) end
    widgets.area = area
    buildTrack(area)
    local top = buildActors(area)

    -- overlay: distance, gold, target, hint, lock, crash flash, floating text
    local overlay = CreateFrame("Frame", nil, area)
    overlay:SetAllPoints(); overlay:SetFrameLevel(top + 5)
    widgets.crashFlash = overlay:CreateTexture(nil, "OVERLAY")
    widgets.crashFlash:SetAllPoints(); widgets.crashFlash:SetColorTexture(0.9, 0.15, 0.05, 1)
    widgets.crashFlash:SetAlpha(0); widgets.crashFlash:Hide()
    widgets.distanceText = Widgets.CreateFontString(overlay, "GameFontNormalLarge", "RIGHT")
    widgets.distanceText:SetPoint("TOPRIGHT", area, "TOPRIGHT", -6, -6); widgets.distanceText:SetText("")
    widgets.goldText = Widgets.CreateFontString(overlay, "GameFontHighlightSmall", "LEFT")
    widgets.goldText:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -8); widgets.goldText:SetText("")
    widgets.targetText = Widgets.CreateFontString(overlay, "GameFontNormalSmall", "CENTER")
    widgets.targetText:SetPoint("TOP", area, "TOP", 0, -26); widgets.targetText:SetText("")
    widgets.warningText = Widgets.CreateFontString(overlay, "GameFontNormalSmall", "CENTER")
    widgets.warningText:SetPoint("TOP", area, "TOP", 0, -42)
    widgets.warningText:SetText("|cffff7733" .. Text["Hogger is after you: one more stumble and he catches you!"] .. "|r")
    widgets.warningText:SetWidth(AREA_WIDTH - 20); widgets.warningText:Hide()
    widgets.hintText = Widgets.CreateFontString(overlay, "GameFontHighlightSmall", "CENTER")
    widgets.hintText:SetPoint("TOP", area, "TOP", 0, -10); widgets.hintText:SetWidth(AREA_WIDTH - 20)
    widgets.hintText:SetText(Text["A/D switch lanes, W jumps, S rolls (the arrow keys and clicks work too). Run up ramps onto the trains."])
    widgets.lockText = Widgets.CreateFontString(overlay, "GameFontNormal", "CENTER")
    widgets.lockText:SetPoint("CENTER", area, "CENTER", 0, 20); widgets.lockText:SetWidth(AREA_WIDTH - 30)
    widgets.lockText:SetText(Text["Catch a companion in AzeCaught first: it is the runner."])
    widgets.floatText = Widgets.CreateFontString(overlay, "GameFontNormalHuge", "CENTER"); widgets.floatText:Hide()
    widgets.sceneText = Widgets.CreateFontString(overlay, "GameFontHighlightSmall", "LEFT")
    widgets.sceneText:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 4, 4); widgets.sceneText:SetWidth(AREA_WIDTH - 8)
    widgets.sceneText:Hide()
    bindInput(area)
    buildControls(panel)

    panel:SetScript("OnUpdate", function(_, elapsedSeconds) LaneRunnerView.Update(elapsedSeconds) end)
    panel:HookScript("OnShow", function() LaneRunnerView.Refresh() end)
    drawScene(0, nil)
    LaneRunnerView.Refresh()
end

addon.Events.On("CAUGHT_CHANGED", function() if not LaneRunnerView.state.run then LaneRunnerView.Refresh() end end)

------------------------------------------------------------------ combat

LaneRunnerView.combatFrame = addon.UIHelpers.HandKeysToGameInCombat("games.lanes.combat", function() return widgets.area end,
    function() return LaneRunnerView.state.run ~= nil end)
