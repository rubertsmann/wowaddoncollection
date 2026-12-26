-- GENERATED from guildgames/survivor (TypeScript): do not edit. Change src/rules/*.ts or src/view/*.ts, then run
-- `npm run build` in guildgames/survivor. checksum a405d1da source a916e69f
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

local function __TS__NumberToFixed(self, fractionDigits)
    if math.abs(self) >= 1e+21 or self ~= self then
        return tostring(self)
    end
    local f = math.floor(fractionDigits or 0)
    if f < 0 or f > 99 then
        error("toFixed() digits argument must be between 0 and 99", 0)
    end
    return string.format(
        ("%." .. tostring(f)) .. "f",
        self
    )
end

local function __TS__ObjectKeys(obj)
    local result = {}
    local len = 0
    for key in pairs(obj) do
        len = len + 1
        result[len] = key
    end
    return result
end

local function __TS__ArrayIsArray(value)
    return type(value) == "table" and (value[1] ~= nil or next(value) == nil)
end

local function __TS__StringPosition(position, length)
    if position ~= position then
        return 0
    end
    if position >= length then
        return length
    end
    if position <= -length then
        return -length
    end
    return position >= 0 and math.floor(position) or math.ceil(position)
end

local function __TS__StringCharCodeAt(self, index)
    index = __TS__StringPosition(index, #self)
    if index < 0 then
        return 0 / 0
    end
    return string.byte(self, index + 1) or 0 / 0
end

local function __TS__StringSubstring(self, start, ____end)
    start = __TS__StringPosition(start, #self)
    if ____end ~= nil then
        ____end = __TS__StringPosition(____end, #self)
    end
    if ____end ~= nil and start > ____end then
        start, ____end = ____end, start
    end
    if start >= 0 then
        start = start + 1
    else
        start = 1
    end
    if ____end ~= nil and ____end < 0 then
        ____end = 0
    end
    return string.sub(self, start, ____end)
end

return {
  __TS__ArraySort = __TS__ArraySort,
  __TS__ArraySplice = __TS__ArraySplice,
  __TS__NumberToFixed = __TS__NumberToFixed,
  __TS__ObjectKeys = __TS__ObjectKeys,
  __TS__ArrayIsArray = __TS__ArrayIsArray,
  __TS__StringCharCodeAt = __TS__StringCharCodeAt,
  __TS__StringSubstring = __TS__StringSubstring
}
 end,
["rules.status"] = function(...) 
local ____exports = {}
local ____data = require("rules.data")
local Survivor = ____data.Survivor
local function fields(enemy)
    return enemy
end
local function Apply(enemy, key, seconds, power)
    local row = Survivor.STATUSES[key]
    local own = fields(enemy)
    local running = (own[row.time] or 0) > 0
    if row.rule == "strongest" then
        if row.power ~= nil then
            own[row.power] = running and math.max(own[row.power] or 0, power) or power
        end
        own[row.time] = math.max(own[row.time] or 0, seconds)
    elseif row.rule == "replace" then
        own[row.time] = seconds
        if row.power ~= nil then
            own[row.power] = power
        end
    elseif row.rule == "refresh" then
        own[row.time] = math.max(own[row.time] or 0, seconds)
    else
        own[row.stacks] = (running and (own[row.stacks] or 0) or 0) + 1
        own[row.time] = seconds
        if row.power ~= nil then
            own[row.power] = power
        end
    end
end
local function Left(enemy, key)
    return fields(enemy)[Survivor.STATUSES[key].time] or 0
end
local function Get(enemy, key)
    local row = Survivor.STATUSES[key]
    local own = fields(enemy)
    if (own[row.time] or 0) <= 0 or row.power == nil then
        return 0
    end
    return (own[row.power] or 0) * (row.stacks ~= nil and (own[row.stacks] or 0) or 1)
end
local function Tick(enemy, key, stepSeconds)
    local row = Survivor.STATUSES[key]
    local own = fields(enemy)
    own[row.time] = math.max(0, own[row.time] - stepSeconds)
    if row.stacks ~= nil and own[row.time] == 0 then
        own[row.stacks] = 0
    end
end
local function Undying(enemies)
    for ____, key in ipairs(Survivor.STATUS_ORDER) do
        local row = Survivor.STATUSES[key]
        if row.undying == true then
            for ____, enemy in ipairs(enemies) do
                fields(enemy)[row.time] = nil
                if row.stacks ~= nil then
                    fields(enemy)[row.stacks] = nil
                end
            end
        end
    end
end
____exports.Status = {
    Apply = Apply,
    Left = Left,
    Get = Get,
    Tick = Tick,
    Undying = Undying
}
return ____exports
 end,
["rules.areas"] = function(...) 
local ____exports = {}
local function length(x, y)
    return math.sqrt(x * x + y * y)
end
local function Circle(enemy, x, y, radius)
    return length(enemy.x - x, enemy.y - y) <= radius + enemy.radius
end
local function SegmentGap(enemy, ax, ay, bx, by)
    local dx = bx - ax
    local dy = by - ay
    local span = dx * dx + dy * dy
    local along = span > 0 and ((enemy.x - ax) * dx + (enemy.y - ay) * dy) / span or 0
    along = math.max(
        0,
        math.min(1, along)
    )
    return length(enemy.x - (ax + dx * along), enemy.y - (ay + dy * along))
end
local function Segment(enemy, ax, ay, bx, by, width)
    return SegmentGap(
        enemy,
        ax,
        ay,
        bx,
        by
    ) <= width / 2 + enemy.radius
end
local EIGHT_POINTS = 32
local function EightAt(lobe, t)
    local sin = math.sin(t)
    local cos = math.cos(t)
    local scale = 1 + sin * sin
    return {lobe * cos / scale, lobe * sin * cos / scale}
end
local function Eight(lobe)
    local points = {}
    do
        local index = 0
        while index < EIGHT_POINTS do
            points[#points + 1] = EightAt(lobe, 2 * math.pi * index / EIGHT_POINTS)
            index = index + 1
        end
    end
    return points
end
local function Band(enemy, points, width)
    do
        local index = 0
        while index < #points do
            local a = points[index + 1]
            local b = points[(index + 1 < #points and index + 1 or 0) + 1]
            if SegmentGap(
                enemy,
                a[1],
                a[2],
                b[1],
                b[2]
            ) <= width / 2 + enemy.radius then
                return true
            end
            index = index + 1
        end
    end
    return false
end
local function Pulse(left, stepSeconds, every)
    local next = (left or 0) - stepSeconds
    if next <= 1e-9 then
        return next + every, true
    end
    return next, false
end
____exports.Areas = {
    Circle = Circle,
    Segment = Segment,
    SegmentGap = SegmentGap,
    Eight = Eight,
    EightAt = EightAt,
    Band = Band,
    Pulse = Pulse
}
return ____exports
 end,
["rules.chain"] = function(...) 
local ____lualib = require("lualib_bundle")
local __TS__ArraySort = ____lualib.__TS__ArraySort
local ____exports = {}
local function length(x, y)
    return math.sqrt(x * x + y * y)
end
local function Walk(run, start, rule)
    local seen = rule.seen or ({})
    seen[start.id] = true
    local reached = {start}
    local links = {}
    local wave = {start}
    local depth = 0
    while #wave > 0 and (rule.depth == nil or depth < rule.depth) do
        depth = depth + 1
        local next = {}
        for ____, from in ipairs(wave) do
            local near = {}
            local gaps = {}
            for ____, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and seen[enemy.id] ~= true then
                    local gap = length(enemy.x - from.x, enemy.y - from.y)
                    if rule.edge == true then
                        gap = gap - enemy.radius - from.radius
                    end
                    if gap <= rule.range then
                        near[#near + 1] = enemy
                        gaps[enemy.id] = gap
                    end
                end
            end
            __TS__ArraySort(
                near,
                function(____, left, right)
                    if gaps[left.id] ~= gaps[right.id] then
                        return gaps[left.id] < gaps[right.id] and -1 or 1
                    end
                    return left.id < right.id and -1 or 1
                end
            )
            local taken = 0
            for ____, enemy in ipairs(near) do
                if rule.fanout ~= nil and taken >= rule.fanout then
                    break
                end
                if rule.cap ~= nil and #reached >= rule.cap then
                    break
                end
                seen[enemy.id] = true
                taken = taken + 1
                reached[#reached + 1] = enemy
                links[#links + 1] = {from, enemy}
                next[#next + 1] = enemy
            end
        end
        wave = next
    end
    return reached, links
end
____exports.Chain = {Walk = Walk}
return ____exports
 end,
["rules.target"] = function(...) 
local ____lualib = require("lualib_bundle")
local __TS__ArraySort = ____lualib.__TS__ArraySort
local ____exports = {}
local function length(x, y)
    return math.sqrt(x * x + y * y)
end
local function Nearest(run, x, y, range, skip)
    local target = nil
    local best = range
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and (skip == nil or skip[enemy.id] ~= true) then
            local gap = length(enemy.x - x, enemy.y - y)
            if gap <= best and (target == nil or gap < best or enemy.id < target.id) then
                target = enemy
                best = gap
            end
        end
    end
    return target
end
local function ranked(run, score)
    local list = {}
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            list[#list + 1] = enemy
        end
    end
    __TS__ArraySort(
        list,
        function(____, left, right)
            local a = score(left)
            local b = score(right)
            if a ~= b then
                return a > b and -1 or 1
            end
            return left.id < right.id and -1 or 1
        end
    )
    return list
end
local function Farthest(run)
    return ranked(
        run,
        function(enemy) return length(enemy.x, enemy.y) end
    )
end
local function Toughest(run)
    return ranked(
        run,
        function(enemy) return enemy.hp end
    )
end
local function ByID(run, id)
    if id == nil then
        return nil
    end
    for ____, enemy in ipairs(run.enemies) do
        if enemy.id == id and enemy.hp > 0 then
            return enemy
        end
    end
    return nil
end
____exports.Target = {Nearest = Nearest, Farthest = Farthest, Toughest = Toughest, ByID = ByID}
return ____exports
 end,
["rules.units"] = function(...) 
local ____exports = {}
local function Add(run, unit)
    run.nextUnitID = (run.nextUnitID or 0) + 1
    unit.id = run.nextUnitID
    if run.units == nil then
        run.units = {}
    end
    run.units[#run.units + 1] = unit
    return unit
end
local function Count(run, kind)
    local count = 0
    for ____, unit in ipairs(run.units or ({})) do
        if unit.kind == kind then
            count = count + 1
        end
    end
    return count
end
local function Clear(run)
    if run.units ~= nil then
        run.units = {}
    end
    if run.beams ~= nil then
        run.beams = {}
    end
end
____exports.Units = {Add = Add, Count = Count, Clear = Clear}
return ____exports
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
    "frostaura",
    "revenge"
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
local DAMAGING = {"thorns", "deflect", "revenge"}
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
        color = {1, 0.6, 0.2},
        paths = {"volcano", "ring"}
    },
    {
        key = "cleave",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_Warrior_Cleave",
        color = {0.8, 0.8, 0.9},
        paths = {"infinite", "knockout"}
    },
    {
        key = "nova",
        kind = "active",
        maximum = 4,
        icon = "Interface\\Icons\\Spell_Frost_FrostNova",
        color = {0.4, 0.7, 1},
        paths = {"zero", "iced"}
    },
    {
        key = "arcane",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_StarFall",
        color = {0.85, 0.45, 1},
        paths = {"blast", "beam"}
    },
    {
        key = "shadow",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt",
        color = {0.6, 0.25, 0.85},
        paths = {"imps", "void"}
    },
    {
        key = "arrows",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Ability_UpgradeMoonGlaive",
        color = {0.85, 0.8, 0.55},
        paths = {"rapid", "needle"}
    },
    {
        key = "lightning",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Nature_ChainLightning",
        color = {0.55, 0.8, 1},
        paths = {"tesla", "surge"}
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
        color = {0.6, 0.9, 1},
        paths = {"glacier", "bite"}
    },
    {
        key = "smite",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Holy_HolySmite",
        color = {1, 0.95, 0.6},
        paths = {"banish", "scorch"}
    },
    {
        key = "knives",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\INV_ThrowingKnife_02",
        color = {0.8, 0.85, 0.8},
        paths = {"big", "wind"}
    },
    {
        key = "axe",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\INV_ThrowingAxe_01",
        color = {0.75, 0.55, 0.35},
        paths = {"dog", "bouncy"}
    },
    {
        key = "starfall",
        kind = "active",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Arcane_StarFire",
        color = {0.7, 0.6, 1},
        paths = {"prickly", "highlight"}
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
        key = "siphon",
        kind = "upgrade",
        maximum = 5,
        icon = "Interface\\Icons\\Spell_Shadow_DeathPact",
        color = {0.75, 0.3, 0.55},
        requires = {"thorns", "deflect"}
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
        color = {0.5, 0.8, 0.3},
        paths = {"venom", "bramble"}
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
        color = {0.4, 0.7, 1},
        paths = {"bulwark", "retribution"}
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
        color = {1, 0.45, 0.3},
        paths = {"wrath", "retaliate"}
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
____exports.Survivor.PATH_DAMAGE = 1.1
____exports.Survivor.BARRIER_PAUSE = 3
____exports.Survivor.BARRIER_REFILL = 20
____exports.Survivor.VENOM_SECONDS = 3
____exports.Survivor.VENOM_THORNS = 0.4
____exports.Survivor.VENOM_POISON = 3
____exports.Survivor.VENOM_JUMP = 40
____exports.Survivor.BRAMBLE_THORNS = 0.6
____exports.Survivor.BULWARK_SHIELD = 10
____exports.Survivor.BULWARK_PAUSE = 1.5
____exports.Survivor.BULWARK_REFILL = 40
____exports.Survivor.RETRIBUTION_REFLECT = 0.25
____exports.Survivor.RETRIBUTION_PAUSE = 4.5
____exports.Survivor.RETRIBUTION_SPARK = 0.25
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
____exports.Survivor.COLOSSUS_DAMAGE = 0.11
____exports.Survivor.BRAMBLE_STEP = 10
____exports.Survivor.BRAMBLE_ROOT = 0.3
____exports.Survivor.PHOENIX_RADIUS = 70
____exports.Survivor.PHOENIX_PUSH = 52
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
____exports.Survivor.IMP_SPEED = 90
____exports.Survivor.IMP_SHARE = 0.6
____exports.Survivor.IMP_RADIUS = 25
____exports.Survivor.IMP_TOUCH = 4
____exports.Survivor.IMP_SECONDS = 3
____exports.Survivor.IMP_MAXIMUM = 6
____exports.Survivor.VOID_KILLS = 10
____exports.Survivor.VOID_CORE = 25
____exports.Survivor.VOID_SHARE = 0.5
____exports.Survivor.VOID_TICK = 0.5
____exports.Survivor.VOID_COOLDOWN = 1.25
____exports.Survivor.VOID_PIERCE = 1
____exports.Survivor.PRICKLY_HIT = 0.8
____exports.Survivor.PRICKLY_PRICK = 0.4
____exports.Survivor.PRICKLY_SECONDS = 3
____exports.Survivor.PRICKLY_REACH = 15
____exports.Survivor.HIGHLIGHT_HIT = 0.5
____exports.Survivor.HIGHLIGHT_MARK = 0.088
____exports.Survivor.HIGHLIGHT_SECONDS = 4
____exports.Survivor.GROUND_TICK = 0.5
____exports.Survivor.RAPID_COOLDOWN = 0.5
____exports.Survivor.RAPID_HIT = 0.5
____exports.Survivor.NEEDLE_HIT = 0.5
____exports.Survivor.NEEDLE_BLEED = 0.1
____exports.Survivor.NEEDLE_SECONDS = 3
____exports.Survivor.VOLCANO_HIT = 0.75
____exports.Survivor.VOLCANO_KILLS = 10
____exports.Survivor.VOLCANO_SECONDS = 4
____exports.Survivor.VOLCANO_EVERY = 0.4
____exports.Survivor.VOLCANO_TURN = math.pi / 6
____exports.Survivor.VOLCANO_RANGE = 45
____exports.Survivor.VOLCANO_SPEED = 150
____exports.Survivor.VOLCANO_SHARE = 0.5
____exports.Survivor.VOLCANO_MAXIMUM = 2
____exports.Survivor.RING_RADIUS = 90
____exports.Survivor.RING_COOLDOWN = 0.5
____exports.Survivor.RING_LAP = 1.2
____exports.Survivor.RING_SIZE = 6
____exports.Survivor.INFINITE_LOBE = 1.4
____exports.Survivor.INFINITE_WIDTH = 12
____exports.Survivor.INFINITE_SHARE = 1.6
____exports.Survivor.INFINITE_PUSH_EVERY = 0.5
____exports.Survivor.INFINITE_LAP = 2
____exports.Survivor.KNOCKOUT_BLOCKS = 2
____exports.Survivor.KNOCKOUT_SHARE = 0.5
____exports.Survivor.KNOCKOUT_COOLDOWN = 1.5
____exports.Survivor.KNOCKOUT_LAP = 0.6
____exports.Survivor.KNOCKOUT_PUSH = 52
____exports.Survivor.KNOCKOUT_GUARD = 2
____exports.Survivor.ZERO_EDGE = 0.85
____exports.Survivor.ZERO_SHARE = 0.5
____exports.Survivor.ZERO_TICK = 0.5
____exports.Survivor.ICED_SECONDS = 2
____exports.Survivor.ICED_FRICTION = 9
____exports.Survivor.ICED_GUARD = 2
____exports.Survivor.TESLA_FIELD = 40
____exports.Survivor.TESLA_TICK = 0.5
____exports.Survivor.TESLA_SHARE = 0.4
____exports.Survivor.TESLA_JUMP = 30
____exports.Survivor.TESLA_DEPTH = 2
____exports.Survivor.SURGE_COOLDOWN = 3
____exports.Survivor.SURGE_SHARE = 0.5
____exports.Survivor.DOG_DELAY = 0.2
____exports.Survivor.DOG_SIZE = 6
____exports.Survivor.BOUNCY_SHARE = 0.5
____exports.Survivor.BOUNCY_HOPS = 10
____exports.Survivor.BOUNCY_RANGE = 70
____exports.Survivor.BOUNCY_SPEED = 400
____exports.Survivor.WRATH_GROWTH = 0.1
____exports.Survivor.WRATH_MAXIMUM = 3
____exports.Survivor.RETALIATE_SHARE = 1.2
____exports.Survivor.RETALIATE_SPEED = 220
____exports.Survivor.RETALIATE_LIFE = 1.5
____exports.Survivor.RETALIATE_HOMING = 8
____exports.Survivor.RETALIATE_KEEP = 8
____exports.Survivor.BANISH_COOLDOWN = 3
____exports.Survivor.SCORCH_HIT = 0.4
____exports.Survivor.SCORCH_SHARE = 0.25
____exports.Survivor.GLACIER_HIT = 0.7
____exports.Survivor.GLACIER_RADIUS = 14
____exports.Survivor.GLACIER_OFFSET = 18
____exports.Survivor.GLACIER_SHARE = 0.5
____exports.Survivor.BITE_HIT = 0.7
____exports.Survivor.BITE_TOUCH = 4
____exports.Survivor.BITE_FIRST = 6
____exports.Survivor.BITE_STEP = 2
____exports.Survivor.BITE_SHARE = 0.2
____exports.Survivor.BIG_SHARE = 1.2
____exports.Survivor.BIG_STUN = 0.25
____exports.Survivor.BIG_GUARD = 8
____exports.Survivor.BIG_COOLDOWN = 2.5
____exports.Survivor.BIG_SIZE = 3
____exports.Survivor.BIG_PIERCE = 3
____exports.Survivor.WIND_HIT = 0.7
____exports.Survivor.WIND_MAXIMUM = 3
____exports.Survivor.WIND_GUARD = 2
____exports.Survivor.BLAST_SHARE = 0.5
____exports.Survivor.BLAST_RADIUS = 50
____exports.Survivor.BLAST_STEP = 6
____exports.Survivor.BEAM_SHARE = 0.7
____exports.Survivor.BEAM_TICK = 0.2
____exports.Survivor.BEAM_WIDTH = 8
____exports.Survivor.BEAM_RETARGET = 0.5
____exports.Survivor.STATUSES = {
    burn = {time = "burn", power = "burnDps", rule = "strongest"},
    poison = {time = "poison", power = "poisonDps", rule = "replace"},
    star = {time = "star", power = "starDps", rule = "strongest", undying = true},
    mark = {time = "mark", power = "markBonus", rule = "replace"},
    bleed = {
        time = "bleed",
        power = "bleedDps",
        stacks = "bleedStacks",
        rule = "stack",
        undying = true
    },
    scorch = {time = "scorch", power = "scorchDps", rule = "strongest"},
    iced = {time = "iced", rule = "refresh", undying = true}
}
____exports.Survivor.STATUS_ORDER = {
    "burn",
    "poison",
    "star",
    "mark",
    "bleed",
    "scorch",
    "iced"
}
____exports.Survivor.NOVA_SLOW_SECONDS = 2
____exports.Survivor.NOVA_SLOW_FACTOR = 0.45
____exports.Survivor.CLEAVE_KNOCKBACK = 13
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
____exports.Survivor.QUAKE_PUSH = 8
____exports.Survivor.CHILL_FACTOR = 0.7
____exports.Survivor.SLOW_FLOOR = 0.4
____exports.Survivor.FORCE_RESPONSE_BASE = 24
____exports.Survivor.FORCE_RESPONSE_MIN = 0.5
____exports.Survivor.FORCE_RESPONSE_MAX = 1
____exports.Survivor.STEADY_FROM = 720
____exports.Survivor.STEADY_SPAN = 240
____exports.Survivor.FRICTION = 15
____exports.Survivor.SLIDE_REST = 1
____exports.Survivor.MAX_FORCE_SPEED = 600
____exports.Survivor.MAXIMUM_FIELDS = 8
____exports.Survivor.FORCES = {
    cleave = {kind = "impulse", pixels = ____exports.Survivor.CLEAVE_KNOCKBACK},
    quake = {kind = "impulse", pixels = ____exports.Survivor.QUAKE_PUSH},
    phoenix = {kind = "impulse", pixels = ____exports.Survivor.PHOENIX_PUSH},
    bramble = {kind = "hold", seconds = ____exports.Survivor.BRAMBLE_ROOT, timer = "root", once = true},
    nova = {kind = "slow", seconds = ____exports.Survivor.NOVA_SLOW_SECONDS, factor = ____exports.Survivor.NOVA_SLOW_FACTOR, timer = "slow"},
    icelance = {kind = "slow", seconds = 1, factor = ____exports.Survivor.NOVA_SLOW_FACTOR, timer = "slow"},
    chill = {kind = "slow", seconds = 1, factor = ____exports.Survivor.CHILL_FACTOR, timer = "chill"},
    void = {kind = "pull", speed = 80, radius = 90, seconds = 2},
    shockwave = {kind = "ring", pixels = 26, radius = 1, seconds = 0.3},
    knockout = {kind = "impulse", pixels = ____exports.Survivor.KNOCKOUT_PUSH, friction = 3, guard = ____exports.Survivor.KNOCKOUT_GUARD},
    slip = {kind = "impulse", pixels = 20, friction = ____exports.Survivor.ICED_FRICTION, guard = ____exports.Survivor.ICED_GUARD},
    dog = {kind = "impulse", pixels = 52},
    infinite = {kind = "impulse", pixels = 13},
    drag = {kind = "toward", friction = 5.2},
    stun = {kind = "hold", seconds = ____exports.Survivor.BIG_STUN, timer = "stun", guard = ____exports.Survivor.BIG_GUARD},
    glacier = {kind = "wall", radius = ____exports.Survivor.GLACIER_RADIUS, seconds = 1.5, cap = 4},
    wind = {
        kind = "vortex",
        radius = 50,
        seconds = 0.5,
        speed = 52,
        spin = 2.5,
        throw = 65,
        friction = 5,
        guard = ____exports.Survivor.WIND_GUARD
    },
    zero = {kind = "gradient", radius = 1, seconds = math.huge, edge = ____exports.Survivor.ZERO_EDGE}
}
____exports.Survivor.FORCE_KEYS = {
    "cleave",
    "quake",
    "phoenix",
    "bramble",
    "nova",
    "icelance",
    "chill",
    "void",
    "shockwave",
    "knockout",
    "slip",
    "dog",
    "infinite",
    "drag",
    "stun",
    "glacier",
    "wind",
    "zero"
}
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
["rules.motion"] = function(...) 
local ____lualib = require("lualib_bundle")
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local ____exports = {}
local ____data = require("rules.data")
local Survivor = ____data.Survivor
local function timer(enemy, name)
    return enemy[name] or 0
end
local function setTimer(enemy, name, seconds)
    enemy[name] = seconds
end
local function Response(enemy)
    local own = math.min(
        Survivor.FORCE_RESPONSE_MAX,
        math.max(Survivor.FORCE_RESPONSE_MIN, enemy.speed / Survivor.FORCE_RESPONSE_BASE)
    )
    return enemy.steady ~= nil and own * enemy.steady or own
end
local function friction(enemy)
    local own = enemy.friction or Survivor.FRICTION
    if (enemy.iced or 0) > 0 then
        return math.min(own, Survivor.ICED_FRICTION)
    end
    return own
end
local function push(enemy, dx, dy, pixels, slip)
    local away = math.max(
        1,
        math.sqrt(dx * dx + dy * dy)
    )
    if slip ~= nil then
        enemy.friction = slip
    end
    local keep = math.exp(-friction(enemy) * Survivor.STEP)
    local speed = pixels * Response(enemy) * (1 - keep) / Survivor.STEP
    enemy.vx = (enemy.vx or 0) + dx / away * speed
    enemy.vy = (enemy.vy or 0) + dy / away * speed
end
local function knock(enemy, x, y, pixels, slip)
    push(
        enemy,
        enemy.x - x,
        enemy.y - y,
        pixels,
        slip
    )
end
local function place(enemy, x, y)
    if math.abs(x) > Survivor.HALF_WIDTH and math.abs(x) > math.abs(enemy.x) then
        x = (x < 0 and -1 or 1) * math.max(
            Survivor.HALF_WIDTH,
            math.abs(enemy.x)
        )
    end
    if math.abs(y) > Survivor.HALF_HEIGHT and math.abs(y) > math.abs(enemy.y) then
        y = (y < 0 and -1 or 1) * math.max(
            Survivor.HALF_HEIGHT,
            math.abs(enemy.y)
        )
    end
    local gap = math.sqrt(x * x + y * y)
    local contact = Survivor.TOWER_RADIUS + enemy.radius
    if gap < contact then
        local scale = contact / math.max(gap, 0.001)
        x = x * scale
        y = y * scale
    end
    enemy.x = x
    enemy.y = y
end
local function Apply(key, enemy, scale, dx, dy)
    local force = Survivor.FORCES[key]
    local size = scale or 1
    if force.guard ~= nil then
        if enemy.guards == nil then
            enemy.guards = {}
        end
        if (enemy.guards[key] or 0) > 0 then
            return
        end
        enemy.guards[key] = force.guard
    end
    if force.kind == "impulse" then
        if dx ~= nil and dy ~= nil then
            push(
                enemy,
                dx,
                dy,
                force.pixels * size,
                force.friction
            )
        else
            knock(
                enemy,
                0,
                0,
                force.pixels * size,
                force.friction
            )
        end
    elseif force.kind == "hold" then
        if force.once == true then
            if enemy.rooted == true then
                return
            end
            enemy.rooted = true
        end
        setTimer(enemy, force.timer, force.seconds * size * (enemy.steady or 1))
    elseif force.kind == "slow" then
        local name = force.timer
        setTimer(
            enemy,
            name,
            math.max(
                timer(enemy, name),
                force.seconds * size
            )
        )
    end
end
local function Toward(key, enemy, x, y)
    local force = Survivor.FORCES[key]
    local dx = x - enemy.x
    local dy = y - enemy.y
    local apart = math.sqrt(dx * dx + dy * dy)
    if apart < 1 then
        return
    end
    enemy.vx = 0
    enemy.vy = 0
    enemy.friction = force.friction
    local keep = math.exp(-friction(enemy) * Survivor.STEP)
    local speed = 2 * apart * (1 - keep) / Survivor.STEP
    enemy.vx = dx / apart * speed
    enemy.vy = dy / apart * speed
    enemy.stopX = x
    enemy.stopY = y
end
local function closeField(run, field)
    if field.kind == "vortex" then
        local force = Survivor.FORCES[field.key]
        for ____, enemy in ipairs(run.enemies) do
            if enemy.caught == field.id then
                enemy.caught = nil
                if enemy.hp > 0 then
                    local dx = enemy.x - field.x
                    local dy = enemy.y - field.y
                    push(
                        enemy,
                        -dy,
                        dx,
                        force.throw,
                        force.friction
                    )
                    enemy.thrown = true
                end
            end
        end
    end
    run.events[#run.events + 1] = {
        kind = "fieldend",
        field = field.key,
        x = field.x,
        y = field.y,
        radius = field.radius
    }
end
local function Count(run, key)
    local count = 0
    for ____, field in ipairs(run.fields or ({})) do
        if field.key == key then
            count = count + 1
        end
    end
    return count
end
local function closeOldest(run, fields, test)
    do
        local index = 0
        while index < #fields do
            if test(fields[index + 1]) then
                closeField(run, fields[index + 1])
                __TS__ArraySplice(fields, index, 1)
                return true
            end
            index = index + 1
        end
    end
    return false
end
local function Open(run, key, x, y, scale)
    local force = Survivor.FORCES[key]
    local fields = run.fields or ({})
    run.fields = fields
    if force.cap ~= nil and Count(run, key) >= force.cap then
        closeOldest(
            run,
            fields,
            function(field) return field.key == key end
        )
    end
    if #fields >= Survivor.MAXIMUM_FIELDS then
        closeOldest(
            run,
            fields,
            function(field) return field.seconds ~= math.huge end
        )
    end
    run.nextFieldID = (run.nextFieldID or 0) + 1
    local field = {
        id = run.nextFieldID,
        key = key,
        kind = force.kind,
        x = x,
        y = y,
        radius = force.radius * (scale or 1),
        life = force.seconds,
        seconds = force.seconds,
        hits = {}
    }
    fields[#fields + 1] = field
    run.events[#run.events + 1] = {
        kind = "field",
        field = key,
        x = x,
        y = y,
        radius = field.radius
    }
    return field
end
local function Age(run, stepSeconds)
    if run.fields == nil or #run.fields == 0 then
        return
    end
    local kept = {}
    for ____, field in ipairs(run.fields) do
        field.life = field.life - stepSeconds
        if field.life > 1e-9 then
            kept[#kept + 1] = field
        else
            closeField(run, field)
        end
    end
    run.fields = kept
end
local function Reach(field)
    if field.kind == "wall" then
        return field.radius * math.max(0, field.life / field.seconds)
    end
    if field.kind ~= "ring" then
        return field.radius
    end
    return field.radius * math.min(1, 1 - field.life / field.seconds)
end
local function Fields(run, enemy, stepSeconds)
    if enemy.gradient ~= nil then
        enemy.gradient = nil
    end
    if run.fields == nil or #run.fields == 0 then
        return
    end
    for ____, field in ipairs(run.fields) do
        local force = Survivor.FORCES[field.key]
        local dx = enemy.x - field.x
        local dy = enemy.y - field.y
        local apart = math.sqrt(dx * dx + dy * dy)
        if field.kind == "wall" then
        elseif field.kind == "vortex" then
            local caught = enemy.caught == field.id
            local ____temp_2 = force.guard ~= nil
            if ____temp_2 then
                local ____opt_0 = enemy.guards
                ____temp_2 = (____opt_0 and ____opt_0[field.key] or 0) > 0
            end
            local guarded = ____temp_2
            if caught or enemy.caught == nil and enemy.thrown ~= true and not guarded and apart <= field.radius + enemy.radius then
                if not caught and force.guard ~= nil then
                    if enemy.guards == nil then
                        enemy.guards = {}
                    end
                    enemy.guards[field.key] = force.guard
                end
                enemy.caught = field.id
                enemy.vx = 0
                enemy.vy = 0
                local angle = math.atan2(dy, dx) + force.spin * stepSeconds
                local near = math.max(
                    0,
                    apart - force.speed * Response(enemy) * stepSeconds
                )
                place(
                    enemy,
                    field.x + math.cos(angle) * near,
                    field.y + math.sin(angle) * near
                )
            end
        elseif field.kind == "gradient" then
            local reach = Reach(field)
            if apart <= reach then
                local factor = Survivor.SLOW_FLOOR + (force.edge - Survivor.SLOW_FLOOR) * apart / math.max(1, reach)
                enemy.gradient = math.min(enemy.gradient or 1, factor)
            end
        elseif apart <= Reach(field) + enemy.radius then
            if field.kind == "ring" then
                if field.hits[enemy.id] ~= true then
                    field.hits[enemy.id] = true
                    knock(enemy, field.x, field.y, force.pixels)
                end
            elseif apart > 0 then
                local step = force.speed * Response(enemy) * stepSeconds
                local along = field.kind == "pull" and -math.min(step, apart) or step
                place(enemy, enemy.x + dx / apart * along, enemy.y + dy / apart * along)
            end
        end
    end
end
local function Fence(run, enemy)
    if run.fields == nil or #run.fields == 0 then
        return
    end
    for ____, field in ipairs(run.fields) do
        if field.kind == "wall" then
            local dx = enemy.x - field.x
            local dy = enemy.y - field.y
            local apart = math.sqrt(dx * dx + dy * dy)
            local edge = Reach(field) * (enemy.steady or 1) + enemy.radius
            if apart < edge and apart > 0.001 then
                place(enemy, field.x + dx / apart * edge, field.y + dy / apart * edge)
            end
        end
    end
end
local function Clear(run)
    for ____, field in ipairs(run.fields or ({})) do
        closeField(run, field)
    end
    run.fields = {}
end
local function Tick(enemy, stepSeconds)
    enemy.slow = math.max(0, enemy.slow - stepSeconds)
    enemy.root = math.max(0, (enemy.root or 0) - stepSeconds)
    enemy.chill = math.max(0, (enemy.chill or 0) - stepSeconds)
    if enemy.stun ~= nil then
        enemy.stun = math.max(0, enemy.stun - stepSeconds)
    end
    if enemy.guards ~= nil then
        for ____, key in ipairs(Survivor.FORCE_KEYS) do
            local left = enemy.guards[key]
            if left ~= nil then
                enemy.guards[key] = left > stepSeconds and left - stepSeconds or nil
            end
        end
    end
end
local function SpeedFactor(enemy, aura)
    local factor = 1
    for ____, key in ipairs(Survivor.FORCE_KEYS) do
        local force = Survivor.FORCES[key]
        if (force.kind == "hold" or force.kind == "slow") and timer(enemy, force.timer) > 0 then
            if force.kind == "hold" then
                return 0
            end
            factor = math.min(factor, force.factor)
        end
    end
    if aura > 0 then
        factor = math.max(Survivor.SLOW_FLOOR, factor * (1 - aura))
    end
    if enemy.gradient ~= nil then
        factor = math.max(Survivor.SLOW_FLOOR, factor * enemy.gradient)
    end
    return factor
end
local function Walk(enemy, gap, contact, factor, stepSeconds)
    local step = math.min(enemy.speed * stepSeconds * factor, gap - contact)
    local x = enemy.x - enemy.x / gap * step
    local y = enemy.y - enemy.y / gap * step
    enemy.x = x
    enemy.y = y
    return step
end
local function Slide(enemy, stepSeconds)
    local vx = enemy.vx or 0
    local vy = enemy.vy or 0
    if vx == 0 and vy == 0 then
        return
    end
    local fast = math.sqrt(vx * vx + vy * vy)
    if fast > Survivor.MAX_FORCE_SPEED then
        vx = vx / fast * Survivor.MAX_FORCE_SPEED
        vy = vy / fast * Survivor.MAX_FORCE_SPEED
    end
    if enemy.stopX ~= nil and enemy.stopY ~= nil then
        local sx = enemy.stopX - enemy.x
        local sy = enemy.stopY - enemy.y
        if sx * vx + sy * vy <= 0 or sx * sx + sy * sy <= (vx * vx + vy * vy) * stepSeconds * stepSeconds then
            place(enemy, enemy.stopX, enemy.stopY)
            enemy.stopX = nil
            enemy.stopY = nil
            enemy.friction = nil
            enemy.vx = 0
            enemy.vy = 0
            return
        end
    end
    place(enemy, enemy.x + vx * stepSeconds, enemy.y + vy * stepSeconds)
    local keep = math.exp(-friction(enemy) * stepSeconds)
    vx = vx * keep
    vy = vy * keep
    if vx * vx + vy * vy < Survivor.SLIDE_REST * Survivor.SLIDE_REST then
        vx = 0
        vy = 0
        if enemy.friction ~= nil then
            enemy.friction = nil
        end
        if enemy.thrown ~= nil then
            enemy.thrown = nil
        end
        if enemy.stopX ~= nil then
            enemy.stopX = nil
            enemy.stopY = nil
        end
    end
    enemy.vx = vx
    enemy.vy = vy
end
____exports.Motion = {
    Apply = Apply,
    Open = Open,
    Age = Age,
    Reach = Reach,
    Fields = Fields,
    Fence = Fence,
    Clear = Clear,
    Count = Count,
    Tick = Tick,
    SpeedFactor = SpeedFactor,
    Walk = Walk,
    Slide = Slide,
    Response = Response,
    Toward = Toward
}
return ____exports
 end,
["rules.rules"] = function(...) 
local ____lualib = require("lualib_bundle")
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local ____exports = {}
local emit, turnBack
local ____data = require("rules.data")
local Survivor = ____data.Survivor
local ____mathx = require("rules.mathx")
local mod = ____mathx.mod
local clamp = ____mathx.clamp
local ____motion = require("rules.motion")
local Motion = ____motion.Motion
local ____status = require("rules.status")
local Status = ____status.Status
local ____areas = require("rules.areas")
local Areas = ____areas.Areas
local ____chain = require("rules.chain")
local Chain = ____chain.Chain
local ____target = require("rules.target")
local Target = ____target.Target
local ____units = require("rules.units")
local Units = ____units.Units
function emit(run, event)
    run.events[#run.events + 1] = event
end
function turnBack(run, projectile)
    local bounce = projectile.bounce
    bounce.back = true
    bounce.target = nil
    local last = Target.ByID(run, bounce.chain[#bounce.chain])
    if last == nil then
        return
    end
    local points = {}
    for ____, id in ipairs(bounce.chain) do
        local enemy = Target.ByID(run, id)
        if enemy ~= nil and enemy ~= last then
            points[#points + 1] = {enemy.x, enemy.y, last.x, last.y}
            Motion.Toward("drag", enemy, last.x, last.y)
        end
    end
    if #points > 0 then
        emit(run, {kind = "drag", points = points})
    end
end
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
local function pathDamage(run, key)
    return run.paths ~= nil and run.paths[key] ~= nil and Survivor.PATH_DAMAGE or 1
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
local function fillShield(run)
    local defense = Survivor.DefenseStats(run)
    run.shield = defense.shield
    local ____run_1 = run
    local ____defense_bulwark_0
    if defense.bulwark then
        ____defense_bulwark_0 = true
    else
        ____defense_bulwark_0 = nil
    end
    ____run_1.shieldWhole = ____defense_bulwark_0
    run.shieldLong = nil
end
local function addRingBolt(run, stats)
    Units.Add(run, {
        id = 0,
        kind = "ringbolt",
        x = 0,
        y = 0,
        angle = 0,
        radius = Survivor.RING_SIZE,
        damage = stats.damage,
        life = math.huge,
        timer = 0,
        hits = {},
        left = stats.pierce or 0
    })
end
local function fillRing(run)
    local stats = Survivor.WeaponStats(run, "bolt")
    do
        local bolt = Units.Count(run, "ringbolt") + 1
        while bolt <= stats.count do
            addRingBolt(run, stats)
            bolt = bolt + 1
        end
    end
    local count = Units.Count(run, "ringbolt")
    local ring = 0
    for ____, unit in ipairs(run.units or ({})) do
        if unit.kind == "ringbolt" then
            unit.angle = (run.ringPhase or 0) + 2 * math.pi * ring / count
            unit.x = math.cos(unit.angle) * Survivor.RING_RADIUS * area(run)
            unit.y = math.sin(unit.angle) * Survivor.RING_RADIUS * area(run)
            ring = ring + 1
        end
    end
    run.cooldowns.bolt = stats.cooldown
end
Survivor.DefenseStats = function(run)
    local items = run.items
    local barrier = items.barrier or 0
    local bulwark = Survivor.PathLevel(run, "bulwark") > 0
    local retribution = Survivor.PathLevel(run, "retribution") > 0
    local shield = barrier * (bulwark and Survivor.BULWARK_SHIELD or 15)
    local laststand = items.laststand or 0
    local frost = items.frostaura or 0
    local elements = run.elements or ({})
    local undying = items.undying or 0
    local phoenix = Survivor.PathLevel(run, "phoenix")
    local eternal = Survivor.PathLevel(run, "eternal")
    local venom = Survivor.PathLevel(run, "venom")
    local bramble = Survivor.PathLevel(run, "bramble")
    local thorns = venom > 0 and Survivor.VENOM_THORNS or (bramble > 0 and Survivor.BRAMBLE_THORNS or 1)
    return {
        armor = 0.85 ^ (items.armor or 0),
        deflect = math.min(0.6, 0.1 * (items.deflect or 0)),
        reflect = elements.deflect == "arcane" and 3.5 or 3,
        thorns = 5 * (items.thorns or 0) * thorns * might(run) * pathDamage(run, "thorns"),
        shield = shield,
        shieldPause = (bulwark and Survivor.BULWARK_PAUSE or Survivor.BARRIER_PAUSE) * haste(run),
        shieldRefill = (bulwark and Survivor.BULWARK_REFILL or Survivor.BARRIER_REFILL) / haste(run),
        shieldBreakPause = (retribution and Survivor.RETRIBUTION_PAUSE or (bulwark and Survivor.BULWARK_PAUSE or Survivor.BARRIER_PAUSE)) * haste(run),
        bulwark = bulwark and shield > 0,
        shieldReflect = retribution and Survivor.RETRIBUTION_REFLECT * might(run) * pathDamage(run, "barrier") or 0,
        leech = 0.6 * (items.leech or 0),
        venom = Survivor.VENOM_POISON * venom * might(run) * pathDamage(run, "thorns"),
        bramble = (Survivor.BRAMBLE_STEP * bramble + Survivor.TOWER_RADIUS) * area(run) - Survivor.TOWER_RADIUS + (elements.thorns == "arcane" and 10 or 0),
        root = Survivor.BRAMBLE_ROOT * bramble,
        siphon = 0.04 * (items.siphon or 0),
        retribution = retribution and shield * might(run) * pathDamage(run, "barrier") or 0,
        overgrowth = 0.1 * (items.overgrowth or 0) * run.maxHp,
        revenge = 12 * (items.revenge or 0) * might(run) * pathDamage(run, "revenge"),
        revengeThreshold = (elements.revenge == "arcane" and 24 or Survivor.REVENGE_THRESHOLD) * haste(run),
        laststandTaken = 1 - 0.1 * laststand,
        laststandHealing = 1 + 0.5 * laststand,
        frostRadius = frost > 0 and (45 + 5 * frost) * area(run) or 0,
        frostSlow = 0.08 * frost,
        undying = (Survivor.UNDYING_HEALTH[undying] or 0) * (eternal > 0 and Survivor.ETERNAL_HEALTH or 1),
        undyingSafe = phoenix > 0 and 0 or (Survivor.UNDYING_SECONDS[undying] or 0),
        phoenix = Survivor.PHOENIX_SHARE * phoenix * run.maxHp * might(run) * pathDamage(run, "undying"),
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
        stats.damage = stats.damage * might(run) * pathDamage(run, key)
        stats.cooldown = stats.cooldown * haste(run)
        stats.count = stats.count + (run.items.volley or 0)
        if ranged.fire == "projectile" then
            stats.pierce = (stats.pierce or 0) + (run.items.pierce or 0)
        end
        if key == "shadow" and Survivor.PathLevel(run, "imps") > 0 then
            stats.pierce = 0
        end
        if key == "shadow" and Survivor.PathLevel(run, "void") > 0 then
            stats.cooldown = stats.cooldown * Survivor.VOID_COOLDOWN
            stats.pierce = math.max(0, stats.pierce - Survivor.VOID_PIERCE)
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
        if key == "starfall" and Survivor.PathLevel(run, "prickly") > 0 then
            stats.prick = stats.damage * Survivor.PRICKLY_PRICK
            stats.damage = stats.damage * Survivor.PRICKLY_HIT
            stats.radius = nil
        elseif key == "starfall" and Survivor.PathLevel(run, "highlight") > 0 then
            stats.mark = Survivor.HIGHLIGHT_MARK * level * might(run)
            stats.damage = stats.damage * Survivor.HIGHLIGHT_HIT
        end
        local volley = run.items.volley or 0
        if key == "arrows" and Survivor.PathLevel(run, "rapid") > 0 then
            stats.cooldown = stats.cooldown * Survivor.RAPID_COOLDOWN
            stats.damage = stats.damage * Survivor.RAPID_HIT
        elseif key == "arrows" and Survivor.PathLevel(run, "needle") > 0 then
            stats.plain = stats.damage
            stats.bleed = stats.damage * Survivor.NEEDLE_BLEED
            stats.damage = stats.damage * Survivor.NEEDLE_HIT
        elseif key == "bolt" and Survivor.PathLevel(run, "volcano") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.VOLCANO_HIT
        elseif key == "bolt" and Survivor.PathLevel(run, "ring") > 0 then
            stats.cooldown = stats.cooldown * Survivor.RING_COOLDOWN
        elseif key == "lightning" and Survivor.PathLevel(run, "surge") > 0 then
            stats.cooldown = stats.cooldown * Survivor.SURGE_COOLDOWN
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.SURGE_SHARE
        elseif key == "axe" and Survivor.PathLevel(run, "bouncy") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.BOUNCY_SHARE
        elseif key == "smite" and Survivor.PathLevel(run, "banish") > 0 then
            stats.cooldown = stats.cooldown * Survivor.BANISH_COOLDOWN
            stats.count = 1 + volley
            stats.radius = nil
        elseif key == "smite" and Survivor.PathLevel(run, "scorch") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.SCORCH_HIT
            stats.radius = nil
        elseif key == "icelance" and Survivor.PathLevel(run, "glacier") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.GLACIER_HIT
        elseif key == "icelance" and Survivor.PathLevel(run, "bite") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.BITE_HIT
            stats.pierce = 0
        elseif key == "knives" and Survivor.PathLevel(run, "big") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * (stats.count - volley) * Survivor.BIG_SHARE
            stats.cooldown = stats.cooldown * Survivor.BIG_COOLDOWN
            stats.count = 1 + volley
            stats.pierce = Survivor.BIG_PIERCE + (run.items.pierce or 0)
        elseif key == "knives" and Survivor.PathLevel(run, "wind") > 0 then
            stats.plain = stats.damage
            stats.damage = stats.damage * Survivor.WIND_HIT
        end
        if stats.radius ~= nil then
            stats.radius = stats.radius * area(run) * focus
        end
        stats.shots = stats.count
        return stats
    elseif key == "cleave" then
        local knockout = Survivor.PathLevel(run, "knockout") > 0
        return {
            damage = (9 + 5 * (level - 1)) * might(run) * pathDamage(run, key),
            cooldown = 1.5 * 0.9 ^ (level - 1) * haste(run) * (knockout and Survivor.KNOCKOUT_COOLDOWN or 1),
            radius = (36 + 5 * level) * area(run) * focus,
            count = knockout and Survivor.KNOCKOUT_BLOCKS + (run.items.volley or 0) or nil
        }
    end
    return {
        damage = (5 + 4 * (level - 1)) * might(run) * pathDamage(run, key),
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
Survivor.Frenzy = function(time)
    if time <= Survivor.FRENZY_FROM then
        return 1
    end
    local steepMinutes = (math.min(time, Survivor.FRENZY_GENTLE_FROM) - Survivor.FRENZY_FROM) / 60
    local gentleMinutes = math.max(0, time - Survivor.FRENZY_GENTLE_FROM) / 60
    return Survivor.FRENZY_GROWTH ^ steepMinutes * Survivor.FRENZY_GENTLE_GROWTH ^ gentleMinutes
end
Survivor.Difficulty = function(time) return math.max(0.16, 1.05 - time * 0.0065), (1 + time / 50 + (time / 70) ^ 2.1) * Survivor.Frenzy(time) end
Survivor.Steadiness = function(time)
    return time <= Survivor.STEADY_FROM and 1 or 1 / (1 + (time - Survivor.STEADY_FROM) / Survivor.STEADY_SPAN)
end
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
    local steady = Survivor.Steadiness(run.time)
    if steady < 1 then
        run.enemies[#run.enemies].steady = steady
    end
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
local function poisonJump(run, dead)
    local target
    local best = Survivor.VENOM_JUMP
    for ____, enemy in ipairs(run.enemies) do
        if enemy ~= dead and enemy.hp > 0 then
            local gap = math.sqrt((enemy.x - dead.x) ^ 2 + (enemy.y - dead.y) ^ 2) - enemy.radius
            if gap <= best and (target == nil or gap < best or enemy.id < target.id) then
                target = enemy
                best = gap
            end
        end
    end
    if target == nil then
        return
    end
    if (target.poison or 0) <= dead.poison then
        target.poison = dead.poison
        target.poisonDps = dead.poisonDps
        target.jumped = true
    end
    emit(run, {kind = "poisonjump", points = {{dead.x, dead.y}, {target.x, target.y}}})
end
local function hurtEnemy(run, enemy, damage, source)
    if enemy.hp <= 0 then
        return 0
    end
    if (enemy.mark or 0) > 0 and source ~= "starfall" then
        damage = damage * (1 + enemy.markBonus)
    end
    local dealt = math.min(damage, enemy.hp)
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
        if (enemy.poison or 0) > 0 and enemy.jumped ~= true then
            poisonJump(run, enemy)
        end
    else
        emit(run, {kind = "hit", x = enemy.x, y = enemy.y})
    end
    return dealt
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
        if ability == "barrier" then
            fillShield(run)
        end
        if choice.key == "ring" then
            fillRing(run)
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
        if choice.key == "barrier" then
            fillShield(run)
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
local function burn(enemy, dps, seconds)
    Status.Apply(enemy, "burn", seconds, dps)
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
                Motion.Apply("quake", enemy)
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
local function applyHit(run, enemy, damage, hit)
    if enemy.hp <= 0 then
        return 0
    end
    local ____temp_2
    if hit ~= nil then
        ____temp_2 = hit.source
    else
        ____temp_2 = nil
    end
    local source = ____temp_2
    local ____temp_3
    if hit ~= nil then
        ____temp_3 = hit.rate
    else
        ____temp_3 = nil
    end
    local rate = ____temp_3
    local ____temp_4
    if hit ~= nil then
        ____temp_4 = hit.as
    else
        ____temp_4 = nil
    end
    local as = ____temp_4
    local x = enemy.x
    local y = enemy.y
    local dealt = hurtEnemy(run, enemy, damage, source)
    if hit ~= nil and hit.dx ~= nil and enemy.hp > 0 and (enemy.iced or 0) > 0 then
        Motion.Apply(
            "slip",
            enemy,
            1,
            hit.dx,
            hit.dy
        )
    end
    local ____temp_5
    if source ~= nil and run.elements ~= nil then
        ____temp_5 = run.elements[source]
    else
        ____temp_5 = nil
    end
    local element = ____temp_5
    if element == nil then
        return dealt
    end
    if hit ~= nil and hit.size ~= nil then
        damage = hit.size
    end
    local kind = as or Survivor.ElementTargetType(source)
    local effects = Survivor.ELEMENT_EFFECTS[element]
    local value = effects ~= nil and effects[kind] or 0
    if element == "fire" and enemy.hp > 0 then
        if kind == "thorns" then
            burn(enemy, value * (rate or 0), Survivor.THORNS_BURN_SECONDS)
        else
            burn(enemy, value * damage / Survivor.BURN_SECONDS, Survivor.BURN_SECONDS)
        end
    elseif element == "frost" and enemy.hp > 0 then
        Motion.Apply("chill", enemy, value)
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
    local hit = source ~= nil and ({source = source}) or nil
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and length(enemy.x - x, enemy.y - y) <= radius + enemy.radius then
            applyHit(run, enemy, damage, hit)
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
    local projectile = {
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
    run.projectiles[#run.projectiles + 1] = projectile
    if key == "arrows" and stats.bleed ~= nil then
        projectile.bleed = stats.bleed
        projectile.look = "needle"
    elseif key == "arrows" and Survivor.PathLevel(run, "rapid") > 0 then
        projectile.look = "rapid"
    elseif key == "icelance" and Survivor.PathLevel(run, "glacier") > 0 then
        projectile.slow = nil
        projectile.glacier = stats.plain * Survivor.GLACIER_SHARE
    elseif key == "icelance" and Survivor.PathLevel(run, "bite") > 0 then
        projectile.bite = stats.plain * Survivor.BITE_SHARE
        projectile.biteCap = Survivor.BITE_FIRST + Survivor.BITE_STEP * (run.items.icelance or 1)
    elseif key == "knives" and Survivor.PathLevel(run, "big") > 0 then
        projectile.radius = spec.radius * Survivor.BIG_SIZE
        projectile.stun = true
        projectile.look = "big"
    elseif key == "knives" and Survivor.PathLevel(run, "wind") > 0 then
        projectile.wind = true
    elseif key == "axe" and Survivor.PathLevel(run, "dog") > 0 then
        projectile.harmless = true
        projectile.look = "bone"
        run.projectiles[#run.projectiles + 1] = {
            weapon = key,
            x = 0,
            y = 0,
            vx = projectile.vx,
            vy = projectile.vy,
            life = spec.life,
            maxLife = spec.life,
            damage = stats.damage,
            radius = Survivor.DOG_SIZE,
            pierce = math.huge,
            hits = {},
            homing = projectile.homing,
            boomerang = spec.boomerang,
            delay = Survivor.DOG_DELAY,
            look = "dog",
            knock = "dog"
        }
    end
end
local function launchBouncy(run, stats, target)
    local away = math.max(
        1,
        distance(target)
    )
    run.projectiles[#run.projectiles + 1] = {
        weapon = "axe",
        x = 0,
        y = 0,
        vx = target.x / away * Survivor.BOUNCY_SPEED,
        vy = target.y / away * Survivor.BOUNCY_SPEED,
        life = 10,
        maxLife = 10,
        damage = stats.damage,
        radius = 8,
        pierce = math.huge,
        hits = {},
        look = "bouncy",
        bounce = {target = target.id, hops = 0, chain = {}, back = false}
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
    if key == "axe" and Survivor.PathLevel(run, "bouncy") > 0 then
        do
            local index = 1
            while index <= count do
                launchBouncy(run, stats, targets[(index - 1) % #targets + 1])
                index = index + 1
            end
        end
    elseif spec.fire == "projectile" then
        local aim = key == "knives" and Survivor.PathLevel(run, "big") > 0 and "nearest" or spec.aim
        if aim == "spiral" then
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
        elseif aim == "spread" then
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
    elseif spec.fire == "chain" and Survivor.PathLevel(run, "surge") > 0 then
        local points = {}
        for ____, enemy in ipairs(targets) do
            if enemy.hp > 0 then
                points[#points + 1] = {enemy.x, enemy.y}
                applyHit(run, enemy, stats.damage, {source = key, followup = true})
            end
        end
        emit(run, {kind = "surge", points = points, weapon = key})
    elseif spec.fire == "chain" then
        local current = targets[1]
        local points = {{0, 0}}
        local struck = {}
        do
            local jump = 1
            while jump <= count do
                struck[current.id] = true
                points[#points + 1] = {current.x, current.y}
                applyHit(run, current, stats.damage, {source = key})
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
    elseif key == "smite" and Survivor.PathLevel(run, "banish") > 0 then
        local toughest = Target.Toughest(run)
        local plain = Survivor.RANGED.smite.stats(run.items.smite).damage * might(run) * pathDamage(run, key)
        do
            local strike = 1
            while strike <= math.min(count, #toughest) do
                local enemy = toughest[strike]
                emit(run, {
                    kind = "banish",
                    x = enemy.x,
                    y = enemy.y,
                    radius = enemy.radius,
                    weapon = key
                })
                applyHit(run, enemy, enemy.hp, {source = key, size = plain})
                strike = strike + 1
            end
        end
    else
        local pool = {}
        local scorch = key == "smite" and Survivor.PathLevel(run, "scorch") > 0
        for ____, enemy in ipairs(targets) do
            if not scorch or (enemy.scorch or 0) <= 0 then
                pool[#pool + 1] = enemy
            end
        end
        local scorched = {}
        if scorch then
            for ____, enemy in ipairs(targets) do
                if (enemy.scorch or 0) > 0 then
                    scorched[#scorched + 1] = enemy
                end
            end
        end
        local strikes = math.min(count, #pool + #scorched)
        do
            local strike = 1
            while strike <= strikes do
                local enemy = #pool > 0 and takeAt(
                    pool,
                    draw(run, #pool)
                ) or takeAt(
                    scorched,
                    draw(run, #scorched)
                )
                if stats.prick ~= nil then
                    applyHit(run, enemy, stats.damage, {source = key})
                    emit(run, {
                        kind = "blast",
                        x = enemy.x,
                        y = enemy.y,
                        radius = enemy.radius,
                        weapon = key
                    })
                    if enemy.hp > 0 then
                        Status.Apply(enemy, "star", Survivor.PRICKLY_SECONDS, stats.prick)
                    end
                elseif scorch then
                    applyHit(run, enemy, stats.damage, {source = key})
                    emit(run, {
                        kind = "blast",
                        x = enemy.x,
                        y = enemy.y,
                        radius = enemy.radius,
                        weapon = key
                    })
                    if enemy.hp > 0 then
                        Status.Apply(enemy, "scorch", math.huge, stats.plain * Survivor.SCORCH_SHARE)
                    end
                else
                    blast(
                        run,
                        enemy.x,
                        enemy.y,
                        stats.radius,
                        stats.damage,
                        key,
                        key
                    )
                    if stats.mark ~= nil then
                        for ____, other in ipairs(run.enemies) do
                            if other.hp > 0 and length(other.x - enemy.x, other.y - enemy.y) <= stats.radius + other.radius then
                                Status.Apply(other, "mark", Survivor.HIGHLIGHT_SECONDS, stats.mark)
                            end
                        end
                    end
                end
                strike = strike + 1
            end
        end
    end
    emit(run, {kind = "shot", weapon = key})
    return true
end
local function steady(run, key)
    return key == "cleave" and Survivor.PathLevel(run, "infinite") > 0 or key == "nova" and Survivor.PathLevel(run, "zero") > 0 or key == "lightning" and Survivor.PathLevel(run, "tesla") > 0 or key == "arcane" and Survivor.PathLevel(run, "beam") > 0
end
local function fire(run, stepSeconds)
    local targets = nil
    for ____, key in ipairs(Survivor.WEAPON_KEYS) do
        local stats = Survivor.WeaponStats(run, key)
        if stats ~= nil and not steady(run, key) then
            run.cooldowns[key] = (run.cooldowns[key] or 0) - stepSeconds
            if run.cooldowns[key] <= 0 then
                if targets == nil then
                    targets = nearest(run)
                end
                if key == "bolt" and Survivor.PathLevel(run, "ring") > 0 then
                    if Units.Count(run, "ringbolt") < stats.count then
                        addRingBolt(run, stats)
                        emit(run, {kind = "shot", weapon = key})
                    end
                    run.cooldowns[key] = stats.cooldown
                elseif key == "arcane" and Survivor.PathLevel(run, "blast") > 0 then
                    local radius = (Survivor.BLAST_RADIUS + Survivor.BLAST_STEP * (run.items.arcane or 1)) * area(run)
                    emit(run, {kind = "arcaneblast", radius = radius, weapon = key})
                    blast(
                        run,
                        0,
                        0,
                        radius,
                        stats.damage * (stats.count or 1) * Survivor.BLAST_SHARE,
                        key,
                        key
                    )
                    run.cooldowns[key] = stats.cooldown
                    targets = nil
                elseif key == "cleave" and Survivor.PathLevel(run, "knockout") > 0 then
                    local inReach = false
                    for ____, enemy in ipairs(targets) do
                        if enemy.hp > 0 and distance(enemy) - enemy.radius <= stats.radius then
                            inReach = true
                        end
                    end
                    if inReach then
                        do
                            local block = 1
                            while block <= stats.count do
                                Units.Add(run, {
                                    id = 0,
                                    kind = "block",
                                    x = 0,
                                    y = 0,
                                    angle = 2 * math.pi * (block - 1) / stats.count,
                                    radius = stats.radius,
                                    damage = stats.damage * Survivor.KNOCKOUT_SHARE,
                                    life = Survivor.KNOCKOUT_LAP,
                                    timer = 0,
                                    hits = {},
                                    left = 0,
                                    slot = block
                                })
                                block = block + 1
                            end
                        end
                        emit(run, {kind = "knockout", radius = stats.radius, weapon = key})
                        run.cooldowns[key] = stats.cooldown
                    end
                elseif Survivor.RANGED[key] ~= nil then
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
                            if key == "nova" and Survivor.PathLevel(run, "iced") > 0 then
                                Status.Apply(enemy, "iced", Survivor.ICED_SECONDS)
                            elseif key == "nova" then
                                Motion.Apply("nova", enemy)
                            end
                            if key == "cleave" and enemy.hp > stats.damage then
                                Motion.Apply("cleave", enemy)
                            end
                            applyHit(run, enemy, stats.damage, {source = key})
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
local function shadowKill(run, enemy, hit)
    if Survivor.PathLevel(run, "imps") > 0 then
        if run.imps == nil then
            run.imps = {}
        end
        if #run.imps >= Survivor.IMP_MAXIMUM then
            takeAt(run.imps, 1)
        end
        run.nextImpID = (run.nextImpID or 0) + 1
        run.imps[#run.imps + 1] = {
            id = run.nextImpID,
            x = enemy.x,
            y = enemy.y,
            damage = hit * Survivor.IMP_SHARE,
            radius = Survivor.IMP_RADIUS * area(run),
            life = Survivor.IMP_SECONDS
        }
        emit(run, {kind = "imp", x = enemy.x, y = enemy.y})
    elseif Survivor.PathLevel(run, "void") > 0 then
        run.voidKills = math.min(Survivor.VOID_KILLS, (run.voidKills or 0) + 1)
        for ____, field in ipairs(run.fields or ({})) do
            if field.key == "void" then
                return
            end
        end
        if run.voidKills < Survivor.VOID_KILLS then
            return
        end
        run.voidKills = 0
        local field = Motion.Open(
            run,
            "void",
            enemy.x,
            enemy.y,
            area(run)
        )
        field.damage = hit * Survivor.VOID_SHARE
        field.core = Survivor.VOID_CORE * area(run)
        field.tickIn = Survivor.VOID_TICK
    end
end
local function moveImps(run, stepSeconds)
    if run.imps == nil or #run.imps == 0 then
        return
    end
    local kept = {}
    for ____, imp in ipairs(run.imps) do
        local target = nil
        local best = math.huge
        for ____, enemy in ipairs(run.enemies) do
            if enemy.hp > 0 then
                local gap = length(enemy.x - imp.x, enemy.y - imp.y)
                if gap < best then
                    target = enemy
                    best = gap
                end
            end
        end
        local alive = true
        if target == nil then
            imp.life = imp.life - stepSeconds
            alive = imp.life > 1e-9
        else
            local touch = target.radius + Survivor.IMP_TOUCH
            local travel = math.min(
                Survivor.IMP_SPEED * stepSeconds,
                math.max(0, best - touch)
            )
            if best > 0 then
                imp.x = imp.x + (target.x - imp.x) / best * travel
                imp.y = imp.y + (target.y - imp.y) / best * travel
            end
            if best - travel <= touch + 1e-9 then
                blast(
                    run,
                    imp.x,
                    imp.y,
                    imp.radius,
                    imp.damage,
                    "imp",
                    "shadow"
                )
                alive = false
            end
        end
        if alive then
            kept[#kept + 1] = imp
        end
    end
    run.imps = kept
end
local function voidCores(run, stepSeconds)
    for ____, field in ipairs(run.fields or ({})) do
        if field.damage ~= nil then
            field.tickIn = field.tickIn - stepSeconds
            if field.tickIn <= 1e-9 then
                field.tickIn = field.tickIn + Survivor.VOID_TICK
                for ____, enemy in ipairs(run.enemies) do
                    if enemy.hp > 0 and length(enemy.x - field.x, enemy.y - field.y) <= field.core + enemy.radius then
                        applyHit(run, enemy, field.damage, {source = "shadow"})
                    end
                end
            end
        end
    end
end
local function starfallMarks(run, stepSeconds)
    for ____, enemy in ipairs(run.enemies) do
        if (enemy.mark or 0) > 0 then
            Status.Tick(enemy, "mark", stepSeconds)
        end
    end
    for ____, carrier in ipairs(run.enemies) do
        if (carrier.star or 0) > 0 and carrier.hp > 0 then
            Status.Tick(carrier, "star", stepSeconds)
            local drawn = run.time >= (carrier.starAt or 0)
            local pricked = false
            for ____, enemy in ipairs(run.enemies) do
                if enemy ~= carrier and enemy.hp > 0 and length(enemy.x - carrier.x, enemy.y - carrier.y) <= carrier.radius + Survivor.PRICKLY_REACH + enemy.radius then
                    local x = enemy.x
                    local y = enemy.y
                    applyHit(run, enemy, carrier.starDps * stepSeconds, {source = "starfall", rate = carrier.starDps, as = "thorns"})
                    if drawn then
                        emit(run, {kind = "prick", points = {{carrier.x, carrier.y}, {x, y}}})
                    end
                    pricked = true
                end
            end
            if drawn and pricked then
                carrier.starAt = run.time + 0.25
            end
        end
    end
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
                    applyHit(run, enemy, zone.damage, {source = zone.weapon})
                    break
                end
            end
        end
    end
end
local function volcanoKill(run, enemy, projectile)
    run.volcanoKills = (run.volcanoKills or 0) + 1
    if run.volcanoKills < Survivor.VOLCANO_KILLS then
        return
    end
    run.volcanoKills = 0
    if Units.Count(run, "volcano") >= Survivor.VOLCANO_MAXIMUM then
        return
    end
    Units.Add(
        run,
        {
            id = 0,
            kind = "volcano",
            x = enemy.x,
            y = enemy.y,
            angle = math.atan2(-enemy.y, -enemy.x),
            radius = 0,
            damage = projectile.damage * Survivor.VOLCANO_SHARE,
            life = Survivor.VOLCANO_SECONDS,
            timer = 0,
            hits = {},
            left = 0
        }
    )
    emit(run, {kind = "volcano", x = enemy.x, y = enemy.y})
end
local function pathHit(run, projectile, enemy, x, y)
    if projectile.bleed ~= nil and enemy.hp > 0 then
        Status.Apply(enemy, "bleed", Survivor.NEEDLE_SECONDS, projectile.bleed)
    end
    if projectile.stun == true and enemy.hp > 0 then
        Motion.Apply("stun", enemy)
    end
    if projectile.knock ~= nil and enemy.hp > 0 then
        Motion.Apply(
            projectile.knock,
            enemy,
            1,
            projectile.vx,
            projectile.vy
        )
    end
    if projectile.glacier ~= nil then
        local away = math.max(
            1,
            length(x, y)
        )
        local offset = math.min(
            away,
            Survivor.GLACIER_OFFSET * area(run)
        )
        local field = Motion.Open(
            run,
            "glacier",
            x - x / away * offset,
            y - y / away * offset,
            area(run)
        )
        for ____, other in ipairs(run.enemies) do
            if other.hp > 0 and Areas.Circle(other, field.x, field.y, field.radius) then
                applyHit(run, other, projectile.glacier, {source = projectile.weapon, followup = true})
            end
        end
        emit(run, {kind = "glacier", x = field.x, y = field.y, radius = field.radius})
        projectile.glacier = nil
    end
    if projectile.bite ~= nil and enemy.hp > 0 then
        local reached, links = Chain.Walk(run, enemy, {range = Survivor.BITE_TOUCH, edge = true, cap = projectile.biteCap})
        local points = {}
        for ____, link in ipairs(links) do
            points[#points + 1] = {link[1].x, link[1].y, link[2].x, link[2].y}
        end
        do
            local index = 2
            while index <= #reached do
                local other = reached[index]
                Motion.Apply("icelance", other, Survivor.RANGED.icelance.slow)
                applyHit(run, other, projectile.bite, {source = projectile.weapon, followup = true})
                index = index + 1
            end
        end
        if #links > 0 then
            emit(run, {kind = "bite", points = points})
        end
    end
    if projectile.wind == true and projectile.followup ~= true and Motion.Count(run, "wind") < Survivor.WIND_MAXIMUM then
        Motion.Open(
            run,
            "wind",
            x,
            y,
            area(run)
        )
        emit(run, {kind = "wind", x = x, y = y})
    end
end
local function moveBouncy(run, projectile, stepSeconds)
    local bounce = projectile.bounce
    local ____bounce_back_6
    if bounce.back then
        ____bounce_back_6 = nil
    else
        ____bounce_back_6 = Target.ByID(run, bounce.target)
    end
    local target = ____bounce_back_6
    if not bounce.back and target == nil then
        target = Target.Nearest(
            run,
            projectile.x,
            projectile.y,
            Survivor.BOUNCY_RANGE * area(run),
            projectile.hits
        )
        if target == nil then
            turnBack(run, projectile)
        else
            bounce.target = target.id
        end
    end
    local tx = target ~= nil and target.x or 0
    local ty = target ~= nil and target.y or 0
    local gap = length(tx - projectile.x, ty - projectile.y)
    local travel = Survivor.BOUNCY_SPEED * stepSeconds
    if gap > 0 then
        projectile.vx = (tx - projectile.x) / gap * Survivor.BOUNCY_SPEED
        projectile.vy = (ty - projectile.y) / gap * Survivor.BOUNCY_SPEED
    end
    local move = math.min(travel, gap)
    if gap > 0 then
        projectile.x = projectile.x + (tx - projectile.x) / gap * move
        projectile.y = projectile.y + (ty - projectile.y) / gap * move
    end
    projectile.life = projectile.life - stepSeconds
    if target == nil then
        return projectile.life > 0 and length(projectile.x, projectile.y) > Survivor.TOWER_RADIUS
    end
    if length(target.x - projectile.x, target.y - projectile.y) <= target.radius + projectile.radius then
        projectile.hits[target.id] = true
        bounce.chain[#bounce.chain + 1] = target.id
        bounce.hops = bounce.hops + 1
        applyHit(run, target, projectile.damage, {source = "axe", dx = projectile.vx, dy = projectile.vy})
        local ____temp_7
        if bounce.hops < Survivor.BOUNCY_HOPS then
            ____temp_7 = Target.Nearest(
                run,
                projectile.x,
                projectile.y,
                Survivor.BOUNCY_RANGE * area(run),
                projectile.hits
            )
        else
            ____temp_7 = nil
        end
        local next = ____temp_7
        if next == nil then
            turnBack(run, projectile)
        else
            bounce.target = next.id
        end
    end
    return projectile.life > 0
end
local function moveProjectiles(run, stepSeconds)
    local kept = {}
    for ____, projectile in ipairs(run.projectiles) do
        do
            local __continue398
            repeat
                if (projectile.delay or 0) > 0 then
                    projectile.delay = math.max(0, projectile.delay - stepSeconds)
                    kept[#kept + 1] = projectile
                    __continue398 = true
                    break
                end
                if projectile.bounce ~= nil then
                    if moveBouncy(run, projectile, stepSeconds) then
                        kept[#kept + 1] = projectile
                    end
                    __continue398 = true
                    break
                end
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
                        local __continue408
                        repeat
                            if projectile.harmless == true then
                                break
                            end
                            if enemy.hp > 0 and not projectile.hits[enemy.id] then
                                local reach = enemy.radius + projectile.radius
                                local dx = enemy.x - projectile.x
                                local dy = enemy.y - projectile.y
                                if dx * dx + dy * dy <= reach * reach then
                                    projectile.hits[enemy.id] = true
                                    if projectile.slow ~= nil then
                                        Motion.Apply("icelance", enemy, projectile.slow)
                                    end
                                    local x = enemy.x
                                    local y = enemy.y
                                    applyHit(run, enemy, projectile.damage, {source = projectile.weapon, dx = projectile.vx, dy = projectile.vy, followup = projectile.followup})
                                    pathHit(
                                        run,
                                        projectile,
                                        enemy,
                                        x,
                                        y
                                    )
                                    if projectile.weapon == "shadow" and enemy.hp <= 0 then
                                        shadowKill(run, enemy, projectile.damage)
                                    end
                                    if projectile.weapon == "bolt" and projectile.followup ~= true and enemy.hp <= 0 and Survivor.PathLevel(run, "volcano") > 0 then
                                        volcanoKill(run, enemy, projectile)
                                    end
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
                                        __continue408 = true
                                        break
                                    end
                                    projectile.pierce = projectile.pierce - 1
                                    if projectile.pierce < 0 then
                                        alive = false
                                        break
                                    end
                                end
                            end
                            __continue408 = true
                        until true
                        if not __continue408 then
                            break
                        end
                    end
                end
                if alive and projectile.life > 0 then
                    kept[#kept + 1] = projectile
                end
                __continue398 = true
            until true
            if not __continue398 then
                break
            end
        end
    end
    run.projectiles = kept
end
local function strikeBack(run, enemy, damage, defense, source)
    local dealt = applyHit(run, enemy, damage, source ~= nil and ({source = source, rate = source == "thorns" and defense.thorns or nil}) or nil)
    if source == "thorns" and defense.venom > 0 and enemy.hp > 0 then
        Status.Apply(enemy, "poison", Survivor.VENOM_SECONDS, defense.venom)
        enemy.jumped = nil
    end
    if defense.siphon > 0 then
        heal(run, dealt * defense.siphon, defense)
    end
end
local function reflectShield(run, attackers, dealt, absorbed, defense)
    local total = 0
    for ____, amount in ipairs(dealt) do
        total = total + amount
    end
    if total <= 0 then
        return
    end
    local share = absorbed / total
    do
        local i = 0
        while i < #attackers do
            local enemy = attackers[i + 1]
            if enemy.hp > 0 then
                if (enemy.spark or 0) <= run.time then
                    enemy.spark = run.time + Survivor.RETRIBUTION_SPARK
                    emit(run, {kind = "shieldspark", points = {{0, 0}, {enemy.x, enemy.y}}})
                end
                applyHit(run, enemy, dealt[i + 1] * share * defense.shieldReflect)
            end
            i = i + 1
        end
    end
end
local function remember(run, enemy)
    local list = {}
    for ____, id in ipairs(run.attackers or ({})) do
        if id ~= enemy.id then
            list[#list + 1] = id
        end
    end
    list[#list + 1] = enemy.id
    while #list > Survivor.RETALIATE_KEEP do
        takeAt(list, 1)
    end
    run.attackers = list
end
local function retaliate(run, strength)
    local targets = {}
    local list = run.attackers or ({})
    do
        local index = #list
        while index >= 1 do
            local enemy = Target.ByID(run, list[index])
            if enemy ~= nil then
                targets[#targets + 1] = enemy
            end
            index = index - 1
        end
    end
    if #targets == 0 then
        for ____, enemy in ipairs(nearest(run)) do
            targets[#targets + 1] = enemy
        end
    end
    if #targets == 0 then
        return
    end
    local bolts = (run.items.revenge or 0) + 1
    do
        local bolt = 1
        while bolt <= bolts do
            local enemy = targets[(bolt - 1) % #targets + 1]
            local angle = math.atan2(enemy.y, enemy.x)
            run.projectiles[#run.projectiles + 1] = {
                weapon = "revenge",
                x = 0,
                y = 0,
                vx = math.cos(angle) * Survivor.RETALIATE_SPEED,
                vy = math.sin(angle) * Survivor.RETALIATE_SPEED,
                life = Survivor.RETALIATE_LIFE,
                maxLife = Survivor.RETALIATE_LIFE,
                damage = strength * Survivor.RETALIATE_SHARE,
                radius = 6,
                pierce = 0,
                hits = {},
                homing = Survivor.RETALIATE_HOMING,
                look = "retaliate"
            }
            bolt = bolt + 1
        end
    end
    emit(run, {kind = "retaliate"})
end
local function moveEnemies(run, stepSeconds)
    local defense = Survivor.DefenseStats(run)
    local touching = false
    local incoming = 0
    local kept = {}
    local attackers = {}
    local dealt = {}
    for ____, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            enemy.flash = math.max(0, enemy.flash - stepSeconds)
            Motion.Tick(enemy, stepSeconds)
            if (enemy.poison or 0) > 0 then
                Status.Tick(enemy, "poison", stepSeconds)
                strikeBack(run, enemy, enemy.poisonDps * stepSeconds, defense)
            end
            if (enemy.burn or 0) > 0 and enemy.hp > 0 then
                Status.Tick(enemy, "burn", stepSeconds)
                hurtEnemy(run, enemy, enemy.burnDps * stepSeconds)
            end
            if (enemy.bleed or 0) > 0 and enemy.hp > 0 then
                local bleeding = Status.Get(enemy, "bleed")
                Status.Tick(enemy, "bleed", stepSeconds)
                hurtEnemy(run, enemy, bleeding * stepSeconds)
            end
            if (enemy.scorch or 0) > 0 and enemy.hp > 0 then
                applyHit(run, enemy, enemy.scorchDps * stepSeconds, {source = "smite", rate = enemy.scorchDps, as = "thorns"})
            end
            if (enemy.iced or 0) > 0 then
                Status.Tick(enemy, "iced", stepSeconds)
            end
        end
        if enemy.hp > 0 then
            Motion.Slide(enemy, stepSeconds)
            Motion.Fields(run, enemy, stepSeconds)
            local gap = distance(enemy)
            local contact = Survivor.TOWER_RADIUS + enemy.radius
            if gap > contact then
                local inAura = defense.frostSlow > 0 and gap - enemy.radius <= Survivor.TOWER_RADIUS + defense.frostRadius
                local factor = Motion.SpeedFactor(enemy, inAura and defense.frostSlow or 0)
                local step = Motion.Walk(
                    enemy,
                    gap,
                    contact,
                    factor,
                    stepSeconds
                )
                Motion.Fence(run, enemy)
                if defense.thorns > 0 and defense.bramble > 0 and gap - step - contact <= defense.bramble then
                    if defense.root > 0 then
                        Motion.Apply(
                            "bramble",
                            enemy,
                            Survivor.PathLevel(run, "bramble")
                        )
                    end
                    strikeBack(
                        run,
                        enemy,
                        defense.thorns * stepSeconds,
                        defense,
                        "thorns"
                    )
                end
            else
                touching = true
                if Survivor.PathLevel(run, "retaliate") > 0 then
                    remember(run, enemy)
                end
                local damage = enemy.damage * defense.armor * stepSeconds
                local deflected = damage * defense.deflect
                incoming = incoming + damage - deflected
                if defense.shieldReflect > 0 then
                    attackers[#attackers + 1] = enemy
                    dealt[#dealt + 1] = damage - deflected
                end
                if deflected > 0 then
                    strikeBack(
                        run,
                        enemy,
                        deflected * defense.reflect,
                        defense,
                        "deflect"
                    )
                end
                if defense.thorns > 0 and enemy.hp > 0 then
                    strikeBack(
                        run,
                        enemy,
                        defense.thorns * stepSeconds,
                        defense,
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
        local rest = incoming - absorbed
        if absorbed > 0 and absorbed == run.shield and defense.shield > 0 then
            emit(run, {kind = "shieldbreak"})
            broke = true
            if run.shieldWhole and rest > 0 then
                rest = 0
                emit(run, {kind = "shieldblock"})
            end
            run.shieldWhole = nil
        end
        run.shield = run.shield - absorbed
        local green = math.min(run.overgrowth, rest)
        run.overgrowth = run.overgrowth - green
        run.hp = run.hp - (rest - green)
        if broke and defense.shieldBreakPause > defense.shieldPause then
            run.shieldPause = defense.shieldBreakPause
            run.shieldLong = true
        elseif run.shieldLong then
            run.shieldPause = math.max(run.shieldPause, defense.shieldPause)
        else
            run.shieldPause = defense.shieldPause
        end
        if defense.revenge > 0 then
            run.revengeCharge = math.min(defense.revengeThreshold, run.revengeCharge + incoming)
        end
        if absorbed > 0 and defense.shieldReflect > 0 then
            reflectShield(
                run,
                attackers,
                dealt,
                absorbed,
                defense
            )
        end
    else
        run.shieldPause = math.max(0, run.shieldPause - stepSeconds)
        if run.shieldPause == 0 then
            run.shieldLong = nil
            local full = run.shield >= defense.shield
            run.shield = math.min(defense.shield, run.shield + defense.shieldRefill * stepSeconds)
            if defense.bulwark and not full and run.shield >= defense.shield then
                run.shieldWhole = true
                emit(run, {kind = "shieldfull"})
            end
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
        local strength = defense.revenge
        if Survivor.PathLevel(run, "wrath") > 0 then
            strength = strength * math.min(Survivor.WRATH_MAXIMUM, 1 + Survivor.WRATH_GROWTH * (run.time - (run.revengeAt or 0)))
        end
        run.revengeAt = run.time
        if Survivor.PathLevel(run, "retaliate") > 0 then
            retaliate(run, strength)
        else
            blast(
                run,
                0,
                0,
                radius,
                strength,
                "revenge",
                "revenge"
            )
        end
        if element == "storm" and Survivor.PathLevel(run, "retaliate") <= 0 then
            local chained = 0
            for ____, enemy in ipairs(nearest(run)) do
                if chained >= Survivor.ARC_REVENGE then
                    break
                end
                if distance(enemy) - enemy.radius > radius then
                    chained = chained + 1
                    local x = enemy.x
                    local y = enemy.y
                    hurtEnemy(run, enemy, strength * Survivor.ELEMENT_EFFECTS.storm.revenge)
                    emit(run, {kind = "zap", points = {{0, 0}, {x, y}}, element = "storm"})
                end
            end
        end
    end
    return touching
end
local function moveUnits(run, stepSeconds)
    if run.units == nil or #run.units == 0 then
        return
    end
    local reach = area(run)
    local rings = 0
    for ____, unit in ipairs(run.units) do
        if unit.kind == "ringbolt" then
            rings = rings + 1
        end
    end
    run.ringPhase = (run.ringPhase or 0) + 2 * math.pi / Survivor.RING_LAP * stepSeconds
    local kept = {}
    local ring = 0
    for ____, unit in ipairs(run.units) do
        local alive = true
        if unit.kind == "volcano" then
            unit.timer = unit.timer - stepSeconds
            if unit.timer <= 1e-9 then
                unit.timer = unit.timer + Survivor.VOLCANO_EVERY
                unit.angle = unit.angle - Survivor.VOLCANO_TURN
                local life = Survivor.VOLCANO_RANGE / Survivor.VOLCANO_SPEED
                run.projectiles[#run.projectiles + 1] = {
                    weapon = "bolt",
                    x = unit.x,
                    y = unit.y,
                    vx = math.cos(unit.angle) * Survivor.VOLCANO_SPEED,
                    vy = math.sin(unit.angle) * Survivor.VOLCANO_SPEED,
                    life = life,
                    maxLife = life,
                    damage = unit.damage,
                    radius = 6,
                    pierce = 0,
                    hits = {},
                    followup = true,
                    look = "fireball"
                }
            end
            unit.life = unit.life - stepSeconds
            alive = unit.life > 1e-9
        elseif unit.kind == "ringbolt" then
            ring = ring + 1
            unit.angle = run.ringPhase + 2 * math.pi * (ring - 1) / rings
            unit.x = math.cos(unit.angle) * Survivor.RING_RADIUS * reach
            unit.y = math.sin(unit.angle) * Survivor.RING_RADIUS * reach
            for ____, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and unit.hits[enemy.id] ~= true and Areas.Circle(enemy, unit.x, unit.y, unit.radius) then
                    unit.hits[enemy.id] = true
                    applyHit(run, enemy, unit.damage, {source = "bolt", dx = -unit.y, dy = unit.x})
                    unit.left = unit.left - 1
                    if unit.left < 0 then
                        alive = false
                        break
                    end
                end
            end
        else
            local sweep = 2 * math.pi / Survivor.KNOCKOUT_LAP * math.min(stepSeconds, unit.life)
            for ____, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and unit.hits[enemy.id] ~= true and distance(enemy) - enemy.radius <= unit.radius then
                    local behind = mod(
                        math.atan2(enemy.y, enemy.x) - unit.angle,
                        2 * math.pi
                    )
                    if behind <= sweep then
                        unit.hits[enemy.id] = true
                        applyHit(run, enemy, unit.damage, {source = "cleave"})
                        if enemy.hp > 0 then
                            Motion.Apply("knockout", enemy)
                        end
                    end
                end
            end
            unit.angle = unit.angle + sweep
            unit.x = math.cos(unit.angle) * unit.radius
            unit.y = math.sin(unit.angle) * unit.radius
            unit.life = unit.life - stepSeconds
            alive = unit.life > 1e-9
        end
        if alive then
            kept[#kept + 1] = unit
        end
    end
    run.units = kept
end
local function pathAuras(run, stepSeconds)
    local volley = run.items.volley or 0
    if Survivor.PathLevel(run, "infinite") > 0 then
        local stats = Survivor.WeaponStats(run, "cleave")
        local lobe = stats.radius * Survivor.INFINITE_LOBE
        local width = Survivor.INFINITE_WIDTH * area(run)
        local blade = run.blade or ({lobe = lobe, width = width, phase = 0})
        blade.lobe = lobe
        blade.width = width
        blade.phase = blade.phase + 2 * math.pi / Survivor.INFINITE_LAP * stepSeconds
        run.blade = blade
        local points = Areas.Eight(lobe)
        local rate = Survivor.INFINITE_SHARE * stats.damage / stats.cooldown
        for ____, enemy in ipairs(run.enemies) do
            if enemy.hp > 0 and Areas.Band(enemy, points, width) then
                applyHit(run, enemy, rate * stepSeconds, {source = "cleave", rate = rate, as = "thorns"})
                if enemy.hp > 0 and run.time >= (enemy.pushAt or 0) then
                    enemy.pushAt = run.time + Survivor.INFINITE_PUSH_EVERY
                    Motion.Apply("infinite", enemy)
                end
            end
        end
    end
    if Survivor.PathLevel(run, "zero") > 0 then
        local stats = Survivor.WeaponStats(run, "nova")
        local disc = nil
        for ____, field in ipairs(run.fields or ({})) do
            if field.key == "zero" then
                disc = field
            end
        end
        if disc == nil then
            disc = Motion.Open(
                run,
                "zero",
                0,
                0,
                stats.radius
            )
        end
        disc.radius = stats.radius
        local left, ticked = Areas.Pulse(run.zeroTick, stepSeconds, Survivor.ZERO_TICK)
        run.zeroTick = left
        if ticked then
            local rate = Survivor.ZERO_SHARE * stats.damage / stats.cooldown
            for ____, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and distance(enemy) - enemy.radius <= stats.radius then
                    applyHit(run, enemy, rate * Survivor.ZERO_TICK, {source = "nova", rate = rate, as = "thorns"})
                end
            end
        end
    end
    if Survivor.PathLevel(run, "tesla") > 0 then
        local stats = Survivor.WeaponStats(run, "lightning")
        local period = Survivor.TESLA_TICK * haste(run)
        local left, ticked = Areas.Pulse(run.teslaTick, stepSeconds, period)
        run.teslaTick = left
        if ticked then
            local rate = Survivor.TESLA_SHARE * stats.damage
            local seen = {}
            local points = {}
            local hit = {}
            for ____, start in ipairs(nearest(run)) do
                if start.hp > 0 and seen[start.id] ~= true and distance(start) - start.radius <= Survivor.TOWER_RADIUS + Survivor.TESLA_FIELD * area(run) then
                    local reached, links = Chain.Walk(
                        run,
                        start,
                        {
                            range = Survivor.TESLA_JUMP * area(run),
                            fanout = 1 + volley,
                            depth = Survivor.TESLA_DEPTH,
                            seen = seen
                        }
                    )
                    points[#points + 1] = {0, 0, start.x, start.y}
                    for ____, link in ipairs(links) do
                        points[#points + 1] = {link[1].x, link[1].y, link[2].x, link[2].y}
                    end
                    for ____, enemy in ipairs(reached) do
                        hit[#hit + 1] = enemy
                    end
                end
            end
            for ____, enemy in ipairs(hit) do
                applyHit(run, enemy, rate * period, {source = "lightning", rate = rate, as = "thorns"})
            end
            if #points > 0 then
                emit(run, {kind = "tesla", points = points})
            end
        end
    end
    if Survivor.PathLevel(run, "beam") > 0 then
        local stats = Survivor.WeaponStats(run, "arcane")
        local aimLeft, retarget = Areas.Pulse(run.beamAim, stepSeconds, Survivor.BEAM_RETARGET)
        run.beamAim = aimLeft
        local beams = run.beams or ({})
        local lost = false
        for ____, beam in ipairs(beams) do
            local enemy = Target.ByID(run, beam.target)
            if enemy == nil then
                lost = true
            else
                beam.x = enemy.x
                beam.y = enemy.y
            end
        end
        if retarget or lost then
            beams = {}
            local farthest = Target.Farthest(run)
            do
                local index = 1
                while index <= math.min(1 + volley, #farthest) do
                    local enemy = farthest[index]
                    beams[#beams + 1] = {target = enemy.id, x = enemy.x, y = enemy.y}
                    index = index + 1
                end
            end
        end
        run.beams = beams
        local period = Survivor.BEAM_TICK * haste(run)
        local left, ticked = Areas.Pulse(run.beamTick, stepSeconds, period)
        run.beamTick = left
        if ticked and #beams > 0 then
            local rate = Survivor.BEAM_SHARE * (stats.count or 1) * stats.damage / stats.cooldown
            local width = Survivor.BEAM_WIDTH * area(run)
            for ____, enemy in ipairs(run.enemies) do
                local touched = false
                for ____, beam in ipairs(beams) do
                    if Areas.Segment(
                        enemy,
                        0,
                        0,
                        beam.x,
                        beam.y,
                        width
                    ) then
                        touched = true
                    end
                end
                if enemy.hp > 0 and touched then
                    applyHit(run, enemy, rate * period, {source = "arcane", rate = rate, as = "thorns"})
                end
            end
        end
    end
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
    voidCores(run, stepSeconds)
    moveImps(run, stepSeconds)
    starfallMarks(run, stepSeconds)
    moveUnits(run, stepSeconds)
    pathAuras(run, stepSeconds)
    local wasHp = run.hp
    Motion.Age(run, stepSeconds)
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
        Motion.Clear(run)
        run.imps = {}
        Units.Clear(run)
        Status.Undying(run.enemies)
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
                    Motion.Apply("phoenix", enemy)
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
        Motion.Clear(run)
        run.imps = {}
        Units.Clear(run)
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
Survivor.Motion = Motion
Survivor.Blocks = {
    Status = Status,
    Areas = Areas,
    Chain = Chain,
    Target = Target,
    Units = Units
}
____exports.Survivor = Survivor
return ____exports
 end,
["view.hud"] = function(...) 
local ____exports = {}
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
local ____mathx = require("rules.mathx")
local mod = ____mathx.mod
local function share(value, whole)
    return whole > 0 and math.max(
        0,
        math.min(1, value / whole)
    ) or 0
end
function ____exports.Clock(seconds)
    local whole = math.max(
        0,
        math.floor(seconds)
    )
    local rest = mod(whole, 60)
    return ((tostring(math.floor(whole / 60)) .. ":") .. (rest < 10 and "0" or "")) .. tostring(rest)
end
function ____exports.Hud(run)
    local defense = Survivor.DefenseStats(run)
    local items = {}
    local placed = {}
    for ____, item in ipairs(Survivor.ITEMS) do
        local level = run.items[item.key] or 0
        if level > 0 then
            local index = (placed[item.kind] or 0) + 1
            placed[item.kind] = index
            local owned = {key = item.key, kind = item.kind, index = index, level = level}
            local element = run.elements[item.key]
            if element ~= nil then
                owned.element = element
            end
            items[#items + 1] = owned
        end
    end
    local minute = Survivor.MILESTONE_SECONDS
    return {
        clock = ____exports.Clock(run.time),
        paid = Survivor.PercentAt(run.time) > 0,
        minute = run.time >= Survivor.MAXIMUM_SECONDS and 1 or mod(run.time, minute) / minute,
        health = share(run.hp, run.maxHp),
        experience = share(run.xp, run.xpNext),
        level = run.level,
        items = items,
        barrier = share(run.shield, defense.shield),
        overgrowth = share(run.overgrowth or 0, defense.overgrowth),
        thorns = (run.items.thorns or 0) > 0,
        bramble = defense.bramble,
        frost = defense.frostRadius > 0 and Survivor.TOWER_RADIUS + defense.frostRadius or 0
    }
end
return ____exports
 end,
["view.icons"] = function(...) 
local ____exports = {}
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
____exports.GLYPH_SHAPES = {
    arrow = "M4 12h14M13 7l5 5-5 5",
    fan = "M5 12l13-6M5 12h14M5 12l13 6",
    spiral = "M12 12a2 2 0 1 1 2 2a4 4 0 1 1 4-4a6 6 0 1 1-6-6",
    chain = "M7 3l5 6-4 2 6 7-1-4 4-1",
    star = "M12 3l2.6 5.6 6 .7-4.5 4 1.3 6-5.4-3.1-5.4 3.1 1.3-6-4.5-4 6-.7z",
    down = "M12 3v11M7 10l5 5 5-5M5 20h14",
    arc = "M4 16a8 8 0 0 1 16 0M4 16l-1-4M20 16l1-4",
    burst = "M12 8a4 4 0 1 0 .01 0M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2",
    boomerang = "M5 19c0-8 6-14 14-14M5 19l5-1M19 5l-1 5",
    heavy = "M5 12h8M12 7l6 5-6 5M3 9v6",
    drop = "M12 3c4 5 6 8 6 11a6 6 0 0 1-12 0c0-3 2-6 6-11z",
    shield = "M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6z",
    heart = "M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.5-7 10-7 10z",
    plus = "M12 5v14M5 12h14",
    spikes = "M12 2v5M12 17v5M2 12h5M17 12h5M5 5l3 3M16 16l3 3M19 5l-3 3M8 16l-3 3",
    snow = "M12 3v18M4.5 7.5l15 9M19.5 7.5l-15 9",
    up = "M12 20V5M6 11l6-6 6 6",
    clock = "M12 4a8 8 0 1 0 .01 0M12 8v4l3 2",
    three = "M4 7h12M4 12h15M4 17h12M13 4l3 3-3 3",
    pierce = "M3 12h16M15 8l4 4-4 4M10 5v14",
    rings = "M12 9a3 3 0 1 0 .01 0M12 4a8 8 0 1 0 .01 0",
    swirl = "M18 12a6 6 0 1 1-6-6M12 6l3-2M12 6l2 3",
    leaf = "M5 19C5 9 11 5 19 5c0 8-4 14-14 14zM5 19l7-7",
    ankh = "M12 11v10M8 14h8M12 11c-3-2-3-7 0-7s3 5 0 7",
    flag = "M6 21V4h11l-3 4 3 4H6",
    cross = "M5 19L19 5M5 5l14 14M5 15v4h4M19 15v4h-4",
    wall = "M4 6h16v12H4zM4 12h16M10 6v6M14 12v6",
    fang = "M6 5h12l-3 12-3-6-3 6z",
    fist = "M12 3l2.6 5.6 6 .7-4.5 4 1.3 6-5.4-3.1-5.4 3.1 1.3-6-4.5-4 6-.7zM12 9v4"
}
____exports.ITEM_GLYPHS = {
    bolt = "arrow",
    arcane = "fan",
    shadow = "heavy",
    arrows = "three",
    lightning = "chain",
    fireball = "burst",
    icelance = "snow",
    smite = "down",
    knives = "spiral",
    axe = "boomerang",
    starfall = "star",
    cleave = "arc",
    nova = "rings",
    might = "up",
    haste = "clock",
    volley = "three",
    pierce = "pierce",
    reach = "rings",
    siphon = "swirl",
    overgrowth = "leaf",
    armor = "shield",
    vitality = "heart",
    regen = "plus",
    thorns = "spikes",
    deflect = "cross",
    barrier = "shield",
    leech = "fang",
    revenge = "fist",
    laststand = "flag",
    frostaura = "snow",
    undying = "ankh",
    heal = "heart"
}
____exports.ELEMENT_GLYPHS = {
    fire = "burst",
    frost = "snow",
    storm = "chain",
    shadow = "swirl",
    earth = "wall",
    arcane = "star"
}
local function pair(wow, glyph)
    if wow == nil or wow == "" or glyph == nil or ____exports.GLYPH_SHAPES[glyph] == nil then
        return nil
    end
    return {wow = wow, glyph = glyph}
end
function ____exports.ItemIcon(key)
    local path = Survivor.PATH_BY_KEY[key]
    local itemKey = path ~= nil and path.of or key
    local item = itemKey == Survivor.HEAL.key and Survivor.HEAL or Survivor.ITEM_BY_KEY[itemKey]
    return pair(item ~= nil and item.icon or nil, ____exports.ITEM_GLYPHS[itemKey])
end
function ____exports.ElementIcon(key)
    local element = Survivor.ELEMENT_BY_KEY[key]
    return pair(element ~= nil and element.icon or nil, ____exports.ELEMENT_GLYPHS[key])
end
function ____exports.MissingIcons()
    local missing = {}
    for ____, item in ipairs(Survivor.ITEMS) do
        if ____exports.ItemIcon(item.key) == nil then
            missing[#missing + 1] = "item:" .. item.key
        end
    end
    if ____exports.ItemIcon(Survivor.HEAL.key) == nil then
        missing[#missing + 1] = "item:" .. Survivor.HEAL.key
    end
    for ____, path in ipairs(Survivor.PATHS) do
        if ____exports.ItemIcon(path.key) == nil then
            missing[#missing + 1] = "path:" .. path.key
        end
    end
    for ____, element in ipairs(Survivor.ELEMENTS) do
        if ____exports.ElementIcon(element.key) == nil then
            missing[#missing + 1] = "element:" .. element.key
        end
    end
    return missing
end
return ____exports
 end,
["view.menus"] = function(...) 
local ____exports = {}
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
local ____icons = require("view.icons")
local ElementIcon = ____icons.ElementIcon
local ItemIcon = ____icons.ItemIcon
____exports.MENU_KEYS = {
    "Pick your first item",
    "Level up! Pick an item",
    "Pick an element",
    "Pick an ability for {element}",
    "Choose a path",
    "{ability}: choose its path",
    "New!",
    "Lv {n}",
    "Element"
}
local WHITE = {1, 1, 1}
local GREY = {0.85, 0.85, 0.85}
____exports.GROUP_COLORS = {active = {1, 0.45, 0.25}, upgrade = {1, 0.82, 0.2}, passive = {0.35, 0.9, 0.45}}
____exports.PATH_COLOR = {1, 0.82, 0.3}
____exports.CARD_WIDTH = 54
____exports.CARD_HEIGHT = 66
____exports.CARD_GAP = 3
____exports.MARGIN = 4
____exports.BACK_SIZE = 16
____exports.TITLE_TOP = 3
____exports.TITLE_HEIGHT = 14
____exports.TEXT_TOP = 20
____exports.TEXT_HEIGHT = 52
____exports.CARDS_TOP = 75
____exports.FOOTER = 18
local function line(color, wrap, parts)
    return {color = color, wrap = wrap, parts = parts}
end
local function groupLine(run, group, owned, level)
    local parts = {{kind = "group", group = group}, {kind = "raw", text = "  "}}
    if owned == 0 then
        parts[#parts + 1] = {kind = "key", key = "New!"}
        parts[#parts + 1] = {
            kind = "raw",
            text = ((" " .. tostring(Survivor.GroupCounts(run)[group] + 1)) .. "/") .. tostring(Survivor.MAXIMUM[group])
        }
    else
        parts[#parts + 1] = {
            kind = "key",
            key = "Lv {n}",
            params = {n = {
                kind = "raw",
                text = "" .. tostring(level)
            }}
        }
    end
    return line(____exports.GROUP_COLORS[group], false, parts)
end
local function itemCard(run, choice, index)
    if choice.key == Survivor.HEAL.key then
        return {
            index = index,
            pick = "heal",
            key = choice.key,
            ability = choice.key,
            icon = ItemIcon(choice.key),
            name = {kind = "ability", key = choice.key},
            owned = 0,
            level = 0,
            maximum = 0,
            rim = Survivor.HEAL.color,
            lines = {
                line(WHITE, false, {{kind = "ability", key = choice.key}}),
                line(GREY, true, {{kind = "about", key = choice.key}})
            }
        }
    end
    local item = Survivor.ITEM_BY_KEY[choice.key]
    local owned = run.items[choice.key] or 0
    local path = run.paths[choice.key]
    local name = {kind = "ability", key = choice.key, path = path}
    return {
        index = index,
        pick = "item",
        key = choice.key,
        ability = choice.key,
        path = path,
        icon = ItemIcon(choice.key),
        name = name,
        group = item.kind,
        owned = owned,
        level = choice.level,
        maximum = item.maximum,
        rim = ____exports.GROUP_COLORS[item.kind],
        lines = {
            line(WHITE, false, {name}),
            groupLine(run, item.kind, owned, choice.level),
            line(GREY, true, {{kind = "about", key = choice.key, path = path}}),
            line(GREY, true, {{kind = "levels", key = choice.key, level = choice.level, path = path}})
        }
    }
end
local function elementCard(choice, index)
    local element = Survivor.ELEMENT_BY_KEY[choice.key]
    return {
        index = index,
        pick = "element",
        key = choice.key,
        element = choice.key,
        icon = ElementIcon(choice.key),
        name = {kind = "element", key = choice.key},
        owned = 0,
        level = 0,
        maximum = 0,
        rim = element.color,
        lines = {
            line(WHITE, false, {{kind = "element", key = choice.key}}),
            line(element.color, false, {{kind = "key", key = "Element"}}),
            line(GREY, true, {{kind = "elementOn", key = choice.key}})
        }
    }
end
local function targetCard(run, choice, index)
    local item = Survivor.ITEM_BY_KEY[choice.key]
    local element = Survivor.ELEMENT_BY_KEY[choice.element]
    local path = run.paths[choice.key]
    local name = {kind = "ability", key = choice.key, path = path}
    return {
        index = index,
        pick = "target",
        key = choice.key,
        ability = choice.key,
        path = path,
        element = choice.element,
        icon = ItemIcon(choice.key),
        name = name,
        group = item.kind,
        owned = choice.level,
        level = choice.level,
        maximum = item.maximum,
        rim = ____exports.GROUP_COLORS[item.kind],
        ring = element.color,
        lines = {
            line(WHITE, false, {name}),
            line(element.color, false, {{kind = "element", key = choice.element}}),
            line(
                GREY,
                true,
                {{
                    kind = "elementOn",
                    key = choice.element,
                    on = Survivor.ElementTargetType(choice.key)
                }}
            )
        }
    }
end
local function pathAbilityCard(run, choice, index)
    local item = Survivor.ITEM_BY_KEY[choice.key]
    local lines = {
        line(WHITE, false, {{kind = "ability", key = choice.key}}),
        groupLine(run, item.kind, choice.level, choice.level)
    }
    for ____, path in ipairs(item.paths or ({})) do
        lines[#lines + 1] = line(____exports.PATH_COLOR, false, {{kind = "path", key = path}})
    end
    return {
        index = index,
        pick = "pathAbility",
        key = choice.key,
        ability = choice.key,
        icon = ItemIcon(choice.key),
        name = {kind = "ability", key = choice.key},
        group = item.kind,
        owned = choice.level,
        level = choice.level,
        maximum = item.maximum,
        rim = ____exports.GROUP_COLORS[item.kind],
        ring = ____exports.PATH_COLOR,
        lines = lines
    }
end
local function pathCard(run, choice, index)
    local ability = Survivor.PATH_BY_KEY[choice.key].of
    local item = Survivor.ITEM_BY_KEY[ability]
    local name = {kind = "ability", key = ability, path = choice.key}
    return {
        index = index,
        pick = "path",
        key = choice.key,
        ability = ability,
        path = choice.key,
        icon = ItemIcon(choice.key),
        name = name,
        group = item.kind,
        owned = choice.level,
        level = choice.level,
        maximum = item.maximum,
        rim = ____exports.GROUP_COLORS[item.kind],
        ring = ____exports.PATH_COLOR,
        lines = {
            line(WHITE, false, {name}),
            groupLine(run, item.kind, choice.level, choice.level),
            line(GREY, true, {{kind = "about", key = ability, path = choice.key}}),
            line(GREY, true, {{kind = "levels", key = ability, level = choice.level, path = choice.key}})
        }
    }
end
local function ownsNothing(run)
    for ____, item in ipairs(Survivor.ITEMS) do
        if (run.items[item.key] or 0) > 0 then
            return false
        end
    end
    return true
end
function ____exports.BuildMenu(run)
    local choices = run.choices
    if choices == nil or #choices == 0 then
        return nil
    end
    local pick = choices[1].pick
    local cards = {}
    local kind = "item"
    local title
    if pick == "element" then
        kind = "element"
        title = {kind = "key", key = "Pick an element"}
    elseif pick == "target" then
        kind = "target"
        title = {kind = "key", key = "Pick an ability for {element}", params = {element = {kind = "element", key = choices[1].element}}}
    elseif pick == "pathAbility" then
        kind = "pathAbility"
        title = {kind = "key", key = "Choose a path"}
    elseif pick == "path" then
        kind = "path"
        title = {kind = "key", key = "{ability}: choose its path", params = {ability = {kind = "ability", key = Survivor.PATH_BY_KEY[choices[1].key].of}}}
    else
        title = {
            kind = "key",
            key = ownsNothing(run) and "Pick your first item" or "Level up! Pick an item"
        }
    end
    do
        local index = 1
        while index <= #choices do
            local choice = choices[index]
            if kind == "element" then
                cards[#cards + 1] = elementCard(choice, index)
            elseif kind == "target" then
                cards[#cards + 1] = targetCard(run, choice, index)
            elseif kind == "pathAbility" then
                cards[#cards + 1] = pathAbilityCard(run, choice, index)
            elseif kind == "path" then
                cards[#cards + 1] = pathCard(run, choice, index)
            else
                cards[#cards + 1] = itemCard(run, choice, index)
            end
            index = index + 1
        end
    end
    return {kind = kind, title = title, back = kind == "target" or kind == "path", cards = cards}
end
local function rect(left, top, width, height)
    return {left = left, right = left + width, top = top, bottom = top + height}
end
function ____exports.MenuLayout(view, width, height, hudTop)
    local count = view.kind == "element" and 0 or #view.cards
    local room = width - 2 * ____exports.MARGIN
    local oneRow = count * ____exports.CARD_WIDTH + math.max(0, count - 1) * ____exports.CARD_GAP <= room
    local rows = {}
    local cardWidth = ____exports.CARD_WIDTH
    local cardHeight = math.min(____exports.CARD_HEIGHT, hudTop - ____exports.CARDS_TOP)
    if count > 0 and oneRow then
        rows[1] = count
    elseif count > 0 then
        local first = math.ceil(count / 2)
        rows[1] = first
        rows[2] = count - first
        cardWidth = math.min(
            ____exports.CARD_WIDTH,
            math.floor((room - (first - 1) * ____exports.CARD_GAP) / first)
        )
        cardHeight = math.min(
            ____exports.CARD_HEIGHT,
            math.floor((height - ____exports.FOOTER - ____exports.CARDS_TOP - ____exports.CARD_GAP) / 2)
        )
    end
    local cards = {}
    local top = ____exports.CARDS_TOP
    for ____, inRow in ipairs(rows) do
        local total = inRow * cardWidth + (inRow - 1) * ____exports.CARD_GAP
        local left = math.floor((width - total) / 2)
        do
            local column = 0
            while column < inRow do
                cards[#cards + 1] = rect(left + column * (cardWidth + ____exports.CARD_GAP), top, cardWidth, cardHeight)
                column = column + 1
            end
        end
        top = top + cardHeight + ____exports.CARD_GAP
    end
    local pipsTop = cardHeight - 8
    local iconSize = math.max(
        8,
        math.min(cardWidth - 12, pipsTop - 2 - 16)
    )
    local side = ____exports.MARGIN + ____exports.BACK_SIZE + ____exports.MARGIN
    return {
        title = rect(side, ____exports.TITLE_TOP, width - 2 * side, ____exports.TITLE_HEIGHT),
        back = view.back and rect(____exports.MARGIN, ____exports.TITLE_TOP - 1, ____exports.BACK_SIZE, ____exports.BACK_SIZE) or nil,
        map = rect(width - ____exports.MARGIN - ____exports.BACK_SIZE, ____exports.TITLE_TOP - 1, ____exports.BACK_SIZE, ____exports.BACK_SIZE),
        text = rect(2 * ____exports.MARGIN, ____exports.TEXT_TOP, width - 4 * ____exports.MARGIN, ____exports.TEXT_HEIGHT),
        cards = cards,
        rows = rows,
        hideHud = #rows > 1,
        face = {
            name = rect(3, 3, cardWidth - 6, 11),
            icon = rect(
                math.floor((cardWidth - iconSize) / 2),
                16 + math.floor((pipsTop - 2 - 16 - iconSize) / 2),
                iconSize,
                iconSize
            ),
            pips = rect(3, pipsTop, cardWidth - 6, 5)
        }
    }
end
return ____exports
 end,
["view.orbs"] = function(...) 
local ____exports = {}
____exports.ORB_SIZE = 40
local GAP = 26
local TOP = 84
local LABEL_HEIGHT = 12
local SPIN = 0.9
local STAGGER = 0.12
local TURNS = 1.5
local LOOP = 34
local function place(index, count, width)
    local total = count * ____exports.ORB_SIZE + math.max(0, count - 1) * GAP
    local left = math.floor((width - total) / 2) + (index - 1) * (____exports.ORB_SIZE + GAP)
    local middle = left + ____exports.ORB_SIZE / 2
    local half = (____exports.ORB_SIZE + GAP) / 2 - 2
    local labelTop = TOP + ____exports.ORB_SIZE + 4
    return {
        orb = {
            name = "orb" .. tostring(index),
            left = left,
            right = left + ____exports.ORB_SIZE,
            top = TOP,
            bottom = TOP + ____exports.ORB_SIZE
        },
        label = {
            name = "label" .. tostring(index),
            left = middle - half,
            right = middle + half,
            top = labelTop,
            bottom = labelTop + LABEL_HEIGHT
        }
    }
end
function ____exports.OrbLayout(count, width)
    local places = {orbs = {}, labels = {}}
    do
        local index = 1
        while index <= count do
            local at = place(index, count, width)
            places.orbs[index] = at.orb
            places.labels[index] = at.label
            index = index + 1
        end
    end
    return places
end
function ____exports.OrbPose(index, count, age, hover, width, height)
    local rest = place(index, count, width).orb
    local restX = (rest.left + rest.right) / 2
    local restY = (rest.top + rest.bottom) / 2
    local centreX = width / 2
    local centreY = height / 2
    local since = age - (index - 1) * STAGGER
    if since <= 0 then
        return {
            x = centreX,
            y = centreY,
            size = 0,
            rotation = 0,
            alpha = 0,
            glow = 0,
            label = 0,
            landed = false
        }
    end
    local progress = math.min(1, since / SPIN)
    local left = 1 - progress
    local eased = 1 - left * left * left
    local offsetX = restX - centreX
    local offsetY = restY - centreY
    local radius = math.sqrt(offsetX * offsetX + offsetY * offsetY)
    local angle = math.atan2(offsetY, offsetX) - (1 - eased) * TURNS * 2 * math.pi
    local reach = radius * eased + LOOP * math.sin(math.pi * eased)
    local x = centreX + reach * math.cos(angle)
    local y = centreY + reach * math.sin(angle)
    local rotation = -(1 - eased) * TURNS * 2 * math.pi
    local glow = 0.25 * eased
    local landed = since >= SPIN
    if landed then
        local swing = since - SPIN
        local tilt = 0.35 * math.exp(-2.6 * swing) * math.sin(9 * swing) + 0.05 * math.sin(1.7 * swing) * math.min(1, swing)
        local arm = ____exports.ORB_SIZE * 0.6
        x = restX + arm * math.sin(tilt)
        y = restY - arm * (1 - math.cos(tilt))
        rotation = tilt
        glow = 0.9 * math.exp(-2.2 * swing) + 0.25 + 0.1 * math.sin(2.2 * swing + index)
    end
    return {
        x = x,
        y = y - 6 * hover,
        size = ____exports.ORB_SIZE * (0.15 + 0.85 * eased) * (1 + 0.12 * hover),
        rotation = rotation,
        alpha = math.min(1, progress * 3),
        glow = math.min(1, glow + 0.3 * hover),
        label = hover,
        landed = landed
    }
end
return ____exports
 end,
["view.relations"] = function(...) 
local ____exports = {}
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
function ____exports.Dropped(upgrade, ability, path)
    if path == nil or Survivor.PATH_BY_KEY[path] == nil or Survivor.PATH_BY_KEY[path].of ~= ability then
        return false
    end
    local ____opt_2 = ____exports.PATH_LINKS[path]
    for ____, link in ipairs(____opt_2 and ____opt_2.drops or ({})) do
        if link.key == upgrade then
            return true
        end
    end
    return false
end
____exports.GROUP_ORDER = {"active", "upgrade", "passive"}
____exports.FAMILIES = {
    {group = "active", name = "Projectiles", keys = {
        "bolt",
        "arcane",
        "shadow",
        "arrows",
        "fireball",
        "icelance",
        "knives",
        "axe"
    }},
    {group = "active", name = "Around the tower", keys = {"cleave", "nova"}},
    {group = "active", name = "Chains and strikes", keys = {"lightning", "smite", "starfall"}},
    {group = "upgrade", name = "Weapon upgrades", keys = {
        "might",
        "haste",
        "volley",
        "pierce",
        "reach"
    }},
    {group = "upgrade", name = "Thorn upgrade", keys = {"siphon"}},
    {group = "upgrade", name = "Healing upgrade", keys = {"overgrowth"}},
    {group = "passive", name = "Hard skin", keys = {"thorns", "deflect", "armor", "frostaura"}},
    {group = "passive", name = "Shield and strike back", keys = {"barrier", "revenge"}},
    {group = "passive", name = "Life", keys = {
        "vitality",
        "undying",
        "regen",
        "leech",
        "laststand"
    }}
}
____exports.SYNERGIES = {{from = "laststand", to = "regen", text = "Below 40% health regeneration heals 50% more per level"}, {from = "laststand", to = "leech", text = "Below 40% health leech heals 50% more per level"}, {from = "laststand", to = "siphon", text = "Below 40% health siphon heals 50% more per level"}, {from = "vitality", to = "overgrowth", text = "More maximum health makes a bigger overgrowth shield"}}
____exports.PATH_LINKS = {
    heartwood = {},
    colossus = {boosts = {attacks = true, keys = {"thorns", "revenge", "barrier"}, text = "Works like might: maximum health raises the damage of every attack, thorns, poison, revenge and the barrier's retribution"}},
    phoenix = {adds = {{key = "might", text = "Might raises the burst damage"}, {key = "reach", text = "Reach widens the burst"}, {key = "vitality", text = "The burst is a share of maximum health"}}},
    eternal = {},
    napalm = {adds = {{key = "reach", text = "Reach also widens the burning ground"}, {key = "might", text = "Might also raises the burning ground's damage"}}},
    flamesnake = {drops = {{key = "pierce", text = "Not a projectile any more: the flame passes through every monster anyway"}}, adds = {{key = "reach", text = "Reach makes the flame wider (no explosion any more)"}, {key = "volley", text = "Volley sends one more flame"}}},
    imps = {drops = {{key = "pierce", text = "The bolt stops in the first monster: penetration does nothing"}}, adds = {{key = "reach", text = "Reach widens the imps' blast"}}},
    void = {adds = {{key = "reach", text = "Reach widens the black hole's pull and core"}}},
    prickly = {drops = {{key = "reach", text = "No blast any more: the star hits its target only, so reach does nothing"}}, adds = {{key = "volley", text = "Volley sends one more star, so one more monster carries a pricking star"}}},
    highlight = {boosts = {attacks = true, keys = {"thorns", "deflect", "revenge", "barrier"}, text = "Marked monsters take more damage from every attack, thorns, poison, burns, revenge and the barrier's retribution"}, adds = {{key = "might", text = "Might also raises the mark's bonus damage"}}},
    volcano = {adds = {{key = "volley", text = "More bolts make more kills, so volcanoes come sooner"}}},
    ring = {drops = {{key = "haste", text = "Haste only fills the ring faster: a full ring does not grow"}}, adds = {{key = "reach", text = "Reach widens the ring"}}},
    infinite = {adds = {{key = "haste", text = "Haste raises the blade's damage per second"}}},
    knockout = {adds = {{key = "volley", text = "Volley adds one more block"}}},
    zero = {adds = {{key = "haste", text = "Haste raises the disc's damage per second"}}},
    iced = {boosts = {attacks = true, keys = {}, text = "Every hit on an iced monster shoves it along the hit"}},
    blast = {drops = {{key = "pierce", text = "No missiles any more: penetration does nothing"}}, adds = {{key = "reach", text = "Reach widens the ring of force"}}},
    beam = {drops = {{key = "pierce", text = "No missiles any more: the beam hits everything along it anyway"}}, adds = {{key = "volley", text = "Volley adds one more beam"}, {key = "reach", text = "Reach makes the beam wider"}}},
    rapid = {},
    needle = {adds = {{key = "might", text = "Might also raises the bleeding"}}},
    tesla = {adds = {{key = "volley", text = "Volley lets the charge jump to one more monster"}, {key = "reach", text = "Reach widens the field and the jumps"}}},
    surge = {drops = {{key = "volley", text = "Every monster is hit anyway: volley does nothing"}}},
    glacier = {adds = {{key = "reach", text = "Reach makes the ice block bigger"}}},
    bite = {drops = {{key = "pierce", text = "The lance stops in the first monster: penetration does nothing"}}},
    banish = {drops = {{key = "might", text = "The strike kills outright: might does nothing to it"}, {key = "reach", text = "No blast any more: reach does nothing"}}, adds = {{key = "volley", text = "Volley banishes one more monster"}}},
    scorch = {drops = {{key = "reach", text = "No blast any more: reach does nothing"}}},
    big = {adds = {{key = "pierce", text = "Penetration lets the big knife pass more monsters"}}},
    wind = {adds = {{key = "reach", text = "Reach widens the whirlwinds"}}},
    dog = {drops = {{key = "pierce", text = "The dog runs through everything anyway"}}},
    bouncy = {drops = {{key = "pierce", text = "The axe bounces instead of passing through"}}, adds = {{key = "reach", text = "Reach lengthens the bounces"}}},
    wrath = {},
    retaliate = {drops = {{key = "reach", text = "No shockwave any more: reach does nothing"}}},
    venom = {adds = {{key = "might", text = "Might also raises the poison's damage"}, {key = "siphon", text = "Siphon also heals from the poison"}}},
    bramble = {adds = {{key = "reach", text = "Reach widens the root ring"}}},
    bulwark = {},
    retribution = {adds = {{key = "might", text = "Might raises the reflected damage and the break blast"}, {key = "reach", text = "Reach widens the break blast"}}}
}
____exports.SIZE = {
    width = 960,
    column = 276,
    row = 86,
    head = 34,
    top = 64,
    radius = 21,
    pathRadius = 16,
    pathRow = 66,
    pathGap = 38,
    bow = 90,
    boxGap = 14
}
local function itemOf(key)
    local path = Survivor.PATH_BY_KEY[key]
    return path ~= nil and path.of or key
end
local function groupOf(key)
    return Survivor.ITEM_BY_KEY[itemOf(key)].kind
end
local function buildEdges(withPaths)
    local edges = {}
    for ____, item in ipairs(Survivor.ITEMS) do
        for ____, target in ipairs(item.requires or ({})) do
            edges[#edges + 1] = {from = item.key, to = target, kind = "req", curve = {}}
        end
    end
    for ____, synergy in ipairs(____exports.SYNERGIES) do
        edges[#edges + 1] = {
            from = synergy.from,
            to = synergy.to,
            kind = "syn",
            text = synergy.text,
            curve = {}
        }
    end
    if not withPaths then
        return edges
    end
    for ____, path in ipairs(Survivor.PATHS) do
        edges[#edges + 1] = {
            from = path.of,
            to = path.key,
            kind = "fork",
            path = path.key,
            curve = {}
        }
        local links = ____exports.PATH_LINKS[path.key] or ({})
        for ____, add in ipairs(links.adds or ({})) do
            edges[#edges + 1] = {
                from = add.key,
                to = path.key,
                kind = "req",
                path = path.key,
                text = add.text,
                curve = {}
            }
        end
        for ____, drop in ipairs(links.drops or ({})) do
            edges[#edges + 1] = {
                from = drop.key,
                to = path.key,
                kind = "drop",
                path = path.key,
                text = drop.text,
                curve = {}
            }
        end
        local ____opt_0 = links.boosts
        for ____, key in ipairs(____opt_0 and ____opt_0.keys or ({})) do
            edges[#edges + 1] = {
                from = path.key,
                to = key,
                kind = "req",
                path = path.key,
                text = links.boosts.text,
                curve = {}
            }
        end
    end
    return edges
end
local function curveOf(edge, at)
    local a = at[edge.from]
    local b = at[edge.to]
    if edge.kind == "fork" then
        return {
            a.x,
            a.y + a.r,
            a.x,
            a.y + a.r + 26,
            b.x,
            b.y - b.r - 26,
            b.x,
            b.y - b.r
        }
    end
    local ga = groupOf(edge.from)
    local gb = groupOf(edge.to)
    if ga == gb then
        local side = ga == "active" and -1 or 1
        local cx = side > 0 and math.max(a.x, b.x) + ____exports.SIZE.bow or math.min(a.x, b.x) - ____exports.SIZE.bow
        return {
            a.x + side * a.r,
            a.y,
            cx,
            a.y,
            cx,
            b.y,
            b.x + side * b.r,
            b.y
        }
    end
    local dir = b.x > a.x and 1 or -1
    local x0 = a.x + dir * a.r
    local x1 = b.x - dir * b.r
    local m = (x1 - x0) / 2
    return {
        x0,
        a.y,
        x0 + m,
        a.y,
        x1 - m,
        b.y,
        x1,
        b.y
    }
end
function ____exports.BuildGraph(withPaths)
    local width = ____exports.SIZE.width
    local gap = (width - 3 * ____exports.SIZE.column) / 4
    local columns = {}
    local boxes = {}
    local nodes = {}
    local byKey = {}
    local height = 0
    local function add(node)
        nodes[#nodes + 1] = node
        byKey[node.key] = node
    end
    do
        local ci = 0
        while ci < #____exports.GROUP_ORDER do
            local group = ____exports.GROUP_ORDER[ci + 1]
            local x = gap + ci * (____exports.SIZE.column + gap)
            columns[#columns + 1] = {group = group, x = x, w = ____exports.SIZE.column}
            local y = ____exports.SIZE.top
            do
                local fi = 0
                while fi < #____exports.FAMILIES do
                    do
                        local __continue28
                        repeat
                            local family = ____exports.FAMILIES[fi + 1]
                            if family.group ~= group then
                                __continue28 = true
                                break
                            end
                            local keys = family.keys
                            local count = #keys
                            local rowY = y + ____exports.SIZE.head
                            do
                                local first = 0
                                while first < count do
                                    local forked = false
                                    do
                                        local i = first
                                        while i < first + 2 and i < count do
                                            local key = keys[i + 1]
                                            local lone = i == count - 1 and first == count - 1
                                            local nx = x + (lone and ____exports.SIZE.column / 2 or (i == first and ____exports.SIZE.column * 0.25 or ____exports.SIZE.column * 0.75))
                                            add({
                                                key = key,
                                                item = key,
                                                path = false,
                                                group = group,
                                                x = nx,
                                                y = rowY + 24,
                                                r = ____exports.SIZE.radius
                                            })
                                            local paths = withPaths and (Survivor.ITEM_BY_KEY[key].paths or ({})) or ({})
                                            do
                                                local n = 0
                                                while n < #paths do
                                                    add({
                                                        key = paths[n + 1],
                                                        item = key,
                                                        path = true,
                                                        group = group,
                                                        x = nx + (n - (#paths - 1) / 2) * 2 * ____exports.SIZE.pathGap,
                                                        y = rowY + 24 + ____exports.SIZE.pathRow,
                                                        r = ____exports.SIZE.pathRadius
                                                    })
                                                    forked = true
                                                    n = n + 1
                                                end
                                            end
                                            i = i + 1
                                        end
                                    end
                                    rowY = rowY + (____exports.SIZE.row + (forked and ____exports.SIZE.pathRow or 0))
                                    first = first + 2
                                end
                            end
                            local h = rowY - y
                            boxes[#boxes + 1] = {
                                x = x,
                                y = y,
                                w = ____exports.SIZE.column,
                                h = h,
                                group = group,
                                family = fi + 1
                            }
                            y = y + (h + ____exports.SIZE.boxGap)
                            __continue28 = true
                        until true
                        if not __continue28 then
                            break
                        end
                    end
                    fi = fi + 1
                end
            end
            height = math.max(height, y)
            ci = ci + 1
        end
    end
    local edges = buildEdges(withPaths)
    for ____, edge in ipairs(edges) do
        edge.curve = curveOf(edge, byKey)
    end
    return {
        width = width,
        height = height,
        columns = columns,
        boxes = boxes,
        nodes = nodes,
        edges = edges,
        byKey = byKey
    }
end
function ____exports.CurvePoint(curve, t)
    local u = 1 - t
    local a = u * u * u
    local b = 3 * u * u * t
    local c = 3 * u * t * t
    local d = t * t * t
    return {a * curve[1] + b * curve[3] + c * curve[5] + d * curve[7], a * curve[2] + b * curve[4] + c * curve[6] + d * curve[8]}
end
function ____exports.LiveState(graph, items, paths, elements)
    local function has(key)
        local path = Survivor.PATH_BY_KEY[key]
        if path ~= nil then
            return (items[path.of] or 0) > 0 and paths[path.of] == key
        end
        return (items[key] or 0) > 0
    end
    local nodes = {}
    for ____, node in ipairs(graph.nodes) do
        local owned = has(node.key)
        if node.path then
            local base = (items[node.item] or 0) > 0
            nodes[node.key] = {on = owned or base and paths[node.item] == nil, open = not owned, level = 0}
        else
            nodes[node.key] = {on = owned, open = false, level = items[node.key] or 0, element = elements[node.key]}
        end
    end
    local lit = {}
    do
        local i = 0
        while i < #graph.edges do
            local edge = graph.edges[i + 1]
            local on
            if edge.kind == "fork" then
                on = (items[edge.from] or 0) > 0 and (paths[edge.from] == nil or paths[edge.from] == edge.to)
            elseif edge.kind == "drop" then
                on = has(edge.from) and has(edge.to)
            else
                on = has(edge.from) and has(edge.to) and not ____exports.Dropped(edge.from, edge.to, paths[edge.to])
            end
            lit[i + 1] = on
            i = i + 1
        end
    end
    return {nodes = nodes, lit = lit}
end
local PATH_CUES = {imp = "imps", void = "void"}
function ____exports.PingKey(event, paths)
    local cue = PATH_CUES[event.weapon or event.field or ""]
    if cue ~= nil then
        return cue
    end
    local base = event.weapon or (Survivor.ITEM_BY_KEY[event.kind] ~= nil and event.kind or nil)
    if base == nil then
        return nil
    end
    return paths[base] or base
end
function ____exports.LinksOf(graph, key)
    local found = {}
    do
        local i = 0
        while i < #graph.edges do
            local edge = graph.edges[i + 1]
            if edge.from == key or edge.to == key then
                found[#found + 1] = i
            end
            i = i + 1
        end
    end
    return found
end
____exports.SYNERGY_COLOR = {0.435, 0.827, 1}
____exports.DROP_COLOR = {1, 0.35, 0.29}
function ____exports.EdgeColor(edge)
    if edge.kind == "drop" then
        return ____exports.DROP_COLOR
    end
    return edge.kind == "syn" and ____exports.SYNERGY_COLOR or Survivor.ITEM_BY_KEY[itemOf(edge.from)].color
end
____exports.Relations = {
    FAMILIES = ____exports.FAMILIES,
    SYNERGIES = ____exports.SYNERGIES,
    PATH_LINKS = ____exports.PATH_LINKS,
    GROUP_ORDER = ____exports.GROUP_ORDER,
    SIZE = ____exports.SIZE,
    SYNERGY_COLOR = ____exports.SYNERGY_COLOR,
    DROP_COLOR = ____exports.DROP_COLOR,
    BuildGraph = ____exports.BuildGraph,
    CurvePoint = ____exports.CurvePoint,
    LiveState = ____exports.LiveState,
    Dropped = ____exports.Dropped,
    PingKey = ____exports.PingKey,
    LinksOf = ____exports.LinksOf,
    EdgeColor = ____exports.EdgeColor
}
return ____exports
 end,
["view.parity"] = function(...) 
local ____lualib = require("lualib_bundle")
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__ObjectKeys = ____lualib.__TS__ObjectKeys
local __TS__ArrayIsArray = ____lualib.__TS__ArrayIsArray
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__StringCharCodeAt = ____lualib.__TS__StringCharCodeAt
local __TS__StringSubstring = ____lualib.__TS__StringSubstring
local ____exports = {}
local xorByte
local ____hud = require("view.hud")
local Hud = ____hud.Hud
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
local ____mathx = require("rules.mathx")
local mod = ____mathx.mod
local ____menus = require("view.menus")
local BuildMenu = ____menus.BuildMenu
local MenuLayout = ____menus.MenuLayout
local ____relations = require("view.relations")
local BuildGraph = ____relations.BuildGraph
local LiveState = ____relations.LiveState
function xorByte(a, b)
    local result = 0
    local ____bit = 1
    do
        local place = 0
        while place < 8 do
            if mod(
                math.floor(a / ____bit),
                2
            ) ~= mod(
                math.floor(b / ____bit),
                2
            ) then
                result = result + ____bit
            end
            ____bit = ____bit * 2
            place = place + 1
        end
    end
    return result
end
____exports.PARITY_STEPS = 40
local function numberText(value)
    return math.floor(value) == value and "" .. tostring(value) or __TS__NumberToFixed(value, 4)
end
function ____exports.Canonical(value)
    if value == nil or value == nil then
        return "nil"
    end
    if type(value) == "number" then
        return numberText(value)
    end
    if type(value) == "boolean" then
        return value and "true" or "false"
    end
    if type(value) == "string" then
        return ("\"" .. value) .. "\""
    end
    local ____table = value
    local keys = __TS__ObjectKeys(____table)
    if #keys == 0 then
        return "{}"
    end
    if __TS__ArrayIsArray(value) then
        local parts = {}
        for ____, entry in ipairs(value) do
            parts[#parts + 1] = ____exports.Canonical(entry)
        end
        return ("[" .. table.concat(parts, ",")) .. "]"
    end
    __TS__ArraySort(keys)
    local parts = {}
    for ____, key in ipairs(keys) do
        if ____table[key] ~= nil then
            parts[#parts + 1] = (key .. "=") .. ____exports.Canonical(____table[key])
        end
    end
    return ("{" .. table.concat(parts, ",")) .. "}"
end
function ____exports.Fnv(text)
    local hash = 2166136261
    do
        local index = 0
        while index < #text do
            local low = mod(hash, 256)
            hash = hash - low + xorByte(
                low,
                mod(
                    __TS__StringCharCodeAt(text, index),
                    256
                )
            )
            hash = mod(
                hash * 403 + mod(hash, 256) * 16777216,
                4294967296
            )
            index = index + 1
        end
    end
    local digits = "0123456789abcdef"
    local out = ""
    do
        local place = 7
        while place >= 0 do
            local digit = mod(
                math.floor(hash / 16 ^ place),
                16
            )
            out = out .. __TS__StringSubstring(digits, digit, digit + 1)
            place = place - 1
        end
    end
    return out
end
local function seeded(seed)
    local state = seed
    return function()
        state = mod(state * 1103515245 + 12345, 2147483648)
        return state / 2147483648
    end
end
function ____exports.ParityLines(pick, seed)
    local run = Survivor.NewRun(
        "Bot",
        0,
        seeded(seed * 7919 + 13)
    )
    local graph = BuildGraph(true)
    local lines = {}
    do
        local step = 1
        while step <= ____exports.PARITY_STEPS do
            if run.choices == nil then
                run.choices = Survivor.Offer(run)
            end
            local view = BuildMenu(run)
            lines[#lines + 1] = (((((((tostring(step) .. " ") .. ____exports.Canonical(view)) .. " ") .. ____exports.Canonical(MenuLayout(view, 290, 200, 141))) .. " ") .. ____exports.Canonical(LiveState(graph, run.items, run.paths, run.elements))) .. " ") .. ____exports.Canonical(Hud(run))
            if view.kind == "target" and step % 4 == 0 then
                Survivor.ElementBack(run)
            elseif view.kind == "path" and step % 4 == 1 then
                Survivor.PathBack(run)
            else
                if view.kind == "item" and step % 3 == 0 then
                    run.elementDue = run.elementDue + 1
                end
                if view.kind == "item" and step % 5 == 0 then
                    run.pathDue = run.pathDue + 1
                end
                Survivor.Choose(
                    run,
                    pick(run)
                )
            end
            step = step + 1
        end
    end
    return lines
end
return ____exports
 end,
["host.lua-entry"] = function(...) 
local ____exports = {}
local ____rules = require("rules.rules")
local Survivor = ____rules.Survivor
local ____hud = require("view.hud")
local Clock = ____hud.Clock
local Hud = ____hud.Hud
local ____icons = require("view.icons")
local ElementIcon = ____icons.ElementIcon
local ItemIcon = ____icons.ItemIcon
local MissingIcons = ____icons.MissingIcons
local ____menus = require("view.menus")
local BuildMenu = ____menus.BuildMenu
local GROUP_COLORS = ____menus.GROUP_COLORS
local MENU_KEYS = ____menus.MENU_KEYS
local MenuLayout = ____menus.MenuLayout
local PATH_COLOR = ____menus.PATH_COLOR
local ____orbs = require("view.orbs")
local ORB_SIZE = ____orbs.ORB_SIZE
local OrbLayout = ____orbs.OrbLayout
local OrbPose = ____orbs.OrbPose
local ____parity = require("view.parity")
local Canonical = ____parity.Canonical
local Fnv = ____parity.Fnv
local PARITY_STEPS = ____parity.PARITY_STEPS
local ParityLines = ____parity.ParityLines
local ____relations = require("view.relations")
local Relations = ____relations.Relations
Survivor.View = {
    BuildMenu = BuildMenu,
    MenuLayout = MenuLayout,
    MENU_KEYS = MENU_KEYS,
    ItemIcon = ItemIcon,
    ElementIcon = ElementIcon,
    MissingIcons = MissingIcons,
    GROUP_COLORS = GROUP_COLORS,
    PATH_COLOR = PATH_COLOR,
    Canonical = Canonical,
    Fnv = Fnv,
    PARITY_STEPS = PARITY_STEPS,
    ParityLines = ParityLines,
    Relations = Relations,
    Clock = Clock,
    Hud = Hud,
    ORB_SIZE = ORB_SIZE,
    OrbLayout = OrbLayout,
    OrbPose = OrbPose
}
addon.Survivor = Survivor
return ____exports
 end,
}
local ____entry = require("host.lua-entry", ...)
return ____entry
