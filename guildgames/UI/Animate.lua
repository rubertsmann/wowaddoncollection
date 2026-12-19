local addonName, addon = ...

-- Animation helpers. Hybrid, per features/014-guild-game-base/evidence/animations-research.md (pitfalls K1..K7):
--   * AnimationGroup for effects that end where they started (fade in, pulse, shake, glow);
--   * one shared OnUpdate driver (Animate.Tween) for motion that changes real layout, so the anchor and the hit rect move
--     with the region (pitfalls K1/K2 do not apply).
-- Every effect is safe: an unsupported animation type or any error applies the final state at once and calls onDone
-- exactly once, so game logic never waits on an animation that cannot play.
---@class AnimateModule
---@field speed number time multiplier for every animation (debug slow motion: /ggd anim speed 0.25)
local Animate = {}
addon.Animate = Animate

Animate.speed = 1

---@type table<string, boolean> animation type -> CreateAnimation accepted it on this client
local supportCache = {}
---@type table|nil hidden frame the support probe creates groups on
local probeFrame
-- region -> effect name -> AnimationGroup (weak keys: a region that goes away takes its groups with it)
local groupsByRegion = setmetatable({}, { __mode = "k" })

-- Whether this client accepts `animationType` in CreateAnimation (cached).
---@param animationType string "Alpha"|"Scale"|"Translation"|"Rotation"|"Path"|"FlipBook"|...
---@return boolean
function Animate.Supported(animationType)
    if supportCache[animationType] ~= nil then return supportCache[animationType] end
    local ok, animation = pcall(function()
        probeFrame = probeFrame or CreateFrame("Frame")
        local group = probeFrame:CreateAnimationGroup()
        return group:CreateAnimation(animationType)
    end)
    supportCache[animationType] = (ok and animation ~= nil) and true or false
    return supportCache[animationType]
end

-- Plays the cached group `effectName` of `region`, building it with build(group) the first time. finalState() is the
-- state the region must be in afterwards; it runs when the group finishes, or at once when anything fails.
---@param region table
---@param effectName string
---@param requiredTypes string[]
---@param build fun(group: table)
---@param finalState fun()
---@param onDone? fun()
local function play(region, effectName, requiredTypes, build, finalState, onDone)
    local finished = false
    local function finish()
        if finished then return end
        finished = true
        pcall(finalState)
        if onDone then onDone() end
    end
    local ok, errorMessage = pcall(function()
        for _, animationType in ipairs(requiredTypes) do
            if not Animate.Supported(animationType) then error("animation type not supported: " .. animationType) end
        end
        local groups = groupsByRegion[region]
        if not groups then groups = {}; groupsByRegion[region] = groups end
        local group = groups[effectName]
        if not group then
            group = region:CreateAnimationGroup()
            build(group)
            groups[effectName] = group
        end
        group:Stop()   -- a replay restarts cleanly (K7); the replaced run's onDone is dropped with its script
        group:SetScript("OnFinished", finish)
        if group.SetAnimationSpeedMultiplier then group:SetAnimationSpeedMultiplier(Animate.speed) end
        group:Play()
    end)
    if not ok then
        addon.Log.Debug("animate.play", "an animation could not play; its end state was applied directly",
            { effect = effectName, error = tostring(errorMessage) })
        finish()
    end
end

---@param animation table
---@param fromAlpha number
---@param toAlpha number
---@param duration number
---@param order integer
local function alphaStep(animation, fromAlpha, toAlpha, duration, order)
    animation:SetFromAlpha(fromAlpha); animation:SetToAlpha(toAlpha)
    animation:SetDuration(duration); animation:SetOrder(order)
end

-- Scale from -> to (SetScaleFrom/To on current clients, the relative SetScale on old ones)
---@param animation table
---@param fromScale number
---@param toScale number
local function scaleStep(animation, fromScale, toScale)
    if animation.SetScaleFrom and animation.SetScaleTo then
        animation:SetScaleFrom(fromScale, fromScale); animation:SetScaleTo(toScale, toScale)
    else
        animation:SetScale(toScale / fromScale, toScale / fromScale)
    end
end

-- Shows `region` and fades it in from transparent. Ends fully opaque (SetToFinalAlpha, K3).
---@param region table
---@param duration? number default 0.3
---@param onDone? fun()
function Animate.FadeIn(region, duration, onDone)
    region:Show()
    play(region, "fadeIn", { "Alpha" }, function(group)
        if group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
        local fade = group:CreateAnimation("Alpha")
        alphaStep(fade, 0, 1, duration or 0.3, 1)
        fade:SetSmoothing("OUT")
    end, function() region:SetAlpha(1) end, onDone)
end

-- Grows `region` to peakScale and back (scale animations end where they started).
---@param region table
---@param peakScale? number default 1.15
---@param duration? number total seconds, default 0.25
---@param onDone? fun()
function Animate.Pulse(region, peakScale, duration, onDone)
    peakScale, duration = peakScale or 1.15, duration or 0.25
    play(region, "pulse", { "Scale" }, function(group)
        local grow = group:CreateAnimation("Scale")
        scaleStep(grow, 1, peakScale); grow:SetDuration(duration / 2); grow:SetOrder(1); grow:SetSmoothing("OUT")
        local shrink = group:CreateAnimation("Scale")
        scaleStep(shrink, peakScale, 1); shrink:SetDuration(duration / 2); shrink:SetOrder(2); shrink:SetSmoothing("IN")
    end, function() end, onDone)
end

-- Horizontal offsets of a shake that ends where it started: +p, -2p, +2p, ..., back to 0.
---@param pixels number
---@param count integer number of movements (at least 2)
---@return number[]
function Animate.ShakeOffsets(pixels, count)
    count = math.max(2, math.floor(count or 4))
    local offsets, position = {}, 0
    for index = 1, count - 1 do
        local target = (index % 2 == 1) and pixels or -pixels
        offsets[index] = target - position
        position = target
    end
    offsets[count] = -position
    return offsets
end

-- Shakes `region` sideways: `count` Translation steps of 0.04 s that add up to zero (it ends where it started).
---@param region table
---@param pixels? number default 4
---@param count? integer default 4
---@param onDone? fun()
function Animate.Shake(region, pixels, count, onDone)
    local offsets = Animate.ShakeOffsets(pixels or 4, count or 4)
    play(region, "shake" .. #offsets .. ":" .. (pixels or 4), { "Translation" }, function(group)
        for index, offset in ipairs(offsets) do
            local step = group:CreateAnimation("Translation")
            step:SetOffset(offset, 0); step:SetDuration(0.04); step:SetOrder(index)
        end
    end, function() end, onDone)
end

-- Flashes a glow texture (ADD blend) `times` times: alpha 0 -> 1 -> 0. Ends hidden at alpha 0.
---@param region table
---@param times? integer default 2
---@param onDone? fun()
function Animate.Glow(region, times, onDone)
    times = math.max(1, math.floor(times or 2))
    region:SetAlpha(0)
    region:Show()
    play(region, "glow" .. times, { "Alpha" }, function(group)
        if group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
        for index = 1, times do
            local brighten = group:CreateAnimation("Alpha")
            alphaStep(brighten, 0, 1, 0.18, index * 2 - 1); brighten:SetSmoothing("OUT")
            local dim = group:CreateAnimation("Alpha")
            alphaStep(dim, 1, 0, 0.32, index * 2); dim:SetSmoothing("IN")
        end
    end, function() region:SetAlpha(0); region:Hide() end, onDone)
end

------------------------------------------------------------------ tween driver (OnUpdate)

---@class Tween
---@field elapsed number
---@field duration number
---@field onStep fun(elapsed: number)
---@field onDone? fun()

---@type table<string, Tween>
local tweens = {}
---@type table|nil
local driverFrame

-- Ends the tween `key`: removes it, then calls its onDone (errors are logged, never thrown).
---@param key string
---@param tween Tween
local function completeTween(key, tween)
    if tweens[key] == tween then tweens[key] = nil end
    if tween.onDone then addon.Log.Protected("animate.tween", "a tween's end handler failed", tween.onDone) end
end

---@param _ table
---@param elapsedSeconds number
local function onUpdate(_, elapsedSeconds)
    local active = {}
    for key, tween in pairs(tweens) do active[#active + 1] = { key = key, tween = tween } end
    for _, entry in ipairs(active) do
        local tween = entry.tween
        if tweens[entry.key] == tween then   -- not replaced by an earlier step of this frame
            tween.elapsed = math.min(tween.duration, tween.elapsed + elapsedSeconds * Animate.speed)
            local ok, errorMessage = pcall(tween.onStep, tween.elapsed)
            if not ok then
                addon.Log.Warning("animate.tween", "a tween step failed; the tween was ended", { key = entry.key, error = tostring(errorMessage) })
                completeTween(entry.key, tween)
            elseif tween.elapsed >= tween.duration then
                completeTween(entry.key, tween)
            end
        end
    end
    if next(tweens) == nil and driverFrame then driverFrame:SetScript("OnUpdate", nil) end
end

-- Calls onStep(elapsed) every rendered frame for `duration` seconds (last call with elapsed = duration), then onDone().
-- A tween started with the key of a running one replaces it; the replaced one's onDone is NOT called.
-- The driver frame has no parent: closing the window does not stop a tween, so a flip always lands.
---@param key string
---@param duration number
---@param onStep fun(elapsed: number)
---@param onDone? fun()
function Animate.Tween(key, duration, onStep, onDone)
    driverFrame = driverFrame or CreateFrame("Frame")
    tweens[key] = { elapsed = 0, duration = math.max(0, duration or 0), onStep = onStep, onDone = onDone }
    driverFrame:SetScript("OnUpdate", onUpdate)
end

-- Whether a tween with this key is running.
---@param key string
---@return boolean
function Animate.IsTweening(key) return tweens[key] ~= nil end

-- Jumps the tween `key` to its end (final step, then onDone). Nothing when it is not running.
---@param key string
function Animate.FinishTween(key)
    local tween = tweens[key]
    if not tween then return end
    tween.elapsed = tween.duration
    pcall(tween.onStep, tween.duration)
    completeTween(key, tween)
end

-- for tests: the driver's OnUpdate handler
Animate._onUpdate = onUpdate

------------------------------------------------------------------ particle effects (tween-driven, pooled textures)
-- Visual only: they use math.random (never the game's random source) and never decide anything.

local SPARKLE_TEXTURE = "Interface\\Cooldown\\star4"
local RING_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
Animate.SPARKLE_TEXTURE = SPARKLE_TEXTURE

---@param texture table
---@param path string
---@param red number
---@param green number
---@param blue number
local function texturedOrColor(texture, path, red, green, blue)
    addon.UIHelpers.SetTextureOr(texture, path, { red, green, blue })
    texture:SetVertexColor(red, green, blue)
    pcall(texture.SetBlendMode, texture, "ADD")
end

local poolsByLayer = setmetatable({}, { __mode = "k" })

-- `count` pooled textures of `layer` (created on first use, hidden).
---@param layer table
---@param poolName string
---@param count integer
---@param path string
---@return table[]
local function pool(layer, poolName, count, path)
    local pools = poolsByLayer[layer] or {}
    poolsByLayer[layer] = pools
    local textures = pools[poolName] or {}
    pools[poolName] = textures
    for index = #textures + 1, count do
        local texture = layer:CreateTexture(nil, "OVERLAY", nil, 7)
        texture:SetTexture(path)
        pcall(texture.SetBlendMode, texture, "ADD")
        texture:Hide()
        textures[index] = texture
    end
    return textures
end

---@class BurstOptions
---@field count? integer default 20
---@field color? number[] default gold
---@field speed? number pixels per second, default 160
---@field gravity? number pixels per second squared (positive pulls down), default 220
---@field size? number default 14
---@field duration? number default 1.1
---@field spread? number radians around straight up, default 2*pi (all directions)
---@field path? string texture

-- Sparkles burst from (x, y) relative to `anchor`'s centre, drift, fall with gravity, spin and fade. A new burst with
-- the same key replaces the running one.
---@param key string
---@param layer table frame the particles are drawn on
---@param anchor table region the burst is centred on
---@param x number
---@param y number
---@param options? BurstOptions
function Animate.Burst(key, layer, anchor, x, y, options)
    options = options or {}
    local count, duration = options.count or 20, options.duration or 1.1
    local color = options.color or { 1, 0.85, 0.3 }
    local speed, gravity, size = options.speed or 160, options.gravity or 220, options.size or 14
    local spread = options.spread or (2 * math.pi)
    local textures = pool(layer, "burst:" .. key, count, options.path or SPARKLE_TEXTURE)
    for _, texture in ipairs(textures) do texture:Hide() end   -- a replaced burst's particles go with it
    local particles = {}
    for index = 1, count do
        local texture = textures[index]
        texturedOrColor(texture, options.path or SPARKLE_TEXTURE, color[1], color[2], color[3])
        local angle = math.pi / 2 + (math.random() - 0.5) * spread
        local velocity = speed * (0.4 + 0.8 * math.random())
        particles[index] = { texture = texture, vx = math.cos(angle) * velocity, vy = math.sin(angle) * velocity,
            spin = (math.random() - 0.5) * 12, size = size * (0.5 + math.random()), life = duration * (0.6 + 0.4 * math.random()) }
    end
    Animate.Tween("burst:" .. key, duration, function(elapsed)
        for _, particle in ipairs(particles) do
            local texture = particle.texture
            if elapsed >= particle.life then
                texture:Hide()
            else
                local progress = elapsed / particle.life
                texture:ClearAllPoints()
                texture:SetPoint("CENTER", anchor, "CENTER", x + particle.vx * elapsed,
                    y + particle.vy * elapsed - gravity * elapsed * elapsed / 2)
                local particleSize = particle.size * (progress < 0.15 and progress / 0.15 or 1 - 0.5 * progress)
                texture:SetSize(math.max(1, particleSize), math.max(1, particleSize))
                pcall(texture.SetRotation, texture, particle.spin * elapsed)
                texture:SetAlpha(1 - progress * progress)
                texture:Show()
            end
        end
    end, function() for _, particle in ipairs(particles) do particle.texture:Hide() end end)
end

-- An expanding, fading ring (shockwave) centred on `anchor`.
---@param key string
---@param layer table
---@param anchor table
---@param fromSize number
---@param toSize number
---@param color? number[]
---@param duration? number default 0.55
function Animate.Ring(key, layer, anchor, fromSize, toSize, color, duration)
    color, duration = color or { 1, 0.85, 0.3 }, duration or 0.55
    local ring = pool(layer, "ring:" .. key, 1, RING_TEXTURE)[1]
    texturedOrColor(ring, RING_TEXTURE, color[1], color[2], color[3])
    ring:ClearAllPoints(); ring:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    Animate.Tween("ring:" .. key, duration, function(elapsed)
        local progress = elapsed / duration
        local eased = 1 - (1 - progress) ^ 3
        local ringSize = fromSize + (toSize - fromSize) * eased
        ring:SetSize(ringSize, ringSize)
        ring:SetAlpha(0.9 * (1 - progress))
        ring:Show()
    end, function() ring:Hide() end)
end

-- `fontString` shows `text`, pops, rises `rise` pixels above (x, y) of `anchor` and fades out.
---@param key string
---@param fontString table
---@param anchor table
---@param x number
---@param y number
---@param text string
---@param color? number[]
---@param rise? number default 46
---@param duration? number default 1.6
function Animate.FloatText(key, fontString, anchor, x, y, text, color, rise, duration)
    rise, duration, color = rise or 46, duration or 1.6, color or { 1, 0.85, 0.3 }
    fontString:SetText(text)
    fontString:SetTextColor(color[1], color[2], color[3])
    Animate.Tween("float:" .. key, duration, function(elapsed)
        local progress = elapsed / duration
        local eased = 1 - (1 - progress) ^ 2
        fontString:ClearAllPoints()
        fontString:SetPoint("CENTER", anchor, "CENTER", x, y + rise * eased)
        local pop = progress < 0.12 and (0.6 + 0.4 * progress / 0.12 * 1.3) or (1 + 0.3 * math.max(0, 1 - (progress - 0.12) / 0.15))
        pcall(fontString.SetScale, fontString, math.max(0.1, pop))
        fontString:SetAlpha(progress < 0.6 and 1 or 1 - (progress - 0.6) / 0.4)
        fontString:Show()
    end, function() fontString:Hide(); pcall(fontString.SetScale, fontString, 1) end)
end

-- A texture flashes to `peakAlpha` and fades out (a screen-edge or stage flash).
---@param key string
---@param texture table
---@param peakAlpha? number default 0.5
---@param duration? number default 0.5
function Animate.Flash(key, texture, peakAlpha, duration)
    peakAlpha, duration = peakAlpha or 0.5, duration or 0.5
    Animate.Tween("flash:" .. key, duration, function(elapsed)
        local progress = elapsed / duration
        texture:SetAlpha(peakAlpha * (progress < 0.2 and progress / 0.2 or 1 - (progress - 0.2) / 0.8))
        texture:Show()
    end, function() texture:SetAlpha(0); texture:Hide() end)
end

---@class OrbitOptions
---@field radius? number pixels from the anchor's centre, default 50
---@field count? integer sparkles on the circle, default 8 (at most 24)
---@field color? number[] default gold
---@field period? number seconds per turn, default 3
---@field size? number sparkle size, default 14
---@field motes? integer light motes rising through the circle, default 6 (at most 12)
---@field ring? { path: string, size: number, color?: number[] } one whole texture (never a sprite sheet) breathing behind the sparkles
---@field duration? number seconds before it stops by itself, default 600

-- A holy aura around `anchor` until StopOrbit(key): sparkles circle it (twinkling), light motes rise through it and an
-- optional ring texture breathes (size and glow) behind them. The ring is never rotated: a turned square texture shows
-- its corners. Fixed pools per key: a new orbit with the same key replaces the old one and
-- never adds textures.
---@param key string
---@param layer table frame the aura is drawn on
---@param anchor table region the aura circles
---@param options? OrbitOptions
function Animate.Orbit(key, layer, anchor, options)
    options = options or {}
    local radius, period, size = options.radius or 50, math.max(0.2, options.period or 3), options.size or 14
    local count = math.max(1, math.min(24, math.floor(options.count or 8)))
    local moteCount = math.max(0, math.min(12, math.floor(options.motes or 6)))
    local color = options.color or { 1, 0.85, 0.3 }
    local sparkles = pool(layer, "orbit:" .. key, count, SPARKLE_TEXTURE)
    local motes = pool(layer, "orbitMote:" .. key, math.max(1, moteCount), SPARKLE_TEXTURE)
    for _, texture in ipairs(sparkles) do texturedOrColor(texture, SPARKLE_TEXTURE, color[1], color[2], color[3]); texture:Hide() end
    for _, texture in ipairs(motes) do texturedOrColor(texture, SPARKLE_TEXTURE, 1, 1, 0.85); texture:Hide() end
    local ring = options.ring and pool(layer, "orbitRing:" .. key, 1, options.ring.path)[1]
    if ring then
        local ringColor = options.ring.color or color
        texturedOrColor(ring, options.ring.path, ringColor[1], ringColor[2], ringColor[3])
        ring:ClearAllPoints(); ring:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    end
    local function hideAll()
        for index = 1, count do sparkles[index]:Hide() end
        for index = 1, moteCount do motes[index]:Hide() end
        if ring then ring:Hide() end
    end
    Animate.Tween("orbit:" .. key, options.duration or 600, function(elapsed)
        local fadeIn = math.min(1, elapsed / 0.4)
        local turn = 2 * math.pi * elapsed / period
        for index = 1, count do
            local texture = sparkles[index]
            local angle = turn + 2 * math.pi * (index - 1) / count
            local wobble = radius + 3 * math.sin(elapsed * 4 + index)
            texture:ClearAllPoints()
            texture:SetPoint("CENTER", anchor, "CENTER", math.cos(angle) * wobble, math.sin(angle) * wobble)
            local twinkle = 0.65 + 0.35 * math.sin(elapsed * 6 + index * 1.7)
            local sparkleSize = size * (0.8 + 0.3 * twinkle)
            texture:SetSize(sparkleSize, sparkleSize)
            pcall(texture.SetRotation, texture, -turn * 2)
            texture:SetAlpha(fadeIn * twinkle)
            texture:Show()
        end
        for index = 1, moteCount do
            local texture = motes[index]
            local phase = (elapsed / 1.8 + (index - 1) / moteCount) % 1
            local x = math.sin(index * 2.3) * radius * 0.7
            texture:ClearAllPoints()
            texture:SetPoint("CENTER", anchor, "CENTER", x + math.sin(elapsed * 2 + index) * 4, -radius * 0.8 + phase * radius * 1.8)
            local moteSize = size * 0.55 * (1 - phase * 0.5)
            texture:SetSize(moteSize, moteSize)
            texture:SetAlpha(fadeIn * math.sin(phase * math.pi) * 0.9)
            texture:Show()
        end
        if ring then
            local breath = math.sin(elapsed * 2.5)
            local ringSize = options.ring.size * (0.96 + 0.04 * breath)
            ring:SetSize(ringSize, ringSize)
            ring:SetAlpha(fadeIn * (0.55 + 0.25 * breath))
            ring:Show()
        end
    end, hideAll)
end

-- Ends the aura of `key` (its textures hide). Nothing when it is not running.
---@param key string
function Animate.StopOrbit(key) Animate.FinishTween("orbit:" .. key) end

-- Whether the aura of `key` runs.
---@param key string
---@return boolean
function Animate.Orbiting(key) return Animate.IsTweening("orbit:" .. key) end

local SWORD_TEXTURE = "Interface\\Icons\\INV_Sword_04"
local CLASH_SECONDS, CLASH_HIT = 0.8, 0.3

-- Two swords fly in from the sides of `anchor`, cross in the middle (a flash, sparks and a ring), the anchor shakes, and
-- the swords fade out; onDone() runs once at the end (or at once when the client can't play it).
---@param key string
---@param anchor table the frame the clash plays over
---@param onDone? function
function Animate.Clash(key, anchor, onDone)
    local done = false
    local function finish()
        if done then return end
        done = true
        if onDone then onDone() end
    end
    local ok = pcall(function()
        local swords = pool(anchor, "clash:" .. key, 2, SWORD_TEXTURE)
        local flash = pool(anchor, "clashFlash:" .. key, 1, SPARKLE_TEXTURE)[1]
        texturedOrColor(flash, SPARKLE_TEXTURE, 1, 0.9, 0.5)
        local hit = false
        Animate.Tween("clash:" .. key, CLASH_SECONDS, function(elapsed)
            for index, sword in ipairs(swords) do
                local side = index == 1 and -1 or 1
                local progress = math.min(1, elapsed / CLASH_HIT)
                local eased = progress * progress
                sword:SetTexture(SWORD_TEXTURE)
                pcall(sword.SetBlendMode, sword, "BLEND")
                sword:SetSize(40, 40)
                sword:ClearAllPoints()
                sword:SetPoint("CENTER", anchor, "CENTER", side * 120 * (1 - eased), 0)
                pcall(sword.SetRotation, sword, side * (math.pi / 4) * eased)
                sword:SetAlpha(elapsed < CLASH_HIT and 1 or math.max(0, 1 - (elapsed - CLASH_HIT) / (CLASH_SECONDS - CLASH_HIT)))
                sword:Show()
            end
            if not hit and elapsed >= CLASH_HIT then
                hit = true
                flash:ClearAllPoints(); flash:SetPoint("CENTER", anchor, "CENTER", 0, 0); flash:SetSize(90, 90)
                Animate.Flash("clash:" .. key, flash, 1, 0.35)
                Animate.Ring("clash:" .. key, anchor, anchor, 20, 140, { 1, 0.75, 0.3 }, 0.45)
                Animate.Burst("clash:" .. key, anchor, anchor, 0, 0, { count = 16, color = { 1, 0.8, 0.3 }, speed = 140, duration = 0.6 })
                Animate.Shake(anchor, 5, 6)
            end
        end, function()
            for _, sword in ipairs(swords) do sword:Hide() end
            finish()
        end)
    end)
    if not ok then finish() end
end
