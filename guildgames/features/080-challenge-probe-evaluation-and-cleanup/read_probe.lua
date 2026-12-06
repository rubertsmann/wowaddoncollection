-- Dev reading aid (not shipped): prints the passive challenge probe's results from the dev SavedVariables.
--   luajit features/080-challenge-probe-evaluation-and-cleanup/read_probe.lua "<...>/SavedVariables/GuildGames-Dev.lua"
local path = assert(arg[1], "usage: read_probe.lua <GuildGames-Dev.lua>")
dofile(path)
local probe = GuildGamesDevDB and GuildGamesDevDB.challengeProbe
if type(probe) ~= "table" or type(probe.counters) ~= "table" then print("no passive probe data in " .. path) return end
local counters = probe.counters

-- counters whose key starts with `prefix`, sorted
local function block(title, prefix)
    print("== " .. title)
    local keys = {}
    for key in pairs(counters) do if key:sub(1, #prefix) == prefix then keys[#keys + 1] = key end end
    table.sort(keys)
    if #keys == 0 then print("   (no data)") end
    for _, key in ipairs(keys) do print(("   %-40s %d"):format(key, counters[key])) end
end

local function ring(name, filter)
    local shown = 0
    for _, line in ipairs(probe[name] or {}) do
        if not filter or line:find(filter, 1, true) then print("   " .. line); shown = shown + 1 end
    end
    if shown == 0 then print("   (no lines)") end
end

print(("sessions=%s kills=%d jumps=%d events=%d"):format(tostring(probe.sessions), #(probe.kills or {}),
    #(probe.jumps or {}), #(probe.events or {})))

-- E1: chains per window, only from gaps under 5 s (separate pulls do not count)
print("== E1 kill gaps and chains")
local gaps = {}
for _, line in ipairs(probe.kills or {}) do
    local gap = tonumber(line:match("gap=([%d%.]+)"))
    gaps[#gaps + 1] = gap or false   -- false: first kill of a session
end
block("E1 gap buckets", "killGap.")
for _, window in ipairs({ 0.5, 1.0, 1.5, 2.0, 3.0 }) do
    local longest, current, chains = 1, 1, 0
    for _, gap in ipairs(gaps) do
        if gap and gap <= window then current = current + 1
        else
            if current >= 2 then chains = chains + 1 end
            current = 1
        end
        if current > longest then longest = current end
    end
    if current >= 2 then chains = chains + 1 end
    print(("   window %.1f s: longest chain %d, chains of 2+ %d"):format(window, #gaps > 0 and longest or 0, chains))
end
local close = {}
for _, gap in ipairs(gaps) do if gap and gap < 5 then close[#close + 1] = gap end end
table.sort(close)
print("   gaps under 5 s (sorted): " .. (#close > 0 and table.concat((function()
    local out = {} for index, gap in ipairs(close) do out[index] = ("%.2f"):format(gap) end return out end)(), " ") or "none"))

block("E2 combat target reads", "combatTarget.")
block("E2 reads at the kill (live)", "killLive.")
block("E2 stored in the collection at the kill", "killStored.")
print("== E2 kill lines with a secret or missing value")
ring("kills", "secret")

print("== E3 steps per movement state (samples, moving, yards, largest step)")
local states = {}
for state in pairs(probe.steps or {}) do states[#states + 1] = state end
table.sort(states)
if #states == 0 then print("   (no data)") end
for _, state in ipairs(states) do
    local entry = probe.steps[state]
    local average = entry.moving > 0 and entry.yards / entry.moving or 0
    print(("   %-10s n=%-6d moving=%-6d yards=%-9.1f avgStep=%-5.2f max=%.2f"):format(state, entry.n, entry.moving,
        entry.yards, average, entry.max))
end
block("E3/E4 position reads", "position.")

print("== E4 jumps, instance changes, first sample after loading")
block("E4 jump counts", "jump.")
ring("jumps")
block("E4 loading events", "event.LOADING_SCREEN")

print("== E5 group events")
block("E5 event counts", "event.GROUP")
ring("events", "GROUP_")
ring("events", "PARTY_INVITE")

block("E6 dialogs", "dialog.")
block("E7 guild chat (manual)", "chat.")
ring("events", "chat ")
