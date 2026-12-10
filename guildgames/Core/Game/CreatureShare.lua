local addonName, addon = ...

-- The client side of the creature library collection (logic: Core/Minigames/CreatureCollect.lua): the maintainer's ask,
-- this client's answer (after a random pause, so a guild does not answer all at once; one chat line), and the
-- maintainer's receipt of answers. Players can turn answering off (db.ui.creatures.share).
---@class CreatureShareModule
local CreatureShare = {}
addon.CreatureShare = CreatureShare
local Text, Format = addon.Text, addon.Locale.Format

CreatureShare.MAXIMUM_DELAY = 20   -- seconds: an answer waits a random 0..this

-- The sharing settings (db.ui.creatures, the account's characters): `share` = answer the maintainer (default on).
---@return { share: boolean }
function CreatureShare.Settings()
    local ui = addon.Store.db.ui
    local settings = type(ui.creatures) == "table" and ui.creatures or {}
    ui.creatures = { share = settings.share ~= false }
    return ui.creatures
end

-- Turns answering on or off.
function CreatureShare.ToggleShare()
    local settings = CreatureShare.Settings()
    settings.share = not settings.share
    addon.AzeCaught.Journal("INFORMATION", "creatures.share", "sharing creature knowledge was turned " .. (settings.share and "on" or "off"))
end

-- The maintainer asks the guild. Returns true, or false and why not (viewer, cooldown, offline: no guild channel).
---@return boolean
---@return string|nil reason
function CreatureShare.Ask()
    local message, reason = addon.CreatureCollect.Request(addon.Utility.Me(), addon.Utility.Now())
    if not message then return false, reason end
    addon.Communication.Send(message, "GUILD")
    addon.AzeCaught.Journal("INFORMATION", "creatures.ask", "the guild was asked for creature knowledge", { id = message.id, lib = message.lib })
    addon.Events.Fire("CREATURES_COLLECTED")
    return true
end

---@param message table
---@param sender string
---@return string status
---@return string|nil reason
local function onRequest(message, sender)
    local messages, reason, count = addon.CreatureCollect.Answer(message, sender, { myName = addon.Utility.Me(),
        now = addon.Utility.Now(), savedVariables = addon.Store.db, locale = addon.CreatureLibrary.clientLocale,
        allow = CreatureShare.Settings().share })
    if not messages then return "ignored", reason end
    local function send()
        for _, part in ipairs(messages) do addon.Communication.Send(part, "GUILD") end
        addon.Print(Format(Text["Sent {count} creatures to {name} for the creature library (Options: sharing can be turned off)."],
            { count = count or 0, name = sender:match("^[^%-]+") or sender }))
        addon.AzeCaught.Journal("INFORMATION", "creatures.answer", "creature knowledge was sent",
            { to = sender, count = count, parts = #messages })
    end
    local delay = math.random() * CreatureShare.MAXIMUM_DELAY
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, function() addon.Log.Protected("creatures.answer", "sending creature knowledge failed", send) end)
    else
        send()
    end
    return "ok"
end

-- A CREQ or CLIB message from the guild channel (Core/Net/Sync.lua).
---@param message table
---@param sender string canonical name
---@return string status
---@return string|nil reason
function CreatureShare.OnMessage(message, sender)
    if message.t == addon.CreatureCollect.REQUEST_TYPE then return onRequest(message, sender) end
    local status, reason, added = addon.CreatureCollect.Receive(message, sender, addon.Utility.Me())
    if status == "ok" then
        addon.AzeCaught.Journal("DEBUG", "creatures.receive", "a creature answer part was kept",
            { from = sender, part = message.p, of = message.of, entries = #message.e, new = added })
        addon.Events.Fire("CREATURES_COLLECTED")
    end
    return status, reason
end
