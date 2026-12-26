-- The spell catalogue: scans an id range for spell names (a slice per frame), searches them by name or id and hands
-- the chosen id to whoever opened it (a new rule, a condition's spell or effect).
local _, addon = ...

local Picker = {}
addon.Picker = Picker

local ROWS, ROW_HEIGHT = 14, 24
local IDS_PER_FRAME = 4000

local panel, scan, scanner
local results, total, offset = {}, 0, 0
local onPick

local function catalogue() return addon.catalog end

local function statusText()
    if scan and not scan.done then
        return ("Scanning ids %d-%d: %d%%, %d spells so far"):format(scan.from, scan.to,
            math.floor(addon.Catalog.Progress(scan) * 100), scan.found)
    end
    local names = catalogue()
    if not names then return "Not scanned yet: press Scan (a few seconds, kept until you log out)." end
    return ("%d spells known from ids %d-%d. Type a name or an id."):format(addon.catalogCount or 0,
        addon.catalogFrom or 0, addon.catalogTo or 0)
end

local function refreshRows()
    offset = math.max(0, math.min(offset, #results - ROWS))
    for row = 1, ROWS do
        local line = panel.rows[row]
        local entry = results[row + offset]
        line.entry = entry
        if entry then
            line.icon:SetTexture(addon.Api.SpellTexture(entry.id))
            line.text:SetText(entry.name)
            line.id:SetText(entry.id)
            line:Show()
        else
            line:Hide()
        end
    end
    local shown = #results
    panel.count:SetText(total == 0 and "" or (total > shown and ("first %d of %d matches"):format(shown, total)
        or (total .. " matches")))
end

local function search()
    if not panel then return end
    panel.status:SetText(statusText())
    local names = catalogue()
    results, total = {}, 0
    if names then results, total = addon.Catalog.Search(names, panel.search:GetText()) end
    offset = 0
    refreshRows()
end

-- Starts a scan of [from, to]; the catalogue is replaced when it finishes.
---@param from integer|nil
---@param to integer|nil
function Picker.Scan(from, to)
    scan = addon.Catalog.NewScan(from, to)
    if not scanner then scanner = CreateFrame("Frame") end
    scanner:SetScript("OnUpdate", function()
        if addon.Catalog.Step(scan, IDS_PER_FRAME, addon.Api.LookupSpellName) then
            scan.done = true
            scanner:SetScript("OnUpdate", nil)
            addon.catalog, addon.catalogCount = scan.names, scan.found
            addon.catalogFrom, addon.catalogTo = scan.from, scan.to
            addon.Print(("catalogue: %d spells from ids %d-%d"):format(scan.found, scan.from, scan.to))
            search()
        elseif panel and panel:IsShown() then
            panel.status:SetText(statusText())
        end
    end)
    if panel then
        panel.from:SetText(tostring(scan.from))
        panel.to:SetText(tostring(scan.to))
        panel.status:SetText(statusText())
    end
end

local function numberBox(parent, width, text)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetText(text)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

local function create()
    local W = addon.Widgets
    panel = W.Panel("Picker", 440, 520, "Spell catalogue")
    panel:SetFrameStrata("FULLSCREEN_DIALOG")

    local fromLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fromLabel:SetPoint("TOPLEFT", 14, -40)
    fromLabel:SetText("Scan spell ids from")
    panel.from = numberBox(panel, 60, tostring(addon.Catalog.DEFAULT_FROM))
    panel.from:SetPoint("LEFT", fromLabel, "RIGHT", 10, 0)
    local toLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toLabel:SetPoint("LEFT", panel.from, "RIGHT", 6, 0)
    toLabel:SetText("to")
    panel.to = numberBox(panel, 70, tostring(addon.Catalog.DEFAULT_TO))
    panel.to:SetPoint("LEFT", toLabel, "RIGHT", 10, 0)
    local scanButton = W.Button(panel, "Scan", 70, 22, function()
        Picker.Scan(tonumber(panel.from:GetText()), tonumber(panel.to:GetText()))
    end)
    scanButton:SetPoint("LEFT", panel.to, "RIGHT", 8, 0)

    panel.status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.status:SetPoint("TOPLEFT", 14, -66)
    panel.status:SetWidth(410)
    panel.status:SetJustifyH("LEFT")
    panel.status:SetTextColor(0.7, 0.7, 0.7)

    local searchLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    searchLabel:SetPoint("TOPLEFT", 14, -92)
    searchLabel:SetText("Search")
    panel.search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    panel.search:SetSize(250, 20)
    panel.search:SetAutoFocus(false)
    panel.search:SetPoint("LEFT", searchLabel, "RIGHT", 12, 0)
    panel.search:SetScript("OnTextChanged", function(_, byUser) if byUser then search() end end)
    panel.search:SetScript("OnEnterPressed", function(self) search(); self:ClearFocus() end)
    panel.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    panel.count = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.count:SetPoint("LEFT", panel.search, "RIGHT", 8, 0)
    panel.count:SetTextColor(0.7, 0.7, 0.7)

    local list = CreateFrame("Frame", nil, panel)
    list:SetSize(410, ROWS * ROW_HEIGHT)
    list:SetPoint("TOPLEFT", 14, -118)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3; refreshRows() end)
    panel.rows = {}
    for row = 1, ROWS do
        local line = CreateFrame("Button", nil, list)
        line:SetSize(410, ROW_HEIGHT)
        line:SetPoint("TOPLEFT", 0, -(row - 1) * ROW_HEIGHT)
        line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        line.icon = line:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(20, 20)
        line.icon:SetPoint("LEFT", 2, 0)
        line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        line.text:SetPoint("LEFT", 28, 0)
        line.text:SetWidth(300)
        line.text:SetJustifyH("LEFT")
        line.id = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line.id:SetPoint("RIGHT", -4, 0)
        line.id:SetTextColor(0.6, 0.6, 0.6)
        line:SetScript("OnEnter", function(self)
            if not self.entry then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            addon.Api.SetTooltipSpell(GameTooltip, self.entry.id)
            GameTooltip:AddLine("Spell id " .. self.entry.id .. " - click to choose", 0.5, 0.8, 1)
            GameTooltip:Show()
        end)
        line:SetScript("OnLeave", function() GameTooltip:Hide() end)
        line:SetScript("OnClick", function(self)
            if not self.entry then return end
            local callback = onPick
            panel:Hide()
            if callback then callback(self.entry.id) end
        end)
        panel.rows[row] = line
    end

    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 12)
    hint:SetWidth(410)
    hint:SetJustifyH("LEFT")
    hint:SetTextColor(0.7, 0.7, 0.7)
    hint:SetText("Buffs and debuffs are matched by name, so any spell with the effect's name works. "
        .. "Hover a row for its tooltip.")
    panel:SetScript("OnHide", function() onPick = nil end)
end

-- Opens the catalogue; `pick` gets the chosen spell id (nil: browse only).
---@param title string|nil
---@param pick fun(spellId: integer)|nil
function Picker.Open(title, pick)
    if not panel then create() end
    onPick = pick
    panel.title:SetText(title or "Spell catalogue")
    panel:Show()
    search()
    panel.search:SetFocus()
end
