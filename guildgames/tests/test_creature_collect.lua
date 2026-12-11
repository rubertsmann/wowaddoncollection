-- Collecting the guild's creature knowledge: the maintainer asks (CREQ), members answer with what the shipped library
-- lacks (CLIB parts), the maintainer keeps it; the generator reads it.
local NOW = 1794873600
local BOSS, MEMBER, OTHER = "Boss-Realm", "Member-Realm", "Other-Realm"

local function fresh(harness, myName)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = myName
    addon.Model.BUILD_VIEWER_HASHES = { [addon.Model.NameHash("boss")] = true }
    addon.CreatureCollect.ResetCooldowns()
    return addon
end

-- a member's account: one character whose seen list holds `entries` ({npc, level, display, type, name})
local function withSeen(addon, entries)
    local collection = {}
    for _, item in ipairs(entries) do
        collection[item[1]] = { n = item[5] or ("N" .. item[1]), lvl = item[2], cls = "normal", disp = item[3] or 0, seen = NOW, caught = 0,
            st = { type = item[4], sex = 2, family = "Bär" } }
    end
    addon.Store.db.characters = { [MEMBER] = { caught = { collection = collection } } }
end

local function answerOptions(addon, allow)
    return { myName = MEMBER, now = NOW + 5, savedVariables = addon.Store.db, locale = "deDE", allow = allow ~= false }
end

return {
    ["creature collect: only the maintainer asks, once a minute; members answer only the maintainer, fresh asks, once in 10 minutes"] = function(harness)
        local addon = fresh(harness, BOSS)
        local Collect = addon.CreatureCollect
        local request = Collect.Request(BOSS, NOW)
        harness.equal(request.t, "CREQ"); harness.equal(request.id, NOW); harness.equal(request.lib, addon.CreatureLibrary.Version())
        harness.equal(select(2, Collect.Request(BOSS, NOW + 30)), "cooldown")
        harness.truthy(Collect.Request(BOSS, NOW + 61), "again after a minute")
        harness.equal(select(2, Collect.Request(MEMBER, NOW + 200)), "viewer")
        local member = fresh(harness, MEMBER)
        withSeen(member, { { 999001, 20, 55, 1 } })
        local Answer = member.CreatureCollect.Answer
        harness.equal(select(2, Answer(request, OTHER, answerOptions(member))), "viewer", "anyone else is not answered")
        harness.equal(select(2, Answer(request, BOSS, answerOptions(member, false))), "off")
        local options = answerOptions(member)
        options.myName = BOSS
        harness.equal(select(2, Answer(request, BOSS, options)), "self")
        harness.equal(select(2, Answer({ id = NOW - 500 }, BOSS, answerOptions(member))), "stale")
        harness.equal(select(2, Answer({ id = "x" }, BOSS, answerOptions(member))), "stale")
        harness.truthy(Answer(request, BOSS, answerOptions(member)))
        harness.equal(select(2, Answer(request, BOSS, answerOptions(member))), "cooldown", "one answer per 10 minutes")
    end,

    ["creature collect: an answer carries only news, sorted, in parts; nothing new is one empty part; parts fit the channel"] = function(harness)
        local addon = fresh(harness, MEMBER)
        local Library = addon.CreatureLibrary
        local known = Library.All()[1]
        local seen = { { known.npc, known.lo, known.disp, known.ty, "Bekannt" } }   -- shipped already, same values
        if not (known.n and known.n.deDE) then seen[1][5] = nil end
        for index = 1, 130 do seen[#seen + 1] = { 900000 + index, 30, 4000 + index, 1 } end
        seen[#seen + 1] = { known.npc + 0, known.hi + 3, known.disp, known.ty }   -- replaced below: a wider level range
        withSeen(addon, seen)
        local messages, reason, count = addon.CreatureCollect.Answer({ id = NOW }, BOSS, answerOptions(addon))
        harness.equal(reason, nil)
        harness.equal(count, 131, "the 130 new ones and the known one with a higher level")
        harness.equal(#messages, 3)
        local previous = 0
        for part, message in ipairs(messages) do
            harness.equal(message.t, "CLIB"); harness.equal(message.to, BOSS); harness.equal(message.id, NOW)
            harness.equal(message.p, part); harness.equal(message.of, 3); harness.equal(message.loc, "deDE")
            harness.truthy(#message.e <= addon.CreatureCollect.PART_ENTRIES)
            for _, entry in ipairs(message.e) do
                harness.truthy(entry.npc > previous, "sorted"); previous = entry.npc
                harness.equal(entry.n and entry.n.deDE ~= nil, true, "names in the client's language")
            end
            local encoded = addon.Codec.Encode(message)
            harness.truthy(math.ceil(#encoded / addon.Codec.CHUNK_BYTES) <= 40, "a part stays small: " .. #encoded .. " bytes")
        end
        -- an account with nothing new
        local quiet = fresh(harness, OTHER)
        quiet.Store.db.characters = {}
        local empty = quiet.CreatureCollect.Answer({ id = NOW }, BOSS, answerOptions(quiet))
        harness.equal(#empty, 1); harness.equal(#empty[1].e, 0); harness.equal(empty[1].of, 1)
    end,

    ["creature collect: the maintainer keeps checked entries of the newest ask, each part once, counts members"] = function(harness)
        local addon = fresh(harness, BOSS)
        local Collect = addon.CreatureCollect
        harness.equal(select(2, Collect.Receive({ to = BOSS, id = NOW, p = 1, of = 1, e = {} }, MEMBER, BOSS)), "old request", "nothing asked")
        Collect.Request(BOSS, NOW)
        local good = { npc = 900001, lo = 30, hi = 32, cls = "elite", disp = 4001, ty = 1, n = { deDE = "Neu" } }
        local part = { to = BOSS, id = NOW, p = 1, of = 2, loc = "deDE",
            e = { good, { npc = "bad" }, "junk", { npc = 900002, lo = 5, hi = 5, n = { deDE = "|cffff0000x|r" } } } }
        local status, _, added = Collect.Receive(part, MEMBER, BOSS)
        harness.equal(status, "ok"); harness.equal(added, 2)
        local kept = Collect.State().collected
        harness.equal(kept[900001].by, 1); harness.equal(kept[900001].npc, nil); harness.equal(kept[900002].n, nil, "escape sequences dropped")
        harness.equal(select(2, Collect.Receive(part, MEMBER, BOSS)), "repeat")
        harness.equal(select(2, Collect.Receive({ to = MEMBER, id = NOW, p = 1, of = 1, e = {} }, OTHER, BOSS)), "not mine")
        harness.equal(select(2, Collect.Receive({ to = BOSS, id = NOW - 1, p = 1, of = 1, e = {} }, OTHER, BOSS)), "old request")
        harness.equal(select(1, Collect.Receive({ to = BOSS, id = NOW, p = 3, of = 2, e = {} }, OTHER, BOSS)), "dropped")
        local tooMany = {}
        for index = 1, Collect.PART_ENTRIES + 1 do tooMany[index] = good end
        harness.equal(select(1, Collect.Receive({ to = BOSS, id = NOW, p = 1, of = 1, e = tooMany }, OTHER, BOSS)), "dropped")
        -- a second member tells the same creature with a wider range and an English name
        Collect.Receive({ to = BOSS, id = NOW, p = 1, of = 1, loc = "enUS",
            e = { { npc = 900001, lo = 28, hi = 32, cls = "normal", n = { enUS = "New" } } } }, OTHER, BOSS)
        harness.equal(kept[900001].by, 2); harness.equal(kept[900001].lo, 28); harness.equal(kept[900001].n.enUS, "New")
        local summary = Collect.Summary()
        harness.equal(summary.members, 2); harness.equal(summary.complete, 1, "the first member sent 1 of 2 parts")
        harness.equal(summary.new, 2); harness.equal(summary.collected, 2)
        -- a new ask starts a new summary; the collected creatures stay
        Collect.Request(BOSS, NOW + 100)
        harness.equal(Collect.Summary().members, 0); harness.equal(Collect.Summary().collected, 2)
        addon.Store.db.readonly = true
        harness.equal(select(2, Collect.Receive({ to = BOSS, id = NOW + 100, p = 1, of = 1, e = { good } }, MEMBER, BOSS)), "readonly")
    end,

    ["creature collect: a ?? bound travels as hl; a real level wins over it in either order"] = function(harness)
        local member = fresh(harness, MEMBER)
        local Library = member.CreatureLibrary
        Library.Learn({ npc = 900050, name = "Boss", level = 70, hidden = true, classification = "worldboss", display = 9,
            stats = { type = 7 } }, "deDE")
        local messages = member.CreatureCollect.Answer({ id = NOW }, BOSS, answerOptions(member))
        local sent
        for _, entry in ipairs(messages[1].e) do if entry.npc == 900050 then sent = entry end end
        harness.equal(sent.hl, 1); harness.equal(sent.hi, 70)
        -- a shipped real level: a member's bound is no news; a shipped bound: a member's real level is
        local Collect = member.CreatureCollect
        member.CreatureData = { DATA_VERSION = 3, ENTRIES = { { npc = 900060, lo = 62, hi = 62, cls = "worldboss" },
            { npc = 900061, lo = 70, hi = 70, cls = "worldboss", hl = 1 } } }
        Library.Reload()
        harness.equal(Collect.IsNews({ npc = 900060, lo = 80, hi = 80, cls = "worldboss", hl = 1 }), false)
        harness.equal(Collect.IsNews({ npc = 900061, lo = 63, hi = 63, cls = "worldboss" }), true)
        harness.equal(Collect.IsNews({ npc = 900061, lo = 75, hi = 75, cls = "worldboss", hl = 1 }), true, "a higher bound")
        harness.equal(Collect.IsNews({ npc = 900061, lo = 65, hi = 65, cls = "worldboss", hl = 1 }), false)
        -- the maintainer: a bound first, then an old member's real level (no hl field) replaces it; a later bound does not
        local maintainer = fresh(harness, BOSS)
        maintainer.CreatureCollect.Request(BOSS, NOW)
        local kept = maintainer.CreatureCollect.State().collected
        maintainer.CreatureCollect.Receive({ to = BOSS, id = NOW, p = 1, of = 1, e = { { npc = 900070, lo = 70, hi = 70, cls = "worldboss", hl = 1 } } }, MEMBER, BOSS)
        harness.equal(kept[900070].hl, 1)
        maintainer.CreatureCollect.Receive({ to = BOSS, id = NOW, p = 1, of = 1, e = { { npc = 900070, lo = 63, hi = 63, cls = "worldboss" } } }, OTHER, BOSS)
        harness.equal(kept[900070].hl, nil); harness.equal(kept[900070].hi, 63)
        maintainer.CreatureCollect.Receive({ to = BOSS, id = NOW, p = 1, of = 1, e = { { npc = 900070, lo = 90, hi = 90, cls = "worldboss", hl = 1 } } }, "Third-Realm", BOSS)
        harness.equal(kept[900070].hi, 63, "a bound never overwrites a real level")
        maintainer.CreatureLibrary.SanitizePersisted(maintainer.Store.db)
        harness.equal(maintainer.Store.db.creatures.collected[900070].hi, 63)
    end,

    ["creature collect: stored collection is checked on load; the learned part stays"] = function(harness)
        local addon = harness.addon()
        local saved = { creatures = {
            learned = { [5] = { lo = 1, hi = 2 } },
            collected = { [900001] = { lo = 3, hi = 4, by = 3, n = { deDE = "A" } }, [900002] = "junk", ["x"] = { lo = 1, hi = 1 } },
            last = { id = NOW, entries = 9, new = 2, members = { [MEMBER] = { parts = { [1] = true, [99] = true }, of = 2, entries = 9 },
                ["bad|name"] = { parts = {} } } },
        } }
        harness.equal(addon.CreatureLibrary.SanitizePersisted(saved), 2)
        harness.equal(saved.creatures.learned[5].hi, 2)
        harness.equal(saved.creatures.collected[900001].by, 3)
        harness.equal(saved.creatures.collected[900002], nil)
        harness.truthy(saved.creatures.last.members[MEMBER].parts[1]); harness.equal(saved.creatures.last.members[MEMBER].parts[99], nil)
        harness.equal(saved.creatures.last.members["bad|name"], nil)
    end,

    ["creature collect: CREQ and CLIB reach the handler through the sync engine; older peers' engines drop them"] = function(harness)
        local addon = fresh(harness, MEMBER)
        local got = {}
        local sync = addon.Sync.New({ send = function() end, now = function() return NOW end, random = function() return 0.5 end,
            me = MEMBER, onChange = function() end, onCreatures = function(message, sender) got[#got + 1] = message.t .. ":" .. sender return "ok" end })
        sync:OnMessage({ v = addon.PROTOCOL, t = "CREQ", id = NOW, lib = 1 }, BOSS)
        sync:OnMessage({ v = addon.PROTOCOL, t = "CLIB", to = MEMBER, id = NOW, p = 1, of = 1, e = {} }, BOSS)
        harness.equal(table.concat(got, ","), "CREQ:" .. BOSS .. ",CLIB:" .. BOSS)
        local plain = addon.Sync.New({ send = function() end, now = function() return NOW end, random = function() return 0.5 end,
            me = MEMBER, onChange = function() end })
        local status = plain:OnMessage({ v = addon.PROTOCOL, t = "CREQ", id = NOW, lib = 1 }, BOSS)
        harness.truthy(status ~= "ok", "without the handler the type is not taken: " .. tostring(status))
    end,

    ["creature collect: the generator merges collected creatures into the data file"] = function(harness)
        local folder = os.tmpname()
        os.remove(folder)
        local isWindows = package.config:sub(1, 1) == "\\"
        os.execute((isWindows and 'mkdir "%s"' or 'mkdir -p "%s"'):format(folder))
        local file = assert(io.open(folder .. "/GuildGames.lua", "wb"))
        file:write([[GuildGamesDB = { characters = { ["A-R"] = { caught = { collection = {
            [5300] = { n = "Hippogryph", lvl = 44, cls = "normal", disp = 3210, caught = 1, seen = 1, st = { type = 1, typeName = "Beast" } } } } } },
            creatures = { collected = { [900001] = { lo = 3, hi = 4, cls = "rare", disp = 77, ty = 4, by = 2, n = { deDE = "Gesammelt" } } },
                learned = { [900003] = { lo = 7, hi = 9, cls = "normal", disp = 78, ty = 1, n = { enUS = "Learned", deDE = "Gelernt" } },
                    [900004] = { lo = 70, hi = 70, hl = 1, cls = "worldboss" }, [900005] = { lo = 70, hi = 70, hl = 1, cls = "worldboss" },
                    [900006] = { lo = 60, hi = 60, hl = 1, cls = "worldboss" } } } }
            GuildGamesDevDB = { characters = {}, creatures = { learned = { [900005] = { lo = 62, hi = 62, cls = "worldboss" },
                [900006] = { lo = 75, hi = 75, hl = 1, cls = "worldboss" } } } }]])
        file:close()
        local out = folder .. "/out.lua"
        local quiet = isWindows and " >NUL" or " >/dev/null"
        local ok = os.execute(('luajit tools/creature_library.lua "%s" "%s" 5'):format(folder, out) .. quiet)
        harness.truthy(ok == 0 or ok == true, "the generator ran")
        local text = assert(io.open(out, "rb")):read("*a")
        harness.truthy(text:find("npc = 900001, lo = 3, hi = 4, cls = \"rare\", disp = 77, ty = 4", 1, true), "the collected creature")
        harness.truthy(text:find("deDE = \"Gesammelt\"", 1, true))
        harness.truthy(text:find("deDE = \"Gelernt\", enUS = \"Learned\"", 1, true), "a learned entry's names per language")
        harness.truthy(text:find("npc = 5300", 1, true)); harness.truthy(text:find("enUS = \"Hippogryph\"", 1, true), "English by its type name")
        harness.truthy(not text:find("by = ", 1, true), "no member counts in the file")
        harness.truthy(text:find("DATA_VERSION = 5", 1, true))
        harness.truthy(text:find("npc = 900004, lo = 70, hi = 70, cls = \"worldboss\", hl = 1", 1, true), "a bound is kept as one")
        harness.truthy(text:find("npc = 900005, lo = 62, hi = 62, cls = \"worldboss\" }", 1, true), "a real level wins over a bound")
        harness.truthy(text:find("npc = 900006, lo = 75, hi = 75, cls = \"worldboss\", hl = 1", 1, true), "the highest bound")
        os.remove(out); os.remove(folder .. "/GuildGames.lua"); os.remove(folder)
    end,
}
