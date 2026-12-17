-- The options page: sections stacked from Options.SECTIONS inside a scroll frame. Every file of the TOC runs against
-- recording widget stubs; each widget a section places with a TOPLEFT offset on the page must lie inside that section.
local function slurp(path)
    local handle = assert(io.open(path, "rb"), path)
    local text = handle:read("*a"); handle:close()
    return text
end

local function tocFiles(path)
    local files = {}
    for line in slurp(path):gmatch("[^\r\n]+") do
        if not line:match("^%s*#") and line:match("%.lua%s*$") then files[#files + 1] = (line:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")) end
    end
    return files
end

local function isMinimapLibrary(file)
    return file:match("^Libs/CallbackHandler%-1%.0/") or file:match("^Libs/LibDataBroker%-1%.1/") or file:match("^Libs/LibDBIcon%-1%.0/")
end

local PLAIN = { GetStringWidth = 40, GetWidth = 100, GetHeight = 20, GetText = "", IsShown = false, GetEffectiveScale = 1,
    GetCenter = 0, GetNumPoints = 0, GetAlpha = 1, GetFrameLevel = 1, GetVerticalScroll = 0 }

-- A widget that remembers its parent, kind, size, first offset anchor, scripts and the section being built.
local recorded, current = {}, nil
local function recorder(kind, parent, template)
    local widget = { kind = kind, parent = parent, template = template, section = current, scripts = {}, scroll = 0 }
    recorded[#recorded + 1] = widget
    local methods = {
        SetSize = function(self, width, height) self.width, self.height = width, height end,
        SetWidth = function(self, width) self.width = width end,
        SetHeight = function(self, height) self.height = height end,
        SetPoint = function(self, point, a, b, c, d)
            self.points = self.points or {}
            self.points[#self.points + 1] = { point = point, a = a, b = b, c = c, d = d }
        end,
        SetScript = function(self, name, handler) self.scripts[name] = handler end,
        GetScript = function(self, name) return self.scripts[name] end,
        SetScrollChild = function(self, child) self.child = child end,
        SetVerticalScroll = function(self, offset) self.scroll = offset end,
        GetVerticalScroll = function(self) return self.scroll end,
        GetHeight = function(self) return self.viewHeight or self.height or 20 end,
        CreateTexture = function(self) return recorder("Texture", self) end,
        CreateFontString = function(self) return recorder("FontString", self) end,
        CreateMaskTexture = function(self) return recorder("MaskTexture", self) end,
        IsShown = function(self) return self.shown or false end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
    }
    return setmetatable(widget, { __index = function(_, key)
        if methods[key] then return methods[key] end
        -- lower-case keys are the recorded fields (nil until set), upper-case ones are widget methods
        if not tostring(key):match("^%u") then return nil end
        return function()
            local value = PLAIN[key]
            if value == nil then return widget end
            return value
        end
    end })
end

local function stub()
    return setmetatable({}, { __index = function(self, key)
        return function()
            local value = PLAIN[key]
            if value == nil then return self end
            return value
        end
    end, __call = function(self) return self end })
end

-- Loads the addon against recording frames; `scrollTemplate` false: the client has no UIPanelScrollFrameTemplate.
local function load(scrollTemplate)
    recorded, current = {}, nil
    local saved = {}
    local globals = {
        CreateFrame = function(kind, _, parent, template)
            if template == "UIPanelScrollFrameTemplate" and not scrollTemplate then error("unknown template") end
            return recorder(kind, parent, template)
        end,
        UIParent = stub(), Minimap = stub(), GameTooltip = stub(), UISpecialFrames = {}, SlashCmdList = {}, print = function() end,
        C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function() return 0 end },
        C_Timer = { After = function() end, NewTicker = function() return stub() end },
    }
    for key, value in pairs(globals) do saved[key] = _G[key]; _G[key] = value end
    local addon = {}
    local ok, problem = pcall(function()
        for _, file in ipairs(tocFiles("GuildGames.toc")) do
            if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
        end
        addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
    end)
    return addon, function() for key in pairs(globals) do _G[key] = saved[key] end end, ok, problem
end

-- Builds the page again with every section's build tagging the widgets it makes.
local function buildTagged(addon)
    local Options = addon.AzeCaughtOptions
    Options.widgets.frame = nil
    local builds = {}
    for _, section in ipairs(Options.SECTIONS) do
        local build = section.build
        builds[section] = build
        section.build = function(...) current = section.key; build(...); current = nil end
    end
    recorded = {}
    local frame = Options.Build()
    for section, build in pairs(builds) do section.build = build end
    return frame
end

return {
    ["options layout: sections stack from the top without gaps or overlap; the page height is their sum"] = function(harness)
        local Options = harness.addon().AzeCaughtOptions
        if not Options then
            local addon, restore, ok, problem = load(true)
            restore()
            assert(ok, problem)
            Options = addon.AzeCaughtOptions
        end
        local tops, height = Options.Layout({ { key = "a", height = 100 }, { key = "b", height = 50 } })
        harness.equal(tops.a, -Options.TOP); harness.equal(tops.b, -Options.TOP - 100)
        harness.equal(height, Options.TOP + 150)
        local _, full = Options.Layout()
        local sum = Options.TOP
        for _, section in ipairs(Options.SECTIONS) do
            harness.truthy(type(section.key) == "string" and section.height > 0 and type(section.build) == "function", "section " .. tostring(section.key))
            sum = sum + section.height
        end
        harness.equal(full, sum)
        -- the wheel: never above the top, never past the end, a short page does not move
        harness.equal(Options.WheelOffset(0, 1, 700, 500), 0)
        harness.equal(Options.WheelOffset(0, -1, 700, 500), Options.WHEEL_STEP)
        harness.equal(Options.WheelOffset(190, -1, 700, 500), 200)
        harness.equal(Options.WheelOffset(100, -1, 300, 500), 0)
        harness.equal(Options.WheelOffset(nil, nil, nil, nil), 0)
    end,

    ["options layout: every control lies inside its own section and the page width; the page scrolls"] = function(harness)
        local addon, restore, ok, problem = load(true)
        local passed, failure = pcall(function()
            assert(ok, problem)
            local Options = addon.AzeCaughtOptions
            local frame = buildTagged(addon)
            local tops, height = Options.Layout()
            local ranges = {}
            for _, section in ipairs(Options.SECTIONS) do ranges[section.key] = { top = tops[section.key], bottom = tops[section.key] - section.height } end
            local content = Options.widgets.content
            harness.truthy(content and content.parent == Options.widgets.scroll and Options.widgets.scroll.child == content, "content is the scroll child")
            harness.equal(Options.widgets.scroll.parent, frame)
            harness.equal(Options.widgets.scroll.template, "UIPanelScrollFrameTemplate")
            harness.equal(content.height, height, "the content is as high as the sections")
            local checked, seen = 0, {}
            for _, widget in ipairs(recorded) do
                local point = widget.points and widget.points[1]
                if widget.parent == content and point and point.point == "TOPLEFT" and type(point.a) == "number" then
                    local range = ranges[widget.section]
                    harness.truthy(range, ("a %s outside every section build"):format(widget.kind))
                    if range then
                        seen[widget.section] = true
                        local width = widget.width or 0
                        local tall = widget.height or (widget.kind == "FontString" and 16) or 0
                        local top, bottom = point.b, point.b - tall
                        harness.truthy(top <= range.top and bottom >= range.bottom,
                            ("%s %s at y %d..%d is outside its section %d..%d"):format(widget.section, widget.kind, top, bottom, range.top, range.bottom))
                        harness.truthy(point.a >= 0 and point.a + width <= Options.CONTENT_WIDTH,
                            ("%s %s at x %d + %d is wider than the page"):format(widget.section, widget.kind, point.a, width))
                        checked = checked + 1
                    end
                end
            end
            harness.truthy(checked > 20, "controls checked: " .. checked)
            for _, section in ipairs(Options.SECTIONS) do harness.truthy(seen[section.key], section.key .. " placed controls") end
            -- the canvas grows: the content follows; it never shrinks below the page width
            local scroll = Options.widgets.scroll
            scroll.scripts.OnSizeChanged(scroll, 800, 500); harness.equal(content.width, 800)
            scroll.scripts.OnSizeChanged(scroll, 300, 500); harness.equal(content.width, Options.CONTENT_WIDTH)
            -- reopening starts at the top; a refresh while open keeps the place
            scroll.scroll = 120
            frame.OnRefresh(); harness.equal(scroll.scroll, 120, "the refresh keeps the place")
            frame.scripts.OnShow(); harness.equal(scroll.scroll, 0, "opening starts at the top")
            harness.truthy(not scroll.scripts.OnMouseWheel, "the template scrolls with the wheel itself")
        end)
        restore()
        assert(passed, failure)
    end,

    ["options layout: without the scroll template a plain scroll frame still scrolls with the wheel"] = function(harness)
        local addon, restore, ok, problem = load(false)
        local passed, failure = pcall(function()
            assert(ok, problem)
            local Options = addon.AzeCaughtOptions
            buildTagged(addon)
            local scroll = Options.widgets.scroll
            harness.equal(scroll.kind, "ScrollFrame"); harness.equal(scroll.template, nil)
            harness.truthy(Options.widgets.content and scroll.child == Options.widgets.content)
            local _, height = Options.Layout()
            scroll.viewHeight = 400
            local wheel = assert(scroll.scripts.OnMouseWheel, "the plain frame scrolls with the wheel")
            wheel(scroll, -1); harness.equal(scroll.scroll, Options.WHEEL_STEP)
            for _ = 1, 100 do wheel(scroll, -1) end
            harness.equal(scroll.scroll, height - 400, "stops at the end")
            for _ = 1, 100 do wheel(scroll, 1) end
            harness.equal(scroll.scroll, 0, "stops at the top")
        end)
        restore()
        assert(passed, failure)
    end,
}
