-- Builds docs/survivor-skills.html: a helper page with every Survivor ability, its group, family, numbers per level and
-- how the abilities relate (which upgrade is offered with which ability, and a few hand-written synergies).
--   luajit tools/survivor_skills_page.lua      (run from the guildgames folder)
-- The numbers come from Core/Minigames/Survivor.lua, the names and descriptions from UI/SurvivorArena.lua (ITEM_TEXT), so
-- run it again after a Survivor change. The page itself is tools/survivor_skills_page.html with __SURVIVOR_DATA__ in it,
-- and __SURVIVOR_GAME__ for the web build of the rules (survivor/build/web/survivor.js: `npm run build` in survivor/ first).
-- The "Paths & elements" tab shows the split paths and the elemental afflictions as the game has them (Survivor.ELEMENTS
-- and the other element constants, the texts of ELEMENT_TEXT in UI/SurvivorArena.lua).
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

-- names and descriptions (English) from the arena's ITEM_TEXT
local TEXT = {}
for key, name, description in readFile("UI/SurvivorArena.lua"):gmatch(
        '\n%s+(%w+) = { name = Text%["(.-)"%], description = Text%["(.-)"%] }') do
    TEXT[key] = { name = name, description = description }
end

-- families inside each group (the boxes on the page); every ability must be in exactly one
local FAMILIES = {
    { group = "active", name = "Projectiles", keys = { "bolt", "arcane", "shadow", "arrows", "fireball", "icelance", "knives", "axe" } },
    { group = "active", name = "Around the tower", keys = { "cleave", "nova" } },
    { group = "active", name = "Chains and strikes", keys = { "lightning", "smite", "starfall" } },
    { group = "upgrade", name = "Weapon upgrades", keys = { "might", "haste", "volley", "pierce", "reach" } },
    { group = "upgrade", name = "Thorn upgrades", keys = { "venom", "bramble", "siphon" } },
    { group = "upgrade", name = "Barrier upgrades", keys = { "bulwark", "retribution" } },
    { group = "upgrade", name = "Healing upgrade", keys = { "overgrowth" } },
    { group = "upgrade", name = "Life upgrades", keys = { "heartwood", "colossus", "phoenix", "eternal" } },
    { group = "passive", name = "Hard skin", keys = { "thorns", "deflect", "armor", "frostaura" } },
    { group = "passive", name = "Shield", keys = { "barrier" } },
    { group = "passive", name = "Strike back", keys = { "revenge" } },
    { group = "passive", name = "Life", keys = { "regen", "leech", "laststand", "vitality", "undying" } },
}

-- links the requires lists do not show (checked against the code by hand: keep them true)
local SYNERGIES = {
    { from = "laststand", to = "regen", text = "Below 40% health regeneration heals 50% more per level" },
    { from = "laststand", to = "leech", text = "Below 40% health leech heals 50% more per level" },
    { from = "laststand", to = "siphon", text = "Below 40% health siphon heals 50% more per level" },
    { from = "might", to = "venom", text = "Might also raises venom damage" },
    { from = "heartwood", to = "overgrowth", text = "More maximum health makes a bigger overgrowth shield" },
    { from = "vitality", to = "overgrowth", text = "More maximum health makes a bigger overgrowth shield" },
}

local function round(value, places)
    local factor = 10 ^ (places or 1)
    return math.floor(value * factor + 0.5) / factor
end

-- a run with only `items` (level 1, no elements), for the numbers of one ability
local function fake(items, level)
    local run = { items = items, level = level or 1, elements = {}, maxHp = Survivor.BASE_HP }
    run.maxHp = Survivor.MaxHealth(run)
    return run
end
local function defense(items, level) return Survivor.DefenseStats(fake(items, level)) end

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
    heartwood = function(l) return "max health x" .. round(Survivor.MaxHealth(fake({ vitality = 1, heartwood = l })) / Survivor.MaxHealth(fake({ vitality = 1 })), 2) end,
    colossus = function(l) return "damage x" .. round(Survivor.WeaponStats(fake({ bolt = 1, vitality = 4, colossus = l }), "bolt").damage / Survivor.WeaponStats(fake({ bolt = 1, vitality = 4 }), "bolt").damage, 2) .. " at 200 max health" end,
    phoenix = function(l) return "rising burst of " .. round(defense({ undying = 1, phoenix = l }).phoenix) .. " (" .. (50 * l) .. "% of 100 max health), pushes " .. Survivor.PHOENIX_PUSH .. " px" end,
    eternal = function(l) return "undying ready again after " .. defense({ undying = 1, eternal = l }).eternal .. " s" end,
    might = function(l) return "damage x" .. round(Survivor.WeaponStats(fake({ bolt = 1, might = l }), "bolt").damage / Survivor.WeaponStats(fake({ bolt = 1 }), "bolt").damage, 2) end,
    haste = function(l) return "cooldowns x" .. round(Survivor.WeaponStats(fake({ bolt = 1, haste = l }), "bolt").cooldown / Survivor.WeaponStats(fake({ bolt = 1 }), "bolt").cooldown, 2) end,
    volley = function(l) return "+" .. l .. " projectile per volley" end,
    pierce = function(l) return "+" .. l .. " monster passed through" end,
    reach = function(l) return "areas x" .. round(Survivor.WeaponStats(fake({ cleave = 1, reach = l }), "cleave").radius / Survivor.WeaponStats(fake({ cleave = 1 }), "cleave").radius, 2) end,
    venom = function(l) return round(defense({ venom = l }).venom) .. " poison damage per second for " .. Survivor.VENOM_SECONDS .. " s" end,
    bramble = function(l) local d = defense({ bramble = l }) return "thorns reach " .. round(d.bramble) .. " px further, root " .. round(d.root) .. " s once" end,
    siphon = function(l) return "heals " .. round(100 * defense({ siphon = l }).siphon) .. "% of thorn, deflect and venom damage" end,
    bulwark = function(l) local d = defense({ barrier = 1, bulwark = l }) return "shield +" .. (5 * l) .. ", refills " .. round(d.shieldRefill) .. "/s after " .. round(d.shieldPause) .. " s" end,
    retribution = function(l) return "blast of " .. round(60 + 30 * l) .. "% of the shield (" .. round(defense({ barrier = 5, retribution = l }).retribution) .. " with barrier 5)" end,
    overgrowth = function(l) return "overflow healing becomes a shield of up to " .. (10 * l) .. "% of max health (" .. round(defense({ overgrowth = l }).overgrowth) .. " at 100)" end,
}

local function hex(color)
    return string.format("#%02x%02x%02x", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5))
end

local familyOf = {}
for index, family in ipairs(FAMILIES) do
    for _, key in ipairs(family.keys) do
        assert(not familyOf[key], key .. " is in two families")
        assert(Survivor.ITEM_BY_KEY[key], key .. " is not a Survivor item")
        assert(Survivor.ITEM_BY_KEY[key].kind == family.group, key .. " is in a family of another group")
        familyOf[key] = index
    end
end

local items = {}
for _, item in ipairs(Survivor.ITEMS) do
    assert(familyOf[item.key], item.key .. " has no family: add it to FAMILIES")
    assert(TEXT[item.key], item.key .. " has no name in UI/SurvivorArena.lua")
    local entry = { key = item.key, kind = item.kind, name = TEXT[item.key].name, description = TEXT[item.key].description,
        maximum = item.maximum, color = hex(item.color), icon = item.icon:match("[^\\]+$"), family = familyOf[item.key],
        requires = item.requires or {}, excludes = item.excludes or {}, levels = {} }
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
local elements = { list = elementList, targets = TARGET_TYPES, first = Survivor.ELEMENT_FIRST, every = Survivor.ELEMENT_EVERY,
    offer = Survivor.ELEMENT_OFFER, bank = Survivor.ELEMENT_BANK, slots = Survivor.MAXIMUM.active + #Survivor.ELEMENT_PASSIVES,
    passives = Survivor.ELEMENT_PASSIVES, targetKeys = Survivor.ELEMENT_TARGET_KEYS }

local data = { items = items, families = families, synergies = SYNERGIES, maximum = Survivor.MAXIMUM, elements = elements,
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
