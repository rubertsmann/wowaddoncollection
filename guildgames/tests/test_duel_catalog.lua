-- The duel ability catalog (Core/Minigames/DuelAbilities.lua): shape, counts, learners and the effect vocabulary; the
-- boss moves (one per shipped dungeon boss, Core/Data/BossMoveData.lua) on their own.

-- ABILITIES: the 100 of the catalog; ALL: with the boss moves
local function load(harness)
    local catalog = harness.addon().DuelAbilities
    catalog.ABILITIES, catalog.ALL = {}, catalog.LIST
    for _, entry in ipairs(catalog.LIST) do
        if not entry.boss then catalog.ABILITIES[#catalog.ABILITIES + 1] = entry end
    end
    return catalog
end

local function set(list)
    local result = {}
    for _, value in ipairs(list) do result[value] = true end
    return result
end

local EFFECT_VALUES = {
    kind = set({ "burn", "bleed", "poison", "decay" }), who = set({ "self", "target" }), stat = set({ "atk", "def" }),
    status = set({ "burn", "poison", "bleed", "decay", "control", "boosted" }),
    condition = set({ "selfBelow", "targetAsleep" }),
}
local PERCENT_FIELDS = set({ "chance", "pct", "share", "below" })
local NEEDS_POWER = set({ "multiHit", "lifesteal", "recoil", "execute", "pierce", "charge", "sacrifice", "bonusVsStatus", "splash", "throw" })

-- One effect list: vocabulary, exactly its fields, values in bounds; the lists inside a `when` too.
local function checkEffects(harness, addon, entry, effects)
    local catalog, label = addon.DuelAbilities, entry.id
    for _, effect in ipairs(effects) do
        local fields = catalog.EFFECTS[effect.type]
        harness.truthy(fields, label .. " unknown effect " .. tostring(effect.type))
        local allowed = set(fields)
        for key, value in pairs(effect) do
            if key ~= "type" then
                harness.truthy(allowed[key], label .. " " .. effect.type .. " has an unknown field " .. key)
                if key == "condition" and effect.type == "when" then
                    harness.truthy(addon.DuelEffects.CONDITIONS[value], label .. " condition " .. tostring(value))
                elseif EFFECT_VALUES[key] then harness.truthy(EFFECT_VALUES[key][value], label .. " " .. key .. " = " .. tostring(value)) end
                if PERCENT_FIELDS[key] then harness.truthy(value >= 0 and value <= 100, label .. " " .. key) end
                if key == "element" then harness.truthy(set(catalog.ELEMENTS)[value], label .. " field element") end
                if key == "turns" then harness.truthy(value >= 1 and value <= 5, label .. " turns") end
                if key == "stages" then harness.truthy(value ~= 0 and math.abs(value) <= 2, label .. " stages") end
                if key == "power" then harness.truthy(value > 0 and value <= 150, label .. " power of " .. effect.type) end
                if key == "per" then harness.truthy(addon.DuelEffects.COUNTS[value], label .. " counts " .. tostring(value)) end
                if key == "effects" or key == "instead" then checkEffects(harness, addon, entry, value) end
            end
        end
        if NEEDS_POWER[effect.type] then harness.truthy(entry.power > 0, label .. " " .. effect.type .. " needs power") end
    end
end

return {
    ["duel catalog: 100 abilities with unique ids and names, counts per rarity"] = function(harness)
        local catalog = load(harness)
        harness.equal(#catalog.ABILITIES, 100)
        local ids, names, rarities = {}, {}, {}
        for _, entry in ipairs(catalog.ABILITIES) do
            harness.truthy(type(entry.id) == "string" and entry.id:match("^[a-z][%w]*$") and #entry.id <= 24, "id " .. tostring(entry.id))
            harness.truthy(not ids[entry.id], "id twice " .. entry.id); ids[entry.id] = true
            harness.truthy(not names[entry.name], "name twice " .. entry.name); names[entry.name] = true
            rarities[entry.rarity] = (rarities[entry.rarity] or 0) + 1
        end
        for rarity, definition in pairs(catalog.RARITIES) do harness.equal(rarities[rarity], definition.count, rarity) end
        for _, id in ipairs({ "attack", "block", "guard", "focus" }) do harness.truthy(not ids[id], "a base move id is reused: " .. id) end
        local addon = harness.addon()
        for _, entry in ipairs(addon.DuelAbilities.LIST) do
            harness.truthy(addon.DuelMoves.MOVES[entry.id] == entry, entry.id .. " is a registered duel move")
            harness.truthy(entry.icon:find("^Interface\\Icons\\%a"), entry.id .. " icon")
        end
    end,

    ["duel catalog: every element has every rarity, every creature matchup names real elements"] = function(harness)
        local catalog = load(harness)
        local elements, seen = set(catalog.ELEMENTS), {}
        for _, entry in ipairs(catalog.ABILITIES) do
            harness.truthy(elements[entry.element], entry.id .. " element " .. tostring(entry.element))
            seen[entry.element .. ":" .. entry.rarity] = true
        end
        for element in pairs(elements) do
            for rarity in pairs(catalog.RARITIES) do harness.truthy(seen[element .. ":" .. rarity], element .. " has no " .. rarity) end
        end
        local resisted, weak = {}, {}
        for typeName, matchup in pairs(catalog.MATCHUPS) do
            harness.truthy(catalog.CREATURE_TYPES[typeName], "matchup for an unknown type " .. tostring(typeName))
            harness.truthy(elements[matchup.resists] and elements[matchup.weak] and matchup.resists ~= matchup.weak, "type " .. typeName)
            resisted[matchup.resists], weak[matchup.weak] = true, true
        end
        for element in pairs(elements) do harness.truthy(weak[element], "no creature type is weak to " .. element) end
    end,

    ["duel catalog: type-bound abilities name real types, legendaries are bound, every type gets a legendary"] = function(harness)
        local catalog = load(harness)
        local typeIDs = {}
        for typeName, typeID in pairs(catalog.CREATURE_TYPES) do
            harness.truthy(typeName:match("^[a-z]+$") and type(typeID) == "number" and typeID % 1 == 0 and typeID > 0, "creature type " .. typeName)
            harness.truthy(not typeIDs[typeID], "creature type id twice " .. typeID); typeIDs[typeID] = true
        end
        for _, typeName in ipairs(catalog.LEARNER_TYPES) do
            harness.truthy(catalog.CREATURE_TYPES[typeName], "learner type without an id " .. typeName)
        end
        local validTypes, bound = set(catalog.LEARNER_TYPES), 0
        local legendaryFor, signatureFor = {}, {}
        for _, entry in ipairs(catalog.ABILITIES) do
            if entry.learners ~= nil then
                bound = bound + 1
                harness.truthy(type(entry.learners) == "table" and #entry.learners >= 1, entry.id .. " learners empty")
                local seen = {}
                for _, typeName in ipairs(entry.learners) do
                    harness.truthy(validTypes[typeName], entry.id .. " unknown learner type " .. tostring(typeName))
                    harness.truthy(not seen[typeName], entry.id .. " learner twice " .. tostring(typeName)); seen[typeName] = true
                    signatureFor[typeName] = true
                    if entry.rarity == "legendary" then legendaryFor[typeName] = true end
                end
            end
            if entry.rarity == "legendary" then harness.truthy(entry.learners ~= nil, entry.id .. " legendary open to all") end
        end
        local limits = catalog.LEARNER_LIMITS.bound
        harness.truthy(bound >= limits[1] and bound <= limits[2], "type-bound count " .. bound)
        for _, typeName in ipairs(catalog.LEARNER_TYPES) do
            harness.truthy(legendaryFor[typeName], "type " .. typeName .. " can learn no legendary")
            harness.truthy(signatureFor[typeName], "type " .. typeName .. " has no signature ability")
        end
    end,

    ["duel catalog: stats stay in bounds and every effect is from the vocabulary with exactly its fields"] = function(harness)
        local catalog = load(harness)
        for _, entry in ipairs(catalog.ALL) do
            local label = entry.id
            local rarity = catalog.RARITIES[entry.rarity]
            harness.truthy(type(entry.power) == "number" and entry.power >= 0 and entry.power <= 150, label .. " power")
            harness.truthy(entry.accuracy >= 50 and entry.accuracy <= 100, label .. " accuracy")
            harness.truthy(entry.cooldown >= rarity.cooldown[1] and entry.cooldown <= rarity.cooldown[2], label .. " cooldown")
            harness.truthy(type(entry.description) == "string" and #entry.description >= 10 and #entry.description <= 160, label .. " description")
            harness.truthy(entry.power > 0 or #entry.effects > 0, label .. " does nothing")
            checkEffects(harness, harness.addon(), entry, entry.effects)
        end
    end,

    ["duel catalog: one legendary boss move per dungeon boss (WoW Forever: per boss without a catalog skill), bound to its type, kept out of the pools"] = function(harness)
        local addon = harness.addon()
        local catalog, Dungeons = load(harness), addon.Dungeons
        local bosses, moves, names, kinds = 0, 0, {}, {}
        local skilled = {}   -- bosses of the WoW Forever dungeons that fight with a catalog ability instead
        for _, dungeon in ipairs(addon.ForeverDungeonData.DUNGEONS) do
            for _, boss in ipairs(dungeon.bosses) do skilled[boss.npc] = boss.skill ~= nil end
        end
        for _, dungeon in ipairs(addon.DungeonData.DUNGEONS) do
            for _, boss in ipairs(Dungeons.Bosses(dungeon.key)) do
                local move = catalog.BossMove(boss.npc)
                if not skilled[boss.npc] then bosses = bosses + 1 end
                harness.equal(move ~= nil, not skilled[boss.npc], "boss " .. boss.npc .. " has a move")
                if move then
                    moves = moves + 1
                    harness.equal(move.id, "boss" .. boss.npc); harness.equal(move.boss, boss.npc); harness.equal(move.dungeon, dungeon.key)
                    harness.equal(move.rarity, "legendary", move.id)
                    harness.truthy(catalog.CanLearn(move.id, boss.ty), move.id .. " learnable by its boss's type " .. tostring(boss.ty))
                    harness.truthy(move.learners and #move.learners == 1, move.id .. " bound to one type")
                    harness.truthy(not names[move.name], "name twice " .. move.name); names[move.name] = true
                    harness.truthy(#move.name <= 40, move.id .. " name fits: " .. move.name)
                    harness.truthy(addon.Items.Get(addon.Items.BookID(move.id)), move.id .. " has its book")
                    kinds[move.kind] = true
                end
            end
        end
        harness.equal(moves, bosses)
        harness.truthy(bosses >= 150, "every shipped boss: " .. bosses)
        for kind in pairs(catalog.BOSS_KINDS) do harness.truthy(kinds[kind], "kind " .. kind .. " is used") end
        -- the pools: no boss move in a rarity pool or a random loadout
        for _, entry in ipairs(catalog.OfRarity("legendary")) do harness.truthy(not entry.boss, entry.id .. " in the legendary pool") end
        harness.equal(#catalog.OfRarity("legendary"), catalog.RARITIES.legendary.count)
        for typeID = 0, 15 do
            for _, entry in ipairs(catalog.LearnableBy(typeID)) do harness.truthy(not entry.boss, entry.id .. " learnable at random") end
        end
        harness.equal(catalog.BossMove(11517).name, "Follow-through")
        harness.equal(catalog.BossMove(1), nil)
    end,
}
