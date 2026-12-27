-- Arrow angle and distance to the current step. Updates many times a second so the arrow turns smoothly, only when shown.
local _, G = ...
local API, State, Data = G.API, G.State, G.Data
local Nav = { watchers = {} }
G.Nav = Nav

---------------------------------------------------------------------------------- spot to spot

-- Near a goal with many spots, the arrow leads from one to the next: a short way around, each ticked off when the player gets
-- there. With all of them done it goes to the one that has had the longest to refill.
local START, REACH = 120, 250      -- yards: when it begins, and how far away the next spot may be
local TOGETHER, REFILL = 25, 240   -- yards between spots that count as one, seconds until a spot is worth another look
local ARRIVED = { npc = 20, object = 10 }
local round = {}                   -- the goal being worked on: key, spots, begun
local been = {}                    -- quest -> spot -> when the player was there
local function away(a, b) return math.sqrt((a.north - b.north) ^ 2 + (a.west - b.west) ^ 2) end

local function spotsFor(quest, map)
    local out = {}
    for _, one in ipairs(Data.Haunts(quest, map)) do
        local land, north, west = API.World(map, one.x, one.y)
        if land and land == State.continent then
            local spot, close = { map = map, x = one.x, y = one.y, north = north, west = west, name = one.name, kind = one.kind, id = one.id, round = true }, nil
            for _, other in ipairs(out) do if other.kind == spot.kind and away(other, spot) < (spot.kind == "npc" and TOGETHER or ARRIVED.object) then close = true break end end
            if not close then spot.key = one.kind .. ":" .. math.floor(one.x * 10) .. ":" .. math.floor(one.y * 10) out[#out + 1] = spot end
        end
    end
    return out
end

-- The way through the spots starting with this one, always on to the closest that is left.
local function wayFrom(first, list)
    local left, at, total = {}, first, 0
    for _, spot in ipairs(list) do if spot ~= first then left[#left + 1] = spot end end
    while #left > 0 do
        local best, yards
        for i, spot in ipairs(left) do local d = away(at, spot) if not yards or d < yards then best, yards = i, d end end
        at, total = table.remove(left, best), total + yards
    end
    return total
end

local function pick(visited, now)
    local open, oldest = {}, nil
    for _, spot in ipairs(round.spots) do
        spot.yards = away(State, spot)
        if spot.yards <= REACH then
            local since, wait = visited[spot.key], G.db.respawn[spot.id] or REFILL
            if not since or now - since >= wait then open[#open + 1] = spot
            elseif not oldest or since < visited[oldest.key] then oldest = spot end
        end
    end
    if #open == 0 then return oldest end
    table.sort(open, function(a, b) if a.yards ~= b.yards then return a.yards < b.yards end return a.key < b.key end)
    for i = #open, 9, -1 do open[i] = nil end
    local best, least
    for _, spot in ipairs(open) do
        local cost = spot.yards * 1.5 + wayFrom(spot, open)
        if not least or cost < least then best, least = spot, cost end
    end
    return best
end

-- Decides which spot the arrow is about. Called a few times a second.
function Nav.Round()
    local step, before = G.Engine.step, Nav.spot
    local quest = step and step.type == "objective" and G.Tracker.log[step.quest]
    local place = step and step.place
    if not (quest and place and place.map and place.map == State.map and State.north) or place.dungeon or State.inDungeon or State.dead
        or Nav.hop and G.Travel.StillHop(Nav.hop, place) then
        Nav.spot = nil
    else
        local key = step.quest .. ":" .. State.map .. ":" .. State.continent
        for _, objective in ipairs(quest.objectives or {}) do key = key .. (objective.finished and "x" or "-") end
        if round.key ~= key then round = { key = key, quest = step.quest, spots = spotsFor(quest, State.map), begun = round.begun and round.quest == step.quest } Nav.spot = nil end
        local visited, now, near = been[step.quest] or {}, GetTime(), nil
        been[step.quest] = visited
        for _, spot in ipairs(round.spots) do
            local yards = away(State, spot)
            if yards <= ARRIVED[spot.kind] then visited[spot.key] = now end
            near = math.min(near or yards, yards)
        end
        if #round.spots < 2 or near > REACH then round.begun = nil elseif near <= START then round.begun = true end
        local spot = Nav.spot
        if not round.begun then Nav.spot = nil
        elseif not (spot and InCombatLockdown()) then
            -- It stays until the player gets there, or is clearly on the way to another one.
            local there = spot and visited[spot.key] == now
            local yards = spot and away(State, spot)
            local other = pick(visited, now)
            if not spot or there or yards > REACH or other and other ~= spot and yards > 60 and other.yards < yards * 0.4 then Nav.spot = other end
        end
    end
    if Nav.spot ~= before then G.Fire("SPOT") end
end
-- Where the current step is: the spot being led to, or the place the step is about.
function Nav.Goal()
    local step = G.Engine.step
    local place = step and step.place
    if Nav.spot and place and step.type == "objective" and step.quest == round.quest and Nav.spot.map == State.map and place.map == State.map then return Nav.spot end
    return place
end

-- Always about the live step. Looking back at an earlier one must not turn the arrow around.
function Nav.Place()
    local step = G.Engine.step
    if not step or not step.place or not step.place.map then return end
    -- When the goal is in another zone, point at this stage of the trip if it has a spot.
    local place = step.place
    if State.map ~= place.map and Nav.stage and Nav.stage.map == State.map then return Nav.stage, true end
    -- In the same zone it can still be quicker to fly first.
    if State.map == place.map and Nav.hop and G.Travel.StillHop(Nav.hop, place) then return Nav.hop.from, true end
    return Nav.Goal()
end

-- True when the step itself is in another zone, whatever the arrow points at on the way there.
function Nav.Elsewhere()
    local place = G.Engine.step and G.Engine.step.place
    if not (place and place.map and State.map) or place.map == State.map or State.inDungeon then return false end
    local yards = State.DistanceTo(place)
    return not yards or yards > 700
end

-- True when getting there takes more than walking up to it, so the card names the first stop.
function Nav.Trip()
    return Nav.Elsewhere() or G.Travel.Hop(G.Engine.step and G.Engine.step.place) ~= nil
end

-- True when the goal is in another zone and there is no closer spot to point at first.
function Nav.IsFar()
    local place = Nav.Place()
    if not (place and place.map and State.map) or place.map == State.map then return false end
    local yards = State.DistanceTo(place)
    return not yards or yards > 700
end

-- Returns angle for the arrow texture (nil if unknown) and yards. A straight line across several
-- zones would mislead, so nothing is returned for far-off places.
function Nav.Read()
    local place = Nav.Place()
    if not place or Nav.IsFar() then return end
    local yards, north, west = State.DistanceTo(place)
    if not yards then return end
    local facing = API.Call("GetPlayerFacing")
    return facing and (math.atan2(west, north) - facing) or nil, yards
end

function Nav.Watch(fn) Nav.watchers[#Nav.watchers + 1] = fn end

local elapsed, looked = 0, 1
local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.04 then return end
    looked, elapsed = looked + elapsed, 0
    State.UpdatePosition()
    if looked >= 0.25 then looked = 0 G.Safe("spot to spot", Nav.Round) end
    local angle, yards = Nav.Read()
    for _, fn in ipairs(Nav.watchers) do fn(angle, yards) end
end)
function Nav.SetActive(on) ticker:SetShown(on) end

function Nav.ShowOnMap()
    local place = Nav.Place()
    if not (place and place.x) then return false end
    local pinned = G.MapPins.On() and not G.settings.autoPin
    if pinned then
        API.UseOwnPin(place.map, place.x, place.y, place.name)
    else
        pinned = API.SetPin(place.map, place.x, place.y, place.name)
    end
    local opened = API.OpenMap(place.map)
    if not opened then
        G.Print(("%s: %s  %.1f, %.1f"):format(place.name or "Destination", API.MapName(place.map) or "", place.x, place.y))
    end
    return pinned
end
