-- Dev script: prints the duel ability table (markdown) from Core/Minigames/DuelAbilities.lua, for the feature doc.
-- Run from guildgames/: luajit tools/duel_abilities_doc.lua > table.md          (the catalog's 100)
--                       luajit tools/duel_abilities_doc.lua --boss > table.md  (the boss moves, by dungeon)
local Text = setmetatable({}, { __index = function(_, key) return key end })
local addon = { Text = Text, Utility = { Count = function(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end },
    Locale = { code = "enUS", Format = function(text, values) return (text:gsub("{(%w+)}", function(name) return tostring(values[name]) end)) end },
    Items = { RegisterBook = function() end },
    DuelMoves = { SLOTS = 4, MOVES = {}, DEFAULT_MOVESET = { "attack", "block", "guard", "focus" }, Register = function() end } }
assert(loadfile("Core/Data/BossMoveData.lua"))("GuildGames", addon)
assert(loadfile("Core/Minigames/DuelAbilities.lua"))("GuildGames", addon)
local DuelAbilities = addon.DuelAbilities
local boss = arg[1] == "--boss"

local function effectText(effect)
    local parts = {}
    for key, value in pairs(effect) do if key ~= "type" then parts[#parts + 1] = key .. "=" .. tostring(value) end end
    table.sort(parts)
    return effect.type .. (#parts > 0 and ("(" .. table.concat(parts, ", ") .. ")") or "")
end

if boss then
    print("| dungeon | boss npc | id | name | kind | element | power | acc. | cd | effects | learners |")
    print("|---|---|---|---|---|---|---|---|---|---|---|")
else
    print("| id | name | element | rarity | power | acc. | cd | effects | learners |")
    print("|---|---|---|---|---|---|---|---|---|")
end
for _, entry in ipairs(DuelAbilities.LIST) do
    local effects = {}
    for index, effect in ipairs(entry.effects) do effects[index] = effectText(effect) end
    local effectList, learners = #effects > 0 and table.concat(effects, "; ") or "-", entry.learners and table.concat(entry.learners, ", ") or "all"
    if boss and entry.boss then
        print(("| %s | %d | %s | %s | %s | %s | %d | %d | %d | %s | %s |"):format(entry.dungeon, entry.boss, entry.id, entry.name,
            entry.kind, entry.element, entry.power, entry.accuracy, entry.cooldown, effectList, learners))
    elseif not boss and not entry.boss then
        print(("| %s | %s | %s | %s | %d | %d | %d | %s | %s |"):format(entry.id, entry.name, entry.element, entry.rarity,
            entry.power, entry.accuracy, entry.cooldown, effectList, learners))
    end
end
