local addonName, addon = ...

-- Transport: a LibGuildSync-1.0 Channel for addon.PREFIX (LibGuildSync/Channel.lua: chunking, the send bucket shared with
-- every other addon that embeds the library, reassembly, the guild gate, echo/realm learning, HELLO coalescing, roster and
-- identity check, the minute ticker). This file adds what is ProfessionShare's own: its Sync, its stored names, the notices
-- in its language and the slash commands. Not in a guild -> inactive (no sends, no errors). Guild-only: every message goes
-- on GUILD, and the gate rejects every WHISPER.
-- Every message in and out is recorded in the network trace (Core/Debug/Trace.lua).
-- The channel IS this module: Communication.Send, .OnAddonMessage, .RequestHello, .queue, .roster, .sync, ... are the
-- channel's own functions and fields.

local Text = addon.Text
local library = LibStub("LibGuildSync-1.0")

---@type table<string, boolean> small single-chunk control messages that jump the queue
local PRIORITY_TYPES = { ORDER = true, OMSG = true, BOX = true, WANT = true, WANTO = true, WANTA = true, WANTR = true, WANTC = true, WANTF = true, WANTD = true, WANTQ = true, WANTL = true,
    WANTCAT = true, HELLO = true, DROP = true, DROPA = true }
-- record answers: a newer one replaces one that is still waiting (it would be outdated on arrival)
---@type table<string, boolean>
local REPLACEABLE_TYPES = { SNAP = true, OFFERS = true, ACCESS = true, REP = true, CDS = true, FEEDBACK = true, FOUND = true, QITEMS = true, LOOTP = true }

---@return string|nil
local function me() return addon.Utility.Me() end

---@class CommunicationModule
local Communication = library.Channel.New({
    prefix = function() return addon.PREFIX end,   -- read at use time: the build decides it (Core/Base/Init.lua)
    codec = addon.Codec,
    log = addon.Log,
    trace = addon.Trace,
    me = me,
    version = addon.VERSION,
    priorityTypes = PRIORITY_TYPES,
    replaceableTypes = REPLACEABLE_TYPES,
    -- recipe drop alerts only matter while the drop is fresh (answers count for 15 minutes): one that waited out a long
    -- lockdown is dropped, not sent late
    maximumWaitSeconds = { DROP = 900, DROPA = 900 },
    guildOnly = true,
    guild = function() return addon.Api end,       -- Api delegates to LibGuildSync's Guild; tests replace it
    newSync = function(channel)
        return addon.Sync.New({
            send = channel.Send,
            now = addon.Utility.Now,
            random = math.random,
            store = addon.Store,
            orders = addon.orders,
            boxJobs = addon.boxJobs,
            me = me,   -- a function: read at use time
            onChange = function(kind) addon.Events.Fire("DATA_CHANGED", kind) end,
            onRecipeDrop = function(sender, itemID) if addon.Drops then addon.Drops.OnDrop(sender, itemID) end end,
            windowSpells = function()
                if not addon.Privacy.Shares(addon.db and addon.db.ui, "diagnostics") then return nil end
                return addon.ProfessionSpells.Encode(addon.db and addon.db.windowSpells)
            end,
            shares = function(kindName) return addon.Privacy.Shares(addon.db and addon.db.ui, kindName) end,
            tracks = function(kindName) return addon.Privacy.Tracks(addon.db and addon.db.ui, kindName) end,
            onWindowSpells = function(sender, decoded)
                if not (addon.db and addon.Feedback.IsReader(me())) then return end
                if addon.ProfessionSpells.AddReport(addon.db.windowSpellReports, decoded, sender, addon.Utility.Now()) then
                    addon.Log.Information("communication.windowSpells", "a member reported profession window spells",
                        { sender = sender, pairs = #decoded })
                end
            end,
        })
    end,
    onIncompatible = function(kind)
        if kind == "newer" then
            addon.Print(Text["A guild member runs a newer ProfessionShare that cannot sync with this version. Please update the addon."])
        elseif kind == "older" then
            addon.Print(Text["A guild member runs an older ProfessionShare that cannot sync with this version."])
        else
            addon.Print(Text["A guild member runs a newer ProfessionShare with extra features. Updating is recommended."])
        end
    end,
    onIdentityProblem = function()
        addon.Print(addon.Locale.Format(Text["Sync problem: your character name does not match the guild roster, so recipes and items cannot be exchanged. Please send the {cmd} export report to the addon author."],
            { cmd = (addon.SLASH_COMMANDS or {})[1] }))
    end,
    canonicalizeStored = function() return addon.Store.CanonicalizeStoredNames() end,
    onRoster = function(roster) addon.Store.Prune(roster, addon.Store.db.me) end,
    onMinute = function(now)
        if addon.orders then addon.orders:Prune(now) end
        if addon.boxJobs then addon.boxJobs:Prune(now) end
    end,
})
addon.Communication = Communication

-- orders, order chat and recipe drops are mine to send only while I share my data (Privacy)
---@return boolean
local function sharing() return addon.Privacy.Sharing(addon.db and addon.db.ui) end

---@param order Order
function Communication.BroadcastOrder(order)
    if Communication.active and sharing() then Communication.sync:BroadcastOrder(order) end
end

---@param job BoxJob
function Communication.BroadcastBoxJob(job)
    if Communication.active and sharing() then Communication.sync:BroadcastBoxJob(job) end
end

---@param orderID string
---@param chatMessage OrderMessage
function Communication.BroadcastOrderMessage(orderID, chatMessage)
    if Communication.active and sharing() then Communication.sync:BroadcastOrderMessage(orderID, chatMessage) end
end

---@param itemID integer
---@return boolean sent
function Communication.BroadcastDrop(itemID)
    if not (Communication.active and sharing()) then return false end
    Communication.sync:BroadcastDrop(itemID)
    return true
end

---@param target string
---@param itemID integer
---@param status "g"|"r"
---@param rank integer
function Communication.AnswerDrop(target, itemID, status, rank)
    if Communication.active and sharing() then Communication.sync:AnswerDrop(target, itemID, status, rank) end
end

------------------------------------------------------------------ slash commands

-- comm, hello, debug [count], trace [count] [problems]: LibGuildSync-1.0 Addon.AddDiagnosticCommands (shared with GuildGames)
library.Addon.AddDiagnosticCommands(addon)

addon.SlashCommands.chars = function()
    for _, characterRecord in ipairs(addon.Store.ListCharacters()) do
        print(("%s lvl %s rev %s recipes %d"):format(characterRecord.name, tostring(characterRecord.level),
            tostring(characterRecord.rev), addon.Store.RecipeCount(characterRecord)))
    end
end
