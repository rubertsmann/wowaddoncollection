local addonName, addon = ...

-- What an NPC says around a companion duel (pure): the dialogue of an NPC from Core/Data/NpcDialogueData.lua (its own
-- entry, else the generic ones of its tier), one picked per meeting, the placeholders filled, and the line it says in
-- chat after the duel. A dungeon boss (BuildDungeon) speaks its own lines or the generic DUNGEON ones. Check lists every problem of the data file (the offline suite runs it).
---@class NpcDialogueModule
local NpcDialogue = {}
addon.NpcDialogue = NpcDialogue

NpcDialogue.MAX_PAGES = 5
NpcDialogue.MAX_PAGE_CHARS = 200      -- fits the window's text box at the German client's font size
NpcDialogue.MAX_REPLY_CHARS = 40      -- one line of a reply row
NpcDialogue.PLACEHOLDERS = { name = true, player = true, team = true, count = true, level = true }
NpcDialogue.INNKEEPER_PLACEHOLDERS = { name = true, player = true, wounded = true, fainted = true }
NpcDialogue.INNKEEPER_KINDS = { "hurt", "fainted", "well" }
-- a dungeon boss's lines: its team comes with the duel, so {team} and {count} are not offered
NpcDialogue.DUNGEON_PLACEHOLDERS = { name = true, player = true, level = true, dungeon = true }
NpcDialogue.TIERS = { "normal", "elite", "rare", "boss" }

---@class NpcDialogueBuilt
---@field pages string[] filled, escaped pages
---@field fight string my reply that starts the duel
---@field leave string my reply that closes the window
---@field special boolean the NPC has its own entry

---@return table
local function data() return addon.NpcDialogueData or { GENERIC = {}, NPCS = {}, REPLIES = {} } end

-- The NPC's own entry, or nil.
---@param npcID integer|nil
---@return table|nil
function NpcDialogue.Entry(npcID)
    local entry = npcID and data().NPCS[npcID]
    return type(entry) == "table" and entry or nil
end

-- The npc ids that have an own entry, ascending.
---@return integer[]
function NpcDialogue.SpecialIds()
    local ids = {}
    for npcID in pairs(data().NPCS) do ids[#ids + 1] = npcID end
    table.sort(ids)
    return ids
end

---@param list table|nil
---@param seed integer
---@return any
local function pick(list, seed)
    if type(list) ~= "table" or #list == 0 then return nil end
    return list[(math.floor(math.abs(seed)) % #list) + 1]
end

-- The dialogue (a list of raw pages) for `npc` and `seed`, and its entry (nil: generic of its tier).
---@param npc DialogNpc
---@param seed integer
---@return string[]
---@return table|nil entry
function NpcDialogue.Pick(npc, seed)
    local entry = NpcDialogue.Entry(npc.npc)
    local dialogue = entry and pick(entry.dialogues, seed)
    if dialogue then return dialogue, entry end
    local generic = data().GENERIC
    return pick(generic[addon.NpcDuels.Tier(npc)], seed) or pick(generic.normal, seed) or { "{name}." }, nil
end

-- "A", "A and B", "A, B and C" ("no one" for none).
---@param names string[]
---@return string
function NpcDialogue.JoinNames(names)
    if #names == 0 then return "no one" end
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- The placeholder values for `npc` with `team` (its fighters; a boss's own lead is left out) and my name `player`
-- ("Name-Realm" or "Name"). Names are escaped.
---@param npc DialogNpc
---@param team table[]
---@param player string|nil
---@return table<string, string>
function NpcDialogue.Values(npc, team, player)
    local Escape = addon.Utility.Escape
    local names = {}
    for _, fighter in ipairs(team or {}) do
        if fighter.npc ~= npc.npc then names[#names + 1] = Escape(tostring(fighter.n or "?")) end
    end
    local me = tostring(player or "?"):match("^([^%-]+)") or "?"
    return { name = Escape(npc.name or "?"), player = Escape(me), team = NpcDialogue.JoinNames(names),
        count = tostring(#names), level = tostring(addon.NpcDuels.FightLevel(npc)) }
end

-- `text` with its placeholders filled; an unknown one stays as it is.
---@param text string
---@param values table<string, string>
---@return string
function NpcDialogue.Fill(text, values)
    return (tostring(text):gsub("{(%w+)}", function(key)
        local value = values[key]
        return value ~= nil and tostring(value) or nil
    end))
end

-- The dialogue to show for `npc`: the filled pages and my two replies.
---@param npc DialogNpc
---@param team table[]
---@param player string|nil
---@param seed integer
---@return NpcDialogueBuilt
function NpcDialogue.Build(npc, team, player, seed)
    local raw, entry = NpcDialogue.Pick(npc, seed)
    local values = NpcDialogue.Values(npc, team, player)
    local pages = {}
    for index = 1, math.min(#raw, NpcDialogue.MAX_PAGES) do pages[index] = NpcDialogue.Fill(raw[index], values) end
    local replies = data().REPLIES or {}
    return { pages = pages, special = entry ~= nil,
        fight = NpcDialogue.Fill((entry and entry.fight) or replies.fight or "Fight!", values),
        leave = NpcDialogue.Fill((entry and entry.leave) or replies.leave or "Leave.", values) }
end

-- The line `npc` says in chat after a duel it `npcWon` (nil: its entry has none).
---@param npc DialogNpc
---@param npcWon boolean
---@param team table[]
---@param player string|nil
---@param seed integer
---@return string|nil
function NpcDialogue.AfterLine(npc, npcWon, team, player, seed)
    local entry = NpcDialogue.Entry(npc.npc)
    local line = entry and pick(npcWon and entry.won or entry.lost, seed)
    return line and NpcDialogue.Fill(line, NpcDialogue.Values(npc, team, player)) or nil
end

------------------------------------------------------------------ a dungeon boss

---@return table the DUNGEON section of the data (empty when missing)
local function dungeonSection()
    local section = data().DUNGEON
    return type(section) == "table" and section or {}
end

-- The placeholder values for dungeon boss `npc` (Dungeons.DialogNpc) in `dungeonName`, with my name `player`.
---@param npc DialogNpc
---@param dungeonName string|nil
---@param player string|nil
---@return table<string, string>
function NpcDialogue.DungeonValues(npc, dungeonName, player)
    local values = NpcDialogue.Values(npc, {}, player)
    values.team, values.count = nil, nil
    values.dungeon = addon.Utility.Escape(tostring(dungeonName or "?"))
    return values
end

-- The dialogue to show for dungeon boss `npc`: its own entry's lines, else the generic dungeon lines; my two replies.
---@param npc DialogNpc
---@param dungeonName string|nil
---@param player string|nil
---@param seed integer
---@return NpcDialogueBuilt
function NpcDialogue.BuildDungeon(npc, dungeonName, player, seed)
    local entry, section = NpcDialogue.Entry(npc.npc), dungeonSection()
    local raw = entry and pick(entry.dialogues, seed)
    if not raw then entry = nil; raw = pick(section.dialogues, seed) or { "{name}." } end
    local values = NpcDialogue.DungeonValues(npc, dungeonName, player)
    local pages = {}
    for index = 1, math.min(#raw, NpcDialogue.MAX_PAGES) do pages[index] = NpcDialogue.Fill(raw[index], values) end
    local replies = data().REPLIES or {}
    return { pages = pages, special = entry ~= nil,
        fight = NpcDialogue.Fill((entry and entry.fight) or section.fight or replies.fight or "Fight!", values),
        leave = NpcDialogue.Fill((entry and entry.leave) or section.leave or replies.leave or "Leave.", values) }
end

-- The line dungeon boss `npc` says in chat after a duel it `npcWon`: its own, else a generic dungeon line.
---@param npc DialogNpc
---@param npcWon boolean
---@param dungeonName string|nil
---@param player string|nil
---@param seed integer
---@return string|nil
function NpcDialogue.DungeonAfterLine(npc, npcWon, dungeonName, player, seed)
    local entry, section = NpcDialogue.Entry(npc.npc), dungeonSection()
    local kind = npcWon and "won" or "lost"
    local line = (entry and pick(entry[kind], seed)) or pick(section[kind], seed)
    return line and NpcDialogue.Fill(line, NpcDialogue.DungeonValues(npc, dungeonName, player)) or nil
end

-- The seed of a meeting: the NPC and how often I met it, so each meeting may pick another dialogue.
---@param npcID integer
---@param met integer
---@return integer
function NpcDialogue.Seed(npcID, met)
    return (tonumber(npcID) or 0) + (tonumber(met) or 0)
end

------------------------------------------------------------------ the data check

---@param problems string[]
---@param where string
---@param text any
---@param limit integer
---@param allowed? table<string, boolean> the placeholders it may hold (default: the duel ones)
local function checkText(problems, where, text, limit, allowed)
    if type(text) ~= "string" or text == "" then problems[#problems + 1] = where .. ": not a text" return end
    if #text > limit then problems[#problems + 1] = ("%s: %d characters, at most %d"):format(where, #text, limit) end
    if text:find("|", 1, true) then problems[#problems + 1] = where .. ": holds a \"|\"" end
    for key in text:gmatch("{([^}]*)}") do
        if not (allowed or NpcDialogue.PLACEHOLDERS)[key] then problems[#problems + 1] = ("%s: unknown placeholder {%s}"):format(where, key) end
    end
end

---@param problems string[]
---@param where string
---@param dialogues any
---@param allowed? table<string, boolean>
local function checkDialogues(problems, where, dialogues, allowed)
    if type(dialogues) ~= "table" or #dialogues == 0 then problems[#problems + 1] = where .. ": no dialogue" return end
    for number, dialogue in ipairs(dialogues) do
        local here = ("%s dialogue %d"):format(where, number)
        if type(dialogue) ~= "table" or #dialogue == 0 then
            problems[#problems + 1] = here .. ": no page"
        else
            if #dialogue > NpcDialogue.MAX_PAGES then
                problems[#problems + 1] = ("%s: %d pages, at most %d"):format(here, #dialogue, NpcDialogue.MAX_PAGES)
            end
            for page, text in ipairs(dialogue) do
                checkText(problems, ("%s page %d"):format(here, page), text, NpcDialogue.MAX_PAGE_CHARS, allowed)
            end
        end
    end
end

-- The INNKEEPER section: its replies, the generic dialogues of every kind, the innkeepers' own entries.
---@param problems string[]
---@param section any
local function checkInnkeeper(problems, section)
    if type(section) ~= "table" then problems[#problems + 1] = "INNKEEPER: missing" return end
    local allowed = NpcDialogue.INNKEEPER_PLACEHOLDERS
    local known = { heal = true, leave = true, well = true }
    for key in pairs(known) do
        checkText(problems, "INNKEEPER.REPLIES." .. key, (section.REPLIES or {})[key], NpcDialogue.MAX_REPLY_CHARS, allowed)
    end
    for key in pairs(section.REPLIES or {}) do
        if not known[key] then problems[#problems + 1] = "INNKEEPER.REPLIES: unknown reply " .. tostring(key) end
    end
    for _, kind in ipairs(NpcDialogue.INNKEEPER_KINDS) do
        checkDialogues(problems, "INNKEEPER.GENERIC." .. kind, (section.GENERIC or {})[kind], allowed)
    end
    local fields = { name = true, hurt = true, fainted = true, well = true }
    for npcID, entry in pairs(section.NPCS or {}) do
        local where = "INNKEEPER.NPCS[" .. tostring(npcID) .. "]"
        if type(npcID) ~= "number" or npcID < 1 or npcID % 1 ~= 0 then problems[#problems + 1] = where .. ": the key is no npc id" end
        if type(entry) ~= "table" then
            problems[#problems + 1] = where .. ": not a table"
        else
            for key in pairs(entry) do
                if not fields[key] then problems[#problems + 1] = where .. ": unknown field " .. tostring(key) end
            end
            if entry.name ~= nil then checkText(problems, where .. ".name", entry.name, 80, allowed) end
            for _, kind in ipairs(NpcDialogue.INNKEEPER_KINDS) do
                if entry[kind] ~= nil then checkDialogues(problems, where .. "." .. kind, entry[kind], allowed) end
            end
        end
    end
end

-- The DUNGEON section: the generic dialogues of a dungeon boss, its replies and the lines after the duel.
---@param problems string[]
---@param section any
local function checkDungeon(problems, section)
    if type(section) ~= "table" then problems[#problems + 1] = "DUNGEON: missing" return end
    local allowed = NpcDialogue.DUNGEON_PLACEHOLDERS
    local fields = { dialogues = true, fight = true, leave = true, won = true, lost = true }
    for key in pairs(section) do
        if not fields[key] then problems[#problems + 1] = "DUNGEON: unknown field " .. tostring(key) end
    end
    checkDialogues(problems, "DUNGEON", section.dialogues, allowed)
    for _, reply in ipairs({ "fight", "leave" }) do
        if section[reply] ~= nil then checkText(problems, "DUNGEON." .. reply, section[reply], NpcDialogue.MAX_REPLY_CHARS, allowed) end
    end
    for _, after in ipairs({ "won", "lost" }) do
        local lines = section[after]
        if type(lines) ~= "table" or #lines == 0 then problems[#problems + 1] = "DUNGEON." .. after .. ": no line" else
            for number, text in ipairs(lines) do
                checkText(problems, ("DUNGEON.%s %d"):format(after, number), text, NpcDialogue.MAX_PAGE_CHARS, allowed)
            end
        end
    end
end

-- Every problem of the dialogue data `source` (default: the shipped file), as sentences; empty when fine.
---@param source? table
---@return string[]
function NpcDialogue.Check(source)
    source = source or data()
    local problems = {}
    local known = { fight = true, leave = true }
    for key, text in pairs(source.REPLIES or {}) do
        if not known[key] then problems[#problems + 1] = "REPLIES: unknown reply " .. tostring(key) end
        checkText(problems, "REPLIES." .. tostring(key), text, NpcDialogue.MAX_REPLY_CHARS)
    end
    for _, tier in ipairs(NpcDialogue.TIERS) do checkDialogues(problems, "GENERIC." .. tier, (source.GENERIC or {})[tier]) end
    local fields = { name = true, class = true, dialogues = true, fight = true, leave = true, won = true, lost = true }
    for npcID, entry in pairs(source.NPCS or {}) do
        local where = "NPCS[" .. tostring(npcID) .. "]"
        local allowed = addon.Dungeons.BossOf(npcID) and NpcDialogue.DUNGEON_PLACEHOLDERS or nil
        if type(npcID) ~= "number" or npcID < 1 or npcID % 1 ~= 0 then problems[#problems + 1] = where .. ": the key is no npc id" end
        if type(entry) ~= "table" then
            problems[#problems + 1] = where .. ": not a table"
        else
            for key in pairs(entry) do
                if not fields[key] then problems[#problems + 1] = where .. ": unknown field " .. tostring(key) end
            end
            if entry.name ~= nil then checkText(problems, where .. ".name", entry.name, 80, allowed) end
            checkDialogues(problems, where, entry.dialogues, allowed)
            for _, reply in ipairs({ "fight", "leave" }) do
                if entry[reply] ~= nil then checkText(problems, where .. "." .. reply, entry[reply], NpcDialogue.MAX_REPLY_CHARS, allowed) end
            end
            for _, after in ipairs({ "won", "lost" }) do
                if entry[after] ~= nil then
                    if type(entry[after]) ~= "table" then problems[#problems + 1] = where .. "." .. after .. ": not a list" else
                        for number, text in ipairs(entry[after]) do
                            checkText(problems, ("%s.%s %d"):format(where, after, number), text, NpcDialogue.MAX_PAGE_CHARS, allowed)
                        end
                    end
                end
            end
        end
    end
    checkDungeon(problems, source.DUNGEON)
    checkInnkeeper(problems, source.INNKEEPER)
    table.sort(problems)
    return problems
end
