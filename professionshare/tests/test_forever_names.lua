-- WoW Forever names, reproduced from a real /ps export: characters have a first name AND a surname.
--   UnitName("player") -> "Dorn", "Vask"      GetRealmName() -> "CAMWOW EU4 Realm 5 PvE"
--   GetNormalizedRealmName() -> "CAMWOWEU4Realm5PvE"      roster and chat senders -> "Dorn Vask" (space, no realm)
-- 0.4.0 keyed me as "Dorn-CAMWOWEU4Realm5PvE" while everyone else saw "Dorn Vask": requests for me were never answered,
-- records from me were refused, and my own GUILD echo was taken for another player.

local REALM, REALM_N = "CAMWOW EU4 Realm 5 PvE", "CAMWOWEU4Realm5PvE"
local ROSTER = { "Dorn Vask", "Bren Fall", "Mira Holt", "Tam Reed", "Tam Ash", "Lio Brand" }

local function withForever(harness, fn, realmFree)
    local names = { "GetNormalizedRealmName", "GetRealmName", "UnitName", "UnitClass", "UnitLevel", "IsInGuild",
        "GetNumGuildMembers", "GetGuildRosterInfo", "Ambiguate", "C_GuildInfo", "GuildRoster", "UnitFullName", "GetGuildInfo", "GetBuildInfo" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = _G[n] end
    GetNormalizedRealmName = function() if not realmFree then return REALM_N end end
    GetRealmName = function() if not realmFree then return REALM end end
    UnitName = function() return "Dorn", "Vask" end
    UnitFullName = function() return "Dorn", "Vask" end
    UnitClass = function() return "Hunter", "HUNTER" end
    UnitLevel = function() return 29 end
    IsInGuild = function() return true end
    GetNumGuildMembers = function() return #ROSTER end
    GetGuildRosterInfo = function(i) return ROSTER[i] end
    Ambiguate = function(n) return (n:match("^([^-]+)")) end   -- what the export showed: "Dorn-Realm" -> "Dorn"
    local ok, err = pcall(function()
        local addon = harness.addon()
        assert(loadfile("Core/Game/Api.lua"))("ProfessionShare", addon)
        fn(addon)
    end)
    for _, n in ipairs(names) do _G[n] = saved[n] end
    if not ok then error(err, 0) end
end

local ME = "Dorn Vask-" .. REALM_N

return {
    ["forever: my identity is first name + surname, as the roster and chat spell it"] = function(harness)
        withForever(harness, function(addon)
            harness.equal(addon.Api.GetPlayerInformation().name, ME)
            local roster = addon.Api.GetGuildRoster()
            harness.truthy(roster[ME], "me not in the canonical roster")
            harness.truthy(roster["Mira Holt-" .. REALM_N])
            harness.equal(addon.Utility.CanonicalName("Dorn Vask"), ME)                         -- chat sender form
            harness.equal(addon.Utility.WhisperTarget("Mira Holt-" .. REALM_N), "Mira Holt")
        end)
    end,

    ["forever: 0.4.0 first-name keys map to the full name when unambiguous"] = function(harness)
        withForever(harness, function(addon)
            addon.Api.GetGuildRoster()
            harness.equal(addon.Utility.CanonicalName("Dorn-" .. REALM_N), ME)                  -- my own old key
            harness.equal(addon.Utility.CanonicalName("Mira-" .. REALM_N), "Mira Holt-" .. REALM_N)
            harness.equal(addon.Utility.CanonicalName("Tam-" .. REALM_N), "Tam-" .. REALM_N)     -- "Tam Reed" and "Tam Ash": ambiguous, left alone
            -- one Forever guild spans several realms and names carry none: another realm is the same member
            harness.equal(addon.Utility.CanonicalName("Mira-OtherRealm"), "Mira Holt-" .. REALM_N)
        end)
    end,

    ["forever: stored 0.4.0 data is moved to the full-name keys"] = function(harness)
        withForever(harness, function(addon)
            local S = addon.Store
            local old = "Dorn-" .. REALM_N
            S.db.me = old
            S.db.chars[old] = harness.character(old, 100, { 6499 })
            S.db.offers[old] = { name = old, rev = 5, items = { [777] = { bag = 1 } }, dibs = { ["Mira-" .. REALM_N .. ":12"] = { on = true, t = 1 } } }
            local o = addon.orders and nil
            S.db.orders["x"] = { id = old .. ":1:1", requester = old, recipeID = 6499, qty = 1, note = "", createdAt = 1, claims = {} }
            S.db.me = addon.Api.GetPlayerInformation().name
            addon.Api.GetGuildRoster()
            S.CanonicalizeStoredNames()
            harness.equal(S.db.me, ME)
            harness.equal(S.db.chars[old], nil); harness.equal(S.db.chars[ME].name, ME)
            harness.equal(S.db.offers[ME].name, ME)
            harness.truthy(S.db.offers[ME].dibs["Mira Holt-" .. REALM_N .. ":12"])
            harness.equal(S.db.orders["x"].requester, ME)
        end)
    end,

    ["forever: my own GUILD echo is recognised and never handled as another player"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            local C = addon.Communication
            C.salt, C.active, C.roster = 0x1a2b, true, addon.Api.GetGuildRoster()
            local handled = 0
            C.sync = { OnMessage = function() handled = handled + 1 return "ok" end, statistics = { sent = 0, received = 0, dropped = 0 } }
            local mine = addon.Codec.Header(("%04x%x"):format(C.salt, 3), 1, 1) .. addon.Codec.Encode({ t = "HELLO", rev = 1 })
            C.OnAddonMessage(addon.PREFIX, mine, "GUILD", "Dorn Vask")
            harness.equal(handled, 0)
            harness.equal(C.lastEcho, "Dorn Vask")
            -- even without the salt (an echo from a previous session) it is dropped as my own message
            local other = addon.Codec.Header("ffff1", 1, 1) .. addon.Codec.Encode({ t = "HELLO", rev = 1 })
            C.OnAddonMessage(addon.PREFIX, other, "GUILD", "Dorn Vask")
            harness.equal(handled, 0)
        end)
    end,

    ["forever: requests and records between surname players pass, also from a 0.4.0 peer's record"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            addon.Api.GetGuildRoster()
            addon.orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
            addon.Store.PutCharacter(harness.character(ME, 50, { 6499 }))
            local sync = addon.Sync.New({ send = function() end, now = function() return harness.clock end, random = function() return 0 end,
                store = addon.Store, orders = addon.orders, me = function() return addon.Store.db.me end, onChange = function() end })
            local FLEXI = "Mira Holt-" .. REALM_N
            harness.equal((sync:OnMessage({ v = 3, t = "WANT", names = { ME } }, FLEXI)), "ok")
            -- the first-name form still means me; the GUILD answer for this revision is already scheduled
            local status, reason = sync:OnMessage({ v = 3, t = "WANT", names = { "Dorn-" .. REALM_N } }, FLEXI)
            harness.equal(status, "ignored"); harness.truthy(reason:find("already broadcast", 1, true), reason)
            local st = sync:OnMessage({ v = 3, t = "SNAP", char = harness.character("Mira-" .. REALM_N, 7, { 1 }), catalog = {} }, FLEXI)
            harness.equal(st, "ok"); harness.truthy(addon.Store.GetCharacter(FLEXI))
        end)
    end,

    ["forever: requests carry only the canonical name, on GUILD (protocol 3)"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            addon.Api.GetGuildRoster()
            local sent = {}
            local sync = addon.Sync.New({ send = function(msg, dist) sent[#sent + 1] = { msg = msg, dist = dist } end,
                now = function() return harness.clock end, random = function() return 0 end, store = addon.Store,
                orders = addon.Orders.New(function() return harness.clock end, {}), me = function() return addon.Store.db.me end, onChange = function() end })
            local FLEXI = "Mira Holt-" .. REALM_N
            sync:OnMessage({ v = 3, t = "HELLO", rev = 50, orev = 9 }, FLEXI)
            harness.equal(sent[1].msg.t, "WANT"); harness.equal(sent[1].dist, "GUILD")
            harness.equal(#sent[1].msg.names, 1); harness.equal(sent[1].msg.names[1], FLEXI)
            harness.equal(sent[2].msg.t, "WANTO"); harness.equal(#sent[2].msg.names, 1)
            sync:Tick(harness.clock + 45)
            harness.equal(sent[#sent].dist, "GUILD"); harness.equal(#sent[#sent].msg.names, 1)
            harness.equal(addon.Utility.LegacyName("Tam Reed-" .. REALM_N), nil)
            harness.equal(addon.Utility.LegacyName("Thrall-" .. REALM_N), nil)
            -- a request naming me in two forms is answered once
            addon.Store.PutCharacter(harness.character(ME, 60, { 1 }))
            local before = #sync.pending
            harness.equal((sync:OnMessage({ v = 3, t = "WANT", names = { ME, "Dorn-" .. REALM_N } }, FLEXI)), "ok")
            harness.equal(#sync.pending, before + 1)
        end)
    end,

    -- a second export (live 0.4.1): the guild spans "CAMWOW EU4 Realm 1/3/5 PvE" and "CAMWOW EU5 Realm 3 PvE";
    -- every client appended its own realm, so "Dorn Vask-...Realm3" (asked by Mira) never matched "Dorn Vask-...Realm5"
    ["forever: members on other realms of the guild are the same members (realm is not part of the name)"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            addon.Api.GetGuildRoster()
            local U = addon.Utility
            harness.equal(U.CanonicalName("Dorn Vask-CAMWOWEU4Realm3PvE"), ME)
            harness.equal(U.CanonicalName("Dorn Vask-CAMWOWEU5Realm3PvE"), ME)
            harness.equal(U.CanonicalName("Mira-CAMWOWEU4Realm3PvE"), "Mira Holt-" .. REALM_N)   -- a 0.4.0 key from another realm
            harness.equal(U.CanonicalName("Tam-CAMWOWEU4Realm1PvE"), "Tam-" .. REALM_N)             -- ambiguous first name: realm only
            harness.equal(U.WhisperTarget("Mira Holt-CAMWOWEU4Realm3PvE"), "Mira Holt")
            -- stored orders from other realms move to the one key
            addon.Store.db.orders["o"] = { id = "Orin-CAMWOWEU4Realm3PvE:1:1", requester = "Orin-CAMWOWEU4Realm3PvE",
                recipeID = 4094, qty = 1, note = "", createdAt = 1, claims = {} }
            addon.Store.CanonicalizeStoredNames()
            harness.equal(addon.Store.db.orders["o"].requester, "Orin-" .. REALM_N)
        end)
    end,

    ["forever: requests from other realms are answered on GUILD under my own key"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            addon.Api.GetGuildRoster()
            addon.Store.PutCharacter(harness.character(ME, 50, { 6499 }))
            addon.Offers.Put({ name = ME, rev = 7, items = { [777] = { bag = 1 } }, dibs = {} })
            local sent = {}
            local sync = addon.Sync.New({ send = function(msg, dist, target) sent[#sent + 1] = { msg = msg, dist = dist, to = target } end,
                now = function() return harness.clock end, random = function() return 0 end, store = addon.Store,
                orders = addon.Orders.New(function() return harness.clock end, {}), me = function() return addon.Store.db.me end, onChange = function() end })
            local FLEXI = "Mira Holt-" .. REALM_N
            harness.equal((sync:OnMessage({ v = 3, t = "WANT", names = { "Dorn Vask-CAMWOWEU4Realm3PvE" } }, FLEXI)), "ok")
            harness.equal((sync:OnMessage({ v = 3, t = "WANTO", names = { "Dorn Vask-CAMWOWEU4Realm3PvE" } }, FLEXI)), "ok")
            sync:Tick(harness.clock + 5)
            local snap, offers
            for _, s in ipairs(sent) do
                if s.msg.t == "SNAP" then snap = s end
                if s.msg.t == "OFFERS" then offers = s end
            end
            harness.truthy(snap and offers, "not every request was answered")
            harness.equal(snap.dist, "GUILD"); harness.equal(snap.to, nil)
            harness.equal(snap.msg.char.name, ME); harness.equal(offers.msg.offers.name, ME)
            -- a record named with another realm spelling is stored under the canonical key
            harness.equal((sync:OnMessage({ v = 3, t = "SNAP", char = harness.character("Mira-CAMWOWEU4Realm3PvE", 99, { 1 }) }, FLEXI)), "ok")
            harness.truthy(addon.Store.GetCharacter(FLEXI))
        end)
    end,

    -- a live log: this client knows no realm (GetNormalizedRealmName and GetRealmName empty), a member whose client
    -- still reports realms asked WANTO {"Dorn Vask-CAMWOWEU4Realm3PvE", "Dorn-...Realm3PvE", "Dorn-...Realm5PvE"} and got
    -- "asked for ... but I am Dorn Vask (name mismatch)": that member never saw my recipe items or my recipes.
    ["forever: a client without a realm answers requests that name it with a realm"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            addon.Api.GetGuildRoster()
            local U = addon.Utility
            harness.equal(addon.Store.db.me, "Dorn Vask")
            harness.equal(U.CanonicalName("Dorn Vask-CAMWOWEU4Realm3PvE"), "Dorn Vask")
            harness.equal(U.CanonicalName("Dorn-CAMWOWEU4Realm5PvE"), "Dorn Vask")
            harness.equal(U.CanonicalName("Mira Holt-CAMWOWEU4Realm3PvE"), "Mira Holt")
            harness.equal(U.CanonicalName("Mira-CAMWOWEU4Realm3PvE"), "Mira Holt")
            harness.equal(U.CanonicalName("Dorn Vask"), "Dorn Vask")
            addon.Store.PutCharacter(harness.character("Dorn Vask", 50, { 6499 }))
            addon.Offers.Put({ name = "Dorn Vask", rev = 7, items = { [777] = { bag = 1 } }, dibs = {} })
            local sent = {}
            local sync = addon.Sync.New({ send = function(msg, dist, target) sent[#sent + 1] = { msg = msg, dist = dist, to = target } end,
                now = function() return harness.clock end, random = function() return 0 end, store = addon.Store,
                orders = addon.Orders.New(function() return harness.clock end, {}), me = function() return addon.Store.db.me end, onChange = function() end })
            local asked = { "Dorn Vask-CAMWOWEU4Realm3PvE", "Dorn-CAMWOWEU4Realm3PvE", "Dorn-CAMWOWEU4Realm5PvE" }
            local status, reason = sync:OnMessage({ v = 3, t = "WANTO", names = asked }, "Mira Holt")
            harness.equal(status, "ok", reason)
            status, reason = sync:OnMessage({ v = 3, t = "WANT", names = asked }, "Mira Holt")
            harness.equal(status, "ok", reason)
            sync:Tick(harness.clock + 5)
            local snap, offers
            for _, s in ipairs(sent) do
                if s.msg.t == "SNAP" and s.dist == "GUILD" then snap = s.msg end
                if s.msg.t == "OFFERS" and s.dist == "GUILD" then offers = s.msg end
            end
            harness.truthy(snap and offers, "the request was not answered")
            harness.equal(offers.offers.name, "Dorn Vask")
            harness.equal(snap.char.name, "Dorn Vask")
            harness.truthy(offers.offers.items[777], "my recipe item is in the answer")
            -- its records, named with its realm, are stored under the realm-free key
            harness.equal((sync:OnMessage({ v = 3, t = "SNAP", char = harness.character("Mira Holt-CAMWOWEU4Realm3PvE", 99, { 1 }), catalog = {} },
                "Mira Holt")), "ok")
            harness.truthy(addon.Store.GetCharacter("Mira Holt"), "the member's record is stored as Mira Holt")
        end, true)
    end,

    ["forever: the name check shows the surname case as OK"] = function(harness)
        withForever(harness, function(addon)
            addon.Store.db.me = addon.Api.GetPlayerInformation().name
            local roster = addon.Api.GetGuildRoster()
            local info = addon.Api.IdentityInformation()
            harness.equal(info.rosterMe, "Dorn Vask")
            for _, r in ipairs(addon.Diagnostics.IdentityRows({ identity = info, me = addon.db.me, roster = roster, echo = "Dorn Vask",
                seen = { ["Mira Holt-" .. REALM_N] = "Mira Holt" } })) do
                harness.truthy(r.status == "ok" or r.status == "info" or r.status == "fixed", r.method .. " = " .. r.status .. " (" .. r.value .. ")")
            end
        end)
    end,
}
