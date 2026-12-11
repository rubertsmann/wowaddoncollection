local addonName, addon = ...

-- The dungeon boss duels (pure): a dungeon's bosses are fought one after another in fighting order, each only after
-- every boss before it is beaten by this character. Progress is kept per character and never resets. A boss fights
-- last in its own team of that dungeon's trash creatures, at its own level, boosted above an ordinary NPC (BOSS_BOOST,
-- TEAM_BOOST arena levels). The duel itself is an NPC duel (NpcDuels: records, the first win's coins and the trophy).
---@class DungeonRunModule
local DungeonRun = {}
addon.DungeonRun = DungeonRun

DungeonRun.BOSS_BOOST = 3   -- arena levels the boss gets on top of its level's
DungeonRun.TEAM_BOOST = 2   -- arena levels its team gets

---@param create boolean make the table when it is missing
---@return table<string, { beaten: table<integer, integer> }>|nil
local function stored(create)
    local caught = addon.AzeCaught.State()
    if type(caught.dungeons) ~= "table" then
        if not create then return nil end
        caught.dungeons = {}
    end
    return caught.dungeons
end

-- How far this character is in `key`: `beaten` = how many bosses from the first one on are beaten in a row, `at` =
-- the server time of each beaten boss by its place.
---@param key string
---@return { beaten: integer, at: table<integer, integer> }
function DungeonRun.Progress(key)
    local dungeons = stored(false)
    local beaten = dungeons and type(dungeons[key]) == "table" and type(dungeons[key].beaten) == "table" and dungeons[key].beaten or {}
    local progress = { beaten = 0, at = {} }
    for index, boss in ipairs(addon.Dungeons.Bosses(key)) do
        local time = tonumber(beaten[boss.npc])
        if not time or progress.beaten ~= index - 1 then break end
        progress.beaten, progress.at[index] = index, time
    end
    return progress
end

-- The place of the boss to fight next in `key`, or nil when every boss is beaten (or the dungeon is unknown).
---@param key string
---@return integer|nil
function DungeonRun.Next(key)
    local count = #addon.Dungeons.Bosses(key)
    local beaten = DungeonRun.Progress(key).beaten
    return beaten < count and beaten + 1 or nil
end

-- Why the boss of `key` at `index` cannot be challenged, or nil: "boss" (no such boss), "beaten", "locked" (one before
-- it is not beaten yet).
---@param key string
---@param index integer
---@return string|nil
function DungeonRun.Refusal(key, index)
    if not addon.Dungeons.Bosses(key)[index] then return "boss" end
    local beaten = DungeonRun.Progress(key).beaten
    if index <= beaten then return "beaten" end
    if index > beaten + 1 then return "locked" end
    return nil
end

-- The team of dungeon boss `npc` (Dungeons.DialogNpc): up to TEAM_LIMIT - 1 of the dungeon's fieldable trash creatures
-- (elite, picked by a seed of the boss), then the boss itself (its own rank) with abilities themed by its class's
-- elements and its own boss move first; all at the boss's level, the team TEAM_BOOST and the boss BOSS_BOOST arena
-- levels above the level's.
-- Same boss, same team.
---@param npc DialogNpc
---@param locale? string
---@return table[] team
function DungeonRun.Team(npc, locale)
    local Duel, Library, Dungeons, NpcDuels = addon.Duel, addon.CreatureLibrary, addon.Dungeons, addon.NpcDuels
    local level = NpcDuels.FightLevel(npc)
    local base = 1 + math.floor(level / NpcDuels.LEVELS_PER_ARENA_LEVEL)
    local arenaMax = addon.Arena.MAXIMUM_LEVEL
    local seed = Duel.Seed(("dungeon:%s:%d"):format(tostring(npc.dungeon), npc.npc))
    local random = Duel.Random(seed, 0)
    local pool = {}
    local dungeon = Dungeons.Info(npc.dungeon)
    for _, id in ipairs(dungeon and type(dungeon.trash) == "table" and dungeon.trash or {}) do
        local creature = Dungeons.Creature(id)
        if creature and id ~= npc.npc and Library.CanField(creature) then
            local entry = {}
            for field, value in pairs(creature) do entry[field] = value end
            entry.cls = "elite"
            pool[#pool + 1] = entry
        end
    end
    local team = {}
    for index, entry in ipairs(Library.Pick(pool, random, Duel.TEAM_LIMIT - 1)) do
        local fighter = Library.Fighter(entry, level, Duel.Random(seed, index),
            { arenaLevel = math.min(arenaMax, base + DungeonRun.TEAM_BOOST), locale = locale })
        if fighter then team[#team + 1] = fighter end
    end
    local boss = Dungeons.Creature(npc.npc)
    if boss and Library.CanField(boss) then
        local lead = {}
        for field, value in pairs(boss) do lead[field] = value end
        lead.lo, lead.hi, lead.hl = level, level, nil
        local fighter = Library.Fighter(lead, level, Duel.Random(seed, 0),
            { arenaLevel = math.min(arenaMax, base + DungeonRun.BOSS_BOOST), locale = locale })
        if fighter then
            local moves = addon.DuelAbilities.ThemedLoadout(lead.ty, NpcDuels.CLASS_ELEMENTS[lead.cb or ""],
                Duel.Random(Duel.Seed("boss:" .. npc.npc), 0))
            -- its own boss move first
            local own = addon.DuelAbilities.BossMove(npc.npc)
            if own and addon.DuelAbilities.CanLearn(own.id, lead.ty) then
                table.insert(moves, 1, own.id)
                moves = addon.DuelAbilities.CleanMoves({ moves[1], moves[2], moves[3], moves[4] }, lead.ty)
            end
            fighter.mv = moves
            team[#team + 1] = fighter
        end
    end
    return team
end

-- The end of a duel against dungeon boss `npc`: a win (`winner` "a") marks the boss beaten for this character (the
-- first time only) and drops the book of the boss's move. Returns { first = true when this win beat it for the first
-- time, next = the next boss's place or nil, book = the book item id dropped (nil: none, or the stack is full) }.
-- Nothing for a loss, a draw, a boss that is not open or a read-only session.
---@param npc DialogNpc
---@param winner "a"|"b"|"draw"|nil
---@param now integer server time
---@return { first: boolean, next: integer|nil, book: string|nil }
function DungeonRun.Finish(npc, winner, now)
    local result = { first = false }
    local key = type(npc) == "table" and npc.dungeon
    if winner ~= "a" or type(key) ~= "string" or addon.Store.db.readonly then return result end
    local bosses = addon.Dungeons.Bosses(key)
    local index
    for place, boss in ipairs(bosses) do if boss.npc == npc.npc then index = place break end end
    if not index or DungeonRun.Refusal(key, index) then return result end
    local dungeons = stored(true)
    if type(dungeons[key]) ~= "table" then dungeons[key] = {} end
    if type(dungeons[key].beaten) ~= "table" then dungeons[key].beaten = {} end
    dungeons[key].beaten[npc.npc] = math.max(1, math.floor(tonumber(now) or 1))
    result.first, result.next = true, DungeonRun.Next(key)
    local move = addon.DuelAbilities.BossMove(npc.npc)
    if move and addon.Items.Give(addon.Items.BookID(move.id), "dungeon") then result.book = addon.Items.BookID(move.id) end
    addon.AzeCaught.Journal("INFORMATION", "dungeon.beaten", "a dungeon boss was beaten for the first time",
        { key = key, index = index, npc = npc.npc, book = result.book })
    return result
end

-- Whether the boss of `key` at `index` waits to be caught: beaten by this character and its catch not done yet. The
-- right comes from the stored win, so a reload or a closed catch window keeps it; a boss caught once (and released
-- later) never comes back.
---@param key string
---@param index integer
---@return boolean
function DungeonRun.PendingCatch(key, index)
    local boss = addon.Dungeons.Bosses(key)[index]
    if not boss or index > DungeonRun.Progress(key).beaten then return false end
    local dungeons = stored(false)
    local got = dungeons and type(dungeons[key]) == "table" and type(dungeons[key].got) == "table" and dungeons[key].got or {}
    return got[boss.npc] == nil
end

-- When each boss of `key` was caught (npc id -> server time), a copy; only well-formed entries.
---@param key string
---@return table<integer, integer>
function DungeonRun.Caught(key)
    local dungeons = stored(false)
    local got = dungeons and type(dungeons[key]) == "table" and type(dungeons[key].got) == "table" and dungeons[key].got or {}
    local copy = {}
    for npc, time in pairs(got) do
        if type(npc) == "number" and tonumber(time) then copy[npc] = math.floor(tonumber(time)) end
    end
    return copy
end

-- Marks the catch of boss `npc` in `key` as done (server time `now`).
---@param key string
---@param npc integer
---@param now integer
function DungeonRun.NoteCaught(key, npc, now)
    local dungeons = stored(true)
    if type(dungeons[key]) ~= "table" then dungeons[key] = { beaten = {} } end
    if type(dungeons[key].got) ~= "table" then dungeons[key].got = {} end
    dungeons[key].got[npc] = math.max(1, math.floor(tonumber(now) or 1))
end

-- Dev: forgets this character's progress in `key` (`what` = "catch": only the done catches, so every beaten boss can be
-- caught again; anything else: the wins and the catches). Returns whether something was stored.
---@param key string
---@param what? string
---@return boolean
function DungeonRun.Reset(key, what)
    local dungeons = stored(false)
    if not (dungeons and type(dungeons[key]) == "table") or addon.Store.db.readonly then return false end
    if what == "catch" then dungeons[key].got = nil else dungeons[key] = nil end
    addon.AzeCaught.Journal("INFORMATION", "dungeon.reset", "dungeon progress was reset (dev)", { key = key, what = what or "all" })
    return true
end

-- Notes the creatures of a dungeon boss duel's team (`team`, fighter snapshots) as found in the creature library.
---@param team table[]|nil
---@param locale? string
function DungeonRun.NoteTeam(team, locale)
    for _, fighter in ipairs(type(team) == "table" and team or {}) do
        local creature = addon.Dungeons.Creature(fighter.npc)
        if creature then
            addon.CreatureLibrary.Learn({ npc = creature.npc, name = addon.CreatureLibrary.Name(creature, locale),
                level = creature.hi, hidden = creature.hl == 1, classification = creature.cls, display = creature.disp,
                stats = { type = creature.ty } }, locale)
        end
    end
end

-- Drops a broken `caught.dungeons`: only dungeon keys (lower-case letters, digits) with { beaten = { npc id = server
-- time }, got = { npc id = server time } } are kept. Called by AzeCaught.SanitizePersisted. Returns whether something
-- was dropped.
---@param caught table
---@return boolean dropped
function DungeonRun.SanitizePersisted(caught)
    if caught.dungeons == nil then return false end
    local SafeInteger, dropped, clean = addon.Utility.SafeInteger, false, {}
    local function times(raw)
        local kept = {}
        if raw == nil then return kept end
        if type(raw) ~= "table" then dropped = true return kept end
        for npc, at in pairs(raw) do
            local time = SafeInteger(at, 1, 4000000000)
            if time and SafeInteger(npc, 1, addon.AzeCaught.MAXIMUM_ID) == npc then kept[npc] = time else dropped = true end
        end
        return kept
    end
    for key, progress in pairs(type(caught.dungeons) == "table" and caught.dungeons or {}) do
        if type(key) == "string" and key:match("^%l+%d*$") and type(progress) == "table" and type(progress.beaten) == "table" then
            local beaten, got = times(progress.beaten), times(progress.got)
            if next(beaten) then clean[key] = { beaten = beaten, got = next(got) and got or nil } end
        else
            dropped = true
        end
    end
    if type(caught.dungeons) ~= "table" then dropped = true end
    caught.dungeons = clean
    return dropped
end
