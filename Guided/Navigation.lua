-- Arrow angle and distance to the current step. Updates many times a second so the arrow turns smoothly, only when shown.
local _, G = ...
local API, State = G.API, G.State
local Nav = { watchers = {} }
G.Nav = Nav

-- Always about the live step. Looking back at an earlier one must not turn the arrow around.
function Nav.Place()
    local step = G.Engine.step
    if not step or not step.place or not step.place.map then return end
    -- When the goal is in another zone, point at this stage of the trip if it has a spot.
    local place = step.place
    if State.map ~= place.map and Nav.stage and Nav.stage.map == State.map then return Nav.stage, true end
    -- In the same zone it can still be quicker to fly first.
    if State.map == place.map and Nav.hop and G.Travel.StillHop(Nav.hop, place) then return Nav.hop.from, true end
    return place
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

local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.04 then return end
    elapsed = 0
    State.UpdatePosition()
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
