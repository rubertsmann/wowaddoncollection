local addonName, addon = ...

-- What the duel battle view (UI/DuelView.lua) shows, computed from the engine state: the plate of each side, whose
-- turn it is, the journal line of each event, the end result, and the effect plan of each event (the timed poses,
-- particles and numbers that play it). Pure: no frames, no clock; every name is escaped here.
local Model = addon.Model
local Text, Format = addon.Text, addon.Locale.Format
local Escape, ShortText = addon.Utility.Escape, addon.Utility.ShortText

Model.DUEL_NAME_CHARACTERS = 24        -- a plate's name box holds about this many characters
Model.DUEL_ICON_SLOTS = 8              -- the icon row of a plate: block, attack and defense stages, statuses
Model.DUEL_LOW_SECONDS = 10            -- the turn ring turns red and ticks below this

-- the icons of the turn order: the speed on a plate, quick and slow moves, moves that always act first
Model.DUEL_SPEED_ICONS = {
    speed = "Interface\\Icons\\Ability_Rogue_Sprint", quick = "Interface\\Icons\\Ability_Rogue_Sprint",
    slow = "Interface\\Icons\\Spell_Nature_Slow", first = "Interface\\Icons\\Ability_Warrior_Charge",
}
Model.DUEL_LOST_ICON = "Interface\\RaidFrame\\ReadyCheck-NotReady"

local SIDE_LETTERS = { a = "A", b = "B" }

local function other(side) return side == "a" and "b" or "a" end

------------------------------------------------------------------ plates

---@class DuelPlateRow
---@field name string escaped, cut to DUEL_NAME_CHARACTERS
---@field fullName string escaped, for the tooltip
---@field species string|nil escaped species name when the companion has a nickname (tooltip)
---@field level integer duel level (Arena.DuelLevel)
---@field arenaLevel integer arena level (tooltip)
---@field tlevel integer|nil TLevel when the team was sent (tooltip)
---@field speed integer its speed with an ordinary move
---@field hp integer
---@field mhp integer
---@field share number health 0..1
---@field healthText string "hp / mhp"
---@field icons { key: string, value?: integer }[] the icon row: block, stages (+/-), statuses
---@field team { state: "active"|"alive"|"fainted", share: number }[]
---@field fainted boolean the active companion has fainted

-- The names of a fighter snapshot: shown name (nickname or species) and the species when it has a nickname.
---@param fighter table
---@return string shown escaped
---@return string|nil species escaped, nil without a nickname
function Model.DuelNames(fighter)
    local AzeCaught = addon.AzeCaught
    local shown = Escape(AzeCaught.ShownName(fighter))
    if AzeCaught.HasNickname(fighter) then return shown, Escape(AzeCaught.SpeciesName(fighter)) end
    return shown, nil
end

-- The plate of one side's active companion.
---@param state DuelState
---@param side "a"|"b"
---@return DuelPlateRow
function Model.DuelSideRow(state, side)
    local team = state.sides[side]
    local duelist = team.team[team.active]
    local fighter = duelist.f
    local AzeCaught = addon.AzeCaught
    local raw = AzeCaught.ShownName(fighter)
    local _, species = Model.DuelNames(fighter)
    local icons = {}
    if duelist.block then icons[#icons + 1] = { key = "block" } end
    for _, stat in ipairs({ "atk", "def" }) do
        local stage = duelist.stages[stat] or 0
        if stage ~= 0 then icons[#icons + 1] = { key = stat .. (stage > 0 and "Up" or "Down"), value = stage } end
    end
    for _, status in ipairs(duelist.status or {}) do
        if #icons >= Model.DUEL_ICON_SLOTS then break end
        if type(status) == "table" and type(status.kind) == "string" then icons[#icons + 1] = { key = status.kind, value = status.turns or status.uses, uses = status.uses ~= nil and status.turns == nil or nil } end
    end
    -- what lies on the side of the field counts for whoever fights there
    for _, wait in ipairs(team.waits or {}) do
        if #icons >= Model.DUEL_ICON_SLOTS then break end
        icons[#icons + 1] = { key = wait.kind, value = wait.turns or wait.hits, hits = wait.hits ~= nil or nil }
    end
    local members = {}
    for slot, member in ipairs(team.team) do
        members[slot] = { state = member.hp <= 0 and "fainted" or slot == team.active and "active" or "alive",
            share = member.mhp > 0 and member.hp / member.mhp or 0 }
    end
    return {
        name = Escape(ShortText(raw, Model.DUEL_NAME_CHARACTERS)), fullName = Escape(raw), species = species,
        level = addon.Arena.DuelLevel(fighter), arenaLevel = fighter.al or 1, tlevel = fighter.tl, speed = addon.Duel.SpeedOf(duelist),
        hp = duelist.hp, mhp = duelist.mhp,
        share = duelist.mhp > 0 and math.max(0, math.min(1, duelist.hp / duelist.mhp)) or 0,
        healthText = ("%d / %d"):format(duelist.hp, duelist.mhp), icons = icons, team = members, fainted = duelist.hp <= 0,
    }
end

-- The tooltip lines of an icon of the plate's icon row.
---@param icon { key: string, value?: integer, uses?: boolean, hits?: boolean }
---@return string title
---@return string|nil detail
function Model.DuelIconText(icon)
    local value = icon.value or 0
    if icon.key == "block" then return Text["Blocking"], Text["The next hit deals only a quarter."] end
    if icon.key == "atkUp" or icon.key == "atkDown" then
        return Format(Text["Attack {stages}"], { stages = ("%+d"):format(value) }),
            Format(Text["{percent}% attack until it switches out."], { percent = ("%+d"):format(value * 25) })
    end
    if icon.key == "defUp" or icon.key == "defDown" then
        return Format(Text["Defense {stages}"], { stages = ("%+d"):format(value) }),
            Format(Text["{percent}% defense until it switches out."], { percent = ("%+d"):format(value * 25) })
    end
    local title = Model.DUEL_STATUS_TITLES[icon.key]
    if icon.uses then return title or Escape(icon.key), Format(Text["{n} uses left"], { n = value }) end
    if icon.hits then return title or Escape(icon.key), Format(Text["{n} hits drive it away"], { n = value }) end
    if title then return title, icon.value and Format(Text["{turns} turns left"], { turns = icon.value }) or nil end
    return Escape(icon.key), icon.value and Format(Text["{turns} turns left"], { turns = icon.value }) or nil
end

-- the plate's status icons: title (the tooltip says the turns left)
Model.DUEL_STATUS_TITLES = {
    burn = Text["Burning"], poison = Text["Poisoned"], bleed = Text["Bleeding"], decay = Text["Decaying"],
    hot = Text["Healing over time"], shield = Text["Shielded"], guard = Text["Guarded: the next hit is weaker"],
    counter = Text["Countering the next hit"], charge = Text["Charging"], stun = Text["Stunned: skips its next turn"],
    sleep = Text["Asleep: skips turns until hit"], silence = Text["Silenced: only moves without a cooldown"],
    taunt = Text["Taunted: only moves that deal damage"],
    weaken = Text["Weakened: its attacks deal less"], panic = Text["Close to panic: the next hit drives it out"],
    echo = Text["Its moves echo back"], smoke = Text["In smoke: the next attack misses"],
    ambush = Text["Out of the smoke: its next attack is stronger"], crystal = Text["Crystalline gaze: whoever hits it is stunned"],
    coating = Text["Envenomed: its hits poison"], bloodthirst = Text["Bloodthirst: a kill readies all its moves"],
    vines = Text["Vines: leaving or entering hurts"], jets = Text["Fire jets: moves with a cooldown hurt"],
    stew = Text["Stew: heals at the start of each turn"], pack = Text["Worgen beast: bites until the team is hit twice"],
}

------------------------------------------------------------------ turn

---@class DuelTurnRow
---@field side "a"|"b"|nil the side that is asked: mine as long as I owe an answer, else the other one
---@field need "choose"|"open"|"replace"|nil ("open": its choice is made and only has to arrive)
---@field mine boolean my input answers it
---@field badge string|nil "A"/"B" when I play both sides
---@field title string the ring's tooltip: "Choose", "<name> is choosing", "Choose a companion"

-- Who still has to answer, from the session's needs. `names` gives the player name of each side (escaped), nil for me.
---@param needs table<string, string> session:Needs()
---@param mySides table<string, boolean>
---@param names table<string, string>
---@return DuelTurnRow
function Model.DuelTurn(needs, mySides, names)
    local side, need
    for _, key in ipairs({ "a", "b" }) do
        if needs[key] == "choose" or needs[key] == "open" or needs[key] == "replace" then
            if not side or (mySides[key] and not mySides[side]) then side, need = key, needs[key] end
        end
    end
    if not side then return { mine = false, title = "" } end
    local mine = mySides[side] == true
    local both = mySides.a and mySides.b
    local title
    if need == "replace" then
        title = mine and Text["Choose a companion"] or Format(Text["{name} chooses a companion"], { name = names[side] or "?" })
    elseif need == "open" then
        title = Text["Both have chosen"]
    elseif mine then
        title = both and Format(Text["Side {side}: choose"], { side = SIDE_LETTERS[side] }) or Text["Choose"]
    else
        title = Format(Text["{name} is choosing"], { name = names[side] or "?" })
    end
    return { side = side, need = need, mine = mine, badge = both and SIDE_LETTERS[side] or nil, title = title }
end

-- The ring's colour state: "low" (red, ticking) in the last DUEL_LOW_SECONDS, else "normal".
---@param secondsLeft number|nil
---@return "low"|"normal"
function Model.DuelRingState(secondsLeft)
    return (secondsLeft and secondsLeft <= Model.DUEL_LOW_SECONDS) and "low" or "normal"
end

-- Why a move, item or switch is greyed, for its badge tooltip.
---@param reason string a Duel.Refusal reason
---@return string
function Model.DuelRefusalText(reason)
    if reason == "repeat" then return Text["Not twice in a row."] end
    if reason == "limit" then return Text["Already at +3."] end
    if reason == "items" then return Text["No battle items left this fight."] end
    if reason == "noItems" then return Text["No battle items"] end
    if reason == "full" then return Text["Already at full health."] end
    if reason == "fainted" then return Text["No companion of the team has fainted."] end
    if reason == "slot" then return Text["It cannot fight now."] end
    if reason == "turn" then return Text["Nothing to choose now."] end
    if reason == "cooldown" then return Text["Not ready yet."] end
    if reason == "silenced" then return Model.DUEL_STATUS_TITLES.silence end
    if reason == "taunted" then return Model.DUEL_STATUS_TITLES.taunt end
    if reason == "selfBelow" then return Text["Only at low health."] end
    if reason == "targetAsleep" then return Text["Only on a sleeping target."] end
    if reason == "nothingToCleanse" then return Text["Nothing to cleanse."] end
    if reason == "nothingToMirror" then return Text["The opponent has no move to mirror."] end
    return Text["Not now."]
end

------------------------------------------------------------------ journal lines

---@param state DuelState
---@param side "a"|"b"
---@param slot? integer
---@return string escaped name
local function nameOf(state, side, slot)
    local team = state.sides[side]
    local duelist = team and team.team[slot or team.active]
    return duelist and (Model.DuelNames(duelist.f)) or "?"
end

---@param id string
---@param registry table
---@return string
local function entryName(id, registry)
    local entry = registry[id]
    return entry and entry.name or Escape(tostring(id))
end

-- The lines of what waits (DuelWaits): kind -> { when it is laid, when it goes off, whose name each line has ("s" the
-- event's side, "t" the one it is about) }.
local WAIT_LINES = {
    weaken = { Text["{name} is weakened for its next {n} attacks."], nil, "t" },
    panic = { Text["{name} is close to panic."], Text["{name} panics!"], "t", "t" },
    echo = { Text["The moves of {name} will echo."], Text["The echo strikes {name}: -{amount}."], "t", "t" },
    smoke = { Text["{name} vanishes in smoke."], Text["The attack goes into the smoke of {name}."], "s", "s" },
    crystal = { Text["The gaze of {name} turns to crystal."], Text["{name} turns to crystal and will skip its next turn."], "s", "t" },
    coating = { Text["{name} envenoms its next {n} hits."], nil, "s" },
    bloodthirst = { Text["{name} thirsts for blood."], nil, "s" },
    vines = { Text["Vines cover the side of {name}."], Text["The vines tear at {name}: -{amount}."], "t", "t" },
    jets = { Text["Fire jets line the side of {name}."], Text["A fire jet hits {name}: -{amount}."], "t", "t" },
    stew = { Text["{name} puts a stew on."], Text["{name} eats from the stew: +{amount}."], "s", "s" },
    pack = { Text["{name} calls a worgen beast."], Text["The worgen beast bites {name}: -{amount}."], "s", "t" },
}
local GARB_LINES = { Text["{name} puts on the robe of a priest."], Text["{name} puts on the robe of a mage."],
    Text["{name} puts on the robe of a shaman."] }

-- Why the first one acts first, and why an action is lost (any other reason is a refusal: Model.DuelRefusalText).
local ORDER_LINES = {
    switch = Text["{name} acts first: a switch comes first."], item = Text["{name} acts first: an item comes before moves."],
    first = Text["{name} acts first: this move always does."], speed = Text["{name} acts first: speed {fast} against {slow}."],
    roll = Text["{name} acts first: same speed, the roll decided."],
}
local LOST_LINES = {
    replaced = Text["{name} comes in too late to act this round."], woken = Text["{name} is awake and acts from the next round on."],
    target = Text["{name} finds no opponent: {move} is not used."],
}

-- One line of the duel for the journal: what an event did, with names from `state` (the state after the action).
-- `players` names the player of each side (escaped), nil for a side I play. An unknown kind still gets a line.
---@param event table
---@param state DuelState
---@param players? table<string, string>
---@return string
function Model.DuelEventText(event, state, players)
    players = players or {}
    local DuelMoves = addon.DuelMoves
    local kind, side = event.k, event.s
    if kind == "order" then
        return Format(ORDER_LINES[event.why] or ORDER_LINES.speed, { name = nameOf(state, side),
            fast = math.max(event.a or 0, event.b or 0), slow = math.min(event.a or 0, event.b or 0) })
    elseif kind == "lost" then
        local item = event.id and addon.Items.Get(event.id)
        local action = event.mv and entryName(event.mv, DuelMoves.MOVES) or item and item.name or event.id and entryName(event.id, DuelMoves.ITEMS)
        local name = nameOf(state, side, event.slot)
        if LOST_LINES[event.why] and (action or event.why ~= "target") then return Format(LOST_LINES[event.why], { name = name, move = action }) end
        if not action then return Format(Text["{name} loses its action."], { name = name }) end
        return Format(Text["{name} can no longer use {move}."], { name = name, move = action }) .. " " .. Model.DuelRefusalText(event.why)
    elseif kind == "move" then
        return Format(Text["{name} uses {move}."], { name = nameOf(state, side), move = entryName(event.mv, DuelMoves.MOVES) })
    elseif kind == "item" then
        local item = addon.Items.Get(event.id)
        return Format(Text["{name} uses {move}."], { name = nameOf(state, side), move = item and item.name or entryName(event.id, DuelMoves.ITEMS) })
    elseif kind == "hit" then
        local line = event.blocked and Text["{name} blocks and loses {amount} health."] or Text["{name} loses {amount} health."]
        line = Format(line, { name = nameOf(state, event.t), amount = event.d or 0 })
        if event.eff == "weak" then line = line .. " " .. Text["A weak spot!"] end
        if event.eff == "resist" then line = line .. " " .. Text["It resists."] end
        if event.absorbed then line = line .. " " .. Format(Text["The shield takes {amount}."], { amount = event.absorbed }) end
        return line
    elseif kind == "miss" then
        return Format(Text["{name} misses."], { name = nameOf(state, side) })
    elseif kind == "dot" then
        local status = Model.DUEL_STATUS_TITLES[event.kind] or Escape(tostring(event.kind))
        if event.d then return Format(Text["{name}: {status}, -{amount}."], { name = nameOf(state, event.t), status = status, amount = event.d }) end
        return Format(Text["{name}: {status} for {turns} turns."], { name = nameOf(state, event.t), status = status, turns = event.turns or 0 })
    elseif kind == "stun" then
        return Format(Text["{name} is stunned."], { name = nameOf(state, event.t or side) })
    elseif kind == "sleep" then
        return Format(Text["{name} falls asleep."], { name = nameOf(state, event.t or side) })
    elseif kind == "wake" then
        return Format(Text["{name} wakes up."], { name = nameOf(state, event.t or side) })
    elseif kind == "skip" then
        local line = event.why == "sleep" and Text["{name} sleeps and skips the turn."] or Text["{name} is stunned and skips the turn."]
        return Format(line, { name = nameOf(state, event.t or side) })
    elseif kind == "silence" then
        return Format(Text["{name} is silenced for {turns} turns."], { name = nameOf(state, event.t), turns = event.turns or 0 })
    elseif kind == "taunt" then
        return Format(Text["{name} is taunted for {turns} turns."], { name = nameOf(state, event.t), turns = event.turns or 0 })
    elseif kind == "hot" then
        return Format(Text["{name} heals over the next {turns} turns."], { name = nameOf(state, side), turns = event.turns or 0 })
    elseif kind == "shield" then
        return Format(Text["{name} gets a shield of {amount}."], { name = nameOf(state, side), amount = event.hp or 0 })
    elseif kind == "guard" then
        return Format(Text["{name} braces for the next hit."], { name = nameOf(state, side) })
    elseif kind == "counter" then
        if event.d then
            return Format(Text["{name} strikes back: {target} loses {amount} health."], { name = nameOf(state, side),
                target = nameOf(state, event.t), amount = event.d })
        end
        return Format(Text["{name} waits to strike back."], { name = nameOf(state, side) })
    elseif kind == "charge" then
        return Format(Text["{name} gathers its strength."], { name = nameOf(state, side) })
    elseif kind == "mirror" then
        return Format(Text["{name} mirrors {move}."], { name = nameOf(state, side), move = entryName(event.mv, DuelMoves.MOVES) })
    elseif kind == "cleanse" then
        return Format(Text["{name} is cleansed."], { name = nameOf(state, side) })
    elseif kind == "dispel" then
        return Format(Text["{name} loses its raised stats and shield."], { name = nameOf(state, event.t) })
    elseif kind == "execute" then
        return Format(Text["{name} is finished off!"], { name = nameOf(state, event.t) })
    elseif kind == "field" then
        local info = addon.DuelAbilities.ELEMENT_INFO[event.element or ""]
        return Format(Text["The arena favours {element} for {turns} turns."], { element = info and info.name or "?", turns = event.turns or 0 })
    elseif kind == "fieldEnd" then
        return Text["The arena calms down."]
    elseif kind == "recoil" then
        return Format(Text["{name} loses {amount} health itself."], { name = nameOf(state, side), amount = event.d or 0 })
    elseif kind == "forceSwitch" then
        return Format(Text["{name} is blown into the fight!"], { name = nameOf(state, event.t, event.slot) })
    elseif kind == "resetCooldowns" then
        return Format(Text["{name}'s moves are all ready again."], { name = nameOf(state, side) })
    elseif kind == "burst" then
        return Format(Text["The affliction bursts: {name} loses {amount} health."], { name = nameOf(state, event.t), amount = event.d or 0 })
    elseif kind == "shatter" then
        return Format(Text["The shield shatters: {name} loses {amount} health."], { name = nameOf(state, event.t), amount = event.d or 0 })
    elseif kind == "cashIn" then
        return Format(Text["The stored healing strikes: {name} loses {amount} health."], { name = nameOf(state, event.t), amount = event.d or 0 })
    elseif kind == "splash" then
        return Format(Text["{name} is caught in it and loses {amount} health."], { name = nameOf(state, event.t, event.slot), amount = event.d or 0 })
    elseif kind == "feast" then
        return Format(Text["{name} feeds on the affliction."], { name = nameOf(state, side) })
    elseif kind == "passOn" then
        return Format(Text["{name} passes its afflictions to {target}."], { name = nameOf(state, side), target = nameOf(state, event.t) })
    elseif kind == "steal" then
        return Format(Text["{name} steals the raised stats of {target}."], { name = nameOf(state, side), target = nameOf(state, event.t) })
    elseif kind == "jam" then
        return Format(Text["{name} can't use {move} for {turns} more turns."], { name = nameOf(state, event.t),
            move = entryName(event.mv, DuelMoves.MOVES), turns = event.turns or 0 })
    elseif kind == "sacrifice" then
        return Format(Text["{name} gives everything."], { name = nameOf(state, side) })
    elseif kind == "block" then
        return Format(Text["{name} gets ready to block."], { name = nameOf(state, side) })
    elseif kind == "boost" then
        local stat = event.stat == "def" and Text["Defense"] or Text["Attack"]
        return Format(Text["{name}: {stat} {change} (now {now})."], { name = nameOf(state, event.t or side), stat = stat,
            change = ("%+d"):format(event.st or 0), now = ("%+d"):format(event.now or 0) })
    elseif kind == "heal" then
        return Format(Text["{name} heals {amount}."], { name = nameOf(state, side, event.slot), amount = event.d or 0 })
    elseif kind == "revive" then
        return Format(Text["{name} is back on its feet."], { name = nameOf(state, side, event.slot) })
    elseif kind == "faint" then
        return Format(Text["{name} faints."], { name = nameOf(state, side, event.slot) })
    elseif kind == "switch" or kind == "enter" then
        local name = nameOf(state, side, event.slot)
        if players[side] then return Format(Text["{player} sends out {name}!"], { player = players[side], name = name }) end
        return Format(Text["Go, {name}!"], { name = name })
    elseif kind == "win" then
        if event.s == "draw" then return Text["The duel ends in a draw."] end
        return Format(Text["Side {side} wins the duel."], { side = SIDE_LETTERS[event.s] or "?" })
    elseif kind == "lock" then
        return Format(Text["{name}: {move} is locked for {turns} more turns."], { name = nameOf(state, event.t),
            move = entryName(event.mv, DuelMoves.MOVES), turns = event.turns or 0 })
    elseif kind == "plague" then
        return Format(Text["The team of {name} decays for {turns} turns."], { name = nameOf(state, event.t), turns = event.turns or 0 })
    elseif kind == "garb" then
        return Format(GARB_LINES[event.form] or GARB_LINES[1], { name = nameOf(state, side) })
    elseif kind == "waitEnd" then
        return Format(Text["Over: {status}."], { status = Model.DUEL_STATUS_TITLES[event.what] or Escape(tostring(event.what)) })
    elseif WAIT_LINES[kind] then
        local line = WAIT_LINES[kind]
        local off = (event.d or event.on) and line[2] ~= nil
        local whose = off and line[4] or line[3]
        return Format(off and line[2] or line[1], { name = nameOf(state, whose == "t" and event.t or side, event.slot),
            n = event.uses or 0, amount = event.d or 0 })
    end
    return Format(Text["Duel event: {kind}"], { kind = Escape(tostring(kind)) })
end

------------------------------------------------------------------ the end

---@class DuelEndRow
---@field kind "victory"|"defeat"|"draw"|"cancelled"
---@field word string one word (or two) over the scene
---@field reason string|nil the line under it

local CANCEL_REASONS = {
    idle = Text["Nobody chose in time."],
    abort = Text["The duel was cancelled."], left = Text["The other side left the duel."],
    desync = Text["The two games disagreed."], combat = Text["Combat started."], timeout = Text["The time ran out."],
    expired = Text["Nobody answered the invite."], declined = Text["The invite was declined."],
    busy = Text["The other side was busy."], version = Text["Different addon versions."],
}

-- The result as `side` sees it (the bottom side; in "watch" side a).
---@param winner "a"|"b"|"draw"|nil
---@param why string|nil
---@param side "a"|"b"
---@return DuelEndRow
function Model.DuelEnd(winner, why, side)
    if not winner then
        return { kind = "cancelled", word = Text["Duel cancelled"], reason = CANCEL_REASONS[why or ""] }
    end
    local reason
    if why == "turns" then reason = Text["Round limit reached."]
    elseif why == "forfeit" then reason = winner == side and Text["The other side gave up."] or Text["You gave up."]
    elseif why == "timeout" then reason = Text["The time ran out."] end
    if winner == "draw" then return { kind = "draw", word = Text["Draw"], reason = reason } end
    if winner == side then return { kind = "victory", word = Text["Victory!"], reason = reason } end
    return { kind = "defeat", word = Text["Defeat"], reason = reason }
end

------------------------------------------------------------------ effect plans

Model.DUEL_HASTE_TEXTS = { quick = Text["Quick: speed +50%"], slow = Text["Slow: speed -30%"], first = Text["Always acts first"] }

-- How a move stands in the turn order when it is not an ordinary one, nil for an ordinary one.
---@param entry table|nil
---@return "quick"|"slow"|"first"|nil
function Model.DuelMoveHaste(entry)
    if not entry then return nil end
    if entry.first then return "first" end
    return (entry.speed == "quick" or entry.speed == "slow") and entry.speed or nil
end

-- Element colours (moves without an element are physical), from the ability catalog.
-- One line of a move's numbers: element, rarity, power, accuracy (below 100), cooldown. Nil for no move.
---@param entry table|nil a DuelMoves entry
---@return string|nil
function Model.DuelMoveStats(entry)
    if not entry then return nil end
    local DuelAbilities = addon.DuelAbilities
    local info = DuelAbilities.ELEMENT_INFO[entry.element or "physical"]
    local parts = { info and info.name or "?" }
    if entry.rarity then parts[#parts + 1] = DuelAbilities.RARITIES[entry.rarity].name end
    if (entry.power or 0) > 0 then parts[#parts + 1] = Format(Text["Power {n}"], { n = entry.power }) end
    if (entry.accuracy or 100) < 100 then parts[#parts + 1] = Format(Text["Accuracy {n}%"], { n = entry.accuracy }) end
    if (entry.cooldown or 0) > 0 then parts[#parts + 1] = Format(Text["Cooldown {n}"], { n = entry.cooldown }) end
    local haste = Model.DuelMoveHaste(entry)
    if haste then parts[#parts + 1] = Model.DUEL_HASTE_TEXTS[haste] end
    return table.concat(parts, " - ")
end

-- "Only: Beast, Demon" for an ability some creature types may learn, nil for one everybody may.
---@param entry table|nil
---@return string|nil
function Model.DuelLearnersText(entry)
    if not (entry and entry.learners) then return nil end
    local names = {}
    for index, name in ipairs(entry.learners) do names[index] = addon.DuelAbilities.TYPE_TEXTS[name] or name end
    return Format(Text["Only: {types}"], { types = table.concat(names, ", ") })
end

-- How a new move's numbers compare with an old one's, per stat: "better", "worse" or nil (same). More power and
-- accuracy are better, a shorter cooldown is better.
---@param old table|nil
---@param new table
---@return table<string, "better"|"worse"|nil>
function Model.DuelMoveCompare(old, new)
    local marks = {}
    local function mark(stat, oldValue, newValue, higherIsBetter)
        if oldValue == newValue then return end
        marks[stat] = ((newValue > oldValue) == higherIsBetter) and "better" or "worse"
    end
    old = old or {}
    mark("power", old.power or 0, new.power or 0, true)
    mark("accuracy", old.accuracy or 100, new.accuracy or 100, true)
    mark("cooldown", old.cooldown or 0, new.cooldown or 0, false)
    return marks
end

Model.DUEL_ELEMENT_COLORS = {}
for element, info in pairs(addon.DuelAbilities.ELEMENT_INFO) do Model.DUEL_ELEMENT_COLORS[element] = info.color end
local RED, GREEN, GREY, GOLD, BLUE = { 1, 0.25, 0.2 }, { 0.35, 1, 0.4 }, { 0.6, 0.6, 0.6 }, { 1, 0.82, 0.25 }, { 0.4, 0.6, 1 }
local WHITE, PURPLE = { 1, 1, 1 }, { 0.72, 0.45, 1 }
local SILVER = { 0.78, 0.84, 0.92 }

Model.DUEL_HIT_SECONDS = 1.2           -- cast, travel and impact of one hit at most
Model.DUEL_EXTRA_HIT_SECONDS = 0.35    -- each further hit of a multi hit
Model.DUEL_PARTICLE_BUDGET = 80        -- live particles in the battle view at most

-- the moments of a hit: cast, travel, impact (a legendary: a shorter cast, a 0.2 s slower travel, a shorter impact)
local TIMING = { cast = 0.3, travel = 0.3, impact = 0.6 }
local LEGENDARY_TIMING = { cast = 0.2, travel = 0.5, impact = 0.5 }

-- particle steps (and the spin) the "reduced" option drops (poses, numbers and icons stay)
Model.DUEL_PARTICLE_STEPS = { burst = true, ring = true, projectile = true, flash = true, edge = true, trail = true, spin = true }

-- statuses (and the dot kinds): their particles while they tick or start
Model.DUEL_STATUS_EFFECTS = {
    burn = { color = { 1, 0.45, 0.1 }, gravity = -120, count = 12 },      -- embers rising
    poison = { color = { 0.4, 0.95, 0.3 }, gravity = -60, count = 10 },   -- green bubbles
    bleed = { color = { 0.85, 0.08, 0.08 }, gravity = 260, count = 10 },  -- red drops falling
    decay = { color = { 0.55, 0.55, 0.5 }, gravity = -30, count = 10 },   -- grey motes
    sleep = { float = "z", color = { 0.7, 0.8, 1 } },
    stun = { stars = true, color = { 1, 0.9, 0.3 } },
    shield = { ring = true, color = { 0.5, 0.8, 1 } },
    field = { edge = true },
    silence = { color = PURPLE, gravity = 0, count = 10 },
    taunt = { glow = true, color = RED },
}

---@class DuelPlanContext
---@field entry? table the move (DuelMoves.MOVES) or item entry of the action
---@field damage? boolean the action deals damage (a hit event follows)
---@field extraHit? boolean a further hit of a multi hit
---@field mhp? integer the hit target's maximum health
---@field reduced? boolean "Battle effects: reduced"

---@class DuelPlanStep
---@field at number seconds from the start of the event
---@field kind string pose, spin, burst, ring, projectile, lunge, shake, number, flash, glow, icon, float, stars, die, revive, slideOut, slideIn, health, stages, edge, trail, team
---@field who? "user"|"target"|"scene"

---@class DuelPlan
---@field duration number
---@field steps DuelPlanStep[]

---@param steps DuelPlanStep[]
---@param step DuelPlanStep
local function add(steps, step) steps[#steps + 1] = step end

---@param entry table|nil
---@return string element, number[] colour, boolean legendary
local function look(entry)
    local element = entry and entry.element or "physical"
    return element, Model.DUEL_ELEMENT_COLORS[element] or Model.DUEL_ELEMENT_COLORS.physical, entry and entry.rarity == "legendary" or false
end

---@param scale number particle factor (2 for legendary)
---@param count integer
---@return integer
local function particles(scale, count) return math.floor(count * scale + 0.5) end

local PLANS = {}

-- move / item: the user casts (attack pose for physical damage, cast otherwise), the move's icon pops above it, then
-- the travel: a projectile for non-physical damage, a lunge for physical damage.
function PLANS.move(event, context)
    local steps = {}
    local entry = context.entry
    local element, color, legendary = look(entry)
    local timing = legendary and LEGENDARY_TIMING or TIMING
    local scale = legendary and 2 or 1
    local physicalDamage = context.damage and element == "physical"
    add(steps, { at = 0, kind = "pose", who = "user", pose = physicalDamage and "attack" or "cast" })
    if entry and entry.icon then add(steps, { at = 0, kind = "icon", who = "user", icon = entry.icon }) end
    add(steps, { at = 0, kind = "burst", who = "user", color = color, count = particles(scale, 10), speed = 90 })
    if legendary then add(steps, { at = 0, kind = "flash", who = "scene", color = color }) end
    if not context.damage then return { duration = timing.cast + 0.2, steps = steps } end
    if physicalDamage then
        add(steps, { at = timing.cast, kind = "lunge", who = "user", pixels = 20, duration = timing.travel })
    else
        add(steps, { at = timing.cast, kind = "projectile", who = "user", to = "target", color = color, size = 16,
            duration = timing.travel })
        add(steps, { at = timing.cast, kind = "trail", who = "user", to = "target", color = color, count = particles(scale, 4),
            duration = timing.travel })
    end
    return { duration = timing.cast + timing.travel, steps = steps }
end

function PLANS.item(event, context)
    local steps = {}
    add(steps, { at = 0, kind = "pose", who = "user", pose = "cast" })
    if context.entry and context.entry.icon then add(steps, { at = 0, kind = "icon", who = "user", icon = context.entry.icon }) end
    add(steps, { at = 0, kind = "burst", who = "user", color = GOLD, count = 12, speed = 90 })
    return { duration = 0.5, steps = steps }
end

-- the order of the round: the speed icon pops above whoever acts first, and the caption says why
function PLANS.order(event, context)
    return { duration = 0.6, steps = {
        { at = 0, kind = "icon", who = "user", icon = Model.DUEL_SPEED_ICONS[event.why == "first" and "first" or "speed"] },
        { at = 0, kind = "caption", who = "user" },
    } }
end

-- an action that is taken from its owner
function PLANS.lost(event, context)
    return { duration = 0.8, steps = {
        { at = 0, kind = "icon", who = "user", icon = Model.DUEL_LOST_ICON },
        { at = 0, kind = "caption", who = "user" },
        { at = 0, kind = "stages", who = "user" },
    } }
end

-- the impact: burst and ring, hurt pose, shake, the red number, the bar; a big hit: critical, double burst, flash; a
-- blocked hit: a clash and a shield ring, a grey number
function PLANS.hit(event, context)
    local steps = {}
    local _, color, legendary = look(context.entry)
    local impact = context.extraHit and Model.DUEL_EXTRA_HIT_SECONDS or (legendary and LEGENDARY_TIMING or TIMING).impact
    local scale = legendary and 2 or 1
    local critical = not event.blocked and (event.d or 0) >= 0.3 * math.max(1, context.mhp or event.d or 1)
    add(steps, { at = 0, kind = "health", who = "target", hp = event.hp })
    if context.entry and context.entry.show == "spin" then add(steps, { at = 0, kind = "spin", who = "user", duration = impact }) end
    if event.blocked then
        add(steps, { at = 0, kind = "clash", who = "target" })
        add(steps, { at = 0, kind = "ring", who = "target", color = BLUE, from = 20, to = 90 })
        add(steps, { at = 0, kind = "number", who = "target", text = "-" .. (event.d or 0), color = GREY })
        add(steps, { at = 0, kind = "pose", who = "target", pose = "dodge" })
        return { duration = impact, steps = steps }
    end
    add(steps, { at = 0, kind = "burst", who = "target", color = color, count = particles(scale, critical and 18 or 14), speed = 150 })
    add(steps, { at = 0, kind = "ring", who = "target", color = color, from = 16, to = critical and 120 or 80 })
    add(steps, { at = 0, kind = "pose", who = "target", pose = critical and "critical" or "hurt" })
    add(steps, { at = 0, kind = "shake", who = "target", pixels = 3 })
    add(steps, { at = 0, kind = "number", who = "target", text = "-" .. (event.d or 0), color = RED, big = critical })
    if critical then
        add(steps, { at = 0.12, kind = "burst", who = "target", color = WHITE, count = particles(scale, 8), speed = 200 })
        add(steps, { at = 0, kind = "flash", who = "scene", color = WHITE })
    end
    return { duration = impact, steps = steps }
end

function PLANS.miss(event, context)
    return { duration = TIMING.impact, steps = {
        { at = 0, kind = "pose", who = "target", pose = "dodge" },
        { at = 0, kind = "burst", who = "target", color = GREY, count = 8, speed = 60, gravity = -20 },
        { at = 0, kind = "icon", who = "target", icon = "Interface\\Icons\\Ability_Rogue_Feint" },
    } }
end

function PLANS.block(event, context)
    return { duration = 0.6, steps = {
        { at = 0, kind = "glow", who = "user", color = BLUE },
        { at = 0, kind = "ring", who = "user", color = BLUE, from = 30, to = 100 },
        { at = 0.1, kind = "stages", who = "user" },
    } }
end

-- stages: rising gold arrows (up) or sinking blue ones (down), then the plate's stage icons
function PLANS.boost(event, context)
    local up = (event.st or 0) >= 0
    return { duration = 0.6, steps = {
        { at = 0, kind = "burst", who = "target", color = up and GOLD or BLUE, count = 12, speed = 50, gravity = up and -160 or 160,
          spread = 0.6, path = "arrow" },
        { at = 0, kind = "glow", who = "target", color = up and GOLD or BLUE },
        { at = 0.2, kind = "stages", who = "target" },
    } }
end
PLANS.stage = PLANS.boost

function PLANS.heal(event, context)
    return { duration = 0.6, steps = {
        { at = 0, kind = "burst", who = "user", color = GREEN, count = 12, speed = 50, gravity = -140, slot = event.slot },
        { at = 0, kind = "health", who = "user", hp = event.hp, slot = event.slot },
        { at = 0, kind = "number", who = "user", text = "+" .. (event.d or 0), color = GREEN, slot = event.slot },
    } }
end
PLANS.lifesteal = PLANS.heal

-- a heal over time starts: rising green motes, then the plate's icon
function PLANS.hot(event, context)
    return { duration = 0.6, steps = {
        { at = 0, kind = "burst", who = "user", color = GREEN, count = 10, speed = 40, gravity = -100 },
        { at = 0, kind = "glow", who = "user", color = GREEN },
        { at = 0.2, kind = "stages", who = "user" },
    } }
end

function PLANS.revive(event, context)
    return { duration = 0.7, steps = {
        { at = 0, kind = "ring", who = "user", color = GOLD, from = 20, to = 110, slot = event.slot },
        { at = 0, kind = "revive", who = "user", slot = event.slot },
        { at = 0, kind = "health", who = "user", hp = event.hp, slot = event.slot },
        { at = 0, kind = "number", who = "user", text = "+" .. (event.hp or 0), color = GREEN, slot = event.slot },
    } }
end

function PLANS.faint(event, context)
    return { duration = 1.2, steps = {
        { at = 0, kind = "die", who = "user" },
        { at = 0.3, kind = "burst", who = "user", color = GREY, count = 14, speed = 70, gravity = 40 },
        { at = 0.3, kind = "team", who = "user" },
    } }
end

function PLANS.switch(event, context)
    return { duration = 0.9, steps = {
        { at = 0, kind = "slideOut", who = "user", duration = 0.35 },
        { at = 0.4, kind = "slideIn", who = "user", duration = 0.4, slot = event.slot },
        { at = 0.4, kind = "team", who = "user" },
    } }
end

-- the intro: the side's first companion slides in (no slide out)
function PLANS.enter(event, context)
    return { duration = 0.9, steps = {
        { at = 0, kind = "slideIn", who = "user", duration = 0.6, slot = event.slot },
        { at = 0, kind = "team", who = "user" },
    } }
end

function PLANS.win(event, context) return { duration = 0, steps = { { at = 0, kind = "result", who = "scene" } } } end

function PLANS.recoil(event, context)
    return { duration = 0.6, steps = {
        { at = 0, kind = "pose", who = "user", pose = "hurt" },
        { at = 0, kind = "health", who = "user", hp = event.hp },
        { at = 0, kind = "number", who = "user", text = "-" .. (event.d or 0), color = RED },
    } }
end

function PLANS.shield(event, context)
    return { duration = 0.6, steps = { { at = 0, kind = "ring", who = "user", color = { 0.5, 0.8, 1 }, from = 40, to = 90 },
        { at = 0, kind = "glow", who = "user", color = { 0.5, 0.8, 1 } }, { at = 0.2, kind = "stages", who = "user" } } }
end
PLANS.guard = PLANS.block

-- a status starts or ticks on its target (dot kinds burn/poison/bleed/decay, sleep, stun, silence, taunt)
local function statusPlan(name, who)
    return function(event, context)
        local style = Model.DUEL_STATUS_EFFECTS[(event.kind or name)] or Model.DUEL_STATUS_EFFECTS[name] or {}
        local steps = {}
        local target = who or "target"
        if style.float then add(steps, { at = 0, kind = "float", who = target, text = style.float, color = style.color })
        elseif style.stars then add(steps, { at = 0, kind = "stars", who = target, color = style.color })
        elseif style.glow then add(steps, { at = 0, kind = "glow", who = target, color = style.color })
        else add(steps, { at = 0, kind = "burst", who = target, color = style.color or GREY, count = style.count or 10, speed = 50,
            gravity = style.gravity or 0 }) end
        if event.d then
            add(steps, { at = 0, kind = "health", who = target, hp = event.hp })
            add(steps, { at = 0, kind = "number", who = target, text = "-" .. event.d, color = style.color or RED })
        end
        add(steps, { at = 0.2, kind = "stages", who = target })
        return { duration = 0.6, steps = steps }
    end
end
PLANS.dot = statusPlan("burn")
PLANS.stun = statusPlan("stun")
PLANS.sleep = statusPlan("sleep")
PLANS.silence = statusPlan("silence")
PLANS.taunt = statusPlan("taunt")

function PLANS.cleanse(event, context)
    return { duration = 0.6, steps = { { at = 0, kind = "burst", who = "user", color = WHITE, count = 12, speed = 60, gravity = -120 },
        { at = 0.2, kind = "stages", who = "user" } } }
end

-- a mirrored move: a silver ring on the opponent, a silver shard flies back to the user, the move's icon over it
function PLANS.mirror(event, context)
    local steps = {
        { at = 0, kind = "ring", who = "target", color = SILVER, from = 90, to = 20 },
        { at = 0.1, kind = "projectile", who = "target", color = SILVER, size = 14, duration = 0.3 },
        { at = 0.4, kind = "glow", who = "user", color = SILVER },
    }
    if context.entry and context.entry.icon then add(steps, { at = 0.4, kind = "icon", who = "user", icon = context.entry.icon }) end
    return { duration = 0.8, steps = steps }
end

function PLANS.dispel(event, context)
    return { duration = 0.6, steps = { { at = 0, kind = "ring", who = "target", color = WHITE, from = 90, to = 20 },
        { at = 0.2, kind = "stages", who = "target" } } }
end

function PLANS.execute(event, context)
    return { duration = 0.6, steps = { { at = 0, kind = "flash", who = "scene", color = RED },
        { at = 0, kind = "burst", who = "target", color = RED, count = 16, speed = 180 } } }
end

-- counter: ready (a glow and the plate icon) or struck back (a clash, the attacker hurt)
function PLANS.counter(event, context)
    if not event.d then
        return { duration = 0.6, steps = { { at = 0, kind = "glow", who = "user", color = RED }, { at = 0.2, kind = "stages", who = "user" } } }
    end
    return { duration = 0.6, steps = { { at = 0, kind = "clash", who = "user" }, { at = 0, kind = "pose", who = "user", pose = "attack" },
        { at = 0.1, kind = "pose", who = "target", pose = "hurt" }, { at = 0.1, kind = "health", who = "target", hp = event.hp },
        { at = 0.1, kind = "number", who = "target", text = "-" .. event.d, color = RED }, { at = 0.3, kind = "stages", who = "user" } } }
end

-- a turn taken by a stun or sleep: stars or z's over the one that skips
function PLANS.skip(event, context)
    local style = Model.DUEL_STATUS_EFFECTS[event.why == "sleep" and "sleep" or "stun"]
    local step = event.why == "sleep" and { at = 0, kind = "float", who = "target", text = style.float, color = style.color }
        or { at = 0, kind = "stars", who = "target", color = style.color }
    return { duration = 0.7, steps = { step, { at = 0.3, kind = "stages", who = "target" } } }
end

function PLANS.wake(event, context)
    return { duration = 0.4, steps = { { at = 0, kind = "pose", who = "target", pose = "dodge" }, { at = 0, kind = "stages", who = "target" } } }
end

function PLANS.fieldEnd(event, context)
    local color = Model.DUEL_ELEMENT_COLORS[event.element or ""] or GOLD
    return { duration = 0.4, steps = { { at = 0, kind = "edge", who = "scene", color = color }, { at = 0, kind = "field", who = "scene" } } }
end

function PLANS.charge(event, context)
    local _, color = look(context.entry)
    return { duration = 0.6, steps = { { at = 0, kind = "glow", who = "user", color = color },
        { at = 0, kind = "burst", who = "user", color = color, count = 10, speed = 40, gravity = -80 } } }
end

function PLANS.pierce(event, context)
    return { duration = 0.3, steps = { { at = 0, kind = "ring", who = "target", color = WHITE, from = 10, to = 60 } } }
end

function PLANS.field(event, context)
    local color = Model.DUEL_ELEMENT_COLORS[event.element or ""] or GOLD
    return { duration = 0.6, steps = { { at = 0, kind = "edge", who = "scene", color = color }, { at = 0.2, kind = "field", who = "scene" } } }
end

-- the user gives everything: a dark burst and its bar empties (its faint follows)
function PLANS.sacrifice(event, context)
    return { duration = 0.6, steps = { { at = 0, kind = "burst", who = "user", color = PURPLE, count = 18, speed = 120 },
        { at = 0, kind = "flash", who = "scene", color = PURPLE }, { at = 0.2, kind = "health", who = "user", hp = 0 } } }
end
PLANS.teamHeal = PLANS.heal
PLANS.selfDamage = PLANS.recoil
PLANS.selfStun = statusPlan("stun", "user")

function PLANS.forceSwitch(event, context)
    return { duration = 0.9, steps = {
        { at = 0, kind = "ring", who = "target", color = WHITE, from = 20, to = 100 },
        { at = 0, kind = "slideOut", who = "target", duration = 0.35 },
        { at = 0.4, kind = "slideIn", who = "target", duration = 0.4, slot = event.slot },
        { at = 0.4, kind = "team", who = "target" },
    } }
end

function PLANS.resetCooldowns(event, context)
    return { duration = 0.5, steps = { { at = 0, kind = "glow", who = "user", color = GOLD },
        { at = 0, kind = "ring", who = "user", color = GOLD, from = 80, to = 20 } } }
end

-- a payoff that deals damage of its own: something breaks off the target
---@param color number[]
local function payoffPlan(color)
    return function(event, context)
        return { duration = 0.7, steps = {
            { at = 0, kind = "ring", who = "target", color = color, from = 90, to = 20 },
            { at = 0.15, kind = "burst", who = "target", color = color, count = 18, speed = 170 },
            { at = 0.15, kind = "pose", who = "target", pose = "hurt" },
            { at = 0.15, kind = "health", who = "target", hp = event.hp },
            { at = 0.15, kind = "number", who = "target", text = "-" .. (event.d or 0), color = RED },
            { at = 0.3, kind = "stages", who = "target" }, { at = 0.3, kind = "stages", who = "user" },
        } }
    end
end
PLANS.burst = payoffPlan(GOLD)
PLANS.shatter = payoffPlan({ 0.5, 0.8, 1 })
PLANS.cashIn = payoffPlan(GREEN)

-- a hit on a companion that waits: only its bar changes, the ring shows where it came from
function PLANS.splash(event, context)
    return { duration = 0.4, steps = { { at = 0, kind = "ring", who = "target", color = RED, from = 60, to = 140 },
        { at = 0.1, kind = "health", who = "target", hp = event.hp, slot = event.slot } } }
end

-- something moves from the target to the user (or back for passOn)
---@param from "user"|"target"
---@param color number[]
local function handOverPlan(from, color)
    local to = from == "user" and "target" or "user"
    return function(event, context)
        return { duration = 0.7, steps = {
            { at = 0, kind = "projectile", who = from, color = color, size = 14, duration = 0.3 },
            { at = 0.3, kind = "glow", who = to, color = color },
            { at = 0.35, kind = "stages", who = "user" }, { at = 0.35, kind = "stages", who = "target" },
        } }
    end
end
PLANS.feast = handOverPlan("target", GREEN)
PLANS.passOn = handOverPlan("user", PURPLE)
PLANS.steal = handOverPlan("target", GOLD)

function PLANS.jam(event, context)
    return { duration = 0.6, steps = { { at = 0, kind = "ring", who = "target", color = GREY, from = 90, to = 20 },
        { at = 0.2, kind = "stages", who = "target" } } }
end

-- something is laid and waits: a glow on whoever carries it, then the plate's icon
---@param who "user"|"target"
---@param color number[]
---@param gravity number
local function layPlan(who, color, gravity)
    return function(event, context)
        return { duration = 0.6, steps = {
            { at = 0, kind = "glow", who = who, color = color },
            { at = 0, kind = "burst", who = who, color = color, count = 12, speed = 50, gravity = gravity },
            { at = 0.2, kind = "stages", who = who },
        } }
    end
end

-- what waited goes off on the event's target: `slot` names one that leaves or enters
---@param color number[]
local function goOffPlan(color)
    return function(event, context)
        local steps = {
            { at = 0, kind = "ring", who = "target", color = color, from = 90, to = 20 },
            { at = 0.1, kind = "burst", who = "target", color = color, count = 14, speed = 130 },
            { at = 0.3, kind = "stages", who = "target" }, { at = 0.3, kind = "stages", who = "user" },
        }
        if event.d then
            add(steps, { at = 0.1, kind = "pose", who = "target", pose = "hurt", slot = event.slot })
            add(steps, { at = 0.1, kind = "health", who = "target", hp = event.hp, slot = event.slot })
            add(steps, { at = 0.1, kind = "number", who = "target", text = "-" .. event.d, color = RED, slot = event.slot })
        end
        return { duration = 0.6, steps = steps }
    end
end

---@param lay fun(event: table, context: table): DuelPlan
---@param goOff fun(event: table, context: table): DuelPlan
local function waitPlan(lay, goOff)
    return function(event, context) return (event.d or event.on) and goOff(event, context) or lay(event, context) end
end

local LEAF, SMOKE, CRYSTAL, EMBER = { 0.35, 0.9, 0.3 }, { 0.5, 0.5, 0.55 }, { 0.6, 0.95, 0.9 }, { 1, 0.5, 0.12 }
PLANS.weaken = layPlan("target", PURPLE, 120)
PLANS.panic = waitPlan(layPlan("target", GREY, 0), goOffPlan(GREY))
PLANS.echo = waitPlan(layPlan("target", PURPLE, 0), goOffPlan(PURPLE))
PLANS.smoke = waitPlan(layPlan("user", SMOKE, -40), layPlan("user", SMOKE, -40))
PLANS.crystal = waitPlan(layPlan("user", CRYSTAL, 0), goOffPlan(CRYSTAL))
PLANS.coating = layPlan("user", LEAF, 60)
PLANS.bloodthirst = layPlan("user", RED, -80)
PLANS.vines = waitPlan(layPlan("target", LEAF, -60), goOffPlan(LEAF))
PLANS.jets = waitPlan(layPlan("target", EMBER, -120), goOffPlan(EMBER))
PLANS.stew = waitPlan(layPlan("user", GOLD, -60), PLANS.heal)
PLANS.pack = waitPlan(layPlan("user", RED, 0), goOffPlan(RED))
PLANS.plague = statusPlan("decay")
PLANS.lock = PLANS.jam
PLANS.garb = layPlan("user", PURPLE, -60)
function PLANS.waitEnd(event, context) return { duration = 0.2, steps = { { at = 0, kind = "stages", who = "user" } } } end

-- catalog effects that change a hit or a rule and have no event of their own (their hits, statuses and refusals have plans)
Model.DUEL_EFFECT_MODIFIERS = { requires = true, noRepeat = true, bonusVsStatus = true, multiHit = true, when = true, scale = true,
    bolts = true, strike = true, throw = true, rekindle = true, rotate = true }

Model.DUEL_PLANS = PLANS

-- The effect plan of one event: timed steps the view plays (UI/DuelView.lua). An unknown kind gets an empty plan
-- (the view shows its journal line only). With `context.reduced` the particle steps are left out.
---@param event table
---@param context? DuelPlanContext
---@return DuelPlan
function Model.DuelEffectPlan(event, context)
    context = context or {}
    local build = PLANS[event.k]
    local plan = build and build(event, context) or { duration = 0.3, steps = {}, unknown = true }
    if context.reduced then
        local kept = {}
        for _, step in ipairs(plan.steps) do if not Model.DUEL_PARTICLE_STEPS[step.kind] then kept[#kept + 1] = step end end
        plan.steps = kept
    end
    table.sort(plan.steps, function(left, right) return left.at < right.at end)
    return plan
end

-- The plan contexts of one action's events: the move entry, whether it deals damage, which hit is a further one, the
-- target's maximum health. `state` is the state after the action.
---@param events table[]
---@param state DuelState
---@param reduced? boolean
---@return DuelPlanContext[]
function Model.DuelPlanContexts(events, state, reduced)
    local contexts, entry, hits = {}, nil, 0
    local DuelMoves = addon.DuelMoves
    for index, event in ipairs(events) do
        if event.k == "move" or event.k == "mirror" then
            entry, hits = DuelMoves.MOVES[event.mv], 0
        elseif event.k == "order" or event.k == "lost" or event.k == "switch" then
            entry, hits = nil, 0
        elseif event.k == "item" then
            entry, hits = DuelMoves.ITEMS[event.id], 0
            local item = addon.Items.Get(event.id)
            if item and item.icon and entry then entry = { icon = item.icon, element = entry.element, rarity = entry.rarity } end
        end
        local damage = false
        if event.k == "move" or event.k == "item" or event.k == "mirror" then
            for later = index + 1, #events do
                local laterKind = events[later].k
                if laterKind == "move" or laterKind == "item" or laterKind == "mirror" or laterKind == "switch" or laterKind == "lost" then break end
                if laterKind == "hit" then damage = true break end
            end
        end
        local context = { entry = entry, damage = damage, reduced = reduced }
        if event.k == "hit" then
            hits = hits + 1
            context.extraHit = hits > 1
            local team = state.sides[event.t]
            context.mhp = team and team.team[team.active].mhp or nil
        end
        contexts[index] = context
    end
    return contexts
end

-- Seconds a list of events plays (the view's lock on input lasts this long).
---@param events table[]
---@param state DuelState
---@return number
function Model.DuelPlaySeconds(events, state)
    local contexts, total = Model.DuelPlanContexts(events, state), 0
    for index, event in ipairs(events) do total = total + Model.DuelEffectPlan(event, contexts[index]).duration end
    return total
end

-- The side whose model is at the bottom (seen from behind): mine; both mine or none (watch): side a.
---@param mySides table<string, boolean>
---@return "a"|"b"
function Model.DuelBottomSide(mySides)
    if mySides.b and not mySides.a then return "b" end
    return "a"
end

Model.DuelOtherSide = other
