-- Records fights: each recommendation change and each cast, and whether the cast was the recommended spell.
-- PURE Lua: no WoW calls. Fights are kept in the saved table, newest last.
local _, addon = ...

local Journal = {}
addon.Journal = Journal

Journal.MAX_FIGHTS = 5
Journal.MAX_ENTRIES = 400
-- A cast right after the recommendation moved on still counts for the spell recommended just before.
Journal.GRACE_SECONDS = 0.5

---@param fights table[] saved list of fights
---@param now number
---@param profileName string
---@return table fight
function Journal.Start(fights, now, profileName)
    local fight = { start = now, profile = profileName, entries = {}, casts = 0, matched = 0, other = 0 }
    fights[#fights + 1] = fight
    while #fights > Journal.MAX_FIGHTS do table.remove(fights, 1) end
    return fight
end

local function add(fight, entry)
    if #fight.entries < Journal.MAX_ENTRIES then fight.entries[#fight.entries + 1] = entry end
end

---@param fight table
---@param now number
---@param name string|nil the recommended spell's name, nil when no rule passes
function Journal.Recommend(fight, now, name)
    if name == fight.current then return end
    fight.previous, fight.previousUntil = fight.current, now
    fight.current = name
    add(fight, { t = now - fight.start, rec = name or "-" })
end

-- A cast of the player. `inRotation` says whether any rule of the profile uses this spell.
---@param fight table
---@param now number
---@param name string
---@param inRotation boolean
---@return boolean|nil matched nil for a spell outside the rotation
function Journal.Cast(fight, now, name, inRotation)
    local matched
    if inRotation then
        matched = name == fight.current
            or (name == fight.previous and fight.previousUntil and now - fight.previousUntil <= Journal.GRACE_SECONDS) or false
        fight.casts = fight.casts + 1
        if matched then fight.matched = fight.matched + 1 end
    else
        fight.other = fight.other + 1
    end
    add(fight, { t = now - fight.start, cast = name, expected = fight.current or "-", matched = matched })
    return matched
end

---@param fight table
---@param now number
function Journal.Stop(fight, now) fight.duration = now - fight.start end

---@param fight table
---@return string
function Journal.Summary(fight)
    local percent = fight.casts > 0 and math.floor(fight.matched * 100 / fight.casts + 0.5) or 0
    return ("%s, %d s: %d of %d rotation casts as recommended (%d%%), %d other casts"):format(fight.profile or "?",
        math.floor((fight.duration or 0) + 0.5), fight.matched, fight.casts, percent, fight.other)
end

-- One line per entry: "  3.4 s  shown: Stormstrike" or "  3.9 s  cast:  Stormstrike  ok".
---@param fight table
---@return string[]
function Journal.Lines(fight)
    local lines = {}
    for _, entry in ipairs(fight.entries) do
        if entry.rec then
            lines[#lines + 1] = ("%6.1f s  shown: %s"):format(entry.t, entry.rec)
        else
            local verdict = entry.matched == nil and "(not in the rotation)"
                or (entry.matched and "as recommended" or ("but " .. entry.expected .. " was shown"))
            lines[#lines + 1] = ("%6.1f s  cast:  %s  %s"):format(entry.t, entry.cast, verdict)
        end
    end
    return lines
end
