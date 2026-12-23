-- Builds docs/survivor-skills.html: a helper page with every Survivor ability, its group, family, numbers per level and
-- how the abilities relate (which upgrade is offered with which ability, and a few hand-written synergies).
--   luajit tools/survivor_skills_page.lua      (run from the guildgames folder)
-- The numbers come from Core/Minigames/Survivor.lua, the names and descriptions from UI/SurvivorArena.lua (ITEM_TEXT), so
-- run it again after a Survivor change. The families, synergies and path links come from the bundle too (Survivor.View.Relations). The page itself is tools/survivor_skills_page.html with __SURVIVOR_DATA__ in it,
-- and __SURVIVOR_GAME__ for the web build of the rules (survivor/build/web/survivor.js: `npm run build` in survivor/ first).
-- The "Paths & elements" tab shows the split paths (Survivor.PATHS, texts of PATH_TEXT) and the elemental afflictions as
-- the game has them (Survivor.ELEMENTS and the other element constants, the texts of ELEMENT_TEXT in UI/SurvivorArena.lua).
GetServerTime = os.time
dofile("Libs/LibStub/LibStub.lua")
local xmlHandle = assert(io.open("Libs/LibGuildSync/LibGuildSync.xml", "rb"))
for fileName in xmlHandle:read("*a"):gmatch('<Script%s+file="([^"]+)"') do dofile("Libs/LibGuildSync/" .. fileName) end
xmlHandle:close()
local addon = { PROTOCOL_MAJOR = 1, PROTOCOL_MINOR = 0, PROTOCOL = 1, PREFIX = "GGames", SlashCommands = {}, Print = print }
for _, path in ipairs({ "Core/Base/Utility.lua", "Core/Base/Log.lua", "Core/Debug/Trace.lua", "Core/Base/Locale.lua",
    "Core/Data/Store.lua", "Core/Data/Games.lua", "Core/Minigames/Survivor.lua", "Core/Minigames/SurvivorBetting.lua" }) do
    assert(loadfile(path))("GuildGames", addon)
end
local Survivor = addon.Survivor

local function readFile(path)
    local handle = assert(io.open(path, "rb"))
    local text = handle:read("*a")
    handle:close()
    return text
end

-- names and descriptions (English) from the arena's ITEM_TEXT and PATH_TEXT (one line per entry, the same shape)
local TEXT = {}
for key, name, description in readFile("UI/SurvivorArena.lua"):gmatch(
        '\n%s+(%w+) = { name = Text%["(.-)"%], description = Text%["(.-)"%] }') do
    TEXT[key] = { name = name, description = description }
end

-- families, synergies and how each path changes the links: the relation map's data, shipped with the addon
-- (survivor/src/view/relations.ts); tests/test_survivor_relations.lua holds them to the rules
local Relations = Survivor.View.Relations
local FAMILIES, SYNERGIES, PATH_LINKS = Relations.FAMILIES, Relations.SYNERGIES, Relations.PATH_LINKS

local function round(value, places)
    local factor = 10 ^ (places or 1)
    return math.floor(value * factor + 0.5) / factor
end

-- a run with only `items` (level 1, no elements, `paths` if given), for the numbers of one ability
local function fake(items, level, paths)
    local run = { items = items, level = level or 1, elements = {}, paths = paths or {}, maxHp = Survivor.BASE_HP }
    run.maxHp = Survivor.MaxHealth(run)
    return run
end
local function defense(items, level, paths) return Survivor.DefenseStats(fake(items, level, paths)) end

-- one short line per level for the abilities that are not weapons
local SUMMARY = {
    armor = function(l) return "takes " .. round(100 * defense({ armor = l }).armor) .. "% contact damage" end,
    vitality = function(l) return "max health " .. round(Survivor.MaxHealth(fake({ vitality = l }))) .. " at tower level 1, +" .. round(Survivor.VITALITY_GROWTH * l) .. " every tower level" end,
    regen = function(l) return "heals " .. round(0.8 * l) .. " health per second" end,
    thorns = function(l) return round(defense({ thorns = l }).thorns) .. " damage per second to touching monsters" end,
    deflect = function(l) local d = defense({ deflect = l }) return round(100 * d.deflect) .. "% turned away, " .. d.reflect .. "x sent back" end,
    barrier = function(l) local d = defense({ barrier = l }) return "shield " .. d.shield .. ", refills " .. round(d.shieldRefill) .. "/s after " .. round(d.shieldPause) .. " s" end,
    leech = function(l) return round(defense({ leech = l }).leech) .. " health per kill" end,
    revenge = function(l) return round(defense({ revenge = l }).revenge) .. " damage around the tower every " .. Survivor.REVENGE_THRESHOLD .. " damage taken" end,
    laststand = function(l) local d = defense({ laststand = l }) return "below 40%: takes " .. round(100 * d.laststandTaken) .. "%, heals " .. round(100 * d.laststandHealing) .. "%" end,
    frostaura = function(l) local d = defense({ frostaura = l }) return round(d.frostRadius) .. " px aura, monsters " .. round(100 * d.frostSlow) .. "% slower" end,
    undying = function(l) local d = defense({ undying = l }) return "rises once with " .. round(100 * d.undying) .. "% health, " .. d.undyingSafe .. " s safe, overgrowth full" end,
    might = function(l) return "damage x" .. round(Survivor.WeaponStats(fake({ bolt = 1, might = l }), "bolt").damage / Survivor.WeaponStats(fake({ bolt = 1 }), "bolt").damage, 2) end,
    haste = function(l) return "cooldowns x" .. round(Survivor.WeaponStats(fake({ bolt = 1, haste = l }), "bolt").cooldown / Survivor.WeaponStats(fake({ bolt = 1 }), "bolt").cooldown, 2) end,
    volley = function(l) return "+" .. l .. " projectile per volley" end,
    pierce = function(l) return "+" .. l .. " monster passed through" end,
    reach = function(l) return "areas x" .. round(Survivor.WeaponStats(fake({ cleave = 1, reach = l }), "cleave").radius / Survivor.WeaponStats(fake({ cleave = 1 }), "cleave").radius, 2) end,
    siphon = function(l) return "heals " .. round(100 * defense({ siphon = l }).siphon) .. "% of thorn, deflect and poison damage" end,
    overgrowth = function(l) return "overflow healing becomes a shield of up to " .. (10 * l) .. "% of max health (" .. round(defense({ overgrowth = l }).overgrowth) .. " at 100)" end,
}

local function hex(color)
    return string.format("#%02x%02x%02x", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5))
end

local familyOf = {}
for index, family in ipairs(FAMILIES) do
    for _, key in ipairs(family.keys) do familyOf[key] = index end
end

-- one short line per level of the base ability, for each split path
local PATH_SUMMARY = {
    heartwood = function(l) return "max health " .. round(Survivor.MaxHealth(fake({ vitality = l }, 1, { vitality = "heartwood" }))) ..
        " at tower level 1, " .. round(Survivor.MaxHealth(fake({ vitality = l }, 40, { vitality = "heartwood" }))) .. " at 40 (plain: " ..
        round(Survivor.MaxHealth(fake({ vitality = l }, 40))) .. ")" end,
    colossus = function(l)
        local run = fake({ bolt = 1, vitality = l }, 1, { vitality = "colossus" })
        return "max health " .. round(run.maxHp) .. ", damage x" .. round(Survivor.WeaponStats(run, "bolt").damage /
            Survivor.WeaponStats(fake({ bolt = 1, vitality = l }), "bolt").damage, 2) .. " at tower level 1" end,
    phoenix = function(l) return "rising burst of " .. round(100 * Survivor.PHOENIX_SHARE * Survivor.PATH_DAMAGE * l) .. "% of max health, pushes " ..
        Survivor.PHOENIX_PUSH .. " px, no safe seconds" end,
    eternal = function(l) local d = defense({ undying = l }, 1, { undying = "eternal" })
        return "rises with " .. round(100 * d.undying) .. "% health, ready again after " .. d.eternal .. " s" end,
    napalm = function(l) local s = Survivor.WeaponStats(fake({ fireball = l }, 1, { fireball = "napalm" }), "fireball")
        return "explosion " .. round(s.splash) .. " px, ground " .. round(s.damage * Survivor.NAPALM_SHARE, 1) .. " every " ..
            Survivor.GROUND_TICK .. " s for " .. Survivor.NAPALM_SECONDS .. " s" end,
    flamesnake = function(l) local s = Survivor.WeaponStats(fake({ fireball = l }, 1, { fireball = "flamesnake" }), "fireball")
        return "flame " .. round(s.damage * Survivor.FLAMESNAKE_SHARE, 1) .. ", trail " ..
            round(s.damage * Survivor.FLAMESNAKE_TRAIL_SHARE, 1) .. " every " .. Survivor.GROUND_TICK .. " s, every " ..
            round(s.cooldown, 2) .. " s" end,
    imps = function(l) local s = Survivor.WeaponStats(fake({ shadow = l }, 1, { shadow = "imps" }), "shadow")
        return "bolt " .. round(s.damage, 1) .. " into the first monster, imp blast " .. round(s.damage * Survivor.IMP_SHARE, 1) ..
            " in " .. Survivor.IMP_RADIUS .. " px, at most " .. Survivor.IMP_MAXIMUM .. " imps" end,
    void = function(l) local s = Survivor.WeaponStats(fake({ shadow = l }, 1, { shadow = "void" }), "shadow")
        return "hole every " .. Survivor.VOID_KILLS .. " kills: pull " .. Survivor.FORCES.void.radius .. " px, core " ..
            round(s.damage * Survivor.VOID_SHARE, 1) .. " every " .. Survivor.VOID_TICK .. " s, bolt every " ..
            round(s.cooldown, 2) .. " s, passes " .. s.pierce end,
    prickly = function(l) local s = Survivor.WeaponStats(fake({ starfall = l }, 1, { starfall = "prickly" }), "starfall")
        return s.count .. " stars of " .. round(s.damage, 1) .. " into their target, stuck " .. Survivor.PRICKLY_SECONDS ..
            " s, pricking " .. round(s.prick, 1) .. "/s within " .. Survivor.PRICKLY_REACH .. " px" end,
    highlight = function(l) local s = Survivor.WeaponStats(fake({ starfall = l }, 1, { starfall = "highlight" }), "starfall")
        return s.count .. " stars of " .. round(s.damage, 1) .. ", marked monsters take +" .. round(100 * s.mark) ..
            "% from everything else for " .. Survivor.HIGHLIGHT_SECONDS .. " s" end,
    volcano = function(l) local s = Survivor.WeaponStats(fake({ bolt = l }, 1, { bolt = "volcano" }), "bolt")
        return "bolt " .. round(s.damage, 1) .. ", volcano every " .. Survivor.VOLCANO_KILLS .. " kills: fireball " ..
            round(s.damage * Survivor.VOLCANO_SHARE, 1) .. " every " .. Survivor.VOLCANO_EVERY .. " s for " ..
            Survivor.VOLCANO_SECONDS .. " s, at most " .. Survivor.VOLCANO_MAXIMUM end,
    ring = function(l) local s = Survivor.WeaponStats(fake({ bolt = l }, 1, { bolt = "ring" }), "bolt")
        return s.count .. " bolts of " .. round(s.damage, 1) .. " circling at " .. Survivor.RING_RADIUS .. " px, one more every " ..
            round(s.cooldown, 2) .. " s" end,
    infinite = function(l) local s = Survivor.WeaponStats(fake({ cleave = l }, 1, { cleave = "infinite" }), "cleave")
        return round(Survivor.INFINITE_SHARE * s.damage / s.cooldown, 1) .. "/s along an 8 of " ..
            round(s.radius * Survivor.INFINITE_LOBE) .. " px, nudge every " .. Survivor.INFINITE_PUSH_EVERY .. " s" end,
    knockout = function(l) local s = Survivor.WeaponStats(fake({ cleave = l }, 1, { cleave = "knockout" }), "cleave")
        return s.count .. " blocks of " .. round(s.damage * Survivor.KNOCKOUT_SHARE, 1) .. " in " .. round(s.radius) ..
            " px, every " .. round(s.cooldown, 2) .. " s" end,
    zero = function(l) local s = Survivor.WeaponStats(fake({ nova = l }, 1, { nova = "zero" }), "nova")
        return round(Survivor.ZERO_SHARE * s.damage / s.cooldown, 1) .. "/s in " .. round(s.radius) ..
            " px, speed down to " .. round(100 * Survivor.SLOW_FLOOR) .. "% at the tower" end,
    iced = function(l) local s = Survivor.WeaponStats(fake({ nova = l }, 1, { nova = "iced" }), "nova")
        return "pulse " .. round(s.damage, 1) .. " in " .. round(s.radius) .. " px every " .. round(s.cooldown, 2) ..
            " s, iced " .. Survivor.ICED_SECONDS .. " s" end,
    blast = function(l) local s = Survivor.WeaponStats(fake({ arcane = l }, 1, { arcane = "blast" }), "arcane")
        return "ring of " .. round(s.damage * s.count * Survivor.BLAST_SHARE, 1) .. " in " ..
            (Survivor.BLAST_RADIUS + Survivor.BLAST_STEP * l) .. " px every " .. round(s.cooldown, 2) .. " s" end,
    beam = function(l) local s = Survivor.WeaponStats(fake({ arcane = l }, 1, { arcane = "beam" }), "arcane")
        return "beam " .. round(Survivor.BEAM_SHARE * s.count * s.damage / s.cooldown, 1) .. "/s to the farthest monster" end,
    rapid = function(l) local s = Survivor.WeaponStats(fake({ arrows = l }, 1, { arrows = "rapid" }), "arrows")
        return s.count .. " arrows of " .. round(s.damage, 1) .. " every " .. round(s.cooldown, 2) .. " s" end,
    needle = function(l) local s = Survivor.WeaponStats(fake({ arrows = l }, 1, { arrows = "needle" }), "arrows")
        return s.count .. " arrows of " .. round(s.damage, 1) .. ", bleed " .. round(s.bleed, 1) .. "/s per stack for " ..
            Survivor.NEEDLE_SECONDS .. " s" end,
    tesla = function(l) local s = Survivor.WeaponStats(fake({ lightning = l }, 1, { lightning = "tesla" }), "lightning")
        return round(Survivor.TESLA_SHARE * s.damage, 1) .. "/s within " .. Survivor.TESLA_FIELD .. " px, jumps " ..
            Survivor.TESLA_DEPTH .. " x " .. Survivor.TESLA_JUMP .. " px" end,
    surge = function(l) local s = Survivor.WeaponStats(fake({ lightning = l }, 1, { lightning = "surge" }), "lightning")
        return "every monster for " .. round(s.damage, 1) .. " every " .. round(s.cooldown, 2) .. " s" end,
    glacier = function(l) local s = Survivor.WeaponStats(fake({ icelance = l }, 1, { icelance = "glacier" }), "icelance")
        return "lance " .. round(s.damage, 1) .. ", ice block " .. round(s.plain * Survivor.GLACIER_SHARE, 1) .. " in " ..
            Survivor.GLACIER_RADIUS .. " px" end,
    bite = function(l) local s = Survivor.WeaponStats(fake({ icelance = l }, 1, { icelance = "bite" }), "icelance")
        return "lance " .. round(s.damage, 1) .. ", frost " .. round(s.plain * Survivor.BITE_SHARE, 1) .. " through up to " ..
            (Survivor.BITE_FIRST + Survivor.BITE_STEP * l) .. " monsters" end,
    banish = function(l) local s = Survivor.WeaponStats(fake({ smite = l }, 1, { smite = "banish" }), "smite")
        return s.count .. " toughest monster(s) killed every " .. round(s.cooldown, 2) .. " s" end,
    scorch = function(l) local s = Survivor.WeaponStats(fake({ smite = l }, 1, { smite = "scorch" }), "smite")
        return s.count .. " strikes of " .. round(s.damage, 1) .. ", scorch " .. round(s.plain * Survivor.SCORCH_SHARE, 1) .. "/s" end,
    big = function(l) local s = Survivor.WeaponStats(fake({ knives = l }, 1, { knives = "big" }), "knives")
        return s.count .. " knife of " .. round(s.damage, 1) .. " every " .. round(s.cooldown, 2) .. " s, passes " .. s.pierce .. ", stuns" end,
    wind = function(l) local s = Survivor.WeaponStats(fake({ knives = l }, 1, { knives = "wind" }), "knives")
        return s.count .. " knives of " .. round(s.damage, 1) .. ", whirlwinds of " .. Survivor.FORCES.wind.radius .. " px, at most " ..
            Survivor.WIND_MAXIMUM end,
    dog = function(l) local s = Survivor.WeaponStats(fake({ axe = l }, 1, { axe = "dog" }), "axe")
        return s.count .. " dog(s) of " .. round(s.damage, 1) .. " every " .. round(s.cooldown, 2) .. " s" end,
    bouncy = function(l) local s = Survivor.WeaponStats(fake({ axe = l }, 1, { axe = "bouncy" }), "axe")
        return s.count .. " axe(s) of " .. round(s.damage, 1) .. ", up to " .. Survivor.BOUNCY_HOPS .. " bounces in " ..
            Survivor.BOUNCY_RANGE .. " px" end,
    wrath = function(l) local d = defense({ revenge = l }, 1, { revenge = "wrath" })
        return "shockwave " .. round(d.revenge) .. " to " .. round(d.revenge * Survivor.WRATH_MAXIMUM) .. ", +" ..
            round(100 * Survivor.WRATH_GROWTH) .. "% a second" end,
    retaliate = function(l) local d = defense({ revenge = l }, 1, { revenge = "retaliate" })
        return (l + 1) .. " bolts of " .. round(d.revenge * Survivor.RETALIATE_SHARE) .. " at the last attackers" end,
    venom = function(l) local d = defense({ thorns = l }, 1, { thorns = "venom" })
        return "thorns " .. round(d.thorns, 1) .. "/s, poison " .. round(d.venom, 1) .. "/s for " .. Survivor.VENOM_SECONDS ..
            " s, jumps once " .. Survivor.VENOM_JUMP .. " px" end,
    bramble = function(l) local d = defense({ thorns = l }, 1, { thorns = "bramble" })
        return "thorns " .. round(d.thorns, 1) .. "/s from " .. round(d.bramble) .. " px out, root " .. round(d.root, 1) .. " s once" end,
    bulwark = function(l) local d = defense({ barrier = l }, 1, { barrier = "bulwark" })
        return "shield " .. round(d.shield) .. ", refills " .. round(d.shieldRefill) .. "/s after " .. round(d.shieldPause, 1) .. " s, blocks one whole hit per fill" end,
    retribution = function(l) local d = defense({ barrier = l }, 1, { barrier = "retribution" })
        return "shield " .. round(d.shield) .. ", " .. round(100 * d.shieldReflect) .. "% back, break blast " .. round(d.retribution) ..
            ", refill " .. round(d.shieldBreakPause, 1) .. " s after a break" end,
}

local items = {}
for _, item in ipairs(Survivor.ITEMS) do
    assert(familyOf[item.key], item.key .. " has no family: add it to FAMILIES")
    assert(TEXT[item.key], item.key .. " has no name in UI/SurvivorArena.lua")
    local entry = { key = item.key, kind = item.kind, name = TEXT[item.key].name, description = TEXT[item.key].description,
        maximum = item.maximum, color = hex(item.color), icon = item.icon:match("[^\\]+$"), family = familyOf[item.key],
        requires = item.requires or {}, paths = item.paths or {}, levels = {} }
    if item.kind == "active" then
        local ranged = Survivor.RANGED[item.key]
        entry.fire = ranged and { fire = ranged.fire, aim = ranged.aim, homing = ranged.homing, boomerang = ranged.boomerang,
            slow = ranged.slow, speed = ranged.speed } or { fire = item.key }
        for level = 1, item.maximum do
            local stats = Survivor.WeaponStats(fake({ [item.key] = level }), item.key)
            local hits = stats.count or 1
            entry.levels[level] = { damage = round(stats.damage), cooldown = round(stats.cooldown, 2), count = stats.count,
                pierce = (stats.pierce or 0) > 0 and (stats.pierce >= 99 and "all" or stats.pierce) or nil,
                area = round(stats.splash or stats.radius or 0), dps = round(stats.damage * hits / stats.cooldown) }
        end
    else
        assert(SUMMARY[item.key], item.key .. " has no SUMMARY line")
        for level = 1, item.maximum do entry.levels[level] = SUMMARY[item.key](level) end
    end
    items[#items + 1] = entry
end

local paths = {}
for _, path in ipairs(Survivor.PATHS) do
    assert(not Survivor.ITEM_BY_KEY[path.key], path.key .. " is a path and an item")
    assert(TEXT[path.key], path.key .. " has no PATH_TEXT entry in UI/SurvivorArena.lua")
    assert(PATH_SUMMARY[path.key], path.key .. " has no PATH_SUMMARY line")
    local links = PATH_LINKS[path.key] or {}
    local entry = { key = path.key, of = path.of, name = TEXT[path.key].name, description = TEXT[path.key].description, levels = {},
        drops = links.drops or {}, adds = links.adds or {}, boosts = links.boosts }
    for level = 1, Survivor.ITEM_BY_KEY[path.of].maximum do entry.levels[level] = PATH_SUMMARY[path.key](level) end
    paths[#paths + 1] = entry
end

local families = {}
for _, family in ipairs(FAMILIES) do families[#families + 1] = { group = family.group, name = family.name, keys = family.keys } end

-- the elemental afflictions: numbers from the element constants of Survivor.lua, names and lines from ELEMENT_TEXT in UI/SurvivorArena.lua
local arena = readFile("UI/SurvivorArena.lua")
local elementBlock = assert(arena:match("local ELEMENT_TEXT = (%b{})"), "UI/SurvivorArena.lua has no ELEMENT_TEXT")
local ELEMENT_TEXT = {}
for key, body in elementBlock:gmatch("\n%s+(%w+) = (%b{})") do
    local texts = {}
    for field, text in body:gmatch('(%w+) = Text%["(.-)"%]') do texts[field] = text end
    ELEMENT_TEXT[key] = texts
end
local TARGET_TYPES = { "attack" }
for _, key in ipairs(Survivor.ELEMENT_PASSIVES) do TARGET_TYPES[#TARGET_TYPES + 1] = key end
local function hex(color)
    return string.format("#%02x%02x%02x", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
        math.floor(color[3] * 255 + 0.5))
end
local elementList = {}
for _, element in ipairs(Survivor.ELEMENTS) do
    local texts = assert(ELEMENT_TEXT[element.key], element.key .. " has no ELEMENT_TEXT entry in UI/SurvivorArena.lua")
    local entry = { key = element.key, name = assert(texts.name), modifier = assert(texts.description), color = hex(element.color),
        natives = {}, on = {} }
    for _, target in ipairs(TARGET_TYPES) do
        entry.on[target] = assert(texts[target], element.key .. ": no ELEMENT_TEXT line for " .. target)
    end
    for key in pairs(element.natives) do
        assert(Survivor.ITEM_BY_KEY[key], element.key .. ": unknown native " .. key)
        entry.natives[#entry.natives + 1] = key
    end
    table.sort(entry.natives)
    elementList[#elementList + 1] = entry
end
for _, key in ipairs(Survivor.ELEMENT_PASSIVES) do assert(Survivor.ITEM_BY_KEY[key], "element passive " .. key .. " is no Survivor item") end
-- prompt levels: the menus take turns in PROMPT_ORDER from PROMPT_FIRST, one every PROMPT_EVERY levels
local function promptLevels(kind)
    for index, name in ipairs(Survivor.PROMPT_ORDER) do
        if name == kind then
            return Survivor.PROMPT_FIRST + (index - 1) * Survivor.PROMPT_EVERY, Survivor.PROMPT_EVERY * #Survivor.PROMPT_ORDER
        end
    end
    error("no " .. kind .. " in PROMPT_ORDER")
end
local elementFirst, elementEvery = promptLevels("element")
local pathFirst, pathEvery = promptLevels("path")
local elements = { list = elementList, targets = TARGET_TYPES, first = elementFirst, every = elementEvery,
    offer = Survivor.ELEMENT_OFFER, bank = Survivor.ELEMENT_BANK, slots = Survivor.MAXIMUM.active + #Survivor.ELEMENT_PASSIVES,
    passives = Survivor.ELEMENT_PASSIVES, targetKeys = Survivor.ELEMENT_TARGET_KEYS }

local data = { items = items, families = families, synergies = SYNERGIES, maximum = Survivor.MAXIMUM, elements = elements,
    paths = paths, pathLevels = { first = pathFirst, every = pathEvery },
    offer = Survivor.OFFER_SIZE, heal = Survivor.HEAL_AMOUNT, version = readFile("GuildGames.toc"):match("## Version:%s*([^\r\n]+)") }

-- a small JSON writer (arrays are tables with [1], the rest objects with sorted keys)
local function encode(value)
    local kind = type(value)
    if kind == "string" then
        return '"' .. value:gsub('[%c"\\<>]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
    elseif kind == "number" then
        return value == math.floor(value) and string.format("%d", value) or string.format("%.4g", value)
    elseif kind == "boolean" then
        return tostring(value)
    elseif kind == "table" then
        local parts = {}
        if value[1] ~= nil or next(value) == nil then
            for _, element in ipairs(value) do parts[#parts + 1] = encode(element) end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys = {}
        for key in pairs(value) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do parts[#parts + 1] = encode(key) .. ":" .. encode(value[key]) end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

local template = readFile("tools/survivor_skills_page.html")
local start, finish = template:find("__SURVIVOR_DATA__", 1, true)
assert(start, "tools/survivor_skills_page.html has no __SURVIVOR_DATA__")
local page = template:sub(1, start - 1) .. encode(data) .. template:sub(finish + 1)

-- the Play tab runs the web build of the same TypeScript the addon's Survivor.lua comes from; a bundle built from other
-- sources than the committed Lua is refused
local bundle = readFile("survivor/build/web/survivor.js")
local bundleSource = assert(bundle:match("^// GENERATED[^\n]- source (%x+)"), "survivor/build/web/survivor.js has no source checksum")
local luaSource = assert(readFile("Core/Minigames/Survivor.lua"):match("checksum %x+ source (%x+)"), "Survivor.lua has no source checksum")
assert(bundleSource == luaSource, "survivor/build/web/survivor.js is stale (source " .. bundleSource .. ", Survivor.lua "
    .. luaSource .. "): run `npm run build` in guildgames/survivor")
assert(not bundle:find("</script", 1, true), "the bundle contains </script")
local gameStart, gameFinish = page:find("__SURVIVOR_GAME__", 1, true)
assert(gameStart, "tools/survivor_skills_page.html has no __SURVIVOR_GAME__")
page = page:sub(1, gameStart - 1) .. bundle .. page:sub(gameFinish + 1)
local handle = assert(io.open("docs/survivor-skills.html", "wb"))
handle:write(page)
handle:close()
print(string.format("docs/survivor-skills.html: %d abilities, %d families, %d elements, %d prompts at most", #items, #families,
    #elementList, elements.slots))
