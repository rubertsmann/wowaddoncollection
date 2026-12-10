local addonName, addon = ...

-- The rogue's side of a lockbox job: logs each box of a job the rogue unlocked and fills the return mail. After every
-- Pick Lock cast (a job row's Unlock button, which names its job, or by hand) and when the mailbox opens, the unlocked
-- lockboxes in the bags are compared with what the jobs already logged (BoxJobs:RecordUnlocked); the guild is told
-- about each job that changed.
-- Once every box of a job is unlocked its return mail is planned, and at an open mailbox the Send Mail form is filled
-- with it by itself while the lockbox view is switched on; sending stays the player's click.
---@class BoxUnlockerModule
local BoxUnlocker = {}
addon.BoxUnlocker = BoxUnlocker

-- the bag shows a box as unlocked only a moment after the cast
local AFTER_CAST_SECONDS = 0.8
-- after the mailbox opened, the auto-take of new lockbox mails goes first
local AFTER_MAIL_SHOW_SECONDS = 2
-- a row's Unlock click names its job for the cast that follows within this time
local EXPECT_SECONDS = 10

---@type { jobID: string, at: number }|nil
local expected

---@return number
local function clock() return type(GetTime) == "function" and GetTime() or 0 end

-- The next Pick Lock is cast from the row of `jobID`: its unlocked box goes to that job.
---@param jobID string
function BoxUnlocker.Expect(jobID) expected = { jobID = jobID, at = clock() } end

---@param seconds number
---@param callback function
local function after(seconds, callback)
    if C_Timer and C_Timer.After then C_Timer.After(seconds, callback) else callback() end
end

-- Fills the Send Mail form with my first open return mail of a lockbox job whose boxes are all unlocked, when the
-- mailbox is open and the form is free.
function BoxUnlocker.FillReturnMail()
    local MailSender, boxBoard = addon.MailSender, addon.boxJobs
    if not (MailSender and boxBoard and MailSender.MailboxOpen()) or MailSender.state ~= "idle" then return end
    if not addon.Model.MailViewOn(addon.db and addon.db.ui, "boxes") then return end
    if next(MailSender.AttachedCounts()) ~= nil then return end
    local mailQueue = MailSender.Planned()
    for _, job in ipairs(mailQueue and mailQueue:Open() or {}) do
        local boxJob = job.mode == "boxret" and boxBoard:Get(job.orderID)
        if boxJob and addon.BoxJobs.State(boxJob) == "unlocked" then
            local started, reason = MailSender.FillJob(job.id)
            if started then
                addon.Log.Information("box.unlock", "the return mail was filled", { job = boxJob.id })
                return
            end
            addon.Log.Information("box.unlock", "the return mail could not be filled", { job = boxJob.id, reason = reason })
        end
    end
end

-- Logs the boxes unlocked since the last check on my jobs as the rogue; true when a job changed.
---@return boolean
function BoxUnlocker.Check()
    local boxBoard, myName = addon.boxJobs, addon.Utility.Me()
    if not (boxBoard and myName) then return false end
    local unlocked = {}
    for _, box in ipairs(addon.Api.BagLockboxes()) do
        if not box.locked then unlocked[box.itemID] = (unlocked[box.itemID] or 0) + 1 end
    end
    if next(unlocked) == nil then return false end
    if not addon.Privacy.Sharing(addon.db and addon.db.ui) then
        addon.Log.Information("box.unlock", "unlocked lockboxes were not logged: I only read", {})
        return false
    end
    local preferred = expected and clock() - expected.at <= EXPECT_SECONDS and expected.jobID or nil
    local changed = boxBoard:RecordUnlocked(myName, unlocked, preferred)
    for _, job in ipairs(changed) do
        if job.id == preferred then expected = nil end
        addon.Log.Information("box.unlock", "unlocked lockboxes were logged on their job", { job = job.id })
        if addon.Communication.BroadcastBoxJob then addon.Communication.BroadcastBoxJob(job) end
    end
    if #changed == 0 then return false end
    if addon.Events then addon.Events.Fire("DATA_CHANGED", "boxes") end
    BoxUnlocker.FillReturnMail()
    return true
end

---@param unit any
---@param _ any cast GUID
---@param spellID any
function BoxUnlocker.OnSpellCast(unit, _, spellID)
    if unit == "player" and spellID == addon.Api.PICK_LOCK_SPELL_ID then after(AFTER_CAST_SECONDS, BoxUnlocker.Check) end
end

function BoxUnlocker.OnMailShow()
    after(AFTER_MAIL_SHOW_SECONDS, function()
        if not BoxUnlocker.Check() then BoxUnlocker.FillReturnMail() end
    end)
end
