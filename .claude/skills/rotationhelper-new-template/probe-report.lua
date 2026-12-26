-- Prints the newest probe run of a RotationHelperExtreme SavedVariables file as the in-game report would.
-- Run from the rotationhelperextreme folder:
--   luajit ../.claude/skills/rotationhelper-new-template/probe-report.lua "<SavedVariables file>" [pattern]
-- `pattern` (a Lua pattern) keeps only matching report lines, e.g. "identity" or "group_".
local file, pattern = arg[1], arg[2]
assert(file, "usage: probe-report.lua <SavedVariables file> [pattern]")
assert(loadfile(file))()
local db = RotationHelperExtremeDevDB or RotationHelperExtremeDB
assert(db and db.probe and db.probe.runs and #db.probe.runs > 0, "no probe run in " .. file)
local addon = {}
assert(loadfile("Core/Probe/Tally.lua"))("RotationHelperExtreme", addon)
local run = db.probe.runs[#db.probe.runs]
local context
for _, line in ipairs(addon.Tally.ReportLines(run, {})) do
    if line:match("^%[") then context = line end
    if not pattern or line:find(pattern) then
        print((line:match("^  ") and context and (context .. " ") or "") .. line)
    end
end
