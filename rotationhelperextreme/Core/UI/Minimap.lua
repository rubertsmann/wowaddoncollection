-- The minimap button (LibDBIcon): left click opens the rule editor, right click the validation panel.
local _, addon = ...

local Minimap = {}
addon.Minimap = Minimap

local ICON = "Interface\\Icons\\Spell_Nature_Windfury"
-- Away from GuildGames (185, dev 165) and ProfessionShare (215, dev 245) on the minimap ring.
local DEFAULT_POSITION = 140
local DEV_POSITION = 125

local function icons() return LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true) end

local function name() return addon.Widgets.GlobalName("") end

local function onClick(_, button)
    if button == "RightButton" then addon.Validation.Toggle()
    else addon.Editor.Toggle() end
end

local function onTooltip(tooltip)
    tooltip:SetText("Rotation Helper Extreme")
    tooltip:AddLine("Profile: " .. (addon.Store.Active()), 1, 1, 1)
    tooltip:AddLine("Left click: rule editor", 0.7, 0.7, 0.7)
    tooltip:AddLine("Right click: live validation panel", 0.7, 0.7, 0.7)
    tooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
end

function Minimap.Init()
    local broker = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
    local minimapIcons = icons()
    if not broker or not minimapIcons then
        addon.Print("minimap button unavailable: LibDataBroker or LibDBIcon did not load (restart the game after an update)")
        return
    end
    local settings = addon.Store.Saved().minimap
    if settings.minimapPos == nil then settings.minimapPos = addon.IS_DEVELOPMENT_BUILD and DEV_POSITION or DEFAULT_POSITION end
    local launcher = broker:NewDataObject(name(), {
        type = "launcher",
        label = "Rotation Helper Extreme",
        icon = ICON,
        OnClick = onClick,
        OnTooltipShow = onTooltip,
    })
    minimapIcons:Register(name(), launcher, settings)
    if minimapIcons.AddButtonToCompartment then minimapIcons:AddButtonToCompartment(name()) end
end

-- Shows or hides the button; the choice is saved.
function Minimap.Toggle()
    local minimapIcons = icons()
    if not minimapIcons then return end
    local settings = addon.Store.Saved().minimap
    settings.hide = not settings.hide
    if settings.hide then minimapIcons:Hide(name()) else minimapIcons:Show(name()) end
    addon.Print("minimap button " .. (settings.hide and "hidden" or "shown"))
end
