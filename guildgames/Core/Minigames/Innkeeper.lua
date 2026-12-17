local addonName, addon = ...

-- Healing at an innkeeper (pure): whether an NPC dialog is an innkeeper's (its options hold the hearthstone option, which
-- carries the binder icon in every language; the option id differs per innkeeper), what the innkeeper says about my
-- companions (the INNKEEPER section of Core/Data/NpcDialogueData.lua) and the order of the healing parade.
---@class InnkeeperModule
local Innkeeper = {}
addon.Innkeeper = Innkeeper

Innkeeper.BIND_ICON = 132052   -- Interface\GossipFrame\BinderGossipIcon
Innkeeper.PARADE_SECONDS = 1   -- each healed companion shows this long
Innkeeper.PARADE_MAX = 6       -- at most this many show, the most wounded first
Innkeeper.RISE_SECONDS = 0.35  -- lying, then up: the share of a parade step spent in the death pose

---@class InnkeeperReply
---@field id "heal"|"leave"
---@field text string
---@field style "fight"|"leave" the row colour of the dialogue window

---@class InnkeeperConversation
---@field kind "hurt"|"fainted"|"well"
---@field pages string[] filled, escaped pages
---@field replies InnkeeperReply[]
---@field special boolean the innkeeper has its own lines

-- True when the dialog options `options` ({ icon, id } each, Api.GossipOptions) hold the hearthstone option.
---@param options any
---@return boolean
function Innkeeper.IsInnkeeper(options)
    if type(options) ~= "table" then return false end
    for _, option in ipairs(options) do
        if type(option) == "table" and option.icon == Innkeeper.BIND_ICON then return true end
    end
    return false
end

---@return table
local function section()
    local data = addon.NpcDialogueData
    return data and data.INNKEEPER or { REPLIES = {}, GENERIC = {}, NPCS = {} }
end

-- What the innkeeper talks about: "fainted" when a companion fainted, "hurt" when one is wounded, else "well".
---@param summary { wounded: integer, fainted: integer } Wounds.Summary
---@return "hurt"|"fainted"|"well"
function Innkeeper.Kind(summary)
    if (summary.fainted or 0) > 0 then return "fainted" end
    if (summary.wounded or 0) > 0 then return "hurt" end
    return "well"
end

-- The conversation with innkeeper `npc` ({ npc, name }) about my roster's `summary`; `player` is my "Name-Realm",
-- `seed` picks one dialogue per visit.
---@param npc { npc?: integer, name?: string }
---@param summary { wounded: integer, fainted: integer }
---@param player string|nil
---@param seed integer
---@return InnkeeperConversation
function Innkeeper.Conversation(npc, summary, player, seed)
    local NpcDialogue, Escape = addon.NpcDialogue, addon.Utility.Escape
    local data, kind = section(), Innkeeper.Kind(summary)
    local entry = npc.npc and (data.NPCS or {})[npc.npc]
    local list = type(entry) == "table" and entry[kind] or nil
    local special = type(list) == "table" and #list > 0
    if not special then list = (data.GENERIC or {})[kind] end
    local raw = { "{name}." }
    if type(list) == "table" and #list > 0 then raw = list[(math.floor(math.abs(seed or 0)) % #list) + 1] end
    local me = tostring(player or "?"):match("^([^%-]+)") or "?"
    local values = { name = Escape(npc.name or "?"), player = Escape(me), wounded = tostring(summary.wounded or 0),
        fainted = tostring(summary.fainted or 0) }
    local pages = {}
    for index = 1, math.min(#raw, NpcDialogue.MAX_PAGES) do pages[index] = NpcDialogue.Fill(raw[index], values) end
    local replies = data.REPLIES or {}
    local choices
    if kind == "well" then
        choices = { { id = "leave", text = replies.well or "Goodbye.", style = "leave" } }
    else
        choices = { { id = "heal", text = replies.heal or "Heal my companions.", style = "fight" },
            { id = "leave", text = replies.leave or "Not now.", style = "leave" } }
    end
    return { kind = kind, pages = pages, replies = choices, special = special }
end

-- The healing parade of `healed` (Wounds.HealAll: most wounded first): the companions to show, at most PARADE_MAX,
-- and how many more were healed.
---@param healed { companion: table, pct: number }[]
---@return { steps: table[], more: integer }
function Innkeeper.Parade(healed)
    local steps = {}
    for index = 1, math.min(#(healed or {}), Innkeeper.PARADE_MAX) do steps[index] = healed[index].companion end
    return { steps = steps, more = math.max(0, #(healed or {}) - #steps) }
end

-- The seed of a visit: the innkeeper and the hour, so the next visit may pick another dialogue.
---@param npcID integer|nil
---@param now number seconds
---@return integer
function Innkeeper.Seed(npcID, now)
    return (tonumber(npcID) or 0) + math.floor((tonumber(now) or 0) / 3600)
end

-- The innkeeper's rest for the party: every wound healed and every need (food, water, pet, sleep) filled to 100. The box
-- is not touched. Returns the parade list ({ companion, pct }): the healed ones, the most wounded first, then the ones
-- whose needs were filled.
---@param party CompanionState[]
---@param now? number
---@return table[]
function Innkeeper.RestParty(party, now)
    local rested = addon.Wounds.HealAll(party, now)
    local listed = {}
    for _, item in ipairs(rested) do listed[item.companion] = true end
    for _, companion in ipairs(party or {}) do
        if addon.AzeCaught.FillNeeds(companion) and not listed[companion] then
            rested[#rested + 1] = { companion = companion, pct = addon.Wounds.FULL }
        end
    end
    return rested
end

-- Whether a rest would change anything for the party: a wound, a companion asleep or starving, or a need below
-- AzeCaught.FULL_LEVEL.
---@param party CompanionState[]
---@param now? number
---@return boolean
function Innkeeper.NeedsRest(party, now)
    local AzeCaught = addon.AzeCaught
    for _, companion in ipairs(party or {}) do
        if addon.Wounds.Pct(companion, now) < addon.Wounds.FULL then return true end
        if companion.asleep ~= nil or (companion.starve or 0) > 0 then return true end
        for _, need in ipairs(AzeCaught.NEEDS) do
            if (companion[need] or 0) < AzeCaught.FULL_LEVEL then return true end
        end
    end
    return false
end
