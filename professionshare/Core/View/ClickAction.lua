local addonName, addon = ...

-- What a modified click on a recipe, an item or a player name in the addon's own windows does, the way the client's
-- own windows answer it: the chat-link modifier (Shift by default) puts the link into the open chat box, else the name
-- into the Auction House search box; the dressing-room modifier (Ctrl by default) previews an equippable item. On a
-- player name the chat-link modifier puts the name into the open chat box, else runs a /who for it. Pure: the caller
-- reads the modifiers and the open frames and carries out the answer.
---@class ClickActionModule
local ClickAction = {}
addon.ClickAction = ClickAction

---@class ClickContext
---@field kind "item"|"player"
---@field button string|nil "LeftButton" | "RightButton" | ... (nil counts as LeftButton)
---@field chatLink boolean the chat-link modifier is held
---@field dressUp boolean the dressing-room modifier is held
---@field chatActive boolean a chat edit box has the focus
---@field auctionSearchShown boolean the Auction House search box is shown
---@field equippable boolean the item (or the item a recipe makes) can be worn

-- Answers: "dressUp", "chat" (insert the link), "auctionSearch" (put the name into the search box), "chatName",
-- "who", "none" (a modified click that nothing receives: it is swallowed, the plain action does not run either), or
-- nil (no modified click: the caller runs its plain action).
---@param context ClickContext
---@return string|nil action
function ClickAction.Decide(context)
    if type(context) ~= "table" then return nil end
    local button = context.button or "LeftButton"
    local isLeft, isRight = button == "LeftButton", button == "RightButton"
    if context.kind == "item" then
        if context.dressUp and (isLeft or isRight) and context.equippable then return "dressUp" end
        if context.chatLink and isLeft then
            if context.chatActive then return "chat" end
            if context.auctionSearchShown then return "auctionSearch" end
            return "none"
        end
        return nil
    end
    if context.kind == "player" then
        if context.chatLink and isLeft then return context.chatActive and "chatName" or "who" end
        return nil
    end
    return nil
end

-- The text a /who for one character sends: an exact-name search ("n-" plus the name, without the realm, in quotes).
-- Forever names may hold a space ("First Surname"). Nil for a name that is empty or holds characters a name never has
-- (quotes, escape codes).
---@param playerName any
---@return string|nil
function ClickAction.WhoQuery(playerName)
    if type(playerName) ~= "string" then return nil end
    local shortName = (playerName:match("^([^%-]+)") or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if shortName == "" or shortName:find("[\"|]") then return nil end
    return 'n-"' .. shortName .. '"'
end

-- The plain name for the Auction House search box: no escape codes, no brackets, at most 63 bytes (the box limit),
-- cut on a whole UTF-8 character.
---@param name any
---@return string|nil
function ClickAction.SearchText(name)
    if type(name) ~= "string" then return nil end
    local text = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|", "")
    text = text:gsub("^%[", ""):gsub("%]$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > 63 then
        local cut = 63
        while cut > 0 and text:byte(cut + 1) and text:byte(cut + 1) >= 0x80 and text:byte(cut + 1) < 0xC0 do cut = cut - 1 end
        text = text:sub(1, cut)
    end
    if text == "" then return nil end
    return text
end

