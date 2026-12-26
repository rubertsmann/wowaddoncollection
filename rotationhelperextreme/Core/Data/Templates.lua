-- Profile templates: a class's spells by role, as rank-1 spell ids (the client gives their names in its own
-- language), and the rules built from the ranks the character knows. PURE Lua: no WoW calls; the spellbook, the
-- name lookup and the known-spell test are parameters.
local _, addon = ...

local Templates = {}
addon.Templates = Templates

-- rank-1 ids of the shaman's healing kit (Water Shield and Riptide are runes with one rank)
Templates.SHAMAN = { EARTH_SHOCK = 8042, WATER_SHIELD = 408510, RIPTIDE = 408521, CHAIN_HEAL = 1064,
    HEALING_WAVE = 331, CURE_POISON = 526, CURE_DISEASE = 2870, PURGE = 370 }

-- Per totem slot (fire, earth, water, air), the totems a healer puts down; the first one the character knows wins.
Templates.SHAMAN_TOTEMS = {
    { 8227, 3599, 8181 },          -- Flametongue, Searing, Frost Resistance
    { 8071, 8075, 8143 },          -- Stoneskin, Strength of Earth, Tremor
    { 5675, 5394, 8166 },          -- Mana Spring, Healing Stream, Poison Cleansing
    { 10595, 8835, 8512, 8177 },   -- Nature Resistance, Grace of Air, Windfury, Grounding
}

-- A lookup from a rank-1 id to the id of the highest rank the character knows: matched by name in the spellbook,
-- else the id itself when the client says it is known (runes are not always listed in the book).
---@param spellbook table[] { id, name } (Api.SpellbookSpells)
---@param nameOf fun(spellId: number): string|nil
---@param isKnown fun(spellId: number): boolean|nil
---@return fun(rank1: number): number|nil
function Templates.Resolver(spellbook, nameOf, isKnown)
    local byName = {}
    for _, spell in ipairs(spellbook) do byName[spell.name] = spell.id end
    return function(rank1)
        local name = nameOf(rank1)
        if name and byName[name] then return byName[name] end
        if isKnown and isKnown(rank1) then return rank1 end
        return nil
    end
end

-- The restoration shaman's rules in priority order: interrupt, shield, four totems, cleanse and purge (out of combat:
-- the client hides group debuffs and enemy buffs in combat), heal over time, then the filler heal.
---@param known fun(rank1: number): number|nil (Templates.Resolver)
---@return table profile { rules }
---@return number[] missing rank-1 ids of the roles the character has no spell for
function Templates.ShamanHealing(known)
    local Store = addon.Store
    local S = Templates.SHAMAN
    local rules, missing = {}, {}
    local function add(rank1, conditions)
        local spellId = known(rank1)
        if spellId then rules[#rules + 1] = Store.NewRule(spellId, conditions)
        else missing[#missing + 1] = rank1 end
    end
    add(S.EARTH_SHOCK, { Store.NewCondition("target"), Store.NewCondition("casting") })
    add(S.WATER_SHIELD, { Store.NewCondition("buff", { negate = true }) })
    for slot, choices in ipairs(Templates.SHAMAN_TOTEMS) do
        local spellId
        for _, rank1 in ipairs(choices) do spellId = spellId or known(rank1) end
        if spellId then
            rules[#rules + 1] = Store.NewRule(spellId, { Store.NewCondition("totem", { slot = slot, seconds = 5, negate = true }) })
        else
            missing[#missing + 1] = choices[1]
        end
    end
    add(S.CURE_POISON, { Store.NewCondition("groupdebuff", { dispel = "Poison" }) })
    add(S.CURE_DISEASE, { Store.NewCondition("groupdebuff", { dispel = "Disease" }) })
    add(S.PURGE, { Store.NewCondition("target"), Store.NewCondition("targetbuff", { dispel = "Magic" }) })
    add(S.RIPTIDE, { Store.NewCondition("combat"), Store.NewCondition("target", { negate = true }),
        Store.NewCondition("targetmybuff", { negate = true, duration = 15 }) })
    add(S.CHAIN_HEAL, { Store.NewCondition("combat") })
    return { rules = rules }, missing
end

-- Every template the editor offers, in menu order. `build(known)` returns the profile and the rank-1 ids of the
-- spells it could not place.
Templates.LIST = {
    { name = "Shaman healing", class = "SHAMAN", build = Templates.ShamanHealing },
}
