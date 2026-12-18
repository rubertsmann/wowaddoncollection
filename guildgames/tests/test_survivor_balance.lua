-- Survivor balance: the seeded bots of tests/survivor_bots.lua on the first 40 seeds. Every run of every bot ends
-- before 30:00, and the best bot's mean return per staked coin stays within 5 points of the baseline measured on the
-- same seeds with five level-up cards (tools/survivor_balance.lua prints the 200-seed numbers).
local NOW = 1794873600   -- 2026-11-17 00:00 UTC
local SEEDS = 40
local BASELINE_BEST_RETURN = 1.114    -- weapon-first, seeds 1-40, with five level-up cards (above 1: the best play profits)

return {
    ["survivor balance: every bot run ends before 30:00; the best return rises at most 5 points"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local bots = assert(loadfile("tests/survivor_bots.lua"))()
        local best = 0
        for _, name in ipairs(bots.ORDER) do
            local summary = bots.Measure(Survivor, name, SEEDS, 1)
            harness.truthy(summary.longest < bots.LIMIT, name .. ": a run lasted " .. summary.longest .. " s")
            best = math.max(best, summary.returnPerStake)
        end
        harness.truthy(best <= BASELINE_BEST_RETURN + 0.05, "best return per stake " .. best)
    end,
}
