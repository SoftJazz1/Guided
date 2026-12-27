-- Turns "you are here, the quest is there" into numbered stages. Always worked out from the
-- current position, so a wrong boat or an early hearthstone simply produces a new plan.
local _, G = ...
local API, State = G.API, G.State
local Travel = {}
G.Travel = Travel

local graph, paths, pathLevel
local function buildGraph()
    graph, paths = {}, {}
    local function link(a, b, edge)
        graph[a] = graph[a] or {}
        table.insert(graph[a], { to = b, edge = edge })
    end
    for _, road in ipairs(G.TravelData.roads) do
        local gate = road.x and { map = road[1], x = road.x, y = road.y } or nil -- where the road crosses, when known
        link(road[1], road[2], { kind = "walk", cost = 1, x = road.x, y = road.y, tip = road.tip, gate = gate })
        link(road[2], road[1], { kind = "walk", cost = 1, gate = gate })
    end
    for _, t in ipairs(G.TravelData.transports) do
        if not t.side or t.side == State.faction then
            link(t.from, t.to, { kind = t.kind, cost = 1.6, board = t.board, arrive = t.arrive, x = t.x, y = t.y })
            if t.both then
                link(t.to, t.from, { kind = t.kind, cost = 1.6, board = t.backBoard or t.arrive, arrive = t.backArrive or t.board, x = t.backX, y = t.backY })
            end
        end
    end
end
-- True for a zone meant for characters well above the player.
function Travel.Risky(map) return (G.TravelData.danger[map] or 0) > State.level + 3 end
function Travel.Reset() graph = nil end

-- Cheapest chain of zones, as a list of { to, edge }. Returns the list and its cost.
function Travel.Path(from, to)
    if not graph then buildGraph() end
    if from == to then return {}, 0 end
    if pathLevel ~= State.level then paths, pathLevel = {}, State.level end
    local key = from * 10000 + to
    if paths[key] ~= nil then
        if paths[key] then return paths[key][1], paths[key][2] end
        return
    end
    paths[key] = false
    local cost, back, open = { [from] = 0 }, {}, { [from] = true }
    while true do
        local here
        for map in pairs(open) do if not here or cost[map] < cost[here] then here = map end end
        if not here then return end
        if here == to then break end
        open[here] = nil
        for _, link in ipairs(graph[here] or {}) do
            -- Crossing a dangerous zone counts as a detour, longer the more dangerous it is. Going to
            -- one is the player's own choice.
            local risk = link.to ~= to and Travel.Risky(link.to) and (G.TravelData.danger[link.to] - State.level) * 0.6 or 0
            local total = cost[here] + link.edge.cost + risk
            if not cost[link.to] or total < cost[link.to] then
                cost[link.to], back[link.to], open[link.to] = total, { map = here, link = link }, true
            end
        end
    end
    local path, map = {}, to
    while map ~= from do
        table.insert(path, 1, back[map].link)
        map = back[map].map
    end
    paths[key] = { path, cost[to] }
    return path, cost[to]
end

-------------------------------------------------------------------------------- flight paths

-- Which flight points are known is only learned from the game: at a flight master, or from the map.
function Travel.LearnFlights()
    if not State.map then return end
    for _, node in ipairs(API.Call("C_TaxiMap.GetAllTaxiNodes", API.Call("GetTaxiMapID") or State.map) or {}) do
        if node.name then
            -- 0 = here, 1 = reachable, 2 = not reachable
            G.char.flights[node.name] = node.state ~= 2 and "known" or nil
        end
    end
end

-- Flight points on a map the player still has to visit. The game says which are undiscovered. A written route can
-- also list its own ({ x, y, step it belongs before }), used when the game doesn't mention them.
-- Towns such as Everlook have one for each side, under the same name.
local function ours(node) return (node.faction or 0) == 0 or node.faction == (State.faction == "Horde" and 1 or 2) end
local function near(a, b) return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 < 9 end
function Travel.NewStops(map, guide)
    local out, all = {}, {}
    for _, node in ipairs(API.Call("C_TaxiMap.GetTaxiNodesForMap", map) or {}) do
        local x, y = node.position and node.position.x, node.position and node.position.y
        if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 and ours(node) then
            local stop = { x = x * 100, y = y * 100, stop = node.name, open = node.isUndiscovered and G.char.flights[node.name] ~= "known" }
            all[#all + 1] = stop
            if stop.open then out[#out + 1] = stop end
        end
    end
    for _, listed in ipairs(guide and guide.flights or {}) do
        if (listed[4] or guide.map) == map then
            local spot, found = { x = listed[1], y = listed[2] }, nil
            for _, stop in ipairs(all) do if near(stop, spot) then stop.before, found = listed[3], true end end
            if not found then out[#out + 1] = { x = listed[1], y = listed[2], before = listed[3] } end
        end
    end
    for i = #out, 1, -1 do
        local stop = out[i]
        stop.map, stop.key = map, ("flight:%d:%.0f:%.0f"):format(map, stop.x, stop.y)
        if G.char.learned[stop.key] then table.remove(out, i) end
    end
    return out
end
-- Talking to a flight master teaches the stop, so remember the one the player is standing at.
function Travel.LearnedHere(guide)
    for _, stop in ipairs(State.map and Travel.NewStops(State.map, guide) or {}) do
        if (State.DistanceTo(stop) or 1e5) < 80 then G.char.learned[stop.key] = true end
    end
end

-- A zone's map also shows the flight points just over its borders, such as Everlook on Hyjal's.
-- Their names end in their own zone: "Everlook, Winterspring".
local function overBorder(node, map)
    local mine = API.MapName(map) or ""
    local town, zone = node:match("^(.-),%s*(.+)$")
    for _, part in ipairs({ town or node, zone }) do if mine:find(part, 1, true) == 1 then return false end end
    if not graph then buildGraph() end
    for other in pairs(graph) do
        if other ~= map and (API.MapName(other) or ""):find(zone or node, 1, true) == 1 then return true end
    end
    return false
end
-- Yards between two places in a straight line. Nothing when either is unknown or they are on different continents.
local function apart(a, b)
    if not (a and b and a.x and b.x) then return end
    local land, north, west = API.World(a.map, a.x, a.y)
    local land2, north2, west2 = API.World(b.map, b.x, b.y)
    if not (land and land == land2) then return end
    return math.sqrt((north - north2) ^ 2 + (west - west2) ^ 2)
end
-- A flight point the player knows in a zone: the one closest to a place, when one is given.
function Travel.FlightOn(map, close)
    local best, least
    for _, node in ipairs(API.Call("C_TaxiMap.GetTaxiNodesForMap", map) or {}) do
        local x, y = node.position and node.position.x, node.position and node.position.y
        if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 and ours(node) and G.char.flights[node.name] == "known" and not node.isUndiscovered and not overBorder(node.name, map) then
            local stop = { name = node.name, map = map, x = x * 100, y = y * 100 }
            local yards = apart(stop, close) or 1e6
            if not best or yards < least then best, least = stop, yards end
        end
    end
    return best
end
local function me() return { map = State.map, x = State.x, y = State.y } end

-- Flying is worth it when it leaves clearly less to walk. Unknown distances count as worth it.
-- To another zone the flight is the rule, even if it leaves a bit more to walk, unless the place is just over the border.
local NEARBY, SAVES = 700, 500
local function shorter(start, from, to, goal, gate, border)
    local direct = apart(start, goal)
    -- By road when the crossing is known: a straight line may go through a mountain.
    if direct and gate then direct = math.max(direct, (apart(start, gate) or 0) + (apart(gate, goal) or 0)) end
    if not direct then return true end
    local onFoot = (apart(start, from) or 0) + (apart(to, goal) or 0)
    if border and (gate and apart(gate, goal) or direct) > NEARBY then return onFoot < direct * 1.25 end
    return direct > NEARBY and onFoot + SAVES < direct
end
-- Two flight points in the player's own zone that shorten the way to a place there.
function Travel.Hop(place)
    if not (place and place.x and State.x and place.map == State.map) or State.inDungeon then return end
    local start = me()
    local from, to = Travel.FlightOn(State.map, start), Travel.FlightOn(State.map, place)
    if from and from.name ~= to.name and apart(start, place) and shorter(start, from, to, place) then return from, to end
end
-- Whether that still holds, asked while the arrow moves: after landing it no longer does.
function Travel.StillHop(hop, place) return State.x ~= nil and shorter(me(), hop.from, hop.to, place) end

---------------------------------------------------------------------------------- hearthstone

function Travel.Home()
    local bind = API.Call("GetBindLocation")
    local home = G.char.home
    if bind and bind ~= "" and home.name ~= bind then
        home.name, home.map = bind, G.Data.MapForAreaName(bind)
    end
    return home.name, home.map
end
function Travel.IsHome(town)
    local bind = API.Call("GetBindLocation")
    return bind ~= nil and bind:lower() == town:lower()
end
function Travel.SetHomeHere()
    G.char.home = { name = API.Call("GetBindLocation") or State.zone, map = State.map }
end

local HEARTHSTONE = 6948
local function hearthReady()
    if (API.Call("C_Item.GetItemCount", HEARTHSTONE) or 0) == 0 then return false end
    local start, duration = API.Call("C_Container.GetItemCooldown", HEARTHSTONE)
    if start and start > 0 and duration and duration > 2 then return false end
    return true
end

---------------------------------------------------------------------------------- the plan

local compass = { "north", "north-west", "west", "south-west", "south", "south-east", "east", "north-east" }
function Travel.Direction(place)
    local yards, north, west = State.DistanceTo(place)
    if not yards then return end
    local slice = math.floor((math.atan2(west, north) / (math.pi / 4)) + 0.5) % 8
    return compass[slice + 1], yards
end

function Travel.YardsText(yards)
    if not yards then return end
    if yards < 100 then return ("%d yd"):format(math.max(1, G.Round(yards))) end
    return ("%d yd"):format(G.Round(yards / 10) * 10)
end

local verbs = {
    boat = "Take the boat from %s to %s", zeppelin = "Take the zeppelin from %s to %s",
    skyship = "Take the skyship from %s to %s", tram = "Ride %s to %s",
}
local waits = {
    boat = "Wait on the dock, step on when it stops, and stay near the middle. A nearby guard can tell you which dock to use.",
    zeppelin = "Climb the tower, wait for it to stop, then step on.",
    skyship = "Wait at the landing until it stops, then step on.",
    tram = "Wait for the tram to stop, step on, and ride it to the other end.",
}

local function timeText(yards)
    local minutes = yards / API.Speed() / 60
    if minutes < 0.75 then return "under a minute" end
    return ("about %d minute%s"):format(math.max(1, G.Round(minutes)), minutes >= 1.5 and "s" or "")
end

-- What lies between the player and a spot in the same zone: named places the player has already
-- explored, and creatures standing close to the straight line. Facts only; the terrain isn't known.
local NEAR = 45
function Travel.Along(place)
    local out = { places = {}, creatures = {}, elites = {} }
    local yards = State.DistanceTo(place)
    if not (yards and place.x and State.x and place.map == State.map) or yards < 80 then return out end
    local map, x1, y1, x2, y2 = place.map, State.x, State.y, place.x, place.y
    local here, goal, zone = API.AreaAt(map, x1, y1), API.AreaAt(map, x2, y2), API.MapName(map)
    local seen = { [here or ""] = true, [goal or ""] = true, [zone or ""] = true }
    local samples = math.min(24, math.ceil(yards / 40))
    for i = 1, samples - 1 do
        local part = i / samples
        local name = API.AreaAt(map, x1 + (x2 - x1) * part, y1 + (y2 - y1) * part)
        if name and not seen[name] and #out.places < 4 then
            seen[name] = true
            out.places[#out.places + 1] = name
        end
    end
    -- Map positions are percentages, so yards per percent are needed once for each direction.
    local _, north, west = API.World(map, 0, 0)
    local _, north2, west2 = API.World(map, 100, 100)
    if not (north and north2) then return out end
    local sx, sy = math.abs(west2 - west) / 100, math.abs(north2 - north) / 100
    local dx, dy = (x2 - x1) * sx, (y2 - y1) * sy
    local length = dx * dx + dy * dy
    if length == 0 then return out end
    local list = {}
    for _, creature in ipairs(G.Data.Creatures(map) or {}) do
        local count = 0
        for _, spot in ipairs(creature.spots) do
            local px, py = (spot[1] - x1) * sx, (spot[2] - y1) * sy
            local part = math.max(0, math.min(1, (px * dx + py * dy) / length))
            if (px - dx * part) ^ 2 + (py - dy * part) ^ 2 < NEAR * NEAR then count = count + 1 end
        end
        if count > 0 then
            if creature.elite then out.elites[#out.elites + 1] = creature
            elseif creature.high > State.level - 12 then list[#list + 1] = { creature = creature, count = count } end
        end
    end
    table.sort(list, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.creature.name < b.creature.name end)
    for i = 1, math.min(3, #list) do out.creatures[i] = list[i].creature end
    table.sort(out.elites, function(a, b) return a.name < b.name end)
    return out
end

local function levels(c) return c.low == c.high and ("%s (%d)"):format(c.name, c.high) or ("%s (%d to %d)"):format(c.name, c.low, c.high) end
local function alongText(along)
    local lines, names = {}, {}
    if #along.places > 0 then lines[1] = "You should pass " .. table.concat(along.places, ", then ") .. "." end
    for _, creature in ipairs(along.creatures) do names[#names + 1] = levels(creature) end
    if #names > 0 then lines[#lines + 1] = "Creatures nearby: " .. table.concat(names, ", ") .. "." end
    if along.elites[1] then lines[#lines + 1] = "Watch out for " .. levels(along.elites[1]) .. ". It's an elite, much tougher than normal." end
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- "In Talonbranch Glade, Felwood  62.3, 24.4", with what the person does when that is known.
local function whereabouts(place, zone)
    local area = API.AreaAt(place.map, place.x, place.y)
    local text = (area and area ~= zone and "In " .. area .. ", " or "") .. zone .. (place.x and ("  %.1f, %.1f"):format(place.x, place.y) or "")
    if place.role and place.role ~= "" then text = place.role .. "\n" .. text end
    return text
end

-- True when a flight can cover these links of a path: no flight crosses the sea between the continents.
local function flies(at, path, first, last)
    local cost, sea = 0, false
    for i = first, last do
        cost = cost + path[i].edge.cost
        if path[i].edge.kind ~= "walk" and path[i].edge.kind ~= "tram" then sea = true end
    end
    local here, there = API.World(at, 50, 50), API.World(path[last].to, 50, 50)
    if here and there then return here == there end
    return not sea
end

-- detailed adds what lies along the way, which takes more looking up.
-- Returns stages, confirmed. confirmed is false when part of it is a best guess.
function Travel.Plan(place, detailed)
    if not (place and place.map) then return {}, false end
    local stages, confirmed = {}, true
    local function add(icon, title, text, target)
        stages[#stages + 1] = { icon = icon, title = title, text = text, place = target }
    end
    local function fly(from, to)
        add("walk", "Go to the flight master", from.name, from)
        add("flight", "Fly to " .. to.name, "Right-click the flight master and pick this stop on the map. The ride is automatic.")
    end
    local zone = API.MapName(place.map) or "the next zone"
    if State.map and State.map ~= place.map then
        local path, cost = Travel.Path(State.map, place.map)
        local _, homeMap = Travel.Home()
        if homeMap and homeMap ~= State.map and hearthReady() then
            local rest, homeCost = Travel.Path(homeMap, place.map)
            if rest and (not cost or homeCost + 1 < cost) then
                add("home", "Use your Hearthstone", ("It takes you to %s, which is closer. Look for it in your bags and right-click it."):format(G.char.home.name))
                path, cost = rest, homeCost
            end
        end
        if path then
            local at, index = #stages > 0 and homeMap or State.map, 1
            while index <= #path do
                -- The longest flight from here. To a neighbouring zone only when it leaves less to walk.
                local start = at == State.map and me() or nil
                local from, last, to = Travel.FlightOn(at, start), nil, nil
                for j = from and #path or 0, index, -1 do
                    local goal = j == #path and place or nil
                    if flies(at, path, index, j) then to = Travel.FlightOn(path[j].to, goal) end
                    if to and j == index and not shorter(start, from, to, goal, path[j].edge.gate, true) then to = nil end
                    if to then last = j break end
                end
                if last then
                    fly(from, to)
                    at, index = path[last].to, last + 1
                end
                local link = path[index]
                if not link then break end
                index = index + 1
                local name, edge = API.MapName(link.to) or "the next zone", link.edge
                if edge.kind == "walk" then
                    local way = at == State.map and #path == 1 and Travel.Direction(place)
                    local text = edge.tip or way and ("Head %s and stay on the road where you can."):format(way)
                        or "Follow the road. Signposts at crossroads name the next town or zone."
                    if Travel.Risky(link.to) then text = text .. " Enemies there are well above your level, so stay on the road and don't stop to fight." end
                    add("walk", "Walk to " .. name, text, edge.x and { map = at, x = edge.x, y = edge.y } or nil)
                else
                    add(edge.kind == "tram" and "portal" or "boat", verbs[edge.kind]:format(edge.board, edge.arrive), waits[edge.kind],
                        edge.x and { map = at, x = edge.x, y = edge.y } or nil)
                end
                at = link.to
            end
        else
            confirmed = false
            add("map", "Find your way to " .. zone, "I don't have a confirmed route from here. Open your map to see where it is, or ask a city guard.")
        end
    else
        local from, to = Travel.Hop(place)
        if from then fly(from, to) stages[1].hop = { from = from, to = to } end
    end
    local way, yards = Travel.Direction(place)
    if place.dungeon then
        add("portal", place.dungeon, "This is a dungeon, made for a group of five. The marker shows the way in.", place)
    elseif #stages == 0 then
        add("walk", ("Walk %s"):format(way or "to the marker"), yards and ("About %s in a straight line, %s at your speed. Go around hills and water."):format(Travel.YardsText(yards), timeText(yards))
            or "Follow the marker on your map.", place)
        local along = detailed and alongText(Travel.Along(place))
        if along then add("pin", "On the way", along, place) end
        add("flag", place.name or "You're there", whereabouts(place, zone), place)
    else
        add("flag", place.name or zone, whereabouts(place, zone), place)
    end
    return stages, confirmed
end
