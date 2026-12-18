-- The in-game change log (Core/Data/ChangeLog.lua) stays in step with CHANGELOG.md and the TOC version, and its
-- lines stay short enough for the window.
local function slurp(path)
    local handle = assert(io.open(path, "rb"), path)
    local text = handle:read("*a"); handle:close()
    return text
end

-- the "## x.y.z" headings of CHANGELOG.md in file order ("## Unreleased" has no version and is skipped)
local function changelogVersions()
    local versions = {}
    for version in slurp("CHANGELOG.md"):gmatch("\n## (%d+%.%d+%.%d+)") do versions[#versions + 1] = version end
    return versions
end

local MAXIMUM_LINE, MAXIMUM_LINES = 90, 5

return {
    ["change log: every CHANGELOG.md version has an entry, in the same order"] = function(harness)
        local entries = harness.addon().ChangeLog.ENTRIES
        local versions = changelogVersions()
        harness.truthy(#versions >= 40, "found only " .. #versions .. " versions in CHANGELOG.md: the pattern is broken")
        for index, version in ipairs(versions) do
            harness.equal(entries[index] and entries[index].version, version,
                "Core/Data/ChangeLog.lua entry " .. index .. " (add the short entry for every released version)")
        end
        harness.equal(#entries, #versions, "Core/Data/ChangeLog.lua has entries CHANGELOG.md does not")
    end,

    ["change log: the newest entry is the TOC version"] = function(harness)
        local tocVersion = slurp("GuildGames.toc"):match("## Version:%s*([%d%.]+)")
        harness.equal(harness.addon().ChangeLog.ENTRIES[1].version, tocVersion, "newest change log entry")
    end,

    ["change log: every entry has 1-5 short lines and a valid date"] = function(harness)
        local addon = harness.addon()
        for _, entry in ipairs(addon.ChangeLog.ENTRIES) do
            harness.truthy(#entry.lines >= 1 and #entry.lines <= MAXIMUM_LINES, entry.version .. ": " .. #entry.lines .. " lines")
            harness.truthy(entry.date and entry.date:match("^%d%d%d%d%-%d%d%-%d%d$"), entry.version .. ": date " .. tostring(entry.date))
            for _, line in ipairs(entry.lines) do
                harness.truthy(#line <= MAXIMUM_LINE, entry.version .. ": line too long: " .. line)
                harness.truthy(not line:find("|", 1, true), entry.version .. ": no escape codes: " .. line)
            end
        end
    end,

    ["change log: every entry's date is the CHANGELOG.md date of its version"] = function(harness)
        local dates = {}
        for version, date in slurp("CHANGELOG.md"):gmatch("\n## (%d+%.%d+%.%d+) %((%d%d%d%d%-%d%d%-%d%d)") do dates[version] = date end
        for _, entry in ipairs(harness.addon().ChangeLog.ENTRIES) do
            harness.equal(entry.date, dates[entry.version], entry.version .. ": date")
        end
    end,

    ["change log: rows are a version header followed by its lines, newest first"] = function(harness)
        local ChangeLog = harness.addon().ChangeLog
        local rows = ChangeLog.Rows({
            { version = "2.0.0", date = "2026-12-03", lines = { "a", "b" } },
            { version = "0.1.0", lines = { "c" } },   -- no date: still a header
        })
        harness.equal(#rows, 5)
        harness.equal(rows[1].kind, "version"); harness.equal(rows[1].text, "2.0.0"); harness.equal(rows[1].date, "2026-12-03")
        harness.equal(rows[2].kind, "line"); harness.equal(rows[3].text, "b")
        harness.equal(rows[4].kind, "version"); harness.equal(rows[4].date, nil)
        harness.equal(rows[5].text, "c")
        harness.equal(#ChangeLog.Rows(nil), 0)
        harness.equal(#ChangeLog.Rows({}), 0)
    end,
}
