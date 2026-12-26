-- Which key binding presses an action slot. PURE Lua: no WoW calls.
local _, addon = ...

local Keys = {}
addon.Keys = Keys

-- action slot ranges of the default bars and the binding command of their buttons
local BARS = {
    { first = 1, last = 12, command = "ACTIONBUTTON" },
    { first = 25, last = 36, command = "MULTIACTIONBAR3BUTTON" },
    { first = 37, last = 48, command = "MULTIACTIONBAR4BUTTON" },
    { first = 49, last = 60, command = "MULTIACTIONBAR2BUTTON" },
    { first = 61, last = 72, command = "MULTIACTIONBAR1BUTTON" },
    { first = 145, last = 156, command = "MULTIACTIONBAR5BUTTON" },
    { first = 157, last = 168, command = "MULTIACTIONBAR6BUTTON" },
    { first = 169, last = 180, command = "MULTIACTIONBAR7BUTTON" },
}

---@param slot integer
---@return string|nil command e.g. "ACTIONBUTTON3", nil for a slot no default bar button presses
function Keys.CommandForSlot(slot)
    for _, bar in ipairs(BARS) do
        if slot >= bar.first and slot <= bar.last then return bar.command .. (slot - bar.first + 1) end
    end
    return nil
end

local MODIFIERS = { { "SHIFT%-", "S" }, { "CTRL%-", "C" }, { "ALT%-", "A" }, { "META%-", "M" } }
local NAMES = { MOUSEWHEELUP = "WU", MOUSEWHEELDOWN = "WD", BUTTON3 = "M3", BUTTON4 = "M4", BUTTON5 = "M5",
    SPACE = "Spc", NUMPAD = "N" }

-- A short label for a binding key: "SHIFT-3" -> "S3", "NUMPAD5" -> "N5".
---@param key string|nil
---@return string
function Keys.Short(key)
    if type(key) ~= "string" or key == "" then return "" end
    local text = key
    for _, modifier in ipairs(MODIFIERS) do text = text:gsub(modifier[1], modifier[2]) end
    for long, short in pairs(NAMES) do text = text:gsub(long, short) end
    return text
end
