-- wow-ui-sim scenario: three guild members with cooking and tailoring recipes, the Recipes tab at the minimum window
-- width, one player checked in the Players menu (German-length labels are covered offline by test_recipe_table).
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["PROFESSIONSHARE"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local me = addon.Utility.Me() or "Me-Realm"
local realm = me:match("%-(.+)$") or "Realm"
local BIG = GetServerTime()
local function put(name, professions)
    addon.Store.db.chars[name] = { name = name, class = "MAGE", level = 60, rev = BIG, professions = professions }
end
put(me, { Cooking = { name = "Cooking", id = 185, rank = 225, max = 300, recipes = { [2538] = true, [2540] = true } },
    Tailoring = { name = "Tailoring", id = 197, rank = 300, max = 300, recipes = { [2385] = true } } })
put("Anna-" .. realm, { Cooking = { name = "Cooking", id = 185, rank = 300, max = 300, recipes = { [2540] = true, [2541] = true } } })
put("Threadwise-" .. realm, { Tailoring = { name = "Tailoring", id = 197, rank = 150, max = 225,
    recipes = { [2385] = true, [2386] = true, [2387] = true } } })
local window = _G[addon.FRAME_PREFIX .. "Frame"]
if window and window.SetSize then window:SetSize(780, 520) end
addon.UI.SelectTab("recipes")
local choices = addon.Model.RecipePlayerChoices(addon.Store, { text = "" })
for _, choice in ipairs(choices) do print(("players menu: %s (%d)"):format(choice.name, choice.count)) end
-- check Threadwise through the same state the menu writes
for _, upvalueOwner in ipairs({ addon.UI.Refresh }) do
    for index = 1, 80 do
        local name, value = debug.getupvalue(upvalueOwner, index)
        if not name then break end
        if name == "windowState" then value.players = { ["Threadwise-" .. realm] = true } end
    end
end
addon.UI.Refresh()
