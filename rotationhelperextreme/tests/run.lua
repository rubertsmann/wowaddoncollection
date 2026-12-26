-- Offline tests: luajit tests/run.lua   (from the rotationhelperextreme folder). Ends with "N passed, M failed".
local function read(path)
    local handle = io.open(path, "rb")
    if not handle then return nil end
    local text = handle:read("*a"); handle:close(); return text
end

local function tocFiles(path)
    local files = {}
    for line in (read(path) or ""):gmatch("[^\r\n]+") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" and not line:find("^#") then files[#files + 1] = (line:gsub("\\", "/")) end
    end
    return files
end

local function loadInit(metadata)
    _G.GetAddOnMetadata = metadata and function(_, field) return metadata[field] end or nil
    local addon = {}
    assert(loadfile("Core/Base/Init.lua"))("RotationHelperExtreme", addon)
    _G.GetAddOnMetadata = nil
    return addon
end

local tests = {}

tests["every file the TOC lists exists"] = function()
    for _, file in ipairs(tocFiles("RotationHelperExtreme.toc")) do assert(read(file), "RotationHelperExtreme.toc lists a missing file: " .. file) end
end

tests["Init.lua's fallbackVersion equals the TOC version"] = function()
    local toc = read("RotationHelperExtreme.toc"):match("## Version:%s*(%S+)")
    local fallback = read("Core/Base/Init.lua"):match('fallbackVersion = "([^"]+)"')
    assert(toc == fallback, ("TOC %s, fallbackVersion %s"):format(tostring(toc), tostring(fallback)))
end

tests["live build: live SavedVariables and slash command"] = function()
    local addon = loadInit({ Version = "1.0.0" })
    assert(addon.VERSION == "1.0.0" and not addon.IS_DEVELOPMENT_BUILD)
    assert(addon.DB_NAME == "RotationHelperExtremeDB" and addon.SLASH == "shh")
end

tests["dev build: own SavedVariables and slash command"] = function()
    local addon = loadInit({ Version = "1.0.0-dev", ["X-Build"] = "dev" })
    assert(addon.IS_DEVELOPMENT_BUILD and addon.DB_NAME == "RotationHelperExtremeDevDB" and addon.SLASH == "shhd")
end

tests["the generated RotationHelperExtreme-Dev.toc (when present) lists the same files"] = function()
    if not read("RotationHelperExtreme-Dev.toc") then return end
    assert(table.concat(tocFiles("RotationHelperExtreme-Dev.toc"), "\n") == table.concat(tocFiles("RotationHelperExtreme.toc"), "\n"),
        "RotationHelperExtreme-Dev.toc is stale: python tools/pipeline/deploy.py rotationhelperextreme (from the repo root), then restart the game")
end

-- tests/test_<name>.lua files each return { ["test name"] = function(harness) ... end }
local harness = {}
function harness.equal(actual, expected, message)
    if actual ~= expected then
        error((message and message .. ": " or "") .. ("expected %s, got %s"):format(tostring(expected), tostring(actual)), 2)
    end
end
function harness.truthy(value, message)
    if not value then error(message or "expected a true value", 2) end
end
local TEST_FILES = { "tests/test_tally.lua", "tests/test_api.lua", "tests/test_engine.lua", "tests/test_comments.lua" }
for _, path in ipairs(TEST_FILES) do
    for name, test in pairs(assert(loadfile(path))()) do
        assert(not tests[name], "two tests named " .. name)
        tests[name] = function() test(harness) end
    end
end

local names = {}
for name in pairs(tests) do names[#names + 1] = name end
table.sort(names)
local passed, failed = 0, 0
for _, name in ipairs(names) do
    local ok, problem = pcall(tests[name])
    if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. "\n     " .. tostring(problem)) end
end
print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
