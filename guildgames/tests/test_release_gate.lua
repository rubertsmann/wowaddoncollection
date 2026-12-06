-- The release gate: a TOC version newer than the last release without challenges needs the in-game validation
-- (features/083 status done) and the throwaway challenge probe removed. Reads the files on disk.
local LAST_WITHOUT_CHALLENGES = { 1, 2, 1 }
local VALIDATION_SPEC = "features/083-challenges-in-game-validation-and-release-gate/spec.md"
local PROBE_FILE = "UI/ChallengeProbe.lua"

local function readFile(path)
    local file = io.open(path, "rb")
    if not file then return nil end
    local text = file:read("*a"); file:close()
    return text
end

-- the "## Version: x.y.z" of a TOC text (CRLF or LF), as numbers, or nil
local function tocVersion(text)
    local major, minor, patch = tostring(text):match("\n?## Version:%s*(%d+)%.(%d+)%.(%d+)%s*\r?\n")
    if not major then return nil end
    return { tonumber(major), tonumber(minor), tonumber(patch) }
end

local function newer(version, than)
    for index = 1, 3 do
        if version[index] ~= than[index] then return version[index] > than[index] end
    end
    return false
end

-- the problems that block a release of `tocText`, given the spec text and whether the probe exists
local function blockers(tocText, specText, probeExists)
    local version = tocVersion(tocText)
    if not version then return { "the TOC has no readable ## Version line" } end
    if not newer(version, LAST_WITHOUT_CHALLENGES) then return {} end
    local found = {}
    if not tostring(specText):match("\n%- Status: done%s*\r?\n") then found[#found + 1] = "feature 083 (in-game validation) is not done" end
    if probeExists then found[#found + 1] = PROBE_FILE .. " still exists" end
    if tostring(tocText):find("ChallengeProbe", 1, true) then found[#found + 1] = "the TOC still lists ChallengeProbe" end
    return found
end

return {
    ["release gate: a version with challenges ships only after the validation is done and the probe is gone"] = function(harness)
        local toc, spec = readFile("GuildGames.toc"), readFile(VALIDATION_SPEC)
        local problems = blockers(toc, spec, readFile(PROBE_FILE) ~= nil)
        harness.equal(#problems, 0, table.concat(problems, "; "))
    end,

    ["release gate: the rule itself (1.3.0 blocked until done, 1.2.1 free, CRLF read, no version fails)"] = function(harness)
        local open = "# spec\n- Status: in-progress\n"
        local done = "# spec\r\n- Status: done\r\n"
        harness.equal(#blockers("## Title: G\n## Version: 1.2.1\n", open, true), 0, "the released version is free")
        harness.equal(#blockers("## Title: G\r\n## Version: 1.3.0\r\nUI/ChallengeProbe.lua\r\n", open, true), 3)
        harness.equal(#blockers("## Version: 1.3.0\n", done, true), 1, "the probe alone still blocks")
        harness.equal(#blockers("## Version: 1.3.0\r\n", done, false), 0, "done and clean: free")
        harness.equal(#blockers("## Title: G\n", done, false), 1, "no version line fails loudly")
        harness.equal(#blockers("## Version: 2.0.0\n", "- Status: done-ish\n", false), 1, "only an exact done counts")
    end,
}
