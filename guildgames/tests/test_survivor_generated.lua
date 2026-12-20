-- Core/Minigames/Survivor.lua is generated from guildgames/survivor (TypeScript): its header carries the FNV-1a checksum
-- of its own body and of the sources it came from (survivor/scripts/build.mjs). A hand edit of the Lua or a source change
-- without `npm run build` fails here.
local GENERATED = "Core/Minigames/Survivor.lua"
local HEADER_END = "local addonName, addon = ...\n"

local function readText(path)
    local handle = assert(io.open(path, "rb"))
    local text = handle:read("*a")
    handle:close()
    return (text:gsub("\r\n", "\n"))
end

-- FNV-1a over the bytes of `text`, as eight lowercase hex digits (the same as fnv() in build.mjs)
local function fnv(text)
    local hash = 2166136261
    for index = 1, #text do
        hash = bit.bxor(hash, text:byte(index)) % 4294967296
        -- hash * 16777619 (2^24 + 403) modulo 2^32, without leaving the exact range of a double
        hash = (hash * 403 + (hash % 256) * 16777216) % 4294967296
    end
    return string.format("%08x", hash)
end

-- the .ts files the Lua comes from (src/rules/, src/view/ and the Lua entry), by their path from src/, sorted
local function luaSources()
    local files = {}
    local listing = io.popen('dir /s /b survivor\\src\\*.ts 2>nul || find survivor/src -name "*.ts"')
    for line in listing:lines() do
        local path = line:gsub("\\", "/"):match("survivor/src/(.+%.ts)$")
        if path and (path:match("^rules/") or path:match("^view/") or path == "host/lua-entry.ts") then files[#files + 1] = path end
    end
    listing:close()
    table.sort(files)
    return files
end

local function header()
    local text = readText(GENERATED)
    local stop = assert(text:find(HEADER_END, 1, true), "no header end")
    local body = text:sub(stop + #HEADER_END)
    local bodySum, sourceSum = text:match("checksum (%x+) source (%x+)")
    return body, bodySum, sourceSum
end

return {
    ["survivor generated: the Lua is unchanged since it was generated"] = function(harness)
        local body, bodySum = header()
        harness.equal(fnv(body), bodySum, GENERATED .. " was edited by hand: change guildgames/survivor/src and rebuild")
    end,
    ["survivor generated: the Lua is built from the current TypeScript"] = function(harness)
        local _, _, sourceSum = header()
        local files = luaSources()
        harness.truthy(#files >= 5, "the TypeScript sources are found")
        local parts = {}
        for _, file in ipairs(files) do parts[#parts + 1] = file .. "\n" .. readText("survivor/src/" .. file) .. "\n" end
        harness.equal(fnv(table.concat(parts)), sourceSum,
            "guildgames/survivor/src changed since the Lua was built: run `npm run build` in guildgames/survivor")
    end,
}
