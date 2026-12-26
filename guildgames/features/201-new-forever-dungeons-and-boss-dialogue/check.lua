-- Checks the plan data against the addon's own code. Run from the guildgames folder:
--   luajit features/201-new-forever-dungeons-and-boss-dialogue/check.lua [balance]
local FOLDER = "features/201-new-forever-dungeons-and-boss-dialogue/"
local dungeons, overworld = dofile(FOLDER .. "bosses_dungeons.lua"), dofile(FOLDER .. "bosses_overworld.lua")

-- the test harness of tests/run.lua, without running a test
local realExit, realPrint = os.exit, print
os.exit = function() error("harness ready") end
local source = assert(io.open("tests/run.lua", "rb")):read("*a"):gsub("local testFiles, seenFiles", "HARNESS = Harness; os.exit(0) local testFiles, seenFiles", 1)
pcall(assert(loadstring(source)))
os.exit = realExit
local addon = HARNESS.addon()
local catalog, Dialogue = addon.DuelAbilities, addon.NpcDialogue
local problems, seen, names, counts = {}, {}, {}, { bosses = 0, moves = 0, pages = 0, dialogues = 0 }
local function problem(...) problems[#problems + 1] = string.format(...) end
for _, entry in ipairs(catalog.LIST) do names[entry.name:lower()] = true end
for line in io.lines("features/197-boss-moves-that-prepare-and-combine/moves.md") do
    local name = line:match("^| %d+ | [^|]+ | ([^|]+) |")
    if name then names[name:lower()] = true end
end

local function text(npc, where, value, limit, allowed)
    if type(value) ~= "string" or value == "" then return problem("%s %s: missing", npc.name, where) end
    if #value > limit then problem("%s %s: %d of %d characters", npc.name, where, #value, limit) end
    if value:find("|", 1, true) then problem("%s %s: has a |", npc.name, where) end
    for key in value:gmatch("{(.-)}") do if not allowed[key] then problem("%s %s: {%s}", npc.name, where, key) end end
end
local function boss(npc, allowed)
    counts.bosses = counts.bosses + 1
    if seen[npc.npc] then problem("%s: npc %d twice", npc.name, npc.npc) end
    seen[npc.npc] = true
    if not addon.BossSkillData[npc.npc] and addon.NpcDialogueData.NPCS[npc.npc] then problem("%s: has lines already", npc.name) end
    if addon.Dungeons.Creature(npc.npc) then problem("%s: shipped already", npc.name) end
    if not catalog.CREATURE_TYPES[npc.ty] then problem("%s: type %s", npc.name, tostring(npc.ty)) end
    for number, dialogue in ipairs(npc.dialogues) do
        counts.dialogues = counts.dialogues + 1
        if #dialogue > Dialogue.MAX_PAGES then problem("%s: too many pages", npc.name) end
        for page, value in ipairs(dialogue) do
            counts.pages = counts.pages + 1
            text(npc, number .. "." .. page, value, Dialogue.MAX_PAGE_CHARS, allowed)
        end
    end
    text(npc, "fight", npc.fight, Dialogue.MAX_REPLY_CHARS, allowed); text(npc, "leave", npc.leave, Dialogue.MAX_REPLY_CHARS, allowed)
    text(npc, "won", npc.won[1], Dialogue.MAX_PAGE_CHARS, allowed); text(npc, "lost", npc.lost[1], Dialogue.MAX_PAGE_CHARS, allowed)
    if npc.skill then
        local ability = catalog.Get(npc.skill)
        if not ability or ability.boss then problem("%s: no catalog skill %s", npc.name, npc.skill)
        elseif ability.learners then problem("%s: %s is bound to creature types", npc.name, npc.skill)
        elseif ability.rarity == "legendary" then problem("%s: %s is legendary", npc.name, npc.skill) end
    end
end
local function set(...) local result = {}; for _, key in ipairs({ ... }) do result[key] = true end; return result end

local moves = {}
for _, dungeon in ipairs(dungeons) do
    if not dungeon.key:match("^%l+%d*$") then problem("key %s", dungeon.key) end
    local main, skills = {}, {}
    for _, npc in ipairs(dungeon.bosses) do
        boss(npc, set("name", "player", "level", "dungeon"))
        if npc.role == "main" then main[#main + 1] = npc end
        if npc.skill then
            if skills[npc.skill] then problem("%s: %s twice in %s", npc.name, npc.skill, dungeon.key) end
            skills[npc.skill] = true
        end
    end
    for index, npc in ipairs(main) do
        local special = index > #main - 2
        if special ~= (npc.move ~= nil) or special == (npc.skill ~= nil) then problem("%s: wrong kind of move for its place", npc.name) end
    end
    for _, npc in ipairs(dungeon.bosses) do
        if npc.role ~= "main" and (npc.move or not npc.skill) then problem("%s: optional and rare bosses use a skill", npc.name) end
        if npc.move then
            counts.moves = counts.moves + 1
            if names[npc.move.name:lower()] then problem("move name taken: %s", npc.move.name) end
            names[npc.move.name:lower()] = true
            moves[#moves + 1] = { npc = npc, key = dungeon.key }
        end
    end
end
for _, npc in ipairs(overworld) do
    boss(npc, set("name", "player", "team", "count", "level"))
    if not npc.skill then problem("%s: no skill", npc.name) end
end

-- the shipped bosses (feature 197): the same bosses as DungeonData, two own moves per dungeon, else a free catalog skill
local shipped = dofile("features/197-boss-moves-that-prepare-and-combine/shipped_skills.lua")
for _, dungeon in ipairs(addon.DungeonData.DUNGEONS) do
    local list, own, skills = shipped[dungeon.key] or {}, 0, {}
    if #list ~= #dungeon.bosses then problem("%s: %d of %d shipped bosses", dungeon.key, #list, #dungeon.bosses) end
    for index, entry in ipairs(list) do
        if entry.npc ~= dungeon.bosses[index] then problem("%s: boss %d is not npc %d", dungeon.key, index, entry.npc) end
        if entry.own then own = own + 1 end
        local ability = entry.skill and catalog.Get(entry.skill)
        if (entry.own ~= nil) == (entry.skill ~= nil) then problem("npc %d: own move or skill, not both", entry.npc) end
        if entry.skill and (not ability or ability.boss or ability.learners or ability.rarity == "legendary" or skills[entry.skill]) then
            problem("npc %d: skill %s", entry.npc, entry.skill)
        end
        skills[entry.skill or ""] = true
    end
    if own ~= 2 then problem("%s: %d own moves", dungeon.key, own) end
end

-- the new moves in the real catalog: its own load checks run over them
local realLoadfile = loadfile
loadfile = function(path)
    local chunk, loadError = realLoadfile(path)
    if not chunk or not (path:find("BossMoveData", 1, true) or path:find("DuelBossMoves", 1, true)) then return chunk, loadError end
    return function(name, target)
        chunk(name, target)
        for _, entry in ipairs(moves) do
            if path:find("BossMoveData", 1, true) then
                table.insert(target.BossMoveData.MOVES, { npc = entry.npc.npc, dungeon = "ragefire", ty = catalog.CREATURE_TYPES[entry.npc.ty],
                    kind = "signature", s = { enUS = entry.npc.name, deDE = entry.npc.name } })
            else target.DuelBossMoves.SIGNATURES[entry.npc.npc] = entry.npc.move end
        end
    end
end
local loaded, planned = pcall(HARNESS.addon)
if not loaded then problem("catalog: %s", tostring(planned)) end

if loaded and arg[1] == "balance" then
    local PARTNERS = { [261319] = "rendingBite", [260325] = "venomFang", [260243] = "guard", [255702] = "immolate" }
    local legendaries = {}
    for _, entry in ipairs(planned.DuelAbilities.LIST) do if entry.rarity == "legendary" and not entry.boss then legendaries[#legendaries + 1] = entry.id end end
    -- the fighter of tests/test_duel_balance.lua
    local balance = assert(io.open("tests/test_duel_balance.lua", "rb")):read("*a")
    local fighter = assert(loadstring(assert(balance:match("(local function fighter.-\nend)")) .. "\nreturn fighter"))()
    for _, entry in ipairs(moves) do
        local id, wins, games = "boss" .. entry.npc.npc, 0, 0
        local partner = PARTNERS[entry.npc.npc] or "rake"
        for index, other in ipairs(legendaries) do
            for round = 1, 20 do
                local level = 60 + ((index * 41 + round * 13) % 300)
                local a, b = { id, partner, "headbutt", "block" }, { other, partner, "headbutt", "block" }
                if round % 2 == 0 then a, b = b, a end
                local state = planned.DuelBot.Simulate({ fighter(level), fighter(level) }, { fighter(level), fighter(level) },
                    ("boss#%s#%s#%d"):format(id, other, round), { a = { a, a }, b = { b, b } })
                games = games + 1
                if state.winner == (round % 2 == 0 and "b" or "a") then wins = wins + 1 elseif state.winner == "draw" then wins = wins + 0.5 end
            end
        end
        local share = wins / games * 100
        realPrint(("%-24s %-22s %3.0f%%"):format(entry.npc.name, entry.npc.move.name, share))
        if share < 25 or share > 75 then problem("%s wins %.0f%%", entry.npc.move.name, share) end
    end
end
for _, line in ipairs(problems) do realPrint("PROBLEM " .. line) end
realPrint(("%d bosses, %d new moves, %d dialogues, %d pages, %d problems"):format(counts.bosses, counts.moves, counts.dialogues, counts.pages, #problems))
realExit(#problems == 0 and 0 or 1)
