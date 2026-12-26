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
-- arena levels a tier adds on top of the level's (each +3% stats, shown through the duel level)
NpcDuels.BOOST = { normal = 0, elite = 1, rare = 2, boss = 4, dungeon = 3 }   -- dungeon: DungeonRun.BOSS_BOOST (the boss also has its own move)
NpcDuels.BOSS_LEVEL = 63             -- the lowest level of a boss whose level shows "??"
NpcDuels.BOSS_COIN_FACTOR = 2        -- a boss's first win pays this many times the coins
NpcDuels.TROPHY_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"   -- a boss trophy in lists and rows
-- library classifications that count as elite or better (the elite part of a team)
NpcDuels.ELITE_CLASSES = { elite = true, rareelite = true, worldboss = true }
-- the elements of a boss lead's abilities by its class token
NpcDuels.CLASS_ELEMENTS = {
    MAGE = { arcane = true, fire = true, frost = true }, WARRIOR = { physical = true },
    PALADIN = { holy = true, physical = true }, PRIEST = { holy = true, shadow = true },
    WARLOCK = { shadow = true, fire = true }, SHAMAN = { storm = true, nature = true, fire = true },
    DRUID = { nature = true }, ROGUE = { physical = true, nature = true }, HUNTER = { physical = true, nature = true },
}

---@class DialogNpc
---@field npc integer
---@field name? string
---@field level integer the level it shows (a "??" level: my level + 10, a lower bound)
---@field hidden? true its level shows "??"
---@field stats? { type?: integer, sex?: integer, power?: integer, classBase?: string, family?: string } what the client tells
---@field map integer uiMapID (0 when unknown)
---@field classification? string
---@field display? integer its look (CreatureDisplayInfo id), for the library and the Collection's Duels section
---@field x? number where it stands on `map` (0..1), nil when unknown
---@field y? number
---@field dungeon? string a dungeon boss: its dungeon key (Dungeons.DialogNpc)
---@field index? integer a dungeon boss: its place in the fighting order

-- An NPC's tier: "dungeon" for a dungeon boss (Dungeons.DialogNpc), else from its classification only: "normal",
-- "elite", "rare" (rare and rare elite) or "boss" (world boss). A "??" level changes its level (FightLevel), not its tier.
---@param npc DialogNpc
---@return "normal"|"elite"|"rare"|"boss"|"dungeon"
function NpcDuels.Tier(npc)
    if type(npc) == "table" and type(npc.dungeon) == "string" then return "dungeon" end
    local class = type(npc) == "table" and npc.classification
    if class == "worldboss" then return "boss" end
    if class == "rare" or class == "rareelite" then return "rare" end
    if class == "elite" then return "elite" end
    return "normal"
end

-- The level an NPC fights at. A shown level is used as it is. A "??" level is the highest level gathered for it (the
-- learned and the shipped library): a real level when one is known anywhere, else the highest lower bound (my
-- sighting's included); a boss at least BOSS_LEVEL. At most MAXIMUM_LEVEL.
---@param npc DialogNpc
---@return integer
function NpcDuels.FightLevel(npc)
    if not npc.hidden then return npc.level end
    local Library = addon.CreatureLibrary
    local real, bound = nil, npc.level
    for _, entry in pairs({ Library.Learned()[npc.npc] or false, Library.Get(npc.npc) or false }) do
        local high = type(entry) == "table" and tonumber(entry.hi)
        if high and entry.hl then bound = math.max(bound, high)
        elseif high then real = math.max(real or 0, high) end
    end
    local level = math.floor(real or bound)
    if NpcDuels.Tier(npc) == "boss" then level = math.max(level, NpcDuels.BOSS_LEVEL) end
    return math.max(1, math.min(NpcDuels.MAXIMUM_LEVEL, level))
end

-- The seed text of an NPC: npc id, map, fight level (the npc id stands for the name, which differs by client
-- language; the fight level keeps a "??" NPC's team the same whatever my level).
---@param npc DialogNpc
---@return string
function NpcDuels.SeedText(npc)
    return ("npc:%d:%d:%d"):format(npc.npc, npc.map or 0, NpcDuels.FightLevel(npc))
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

---@param raw any
---@return table|nil stats the allow-listed dialog stats, nil when none is known
local function cleanStats(raw)
    if type(raw) ~= "table" then return nil end
    local Utility = addon.Utility
    local classBase = Utility.CleanString(raw.classBase, 16)
    local family = Utility.CleanString(raw.family, 64)
    local stats = { type = addon.AzeCaught.CreatureTypeID(raw.type, raw.typeName), sex = Utility.SafeInteger(raw.sex, 1, 3),
        power = Utility.SafeInteger(raw.power, 0, 30), classBase = classBase and classBase:match("^%u+$") and classBase or nil,
        family = family and not family:find("|", 1, true) and family ~= "" and family or nil }
    return next(stats) and stats or nil
end

-- A clean dialog NPC (npc id, level clamped, hidden level, map, position, stats), or nil.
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
        x = fraction(raw.x), y = fraction(raw.y), hidden = raw.hidden == true or nil, stats = cleanStats(raw.stats),
        classification = addon.AzeCaught.RARITY_MALUS[raw.classification] and raw.classification or "normal" }
end

-- The library entry a boss leads its own team as: its name, look, creature type and class token from the dialog,
-- else from what the library gathered; nil without a look or a creature type that fights.
---@param npc DialogNpc
---@param level integer
---@param locale? string
---@return LibraryCreature|nil
local function leadEntry(npc, level, locale)
    local Library = addon.CreatureLibrary
    local learned, shipped, stats = Library.Learned()[npc.npc] or {}, Library.Get(npc.npc) or {}, npc.stats or {}
    local names = npc.name and { [Library.LOCALES[locale] and locale or "enUS"] = npc.name } or learned.n or shipped.n
    local entry = { npc = npc.npc, lo = level, hi = level, cls = "worldboss", n = names,
        disp = npc.display or learned.disp or shipped.disp, ty = stats.type or learned.ty or shipped.ty,
        cb = stats.classBase or learned.cb or shipped.cb }
    return Library.CanField(entry) and entry or nil
end

-- The NPC's team: fighter snapshots in fighting order, each a library creature at about the NPC's fight level with 4
-- abilities its type may learn, boosted by its tier (BOOST). An elite NPC fields at least half elite-or-better
-- creatures, a rare one and a boss only those (any level: they are rebuilt at the NPC's); a boss always fields
-- TEAM_LIMIT and fights last itself (its look, type and abilities of its class's elements, the same every time). With too
-- few elites the rest is filled as for a normal NPC. Same NPC, same library -> the same team. Empty without a library.
---@param npc DialogNpc
---@param locale? string the creature names' language
---@return table[] team
function NpcDuels.Team(npc, locale)
    if NpcDuels.Tier(npc) == "dungeon" then return addon.DungeonRun.Team(npc, locale) end
    local Duel, Library = addon.Duel, addon.CreatureLibrary
    local level, tier = NpcDuels.FightLevel(npc), NpcDuels.Tier(npc)
    local seed = Duel.Seed(NpcDuels.SeedText(npc))
    local random = Duel.Random(seed, 0)
    local count = tier == "boss" and Duel.TEAM_LIMIT or NpcDuels.TeamSize(level)
    local arenaLevel = math.min(addon.Arena.MAXIMUM_LEVEL,
        1 + math.floor(level / NpcDuels.LEVELS_PER_ARENA_LEVEL) + NpcDuels.BOOST[tier])
    local team, boss = {}, nil
    local lead = tier == "boss" and leadEntry(npc, level, locale) or nil
    if lead then
        boss = Library.Fighter(lead, level, Duel.Random(seed, 0), { arenaLevel = arenaLevel, locale = locale })
        boss.mv = addon.DuelAbilities.ThemedLoadout(lead.ty, NpcDuels.CLASS_ELEMENTS[lead.cb or ""],
            Duel.Random(Duel.Seed("boss:" .. npc.npc), 0))
    end
    local taken = { [npc.npc] = lead and true or nil }
    local function untaken(pool)
        local left = {}
        for _, entry in ipairs(pool) do if not taken[entry.npc] then left[#left + 1] = entry end end
        return left
    end
    local wanted = count - (boss and 1 or 0)
    local elites = tier == "elite" and math.ceil(count / 2) or tier == "normal" and 0 or wanted
    local picked = Library.Pick(elites > 0 and untaken(Library.Pool({ classes = NpcDuels.ELITE_CLASSES })) or {}, random, elites)
    for _, entry in ipairs(picked) do taken[entry.npc] = true end
    local rest = wanted - #picked
    if rest > 0 then
        local classes = tier == "normal" and { normal = true } or nil
        local pool = untaken(Library.Pool({ lo = level - NpcDuels.LEVEL_WINDOW, hi = level + NpcDuels.LEVEL_WINDOW, classes = classes }))
        if #pool < rest then pool = untaken(Library.Pool({ classes = classes })) end
        if #pool < rest then pool = untaken(Library.Pool()) end
        for _, entry in ipairs(Library.Pick(pool, random, rest)) do picked[#picked + 1] = entry end
    end
    for index, entry in ipairs(picked) do
        local fighterLevel = math.max(1, level - 2 + math.floor(random() * 4))
        local fighter = Library.Fighter(entry, fighterLevel, Duel.Random(seed, index), { arenaLevel = arenaLevel, locale = locale })
        if fighter then team[#team + 1] = fighter end
    end
    team[#team + 1] = boss
    return team
end

-- Why I cannot duel `npc` now, or nil: "npc" (not an NPC), "companion" (no companion fights), "busy" (a duel, a pick
-- or a game run), "combat", "team" (no library creature for its team).
---@param npc DialogNpc|nil
---@param context { fighters: integer, boxed?: integer, ready?: integer, busy: boolean, combat: boolean }
---@return string|nil
function NpcDuels.Refusal(npc, context)
    if not npc then return "npc" end
    if (context.fighters or 0) < 1 then return (context.boxed or 0) > 0 and "noparty" or "companion" end
    if context.ready and context.ready < 1 then return "fainted" end
    if context.combat then return "combat" end
    if context.busy then return "busy" end
    if #addon.CreatureLibrary.Pool() == 0 then return "team" end
    return nil
end

---@class NpcChallengeFacts
---@field npc? integer the target's NPC id (nil: no NPC targeted)
---@field shown? boolean the NPC duel icon is turned on
---@field hostile? boolean I can attack it (nil: unknown)
---@field dead? boolean
---@field inInstance? boolean
---@field duelOpen? boolean a duel of mine is open
---@field meInCombat? boolean
---@field targetInCombat? boolean
---@field inRange? boolean nil when unknown (not read in combat)
---@field fighters? integer my party companions that can fight
---@field boxed? integer my companions in the box
---@field ready? integer of them, the ones not fainted (nil: all)
---@field busy? boolean a duel or a game is running
---@field poolEmpty? boolean no creatures for a team in this version

-- Whether the duel icon at a targeted NPC hides, greys (with a reason) or is ready, like DuelSession.CanInvite for
-- players. Only NPCs I cannot attack: an unknown answer hides it too.
---@param facts NpcChallengeFacts
---@return "hidden"|"grey"|"ready" state
---@return string|nil reason
function NpcDuels.CanChallenge(facts)
    if not facts.npc then return "hidden", "npc" end
    if not facts.shown then return "hidden", "off" end
    if facts.hostile ~= false then return "hidden", "hostile" end
    if facts.dead then return "hidden", "dead" end
    if facts.inInstance then return "hidden", "instance" end
    if facts.duelOpen then return "hidden", "open" end
    if facts.meInCombat or facts.targetInCombat then return "grey", "combat" end
    if not facts.inRange then return "grey", "range" end
    if (facts.fighters or 0) < 1 then return "grey", (facts.boxed or 0) > 0 and "noparty" or "companion" end
    if facts.ready and facts.ready < 1 then return "grey", "fainted" end
    if facts.busy then return "grey", "busy" end
    if facts.poolEmpty then return "grey", "team" end
    return "ready"
end

------------------------------------------------------------------ records and rewards

-- The NPC's duel record in the library's learned part ({ f, l, w }), made on first use; nil in a read-only session.
---@param npc DialogNpc
---@return { f: integer, l: integer, w: integer }|nil
local function record(npc)
    if addon.Store.db.readonly then return nil end
    local Library = addon.CreatureLibrary
    Library.Learn({ npc = npc.npc, name = npc.name, level = npc.level, hidden = npc.hidden, classification = npc.classification,
        display = npc.display, stats = npc.stats }, Library.clientLocale, npc.stats and npc.stats.classBase)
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
---@return { npc: integer, name: string, lvl: integer, cls: string, disp: integer|nil, won: integer, lost: integer, found: integer, at: integer|nil, rewarded: boolean, trophy: integer|nil }[]
function NpcDuels.Fought(locale)
    local Library, rows = addon.CreatureLibrary, {}
    for npc, entry in pairs(Library.Learned()) do
        local duel = type(entry) == "table" and type(entry.duel) == "table" and entry.duel or nil
        local won, lost = duel and tonumber(duel.w) or 0, duel and tonumber(duel.l) or 0
        if won + lost > 0 then
            local shipped = Library.Get(npc)
            rows[#rows + 1] = { npc = npc, name = Library.Name(entry, locale), lvl = entry.hi or 1, cls = entry.cls or "normal",
                disp = entry.disp or (shipped and shipped.disp), won = won, lost = lost, found = tonumber(duel.f) or 0,
                at = tonumber(duel.t), rewarded = NpcDuels.Rewarded(npc), trophy = NpcDuels.HasTrophy(npc), map = select(1, NpcDuels.Location(npc)),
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

-- Whether `npc` is a boss: a world boss or a dungeon boss (the boss coins and a trophy).
---@param npc DialogNpc
---@return boolean
function NpcDuels.IsBoss(npc)
    local tier = NpcDuels.Tier(npc)
    return tier == "boss" or tier == "dungeon"
end

-- The AzeCoin of the first win against `npc`: Coins of its fight level, BOSS_COIN_FACTOR times for a boss (IsBoss).
---@param npc DialogNpc
---@return integer
function NpcDuels.RewardCoins(npc)
    local coins = NpcDuels.Coins(NpcDuels.FightLevel(npc))
    return NpcDuels.IsBoss(npc) and coins * NpcDuels.BOSS_COIN_FACTOR or coins
end

-- This character's boss trophies: npc id -> server time it was won (do not change the table).
---@return table<integer, integer>
function NpcDuels.Trophies()
    local state = addon.AzeCaught.State()
    if type(state.trophies) ~= "table" then state.trophies = {} end
    return state.trophies
end

-- When this character won the trophy of boss `npcID` (server time), or nil.
---@param npcID integer
---@return integer|nil
function NpcDuels.HasTrophy(npcID)
    local trophies = addon.AzeCaught.State().trophies
    return type(trophies) == "table" and tonumber(trophies[npcID]) or nil
end

-- The bosses for the trophy shelf: every world boss I found (a dialog opened) or hold a trophy of, won ones first
-- (newest first), then the found ones by name. { npc, name, disp, at = won time or nil }.
---@param locale? string
---@return { npc: integer, name: string, disp: integer|nil, at: integer|nil }[]
function NpcDuels.Shelf(locale)
    local Library, rows, seen = addon.CreatureLibrary, {}, {}
    local function add(npc, entry)
        if seen[npc] then return end
        seen[npc] = true
        local shipped = Library.Get(npc)
        local named = type(entry) == "table" and entry.n and entry or shipped
        rows[#rows + 1] = { npc = npc, name = named and Library.Name(named, locale) or "?",
            disp = type(entry) == "table" and entry.disp or shipped and shipped.disp, at = NpcDuels.HasTrophy(npc) }
    end
    local learned = Library.Learned()
    for npc in pairs(NpcDuels.Trophies()) do add(npc, learned[npc]) end
    for npc, entry in pairs(learned) do
        local duel = type(entry) == "table" and type(entry.duel) == "table" and entry.duel or nil
        if entry.cls == "worldboss" and duel and (tonumber(duel.f) or 0) > 0 then add(npc, entry) end
    end
    table.sort(rows, function(left, right)
        if (left.at ~= nil) ~= (right.at ~= nil) then return left.at ~= nil end
        if left.at and left.at ~= right.at then return left.at > right.at end
        if left.name ~= right.name then return left.name < right.name end
        return left.npc < right.npc
    end)
    return rows
end

-- The end of a duel against `npc`: `winner` "a" (me) or "b" (the NPC); nil or "draw" counts nothing. The first win
-- of this character pays every companion of `uids` arena XP (taking part + one knockout) and the coins
-- (RewardCoins). A win against a boss gives its trophy when this character has none of it yet.
-- Returns what happened: { counted, won, paid = coins or 0, xp = per companion or 0, trophy = true when given }.
---@param npc DialogNpc
---@param winner "a"|"b"|"draw"|nil
---@param uids string[] my team (roster uids)
---@param myName string|nil
---@param now integer server time
---@return { counted: boolean, won: boolean, paid: integer, xp: integer, trophy?: true }
function NpcDuels.Finish(npc, winner, uids, myName, now)
    local result = { counted = false, won = winner == "a", paid = 0, xp = 0 }
    if winner ~= "a" and winner ~= "b" then return result end
    local duel = record(npc)
    if not duel then return result end
    result.counted = true
    if type(now) == "number" then duel.t = math.floor(now) end
    if winner == "b" then duel.l = (tonumber(duel.l) or 0) + 1 return result end
    duel.w = (tonumber(duel.w) or 0) + 1
    if NpcDuels.IsBoss(npc) and not NpcDuels.HasTrophy(npc.npc) then
        NpcDuels.Trophies()[npc.npc] = type(now) == "number" and math.floor(now) or 1
        result.trophy = true
    end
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
    local coins = NpcDuels.RewardCoins(npc)
    if myName and addon.Wallet.Earn(myName, coins, "npcduel", now, tostring(npc.npc)) then result.paid = coins end
    addon.AzeCaught.Journal("INFORMATION", "npcduel.reward", "the first win against an NPC was rewarded",
        { npc = npc.npc, coins = result.paid, xp = result.xp, team = #(uids or {}), trophy = result.trophy })
    return result
end

---@class NpcDuelFighter one creature of a team kept from the last duel
---@field npc integer
---@field n string its name (my companion: its nickname when it has one)
---@field nk? string its nickname, only where the two are kept apart (duels with other guilds)
---@field l integer TLevel (kept for old entries, not shown)
---@field dl? integer duel level at the end of the fight (missing in entries kept before it existed)
---@field ty integer creature type id
---@field mv string[] its ability ids (at most 4)
---@field ko? true knocked out when the duel ended

---@param fighter table a fighter snapshot of the duel session
---@param duelist table|nil the engine's duelist of it (hp at the end)
---@param apart? boolean keep the nickname apart from the name
---@return NpcDuelFighter|nil
local function keptFighter(fighter, duelist, apart)
    if type(fighter) ~= "table" then return nil end
    local moves = {}
    for _, id in ipairs(type(fighter.mv) == "table" and fighter.mv or {}) do
        if #moves < 4 and addon.DuelAbilities.Get(id) then moves[#moves + 1] = id end
    end
    local npc = addon.Utility.SafeInteger(fighter.npc, 1, addon.AzeCaught.MAXIMUM_ID)
    local name = addon.Utility.CleanString(fighter.n, addon.AzeCaught.MAXIMUM_NAME_BYTES)
    if not apart then name = addon.Utility.CleanString(fighter.nk, addon.AzeCaught.MAXIMUM_NAME_BYTES) or name end
    if not (npc and name) then return nil end
    local duelLevel = addon.Utility.SafeInteger(fighter.dl, 1, addon.Arena.MAXIMUM_STAT)
    if not duelLevel and fighter.atk ~= nil and fighter.def ~= nil then duelLevel = addon.Arena.DuelLevel(fighter) end
    return { npc = npc, n = name, nk = apart and addon.AzeCaught.CleanNickname(fighter.nk) or nil, l = addon.Utility.SafeInteger(fighter.tl or fighter.l, -10, 200) or 1, dl = duelLevel,
        ty = addon.Utility.SafeInteger(fighter.ty, 0, 100) or 0, mv = moves,
        ko = (type(duelist) == "table" and tonumber(duelist.hp) and duelist.hp <= 0 or fighter.ko == true) and true or nil }
end

-- A clean kept team (1..TEAM_LIMIT fighters), or nil.
---@param raw any
---@param sideState? table the engine's side ({ team = duelists })
---@param apart? boolean keep nicknames apart from the names
---@return NpcDuelFighter[]|nil
local function keptTeam(raw, sideState, apart)
    if type(raw) ~= "table" or #raw < 1 or #raw > addon.Duel.TEAM_LIMIT then return nil end
    local team = {}
    for index = 1, #raw do
        local fighter = keptFighter(raw[index], sideState and type(sideState.team) == "table" and sideState.team[index] or nil, apart)
        if fighter then team[#team + 1] = fighter end
    end
    return #team > 0 and team or nil
end
NpcDuels.KeptTeam = keptTeam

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
---@param apart? boolean its teams keep nicknames apart from the names
---@return table|nil
function NpcDuels.SanitizeLast(raw, apart)
    if type(raw) ~= "table" or (raw.r ~= "w" and raw.r ~= "l") then return nil end
    local mine, theirs = keptTeam(raw.a, nil, apart), keptTeam(raw.b, nil, apart)
    if not (mine and theirs) then return nil end
    return { r = raw.r, t = addon.Utility.SafeInteger(raw.t, 1, 4000000000), a = mine, b = theirs }
end

-- Drops a broken `caught.npcDuels` (only npc id = true kept) and `caught.trophies` (only npc id = server time
-- kept). Called by AzeCaught.SanitizePersisted.
---@param caught table
function NpcDuels.SanitizePersisted(caught)
    if caught.trophies ~= nil then
        local clean, SafeInteger = {}, addon.Utility.SafeInteger
        for npc, at in pairs(type(caught.trophies) == "table" and caught.trophies or {}) do
            local time = SafeInteger(at, 1, 4000000000)
            if time and SafeInteger(npc, 1, addon.AzeCaught.MAXIMUM_ID) == npc then clean[npc] = time end
        end
        caught.trophies = clean
    end
    if caught.npcDuels == nil then return end
    local clean = {}
    for npc, value in pairs(type(caught.npcDuels) == "table" and caught.npcDuels or {}) do
        if value == true and addon.Utility.SafeInteger(npc, 1, addon.AzeCaught.MAXIMUM_ID) == npc then clean[npc] = true end
    end
    caught.npcDuels = clean
end
