local addonName, addon = ...

-- Survivor panel (third game). Rules and simulation: Core/Minigames/Survivor.lua. Everything here is presentation:
--   arena (a grass field seen from above, clipped at its edges): the tower in the middle with its health bar and a glow, monsters drawn from a pool,
--     projectiles (item icons or sparks with a short trail), the cleave as a sword sweeping round the tower plus a
--     shockwave, the nova as a frost ring, blast rings, lightning, death puffs, a red flash when the tower is hurt
--   HUD: timer with the live payout percent, a line towards the next minute, experience bar, level, the owned items
--   pick menus (level-up, element, path; the run is paused until one is picked), drawn from Survivor.View like the web
--     Play tab: a title, Back, the relation map button (UI/SurvivorMap.lua), a text box that reads the card under the mouse, and the cards (the element menu's first
--     step: orbs); two rows of cards hide the HUD's ability rows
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
-- the pick menus' model and layout (generated from survivor/src/view, shared with the web Play tab)
local View = addon.Survivor.View
-- the most cards one menu shows: the path menu's owned attacks and passives, the element menu's free abilities
local MENU_CARDS = math.max(addon.Survivor.OFFER_SIZE, addon.Survivor.MAXIMUM.active + addon.Survivor.MAXIMUM.passive,
    addon.Survivor.MAXIMUM.active + #addon.Survivor.ELEMENT_PASSIVES)
local MAXIMUM_PIPS = 0   -- the most levels an ability has (pips on a card)
for _, item in ipairs(addon.Survivor.ITEMS) do MAXIMUM_PIPS = math.max(MAXIMUM_PIPS, item.maximum) end
local PATH_COLOR = View.PATH_COLOR   -- the path menu's rings and its cue; a skipped path menu shows a red X
-- the skipped path menu: "Choose a path", a red X over the tower and "No abilities with a path left"; the run holds for
-- SKIP_SECONDS, then goes on by itself
local SKIP_COLOR, SKIP_SECONDS, SKIP_TO = { 1, 0.35, 0.29 }, 1.8, 34
-- the path menu deals in: the ability cards rise out of the tower one after another, then the path cards fly out of
-- the picked ability along golden fork lines
local DEAL_SECONDS, DEAL_STAGGER, FORK_SECONDS = 0.34, 0.08, 0.9
-- burning ground of the fireball paths: napalm patches and the flamesnake's trail
local NAPALM_COLOR, TRAIL_COLOR, SNAKE_TAIL = { 1, 0.42, 0.08 }, { 1, 0.62, 0.16 }, 6
-- shadow bolt paths: imps are small purple motes, a black hole a dark disk with a purple rim and sparkles spiralling
-- inward over its pull area; pips round the inside of the tower fill toward the next hole
local SHADOW_COLOR, SPIRAL_SECONDS = { 0.65, 0.31, 0.85 }, 0.7
local HOLY_COLOR = { 1, 0.84, 0.37 }   -- retribution: sparks back at the attackers and the break blast
local THORNS_COLORS = { plain = { 0.5, 0.85, 0.3 }, venom = { 0.45, 1, 0.3 }, bramble = { 0.7, 0.5, 0.22 } }
-- the split paths' own colours
local ICE_COLOR, BLOOD_COLOR, EMBER_COLOR = { 0.62, 0.9, 1 }, { 0.82, 0.23, 0.23 }, { 1, 0.48, 0.16 }
local STORM_COLOR, ARCANE_COLOR, WIND_COLOR = { 0.56, 0.72, 1 }, { 0.85, 0.55, 1 }, { 0.8, 0.94, 0.88 }
local LOOK_COLORS = { bone = { 0.95, 0.92, 0.85 }, dog = { 0.63, 0.44, 0.23 }, fireball = EMBER_COLOR, retaliate = BLOOD_COLOR,
    needle = { 0.9, 0.9, 0.95 }, big = { 1, 1, 1 }, bouncy = { 1, 0.8, 0.3 }, rapid = { 1, 0.95, 0.7 } }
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
    siphon = { name = Text["Siphon"], description = Text["Heals 4% of the damage thorns, deflect and poison deal."] },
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
    colossus = { name = Text["Colossus"], description = Text["Vitality gives half its health; +11% damage for every 100 maximum health."] },
    phoenix = { name = Text["Phoenix"], description = Text["Rising bursts for 40% of maximum health per level and pushes monsters back, but gives no seconds without damage. +10% damage."] },
    napalm = { name = Text["Napalm"], description = Text["The explosion is 40% smaller, but leaves burning ground as big for 3 s: 30% of the hit every 0.5 s to monsters inside, at most 3 patches. +10% damage."] },
    flamesnake = { name = Text["Flamesnake"], description = Text["No explosion: a wavy flame runs to the arena edge, hits every monster it touches once for 70% and leaves a trail that burns 1 s for 20% every 0.5 s; 20% slower. +10% damage."] },
    imps = { name = Text["Imps"], description = Text["The bolt stops in the first monster. Every monster it kills leaves an imp that runs to the next monster and blows up for 60% of the hit in 25 px; at most 6 imps. +10% damage."] },
    void = { name = Text["Void"], description = Text["Every 10th bolt kill opens a black hole for 2 s: it pulls in monsters within 90 px and hits those in its core for 50% every 0.5 s. 25% slower, passes one monster less. +10% damage."] },
    prickly = { name = Text["Prickly"], description = Text["Stars hit only their target for 80%, but stick in it for 3 s and prick every monster touching it for 40% of the hit per second, carrying the element like thorns. +10% damage."] },
    highlight = { name = Text["Highlight"], description = Text["Stars hit for 50%, but mark what they hit for 4 s: a marked monster takes 8.8% more per starfall level from everything else (more with might). +10% damage."] },
    volcano = { name = Text["Volcano"], description = Text["Bolts hit for 75%. Every 10th bolt kill raises a volcano there for 4 s: it spits a fireball every 0.4 s, turning as it goes, for 50% of the hit; at most 2 volcanoes. +10% damage."] },
    ring = { name = Text["Ring"], description = Text["No shots: as many bolts as it would fire circle the tower at 90 px at once, and spent ones come back twice as fast, one per cooldown; each bolt hits what it touches until it has passed its monsters. +10% damage."] },
    infinite = { name = Text["Infinite"], description = Text["No swing: a blade runs along a lying 8 around the tower and hurts every monster on it for 160% of the hit per cooldown, like thorns, nudging it every 0.5 s. +10% damage."] },
    knockout = { name = Text["Knockout"], description = Text["Swings 50% slower: 2 blocks (plus volley) sweep the circle once, hitting each monster for 50% and knocking it far back (once every 2 s). +10% damage."] },
    zero = { name = Text["Zero"], description = Text["No pulse: a cold disc stays around the tower, slowing monsters more the nearer they get and hurting them for 50% of the hit per cooldown, every 0.5 s. +10% damage."] },
    iced = { name = Text["Iced"], description = Text["The pulse ices instead of slowing: for 2 s an iced monster slides along a hit it takes (once every 2 s). +10% damage."] },
    blast = { name = Text["Blast"], description = Text["No missiles: every cooldown a ring of force bursts around the tower (50 px plus 6 per level) for half the damage of all its missiles. +10% damage."] },
    beam = { name = Text["Beam"], description = Text["No missiles: a beam (plus one per volley) burns from the tower to the farthest monster, hurting all along it for 70% of the missiles' damage per cooldown, like thorns. +10% damage."] },
    rapid = { name = Text["Rapid"], description = Text["Twice as many volleys, each arrow for half the damage. +10% damage."] },
    needle = { name = Text["Needle"], description = Text["Arrows hit for 50%, but every hit adds a bleed stack for 3 s: 10% of the plain hit per second per stack, and the time starts again with each stack. +10% damage."] },
    tesla = { name = Text["Tesla"], description = Text["No casts: every 0.5 s a charge hits monsters within 40 px of the tower and jumps on to the next ones (one more per volley, 2 jumps of 30 px) for 40% of the hit per second, like thorns. +10% damage."] },
    surge = { name = Text["Surge"], description = Text["Three times slower, but every monster in the arena is hit once for 50%, element included. +10% damage."] },
    glacier = { name = Text["Glacier"], description = Text["Lances hit for 70% and no longer slow; the first hit raises a block of ice between the monster and the tower that hits what it covers for 50% and keeps monsters out while it melts (1.5 s, at most 4). +10% damage."] },
    bite = { name = Text["Bite"], description = Text["The lance stops in the first monster and hits for 70%; frost runs through every monster touching it (6 plus 2 per level), slowing each and hitting it for 20%. +10% damage."] },
    banish = { name = Text["Banish"], description = Text["Three times slower and no blast: strikes the toughest monster (plus one per volley) and kills it outright."] },
    scorch = { name = Text["Scorch"], description = Text["Strikes hit for 40% without a blast, but the monster scorches until it dies: 25% of the hit per second, like thorns. Strikes prefer monsters not yet scorching. +10% damage."] },
    big = { name = Text["Big"], description = Text["One big knife (plus volley) holds all the level's knives at 1.2 times their damage and flies 2.5 times slower; it passes 3 monsters (plus penetration) and stuns what it hits for 0.25 s (once every 8 s). +10% damage."] },
    wind = { name = Text["Wind"], description = Text["Knives hit for 70%; a hit opens a whirlwind for 0.5 s that swirls monsters in and flings them out (once every 2 s); at most 3. +10% damage."] },
    dog = { name = Text["Dog"], description = Text["The axe is a harmless bone; a dog runs after it, hits everything on its way once and shoves it along. +10% damage."] },
    bouncy = { name = Text["Bouncy"], description = Text["The axe hits for 50% but bounces to the nearest monster within 70 px, up to 10 times; flying back it drags every monster it hit to the last one. +10% damage."] },
    wrath = { name = Text["Wrath"], description = Text["Revenge grows 10% for every second since its last strike, up to 3 times. +10% damage."] },
    retaliate = { name = Text["Retaliate"], description = Text["No shockwave: revenge's level plus one homing bolts fly at the monsters that hit the tower last, each for 120%. +10% damage."] },
    venom = { name = Text["Venom"], description = Text["Thorns deal 40%, but poison: 3 damage per second for 3 s. When a poisoned monster dies, the poison jumps once to the nearest monster within 40 px. +10% damage."] },
    bramble = { name = Text["Bramble"], description = Text["Thorns deal 60%, but reach a ring 10 px beyond the tower; a monster entering it is rooted for 0.3 s, once. +10% damage."] },
    bulwark = { name = Text["Bulwark"], description = Text["A smaller barrier (10 a level) that refills after 1.5 s at 40 per second. When full, it blocks the hit that breaks it whole."] },
    retribution = { name = Text["Retribution"], description = Text["The barrier sends 25% of the damage it absorbs back to the attackers and explodes for its strength when it breaks, but refills only 4.5 s after a break. +10% damage."] },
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
    active = { name = Text["Attack"], color = View.GROUP_COLORS.active },
    upgrade = { name = Text["Upgrade"], color = View.GROUP_COLORS.upgrade },
    passive = { name = Text["Passive effect"], color = View.GROUP_COLORS.passive },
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
    local drawn, rooted = 0, 0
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
        elseif (enemy.stun or 0) > 0 then texture:SetVertexColor(1, 0.95, 0.55)
        elseif (enemy.iced or 0) > 0 then texture:SetVertexColor(0.7, 0.92, 1)
        elseif (enemy.root or 0) > 0 then texture:SetVertexColor(0.75, 0.6, 0.35)
        elseif (enemy.bleed or 0) > 0 then texture:SetVertexColor(1, 0.45, 0.45)
        elseif (enemy.scorch or 0) > 0 then texture:SetVertexColor(1, 0.7, 0.45)
        elseif (enemy.burn or 0) > 0 then texture:SetVertexColor(1, 0.6, 0.3)
        elseif (enemy.poison or 0) > 0 then texture:SetVertexColor(0.55, 1, 0.45)
        elseif enemy.slow > 0 or (enemy.chill or 0) > 0 then texture:SetVertexColor(0.55, 0.8, 1)
        else texture:SetVertexColor(1, 1, 1) end
        texture:SetAlpha(1)
        texture:Show()
        if (enemy.root or 0) > 0 then   -- bramble vines wrap a rooted monster
            rooted = rooted + 1
            local vines = widgets.vinePool[rooted]
            if not vines then
                vines = widgets.actors:CreateTexture(nil, "ARTWORK", nil, 2)
                vines:SetTexture(addon.Animate.SPARKLE_TEXTURE)
                vines:SetVertexColor(THORNS_COLORS.bramble[1], THORNS_COLORS.bramble[2], THORNS_COLORS.bramble[3])
                widgets.vinePool[rooted] = vines
            end
            place(vines, enemy.x, enemy.y, enemy.radius * 2 + 10)
            pcall(vines.SetRotation, vines, enemy.id or 0)
            vines:SetAlpha(math.min(1, enemy.root * 6)); vines:Show()
        end
    end
    hideFrom(widgets.enemyPool, drawn + 1)
    hideFrom(widgets.vinePool, rooted + 1)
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
            local look = LOOK_COLORS[projectile.look or ""]
            if look then style = nil; size = math.max(size, projectile.radius * 2.4) end
            for ghost = 0, ((projectile.delay or 0) > 0 and -1) or (style and 0) or 1 do   -- sparks leave one fainter ghost behind
                drawn = drawn + 1
                local texture = pooled(widgets.boltPool, widgets.actors, drawn, false)
                if look then   -- a path's own projectile: a spark in the path's colour
                    if texture.weapon ~= "look" then
                        texture.weapon = "look"
                        texture:SetTexture(addon.Animate.SPARKLE_TEXTURE); texture:SetTexCoord(0, 1, 0, 1)
                        pcall(texture.SetBlendMode, texture, "ADD"); pcall(texture.SetRotation, texture, 0)
                    end
                    texture:SetVertexColor(look[1], look[2], look[3])
                else
                    styleProjectile(texture, projectile.weapon)
                end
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
    widgets.timerText:SetShown(run.choices == nil)   -- an open menu's title row takes its place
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
                slot:SetShown(not widgets.hudHidden)   -- two rows of menu cards cover the HUD rows
            end
        end
    end
    for kind, slots in pairs(widgets.itemSlots) do
        for index = shown[kind] + 1, #slots do slots[index]:Hide() end
    end
    -- defenses: the barrier bubble shows how much shield is left (green while overgrowth holds), the thorns aura turns
    -- while owned and widens with reach and the bramble path (vine brown; poison green on the venom path), the frost aura
    -- is a faint ring at its reach
    local defense = addon.Survivor.DefenseStats(run)
    widgets.barrier:SetAlpha(defense.shield > 0 and 0.75 * run.shield / defense.shield or 0)
    widgets.overgrowth:SetAlpha(defense.overgrowth > 0 and 0.7 * (run.overgrowth or 0) / defense.overgrowth or 0)
    widgets.thornsAura:SetShown((run.items.thorns or 0) > 0)
    local thornsSize = TOWER_SIZE * 1.9 + 2 * defense.bramble
    widgets.thornsAura:SetSize(thornsSize, thornsSize)
    local thornsColor = THORNS_COLORS[run.paths and run.paths.thorns or ""] or THORNS_COLORS.plain
    widgets.thornsAura:SetVertexColor(thornsColor[1], thornsColor[2], thornsColor[3])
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

---@param poolTable table[]
---@param index integer
---@param texturePath string
---@param blend string
---@param subLevel integer
---@return table texture
local function shadowTexture(poolTable, index, texturePath, blend, subLevel)
    local texture = poolTable[index]
    if not texture then
        texture = widgets.actors:CreateTexture(nil, "BORDER", nil, subLevel)
        texture:SetTexture(texturePath); pcall(texture.SetBlendMode, texture, blend)
        poolTable[index] = texture
    end
    return texture
end

-- black holes, imps and the count toward the next hole
---@param run SurvivorRun
local function drawShadow(run)
    local holes, imps, clock = 0, 0, run.time or 0
    for _, field in ipairs(run.fields or {}) do
        if field.key == "void" then
            local fade = math.min(1, field.life / 0.3, (field.seconds - field.life) / 0.15)
            local core = (field.core or 0) * (0.9 + 0.1 * math.sin(clock * 9))
            local base = holes * 4
            holes = holes + 1
            local spiral = shadowTexture(widgets.holePool, base + 1, addon.Animate.SPARKLE_TEXTURE, "ADD", 0)
            local inward = (clock % SPIRAL_SECONDS) / SPIRAL_SECONDS
            spiral:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3])
            place(spiral, field.x, field.y, 2 * field.radius * (1 - inward) + core)
            pcall(spiral.SetRotation, spiral, clock * 4)
            spiral:SetAlpha(0.6 * fade * math.min(1, inward * 3)); spiral:Show()
            local swirl = shadowTexture(widgets.holePool, base + 2, addon.Animate.SPARKLE_TEXTURE, "ADD", 0)
            swirl:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3])
            place(swirl, field.x, field.y, 2 * field.radius * (1 - (inward + 0.5) % 1) + core)
            pcall(swirl.SetRotation, swirl, -clock * 3)
            swirl:SetAlpha(0.4 * fade * math.min(1, ((inward + 0.5) % 1) * 3)); swirl:Show()
            local rim = shadowTexture(widgets.holePool, base + 3, addon.GamesTab.GLOW_TEXTURE, "ADD", 1)
            rim:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3])
            place(rim, field.x, field.y, core * 3.2)
            rim:SetAlpha(0.9 * fade); rim:Show()
            local disk = shadowTexture(widgets.holePool, base + 4, GRASS_DISC, "BLEND", 2)
            disk:SetVertexColor(0.03, 0, 0.06)
            place(disk, field.x, field.y, core * 2)
            disk:SetAlpha(0.95 * fade); disk:Show()
        end
    end
    hideFrom(widgets.holePool, holes * 4 + 1)
    for _, imp in ipairs(run.imps or {}) do
        imps = imps + 1
        local glow = shadowTexture(widgets.impPool, imps * 2 - 1, addon.GamesTab.GLOW_TEXTURE, "ADD", 3)
        glow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3])
        place(glow, imp.x, imp.y, 18); glow:SetAlpha(0.8); glow:Show()
        local mote = shadowTexture(widgets.impPool, imps * 2, GRASS_DISC, "BLEND", 4)
        mote:SetVertexColor(0.85, 0.65, 1)
        place(mote, imp.x, imp.y, 6); mote:SetAlpha(1); mote:Show()
    end
    hideFrom(widgets.impPool, imps * 2 + 1)
    local counting = run.paths and run.paths.shadow == "void" and (run.items.shadow or 0) > 0
    local filled = counting and (run.voidKills or 0) or 0
    for index, pip in ipairs(widgets.voidPips) do
        pip:SetShown(counting)
        pip:SetAlpha(index <= filled and 1 or 0.25)
    end
end

-- a pooled glow or sparkle for the split paths' own shapes
---@param index integer
---@param sparkle boolean
---@param color number[]
---@param x number
---@param y number
---@param size number
---@param alpha number
local function pathMark(index, sparkle, color, x, y, size, alpha)
    local texture = widgets.pathPool[index]
    if not texture then
        texture = widgets.actors:CreateTexture(nil, "BORDER", nil, 3)
        pcall(texture.SetBlendMode, texture, "ADD")
        widgets.pathPool[index] = texture
    end
    if texture.sparkle ~= sparkle then
        texture.sparkle = sparkle
        texture:SetTexture(sparkle and addon.Animate.SPARKLE_TEXTURE or addon.GamesTab.GLOW_TEXTURE)
    end
    texture:SetVertexColor(color[1], color[2], color[3])
    place(texture, x, y, size)
    texture:SetAlpha(alpha)
    texture:Show()
    return texture
end

-- fields of the split paths (zero, ice blocks, whirlwinds), the endless 8, the beams and the friendly units
---@param run SurvivorRun
local function drawPaths(run)
    local Survivor, used, clock = addon.Survivor, 0, run.time or 0
    for _, field in ipairs(run.fields or {}) do
        local reach = Survivor.Motion.Reach(field)
        if field.key == "zero" then
            used = used + 1; pathMark(used, false, ICE_COLOR, 0, 0, reach * 2.2, 0.35)
        elseif field.key == "glacier" then
            used = used + 1; pathMark(used, false, ICE_COLOR, field.x, field.y, reach * 2.4, 0.8)
        elseif field.key == "wind" then
            used = used + 1
            local whirl = pathMark(used, true, WIND_COLOR, field.x, field.y, reach * 2, 0.7)
            pcall(whirl.SetRotation, whirl, clock * 9)
        end
    end
    if run.paths and run.paths.cleave == "infinite" and run.blade then   -- the blade running along the 8, a fading trail
        for trail = 0, 4 do
            local t = run.blade.phase - trail * 0.08
            local d = 1 + math.sin(t) ^ 2
            used = used + 1
            pathMark(used, true, { 0.85, 0.85, 0.95 }, run.blade.lobe * math.cos(t) / d, run.blade.lobe * math.sin(t) * math.cos(t) / d,
                run.blade.width * (1.6 - trail * 0.2), 1 - trail * 0.2)
        end
    end
    for _, beam in ipairs(run.beams or {}) do   -- a row of violet glows from the tower to the farthest monster
        for step = 1, 6 do
            used = used + 1
            pathMark(used, false, ARCANE_COLOR, beam.x * step / 6, beam.y * step / 6, Survivor.BEAM_WIDTH * 2.2,
                0.55 + 0.3 * math.sin(clock * 30 + step))
        end
    end
    for _, unit in ipairs(run.units or {}) do
        used = used + 1
        if unit.kind == "volcano" then
            pathMark(used, false, EMBER_COLOR, unit.x, unit.y, 22 * (0.9 + 0.1 * math.sin(clock * 8)), 0.9)
        elseif unit.kind == "ringbolt" then
            pathMark(used, true, Survivor.ITEM_BY_KEY.bolt.color, unit.x, unit.y, 12, 1)
        else
            local block = pathMark(used, true, Survivor.ITEM_BY_KEY.cleave.color, unit.x, unit.y, 18, 1)
            pcall(block.SetRotation, block, unit.angle)
        end
    end
    hideFrom(widgets.pathPool, used + 1)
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
    if run then addon.SurvivorMap.Ping(event, run) end
    local Survivor = addon.Survivor
    if event.kind == "blast" then
        local source = Survivor.ITEM_BY_KEY[event.weapon or ""] or Survivor.ELEMENT_BY_KEY[event.element or ""]
        local color = event.weapon == "imp" and SHADOW_COLOR or event.weapon == "retribution" and HOLY_COLOR
            or source and source.color or { 1, 0.8, 0.3 }
        blastRing(event.x, event.y, event.radius, color)
        if event.weapon ~= "fireball" then puff(event.x, event.y, color) end   -- strikes and quakes flash where they land
        if event.weapon == "phoenix" then
            Animate.Burst("survivorPhoenix", widgets.effects, widgets.towerAnchor, 0, 0, { count = 26, speed = 200, gravity = -60, size = 14,
                color = color })
        end
    elseif event.kind == "poisonjump" then   -- the poison leaps from a dead monster to the next one
        local to = event.points[2]
        zap(event.points, THORNS_COLORS.venom)
        puff(to[1], to[2], THORNS_COLORS.venom)
    elseif event.kind == "shieldspark" then   -- retribution: a thin gold spark back at the attacker
        zap(event.points, HOLY_COLOR)
    elseif event.kind == "shieldfull" then   -- bulwark: a short blue pulse when the shield is full again
        Animate.Ring("survivorShieldFull", widgets.effects, widgets.towerAnchor, TOWER_SIZE * 1.6, TOWER_SIZE * 2.4, { 0.55, 0.8, 1 }, 0.3)
    elseif event.kind == "shieldblock" then   -- bulwark: the breaking hit is blocked whole
        Animate.Ring("survivorShieldBlock", widgets.effects, widgets.towerAnchor, TOWER_SIZE * 1.6, TOWER_SIZE * 3, { 1, 1, 1 }, 0.35)
    elseif event.kind == "fieldend" and event.field == "void" then   -- the black hole collapses
        blastRing(event.x, event.y, event.radius * 0.5, SHADOW_COLOR)
        puff(event.x, event.y, SHADOW_COLOR)
    elseif event.kind == "tesla" or event.kind == "bite" or event.kind == "drag" then   -- segments: { x1, y1, x2, y2 } each
        local color = event.kind == "tesla" and STORM_COLOR or event.kind == "bite" and ICE_COLOR or WIND_COLOR
        for _, segment in ipairs(event.points or {}) do zap({ { segment[1], segment[2] }, { segment[3], segment[4] } }, color) end
    elseif event.kind == "surge" then   -- every monster struck at once: a spark on each
        for _, point in ipairs(event.points or {}) do puff(point[1], point[2], STORM_COLOR) end
        Animate.Ring("survivorSurge", widgets.effects, widgets.towerAnchor, 20, 160, STORM_COLOR, 0.35)
    elseif event.kind == "glacier" then
        blastRing(event.x, event.y, event.radius, ICE_COLOR)
    elseif event.kind == "wind" or event.kind == "banish" then
        puff(event.x, event.y, event.kind == "wind" and WIND_COLOR or HOLY_COLOR)
    elseif event.kind == "volcano" then
        blastRing(event.x, event.y, 18, EMBER_COLOR); puff(event.x, event.y, EMBER_COLOR)
    elseif event.kind == "knockout" then
        cleaveSwing(event.radius)
    elseif event.kind == "arcaneblast" then
        Animate.Ring("survivorArcaneBlast", widgets.effects, widgets.towerAnchor, 20, event.radius * 2.6, ARCANE_COLOR, 0.4)
    elseif event.kind == "retaliate" then
        Animate.Ring("survivorRetaliate", widgets.effects, widgets.towerAnchor, TOWER_SIZE * 1.6, TOWER_SIZE * 2.6, BLOOD_COLOR, 0.3)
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

------------------------------------------------------------------ pick menus

-- The pick menus (level-up, element, path) come from Survivor.View, generated from survivor/src/view: the same model
-- the web Play tab draws. BuildMenu says what is shown (title, cards, the text box lines, Back), MenuLayout where. This
-- part turns its text parts into words (Text and the text tables above) and its rects into frames.

-- The words of one text part of a menu (a title, a card name, a line of the text box). The per-level numbers ("levels")
-- belong to the web page only: they give "" here.
---@param part table
---@return string
local function partText(part)
    local kind = part.kind
    if kind == "key" then
        if not part.params then return Text[part.key] end
        local params = {}
        for name, param in pairs(part.params) do params[name] = partText(param) end
        return Format(Text[part.key], params)
    elseif kind == "ability" then
        local path = part.path and PATH_TEXT[part.path]
        return path and (ITEM_TEXT[part.key].name .. " - " .. path.name) or ITEM_TEXT[part.key].name
    elseif kind == "path" then
        return PATH_TEXT[part.key].name
    elseif kind == "element" then
        return ELEMENT_TEXT[part.key].name
    elseif kind == "about" then
        local path = part.path and PATH_TEXT[part.path]
        return path and path.description or ITEM_TEXT[part.key].description
    elseif kind == "elementOn" then
        return ELEMENT_TEXT[part.key][part.on or "description"]
    elseif kind == "group" then
        return GROUP_STYLE[part.group].name
    elseif kind == "raw" then
        return part.text
    end
    return ""
end
SurvivorArena.PartText = partText

-- The text box lines of a menu card: its lines in words and colours; a line without words is left out.
---@param card table a MenuView card
---@return { text: string, color: number[], wrap: boolean }[]
function SurvivorArena.CardLines(card)
    local lines = {}
    for _, line in ipairs(card.lines) do
        local words = {}
        for _, part in ipairs(line.parts) do words[#words + 1] = partText(part) end
        local text = table.concat(words)
        if text ~= "" then lines[#lines + 1] = { text = text, color = line.color, wrap = line.wrap } end
    end
    return lines
end

-- the menu of `run` in arena rects (MenuLayout for this arena), or nil while nothing is to pick
---@param run SurvivorRun
---@return table|nil view, table|nil layout
function SurvivorArena.Menu(run)
    local view = View.BuildMenu(run)
    if not view then return nil, nil end
    return view, View.MenuLayout(view, ARENA_WIDTH, ARENA_HEIGHT, HUD_ROWS_TOP)
end

-- places `region` on an arena rect (top counting down)
---@param region table
---@param rect table
local function placeOnArena(region, rect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end

-- The text box shows the lines of the card or orb under the mouse (`source.lines`), else stays empty; its edge takes
-- the card's rim colour.
---@param source table|nil
local function showText(source)
    local box = widgets.textBox
    if not box then return end
    local lines = source and source.lines
    box.lines = lines
    if not lines then
        box.text:SetText("")
        box.edge:SetColorTexture(1, 1, 1, 0.15)
        return
    end
    local shown = {}
    for index, line in ipairs(lines) do
        local color = line.color
        shown[index] = ("|cff%02x%02x%02x%s|r"):format(math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
            math.floor(color[3] * 255 + 0.5), line.text)
    end
    box.text:SetText(table.concat(shown, "\n"))
    local rim = source.rimColor or { 1, 1, 1 }
    box.edge:SetColorTexture(rim[1], rim[2], rim[3], 0.8)
end

local paintBomb   -- the bomb button hides while a menu is open (below, with the controls)

local function hideOrbs()
    for _, orb in ipairs(widgets.orbs or {}) do orb:Hide() end
    if widgets.orbLayer then widgets.orbLayer:SetScript("OnUpdate", nil) end
end

local function hideCards()
    hideOrbs()
    for _, card in ipairs(widgets.cards) do card:Hide() end
    if widgets.backButton then widgets.backButton:Hide() end
    if widgets.mapButton then widgets.mapButton:Hide() end
    addon.SurvivorMap.Hide()
    if widgets.textBox then showText(nil); widgets.textBox:Hide() end
    widgets.cardTitle:Hide()
    widgets.menu, widgets.menuLayout, widgets.hudHidden = nil, nil, false
    if paintBomb then paintBomb() end
end

-- The element menu's first step in arena rectangles: one round orb per element centred in a row and the name line under
-- each (shown on hover). The title, Back and the text box are MenuLayout's.
---@param count integer orbs shown, 1..ELEMENT_OFFER
---@return { orbs: table[], labels: table[] }
function SurvivorArena.OrbLayout(count)
    local total = count * ORB_SIZE + math.max(0, count - 1) * ORB_GAP
    local left = math.floor((ARENA_WIDTH - total) / 2)
    local layout = { orbs = {}, labels = {} }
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
---@param view table the MenuView (its cards are the elements)
local function showOrbs(view)
    for _, card in ipairs(widgets.cards) do card:Hide() end
    local count = math.min(#view.cards, #widgets.orbs)
    local layout = SurvivorArena.OrbLayout(count)
    for index, orb in ipairs(widgets.orbs) do
        local card = view.cards[index]
        if card and index <= count then
            local color = card.rim
            addon.UIHelpers.SetTextureOr(orb.icon, card.icon.wow, color)
            orb.rim:SetColorTexture(color[1], color[2], color[3], 1)
            orb.glow:SetVertexColor(color[1], color[2], color[3], 1)
            orb.label:SetText(partText(card.name))
            orb.label:SetTextColor(color[1], color[2], color[3])
            orb.lines, orb.rimColor = SurvivorArena.CardLines(card), color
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
end

-- One card face from its MenuView card: the rim in its colour, the name on top, the icon (with the ring of a target or
-- path card), the level pips (filled up to the level the card leads to) and the text box lines for hover.
---@param card table card button
---@param model table MenuView card
---@param face table MenuLayout face rects (card coordinates)
---@param rect table the card's arena rect
local function paintCard(card, model, face, rect)
    local width, height = rect.right - rect.left, rect.bottom - rect.top
    card:SetSize(width, height)
    local rim = model.rim
    card.edge:SetColorTexture(rim[1], rim[2], rim[3], 0.9)
    local function place(region, area, inset)
        inset = inset or 0
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", card, "TOPLEFT", area.left - inset, -(area.top - inset))
        region:SetSize(area.right - area.left + 2 * inset, area.bottom - area.top + 2 * inset)
    end
    place(card.icon, face.icon)
    addon.UIHelpers.SetTextureOr(card.icon, model.icon.wow, rim)
    place(card.ring, face.icon, 2)
    card.ring:SetShown(model.ring ~= nil)
    if model.ring then card.ring:SetColorTexture(model.ring[1], model.ring[2], model.ring[3], 1) end
    place(card.nameText, face.name)
    -- a long name shrinks to fit the card before it is cut with "..."
    local name = partText(model.name)
    local fitText = addon.UI.Widgets.FitText
    if fitText then fitText(card.nameText, name, 0.7) else card.nameText:SetText(name) end
    -- the pips: one per level the ability can reach, centred in the pip row
    local count = math.min(model.maximum, #card.pips)
    local pips = face.pips
    local pipWidth = math.min(6, math.floor((pips.right - pips.left - (count - 1) * 2) / math.max(1, count)))
    local left = pips.left + math.floor((pips.right - pips.left - (count * pipWidth + (count - 1) * 2)) / 2)
    for index, pip in ipairs(card.pips) do
        if index <= count then
            pip:ClearAllPoints()
            pip:SetPoint("TOPLEFT", card, "TOPLEFT", left + (index - 1) * (pipWidth + 2), -pips.top)
            pip:SetSize(pipWidth, pips.bottom - pips.top)
            if index <= model.level then pip:SetColorTexture(1, 0.82, 0.2, 1) else pip:SetColorTexture(1, 1, 1, 0.18) end
            pip:Show()
        else
            pip:Hide()
        end
    end
    card.lines, card.rimColor, card.key = SurvivorArena.CardLines(model), rim, model.key
end

-- The menu the run waits on: title, Back, the text box, then the orbs (element step) or a card per choice. The cards
-- of the path menu's first step rise out of the tower one after another; its path cards fly out of the picked ability
-- along golden fork lines.
---@param run SurvivorRun
local function showCards(run)
    local view, layout = SurvivorArena.Menu(run)
    if not view then hideCards() return end
    widgets.menu, widgets.menuLayout = view, layout
    placeOnArena(widgets.cardTitle, layout.title)
    widgets.cardTitle:SetText(partText(view.title))
    widgets.cardTitle:Show()
    addon.Animate.FadeIn(widgets.cardTitle, 0.2)
    local back = widgets.backButton
    if layout.back then back:ClearAllPoints(); back:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", layout.back.left, -layout.back.top) end
    back:SetShown(layout.back ~= nil)
    widgets.mapButton:ClearAllPoints()
    widgets.mapButton:SetPoint("TOPLEFT", widgets.arena, "TOPLEFT", layout.map.left, -layout.map.top)
    widgets.mapButton:Show()
    if addon.SurvivorMap.IsShown() then addon.SurvivorMap.Refresh(run) end
    placeOnArena(widgets.textBox, layout.text)
    widgets.textBox:Show()
    showText(nil)
    -- two rows of cards reach over the HUD's ability rows: those hide while the menu is open; the timer's place is the
    -- title row's (the run is paused anyway)
    widgets.hudHidden = layout.hideHud
    for _, slots in pairs(widgets.itemSlots) do
        for _, slot in ipairs(slots) do if layout.hideHud then slot:Hide() end end
    end
    widgets.timerText:Hide()
    paintBomb()
    if view.kind == "element" then showOrbs(view) return end
    hideOrbs()
    local from = view.kind == "path" and widgets.pathFrom or nil
    for index, card in ipairs(widgets.cards) do
        local model, rect = view.cards[index], layout.cards[index]
        if model and rect then
            paintCard(card, model, layout.face, rect)
            local width, height = rect.right - rect.left, rect.bottom - rect.top
            if view.kind == "pathAbility" then   -- the owned abilities rise out of the tower
                dealIn("card" .. index, card, (ARENA_WIDTH - width) / 2, (ARENA_HEIGHT - height) / 2, rect.left, rect.top,
                    (index - 1) * DEAL_STAGGER)
            elseif from then                      -- a path card flies out of the picked ability
                dealIn("card" .. index, card, (from.left + from.right - width) / 2, (from.top + from.bottom - height) / 2,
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
    if from then drawFork(from, layout.cards) end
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

-- The bomb button: shown during a run while I own a bomb and no menu is open; greyed out with the reason when it cannot
-- be used.
function paintBomb()
    local button = widgets.bombButton
    if not button then return end
    local run = SurvivorArena.state.run
    local Items = addon.Items
    button:SetShown(run ~= nil and run.choices == nil and Items.Count("bomb") > 0)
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
        drawZones(run); drawShadow(run); drawPaths(run); drawEnemies(run); drawProjectiles(run); drawHud(run)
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
    local menu, layout = widgets.menu, widgets.menuLayout
    local picked = menu and menu.kind == "pathAbility" and layout.cards[index] or nil
    if not addon.Survivor.Choose(run, index) then return end
    widgets.pathFrom = picked
    addon.SurvivorMap.Hide()   -- a pick closes the relation map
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

-- OnEnter of a HUD slot: its tooltipLines (the first line is the title)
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

-- A menu card: a plate with a rim (the card's colour), the name, the icon with an optional ring, and the level pips;
-- paintCard places them for the open layout. Hover fills the arena's text box.
---@param parent table
---@param index integer
---@return table card button
local function buildCard(parent, index)
    local Widgets = addon.UI.Widgets
    local card = CreateFrame("Button", nil, parent)
    card:EnableMouse(true)
    local plate = card:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(0.06, 0.05, 0.03, 0.92)
    local edge = card:CreateTexture(nil, "BACKGROUND", nil, -1)
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1); edge:SetColorTexture(0.85, 0.66, 0.2, 0.9)
    card.edge = edge
    local highlight = card:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(); highlight:SetColorTexture(1, 0.85, 0.3, 0.15)
    card.ring = card:CreateTexture(nil, "BORDER")
    card.ring:Hide()
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.nameText = Widgets.CreateFontString(card, "GameFontNormalSmall", "CENTER")
    card.nameText:SetWordWrap(false)
    card.pips = {}
    for pip = 1, MAXIMUM_PIPS do card.pips[pip] = card:CreateTexture(nil, "ARTWORK") end
    card:SetScript("OnClick", function() SurvivorArena.Choose(index) end)
    card:SetScript("OnEnter", function(self) showText(self) end)
    card:SetScript("OnLeave", function() showText(nil) end)
    card:Hide()
    return card
end

-- An element orb of the element menu: a fixed button over the orb's place (the hit rect does not move); the drawn orb
-- (glow, ring, round icon) is its body, placed every frame by updateOrbs; the name under it shows on hover, its text in
-- the arena's text box.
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
    orb:SetScript("OnEnter", function(self) self.hoverTarget = 1; showText(self) end)
    orb:SetScript("OnLeave", function(self) self.hoverTarget = 0; showText(nil) end)
    orb:Hide()
    return orb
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
    widgets.voidPips = {}
    for index = 1, addon.Survivor.VOID_KILLS do
        local angle = math.pi / 2 - (index - 1) / addon.Survivor.VOID_KILLS * 2 * math.pi
        local pip = towerLayer:CreateTexture(nil, "OVERLAY", nil, 6)
        pip:SetTexture(GRASS_DISC); pip:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3])
        pip:SetSize(4, 4)
        pip:SetPoint("CENTER", arena, "CENTER", math.cos(angle) * TOWER_SIZE * 0.4, math.sin(angle) * TOWER_SIZE * 0.4)
        pip:Hide()
        widgets.voidPips[index] = pip
    end
    widgets.thornsAura = towerLayer:CreateTexture(nil, "BACKGROUND", nil, 3)
    widgets.thornsAura:SetSize(TOWER_SIZE * 1.9, TOWER_SIZE * 1.9); widgets.thornsAura:SetPoint("CENTER", arena, "CENTER", 0, 0)
    widgets.thornsAura:SetTexture(addon.Animate.SPARKLE_TEXTURE)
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
    widgets.vinePool = {}
    widgets.holePool, widgets.impPool = {}, {}
    widgets.pathPool = {}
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

    -- the pick menus (above the effects so they can be clicked): title, Back, the text box, the cards; placed per menu
    local cardLayer = CreateFrame("Frame", nil, panel)
    cardLayer:SetAllPoints(arena); cardLayer:SetFrameLevel(addon.UIHelpers.FrameLevel(effects) + 3)
    widgets.cardTitle = Widgets.CreateFontString(cardLayer, "GameFontNormal", "CENTER")
    widgets.cardTitle:SetWordWrap(false)
    widgets.cardTitle:SetText(Text["Level up! Pick an item"]); widgets.cardTitle:Hide()
    local textBox = CreateFrame("Frame", nil, cardLayer)
    textBox.edge = textBox:CreateTexture(nil, "BACKGROUND", nil, -1)
    textBox.edge:SetPoint("TOPLEFT", -1, 1); textBox.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    local textPlate = textBox:CreateTexture(nil, "BACKGROUND")
    textPlate:SetAllPoints(); textPlate:SetColorTexture(0.06, 0.05, 0.03, 0.9)
    textBox.text = Widgets.CreateFontString(textBox, "GameFontHighlightSmall", "LEFT")
    textBox.text:SetPoint("TOPLEFT", 5, -4); textBox.text:SetPoint("BOTTOMRIGHT", -5, 4)
    textBox.text:SetJustifyV("TOP"); textBox.text:SetWordWrap(true)
    textBox:Hide()
    widgets.textBox = textBox
    widgets.cards = {}
    for index = 1, MENU_CARDS do widgets.cards[index] = buildCard(cardLayer, index) end
    local backRect = View.MenuLayout({ kind = "path", back = true, cards = {}, title = { kind = "raw", text = "" } },
        ARENA_WIDTH, ARENA_HEIGHT, HUD_ROWS_TOP).back
    widgets.backButton = Widgets.CreateIconButton(cardLayer, "back", backRect.right - backRect.left, Text["Back"],
        function() SurvivorArena.Back() end)
    widgets.backButton:Hide()
    -- the relation map's button (top right of every menu) and the map itself, over the arena
    widgets.mapButton = Widgets.CreateIconButton(cardLayer, "map", backRect.right - backRect.left, Text["Who affects what"],
        function() addon.SurvivorMap.Toggle(SurvivorArena.state.run) end)
    widgets.mapButton:Hide()
    addon.SurvivorMap.Build(panel, arena)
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
