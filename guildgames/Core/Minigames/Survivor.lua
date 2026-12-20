-- GENERATED from guildgames/survivor (TypeScript): do not edit. Change src/rules/*.ts, then run
-- `npm run build` in guildgames/survivor. checksum 9e18a82c source 3a763572
--
-- Survivor (third game): the whole simulation (rules only), so it runs and is balanced offline, in the addon and in
-- the web page. UI/SurvivorArena.lua draws a run; Core/Minigames/SurvivorBetting.lua books its stake.
local addonName, addon = ...
local ____modules = {}
local ____moduleCache = {}
local ____originalRequire = nil
local function require(file, ...)
    if ____moduleCache[file] then
        return ____moduleCache[file].value
    end
    if ____modules[file] then
        local module = ____modules[file]
        local value = nil
        if (select("#", ...) > 0) then value = module(...) else value = module(file) end
        ____moduleCache[file] = { value = value }
        return value
    else
        if ____originalRequire then
            return ____originalRequire(file)
        else
            error("module '" .. file .. "' not found")
        end
    end
end
____modules = {
["lualib_bundle"] = function(...) 
local function __TS__ArraySort(self, compareFn)
    if compareFn ~= nil then
        table.sort(
            self,
            function(a, b) return compareFn(nil, a, b) < 0 end
        )
    else
        table.sort(self)
    end
    return self
end

local function __TS__CountVarargs(...)
    return select("#", ...)
end

local function __TS__ArraySplice(self, ...)
    local args = {...}
    local len = #self
    local actualArgumentCount = __TS__CountVarargs(...)
    local start = args[1]
    local deleteCount = args[2]
    if start < 0 then
        start = len + start
        if start < 0 then
            start = 0
        end
    elseif start > len then
        start = len
    end
    local itemCount = actualArgumentCount - 2
    if itemCount < 0 then
        itemCount = 0
    end
    local actualDeleteCount
    if actualArgumentCount == 0 then
        actualDeleteCount = 0
    elseif actualArgumentCount == 1 then
        actualDeleteCount = len - start
    else
        actualDeleteCount = deleteCount or 0
        if actualDeleteCount < 0 then
            actualDeleteCount = 0
        end
        if actualDeleteCount > len - start then
            actualDeleteCount = len - start
        end
    end
    local out = {}
    for k = 1, actualDeleteCount do
        local from = start + k
        if self[from] ~= nil then
            out[k] = self[from]
        end
    end
    if itemCount < actualDeleteCount then
        for k = start + 1, len - actualDeleteCount do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
        for k = len - actualDeleteCount + itemCount + 1, len do
            self[k] = nil
        end
    elseif itemCount > actualDeleteCount then
        for k = len - actualDeleteCount, start + 1, -1 do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
    end
    local j = start + 1
    for i = 3, actualArgumentCount do
        self[j] = args[i]
        j = j + 1
    end
    for k = #self, len - actualDeleteCount + itemCount + 1, -1 do
        self[k] = nil
    end
    return out
end

return {
  __TS__ArraySort = __TS__ArraySort,
  __TS__ArraySplice = __TS__ArraySplice
}
 end,
["rules.types"] = function(...) 
local ____exports = {}
return ____exports
 end,
["rules.data"] = function(...) 
local ____exports = {}
____exports.Survivor = {}
____exports.Survivor.STEP = 1 / 30
____exports.Survivor.HALF_WIDTH = 145
____exports.Survivor.HALF_HEIGHT = 100
____exports.Survivor.TOWER_RADIUS = 14
____exports.Survivor.BASE_HP = 100
____exports.Survivor.MAXIMUM_ENEMIES = 120
____exports.Survivor.MAXIMUM_BACKLOG = 1000
____exports.Survivor.MILESTONE_SECONDS = 60
____exports.Survivor.PAYOUT_FROM = 60
____exports.Survivor.PAYOUT_FIRST = 105
____exports.Survivor.PAYOUT_STEP = 5
____exports.Survivor.MAXIMUM_PERCENT = 150
____exports.Survivor.MAXIMUM_SECONDS = ____exports.Survivor.PAYOUT_FROM + 60 * (____exports.Survivor.MAXIMUM_PERCENT - ____exports.Survivor.PAYOUT_FIRST) / ____exports.Survivor.PAYOUT_STEP
____exports.Survivor.ENEMIES = {{
    key = "spider",
    hp = 9,
    speed = 24,
    damage = 6,
    radius = 7,
    xp = 1,
    from = 0,
    weight = 6,
    icon = "Interface\\Icons\\Ability_Hunter_Pet_Spider",
    color = {0.5, 0.35, 0.6}
}, {
    key = "wolf",
    hp = 6,
    speed = 46,
    damage = 4,
    radius = 7,
    xp = 1,
    from = 25,
    weight = 4,
    icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
    color = {0.6, 0.6, 0.65}
}, {
    key = "bear",
    hp = 45,
    speed = 14,
    damage = 14,
    radius = 10,
    xp = 4,
    from = 40,
    weight = 2,
    icon = "Interface\\Icons\\Ability_Hunter_Pet_Bear",
    color = {0.55, 0.35, 0.2}
}}
____exports.Survivor.ENEMY_BY_KEY = {}
for ____, kind in ipairs(____exports.Survivor.ENEMIES) do
    ____exports.Survivor.ENEMY_BY_KEY[kind.key] = kind
end
local PROJECTILES = {
    "bolt",
    "arcane",
    "shadow",
    "arrows",
    "fireball",
    "icelance",
    "knives",
    "axe"
}
local RANGED = {"lightning", "smite", "starfall"}
for ____, key in ipairs(PROJECTILES) do
    RANGED[#RANGED + 1] = key
end
local AREAS = {
    "cleave",
    "nova",
    "fireball",
    "smite",
    "starfall",
    "thorns",
    "bramble",
    "frostaura",
    "revenge",
    "retribution"
}
local ATTACKS = {
    "bolt",
    "cleave",
    "nova",
    "arcane",
    "shadow",
    "arrows",
    "lightning",
    "fireball",
    "icelance",
    "smite",
    "knives",
    "axe",
    "starfall"
}
local DAMAGING = {"thorns", "deflect", "revenge", "retribution"}
for ____, key in ipairs(ATTACKS) do
    DAMAGING[#DAMAGING + 1] = key
end
local HASTENED = {"barrier", "revenge"}
for ____, key in ipairs(ATTACKS) do
    HASTENED[#HASTENED + 1] = key
end
____exports.Survivor.ITEMS = {
    {
        key = "bolt",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
        color = {1, 0.6, 0.2}
    },
    {
        key = "cleave",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_Warrior_Cleave",
        color = {0.8, 0.8, 0.9}
    },
    {
        key = "nova",
        kind = "active",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Frost_FrostNova",
        color = {0.4, 0.7, 1}
    },
    {
        key = "arcane",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_StarFall",
        color = {0.85, 0.45, 1}
    },
    {
        key = "shadow",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt",
        color = {0.6, 0.25, 0.85}
    },
    {
        key = "arrows",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_UpgradeMoonGlaive",
        color = {0.85, 0.8, 0.55}
    },
    {
        key = "lightning",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_ChainLightning",
        color = {0.55, 0.8, 1}
    },
    {
        key = "fireball",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Fire_FlameBolt",
        color = {1, 0.4, 0.1},
        paths = {"napalm", "flamesnake"}
    },
    {
        key = "icelance",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Frost_FrostBolt02",
        color = {0.6, 0.9, 1}
    },
    {
        key = "smite",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Holy_HolySmite",
        color = {1, 0.95, 0.6}
    },
    {
        key = "knives",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\INV_ThrowingKnife_02",
        color = {0.8, 0.85, 0.8}
    },
    {
        key = "axe",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\INV_ThrowingAxe_01",
        color = {0.75, 0.55, 0.35}
    },
    {
        key = "starfall",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Arcane_StarFire",
        color = {0.7, 0.6, 1}
    },
    {
        key = "might",
        kind = "upgrade",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_Strength",
        color = {1, 0.3, 0.3},
        requires = DAMAGING
    },
    {
        key = "haste",
        kind = "upgrade",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_Invisibilty",
        color = {1, 1, 0.4},
        requires = HASTENED
    },
    {
        key = "volley",
        kind = "upgrade",
        maximum = 2,
        icon = "Interface\\Icons\\Ability_Marksmanship",
        color = {1, 0.85, 0.4},
        requires = RANGED
    },
    {
        key = "pierce",
        kind = "upgrade",
        maximum = 3,
        icon = "Interface\\Icons\\Ability_ImpalingBolt",
        color = {0.85, 0.85, 1},
        requires = PROJECTILES
    },
    {
        key = "reach",
        kind = "upgrade",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Nature_WispSplode",
        color = {0.6, 0.6, 1},
        requires = AREAS
    },
    {
        key = "venom",
        kind = "upgrade",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_Creature_Poison_02",
        color = {0.45, 0.9, 0.3},
        requires = {"thorns", "deflect"}
    },
    {
        key = "bramble",
        kind = "upgrade",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Nature_StrangleVines",
        color = {0.4, 0.65, 0.25},
        requires = {"thorns"}
    },
    {
        key = "siphon",
        kind = "upgrade",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Shadow_DeathPact",
        color = {0.75, 0.3, 0.55},
        requires = {"thorns", "deflect"}
    },
    {
        key = "bulwark",
        kind = "upgrade",
        maximum = 4,
        icon = "Interface\\Icons\\Ability_Warrior_ShieldWall",
        color = {0.55, 0.75, 1},
        requires = {"barrier"}
    },
    {
        key = "retribution",
        kind = "upgrade",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",
        color = {1, 0.9, 0.45},
        requires = {"barrier"}
    },
    {
        key = "overgrowth",
        kind = "upgrade",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Nature_Tranquility",
        color = {0.35, 0.95, 0.45},
        requires = {"regen", "leech", "siphon", "undying"}
    },
    {
        key = "armor",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\INV_Shield_06",
        color = {0.7, 0.7, 0.7}
    },
    {
        key = "vitality",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Holy_Heal",
        color = {0.3, 1, 0.4},
        paths = {"heartwood", "colossus"}
    },
    {
        key = "regen",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_Rejuvenation",
        color = {0.3, 0.9, 0.6}
    },
    {
        key = "thorns",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_Thorns",
        color = {0.5, 0.8, 0.3}
    },
    {
        key = "deflect",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_Parry",
        color = {0.9, 0.9, 0.6}
    },
    {
        key = "barrier",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
        color = {0.4, 0.7, 1}
    },
    {
        key = "leech",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Shadow_LifeDrain02",
        color = {0.8, 0.2, 0.3}
    },
    {
        key = "revenge",
        kind = "passive",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_Warrior_Revenge",
        color = {1, 0.45, 0.3}
    },
    {
        key = "laststand",
        kind = "passive",
        maximum = 3,
        icon = "Interface\\Icons\\Spell_Holy_AshesToAshes",
        color = {1, 0.7, 0.35}
    },
    {
        key = "frostaura",
        kind = "passive",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Frost_FrostArmor02",
        color = {0.6, 0.85, 1}
    },
    {
        key = "undying",
        kind = "passive",
        maximum = 3,
        icon = "Interface\\Icons\\Spell_Holy_Resurrection",
        color = {1, 0.85, 0.3},
        paths = {"phoenix", "eternal"}
    }
}
____exports.Survivor.MAXIMUM = {active = 5, upgrade = 5, passive = 5}
____exports.Survivor.GROUPS = {"active", "passive", "upgrade"}
____exports.Survivor.GROUP_ICONS = {active = "Interface\\Icons\\INV_Sword_04", upgrade = "Interface\\Icons\\Ability_Warrior_BattleShout", passive = "Interface\\Icons\\Spell_Holy_WordFortitude"}
____exports.Survivor.OFFER_SIZE = 5
____exports.Survivor.HEAL_AMOUNT = 25
____exports.Survivor.ITEM_BY_KEY = {}
____exports.Survivor.ICONS = {}
____exports.Survivor.WEAPON_KEYS = {}
for ____, item in ipairs(____exports.Survivor.ITEMS) do
    ____exports.Survivor.ITEM_BY_KEY[item.key] = item
    ____exports.Survivor.ICONS[#____exports.Survivor.ICONS + 1] = item.icon
    if item.kind == "active" then
        ____exports.Survivor.WEAPON_KEYS[#____exports.Survivor.WEAPON_KEYS + 1] = item.key
    end
end
____exports.Survivor.PATHS = {}
____exports.Survivor.PATH_BY_KEY = {}
for ____, item in ipairs(____exports.Survivor.ITEMS) do
    for ____, key in ipairs(item.paths or ({})) do
        local path = {key = key, of = item.key}
        ____exports.Survivor.PATHS[#____exports.Survivor.PATHS + 1] = path
        ____exports.Survivor.PATH_BY_KEY[key] = path
    end
end
____exports.Survivor.HEAL = {
    key = "heal",
    kind = "heal",
    maximum = 0,
    icon = "Interface\\Icons\\Spell_Holy_FlashHeal",
    color = {0.4, 1, 0.5}
}
____exports.Survivor.ICONS[#____exports.Survivor.ICONS + 1] = ____exports.Survivor.HEAL.icon
for ____, kind in ipairs(____exports.Survivor.ENEMIES) do
    ____exports.Survivor.ICONS[#____exports.Survivor.ICONS + 1] = kind.icon
end
____exports.Survivor.TOWER_ICON = "Interface\\Icons\\Spell_Holy_DivineIntervention"
____exports.Survivor.ICONS[#____exports.Survivor.ICONS + 1] = ____exports.Survivor.TOWER_ICON
for ____, group in ipairs(____exports.Survivor.GROUPS) do
    ____exports.Survivor.ICONS[#____exports.Survivor.ICONS + 1] = ____exports.Survivor.GROUP_ICONS[group]
end
local ranged = {
    bolt = {
        fire = "projectile",
        aim = "nearest",
        speed = 240,
        life = 0.9,
        radius = 6,
        size = 14,
        stats = function(level) return {
            damage = 10 + 3 * (level - 1),
            cooldown = 0.8 * 0.9 ^ (level - 1),
            count = 1 + math.floor(level / 2)
        } end
    },
    arcane = {
        fire = "projectile",
        aim = "spread",
        spread = 1.2,
        speed = 150,
        life = 1.8,
        radius = 6,
        size = 11,
        homing = 6,
        stats = function(level) return {
            damage = 4 + 2 * (level - 1),
            cooldown = 1.6 * 0.92 ^ (level - 1),
            count = 2 + math.floor(level / 2)
        } end
    },
    shadow = {
        fire = "projectile",
        aim = "nearest",
        speed = 120,
        life = 2.2,
        radius = 9,
        size = 20,
        stats = function(level) return {
            damage = 14 + 6 * (level - 1),
            cooldown = 2.4 * 0.9 ^ (level - 1),
            count = 1,
            pierce = 2 + math.floor(level / 2)
        } end
    },
    arrows = {
        fire = "projectile",
        aim = "spread",
        spread = 0.6,
        speed = 280,
        life = 0.8,
        radius = 5,
        size = 9,
        stats = function(level) return {damage = 5 + 2 * (level - 1), cooldown = 1.3 * 0.92 ^ (level - 1), count = 2 + level} end
    },
    lightning = {
        fire = "chain",
        jump = 60,
        stats = function(level) return {damage = 7 + 3 * (level - 1), cooldown = 2 * 0.92 ^ (level - 1), count = 2 + level} end
    },
    fireball = {
        fire = "projectile",
        aim = "nearest",
        speed = 170,
        life = 1.4,
        radius = 7,
        size = 17,
        stats = function(level) return {
            damage = 8 + 4 * (level - 1),
            cooldown = 2.2 * 0.9 ^ (level - 1),
            count = 1 + math.floor((level - 1) / 2),
            splash = 30 + 4 * level
        } end
    },
    icelance = {
        fire = "projectile",
        aim = "nearest",
        speed = 260,
        life = 1,
        radius = 5,
        size = 12,
        slow = 1.5,
        stats = function(level) return {
            damage = 6 + 3 * (level - 1),
            cooldown = 1.4 * 0.92 ^ (level - 1),
            count = 1 + math.floor(level / 3),
            pierce = 1 + math.floor(level / 2)
        } end
    },
    smite = {
        fire = "strike",
        stats = function(level) return {
            damage = 10 + 5 * (level - 1),
            cooldown = 2 * 0.92 ^ (level - 1),
            count = 1 + math.floor(level / 2),
            radius = 22 + 3 * level
        } end
    },
    knives = {
        fire = "projectile",
        aim = "spiral",
        step = 0.7,
        speed = 230,
        life = 0.8,
        radius = 5,
        size = 9,
        stats = function(level) return {
            damage = 5 + 2 * (level - 1),
            cooldown = 0.5 * 0.92 ^ (level - 1),
            count = 1 + math.floor(level / 2)
        } end
    },
    axe = {
        fire = "projectile",
        aim = "nearest",
        speed = 210,
        life = 2,
        radius = 8,
        size = 16,
        boomerang = 260,
        stats = function(level) return {
            damage = 8 + 4 * (level - 1),
            cooldown = 2 * 0.92 ^ (level - 1),
            count = 1 + math.floor((level - 1) / 2),
            pierce = 99
        } end
    },
    starfall = {
        fire = "strike",
        stats = function(level) return {damage = 6 + 3 * (level - 1), cooldown = 3.2 * 0.92 ^ (level - 1), count = 2 + level, radius = 18} end
    }
}
____exports.Survivor.RANGED = ranged
____exports.Survivor.BARRIER_PAUSE = 3
____exports.Survivor.BARRIER_REFILL = 20
____exports.Survivor.VENOM_SECONDS = 3
____exports.Survivor.RETRIBUTION_RADIUS = 55
____exports.Survivor.REVENGE_THRESHOLD = 30
____exports.Survivor.REVENGE_RADIUS = 60
____exports.Survivor.REVENGE_COOLDOWN = 1
____exports.Survivor.LASTSTAND_HEALTH = 0.4
____exports.Survivor.UNDYING_SECONDS = {2, 2.5, 3}
____exports.Survivor.UNDYING_HEALTH = {0.2, 0.35, 0.5}
____exports.Survivor.VITALITY_HP = 25
____exports.Survivor.VITALITY_GROWTH = 1
____exports.Survivor.HEARTWOOD_HP = 0
____exports.Survivor.HEARTWOOD_GROWTH = 1.5
____exports.Survivor.COLOSSUS_HEALTH = 0.5
____exports.Survivor.COLOSSUS_DAMAGE = 0.1
____exports.Survivor.BRAMBLE_STEP = 10
____exports.Survivor.BRAMBLE_ROOT = 0.3
____exports.Survivor.PHOENIX_RADIUS = 70
____exports.Survivor.PHOENIX_PUSH = 40
____exports.Survivor.PHOENIX_SHARE = 0.4
____exports.Survivor.ETERNAL_SECONDS = {180, 150, 120}
____exports.Survivor.ETERNAL_HEALTH = 0.5
____exports.Survivor.NAPALM_SPLASH = 0.6
____exports.Survivor.NAPALM_SECONDS = 3
____exports.Survivor.NAPALM_SHARE = 0.3
____exports.Survivor.NAPALM_PATCHES = 3
____exports.Survivor.FLAMESNAKE_SHARE = 0.7
____exports.Survivor.FLAMESNAKE_COOLDOWN = 1.2
____exports.Survivor.FLAMESNAKE_SPEED = 200
____exports.Survivor.FLAMESNAKE_SWAY = 18
____exports.Survivor.FLAMESNAKE_WAVE = 60
____exports.Survivor.FLAMESNAKE_WIDTH = 8
____exports.Survivor.FLAMESNAKE_SEGMENT = 12
____exports.Survivor.FLAMESNAKE_SEGMENTS = 40
____exports.Survivor.FLAMESNAKE_SECONDS = 1
____exports.Survivor.FLAMESNAKE_TRAIL_SHARE = 0.2
____exports.Survivor.GROUND_TICK = 0.5
____exports.Survivor.NOVA_SLOW_SECONDS = 2
____exports.Survivor.NOVA_SLOW_FACTOR = 0.45
____exports.Survivor.CLEAVE_KNOCKBACK = 10
____exports.Survivor.PROMPT_FIRST = 5
____exports.Survivor.PROMPT_EVERY = 4
____exports.Survivor.PROMPT_ORDER = {"element", "path"}
____exports.Survivor.ELEMENT_OFFER = 3
____exports.Survivor.ELEMENT_BANK = 1
____exports.Survivor.ELEMENT_PASSIVES = {"thorns", "deflect", "revenge"}
____exports.Survivor.ELEMENTS = {
    {key = "fire", icon = "Interface\\Icons\\Spell_Fire_Fire", color = {1, 0.35, 0.16}, natives = {fireball = true}},
    {key = "frost", icon = "Interface\\Icons\\Spell_Frost_FrostShock", color = {0.49, 0.78, 1}, natives = {icelance = true}},
    {key = "storm", icon = "Interface\\Icons\\Spell_Nature_Lightning", color = {0.66, 0.55, 1}, natives = {lightning = true}},
    {key = "shadow", icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", color = {0.69, 0.31, 0.85}, natives = {}},
    {key = "earth", icon = "Interface\\Icons\\Spell_Nature_EarthBindTotem", color = {0.73, 0.54, 0.32}, natives = {}},
    {key = "arcane", icon = "Interface\\Icons\\Spell_Holy_MagicalSentry", color = {1, 0.48, 0.85}, natives = {}}
}
____exports.Survivor.ELEMENT_BY_KEY = {}
for ____, element in ipairs(____exports.Survivor.ELEMENTS) do
    ____exports.Survivor.ELEMENT_BY_KEY[element.key] = element
    ____exports.Survivor.ICONS[#____exports.Survivor.ICONS + 1] = element.icon
end
____exports.Survivor.ELEMENT_TARGET_KEYS = {}
for ____, key in ipairs(____exports.Survivor.WEAPON_KEYS) do
    ____exports.Survivor.ELEMENT_TARGET_KEYS[#____exports.Survivor.ELEMENT_TARGET_KEYS + 1] = key
end
for ____, key in ipairs(____exports.Survivor.ELEMENT_PASSIVES) do
    ____exports.Survivor.ELEMENT_TARGET_KEYS[#____exports.Survivor.ELEMENT_TARGET_KEYS + 1] = key
end
____exports.Survivor.ELEMENT_EFFECTS = {
    fire = {attack = 0.3, thorns = 0.5, deflect = 0.5, revenge = 0.3},
    frost = {attack = 1, thorns = 0.2, deflect = 1, revenge = 1.5},
    storm = {attack = 0.4, thorns = 0.4, deflect = 0.4, revenge = 0.4},
    shadow = {attack = 0.005, thorns = 0.03, deflect = 0.05, revenge = 0.05},
    earth = {attack = 0.25, thorns = 1, deflect = 0.25, revenge = 1.25}
}
____exports.Survivor.BURN_SECONDS = 3
____exports.Survivor.THORNS_BURN_SECONDS = 2
____exports.Survivor.ARC_JUMP = 50
____exports.Survivor.THORNS_ARC_JUMP = 60
____exports.Survivor.ARC_REVENGE = 2
____exports.Survivor.QUAKE_RADIUS = 25
____exports.Survivor.QUAKE_PUSH = 6
____exports.Survivor.CHILL_FACTOR = 0.7
____exports.Survivor.SLOW_FLOOR = 0.4
____exports.Survivor.ARCANE_HOMING = 3
____exports.Survivor.ARCANE_REACH = 1.1
____exports.Survivor.FRENZY_FROM = 240
____exports.Survivor.FRENZY_GROWTH = 2.5
____exports.Survivor.FRENZY_GENTLE_FROM = 360
____exports.Survivor.FRENZY_GENTLE_GROWTH = 1.05
____exports.Survivor.EARLY_HEALTH = {
    0.55,
    0.55,
    0.6,
    0.65,
    0.7
}
____exports.Survivor.EARLY_LEVELS = #____exports.Survivor.EARLY_HEALTH
____exports.Survivor.EARLY_RAMP = 3.3
return ____exports
 end,
["rules.mathx"] = function(...) 
local ____exports = {}
function ____exports.mod(a, b)
    return a - math.floor(a / b) * b
end
function ____exports.clamp(value, lowest, highest)
    if value ~= value or value < lowest then
        return lowest
    end
    if value > highest then
        return highest
    end
    return value
end
return ____exports
 end,
["rules.rules"] = function(...) 
local ____lualib = require("lualib_bundle")
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local ____exports = {}
local ____data = require("rules.data")
local Survivor = ____data.Survivor
local ____mathx = require("rules.mathx")
local mod = ____mathx.mod
local clamp = ____mathx.clamp
Survivor.PercentAt = function(time)
    local at = time or 0
    if at < Survivor.PAYOUT_FROM then
        return 0
    end
    local rise = math.floor(Survivor.PAYOUT_STEP * (at - Survivor.PAYOUT_FROM) / 60 + 1e-9)
    return math.min(Survivor.MAXIMUM_PERCENT, Survivor.PAYOUT_FIRST + rise)
end
Survivor.PathLevel = function(run, key)
    local path = Survivor.PATH_BY_KEY[key]
    return run.paths ~= nil and run.paths[path.of] == key and (run.items[path.of] or 0) or 0
end
local function might(run)
    local colossus = Survivor.PathLevel(run, "colossus") > 0 and Survivor.COLOSSUS_DAMAGE * run.maxHp / 100 or 0
    return 1 + 0.2 * (run.items.might or 0) + colossus
end
local function haste(run)
    return 0.88 ^ (run.items.haste or 0)
end
local function area(run)
    return 1 + 0.15 * (run.items.reach or 0)
end
Survivor.MaxHealth = function(run)
    local vitality = run.items.vitality or 0
    local heartwood = Survivor.PathLevel(run, "heartwood") > 0
    local perLevel = heartwood and Survivor.HEARTWOOD_HP + Survivor.HEARTWOOD_GROWTH * (run.level - 1) or Survivor.VITALITY_HP + Survivor.VITALITY_GROWTH * (run.level - 1)
    local kept = Survivor.PathLevel(run, "colossus") > 0 and Survivor.COLOSSUS_HEALTH or 1
    return Survivor.BASE_HP + vitality * perLevel * kept
end
local function refreshHealth(run)
    local maximum = Survivor.MaxHealth(run)
    if maximum <= run.maxHp then
        return
    end
    if run.hp > 0 then
        run.hp = run.hp + maximum - run.maxHp
    end
    run.maxHp = maximum
end
Survivor.DefenseStats = function(run)
    local items = run.items
    local bulwark = items.bulwark or 0
    local shield = (items.barrier or 0) > 0 and 15 * items.barrier + 5 * bulwark or 0
    local laststand = items.laststand or 0
    local frost = items.frostaura or 0
    local elements = run.elements or ({})
    local undying = items.undying or 0
    local phoenix = Survivor.PathLevel(run, "phoenix")
    local eternal = Survivor.PathLevel(run, "eternal")
    return {
        armor = 0.85 ^ (items.armor or 0),
        deflect = math.min(0.6, 0.1 * (items.deflect or 0)),
        reflect = elements.deflect == "arcane" and 3.5 or 3,
        thorns = 5 * (items.thorns or 0) * might(run),
        shield = shield,
        shieldPause = (Survivor.BARRIER_PAUSE - 0.5 * bulwark) * haste(run),
        shieldRefill = Survivor.BARRIER_REFILL * (1 + 0.25 * bulwark) / haste(run),
        leech = 0.6 * (items.leech or 0),
        venom = 4 * (items.venom or 0) * might(run),
        bramble = (Survivor.BRAMBLE_STEP * (items.bramble or 0) + Survivor.TOWER_RADIUS) * area(run) - Survivor.TOWER_RADIUS + (elements.thorns == "arcane" and 10 or 0),
        root = Survivor.BRAMBLE_ROOT * (items.bramble or 0),
        siphon = 0.04 * (items.siphon or 0),
        retribution = (items.retribution or 0) > 0 and shield * (0.6 + 0.3 * items.retribution) * might(run) or 0,
        overgrowth = 0.1 * (items.overgrowth or 0) * run.maxHp,
        revenge = 12 * (items.revenge or 0) * might(run),
        revengeThreshold = (elements.revenge == "arcane" and 24 or Survivor.REVENGE_THRESHOLD) * haste(run),
        laststandTaken = 1 - 0.1 * laststand,
        laststandHealing = 1 + 0.5 * laststand,
        frostRadius = frost > 0 and (45 + 5 * frost) * area(run) or 0,
        frostSlow = 0.08 * frost,
        undying = (Survivor.UNDYING_HEALTH[undying] or 0) * (eternal > 0 and Survivor.ETERNAL_HEALTH or 1),
        undyingSafe = phoenix > 0 and 0 or (Survivor.UNDYING_SECONDS[undying] or 0),
        phoenix = Survivor.PHOENIX_SHARE * phoenix * run.maxHp * might(run),
        eternal = Survivor.ETERNAL_SECONDS[eternal] or 0
    }
end
local function heal(run, amount, defense)
    if amount <= 0 or run.hp <= 0 then
        return
    end
    local stats = defense or Survivor.DefenseStats(run)
    if run.hp < Survivor.LASTSTAND_HEALTH * run.maxHp then
        amount = amount * stats.laststandHealing
    end
    local room = run.maxHp - run.hp
    if amount <= room then
        run.hp = run.hp + amount
        return
    end
    run.hp = run.maxHp
    if stats.overgrowth > 0 then
        run.overgrowth = math.min(stats.overgrowth, (run.overgrowth or 0) + amount - room)
    end
end
Survivor.WeaponStats = function(run, key)
    local level = run.items[key] or 0
    if level <= 0 then
        return nil
    end
    local ranged = Survivor.RANGED[key]
    local focus = run.elements ~= nil and run.elements[key] == "arcane" and Survivor.ARCANE_REACH or 1
    if ranged ~= nil then
        local stats = ranged.stats(level)
        stats.damage = stats.damage * might(run)
        stats.cooldown = stats.cooldown * haste(run)
        stats.count = stats.count + (run.items.volley or 0)
        if ranged.fire == "projectile" then
            stats.pierce = (stats.pierce or 0) + (run.items.pierce or 0)
        end
        if stats.splash ~= nil then
            stats.splash = stats.splash * area(run)
        end
        if Survivor.PathLevel(run, "napalm") > 0 and key == "fireball" then
            stats.splash = stats.splash * Survivor.NAPALM_SPLASH
        end
        if Survivor.PathLevel(run, "flamesnake") > 0 and key == "fireball" then
            stats.cooldown = stats.cooldown * Survivor.FLAMESNAKE_COOLDOWN
            stats.splash = nil
        end
        if stats.radius ~= nil then
            stats.radius = stats.radius * area(run) * focus
        end
        stats.shots = stats.count
        return stats
    elseif key == "cleave" then
        return {
            damage = (9 + 5 * (level - 1)) * might(run),
            cooldown = 1.5 * 0.9 ^ (level - 1) * haste(run),
            radius = (36 + 5 * level) * area(run) * focus
        }
    end
    return {
        damage = (5 + 4 * (level - 1)) * might(run),
        cooldown = 4.5 * 0.9 ^ (level - 1) * haste(run),
        radius = (70 + 10 * level) * area(run) * focus
    }
end
Survivor.ElementTargetType = function(key) return Survivor.ITEM_BY_KEY[key].kind == "active" and "attack" or key end
Survivor.PromptKind = function(level)
    if level < Survivor.PROMPT_FIRST then
        return nil
    end
    local steps = level - Survivor.PROMPT_FIRST
    if steps % Survivor.PROMPT_EVERY ~= 0 then
        return nil
    end
    return Survivor.PROMPT_ORDER[steps / Survivor.PROMPT_EVERY % #Survivor.PROMPT_ORDER + 1]
end
local function experienceFor(level)
    return 3 + 2 * level
end
Survivor.NewRun = function(name, stake, randomFunction)
    local run = {
        name = name,
        stake = stake,
        random = randomFunction,
        time = 0,
        hp = Survivor.BASE_HP,
        maxHp = Survivor.BASE_HP,
        level = 1,
        xp = 0,
        xpNext = experienceFor(1),
        kills = 0,
        items = {},
        cooldowns = {},
        spirals = {},
        enemies = {},
        projectiles = {},
        zones = {},
        spawnTimer = 0.5,
        nextID = 0,
        backlog = 0,
        maxAlive = 0,
        choices = nil,
        pendingLevels = 0,
        finished = nil,
        events = {},
        accumulator = 0,
        shield = 0,
        shieldPause = 0,
        overgrowth = 0,
        revengeCharge = 0,
        revengeCooldown = 0,
        invulnerable = 0,
        elements = {},
        elementDue = 0,
        elementBank = 0,
        paths = {},
        pathDue = 0
    }
    run.choices = Survivor.Offer(run)
    return run
end
local function emit(run, event)
    run.events[#run.events + 1] = event
end
Survivor.Frenzy = function(time)
    if time <= Survivor.FRENZY_FROM then
        return 1
    end
    local steepMinutes = (math.min(time, Survivor.FRENZY_GENTLE_FROM) - Survivor.FRENZY_FROM) / 60
    local gentleMinutes = math.max(0, time - Survivor.FRENZY_GENTLE_FROM) / 60
    return Survivor.FRENZY_GROWTH ^ steepMinutes * Survivor.FRENZY_GENTLE_GROWTH ^ gentleMinutes
end
Survivor.Difficulty = function(time) return math.max(0.16, 1.05 - time * 0.0065), (1 + time / 50 + (time / 70) ^ 2.1) * Survivor.Frenzy(time) end
Survivor.HealthFactor = function(run)
    local ____, healthFactor = Survivor.Difficulty(run.time)
    local level = math.max(1, run.level or 1)
    local cap = Survivor.EARLY_HEALTH[math.min(level, Survivor.EARLY_LEVELS)] * Survivor.EARLY_RAMP ^ math.max(0, level - Survivor.EARLY_LEVELS)
    return math.min(healthFactor, cap)
end
local function spawn(run)
    local random = run.random
    local total = 0
    local available = {}
    for ____, kind in ipairs(Survivor.ENEMIES) do
        if run.time >= kind.from then
            total = total + kind.weight
            available[#available + 1] = kind
        end
    end
    local pick = random() * total
    local chosen = available[1]
    for ____, kind in ipairs(available) do
        pick = pick - kind.weight
        if pick < 0 then
            chosen = kind
            break
        end
    end
    local w = Survivor.HALF_WIDTH
    local h = Survivor.HALF_HEIGHT
    local along = random() * 2 * (w + h) * 2
    local x
    local y
    if along < 2 * w then
        x = -w + along
        y = h
    elseif along < 2 * w + 2 * h then
        x = w
        y = h - (along - 2 * w)
    elseif along < 4 * w + 2 * h then
        x = w - (along - 2 * w - 2 * h)
        y = -h
    else
        x = -w
        y = -h + (along - 4 * w - 2 * h)
    end
    local healthFactor = Survivor.HealthFactor(run)
    run.nextID = run.nextID + 1
    local hp = chosen.hp * healthFactor
    run.enemies[#run.enemies + 1] = {
        id = run.nextID,
        kind = chosen.key,
        x = x,
        y = y,
        hp = hp,
        maxHp = hp,
        radius = chosen.radius,
        speed = chosen.speed * (0.9 + 0.2 * random()),
        damage = chosen.damage * (1 + run.time / 90) * Survivor.Frenzy(run.time),
        slow = 0,
        flash = 0
    }
end
local function distance(enemy)
    return math.sqrt(enemy.x * enemy.x + enemy.y * enemy.y)
end
local function nearest(run)
    local sorted = {}
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            sorted[#sorted + 1] = enemy
        end
    end
    __TS__ArraySort(
        sorted,
        function(____, left, right)
            local leftDistance = distance(left)
            local rightDistance = distance(right)
            if leftDistance ~= rightDistance then
                return leftDistance < rightDistance and -1 or 1
            end
            return left.id < right.id and -1 or 1
        end
    )
    return sorted
end
local function hurtEnemy(run, enemy, damage)
    if enemy.hp <= 0 then
        return
    end
    enemy.hp = enemy.hp - damage
    enemy.flash = 0.12
    if enemy.hp <= 0 then
        run.kills = run.kills + 1
        if (run.items.leech or 0) > 0 then
            heal(
                run,
                Survivor.DefenseStats(run).leech
            )
        end
        run.xp = run.xp + Survivor.ENEMY_BY_KEY[enemy.kind].xp
        emit(run, {kind = "kill", x = enemy.x, y = enemy.y, enemy = enemy.kind})
    else
        emit(run, {kind = "hit", x = enemy.x, y = enemy.y})
    end
end
Survivor.Bomb = function(run)
    local killed = 0
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            hurtEnemy(run, enemy, enemy.hp)
            killed = killed + 1
        end
    end
    run.bombed = true
    emit(run, {kind = "bomb"})
    return {killed = killed}
end
Survivor.GroupCounts = function(run)
    local counts = {active = 0, upgrade = 0, passive = 0}
    for ____, item in ipairs(Survivor.ITEMS) do
        if (run.items[item.key] or 0) > 0 then
            counts[item.kind] = counts[item.kind] + 1
        end
    end
    return counts
end
Survivor.Unlocked = function(run, item)
    if item.requires == nil then
        return true
    end
    for ____, key in ipairs(item.requires) do
        if (run.items[key] or 0) > 0 then
            return true
        end
    end
    return false
end
local function draw(run, size)
    return math.min(
        size,
        1 + math.floor(run.random() * size)
    )
end
local function takeAt(list, index)
    return __TS__ArraySplice(list, index - 1, 1)[1]
end
Survivor.Offer = function(run)
    local open = {}
    local counts = Survivor.GroupCounts(run)
    for ____, item in ipairs(Survivor.ITEMS) do
        local level = run.items[item.key] or 0
        local isNew = level == 0
        local allowed = not isNew or counts[item.kind] < Survivor.MAXIMUM[item.kind] and Survivor.Unlocked(run, item)
        if level < item.maximum and allowed then
            open[#open + 1] = item.key
        end
    end
    local choices = {}
    local weaponShown = false
    while #choices < Survivor.OFFER_SIZE and #open > 0 do
        local key = takeAt(
            open,
            draw(run, #open)
        )
        choices[#choices + 1] = {key = key, level = (run.items[key] or 0) + 1}
        weaponShown = weaponShown or Survivor.ITEM_BY_KEY[key].kind == "active"
    end
    if counts.active == 0 and not weaponShown and #choices > 0 then
        local weapons = {}
        for ____, key in ipairs(open) do
            if Survivor.ITEM_BY_KEY[key].kind == "active" then
                weapons[#weapons + 1] = key
            end
        end
        if #weapons > 0 then
            local key = weapons[draw(run, #weapons)]
            choices[#choices] = {key = key, level = 1}
        end
    end
    if #choices == 0 then
        choices[1] = {key = Survivor.HEAL.key, level = 0}
    end
    return choices
end
Survivor.ElementTargets = function(run, element)
    local natives = element ~= nil and Survivor.ELEMENT_BY_KEY[element].natives or ({})
    local targets = {}
    for ____, key in ipairs(Survivor.ELEMENT_TARGET_KEYS) do
        if (run.items[key] or 0) > 0 and run.elements[key] == nil and not natives[key] then
            targets[#targets + 1] = key
        end
    end
    return targets
end
Survivor.ElementOffer = function(run)
    local open = {}
    for ____, element in ipairs(Survivor.ELEMENTS) do
        if #Survivor.ElementTargets(run, element.key) > 0 then
            open[#open + 1] = element.key
        end
    end
    local offer = {}
    while #offer < Survivor.ELEMENT_OFFER and #open > 0 do
        offer[#offer + 1] = takeAt(
            open,
            draw(run, #open)
        )
    end
    return offer
end
local function elementChoices(offer)
    local choices = {}
    for ____, key in ipairs(offer) do
        choices[#choices + 1] = {key = key, level = 0, pick = "element"}
    end
    return choices
end
Survivor.PathAbilities = function(run)
    local abilities = {}
    for ____, item in ipairs(Survivor.ITEMS) do
        if item.paths ~= nil and (run.items[item.key] or 0) > 0 and run.paths[item.key] == nil then
            abilities[#abilities + 1] = item.key
        end
    end
    return abilities
end
local function pathAbilityChoices(run, abilities)
    local choices = {}
    for ____, key in ipairs(abilities) do
        choices[#choices + 1] = {key = key, level = run.items[key], pick = "pathAbility"}
    end
    return choices
end
local function openPrompt(run)
    if run.choices ~= nil or run.elementPrompt ~= nil or run.pathPrompt ~= nil or run.finished ~= nil or run.hp <= 0 then
        return
    end
    if run.elementDue + run.elementBank > 0 then
        local offer = Survivor.ElementOffer(run)
        if #offer > 0 then
            if run.elementDue > 0 then
                run.elementDue = run.elementDue - 1
            else
                run.elementBank = run.elementBank - 1
            end
            run.elementPrompt = {offer = offer}
            run.choices = elementChoices(offer)
            return
        end
        run.elementBank = math.min(Survivor.ELEMENT_BANK, run.elementBank + run.elementDue)
        run.elementDue = 0
    end
    while run.pathDue > 0 do
        run.pathDue = run.pathDue - 1
        local abilities = Survivor.PathAbilities(run)
        if #abilities > 0 then
            run.pathPrompt = {abilities = abilities}
            run.choices = pathAbilityChoices(run, abilities)
            return
        end
        emit(run, {kind = "pathSkip"})
    end
end
Survivor.ElementBack = function(run)
    local prompt = run.elementPrompt
    if prompt == nil or prompt.element == nil then
        return false
    end
    prompt.element = nil
    run.choices = elementChoices(prompt.offer)
    return true
end
Survivor.PathBack = function(run)
    local prompt = run.pathPrompt
    if prompt == nil or prompt.ability == nil then
        return false
    end
    prompt.ability = nil
    run.choices = pathAbilityChoices(run, prompt.abilities)
    return true
end
local function resetHealth(run)
    local maximum = Survivor.MaxHealth(run)
    if maximum >= run.maxHp then
        refreshHealth(run)
        return
    end
    run.maxHp = maximum
    run.hp = math.min(run.hp, maximum)
end
Survivor.Choose = function(run, index)
    local choice = run.choices ~= nil and run.choices[index] or nil
    if choice == nil then
        return false
    end
    if choice.pick == "element" then
        run.elementPrompt.element = choice.key
        local choices = {}
        run.choices = choices
        for ____, key in ipairs(Survivor.ElementTargets(run, choice.key)) do
            choices[#choices + 1] = {key = key, level = run.items[key], pick = "target", element = choice.key}
        end
        return true
    elseif choice.pick == "target" then
        run.elements[choice.key] = choice.element
        run.elementPrompt = nil
        run.choices = nil
        emit(run, {kind = "element", weapon = choice.key, element = choice.element})
        openPrompt(run)
        return true
    elseif choice.pick == "pathAbility" then
        run.pathPrompt.ability = choice.key
        local choices = {}
        run.choices = choices
        for ____, key in ipairs(Survivor.ITEM_BY_KEY[choice.key].paths) do
            choices[#choices + 1] = {key = key, level = choice.level, pick = "path"}
        end
        return true
    elseif choice.pick == "path" then
        local ability = Survivor.PATH_BY_KEY[choice.key].of
        run.paths[ability] = choice.key
        run.pathPrompt = nil
        run.choices = nil
        resetHealth(run)
        if choice.key == "eternal" and run.undyingReady == math.huge then
            run.undyingReady = Survivor.DefenseStats(run).eternal
        end
        emit(run, {kind = "path", weapon = ability, path = choice.key})
        openPrompt(run)
        return true
    end
    if choice.key == Survivor.HEAL.key then
        run.hp = math.min(run.maxHp, run.hp + Survivor.HEAL_AMOUNT)
    else
        local item = Survivor.ITEM_BY_KEY[choice.key]
        run.items[choice.key] = math.min(item.maximum, (run.items[choice.key] or 0) + 1)
        refreshHealth(run)
        if choice.key == "barrier" or choice.key == "bulwark" then
            run.shield = Survivor.DefenseStats(run).shield
        end
    end
    run.choices = nil
    if run.pendingLevels > 0 then
        run.pendingLevels = run.pendingLevels - 1
        run.choices = Survivor.Offer(run)
    else
        openPrompt(run)
    end
    return true
end
local function length(x, y)
    return math.sqrt(x * x + y * y)
end
local function push(enemy, pixels)
    local away = math.max(
        1,
        distance(enemy)
    )
    local x = enemy.x + enemy.x / away * pixels
    local y = enemy.y + enemy.y / away * pixels
    enemy.x = x
    enemy.y = y
end
local function burn(enemy, dps, seconds)
    enemy.burnDps = (enemy.burn or 0) > 0 and math.max(enemy.burnDps or 0, dps) or dps
    enemy.burn = math.max(enemy.burn or 0, seconds)
end
local function chill(enemy, seconds)
    enemy.chill = math.max(enemy.chill or 0, seconds)
end
local function arc(run, from, damage, jump, quiet)
    local target = nil
    local best = jump
    for ____, enemy in ipairs(run.enemies) do
        if enemy ~= from and enemy.hp > 0 then
            local gap = length(enemy.x - from.x, enemy.y - from.y)
            if gap <= best then
                target = enemy
                best = gap
            end
        end
    end
    if target == nil then
        return
    end
    local x = target.x
    local y = target.y
    hurtEnemy(run, target, damage)
    if not quiet or run.time >= (from.zapAt or 0) then
        from.zapAt = run.time + 0.25
        emit(run, {kind = "zap", points = {{from.x, from.y}, {x, y}}, element = "storm"})
    end
end
local function quake(run, x, y, damage, pushes)
    local radius = Survivor.QUAKE_RADIUS
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and length(enemy.x - x, enemy.y - y) <= radius + enemy.radius then
            hurtEnemy(run, enemy, damage)
            if pushes and enemy.hp > 0 then
                push(enemy, Survivor.QUAKE_PUSH)
            end
        end
    end
    emit(run, {
        kind = "blast",
        x = x,
        y = y,
        radius = radius,
        element = "earth"
    })
end
local function applyHit(run, enemy, damage, source, rate)
    if enemy.hp <= 0 then
        return 0
    end
    local dealt = math.min(damage, enemy.hp)
    local x = enemy.x
    local y = enemy.y
    hurtEnemy(run, enemy, damage)
    local ____temp_0
    if source ~= nil and run.elements ~= nil then
        ____temp_0 = run.elements[source]
    else
        ____temp_0 = nil
    end
    local element = ____temp_0
    if element == nil then
        return dealt
    end
    local kind = Survivor.ElementTargetType(source)
    local effects = Survivor.ELEMENT_EFFECTS[element]
    local value = effects ~= nil and effects[kind] or 0
    if element == "fire" and enemy.hp > 0 then
        if kind == "thorns" then
            burn(enemy, value * (rate or 0), Survivor.THORNS_BURN_SECONDS)
        else
            burn(enemy, value * damage / Survivor.BURN_SECONDS, Survivor.BURN_SECONDS)
        end
    elseif element == "frost" and enemy.hp > 0 then
        chill(enemy, value)
    elseif element == "storm" and kind ~= "revenge" then
        arc(
            run,
            enemy,
            value * damage,
            kind == "thorns" and Survivor.THORNS_ARC_JUMP or Survivor.ARC_JUMP,
            kind == "thorns"
        )
    elseif element == "shadow" then
        if kind ~= "attack" then
            heal(run, dealt * value)
        elseif enemy.hp <= 0 then
            heal(run, value * run.maxHp)
        end
    elseif element == "earth" and kind ~= "revenge" and enemy.hp <= 0 then
        quake(
            run,
            x,
            y,
            kind == "thorns" and value * (rate or 0) or value * damage,
            kind == "attack"
        )
    end
    return dealt
end
local function blast(run, x, y, radius, damage, weapon, source)
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and length(enemy.x - x, enemy.y - y) <= radius + enemy.radius then
            applyHit(run, enemy, damage, source)
        end
    end
    emit(run, {
        kind = "blast",
        x = x,
        y = y,
        radius = radius,
        weapon = weapon
    })
end
local function launch(run, key, spec, stats, angle)
    if key == "fireball" and Survivor.PathLevel(run, "flamesnake") > 0 then
        local speed = Survivor.FLAMESNAKE_SPEED
        run.projectiles[#run.projectiles + 1] = {
            weapon = key,
            x = 0,
            y = 0,
            vx = math.cos(angle) * speed,
            vy = math.sin(angle) * speed,
            life = 10,
            maxLife = 10,
            damage = stats.damage * Survivor.FLAMESNAKE_SHARE,
            radius = Survivor.FLAMESNAKE_WIDTH * area(run),
            pierce = 0,
            hits = {},
            snake = {angle = angle, travelled = 0, segment = 0, trail = stats.damage * Survivor.FLAMESNAKE_TRAIL_SHARE}
        }
        return
    end
    run.projectiles[#run.projectiles + 1] = {
        weapon = key,
        x = 0,
        y = 0,
        vx = math.cos(angle) * spec.speed,
        vy = math.sin(angle) * spec.speed,
        life = spec.life,
        maxLife = spec.life,
        damage = stats.damage,
        radius = spec.radius,
        pierce = stats.pierce or 0,
        hits = {},
        splash = stats.splash,
        slow = spec.slow,
        homing = spec.homing or (run.elements[key] == "arcane" and Survivor.ARCANE_HOMING or nil),
        boomerang = spec.boomerang
    }
end
local function angleTo(enemy)
    return math.atan2(enemy.y, enemy.x)
end
local function fireRanged(run, key, stats, targets)
    local spec = Survivor.RANGED[key]
    if #targets == 0 then
        return false
    end
    local count = stats.count
    if spec.fire == "projectile" then
        if spec.aim == "spiral" then
            local base = run.spirals[key] or 0
            do
                local index = 1
                while index <= count do
                    launch(
                        run,
                        key,
                        spec,
                        stats,
                        base + (index - 1) * 2 * math.pi / count
                    )
                    index = index + 1
                end
            end
            run.spirals[key] = base + spec.step
        elseif spec.aim == "spread" then
            local centre = angleTo(targets[1])
            do
                local index = 1
                while index <= count do
                    local offset = count == 1 and 0 or ((index - 1) / (count - 1) - 0.5) * spec.spread
                    launch(
                        run,
                        key,
                        spec,
                        stats,
                        centre + offset
                    )
                    index = index + 1
                end
            end
        else
            do
                local index = 1
                while index <= count do
                    local round = math.floor((index - 1) / #targets)
                    launch(
                        run,
                        key,
                        spec,
                        stats,
                        angleTo(targets[(index - 1) % #targets + 1]) + round * 0.25
                    )
                    index = index + 1
                end
            end
        end
    elseif spec.fire == "chain" then
        local current = targets[1]
        local points = {{0, 0}}
        local struck = {}
        do
            local jump = 1
            while jump <= count do
                struck[current.id] = true
                points[#points + 1] = {current.x, current.y}
                applyHit(run, current, stats.damage, key)
                local nextEnemy = nil
                local best = spec.jump * (run.elements[key] == "arcane" and Survivor.ARCANE_REACH or 1)
                for ____, enemy in ipairs(run.enemies) do
                    if enemy.hp > 0 and not struck[enemy.id] then
                        local gap = length(enemy.x - current.x, enemy.y - current.y)
                        if gap <= best then
                            nextEnemy = enemy
                            best = gap
                        end
                    end
                end
                if nextEnemy == nil then
                    break
                end
                current = nextEnemy
                jump = jump + 1
            end
        end
        emit(run, {kind = "zap", points = points, weapon = key})
    else
        local pool = {}
        for ____, enemy in ipairs(targets) do
            pool[#pool + 1] = enemy
        end
        local strikes = math.min(count, #pool)
        do
            local strike = 1
            while strike <= strikes do
                local enemy = takeAt(
                    pool,
                    draw(run, #pool)
                )
                blast(
                    run,
                    enemy.x,
                    enemy.y,
                    stats.radius,
                    stats.damage,
                    key,
                    key
                )
                strike = strike + 1
            end
        end
    end
    emit(run, {kind = "shot", weapon = key})
    return true
end
local function fire(run, stepSeconds)
    local targets = nil
    for ____, key in ipairs(Survivor.WEAPON_KEYS) do
        local stats = Survivor.WeaponStats(run, key)
        if stats ~= nil then
            run.cooldowns[key] = (run.cooldowns[key] or 0) - stepSeconds
            if run.cooldowns[key] <= 0 then
                if targets == nil then
                    targets = nearest(run)
                end
                if Survivor.RANGED[key] ~= nil then
                    if fireRanged(run, key, stats, targets) then
                        run.cooldowns[key] = stats.cooldown
                        targets = nil
                    end
                else
                    local hitAny = false
                    for ____, enemy in ipairs(targets) do
                        local reach = distance(enemy) - enemy.radius
                        if enemy.hp > 0 and reach <= stats.radius then
                            hitAny = true
                            if key == "nova" then
                                enemy.slow = Survivor.NOVA_SLOW_SECONDS
                            end
                            if key == "cleave" and enemy.hp > stats.damage then
                                push(enemy, Survivor.CLEAVE_KNOCKBACK)
                            end
                            applyHit(run, enemy, stats.damage, key)
                        end
                    end
                    if hitAny or key == "nova" then
                        emit(run, {kind = key, radius = stats.radius})
                        run.cooldowns[key] = stats.cooldown
                        targets = nil
                    end
                end
            end
        end
    end
end
local function steer(run, projectile, stepSeconds)
    local target = nil
    local best = math.huge
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and not projectile.hits[enemy.id] then
            local gap = length(enemy.x - projectile.x, enemy.y - projectile.y)
            if gap < best then
                target = enemy
                best = gap
            end
        end
    end
    if target == nil then
        return
    end
    local speed = length(projectile.vx, projectile.vy)
    local heading = math.atan2(projectile.vy, projectile.vx)
    local wanted = math.atan2(target.y - projectile.y, target.x - projectile.x)
    local turn = mod(wanted - heading + math.pi, 2 * math.pi) - math.pi
    local maximum = projectile.homing * stepSeconds
    heading = heading + clamp(turn, -maximum, maximum)
    projectile.vx = math.cos(heading) * speed
    projectile.vy = math.sin(heading) * speed
end
local function addZone(run, zone, cap)
    run.zones[#run.zones + 1] = zone
    local alive = 0
    for ____, other in ipairs(run.zones) do
        if other.kind == zone.kind then
            alive = alive + 1
        end
    end
    if alive <= cap then
        return
    end
    do
        local index = 1
        while index <= #run.zones do
            if run.zones[index].kind == zone.kind then
                takeAt(run.zones, index)
                return
            end
            index = index + 1
        end
    end
end
local function moveSnake(run, projectile, stepSeconds)
    local snake = projectile.snake
    snake.travelled = snake.travelled + Survivor.FLAMESNAKE_SPEED * stepSeconds
    local along = snake.travelled
    local side = Survivor.FLAMESNAKE_SWAY * math.sin(2 * math.pi * along / Survivor.FLAMESNAKE_WAVE)
    local cos = math.cos(snake.angle)
    local sin = math.sin(snake.angle)
    projectile.x = cos * along - sin * side
    projectile.y = sin * along + cos * side
    while snake.travelled >= snake.segment + Survivor.FLAMESNAKE_SEGMENT do
        snake.segment = snake.segment + Survivor.FLAMESNAKE_SEGMENT
        addZone(run, {
            weapon = projectile.weapon,
            kind = "trail",
            x = projectile.x,
            y = projectile.y,
            radius = projectile.radius,
            damage = snake.trail,
            life = Survivor.FLAMESNAKE_SECONDS,
            maxLife = Survivor.FLAMESNAKE_SECONDS
        }, Survivor.FLAMESNAKE_SEGMENTS)
    end
    if math.abs(projectile.x) > Survivor.HALF_WIDTH or math.abs(projectile.y) > Survivor.HALF_HEIGHT then
        projectile.life = 0
    end
end
local function burnGround(run, stepSeconds)
    if #run.zones == 0 then
        return
    end
    local kept = {}
    for ____, zone in ipairs(run.zones) do
        zone.life = zone.life - stepSeconds
        if zone.life > 0 then
            kept[#kept + 1] = zone
        end
    end
    run.zones = kept
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and (enemy.groundAt or 0) <= run.time then
            for ____, zone in ipairs(kept) do
                if length(enemy.x - zone.x, enemy.y - zone.y) <= zone.radius + enemy.radius then
                    enemy.groundAt = run.time + Survivor.GROUND_TICK
                    applyHit(run, enemy, zone.damage, zone.weapon)
                    break
                end
            end
        end
    end
end
local function moveProjectiles(run, stepSeconds)
    local kept = {}
    for ____, projectile in ipairs(run.projectiles) do
        if projectile.homing ~= nil then
            steer(run, projectile, stepSeconds)
        end
        if projectile.boomerang ~= nil then
            local away = length(projectile.x, projectile.y)
            if away > 0 then
                projectile.vx = projectile.vx - projectile.x / away * projectile.boomerang * stepSeconds
                projectile.vy = projectile.vy - projectile.y / away * projectile.boomerang * stepSeconds
            end
            if projectile.life < projectile.maxLife * 0.6 and away < Survivor.TOWER_RADIUS then
                projectile.life = 0
            end
        end
        if projectile.snake ~= nil then
            moveSnake(run, projectile, stepSeconds)
        else
            projectile.x = projectile.x + projectile.vx * stepSeconds
            projectile.y = projectile.y + projectile.vy * stepSeconds
        end
        projectile.life = projectile.life - stepSeconds
        local alive = true
        for ____, enemy in ipairs(run.enemies) do
            do
                local __continue247
                repeat
                    if enemy.hp > 0 and not projectile.hits[enemy.id] then
                        local reach = enemy.radius + projectile.radius
                        local dx = enemy.x - projectile.x
                        local dy = enemy.y - projectile.y
                        if dx * dx + dy * dy <= reach * reach then
                            projectile.hits[enemy.id] = true
                            if projectile.slow ~= nil then
                                enemy.slow = math.max(enemy.slow, projectile.slow)
                            end
                            applyHit(run, enemy, projectile.damage, projectile.weapon)
                            if projectile.splash ~= nil then
                                blast(
                                    run,
                                    projectile.x,
                                    projectile.y,
                                    projectile.splash,
                                    projectile.damage * 0.6,
                                    projectile.weapon,
                                    projectile.weapon
                                )
                                if projectile.weapon == "fireball" and Survivor.PathLevel(run, "napalm") > 0 then
                                    addZone(run, {
                                        weapon = projectile.weapon,
                                        kind = "napalm",
                                        x = projectile.x,
                                        y = projectile.y,
                                        radius = projectile.splash,
                                        damage = projectile.damage * Survivor.NAPALM_SHARE,
                                        life = Survivor.NAPALM_SECONDS,
                                        maxLife = Survivor.NAPALM_SECONDS
                                    }, Survivor.NAPALM_PATCHES)
                                end
                            end
                            if projectile.snake ~= nil then
                                __continue247 = true
                                break
                            end
                            projectile.pierce = projectile.pierce - 1
                            if projectile.pierce < 0 then
                                alive = false
                                break
                            end
                        end
                    end
                    __continue247 = true
                until true
                if not __continue247 then
                    break
                end
            end
        end
        if alive and projectile.life > 0 then
            kept[#kept + 1] = projectile
        end
    end
    run.projectiles = kept
end
local function strikeBack(run, enemy, damage, defense, poisons, source)
    local dealt = applyHit(
        run,
        enemy,
        damage,
        source,
        source == "thorns" and defense.thorns or nil
    )
    if poisons and defense.venom > 0 and enemy.hp > 0 then
        enemy.poison = Survivor.VENOM_SECONDS
        enemy.poisonDps = defense.venom
    end
    if defense.siphon > 0 then
        heal(run, dealt * defense.siphon, defense)
    end
end
local function moveEnemies(run, stepSeconds)
    local defense = Survivor.DefenseStats(run)
    local touching = false
    local incoming = 0
    local kept = {}
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            enemy.flash = math.max(0, enemy.flash - stepSeconds)
            enemy.slow = math.max(0, enemy.slow - stepSeconds)
            enemy.root = math.max(0, (enemy.root or 0) - stepSeconds)
            enemy.chill = math.max(0, (enemy.chill or 0) - stepSeconds)
            if (enemy.poison or 0) > 0 then
                enemy.poison = math.max(0, enemy.poison - stepSeconds)
                strikeBack(
                    run,
                    enemy,
                    enemy.poisonDps * stepSeconds,
                    defense,
                    false
                )
            end
            if (enemy.burn or 0) > 0 and enemy.hp > 0 then
                enemy.burn = math.max(0, enemy.burn - stepSeconds)
                hurtEnemy(run, enemy, enemy.burnDps * stepSeconds)
            end
        end
        if enemy.hp > 0 then
            local gap = distance(enemy)
            local contact = Survivor.TOWER_RADIUS + enemy.radius
            if gap > contact then
                local factor = enemy.root > 0 and 0 or (enemy.slow > 0 and Survivor.NOVA_SLOW_FACTOR or (enemy.chill > 0 and Survivor.CHILL_FACTOR or 1))
                if defense.frostSlow > 0 and gap - enemy.radius <= Survivor.TOWER_RADIUS + defense.frostRadius then
                    factor = factor > 0 and math.max(Survivor.SLOW_FLOOR, factor * (1 - defense.frostSlow)) or 0
                end
                local step = math.min(enemy.speed * stepSeconds * factor, gap - contact)
                local x = enemy.x - enemy.x / gap * step
                local y = enemy.y - enemy.y / gap * step
                enemy.x = x
                enemy.y = y
                if defense.thorns > 0 and defense.bramble > 0 and gap - step - contact <= defense.bramble then
                    if defense.root > 0 and not enemy.rooted then
                        enemy.root = defense.root
                        enemy.rooted = true
                    end
                    strikeBack(
                        run,
                        enemy,
                        defense.thorns * stepSeconds,
                        defense,
                        true,
                        "thorns"
                    )
                end
            else
                touching = true
                local damage = enemy.damage * defense.armor * stepSeconds
                local deflected = damage * defense.deflect
                incoming = incoming + damage - deflected
                if deflected > 0 then
                    strikeBack(
                        run,
                        enemy,
                        deflected * defense.reflect,
                        defense,
                        true,
                        "deflect"
                    )
                end
                if defense.thorns > 0 and enemy.hp > 0 then
                    strikeBack(
                        run,
                        enemy,
                        defense.thorns * stepSeconds,
                        defense,
                        true,
                        "thorns"
                    )
                end
            end
        end
        if enemy.hp > 0 then
            kept[#kept + 1] = enemy
        end
    end
    run.enemies = kept
    if run.invulnerable > 0 then
        incoming = 0
    end
    if incoming > 0 and run.hp < Survivor.LASTSTAND_HEALTH * run.maxHp then
        incoming = incoming * defense.laststandTaken
    end
    local broke = false
    if incoming > 0 then
        local absorbed = math.min(run.shield, incoming)
        if absorbed > 0 and absorbed == run.shield and defense.shield > 0 then
            emit(run, {kind = "shieldbreak"})
            broke = true
        end
        run.shield = run.shield - absorbed
        local rest = incoming - absorbed
        local green = math.min(run.overgrowth, rest)
        run.overgrowth = run.overgrowth - green
        run.hp = run.hp - (rest - green)
        run.shieldPause = defense.shieldPause
        if defense.revenge > 0 then
            run.revengeCharge = math.min(defense.revengeThreshold, run.revengeCharge + incoming)
        end
    else
        run.shieldPause = math.max(0, run.shieldPause - stepSeconds)
        if run.shieldPause == 0 then
            run.shield = math.min(defense.shield, run.shield + defense.shieldRefill * stepSeconds)
        end
    end
    if broke and defense.retribution > 0 then
        blast(
            run,
            0,
            0,
            Survivor.RETRIBUTION_RADIUS * area(run),
            defense.retribution,
            "retribution"
        )
    end
    run.revengeCooldown = math.max(0, run.revengeCooldown - stepSeconds)
    if defense.revenge > 0 and run.revengeCharge >= defense.revengeThreshold and run.revengeCooldown == 0 then
        run.revengeCharge = 0
        run.revengeCooldown = Survivor.REVENGE_COOLDOWN
        local element = run.elements.revenge
        local radius = Survivor.REVENGE_RADIUS * area(run) * (element == "earth" and Survivor.ELEMENT_EFFECTS.earth.revenge or 1)
        blast(
            run,
            0,
            0,
            radius,
            defense.revenge,
            "revenge",
            "revenge"
        )
        if element == "storm" then
            local chained = 0
            for ____, enemy in ipairs(nearest(run)) do
                if chained >= Survivor.ARC_REVENGE then
                    break
                end
                if distance(enemy) - enemy.radius > radius then
                    chained = chained + 1
                    local x = enemy.x
                    local y = enemy.y
                    hurtEnemy(run, enemy, defense.revenge * Survivor.ELEMENT_EFFECTS.storm.revenge)
                    emit(run, {kind = "zap", points = {{0, 0}, {x, y}}, element = "storm"})
                end
            end
        end
    end
    return touching
end
local function step(run, stepSeconds)
    run.time = run.time + stepSeconds
    run.invulnerable = math.max(0, run.invulnerable - stepSeconds)
    if (run.undyingReady or 0) > 0 and run.undyingReady < math.huge then
        run.undyingReady = math.max(0, run.undyingReady - stepSeconds)
    end
    run.spawnTimer = run.spawnTimer - stepSeconds
    while run.spawnTimer <= 0 do
        run.backlog = math.min(Survivor.MAXIMUM_BACKLOG, run.backlog + 1)
        local interval = Survivor.Difficulty(run.time)
        run.spawnTimer = run.spawnTimer + interval
    end
    while run.backlog > 0 and #run.enemies < Survivor.MAXIMUM_ENEMIES do
        run.backlog = run.backlog - 1
        spawn(run)
    end
    run.maxAlive = math.max(run.maxAlive, #run.enemies)
    fire(run, stepSeconds)
    moveProjectiles(run, stepSeconds)
    burnGround(run, stepSeconds)
    local wasHp = run.hp
    if moveEnemies(run, stepSeconds) and math.floor(wasHp / 5) ~= math.floor(run.hp / 5) then
        emit(run, {kind = "hurt"})
    end
    if (run.items.regen or 0) > 0 then
        heal(run, 0.8 * run.items.regen * stepSeconds)
    end
    if run.hp <= 0 and (run.undyingReady or 0) <= 0 and (run.items.undying or 0) > 0 then
        local defense = Survivor.DefenseStats(run)
        run.undyingReady = defense.eternal > 0 and defense.eternal or math.huge
        run.hp = run.maxHp * defense.undying
        run.invulnerable = defense.undyingSafe
        if defense.overgrowth > 0 then
            run.overgrowth = defense.overgrowth
        end
        emit(run, {kind = "revive"})
        run.zones = {}
        if defense.phoenix > 0 then
            local radius = Survivor.PHOENIX_RADIUS * area(run)
            blast(
                run,
                0,
                0,
                radius,
                defense.phoenix,
                "phoenix"
            )
            for ____, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and distance(enemy) - enemy.radius <= radius then
                    push(enemy, Survivor.PHOENIX_PUSH)
                end
            end
        end
    end
    while run.xp >= run.xpNext do
        run.xp = run.xp - run.xpNext
        run.level = run.level + 1
        run.xpNext = experienceFor(run.level)
        refreshHealth(run)
        local prompt = Survivor.PromptKind(run.level)
        if prompt == "element" then
            run.elementDue = run.elementDue + 1
        elseif prompt == "path" then
            run.pathDue = run.pathDue + 1
        end
        if run.choices ~= nil then
            run.pendingLevels = run.pendingLevels + 1
        else
            run.choices = Survivor.Offer(run)
        end
        emit(run, {kind = "levelup"})
    end
    openPrompt(run)
    local pct = Survivor.PercentAt(run.time)
    if pct > (run.reachedPercent or 0) then
        run.reachedPercent = pct
        if Survivor.OnPercent ~= nil then
            Survivor.OnPercent(run, pct)
        end
    end
    local lastMinute = Survivor.MAXIMUM_SECONDS / Survivor.MILESTONE_SECONDS
    local minute = math.min(
        lastMinute,
        math.floor(run.time / Survivor.MILESTONE_SECONDS + 1e-9)
    )
    if minute > (run.minutesReached or 0) then
        run.minutesReached = minute
        local reached = Survivor.PercentAt(minute * Survivor.MILESTONE_SECONDS)
        emit(run, {kind = minute == lastMinute and "capped" or "milestone", pct = reached})
    end
    if run.hp <= 0 then
        run.hp = 0
        run.finished = "lost"
        emit(run, {kind = "lost"})
    end
end
Survivor.Advance = function(run, elapsedSeconds)
    run.accumulator = math.min(
        run.accumulator + math.max(0, elapsedSeconds or 0),
        0.25
    )
    while run.accumulator >= Survivor.STEP and run.choices == nil and run.finished == nil do
        run.accumulator = run.accumulator - Survivor.STEP
        step(run, Survivor.STEP)
    end
    if run.choices ~= nil or run.finished ~= nil then
        run.accumulator = 0
    end
end
Survivor.TakeEvents = function(run)
    local events = run.events
    run.events = {}
    return events
end
____exports.Survivor = Survivor
return ____exports
 end,
["host.lua-entry"] = function(...) 
local ____exports = {}
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
addon.Survivor = Survivor
return ____exports
 end,
}
local ____entry = require("host.lua-entry", ...)
return ____entry
