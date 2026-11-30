-- wow-ui-sim scenario for ProfessionShare feature 061: fake orders and bags, the mailbox open with the order panel
-- next to it, and the addon window on its Mail tab.
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["PROFESSIONSHARE"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local me = addon.Utility.Me() or "Me-Realm"
local realm = me:match("%-(.+)$") or "Realm"
local crafter, guildie, other = "Threadwise-" .. realm, "Guildie-" .. realm, "Stitcher-" .. realm

-- recipes (catalog) and what I know
addon.Store.PutCatalog({
    [3865] = { name = "Bolt of Mageweave", produces = 4339, reagents = { { itemID = 4338, count = 5 } } },
    [2964] = { name = "Bolt of Silk Cloth", produces = 4305, reagents = { { itemID = 4306, count = 4 } } },
    [3873] = { name = "Black Swashbuckler's Shirt", produces = 10034, reagents = { { itemID = 4339, count = 1 }, { itemID = 4291, count = 1 } } },
})
addon.Store.PutCharacter({ name = me, rev = 99, professions = { [197] = { name = "Tailoring", rank = 250,
    recipes = { [2964] = true, [3873] = true } } } })

-- bags: 22 Mageweave Cloth, 2 Bolts of Silk Cloth
local BAG = { [1] = { itemID = 4338, count = 20 }, [2] = { itemID = 4338, count = 2 }, [3] = { itemID = 4305, count = 2 } }
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(bagID) return bagID == 0 and 16 or 0 end
C_Container.GetContainerItemInfo = function(bagID, slot)
    local entry = bagID == 0 and BAG[slot]
    if not entry then return nil end
    return { itemID = entry.itemID, stackCount = entry.count, isLocked = false, isBound = false }
end

-- orders: my request a crafter claimed (mats), my claim (crafted item), one I can craft (offer), one already sent
local board = addon.orders
-- the simulator's server time has a fraction; the game's is whole
if GetServerTime then local raw = GetServerTime; GetServerTime = function() return math.floor(raw()) end end
local rawNow = board.now
board.now = function() return math.floor(rawNow()) end
local mine = board:Create(me, 3865, 5, "for the bags")
board:Claim(mine.id, crafter)
local claimed = board:Create(guildie, 2964, 2, "")
board:Claim(claimed.id, me)
board:Create(other, 3873, 1, "white one please")
local sent = board:Create(me, 2964, 1, "")
board:Claim(sent.id, crafter)

addon.UI.Show()
addon.UI.SelectTab("mail")
do
    -- the simulator draws Blizzard's mail window without its art and text, and frames parented to it lose their text
    -- too; the panel is anchored to a stand-in lying exactly over the real (shown) window
    local realMailFrame = MailFrame
    if realMailFrame then realMailFrame:Show() end
    local standIn = CreateFrame("Frame", nil, UIParent)
    if realMailFrame then standIn:SetAllPoints(realMailFrame) else standIn:SetSize(340, 420); standIn:SetPoint("TOPLEFT", 20, -100) end
    MailFrame = standIn
    MailFrame:Show()
    addon.MailSender.OnMailShow()
    local queue = addon.MailSender.Queue()
    queue:ApplySent(sent.id .. ":mats", { [4306] = 4 })
end
addon.Events.Fire("DATA_CHANGED", "mail")
addon.MailPanel.Refresh()

-- send probe: what happens when the panel's Send runs
local REPORT = {}
local function out(...) local parts = {} for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end REPORT[#REPORT + 1] = table.concat(parts, " ") end
local probe = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "MAIL_FAILED", "MAIL_SEND_SUCCESS", "UI_ERROR_MESSAGE" }) do pcall(probe.RegisterEvent, probe, e) end
probe:SetScript("OnEvent", function(_, e, ...) out("EVENT", e, ...) end)
hooksecurefunc("SendMail", function(...) out("SendMail called", ...) end)
out("SendMailMailButton", tostring(SendMailMailButton), SendMailMailButton and SendMailMailButton:IsEnabled(), SendMailMailButton and SendMailMailButton:IsVisible())
out("SendMail protected?", tostring(issecurevariable and issecurevariable("SendMail")))
local jobID = mine.id .. ":mats"
out("empty", addon.MailSender.CreateEmpty(jobID))
out("state", addon.MailSender.state, "name", SendMailNameEditBox and SendMailNameEditBox:GetText(), "subject", SendMailSubjectEditBox and SendMailSubjectEditBox:GetText())
out("button after", SendMailMailButton and SendMailMailButton:IsEnabled(), SendMailMailButton and SendMailMailButton:IsVisible())
local ok, a, b = pcall(addon.MailSender.Send)
out("send", ok, a, b)
local ok2, err2 = pcall(SendMail, "Threadwise", "direct", "")
out("direct SendMail", ok2, err2)
error("REPORT\n" .. table.concat(REPORT, "\n"))
