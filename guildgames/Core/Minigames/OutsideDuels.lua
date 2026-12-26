local addonName, addon = ...

-- The rules for companion duels with players outside my guild (docs/protocol.md "Duels with other guilds"): whether they
-- are on, who was seen with the addon, who may reach me and how often, the block list, the opponents of the past and the
-- daily reward. Strangers send whatever they like, so everything kept per player here is bounded and everything they
-- send is counted before it is read. Pure: no client calls (Core/Net/OutsideChannel.lua and Core/Game/Duels.lua ask it).
---@class OutsideDuelsModule
local OutsideDuels = {}
addon.OutsideDuels = OutsideDuels

local Utility = addon.Utility

OutsideDuels.SEEN_LIMIT = 3000             -- one entry per player heard; a full hidden channel must not push out who is near me
OutsideDuels.SEEN_SECONDS = 25 * 60        -- a player I heard nothing from for so long is forgotten (they say HI every 10 min)
OutsideDuels.ASK_EVERY = 60                -- seconds between two questions to the same player
OutsideDuels.ASKS_PER_MINUTE = 6           -- questions to all players together
OutsideDuels.ANSWER_EVERY = 60             -- seconds between two of my answers on the hidden channel, however many ask
OutsideDuels.INVITE_COOLDOWN = 5 * 60      -- after a declined or unanswered invite
OutsideDuels.REPLY_EVERY = 5 * 60          -- one automatic refusal per player, then silence
OutsideDuels.WINDOW_EVERY = 2 * 60         -- one invite window for all strangers together
OutsideDuels.COUNT_SECONDS = 60
OutsideDuels.MESSAGES_PER_COUNT = 40       -- complete messages of one player; a fast duel stays below half of it
OutsideDuels.OPPONENT_MESSAGES_PER_COUNT = 120
OutsideDuels.TOTAL_PER_COUNT = 300         -- whispers of all strangers together, without my opponent
OutsideDuels.PUBLIC_PER_COUNT = 4000       -- the hidden channel, counted apart: its chatter must not use up the invites' room
OutsideDuels.COUNTED_LIMIT = 3000          -- players counted at a time; fewer would let a flooder hide in a crowd
OutsideDuels.MUTE_SECONDS = 15 * 60
OutsideDuels.MEMORY_LIMIT = 200            -- players kept in each of the short-lived lists
OutsideDuels.BLOCK_LIMIT = 200
OutsideDuels.OPPONENT_LIMIT = 100
OutsideDuels.MAXIMUM_GUILD_BYTES = 96
OutsideDuels.REWARD = 20 * 10000           -- copper: the first win of the day
OutsideDuels.REWARDED_ENDS = { ko = true, turns = true }

---@class OutsideMemory what is known only until the next /reload
---@field seen table<string, { ver: string, c: 0|1, at: number }>
---@field asked table<string, number>
---@field askTimes number[]
---@field answeredAt number|nil
---@field answered table<string, number>
---@field refused table<string, number>
---@field replied table<string, number>
---@field windowAt number|nil
---@field counts table<string, { at: number, n: integer }>
---@field total { at: number, n: integer } whispers
---@field public { at: number, n: integer } the hidden channel
---@field muted table<string, number> until when

---@type OutsideMemory
local memory

-- Forgets everything that is only kept in memory.
function OutsideDuels.Reset()
    memory = { seen = {}, asked = {}, askTimes = {}, answeredAt = nil, answered = {}, refused = {}, replied = {}, windowAt = nil,
        counts = {}, total = { at = 0, n = 0 }, public = { at = 0, n = 0 }, muted = {} }
    OutsideDuels.memory = memory
end
OutsideDuels.Reset()

-- Makes room in `map` for a new key: expired entries go first, then the oldest.
---@param map table<string, any>
---@param limit integer
---@param timeOf fun(value: any): number
---@param oldest number entries before it are expired
local function makeRoom(map, limit, timeOf, oldest)
    if Utility.Count(map) < limit then return end
    local firstKey, firstTime, count = nil, nil, 0
    for key, value in pairs(map) do
        local at = timeOf(value)
        if at < oldest then map[key] = nil else
            count = count + 1
            if not firstTime or at < firstTime or (at == firstTime and key < firstKey) then firstKey, firstTime = key, at end
        end
    end
    if count >= limit and firstKey then map[firstKey] = nil end
end

local function itself(value) return value end
local function atOf(value) return value.at end

---@param map table<string, number>
---@param name string
---@param now number
---@param seconds number
local function remember(map, name, now, seconds)
    if map[name] == nil then makeRoom(map, OutsideDuels.MEMORY_LIMIT, itself, now - seconds) end
    map[name] = now
end

-- Whether less than `seconds` passed since `at`.
local function isRecent(at, now, seconds) return at ~= nil and now - at < seconds end

------------------------------------------------------------------ the setting

---@return table
local function settings()
    local ui = addon.Store.db.ui
    if type(ui.duels) ~= "table" then ui.duels = {} end
    return ui.duels
end

-- Whether I take part: my choice, never with saved data this version may not write.
---@return boolean
function OutsideDuels.IsOn() return settings().outside == true and not addon.Store.db.readonly end

-- Whether the player still has to be asked.
---@return boolean
function OutsideDuels.IsUnasked() return settings().outside == nil and not addon.Store.db.readonly end

---@param on boolean
function OutsideDuels.SetOn(on) settings().outside = on == true end

-- Whether the nicknames of other players' creatures are shown (default yes).
---@return boolean
function OutsideDuels.ShowsNicknames() return settings().nicknames ~= false end

---@param shown boolean
function OutsideDuels.SetShowsNicknames(shown) settings().nicknames = shown ~= false end

------------------------------------------------------------------ who has the addon

-- A player told that they take duels: `version` their addon version, `hasCompanion` 1 or 0.
---@param name string
---@param version any
---@param hasCompanion any
---@param now number
---@return boolean taken
function OutsideDuels.NoteSeen(name, version, hasCompanion, now)
    version = Utility.CleanString(version, addon.DuelRemote.MAXIMUM_VERSION_BYTES)
    if not version or not Utility.IsSafeName(name) then return false end
    if not memory.seen[name] then makeRoom(memory.seen, OutsideDuels.SEEN_LIMIT, atOf, now - OutsideDuels.SEEN_SECONDS) end
    memory.seen[name] = { ver = version, c = hasCompanion == 1 and 1 or 0, at = now }
    return true
end

---@param name string
---@param now number
---@return { ver: string, c: 0|1, at: number }|nil
function OutsideDuels.Seen(name, now)
    local entry = memory.seen[name]
    if not entry then return nil end
    if not isRecent(entry.at, now, OutsideDuels.SEEN_SECONDS) then memory.seen[name] = nil return nil end
    return entry
end

---@param name string
function OutsideDuels.Forget(name) memory.seen[name] = nil end

-- Whether I may ask `name` now whether they take duels; a yes counts as asked.
---@param name string
---@param now number
---@return boolean
function OutsideDuels.TakeAsk(name, now)
    if isRecent(memory.asked[name], now, OutsideDuels.ASK_EVERY) then return false end
    local recent = {}
    for _, at in ipairs(memory.askTimes) do
        if isRecent(at, now, 60) then recent[#recent + 1] = at end
    end
    memory.askTimes = recent
    if #recent >= OutsideDuels.ASKS_PER_MINUTE then return false end
    recent[#recent + 1] = now
    remember(memory.asked, name, now, OutsideDuels.ASK_EVERY)
    return true
end

-- Whether I asked `name` a moment ago: only then their direct answer counts.
---@param name string
---@param now number
---@return boolean
function OutsideDuels.HasAsked(name, now) return isRecent(memory.asked[name], now, OutsideDuels.ASK_EVERY) end

-- Whether I may answer a question on the hidden channel now (one answer reaches everybody there); a yes counts.
---@param now number
---@return boolean
function OutsideDuels.TakeAnswer(now)
    if isRecent(memory.answeredAt, now, OutsideDuels.ANSWER_EVERY) then return false end
    memory.answeredAt = now
    return true
end

-- The same for a direct question of `name`, answered directly.
---@param name string
---@param now number
---@return boolean
function OutsideDuels.TakeWhisperAnswer(name, now)
    if isRecent(memory.answered[name], now, OutsideDuels.ANSWER_EVERY) then return false end
    remember(memory.answered, name, now, OutsideDuels.ANSWER_EVERY)
    return true
end

------------------------------------------------------------------ spam

-- Whether `name` is muted at `now`.
---@param name string
---@param now number
---@return boolean
function OutsideDuels.IsMuted(name, now)
    local untilTime = memory.muted[name]
    if not untilTime then return false end
    if now >= untilTime then memory.muted[name] = nil return false end
    return true
end

---@param counter { at: number, n: integer }
---@param now number
---@return integer
local function countUp(counter, now)
    if not isRecent(counter.at, now, OutsideDuels.COUNT_SECONDS) then counter.at, counter.n = now, 0 end
    counter.n = counter.n + 1
    return counter.n
end

-- Counts one complete message of `name`, before it is read. Refusals: "muted", "spam" (this message starts the mute),
-- "crowd" (all strangers together send too much), "opponent" (my opponent sends far too much: end the duel).
---@param name string
---@param now number
---@param isOpponent boolean my running duel is against them: never muted, never lost in the crowd
---@param isPublic? boolean said on the hidden channel, not whispered to me
---@return boolean admitted
---@return string|nil refusal
function OutsideDuels.Admit(name, now, isOpponent, isPublic)
    if not isOpponent and OutsideDuels.IsMuted(name, now) then return false, "muted" end
    local counter = memory.counts[name]
    if not counter then
        makeRoom(memory.counts, OutsideDuels.COUNTED_LIMIT, atOf, now - OutsideDuels.COUNT_SECONDS)
        counter = { at = now, n = 0 }
        memory.counts[name] = counter
    end
    local count = countUp(counter, now)
    if isOpponent then
        if count > OutsideDuels.OPPONENT_MESSAGES_PER_COUNT then return false, "opponent" end
        return true
    end
    if count > OutsideDuels.MESSAGES_PER_COUNT then
        makeRoom(memory.muted, OutsideDuels.MEMORY_LIMIT, itself, now)
        memory.muted[name] = now + OutsideDuels.MUTE_SECONDS
        return false, "spam"
    end
    local isCrowd
    if isPublic then isCrowd = countUp(memory.public, now) > OutsideDuels.PUBLIC_PER_COUNT
    else isCrowd = countUp(memory.total, now) > OutsideDuels.TOTAL_PER_COUNT end
    if isCrowd and not OutsideDuels.HasAsked(name, now) then return false, "crowd" end   -- an answer I wait for is always heard
    return true
end

------------------------------------------------------------------ invites

-- Whether an invite of `name` may open the window now. Refusals: "cooldown" (I declined or did not answer a moment ago),
-- "window" (another stranger's invite was shown a moment ago).
---@param name string
---@param now number
---@return boolean
---@return string|nil refusal
function OutsideDuels.MayInvite(name, now)
    if isRecent(memory.refused[name], now, OutsideDuels.INVITE_COOLDOWN) then return false, "cooldown" end
    if isRecent(memory.windowAt, now, OutsideDuels.WINDOW_EVERY) then return false, "window" end
    return true
end

-- An invite window of a stranger opened.
---@param now number
function OutsideDuels.NoteWindow(now) memory.windowAt = now end

-- I declined the invite of `name` or let it run out.
---@param name string
---@param now number
function OutsideDuels.NoteRefused(name, now) remember(memory.refused, name, now, OutsideDuels.INVITE_COOLDOWN) end

-- Whether `name` still gets an automatic refusal (busy, version, declined); a yes counts.
---@param name string
---@param now number
---@return boolean
function OutsideDuels.TakeReply(name, now)
    if isRecent(memory.replied[name], now, OutsideDuels.REPLY_EVERY) then return false end
    remember(memory.replied, name, now, OutsideDuels.REPLY_EVERY)
    return true
end

------------------------------------------------------------------ the block list (shared by the account's characters)

---@return table<string, integer>
local function blocks()
    local db = addon.Store.db
    if type(db.duelBlocks) ~= "table" then db.duelBlocks = {} end
    return db.duelBlocks
end

---@param name string
---@return boolean
function OutsideDuels.IsBlocked(name) return blocks()[name] ~= nil end

---@param name string
---@param now number
---@return boolean
function OutsideDuels.Block(name, now)
    if not Utility.IsSafeName(name) or addon.Store.db.readonly then return false end
    local list = blocks()
    if list[name] == nil then makeRoom(list, OutsideDuels.BLOCK_LIMIT, itself, 0) end
    list[name] = math.floor(now)
    memory.seen[name] = nil
    return true
end

---@param name string
function OutsideDuels.Unblock(name) blocks()[name] = nil end

-- The blocked names in alphabetical order.
---@return string[]
function OutsideDuels.Blocks()
    local names = {}
    for name in pairs(blocks()) do names[#names + 1] = name end
    table.sort(names)
    return names
end

---@param saved table the SavedVariables table
function OutsideDuels.SanitizeBlocks(saved)
    if saved.duelBlocks == nil then return end
    local clean = {}
    for name, at in pairs(type(saved.duelBlocks) == "table" and saved.duelBlocks or {}) do
        if Utility.IsSafeName(name) and Utility.SafeInteger(at, 0, 4000000000) then
            makeRoom(clean, OutsideDuels.BLOCK_LIMIT, itself, 0)
            clean[name] = at
        end
    end
    saved.duelBlocks = clean
end

------------------------------------------------------------------ teams of strangers

-- A stranger's team with the creatures' names from my own library: the name they sent could be any text. Their nickname
-- stays (a clean one; whether it is shown is my option).
---@param team table[] sanitized fighters
---@return table[]
function OutsideDuels.OwnNames(team)
    for _, fighter in ipairs(team) do
        local entry = addon.CreatureLibrary.Get(fighter.npc)
        fighter.n = entry and addon.CreatureLibrary.Name(entry, addon.CreatureLibrary.clientLocale) or addon.Text["Companion"]
    end
    return team
end

-- `text` as a guild name for display, or nil ("" = no guild).
---@param text any
---@return string|nil
function OutsideDuels.CleanGuild(text)
    local clean = Utility.CleanString(text, OutsideDuels.MAXIMUM_GUILD_BYTES)
    if not clean or clean:find("|", 1, true) then return nil end
    return clean
end

------------------------------------------------------------------ the opponents of the past

---@class OutsideOpponent
---@field g string guild name, "" without one
---@field w integer
---@field l integer
---@field t integer server time of the last duel
---@field last? table { r = "w"|"l", t, a = my team, b = theirs }

---@return table<string, OutsideOpponent>
local function opponents()
    local caught = addon.AzeCaught.State()
    if type(caught.outsideDuels) ~= "table" then caught.outsideDuels = {} end
    return caught.outsideDuels
end

local function lastDuelAt(entry) return entry.t end

-- Notes a finished duel against `name`; one without a winner is not counted.
---@param name string
---@param guild string|nil
---@param won boolean
---@param teams { mine: table[], theirs: table[] }
---@param sides { mine: table|nil, theirs: table|nil } the engine's end state of both teams
---@param now number
---@return OutsideOpponent|nil
function OutsideDuels.NoteDuel(name, guild, won, teams, sides, now)
    if not Utility.IsSafeName(name) or addon.Store.db.readonly then return nil end
    local list, time = opponents(), math.floor(now)
    local entry = list[name]
    if not entry then
        makeRoom(list, OutsideDuels.OPPONENT_LIMIT, lastDuelAt, 0)
        entry = { g = "", w = 0, l = 0, t = time }
        list[name] = entry
    end
    entry.g, entry.t = OutsideDuels.CleanGuild(guild) or entry.g, time
    if won then entry.w = entry.w + 1 else entry.l = entry.l + 1 end
    local NpcDuels = addon.NpcDuels
    local mine, theirs = NpcDuels.KeptTeam(teams.mine, sides.mine, true), NpcDuels.KeptTeam(teams.theirs, sides.theirs, true)
    if mine and theirs then entry.last = { r = won and "w" or "l", t = time, a = mine, b = theirs } end
    return entry
end

---@return integer
function OutsideDuels.OpponentCount() return Utility.Count(opponents()) end

-- The opponents, the newest duel first: { name, guild ("" = none), won, lost, at, last }.
---@return table[]
function OutsideDuels.Opponents()
    local rows = {}
    for name, entry in pairs(opponents()) do
        rows[#rows + 1] = { name = name, guild = entry.g, won = entry.w, lost = entry.l, at = entry.t, last = entry.last }
    end
    table.sort(rows, function(left, right)
        if left.at ~= right.at then return left.at > right.at end
        return left.name < right.name
    end)
    return rows
end

-- Pays the first win of the day. `why` is how the duel ended: only a fight that was fought out pays, a surrender would be
-- too easy to arrange. Returns the coins paid (0: none).
---@param myName string|nil
---@param opponent string
---@param why string|nil
---@param now number
---@return integer
function OutsideDuels.PayWin(myName, opponent, why, now)
    if not myName or not OutsideDuels.REWARDED_ENDS[why] then return 0 end
    local caught, today = addon.AzeCaught.State(), addon.Wallet.DayOf(now)
    if type(caught.outsidePaid) == "number" and caught.outsidePaid >= today then return 0 end
    if not addon.Wallet.Earn(myName, OutsideDuels.REWARD, "outsideduel", math.floor(now), opponent) then return 0 end
    caught.outsidePaid = today
    return OutsideDuels.REWARD
end

-- Whether today's reward is still open.
---@param now number
---@return boolean
function OutsideDuels.IsRewardOpen(now)
    local paid = addon.AzeCaught.State().outsidePaid
    return type(paid) ~= "number" or paid < addon.Wallet.DayOf(now)
end

-- Cleans a character's saved opponents and reward day.
---@param caught table
function OutsideDuels.SanitizePersisted(caught)
    if caught.outsidePaid ~= nil then caught.outsidePaid = Utility.SafeInteger(caught.outsidePaid, 0, 100000) end
    if caught.outsideDuels == nil then return end
    local clean, SafeInteger = {}, Utility.SafeInteger
    for name, raw in pairs(type(caught.outsideDuels) == "table" and caught.outsideDuels or {}) do
        local at = type(raw) == "table" and SafeInteger(raw.t, 1, 4000000000)
        if at and Utility.IsSafeName(name) then
            makeRoom(clean, OutsideDuels.OPPONENT_LIMIT, lastDuelAt, 0)
            clean[name] = { g = OutsideDuels.CleanGuild(raw.g) or "", w = SafeInteger(raw.w, 0, 1000000) or 0,
                l = SafeInteger(raw.l, 0, 1000000) or 0, t = at, last = addon.NpcDuels.SanitizeLast(raw.last, true) }
        end
    end
    caught.outsideDuels = clean
end
