local addonName, addon = ...

-- Companion duels against NPCs (the Duel button on NPC dialog windows). Pure: the NPC's team comes from a seed of its
-- npc id, map and level over the shipped creature library (CreatureLibrary.Pool), so every client of one addon
-- version builds the same team; the fight runs on the duel engine against the bot. Records (found, lost, won) go into
-- the NPC's learned library entry; the first win per character pays XP and AzeCoin once.
---@class NpcDuelsModule
local NpcDuels = {}
addon.NpcDuels = NpcDuels

NpcDuels.LEVELS_PER_FIGHTER = 12   -- the team grows by one creature every this many NPC levels (1..TEAM_LIMIT)
NpcDuels.LEVEL_WINDOW = 10         -- creatures whose natural level is within this of the NPC's are preferred
NpcDuels.LEVELS_PER_ARENA_LEVEL = 10
NpcDuels.COIN_BASE, NpcDuels.COIN_PER_LEVELS = 5, 4   -- AzeCoin of the first win: base + level / per
NpcDuels.MAXIMUM_LEVEL = 100

---@class DialogNpc
---@field npc integer
---@field name? string
---@field level integer
---@field map integer uiMapID (0 when unknown)
---@field classification? string
---@field display? integer its look (CreatureDisplayInfo id), for the library and the Collection's Duels section
---@field x? number where it stands on `map` (0..1), nil when unknown
---@field y? number

-- The seed text of an NPC: npc id, map, level (the npc id stands for the name, which differs by client language).
---@param npc DialogNpc
---@return string
function NpcDuels.SeedText(npc)
    return ("npc:%d:%d:%d"):format(npc.npc, npc.map or 0, npc.level)
end

-- How many creatures an NPC of `level` fields.
---@param level integer
---@return integer
function NpcDuels.TeamSize(level)
    return math.max(1, math.min(addon.Duel.TEAM_LIMIT, 1 + math.floor(level / NpcDuels.LEVELS_PER_FIGHTER)))
end

---@param value any
---@return number|nil value a map coordinate strictly between 0 and 1
local function fraction(value)
    value = tonumber(value)
    if not value or value ~= value or value <= 0 or value >= 1 then return nil end
    return value
end

-- A clean dialog NPC (npc id, level clamped, map, position), or nil.
---@param raw any
---@return DialogNpc|nil
function NpcDuels.Clean(raw)
    if type(raw) ~= "table" then return nil end
    local SafeInteger = addon.Utility.SafeInteger
    local npc = SafeInteger(raw.npc, 1, addon.AzeCaught.MAXIMUM_ID)
    local level = tonumber(raw.level)
    if not npc or not level or level ~= level then return nil end
    level = math.max(1, math.min(NpcDuels.MAXIMUM_LEVEL, math.floor(level)))
    return { npc = npc, name = addon.Utility.CleanString(raw.name, 64), level = level,
        map = SafeInteger(raw.map, 0, 1000000) or 0, display = SafeInteger(raw.display, 1, addon.AzeCaught.MAXIMUM_ID),
        x = fraction(raw.x), y = fraction(raw.y),
        classification = addon.AzeCaught.RARITY_MALUS[raw.classification] and raw.classification or "normal" }
end

-- The NPC's team: fighter snapshots in fighting order, each a library creature at about the NPC's level with 4
-- abilities its type may learn. Same NPC (id, map, level), same library -> the same team. Empty without a library.
---@param npc DialogNpc
---@param locale? string the creature names' language
---@return table[] team
function NpcDuels.Team(npc, locale)
    local Duel, Library = addon.Duel, addon.CreatureLibrary
    local seed = Duel.Seed(NpcDuels.SeedText(npc))
    local random = Duel.Random(seed, 0)
    local count = NpcDuels.TeamSize(npc.level)
    local elite = npc.classification ~= "normal"
    local classes = not elite and { normal = true } or nil
    local pool = Library.Pool({ lo = npc.level - NpcDuels.LEVEL_WINDOW, hi = npc.level + NpcDuels.LEVEL_WINDOW, classes = classes })
    if #pool < count then pool = Library.Pool({ classes = classes }) end
    if #pool < count then pool = Library.Pool() end
    local team = {}
    local arenaLevel = 1 + math.floor(npc.level / NpcDuels.LEVELS_PER_ARENA_LEVEL)
    for index, entry in ipairs(Library.Pick(pool, random, count)) do
        local level = math.max(1, npc.level - 2 + math.floor(random() * 4))
        local fighter = Library.Fighter(entry, level, Duel.Random(seed, index), { arenaLevel = arenaLevel, locale = locale })
        if fighter then team[#team + 1] = fighter end
    end
    return team
end

-- Why I cannot duel `npc` now, or nil: "npc" (not an NPC), "companion" (no companion fights), "busy" (a duel, a pick
-- or a game run), "combat", "team" (no library creature for its team).
---@param npc DialogNpc|nil
---@param context { fighters: integer, busy: boolean, combat: boolean }
---@return string|nil
function NpcDuels.Refusal(npc, context)
    if not npc then return "npc" end
    if (context.fighters or 0) < 1 then return "companion" end
    if context.combat then return "combat" end
    if context.busy then return "busy" end
    if #addon.CreatureLibrary.Pool() == 0 then return "team" end
    return nil
end

------------------------------------------------------------------ records and rewards

-- The NPC's duel record in the library's learned part ({ f, l, w }), made on first use; nil in a read-only session.
---@param npc DialogNpc
---@return { f: integer, l: integer, w: integer }|nil
local function record(npc)
    if addon.Store.db.readonly then return nil end
    local Library = addon.CreatureLibrary
    Library.Learn({ npc = npc.npc, name = npc.name, level = npc.level, classification = npc.classification, display = npc.display },
        Library.clientLocale)
    local entry = Library.Learned()[npc.npc]
    if not entry then return nil end
    if type(entry.duel) ~= "table" then entry.duel = { f = 0, l = 0, w = 0 } end
    return entry.duel
end

-- The record of an NPC as it stands (zeros when none; t = the last fight's server time or nil).
---@param npcID integer
---@return { f: integer, l: integer, w: integer, t: integer|nil }
function NpcDuels.Record(npcID)
    local entry = addon.CreatureLibrary.Learned()[npcID]
    local duel = type(entry) == "table" and type(entry.duel) == "table" and entry.duel or {}
    return { f = tonumber(duel.f) or 0, l = tonumber(duel.l) or 0, w = tonumber(duel.w) or 0, t = tonumber(duel.t) }
end

-- Every NPC I fought (a win or a loss), newest fight first: rows for the Collection's Duels section.
---@param locale? string
---@return { npc: integer, name: string, lvl: integer, cls: string, disp: integer|nil, won: integer, lost: integer, found: integer, at: integer|nil, rewarded: boolean }[]
function NpcDuels.Fought(locale)
    local Library, rows = addon.CreatureLibrary, {}
    for npc, entry in pairs(Library.Learned()) do
        local duel = type(entry) == "table" and type(entry.duel) == "table" and entry.duel or nil
        local won, lost = duel and tonumber(duel.w) or 0, duel and tonumber(duel.l) or 0
        if won + lost > 0 then
            local shipped = Library.Get(npc)
            rows[#rows + 1] = { npc = npc, name = Library.Name(entry, locale), lvl = entry.hi or 1, cls = entry.cls or "normal",
                disp = entry.disp or (shipped and shipped.disp), won = won, lost = lost, found = tonumber(duel.f) or 0,
                at = tonumber(duel.t), rewarded = NpcDuels.Rewarded(npc), map = select(1, NpcDuels.Location(npc)),
                x = select(2, NpcDuels.Location(npc)), y = select(3, NpcDuels.Location(npc)) }
        end
    end
    table.sort(rows, function(left, right)
        if (left.at or 0) ~= (right.at or 0) then return (left.at or 0) > (right.at or 0) end
        return left.npc < right.npc
    end)
    return rows
end

-- Counts one dialog window opened with the NPC (found) and keeps where it stands (map, x and y in 1/10000).
---@param npc DialogNpc
function NpcDuels.NoteFound(npc)
    local duel = record(npc)
    if not duel then return end
    duel.f = (tonumber(duel.f) or 0) + 1
    if npc.map and npc.map > 0 and npc.x and npc.y then
        duel.m, duel.x, duel.y = npc.map, math.floor(npc.x * 10000 + 0.5), math.floor(npc.y * 10000 + 0.5)
    end
end

-- Where an NPC was found: map id and x, y as fractions, or nil when not known.
---@param npcID integer
---@return integer|nil map
---@return number|nil x
---@return number|nil y
function NpcDuels.Location(npcID)
    local entry = addon.CreatureLibrary.Learned()[npcID]
    local duel = type(entry) == "table" and type(entry.duel) == "table" and entry.duel or nil
    local map, x, y = duel and tonumber(duel.m), duel and tonumber(duel.x), duel and tonumber(duel.y)
    if not (map and x and y) then return nil end
    return map, x / 10000, y / 10000
end

-- Whether this character already got the NPC's reward.
---@param npcID integer
---@return boolean
function NpcDuels.Rewarded(npcID)
    local paid = addon.AzeCaught.State().npcDuels
    return type(paid) == "table" and paid[npcID] == true
end

-- The AzeCoin (copper units) of the first win against an NPC of `level`.
---@param level integer
---@return integer
function NpcDuels.Coins(level)
    return (NpcDuels.COIN_BASE + math.floor(level / NpcDuels.COIN_PER_LEVELS)) * 10000
end

-- The end of a duel against `npc`: `winner` "a" (me) or "b" (the NPC); nil or "draw" counts nothing. The first win
-- of this character pays every companion of `uids` arena XP (taking part + one knockout) and the coins.
-- Returns what happened: { counted, won, paid = coins or 0, xp = per companion or 0 }.
---@param npc DialogNpc
---@param winner "a"|"b"|"draw"|nil
---@param uids string[] my team (roster uids)
---@param myName string|nil
---@param now integer server time
---@return { counted: boolean, won: boolean, paid: integer, xp: integer }
function NpcDuels.Finish(npc, winner, uids, myName, now)
    local result = { counted = false, won = winner == "a", paid = 0, xp = 0 }
    if winner ~= "a" and winner ~= "b" then return result end
    local duel = record(npc)
    if not duel then return result end
    result.counted = true
    if type(now) == "number" then duel.t = math.floor(now) end
    if winner == "b" then duel.l = (tonumber(duel.l) or 0) + 1 return result end
    duel.w = (tonumber(duel.w) or 0) + 1
    if NpcDuels.Rewarded(npc.npc) then return result end
    local state = addon.AzeCaught.State()
    if type(state.npcDuels) ~= "table" then state.npcDuels = {} end
    state.npcDuels[npc.npc] = true
    local Arena = addon.Arena
    result.xp = Arena.XP_ENTER + Arena.XP_KNOCKOUT
    for _, uid in ipairs(uids or {}) do
        local companion = addon.AzeCaught.Companion(uid)
        if companion then
            local progress = Arena.Progress(companion)
            progress.xp = progress.xp + result.xp
        end
    end
    local coins = NpcDuels.Coins(npc.level)
    if myName and addon.Wallet.Earn(myName, coins, "npcduel", now, tostring(npc.npc)) then result.paid = coins end
    addon.AzeCaught.Journal("INFORMATION", "npcduel.reward", "the first win against an NPC was rewarded",
        { npc = npc.npc, coins = result.paid, xp = result.xp, team = #(uids or {}) })
    return result
end

---@class NpcDuelFighter one creature of a team kept from the last duel
---@field npc integer
---@field n string its name (my companion: its nickname when it has one)
---@field l integer TLevel (kept for old entries, not shown)
---@field dl? integer duel level at the end of the fight (missing in entries kept before it existed)
---@field ty integer creature type id
---@field mv string[] its ability ids (at most 4)
---@field ko? true knocked out when the duel ended

---@param fighter table a fighter snapshot of the duel session
---@param duelist table|nil the engine's duelist of it (hp at the end)
---@return NpcDuelFighter|nil
local function keptFighter(fighter, duelist)
    if type(fighter) ~= "table" then return nil end
    local moves = {}
    for _, id in ipairs(type(fighter.mv) == "table" and fighter.mv or {}) do
        if #moves < 4 and addon.DuelAbilities.Get(id) then moves[#moves + 1] = id end
    end
    local npc = addon.Utility.SafeInteger(fighter.npc, 1, addon.AzeCaught.MAXIMUM_ID)
    local name = addon.Utility.CleanString(fighter.nk, addon.AzeCaught.MAXIMUM_NAME_BYTES) or addon.Utility.CleanString(fighter.n, addon.AzeCaught.MAXIMUM_NAME_BYTES)
    if not (npc and name) then return nil end
    local duelLevel = addon.Utility.SafeInteger(fighter.dl, 1, addon.Arena.MAXIMUM_STAT)
    if not duelLevel and fighter.atk ~= nil and fighter.def ~= nil then duelLevel = addon.Arena.DuelLevel(fighter) end
    return { npc = npc, n = name, l = addon.Utility.SafeInteger(fighter.tl or fighter.l, -10, 200) or 1, dl = duelLevel,
        ty = addon.Utility.SafeInteger(fighter.ty, 0, 100) or 0, mv = moves,
        ko = (type(duelist) == "table" and tonumber(duelist.hp) and duelist.hp <= 0 or fighter.ko == true) and true or nil }
end

-- A clean kept team (1..TEAM_LIMIT fighters), or nil.
---@param raw any
---@param sideState? table the engine's side ({ team = duelists })
---@return NpcDuelFighter[]|nil
local function keptTeam(raw, sideState)
    if type(raw) ~= "table" or #raw < 1 or #raw > addon.Duel.TEAM_LIMIT then return nil end
    local team = {}
    for index = 1, #raw do
        local fighter = keptFighter(raw[index], sideState and type(sideState.team) == "table" and sideState.team[index] or nil)
        if fighter then team[#team + 1] = fighter end
    end
    return #team > 0 and team or nil
end

-- Keeps both teams of a finished NPC duel in the NPC's library entry (the last duel replaces the one before):
-- `teams.a` mine, `teams.b` the NPC's, `sides` the engine's end state for who was knocked out.
---@param npc DialogNpc
---@param winner "a"|"b"|"draw"|nil
---@param teams { a: table[], b: table[] }|nil
---@param sides? { a: table, b: table }
---@param now? integer
function NpcDuels.NoteTeams(npc, winner, teams, sides, now)
    if (winner ~= "a" and winner ~= "b") or type(teams) ~= "table" then return end
    local mine, theirs = keptTeam(teams.a, sides and sides.a), keptTeam(teams.b, sides and sides.b)
    if not (mine and theirs) then return end
    local duel = record(npc)
    if not duel then return end
    duel.last = { r = winner == "a" and "w" or "l", t = type(now) == "number" and math.floor(now) or nil, a = mine, b = theirs }
end

-- The teams of my last duel against an NPC ({ r = "w"|"l", t, a = mine, b = its }), or nil.
---@param npcID integer
---@return table|nil
function NpcDuels.LastTeams(npcID)
    local entry = addon.CreatureLibrary.Learned()[npcID]
    local duel = type(entry) == "table" and type(entry.duel) == "table" and entry.duel or nil
    return duel and type(duel.last) == "table" and duel.last or nil
end

-- A clean kept last duel (CreatureLibrary.SanitizePersisted), or nil.
---@param raw any
---@return table|nil
function NpcDuels.SanitizeLast(raw)
    if type(raw) ~= "table" or (raw.r ~= "w" and raw.r ~= "l") then return nil end
    local mine, theirs = keptTeam(raw.a), keptTeam(raw.b)
    if not (mine and theirs) then return nil end
    return { r = raw.r, t = addon.Utility.SafeInteger(raw.t, 1, 4000000000), a = mine, b = theirs }
end

-- Drops a broken `caught.npcDuels` (only npc id = true kept). Called by AzeCaught.SanitizePersisted.
---@param caught table
function NpcDuels.SanitizePersisted(caught)
    if caught.npcDuels == nil then return end
    local clean = {}
    for npc, value in pairs(type(caught.npcDuels) == "table" and caught.npcDuels or {}) do
        if value == true and addon.Utility.SafeInteger(npc, 1, addon.AzeCaught.MAXIMUM_ID) == npc then clean[npc] = true end
    end
    caught.npcDuels = clean
end
