-- Every game function Guided relies on goes through here. Anything unavailable is recorded
-- in G.missing and answered with nil, so the rest of the addon can fall back politely.
local _, G = ...
local API = {}
G.API, G.missing = API, {}

local function find(path)
    local value = _G
    for part in path:gmatch("[^.]+") do
        if type(value) ~= "table" then value = nil break end
        value = value[part]
    end
    if type(value) == "function" then return value end
    G.missing[path] = true
end

local function call(path, ...)
    local fn = find(path)
    if not fn then return end
    local ok, a, b, c, d, e, f, g = pcall(fn, ...)
    if not ok then return end
    -- Forever can hide some values from addons; treat those as unknown.
    if issecretvalue and issecretvalue(a) then return end
    return a, b, c, d, e, f, g
end
API.Call = call

function API.MapID() return call("C_Map.GetBestMapForUnit", "player") end

function API.MapName(map)
    local info = map and call("C_Map.GetMapInfo", map)
    return info and info.name or nil
end

local function xy(position)
    if not position then return end
    local x, y
    if position.GetXY then x, y = position:GetXY() else x, y = position.x, position.y end
    if not x or (x == 0 and y == 0) then return end
    return x * 100, y * 100
end

function API.PlayerPosition(map)
    return xy(map and call("C_Map.GetPlayerMapPosition", map, "player"))
end

function API.CorpsePosition(map)
    return xy(map and call("C_DeathInfo.GetCorpseMapPosition", map))
end

-- Returns continent, yards north, yards west. Results never change, so they are cached.
local world = {}
function API.World(map, x, y)
    if not (map and x and y) then return end
    local key = map .. ":" .. math.floor(x * 10) .. ":" .. math.floor(y * 10)
    local hit = world[key]
    if hit then return hit[1], hit[2], hit[3] end
    if not CreateVector2D then G.missing.CreateVector2D = true return end
    local continent, pos = call("C_Map.GetWorldPosFromMapPos", map, CreateVector2D(x / 100, y / 100))
    if not (continent and pos) then return end
    local north, west
    if pos.GetXY then north, west = pos:GetXY() else north, west = pos.x, pos.y end
    world[key] = { continent, north, west }
    return continent, north, west
end
-- The named place at a spot on the map, such as a camp or a lake. Only known where the player has been.
function API.AreaAt(map, x, y)
    if not (map and x and y and CreateVector2D) then return end
    local areas = call("C_MapExplorationInfo.GetExploredAreaIDsAtPosition", map, CreateVector2D(x / 100, y / 100))
    for _, area in ipairs(type(areas) == "table" and areas or {}) do
        local name = call("C_Map.GetAreaInfo", area)
        if name then return name end
    end
end
-- Yards per second on the ground right now, mounted or not.
function API.Speed()
    local _, speed = call("GetUnitSpeed", "player")
    if not speed or issecretvalue and issecretvalue(speed) or speed <= 0 then return 7 end
    return speed
end
-- Where the game's own map marks an unfinished quest. Used when no database knows its place.
function API.QuestMarker(id, map)
    for _, quest in ipairs(map and call("C_QuestLog.GetQuestsOnMap", map) or {}) do
        if quest.questID == id and quest.x and not (issecretvalue and issecretvalue(quest.x)) and quest.x > 0 then
            return { map = map, x = quest.x * 100, y = quest.y * 100 }
        end
    end
end
function API.ForgetWorldCache() world = {} end

function API.Completed(id) return call("C_QuestLog.IsQuestFlaggedCompleted", id) == true end

function API.CompletedSet()
    local set = {}
    for _, id in ipairs(call("C_QuestLog.GetAllCompletedQuestIDs") or {}) do set[id] = true end
    return set
end

function API.QuestLog()
    local list = {}
    for index = 1, call("C_QuestLog.GetNumQuestLogEntries") or 0 do
        local info = call("C_QuestLog.GetInfo", index)
        if info and not info.isHeader and not info.isHidden and info.questID and info.questID > 0 then
            list[#list + 1] = {
                id = info.questID, title = info.title, level = info.level,
                group = info.suggestedGroup or 0,
                objectives = call("C_QuestLog.GetQuestObjectives", info.questID) or {},
                ready = call("C_QuestLog.ReadyForTurnIn", info.questID) == true
                    or call("C_QuestLog.IsComplete", info.questID) == true,
                failed = call("C_QuestLog.IsFailed", info.questID) == true,
            }
        end
    end
    return list
end

-- The player's own key for an action, e.g. "M", or nil when it has none.
function API.Key(binding)
    local key = call("GetBindingKey", binding)
    if not key then return end
    return call("GetBindingText", key) or key
end

function API.TrivialRange(level)
    local range = call("C_QuestLog.GetTrivialRange")
    if range and range > 0 then return range end
    return level < 10 and 5 or level < 20 and 6 or level < 40 and 8 or 10
end

-- The game's own quest list on the right. It shows itself again on every quest update, so it is kept inside a
-- hidden frame instead of being told to hide. Untouched unless the player asks, and never moved during a fight.
local drawer, trackerHome
function API.UpdateGameTracker()
    local tracker, hide = ObjectiveTrackerFrame, G.settings.hideTracker
    if not (tracker and tracker.SetParent) or not (hide or drawer) or InCombatLockdown() then return end
    if not drawer then
        drawer = CreateFrame("Frame", nil, UIParent)
        drawer:SetAllPoints(UIParent)
        drawer:Hide()
        -- The game takes it back when its layout changes.
        if hooksecurefunc then
            hooksecurefunc(tracker, "SetParent", function(_, parent)
                if parent ~= drawer and G.settings.hideTracker then C_Timer.After(0, API.UpdateGameTracker) end
            end)
        end
    end
    local inside = tracker:GetParent() == drawer
    if hide and not inside then
        trackerHome = tracker:GetParent()
        tracker:SetParent(drawer)
    elseif not hide and inside then
        tracker:SetParent(trackerHome or UIParent)
    end
end

function API.OpenMap(map)
    if InCombatLockdown and InCombatLockdown() then return false end
    if type(OpenWorldMap) ~= "function" then G.missing.OpenWorldMap = true return false end
    return (pcall(OpenWorldMap, map))
end

local function tomTom(map, x, y, title)
    if TomTom and TomTom.AddWaypoint then
        pcall(TomTom.AddWaypoint, TomTom, map, x / 100, y / 100, { title = title, persistent = false })
    end
end

-- Guided's blue pin marks the spot already: only take away a game pin on that same spot, never the player's own.
function API.UseOwnPin(map, x, y, title)
    tomTom(map, x, y, title)
    local point = call("C_Map.GetUserWaypoint")
    local at = point and point.uiMapID == map and point.position
    if at and math.abs(at.x * 100 - x) < 0.05 and math.abs(at.y * 100 - y) < 0.05 then call("C_Map.ClearUserWaypoint") end
end

function API.SetPin(map, x, y, title)
    tomTom(map, x, y, title)
    if not (UiMapPoint and UiMapPoint.CreateFromCoordinates) then return false end
    if not call("C_Map.CanSetUserWaypointOnMap", map) then return false end
    call("C_Map.SetUserWaypoint", UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
    call("C_SuperTrack.SetSuperTrackedUserWaypoint", true)
    return call("C_Map.HasUserWaypoint") == true
end
