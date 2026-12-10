-- Dev script: prints the duel ability table (markdown) from Core/Minigames/DuelAbilities.lua, for the feature doc.
-- Run from guildgames/: luajit tools/duel_abilities_doc.lua > table.md
local Text = setmetatable({}, { __index = function(_, key) return key end })
local addon = { Text = Text, Utility = { Count = function(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end },
    DuelMoves = { SLOTS = 4, MOVES = {}, DEFAULT_MOVESET = { "attack", "block", "guard", "focus" }, Register = function() end } }
assert(loadfile("Core/Minigames/DuelAbilities.lua"))("GuildGames", addon)
local DuelAbilities = addon.DuelAbilities

local function effectText(effect)
    local parts = {}
    for key, value in pairs(effect) do if key ~= "type" then parts[#parts + 1] = key .. "=" .. tostring(value) end end
    table.sort(parts)
    return effect.type .. (#parts > 0 and ("(" .. table.concat(parts, ", ") .. ")") or "")
end

print("| id | name | element | rarity | power | acc. | cd | effects | learners |")
print("|---|---|---|---|---|---|---|---|---|")
for _, entry in ipairs(DuelAbilities.LIST) do
    local effects = {}
    for index, effect in ipairs(entry.effects) do effects[index] = effectText(effect) end
    print(("| %s | %s | %s | %s | %d | %d | %d | %s | %s |"):format(entry.id, entry.name, entry.element, entry.rarity,
        entry.power, entry.accuracy, entry.cooldown, #effects > 0 and table.concat(effects, "; ") or "-",
        entry.learners and table.concat(entry.learners, ", ") or "all"))
end
