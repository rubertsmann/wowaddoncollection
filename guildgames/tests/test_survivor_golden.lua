-- Survivor golden runs: the rules play every recorded bot run exactly as recorded (tests/fixtures/survivor_golden.lua,
-- written by tools/survivor_golden.lua). A difference means the rules changed behaviour.
local Golden = dofile("tests/survivor_golden_run.lua")
local fixture = dofile("tests/fixtures/survivor_golden.lua")

return {
    ["survivor golden runs replay exactly"] = function(harness)
        local Survivor = harness.addon().Survivor
        harness.equal(#fixture, #Golden.BOTS * #Golden.SEEDS, "one recorded run per bot and seed")
        for _, recorded in ipairs(fixture) do
            local lines = Golden.Lines(Survivor, recorded.bot, recorded.seed)
            local label = recorded.bot .. " seed " .. recorded.seed
            for index, line in ipairs(recorded.lines) do
                if lines[index] ~= line then
                    error(string.format("%s sample %d differs:\n  recorded %s\n  now      %s", label, index, line,
                        tostring(lines[index])), 0)
                end
            end
            harness.equal(#lines, #recorded.lines, label .. ": sample count")
        end
    end,
}
