local addonName, addon = ...

-- Reads the recipe index (Core/Data/RecipeIndex.lua) from the game client in the background: every recipe id up to
-- RecipeIndex.MAXIMUM_ID through Api.ReadRecipeByID, a slice per frame. It runs once after login when the index is
-- missing, incomplete, or from another client build or language; it waits while the player is in combat, adapts the
-- slice so a frame stays short, and resumes where it stopped after a reload. `/ps recipes` shows its state.

---@class RecipeIndexScanModule
local RecipeIndexScan = { running = false, sliceSize = 2000, errors = 0 }
addon.RecipeIndexScan = RecipeIndexScan

local START_DELAY_SECONDS = 15                   -- after login: let the login traffic and the first scans go first
local MINIMUM_SLICE, MAXIMUM_SLICE = 250, 4000
local SLOW_SLICE_MS, FAST_SLICE_MS = 16, 6
local COMBAT_WAIT_SECONDS = 2

---@return number milliseconds
local function clock() return debugprofilestop and debugprofilestop() or 0 end

local slice   -- defined below

---@param delaySeconds number
local function later(delaySeconds)
    C_Timer.After(delaySeconds, function()
        if not addon.Log.Protected("recipeIndex.slice", "reading the recipe index failed", slice) then RecipeIndexScan.running = false end
    end)
end

slice = function()
    local RecipeIndex = addon.RecipeIndex
    if InCombatLockdown and InCombatLockdown() then return later(COMBAT_WAIT_SECONDS) end
    local index = RecipeIndex.Data()
    if not index then RecipeIndexScan.running = false return end
    local firstID = index.nextID
    local lastID = math.min(firstID + RecipeIndexScan.sliceSize - 1, RecipeIndex.MAXIMUM_ID)
    local startedAt = clock()
    for recipeID = firstID, lastID do
        local ok, entry = pcall(addon.Api.ReadRecipeByID, recipeID)
        if ok then
            if entry then RecipeIndex.Put(recipeID, entry) end
        else
            RecipeIndexScan.errors = RecipeIndexScan.errors + 1
            if RecipeIndexScan.errors <= 3 then
                addon.Log.Warning("recipeIndex.read", "reading a recipe id failed", { recipeID = recipeID, error = tostring(entry) })
            end
        end
    end
    RecipeIndex.Advance(lastID + 1)
    local elapsed = clock() - startedAt
    if elapsed > SLOW_SLICE_MS then RecipeIndexScan.sliceSize = math.max(MINIMUM_SLICE, math.floor(RecipeIndexScan.sliceSize / 2))
    elseif elapsed < FAST_SLICE_MS then RecipeIndexScan.sliceSize = math.min(MAXIMUM_SLICE, math.floor(RecipeIndexScan.sliceSize * 1.5)) end
    if lastID >= RecipeIndex.MAXIMUM_ID then
        RecipeIndex.Finish(addon.Utility.Now())
        RecipeIndexScan.running = false
        local status = RecipeIndex.Status()
        addon.Log.Information("recipeIndex.done", "the recipe index was read from the client",
            { recipes = status.count, build = status.build, errors = RecipeIndexScan.errors })
        if addon.Events then addon.Events.Fire("DATA_CHANGED", "recipeIndex") end
        return
    end
    later(0)
end

-- Starts (or resumes) the read when the index needs it; `force` reads it again from the start. Returns false when
-- nothing was started (already running, up to date, or this client cannot read recipes by id).
---@param force? boolean
---@return boolean started
function RecipeIndexScan.Start(force)
    if RecipeIndexScan.running or not addon.Api.CanReadRecipesByID() or not (addon.db and not addon.db.readonly) then return false end
    local RecipeIndex = addon.RecipeIndex
    local build, languageCode = addon.Api.ClientBuild(), addon.Locale.clientCode
    if force then RecipeIndex.Clear() end
    if not RecipeIndex.NeedsScan(build, languageCode) then return false end
    local nextID = RecipeIndex.Begin(build, languageCode, addon.Utility.Now())
    RecipeIndexScan.running, RecipeIndexScan.errors = true, 0
    addon.Log.Information("recipeIndex.start", "reading the recipe index from the client", { build = build, from = nextID })
    later(0)
    return true
end

-- /ps recipes [rescan]: the index state, or read it again
---@param arguments string|nil
addon.SlashCommands.recipes = function(arguments)
    local Text, Format = addon.Text, addon.Locale.Format
    if tostring(arguments or ""):lower():match("rescan") then
        RecipeIndexScan.running = false
        if RecipeIndexScan.Start(true) then addon.Print(Text["Recipe list: reading it again from the game (about half a minute)."]) end
        return
    end
    local status = addon.RecipeIndex.Status()
    local state = RecipeIndexScan.running and Format(Text["being read ({percent}%)"], { percent = math.floor(((status.nextID or 1) - 1) * 100 / addon.RecipeIndex.MAXIMUM_ID) })
        or (status.complete and Text["complete"]) or Text["not read yet"]
    addon.Print(Format(Text["Recipe list: {count} recipes, {state}, game build {build}."], { count = status.count, state = state,
        build = tostring(status.build or "-") }))
    local recordCount, factCount = addon.Discovery.Counts()
    addon.Print(Format(Text["Found recipe sources: {facts} from {members} members; shipped list: {dataset} recipes."],
        { facts = factCount, members = recordCount, dataset = addon.Utility.Count(addon.RecipeDataset.recipes) }))
end

if CreateFrame then
    local loginFrame = CreateFrame("Frame")
    loginFrame:RegisterEvent("PLAYER_LOGIN")
    loginFrame:SetScript("OnEvent", function()
        C_Timer.After(START_DELAY_SECONDS, function()
            addon.Log.Protected("recipeIndex.start", "starting the recipe index read failed", RecipeIndexScan.Start)
        end)
    end)
end
