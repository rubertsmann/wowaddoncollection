-- A catalogue of spell names by id, built by scanning an id range a slice at a time, and a name search over it.
-- PURE Lua: the caller passes the function that looks up one id's name.
local _, addon = ...

local Catalog = {}
addon.Catalog = Catalog

Catalog.DEFAULT_FROM = 1
Catalog.DEFAULT_TO = 500000
Catalog.SEARCH_LIMIT = 200

---@param from integer
---@param to integer
---@return table scan { from, to, next, found, names: table<integer, string> }
function Catalog.NewScan(from, to)
    from = math.max(1, math.floor(tonumber(from) or Catalog.DEFAULT_FROM))
    to = math.max(from, math.floor(tonumber(to) or Catalog.DEFAULT_TO))
    return { from = from, to = to, next = from, found = 0, names = {} }
end

-- Looks up the next `count` ids; returns true when the range is done.
---@param scan table
---@param count integer
---@param nameOf fun(id: integer): string|nil
---@return boolean done
function Catalog.Step(scan, count, nameOf)
    local last = math.min(scan.to, scan.next + count - 1)
    for id = scan.next, last do
        local name = nameOf(id)
        if type(name) == "string" and name ~= "" then
            scan.names[id] = name
            scan.found = scan.found + 1
        end
    end
    scan.next = last + 1
    return scan.next > scan.to
end

---@param scan table
---@return number fraction 0..1
function Catalog.Progress(scan)
    return (scan.next - scan.from) / (scan.to - scan.from + 1)
end

-- Spells whose name contains `query` (case ignored) or whose id is `query`: exact names first, then names starting
-- with it, then the rest; lower ids first within each group.
---@param names table<integer, string>
---@param query string
---@param limit integer|nil
---@return { id: integer, name: string }[] results
---@return integer total matches before the limit
function Catalog.Search(names, query, limit)
    limit = limit or Catalog.SEARCH_LIMIT
    query = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local results = {}
    if query == "" then return results, 0 end
    local wantedId = tonumber(query)
    for id, name in pairs(names) do
        local lower = name:lower()
        local rank
        if id == wantedId or lower == query then rank = 1
        elseif lower:sub(1, #query) == query then rank = 2
        elseif lower:find(query, 1, true) then rank = 3 end
        if rank then results[#results + 1] = { id = id, name = name, rank = rank } end
    end
    table.sort(results, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.id < b.id
    end)
    local total = #results
    for index = total, limit + 1, -1 do results[index] = nil end
    return results, total
end
