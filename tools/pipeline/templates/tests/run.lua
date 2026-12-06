-- Offline tests: luajit tests/run.lua   (from the {{FOLDER}} folder). Ends with "N passed, M failed".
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
    assert(loadfile("Core/Base/Init.lua"))("{{NAME}}", addon)
    _G.GetAddOnMetadata = nil
    return addon
end

local tests = {}

tests["every file the TOC lists exists"] = function()
    for _, file in ipairs(tocFiles("{{NAME}}.toc")) do assert(read(file), "{{NAME}}.toc lists a missing file: " .. file) end
end

tests["Init.lua's fallbackVersion equals the TOC version"] = function()
    local toc = read("{{NAME}}.toc"):match("## Version:%s*(%S+)")
    local fallback = read("Core/Base/Init.lua"):match('fallbackVersion = "([^"]+)"')
    assert(toc == fallback, ("TOC %s, fallbackVersion %s"):format(tostring(toc), tostring(fallback)))
end

tests["live build: live SavedVariables and slash command"] = function()
    local addon = loadInit({ Version = "1.0.0" })
    assert(addon.VERSION == "1.0.0" and not addon.IS_DEVELOPMENT_BUILD)
    assert(addon.DB_NAME == "{{NAME}}DB" and addon.SLASH == "{{SLASH}}")
end

tests["dev build: own SavedVariables and slash command"] = function()
    local addon = loadInit({ Version = "1.0.0-dev", ["X-Build"] = "dev" })
    assert(addon.IS_DEVELOPMENT_BUILD and addon.DB_NAME == "{{NAME}}DevDB" and addon.SLASH == "{{SLASH}}d")
end

tests["the generated {{NAME}}-Dev.toc (when present) lists the same files"] = function()
    if not read("{{NAME}}-Dev.toc") then return end
    assert(table.concat(tocFiles("{{NAME}}-Dev.toc"), "\n") == table.concat(tocFiles("{{NAME}}.toc"), "\n"),
        "{{NAME}}-Dev.toc is stale: python tools/pipeline/deploy.py {{FOLDER}} (from the repo root), then restart the game")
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
