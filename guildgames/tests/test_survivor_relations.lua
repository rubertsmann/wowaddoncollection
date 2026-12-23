-- Survivor relation map (Survivor.View.Relations, generated from survivor/src/view/relations.ts): its data stays true to
-- the rules (families, synergies, path links), the graph places every node apart inside its family box, and the live
-- state lights what one run owns.

local function fake(Survivor, items, level, paths)
    local run = { items = items, level = level or 1, elements = {}, paths = paths or {}, maxHp = Survivor.BASE_HP }
    run.maxHp = Survivor.MaxHealth(run)
    return run
end

local function edgeIndex(graph, from, to)
    for index, edge in ipairs(graph.edges) do
        if edge.from == from and edge.to == to then return index end
    end
end

return {
    ["survivor relations: every ability is in exactly one family of its own group"] = function(harness)
        local Survivor = harness.addon().Survivor
        local Relations = Survivor.View.Relations
        local familyOf = {}
        for index, family in ipairs(Relations.FAMILIES) do
            for _, key in ipairs(family.keys) do
                harness.truthy(not familyOf[key], key .. " is in two families")
                harness.truthy(Survivor.ITEM_BY_KEY[key], key .. " is not a Survivor item")
                harness.equal(Survivor.ITEM_BY_KEY[key].kind, family.group, key .. " is in a family of another group")
                familyOf[key] = index
            end
        end
        for _, item in ipairs(Survivor.ITEMS) do harness.truthy(familyOf[item.key], item.key .. " has no family: add it to FAMILIES") end
    end,

    ["survivor relations: synergies and path links name real abilities and paths"] = function(harness)
        local Survivor = harness.addon().Survivor
        local Relations = Survivor.View.Relations
        for _, synergy in ipairs(Relations.SYNERGIES) do
            harness.truthy(Survivor.ITEM_BY_KEY[synergy.from], "synergy from unknown " .. synergy.from)
            harness.truthy(Survivor.ITEM_BY_KEY[synergy.to], "synergy to unknown " .. synergy.to)
        end
        for _, path in ipairs(Survivor.PATHS) do
            local links = Relations.PATH_LINKS[path.key]
            harness.truthy(links, path.key .. " has no PATH_LINKS entry (an empty table when it changes no link)")
            for _, link in ipairs(links.drops or {}) do
                local boosts = false
                for _, target in ipairs(Survivor.ITEM_BY_KEY[link.key].requires or {}) do boosts = boosts or target == path.of end
                harness.truthy(boosts, path.key .. " drops " .. link.key .. ", which does not boost " .. path.of)
            end
            for _, link in ipairs(links.adds or {}) do harness.truthy(Survivor.ITEM_BY_KEY[link.key], path.key .. " adds unknown " .. link.key) end
            for _, key in ipairs(links.boosts and links.boosts.keys or {}) do
                harness.truthy(Survivor.ITEM_BY_KEY[key], path.key .. " boosts unknown " .. key)
            end
        end
        for key in pairs(Relations.PATH_LINKS) do harness.truthy(Survivor.PATH_BY_KEY[key], "PATH_LINKS has unknown path " .. key) end
    end,

    ["survivor relations: the path links the numbers can show hold in the rules"] = function(harness)
        local Survivor = harness.addon().Survivor
        local function damage(items, paths) return Survivor.WeaponStats(fake(Survivor, items, 1, paths), "fireball") end
        local function defense(items, paths) return Survivor.DefenseStats(fake(Survivor, items, 1, paths)) end
        harness.truthy(damage({ fireball = 1, might = 1 }, { fireball = "napalm" }).damage > damage({ fireball = 1 }, { fireball = "napalm" }).damage,
            "napalm: might no longer raises fireball damage")
        harness.truthy(defense({ undying = 1, might = 1 }, { undying = "phoenix" }).phoenix > defense({ undying = 1 }, { undying = "phoenix" }).phoenix,
            "phoenix: might no longer raises the burst")
        local strong = fake(Survivor, { undying = 1 }, 1, { undying = "phoenix" })
        strong.maxHp = 2 * strong.maxHp
        harness.truthy(Survivor.DefenseStats(strong).phoenix > defense({ undying = 1 }, { undying = "phoenix" }).phoenix,
            "phoenix: the burst no longer grows with maximum health")
        local big = fake(Survivor, { bolt = 1, vitality = 1 }, 1, { vitality = "colossus" })
        local small = fake(Survivor, { bolt = 1, vitality = 1 }, 1, { vitality = "colossus" })
        big.maxHp, small.maxHp = 300, 100
        harness.truthy(Survivor.WeaponStats(big, "bolt").damage > Survivor.WeaponStats(small, "bolt").damage,
            "colossus: maximum health no longer raises damage")
        harness.truthy(damage({ fireball = 1, volley = 1 }, { fireball = "flamesnake" }).count > damage({ fireball = 1 }, { fireball = "flamesnake" }).count,
            "flamesnake: volley no longer adds a flame")
        local function shadow(items, paths) return Survivor.WeaponStats(fake(Survivor, items, 1, paths), "shadow") end
        harness.equal(shadow({ shadow = 3, pierce = 2 }, { shadow = "imps" }).pierce, 0, "imps: penetration still passes the bolt on")
        harness.truthy(shadow({ shadow = 3, pierce = 1 }, { shadow = "void" }).pierce > shadow({ shadow = 3 }, { shadow = "void" }).pierce,
            "void: penetration no longer acts")
        harness.equal(Survivor.View.Relations.PingKey({ kind = "blast", weapon = "imp" }, { shadow = "imps" }), "imps")
        harness.equal(Survivor.View.Relations.PingKey({ kind = "field", field = "void" }, { shadow = "void" }), "void")
    end,

    ["survivor relations: graph has one node per ability and path, apart and inside their family box"] = function(harness)
        local Survivor = harness.addon().Survivor
        local Relations = Survivor.View.Relations
        for _, withPaths in ipairs({ false, true }) do
            local graph = Relations.BuildGraph(withPaths)
            harness.equal(#graph.nodes, #Survivor.ITEMS + (withPaths and #Survivor.PATHS or 0))
            for i, a in ipairs(graph.nodes) do
                for j = i + 1, #graph.nodes do
                    local b = graph.nodes[j]
                    harness.truthy(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) >= a.r + b.r + 20, a.key .. " and " .. b.key .. " touch")
                end
                harness.truthy(a.x - a.r >= 0 and a.x + a.r <= graph.width and a.y + a.r <= graph.height, a.key .. " is off the map")
                local inside = false
                for _, box in ipairs(graph.boxes) do
                    inside = inside or (a.x - a.r >= box.x and a.x + a.r <= box.x + box.w and a.y - a.r >= box.y and a.y + a.r <= box.y + box.h)
                end
                harness.truthy(inside, a.key .. " is outside every family box")
            end
            for _, edge in ipairs(graph.edges) do
                harness.truthy(graph.byKey[edge.from] and graph.byKey[edge.to], edge.from .. " > " .. edge.to .. " has no node")
                harness.equal(#edge.curve, 8, edge.from .. " > " .. edge.to)
                harness.truthy(withPaths or edge.kind ~= "fork", "a fork without paths")
            end
        end
    end,

    ["survivor relations: live state lights owned links, open path bubbles and darkens a dropped upgrade"] = function(harness)
        local Survivor = harness.addon().Survivor
        local Relations = Survivor.View.Relations
        local graph = Relations.BuildGraph(true)
        local pierce, reach = edgeIndex(graph, "pierce", "fireball"), edgeIndex(graph, "reach", "fireball")
        local napalmFork, snakeFork = edgeIndex(graph, "fireball", "napalm"), edgeIndex(graph, "fireball", "flamesnake")
        harness.truthy(pierce and reach and napalmFork and snakeFork, "fireball links missing")

        local view = Relations.LiveState(graph, { fireball = 2, pierce = 1, reach = 1 }, {}, { fireball = "fire" })
        harness.equal(view.nodes.fireball.on, true)
        harness.equal(view.nodes.fireball.level, 2)
        harness.equal(view.nodes.fireball.element, "fire")
        harness.equal(view.nodes.napalm.on, true, "a path still to choose shows")
        harness.equal(view.nodes.napalm.open, true)
        harness.equal(view.lit[pierce], true)
        harness.equal(view.lit[napalmFork], true)
        harness.equal(view.lit[snakeFork], true)
        harness.equal(view.nodes.bolt.on, false)

        view = Relations.LiveState(graph, { fireball = 2, pierce = 1, reach = 1 }, { fireball = "flamesnake" }, {})
        harness.equal(view.lit[pierce], false, "flamesnake drops pierce")
        local snakeReach, snakePierce = edgeIndex(graph, "reach", "flamesnake"), edgeIndex(graph, "pierce", "flamesnake")
        harness.truthy(snakeReach and edgeIndex(graph, "might", "napalm"), "a path's own boosts reach its bubble")
        harness.equal(graph.edges[snakePierce].kind, "drop")
        harness.equal(view.lit[snakeReach], true, "reach boosts the flamesnake")
        harness.equal(view.lit[snakePierce], true, "the dropped pierce shows red while owned")
        harness.equal(view.lit[reach], true)
        harness.equal(view.lit[snakeFork], true)
        harness.equal(view.lit[napalmFork], false, "the path not taken goes dark")
        harness.equal(view.nodes.flamesnake.on, true)
        harness.equal(view.nodes.flamesnake.open, false)
        harness.equal(view.nodes.napalm.on, false)

        harness.equal(Relations.PingKey({ kind = "hit", weapon = "fireball" }, { fireball = "napalm" }), "napalm")
        harness.equal(Relations.PingKey({ kind = "regen" }, {}), "regen")
        harness.equal(Relations.PingKey({ kind = "spawn" }, {}), nil)
    end,

    ["survivor relations: the WoW map overlay: nodes, level badges, heads, title and close keep apart and inside"] = function(harness)
        local addon = harness.addon()
        assert(loadfile("UI/SurvivorMap.lua"))("GuildGames", addon)
        local graph = addon.Survivor.View.Relations.BuildGraph(true)
        local layout = addon.SurvivorMap.Layout(graph)
        local function inside(rect, label)
            harness.truthy(rect.left >= 0 and rect.top >= 0 and rect.right <= layout.width and rect.bottom <= layout.height,
                label .. " is outside the overlay")
        end
        local function apart(a, b) return a.right <= b.left or b.right <= a.left or a.bottom <= b.top or b.bottom <= a.top end
        local function circle(node) return { left = node.x - node.r, top = node.y - node.r, right = node.x + node.r, bottom = node.y + node.r } end
        -- the UI is at least 768 px tall: with every attack's path row the overlay stays under 700
        harness.truthy(layout.width <= 520 and layout.height <= 700, "the overlay fits a small screen: " .. layout.width .. "x" .. layout.height)
        harness.truthy(apart(layout.title, layout.close), "title and close")
        local fixed = { layout.title, layout.close }
        for _, head in ipairs(layout.heads) do fixed[#fixed + 1] = head end
        for index, rect in ipairs(fixed) do
            inside(rect, "fixed " .. index)
            for _, box in ipairs(layout.boxes) do harness.truthy(apart(rect, box), "fixed " .. index .. " overlaps a family box") end
        end
        for i, a in ipairs(layout.nodes) do
            inside(circle(a), a.key)
            harness.truthy(a.r >= 7, a.key .. " is too small to see")
            for j = i + 1, #layout.nodes do
                local b = layout.nodes[j]
                harness.truthy(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) >= a.r + b.r + 6, a.key .. " and " .. b.key .. " touch")
            end
            local badge = layout.levels[a.key]
            if badge then
                inside(badge, a.key .. " level")
                for _, other in ipairs(layout.nodes) do
                    if other ~= a then harness.truthy(apart(badge, circle(other)), a.key .. " level overlaps " .. other.key) end
                end
                for key, otherBadge in pairs(layout.levels) do
                    if key ~= a.key then harness.truthy(apart(badge, otherBadge), a.key .. " and " .. key .. " levels overlap") end
                end
            end
        end
    end,
}
