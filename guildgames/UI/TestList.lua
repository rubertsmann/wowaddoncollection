local addonName, addon = ...

-- DEV BUILD ONLY: a command for every open in-game check (UI/TestChecks.lua, written by tools/test_commands.py).
--   /ggd tests                 how far every feature is
--   /ggd testshop [<check>]    lists a feature's checks, or prepares one and says what to look at; a check with variants
--                              prepares the next one on every run
--   /ggd test <feature id>     the same by feature id
--   /ggd ok, /ggd fail <why>   the result of the check that ran last (kept in db.testList)
--   /ggd next                  runs the next check without a result
--   /ggd humanoid              a humanoid companion joins the party, if it has none (boss books teach their own type)
--   /ggd survivor [...]        a free Survivor run with chosen abilities, paths and menus
if not addon.IS_DEVELOPMENT_BUILD then return end

---@class TestListModule
local TestList = {}
addon.TestList = TestList

local CHECKS = addon.TestChecks
local LIST_BYTES, NOTE_BYTES = 110, 200
local GREEN, RED, YELLOW, GRAY = "|cff40ff40", "|cffff4040", "|cffffd040", "|cffa0a0a0"

local function say(text) addon.Print("test: " .. text) end

---@param text string
---@param bytes integer
---@return string
local function shortened(text, bytes)
    local cut = addon.Utility.TruncateUtf8(text, bytes)
    return addon.Utility.Escape(cut) .. (#cut < #text and "..." or "")
end

---@return { results: table<string, { result: string, at: number, note?: string }>, variants: table<string, integer>, last?: string }
local function saved()
    local database = addon.Store.db
    local list = type(database.testList) == "table" and database.testList or {}
    for _, key in ipairs({ "results", "variants" }) do if type(list[key]) ~= "table" then list[key] = {} end end
    database.testList = list
    return list
end
TestList.Saved = saved

------------------------------------------------------------------ views a check opens

local function game(key)
    addon.UI.ShowFull()
    addon.GamesTab.SelectGame(key)
end

---@param view "companion"|"abilities"|"collection"|"guild"|"arena"|"inventory"
local function companions(view)
    game("caught")
    addon.AzeCaughtPanel.SelectView(view)
end

---@type table<string, fun()>
local OPENERS = {
    full = function() addon.UI.ShowFull() end,
    coin = function() game("coin") end,
    slots = function() game("slots") end,
    survivor = function() game("survivor") end,
    dash = function() game("runner") end,
    surfer = function() game("lanes") end,
    challenges = function() game("challenges") end,
    companion = function() companions("companion") end,
    inventory = function() companions("inventory") end,
    guildpage = function() companions("guild") end,
    books = function() companions("abilities"); addon.AbilitiesView.SelectTab("books") end,
    items = function() companions("abilities"); addon.AbilitiesView.SelectTab("items") end,
    seen = function() companions("collection"); addon.AzeCaughtPanel.SelectSection("seen") end,
    duels = function() companions("collection"); addon.AzeCaughtPanel.SelectSection("duels") end,
    fights = function() companions("arena"); addon.ArenaView.SelectPage("fights") end,
    party = function() addon.CompanionBox.Open("party") end,
    dungeons = function() addon.DungeonBrowser.Open() end,
    wallet = function() game("coin"); addon.GamesTab.ToggleWallet(true) end,
    shop = function() addon.ShopWindow.Open() end,
    shopbooks = function() if addon.ShopWindow.Open() then addon.ShopView.SelectSection("books") end end,
    pet = function() addon.UI.SetMode("minimal") end,
    hearts = function()
        local active = addon.AzeCaught.Active()
        if active then addon.HeartHistory.Open(active.uid) else say("you have no active companion") end
    end,
    changelog = function() addon.UI.ShowFull(); addon.ChangeLogWindow.Toggle(UIParent) end,
    options = function()
        local category = addon.AzeCaughtOptions.category
        if not (category and Settings and Settings.OpenToCategory) then say("open Options > AddOns > AzeCaught by hand") return end
        Settings.OpenToCategory(category:GetID())
    end,
}
TestList.OPENERS = OPENERS

------------------------------------------------------------------ running a check

---@param step string
local function runStep(step)
    local word, rest = step:match("^(%S+)%s*(.-)$")
    local action = word == "open" and OPENERS[rest] or addon.SlashCommands[word]
    if not action then say(RED .. "unknown step|r " .. step) return end
    addon.Log.Protected("testList.step", "a step of a check failed: " .. step, action, rest)
end

-- Runs the steps one after the other; "wait 5" goes on after 5 seconds.
---@param steps string[]
---@param from integer
local function runSteps(steps, from)
    for index = from, #steps do
        local seconds = tonumber(steps[index]:match("^wait (%d+)$"))
        if seconds then
            C_Timer.After(seconds, function() runSteps(steps, index + 1) end)
            return
        end
        runStep(steps[index])
    end
end

---@param block table
---@param check table
---@return string
local function keyOf(block, check) return block.feature .. "." .. check.id end

-- The practice duel of the check before would block this one's; a duel with a player goes on.
---@param variant string[]
local function endPracticeDuel(variant)
    local session = addon.Duels.Busy() and addon.Duels.session
    if not session or session.seats.a.kind == "remote" or session.seats.b.kind == "remote" then return end
    for _, step in ipairs(variant) do
        if step:match("^duel bot") or step:match("^npcduel") or step:match("^caught setup") or step:match("^dungeon talk") then
            addon.Duels.End("abort")
            return
        end
    end
end

---@param record { result: string }|nil
---@return string
local function resultText(record)
    if not record then return GRAY .. "open|r" end
    return record.result == "ok" and GREEN .. "ok|r" or RED .. "fail|r"
end

---@param variant string[]
---@return string|nil the language the variant wants and the addon does not show yet
local function missingLanguage(variant)
    for _, step in ipairs(variant) do
        local code = step:match("^locale (%S+)$")
        if code and code ~= addon.Locale.code then return code end
    end
end

---@param block table
---@param check table
function TestList.Run(block, check)
    local list, key = saved(), keyOf(block, check)
    list.last = key
    say(("%s%s %s|r %s"):format(YELLOW, block.word, check.id, addon.Utility.Escape(check.text)))
    if check.needs ~= "" then say(GRAY .. "you need:|r " .. addon.Utility.Escape(check.needs)) end
    local count = #check.setup
    if count > 0 then
        local number = (tonumber(list.variants[key]) or 0) % count + 1
        local variant = check.setup[number]
        local language = missingLanguage(variant)
        if language then
            runStep("locale " .. language)
            say("type /reload, then /ggd " .. block.word .. " " .. check.id .. " again")
            return
        end
        list.variants[key] = number
        if count > 1 then say(("variant %d of %d; run it again for the next one"):format(number, count)) end
        endPracticeDuel(variant)
        runSteps(variant, 1)
    end
    say(GRAY .. "then: /ggd ok, or /ggd fail <what went wrong>|r")
end

---@param block table
local function listChecks(block)
    local results = saved().results
    say(("%s%s|r %s"):format(YELLOW, block.word, block.title))
    for _, check in ipairs(block.checks) do
        local record = results[keyOf(block, check)]
        say(("%s %s %s%s"):format(check.id, resultText(record), shortened(check.text, LIST_BYTES),
            record and record.note and " " .. RED .. addon.Utility.Escape(record.note) .. "|r" or ""))
    end
    say(GRAY .. "run one with /ggd " .. block.word .. " <check>|r")
end

---@param block table
---@param arguments string|nil
local function command(block, arguments)
    local id = tostring(arguments or ""):match("^%s*(%S*)")
    if id == "" then listChecks(block) return end
    for _, check in ipairs(block.checks) do
        if check.id:lower() == id:lower() then TestList.Run(block, check) return end
    end
    say("no check " .. addon.Utility.Escape(id) .. " in " .. block.word)
end

for _, block in ipairs(CHECKS) do
    addon.SlashCommands[block.word] = function(arguments)
        addon.Log.Protected("testList." .. block.word, "a check could not start", command, block, arguments)
    end
end

addon.SlashCommands.test = function(arguments)
    local feature, rest = tostring(arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
    for _, block in ipairs(CHECKS) do
        if block.feature == feature:lower() or block.word == feature:lower() then
            addon.SlashCommands[block.word](rest)
            return
        end
    end
    say("usage: test <feature id> [<check>]; every feature: /ggd tests")
end

-- One entry per feature, a few on a line: a chat window holds little.
addon.SlashCommands.tests = function()
    local results = saved().results
    local parts, done, failed, total = {}, 0, 0, 0
    for index, block in ipairs(CHECKS) do
        local ok, bad = 0, 0
        for _, check in ipairs(block.checks) do
            local record = results[keyOf(block, check)]
            if record then if record.result == "ok" then ok = ok + 1 else bad = bad + 1 end end
        end
        done, failed, total = done + ok, failed + bad, total + #block.checks
        local color = bad > 0 and RED or (ok == #block.checks and GREEN or GRAY)
        parts[#parts + 1] = ("%s %s%d/%d|r"):format(block.word, color, ok, #block.checks)
        if #parts == 5 or index == #CHECKS then say(table.concat(parts, ", ")); parts = {} end
    end
    say(("%d of %d ok, %d failed. /ggd next runs the next one"):format(done, total, failed))
end

------------------------------------------------------------------ results

---@param result "ok"|"fail"
---@param note string
local function record(result, note)
    local list = saved()
    if not list.last then say("run a check first, such as /ggd testshop 1") return end
    note = addon.Utility.TruncateUtf8(note, NOTE_BYTES)
    list.results[list.last] = { result = result, at = addon.Utility.Now(), note = note ~= "" and note or nil }
    addon.AzeCaught.Journal("INFORMATION", "selftest", ("check %s: %s %s"):format(list.last, result, note), {})
    say(list.last .. " " .. resultText(list.results[list.last]) .. " saved. /ggd next runs the next one")
end

addon.SlashCommands.ok = function(arguments) record("ok", tostring(arguments or ""):match("^%s*(.-)%s*$")) end
addon.SlashCommands.fail = function(arguments)
    local note = tostring(arguments or ""):match("^%s*(.-)%s*$")
    if note == "" then say("say what went wrong: /ggd fail <text>") return end
    record("fail", note)
end

-- The first check without a result after the one that ran last, from the top again at the end.
addon.SlashCommands.next = function()
    local list = saved()
    local first, passed, following = nil, false, nil
    for _, block in ipairs(CHECKS) do
        for _, check in ipairs(block.checks) do
            local key = keyOf(block, check)
            if key == list.last then passed = true
            elseif not list.results[key] then
                first = first or { block, check }
                if passed then following = following or { block, check } end
            end
        end
    end
    local found = following or first
    if not found then say("every other check has a result: /ggd tests") return end
    addon.Log.Protected("testList.next", "a check could not start", TestList.Run, found[1], found[2])
end

------------------------------------------------------------------ a humanoid for the boss books

local HUMANOID = { npc = 232, name = "Farmer Ray", level = 23, classification = "normal" }

addon.SlashCommands.humanoid = function()
    addon.Log.Protected("testList.humanoid", "the humanoid companion could not join", function()
        local AzeCaught = addon.AzeCaught
        local wanted = addon.DuelAbilities.CREATURE_TYPES.humanoid
        for _, companion in ipairs(AzeCaught.Party()) do
            if addon.DuelAbilities.TypeOf(companion) == wanted then say(addon.Utility.Escape(companion.n) .. " is your humanoid") return end
        end
        local now = addon.Utility.Now()
        local entry = AzeCaught.NoteFound({ npc = HUMANOID.npc, name = HUMANOID.name, level = HUMANOID.level,
            classification = HUMANOID.classification, stats = { type = wanted } }, now)
        if not entry then say("no humanoid could be added") return end
        entry.caught = entry.caught + 1
        AzeCaught.Reconcile()
        for _, companion in ipairs(AzeCaught.Roster()) do
            if companion.npc == HUMANOID.npc then
                if not AzeCaught.IsActive(companion.uid) then
                    AzeCaught.MoveToParty(companion.uid, math.min(#AzeCaught.Party() + 1, AzeCaught.MAXIMUM_ACTIVE), now)
                end
                break
            end
        end
        addon.Events.Fire("CAUGHT_CHANGED")
        say(HUMANOID.name .. " is your humanoid, last in the party")
    end)
end

------------------------------------------------------------------ a prepared Survivor run

local MENUS = { levelup = true, elementmenu = true, pathmenu = true }
local NUMBERS = { time = true, level = true, hp = true }   -- time in minutes

-- Builds a free run from words such as "volcano=3 bolt=2+fire level=20 time=5 pathmenu": abilities and paths with their
-- level (default 1; a path brings its ability), "+element", and one menu that is open at the start.
---@param words string
---@return SurvivorRun|nil run
---@return string|nil problem
function TestList.SurvivorRun(words)
    local Survivor = addon.Survivor
    local run = Survivor.NewRun(addon.Utility.Me(), 0, addon.Api.Random)
    run.practice = true
    local menu, last, numbers = nil, nil, {}
    for word in words:gmatch("%S+") do
        local key, value, element = word:match("^(%a+)=?(%d*)%+?(%a*)$")
        local path = key and Survivor.PATH_BY_KEY[key]
        local ability = path and path.of or key
        if key and MENUS[key] then menu = key
        elseif key and NUMBERS[key] and value ~= "" then numbers[key] = tonumber(value)
        elseif key and Survivor.ITEM_BY_KEY[ability] then
            for _ = 1, math.min(tonumber(value) or 1, Survivor.ITEM_BY_KEY[ability].maximum) do
                run.choices = { { key = ability } }
                Survivor.Choose(run, 1)
            end
            if path then
                run.choices = { { key = key, level = run.items[ability], pick = "path" } }
                Survivor.Choose(run, 1)
            end
            if element ~= "" then
                if not Survivor.ELEMENT_BY_KEY[element] then return nil, "no element " .. element end
                run.elements[ability] = element
            end
            last = ability
        else
            return nil, "unknown word " .. word
        end
    end
    if last then run.choices = nil end
    if numbers.level then run.level = math.max(1, numbers.level); run.xpNext = 3 + 2 * run.level end
    if numbers.time then run.time = numbers.time * 60 end
    if numbers.hp then run.hp = math.min(run.maxHp, math.max(1, numbers.hp)) end
    if menu == "levelup" then
        run.choices = Survivor.Offer(run)
    elseif menu == "pathmenu" and last and #Survivor.PathAbilities(run) == 0 then
        -- no ability is left for a path: a pick first, so that the skipped menu is seen while the run is shown
        run.pathDue, run.choices = 1, {}
        for _, item in ipairs(Survivor.ITEMS) do
            local level = run.items[item.key] or 0
            if level > 0 and level < item.maximum and #run.choices < 3 then run.choices[#run.choices + 1] = { key = item.key, level = level + 1 } end
        end
        if #run.choices == 0 then run.choices = nil end
    elseif menu and last then   -- taking an ability again at its level opens the menu that is due
        local level = run.items[last]
        run[menu == "elementmenu" and "elementDue" or "pathDue"] = 1
        run.choices = { { key = last } }
        Survivor.Choose(run, 1)
        run.items[last] = level
    end
    return run
end

addon.SlashCommands.survivor = function(arguments)
    addon.Log.Protected("testList.survivor", "the prepared Survivor run failed", function()
        local Arena = addon.SurvivorArena
        local open = Arena.state.run
        if open and not open.practice then say("a real Survivor run is on: finish it first") return end
        local run, problem = TestList.SurvivorRun(tostring(arguments or ""):lower())
        if not run then
            say(addon.Utility.Escape(problem or "") .. "; usage: survivor <ability or path>[=level][+element] ... [level=n] [time=minutes] [hp=n] [levelup|elementmenu|pathmenu]")
            return
        end
        if open then Arena.Start() end   -- the same button gives the running one up
        game("survivor")
        if Arena.Start(run) then say("a free Survivor run: nothing is booked") else say("the Survivor run did not start") end
    end)
end
