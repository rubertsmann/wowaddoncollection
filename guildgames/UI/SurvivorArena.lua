local addonName, addon = ...

-- Survivor panel (third game). Rules and simulation: Core/Minigames/Survivor.lua. Everything here is presentation:
--   arena (a grass field seen from above, clipped at its edges): the tower in the middle with its health bar and a glow, monsters drawn from a pool,
--     projectiles (item icons or sparks with a short trail), the cleave as a sword sweeping round the tower plus a
--     shockwave, the nova as a frost ring, blast rings, lightning, death puffs, a red flash when the tower is hurt
--   HUD: timer with the live payout percent, a line towards the next minute, experience bar, level, the owned items
--   level-up: up to five item cards over the arena (the run is paused until one is picked); on prompt levels the element
--     menu: element cards, then a tile per free ability and a Back button
--   end: survived = burst, ring, glow and the payout floating up; fallen = shake, red text
-- The stake is booked as pending when the run starts (Survivor.Begin) and settled when it ends (Survivor.Settle).
-- While a run is open the game switch is locked (GamesTab.IsBusy). Closing the window pauses the run (no OnUpdate).
---@class SurvivorArenaModule
local SurvivorArena = {}
addon.SurvivorArena = SurvivorArena

local Text, Format = addon.Text, addon.Locale.Format

local ARENA_WIDTH, ARENA_HEIGHT = 290, 200
-- the stake row sits low enough that the start icon centred on it clears the arena; the result goes below the icon
local STAKE_TOP, RESULT_TOP = 218, 250
local TOWER_SIZE = 30
local DEFAULT_STAKE = 10000        -- copper (1g)
local PUFF_COUNT = 24
local BLAST_COUNT = 16
local ZAP_SEGMENTS = 32
local ZAP_SECONDS, BLAST_SECONDS = 0.22, 0.35
-- projectiles drawn as their (spinning or pointed) item icon; every other projectile is a glowing spark in its colour
local ICON_PROJECTILES = { arrows = "point", knives = "point", axe = "spin" }
-- the enemy texture pool: as many as can be alive, so every monster that can hurt the tower is drawn
local MAXIMUM_DRAWN_ENEMIES = addon.Survivor.MAXIMUM_ENEMIES
SurvivorArena.MAXIMUM_DRAWN_ENEMIES = MAXIMUM_DRAWN_ENEMIES
local SWORD_TEXTURE = "Interface\\Icons\\INV_Sword_04"
local CARD_WIDTH, CARD_HEIGHT, CARD_GAP, CARD_TITLE_HEIGHT = 54, 66, 3, 14
-- the element menu's second step: one tile per free ability (at most 5 attacks + 3 offensive passives), Back below
local TILE_SIZE, TILE_GAP, TILE_ROW, BACK_SIZE = 30, 8, 5, 18
-- tiles of the element menu (free abilities) and of the path menu (owned skills: attacks and passives)
local TILE_COUNT = math.max(addon.Survivor.MAXIMUM.active + #addon.Survivor.ELEMENT_PASSIVES,
    addon.Survivor.MAXIMUM.active + addon.Survivor.MAXIMUM.passive)
local PATH_COLOR = { 1, 0.82, 0.3 }   -- the path menu's rims and its cue; a skipped path menu shows a red X
-- the skipped path menu: "Choose a path", a red X over the tower and "No abilities with a path left"; the run holds for
-- SKIP_SECONDS, then goes on by itself
local SKIP_COLOR, SKIP_SECONDS, SKIP_TO = { 1, 0.35, 0.29 }, 1.8, 34
-- the path menu deals in: the ability tiles rise out of the tower one after another, then the path cards fly out of
-- the picked ability along golden fork lines
local DEAL_SECONDS, DEAL_STAGGER, FORK_SECONDS = 0.34, 0.08, 0.9
-- burning ground of the fireball paths: napalm patches and the flamesnake's trail
local NAPALM_COLOR, TRAIL_COLOR, SNAKE_TAIL = { 1, 0.42, 0.08 }, { 1, 0.62, 0.16 }, 6
-- the element menu's first step: round element orbs that spiral out of the tower into one row, swing and glow when they
-- land, lift on hover and only then show their name
local ORB_SIZE, ORB_GAP, ORB_TOP, ORB_LABEL_HEIGHT = 40, 26, 84, 12
local ORB_SPIN, ORB_STAGGER, ORB_TURNS, ORB_LOOP = 0.9, 0.12, 1.5, 34
-- the HUD's ability rows start this far down the arena (menus keep above them)
local HUD_ROWS_TOP = ARENA_HEIGHT - 42 - 15 - 2
local START_SIZE = 38
-- the companion in the tower's place: seen from above when the client lets the model camera be placed, else from the
-- front; it turns to the nearest monster and attacks whenever a weapon fires
local PET_MODEL_SIZE = 64
local PET_PAD = 2                    -- the model frame is this much larger (camera further out): a big creature is not cut off
local PET_FALLBACK_ICON = "Interface\\Icons\\Ability_Hunter_Pet_Wolf"   -- while the model is not drawn
local TOP_CAMERA_HEIGHT = 4          -- yards, while the fitted distance is not known
local TOP_CAMERA_FIT = 1.15          -- the camera above sits this much further out than the client's fitted side view
local TOP_CAMERA_MINIMUM, TOP_CAMERA_MAXIMUM = 1.5, 80
local TOP_CAMERA_BACK = 1.25         -- and a little further back still (the fitted view looked slightly too big in game)
local ATTACK_EVENTS = { shot = true, zap = true, cleave = true, nova = true, blast = true }
local ATTACK_SECONDS, ATTACK_GAP = 0.45, 0.3
local GRASS_DISC = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\Disc"
---@type { topView: boolean, attackReadyAt: number, cameraHeight: number|nil, fitted: boolean|nil, rawDistance: number|nil }
local petState = { topView = false, attackReadyAt = 0 }

---@class SurvivorArenaState
---@field run SurvivorRun|nil the open run
---@field lastRun SurvivorRun|nil
SurvivorArena.state = { run = nil, lastRun = nil }

---@type table widgets (nil fields until Build ran)
local widgets = {}
SurvivorArena.widgets = widgets

-- 75 -> "1:15"
---@param seconds number
---@return string
local function clock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end
SurvivorArena.Clock = clock

------------------------------------------------------------------ item names (localized here, rules in Core)

---@type table<string, { name: string, description: string }>
local ITEM_TEXT = {
    bolt = { name = Text["Fire bolt"], description = Text["Shoots the nearest monster. Levels add damage, speed and more bolts."] },
    cleave = { name = Text["Cleave"], description = Text["Hits every monster next to the tower and pushes it back."] },
    nova = { name = Text["Frost nova"], description = Text["Damages and slows every monster around the tower."] },
    might = { name = Text["Might"], description = Text["+20% damage for every weapon."] },
    haste = { name = Text["Haste"], description = Text["Weapons and the barrier recharge 12% faster; revenge needs 12% less damage."] },
    armor = { name = Text["Armor"], description = Text["The tower takes 15% less damage."] },
    vitality = { name = Text["Vitality"], description = Text["+25 maximum health, and 1 more for every tower level reached."] },
    regen = { name = Text["Regeneration"], description = Text["The tower heals 0.8 health per second."] },
    arcane = { name = Text["Arcane missiles"], description = Text["A fan of missiles that seek out monsters."] },
    shadow = { name = Text["Shadow bolt"], description = Text["A slow, heavy bolt that passes through several monsters."] },
    arrows = { name = Text["Multi-shot"], description = Text["A volley of arrows in a fan. Levels add arrows."] },
    lightning = { name = Text["Chain lightning"], description = Text["Strikes the nearest monster and jumps to the next ones."] },
    fireball = { name = Text["Fireball"], description = Text["Explodes on impact and burns everything nearby."] },
    icelance = { name = Text["Ice lance"], description = Text["A fast lance that pierces and slows."] },
    smite = { name = Text["Smite"], description = Text["Holy light strikes random monsters from above."] },
    knives = { name = Text["Throwing knives"], description = Text["Knives fly out in a turning spiral, very fast."] },
    axe = { name = Text["Throwing axe"], description = Text["Flies out, hits everything in its way and comes back."] },
    starfall = { name = Text["Starfall"], description = Text["Stars rain down on many monsters at once."] },
    volley = { name = Text["Volley"], description = Text["Every ranged attack hits once more: one more missile, chain jump or strike."] },
    pierce = { name = Text["Penetration"], description = Text["Projectiles pass through one more monster."] },
    reach = { name = Text["Reach"], description = Text["+15% area for cleave, nova, explosions, strikes and thorns."] },
    thorns = { name = Text["Thorns"], description = Text["Monsters touching the tower take 5 damage per second."] },
    deflect = { name = Text["Deflect"], description = Text["Turns 10% of the damage away and hits the attacker with 3x of it."] },
    barrier = { name = Text["Barrier"], description = Text["A shield of 15 that takes hits first and refills after 3 seconds."] },
    leech = { name = Text["Leech"], description = Text["Every kill heals the tower by 0.6."] },
    venom = { name = Text["Venom spikes"], description = Text["Thorns poison attackers: 4 damage per second for 3 s."] },
    bramble = { name = Text["Bramble ring"], description = Text["Thorns reach 10 px further out; a monster entering the ring is rooted for 0.3 s, once."] },
    siphon = { name = Text["Siphon"], description = Text["Heals 4% of the damage thorns, deflect and venom deal."] },
    bulwark = { name = Text["Bulwark"], description = Text["Barrier +5, refills sooner and faster."] },
    retribution = { name = Text["Retribution"], description = Text["A breaking barrier explodes for its strength."] },
    overgrowth = { name = Text["Overgrowth"], description = Text["Healing at full health becomes a shield of up to 10% of maximum health."] },
    revenge = { name = Text["Revenge"], description = Text["Every 30 damage taken strikes back around the tower."] },
    laststand = { name = Text["Last stand"], description = Text["Below 40% health: 10% less damage, heal 50% more."] },
    frostaura = { name = Text["Frost aura"], description = Text["Monsters near the tower move 8% slower."] },
    undying = { name = Text["Undying"], description = Text["Once per run the tower rises again with 20% health, 2 s without damage and a full overgrowth shield."] },
    heal = { name = Text["Heal"], description = Text["Heals the tower by 25."] },
}
-- the split paths: the path's own name (shown as "<ability> - <path>") and what the ability does once it took the path
---@type table<string, { name: string, description: string }>
local PATH_TEXT = {
    heartwood = { name = Text["Heartwood"], description = Text["Vitality gives no fixed health, but 1.5 for every tower level reached instead of 25 plus 1: it pays off in long runs."] },
    colossus = { name = Text["Colossus"], description = Text["Vitality gives half its health; +10% damage for every 100 maximum health."] },
    phoenix = { name = Text["Phoenix"], description = Text["Rising bursts for 40% of maximum health per level and pushes monsters back, but gives no seconds without damage."] },
    napalm = { name = Text["Napalm"], description = Text["The explosion is 40% smaller, but leaves burning ground as big for 3 s: 30% of the hit every 0.5 s to monsters inside, at most 3 patches."] },
    flamesnake = { name = Text["Flamesnake"], description = Text["No explosion: a wavy flame runs to the arena edge, hits every monster it touches once for 70% and leaves a trail that burns 1 s for 20% every 0.5 s; 20% slower."] },
    eternal = { name = Text["Eternal"], description = Text["Undying is ready again 180 s after rising, 30 s sooner per level, but rises with half the health."] },
}
SurvivorArena.PATH_TEXT = PATH_TEXT

-- The shown name of an ability: "<ability> - <path>" once it took a path, else its own name.
---@param run SurvivorRun|nil
---@param key string
---@return string
local function abilityName(run, key)
    local path = run and run.paths and run.paths[key]
    if path and PATH_TEXT[path] then return ITEM_TEXT[key].name .. " - " .. PATH_TEXT[path].name end
    return ITEM_TEXT[key].name
end
SurvivorArena.AbilityName = abilityName

-- What an ability does: the path's text once it took one, else its own.
---@param run SurvivorRun|nil
---@param key string
---@return string
local function abilityDescription(run, key)
    local path = run and run.paths and run.paths[key]
    return path and PATH_TEXT[path] and PATH_TEXT[path].description or ITEM_TEXT[key].description
end
-- the elements: name, what it does in general (the element card) and per target type (the ability tiles)
---@type table<string, { name: string, description: string, attack: string, thorns: string, deflect: string, revenge: string }>
local ELEMENT_TEXT = {
    fire = { name = Text["Fire"], description = Text["Burn: hits keep burning for a while."],
        attack = Text["Hits burn for 30% of the hit over 3 s."],
        thorns = Text["Monsters on the thorns burn for 2 s."],
        deflect = Text["The attacker burns for 50% of what is sent back over 3 s."],
        revenge = Text["Every monster in the shockwave burns for 30% of it over 3 s."] },
    frost = { name = Text["Frost"], description = Text["Chill: slows what it hits (never on top of the frost nova)."],
        attack = Text["Hits slow the monster for 1 s."],
        thorns = Text["Monsters in the thorns are slowed while inside."],
        deflect = Text["The attacker is slowed for 1 s."],
        revenge = Text["The shockwave slows every monster it hits for 1.5 s."] },
    storm = { name = Text["Storm"], description = Text["Arc: part of every hit jumps to another monster."],
        attack = Text["Each hit jumps to 1 monster within 50 px for 40%."],
        thorns = Text["Thorns damage jumps to 1 monster within 60 px for 40%."],
        deflect = Text["What is sent back jumps to 1 monster within 50 px for 40%."],
        revenge = Text["The shockwave chains to 2 monsters outside it for 40%."] },
    shadow = { name = Text["Shadow"], description = Text["Drain: the tower heals from the damage."],
        attack = Text["Kills heal the tower by 0.5% of its maximum health."],
        thorns = Text["The tower heals 3% of the thorns damage."],
        deflect = Text["The tower heals 5% of what is sent back."],
        revenge = Text["The tower heals 5% of the shockwave damage."] },
    earth = { name = Text["Earth"], description = Text["Quake: kills shake the ground around them."],
        attack = Text["Kills deal 25% of the hit around the corpse and push monsters back."],
        thorns = Text["Kills deal one second of thorns damage around the corpse."],
        deflect = Text["Kills deal 25% of the hit around the corpse."],
        revenge = Text["The shockwave reaches 25% further."] },
    arcane = { name = Text["Arcane"], description = Text["Focus: more reach and precision."],
        attack = Text["Projectiles home in; other attacks reach 10% further."],
        thorns = Text["Thorns reach 10 px further out."],
        deflect = Text["Sends back 3.5x instead of 3x."],
        revenge = Text["A shockwave every 24 damage taken instead of 30."] },
}
SurvivorArena.ELEMENT_TEXT = ELEMENT_TEXT
-- the three ability groups: name (the card corner's tooltip) and colour (card corner, HUD row edge)
local GROUP_STYLE = {
    active = { name = Text["Attack"], color = { 1, 0.45, 0.25 } },
    upgrade = { name = Text["Upgrade"], color = { 1, 0.82, 0.2 } },
    passive = { name = Text["Passive effect"], color = { 0.35, 0.9, 0.45 } },
}
SurvivorArena.GROUP_STYLE = GROUP_STYLE
SurvivorArena.ITEM_TEXT = ITEM_TEXT

------------------------------------------------------------------ pools

-- texture `index` of a pool on `layer`, created on first use (an icon masked to a circle when `round`)
---@param poolTable table[]
---@param layer table
---@param index integer
---@param round boolean
---@return table texture
local function pooled(poolTable, layer, index, round)
    local texture = poolTable[index]
    if not texture then
        texture = layer:CreateTexture(nil, "ARTWORK")
        if round then addon.GamesTab.MaskCircle(layer, texture) end
        poolTable[index] = texture
    end
    return texture
end

---@param poolTable table[]
---@param fromIndex integer
local function hideFrom(poolTable, fromIndex)
    for index = fromIndex, #poolTable do poolTable[index]:Hide() end
end

------------------------------------------------------------------ drawing a run

---@param texture table
---@param x number arena coordinates (tower at 0, 0; y up)
---@param y number
---@param size number
local function place(texture, x, y, size)
    texture:ClearAllPoints()
    texture:SetPoint("CENTER", widgets.arena, "CENTER", x, y)
    texture:SetSize(size, size)
end

---@param run SurvivorRun
local function drawEnemies(run)
    local drawn = 0
    for _, enemy in ipairs(run.enemies) do
        if drawn >= MAXIMUM_DRAWN_ENEMIES then break end
        drawn = drawn + 1
        local texture = pooled(widgets.enemyPool, widgets.actors, drawn, true)
        local kind = addon.Survivor.ENEMY_BY_KEY[enemy.kind]
        if texture.kindKey ~= enemy.kind then
            texture.kindKey = enemy.kind
            addon.UIHelpers.SetTextureOr(texture, kind.icon, kind.color)
            texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        place(texture, enemy.x, enemy.y, enemy.radius * 2 + 4)
        if enemy.flash > 0 then texture:SetVertexColor(1, 0.4, 0.4)
        elseif (enemy.root or 0) > 0 then texture:SetVertexColor(0.75, 0.6, 0.35)
        elseif (enemy.burn or 0) > 0 then texture:SetVertexColor(1, 0.6, 0.3)
        elseif (enemy.poison or 0) > 0 then texture:SetVertexColor(0.55, 1, 0.45)
        elseif enemy.slow > 0 or (enemy.chill or 0) > 0 then texture:SetVertexColor(0.55, 0.8, 1)
        else texture:SetVertexColor(1, 1, 1) end
        texture:SetAlpha(1)
        texture:Show()
    end
    hideFrom(widgets.enemyPool, drawn + 1)
end

-- sets a pooled projectile texture up for `weapon` (only when it changes)
---@param texture table
---@param weapon string
local function styleProjectile(texture, weapon)
    if texture.weapon == weapon then return end
    texture.weapon = weapon
    local item = addon.Survivor.ITEM_BY_KEY[weapon]
    if ICON_PROJECTILES[weapon] then
        addon.UIHelpers.SetTextureOr(texture, item.icon, item.color)
        texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pcall(texture.SetBlendMode, texture, "BLEND")
        texture:SetVertexColor(1, 1, 1)
    else
        texture:SetTexture(addon.Animate.SPARKLE_TEXTURE)
        texture:SetTexCoord(0, 1, 0, 1)
        pcall(texture.SetBlendMode, texture, "ADD")
        texture:SetVertexColor(item.color[1], item.color[2], item.color[3])
    end
end

-- the places a flamesnake's head went through (drawing only; the rules never read it)
local snakeTails = setmetatable({}, { __mode = "k" })
-- burning ground that has already thrown its sparks
local litZones = setmetatable({}, { __mode = "k" })

-- a flamesnake: a bright head and a glowing body through its last places, thinner towards the tail
---@param projectile table
---@param drawn integer textures of the bolt pool used so far
---@return integer drawn
local function drawSnake(projectile, drawn)
    local tail = snakeTails[projectile]
    if not tail then tail = {}; snakeTails[projectile] = tail end
    local last = tail[#tail]
    if not last or math.abs(last[1] - projectile.x) + math.abs(last[2] - projectile.y) > 2 then
        tail[#tail + 1] = { projectile.x, projectile.y }
        if #tail > SNAKE_TAIL then table.remove(tail, 1) end
    end
    local size = math.max(6, projectile.radius * 2.4)
    for index, point in ipairs(tail) do
        local share = index / #tail
        drawn = drawn + 1
        local texture = widgets.boltPool[drawn] or widgets.actors:CreateTexture(nil, "ARTWORK")
        widgets.boltPool[drawn] = texture
        if texture.weapon ~= "snake" then
            texture.weapon = "snake"
            texture:SetTexture(addon.Animate.SPARKLE_TEXTURE); texture:SetTexCoord(0, 1, 0, 1)
            pcall(texture.SetBlendMode, texture, "ADD"); pcall(texture.SetRotation, texture, 0)
        end
        local head = index == #tail
        texture:SetVertexColor(1, 0.35 + 0.55 * share * share, 0.1 + 0.5 * share * share * share)
        place(texture, point[1], point[2], head and size * 1.3 or size * (0.35 + 0.6 * share))
        texture:SetAlpha(head and 1 or 0.35 + 0.5 * share)
        texture:Show()
    end
    return drawn
end

---@param run SurvivorRun
local function drawProjectiles(run)
    local drawn = 0
    for _, projectile in ipairs(run.projectiles) do
        if projectile.snake then
            drawn = drawSnake(projectile, drawn)
        else
            local spec = addon.Survivor.RANGED[projectile.weapon] or {}
            local size, style = spec.size or 12, ICON_PROJECTILES[projectile.weapon]
            for ghost = 0, style and 0 or 1 do   -- sparks leave one fainter ghost behind
                drawn = drawn + 1
                local texture = pooled(widgets.boltPool, widgets.actors, drawn, false)
                styleProjectile(texture, projectile.weapon)
                local back = ghost * 0.035
                place(texture, projectile.x - projectile.vx * back, projectile.y - projectile.vy * back, ghost == 0 and size or size * 0.65)
                if style == "spin" then
                    pcall(texture.SetRotation, texture, (projectile.maxLife - projectile.life) * 14)
                elseif style == "point" then
                    pcall(texture.SetRotation, texture, math.atan2(projectile.vy, projectile.vx) - math.pi / 4)
                end
                texture:SetAlpha(ghost == 0 and 1 or 0.45)
                texture:Show()
            end
        end
    end
    hideFrom(widgets.boltPool, drawn + 1)
end

---@param run SurvivorRun
local function drawHud(run)
    local share = addon.Utility.Clamp(run.hp / run.maxHp, 0, 1)
    widgets.hpFill:SetWidth(math.max(1, 44 * share))
    widgets.hpFill:SetColorTexture(1 - share, 0.35 + 0.6 * share, 0.25, 1)
    -- the time (gold once 1:00 pays); the line fills towards the next minute until the cap
    local Survivor = addon.Survivor
    widgets.timerText:SetText(clock(run.time))
    if Survivor.PercentAt(run.time) > 0 then widgets.timerText:SetTextColor(1, 0.82, 0) else widgets.timerText:SetTextColor(1, 1, 1) end
    local minute = Survivor.MILESTONE_SECONDS
    local share = run.time >= Survivor.MAXIMUM_SECONDS and 1 or (run.time % minute) / minute
    widgets.progressFill:SetWidth(math.max(1, ARENA_WIDTH * share))
    widgets.xpFill:SetWidth(math.max(1, ARENA_WIDTH * math.min(1, run.xp / run.xpNext)))
    widgets.levelText:SetText(Format(Text["Lv {n}"], { n = run.level }))
    -- owned abilities, in item order: attacks in the bottom row, passive effects above, upgrades on top
    local shown = { active = 0, upgrade = 0, passive = 0 }
    for _, item in ipairs(addon.Survivor.ITEMS) do
        local level = run.items[item.key] or 0
        if level > 0 then
            shown[item.kind] = shown[item.kind] + 1
            local slot = widgets.itemSlots[item.kind][shown[item.kind]]   -- nil past the group's cap (only a dev run gets there)
            if slot then
                if slot.key ~= item.key then slot.key = item.key; addon.UIHelpers.SetTextureOr(slot.icon, item.icon, item.color) end
                slot.levelText:SetText(tostring(level))
                -- an element: a ring in its colour inside the slot (the icon shrinks by a pixel)
                local element = addon.Survivor.ELEMENT_BY_KEY[run.elements and run.elements[item.key] or ""]
                if slot.element ~= (element and element.key or false) then
                    slot.element = element and element.key or false
                    slot.ring:SetShown(element ~= nil)
                    if element then slot.ring:SetColorTexture(element.color[1], element.color[2], element.color[3], 1) end
                    local inset = element and 1.5 or 0
                    slot.icon:ClearAllPoints()
                    slot.icon:SetPoint("TOPLEFT", inset, -inset); slot.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
                end
                slot.level = level
                slot:Show()
            end
        end
    end
    for kind, slots in pairs(widgets.itemSlots) do
        for index = shown[kind] + 1, #slots do slots[index]:Hide() end
    end
    -- defenses: the barrier bubble shows how much shield is left (green while overgrowth holds), the thorns aura turns
    -- while owned and widens with bramble, the frost aura is a faint ring at its reach
    local defense = addon.Survivor.DefenseStats(run)
    widgets.barrier:SetAlpha(defense.shield > 0 and 0.75 * run.shield / defense.shield or 0)
    widgets.overgrowth:SetAlpha(defense.overgrowth > 0 and 0.7 * (run.overgrowth or 0) / defense.overgrowth or 0)
    widgets.thornsAura:SetShown((run.items.thorns or 0) > 0)
    local thornsSize = TOWER_SIZE * 1.9 + 2 * defense.bramble
    widgets.thornsAura:SetSize(thornsSize, thornsSize)
    pcall(widgets.thornsAura.SetRotation, widgets.thornsAura, run.time * 0.8)
    widgets.frostAura:SetShown(defense.frostRadius > 0)
    if defense.frostRadius > 0 then
        local frostSize = 2 * (addon.Survivor.TOWER_RADIUS + defense.frostRadius)
        widgets.frostAura:SetSize(frostSize, frostSize)
    end
end

------------------------------------------------------------------ effects

-- a puff of sparkles where a monster died (own pool: many deaths overlap, Animate.Burst would replace itself)
---@param x number
---@param y number
---@param color number[]
local function puff(x, y, color)
    widgets.puffIndex = widgets.puffIndex % PUFF_COUNT + 1
    local entry = widgets.puffs[widgets.puffIndex]
    entry.x, entry.y, entry.age, entry.spin = x, y, 0, (addon.Api.Random() - 0.5) * 10
    entry.texture:SetVertexColor(color[1], color[2], color[3])
    entry.texture:Show()
end

---@param elapsedSeconds number
local function updatePuffs(elapsedSeconds)
    for _, entry in ipairs(widgets.puffs) do
        if entry.age < 0.45 then
            entry.age = entry.age + elapsedSeconds
            local progress = math.min(1, entry.age / 0.45)
            place(entry.texture, entry.x, entry.y + 10 * progress, 10 + 26 * progress)
            entry.texture:SetAlpha(1 - progress)
            pcall(entry.texture.SetRotation, entry.texture, entry.spin * entry.age)
            if progress >= 1 then entry.texture:Hide() end
        end
    end
end

-- burning ground: a napalm patch is a wide flickering glow with flames turning inside, a flamesnake trail a row of small
-- flames that shrink as they burn out; both fade in their last moments
---@param run SurvivorRun
local function drawZones(run)
    local glows, flames = 0, 0
    local clock = run.time or 0
    for _, zone in ipairs(run.zones or {}) do
        local fade = math.min(1, zone.life / 0.4)
        local burn = zone.life / zone.maxLife
        local seed = zone.x * 0.7 + zone.y * 1.3
        local flicker = 0.75 + 0.25 * math.sin(clock * 22 + seed)
        if not litZones[zone] then
            litZones[zone] = true
            puff(zone.x, zone.y, zone.kind == "napalm" and NAPALM_COLOR or TRAIL_COLOR)
        end
        glows = glows + 1
        local glow = widgets.zonePool[glows]
        if not glow then
            glow = widgets.actors:CreateTexture(nil, "BORDER")
            glow:SetTexture(addon.GamesTab.GLOW_TEXTURE); pcall(glow.SetBlendMode, glow, "ADD")
            widgets.zonePool[glows] = glow
        end
        local napalm = zone.kind == "napalm"
        local color = napalm and NAPALM_COLOR or TRAIL_COLOR
        glow:SetVertexColor(color[1], color[2], color[3])
        place(glow, zone.x, zone.y, zone.radius * (napalm and 2.4 or 2 * (0.6 + 0.6 * burn)))
        glow:SetAlpha((napalm and 0.6 or 0.75) * fade * flicker)
        glow:Show()
        if napalm then   -- flames turning inside the patch
            flames = flames + 1
            local flame = widgets.flamePool[flames]
            if not flame then
                flame = widgets.actors:CreateTexture(nil, "BORDER", nil, 1)
                flame:SetTexture(addon.Animate.SPARKLE_TEXTURE); pcall(flame.SetBlendMode, flame, "ADD")
                widgets.flamePool[flames] = flame
            end
            flame:SetVertexColor(1, 0.7, 0.25)
            place(flame, zone.x, zone.y, zone.radius * (1.2 + 0.25 * math.sin(clock * 9 + seed)))
            pcall(flame.SetRotation, flame, clock * 1.6 + seed)
            flame:SetAlpha(0.7 * fade)
            flame:Show()
        end
    end
    hideFrom(widgets.zonePool, glows + 1)
    hideFrom(widgets.flamePool, flames + 1)
end

-- an expanding ring where a fireball exploded or a strike landed
---@param x number
---@param y number
---@param radius number
---@param color number[]
local function blastRing(x, y, radius, color)
    widgets.blastIndex = widgets.blastIndex % BLAST_COUNT + 1
    local entry = widgets.blasts[widgets.blastIndex]
    entry.x, entry.y, entry.radius, entry.age = x, y, radius, 0
    entry.texture:SetVertexColor(color[1], color[2], color[3])
    entry.texture:Show()
end

-- a jagged lightning line through `points` (each segment broken once at a random kink)
---@param points number[][]
---@param color number[]
local function zap(points, color)
    if not widgets.zapsSupported then
        for index = 2, #points do puff(points[index][1], points[index][2], color) end
        return
    end
    local random = addon.Api.Random
    for index = 2, #points do
        local fromX, fromY = points[index - 1][1], points[index - 1][2]
        local toX, toY = points[index][1], points[index][2]
        local kinkX = (fromX + toX) / 2 + (random() - 0.5) * 18
        local kinkY = (fromY + toY) / 2 + (random() - 0.5) * 18
        for _, segment in ipairs({ { fromX, fromY, kinkX, kinkY }, { kinkX, kinkY, toX, toY } }) do
            widgets.zapIndex = widgets.zapIndex % ZAP_SEGMENTS + 1
            local entry = widgets.zaps[widgets.zapIndex]
            entry.age = 0
            entry.line:SetStartPoint("CENTER", widgets.arena, segment[1], segment[2])
            entry.line:SetEndPoint("CENTER", widgets.arena, segment[3], segment[4])
            entry.line:SetColorTexture(color[1], color[2], color[3], 1)
            entry.line:Show()
        end
    end
end

-- The skipped path menu: "Choose a path" above the tower, a red X that draws itself over the tower and "No abilities
-- with a path left" under the title; the run holds (widgets.skipHold) until it fades out after SKIP_SECONDS. A client
-- without Line regions gets a red ring instead of the X.
local function skipNotice()
    local lines = widgets.skipLines
    local title, note = widgets.skipTitle, widgets.skipText
    widgets.skipHold = SKIP_SECONDS
    if not lines then
        addon.Animate.Ring("survivorPathSkip", widgets.effects, widgets.towerAnchor, 20, SKIP_TO * 4, SKIP_COLOR, SKIP_SECONDS)
    end
    local color = SKIP_COLOR
    local function step(elapsed)
        local progress = math.min(1, elapsed / SKIP_SECONDS)
        local alpha = progress < 0.75 and math.min(1, progress / 0.12) or 1 - (progress - 0.75) / 0.25
        title:SetAlpha(alpha); title:Show()
        note:SetAlpha(math.max(0, math.min(1, (progress - 0.2) / 0.12)) * alpha); note:Show()
        if not lines then return end
        -- each arm draws itself from its corner, the second after the first
        for index, line in ipairs(lines) do
            local drawn = math.max(0, math.min(1, (progress - 0.06 - (index - 1) * 0.08) / 0.12))
            local fromX, fromY = -SKIP_TO, index == 1 and SKIP_TO or -SKIP_TO
            local toX, toY = SKIP_TO, index == 1 and -SKIP_TO or SKIP_TO
            line:SetStartPoint("CENTER", widgets.towerAnchor, fromX, fromY)
            line:SetEndPoint("CENTER", widgets.towerAnchor, fromX + (toX - fromX) * math.max(0.02, drawn), fromY + (toY - fromY) * math.max(0.02, drawn))
            line:SetColorTexture(color[1], color[2], color[3], drawn > 0 and alpha or 0)
            line:Show()
        end
    end
    step(0)
    addon.Animate.Tween("survivorPathSkip", SKIP_SECONDS, step, function()
        title:Hide(); note:Hide()
        if lines then for _, line in ipairs(lines) do line:Hide() end end
    end)
    addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
end

---@param elapsedSeconds number
local function updateWeaponEffects(elapsedSeconds)
    for _, entry in ipairs(widgets.blasts) do
        if entry.age < BLAST_SECONDS then
            entry.age = entry.age + elapsedSeconds
            local progress = math.min(1, entry.age / BLAST_SECONDS)
            place(entry.texture, entry.x, entry.y, entry.radius * 2 * (0.4 + 0.9 * (1 - (1 - progress) ^ 2)))
            entry.texture:SetAlpha(0.9 * (1 - progress))
            if progress >= 1 then entry.texture:Hide() end
        end
    end
    for _, entry in ipairs(widgets.zaps) do
        if entry.age < ZAP_SECONDS then
            entry.age = entry.age + elapsedSeconds
            local progress = math.min(1, entry.age / ZAP_SECONDS)
            entry.line:SetAlpha(1 - progress)
            if progress >= 1 then entry.line:Hide() end
        end
    end
end

-- the sword sweeps once round the tower at the cleave's reach
---@param radius number
local function cleaveSwing(radius)
    local sword = widgets.sword
    addon.Animate.Tween("survivorCleave", 0.22, function(elapsed)
        local progress = elapsed / 0.22
        local angle = math.pi / 2 - 2 * math.pi * progress
        place(sword, math.cos(angle) * radius * 0.8, math.sin(angle) * radius * 0.8, 20)
        pcall(sword.SetRotation, sword, angle - math.pi / 4)
        sword:SetAlpha(1 - progress * 0.6)
        sword:Show()
    end, function() sword:Hide() end)
    addon.Animate.Ring("survivorCleave", widgets.effects, widgets.towerAnchor, 20, radius * 2.4, { 0.9, 0.9, 1 }, 0.3)
end

------------------------------------------------------------------ the companion in the tower's place

-- The camera height above the companion: the distance the client chose to fit it from the side (it grows with the
-- creature), so a big creature fits the tower spot like a small one. The fixed height while that is unknown. Both are
-- scaled by the frame's padding, so the drawn size stays and a big creature has room instead of being cut off.
---@param view ModelViewObject
---@return number height
---@return number tx, number ty, number tz
---@return boolean fitted
function SurvivorArena.TopCamera(view)
    local distance, tx, ty, tz = view.FitDistance()
    petState.rawDistance = distance
    if not distance then return TOP_CAMERA_HEIGHT * PET_PAD, 0, 0, 0, false end
    local height = math.max(TOP_CAMERA_MINIMUM, math.min(TOP_CAMERA_MAXIMUM, distance * TOP_CAMERA_FIT))
    return height * TOP_CAMERA_BACK * PET_PAD, tx, ty, tz, true
end

-- Tries to look at the model from straight above (a custom camera). Returns true when the client allowed it.
---@param view ModelViewObject
---@return boolean
local function lookFromAbove(view)
    local height, tx, ty, tz, fitted = SurvivorArena.TopCamera(view)
    petState.cameraHeight, petState.fitted = height, fitted
    return view.LookFrom({ tx + 0.01, ty, tz + height }, { tx, ty, tz })
end

-- Shows my companion instead of the tower icon (the icon stays without a companion or when no model loads).
function SurvivorArena.RefreshPet()
    local view = widgets.petView
    if not view then return end
    local loaded = view.Show(addon.AzeCaught.Active())
    view.frame:SetShown(loaded)
    widgets.tower:SetShown(not loaded)
    if loaded then view.Play("ready") end
end

-- Turns the companion to the nearest alive monster and plays an attack (at most one every ATTACK_GAP seconds).
---@param run SurvivorRun
local function petAttack(run)
    local view = widgets.petView
    if not view or not view.frame:IsShown() then return end
    local clock = addon.Api.Clock()
    if clock < petState.attackReadyAt then return end
    petState.attackReadyAt = clock + ATTACK_GAP
    local nearest, nearestDistance = nil, math.huge
    for _, enemy in ipairs(run.enemies) do
        local distance = enemy.x * enemy.x + enemy.y * enemy.y
        if enemy.hp > 0 and distance < nearestDistance then nearest, nearestDistance = enemy, distance end
    end
    if nearest then
        local angle = math.atan2(nearest.y, nearest.x)
        view.Face(petState.topView and (angle + addon.ModelView.FACING.left) or (addon.ModelView.FACING.right - angle))
    end
    view.Play("attack", { restart = true, back = ATTACK_SECONDS })   -- then the ready stance (the view's idle pose)
end

-- The start button's look: start, give up (a run is open) or cash out (an endless run reached a minute).
---@param mode "start"|"giveup"|"cashout"
local function paintStart(mode)
    local button = widgets.startButton
    local labels = { start = Text["Start"], giveup = Text["Give up"], cashout = Text["Cash out"] }
    if button.SetKind then button:SetKind(mode) end
    if button.SetLabel then button:SetLabel(labels[mode]) else button:SetText(labels[mode]) end
    button.mode = mode
end

---@param event SurvivorEvent
local function handleEvent(event)
    local Animate = addon.Animate
    local run = SurvivorArena.state.run
    if run and ATTACK_EVENTS[event.kind] then petAttack(run) end
    local Survivor = addon.Survivor
    if event.kind == "blast" then
        local source = Survivor.ITEM_BY_KEY[event.weapon or ""] or Survivor.ELEMENT_BY_KEY[event.element or ""]
        local color = source and source.color or { 1, 0.8, 0.3 }
        blastRing(event.x, event.y, event.radius, color)
        if event.weapon ~= "fireball" then puff(event.x, event.y, color) end   -- strikes and quakes flash where they land
        if event.weapon == "phoenix" then
            Animate.Burst("survivorPhoenix", widgets.effects, widgets.towerAnchor, 0, 0, { count = 26, speed = 200, gravity = -60, size = 14,
                color = color })
        end
    elseif event.kind == "zap" then
        local source = Survivor.ITEM_BY_KEY[event.weapon or ""] or Survivor.ELEMENT_BY_KEY[event.element or ""]
        zap(event.points, source and source.color or { 0.6, 0.8, 1 })
    elseif event.kind == "element" then   -- an ability took an element: a ring and sparks in its colour
        local element = Survivor.ELEMENT_BY_KEY[event.element]
        Animate.Ring("survivorElement", widgets.effects, widgets.towerAnchor, 20, 200, element.color, 0.6)
        Animate.Burst("survivorElement", widgets.effects, widgets.towerAnchor, 0, 0, { count = 20, speed = 160, gravity = 120, size = 12,
            color = element.color })
        addon.Api.PlaySoundNamed({ "UI_EPICLOOT_TOAST", "LEVELUP" })
    elseif event.kind == "path" then   -- an ability took a path: a golden ring and sparks
        Animate.Ring("survivorPath", widgets.effects, widgets.towerAnchor, 20, 200, PATH_COLOR, 0.6)
        Animate.Burst("survivorPath", widgets.effects, widgets.towerAnchor, 0, 0, { count = 20, speed = 160, gravity = 120, size = 12,
            color = PATH_COLOR })
        addon.Api.PlaySoundNamed({ "UI_EPICLOOT_TOAST", "LEVELUP" })
    elseif event.kind == "pathSkip" then   -- a path menu with no ability left to take a path: the notice, then on
        skipNotice()
    elseif event.kind == "kill" then
        local kind = addon.Survivor.ENEMY_BY_KEY[event.enemy]
        puff(event.x, event.y, kind and kind.color or { 1, 0.8, 0.3 })
    elseif event.kind == "cleave" then
        cleaveSwing(event.radius)
        addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
    elseif event.kind == "nova" then
        Animate.Ring("survivorNova", widgets.effects, widgets.towerAnchor, 20, event.radius * 2.6, { 0.45, 0.75, 1 }, 0.5)
    elseif event.kind == "shieldbreak" then
        Animate.Ring("survivorShield", widgets.effects, widgets.towerAnchor, TOWER_SIZE * 2, TOWER_SIZE * 4, { 0.4, 0.7, 1 }, 0.35)
        addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
    elseif event.kind == "hurt" then
        Animate.Flash("survivorHurt", widgets.hurtFlash, 0.22, 0.3)
        Animate.Pulse(widgets.tower, 0.9, 0.15)
    elseif event.kind == "milestone" then
        Animate.Ring("survivorMilestone", widgets.effects, widgets.towerAnchor, 30, 300, { 1, 0.85, 0.3 }, 0.8)
        Animate.Burst("survivor", widgets.effects, widgets.towerAnchor, 0, 0, { count = 18, speed = 170, gravity = 200, size = 13 })
        paintStart("cashout")
        addon.Api.PlaySoundNamed({ "LOOT_WINDOW_COIN_SOUND", "UI_EPICLOOT_TOAST" })
    elseif event.kind == "capped" then   -- 10:00: the highest payout, a bigger celebration
        Animate.Ring("survivorMilestone", widgets.effects, widgets.towerAnchor, 30, 420, { 1, 0.85, 0.3 }, 1.1)
        Animate.Ring("survivorCapped", widgets.effects, widgets.towerAnchor, 10, 260, { 1, 1, 0.7 }, 0.8)
        Animate.Burst("survivor", widgets.effects, widgets.towerAnchor, 0, 0, { count = 40, speed = 230, gravity = 220, size = 16 })
        Animate.Pulse(widgets.timerText, 1.6, 0.6)
        paintStart("cashout")
        addon.Api.PlaySoundNamed({ "UI_EPICLOOT_TOAST", "LOOT_WINDOW_COIN_SOUND" })
    elseif event.kind == "revive" then   -- undying: a gold burst and the tower flashes
        Animate.Ring("survivorRevive", widgets.effects, widgets.towerAnchor, 20, 220, { 1, 0.85, 0.3 }, 0.7)
        Animate.Burst("survivor", widgets.effects, widgets.towerAnchor, 0, 0, { count = 30, speed = 190, gravity = 160, size = 15 })
        Animate.Flash("survivorRevive", widgets.reviveFlash, 0.8, 0.6)
        Animate.Pulse(widgets.tower, 1.5, 0.4)
        addon.Api.PlaySoundNamed({ "LEVELUP", "UI_EPICLOOT_TOAST" })
    elseif event.kind == "bomb" then
        Animate.Ring("survivorBomb", widgets.effects, widgets.towerAnchor, 20, 360, { 1, 0.55, 0.2 }, 0.6)
        Animate.Shake(widgets.arena, 3, 4)
        addon.Api.PlaySoundNamed({ "UI_EPICLOOT_TOAST", "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
    elseif event.kind == "levelup" then
        Animate.Ring("survivorLevel", widgets.effects, widgets.towerAnchor, 30, 160, { 1, 0.85, 0.3 }, 0.6)
        addon.Api.PlaySoundNamed({ "LEVELUP", "UI_EPICLOOT_TOAST" })
    end
end

------------------------------------------------------------------ item cards

local function hideOrbs()
    for _, orb in ipairs(widgets.orbs or {}) do orb:Hide() end
    if widgets.orbLayer then widgets.orbLayer:SetScript("OnUpdate", nil) end
end

local function hideCards()
    hideOrbs()
    for _, card in ipairs(widgets.cards) do card:Hide() end
    for _, tile in ipairs(widgets.tiles or {}) do tile:Hide() end
    if widgets.backButton then widgets.backButton:Hide() end
    widgets.cardTitle:Hide()
end

-- The level-up picker in arena rectangles ({ name, left, right, top, bottom }; top counts down from the arena's top):
-- the title, one card per choice centred in a row, and the card face (icon, one name line, group icon) in card
-- coordinates.
---@param count integer cards shown, 1..Survivor.OFFER_SIZE
---@return { title: table, cards: table[], face: { icon: table, name: table, group: table } }
function SurvivorArena.CardLayout(count)
    local total = count * CARD_WIDTH + math.max(0, count - 1) * CARD_GAP
    local left = math.floor((ARENA_WIDTH - total) / 2)
    local top = math.floor((ARENA_HEIGHT - CARD_HEIGHT) / 2) + 8
    local layout = {
        title = { name = "title", left = 4, right = ARENA_WIDTH - 4, top = top - 4 - CARD_TITLE_HEIGHT, bottom = top - 4 },
        cards = {},
        face = {
            icon = { name = "icon", left = (CARD_WIDTH - 30) / 2, right = (CARD_WIDTH + 30) / 2, top = 5, bottom = 35 },
            name = { name = "name", left = 3, right = CARD_WIDTH - 3, top = 37, bottom = 48 },
            group = { name = "group", left = (CARD_WIDTH - 14) / 2, right = (CARD_WIDTH + 14) / 2, top = 50, bottom = 64 },
        },
    }
    for index = 1, count do
        local cardLeft = left + (index - 1) * (CARD_WIDTH + CARD_GAP)
        layout.cards[index] = { name = "card" .. index, left = cardLeft, right = cardLeft + CARD_WIDTH, top = top, bottom = top + CARD_HEIGHT }
    end
    return layout
end

-- The element menu's second step in arena rectangles (as CardLayout): the title, one tile per free ability (one row of
-- up to TILE_ROW, else two rows, the first one longer), centred, and the Back button under them; the block keeps above
-- the HUD's ability rows.
---@param count integer tiles shown, 1..TILE_COUNT
---@return { title: table, tiles: table[], back: table }
function SurvivorArena.ElementLayout(count)
    local rows = count <= TILE_ROW and 1 or 2
    local perRow = rows == 1 and count or math.ceil(count / 2)
    local height = rows * TILE_SIZE + (rows - 1) * TILE_GAP + TILE_GAP + BACK_SIZE
    local top = math.min(math.floor((ARENA_HEIGHT - height) / 2) + 8, HUD_ROWS_TOP - height)
    local layout = {
        title = { name = "title", left = 4, right = ARENA_WIDTH - 4, top = top - 4 - CARD_TITLE_HEIGHT, bottom = top - 4 },
        tiles = {},
    }
    for index = 1, count do
        local row = index <= perRow and 1 or 2
        local inRow = row == 1 and math.min(count, perRow) or count - perRow
        local column = row == 1 and index or index - perRow
        local width = inRow * TILE_SIZE + (inRow - 1) * TILE_GAP
        local left = math.floor((ARENA_WIDTH - width) / 2) + (column - 1) * (TILE_SIZE + TILE_GAP)
        local tileTop = top + (row - 1) * (TILE_SIZE + TILE_GAP)
        layout.tiles[index] = { name = "tile" .. index, left = left, right = left + TILE_SIZE, top = tileTop, bottom = tileTop + TILE_SIZE }
    end
    local backTop = top + rows * TILE_SIZE + (rows - 1) * TILE_GAP + TILE_GAP
    local backLeft = math.floor((ARENA_WIDTH - BACK_SIZE) / 2)
    layout.back = { name = "back", left = backLeft, right = backLeft + BACK_SIZE, top = backTop, bottom = backTop + BACK_SIZE }
    return layout
end

-- The path menu's second step in arena rectangles (as CardLayout): the title, one card per path centred in a row and the
-- Back button under them; the block keeps above the HUD's ability rows.
---@param count integer path cards shown, 1..Survivor.OFFER_SIZE
---@return { title: table, cards: table[], face: table, back: table }
function SurvivorArena.PathLayout(count)
    local layout = SurvivorArena.CardLayout(count)
    local height = CARD_HEIGHT + TILE_GAP + BACK_SIZE
    local shift = math.min(0, HUD_ROWS_TOP - height - layout.cards[1].top)
    layout.title.top, layout.title.bottom = layout.title.top + shift, layout.title.bottom + shift
    for _, card in ipairs(layout.cards) do card.top, card.bottom = card.top + shift, card.bottom + shift end
    local backTop = layout.cards[1].bottom + TILE_GAP
    local backLeft = math.floor((ARENA_WIDTH - BACK_SIZE) / 2)
    layout.back = { name = "back", left = backLeft, right = backLeft + BACK_SIZE, top = backTop, bottom = backTop + BACK_SIZE }
    return layout
end

-- The element menu's first step in arena rectangles (as CardLayout): one round orb per element centred in a row and
-- the name line under each (shown on hover). The title is CardLayout's.
---@param count integer orbs shown, 1..ELEMENT_OFFER
---@return { title: table, orbs: table[], labels: table[] }
function SurvivorArena.OrbLayout(count)
    local total = count * ORB_SIZE + math.max(0, count - 1) * ORB_GAP
    local left = math.floor((ARENA_WIDTH - total) / 2)
    local layout = { title = SurvivorArena.CardLayout(1).title, orbs = {}, labels = {} }
    for index = 1, count do
        local orbLeft = left + (index - 1) * (ORB_SIZE + ORB_GAP)
        layout.orbs[index] = { name = "orb" .. index, left = orbLeft, right = orbLeft + ORB_SIZE, top = ORB_TOP, bottom = ORB_TOP + ORB_SIZE }
        local half = (ORB_SIZE + ORB_GAP) / 2 - 2
        local middle = orbLeft + ORB_SIZE / 2
        layout.labels[index] = { name = "label" .. index, left = middle - half, right = middle + half,
            top = ORB_TOP + ORB_SIZE + 4, bottom = ORB_TOP + ORB_SIZE + 4 + ORB_LABEL_HEIGHT }
    end
    return layout
end

-- Where orb `index` of `count` is drawn `age` seconds after the menu opened, `hover` (0..1) lifted. It spirals out of
-- the arena centre (the tower) with ORB_TURNS turns, spinning and growing, staggered per orb; once landed it swings like
-- a pendulum hanging above it (damped, then a slight sway) and glows once in its colour. Pure: no widgets.
---@param index integer
---@param count integer
---@param age number seconds
---@param hover number 0 (rest) .. 1 (lifted)
---@return { x: number, y: number, size: number, rotation: number, alpha: number, glow: number, label: number, landed: boolean }
function SurvivorArena.OrbPose(index, count, age, hover)
    local rect = SurvivorArena.OrbLayout(count).orbs[index]
    local restX, restY = (rect.left + rect.right) / 2, (rect.top + rect.bottom) / 2
    local centreX, centreY = ARENA_WIDTH / 2, ARENA_HEIGHT / 2
    local since = age - (index - 1) * ORB_STAGGER
    if since <= 0 then
        return { x = centreX, y = centreY, size = 0, rotation = 0, alpha = 0, glow = 0, label = 0, landed = false }
    end
    local progress = math.min(1, since / ORB_SPIN)
    local eased = 1 - (1 - progress) ^ 3
    local offsetX, offsetY = restX - centreX, restY - centreY
    local radius = math.sqrt(offsetX * offsetX + offsetY * offsetY)
    local angle = math.atan2(offsetY, offsetX) - (1 - eased) * ORB_TURNS * 2 * math.pi
    local reach = radius * eased + ORB_LOOP * math.sin(math.pi * eased)
    local x, y = centreX + reach * math.cos(angle), centreY + reach * math.sin(angle)
    local rotation = -(1 - eased) * ORB_TURNS * 2 * math.pi
    local glow = 0.25 * eased
    local landed = since >= ORB_SPIN
    if landed then
        local swing = since - ORB_SPIN
        local tilt = 0.35 * math.exp(-2.6 * swing) * math.sin(9 * swing) + 0.05 * math.sin(1.7 * swing) * math.min(1, swing)
        local arm = ORB_SIZE * 0.6   -- the pivot hangs this far above the orb's centre
        x, y = restX + arm * math.sin(tilt), restY - arm * (1 - math.cos(tilt))
        rotation = tilt
        glow = 0.9 * math.exp(-2.2 * swing) + 0.25 + 0.1 * math.sin(2.2 * swing + index)
    end
    return { x = x, y = y - 6 * hover, size = ORB_SIZE * (0.15 + 0.85 * eased) * (1 + 0.12 * hover), rotation = rotation,
        alpha = math.min(1, progress * 3), glow = math.min(1, glow + 0.3 * hover), label = hover, landed = landed }
end

-- The hover text of an ability tile of the element menu: the ability, then the element in its colour with what it does
-- to this ability (the line of its target type).
---@param key string the ability
---@param elementKey string
---@return { text: string, color: number[], wrap?: boolean }[] lines, the first is the title
function SurvivorArena.ElementTileTooltip(key, elementKey)
    local element = addon.Survivor.ELEMENT_BY_KEY[elementKey]
    local texts = ELEMENT_TEXT[elementKey]
    return { { text = ITEM_TEXT[key].name, color = { 1, 1, 1 } },
        { text = texts.name, color = element.color },
        { text = texts[addon.Survivor.ElementTargetType(key)], color = { 0.85, 0.85, 0.85 }, wrap = true } }
end

-- The hover text of a level-up card: the name, then the group in its colour with "New! 3/5" (the group slot it fills)
-- or "Lv n", then the description. The heal card has no group line. An element card: its name, "Element" in its colour,
-- what it does.
---@param run SurvivorRun
---@param choice SurvivorChoice
---@return { text: string, color: number[], wrap?: boolean }[] lines, the first is the title
function SurvivorArena.CardTooltip(run, choice)
    local Survivor = addon.Survivor
    if choice.pick == "element" then
        local element, texts = Survivor.ELEMENT_BY_KEY[choice.key], ELEMENT_TEXT[choice.key]
        return { { text = texts.name, color = { 1, 1, 1 } }, { text = Text["Element"], color = element.color },
            { text = texts.description, color = { 0.85, 0.85, 0.85 }, wrap = true } }
    end
    if choice.pick == "pathAbility" or choice.pick == "path" then
        local path = choice.pick == "path" and Survivor.PATH_BY_KEY[choice.key] or nil
        local key = path and path.of or choice.key
        local item = Survivor.ITEM_BY_KEY[key]
        local style = GROUP_STYLE[item.kind]
        local lines = { { text = path and (ITEM_TEXT[key].name .. " - " .. PATH_TEXT[choice.key].name) or ITEM_TEXT[key].name,
            color = { 1, 1, 1 } },
            { text = style.name .. "  " .. Format(Text["Lv {n}"], { n = choice.level }), color = style.color } }
        if path then
            lines[3] = { text = PATH_TEXT[choice.key].description, color = { 0.85, 0.85, 0.85 }, wrap = true }
        else   -- an ability of the path menu: the paths it may take
            for _, pathKey in ipairs(item.paths or {}) do
                lines[#lines + 1] = { text = PATH_TEXT[pathKey].name, color = PATH_COLOR }
            end
        end
        return lines
    end
    local item = Survivor.ITEM_BY_KEY[choice.key] or Survivor.HEAL
    local lines = { { text = choice.key == Survivor.HEAL.key and ITEM_TEXT.heal.name or abilityName(run, choice.key), color = { 1, 1, 1 } } }
    local style = GROUP_STYLE[item.kind]
    if style then
        local isNew = (run.items[choice.key] or 0) == 0
        local status = isNew and (Text["New!"] .. " " .. ("%d/%d"):format(Survivor.GroupCounts(run)[item.kind] + 1, Survivor.MAXIMUM[item.kind]))
            or Format(Text["Lv {n}"], { n = choice.level })
        lines[#lines + 1] = { text = style.name .. "  " .. status, color = style.color }
    end
    lines[#lines + 1] = { text = choice.key == Survivor.HEAL.key and ITEM_TEXT.heal.description or abilityDescription(run, choice.key),
        color = { 0.85, 0.85, 0.85 }, wrap = true }
    return lines
end

-- The element menu's second step: a tile per free ability (its icon framed in the element colour) and Back. The path
-- menu's first step uses the same tiles, framed in gold, without Back.
-- Flies `region` (placed by its TOPLEFT in arena offsets, top counting down) from (fromLeft, fromTop) to (left, top),
-- fading in, after `delay` seconds; the path menu deals its tiles and cards with it.
---@param key string
---@param region table
---@param fromLeft number
---@param fromTop number
---@param left number
---@param top number
---@param delay number
local function dealIn(key, region, fromLeft, fromTop, left, top, delay)
    local function at(x, y)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", x, -y)
    end
    local function step(elapsed)
        local progress = math.max(0, math.min(1, (elapsed - delay) / DEAL_SECONDS))
        local eased = 1 - (1 - progress) ^ 3
        at(fromLeft + (left - fromLeft) * eased, fromTop + (top - fromTop) * eased)
        region:SetAlpha(progress)
    end
    step(0)
    region:Show()
    addon.Animate.Tween("survivorDeal:" .. key, delay + DEAL_SECONDS, step, function() at(left, top); region:SetAlpha(1) end)
end

-- The golden fork of the path menu: a line from the picked ability (`from`, an arena rectangle) to the top of each path
-- card; the lines draw themselves while the cards fly, then fade.
---@param from table
---@param cards table[] arena rectangles of the path cards
local function drawFork(from, cards)
    local lines = widgets.forkLines
    if not lines then return end
    local fromX, fromY = (from.left + from.right) / 2, (from.top + from.bottom) / 2
    local function step(elapsed)
        local progress = math.min(1, elapsed / FORK_SECONDS)
        local alpha = progress < 0.6 and 0.9 or 0.9 * (1 - (progress - 0.6) / 0.4)
        for index, line in ipairs(lines) do
            local card = cards[index]
            if card then
                local drawn = math.max(0.02, math.min(1, (progress - (index - 1) * 0.08) / 0.35))
                local toX, toY = (card.left + card.right) / 2, card.top
                line:SetStartPoint("TOPLEFT", widgets.arena, fromX, -fromY)
                line:SetEndPoint("TOPLEFT", widgets.arena, fromX + (toX - fromX) * drawn, -(fromY + (toY - fromY) * drawn))
                line:SetColorTexture(PATH_COLOR[1], PATH_COLOR[2], PATH_COLOR[3], alpha)
                line:Show()
            else
                line:Hide()
            end
        end
    end
    step(0)
    addon.Animate.Tween("survivorFork", FORK_SECONDS, step, function() for _, line in ipairs(lines) do line:Hide() end end)
end

---@param run SurvivorRun
local function showTiles(run)
    local Survivor = addon.Survivor
    local elementKey = run.elementPrompt and run.elementPrompt.element
    local element = elementKey and Survivor.ELEMENT_BY_KEY[elementKey]
    local rim = element and element.color or PATH_COLOR
    for _, card in ipairs(widgets.cards) do card:Hide() end
    hideOrbs()
    local layout = SurvivorArena.ElementLayout(math.min(#run.choices, TILE_COUNT))
    for index, tile in ipairs(widgets.tiles) do
        local choice = run.choices[index]
        local rect = layout.tiles[index]
        if choice and rect then
            local item = Survivor.ITEM_BY_KEY[choice.key]
            addon.UIHelpers.SetTextureOr(tile.icon, item.icon, item.color)
            tile.edge:SetColorTexture(rim[1], rim[2], rim[3], 0.95)
            tile.key = choice.key
            tile.tooltipLines = element and SurvivorArena.ElementTileTooltip(choice.key, elementKey) or SurvivorArena.CardTooltip(run, choice)
            if element then
                addon.Animate.FinishTween("survivorDeal:tile" .. index)
                tile:ClearAllPoints()
                tile:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", rect.left, -rect.top)
                tile:Show()
                addon.Animate.FadeIn(tile, 0.12 + 0.03 * index)
            else   -- the path menu: the owned abilities rise out of the tower one after another
                dealIn("tile" .. index, tile, (ARENA_WIDTH - TILE_SIZE) / 2, (ARENA_HEIGHT - TILE_SIZE) / 2, rect.left, rect.top,
                    (index - 1) * DEAL_STAGGER)
            end
        else
            tile:Hide()
        end
    end
    local back = widgets.backButton
    back:ClearAllPoints()
    back:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", layout.back.left, -layout.back.top)
    back:SetShown(element ~= nil)
    widgets.cardTitle:SetText(element and Format(Text["Pick an ability for {element}"], { element = ELEMENT_TEXT[elementKey].name })
        or Text["Choose a path"])
    widgets.cardTitle:Show()
    addon.Animate.FadeIn(widgets.cardTitle, 0.2)
end

-- one frame of the orbs: ease the hover lift, then draw every shown orb at its pose
---@param elapsedSeconds number
local function updateOrbs(elapsedSeconds)
    local step = elapsedSeconds * addon.Animate.speed
    widgets.orbAge = widgets.orbAge + step
    for index, orb in ipairs(widgets.orbs) do
        if orb:IsShown() then
            local towards = orb.hoverTarget - orb.hover
            orb.hover = orb.hover + math.max(-step * 8, math.min(step * 8, towards))
            local pose = SurvivorArena.OrbPose(index, widgets.orbCount, widgets.orbAge, orb.hover)
            local body = orb.body
            body:ClearAllPoints()
            body:SetPoint("CENTER", widgets.arena, "TOPLEFT", pose.x, -pose.y)
            body:SetSize(math.max(1, pose.size), math.max(1, pose.size))
            body:SetAlpha(pose.alpha)
            orb.glow:SetSize(math.max(1, pose.size * 1.5), math.max(1, pose.size * 1.5))
            orb.glow:SetAlpha(pose.glow)
            if orb.icon.SetRotation then pcall(orb.icon.SetRotation, orb.icon, pose.rotation) end
            orb.label:SetAlpha(pose.label)
            orb.shadow:SetAlpha(0.45 * orb.hover)
        end
    end
end

-- The element menu's first step: an orb per element (its icon in a ring of its colour), spiralling into place.
---@param run SurvivorRun
local function showOrbs(run)
    local Survivor = addon.Survivor
    for _, card in ipairs(widgets.cards) do card:Hide() end
    for _, tile in ipairs(widgets.tiles) do tile:Hide() end
    widgets.backButton:Hide()
    local count = math.min(#run.choices, #widgets.orbs)
    local layout = SurvivorArena.OrbLayout(count)
    for index, orb in ipairs(widgets.orbs) do
        local choice = run.choices[index]
        if choice and index <= count then
            local element = Survivor.ELEMENT_BY_KEY[choice.key]
            local color = element.color
            addon.UIHelpers.SetTextureOr(orb.icon, element.icon, color)
            orb.rim:SetColorTexture(color[1], color[2], color[3], 1)
            orb.glow:SetVertexColor(color[1], color[2], color[3], 1)
            orb.label:SetText(ELEMENT_TEXT[choice.key].name)
            orb.label:SetTextColor(color[1], color[2], color[3])
            orb.tooltipLines = SurvivorArena.CardTooltip(run, choice)
            local rect, label = layout.orbs[index], layout.labels[index]
            orb:ClearAllPoints()
            orb:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", rect.left - 3, -(rect.top - 3))
            orb.label:ClearAllPoints()
            orb.label:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", label.left, -label.top)
            orb.label:SetSize(label.right - label.left, label.bottom - label.top)
            orb.shadow:ClearAllPoints()
            orb.shadow:SetPoint("CENTER", widgets.arena, "TOPLEFT", (rect.left + rect.right) / 2, -(rect.bottom + 2))
            orb.hover, orb.hoverTarget = 0, 0
            orb:Show()
            if orb:IsMouseOver() and orb:GetScript("OnEnter") then orb:GetScript("OnEnter")(orb) end
        else
            orb:Hide()
        end
    end
    widgets.orbCount, widgets.orbAge = count, 0
    updateOrbs(0)
    widgets.orbLayer:SetScript("OnUpdate", function(_, elapsedSeconds) updateOrbs(elapsedSeconds) end)
    widgets.cardTitle:SetText(Text["Pick an element"])
    widgets.cardTitle:Show()
    addon.Animate.FadeIn(widgets.cardTitle, 0.2)
end

---@param run SurvivorRun
local function showCards(run)
    local prompt = run.elementPrompt
    if prompt and prompt.element then showTiles(run) return end
    if prompt and run.choices[1] and run.choices[1].pick == "element" then showOrbs(run) return end
    local pathPrompt = run.pathPrompt
    if pathPrompt and not pathPrompt.ability then showTiles(run) return end
    hideOrbs()
    for _, tile in ipairs(widgets.tiles) do tile:Hide() end
    widgets.backButton:Hide()
    local choices = run.choices
    local layout = pathPrompt and SurvivorArena.PathLayout(#choices) or SurvivorArena.CardLayout(#choices)
    for index, card in ipairs(widgets.cards) do
        local choice = choices[index]
        if choice then
            local Survivor = addon.Survivor
            -- an element card: the element's icon and name, its colour on the rim and in the corner
            local element = choice.pick == "element" and Survivor.ELEMENT_BY_KEY[choice.key] or nil
            -- a path card shows its ability's icon; a card names the path (the card is too narrow for "<ability> - <path>",
            -- the hover text carries the whole name)
            local pathKey = choice.pick == "path" and choice.key or run.paths and run.paths[choice.key]
            local base = choice.pick == "path" and Survivor.PATH_BY_KEY[choice.key].of or choice.key
            local item = element or Survivor.ITEM_BY_KEY[base] or Survivor.HEAL
            local name = element and ELEMENT_TEXT[choice.key].name or pathKey and PATH_TEXT[pathKey].name or ITEM_TEXT[base].name
            addon.UIHelpers.SetTextureOr(card.icon, item.icon, item.color)
            -- a long name shrinks to fit the card before it is cut with "..."
            local fitText = addon.UI.Widgets.FitText
            if fitText then fitText(card.nameText, name, 0.7) else card.nameText:SetText(name) end
            -- the group: its icon in a frame of the group colour; the heal card has none
            local style = not element and GROUP_STYLE[item.kind] or nil
            card.groupName = style and style.name or false
            card.groupFrame:SetShown(style ~= nil or element ~= nil); card.groupIcon:SetShown(style ~= nil)
            local rim = element and element.color or choice.pick == "path" and PATH_COLOR or { 0.85, 0.66, 0.2 }
            card.edge:SetColorTexture(rim[1], rim[2], rim[3], 0.9)
            if element then card.groupFrame:SetColorTexture(rim[1], rim[2], rim[3], 0.95) end
            if style then
                card.groupFrame:SetColorTexture(style.color[1], style.color[2], style.color[3], 0.95)
                addon.UIHelpers.SetTextureOr(card.groupIcon, Survivor.GROUP_ICONS[item.kind], style.color)
            end
            card.tooltipLines = SurvivorArena.CardTooltip(run, choice)
            local rect = layout.cards[index]
            local from = pathPrompt and widgets.pathFrom
            if from then   -- a path card flies out of the picked ability
                dealIn("card" .. index, card, (from.left + from.right - CARD_WIDTH) / 2, (from.top + from.bottom - CARD_HEIGHT) / 2,
                    rect.left, rect.top, 0.1 + (index - 1) * DEAL_STAGGER)
            else
                addon.Animate.FinishTween("survivorDeal:card" .. index)
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", rect.left, -rect.top)
                card:Show()
                addon.Animate.FadeIn(card, 0.15 + 0.04 * index)
            end
            if card:IsMouseOver() and card:GetScript("OnEnter") then card:GetScript("OnEnter")(card) end
        else
            card:Hide()
        end
    end
    if pathPrompt and widgets.pathFrom then drawFork(widgets.pathFrom, layout.cards) end
    if pathPrompt then
        local back = widgets.backButton
        back:ClearAllPoints()
        back:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", layout.back.left, -layout.back.top)
        back:Show()
    end
    -- the first pick of a run (the tower owns nothing yet) has its own title, the element and path menus too
    widgets.cardTitle:SetText(pathPrompt and Format(Text["{ability}: choose its path"], { ability = ITEM_TEXT[pathPrompt.ability].name })
        or prompt and Text["Pick an element"]
        or next(run.items) == nil and Text["Pick your first item"] or Text["Level up! Pick an item"])
    widgets.cardTitle:Show()
    addon.Animate.FadeIn(widgets.cardTitle, 0.2)
end

------------------------------------------------------------------ controls

---@param running boolean
local function setControls(running)
    paintStart(running and "giveup" or "start")
    widgets.stake.SetEnabled(not running)
end

-- The rule in one line under the arena, and the timer at its start. The ability icons of the last run are hidden: the
-- line runs across their rows.
local function showHint()
    local Survivor = addon.Survivor
    for _, slots in pairs(widgets.itemSlots) do
        for _, slot in ipairs(slots) do slot:Hide() end
    end
    widgets.hintText:SetText(Format(Text["{first} at 1:00, +{step}% a minute up to {top} at 10:00. Cash out any time."],
        { first = addon.Model.PercentText(Survivor.PAYOUT_FIRST), step = Survivor.PAYOUT_STEP,
          top = addon.Model.PercentText(Survivor.MAXIMUM_PERCENT) }))
    widgets.timerText:SetText(clock(0)); widgets.timerText:SetTextColor(1, 1, 1)
end

-- The bomb button: shown during a run while I own a bomb; greyed out with the reason when it cannot be used.
local function paintBomb()
    local button = widgets.bombButton
    if not button then return end
    local run = SurvivorArena.state.run
    local Items = addon.Items
    button:SetShown(run ~= nil and Items.Count("bomb") > 0)
    if not run then return end
    button.blocked = nil
    if run.stake > Items.BOMB_MAXIMUM_STAKE then
        button.blocked = Format(Text["Only in runs with a stake of at most {gold}."], { gold = addon.Model.MoneyWords(Items.BOMB_MAXIMUM_STAKE) })
    elseif run.bombed then
        button.blocked = Text["Used in this run."]
    end
    button:Paint(false)
end

-- Uses a Survivor Bomb in the open run.
---@return boolean used
function SurvivorArena.UseBomb()
    local run = SurvivorArena.state.run
    if not run or run.choices then return false end
    local ok = addon.Items.Use("bomb", { myName = addon.Utility.Me(), now = addon.Utility.Now(), survivorRun = run })
    if ok then
        for _, event in ipairs(addon.Survivor.TakeEvents(run)) do handleEvent(event) end
        addon.Events.Fire("ITEMS_CHANGED")
    end
    paintBomb()
    return ok and true or false
end

---@param run SurvivorRun
local function finish(run)
    local state = SurvivorArena.state
    local Animate = addon.Animate
    local money = addon.Model.MoneyText
    local net, paid = addon.Survivor.Settle(run, addon.Utility.Now())
    local free = run.stake == 0
    local survived = addon.Survivor.Percent(run) > 100
    state.run, state.lastRun = nil, run
    addon.Events.Fire("GAMES_CHANGED")   -- announce (coalesced HELLO)
    hideCards()
    addon.Log.Debug("games.survivor", "a survivor run ended", { result = run.finished, time = run.time, net = net,
        maxAlive = run.maxAlive, backlog = run.backlog })
    addon.Log.Protected("games.effects", "the survivor end effects failed", function()
        if free then
            widgets.resultText:SetText(Format(survived and Text["Free play: survived {time}"] or Text["Free play: the tower fell after {time}"],
                { time = clock(run.time) }))
            widgets.resultText:SetTextColor(survived and 0.2 or 1, survived and 1 or 0.33, survived and 0.6 or 0.33)
            widgets.bannerText:SetText("")
        elseif net > 0 then
            widgets.resultText:SetText(addon.Model.WinText(net, paid))
            widgets.resultText:SetTextColor(0.2, 1, 0.6)
            widgets.bannerText:SetText(addon.Model.PercentText(addon.Survivor.Percent(run)) .. "  " .. clock(run.time))
            Animate.FadeIn(widgets.bannerText, 0.2); Animate.Pulse(widgets.bannerText, 1.4, 0.5)
            Animate.Ring("survivorEnd", widgets.effects, widgets.towerAnchor, 40, 340, nil, 0.8)
            Animate.Burst("survivor", widgets.effects, widgets.towerAnchor, 0, 0, { count = 32, speed = 210, gravity = 230, size = 15 })
            Animate.FloatText("survivor", widgets.floatText, widgets.towerAnchor, 0, 24, "+" .. money(paid), { 0.35, 1, 0.55 })
            addon.Api.PlaySoundNamed({ "UI_EPICLOOT_TOAST", "LOOT_WINDOW_COIN_SOUND" })
        else
            widgets.resultText:SetText(Format(Text["The tower fell after {time}. You lost {gold}"],
                { time = clock(run.time), gold = money(run.stake) }))
            widgets.resultText:SetTextColor(1, 0.33, 0.33)
            widgets.bannerText:SetText("")
            Animate.Shake(widgets.arena, 4, 5)
            Animate.Flash("survivorHurt", widgets.hurtFlash, 0.45, 0.7)
            Animate.FloatText("survivor", widgets.floatText, widgets.towerAnchor, 0, 24, "-" .. money(run.stake), { 1, 0.35, 0.3 }, -24, 1.3)
        end
        Animate.FadeIn(widgets.resultText, 0.3)
    end)
    setControls(false)
    showHint()
    paintBomb()
    addon.GamesTab.SetBusy(false)   -- the run is over: the leaderboard may show it now
end

-- One frame of an open run: simulate, react to what happened, draw.
---@param elapsedSeconds number
function SurvivorArena.Update(elapsedSeconds)
    local run = SurvivorArena.state.run
    if run then
        local hadChoices = run.choices ~= nil
        local hold = widgets.skipHold or 0
        widgets.skipHold = math.max(0, hold - elapsedSeconds * addon.Animate.speed)
        if hold <= 0 then addon.Survivor.Advance(run, elapsedSeconds * addon.Animate.speed) end
        for _, event in ipairs(addon.Survivor.TakeEvents(run)) do handleEvent(event) end
        drawZones(run); drawEnemies(run); drawProjectiles(run); drawHud(run)
        if run.finished then
            finish(run)
        elseif run.choices and not hadChoices then
            showCards(run)
        end
    end
    if widgets.puffs then updatePuffs(elapsedSeconds * addon.Animate.speed) end
    if widgets.blasts then updateWeaponEffects(elapsedSeconds * addon.Animate.speed) end
end

-- A card was clicked: take the item, show the next offer or resume.
---@param index integer
function SurvivorArena.Choose(index)
    local run = SurvivorArena.state.run
    if not run then return end
    -- the path menu's abilities: remember where the picked one sits, its path cards fly out of it
    local pathPrompt = run.pathPrompt
    local picked = pathPrompt and not pathPrompt.ability and run.choices
        and SurvivorArena.ElementLayout(math.min(#run.choices, TILE_COUNT)).tiles[index] or nil
    if not addon.Survivor.Choose(run, index) then return end
    widgets.pathFrom = picked
    addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_ON" })
    addon.Animate.Pulse(widgets.tower, 1.25, 0.3)
    if run.choices then showCards(run) else hideCards() end
    drawHud(run)
end

-- Back from the abilities of the element menu to its element cards, or from the paths of the path menu to its abilities.
function SurvivorArena.Back()
    local run = SurvivorArena.state.run
    if not run or not (addon.Survivor.ElementBack(run) or addon.Survivor.PathBack(run)) then return end
    addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_OFF" })
    showCards(run)
end

-- The Start button: book the stake as pending and open a run; during a run the same button gives up before 1:00 (a loss)
-- or cashes out the percent reached.
---@return SurvivorRun|nil
function SurvivorArena.Start()
    local state = SurvivorArena.state
    if not widgets.startButton then return nil end
    if state.run then
        state.run.finished = "lost"
        finish(state.run)
        return nil
    end
    local stake = widgets.stake.Read()
    local run, refusal = addon.Survivor.Begin(addon.Utility.Me(), stake, addon.Utility.Now(), addon.Api.Random)
    if not run then
        widgets.resultText:SetText(addon.GamesTab.RefusalText(refusal)); widgets.resultText:SetTextColor(1, 0.33, 0.33)
        widgets.resultText:SetAlpha(1); widgets.resultText:Show()
        return nil
    end
    addon.UIHelpers.Settings().lastSurvivorStakeCopper = stake
    state.run = run
    widgets.skipHold = 0
    addon.Animate.FinishTween("survivorPathSkip")
    addon.GamesTab.SetBusy(true)
    widgets.resultText:SetText(""); widgets.bannerText:SetText(""); widgets.hintText:SetText("")
    addon.Animate.FinishTween("float:survivor")
    setControls(true)
    addon.Animate.Ring("survivorStart", widgets.effects, widgets.towerAnchor, 10, 200, { 1, 0.85, 0.3 }, 0.6)
    addon.Api.PlaySoundNamed({ "IG_MAINMENU_OPTION_CHECKBOX_ON" })
    addon.Log.Debug("games.survivor", "a survivor run started", { stake = stake })
    drawHud(run)
    paintBomb()
    if run.choices then showCards(run) end   -- the first pick: the run waits until an item is taken
    return run
end

------------------------------------------------------------------ build

-- OnEnter of a card, tile or HUD slot: its tooltipLines (the first line is the title)
---@param self table
local function showLinesTooltip(self)
    if not self.tooltipLines or not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    for lineIndex, line in ipairs(self.tooltipLines) do
        local r, g, b = line.color[1], line.color[2], line.color[3]
        if lineIndex == 1 then GameTooltip:SetText(line.text, r, g, b) else GameTooltip:AddLine(line.text, r, g, b, line.wrap) end
    end
    GameTooltip:Show()
end

---@param parent table
---@param index integer
---@return table card button
local function buildCard(parent, index)
    local Widgets = addon.UI.Widgets
    local card = CreateFrame("Button", nil, parent)
    card:SetSize(CARD_WIDTH, CARD_HEIGHT)
    card:EnableMouse(true)
    local plate = card:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(0.06, 0.05, 0.03, 0.92)
    local edge = card:CreateTexture(nil, "BACKGROUND", nil, -1)
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1); edge:SetColorTexture(0.85, 0.66, 0.2, 0.9)
    card.edge = edge
    local highlight = card:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(); highlight:SetColorTexture(1, 0.85, 0.3, 0.15)
    local face = SurvivorArena.CardLayout(1).face
    local function place(region, rect, inset)
        inset = inset or 0
        region:SetPoint("TOPLEFT", rect.left + inset, -(rect.top + inset))
        region:SetSize(rect.right - rect.left - 2 * inset, rect.bottom - rect.top - 2 * inset)
    end
    card.icon = card:CreateTexture(nil, "ARTWORK")
    place(card.icon, face.icon); card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.nameText = Widgets.CreateFontString(card, "GameFontNormalSmall", "CENTER")
    place(card.nameText, face.name); card.nameText:SetWordWrap(false)
    card.groupFrame = card:CreateTexture(nil, "ARTWORK")
    place(card.groupFrame, face.group)
    card.groupIcon = card:CreateTexture(nil, "OVERLAY")
    place(card.groupIcon, face.group, 1); card.groupIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card:SetScript("OnClick", function() SurvivorArena.Choose(index) end)
    card:SetScript("OnEnter", showLinesTooltip)
    card:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    card:Hide()
    return card
end

-- An element orb of the element menu: a fixed button over the orb's place (the hit rect does not move); the drawn orb
-- (glow, ring, round icon) is its body, placed every frame by updateOrbs; the name under it shows on hover.
---@param parent table
---@param index integer
---@return table orb button
local function buildOrb(parent, index)
    local Widgets = addon.UI.Widgets
    local orb = CreateFrame("Button", nil, parent)
    orb:SetSize(ORB_SIZE + 6, ORB_SIZE + 6)
    orb:EnableMouse(true)
    orb.hover, orb.hoverTarget = 0, 0
    orb.shadow = orb:CreateTexture(nil, "BACKGROUND")
    orb.shadow:SetSize(ORB_SIZE * 0.8, 7); orb.shadow:SetColorTexture(0, 0, 0, 1); orb.shadow:SetAlpha(0)
    addon.GamesTab.MaskCircle(orb, orb.shadow)
    local body = CreateFrame("Frame", nil, orb)
    body:SetSize(ORB_SIZE, ORB_SIZE)
    orb.body = body
    orb.glow = body:CreateTexture(nil, "BACKGROUND")
    orb.glow:SetPoint("CENTER"); orb.glow:SetTexture(addon.GamesTab.GLOW_TEXTURE); orb.glow:SetBlendMode("ADD")
    orb.rim = body:CreateTexture(nil, "BORDER")
    orb.rim:SetAllPoints()
    addon.GamesTab.MaskCircle(body, orb.rim)
    orb.icon = body:CreateTexture(nil, "ARTWORK")
    orb.icon:SetPoint("TOPLEFT", 3, -3); orb.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    addon.GamesTab.MaskCircle(body, orb.icon)
    orb.label = Widgets.CreateFontString(orb, "GameFontNormalSmall", "CENTER")
    orb.label:SetWordWrap(false); orb.label:SetAlpha(0)
    orb:SetScript("OnClick", function() SurvivorArena.Choose(index) end)
    orb:SetScript("OnEnter", function(self) self.hoverTarget = 1; showLinesTooltip(self) end)
    orb:SetScript("OnLeave", function(self) self.hoverTarget = 0; if GameTooltip then GameTooltip:Hide() end end)
    orb:Hide()
    return orb
end

-- An ability tile of the element menu: the ability's icon in a frame of the element colour.
---@param parent table
---@param index integer
---@return table tile button
local function buildTile(parent, index)
    local tile = CreateFrame("Button", nil, parent)
    tile:SetSize(TILE_SIZE, TILE_SIZE)
    tile:EnableMouse(true)
    tile.edge = tile:CreateTexture(nil, "BACKGROUND")
    tile.edge:SetAllPoints()
    tile.icon = tile:CreateTexture(nil, "ARTWORK")
    tile.icon:SetPoint("TOPLEFT", 2, -2); tile.icon:SetPoint("BOTTOMRIGHT", -2, 2); tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local highlight = tile:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(); highlight:SetColorTexture(1, 1, 1, 0.18)
    tile:SetScript("OnClick", function() SurvivorArena.Choose(index) end)
    tile:SetScript("OnEnter", showLinesTooltip)
    tile:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    tile:Hide()
    return tile
end

---@param arena table
local function buildHud(arena)
    local Widgets = addon.UI.Widgets
    -- target progress along the top edge, experience along the bottom edge
    local function line(anchorPoint, y, color)
        local back = arena:CreateTexture(nil, "BORDER")
        back:SetSize(ARENA_WIDTH, 2); back:SetPoint(anchorPoint, arena, anchorPoint, 0, y); back:SetColorTexture(1, 1, 1, 0.08)
        local fill = arena:CreateTexture(nil, "ARTWORK")
        fill:SetHeight(2); fill:SetWidth(1); fill:SetPoint("LEFT", back, "LEFT", 0, 0)
        fill:SetColorTexture(color[1], color[2], color[3], 0.9)
        return fill
    end
    widgets.progressFill = line("TOP", 0, { 1, 0.82, 0.2 })
    widgets.xpFill = line("BOTTOM", 0, { 0.35, 0.6, 1 })
    widgets.timerText = Widgets.CreateFontString(arena, "GameFontNormal", "CENTER")
    widgets.timerText:SetPoint("TOP", arena, "TOP", 0, -5)
    widgets.levelText = Widgets.CreateFontString(arena, "GameFontHighlightSmall", "LEFT")
    widgets.levelText:SetPoint("BOTTOMLEFT", arena, "BOTTOMLEFT", 4, 5)
    widgets.itemSlots = { active = {}, passive = {}, upgrade = {} }
    for kind, rowY in pairs({ active = 6, passive = 24, upgrade = 42 }) do
        for index = 1, addon.Survivor.MAXIMUM[kind] do
            local slot = CreateFrame("Frame", nil, arena)
            slot:SetSize(15, 15); slot:SetPoint("BOTTOMRIGHT", arena, "BOTTOMRIGHT", -4 - (index - 1) * 17, rowY)   -- right to left
            slot.ring = slot:CreateTexture(nil, "BACKGROUND"); slot.ring:SetAllPoints(); slot.ring:Hide()
            slot.icon = slot:CreateTexture(nil, "ARTWORK"); slot.icon:SetAllPoints(); slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            slot.element = false
            -- hover: the ability, its level and its element
            slot:EnableMouse(true)
            slot:SetScript("OnEnter", function(self)
                if not self.key then return end
                self.tooltipLines = { { text = abilityName(SurvivorArena.state.run, self.key), color = { 1, 1, 1 } },
                    { text = Format(Text["Lv {n}"], { n = self.level or 1 }), color = { 0.85, 0.85, 0.85 } } }
                if self.element then
                    self.tooltipLines[3] = { text = ELEMENT_TEXT[self.element].name .. ": "
                        .. ELEMENT_TEXT[self.element][addon.Survivor.ElementTargetType(self.key)],
                        color = addon.Survivor.ELEMENT_BY_KEY[self.element].color, wrap = true }
                end
                showLinesTooltip(self)
            end)
            slot:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            slot.levelText = Widgets.CreateFontString(slot, "NumberFontNormalSmall", "RIGHT")
            slot.levelText:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 2, -2)
            slot:Hide()
            widgets.itemSlots[kind][index] = slot
        end
    end
end

-- The arena floor seen from above: a grass field (patches of darker and lighter grass, tufts, flowers, a few stones),
-- trodden earth under the tower and darker edges. Same shapes as the runner's landscape (the addon's disc texture and
-- colour textures); the scatter comes from a fixed seed, so the field looks the same every time.
---@param arena table
local function buildGrass(arena)
    local base = arena:CreateTexture(nil, "BACKGROUND", nil, 0)
    base:SetAllPoints(); base:SetColorTexture(0.21, 0.37, 0.16, 1)
    local seed = 20251
    local function random()
        seed = (seed * 1103515245 + 12345) % 2147483648
        return seed / 2147483648
    end
    local function disc(subLevel, x, y, width, height, color, alpha)
        local texture = arena:CreateTexture(nil, "BACKGROUND", nil, subLevel)
        addon.UIHelpers.SetTextureOr(texture, GRASS_DISC, color)
        texture:SetVertexColor(color[1], color[2], color[3]); texture:SetAlpha(alpha or 1)
        texture:SetSize(width, height); texture:SetPoint("CENTER", arena, "CENTER", x, y)
        return texture
    end
    local halfWidth, halfHeight = ARENA_WIDTH / 2, ARENA_HEIGHT / 2
    for index = 1, 16 do   -- large patches, darker and lighter by turns
        local color = index % 2 == 0 and { 0.16, 0.30, 0.12 } or { 0.27, 0.45, 0.20 }
        disc(1, (random() * 2 - 1) * halfWidth, (random() * 2 - 1) * halfHeight, 40 + random() * 60, 24 + random() * 36, color, 0.55)
    end
    for _ = 1, 34 do       -- grass tufts
        disc(2, (random() * 2 - 1) * halfWidth, (random() * 2 - 1) * halfHeight, 3 + random() * 4, 3 + random() * 4, { 0.11, 0.22, 0.08 }, 0.9)
    end
    for index = 1, 10 do   -- flowers
        local color = index % 3 == 0 and { 0.95, 0.95, 0.9 } or { 1, 0.85, 0.25 }
        disc(3, (random() * 2 - 1) * halfWidth, (random() * 2 - 1) * halfHeight, 3, 3, color, 0.9)
    end
    for _ = 1, 5 do        -- stones
        local size = 4 + random() * 5
        disc(3, (random() * 2 - 1) * halfWidth, (random() * 2 - 1) * halfHeight, size * 1.3, size, { 0.52, 0.50, 0.46 }, 0.95)
    end
    disc(4, 0, 0, 84, 70, { 0.36, 0.27, 0.15 }, 0.75)   -- trodden earth under the tower
    disc(4, 0, 0, 56, 46, { 0.44, 0.33, 0.19 }, 0.8)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 10 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 10 },
        { "TOPLEFT", "BOTTOMLEFT", 10, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 10, nil } }) do
        local edge = arena:CreateTexture(nil, "BACKGROUND", nil, 5)
        edge:SetPoint(side[1]); edge:SetPoint(side[2]); edge:SetColorTexture(0, 0, 0, 0.22)
        if side[3] then edge:SetWidth(side[3]) else edge:SetHeight(side[4]) end
    end
end

---@param panel table the Games tab's survivor panel (300 wide)
function SurvivorArena.Build(panel)
    local Widgets = addon.UI.Widgets
    local state = SurvivorArena.state
    widgets.panel = panel

    -- arena: a faint plate with a soft frame, clicks pass through except on the cards
    local arena = CreateFrame("Frame", nil, panel)
    arena:SetSize(ARENA_WIDTH, ARENA_HEIGHT); arena:SetPoint("TOP", panel, "TOP", 0, -2)
    widgets.arena = arena
    buildGrass(arena)
    -- projectiles, monsters and their effects stay inside the arena
    if arena.SetClipsChildren then pcall(arena.SetClipsChildren, arena, true) end
    local ground = arena:CreateTexture(nil, "BACKGROUND", nil, 1)
    ground:SetSize(150, 150); ground:SetPoint("CENTER"); ground:SetTexture(addon.GamesTab.GLOW_TEXTURE)
    ground:SetVertexColor(1, 0.8, 0.3); ground:SetAlpha(0.18); pcall(ground.SetBlendMode, ground, "ADD")
    widgets.hurtFlash = arena:CreateTexture(nil, "OVERLAY", nil, 6)
    widgets.hurtFlash:SetAllPoints(); widgets.hurtFlash:SetColorTexture(0.9, 0.1, 0.05, 1)
    pcall(widgets.hurtFlash.SetBlendMode, widgets.hurtFlash, "ADD")
    widgets.hurtFlash:SetAlpha(0); widgets.hurtFlash:Hide()
    widgets.reviveFlash = arena:CreateTexture(nil, "OVERLAY", nil, 7)
    widgets.reviveFlash:SetAllPoints(); widgets.reviveFlash:SetColorTexture(1, 0.85, 0.3, 1)
    pcall(widgets.reviveFlash.SetBlendMode, widgets.reviveFlash, "ADD")
    widgets.reviveFlash:SetAlpha(0); widgets.reviveFlash:Hide()

    -- the tower layer: the tower, its barrier, thorns aura and health bar
    local towerLayer = CreateFrame("Frame", nil, arena)
    towerLayer:SetAllPoints()
    widgets.towerAnchor = CreateFrame("Frame", nil, towerLayer)
    widgets.towerAnchor:SetSize(1, 1); widgets.towerAnchor:SetPoint("CENTER", arena, "CENTER", 0, 0)
    widgets.barrier = towerLayer:CreateTexture(nil, "OVERLAY", nil, 3)
    widgets.barrier:SetSize(TOWER_SIZE * 2.3, TOWER_SIZE * 2.3); widgets.barrier:SetPoint("CENTER", arena, "CENTER", 0, 0)
    widgets.barrier:SetTexture(addon.GamesTab.GLOW_TEXTURE); widgets.barrier:SetVertexColor(0.4, 0.7, 1)
    pcall(widgets.barrier.SetBlendMode, widgets.barrier, "ADD"); widgets.barrier:SetAlpha(0)
    widgets.overgrowth = towerLayer:CreateTexture(nil, "OVERLAY", nil, 4)
    widgets.overgrowth:SetSize(TOWER_SIZE * 2.6, TOWER_SIZE * 2.6); widgets.overgrowth:SetPoint("CENTER", arena, "CENTER", 0, 0)
    widgets.overgrowth:SetTexture(addon.GamesTab.GLOW_TEXTURE); widgets.overgrowth:SetVertexColor(0.35, 0.95, 0.45)
    pcall(widgets.overgrowth.SetBlendMode, widgets.overgrowth, "ADD"); widgets.overgrowth:SetAlpha(0)
    widgets.frostAura = towerLayer:CreateTexture(nil, "BACKGROUND", nil, 2)
    widgets.frostAura:SetPoint("CENTER", arena, "CENTER", 0, 0); widgets.frostAura:SetTexture(addon.GamesTab.GLOW_TEXTURE)
    widgets.frostAura:SetVertexColor(0.6, 0.85, 1); pcall(widgets.frostAura.SetBlendMode, widgets.frostAura, "ADD")
    widgets.frostAura:SetAlpha(0.16); widgets.frostAura:Hide()
    widgets.thornsAura = towerLayer:CreateTexture(nil, "BACKGROUND", nil, 3)
    widgets.thornsAura:SetSize(TOWER_SIZE * 1.9, TOWER_SIZE * 1.9); widgets.thornsAura:SetPoint("CENTER", arena, "CENTER", 0, 0)
    widgets.thornsAura:SetTexture(addon.Animate.SPARKLE_TEXTURE); widgets.thornsAura:SetVertexColor(0.5, 0.85, 0.3)
    pcall(widgets.thornsAura.SetBlendMode, widgets.thornsAura, "ADD"); widgets.thornsAura:SetAlpha(0.55); widgets.thornsAura:Hide()
    widgets.tower = towerLayer:CreateTexture(nil, "ARTWORK")
    widgets.tower:SetSize(TOWER_SIZE, TOWER_SIZE); widgets.tower:SetPoint("CENTER", arena, "CENTER", 0, 0)
    addon.UIHelpers.SetTextureOr(widgets.tower, addon.Survivor.TOWER_ICON, { 1, 0.85, 0.3 })
    widgets.tower:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    addon.GamesTab.MaskCircle(towerLayer, widgets.tower)
    widgets.petView = addon.ModelView.New(towerLayer, { preset = "actor", width = PET_MODEL_SIZE, height = PET_MODEL_SIZE, pad = PET_PAD,
        idle = "ready", area = "survivor",
        fallback = { icon = PET_FALLBACK_ICON, size = TOWER_SIZE, y = (PET_MODEL_SIZE - TOWER_SIZE) / 2 },
        afterLoad = function(view)
        petState.topView = lookFromAbove(view)
        addon.AzeCaught.Journal("DEBUG", "model.survivor", "the survivor companion was framed",
            { topView = petState.topView, height = petState.cameraHeight, fitted = petState.fitted, distance = petState.rawDistance })
    end })
    widgets.pet = widgets.petView.frame
    widgets.pet:SetPoint("CENTER", arena, "CENTER", 0, 4)
    widgets.pet:Hide()
    local hpBack = towerLayer:CreateTexture(nil, "ARTWORK", nil, 1)
    hpBack:SetSize(44, 4); hpBack:SetPoint("TOP", widgets.tower, "BOTTOM", 0, -3); hpBack:SetColorTexture(0, 0, 0, 0.7)
    widgets.hpFill = towerLayer:CreateTexture(nil, "ARTWORK", nil, 2)
    widgets.hpFill:SetHeight(4); widgets.hpFill:SetWidth(44); widgets.hpFill:SetPoint("LEFT", hpBack, "LEFT", 0, 0)
    widgets.hpFill:SetColorTexture(0.2, 0.95, 0.25, 1)

    -- actors (monsters, projectiles, blasts, puffs) on their own layer above the tower
    local actors = CreateFrame("Frame", nil, arena)
    actors:SetAllPoints(); actors:SetFrameLevel(addon.UIHelpers.FrameLevel(towerLayer) + 3)
    widgets.actors = actors
    widgets.enemyPool, widgets.boltPool, widgets.zonePool, widgets.flamePool = {}, {}, {}, {}
    widgets.puffs, widgets.puffIndex = {}, 0
    widgets.blasts, widgets.blastIndex = {}, 0
    for index = 1, BLAST_COUNT do
        local texture = actors:CreateTexture(nil, "OVERLAY")
        texture:SetTexture(addon.GamesTab.GLOW_TEXTURE); pcall(texture.SetBlendMode, texture, "ADD"); texture:Hide()
        widgets.blasts[index] = { texture = texture, age = 1, x = 0, y = 0, radius = 1 }
    end
    -- lightning segments (Line regions; a client without them gets sparks at the struck monsters instead)
    widgets.zaps, widgets.zapIndex = {}, 0
    widgets.zapsSupported = pcall(function()
        for index = 1, ZAP_SEGMENTS do
            local line = actors:CreateLine(nil, "OVERLAY")
            line:SetThickness(2.5); pcall(line.SetBlendMode, line, "ADD"); line:Hide()
            widgets.zaps[index] = { line = line, age = 1 }
        end
    end)
    -- the red X of a skipped path menu
    local skipLines = {}
    if pcall(function()
        for index = 1, 2 do
            local line = actors:CreateLine(nil, "OVERLAY")
            line:SetThickness(5); line:Hide()
            skipLines[index] = line
        end
    end) then widgets.skipLines = skipLines end
    -- the golden fork lines of the path menu, from the picked ability to its path cards
    local forkLines = {}
    if pcall(function()
        for index = 1, addon.Survivor.OFFER_SIZE do
            local line = actors:CreateLine(nil, "OVERLAY")
            line:SetThickness(2); pcall(line.SetBlendMode, line, "ADD"); line:Hide()
            forkLines[index] = line
        end
    end) then widgets.forkLines = forkLines end
    for index = 1, PUFF_COUNT do
        local texture = actors:CreateTexture(nil, "OVERLAY")
        texture:SetTexture(addon.Animate.SPARKLE_TEXTURE); pcall(texture.SetBlendMode, texture, "ADD"); texture:Hide()
        widgets.puffs[index] = { texture = texture, age = 1, x = 0, y = 0, spin = 0 }
    end
    widgets.sword = actors:CreateTexture(nil, "OVERLAY")
    widgets.sword:SetTexture(SWORD_TEXTURE); widgets.sword:SetTexCoord(0.08, 0.92, 0.08, 0.92); widgets.sword:Hide()

    -- effects above everything: rings, bursts, floating money, banner
    local effects = CreateFrame("Frame", nil, panel)
    effects:SetAllPoints(panel); effects:SetFrameLevel(addon.UIHelpers.FrameLevel(actors) + 3)
    widgets.effects = effects
    widgets.floatText = Widgets.CreateFontString(effects, "GameFontNormalHuge", "CENTER"); widgets.floatText:Hide()
    widgets.bannerText = Widgets.CreateFontString(effects, "GameFontNormalHuge", "CENTER")
    widgets.bannerText:SetPoint("CENTER", arena, "CENTER", 0, 56); widgets.bannerText:SetTextColor(1, 0.9, 0.3)
    -- the skipped path menu's words: the title high above the tower, the reason under it (both clear of the X)
    widgets.skipTitle = Widgets.CreateFontString(effects, "GameFontNormalLarge", "CENTER")
    widgets.skipTitle:SetPoint("CENTER", arena, "CENTER", 0, 72); widgets.skipTitle:SetWidth(ARENA_WIDTH - 20)
    widgets.skipTitle:SetText(Text["Choose a path"]); widgets.skipTitle:SetTextColor(PATH_COLOR[1], PATH_COLOR[2], PATH_COLOR[3])
    widgets.skipTitle:Hide()
    widgets.skipText = Widgets.CreateFontString(effects, "GameFontHighlightSmall", "CENTER")
    widgets.skipText:SetPoint("CENTER", arena, "CENTER", 0, 52); widgets.skipText:SetWidth(ARENA_WIDTH - 20)
    widgets.skipText:SetText(Text["No abilities with a path left"]); widgets.skipText:Hide()
    widgets.hintText = Widgets.CreateFontString(effects, "GameFontHighlightSmall", "CENTER")
    widgets.hintText:SetPoint("BOTTOM", arena, "BOTTOM", 0, 22); widgets.hintText:SetWidth(ARENA_WIDTH - 20)
    widgets.bombButton = addon.UIHelpers.CreateItemButton(effects, 26, "bomb", function() SurvivorArena.UseBomb() end)
    widgets.bombButton:SetPoint("BOTTOMLEFT", arena, "BOTTOMLEFT", 8, 8)
    widgets.bombButton.hint = Text["Click: clear every monster on the screen."]
    widgets.bombButton:Hide()

    buildHud(arena)

    -- level-up cards (above the effects so they can be clicked)
    local cardLayer = CreateFrame("Frame", nil, panel)
    cardLayer:SetAllPoints(arena); cardLayer:SetFrameLevel(addon.UIHelpers.FrameLevel(effects) + 3)
    local titleRect = SurvivorArena.CardLayout(1).title
    widgets.cardTitle = Widgets.CreateFontString(cardLayer, "GameFontNormal", "CENTER")
    widgets.cardTitle:SetPoint("TOPLEFT", arena, "TOPLEFT", titleRect.left, -titleRect.top)
    widgets.cardTitle:SetSize(titleRect.right - titleRect.left, titleRect.bottom - titleRect.top)
    widgets.cardTitle:SetWordWrap(false)
    widgets.cardTitle:SetText(Text["Level up! Pick an item"]); widgets.cardTitle:Hide()
    widgets.cards = {}
    for index = 1, addon.Survivor.OFFER_SIZE do widgets.cards[index] = buildCard(cardLayer, index) end
    widgets.tiles = {}
    for index = 1, TILE_COUNT do widgets.tiles[index] = buildTile(cardLayer, index) end
    widgets.backButton = Widgets.CreateIconButton(cardLayer, "back", BACK_SIZE, Text["Back"], function() SurvivorArena.Back() end)
    widgets.backButton:Hide()
    widgets.orbLayer = CreateFrame("Frame", nil, cardLayer)
    widgets.orbLayer:SetAllPoints(arena)
    widgets.orbs, widgets.orbCount, widgets.orbAge = {}, 0, 0
    for index = 1, addon.Survivor.ELEMENT_OFFER do widgets.orbs[index] = buildOrb(widgets.orbLayer, index) end

    -- controls: the stake with the start / give up / cash out icon on its line (right of the "!" slot), the result
    widgets.stake = addon.GamesTab.CreateStakeRow(panel, 36, -STAKE_TOP, function() SurvivorArena.Start() end, function()
        return "survivor", addon.Survivor.PAYOUT_FIRST, addon.Survivor.MAXIMUM_PERCENT
    end)
    widgets.stake.Write(addon.UIHelpers.Settings().lastSurvivorStakeCopper or DEFAULT_STAKE)
    widgets.startButton = Widgets.CreateIconButton(panel, "start", START_SIZE, Text["Start"], function() SurvivorArena.Start() end)
    widgets.startButton:SetPoint("LEFT", widgets.stake.warningButton, "RIGHT", 8, 0)
    widgets.resultText = Widgets.CreateFontString(panel, "GameFontNormal", "CENTER")
    widgets.resultText:SetPoint("TOP", panel, "TOP", 0, -RESULT_TOP); widgets.resultText:SetWidth(290)

    -- the run advances only while the panel is visible
    panel:SetScript("OnUpdate", function(_, elapsedSeconds) SurvivorArena.Update(elapsedSeconds) end)

    panel:HookScript("OnShow", function() SurvivorArena.RefreshPet() end)
    SurvivorArena.RefreshPet()

    setControls(false)
    showHint()
end

addon.Events.On("CAUGHT_CHANGED", function() if not SurvivorArena.state.run then SurvivorArena.RefreshPet() end end)
