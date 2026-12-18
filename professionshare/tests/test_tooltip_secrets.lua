-- Api tooltip reads when the client hands out secret strings (tainted execution, e.g. inside a tooltip post-call).
local GLOBALS = { "CreateFrame", "UIParent", "issecretvalue" }
-- plain Lua cannot make a string comparison raise, so the secret is a marked string: read back unchanged, it would be
-- compared by the caller (the in-game error); read correctly, it never leaves Api
local SECRET = "\0secret"

local function withTooltip(harness, lines, fn)
    local saved = {}
    for _, key in ipairs(GLOBALS) do saved[key] = _G[key] end
    local ok, err = pcall(function()
        local addon = harness.addon()
        addon.FRAME_PREFIX = addon.FRAME_PREFIX or "PShare"
        UIParent = {}
        issecretvalue = function(value) return value == SECRET end
        CreateFrame = function(_, name)
            local tooltip = { shown = {} }
            function tooltip.SetOwner() end
            function tooltip.ClearLines() end
            function tooltip.Hide() end
            function tooltip.SetHyperlink() end
            function tooltip.NumLines() return #lines end
            for index, text in ipairs(lines) do
                _G[name .. "TextLeft" .. index] = { GetText = function() return text end, GetTextColor = function() return 1, 1, 1 end }
            end
            return tooltip
        end
        assert(loadfile("Core/Game/Api.lua"))("ProfessionShare", addon)
        fn(addon)
    end)
    for _, key in ipairs(GLOBALS) do _G[key] = saved[key] end
    if not ok then error(err, 0) end
end

return {
    ["tooltip secrets: a secret creature name reads as unknown instead of raising an error"] = function(harness)
        withTooltip(harness, { SECRET }, function(addon)
            harness.equal(addon.Api.CreatureName(11738), nil)
        end)
    end,

    ["tooltip secrets: a secret line reads as empty, readable lines stay"] = function(harness)
        withTooltip(harness, { "Plain", SECRET, "Last" }, function(addon)
            local lines = addon.Api.HyperlinkTooltipLines("item:1")
            harness.equal(lines[1], "Plain"); harness.equal(lines[2], ""); harness.equal(lines[3], "Last")
        end)
    end,
}
