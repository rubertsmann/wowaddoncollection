-- The Start buttons of the active challenge card and of the perfect circle row: every state from the run's real facts
-- (Model.ChallengeStartState, Model.CircleStartState), pure.
local NOW = 1796601600 + 3600

local function facts(overrides)
    local result = { now = NOW, minutes = 5, grouped = false, circle = false }
    for key, value in pairs(overrides or {}) do result[key] = value end
    return result
end

return {
    ["start state: ready shows Start, on, the rule in the status line"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local view = addon.Model.ChallengeStartState(facts())
        harness.equal(view.state, "ready"); harness.equal(view.label, "Start"); harness.equal(view.enabled, true)
        harness.truthy(view.status:find("5 minutes", 1, true), view.status)
        harness.equal(view.tooltip, nil)
    end,

    ["start state: the countdown shows 3, 2, 1 on the button and in the status line, off"] = function(harness)
        local addon = harness.addon({ now = NOW })
        for seconds = 3, 1, -1 do
            local view = addon.Model.ChallengeStartState(facts({ countdown = seconds }))
            harness.equal(view.state, "countdown"); harness.equal(view.label, tostring(seconds)); harness.equal(view.enabled, false)
            harness.truthy(view.status:find(tostring(seconds), 1, true), view.status)
        end
        harness.equal(addon.Model.ChallengeStartState(facts({ countdown = 0 })).state, "ready", "Go! with no run yet: not stuck on 0")
    end,

    ["start state: a running run reads Running with its time left (also after a /reload: only the run's facts count)"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local view = addon.Model.ChallengeStartState(facts({ running = { endsAt = NOW + 125, score = 7 } }))
        harness.equal(view.state, "running"); harness.equal(view.label, "Running"); harness.equal(view.enabled, false)
        harness.truthy(view.status:find("2:05", 1, true), view.status)
        harness.truthy(view.status:find("7", 1, true), view.status)
        local over = addon.Model.ChallengeStartState(facts({ running = { endsAt = NOW - 3, score = 7 } }))
        harness.truthy(over.status:find("0:00", 1, true), "never a negative time: " .. over.status)
    end,

    ["start state: after the run Done, off, the score and rank in the status line"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local view = addon.Model.ChallengeStartState(facts({ run = { score = 12 }, rank = 2, grouped = true }))
        harness.equal(view.state, "done", "done beats grouped"); harness.equal(view.label, "Done"); harness.equal(view.enabled, false)
        harness.truthy(view.status:find("12", 1, true) and view.status:find("#2", 1, true), view.status)
        harness.truthy(view.tooltip, "the reason is in the tooltip")
    end,

    ["start state: grouped reads Solo only with the reason in the tooltip, also over a countdown still shown"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local view = addon.Model.ChallengeStartState(facts({ grouped = true }))
        harness.equal(view.state, "grouped"); harness.equal(view.label, "Solo only"); harness.equal(view.enabled, false)
        harness.truthy(view.tooltip and view.tooltip:find("solo", 1, true), tostring(view.tooltip))
        local joined = addon.Model.ChallengeStartState(facts({ grouped = true, countdown = 2 }))
        harness.equal(joined.state, "grouped", "a group in second 2 of the countdown: not stuck on 2")
        harness.equal(joined.label, "Solo only")
    end,

    ["start state: a circle attempt keeps the run's Start off with the reason"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local view = addon.Model.ChallengeStartState(facts({ circle = true }))
        harness.equal(view.state, "circle"); harness.equal(view.label, "Start"); harness.equal(view.enabled, false)
        harness.truthy(view.tooltip, "the reason is in the tooltip")
    end,

    ["circle state: Start, countdown digit, Stop, off during the run or grouped"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local Model = addon.Model
        local ready = Model.CircleStartState({})
        harness.equal(ready.state, "ready"); harness.equal(ready.label, "Start"); harness.equal(ready.enabled, true)
        local counting = Model.CircleStartState({ countdown = 2 })
        harness.equal(counting.state, "countdown"); harness.equal(counting.label, "2"); harness.equal(counting.enabled, false)
        harness.equal(Model.CircleStartState({ countdown = 0 }).label, "1", "never a 0 on the button")
        local attempt = Model.CircleStartState({ attempt = true, blocked = "grouped" })
        harness.equal(attempt.state, "attempt"); harness.equal(attempt.label, "Stop"); harness.equal(attempt.enabled, true,
            "an attempt can always be stopped")
        for _, reason in ipairs({ "run", "grouped" }) do
            local blocked = Model.CircleStartState({ blocked = reason })
            harness.equal(blocked.state, "blocked", reason); harness.equal(blocked.enabled, false, reason)
            harness.truthy(blocked.tooltip, reason)
        end
    end,

    ["start state: every button word has a short German text (the run's 120 px button, the circle's 66 px)"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local german = addon.Locale.strings.deDE
        for key, limit in pairs({ ["Start"] = 9, ["Stop"] = 9, ["Running"] = 9, ["Done"] = 18, ["Solo only"] = 18 }) do
            local text = german[key]
            harness.truthy(text, "deDE has " .. key)
            harness.truthy(#text <= limit, ("%s -> %s is too long for its button"):format(key, text))
        end
        harness.truthy(german["The run starts in {seconds}..."], "deDE has the countdown status")
    end,
}
