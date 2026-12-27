-- One trip per dungeon: pick up its quests, go in, hand them all in. The list is worked out from quest facts, nothing is written by hand.
local _, G = ...
local API, State, Tracker, Data, Travel, Selector = G.API, G.State, G.Tracker, G.Data, G.Travel, G.Selector
local Dungeons = {}
G.Dungeons = Dungeons

-- Battlegrounds and raids aren't part of levelling.
local LEAVE_OUT = { ["Alterac Valley"] = true, ["Arathi Basin"] = true, ["Warsong Gulch"] = true, ["Molten Core"] = true, ["Blackwing Lair"] = true, ["Onyxia's Lair"] = true,
    ["Zul'Gurub"] = true, ["Naxxramas"] = true, ["Ruins of Ahn'Qiraj"] = true, ["Temple of Ahn'Qiraj"] = true, ["Ahn'Qiraj"] = true }
local PREPARE = 4 -- the most earlier quests worth doing first for one dungeon quest

-- Minutes from zone to zone: the flight table once a character is old enough to use it, otherwise a rough walk.
local function minutes(from, to)
    if from == to then return 2 end
    local known = Selector.TripMinutes(to, from)
    if known then return known end
    local _, hops = Travel.Path(from, to)
    return hops and 7 * hops or 60
end

-- Can be taken at this level, leaving aside which quests have to come first.
local function fits(quest)
    return quest.required <= State.level and Selector.LevelFit(quest.level) > -60 and (quest.class or not Selector.Outgrown(quest)) and not G.char.unavailable[quest.id]
        and not G.char.manual[quest.id] and not G.char.skipped["accept:" .. quest.id]
end
-- The dungeon a quest belongs to: inside it, or among the group enemies right in front of it.
local beside = {}
local function dungeonOf(quest)
    local asks = Data.Demands(quest.id)
    if asks.dungeon then return asks.inside end
    if not asks.group then return end
    if beside[quest.id] == nil then
        local found = false
        for index, target in ipairs(Data.Targets(quest.id, quest.map)) do
            local door = Data.DungeonBeside(target.place)
            if not door or index > 1 and (not found or door.dungeon ~= found.dungeon) then found = false break end
            found = door
        end
        beside[quest.id] = found
    end
    return beside[quest.id] or nil
end
-- Adds a quest and what has to be done before it. False when something in the way can't be done on a trip like this.
local function collect(id, into, depth)
    if Tracker.IsDone(id) or into[id] then return true end
    if Tracker.log[id] then into[id] = depth into.n = into.n + 1 return true end
    local quest = Data.quests[id]
    if not quest or depth > PREPARE or not fits(quest) then return false end
    if depth > 0 then
        local asks = Data.Demands(id)
        if asks.dungeon or asks.nowhere or asks.group and not G.char.prefs.group and not dungeonOf(quest) then return false end
    end
    local ok, why, before = Selector.CanAccept(quest)
    if not ok and not before then return false end
    if not ok then
        for _, need in ipairs(quest.all or {}) do if not collect(math.abs(need), into, depth + 1) then return false end end
        if quest.any then
            local found = false
            for _, need in ipairs(quest.any) do if not found and collect(need, into, depth + 1) then found = true end end
            if not found then return false end
        elseif why ~= "needs an earlier quest" then return false end
    end
    into[id], into.n = depth, into.n + 1
    return true
end

-- How long a detour a quest is worth: as long as fighting for the same experience would take.
local function patience(quest)
    local xp = Data.XP(quest.id) or 0
    return xp > 0 and math.max(5, math.min(20, xp * 40 / (45 + 5 * State.level) / 60)) or 10
end

local function plan(name, door, ids)
    local trip = { name = name, door = door, quests = {}, main = {}, unlocks = {}, zones = {}, count = 0, prepare = 0, far = 0, xp = 0, levels = {} }
    local near, waiting = { [State.map or 0] = true, [door.map or 0] = true }, {}
    for _, id in ipairs(ids) do
        local into = { n = 0 }
        if collect(id, into, 0) and into.n - 1 <= PREPARE then
            into.n = nil
            waiting[#waiting + 1] = { id = id, all = into }
        end
    end
    -- A pick-up far from everything else on the trip stays out, unless it is worth going there for.
    local again = true
    while again do
        again = false
        for i = #waiting, 1, -1 do
            local one, detour, maps = waiting[i], 0, {}
            for id in pairs(one.all) do
                local quest = Data.quests[id]
                local from = quest and not Tracker.log[id] and quest.start
                local to = Data.Finisher(id)
                for _, place in ipairs({ from or false, to or false }) do if place and place.map and not place.dungeon then maps[place.map] = true end end
            end
            for map in pairs(maps) do
                local best = 60
                for known in pairs(near) do best = math.min(best, minutes(known, map)) end
                detour = math.max(detour, best)
            end
            local quest = Data.quests[one.id]
            if detour <= (quest and patience(quest) or 10) then
                for map in pairs(maps) do near[map] = true end
                for id, depth in pairs(one.all) do
                    trip.quests[id] = true
                    if depth > 0 then trip.unlocks[id] = true end
                end
                trip.main[one.id], trip.count = true, trip.count + 1
                local xp = Data.XP(one.id) or 0
                trip.xp, trip.unknown = trip.xp + xp, trip.unknown or xp == 0
                if quest and quest.level > 0 then trip.levels[#trip.levels + 1] = quest.level end
                table.remove(waiting, i)
                again = true
            end
        end
    end
    trip.far = #waiting
    local seen = {}
    for id in pairs(trip.quests) do
        if not trip.main[id] then trip.prepare = trip.prepare + 1 end
        local quest = Data.quests[id]
        local map = quest and not Tracker.log[id] and quest.start and quest.start.map
        if map and not seen[map] then seen[map] = true trip.zones[#trip.zones + 1] = map end
    end
    table.sort(trip.zones)
    table.sort(trip.levels)
    return trip
end

-- Every dungeon with at least two quests for this character that suit their level, most experience first.
function Dungeons.List()
    if Data.status ~= "ready" then return {} end
    local byName, list = {}, {}
    for _, quest in ipairs(Data.list) do
        if not Tracker.IsDone(quest.id) and fits(quest) then
            local door = dungeonOf(quest)
            if door and not LEAVE_OUT[door.dungeon] then
                local entry = byName[door.dungeon] or { door = door, ids = {} }
                byName[door.dungeon] = entry
                entry.ids[#entry.ids + 1] = quest.id
            end
        end
    end
    for name, entry in pairs(byName) do
        if #entry.ids >= 2 then
            local trip = plan(name, entry.door, entry.ids)
            local middle = trip.levels[math.ceil(#trip.levels / 2)]
            if trip.count >= 2 and middle and middle - State.level <= 4 then
                trip.low, trip.high = trip.levels[1], trip.levels[#trip.levels]
                list[#list + 1] = trip
            end
        end
    end
    table.sort(list, function(a, b) if a.xp ~= b.xp then return a.xp > b.xp end return a.name < b.name end)
    return list
end

function Dungeons.Start(trip)
    local run = { name = trip.name, door = { map = trip.door.map, x = trip.door.x, y = trip.door.y }, quests = {}, total = 0 }
    -- Whatever opens another quest is finished before going in. Written as "q56" so the saved file stays a plain list of names.
    for id in pairs(trip.quests) do run.quests["q" .. id], run.total = trip.main[id] and not trip.unlocks[id] and "main" or "first", run.total + 1 end
    G.char.spot = nil
    G.char.dungeon, G.char.following, G.char.hunt = run, nil, nil
    G.Engine.suggestion = nil
    G.Engine.Rethink("dungeon trip")
end
function Dungeons.Stop() G.char.dungeon = nil G.Engine.Rethink("dungeon trip over") end
function Dungeons.Wants(id) local run = G.char.dungeon return run ~= nil and run.quests["q" .. id] ~= nil end
function Dungeons.HandIn() if G.char.dungeon then G.char.dungeon.left = true G.Engine.Rethink("handing in") end end

function Dungeons.Progress()
    local run, done = G.char.dungeon, 0
    for key in pairs(run.quests) do if Tracker.IsDone(tonumber(key:sub(2))) then done = done + 1 end end
    return done, run.total
end

-- The first zone of the shortest way through all of them, ending at the entrance when there is one to go to.
local function firstZone(maps, last)
    if #maps == 1 then return maps[1] end
    local best, first
    local function walk(at, left, spent, start)
        if best and spent >= best then return end
        if #left == 0 then
            spent = spent + (last and minutes(at, last) or 0)
            if not best or spent < best then best, first = spent, start end
            return
        end
        for i = 1, #left do
            local rest = {}
            for j = 1, #left do if j ~= i then rest[#rest + 1] = left[j] end end
            walk(left[i], rest, spent + minutes(at, left[i]), start or left[i])
        end
    end
    while #maps > 6 do table.remove(maps) end
    table.sort(maps)
    walk(State.map or 0, maps, 0)
    return first
end
local function pick(actions, last)
    local current = G.Engine.step
    if current and not G.Engine.rethink then for _, action in ipairs(actions) do if action.key == current.key then return action end end end
    local maps, seen = {}, {}
    for _, action in ipairs(actions) do
        local map = action.place and action.place.map
        if map and not seen[map] then seen[map] = true maps[#maps + 1] = map end
    end
    local zone = seen[State.map or 0] and State.map or #maps > 0 and firstZone(maps, last)
    local best, bestCost
    for _, action in ipairs(actions) do
        if not zone or action.place.map == zone then
            local cost = Selector.TravelCost(action.place)
            if not best or cost < bestCost then best, bestCost = action, cost end
        end
    end
    return best
end

-- What to do now on the trip, or nothing once it is over.
function Dungeons.Step()
    local run = G.char.dungeon
    if not run then return end
    local first, ready, open = {}, {}, {}
    for _, action in ipairs(G.Engine.options) do
        local role = run.quests["q" .. action.quest]
        if role then
            -- A plain copy: the trip doesn't move the written route along.
            local copy = {}
            for key, value in pairs(action) do copy[key] = value end
            copy.guide, copy.position, copy.trip = nil, nil, true
            if role == "first" or action.type == "accept" then first[#first + 1] = copy
            elseif action.type == "turnin" then ready[#ready + 1] = copy
            else open[#open + 1] = copy end
        end
    end
    local dungeon = { type = "dungeon", key = "dungeon", name = run.name, quests = open, ready = #ready, inside = State.inDungeon, trip = true,
        title = State.inDungeon and "Finish your quests here" or "Go to " .. run.name,
        place = { map = run.door.map, x = run.door.x, y = run.door.y, name = run.name, dungeon = run.name } }
    if State.inDungeon then
        run.been = true
        if #open > 0 then return dungeon end
        if #ready > 0 then dungeon.title = "All done, leave the dungeon" return dungeon end
    end
    if #first > 0 and not run.left and not (run.been and #ready > 0) then return pick(first, run.door.map) end
    if #open > 0 and not (run.left and #ready > 0) then return dungeon end
    if #ready > 0 then return pick(ready) end
    if Data.status ~= "ready" or G.Engine.logFull then return end
    for key in pairs(run.quests) do if Tracker.log[tonumber(key:sub(2))] then return end end
    G.char.dungeon = nil
end
