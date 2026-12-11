local addonName, addon = ...

-- The dialogue with a dungeon boss: a click on the next boss in the boss ring closes the ring and opens the NPC dialogue
-- window with the boss's lines (its own, else the generic dungeon lines of Core/Data/NpcDialogueData.lua). Fight
-- starts the boss duel (Duels.StartNpc); leaving, Escape and combat start nothing. After a boss duel the boss says one
-- line in chat (SayAfter, from the duel's end in UI/NpcDuelButton.lua).
---@class DungeonDialogueModule
local DungeonDialogue = {}
addon.DungeonDialogue = DungeonDialogue
local Text = addon.Text

-- The boss of `key` at `index` as a dialogue NPC and the dungeon's name, both in the client's language; nil without it.
---@param key string
---@param index integer
---@return DialogNpc|nil
---@return string dungeonName
local function bossOf(key, index)
    local locale = addon.CreatureLibrary.clientLocale
    return addon.Dungeons.DialogNpc(key, index, locale), addon.Dungeons.Name(key, locale)
end

-- The Fight reply: starts the duel against the boss when it is the open one; else (or when the duel cannot start) a
-- chat line says why.
---@param key string
---@param index integer
---@return boolean started
function DungeonDialogue.Fight(key, index)
    local npc = bossOf(key, index)
    if not npc then return false end
    local refusal = addon.DungeonRun.Refusal(key, index)
    if refusal == "beaten" then addon.Print(Text["You already beat this boss."]) return false end
    if refusal then addon.Print(Text["Beat the bosses before it first."]) return false end
    local session, reason = addon.Duels.StartNpc(npc)
    addon.Log.Information("dungeon.dialogue", "fight was chosen", { key = key, index = index, npc = npc.npc, started = session ~= nil, reason = reason })
    if not session then addon.Print(addon.NpcDuelButton.RefusalText(reason)) return false end
    addon.DuelInvite.Refresh()
    return true
end

-- Opens the dialogue with the boss of `key` at `index` (the ring closes first). Nothing in combat or for an unknown boss.
---@param key string
---@param index integer
---@return boolean opened
function DungeonDialogue.Open(key, index)
    local npc, dungeonName = bossOf(key, index)
    if not npc or addon.Api.InCombat() then return false end
    addon.DungeonRing.Close("dialogue")
    local NpcDialogue = addon.NpcDialogue
    local built = NpcDialogue.BuildDungeon(npc, dungeonName, addon.Utility.Me(),
        NpcDialogue.Seed(npc.npc, addon.NpcDuels.Record(npc.npc).f))
    addon.NpcDialogueView.OpenConversation({ npc = npc, pages = built.pages,
        replies = { { id = "fight", text = built.fight, style = "fight" }, { id = "leave", text = built.leave, style = "leave" } },
        onReply = function(id)
            if id ~= "fight" then return false end
            return DungeonDialogue.Fight(key, index)
        end }, built)
    addon.Log.Information("dungeon.dialogue", "a dungeon boss dialogue opened",
        { key = key, index = index, npc = npc.npc, special = built.special, pages = #built.pages })
    return true
end

-- The boss's line after a duel it `bossWon`, in chat as "<boss> says: ..."; returns the printed line (nil: none).
---@param key string
---@param index integer
---@param bossWon boolean
---@return string|nil
function DungeonDialogue.SayAfter(key, index, bossWon)
    local npc, dungeonName = bossOf(key, index)
    if not npc then return nil end
    local record = addon.NpcDuels.Record(npc.npc)
    local line = addon.NpcDialogue.DungeonAfterLine(npc, bossWon, dungeonName, addon.Utility.Me(),
        addon.NpcDialogue.Seed(npc.npc, record.w + record.l))
    if not line then return nil end
    local text = addon.Locale.Format(Text["{name} says: {text}"], { name = addon.Utility.Escape(npc.name or "?"), text = line })
    addon.Print(text)
    return text
end
