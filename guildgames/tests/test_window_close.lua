-- Telling a client close (the world map, the game menu, the flight map or the death in the same frame) from the player's.
return {
    ["window close: a mark in the same frame as the hide names the client panel"] = function(harness)
        local Model = harness.addon().Model
        harness.equal(Model.ClientClosed(10.5, { at = 10.5, by = "map" }), "map")
        harness.equal(Model.ClientClosed(10.5, { at = 10.5, by = "death" }), "death")
    end,

    ["window close: an earlier mark, no mark or a broken mark is the player's close"] = function(harness)
        local Model = harness.addon().Model
        harness.equal(Model.ClientClosed(10.6, { at = 10.5, by = "death" }), nil, "Escape while dead: the death was earlier")
        harness.equal(Model.ClientClosed(10.5, { at = nil, by = nil }), nil)
        harness.equal(Model.ClientClosed(10.5, nil), nil)
        harness.equal(Model.ClientClosed(nil, { at = 10.5, by = "map" }), nil)
        harness.equal(Model.ClientClosed(10.5, { at = "10.5", by = "map" }), nil)
        harness.equal(Model.ClientClosed(10.5, { at = 10.5, by = 3 }), nil)
    end,
}
