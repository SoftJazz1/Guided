-- Two small looks ahead: quest goals between the player and the next stop, and things to buy here that a
-- later quest on the route asks for.
local _, G = ...
local API, State, Tracker, Data, Engine, Travel = G.API, G.State, G.Tracker, G.Data, G.Engine, G.Travel
local Way = {}
G.Way = Way
local ASIDE, NEAR, MOST = 90, 350, 3 -- yards from the line, yards to a shop, lines shown
local KILLS = { kill = true, loot = true, gather = true, use = true }

-- Turns map coordinates into yards for one zone. Zones are drawn straight, so three corners are enough.
local function yards(map)
    local c, n0, w0 = API.World(map, 0, 0)
    local _, n1, w1 = API.World(map, 0, 100)
    local _, n2, w2 = API.World(map, 100, 0)
    if not (c and n1 and n2) then return end
    return function(x, y) return n0 + (n1 - n0) * y / 100 + (n2 - n0) * x / 100, w0 + (w1 - w0) * y / 100 + (w2 - w0) * x / 100 end
end

-- How far a point is from the straight line a-b.
local function aside(n, w, an, aw, bn, bw)
    local dn, dw = bn - an, bw - aw
    local long = dn * dn + dw * dw
    local t = long > 0 and math.max(0, math.min(1, ((n - an) * dn + (w - aw) * dw) / long)) or 0
    return math.sqrt((n - an - t * dn) ^ 2 + (w - aw - t * dw) ^ 2)
end

-- Unfinished goals of other quests in the log that the player passes on the way to the step.
function Way.Passing(step)
    local out = {}
    if not (G.settings.onTheWay and step and step.place and step.place.x and State.north) or State.dead or State.inDungeon then return out end
    if step.place.map ~= State.map or step.type == "dungeon" or step.type == "gear" or step.type == "dead" then return out end
    local where = yards(State.map)
    if not where then return out end
    local bn, bw = where(step.place.x, step.place.y)
    local taken = {}
    for _, other in ipairs(step.nearby or {}) do taken[other.key] = true end
    for id, quest in pairs(Tracker.log) do
        if id ~= step.quest and not quest.ready and not taken["objective:" .. id] and G.Selector.Suits(id) then
            for index, objective in ipairs(quest.objectives) do
                local target = not objective.finished and Data.TargetFor(id, objective, index)
                local place = target and KILLS[target.type] and target.place
                if place and place.id then
                    local best, count = nil, 0
                    for _, p in ipairs(Data.Spots(place.kind, place.id, State.map)) do
                        local n, w = where(p[1], p[2])
                        local far = aside(n, w, State.north, State.west, bn, bw)
                        if far < ASIDE then count = count + 1 if not best or far < best then best = far end end
                    end
                    -- One monster by the road isn't worth a line, unless it is the only one there is.
                    if best and (count >= 3 or place.count and place.count < 3) then
                        local need = objective.numRequired or 0
                        out[#out + 1] = { quest = id, type = target.type, count = count, person = place.kind == "npc" and place.name or nil, prey = target.type ~= "use", amount = need > 1 and ("%d/%d"):format(objective.numFulfilled or 0, need) or nil,
                            title = target.type == "loot" and target.name and place.name and ("%s, for %s"):format(place.name, target.name) or target.name or place.name }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.title < b.title end)
    for i = #out, MOST + 1, -1 do out[i] = nil end
    return out
end

-- Things only a shop has, for quests written in the routes. Worked out once.
local errands
local function errandList()
    errands = {}
    local seen = {}
    for _, guide in ipairs(G.Guides) do
        if guide.chapter and guide.races[State.raceID or 0] then
            for position, entry in ipairs(guide.steps) do
                if not seen[entry[1]] then
                    seen[entry[1]] = true
                    for _, item in ipairs(Data.ShopItems(entry[1])) do
                        errands[#errands + 1] = { quest = entry[1], item = item.id, name = item.name, sellers = item.sellers, chapter = guide.chapter }
                    end
                end
            end
        end
    end
end

-- { item, seller, quest name } for shops close by, when the quest comes up in this chapter or the two after it.
function Way.ToBuy()
    local out = {}
    if not G.settings.checklist or Data.status ~= "ready" or not State.north then return out end
    local now
    for _, guide in ipairs(G.Guides) do if guide.id == G.char.chapter then now = guide.chapter end end
    if not now then return out end
    if not errands then errandList() end
    local where = yards(State.map)
    for _, errand in ipairs(where and errands or {}) do
        local quest, active = Data.Record(errand.quest), Tracker.log[errand.quest]
        if quest and errand.chapter >= now and errand.chapter <= now + 2 and #out < 2 and not Tracker.IsDone(errand.quest) and not (active and active.ready)
            and Engine.Reachable(errand.quest) and (API.Call("C_Item.GetItemCount", errand.item) or 0) == 0 then
            local start, finish = quest.start, Data.Finisher(errand.quest)
            local best, name, spot
            for _, seller in ipairs(errand.sellers) do
                for _, p in ipairs(Data.Spots("npc", seller, State.map)) do
                    local n, w = where(p[1], p[2])
                    local far = math.sqrt((n - State.north) ^ 2 + (w - State.west) ^ 2)
                    if far < NEAR and (not best or far < best) then best, name, spot = far, Data.NpcName(seller), p end
                end
                -- Sold where the quest is anyway: nothing to think of beforehand.
                if (start and start.map or finish and finish.map) and not active then
                    for _, there in ipairs({ start or false, finish or false }) do
                        if there and there.map and there.map ~= State.map and #Data.Spots("npc", seller, there.map) > 0 then best = nil break end
                    end
                    if not best and name then break end
                end
            end
            if best and not (start and start.map == State.map and not active) then
                out[#out + 1] = { item = errand.name, seller = name, x = spot[1], y = spot[2], quest = quest.name }
            end
        end
    end
    return out
end
