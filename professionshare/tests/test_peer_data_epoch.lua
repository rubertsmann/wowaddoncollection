-- Guild data other members sent survives an addon update; it is dropped only when the stored peer data rules change
-- (Store.PEER_DATA_EPOCH).
local function seed(harness, S, ME, P)
    S.PutCharacter(harness.character(ME, 10, { 100 }))
    S.PutCharacter(harness.character(P, 20, { 200 }))
    S.db.catalog[200] = { name = "theirs" }
end

return {
    ["peer data epoch: an update with existing data from an older build keeps the guild data"] = function(harness)
        local addon = harness.addon()
        local S = addon.Store
        seed(harness, S, "Me-Realm", "Peer-Realm")
        S.db.version = "2.4.0"   -- saved by a build before the epoch existed
        harness.equal(S.ApplyPeerDataEpoch("Me-Realm"), nil)
        harness.truthy(S.GetCharacter("Peer-Realm"))
        harness.truthy(S.db.catalog[200])
        harness.equal(S.db.peerEpoch, S.PEER_DATA_EPOCH)
    end,
    ["peer data epoch: the same epoch keeps the guild data"] = function(harness)
        local addon = harness.addon()
        local S = addon.Store
        seed(harness, S, "Me-Realm", "Peer-Realm")
        S.db.peerEpoch = S.PEER_DATA_EPOCH
        harness.equal(S.ApplyPeerDataEpoch("Me-Realm"), nil)
        harness.truthy(S.GetCharacter("Peer-Realm"))
    end,
    ["peer data epoch: another epoch drops the guild data once, mine stays"] = function(harness)
        local addon = harness.addon()
        local S = addon.Store
        seed(harness, S, "Me-Realm", "Peer-Realm")
        for _, storedEpoch in ipairs({ S.PEER_DATA_EPOCH - 1, S.PEER_DATA_EPOCH + 1, "garbage" }) do
            S.PutCharacter(harness.character("Peer-Realm", 20, { 200 }))
            S.db.peerEpoch = storedEpoch
            local removed = S.ApplyPeerDataEpoch("Me-Realm")
            harness.truthy(removed)
            harness.equal(removed.chars, 1)
            harness.equal(S.GetCharacter("Peer-Realm"), nil)
            harness.truthy(S.GetCharacter("Me-Realm"))
            harness.equal(S.db.peerEpoch, S.PEER_DATA_EPOCH)
            harness.equal(S.ApplyPeerDataEpoch("Me-Realm"), nil)   -- only once
        end
    end,
    ["peer data epoch: kept through /ps clean"] = function(harness)
        local addon = harness.addon()
        local S = addon.Store
        S.db.peerEpoch = S.PEER_DATA_EPOCH
        S.Clean()
        harness.equal(S.db.peerEpoch, S.PEER_DATA_EPOCH)
    end,
}
