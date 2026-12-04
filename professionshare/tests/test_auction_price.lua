-- Api.AuctionPrice against a stubbed Auctionator: a price, no price, an error, a missing or changed API.
local function withAuctionator(harness, auctionator, fn)
    local saved = _G.Auctionator
    _G.Auctionator = auctionator
    local ok, err = pcall(function()
        local addon = harness.addon()
        assert(loadfile("Core/Game/Api.lua"))("ProfessionShare", addon)
        fn(addon)
    end)
    _G.Auctionator = saved
    if not ok then error(err, 0) end
end

local function fake(getPrice)
    return { API = { v1 = { GetAuctionPriceByItemID = getPrice } } }
end

return {
    ["auction price: Auctionator's price per item, asked with the addon's name"] = function(harness)
        local caller
        withAuctionator(harness, fake(function(callerID, itemID) caller = callerID; return itemID == 12359 and 1234.6 or nil end), function(addon)
            harness.equal(addon.Api.HasAuctionPrices(), true)
            harness.equal(addon.Api.AuctionPrice(12359), 1234)
            harness.equal(caller, "ProfessionShare")
            harness.equal(addon.Api.AuctionPrice(1), nil, "no price")
        end)
    end,

    ["auction price: an error, a bad answer or no Auctionator give no price"] = function(harness)
        withAuctionator(harness, fake(function() error("boom") end), function(addon)
            harness.equal(addon.Api.AuctionPrice(5), nil)
        end)
        withAuctionator(harness, fake(function() return "12g" end), function(addon)
            harness.equal(addon.Api.AuctionPrice(5), nil)
        end)
        withAuctionator(harness, fake(function() return -3 end), function(addon)
            harness.equal(addon.Api.AuctionPrice(5), nil)
        end)
        withAuctionator(harness, { API = {} }, function(addon)
            harness.equal(addon.Api.HasAuctionPrices(), false)
            harness.equal(addon.Api.AuctionPrice(5), nil)
        end)
        withAuctionator(harness, nil, function(addon)
            harness.equal(addon.Api.HasAuctionPrices(), false)
            harness.equal(addon.Api.AuctionPrice(5), nil)
        end)
    end,

    ["vendor price: Auctionator's stored merchant price; an error, a bad answer or an old Auctionator give none"] = function(harness)
        local caller
        local auctionator = { API = { v1 = { GetVendorPriceByItemID = function(callerID, itemID)
            caller = callerID; return itemID == 2321 and 100 or nil end } } }
        withAuctionator(harness, auctionator, function(addon)
            harness.equal(addon.Api.VendorPrice(2321), 100)
            harness.equal(caller, "ProfessionShare")
            harness.equal(addon.Api.VendorPrice(1), nil, "never seen at a merchant")
            harness.equal(addon.Api.VendorPrice("2321"), nil, "not an item id")
        end)
        for _, answer in ipairs({ function() error("boom") end, function() return "1s" end, function() return 0 end,
            function() return 2 ^ 41 end }) do
            withAuctionator(harness, { API = { v1 = { GetVendorPriceByItemID = answer } } }, function(addon)
                harness.equal(addon.Api.VendorPrice(5), nil)
            end)
        end
        withAuctionator(harness, fake(function() return 7 end), function(addon)
            harness.equal(addon.Api.VendorPrice(5), nil, "an Auctionator without the vendor price API")
        end)
    end,
}
