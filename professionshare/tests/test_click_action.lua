-- Modified clicks on recipes, items and player names in the addon's windows: which action each modifier, button and
-- open frame leads to, the /who query and the Auction House search text.

local function item(fields)
    local context = { kind = "item", chatLink = false, dressUp = false, chatActive = false, auctionSearchShown = false,
        equippable = false }
    for key, value in pairs(fields or {}) do context[key] = value end
    return context
end

local function player(fields)
    local context = { kind = "player", chatLink = false, dressUp = false, chatActive = false }
    for key, value in pairs(fields or {}) do context[key] = value end
    return context
end

return {
    ["click action: a plain click is not a modified click"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item()), nil)
        harness.equal(Decide(item({ button = "RightButton" })), nil)
        harness.equal(Decide(item({ chatActive = true, auctionSearchShown = true, equippable = true })), nil)
        harness.equal(Decide(player({ chatActive = true })), nil)
    end,

    ["click action: the chat-link modifier links into an open chat box first"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item({ chatLink = true, chatActive = true })), "chat")
        harness.equal(Decide(item({ chatLink = true, chatActive = true, auctionSearchShown = true })), "chat")
        harness.equal(Decide(item({ chatLink = true, button = "LeftButton", auctionSearchShown = true })), "auctionSearch")
    end,

    ["click action: a chat-link click nothing receives is swallowed"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item({ chatLink = true })), "none")
    end,

    ["click action: the chat-link modifier on the right button does nothing special"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item({ chatLink = true, chatActive = true, button = "RightButton" })), nil)
        harness.equal(Decide(player({ chatLink = true, button = "RightButton" })), nil)
    end,

    ["click action: the dressing-room modifier previews equippable items on either button"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item({ dressUp = true, equippable = true })), "dressUp")
        harness.equal(Decide(item({ dressUp = true, equippable = true, button = "RightButton" })), "dressUp")
        harness.equal(Decide(item({ dressUp = true, equippable = true, button = "MiddleButton" })), nil)
    end,

    ["click action: the dressing-room modifier on a non-equippable item falls through"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item({ dressUp = true })), nil)
        -- both modifiers on a non-equippable item: the chat-link one still works
        harness.equal(Decide(item({ dressUp = true, chatLink = true, chatActive = true })), "chat")
    end,

    ["click action: both modifiers on an equippable item preview it"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(item({ dressUp = true, chatLink = true, chatActive = true, equippable = true })), "dressUp")
    end,

    ["click action: a player name goes into the chat box, else /who"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(player({ chatLink = true, chatActive = true })), "chatName")
        harness.equal(Decide(player({ chatLink = true })), "who")
        harness.equal(Decide(player({ dressUp = true })), nil)
    end,

    ["click action: garbage context is no action"] = function(harness)
        local Decide = harness.addon().ClickAction.Decide
        harness.equal(Decide(nil), nil)
        harness.equal(Decide("item"), nil)
        harness.equal(Decide({ kind = "spell", chatLink = true, chatActive = true }), nil)
    end,

    ["click action: the /who query is an exact name search without the realm"] = function(harness)
        local WhoQuery = harness.addon().ClickAction.WhoQuery
        harness.equal(WhoQuery("Anna"), 'n-"Anna"')
        harness.equal(WhoQuery("Anna-SomeRealm"), 'n-"Anna"')
        harness.equal(WhoQuery("Änne-Realm"), 'n-"Änne"')
        harness.equal(WhoQuery(""), nil)
        harness.equal(WhoQuery(nil), nil)
        harness.equal(WhoQuery('An"na'), nil)
        harness.equal(WhoQuery("|cffff0000Anna|r"), nil)
        harness.equal(WhoQuery("Anna Smith-Realm"), 'n-"Anna Smith"')
        harness.equal(WhoQuery("-Realm"), nil)
    end,

    ["click action: the search text is the plain name"] = function(harness)
        local SearchText = harness.addon().ClickAction.SearchText
        harness.equal(SearchText("Linen Cloth"), "Linen Cloth")
        harness.equal(SearchText("[Linen Cloth]"), "Linen Cloth")
        harness.equal(SearchText("|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r"), "Linen Cloth")
        harness.equal(SearchText("|cff1eff00Green|r Thing"), "Green Thing")
        harness.equal(SearchText("Bad|Pipe"), "BadPipe")
        harness.equal(SearchText("   "), nil)
        harness.equal(SearchText(nil), nil)
    end,

    ["click action: a long search text is cut on a whole UTF-8 character"] = function(harness)
        local SearchText = harness.addon().ClickAction.SearchText
        local long = string.rep("a", 62) .. "ü" .. "rest"   -- ü is two bytes, at 63 and 64
        local text = SearchText(long)
        harness.equal(text, string.rep("a", 62))
        harness.equal(#SearchText(string.rep("b", 100)), 63)
    end,
}
