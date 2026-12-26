local addonName, addon = ...

-- Small helpers every UI file uses (loaded first of the UI files). One place each, so a client difference (a missing
-- icon, an odd frame level) is handled the same way everywhere.
---@class UIHelpersModule
local UIHelpers = {}
addon.UIHelpers = UIHelpers

-- The window settings (db.ui), or an empty table before Store.Init (then nothing is remembered).
---@return table
function UIHelpers.Settings() return (addon.db and addon.db.ui) or {} end

-- Shows `path` on `texture`. When this client has no such file (SetTexture returns false) it shows `fallback`: another
-- path, or a colour { red, green, blue, alpha? } as a flat tile.
---@param texture table
---@param path string
---@param fallback string|number[]
---@return boolean shown true when `path` itself was shown
function UIHelpers.SetTextureOr(texture, path, fallback)
    if texture:SetTexture(path) ~= false then return true end
    if type(fallback) == "table" then
        texture:SetColorTexture(fallback[1], fallback[2], fallback[3], fallback[4] or 1)
    else
        texture:SetTexture(fallback)
    end
    return false
end

-- A square button for one shop item outside the inventory (a game's item slot): the icon, the owned count, a gold frame
-- while `button:Paint(armed)` says it is armed, greyed out while none is owned or `button.blocked` names why not.
---@param parent table
---@param size number
---@param itemID string
---@param onClick fun(button: table)
---@return table button
function UIHelpers.CreateItemButton(parent, size, itemID, onClick)
    local Items, Text, Format = addon.Items, addon.Text, addon.Locale.Format
    local item = Items.Get(itemID)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    button.itemID = itemID
    button.frame = button:CreateTexture(nil, "BACKGROUND")
    button.frame:SetPoint("TOPLEFT", -2, 2); button.frame:SetPoint("BOTTOMRIGHT", 2, -2)
    button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    UIHelpers.SetTextureOr(button.icon, item.icon, { 0.8, 0.6, 0.3 })
    button.count = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.count:SetPoint("BOTTOMRIGHT", -1, 1)
    function button:Paint(armed)
        local count = Items.Count(self.itemID)
        local usable = count > 0 and not self.blocked
        self.armed = armed and true or false
        self.count:SetText(tostring(count))
        if armed then self.frame:SetColorTexture(1, 0.82, 0.2, 0.95) else self.frame:SetColorTexture(0, 0, 0, 0.6) end
        if self.icon.SetDesaturated then self.icon:SetDesaturated(not usable) end
        self.icon:SetAlpha(usable and 1 or 0.4)
    end
    button:SetScript("OnClick", function(self) onClick(self) end)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(item.name)
        GameTooltip:AddLine(Items.EffectText(item), 1, 1, 1, true)
        GameTooltip:AddLine(Format(Text["You have {n}."], { n = Items.Count(self.itemID) }), 0.7, 0.7, 0.7)
        if self.hint then GameTooltip:AddLine(self.hint, 1, 0.82, 0, true) end
        if self.blocked then GameTooltip:AddLine(self.blocked, 1, 0.3, 0.3, true) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    button:Paint(false)
    return button
end

-- Whether the mouse is over `frame` (IsMouseOver, else MouseIsOver).
---@param frame table
---@return boolean
function UIHelpers.MouseOver(frame)
    if frame.IsMouseOver then
        local ok, over = pcall(frame.IsMouseOver, frame)
        if ok then return over and true or false end
    end
    return (MouseIsOver and MouseIsOver(frame)) and true or false
end

-- Closes a pop-up `menu` on a mouse click anywhere outside it and outside the `keep` frames (its opener). Uses
-- GLOBAL_MOUSE_DOWN; a client without it gets a screen-wide click catcher at `catcherLevel` (below the menu), which the
-- caller shows with the menu. Returns whether GLOBAL_MOUSE_DOWN works, and the catcher (nil when it does).
---@param menu table
---@param keep table[]
---@param close fun()
---@param catcherLevel number
---@return boolean listens
---@return table|nil catcher
function UIHelpers.CloseOnClickAway(menu, keep, close, catcherLevel)
    local closer = CreateFrame("Frame", nil, menu)
    if pcall(closer.RegisterEvent, closer, "GLOBAL_MOUSE_DOWN") then
        closer:SetScript("OnEvent", function()
            if not menu:IsShown() or UIHelpers.MouseOver(menu) then return end
            for _, frame in ipairs(keep) do if frame:IsShown() and UIHelpers.MouseOver(frame) then return end end
            close()
        end)
        return true, nil
    end
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("MEDIUM"); catcher:SetFrameLevel(math.max(0, catcherLevel or 0))
    catcher:RegisterForClicks("AnyUp"); catcher:SetScript("OnClick", function() close() end)
    catcher:Hide()
    return false, catcher
end

-- A dark shade and a 1 px border in `color` around `frame`.
---@param frame table
---@param color number[]
---@param shade number the shade's alpha
function UIHelpers.AddBorder(frame, color, shade)
    local back = frame:CreateTexture(nil, "BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(0, 0, 0, shade)
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetPoint(edge[1]); line:SetPoint(edge[2])
        if edge[3] then line:SetHeight(1) else line:SetWidth(1) end
        line:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    end
end

-- A frame's level as a number (some clients return nil for a frame that was never shown).
---@param frame table
---@return integer
function UIHelpers.FrameLevel(frame) return tonumber(frame:GetFrameLevel()) or 1 end

-- Cuts `region` to a circle with a mask texture owned by `parent` (clients without masks keep the square).
---@param region table
---@param parent table
function UIHelpers.MakeRound(region, parent)
    pcall(function()
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(addon.Catcher.CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(region)
        region:AddMaskTexture(mask)
    end)
end

-- The level lines of a fighter's tooltip (every hover over a fighter or companion), one under the other: its duel
-- level, its TLevel (older teams have none) and its arena level. Does not call Show.
---@param tooltip table
---@param fighter table|nil a fighter snapshot (Arena.Fighter or a peer's)
---@return integer lines added
function UIHelpers.AddLevelLines(tooltip, fighter)
    if type(fighter) ~= "table" then return 0 end
    local Text, Format = addon.Text, addon.Locale.Format
    tooltip:AddLine(Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }), 1, 0.82, 0.2)
    local count = 1
    if fighter.tl then
        tooltip:AddLine(Format(Text["TLevel {level}"], { level = fighter.tl }), 0.85, 0.85, 0.85)
        count = count + 1
    end
    tooltip:AddLine(Format(Text["Arena level {level}"], { level = fighter.al or 1 }), 0.85, 0.85, 0.85)
    return count + 1
end

------------------------------------------------------------------ keyboard capture of a game area

-- EnableKeyboard and SetPropagateKeyboardInput are protected in combat: the client blocks them and blames the addon.
---@return boolean
function UIHelpers.InCombat() return (InCombatLockdown and InCombatLockdown()) and true or false end

-- Lets `frame` receive key presses (or stops it); does nothing in combat.
---@param frame table
---@param enabled boolean
function UIHelpers.SetKeyboard(frame, enabled)
    if UIHelpers.InCombat() or not frame.EnableKeyboard then return end
    pcall(frame.EnableKeyboard, frame, enabled)
end

-- Keeps a key press for `frame` (handled) or hands it on to the game; does nothing in combat.
---@param frame table
---@param handled boolean
function UIHelpers.PropagateKeys(frame, handled)
    if UIHelpers.InCombat() or not frame.SetPropagateKeyboardInput then return end
    pcall(frame.SetPropagateKeyboardInput, frame, not handled)
end

-- PLAYER_REGEN_DISABLED runs just before the lockdown, so protected calls still work: every key goes to the game for
-- the whole fight (an open run still sees them). After the fight the frame stops listening unless `isRunOpen()`.
---@param logArea string
---@param getFrame fun(): table|nil
---@param isRunOpen fun(): boolean
---@return table combatFrame the frame that listens to the combat events
function UIHelpers.HandKeysToGameInCombat(logArea, getFrame, isRunOpen)
    local combatFrame = CreateFrame("Frame")
    for _, gameEvent in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
        pcall(combatFrame.RegisterEvent, combatFrame, gameEvent)
    end
    combatFrame:SetScript("OnEvent", function(_, gameEvent)
        addon.Log.Protected(logArea, "a combat event of a game area failed (" .. tostring(gameEvent) .. ")", function()
            local frame = getFrame()
            if not frame then return end
            if gameEvent == "PLAYER_REGEN_DISABLED" then
                if frame.SetPropagateKeyboardInput then pcall(frame.SetPropagateKeyboardInput, frame, true) end
            elseif not isRunOpen() then
                UIHelpers.SetKeyboard(frame, false)
            end
        end)
    end)
    return combatFrame
end

------------------------------------------------------------------ closed by the client

-- The client hides every frame in UISpecialFrames (CloseAllWindows) on Escape, but also when the world map, the game
-- menu or the flight map opens and when the player dies. Those panels and the death leave a mark with the time; a
-- frame hidden in the same frame as a mark was closed by the client, not by the player.
UIHelpers.clientClose = { at = nil, by = nil }

---@param by "map"|"menu"|"taxi"|"death"
function UIHelpers.MarkClientClose(by)
    UIHelpers.clientClose.at, UIHelpers.clientClose.by = addon.Api.Clock(), by
end

local CLIENT_PANELS = { WorldMapFrame = "map", GameMenuFrame = "menu", TaxiFrame = "taxi", FlightMapFrame = "taxi" }
local hookedPanels = {}

-- Hooks the client panels that exist by now (the world and flight maps may load later: called again on ADDON_LOADED).
function UIHelpers.WatchClientPanels()
    for frameName, by in pairs(CLIENT_PANELS) do
        local panel = _G[frameName]
        if not hookedPanels[frameName] and type(panel) == "table" and panel.HookScript then
            hookedPanels[frameName] = true
            panel:HookScript("OnShow", function() UIHelpers.MarkClientClose(by) end)
        end
    end
end

-- Call from a special frame's OnHide. On the next frame (the panel's OnShow may come after the hide) it decides:
-- closed by the client for one of `options.reasons` and `options.wanted()` -> `options.reopen(by)`; else
-- `options.closed()` when given. Every hide writes a journal line with the reason, so a close can be followed.
---@param options { name: string, reasons: table<string, boolean>, wanted: fun(): boolean, reopen: fun(by: string), closed?: fun() }
function UIHelpers.AfterHide(options)
    local hideTime = addon.Api.Clock()
    local function decide()
        local by = addon.Model.ClientClosed(hideTime, UIHelpers.clientClose)
        local keep = by ~= nil and options.reasons[by] and options.wanted() and true or false
        local details = { frame = options.name, by = by or "player", reopened = keep }
        if addon.IS_DEVELOPMENT_BUILD and debugstack then details.stack = (debugstack(4, 3, 0) or ""):gsub("\n", " | ") end
        addon.AzeCaught.Journal("DEBUG", "window.hidden", "a window was hidden", details)
        if keep then options.reopen(by) elseif options.closed then options.closed() end
    end
    local run = function() addon.Log.Protected("window.hidden", "deciding after a hide failed", decide) end
    if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

do
    local watcher = CreateFrame("Frame")
    for _, gameEvent in ipairs({ "PLAYER_DEAD", "PLAYER_ENTERING_WORLD", "ADDON_LOADED" }) do pcall(watcher.RegisterEvent, watcher, gameEvent) end
    watcher:SetScript("OnEvent", function(_, gameEvent)
        if gameEvent == "PLAYER_DEAD" then UIHelpers.MarkClientClose("death") return end
        addon.Log.Protected("window.panels", "hooking the client panels failed", UIHelpers.WatchClientPanels)
    end)
end

------------------------------------------------------------------ the windows an innkeeper opens (companion box, Shop)

-- Why such a window may not open now: "duel" (a duel runs), "combat", or nil.
---@return "duel"|"combat"|nil
function UIHelpers.WindowRefusal()
    if addon.Duels.Busy() then return "duel" end
    if addon.Api.InCombat() then return "combat" end
    return nil
end

---@param refusal string
---@return string
function UIHelpers.WindowRefusalText(refusal)
    if refusal == "duel" then return addon.Text["Finish the duel first."] end
    if refusal == "combat" then return addon.Text["Not in combat."] end
    if refusal == "readonly" then return addon.Text["Saved data is read-only in this session."] end
    return addon.Text["That did not work: try again."]
end

-- Whether the duel of a DUEL_CHANGED closes these windows: a stranger's unanswered invite does not, accepting it does.
---@param session DuelSessionObject|nil
---@return boolean
function UIHelpers.IsDuelStarted(session)
    local isStrangersInvite = session and session.outside and session.phase == "invite" and addon.Duels.mySides.b
    return addon.Duels.Busy() and not isStrangersInvite
end
