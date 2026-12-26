local addonName, addon = ...

-- DEV BUILD ONLY: the animation probe and the game dev commands (/ggd anim, /ggd anim speed <x>, /ggd game sim <n>).
-- Plain English strings on purpose: dev-only, not localized. The live build never runs it (no command).
---@class DevProbeModule
local DevProbe = {}
addon.DevProbe = DevProbe

-- /ggd anim: answers the probe questions P1-P8 of features/014-guild-game-base/evidence/animations-research.md on this
-- client. Prints one chat line per question ("anim P3: ..."); P5 and P8 also need a screenshot of the squares it shows
-- in the middle of the screen for ~10 s.
local animationProbeRunning = false

---@param questionID string
---@param text string
local function report(questionID, text) addon.Print(("anim %s: %s"):format(questionID, text)) end

---@param label string
---@param x number offset from the screen center
---@param y number
---@param red number
---@param green number
---@param blue number
---@return table square a 40 x 40 frame with a coloured texture and a label
local function testSquare(label, x, y, red, green, blue)
    local square = CreateFrame("Frame", nil, UIParent)
    square:SetSize(40, 40); square:SetPoint("CENTER", UIParent, "CENTER", x, y); square:SetFrameStrata("DIALOG")
    square.texture = square:CreateTexture(nil, "ARTWORK"); square.texture:SetAllPoints(); square.texture:SetColorTexture(red, green, blue, 0.9)
    square.label = square:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); square.label:SetPoint("TOP", square, "BOTTOM", 0, -2)
    square.label:SetText(label)
    square:EnableMouse(true)
    return square
end

---@param value number|nil
---@return string
local function rounded(value) return value and ("%.1f"):format(value) or "nil" end

---@param animation table a Scale animation
---@param fromX number
---@param fromY number
---@param toX number
---@param toY number
local function scaleFromTo(animation, fromX, fromY, toX, toY)
    if animation.SetScaleFrom then animation:SetScaleFrom(fromX, fromY); animation:SetScaleTo(toX, toY)
    else animation:SetScale(toX / fromX, toY / fromY) end
end

function DevProbe.AnimationProbe()
    if animationProbeRunning then addon.Print("anim probe: already running") return end
    animationProbeRunning = true
    local squares = {}
    local function keep(square) squares[#squares + 1] = square; return square end

    -- P1: animation types this client accepts
    local accepted, refused = {}, {}
    for _, animationType in ipairs({ "Animation", "Alpha", "Scale", "Translation", "Rotation", "Path", "ControlPoints", "FlipBook",
        "VertexColor", "TextureCoordTranslation", "LineScale", "LineTranslation" }) do
        local list = addon.Animate.Supported(animationType) and accepted or refused
        list[#list + 1] = animationType
    end
    report("P1", "accepted: " .. table.concat(accepted, ", ") .. " | refused: " .. (#refused > 0 and table.concat(refused, ", ") or "none"))

    -- P2: smoothing and looping values the setters accept
    local probeGroup = CreateFrame("Frame"):CreateAnimationGroup()
    local probeAnimation = probeGroup:CreateAnimation("Alpha")
    local smoothings, loopings = {}, {}
    for _, smoothing in ipairs({ "NONE", "IN", "OUT", "IN_OUT", "OUT_IN", "BOUNCE" }) do
        local ok = pcall(probeAnimation.SetSmoothing, probeAnimation, smoothing)
        local readBack = ok and probeAnimation.GetSmoothing and probeAnimation:GetSmoothing() or "?"
        smoothings[#smoothings + 1] = smoothing .. (ok and ("=" .. tostring(readBack)) or "=error")
    end
    for _, looping in ipairs({ "NONE", "REPEAT", "BOUNCE" }) do
        loopings[#loopings + 1] = looping .. (pcall(probeGroup.SetLooping, probeGroup, looping) and "=ok" or "=error")
    end
    report("P2", "smoothing " .. table.concat(smoothings, " ") .. " | looping " .. table.concat(loopings, " ")
        .. " | SetToFinalAlpha=" .. tostring(probeGroup.SetToFinalAlpha ~= nil)
        .. " SetAnimationSpeedMultiplier=" .. tostring(probeGroup.SetAnimationSpeedMultiplier ~= nil))

    -- P3: Translation end state (does it jump back?) and whether the hit rect moves (hover the red square while it moves)
    local moving = keep(testSquare("P3 hover me", -200, 120, 0.9, 0.2, 0.2))
    local entered = {}
    moving:SetScript("OnEnter", function() entered[#entered + 1] = ("%.2fs"):format(GetTime() - (moving.startedAt or GetTime())) end)
    local moveGroup = moving:CreateAnimationGroup()
    local move = moveGroup:CreateAnimation("Translation"); move:SetOffset(150, 0); move:SetDuration(2)
    local centerBefore = moving:GetCenter()
    local centerDuring
    moveGroup:SetScript("OnFinished", function()
        local centerAfter = moving:GetCenter()
        report("P3", ("center x before %s, during %s, after %s (same = GetCenter ignores Translation; check visually whether the square jumped back); OnEnter at %s")
            :format(rounded(centerBefore), rounded(centerDuring), rounded(centerAfter), #entered > 0 and table.concat(entered, ",") or "never"))
    end)
    C_Timer.After(1, function() centerDuring = moving:GetCenter() end)
    moving.startedAt = GetTime()
    moveGroup:Play()

    -- P4: alpha end state with and without SetToFinalAlpha, and with a parallel SetAlpha on the region
    local plain = keep(testSquare("P4 plain", -100, 120, 0.2, 0.9, 0.2))
    local final = keep(testSquare("P4 final", 0, 120, 0.2, 0.9, 0.2))
    local mixed = keep(testSquare("P4 SetAlpha", 100, 120, 0.2, 0.9, 0.2))
    local alphaResults, alphaPending = {}, 3
    for _, entry in ipairs({ { plain, "plain", false }, { final, "final", true }, { mixed, "with SetAlpha(0.5)", false } }) do
        local square, name, toFinal = entry[1], entry[2], entry[3]
        local group = square:CreateAnimationGroup()
        if toFinal and group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
        local fade = group:CreateAnimation("Alpha"); fade:SetFromAlpha(1); fade:SetToAlpha(0.2); fade:SetDuration(0.6)
        group:SetScript("OnFinished", function()
            alphaResults[#alphaResults + 1] = ("%s=%.2f"):format(name, square:GetAlpha())
            alphaPending = alphaPending - 1
            if alphaPending == 0 then report("P4", "GetAlpha after OnFinished (animated 1 -> 0.2): " .. table.concat(alphaResults, ", ")) end
        end)
        group:Play()
        if square == mixed then C_Timer.After(0.3, function() mixed:SetAlpha(0.5) end) end
    end

    -- P5: scale origin and text sharpness (screenshot while they pulse)
    local scaleCentered = keep(testSquare("P5 default origin", -100, -60, 0.2, 0.4, 0.9))
    local scaleCorner = keep(testSquare("P5 BOTTOMLEFT origin", 60, -60, 0.2, 0.4, 0.9))
    local hasScaleFrom, hasOrigin = false, false
    for _, square in ipairs({ scaleCentered, scaleCorner }) do
        local text = square:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); text:SetPoint("CENTER"); text:SetText("Ag 123")
        local group = square:CreateAnimationGroup(); group:SetLooping("BOUNCE")
        local grow = group:CreateAnimation("Scale"); grow:SetDuration(1.2)
        scaleFromTo(grow, 1, 1, 1.8, 1.8)
        if square == scaleCorner and grow.SetOrigin then grow:SetOrigin("BOTTOMLEFT", 0, 0) end
        hasScaleFrom, hasOrigin = grow.SetScaleFrom ~= nil, grow.SetOrigin ~= nil
        group:Play()
    end
    report("P5", ("SetScaleFrom=%s SetOrigin=%s; screenshot the two blue squares (origin and text sharpness)")
        :format(tostring(hasScaleFrom), tostring(hasOrigin)))

    -- P6: Play() again while playing, and Stop() + Play()
    local restarted = keep(testSquare("P6 restart", 200, -60, 0.9, 0.9, 0.2))
    local restartGroup = restarted:CreateAnimationGroup()
    local restartFade = restartGroup:CreateAnimation("Alpha"); restartFade:SetFromAlpha(1); restartFade:SetToAlpha(0); restartFade:SetDuration(1)
    local finishedCount = 0
    restartGroup:SetScript("OnFinished", function() finishedCount = finishedCount + 1 end)
    restartGroup:Play()
    C_Timer.After(0.5, function()
        local function progress() return restartGroup.GetProgress and restartGroup:GetProgress() or -1 end
        local progressBefore = progress()
        restartGroup:Play()
        local progressAfterPlay = progress()
        restartGroup:Stop(); restartGroup:Play()
        local progressAfterRestart = progress()
        C_Timer.After(1.5, function()
            report("P6", ("progress at 0.5s %.2f, after Play() %.2f, after Stop()+Play() %.2f, OnFinished fired %d time(s), IsPlaying %s")
                :format(progressBefore, progressAfterPlay, progressAfterRestart, finishedCount, tostring(restartGroup:IsPlaying())))
        end)
    end)

    -- P8: rotation on a Frame vs on a Texture
    local rotationResults = {}
    local rotatingFrame = keep(testSquare("P8 frame", -100, -160, 0.8, 0.4, 0.1))
    local rotatingTextureHolder = keep(testSquare("P8 texture", 60, -160, 0.8, 0.4, 0.1))
    for _, entry in ipairs({ { rotatingFrame, "frame" }, { rotatingTextureHolder.texture, "texture" } }) do
        local ok, errorMessage = pcall(function()
            local group = entry[1]:CreateAnimationGroup(); group:SetLooping("REPEAT")
            local spin = group:CreateAnimation("Rotation"); spin:SetDegrees(-360); spin:SetDuration(3)
            group:Play()
        end)
        rotationResults[#rotationResults + 1] = entry[2] .. "=" .. (ok and "ok" or tostring(errorMessage))
    end
    report("P8", table.concat(rotationResults, ", ") .. "; screenshot the two orange squares")

    -- coin and glow textures of the Games tab, and the coin sound
    local textureCheck = {}
    local checkTexture = UIParent:CreateTexture(nil, "BACKGROUND")
    local paths = { "Interface\\CharacterFrame\\TempPortraitAlphaMask", "Interface\\Icons\\INV_Crown_01",
        "Interface\\Icons\\INV_Misc_Head_Human_01", "Interface\\Buttons\\UI-ActionButton-Border",
        "Interface\\MoneyFrame\\UI-GoldIcon", unpack(addon.Slots.ICONS or {}) }
    for _, path in ipairs(addon.Survivor.ICONS) do paths[#paths + 1] = path end
    for _, path in pairs(addon.GamesTab.GAME_ICONS) do paths[#paths + 1] = path end
    paths[#paths + 1] = "Interface\\Cursor\\UI-Cursor-Move"
    paths[#paths + 1] = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"
    for _, path in ipairs(paths) do
        local result = checkTexture:SetTexture(path)
        textureCheck[#textureCheck + 1] = path:match("[^\\]+$") .. "=" .. tostring(result) .. "/" .. tostring(checkTexture:GetTexture())
    end
    checkTexture:Hide()
    report("tex", table.concat(textureCheck, ", ") .. " | coin sound kit " .. tostring(addon.Api.CoinSoundKit()))

    -- P7: cost of 25 built-in flips vs 25 OnUpdate tweens (frame rate while each runs)
    C_Timer.After(3, function()
        local idleRate = GetFramerate()
        local tiles = {}
        for index = 1, 25 do
            local tile = keep(testSquare("", -240 + (index % 5) * 30, 260 - math.floor(index / 5) * 30, 0.5, 0.5, 0.5))
            tile:SetSize(24, 24)
            local group = tile:CreateAnimationGroup(); group:SetLooping("REPEAT")
            local shrink = group:CreateAnimation("Scale"); shrink:SetDuration(0.12); shrink:SetOrder(1); scaleFromTo(shrink, 1, 1, 0.05, 1)
            local grow = group:CreateAnimation("Scale"); grow:SetDuration(0.12); grow:SetOrder(2); scaleFromTo(grow, 0.05, 1, 1, 1)
            group:Play()
            tiles[index] = { tile = tile, group = group }
        end
        C_Timer.After(1.5, function()
            local builtInRate = GetFramerate()
            for _, entry in ipairs(tiles) do entry.group:Stop() end
            local started = debugprofilestop()
            local stepCount = 0
            for index, entry in ipairs(tiles) do
                addon.Animate.Tween("probe" .. index, 1.5, function(elapsed)
                    stepCount = stepCount + 1
                    entry.tile:SetWidth(24 * math.max(0.05, math.abs(math.cos(elapsed * 12))))
                end)
            end
            C_Timer.After(1.6, function()
                report("P7", ("fps idle %.0f, 25 AnimationGroups %.0f, 25 tweens %.0f (%d tween steps in %.0f ms)")
                    :format(idleRate, builtInRate, GetFramerate(), stepCount, debugprofilestop() - started))
            end)
        end)
    end)

    C_Timer.After(10, function()
        for _, square in ipairs(squares) do square:Hide() end
        animationProbeRunning = false
        addon.Print("anim probe: done, squares removed. Send the anim lines above (and the P5/P8 screenshots).")
    end)
end

-- /ggd lane: answers whether this client can draw a lane runner seen from behind. Shows a 520 x 300 window for ~14 s:
--   left half   a pseudo-3D track of horizontal strips (hills, a curve, three lanes), corners pulled in with
--               SetVertexOffset when the client has it; scrolls toward the camera
--   right half  a ModelScene with the player and the active companion as actors at three depths, walking toward the camera
-- Prints "lane L1: ..." lines: L1 the API inventory, L2 the strip track, L3 the scene and its 3D-to-2D projection,
-- L4 what a sprite capture needs (frozen animation frames, Screenshot), L5 frame rates. Screenshot the window once.
local laneProbeRunning = false

-- every lane line also goes into the saved debug lines (readable from the SavedVariables file after a /reload)
---@param questionID string
---@param text string
local function laneReport(questionID, text)
    report(questionID, text)
    addon.Log.Information("devProbe.lane", questionID .. ": " .. text)
end

local LANE_NAMES = {
    texture = { "SetVertexOffset", "SetTexCoord", "SetRotation", "SetGradient" },
    frame = { "SetClipsChildren", "EnableKeyboard", "SetPropagateKeyboardInput" },
    scene = { "CreateActor", "SetCameraPosition", "SetCameraOrientationByYawPitchRoll", "SetCameraOrientationByAxisVectors",
        "SetCameraFieldOfView", "SetCameraNearClip", "SetCameraFarClip", "Project3DPointTo2D", "SetLightDirection",
        "SetLightAmbientColor", "SetFogColor", "SetFogNear", "SetViewInsets" },
    actor = { "SetModelByCreatureDisplayID", "SetModelByUnit", "SetModelByFileID", "SetModelByPath", "SetPosition", "SetScale",
        "SetYaw", "SetPitch", "SetRoll", "SetAnimation", "SetAnimationBlendOperation", "SetAlpha", "GetActiveBoundingBox",
        "SetDesaturation", "SetSpellVisualKit" },
    model = { "FreezeAnimation", "SetPaused", "SetAnimation", "SetKeepModelOnHide", "SetCamDistanceScale", "SetViewTranslation" },
}

---@param object table|nil
---@param names string[]
---@return string
local function presentNames(object, names)
    local have, missing = {}, {}
    for _, name in ipairs(names) do
        local list = (object and type(object[name]) == "function") and have or missing
        list[#list + 1] = name
    end
    return ("%d/%d, missing: %s"):format(#have, #names, #missing > 0 and table.concat(missing, " ") or "none")
end

local TRACK_WIDTH, TRACK_HEIGHT = 260, 300
local STRIPS = 48
local CAMERA_HEIGHT, FOCAL, NEAR_DEPTH, FAR_DEPTH = 1.6, 150, 1.2, 60
local ROAD_HALF_WIDTH = 2.4

---@param depth number world distance along the track
---@return number height
local function hillAt(depth) return math.sin(depth * 0.09) * 1.1 + math.sin(depth * 0.031) * 0.8 end

---@param area table
---@return table track { strips, Draw(distance) }
local function buildTrack(area)
    local track = { strips = {} }
    local sky = area:CreateTexture(nil, "BACKGROUND"); sky:SetAllPoints(); sky:SetColorTexture(0.35, 0.55, 0.85, 1)
    for index = 1, STRIPS do
        local strip = {}
        strip.grass = area:CreateTexture(nil, "BORDER", nil, index % 8)
        strip.road = area:CreateTexture(nil, "ARTWORK", nil, index % 8)
        strip.lanes = { area:CreateTexture(nil, "OVERLAY"), area:CreateTexture(nil, "OVERLAY") }
        track.strips[index] = strip
    end
    local vertexOffsets = track.strips[1].road.SetVertexOffset ~= nil
    track.vertexOffsets = vertexOffsets

    -- near to far; a strip is only drawn above everything nearer (a crest hides what lies behind it)
    function track.Draw(distance)
        local baseHill = hillAt(distance)
        local horizon = TRACK_HEIGHT * 0.72
        local lowestFree = 0
        local previous
        for index = 1, STRIPS + 1 do
            local depth = NEAR_DEPTH * (FAR_DEPTH / NEAR_DEPTH) ^ ((index - 1) / STRIPS)
            local scale = FOCAL / depth
            local point = {
                y = horizon - (CAMERA_HEIGHT - (hillAt(distance + depth) - baseHill)) * scale,
                x = TRACK_WIDTH / 2 + 0.004 * depth * depth * scale * math.sin(distance * 0.02),
                half = ROAD_HALF_WIDTH * scale, depth = depth,
            }
            if previous then
                local strip = track.strips[index - 1]
                local bottom, top = math.max(previous.y, lowestFree), point.y
                if top > bottom + 0.01 then
                    local band = math.floor((distance + previous.depth) / 3) % 2
                    local shade = band == 0 and 1 or 0.86
                    strip.grass:ClearAllPoints()
                    strip.grass:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 0, bottom)
                    strip.grass:SetSize(TRACK_WIDTH, top - bottom)
                    strip.grass:SetColorTexture(0.25 * shade, 0.55 * shade, 0.22 * shade, 1)
                    strip.road:ClearAllPoints()
                    strip.road:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", previous.x - previous.half, bottom)
                    strip.road:SetSize(previous.half * 2, top - bottom)
                    strip.road:SetColorTexture(0.42 * shade, 0.36 * shade, 0.30 * shade, 1)
                    if vertexOffsets then
                        local leftShift = (point.x - point.half) - (previous.x - previous.half)
                        local rightShift = (point.x + point.half) - (previous.x + previous.half)
                        pcall(strip.road.SetVertexOffset, strip.road, 1, leftShift, 0)
                        pcall(strip.road.SetVertexOffset, strip.road, 3, rightShift, 0)
                    end
                    for side, lane in ipairs(strip.lanes) do
                        lane:ClearAllPoints()
                        lane:SetPoint("BOTTOM", area, "BOTTOMLEFT", previous.x + (side * 2 - 3) * previous.half / 3, bottom)
                        lane:SetSize(math.max(1, previous.half * 0.04), top - bottom)
                        lane:SetColorTexture(1, 1, 1, band == 0 and 0.8 or 0)
                        lane:Show()
                    end
                    strip.grass:Show(); strip.road:Show()
                    lowestFree = top
                else
                    strip.grass:Hide(); strip.road:Hide(); strip.lanes[1]:Hide(); strip.lanes[2]:Hide()
                end
            end
            previous = point
        end
    end
    return track
end

---@param area table
---@return table|nil scene, string report
local function buildScene(area)
    local ok, scene = pcall(CreateFrame, "ModelScene", nil, area)
    if not ok or not scene then return nil, "no ModelScene: " .. tostring(scene) end
    scene:SetPoint("TOPLEFT", area, "TOPLEFT", TRACK_WIDTH, 0); scene:SetPoint("BOTTOMRIGHT")
    local background = scene:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints(); background:SetColorTexture(0.12, 0.12, 0.16, 1)
    local notes = {}
    local function call(target, method, ...)
        if not (target and target[method]) then notes[#notes + 1] = method .. "=missing" return false end
        local called, result = pcall(target[method], target, ...)
        if not called then notes[#notes + 1] = method .. "=" .. tostring(result) end
        return called, result
    end
    call(scene, "SetCameraFieldOfView", 0.9)
    call(scene, "SetCameraNearClip", 0.1); call(scene, "SetCameraFarClip", 200)
    call(scene, "SetCameraPosition", -4, 0, 2.2)
    call(scene, "SetCameraOrientationByYawPitchRoll", 0, 0.3, 0)
    call(scene, "SetLightDirection", 0.5, 0.5, -0.7)
    scene.actors = {}
    local companion = addon.AzeCaught.Active()
    for index, lane in ipairs({ -1.2, 0, 1.2 }) do
        local created, actor = call(scene, "CreateActor")
        if created and actor then
            local loaded
            if index == 2 and companion and (tonumber(companion.disp) or 0) > 0 then
                loaded = call(actor, "SetModelByCreatureDisplayID", companion.disp)
            end
            if not loaded then loaded = call(actor, "SetModelByUnit", "player") end
            call(actor, "SetYaw", math.pi)
            call(actor, "SetAnimation", 4)
            actor.lane, actor.start = lane, 3 + index * 4
            scene.actors[#scene.actors + 1] = actor
        end
    end
    return scene, ("%d actors, companion %s; %s"):format(#scene.actors,
        companion and ("display " .. tostring(companion.disp)) or "none",
        #notes > 0 and table.concat(notes, ", ") or "every call ok")
end

function DevProbe.LaneProbe()
    if laneProbeRunning then addon.Print("lane probe: already running") return end
    laneProbeRunning = true
    local window = CreateFrame("Frame", nil, UIParent)
    window:SetSize(TRACK_WIDTH * 2, TRACK_HEIGHT); window:SetPoint("CENTER"); window:SetFrameStrata("DIALOG")
    if window.SetClipsChildren then window:SetClipsChildren(true) end
    local probeModel = CreateFrame("PlayerModel", nil, window)

    laneReport("L1", "texture " .. presentNames(window:CreateTexture(), LANE_NAMES.texture))
    laneReport("L1", "frame " .. presentNames(window, LANE_NAMES.frame) .. "; Screenshot " .. tostring(type(Screenshot) == "function"))
    laneReport("L1", "model " .. presentNames(probeModel, LANE_NAMES.model))

    local idleRate = GetFramerate()
    local track = buildTrack(window)
    local scene, sceneReport = buildScene(window)
    if scene then
        local actorProbe = scene.actors[1]
        laneReport("L1", "scene " .. presentNames(scene, LANE_NAMES.scene))
        laneReport("L1", "actor " .. presentNames(actorProbe, LANE_NAMES.actor))
    end
    laneReport("L2", ("%d strips, corner offsets %s; screenshot the left half (hills, curve, crest hiding the track)")
        :format(STRIPS, track.vertexOffsets and "on" or "not available"))
    laneReport("L3", sceneReport)

    -- actors cannot load a creature without its display id (always 0 here): the companion is a Companion Dash model
    -- frame over the scene, placed where the scene projects a 3D point, sized by its depth
    local companion = addon.AzeCaught.Active()
    local overlays = {}
    if scene and companion then
        for index, setup in ipairs({ { lane = 0, depth = 2.2, size = 110 }, { lane = 1.2, walking = true, size = 150 } }) do
            local view = addon.ModelView.New(window, { width = setup.size, height = setup.size, facing = setup.walking and 0 or math.pi, pad = 1.4, idle = "run" })
            local model = view.frame
            model:SetFrameLevel(scene:GetFrameLevel() + 5)
            local box = model:CreateTexture(nil, "BACKGROUND"); box:SetAllPoints(); box:SetColorTexture(1, 0, 0, 0.25)
            view.Show(companion)
            view.Play("run", { restart = true })
            overlays[index] = { view = view, model = model, setup = setup }
        end
    end
    local sceneScale = scene and scene:GetEffectiveScale() or 1
    ---@param overlay table
    ---@param depth number
    local function placeOverlay(overlay, depth)
        local okProjected, screenX, screenY = pcall(scene.Project3DPointTo2D, scene, depth, overlay.setup.lane, 0)
        if not okProjected or not screenX then overlay.model:Hide() return end
        local size = overlay.setup.size * 2.2 / depth
        overlay.model:SetSize(size * 1.4, size * 1.4)
        overlay.model:ClearAllPoints()
        overlay.model:SetPoint("BOTTOM", scene, "BOTTOMLEFT", screenX / sceneScale, screenY / sceneScale - size * 0.2)
        overlay.model:Show()
    end
    if overlays[1] then placeOverlay(overlays[1], overlays[1].setup.depth) end
    C_Timer.After(2, function()
        if not companion then laneReport("L6", "no active companion: select one and run the probe again") return end
        for index, overlay in ipairs(overlays) do
            local model = overlay.model
            local left, bottom, width, height = model:GetRect()
            laneReport("L6", ("frame %d: shown %s visible %s rendered %s level %d (scene %d) rect %s %s %s %s; parent rect %s"):format(index,
                tostring(model:IsShown()), tostring(model:IsVisible()), tostring(overlay.view.IsRendered()),
                model:GetFrameLevel(), scene:GetFrameLevel(), rounded(left), rounded(bottom), rounded(width), rounded(height),
                table.concat({ rounded((select(1, window:GetRect()))), rounded((select(2, window:GetRect()))) }, " ")))
        end
        laneReport("L6", ("companion npc %s as model frames: runner seen from behind in the middle lane, a second one walks toward the camera in the right lane and grows; scene scale %.2f; screenshot it")
            :format(tostring(companion.npc), sceneScale))
    end)

    probeModel:SetSize(80, 80); probeModel:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 4, 4)
    local unitSet = pcall(probeModel.SetUnit, probeModel, "player")
    if probeModel.FreezeAnimation then
        local called, errorMessage = pcall(probeModel.FreezeAnimation, probeModel, 4, 0, 200)
        laneReport("L4", "FreezeAnimation(run, 0, 200) " .. (called and "ok" or tostring(errorMessage)) .. " (bottom-left model should stand still mid-stride)")
    else
        laneReport("L4", "no FreezeAnimation; SetUnit " .. tostring(unitSet))
    end

    local distance, frames, slowest = 0, 0, 0
    local started = GetTime()
    window:SetScript("OnUpdate", function(_, elapsed)
        frames = frames + 1
        slowest = math.max(slowest, elapsed)
        distance = distance + elapsed * 14
        local before = debugprofilestop()
        track.Draw(distance)
        if scene then
            for _, actor in ipairs(scene.actors) do
                local depth = 14 - ((distance * 0.4 + actor.start) % 14)
                pcall(actor.SetPosition, actor, depth, actor.lane, 0)
            end
            if overlays[2] then placeOverlay(overlays[2], 1.6 + 12 - ((distance * 0.4) % 12)) end
        end
        window.drawMs = (window.drawMs or 0) + (debugprofilestop() - before)
    end)

    C_Timer.After(6, function()
        if scene and scene.Project3DPointTo2D then
            local projected = { pcall(scene.Project3DPointTo2D, scene, 6, 0, 0) }
            laneReport("L3", "Project3DPointTo2D(6, 0, 0) -> " .. tostring(projected[2]) .. ", " .. tostring(projected[3])
                .. (projected[1] and "" or " (error)"))
        end
        laneReport("L5", ("fps idle %.0f, running %.0f, slowest frame %.0f ms, draw %.2f ms per frame")
            :format(idleRate, GetFramerate(), slowest * 1000, (window.drawMs or 0) / math.max(1, frames)))
    end)
    C_Timer.After(14, function()
        window:SetScript("OnUpdate", nil); window:Hide()
        for _, overlay in ipairs(overlays) do overlay.view.Show(nil); overlay.model:Hide() end
        laneProbeRunning = false
        addon.Print(("lane probe: done after %.0f s. Send the lane lines above (or /reload: they are saved) and one screenshot."):format(GetTime() - started))
    end)
end

-- /ggd lane props: shows candidate game models for Companion Surfer's obstacles, each in its own little prop scene (the
-- same ModelView scene the game uses), fitted into a 2.4 m box, seen as the game camera sees it (looking along +x, yaw 0),
-- with its name, file id, drawn size and yaw. A click on a cell turns its model a quarter. The last cell checks the
-- actor placement: two mine carts, a small and a large one, must stand at the same distance left and right of the white
-- line (else the client scales positions with the actor). Prints "lane L7" lines per model after 6 s; the close button
-- (or 120 s) ends it.
local PROP_CANDIDATES = {
    { 197751, "subway car (train)" }, { 197752, "subway ramp" }, { 198670, "wooden stairs (ramp)" },
    { 198012, "inn bench (low)" }, { 197274, "Ironforge bench" }, { 198011, "Duskwood bench" },
    { 189492, "iron gate segment (high)" }, { 189491, "gatepost (high)" }, { 189480, "Duskwood gate" },
    { 197113, "centaur arch" }, { 189915, "Elwynn log" }, { 190657, "Westfall wagon (train?)" },
    { 189375, "gypsy wagon (train?)" }, { 197707, "gnome rocket cart" },
    { 190680, "Zul'Gurub force field (high)" }, { 165586, "arcane lightning" }, { 165587, "arcane lightning 01" },
    { 165588, "arcane lightning 02" }, { 166248, "weather machine lightning" }, { 190694, "Zul'Gurub lightning" },
}
local PROP_CELL_WIDTH, PROP_CELL_HEIGHT, PROP_COLUMNS = 150, 120, 5
local PROP_FOCAL = 120
local propProbeRunning = false

function DevProbe.LanePropsProbe()
    if propProbeRunning then addon.Print("lane props: already running") return end
    local ModelView = addon.ModelView
    local rows = math.ceil((#PROP_CANDIDATES + 1) / PROP_COLUMNS)
    local window = CreateFrame("Frame", nil, UIParent)
    window:SetSize(PROP_CELL_WIDTH * PROP_COLUMNS, PROP_CELL_HEIGHT * rows); window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG"); window:EnableMouse(true)
    if window.SetClipsChildren then window:SetClipsChildren(true) end
    local background = window:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints(); background:SetColorTexture(0.40, 0.58, 0.84, 1)
    local cells = {}
    local function newCell(index)
        local column, row = (index - 1) % PROP_COLUMNS, math.floor((index - 1) / PROP_COLUMNS)
        local cell = CreateFrame("Frame", nil, window)
        cell:SetSize(PROP_CELL_WIDTH, PROP_CELL_HEIGHT)
        cell:SetPoint("TOPLEFT", window, "TOPLEFT", column * PROP_CELL_WIDTH, -row * PROP_CELL_HEIGHT)
        cell.yaw = 0
        cell:EnableMouse(true)
        cell:SetScript("OnMouseDown", function() cell.yaw = (cell.yaw + math.pi / 2) % (2 * math.pi) end)
        local ground = cell:CreateTexture(nil, "BORDER"); ground:SetPoint("BOTTOMLEFT"); ground:SetPoint("BOTTOMRIGHT")
        ground:SetHeight(40); ground:SetColorTexture(0.30, 0.40, 0.22, 1)
        local edge = cell:CreateTexture(nil, "ARTWORK"); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT"); edge:SetWidth(1)
        edge:SetColorTexture(0, 0, 0, 0.6)
        cell.scene = ModelView.NewScene(cell, { width = PROP_CELL_WIDTH, height = PROP_CELL_HEIGHT, focal = PROP_FOCAL,
            center = { PROP_CELL_WIDTH / 2, 70 } })
        if cell.scene then cell.scene.frame:SetPoint("BOTTOMLEFT"); cell.scene.frame:SetFrameLevel(cell:GetFrameLevel() + 1) end
        local label = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("BOTTOM", cell, "BOTTOM", 0, 3); label:SetWidth(PROP_CELL_WIDTH - 6)
        local overlay = CreateFrame("Frame", nil, cell); overlay:SetAllPoints(); overlay:SetFrameLevel(cell:GetFrameLevel() + 4)
        label:SetParent(overlay)
        cell.label = label
        cells[index] = cell
        return cell
    end
    for index, candidate in ipairs(PROP_CANDIDATES) do
        local cell = newCell(index)
        cell.file, cell.name = candidate[1], candidate[2]
    end
    local check = newCell(#PROP_CANDIDATES + 1)
    check.file = false   -- no model of its own: it shows two carts to compare
    local line = check:CreateTexture(nil, "ARTWORK"); line:SetPoint("BOTTOM", check, "BOTTOM", 0, 20)
    line:SetSize(2, 90); line:SetColorTexture(1, 1, 1, 0.9)
    check.label:SetText("placement check: carts at equal distance left and right of the line")
    if not cells[1].scene then laneReport("L7", "no ModelScene with CreateActor on this client: props stay textures") end

    propProbeRunning = true
    local started = GetTime()
    local function close()
        window:SetScript("OnUpdate", nil); window:Hide()
        propProbeRunning = false
        addon.Print("lane props: closed. Send the lane L7 lines and a screenshot, and say which models look right.")
    end
    local closeButton = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", 2, 2); closeButton:SetFrameLevel(window:GetFrameLevel() + 20)
    closeButton:SetScript("OnClick", close)
    window:SetScript("OnUpdate", function()
        for _, cell in ipairs(cells) do
            local scene = cell.scene
            if scene then
                scene.Begin()
                if cell == check then
                    scene.Put(189827, 8, -1.6, -1.2, { height = 0.6 }, 0)
                    scene.Put(189827, 8, 1.6, -1.2, { height = 1.4 }, 0)
                elseif cell.file then
                    local drawn = scene.Put(cell.file, 8, 0, -1.2, { length = 2.4, width = 2.4, height = 2.4 }, cell.yaw)
                    local box = ModelView.propBoxes[cell.file]
                    cell.label:SetText(("%s\n%d %s yaw %d"):format(cell.name, cell.file, drawn and box
                        and ("%.1f x %.1f x %.1f"):format(box[4] - box[1], box[5] - box[2], box[6] - box[3]) or "|cffff7733not drawn|r",
                        math.floor(math.deg(cell.yaw) + 0.5)))
                end
                scene.Finish()
            end
        end
        if GetTime() - started > 120 then close() end
    end)
    C_Timer.After(6, function()
        local scene = cells[1].scene
        if scene then
            laneReport("L7", ("scene calibrated %s, field of view %.3f, +y drawn %s, shift %.3f %.3f"):format(tostring(scene.calibrated),
                scene.fieldOfView, scene.lateral > 0 and "right" or "left", scene.shift[1], scene.shift[2]))
        end
        for _, cell in ipairs(cells) do
            if cell.file then
                local box = ModelView.propBoxes[cell.file]
                laneReport("L7", ("%d %s: %s"):format(cell.file, cell.name, box and ("drawn, box %.2f %.2f %.2f .. %.2f %.2f %.2f")
                    :format(box[1], box[2], box[3], box[4], box[5], box[6]) or "not drawn"))
            end
        end
    end)
end

-- /ggd lane scenes: hand-made Companion Surfer scenes drawn frozen by the game's own view (LaneRunnerView.ShowScene), each
-- 3 s with the game models and 3 s from textures, a screenshot of each (Screenshot()), and every drawn model piece and
-- coin journaled ("lane L8" lines: frame level, camera-space point, fitted size) to compare placement, size and order.
-- The scenes: obstacles in front of, next to and behind the runner, side by side and staggered, on the ground, on a roof,
-- jumping, rolling. Opens the Games tab on Companion Surfer; runs about 95 s; `/ggd lane scenes` again stops it.
local SCENE_SECONDS, SHOT_AT, SCENE_DISTANCE = 3, 2.2, 200
local LANE_SCENES = {
    { "S1 one train ahead (mid, 8 m)", { { "train", 0, 8 } } },
    { "S2 three trains side by side (10 m)", { { "train", -1, 10 }, { "train", 0, 10 }, { "train", 1, 10 } }, lane = -1 },
    { "S3 trains staggered: left 4 m, mid 12 m, right 20 m", { { "train", -1, 4 }, { "train", 0, 12 }, { "train", 1, 20 } }, lane = 1 },
    { "S4 runner next to a train (left lane, -6..10 m)", { { "train", -1, -6 } } },
    { "S5 runner on a roof (mid), next train at 16 m", { { "train", 0, -8, 20 }, { "train", 0, 16 } }, y = 3.2 },
    { "S6 jumping over a low barrier (1 m)", { { "low", 0, 1 } }, y = 1.4 },
    { "S7 rolling under a high barrier (1 m)", { { "high", 0, 1 } }, rolling = 0.3 },
    { "S8 ramp at 3 m into a train at 12 m (mid)", { { "ramp", 0, 3 }, { "train", 0, 12 } }, lane = -1 },
    { "S9 barrier at 6 m in front of a train at 14 m (right)", { { "low", 1, 6 }, { "train", 1, 14 } } },
    { "S10 oncoming train (mid, 20 m)", { { "train", 0, 20, 16, true } }, lane = 1 },
    { "S11 coins before, on and behind a train (mid)", { { "train", 0, 8 } }, lane = -1,
        coins = { { 0, 4, 1 }, { 0, 12, 3.8 }, { 0, 16, 3.8 }, { 0, 30, 1 }, { -1, 10, 1 } } },
    { "S12 far rows: low 30 m, high 45 m, train 50 m", { { "low", -1, 30 }, { "high", 0, 45 }, { "train", 1, 50 } } },
    { "S13 a train passed the runner (right, -12..2 m)", { { "train", 1, -12, 14 } } },
    { "S14 high, low, train side by side (6 m)", { { "high", -1, 6 }, { "low", 0, 6 }, { "train", 1, 6 } } },
}
local sceneTicker

-- A run on a hand-made course at SCENE_DISTANCE: obstacles { kind, lane, depth[, length[, moving]] }, coins
-- { lane, depth, y }, the runner in `lane` at height `y` (rolling when `rolling`).
---@param spec table
---@return table run
local function sceneRun(spec)
    local LaneRunner = addon.LaneRunner
    local run = LaneRunner.New(1)
    local course = run.course
    course.obstacles, course.coins, course.rows, course.nextZ = {}, {}, {}, 1e9
    run.distance = SCENE_DISTANCE
    for index, entry in ipairs(spec[2]) do
        local kind = entry[1]
        local length = entry[4] or (kind == "low" or kind == "high") and LaneRunner.BARRIER_DEPTH
            or kind == "ramp" and LaneRunner.RAMP_LENGTH or 16
        local z = SCENE_DISTANCE + entry[3]
        course.obstacles[index] = { id = index, kind = kind, lane = entry[2], z = z, previousZ = z, length = length,
            moving = entry[5] or nil, style = index % 4 + 1 }
    end
    for index, entry in ipairs(spec.coins or {}) do
        course.coins[index] = { id = 100 + index, lane = entry[1], z = SCENE_DISTANCE + entry[2], y = entry[3] }
    end
    run.lane, run.fromLane = spec.lane or 0, spec.lane or 0
    run.x, run.y = LaneRunner.LaneX(run.lane), spec.y or 0
    run.grounded = (spec.y or 0) == 0
    run.rolling = spec.rolling or 0
    return run
end

function DevProbe.LaneScenes()
    local View = addon.LaneRunnerView
    if sceneTicker then
        sceneTicker.stop()
        addon.Print("lane scenes: stopped")
        return
    end
    if View.state.run then addon.Print("lane scenes: finish the run first") return end
    addon.UI.ShowFull()
    addon.GamesTab.SelectGame("lanes")
    View.PreloadProps()
    local wasFlat = View.state.flat
    local steps = {}
    -- the first pass draws every scene once, so all models are loaded before the screenshots
    for index, spec in ipairs(LANE_SCENES) do steps[#steps + 1] = { spec = spec, flat = false, seconds = 0.4, warm = true, index = index } end
    for index, spec in ipairs(LANE_SCENES) do
        steps[#steps + 1] = { spec = spec, flat = false, seconds = SCENE_SECONDS, index = index }
        steps[#steps + 1] = { spec = spec, flat = true, seconds = SCENE_SECONDS, index = index }
    end
    local stepIndex, stepStarted, shot = 0, 0, false
    local ticker = CreateFrame("Frame")
    local function stop()
        ticker:SetScript("OnUpdate", nil)
        View.state.flat = wasFlat
        View.ShowScene(nil)
        sceneTicker = nil
        addon.Print("lane scenes: done. The screenshots are in the game's Screenshots folder; /reload saves the L8 lines.")
    end
    sceneTicker = { stop = stop }
    local function begin(step)
        View.state.flat = step.flat
        local label = step.spec[1] .. (step.flat and "  [flat]" or "  [models]")
        if step.warm then
            View.ShowScene(sceneRun(step.spec), label)
        else
            laneReport("L8", ("%s at %s"):format(label, date("%H:%M:%S")))
            View.ShowScene(sceneRun(step.spec), label, function(line) laneReport("L8", "  " .. line) end)
        end
    end
    ticker:SetScript("OnUpdate", function()
        local now = GetTime()
        local step = steps[stepIndex]
        if step and not step.warm and not shot and now - stepStarted >= SHOT_AT then
            shot = true
            if type(Screenshot) == "function" then pcall(Screenshot) end
        end
        if stepIndex == 0 or now - stepStarted >= step.seconds then
            stepIndex = stepIndex + 1
            if not steps[stepIndex] then stop() return end
            stepStarted, shot = now, false
            begin(steps[stepIndex])
        end
    end)
    addon.Print(("lane scenes: %d scenes, models then flat, %d s each with a screenshot; /ggd lane scenes stops")
        :format(#LANE_SCENES, SCENE_SECONDS))
end

if addon.IS_DEVELOPMENT_BUILD then
    -- /ggd anim             run the probe P1-P8
    -- /ggd anim speed 0.25  slow motion for every animation and tween (1 = normal)
    addon.SlashCommands.anim = function(arguments)
        local word, value = tostring(arguments or ""):match("^%s*(%S*)%s*(%S*)")
        if word == "speed" then
            addon.Animate.speed = addon.Utility.Clamp(tonumber(value) or 1, 0.05, 4)
            addon.Print(("anim speed %.2f"):format(addon.Animate.speed))
            return
        end
        addon.Log.Protected("devProbe.anim", "the animation probe failed", DevProbe.AnimationProbe)
    end
    -- /ggd lane             the lane runner probe L1-L5 (strip track, ModelScene actors, frame rate)
    -- /ggd lane props       candidate game models for Companion Surfer's obstacles (L7)
    -- /ggd lane flat        Companion Surfer draws its obstacles from textures (again), to compare
    -- /ggd lane scenes      hand-made Companion Surfer scenes, models and flat, a screenshot each (L8); again: stop
    -- /ggd lane stats       the obstacle model counters of the current or last run (late models, scene pool)
    addon.SlashCommands.lane = function(arguments)
        local word = tostring(arguments or ""):match("^%s*(%S*)")
        if word == "props" then
            addon.Log.Protected("devProbe.lane", "the lane props probe failed", DevProbe.LanePropsProbe)
        elseif word == "scenes" then
            addon.Log.Protected("devProbe.lane", "the lane scenes failed", DevProbe.LaneScenes)
        elseif word == "stats" then
            local stats = addon.LaneRunnerView.stats
            addon.Print(("lane stats: late %d obstacles (%d frames), pool empty %d, peak %d of %d scenes, prefetched %d")
                :format(stats.late, stats.lateFrames, stats.poolEmpty, stats.peak, stats.scenes, stats.prefetched))
        elseif word == "flat" then
            local state = addon.LaneRunnerView.state
            state.flat = not state.flat
            addon.Print("Companion Surfer obstacles: " .. (state.flat and "textures" or "game models"))
        else
            addon.Log.Protected("devProbe.lane", "the lane probe failed", DevProbe.LaneProbe)
        end
    end
    -- /ggd game sim <n>     n fake leaderboard players (memory only: never stored, never sent); 0 removes them
    addon.SlashCommands.game = function(arguments)
        local word, value = tostring(arguments or ""):match("^%s*(%S*)%s*(%S*)")
        if word ~= "sim" then addon.Print("usage: game sim <count>") return end
        local count = addon.Games.Simulate(tonumber(value) or 0, addon.Utility.Now(), math.random)
        addon.Print(("game sim: %d simulated players (not stored, not sent)"):format(count))
        addon.Events.Fire("DATA_CHANGED", "games-local")
    end
end
