local addonName, addon = ...

-- Rows for the window (pure Lua): money text, leaderboards, recent plays, last week's winner. Names come from peers and
-- are escaped here, before any FontString shows them.
---@class ModelModule
local Model = {}
addon.Model = Model

local escape = addon.Utility.Escape

-- AzeCoin's icon: a gold coin, cut to its round part (the icon border trimmed).
Model.COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
Model.COIN_MARKUP = "|T" .. Model.COIN_ICON .. ":0:0:1:0:64:64:6:58:6:58|t"

-- "1250 AzeCoin" in the AzeCoin colour; amounts in base units (Games.COIN per AzeCoin), shown as whole AzeCoin
-- (rounded towards 0, the sign left out: callers say "won" or "lost").
---@param amount integer
---@return string
function Model.MoneyText(amount)
    local coins = addon.Games.Coins(math.abs(amount or 0))
    return "|cffffd700" .. coins .. "|r" .. Model.COIN_MARKUP
end

-- The same amount written out ("25 AzeCoin"), for tooltips and chat lines.
---@param amount integer|nil base units
---@return string
function Model.MoneyWords(amount)
    local coins = addon.Games.Coins(math.abs(amount or 0))
    return "|cffffd700" .. addon.Locale.Format(addon.Text["{n} AzeCoin"], { n = coins }) .. "|r"
end

-- A payout percent as a multiplier: 105 -> "x1.05", 110 -> "x1.1", 200 -> "x2" (decimal mark from the locale).
---@param pct integer
---@return string
function Model.PercentText(pct)
    local Text, Format = addon.Text, addon.Locale.Format
    pct = math.max(0, math.floor(pct or 0))
    local whole, fraction = math.floor(pct / 100), pct % 100
    local number = tostring(whole)
    if fraction > 0 then
        local digits = fraction % 10 == 0 and tostring(fraction / 10) or string.format("%02d", fraction)
        number = Format(Text["{whole}.{fraction}"], { whole = whole, fraction = digits })
    end
    return Format(Text["x{n}"], { n = number })
end

-- The result line of a won play: the win, and when the daily win limit cut it, what was paid.
---@param net integer the play's win (record value)
---@param paid integer what the money pool got
---@return string
function Model.WinText(net, paid)
    local Text, Format = addon.Text, addon.Locale.Format
    if paid >= net then return Format(Text["You won {gold}"], { gold = Model.MoneyText(net) }) end
    if paid <= 0 then
        return Format(Text["You won {gold}, but the daily win limit is reached: nothing paid."], { gold = Model.MoneyText(net) })
    end
    return Format(Text["You won {gold}, paid {paid} (daily win limit)."], { gold = Model.MoneyText(net), paid = Model.MoneyText(paid) })
end

---@class TooltipLine
---@field text string
---@field color number[] r, g, b
---@field gap? boolean an empty line before this one

local WHITE, GREY, GOLD, ORANGE, RED, GREEN = { 1, 1, 1 }, { 0.7, 0.7, 0.7 }, { 1, 0.82, 0 }, { 1, 0.6, 0.2 }, { 1, 0.33, 0.33 },
    { 0.3, 1, 0.5 }

-- "3h 20m" until the next 00:00 UTC (when the daily win limit starts again).
---@param now integer
---@return string
local function untilNextDay(now)
    local seconds = addon.Wallet.SECONDS_PER_DAY - (math.floor(now) % addon.Wallet.SECONDS_PER_DAY)
    return addon.Locale.Format(addon.Text["{hours}h {minutes}m"],
        { hours = math.floor(seconds / 3600), minutes = math.floor(seconds % 3600 / 60) })
end

-- Copper the daily win limit cut from wins today (the "cap" ledger entries of this UTC day).
---@param now integer
---@return integer
function Model.CutToday(now)
    local Wallet, total = addon.Wallet, 0
    local today = Wallet.DayOf(now)
    for _, entry in ipairs(Wallet.Ledger().entries) do
        if entry.k == "cap" and Wallet.DayOf(entry.t) == today then total = total - entry.a end
    end
    return total
end

-- The house games with a daily win limit, in display order, with their names.
Model.CAPPED_GAMES = { { key = "survivor", name = "Survivor" }, { key = "dash", name = "Survivor Dash" } }

-- Why the daily win limit exists and how it works, the same lines under the pool and under a stake warning.
---@param lines TooltipLine[]
local function explainLimit(lines)
    local Text, Format = addon.Text, addon.Locale.Format
    local cap = Model.MoneyWords(addon.Wallet.Cap("survivor"))
    lines[#lines + 1] = { text = Format(Text["Survivor and Survivor Dash can each add at most {cap} to your pool per day. Coin flip and slots have no limit: high risk, high reward."], { cap = cap }), color = GREY, gap = true }
    lines[#lines + 1] = { text = Text["Losses that day make room again. Above the limit you can keep playing, but a win pays nothing more; the leaderboards still show the real result."], color = GREY }
    lines[#lines + 1] = { text = Text["A stake of 0 is free play: nothing is won, lost or stored."], color = GREY }
end

-- The pool's hover: the balance and where it comes from, then the daily win limit in detail.
---@param myName string|nil
---@param now integer
---@return string title
---@return TooltipLine[] lines
function Model.PoolTooltip(myName, now)
    local Text, Format, Wallet = addon.Text, addon.Locale.Format, addon.Wallet
    local breakdown = Wallet.Breakdown(myName)
    local lines = {}
    local function add(label, copper, color)
        local sign = copper < 0 and "-" or ""
        lines[#lines + 1] = { text = label .. ": " .. sign .. Model.MoneyWords(copper), color = color or WHITE }
    end
    add(Text["Starting grant"], breakdown.grant)
    add(Text["House games (coin flip, slots, Survivor)"], breakdown.casino)
    add(Text["Earned (catches, guild boards, arena)"], breakdown.earned)
    add(Text["Spent (care, shop, wagers, daily limit)"], -breakdown.spent)
    if breakdown.pending > 0 then add(Text["Survivor stake in play"], -breakdown.pending, ORANGE) end
    lines[#lines + 1] = { text = Text["Daily win limit"], color = GOLD, gap = true }
    for _, game in ipairs(Model.CAPPED_GAMES) do
        local remaining, cap = Wallet.WinRemaining(now, game.key), Wallet.Cap(game.key)
        lines[#lines + 1] = { text = Format(Text["{game}: {won}/{cap}"], { game = Text[game.name],
            won = addon.Games.Coins(math.max(0, cap - remaining)), cap = addon.Games.Coins(cap) }), color = remaining > 0 and GREEN or ORANGE }
    end
    local cut = Model.CutToday(now)
    if cut > 0 then
        lines[#lines + 1] = { text = Format(Text["Not paid today (above the limit): {gold}"], { gold = Model.MoneyWords(cut) }), color = ORANGE }
    end
    lines[#lines + 1] = { text = Format(Text["Starts again in {time} (00:00 UTC)."], { time = untilNextDay(now) }), color = GREY }
    explainLimit(lines)
    lines[#lines + 1] = { text = Text["Click for the wallet history."], color = GREY, gap = true }
    return Format(Text["Money pool: {gold}"], { gold = (breakdown.balance < 0 and "-" or "") .. Model.MoneyWords(breakdown.balance) }), lines
end

---@class StakeWarning
---@field level "error"|"warning"|"note"
---@field title string
---@field lines TooltipLine[]

-- What a stake would mean before it is played: free play, more than the pool, or a win the daily limit would cut.
-- gameKey "coin"|"slots"|"survivor"|"dash" (coin and slots have no limit, so only free play and the pool); pct: the Survivor (or Survivor Dash) target's payout percent (smallest and largest the same, endless:
-- pass the first and the top percent). nil when there is nothing to say or the stake is not a valid amount.
---@param gameKey string
---@param stake integer|nil copper
---@param myName string|nil
---@param now integer
---@param smallestPct? integer survivor only
---@param largestPct? integer survivor only
---@return StakeWarning|nil
function Model.StakeWarning(gameKey, stake, myName, now, smallestPct, largestPct)
    local Text, Format, Wallet = addon.Text, addon.Locale.Format, addon.Wallet
    if type(stake) ~= "number" or stake < 0 or stake > addon.Games.MAXIMUM_STAKE then return nil end
    if stake == 0 then
        return { level = "note", title = Text["Free play"], lines = { { text = Text["A stake of 0 is free play: nothing is won, lost or stored."], color = GREY } } }
    end
    local balance = Wallet.Balance(myName)
    if stake > balance then
        return { level = "error", title = Text["More than your pool"], lines = {
            { text = Format(Text["Your pool holds {gold}; a stake cannot be more."], { gold = (balance < 0 and "-" or "") .. Model.MoneyWords(balance) }), color = WHITE } } }
    end
    if not Wallet.HasCap(gameKey) then return nil end
    local smallest = addon.Survivor.WinNet(stake, smallestPct or 105)
    local largest = addon.Survivor.WinNet(stake, largestPct or smallestPct or 105)
    local remaining = Wallet.WinRemaining(now, gameKey)
    local left = Model.MoneyWords(remaining)
    local warning
    if remaining <= 0 then
        warning = { level = "warning", title = Text["Daily win limit reached"], lines = {
            { text = Text["A win pays nothing more today, but a loss still costs the stake."], color = ORANGE } } }
    elseif smallest > remaining then
        warning = { level = "warning", title = Text["This win would be cut"], lines = {
            { text = Format(Text["Even the smallest win ({gold}) is more than the {left} left today: only {left} would be paid."],
                { gold = Model.MoneyWords(smallest), left = left }), color = ORANGE } } }
    elseif largest > remaining then
        warning = { level = "note", title = Text["Big wins would be cut"], lines = {
            { text = Format(Text["Wins up to {left} are paid in full today; anything above is not paid."], { left = left }), color = WHITE } } }
    else
        return nil
    end
    local cap = Wallet.Cap(gameKey)
    warning.lines[#warning.lines + 1] = { text = Format(Text["Won today: {won}/{cap}"],
        { won = addon.Games.Coins(math.max(0, cap - remaining)), cap = addon.Games.Coins(cap) }), color = WHITE }
    explainLimit(warning.lines)
    return warning
end

---@class FlipFeedRow
---@field name string escaped
---@field nameRaw string
---@field net integer signed net copper of the play
---@field t integer server time of the play
---@field mine boolean
---@field item boolean an item was used in the play

-- The newest plays of one game (default "coin") by every player, merged (newest first; same second: by name).
-- Default limit 15.
---@param records table<string, GameRecord>
---@param myName string|nil
---@param limit? integer
---@param gameKey? GameKey
---@return FlipFeedRow[]
function Model.BuildFlipFeedRows(records, myName, limit, gameKey)
    local rows = {}
    for playerName, gameRecord in pairs(records or {}) do
        local section = addon.Games.Section(gameRecord, gameKey)
        for _, entry in ipairs(section and section.recent or {}) do
            rows[#rows + 1] = { name = escape(playerName), nameRaw = playerName, net = addon.Games.EntryNet(entry),
                t = entry.t, mine = playerName == myName, item = entry.it == 1 }
        end
    end
    table.sort(rows, function(left, right)
        if left.t ~= right.t then return left.t > right.t end
        if left.nameRaw ~= right.nameRaw then return left.nameRaw < right.nameRaw end
        return left.net > right.net
    end)
    for index = #rows, (limit or 15) + 1, -1 do rows[index] = nil end
    return rows
end

------------------------------------------------------------------ AZEcaught

---@class CompanionRow
---@field rank integer
---@field name string escaped owner
---@field nameRaw string
---@field companion string escaped shown name (the nickname, else the NPC name)
---@field species string escaped NPC name (from the NPC id in my collection first)
---@field nicknamed boolean
---@field npc integer
---@field disp integer
---@field lvl integer
---@field cls string
---@field hearts integer
---@field level integer ranking value (NPC level + rarity bonus + hearts)
---@field hunger integer
---@field thirst integer
---@field affection integer
---@field energy integer
---@field asleep boolean
---@field fedStreak integer
---@field mine boolean

-- The guild's current companions as a leaderboard: by companion level, then owner name. My own row is built from
-- my live state (fresher than my published record). Names come from peers and are escaped.
---@param records table<string, GameRecord>
---@param myName string|nil
---@return CompanionRow[]
function Model.BuildCompanionRows(records, myName)
    local AzeCaught = addon.AzeCaught
    local rows = {}
    local function add(ownerName, companion)
        rows[#rows + 1] = { name = escape(ownerName), nameRaw = ownerName, companion = escape(AzeCaught.ShownName(companion)),
            species = escape(AzeCaught.SpeciesName(companion)), nicknamed = AzeCaught.HasNickname(companion), npc = companion.npc,
            disp = companion.disp, lvl = companion.lvl, cls = companion.cls, hearts = companion.h,
            level = AzeCaught.CompanionLevel({ lvl = companion.lvl, cls = companion.cls, hearts = companion.h }),
            hunger = companion.hu, thirst = companion.th, affection = companion.af, energy = companion.en,
            asleep = companion.sl == true, fedStreak = companion.fs or 0, mine = ownerName == myName }
    end
    for ownerName, gameRecord in pairs(records or {}) do
        local section = type(gameRecord) == "table" and gameRecord.caught
        if ownerName ~= myName and type(section) == "table" and type(section.c) == "table" then add(ownerName, section.c) end
    end
    if myName and AzeCaught.Active() then add(myName, AzeCaught.BuildSection().c) end
    table.sort(rows, function(left, right)
        if left.level ~= right.level then return left.level > right.level end
        return left.nameRaw < right.nameRaw
    end)
    for index, row in ipairs(rows) do row.rank = index end
    return rows
end

---@class CollectionRow
---@field npc integer
---@field name string escaped
---@field lvl integer
---@field cls string
---@field disp integer
---@field caught integer
---@field active boolean
---@field seen integer
---@field nameKey string lower-case name (sorting)
---@field history table AzeCaught.History
---@field uid? string roster rows: the companion's id
---@field species? string roster rows: the species name, escaped (the name may be a nickname)
---@field nicknamed? boolean roster rows: the name is a nickname
---@field caughtAt? integer roster rows: server time of the catch
---@field caughtMap? integer roster rows: uiMapID of the catch

-- My collection: the active companion first, then caught NPCs, then only-found ones; each group by name.
---@param collection table<integer, CollectionEntry>
---@param activeNpc integer|nil
---@return CollectionRow[]
function Model.BuildCollectionRows(collection, activeNpc)
    local rows = {}
    for npcID, entry in pairs(collection or {}) do
        rows[#rows + 1] = { npc = npcID, name = escape(entry.n), nameKey = (entry.n or ""):lower(), lvl = entry.lvl, cls = entry.cls,
            disp = entry.disp, caught = entry.caught, active = npcID == activeNpc, seen = entry.seen,
            history = addon.AzeCaught.History(entry) }
    end
    table.sort(rows, function(left, right)
        if left.active ~= right.active then return left.active end
        if (left.caught > 0) ~= (right.caught > 0) then return left.caught > 0 end
        if left.nameKey ~= right.nameKey then return left.nameKey < right.nameKey end
        return left.npc < right.npc
    end)
    return rows
end


-- My roster as collection rows: one row per companion (uid), the active one first, then by name and catch order.
---@param roster CompanionState[] AzeCaught.Roster()
---@param collection table<integer, CollectionEntry>
---@return CollectionRow[]
function Model.BuildRosterRows(roster, collection)
    local rows = {}
    for _, companion in ipairs(roster or {}) do
        local entry = collection and collection[companion.npc]
        if entry then
            local progress = type(companion.ar) == "table" and companion.ar or { xp = 0 }
            local shown = addon.AzeCaught.ShownName(companion)
            local caughtAt, caughtMap = addon.AzeCaught.CatchOrigin(companion)
            rows[#rows + 1] = { uid = companion.uid, npc = companion.npc, name = escape(shown), nameKey = shown:lower(),
                species = escape(entry.n), nicknamed = addon.AzeCaught.HasNickname(companion), caughtAt = caughtAt, caughtMap = caughtMap,
                lvl = entry.lvl, cls = entry.cls, caught = 1, active = addon.AzeCaught.IsActive(companion.uid), seen = entry.seen,
                disp = addon.Utility.SafeInteger(companion.disp, 1, addon.AzeCaught.MAXIMUM_ID) or entry.disp,
                hearts = companion.hearts or 0, tlevel = addon.AzeCaught.CompanionLevel(companion), arenaLevel = addon.Arena.Level(progress.xp or 0),
                duelLevel = addon.Arena.DuelLevel(addon.Arena.Fighter(companion)), history = addon.AzeCaught.History(entry) }
        end
    end
    return rows
end
-- The collection's two sections: caught (the active companion first, then by name) and seen (every
-- found NPC with its highest level, highest first).
---@param collection table<integer, CollectionEntry>
---@param activeNpc integer|nil
---@return { caught: CollectionRow[], seen: CollectionRow[], caughtCount: integer }
function Model.BuildCollectionSections(collection, activeNpc)
    local all = Model.BuildCollectionRows(collection, activeNpc)
    local caught, seen, caughtCount = {}, {}, 0
    for _, row in ipairs(all) do
        if row.caught > 0 then caught[#caught + 1] = row; caughtCount = caughtCount + row.caught end
        seen[#seen + 1] = row
    end
    table.sort(seen, function(left, right)
        if left.lvl ~= right.lvl then return left.lvl > right.lvl end
        if left.nameKey ~= right.nameKey then return left.nameKey < right.nameKey end
        return left.npc < right.npc
    end)
    return { caught = caught, seen = seen, caughtCount = caughtCount }
end

-- A short age for a badge ("now", "5m", "3h", "2d"); nil when unknown.
---@param timestamp integer|nil
---@param now integer
---@return string|nil
function Model.ShortAge(timestamp, now)
    if type(timestamp) ~= "number" then return nil end
    local Text, Format = addon.Text, addon.Locale.Format
    local seconds = math.max(0, now - timestamp)
    if seconds < 90 then return Text["now"] end
    if seconds < 5400 then return Format(Text["{n}m"], { n = math.floor(seconds / 60) }) end
    if seconds < 129600 then return Format(Text["{n}h"], { n = math.floor(seconds / 3600) }) end
    return Format(Text["{n}d"], { n = math.floor(seconds / 86400) })
end

-- A count in at most four characters for a fixed number column: "12", "-12", "1.2k", "12k", "1.2M"; "0" when unknown.
---@param value any
---@return string
function Model.CompactCount(value)
    value = tonumber(value)
    if not value or value ~= value then return "0" end
    local sign, size = value < 0 and "-" or "", math.floor(math.abs(value) + 0.5)
    local function scaled(divisor, unit)
        local amount = size / divisor
        if amount < 10 then
            local text = ("%.1f"):format(math.floor(amount * 10) / 10):gsub("%.0$", "")
            return sign .. text .. unit
        end
        return sign .. math.floor(amount) .. unit
    end
    if size == 0 then return "0" end
    if size < 1000 then return sign .. size end
    if size < 1000000 then return scaled(1000, "k") end
    return scaled(1000000, "M")
end

-- "Caught <date> in <zone>" for one of my companions. `mapName` is the client's name of its uiMapID (nil when not
-- recorded or unknown); `formatDate` turns server time into a date (the client's date(); nil in the offline tests).
---@param at integer|nil server time of the catch
---@param mapName string|nil
---@param formatDate fun(format: string, time: integer): string|nil
---@return string
function Model.CatchOriginText(at, mapName, formatDate)
    local Text, Format = addon.Text, addon.Locale.Format
    if type(at) ~= "number" then return Text["Caught: before this was recorded"] end
    local day = formatDate and formatDate(Text["%Y-%m-%d"], at) or tostring(at)
    if type(mapName) ~= "string" or mapName == "" then return Format(Text["Caught {date}"], { date = day }) end
    return Format(Text["Caught {date} in {zone}"], { date = day, zone = escape(mapName) })
end

-- The history as icon badges: key, the number to count up to (nil: text only), the badge text, whether it is "empty"
-- (shown dimmed).
---@param history table AzeCaught.History
---@param now integer server time
---@return { key: string, value: integer|nil, text: string, empty: boolean }[]
function Model.HistoryBadges(history, now)
    return {
        { key = "seen", value = history.seen, text = tostring(history.seen), empty = false },
        { key = "kills", value = history.kills, text = tostring(history.kills), empty = history.kills == 0 },
        { key = "caught", value = history.caught, text = history.caught .. "/" .. history.throws, empty = history.caught == 0 },
        { key = "last", text = Model.ShortAge(history.last, now) or "?", empty = false },
    }
end

-- Last week's best companion owner (the weekly winner line), or nil.
---@param records table<string, GameRecord>
---@param previousPeriodKey string
---@param myName string|nil
---@return { name: string, peak: integer }|nil
function Model.CompanionWinner(records, previousPeriodKey, myName)
    local first = addon.AzeCaught.WeekRanking(records, previousPeriodKey, myName)[1]
    if not first then return nil end
    return { name = escape(first.name), peak = first.peak }
end

------------------------------------------------------------------ AZEcaught: NPC info (hover overlay)

---@param classification string|nil
---@return string
function Model.RarityText(classification)
    local Text = addon.Text
    if classification == "elite" then return Text["Elite"] end
    if classification == "rare" then return Text["Rare"] end
    if classification == "rareelite" then return Text["Rare elite"] end
    if classification == "worldboss" then return Text["Boss"] end
    return Text["Normal"]
end

-- "1h 30m" / "2h" / "45m" / "-" (never)
---@param seconds number|nil
---@return string
function Model.Duration(seconds)
    local Text, Format = addon.Text, addon.Locale.Format
    if not seconds or seconds == math.huge then return "-" end
    local minutes = math.max(0, math.floor(seconds / 60 + 0.5))
    if minutes >= 60 and minutes % 60 == 0 then return Format(Text["{h}h"], { h = minutes / 60 }) end
    if minutes >= 60 then return Format(Text["{h}h {m}m"], { h = math.floor(minutes / 60), m = minutes % 60 }) end
    return Format(Text["{m}m"], { m = minutes })
end

-- The text for a refusal every game shares (the saved data is read-only, the pool is too small), or nil for any other
-- refusal: the caller words its own ones. Literal Text[...] keys, so the locale test sees them.
---@param refusal string|nil
---@param myName string|nil whose pool balance the "funds" text shows
---@return string|nil
function Model.CommonRefusalText(refusal, myName)
    local Text, Format = addon.Text, addon.Locale.Format
    if refusal == "readonly" then return Text["Saved data is read-only in this session."] end
    if refusal == "run" then
        local pending = addon.Store.Character().dashPending
        if type(pending) == "table" and pending.name == myName then return Text["Finish your Survivor Dash run first."] end
        return Text["Finish your Survivor run first."]
    end
    if refusal == "funds" then
        return Format(Text["Not enough money in the pool ({gold})."], { gold = Model.MoneyWords(addon.Wallet.Balance(myName)) })
    end
    return nil
end

---@param powerType integer|nil
---@return string
local function powerName(powerType)
    local Text = addon.Text
    if powerType == 0 then return Text["Mana"] end
    if powerType == 1 then return Text["Rage"] end
    if powerType == 2 then return Text["Focus"] end
    if powerType == 3 then return Text["Energy"] end
    return Text["other"]
end

-- what a trait does, for the overlay
---@param trait string
---@return string
function Model.TraitText(trait)
    local Text, Format = addon.Text, addon.Locale.Format
    if trait == "beast" then return Text["Beast: hungrier, wants more petting"] end
    if trait == "dragonkin" then return Text["Dragonkin: hungrier, stays awake longer"] end
    if trait == "demon" then return Text["Demon: hungrier, needs little petting, stays awake longer"] end
    if trait == "elemental" then return Text["Elemental: eats rarely, thirstier"] end
    if trait == "giant" then return Text["Giant: eats and drinks a lot"] end
    if trait == "undead" then return Text["Undead: never thirsty, eats rarely, sleeps little"] end
    if trait == "critter" then return Text["Critter: wants a lot of petting"] end
    if trait == "mechanical" then return Text["Mechanical: never thirsty, eats rarely, sleeps little"] end
    if trait == "aberration" then return Text["Aberration: needs less petting"] end
    if trait == "mana" then return Text["Mana: needs less petting"] end
    if trait == "rage" then return Text["Rage: gets cranky sooner"] end
    if trait == "focus" then return Text["Focus: tires a little faster"] end
    if trait == "energy" then return Text["Energy: tires faster"] end
    return Format(Text["{rarity}: gets needy sooner"], { rarity = Model.RarityText(trait) })   -- elite, rare, rare elite, boss
end

---@class NpcInfoFact
---@field label string
---@field value string

---@class NpcInfoNeed
---@field need string hunger|thirst|affection|energy
---@field label string
---@field text string "every 1h 30m" / "never"
---@field trend "more"|"less"|"normal"|"never" compared with the base schedule

---@class NpcInfo
---@field title string escaped name
---@field rarityColor string hex
---@field subtitle string "Level 36 · Elite · Beast (Wolf)"
---@field facts NpcInfoFact[] only the values the game told
---@field hiddenCount integer values the game did not tell (type, health, power, gender)
---@field needs NpcInfoNeed[]
---@field thresholds string
---@field traits string[]
---@field history table AzeCaught.History
---@field combat { key: string, label: string, value: string, fill: number, over: boolean }[] attack, defense, speed

local RARITY_COLOR = { normal = "ffffff", elite = "ffd100", rare = "c0c0c0", rareelite = "a335ee", worldboss = "ff8000" }
local NEED_BASE = { hunger = "FOOD_INTERVAL", thirst = "WATER_INTERVAL", affection = "PET_INTERVAL", energy = "AWAKE_INTERVAL" }

-- "male" / "female" for UnitSex 2 / 3, else nil.
---@param sex any
---@return string|nil
function Model.GenderText(sex)
    return sex == 2 and addon.Text["male"] or sex == 3 and addon.Text["female"] or nil
end

-- Everything known about a found NPC, grouped for the hover panel. Unknown values
-- are not listed one by one, only counted. Peer/client text is escaped.
---@param npcID integer
---@param entry CollectionEntry
---@return NpcInfo
function Model.BuildNpcInfo(npcID, entry)
    local Text, Format = addon.Text, addon.Locale.Format
    local AzeCaught = addon.AzeCaught
    local stats = type(entry.st) == "table" and entry.st or {}
    local npcView = { title = escape(entry.n), rarityColor = RARITY_COLOR[entry.cls] or "ffffff", facts = {}, hiddenCount = 0,
        needs = {}, traits = {}, history = AzeCaught.History(entry) }
    local subtitle = { Format(Text["Level {n}"], { n = entry.lvl or 0 }) }
    if entry.cls ~= "normal" then subtitle[#subtitle + 1] = Model.RarityText(entry.cls) end   -- "Normal" says nothing
    if stats.typeName then
        subtitle[#subtitle + 1] = escape(stats.typeName) .. (stats.family and (" (" .. escape(stats.family) .. ")") or "")
    else
        npcView.hiddenCount = npcView.hiddenCount + 1
    end
    npcView.subtitle = table.concat(subtitle, " · ")
    local function fact(label, value)
        if value then npcView.facts[#npcView.facts + 1] = { label = label, value = value } else npcView.hiddenCount = npcView.hiddenCount + 1 end
    end
    fact(Text["Health"], stats.hp and tostring(stats.hp) or nil)
    fact(Text["Power"], stats.power ~= nil and (powerName(stats.power) .. (stats.powerMax and (" " .. stats.powerMax) or "")) or nil)
    fact(Text["Gender"], Model.GenderText(stats.sex))
    local profile = AzeCaught.Profile(entry)
    local labels = { thirst = Text["Water"], hunger = Text["Food"], affection = Text["Petting"], energy = Text["Sleep"] }
    for _, need in ipairs({ "thirst", "hunger", "affection", "energy" }) do
        local interval, base = profile.intervals[need], AzeCaught[NEED_BASE[need]]
        local trend = not interval and "never" or interval < base * 0.99 and "more" or interval > base * 1.01 and "less" or "normal"
        local text
        if not interval then text = Text["never"]
        elseif need == "energy" then
            text = Format(Text["{sleep} every {awake}"], { sleep = Model.Duration(AzeCaught.SLEEP_DURATION), awake = Model.Duration(interval) })
        else text = Format(Text["every {time}"], { time = Model.Duration(interval) }) end
        npcView.needs[#npcView.needs + 1] = { need = need, label = labels[need], text = text, trend = trend,
            minutes = interval and math.floor(interval / 60 + 0.5) or nil }
    end
    npcView.thresholds = Format(Text["Needy below {ok}%, critical below {critical}%"], { ok = profile.ok, critical = profile.critical })
    for _, trait in ipairs(profile.traits) do npcView.traits[#npcView.traits + 1] = Model.TraitText(trait) end
    -- calculated, so always known; fill = share of a full bar (capped), over = stronger than full
    local combat, scale = AzeCaught.CombatStats(npcID, entry), AzeCaught.CombatScale()
    npcView.combat = {}
    for _, stat in ipairs({ { "attack", Text["Attack"] }, { "defense", Text["Defense"] }, { "speed", Text["Speed"] } }) do
        local value = combat[stat[1]]
        npcView.combat[#npcView.combat + 1] = { key = stat[1], label = stat[2], value = tostring(value),
            fill = math.min(1, value / scale), over = value > scale }
    end
    -- the duel level it would have as an untrained caught companion at arena level 1 (its fighter atk/def are these)
    npcView.duelLevel = addon.Arena.DuelLevel({ atk = combat.attack, def = combat.defense })
    return npcView
end

------------------------------------------------------------------ the pet view (minimal window)

Model.PET_VIEW_DEFAULTS = { startMode = "minimal", opacity = 1, scale = 1, locked = false, hideInCombat = true, layout = "carousel",
    neverClose = false }
Model.PET_VIEW_LAYOUTS = { "carousel", "circles" }   -- one circle with previous/next, or one circle per active companion
Model.PET_VIEW_LIMITS = { opacity = { 0.2, 1 }, scale = { 0.5, 2 } }
Model.PET_VIEW_GAUGES = { "feed", "water", "pet", "sleep" }
Model.GAUGE_NEED = { feed = "hunger", water = "thirst", pet = "affection", sleep = "energy" }
Model.GAUGE_ZONE_COLOR = { ok = { 0.3, 0.85, 0.35 }, needy = { 1, 0.75, 0.15 }, critical = { 1, 0.25, 0.2 }, empty = { 0.6, 0.1, 0.1 },
    never = { 0.45, 0.45, 0.45 } }

---@param value any
---@return boolean
local function isNumber(value) return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge end

---@param value any
---@param limits number[]
---@param default number
---@return number
local function clampOr(value, limits, default)
    if not isNumber(value) then return default end
    return math.max(limits[1], math.min(limits[2], value))
end

-- The pet view's options from db.ui.petView, with defaults for missing or broken values (the saved table is not changed).
---@param raw any
---@return { startMode: "minimal"|"full", opacity: number, scale: number, locked: boolean, hideInCombat: boolean, open: boolean, mode: "minimal"|"full", left: number|nil, top: number|nil }
function Model.PetViewSettings(raw)
    raw = type(raw) == "table" and raw or {}
    local defaults, limits = Model.PET_VIEW_DEFAULTS, Model.PET_VIEW_LIMITS
    local function mode(value, default) return (value == "minimal" or value == "full") and value or default end
    local function flag(value, default) if type(value) == "boolean" then return value end return default end
    local startMode = mode(raw.startMode, defaults.startMode)
    return {
        startMode = startMode,
        mode = mode(raw.mode, startMode),
        opacity = clampOr(raw.opacity, limits.opacity, defaults.opacity),
        scale = clampOr(raw.scale, limits.scale, defaults.scale),
        locked = flag(raw.locked, defaults.locked),
        hideInCombat = flag(raw.hideInCombat, defaults.hideInCombat),
        neverClose = flag(raw.neverClose, defaults.neverClose),
        open = raw.open == true,
        left = isNumber(raw.left) and raw.left or nil,
        top = isNumber(raw.top) and raw.top or nil,
        layout = (raw.layout == "carousel" or raw.layout == "circles") and raw.layout or defaults.layout,
        circles = Model.CleanCirclePositions(raw.circles),
    }
end

-- The saved positions of the extra circles ("one circle each"): uid -> { left, top }; anything else is dropped.
---@param raw any
---@return table<string, { left: number, top: number }>
function Model.CleanCirclePositions(raw)
    local clean, count = {}, 0
    for uid, position in pairs(type(raw) == "table" and raw or {}) do
        if type(uid) == "string" and uid:match("^u%d+$") and type(position) == "table" and isNumber(position.left)
            and isNumber(position.top) and count < addon.AzeCaught.ROSTER_LIMIT then
            clean[uid], count = { left = position.left, top = position.top }, count + 1
        end
    end
    return clean
end

-- Where a newly shown circle goes: right of `previous` (its left, top, width, height in UIParent units) with `gap`,
-- wrapping down to the next row at the screen's right edge, and kept on the screen.
---@param previous { left: number, top: number, width: number, height: number }
---@param gap number
---@param screenWidth number
---@param screenHeight number
---@return number left, number top
function Model.NextCirclePosition(previous, gap, screenWidth, screenHeight)
    local left, top = previous.left + previous.width + gap, previous.top
    if left + previous.width > screenWidth then left, top = 0, previous.top - previous.height - gap end
    if top - previous.height < 0 then top = screenHeight end
    return Model.KeepOnScreen(left, top, previous.width, previous.height, screenWidth, screenHeight)
end

---@class CarouselPage
---@field uid string
---@field name string escaped
---@field shown boolean
---@field alert string|nil the need of this (not shown) companion that is critical or empty

---@class CarouselState
---@field count integer active companions
---@field index integer the shown one's place (0 when none)
---@field pages CarouselPage[] in activation order
---@field alerts CarouselPage[] the pages with an alert (never the shown one)

-- The carousels of both views: the active companions in activation order, which one is shown, and which of the
-- others needs care now (a critical or empty need).
---@param list CompanionState[] AzeCaught.ActiveList()
---@param shownUid string|nil
---@return CarouselState
function Model.CarouselState(list, shownUid)
    local AzeCaught = addon.AzeCaught
    local state = { count = #list, index = 0, pages = {}, alerts = {} }
    for index, companion in ipairs(list) do
        local page = { uid = companion.uid, name = escape(AzeCaught.ShownName(companion)), shown = companion.uid == shownUid }
        if page.shown then
            state.index = index
        else
            for _, need in ipairs(AzeCaught.NEEDS) do
                local zone = AzeCaught.ZoneOf(companion, need)
                if not page.alert and (zone == "critical" or zone == "empty") then page.alert = need end
            end
            if page.alert then state.alerts[#state.alerts + 1] = page end
        end
        state.pages[index] = page
    end
    return state
end

-- The share of a gauge's ring for a need value of 0..100: 0..1, broken values show none.
---@param value any
---@return number
function Model.GaugeShare(value)
    if not isNumber(value) then return 0 end
    return math.max(0, math.min(100, value)) / 100
end

-- The arc cell for `share` (0..1) out of `cells` drawn arcs (cell n = n/cells of the ring); nil when nothing shows.
-- Rounded to the nearest cell, so a sliver above 0 still shows one cell and almost-full shows the whole ring.
---@param share number
---@param cells integer
---@return integer|nil
function Model.RingArc(share, cells)
    local value = Model.GaugeShare((tonumber(share) or 0) * 100)
    if value <= 0 then return nil end
    return math.max(1, math.min(cells, math.floor(value * cells + 0.5)))
end

-- Texture coordinates (left, right, top, bottom) of arc cell `cell` (1-based, row by row) in a `columns` x `columns` grid.
---@param cell integer
---@param columns integer
---@return number left, number right, number top, number bottom
function Model.ArcTexCoord(cell, columns)
    local index = cell - 1
    local column, row = index % columns, math.floor(index / columns)
    return column / columns, (column + 1) / columns, row / columns, (row + 1) / columns
end

-- Animations an idle companion may play on its own (AnimationData ids: roar, dance, laugh, wave, cheer, bow, talk,
-- exclamation, question, flex, point, eat, unarmed and one-handed attack, special attack). A model plays only those
-- it has (HasAnimation); creatures mostly have roar and the attacks.
Model.IDLE_EMOTES = { 74, 69, 70, 67, 68, 66, 60, 64, 65, 82, 84, 61, 16, 17, 57 }
Model.IDLE_EMOTE_DELAY = { 90, 240 }   -- seconds between two of them, at random

-- Seconds until the next idle emote.
---@param random fun(low: integer, high: integer): integer
---@return integer
function Model.IdleEmoteDelay(random)
    return random(Model.IDLE_EMOTE_DELAY[1], Model.IDLE_EMOTE_DELAY[2])
end

-- The idle emotes in a random order (Fisher-Yates; the list itself stays as it is).
---@param random fun(low: integer, high: integer): integer
---@return integer[]
function Model.ShuffledIdleEmotes(random)
    local order = {}
    for index, animationID in ipairs(Model.IDLE_EMOTES) do order[index] = animationID end
    for index = #order, 2, -1 do
        local other = random(1, index)
        order[index], order[other] = order[other], order[index]
    end
    return order
end

-- The colour of a gauge: its need's zone, grey when the companion never has this need.
---@param zone string|nil
---@return number[]
function Model.GaugeColor(zone)
    return Model.GAUGE_ZONE_COLOR[zone] or Model.GAUGE_ZONE_COLOR.never
end

---@class HealthView
---@field pct number 0..100
---@field share number 0..1
---@field state WoundState
---@field shown boolean false at full health (no bar anywhere then)
---@field color number[]
---@field valueText string "64%"
---@field stateText string "+25%/h", "paused: a need is low", "fainted: needs healing" or "" at full health
---@field line string the tooltip line: "Health 64% · +25%/h"

Model.FAINTED_BADGE = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:12:12|t"   -- before a fainted companion's name
Model.BOX_BADGE = "|TInterface\\Icons\\INV_Box_01:12:12:0:0:64:64:5:59:5:59|t"   -- before a companion in the box (Caught list)
-- health is always green, whatever the share; only a fainted companion turns grey
Model.HEALTH_COLOR = { good = { 0.3, 0.85, 0.3 }, fainted = { 0.5, 0.5, 0.5 } }

-- The health of a companion for every view that shows it (bars, ring, rows, tooltip): its share, state, colour and texts.
---@param companion table|nil
---@param now? number the active clock (default: AzeCaught's)
---@return HealthView
function Model.HealthView(companion, now)
    local Wounds, Text, Format = addon.Wounds, addon.Text, addon.Locale.Format
    local pct = Wounds.Pct(companion, now)
    local state = Wounds.State(companion, now)
    local color = state == "fainted" and Model.HEALTH_COLOR.fainted or Model.HEALTH_COLOR.good
    local shown = math.floor(pct + 0.5)
    if pct > 0 and shown < 1 then shown = 1 elseif pct < Wounds.FULL and shown >= Wounds.FULL then shown = Wounds.FULL - 1 end
    local valueText = shown .. "%"
    local stateText = ""
    if state == "recovering" then stateText = Format(Text["+{n}%/h"], { n = Wounds.RegenPerHour() })
    elseif state == "paused" then stateText = Text["paused: a need is low"]
    elseif state == "fainted" then stateText = Text["fainted: needs healing"] end
    local line = state == "fainted" and Text["Fainted: heal it at an innkeeper"]
        or Format(Text["Health {value}"], { value = valueText }) .. (stateText ~= "" and (" · " .. stateText) or "")
    return { pct = pct, share = pct / 100, state = state, shown = state ~= "full", color = color, valueText = valueText,
        stateText = stateText, line = line }
end

-- One piece of a bar drawn as text: a `width` x `height` block in `color` (r, g, b 0-255); "" when narrower than 1.
---@param width integer
---@param height integer
---@param color integer[]
---@return string
function Model.BarPiece(width, height, color)
    if width < 1 then return "" end
    return ("|TInterface\\Buttons\\WHITE8X8:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(height, width, color[1], color[2], color[3])
end

-- A health bar as text (the coloured fill and the dark rest), for tooltips and font strings.
---@param view HealthView
---@param width? number default 120
---@param height? number default 6
---@return string
function Model.HealthBarMarkup(view, width, height)
    width, height = width or 120, height or 6
    local filled = math.floor(width * math.max(0, math.min(1, view.share)) + 0.5)
    local color = { math.floor(view.color[1] * 255 + 0.5), math.floor(view.color[2] * 255 + 0.5), math.floor(view.color[3] * 255 + 0.5) }
    return Model.BarPiece(filled, height, color) .. Model.BarPiece(width - filled, height, { 40, 40, 40 })
end

-- How much wider than the pet circle the health ring is (RingArcsThin: about 4 px thick at this size, outside the
-- portrait's 2 px outline).
Model.PET_HEALTH_RING_EXTRA = 17

-- Where everything of the pet view sits, as offsets from the frame's top-left corner (x right, y down is negative).
-- The pet is the circle in the middle; the four gauges sit around its lower half (left, lower left, lower right,
-- right); the switch icon is in the top-left corner and the heart in the top-right one.
---@param petSize number diameter of the pet circle
---@param gaugeSize number diameter of a gauge
---@param cornerSize number size of the switch icon and the heart
---@return { width: number, height: number, pet: { x: number, y: number }, gauges: table<string, { x: number, y: number }>, switch: { x: number, y: number }, heart: { x: number, y: number }, healthRing: { x: number, y: number, size: number } }
function Model.PetViewLayout(petSize, gaugeSize, cornerSize)
    -- the health ring sits between the portrait's gold outline and the gauges
    local ringSize = petSize + Model.PET_HEALTH_RING_EXTRA
    local orbit = ringSize / 2 + gaugeSize / 2 + 2
    local angles = { feed = 270, water = 215, pet = 145, sleep = 90 }   -- degrees clockwise from 12 o'clock
    local margin = 2
    local half = math.max(orbit + gaugeSize / 2, petSize / 2) + margin
    local width = half * 2
    -- the training button sits at 6 o'clock on the same orbit (between water and pet)
    local below = math.max(orbit * math.cos(math.rad(180 - 145)) + gaugeSize / 2, orbit + cornerSize / 2) + margin
    local above = math.max(petSize / 2, cornerSize) + margin + cornerSize / 2
    local height = above + below
    local centerX, centerY = width / 2, -above
    local layout = { width = width, height = height, pet = { x = centerX, y = centerY }, gauges = {} }
    for key, degrees in pairs(angles) do
        local angle = math.rad(degrees)
        layout.gauges[key] = { x = centerX + math.sin(angle) * orbit, y = centerY + math.cos(angle) * orbit }
    end
    layout.switch = { x = margin + cornerSize / 2, y = -(margin + cornerSize / 2) }
    layout.heart = { x = width - margin - cornerSize / 2, y = -(margin + cornerSize / 2) }
    layout.train = { x = centerX, y = centerY - orbit }
    -- the carousel's previous / next, in the bottom corners
    layout.previous = { x = margin + cornerSize / 2, y = -(height - margin - cornerSize / 2) }
    layout.next = { x = width - margin - cornerSize / 2, y = -(height - margin - cornerSize / 2) }
    layout.healthRing = { x = centerX, y = centerY, size = ringSize }
    return layout
end

-- A window's top-left corner moved so the window stays on the screen (all in UIParent units, y up).
---@param left number
---@param top number
---@param width number
---@param height number
---@param screenWidth number
---@param screenHeight number
---@return number left, number top
function Model.KeepOnScreen(left, top, width, height, screenWidth, screenHeight)
    if not isNumber(left) then left = (screenWidth - width) / 2 end
    if not isNumber(top) then top = (screenHeight + height) / 2 end
    left = math.max(0, math.min(screenWidth - math.min(width, screenWidth), left))
    top = math.min(screenHeight, math.max(math.min(height, screenHeight), top))
    return left, top
end

------------------------------------------------------------------ closed by the client

-- Why the client hid one of my special frames: the reason of a client panel that showed (or of the death) in the same
-- frame as the hide (GetTime does not change within one frame), else nil (Escape, the player, an earlier mark).
---@param hideTime number|nil
---@param mark table|nil { at: number, by: string }
---@return string|nil
function Model.ClientClosed(hideTime, mark)
    if type(hideTime) ~= "number" or type(mark) ~= "table" or type(mark.at) ~= "number" or type(mark.by) ~= "string" then return nil end
    if mark.at ~= hideTime then return nil end
    return mark.by
end

------------------------------------------------------------------ member builds (one viewer)

-- The "member builds" button (bottom left of the window) is for one maintainer character only. The repository is
-- public and holds no real character names, so the name is kept as a hash (djb2 of the lower-case name without realm;
-- the same hash as ProfessionShare's). Not a secret or a security boundary: the list only shows what this client
-- already received.
Model.BUILD_VIEWER_HASHES = { [3558222112] = true }

-- djb2 (mod 2^32) of `text`
---@param text string
---@return integer
function Model.NameHash(text)
    local hash = 5381
    for index = 1, #text do hash = (hash * 33 + text:byte(index)) % 4294967296 end
    return hash
end

-- Whether `playerName` ("Name" or "Name-Realm") may see the member builds button.
---@param playerName any
---@return boolean
function Model.IsBuildViewer(playerName)
    if type(playerName) ~= "string" or playerName == "" then return false end
    local shortName = (playerName:match("^([^%-]+)") or playerName):lower():match("^%s*(.-)%s*$")
    return Model.BUILD_VIEWER_HASHES[Model.NameHash(shortName)] == true
end

---@class MemberBuildRow
---@field name string escaped player name
---@field live string|nil the build tag from their last HELLO this session ("0.13.0/3"), nil when none was seen
---@field record string|nil the version their synced record carries (arena.ver: what the fight rules compare)
---@field rev integer|nil when their record last changed (server time)
---@field t integer the newest of the HELLO time and the record time (0: unknown)
---@field mismatch boolean live build and record version disagree (a stale record)

local function liveTag(value)
    if type(value) ~= "string" or value == "" or #value > 40 or not value:match("^[%w%.%-%+/_]+$") then return nil end
    return value
end

-- Every other member with a record or a HELLO this session: the live build next to the record version. Rows where the
-- two disagree come first, then the most recent. Pure.
---@param records table<string, table>|nil the stored records (Games.AllRecords without the simulated ones)
---@param versionRows table[]|nil Channel.PeerVersions rows { name, ver, t }
---@param myName string|nil
---@return MemberBuildRow[]
function Model.MemberBuilds(records, versionRows, myName)
    local byName, rows = {}, {}
    local function rowFor(playerName)
        local row = byName[playerName]
        if not row then
            row = { name = escape(playerName), t = 0, mismatch = false }
            byName[playerName] = row; rows[#rows + 1] = row
        end
        return row
    end
    for playerName, gameRecord in pairs(records or {}) do
        if type(playerName) == "string" and playerName ~= "" and playerName ~= myName and type(gameRecord) == "table" then
            local row = rowFor(playerName)
            local section = gameRecord.arena
            row.record = type(section) == "table" and addon.Arena.SanitizeVersion(section.ver) or nil
            if type(gameRecord.rev) == "number" then row.rev = gameRecord.rev; row.t = math.max(row.t, gameRecord.rev) end
        end
    end
    for _, versionRow in ipairs(versionRows or {}) do
        if type(versionRow) == "table" and type(versionRow.name) == "string" and versionRow.name ~= ""
            and versionRow.name ~= myName then
            local row = rowFor(versionRow.name)
            row.live = liveTag(versionRow.ver)
            if type(versionRow.t) == "number" then row.t = math.max(row.t, versionRow.t) end
        end
    end
    for _, row in ipairs(rows) do
        local liveVersion = row.live and row.live:match("^([^/]+)")
        row.mismatch = (liveVersion ~= nil and row.record ~= nil and liveVersion ~= row.record)
        if row.live then row.live = escape(row.live) end
    end
    table.sort(rows, function(left, right)
        if left.mismatch ~= right.mismatch then return left.mismatch end
        if left.t ~= right.t then return left.t > right.t end
        return left.name < right.name
    end)
    return rows
end

------------------------------------------------------------------ guild boards

-- The guild board each game tab shows.
Model.BOARD_OF_GAME = { coin = "coin", slots = "lever", survivor = "survivor", runner = "dash", lanes = "subway", caught = "tlevel" }

-- One board value as text: "532 m", "4:05", "7 in a row", "x20", "TLevel 31".
---@param boardID string
---@param value integer
---@return string
function Model.BoardValueText(boardID, value)
    local Text, Format = addon.Text, addon.Locale.Format
    local kind = addon.Boards.BY_ID[boardID]
    local unit = kind and kind.unit
    if unit == "meters" then return Format(Text["{meters} m"], { meters = value }) end
    if unit == "seconds" then
        return Format(Text["{minutes}:{seconds}"], { minutes = math.floor(value / 60), seconds = string.format("%02d", value % 60) })
    end
    if unit == "streak" then return Format(Text["{n} in a row"], { n = value }) end
    if unit == "multiplier" then return Format(Text["x{n}"], { n = value }) end
    return Format(Text["TLevel {level}"], { level = value })
end

-- "60 / 40 / 25 AzeCoin": the podium rewards of a period kind; with `icon` the coin icon instead of the word (on screen).
---@param kind "day"|"week"
---@param icon? boolean
---@return string
function Model.RewardList(kind, icon)
    local rewards = addon.Boards.REWARDS[kind]
    local Coins = addon.Games.Coins
    local values = { first = Coins(rewards[1]), second = Coins(rewards[2]), third = Coins(rewards[3]) }
    if icon then return addon.Locale.Format("{first} / {second} / {third}", values) .. Model.COIN_MARKUP end
    return addon.Locale.Format(addon.Text["{first} / {second} / {third} AzeCoin"], values)
end

------------------------------------------------------------------ challenges

---@class ChallengeViewRow
---@field id string
---@field name string
---@field description string
---@field kind "goal"|"best"
---@field progressText string "14 / 20" (goal) or "best 4 (#3)" (best-of)
---@field fill number 0..1, the progress bar
---@field rewardText string
---@field podiumText? string goal tasks: what the top 3 past the target get after the week
---@field done boolean a completed goal task
---@field book? DuelAbility the spellbook a book task pays this week (Challenges.BookFor)

---@param rewards integer[]
---@return string "60 / 40 / 25" with the coin icon
local function podiumText(rewards)
    local Coins = addon.Games.Coins
    return addon.Locale.Format("{first} / {second} / {third}", { first = Coins(rewards[1]), second = Coins(rewards[2]),
        third = Coins(rewards[3]) }) .. Model.COIN_MARKUP
end

---@param entry ChallengeEntry
---@return string what the task pays: one amount (goal) or the three podium amounts
local function challengeRewardText(entry)
    if entry.kind == "goal" and entry.items then
        local item = addon.Items.Get(entry.items.id)
        local text = entry.items.count .. " x |T" .. (item and item.icon or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":14:14|t"
        if entry.reward > 0 then text = Model.MoneyWords(entry.reward) .. " + " .. text end
        return text
    end
    if entry.kind == "goal" then return Model.MoneyWords(entry.reward) end
    return podiumText(entry.rewards)
end

-- This week's tasks for my panel, in their order: progress, bar fill, reward, done. A best-of task shows my best and
-- my place among the members' synced records (mine counts with the value I have now, synced or not).
---@param myName string|nil
---@param now integer
---@param records table<string, GameRecord>
---@return ChallengeViewRow[]
function Model.ChallengeRows(myName, now, records)
    local Text, Format, Challenges = addon.Text, addon.Locale.Format, addon.Challenges
    local weekKey = addon.Games.PeriodKey(now)
    local week = Challenges.Week(weekKey, now)
    local rows = {}
    for _, id in ipairs(week.tasks) do
        local entry = Challenges.BY_ID[id]
        if entry then
            local value = week.progress[id] or 0
            local row = { id = id, name = entry.name, description = entry.description, kind = entry.kind,
                rewardText = challengeRewardText(entry), done = week.done[id] == true, book = Challenges.BookFor(weekKey, id) }
            local rank = 1
            for _, other in ipairs(Challenges.Ranking(records, id, weekKey, myName)) do
                if not other.mine and other.value > value then rank = rank + 1 end
            end
            if entry.kind == "goal" then
                row.progressText = Format("{value} / {target}", { value = value, target = entry.target })
                if value >= entry.target then row.progressText = row.progressText .. Format(" (#{rank})", { rank = rank }) end
                row.fill = row.done and 1 or math.min(1, value / entry.target)
                row.podiumText = Format(Text["Past the target, the top 3 get {rewards} after the week."],
                    { rewards = podiumText(entry.rewards) })
            else
                row.progressText = value > 0 and Format(Text["best {value} (#{rank})"], { value = Challenges.ValueText(id, value), rank = rank })
                    or Text["no entry yet"]
                row.fill = value > 0 and math.max(0, (4 - math.min(rank, 4)) / 3) or 0
            end
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- Time left in the challenge week (it ends Monday 00:00 UTC): "2d 4h", under a day "2h 5m".
---@param now integer
---@return string
function Model.ChallengeTimeLeft(now)
    local Format, Text = addon.Locale.Format, addon.Text
    local WEEK = 7 * 86400
    local left = WEEK - (now - 4 * 86400) % WEEK   -- 1970-01-05 was a Monday
    local days, hours, minutes = math.floor(left / 86400), math.floor(left % 86400 / 3600), math.floor(left % 3600 / 60)
    if days > 0 then return Format(Text["{days}d {hours}h"], { days = days, hours = hours }) end
    return Format(Text["{hours}h {minutes}m"], { hours = hours, minutes = minutes })
end

---@class ChallengeStartView
---@field state "ready"|"countdown"|"running"|"done"|"grouped"|"circle"
---@field label string the button's word: "Start", the countdown digit, "Running", "Done", "Solo only"
---@field enabled boolean
---@field status string the card's status line
---@field tooltip string|nil why the button is off, in full

-- The active card's Start button and status line from the run's real state; the order matters: a run on or used beats
-- a group (the group ends a run on its own), a group beats a countdown still shown (the tracker drops it on its next
-- tick).
---@param facts { now: integer, minutes: integer, running: ChallengeRun|nil, run: ChallengeRun|nil, rank: integer|nil, grouped: boolean, countdown: integer|nil, circle: boolean }
---@return ChallengeStartView
function Model.ChallengeStartState(facts)
    local Format, Text = addon.Locale.Format, addon.Text
    local solo = Text["Leave your group to start the challenge: it counts only solo."]
    if facts.running then
        local left = math.max(0, (facts.running.endsAt or facts.now) - facts.now)
        return { state = "running", label = Text["Running"], enabled = false,
            status = Format(Text["Running: {time} left, score {score}"], { time = ("%d:%02d"):format(math.floor(left / 60), left % 60),
                score = facts.running.score or 0 }) }
    end
    if facts.run then
        return { state = "done", label = Text["Done"], enabled = false, tooltip = Text["You already ran this week's challenge."],
            status = Format(Text["Your score: {score} (#{rank}). Next run next week."], { score = facts.run.score or 0, rank = facts.rank or "-" }) }
    end
    if facts.grouped then return { state = "grouped", label = Text["Solo only"], enabled = false, tooltip = solo, status = solo } end
    local seconds = facts.countdown
    if seconds and seconds > 0 then
        return { state = "countdown", label = tostring(seconds), enabled = false,
            status = Format(Text["The run starts in {seconds}..."], { seconds = seconds }) }
    end
    local ready = Format(Text["{minutes} minutes after a 3 second countdown. Joining a group ends it."], { minutes = facts.minutes })
    if facts.circle then
        return { state = "circle", label = Text["Start"], enabled = false, tooltip = Text["Your circle attempt is already on."], status = ready }
    end
    return { state = "ready", label = Text["Start"], enabled = true, status = ready }
end

---@class CircleStartView
---@field state "ready"|"countdown"|"attempt"|"blocked"
---@field label string
---@field enabled boolean
---@field tooltip string|nil

-- The circle row's button: Start, the countdown digit, Stop while the attempt runs; off during the active run or its
-- countdown and while grouped. Other refusals (mounted, indoors) stay a click away: the click says why in chat.
---@param facts { countdown: integer|nil, attempt: boolean, blocked: "run"|"grouped"|nil }
---@return CircleStartView
function Model.CircleStartState(facts)
    local Text = addon.Text
    if facts.attempt then return { state = "attempt", label = Text["Stop"], enabled = true } end
    if facts.countdown then
        return { state = "countdown", label = tostring(math.max(1, facts.countdown)), enabled = false }
    end
    if facts.blocked then
        local reasons = { run = Text["Not during your challenge run."],
            grouped = Text["Leave your group to start the challenge: it counts only solo."] }
        return { state = "blocked", label = Text["Start"], enabled = false, tooltip = reasons[facts.blocked] }
    end
    return { state = "ready", label = Text["Start"], enabled = true }
end

---@class ChallengeProgressRow : ChallengeRow
---@field text string the value as text ("14 / 20" for goal tasks)
---@field done boolean a goal task the member completed

-- Every member's value on challenge `id` in `weekKey` (from their synced records), highest first, mine marked.
---@param records table<string, GameRecord>
---@param id string
---@param weekKey string
---@param myName string|nil
---@return ChallengeProgressRow[]
function Model.ChallengeProgressRows(records, id, weekKey, myName)
    local Format, Challenges = addon.Locale.Format, addon.Challenges
    local entry = Challenges.BY_ID[id]
    local rows = Challenges.Ranking(records, id, weekKey, myName)
    for _, row in ipairs(rows) do
        if entry.kind == "goal" then
            row.text = Format("{value} / {target}", { value = row.value, target = entry.target })
            row.done = row.value >= entry.target
        else
            row.text, row.done = Challenges.ValueText(id, row.value), false
        end
    end
    return rows
end

---@class BoardViewRow : BoardRow
---@field board string
---@field text string the value as text
---@field reward integer base units the place pays when the period ends (0 below the podium)

-- The rows of `boardID` in the current day ("day") or week ("week").
---@param records table<string, GameRecord>
---@param boardID string
---@param scope "day"|"week"
---@param now integer
---@param myName string|nil
---@return BoardViewRow[]
function Model.BoardRows(records, boardID, scope, now, myName)
    local Boards = addon.Boards
    local rows = Boards.Ranking(records, boardID, Boards.CurrentKey(scope, now), myName)
    for _, row in ipairs(rows) do
        row.board, row.text, row.reward = boardID, Model.BoardValueText(boardID, row.value), Boards.Reward(scope, row.rank)
    end
    return rows
end

-- The best of the period before the current one ("Yesterday's best: Name (532 m)"), or "".
---@param records table<string, GameRecord>
---@param boardID string
---@param scope "day"|"week"
---@param now integer
---@return string
function Model.PreviousBoardLine(records, boardID, scope, now)
    local Text, Format, Boards = addon.Text, addon.Locale.Format, addon.Boards
    local seconds = scope == "day" and 86400 or 7 * 86400
    local first = Boards.Ranking(records, boardID, Boards.CurrentKey(scope, now - seconds), nil)[1]
    if not first then return "" end
    local line = scope == "day" and Text["Yesterday's best: {name} ({value})"] or Text["Last week's best: {name} ({value})"]
    return Format(line, { name = first.name, value = Model.BoardValueText(boardID, first.value) })
end

-- The stats line of a runner: "Best: 900 m   Today: 532 m (#2)   Week: 812 m (#1)".
---@param boardID string
---@param best integer all-time best
---@param myName string|nil
---@param now integer
---@return string
function Model.BoardStatsLine(boardID, best, myName, now)
    local Text, Format, Boards = addon.Text, addon.Locale.Format, addon.Boards
    local records = addon.Games.StoredRecords()
    local function place(scope)
        for _, row in ipairs(Boards.Ranking(records, boardID, Boards.CurrentKey(scope, now), myName)) do
            if row.mine then return Format(Text["{value} (#{rank})"], { value = Model.BoardValueText(boardID, row.value), rank = row.rank }) end
        end
        return "-"
    end
    return Format(Text["Best: {meters} m"], { meters = best }) .. "\n"
        .. Format(Text["Today: {day}   Week: {week}"], { day = place("day"), week = place("week") })
end

------------------------------------------------------------------ wallet history

---@class WalletHistoryRow
---@field t integer when
---@field text string what (localized)
---@field amount integer base units, signed

-- what a ledger kind reads as; {name} is the ledger note (an NPC, companion, opponent or item)
---@param kind string
---@return string|nil
local function ledgerFormat(kind)
    local Text = addon.Text
    return ({ catch = Text["Catch: {name}"], food = Text["Food"], water = Text["Water"], shop = Text["Shop: {name}"],
        train = Text["Training: {name}"], wager = Text["Arena wager: {name}"], refund = Text["Arena refund"],
        arena = Text["Arena win: {name}"], bet = Text["Arena bet"], betwin = Text["Arena bet won"],
        cap = Text["Daily win limit: {name}"], coins = Text["Cut to whole AzeCoin"], dev = Text["Dev: {name}"],
        runner = Text["Companion Dash"], lanes = Text["Survivor Dash coins"], payout = Text["Weekly TLevel payout"],
        npcduel = Text["NPC duel won: {name}"], outsideduel = Text["Duel won against {name}"] })[kind]
end

-- the casino games my record keeps plays of, with their history line
---@return table<GameKey, string>
local function playLabels()
    local Text = addon.Text
    return { coin = Text["Coin flip"], slots = Text["Slots"], survivor = Text["Survivor"], legacySurvivor = Text["Survivor"],
        dash = Text["Survivor Dash bet"] }
end

---@param entry LedgerEntry
---@return string
local function ledgerText(entry)
    local Text, Format = addon.Text, addon.Locale.Format
    local note = entry.note or ""
    if entry.k == "board" then
        -- note: "<board> <periodKey> #<rank>"
        local boardID, periodKey, rank = note:match("^(%a+) (%S+) #(%d+)$")
        local kind = boardID and addon.Boards.BY_ID[boardID]
        if kind then
            local line = addon.Boards.PeriodKind(periodKey) == "week" and Text["Weekly guild board {board}: place {rank}"]
                or Text["Daily guild board {board}: place {rank}"]
            return Format(line, { board = Text[kind.name], rank = rank })
        end
        return Text["Guild board"]
    end
    if entry.k == "challenge" then
        -- note: "<id> <weekKey>" (a goal task) or "<id> <weekKey> #<rank>" (a podium)
        local id, rank = note:match("^(%a[%w_]*) %S+ #(%d+)$")
        if not id then id = note:match("^(%a[%w_]*) %S+$") end
        local challenge = id and addon.Challenges.BY_ID[id]
        if not challenge then return Text["Challenge"] end
        if rank then return Format(Text["Challenge {name}: place {rank}"], { name = challenge.name, rank = rank }) end
        return Format(Text["Challenge {name} done"], { name = challenge.name })
    end
    if entry.k == "shop" then
        local item = addon.Items.Get(note)
        note = item and item.name or note
    elseif entry.k == "cap" then
        note = playLabels()[note] or note
    elseif entry.k == "npcduel" then
        -- note: the npc id; its name from the creature library (learned first: dialog NPCs are rarely shipped)
        local npc = tonumber(note)
        local Library = addon.CreatureLibrary
        local known = npc and (Library.Learned()[npc] or Library.Get(npc))
        note = addon.Utility.Escape(known and Library.Name(known, Library.clientLocale) or note)
    elseif entry.k == "wager" or entry.k == "arena" then
        note = addon.Utility.Escape(note:match("^([^%-]+)") or note)   -- the name without the realm
    else
        note = addon.Utility.Escape(note)
    end
    local line = ledgerFormat(entry.k)
    if not line then return addon.Utility.Escape(entry.k) end
    return Format(line, { name = note })
end

-- My wallet history, newest first: the ledger (catches, care, shop, training, arena, board rewards, limit cuts) and
-- the casino plays my record keeps (coin flip, slots, Survivor, Survivor Dash bets). Both are capped lists, so the
-- history goes back as far as the shorter of them.
---@param myName string|nil
---@param limit? integer default 100
---@return WalletHistoryRow[]
function Model.WalletHistory(myName, limit)
    local rows = {}
    for _, entry in ipairs(addon.Wallet.Ledger().entries) do
        rows[#rows + 1] = { t = entry.t, text = ledgerText(entry), amount = entry.a }
    end
    local gameRecord = myName and addon.Games.Get(myName)
    for gameKey, label in pairs(playLabels()) do
        local section = gameRecord and addon.Games.Section(gameRecord, gameKey)
        for _, entry in ipairs(section and section.recent or {}) do
            rows[#rows + 1] = { t = entry.t, text = label, amount = addon.Games.EntryNet(entry) }
        end
    end
    table.sort(rows, function(left, right)
        if left.t ~= right.t then return left.t > right.t end
        return left.amount > right.amount   -- a win before its limit cut
    end)
    for index = #rows, (limit or 100) + 1, -1 do rows[index] = nil end
    return rows
end

------------------------------------------------------------------ the hearts history

---@class HeartHistoryRow
---@field t integer server time
---@field text string what changed the hearts (display text)
---@field delta integer
---@field after integer hearts after it

-- The display text of a heart change's reason (an unknown id is shown escaped).
---@param entry HeartLedgerEntry
---@return string
function Model.HeartReasonText(entry)
    local Text, Format = addon.Text, addon.Locale.Format
    local labels = { feed = Text["Fed"], water = Text["Watered"], pet = Text["Petted"], sleep = Text["Put to sleep"],
        wake = Text["Woken up"] }
    if entry.r == "neglect" then
        local text = Text["Neglected: a need was critical"]
        if entry.n then text = text .. " " .. Format(Text["(x{n})"], { n = entry.n }) end
        return text
    end
    if labels[entry.r] then return labels[entry.r] end
    local item = addon.Items.Get(entry.r)
    if item then return item.name end
    return addon.Utility.Escape(entry.r)
end

-- The heart changes of companion `uid`, newest first.
---@param uid any
---@return HeartHistoryRow[]
function Model.HeartHistory(uid)
    local rows = {}
    local ledger = addon.AzeCaught.HeartLedger(uid)
    for index = #ledger, 1, -1 do
        local entry = ledger[index]
        rows[#rows + 1] = { t = entry.t, text = Model.HeartReasonText(entry), delta = entry.d, after = entry.a }
    end
    return rows
end

------------------------------------------------------------------ the dungeon bubble

Model.DUNGEON_BUBBLE_SIZE = 52
Model.DUNGEON_BUBBLE_TOP = 230   -- the default spot: centred, its top this far above the screen's bottom (over the bars)

-- The bubble's saved spot { left, top } (UIParent units), or an empty table for the default.
---@param raw any db.ui.dungeonBubble
---@return { left?: number, top?: number }
function Model.DungeonBubbleSettings(raw)
    if type(raw) == "table" and isNumber(raw.left) and isNumber(raw.top) then return { left = raw.left, top = raw.top } end
    return {}
end

-- Where the bubble's top-left corner goes: the saved spot or the lower middle, kept on the screen.
---@param saved { left?: number, top?: number }
---@param size number
---@param screenWidth number
---@param screenHeight number
---@return number left, number top
function Model.DungeonBubbleSpot(saved, size, screenWidth, screenHeight)
    local left, top = saved.left, saved.top
    if not (isNumber(left) and isNumber(top)) then left, top = (screenWidth - size) / 2, Model.DUNGEON_BUBBLE_TOP end
    return Model.KeepOnScreen(left, top, size, size, screenWidth, screenHeight)
end

-- The bubble's tooltip: the dungeon's name and its lines.
---@param key string
---@param locale string|nil
---@return string title
---@return { text: string, color?: number[] }[]
function Model.DungeonBubbleLines(key, locale)
    local Text, Format = addon.Text, addon.Locale.Format
    local count = #addon.Dungeons.Bosses(key)
    return escape(addon.Dungeons.Name(key, locale)), {
        { text = Format(Text["{count} bosses, fought in order"], { count = count }) },
        { text = Text["Click: show the bosses."], color = { 0.7, 0.7, 0.7 } },
        { text = Text["Drag: move."], color = { 0.7, 0.7, 0.7 } },
        { text = Text["Ctrl-click: hide until you enter a dungeon again."], color = { 0.7, 0.7, 0.7 } },
    }
end

-- The dungeon's bosses in fighting order as one chat line.
---@param key string
---@param locale string|nil
---@return string
function Model.DungeonBossListText(key, locale)
    local names = {}
    for index, boss in ipairs(addon.Dungeons.Bosses(key)) do
        names[#names + 1] = index .. ". " .. escape(addon.CreatureLibrary.Name(boss, locale))
    end
    return addon.Locale.Format(addon.Text["{dungeon}: {bosses}"], { dungeon = escape(addon.Dungeons.Name(key, locale)),
        bosses = table.concat(names, ", ") })
end

------------------------------------------------------------------ the dungeon boss ring

Model.DUNGEON_RING_PAD = 16        -- frame edge to the outermost portrait outline
Model.DUNGEON_RING_GAP = 14        -- at least this much between two neighbouring portrait outlines
Model.DUNGEON_RING_CENTER = 88     -- the centre texts and emblem stay within this radius
Model.DUNGEON_RING_FLY = 0.35      -- seconds one portrait flies from the centre to its place
Model.DUNGEON_RING_STAGGER = 0.06  -- seconds between two portraits starting

-- The portrait size for `count` bosses: big for a small dungeon, smaller for a long one.
---@param count integer
---@return integer
function Model.DungeonRingPortrait(count)
    if count <= 8 then return 72 end
    if count <= 12 then return 60 end
    return 52
end

-- The boss ring's layout for `count` bosses (1 or more): a square frame (`width` = `height`), the ring's centre `cx`,
-- `cy` (from the frame's top left, y down) and `radius`, one slot `{ x, y }` per boss clockwise from the top, the
-- portrait `size`, and the centre rectangles `emblem`, `title`, `progress` ({ left, right, top, bottom }). The radius
-- grows until neighbours keep DUNGEON_RING_GAP between their outlines and the portraits clear the centre.
---@param count integer
---@return table
function Model.DungeonRingLayout(count)
    count = math.max(1, math.floor(tonumber(count) or 1))
    local size = Model.DungeonRingPortrait(count)
    local outline = size + 4
    local radius = Model.DUNGEON_RING_CENTER + 4 + outline / 2
    if count > 1 then radius = math.max(radius, (outline + Model.DUNGEON_RING_GAP) / (2 * math.sin(math.pi / count))) end
    radius = math.ceil(radius)
    local half = radius + outline / 2 + Model.DUNGEON_RING_PAD
    local slots = {}
    for index = 1, count do
        local angle = 2 * math.pi * (index - 1) / count
        slots[index] = { x = half + radius * math.sin(angle), y = half - radius * math.cos(angle) }
    end
    local function rect(left, right, top, bottom)
        return { left = half + left, right = half + right, top = half + top, bottom = half + bottom }
    end
    return { width = 2 * half, height = 2 * half, cx = half, cy = half, radius = radius, size = size, slots = slots,
        emblem = rect(-22, 22, -46, -2), title = rect(-76, 76, 4, 20), progress = rect(-30, 30, 26, 40) }
end

Model.DUNGEON_CATCH_WIDTH = 280
Model.DUNGEON_CATCH_PORTRAIT = 176
Model.DUNGEON_CATCH_ROPE = 52       -- the rope button
Model.DUNGEON_CATCH_CLOSE = 18
Model.DUNGEON_CATCH_BOOK = 64       -- the boss's book after the catch
Model.DUNGEON_CATCH_AURA = 36       -- the holy aura reaches this far beyond the book

-- The boss catch window: the close button in the top right corner, the boss's name, its round portrait, the rope
-- button below it. After the catch the portrait's middle shows the boss's book in its aura (`book`, `aura`), with a
-- hint line below (`hint`, while it waits for the click) or the big "You received" and the book's name
-- (`receivedTitle`, `receivedName`, after the click) where the rope was. `states` names the rects each state shows.
-- Rects are { left, right, top, bottom } from the window's top left corner.
---@return { width: number, height: number, close: table, title: table, portrait: table, rope: table, book: table, aura: table, hint: table, receivedTitle: table, receivedName: table, states: table<string, string[]> }
function Model.DungeonCatchLayout()
    local width, pad = Model.DUNGEON_CATCH_WIDTH, 12
    local function centred(size, top) return { left = (width - size) / 2, right = (width + size) / 2, top = top, bottom = top + size } end
    local close = { left = width - 8 - Model.DUNGEON_CATCH_CLOSE, right = width - 8, top = 8, bottom = 8 + Model.DUNGEON_CATCH_CLOSE }
    local title = { left = 8 + Model.DUNGEON_CATCH_CLOSE + 6, right = close.left - 6, top = pad, bottom = pad + 18 }
    -- the portrait's outline and glow reach 11 px beyond it
    local portrait = centred(Model.DUNGEON_CATCH_PORTRAIT, title.bottom + 18)
    local rope = centred(Model.DUNGEON_CATCH_ROPE, portrait.bottom + 22)
    local bookTop = (portrait.top + portrait.bottom - Model.DUNGEON_CATCH_BOOK) / 2
    local book = centred(Model.DUNGEON_CATCH_BOOK, bookTop)
    local reach = Model.DUNGEON_CATCH_AURA
    local aura = { left = book.left - reach, right = book.right + reach, top = book.top - reach, bottom = book.bottom + reach }
    local receivedTitle = { left = pad, right = width - pad, top = aura.bottom + 10, bottom = aura.bottom + 40 }
    local receivedName = { left = pad, right = width - pad, top = receivedTitle.bottom + 4, bottom = receivedTitle.bottom + 26 }
    local hint = { left = pad, right = width - pad, top = receivedTitle.top, bottom = receivedTitle.top + 16 }
    local height = rope.bottom + 20
    return { width = width, height = height, close = close, title = title, portrait = portrait, rope = rope,
        book = book, aura = aura, hint = hint, receivedTitle = receivedTitle, receivedName = receivedName,
        states = { catch = { "close", "title", "portrait", "rope" }, reveal = { "close", "title", "aura", "hint" },
            received = { "close", "title", "aura", "receivedTitle", "receivedName" } } }
end

-- Each boss's state from how many are beaten in order: "beaten" ("catch" while its catch waits: `pending[index]`),
-- then one "next", then "locked".
---@param count integer
---@param beaten integer|nil
---@param pending? table<integer, boolean>
---@return string[]
function Model.DungeonRingStates(count, beaten, pending)
    beaten = math.max(0, math.min(count, math.floor(tonumber(beaten) or 0)))
    pending = type(pending) == "table" and pending or {}
    local states = {}
    for index = 1, count do
        states[index] = index <= beaten and (pending[index] and "catch" or "beaten") or index == beaten + 1 and "next" or "locked"
    end
    return states
end

-- The tooltip of one boss on the ring: its name, then level and rank, then the state line.
---@param boss table a dungeon creature entry
---@param state string "beaten"|"catch"|"next"|"locked"
---@param details { day?: string, previous?: table, locale?: string, browse?: boolean, caughtDay?: string, move?: string }
--- day / caughtDay: the beaten and caught days, already formatted; browse: the dungeon browser's wording (nothing
--- there is clickable), with the boss move's name `move`
---@return string title
---@return { text: string, color?: number[] }[] lines
function Model.DungeonRingBossLines(boss, state, details)
    local Text, Format = addon.Text, addon.Locale.Format
    details = details or {}
    local level = Format(Text["Level {n}"], { n = tonumber(boss.hi) or tonumber(boss.lo) or 0 })
    local rank = boss.cls == "elite" and Text["Elite"] or boss.cls == "rare" and Text["Rare"] or nil
    local lines = { { text = rank and (level .. " · " .. rank) or level } }
    if details.browse and type(details.move) == "string" and details.move ~= "" then
        lines[#lines + 1] = { text = Format(Text["Boss move: {move}"], { move = escape(details.move) }), color = { 1, 0.5, 0.0 } }
    end
    if details.browse and state ~= "locked" then
        local beatenDay = type(details.day) == "string" and details.day ~= "" and details.day or nil
        if state == "next" then
            lines[#lines + 1] = { text = Text["Next to beat."], color = { 1, 0.82, 0.2 } }
        else
            lines[#lines + 1] = { text = beatenDay and Format(Text["Beaten on {date}."], { date = beatenDay }) or Text["Beaten."],
                color = { 0.35, 0.9, 0.35 } }
            if state == "catch" then
                lines[#lines + 1] = { text = Text["Not caught yet: catch it in the dungeon."], color = { 1, 0.82, 0.2 } }
            elseif type(details.caughtDay) == "string" and details.caughtDay ~= "" then
                lines[#lines + 1] = { text = Format(Text["Caught on {date}."], { date = details.caughtDay }), color = { 0.35, 0.9, 0.35 } }
            end
        end
    elseif state == "beaten" then
        local when = type(details.day) == "string" and details.day ~= "" and details.day or nil
        lines[#lines + 1] = { text = when and Format(Text["Beaten on {date}."], { date = when }) or Text["Beaten."],
            color = { 0.35, 0.9, 0.35 } }
    elseif state == "catch" then
        lines[#lines + 1] = { text = Text["Beaten, not caught yet. Click: catch."], color = { 1, 0.82, 0.2 } }
    elseif state == "next" then
        lines[#lines + 1] = { text = Text["Next. Click: challenge."], color = { 1, 0.82, 0.2 } }
    else
        local previous = details.previous and escape(addon.CreatureLibrary.Name(details.previous, details.locale)) or "?"
        lines[#lines + 1] = { text = Format(Text["Locked: beat {boss} first."], { boss = previous }), color = { 0.6, 0.6, 0.6 } }
    end
    return escape(addon.CreatureLibrary.Name(boss, details.locale)), lines
end

------------------------------------------------------------------ the dungeon browser

Model.DUNGEON_BROWSER_ICON = 52        -- a dungeon's icon on the map
Model.DUNGEON_BROWSER_CELL_W = 150     -- from one icon's centre to the next in a row
Model.DUNGEON_BROWSER_CELL_H = 118     -- from one row's centres to the next
Model.DUNGEON_BROWSER_COLUMNS = 7
Model.DUNGEON_BROWSER_LABEL_W = 136    -- the name and count under an icon
Model.DUNGEON_BROWSER_OVERSHOOT = 40   -- how far a drag may pull the map past its edge before it springs back
Model.DUNGEON_BROWSER_BAR = 36         -- the title bar above the map

-- Every dungeon for the browser, by level range (the data's order among equals), the raids without data last: key,
-- name, lo, hi, total bosses, how many are beaten (in a row from the first), caught and waiting to be caught,
-- `complete` (every boss beaten and caught), `confirmed` (its instance id was read in game), `raid` (no data yet).
---@param locale? string
---@return table[]
function Model.DungeonBrowserEntries(locale)
    local Dungeons, Run = addon.Dungeons, addon.DungeonRun
    local entries = {}
    for order, key in ipairs(Dungeons.List()) do
        local info, bosses = Dungeons.Info(key), Dungeons.Bosses(key)
        if #bosses > 0 then
            local beaten = math.min(#bosses, Run.Progress(key).beaten)
            local pending = 0
            for index = 1, beaten do
                if Run.PendingCatch(key, index) then pending = pending + 1 end
            end
            entries[#entries + 1] = { key = key, name = Dungeons.Name(key, locale), lo = tonumber(info.lo) or 1,
                hi = tonumber(info.hi) or tonumber(info.lo) or 1, total = #bosses, beaten = beaten, caught = beaten - pending,
                pending = pending, complete = beaten == #bosses and pending == 0, order = order,
                confirmed = Dungeons.CONFIRMED[info.instance] == true }
        end
    end
    table.sort(entries, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        if a.hi ~= b.hi then return a.hi < b.hi end
        return a.order < b.order
    end)
    for _, raid in ipairs(Dungeons.RAIDS) do
        if not Dungeons.Info(raid.key) then
            entries[#entries + 1] = { key = raid.key, name = addon.CreatureLibrary.Name(raid, locale), lo = raid.lo, hi = raid.hi,
                total = 0, beaten = 0, caught = 0, pending = 0, complete = false, raid = true, confirmed = false }
        end
    end
    return entries
end

-- The browser map's layout for `entries`: one cell per entry in a winding path (left to right, then right to left on
-- the next row), each with the rectangles `icon`, `crown` (above it), `name` and `count` (below it) and its centre
-- `cx`, `cy` (from the canvas's top left, y down). The margin around the cells is half the largest boss ring, so a
-- ring opened on any icon stays on the canvas.
---@param entries table[]
---@return { width: number, height: number, margin: number, cells: table[] }
function Model.DungeonBrowserLayout(entries)
    local columns, icon = Model.DUNGEON_BROWSER_COLUMNS, Model.DUNGEON_BROWSER_ICON
    local margin = Model.DUNGEON_BROWSER_CELL_W / 2
    for _, entry in ipairs(entries) do
        if (entry.total or 0) > 0 then margin = math.max(margin, Model.DungeonRingLayout(entry.total).width / 2) end
    end
    local cells = {}
    for index = 1, #entries do
        local row, column = math.floor((index - 1) / columns), (index - 1) % columns
        if row % 2 == 1 then column = columns - 1 - column end
        local cx = margin + column * Model.DUNGEON_BROWSER_CELL_W
        local cy = margin + row * Model.DUNGEON_BROWSER_CELL_H
        local half, label = icon / 2, Model.DUNGEON_BROWSER_LABEL_W / 2
        local function rect(left, right, top, bottom) return { left = cx + left, right = cx + right, top = cy + top, bottom = cy + bottom } end
        cells[index] = { cx = cx, cy = cy, icon = rect(-half, half, -half, half), crown = rect(-9, 9, -half - 20, -half - 4),
            name = rect(-label, label, half + 3, half + 17), count = rect(-label, label, half + 19, half + 31) }
    end
    local rows = math.max(1, math.ceil(#entries / columns))
    local used = math.min(columns, math.max(1, #entries))
    return { width = 2 * margin + (used - 1) * Model.DUNGEON_BROWSER_CELL_W,
        height = 2 * margin + (rows - 1) * Model.DUNGEON_BROWSER_CELL_H, margin = margin, cells = cells }
end

-- Where the view's top left corner may stand along one axis of a canvas `canvas` long in a view `view` long: from 0
-- to the far edge; a canvas shorter than the view is centred (both bounds the same, negative).
---@param canvas number
---@param view number
---@return number low
---@return number high
function Model.DungeonBrowserRange(canvas, view)
    if canvas <= view then
        local centred = (canvas - view) / 2
        return centred, centred
    end
    return 0, canvas - view
end

-- The view's top left corner `x`, `y` (canvas coordinates) moved inside the map's bounds.
---@param x number
---@param y number
---@param layout table Model.DungeonBrowserLayout
---@param viewWidth number
---@param viewHeight number
---@return number x
---@return number y
function Model.DungeonBrowserClamp(x, y, layout, viewWidth, viewHeight)
    local lowX, highX = Model.DungeonBrowserRange(layout.width, viewWidth)
    local lowY, highY = Model.DungeonBrowserRange(layout.height, viewHeight)
    return math.max(lowX, math.min(highX, tonumber(x) or 0)), math.max(lowY, math.min(highY, tonumber(y) or 0))
end

-- A dragged position past a bound: a third of the excess, at most DUNGEON_BROWSER_OVERSHOOT (the soft edge).
---@param value number
---@param low number
---@param high number
---@return number
function Model.DungeonBrowserRubber(value, low, high)
    local limit = Model.DUNGEON_BROWSER_OVERSHOOT
    if value < low then return low - math.min(limit, (low - value) / 3) end
    if value > high then return high + math.min(limit, (value - high) / 3) end
    return value
end

-- The view's top left corner that centres cell `index` (clamped to the map).
---@param layout table
---@param index integer
---@param viewWidth number
---@param viewHeight number
---@return number x
---@return number y
function Model.DungeonBrowserFocus(layout, index, viewWidth, viewHeight)
    local cell = layout.cells[index] or { cx = layout.width / 2, cy = layout.height / 2 }
    return Model.DungeonBrowserClamp(cell.cx - viewWidth / 2, cell.cy - viewHeight / 2, layout, viewWidth, viewHeight)
end

-- Where the browser starts: the dungeon I am inside (its ring opens), else the first dungeon whose level range holds
-- `level`, else the one whose range is closest. Returns the entry's place and whether its ring opens.
---@param entries table[]
---@param insideKey? string
---@param level? number
---@return integer index
---@return boolean open
function Model.DungeonBrowserStart(entries, insideKey, level)
    for index, entry in ipairs(entries) do
        if insideKey and entry.key == insideKey and not entry.raid then return index, true end
    end
    level = tonumber(level) or 1
    local best, bestDistance = 1, math.huge
    for index, entry in ipairs(entries) do
        if not entry.raid then
            local distance = level < entry.lo and entry.lo - level or level > entry.hi and level - entry.hi or 0
            if distance < bestDistance then best, bestDistance = index, distance end
        end
    end
    return best, false
end

-- The radius of the dark disc behind a ring of `total` bosses (its portraits included).
---@param total integer
---@return number
function Model.DungeonBrowserDisc(total)
    local ring = Model.DungeonRingLayout(total)
    return ring.radius + ring.size / 2 + 10
end

-- The cells hidden under the disc of the ring open on cell `open` (`total` bosses): every other icon that touches it.
---@param layout table
---@param open integer
---@param total integer
---@return table<integer, boolean>
function Model.DungeonBrowserCovered(layout, open, total)
    local covered, centre = {}, layout.cells[open]
    if not centre then return covered end
    local reach = Model.DungeonBrowserDisc(total) + Model.DUNGEON_BROWSER_ICON / 2 + 2
    for index, cell in ipairs(layout.cells) do
        if index ~= open and math.sqrt((cell.cx - centre.cx) ^ 2 + (cell.cy - centre.cy) ^ 2) < reach then covered[index] = true end
    end
    return covered
end

-- Whether canvas point `x`, `y` lies on the disc of the ring open on cell `open` (`total` bosses).
---@param layout table
---@param open integer
---@param total integer
---@param x number
---@param y number
---@return boolean
function Model.DungeonBrowserOnDisc(layout, open, total, x, y)
    local centre = layout.cells[open]
    if not (centre and tonumber(x) and tonumber(y)) then return false end
    return math.sqrt((x - centre.cx) ^ 2 + (y - centre.cy) ^ 2) <= Model.DungeonBrowserDisc(total)
end

-- The tooltip of a dungeon's icon: its name, then the level range and the results, or that it is not supported yet.
---@param entry table a Model.DungeonBrowserEntries entry
---@return string title
---@return { text: string, color?: number[] }[] lines
function Model.DungeonBrowserIconLines(entry)
    local Text, Format = addon.Text, addon.Locale.Format
    local lines = { { text = entry.lo == entry.hi and Format(Text["Level {n}"], { n = entry.lo })
        or Format(Text["Level {lo}-{hi}"], { lo = entry.lo, hi = entry.hi }) } }
    if entry.raid then
        lines[#lines + 1] = { text = Text["Not supported yet."], color = { 0.6, 0.6, 0.6 } }
        return escape(entry.name), lines
    end
    lines[#lines + 1] = { text = Format(Text["Bosses beaten: {n}/{total}"], { n = entry.beaten, total = entry.total }), color = { 0.35, 0.9, 0.35 } }
    lines[#lines + 1] = { text = Format(Text["Bosses caught: {n}/{total}"], { n = entry.caught, total = entry.total }), color = { 0.35, 0.9, 0.35 } }
    if entry.pending > 0 then
        lines[#lines + 1] = { text = Format(Text["{n} waiting to be caught in the dungeon."], { n = entry.pending }), color = { 1, 0.82, 0.2 } }
    end
    if entry.complete then lines[#lines + 1] = { text = Text["Every boss caught."], color = { 1, 0.82, 0.2 } } end
    lines[#lines + 1] = entry.confirmed and { text = Text["Recognised in game."], color = { 0.6, 0.8, 1 } }
        or { text = Text["Not checked in game yet."], color = { 0.6, 0.6, 0.6 } }
    lines[#lines + 1] = { text = Text["Click: show its bosses."], color = { 1, 0.82, 0.2 } }
    return escape(entry.name), lines
end

-- The browser's summary over `entries`: beaten, caught and total bosses of the supported dungeons.
---@param entries table[]
---@return { beaten: integer, caught: integer, total: integer }
function Model.DungeonBrowserSummary(entries)
    local summary = { beaten = 0, caught = 0, total = 0 }
    for _, entry in ipairs(entries) do
        summary.beaten, summary.caught, summary.total = summary.beaten + entry.beaten, summary.caught + entry.caught, summary.total + entry.total
    end
    return summary
end

------------------------------------------------------------------ the companion box

Model.BOX_WIDTH = 520
Model.BOX_HEIGHT = 500
Model.BOX_PER_PAGE = 12        -- box companions on one page of the ring
Model.BOX_SOCKET = 52          -- a party socket's portrait
Model.BOX_PORTRAIT = 46        -- a box portrait on the ring
Model.BOX_RADIUS = 140         -- the ring's radius
Model.BOX_CENTER = 84          -- the centre disc: the box count, the release gate while dragging
Model.BOX_ICON = 24            -- the header's icon buttons

-- The companion box window for `boxCount` boxed companions on page `page`. Rects are { name, left, right, top, bottom,
-- layer } from the window's top left (y down). Layer "back": the belt and the ring disc; "hud": every control, socket,
-- portrait and text. `sockets[1..MAXIMUM_ACTIVE]` and `slots[1..n]` (this page's box portraits, in sort order from
-- the top, clockwise) point into the rects; `first` is the index of the page's first boxed companion minus one.
---@param boxCount integer
---@param page? integer
---@return table
function Model.CompanionBoxLayout(boxCount, page)
    boxCount = math.max(0, math.floor(tonumber(boxCount) or 0))
    local width, height = Model.BOX_WIDTH, Model.BOX_HEIGHT
    local pages = math.max(1, math.ceil(boxCount / Model.BOX_PER_PAGE))
    page = math.max(1, math.min(pages, math.floor(tonumber(page) or 1)))
    local rects, byName, sockets, slots = {}, {}, {}, {}
    local function add(name, layer, left, top, right, bottom)
        local rect = { name = name, layer = layer, left = left, top = top, right = right, bottom = bottom }
        rects[#rects + 1], byName[name] = rect, rect
        return rect
    end
    local icon = Model.BOX_ICON
    add("close", "hud", width - 8 - icon, 8, width - 8, 8 + icon)
    add("sort", "hud", width - 8 - 2 * icon - 6, 8, width - 14 - icon, 8 + icon)
    add("title", "hud", 40, 12, width - 8 - 2 * icon - 14, 28)
    add("icon", "hud", 12, 8, 12 + icon, 8 + icon)
    add("belt", "back", 16, 40, width - 16, 112)
    add("partyCount", "hud", 24, 66, 62, 84)
    local socket = Model.BOX_SOCKET
    for slot = 1, addon.AzeCaught.MAXIMUM_ACTIVE do
        local left = 70 + (slot - 1) * 74
        -- the portrait's ring reaches 2 pixels past its frame
        sockets[slot] = add("socket" .. slot, "hud", left, 50, left + socket, 50 + socket)
    end
    local cx, cy, radius = width / 2, 298, Model.BOX_RADIUS
    local discHalf = radius + Model.BOX_PORTRAIT / 2 + 7
    add("ring", "back", cx - discHalf, cy - discHalf, cx + discHalf, cy + discHalf)
    local centre = Model.BOX_CENTER / 2
    add("centre", "hud", cx - centre, cy - centre, cx + centre, cy + centre)
    local first = (page - 1) * Model.BOX_PER_PAGE
    local size = Model.BOX_PORTRAIT
    for slot = 1, math.min(Model.BOX_PER_PAGE, boxCount - first) do
        local angle = 2 * math.pi * (slot - 1) / Model.BOX_PER_PAGE
        local x, y = cx + radius * math.sin(angle), cy - radius * math.cos(angle)
        slots[slot] = add("slot" .. slot, "hud", math.floor(x - size / 2), math.floor(y - size / 2), math.floor(x - size / 2) + size, math.floor(y - size / 2) + size)
    end
    if pages > 1 then
        add("previous", "hud", 24, cy - 16, 56, cy + 16)
        add("next", "hud", width - 56, cy - 16, width - 24, cy + 16)
        add("page", "hud", cx - 40, height - 24, cx + 40, height - 8)
    end
    return { width = width, height = height, pages = pages, page = page, first = first, cx = cx, cy = cy, radius = radius,
        rects = rects, byName = byName, sockets = sockets, slots = slots }
end

---@param rect table
---@param x number
---@param y number
---@param margin? number
---@return boolean
local function inside(rect, x, y, margin)
    margin = margin or 0
    return rect ~= nil and x >= rect.left - margin and x <= rect.right + margin and y >= rect.top - margin and y <= rect.bottom + margin
end

-- Where a drag from `from` ("party" or "box") ends at `x`, `y` (window pixels from its top left, y down):
-- { kind = "party", slot } (a socket), { kind = "release" } (the centre), { kind = "box" } (the ring, from the party
-- only), or nil (nothing: it snaps back). A socket answers a few pixels around it, the centre is a circle.
---@param layout table Model.CompanionBoxLayout
---@param from "party"|"box"
---@param x number
---@param y number
---@return { kind: "party"|"release"|"box", slot?: integer }|nil
function Model.CompanionBoxDrop(layout, from, x, y)
    x, y = tonumber(x), tonumber(y)
    if not (x and y) then return nil end
    for slot, rect in ipairs(layout.sockets) do
        if inside(rect, x, y, 6) then return { kind = "party", slot = slot } end
    end
    local distance = math.sqrt((x - layout.cx) ^ 2 + (y - layout.cy) ^ 2)
    if distance <= Model.BOX_CENTER / 2 + 4 then return { kind = "release" } end
    if from == "party" and inside(layout.byName.ring, x, y) and distance <= layout.radius + Model.BOX_PORTRAIT / 2 + 8 then
        return { kind = "box" }
    end
    return nil
end

-- What a drop does, for the hint under the cursor and the tests: "swap" (a box companion onto a party member),
-- "join" (onto a free socket), "order" (a party member onto another socket), "store" (a party member into the box),
-- "release", or nil (nothing happens). `partyCount` is the party's size.
---@param from "party"|"box"
---@param drop table|nil Model.CompanionBoxDrop
---@param partyCount integer
---@param fromSlot? integer the party place the drag started at
---@return "swap"|"join"|"order"|"store"|"release"|nil
function Model.CompanionBoxAction(from, drop, partyCount, fromSlot)
    if not drop then return nil end
    if drop.kind == "release" then return "release" end
    if drop.kind == "box" then return from == "party" and "store" or nil end
    if from == "box" then return drop.slot <= partyCount and "swap" or "join" end
    if drop.slot == fromSlot or (drop.slot > partyCount and fromSlot == partyCount) then return nil end
    return "order"
end
