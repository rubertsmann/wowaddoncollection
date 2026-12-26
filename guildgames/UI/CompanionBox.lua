local addonName, addon = ...

-- The companion box: the party (up to MAXIMUM_ACTIVE sockets on a belt at the top) and every other companion on a
-- ring of round portraits below it, a page at a time. The innkeeper's box tab (UI/InnkeeperTab.lua) opens all of it
-- (mode "box"): drag a box portrait onto a socket to swap (or fill a free one), a party portrait onto another socket to
-- swap their places or onto the ring to store it; the ring's centre turns into the release gate while dragging. A right
-- click opens the menu (to the party or the box, rename, details, release). Every release asks first.
-- The library's box button opens it anywhere, folded to the belt (mode "party"); the fold button shows the box below it
-- to look at (mode "look"). In both the party's order is all that can change: nothing enters or leaves the box.
-- Combat, a duel and Escape close it, mode "box" also the innkeeper's dialog closing. The layout comes from
-- Model.CompanionBoxLayout, the drop targets from Model.CompanionBoxDrop.
---@class CompanionBoxModule
local CompanionBox = {}
addon.CompanionBox = CompanionBox

local Text, Format, Model = addon.Text, addon.Locale.Format, addon.Model

local GOLD = { 1, 0.82, 0.2 }
local RELEASE_COLOR = { 1, 0.54, 0.36 }
local BOX_ICON = "Interface\\Icons\\INV_Box_01"
local RELEASE_ICON = "Interface\\Icons\\Ability_Rogue_Sprint"
local LOOK_ICON = "Interface\\Icons\\INV_Misc_Spyglass_03"
CompanionBox.SORT_ICONS = { new = "Interface\\Icons\\INV_Misc_PocketWatch_01", level = "Interface\\Icons\\Spell_Nature_Strength",
    rarity = "Interface\\Icons\\INV_Misc_Rune_01", type = "Interface\\Icons\\Ability_Hunter_BeastTaming" }
local RARITY_RGB = { normal = { 0.75, 0.75, 0.75 }, elite = GOLD, rare = { 0.35, 0.65, 1 }, rareelite = { 0.7, 0.45, 1 }, worldboss = { 1, 0.55, 0.25 } }

---@alias CompanionBoxMode "box"|"look"|"party"
---@type { mode: CompanionBoxMode, page: integer, drag?: table, menuUid?: string, confirmUid?: string }
CompanionBox.state = { mode = "box", page = 1 }
local state = CompanionBox.state
local widgets = {}
CompanionBox.widgets = widgets

local function hideTooltip()
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

-- The box sort (db.ui.box.sort, shared by the account's characters): one of AzeCaught.BOX_SORTS, default "new".
---@return string
function CompanionBox.Sort()
    local ui = addon.Store.db.ui
    local box = type(ui.box) == "table" and ui.box or {}
    for _, key in ipairs(addon.AzeCaught.BOX_SORTS) do if box.sort == key then return key end end
    return addon.AzeCaught.BOX_SORTS[1]
end

-- The name of box sort `sort` (the sort button's tooltip).
---@param sort string
---@return string
function CompanionBox.SortName(sort)
    if sort == "level" then return Text["Highest level first"] end
    if sort == "rarity" then return Text["Rarest first"] end
    if sort == "type" then return Text["By creature type"] end
    return Text["Newest first"]
end

-- Moves the box sort to the next one and redraws.
function CompanionBox.NextSort()
    local ui = addon.Store.db.ui
    ui.box = type(ui.box) == "table" and ui.box or {}
    ui.box.sort = addon.AzeCaught.NextBoxSort(CompanionBox.Sort())
    state.page = 1
    CompanionBox.Refresh()
end

-- Whether companions can move between party and box and be released: only in the innkeeper's box.
---@return boolean
function CompanionBox.CanExchange() return state.mode == "box" end

-- Why the box cannot be used now, and its text
CompanionBox.Refusal, CompanionBox.RefusalText = addon.UIHelpers.WindowRefusal, addon.UIHelpers.WindowRefusalText

------------------------------------------------------------------ actions

local function changed(trainingCancelled)
    if trainingCancelled then addon.Print(Text["The running training was cancelled."]) end
    addon.Catcher.PublishSoon(true)
    addon.Events.Fire("CAUGHT_CHANGED")
end

-- The pure drop result applied: swap, join, order, store; release asks first. Returns the action done (or asked) or
-- nil when nothing happened.
---@param uid string the dragged companion
---@param from "party"|"box"
---@param drop table|nil Model.CompanionBoxDrop
---@return string|nil
function CompanionBox.Drop(uid, from, drop)
    local AzeCaught, now = addon.AzeCaught, addon.Utility.Now()
    local fromSlot
    for index, companion in ipairs(AzeCaught.Party()) do if companion.uid == uid then fromSlot = index end end
    local action = Model.CompanionBoxAction(from, drop, #AzeCaught.Party(), fromSlot, not CompanionBox.CanExchange())
    if not action then return nil end
    local refusal = CompanionBox.Refusal()
    if refusal then addon.Print(CompanionBox.RefusalText(refusal)) return nil end
    local ok, reason, trainingCancelled
    if action == "release" then
        CompanionBox.AskRelease(uid)
        return action
    elseif action == "store" then
        ok, reason, trainingCancelled = AzeCaught.MoveToBox(uid, now)
    elseif action == "order" then
        ok, reason = AzeCaught.ReorderParty(uid, drop.slot)
    else
        ok, reason, trainingCancelled = AzeCaught.MoveToParty(uid, drop.slot, now)
    end
    AzeCaught.Journal("DEBUG", "box.drop", "a box drop", { uid = uid, from = from, action = action, slot = drop.slot, ok = ok and true or false, reason = reason })
    if not ok then
        if reason ~= "same" then addon.Print(CompanionBox.RefusalText(reason)) end
        return nil
    end
    changed(trainingCancelled)
    return action
end

-- Moves `uid` between party and box from the menu: a boxed one joins the party when it has room.
---@param uid string
function CompanionBox.Toggle(uid)
    local AzeCaught = addon.AzeCaught
    if AzeCaught.IsActive(uid) then
        CompanionBox.Drop(uid, "party", { kind = "box" })
    elseif #AzeCaught.Party() < AzeCaught.MAXIMUM_ACTIVE then
        CompanionBox.Drop(uid, "box", { kind = "party", slot = #AzeCaught.Party() + 1 })
    end
end

-- Asks before releasing `uid` (the confirm dialog).
---@param uid string
function CompanionBox.AskRelease(uid)
    local companion = addon.AzeCaught.Companion(uid)
    if not (companion and widgets.confirm and CompanionBox.CanExchange()) then return end
    CompanionBox.CloseMenu()
    state.confirmUid = uid
    local confirm = widgets.confirm
    confirm.portrait.view.Show({ npc = companion.npc, disp = companion.disp })
    confirm.title:SetText(Format(Text["Release {name}?"], { name = addon.Utility.Escape(addon.AzeCaught.ShownName(companion)) }))
    confirm.detail:SetText(Format(Text["{rarity} · DLvl {n}"], { rarity = Model.RarityText(companion.cls),
        n = addon.Arena.DuelLevel(addon.Arena.Fighter(companion)) }))
    confirm:Show()
end

-- The confirm dialog's Release: the companion is gone for good.
---@return boolean
function CompanionBox.ConfirmRelease()
    local uid = state.confirmUid
    CompanionBox.CancelRelease()
    if not uid then return false end
    local refusal = CompanionBox.Refusal()
    if refusal then addon.Print(CompanionBox.RefusalText(refusal)) return false end
    local ok, reason = addon.AzeCaught.Release(uid)
    if not ok then addon.Print(CompanionBox.RefusalText(reason)) return false end
    if widgets.frame then addon.Animate.Burst("box.release", widgets.frame, widgets.centre, 0, 0, { count = 18, color = RELEASE_COLOR, speed = 110, duration = 0.8 }) end
    changed(false)
    return true
end

function CompanionBox.CancelRelease()
    state.confirmUid = nil
    if widgets.confirm then
        widgets.confirm.portrait.view.Show(nil)
        widgets.confirm:Hide()
    end
end

------------------------------------------------------------------ the right-click menu

function CompanionBox.CloseMenu()
    state.menuUid = nil
    if widgets.menu then
        widgets.menu.edit:ClearFocus()
        widgets.menu:Hide()
    end
end

-- Opens the menu of `uid` at `anchor`.
---@param uid string
---@param anchor table
function CompanionBox.OpenMenu(uid, anchor)
    local AzeCaught, menu = addon.AzeCaught, widgets.menu
    local companion = AzeCaught.Companion(uid)
    if not (companion and menu) then return end
    hideTooltip()
    state.menuUid = uid
    local boxed = AzeCaught.IsBoxed(uid)
    menu.title:SetText(addon.Utility.Escape(AzeCaught.ShownName(companion)))
    menu.move:SetLabel(boxed and Text["To the party"] or Text["Into the box"])
    menu.move:SetEnabled(not boxed or #AzeCaught.Party() < AzeCaught.MAXIMUM_ACTIVE)
    menu.rename:SetEnabled(AzeCaught.CanRename(companion))
    menu.arrange(CompanionBox.CanExchange())
    menu.edit:Hide(); menu.edit:SetText("")
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    menu:Show()
end

function CompanionBox.StartRename()
    local menu = widgets.menu
    if not (menu and state.menuUid) then return end
    menu.edit:SetText(""); menu.edit:Show(); menu.edit:SetFocus()
end

function CompanionBox.ConfirmRename()
    local menu, uid = widgets.menu, state.menuUid
    if not (menu and uid) then return end
    if addon.Catcher.Rename(uid, menu.edit:GetText() or "") then
        CompanionBox.CloseMenu()
        CompanionBox.Refresh()
    else
        menu.edit:SetFocus()
    end
end

------------------------------------------------------------------ drag and drop

-- The cursor in the window's pixels from its top left (y down), or nil.
---@return number|nil
---@return number|nil
function CompanionBox.Cursor()
    local frame = widgets.frame
    if not (frame and GetCursorPosition) then return nil end
    local x, y = GetCursorPosition()
    local scale, left, top = tonumber(frame:GetEffectiveScale()), tonumber(frame:GetLeft()), tonumber(frame:GetTop())
    if not (tonumber(x) and tonumber(y) and scale and scale > 0 and left and top) then return nil end
    return x / scale - left, top - y / scale
end

local function showGate(active)
    local centre = widgets.centre
    if not centre then return end
    active = active and CompanionBox.CanExchange()
    addon.UIHelpers.SetTextureOr(centre.icon, active and RELEASE_ICON or BOX_ICON, active and RELEASE_COLOR or GOLD)
    centre.ring:SetVertexColor(active and RELEASE_COLOR[1] or GOLD[1], active and RELEASE_COLOR[2] or GOLD[2], active and RELEASE_COLOR[3] or GOLD[3], active and 1 or 0.6)
    centre.count:SetShown(not active)
    widgets.ringTrack:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], active and state.drag and state.drag.from == "party" and 0.8 or 0.35)
end

-- A drag starts at a socket (`from` "party") or a box portrait ("box") holding `uid`.
---@param uid string
---@param from "party"|"box"
function CompanionBox.StartDrag(uid, from)
    local companion = addon.AzeCaught.Companion(uid)
    if not (companion and widgets.ghost) then return end
    if from == "box" and not CompanionBox.CanExchange() then
        addon.Print(Text["Go to an innkeeper to put it into your party."])
        return
    end
    CompanionBox.CloseMenu(); hideTooltip()
    state.drag = { uid = uid, from = from }
    widgets.ghost.view.Show({ npc = companion.npc, disp = companion.disp })
    widgets.ghost.frame:Show()
    showGate(true)
    CompanionBox.Refresh()
end

-- The drag ends: the drop under the cursor applies; nothing valid there snaps back with a shake.
---@return string|nil action
function CompanionBox.EndDrag()
    local drag = state.drag
    if not drag then return nil end
    state.drag = nil
    widgets.ghost.view.Show(nil); widgets.ghost.frame:Hide()
    showGate(false)
    local x, y = CompanionBox.Cursor()
    local drop = x and Model.CompanionBoxDrop(CompanionBox.layout, drag.from, x, y) or nil
    local action = CompanionBox.Drop(drag.uid, drag.from, drop)
    if not action and widgets.frame then addon.Animate.Shake(widgets.frame, 4, 3) end
    if action and action ~= "release" and widgets.frame then
        addon.Animate.Burst("box.drop", widgets.frame, widgets.frame, (x or 0) - CompanionBox.layout.width / 2, -(y or 0) + CompanionBox.layout.height / 2,
            { count = 14, color = GOLD, speed = 90, duration = 0.6 })
    end
    CompanionBox.Refresh()
    return action
end

-- Every frame of a drag: the ghost follows the cursor, the socket or gate under it glows.
function CompanionBox.UpdateDrag()
    local drag = state.drag
    if not drag then return end
    local x, y = CompanionBox.Cursor()
    if not x then return end
    widgets.ghost.frame:ClearAllPoints()
    widgets.ghost.frame:SetPoint("CENTER", widgets.frame, "TOPLEFT", x, -y)
    local drop = Model.CompanionBoxDrop(CompanionBox.layout, drag.from, x, y)
    for slot, socket in ipairs(widgets.sockets) do
        socket.glow:SetAlpha(drop and drop.kind == "party" and drop.slot == slot and 0.9 or 0)
    end
    if CompanionBox.CanExchange() then widgets.centre.glow:SetAlpha(drop and drop.kind == "release" and 0.9 or 0.25) end
end

------------------------------------------------------------------ building

---@param rect table
---@param region table
local function place(region, rect)
    region:ClearAllPoints()
    if not rect then region:Hide() return end
    region:SetPoint("TOPLEFT", widgets.frame, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
    region:Show()
end

local function showCompanionTooltip(owner, companion, boxed)
    if not (GameTooltip and companion) then return end
    local hint
    if CompanionBox.CanExchange() then
        local training = not boxed and addon.Arena.TrainingOf(companion.uid) ~= nil
        hint = training and Text["Its training stops when it goes into the box (no refund)."] or nil
    elseif boxed then
        hint = Text["Go to an innkeeper to put it into your party."]
    end
    if addon.AzeCaught.Main() == companion then
        local main = Text["Main companion: it plays the games and is shown first."]
        hint = hint and main .. "\n" .. hint or main
    end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    addon.AzeCaughtPanel.ShowCompanionTooltip(GameTooltip, companion, hint)
end

local LEVEL_DISC = 20   -- the black disc under the duel level number

-- One portrait button (a socket or a box slot) of `size`: the portrait, a glow, a duel level badge; drag and right click.
---@param size number
---@param from "party"|"box"
---@return table
local function portraitButton(size, from)
    local frame = widgets.frame
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(size, size)
    pcall(button.RegisterForClicks, button, "RightButtonUp")
    pcall(button.RegisterForDrag, button, "LeftButton")
    local glow = addon.PetView.Shape(button, "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\Ring", size + 16, GOLD, "BACKGROUND", -1)
    glow:SetBlendMode("ADD"); glow:SetAlpha(0)
    local portrait = addon.PetView.Portrait(button, size, { area = "box", view = { turn = false, zoom = false, zoomMemory = false,
        fallback = { icon = addon.ModelView.PAW_ICON, size = math.floor(size * 0.6), y = math.floor(size * 0.2) } } })
    portrait.frame:SetPoint("CENTER")
    pcall(portrait.view.frame.EnableMouse, portrait.view.frame, false)
    local cover = CreateFrame("Frame", nil, button)
    cover:SetAllPoints(button); cover:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
    -- the duel level on a black disc in the bottom right corner, so it reads over any model
    local levelBack = addon.PetView.Shape(cover, "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\Disc", LEVEL_DISC,
        { 0, 0, 0, 0.85 }, "ARTWORK")
    levelBack:ClearAllPoints(); levelBack:SetPoint("CENTER", cover, "BOTTOMRIGHT", -LEVEL_DISC / 2 + 4, LEVEL_DISC / 2 - 4); levelBack:Hide()
    local level = cover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    level:SetPoint("CENTER", levelBack, "CENTER", 0, 0)
    local plus = cover:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    plus:SetPoint("CENTER"); plus:SetText("+"); plus:Hide()
    local hourglass = cover:CreateTexture(nil, "OVERLAY")
    hourglass:SetSize(14, 14); hourglass:SetPoint("TOPRIGHT", 2, 2); hourglass:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    addon.UIHelpers.MakeRound(hourglass, cover); hourglass:Hide()
    local dot = cover:CreateTexture(nil, "OVERLAY")
    dot:SetSize(8, 8); dot:SetPoint("TOP", 0, 6); dot:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    addon.UIHelpers.MakeRound(dot, cover); dot:Hide()
    local item = { button = button, portrait = portrait, glow = glow, level = level, levelBack = levelBack, plus = plus, hourglass = hourglass, dot = dot, from = from }
    button:SetScript("OnDragStart", function()
        if item.uid then addon.Log.Protected("box.drag", "the box drag failed", CompanionBox.StartDrag, item.uid, from) end
    end)
    button:SetScript("OnDragStop", function() addon.Log.Protected("box.drop", "the box drop failed", CompanionBox.EndDrag) end)
    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" and item.uid then CompanionBox.OpenMenu(item.uid, self) end
    end)
    button:SetScript("OnEnter", function(self)
        if state.drag or not item.uid then return end
        addon.Log.Protected("box.tooltip", "the box tooltip failed", showCompanionTooltip, self, addon.AzeCaught.Companion(item.uid), from == "box")
    end)
    button:SetScript("OnLeave", hideTooltip)
    return item
end

-- Sets a portrait button to `companion` (nil: an empty socket).
---@param item table
---@param companion CompanionState|nil
local function dress(item, companion)
    item.uid = companion and companion.uid or nil
    local dragged = state.drag and state.drag.uid == item.uid
    if not companion then
        item.portrait.view.Show(nil)
        item.portrait.ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.45)
        item.level:SetText(""); item.levelBack:Hide(); item.plus:Show(); item.hourglass:Hide(); item.dot:Hide()
        item.button:SetAlpha(1)
        return
    end
    addon.ModelView.SetFallbackIcon(item.portrait.view, addon.ModelView.TypeIcon(companion))
    item.portrait.view.Show({ npc = companion.npc, disp = companion.disp })
    local color = RARITY_RGB[addon.AzeCaught.Classification(companion.cls)] or RARITY_RGB.normal
    item.portrait.ring:SetVertexColor(color[1], color[2], color[3], 0.95)
    item.level:SetText(tostring(addon.Arena.DuelLevel(addon.Arena.Fighter(companion))))
    item.levelBack:Show()
    item.plus:Hide()
    item.hourglass:SetShown(item.from == "party" and addon.Arena.TrainingOf(companion.uid) ~= nil)
    item.dot:SetShown(item.from == "party" and addon.AzeCaught.Main() == companion)
    item.button:SetAlpha(dragged and 0.35 or 1)
end

local function iconButton(parent, texture, size, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints()
    addon.UIHelpers.SetTextureOr(button.icon, texture, GOLD)
    if button.icon.SetTexCoord then button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    addon.UIHelpers.AddBorder(button, { GOLD[1], GOLD[2], GOLD[3], 0.8 }, 0)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnLeave", hideTooltip)
    return button
end

local function tooltipOn(button, title, line)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title(), GOLD[1], GOLD[2], GOLD[3])
        local text = line and line()
        if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
end

local function buildMenu(frame)
    local Widgets = addon.UI.Widgets
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetFrameLevel((frame:GetFrameLevel() or 1) + 30); menu:EnableMouse(true); menu:Hide()
    local plate = menu:CreateTexture(nil, "BACKGROUND"); plate:SetAllPoints(); plate:SetColorTexture(0.03, 0.03, 0.06, 0.97)
    addon.UIHelpers.AddBorder(menu, { 0.4, 0.4, 0.45, 1 }, 0)
    menu.title = Widgets.CreateFontString(menu, "GameFontNormalSmall", "LEFT")
    menu.title:SetPoint("TOPLEFT", 8, -6); menu.title:SetWidth(134); menu.title:SetWordWrap(false)
    local function row(label, onClick) return Widgets.CreateButton(menu, label, 134, 20, onClick) end
    menu.move = row(Text["To the party"], function() local uid = state.menuUid; CompanionBox.CloseMenu(); if uid then CompanionBox.Toggle(uid) end end)
    menu.rename = row(Text["Rename"], function() CompanionBox.StartRename() end)
    menu.details = row(Text["Details"], function()
        local uid = state.menuUid
        CompanionBox.CloseMenu()
        local companion = uid and addon.AzeCaught.Companion(uid)
        if companion and GameTooltip then
            GameTooltip:SetOwner(widgets.frame, "ANCHOR_RIGHT")
            addon.AzeCaughtPanel.ShowCompanionTooltip(GameTooltip, companion)
        end
    end)
    menu.release = row("|cffff8a5c" .. Text["Release..."] .. "|r", function() if state.menuUid then CompanionBox.AskRelease(state.menuUid) end end)
    local edit = Widgets.CreateEditBox(menu, 134)
    edit:SetPoint("TOPLEFT", menu.rename, "TOPLEFT", 0, 0); edit:SetAutoFocus(false); edit:SetFrameLevel((menu:GetFrameLevel() or 1) + 5)
    if edit.SetMaxLetters then edit:SetMaxLetters(addon.AzeCaught.MAXIMUM_NICK_CHARACTERS) end
    edit:SetScript("OnEnterPressed", function() CompanionBox.ConfirmRename() end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); self:Hide() end)
    edit:Hide()
    menu.edit = edit
    -- the rows from the top, without gaps: moving and releasing only where companions can change places with the box
    function menu.arrange(canExchange)
        local rows = canExchange and { menu.move, menu.rename, menu.details, menu.release } or { menu.rename, menu.details }
        menu.move:Hide(); menu.release:Hide()
        for index, button in ipairs(rows) do
            button:Show(); button:ClearAllPoints(); button:SetPoint("TOPLEFT", 8, -6 - index * 22)
        end
        menu:SetSize(150, 30 + #rows * 22)
    end
    widgets.menu = menu
end

local function buildConfirm(frame)
    local Widgets = addon.UI.Widgets
    local confirm = CreateFrame("Frame", nil, frame)
    confirm:SetAllPoints(frame); confirm:SetFrameLevel((frame:GetFrameLevel() or 1) + 40); confirm:EnableMouse(true); confirm:Hide()
    local dim = confirm:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.65)
    local box = CreateFrame("Frame", nil, confirm)
    box:SetSize(300, 130); box:SetPoint("CENTER", 0, 0)
    local plate = box:CreateTexture(nil, "BORDER"); plate:SetAllPoints(); plate:SetColorTexture(0.08, 0.08, 0.1, 0.97)
    addon.UIHelpers.AddBorder(box, { RELEASE_COLOR[1], RELEASE_COLOR[2], RELEASE_COLOR[3], 1 }, 0)
    confirm.portrait = addon.PetView.Portrait(box, 56, { area = "box.confirm", view = { turn = false, zoom = false, zoomMemory = false } })
    confirm.portrait.frame:SetPoint("TOPLEFT", 14, -14)
    confirm.title = Widgets.CreateFontString(box, "GameFontNormal", "LEFT")
    confirm.title:SetPoint("TOPLEFT", 82, -16); confirm.title:SetWidth(204); confirm.title:SetWordWrap(false)
    confirm.detail = Widgets.CreateFontString(box, "GameFontHighlightSmall", "LEFT")
    confirm.detail:SetPoint("TOPLEFT", 82, -36); confirm.detail:SetWidth(204); confirm.detail:SetWordWrap(false)
    local warning = Widgets.CreateFontString(box, "GameFontHighlightSmall", "LEFT")
    warning:SetPoint("TOPLEFT", 82, -54); warning:SetWidth(204)
    warning:SetText(Text["It leaves for good. This cannot be undone."])
    local keep = Widgets.CreateButton(box, Text["Keep"], 90, 22, function() CompanionBox.CancelRelease() end)
    keep:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -6, 12)
    local release = Widgets.CreateButton(box, Text["Release"], 90, 22, function() CompanionBox.ConfirmRelease() end)
    release:SetPoint("BOTTOMLEFT", box, "BOTTOM", 6, 12)
    widgets.confirm = confirm
end

local function build()
    if widgets.frame then return widgets.frame end
    local Widgets = addon.UI.Widgets
    local frameName = addon.FRAME_PREFIX .. "CompanionBox"
    local frame = CreateFrame("Frame", frameName, UIParent)
    widgets.frame = frame
    frame:SetSize(Model.BOX_WIDTH, Model.BOX_HEIGHT)
    frame:SetPoint("TOP", UIParent, "CENTER", 0, 30 + Model.BOX_HEIGHT / 2)   -- by its top: folding keeps the belt in place
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    table.insert(UISpecialFrames, frameName)
    local plate = frame:CreateTexture(nil, "BACKGROUND", nil, -2); plate:SetAllPoints(); plate:SetColorTexture(0.04, 0.04, 0.06, 0.96)
    local line = frame:CreateTexture(nil, "BORDER"); line:SetHeight(2); line:SetPoint("TOPLEFT", 0, -36); line:SetPoint("TOPRIGHT", 0, -36)
    line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.7)
    local layout = Model.CompanionBoxLayout(Model.BOX_PER_PAGE + 1, 1)
    local icon = frame:CreateTexture(nil, "ARTWORK"); icon:SetTexture(BOX_ICON)
    if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    widgets.icon = icon
    widgets.title = Widgets.CreateFontString(frame, "GameFontNormal", "LEFT")
    widgets.title:SetWordWrap(false)
    widgets.close = Widgets.CreateIconButton(frame, "decline", Model.BOX_ICON, Text["Close"], function() CompanionBox.Close("button") end)
    widgets.sort = iconButton(frame, CompanionBox.SORT_ICONS.new, Model.BOX_ICON, function() CompanionBox.NextSort() end)
    tooltipOn(widgets.sort, function() return CompanionBox.SortName(CompanionBox.Sort()) end, function() return Text["Click: the next sort order."] end)
    widgets.fold = iconButton(frame, LOOK_ICON, Model.BOX_ICON, function()
        addon.Log.Protected("box.fold", "folding the box failed", CompanionBox.ToggleFold)
    end)
    tooltipOn(widgets.fold, function() return state.mode == "party" and Text["Look into the box"] or Text["Hide the box"] end,
        function() return state.mode == "party" and Text["Only an innkeeper can swap companions in and out."] or nil end)
    -- the belt and the ring disc (built on the dungeon ring's body)
    local belt = frame:CreateTexture(nil, "BACKGROUND", nil, -1); belt:SetColorTexture(0.09, 0.09, 0.12, 1)
    widgets.belt = belt
    local ring = CreateFrame("Frame", nil, frame)
    widgets.ring = ring
    local body = addon.DungeonRing.NewBody(ring, { area = "box", tween = "box.fly", tooltip = function() end })
    body.frame.emblem:Hide(); body.frame.title:Hide(); body.frame.progress:Hide()
    widgets.ringBody, widgets.ringTrack = body, body.frame.track
    widgets.partyCount = Widgets.CreateFontString(frame, "GameFontNormal", "CENTER")
    local countHolder = CreateFrame("Frame", nil, frame)
    widgets.partyCountHolder = countHolder
    tooltipOn(countHolder, function() return Text["Your party"] end,
        function() return Format(Text["Up to {max} companions travel with you; they live, fight and train."], { max = addon.AzeCaught.MAXIMUM_ACTIVE }) end)
    countHolder:EnableMouse(true); countHolder:SetScript("OnLeave", hideTooltip)
    widgets.sockets = {}
    for slot = 1, addon.AzeCaught.MAXIMUM_ACTIVE do widgets.sockets[slot] = portraitButton(Model.BOX_SOCKET, "party") end
    widgets.slots = {}
    for slot = 1, Model.BOX_PER_PAGE do widgets.slots[slot] = portraitButton(Model.BOX_PORTRAIT, "box") end
    -- the centre: the box count, the release gate while dragging
    local centre = CreateFrame("Button", nil, frame)
    centre.ring = addon.PetView.Shape(centre, "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\RingThin", Model.BOX_CENTER, GOLD, "BORDER")
    centre.glow = addon.PetView.Shape(centre, "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\Ring", Model.BOX_CENTER + 18, RELEASE_COLOR, "BACKGROUND")
    centre.glow:SetBlendMode("ADD"); centre.glow:SetAlpha(0)
    centre.icon = centre:CreateTexture(nil, "ARTWORK"); centre.icon:SetSize(32, 32); centre.icon:SetPoint("CENTER", 0, 8)
    addon.UIHelpers.MakeRound(centre.icon, centre)
    centre.count = Widgets.CreateFontString(centre, "GameFontNormal", "CENTER"); centre.count:SetPoint("CENTER", 0, -20)
    tooltipOn(centre, function() return state.drag and Text["Release"] or Text["The box"] end, function()
        return state.drag and Text["Drop here to set it free (asks first)."]
            or Format(Text["{n} companions wait here, frozen."], { n = #addon.AzeCaught.Boxed() })
    end)
    centre:SetScript("OnLeave", hideTooltip)
    widgets.centre = centre
    widgets.previous = Widgets.CreateButton(frame, "<", 32, 32, function() state.page = state.page - 1; CompanionBox.Refresh() end)
    widgets.next = Widgets.CreateButton(frame, ">", 32, 32, function() state.page = state.page + 1; CompanionBox.Refresh() end)
    widgets.page = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "CENTER")
    widgets.ghost = addon.PetView.Portrait(frame, Model.BOX_SOCKET, { area = "box.ghost", view = { turn = false, zoom = false, zoomMemory = false } })
    widgets.ghost.frame:SetFrameLevel((frame:GetFrameLevel() or 1) + 20); widgets.ghost.frame:Hide()
    buildMenu(frame)
    buildConfirm(frame)
    frame:SetScript("OnUpdate", function() if state.drag then addon.Log.Protected("box.drag", "the box drag failed", CompanionBox.UpdateDrag) end end)
    frame:SetScript("OnHide", function() addon.Log.Protected("box.hide", "closing the box failed", CompanionBox.OnHidden) end)
    -- the parts every mode has: from the layout once (setMode places the rest)
    place(icon, layout.byName.icon); place(widgets.close, layout.byName.close)
    place(belt, layout.byName.belt); place(widgets.partyCount, layout.byName.partyCount); place(countHolder, layout.byName.partyCount)
    local ringRect = layout.byName.ring
    body.frame.backdrop:SetSize(ringRect.right - ringRect.left, ringRect.bottom - ringRect.top)
    body.frame.track:SetSize(2 * layout.radius + 4, 2 * layout.radius + 4)
    for slot, item in ipairs(widgets.sockets) do place(item.button, layout.sockets[slot]) end
    return frame
end

------------------------------------------------------------------ refresh, open, close

-- Ends what is under way: a drag (without a drop), the menu and the release question.
local function endInteraction()
    state.drag = nil
    hideTooltip()
    widgets.ghost.view.Show(nil); widgets.ghost.frame:Hide()
    for _, socket in ipairs(widgets.sockets) do socket.glow:SetAlpha(0) end
    widgets.centre.glow:SetAlpha(0)
    CompanionBox.CloseMenu(); CompanionBox.CancelRelease()
end

-- Sets the window up for `mode`: its height, title and which parts show. Refresh fills them.
---@param mode CompanionBoxMode
local function setMode(mode)
    endInteraction()
    state.mode, state.page = mode, 1
    local layout = Model.CompanionBoxLayout(0, 1, mode)
    local byName = layout.byName
    widgets.frame:SetSize(layout.width, layout.height)
    widgets.title:SetText(mode == "box" and Text["Companion box"] or Text["Your party"])
    place(widgets.title, byName.title); place(widgets.sort, byName.sort); place(widgets.fold, byName.fold)
    place(widgets.ring, byName.ring); place(widgets.centre, byName.centre)
end

-- Redraws the party, this page of the box, the counts and the page buttons.
function CompanionBox.Refresh()
    local frame = widgets.frame
    if not (frame and frame:IsShown()) then return end
    local AzeCaught = addon.AzeCaught
    local party, boxed = AzeCaught.Party(), AzeCaught.Boxed(CompanionBox.Sort())
    local layout = Model.CompanionBoxLayout(#boxed, state.page, state.mode)
    CompanionBox.layout, state.page = layout, layout.page
    widgets.partyCount:SetText(#party .. "/" .. AzeCaught.MAXIMUM_ACTIVE)
    addon.UIHelpers.SetTextureOr(widgets.sort.icon, CompanionBox.SORT_ICONS[CompanionBox.Sort()], GOLD)
    for slot, item in ipairs(widgets.sockets) do dress(item, party[slot]) end
    for slot, item in ipairs(widgets.slots) do
        local rect = layout.slots[slot]
        if rect then
            place(item.button, rect)
            dress(item, boxed[layout.first + slot])
        else
            dress(item, nil)
            item.button:Hide()
        end
    end
    widgets.centre.count:SetText(tostring(#boxed))
    if not state.drag then showGate(false) end
    place(widgets.previous, layout.byName.previous); place(widgets.next, layout.byName.next); place(widgets.page, layout.byName.page)
    if layout.pages > 1 then
        widgets.previous:SetEnabled(layout.page > 1); widgets.next:SetEnabled(layout.page < layout.pages)
        widgets.page:SetText(Format(Text["Page {page} of {pages}"], { page = layout.page, pages = layout.pages }))
    end
end

-- Opens the window in `mode` (default "box", the innkeeper's tab); an open window changes to it. Refused in a duel or
-- in combat. True when it opened.
---@param mode? CompanionBoxMode
---@return boolean
function CompanionBox.Open(mode)
    local refusal = CompanionBox.Refusal()
    if refusal then addon.Print(CompanionBox.RefusalText(refusal)) return false end
    addon.InnkeeperTab.CloseOthers("box")
    local frame = build()
    setMode(mode or "box")
    frame:Show()
    CompanionBox.Refresh()
    addon.Log.Information("box.open", "the companion box opened", { mode = state.mode, party = #addon.AzeCaught.Party(), box = #addon.AzeCaught.Boxed() })
    return true
end

-- The library's box button: opens the party view, or closes the window when it is open.
function CompanionBox.ToggleParty()
    if CompanionBox.IsOpen() then CompanionBox.Close("button") else CompanionBox.Open("party") end
end

-- The fold button: shows the box below the party to look at, or hides it again.
function CompanionBox.ToggleFold()
    if not CompanionBox.IsOpen() or CompanionBox.CanExchange() then return end
    setMode(state.mode == "party" and "look" or "party")
    CompanionBox.Refresh()
end

---@return boolean
function CompanionBox.IsOpen() return widgets.frame ~= nil and widgets.frame:IsShown() end

-- Closes the box (`reason` for the journal: "button", "gossip", "combat", "duel"); a running drag ends without a drop.
-- An NPC's dialog closing ("gossip") closes only the innkeeper's box, not the party view from the library.
---@param reason string
function CompanionBox.Close(reason)
    if not CompanionBox.IsOpen() or (reason == "gossip" and not CompanionBox.CanExchange()) then return end
    widgets.frame:Hide()
    CompanionBox.OnHidden()
    addon.Log.Information("box.close", "the companion box closed", { reason = reason })
end

-- The window hid (Escape, Close): a drag, the menu and the confirm end; the models are let go.
function CompanionBox.OnHidden()
    state.drag = nil
    if not widgets.frame then return end
    endInteraction()
    for _, item in ipairs(widgets.sockets) do item.portrait.view.Show(nil) end
    for _, item in ipairs(widgets.slots) do item.portrait.view.Show(nil) end
end

addon.Events.On("CAUGHT_CHANGED", function() addon.Log.Protected("box.refresh", "the box refresh failed", CompanionBox.Refresh) end)
addon.Events.On("DUEL_CHANGED", function(session)
    if addon.UIHelpers.IsDuelStarted(session) then CompanionBox.Close("duel") end
end)

local events = CreateFrame("Frame")
CompanionBox.events = events
pcall(events.RegisterEvent, events, "PLAYER_REGEN_DISABLED")
pcall(events.RegisterEvent, events, "PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then CompanionBox.Close("combat") return end
    if CompanionBox.introduced or not (C_Timer and C_Timer.After) then return end
    CompanionBox.introduced = true
    -- the first load with the box: one hint in chat (after the login lines) that resting companions now wait in the box
    C_Timer.After(6, function()
        addon.Log.Protected("box.intro", "the box hint failed", CompanionBox.Introduce)
    end)
end)

-- Once per character: the journal line and, when companions wait in the box, the chat hint. Returns the hint or nil.
---@return string|nil
function CompanionBox.Introduce()
    local counts = addon.AzeCaught.BoxIntroduction()
    if not (counts and counts.box > 0) then return nil end
    local hint = Format(Text["Your companions now travel as a party of up to {max}; the other {box} wait in the companion box. Open it at an innkeeper."],
        { max = addon.AzeCaught.MAXIMUM_ACTIVE, box = counts.box })
    addon.Print(hint)
    return hint
end
