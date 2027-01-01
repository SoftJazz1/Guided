-- Who the player is and where they are, read fresh from the game.
local _, G = ...
local API = G.API
local State = { level = 1 }
G.State = State

local classMask = { 1, 2, 4, 8, 16, nil, 64, 128, 256, nil, 1024 }

function State.ClassMask(class) return classMask[class or 0] end

function State.Update()
    State.level = API.Call("UnitLevel", "player") or State.level
    local className, class, classID = API.Call("UnitClass", "player")
    local raceName, race, raceID = API.Call("UnitRace", "player")
    State.className, State.class, State.classID = className, class, classID
    State.raceName, State.race, State.raceID = raceName, race, raceID
    State.classMask = classMask[classID or 0]
    State.faction = API.Call("UnitFactionGroup", "player")
    State.dead = API.Call("UnitIsDeadOrGhost", "player") == true
    State.ghost = API.Call("UnitIsGhost", "player") == true
    local inside, kind = API.Call("IsInInstance")
    State.inDungeon = inside == true and (kind == "party" or kind == "raid")
    State.resting = API.Call("IsResting") == true
    State.UpdatePosition()
end

function State.UpdatePosition()
    State.map = API.MapID() or State.map
    State.x, State.y = API.PlayerPosition(State.map)
    if State.x then
        State.continent, State.north, State.west = API.World(State.map, State.x, State.y)
    else
        State.continent, State.north, State.west = nil, nil, nil
    end
    State.zone = API.MapName(State.map) or API.Call("GetZoneText") or "Unknown area"
end

-- Yards from the player, or nil when the two places can't be compared.
function State.DistanceTo(place)
    if not (place and place.x and State.north) then return end
    local continent, north, west = API.World(place.map, place.x, place.y)
    if not continent or continent ~= State.continent then return end
    return math.sqrt((north - State.north) ^ 2 + (west - State.west) ^ 2), north - State.north, west - State.west
end

-- Bag space, junk and repairs, used by the "before you leave town" list.
function State.Supplies()
    local out = { free = 0, slots = 0, junk = 0, food = 0, durability = 1 }
    for bag = 0, 4 do
        local slots = API.Call("C_Container.GetContainerNumSlots", bag) or 0
        out.slots = out.slots + slots
        out.free = out.free + (API.Call("C_Container.GetContainerNumFreeSlots", bag) or 0)
        for slot = 1, slots do
            local item = API.Call("C_Container.GetContainerItemInfo", bag, slot)
            if item then
                if item.quality == 0 and not item.hasNoValue then out.junk = out.junk + 1 end
                local _, _, _, _, _, itemClass, subClass = API.Call("C_Item.GetItemInfoInstant", item.itemID)
                if itemClass == 0 and subClass == 5 then out.food = out.food + (item.stackCount or 1) end
            end
        end
    end
    for slot = 1, 18 do
        local now, max = API.Call("GetInventoryItemDurability", slot)
        if now and max and max > 0 then out.durability = math.min(out.durability, now / max) end
    end
    return out
end
