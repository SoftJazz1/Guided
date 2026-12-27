-- Decides which quests are possible and how good each choice is. No interface code here.
-- Every score keeps its reasons, so "Why this route?" and /guided debug can explain it.
local _, G = ...
local API, State, Tracker, Data, Travel = G.API, G.State, G.Tracker, G.Data, G.Travel
local Selector = {}
G.Selector = Selector

local function done(id) return Tracker.IsDone(id) end
local function active(id) return Tracker.log[id] ~= nil end

-- Returns true, or false plus a plain reason.
function Selector.CanAccept(quest)
    local id = quest.id
    if done(id) then return false, "already finished" end
    if active(id) then return false, "already in your quest log" end
    if G.char.unavailable[id] then return false, "you marked it as not there" end
    if quest.required > State.level then return false, "needs level " .. quest.required end
    local rank = Data.RankMissing(id)
    if rank then return false, rank end
    if quest.maxLevel > 0 and State.level > quest.maxLevel then return false, "only for lower levels" end
    if quest.any then
        local ok = false
        for _, before in ipairs(quest.any) do if done(before) then ok = true break end end
        if not ok then return false, "needs an earlier quest", quest.any[1] end
    end
    for _, before in ipairs(quest.all or {}) do
        before = math.abs(before)
        if not done(before) then
            local swapped = false
            local other = Data.quests[before]
            for _, twin in ipairs(other and other.exclusive or {}) do if done(twin) then swapped = true end end
            if not swapped then return false, "needs an earlier quest", before end
        end
    end
    for _, other in ipairs(quest.exclusive or {}) do
        if done(other) or active(other) then return false, "you took a different version" end
    end
    if quest.next ~= 0 and (done(quest.next) or active(quest.next)) then return false, "you are past this one" end
    if quest.leadsTo ~= 0 and (done(quest.leadsTo) or active(quest.leadsTo)) then return false, "you are past this one" end
    if quest.untilDone ~= 0 and done(quest.untilDone) then return false, "you are past this one" end
    if quest.parent ~= 0 and not active(quest.parent) then return false, "needs another quest in your log", quest.parent end
    if quest.startingWith ~= 0 and not (done(quest.startingWith) or active(quest.startingWith)) then
        return false, "needs another quest first", quest.startingWith
    end
    if quest.blockedBy ~= 0 and active(quest.blockedBy) then return false, "blocked by a quest you have" end
    return true
end

-- Five levels up is a last resort, and only for quests whose enemies are weaker than that.
function Selector.TooFarUp(quest) return quest.level - State.level >= 5 and Data.Enemies(quest.id) > State.level + 3 end

-- How well a quest's level suits the player. Zero is ideal, lower is worse.
function Selector.LevelFit(level)
    if not level or level <= 0 then return 0, "scales with you" end
    local gap = level - State.level
    local stretched = gap >= 3 and G.char.stretch == State.level and gap <= G.char.stretchBy
    if gap >= 3 and gap > G.char.prefs.harder then return -90, "harder than you asked for" end
    if gap >= 5 and not stretched then return -90, "far above your level" end
    -- With nothing easier left anywhere, a harder quest beats hunting.
    if stretched then return -26 - gap / 2, "hard, but nothing easier is left" end
    if gap >= 3 then return -40, "above your level" end
    if gap >= 1 then return -4 * gap, "a small challenge" end
    if -gap > API.TrivialRange(State.level) then
        -- From 20 on there are enough of these to matter: on Forever they never drop below half.
        if State.level >= 20 then return -20, "gives half its experience, but is quick" end
        return -45, "too easy to give much experience"
    end
    return gap * 1.5, "suits your level"
end

-- A new quest the player has outgrown isn't worth a trip. One that is only just too easy may still
-- be offered when it opens others.
function Selector.Outgrown(quest)
    local gap = State.level - quest.level
    if quest.level <= 0 or gap <= API.TrivialRange(State.level) then return false end
    -- On Forever an old quest still gives half. That is worth it while it beats fighting for as long: a few monsters' worth.
    if State.level >= 20 then return (Data.XP(quest.id) or 0) < 7 * (45 + 5 * State.level) end
    return gap > API.TrivialRange(State.level) + 3 or not Data.followups[quest.id]
end

-- False for group and dungeon quests, unless the player said they want those.
function Selector.Suits(id)
    local asks, prefs = Data.Demands(id), G.char.prefs
    return not (asks.nowhere or asks.group and not prefs.group or asks.dungeon and not prefs.dungeons)
end

-- Easier quests first, harder ones later. Quests lose value once outgrown, and the higher levels have
-- fewer of them, so clearing the older ones builds a head start instead of leaving them behind.
function Selector.Turn(level)
    if State.level < 20 or not level or level <= 0 then return 0 end
    local gap = level - State.level
    if gap >= 1 then return -3 * gap end
    if gap <= -2 and -gap <= API.TrivialRange(State.level) then return 10 end
    return 0
end

-- How many group quests the player could take now, for when solo ones run thin.
function Selector.GroupQuests()
    local count = 0
    for _, quest in ipairs(Data.list) do
        if quest.required <= State.level and Selector.LevelFit(quest.level) > -30 and Data.Demands(quest.id).group
            and not Selector.Outgrown(quest) and Selector.CanAccept(quest) then count = count + 1 end
    end
    return count
end

-- Minutes from zone to zone. Known only for characters old enough to have collected flight points.
local trips
local function tripTable()
    trips = {}
    local source = G.TripTimes[State.faction] or { maps = {} }
    for i, from in ipairs(source.maps) do
        local row, j = {}, 0
        for n in source[i]:gmatch("%d+") do j = j + 1 row[source.maps[j]] = tonumber(n) end
        trips[from] = row
    end
end
function Selector.TripMinutes(map, from)
    if State.level < 20 then return end
    if not trips then tripTable() end
    local row = trips[from or State.map or 0]
    return row and row[map]
end

function Selector.TravelCost(place)
    if not (place and place.map) then return 60, "place unknown" end
    local yards = State.DistanceTo(place)
    if place.map == State.map then
        return yards and math.min(yards / 55, 45) or 10, yards and Travel.YardsText(yards) .. " away" or "in this zone"
    end
    local _, hops = Travel.Path(State.map or 0, place.map)
    if not hops then return 85, "no known way there" end
    -- Standing just over a border should not make a nearby place look far away. It is still a trip, though:
    -- the way across is often a tunnel or pass, much longer than the straight line.
    if yards and yards < 700 then return yards / 55 + 14, Travel.YardsText(yards) .. " away" end
    local minutes = Selector.TripMinutes(place.map)
    return math.min(22 + (minutes and minutes * 4 or hops * 14), 85), ("%d zone%s away"):format(math.ceil(hops), hops > 1 and "s" or "")
end

-- One thing the player could do now, with a score and the reasons behind it.
function Selector.Score(action, route)
    local reasons = {}
    local score = ({ turnin = 72, objective = 55, accept = 62 })[action.type]
    local function add(points, why)
        score = score + points
        reasons[#reasons + 1] = { points = points, why = why }
    end
    reasons[1] = { points = score, why = ({ turnin = "finished, ready for your reward", objective = "already in your quest log", accept = "new quest you can take" })[action.type] }
    local cost, where = Selector.TravelCost(action.place)
    -- A zone the player chose stays worth going to, however far it is.
    if route and action.place and action.place.map == route then cost = math.min(cost, 60) end
    add(-cost, where)
    -- Finish what is right here before walking off to hand something in.
    if action.type == "objective" and action.place and action.place.map == State.map then
        local yards = State.DistanceTo(action.place)
        if yards and yards < 250 then add(12, "right where you are") end
    end
    if action.type ~= "turnin" then
        add(Selector.LevelFit(action.level))
        local turn = Selector.Turn(action.level)
        if turn ~= 0 then add(turn, turn > 0 and "best done before you outgrow it" or "can wait until easier quests are done") end
        -- A tie-breaker only: worth about as much as a short walk, so it never sends anyone far away.
        local worth = Data.Worth(action.quest)
        if worth and worth >= 1.2 then add(math.min((worth - 1) * 8, 8), "gives more experience than most")
        elseif worth and worth <= 0.6 and not Data.followups[action.quest] then add(-4, "gives less experience than most") end
        -- Better not to pick up what can't be finished: such quests only fill the log.
        local new = action.type == "accept"
        if action.group and not G.char.prefs.group then add(new and -120 or -55, "made for a group") end
        if new and action.dungeon and not G.char.prefs.dungeons then add(-120, "inside a dungeon") end
        if new and Tracker.abandoned[action.quest] then add(-40, "you let this one go before") end
        if new and action.nowhere then add(-100, "its goal has no known place") end
    end
    if action.type ~= "accept" and action.place and action.place.dungeon and action.type ~= "turnin" and not G.char.prefs.dungeons then
        add(-80, "inside a dungeon")
    end
    if action.type == "accept" then
        if route and action.place.map ~= route then add(-28, "outside your chosen route") end
        if action.class then add(10, "a quest for your class") end
        local more = Data.followups[action.quest]
        if more then add(math.min(more * 2, 6), "opens more quests") end
    elseif action.fraction and action.fraction > 0 then
        add(10 * action.fraction, "already started")
    end
    action.score, action.reasons = score, reasons
    return score
end

------------------------------------------------------------------------------------- routes

-- The zone most quests in Guided are grouped by. Used for the Routes window.
function Selector.Zone(map, chapter)
    local route = { map = map, name = API.MapName(map), total = 0, finished = 0, ready = 0, active = 0, levels = {}, open = {}, reasons = {} }
    local fitting = 0
    for _, quest in ipairs(Data.byMap[map] or {}) do
        local other = false
        for _, twin in ipairs(quest.exclusive or {}) do if done(twin) then other = true end end
        if not other then
            route.total = route.total + 1
            if quest.level > 0 then route.levels[#route.levels + 1] = quest.level end
            if done(quest.id) then route.finished = route.finished + 1
            elseif active(quest.id) then
                -- Quests that are only waiting for a group or were outgrown don't make a zone worth visiting.
                if Tracker.log[quest.id].ready or Selector.Suits(quest.id) and Selector.LevelFit(quest.level) > -45 then route.active = route.active + 1 end
            elseif not Selector.Outgrown(quest) and Selector.CanAccept(quest) and Selector.Suits(quest.id) then
                local fit = Selector.LevelFit(quest.level)
                if quest.level > 0 and fit > -45 then route.open[#route.open + 1] = quest.level end
                if fit > -30 then
                    route.ready, fitting = route.ready + 1, fitting + 1
                end
            end
        end
    end
    if route.total == 0 or not route.name then return end
    table.sort(route.levels)
    local n = #route.levels
    route.low = route.levels[math.max(1, math.ceil(n * 0.2))] or 1
    route.high = route.levels[math.max(1, math.ceil(n * 0.8))] or route.low
    -- Judge the zone by the quests open right now. A few much harder ones shouldn't scare anyone off.
    table.sort(route.open)
    local sample = #route.open > 0 and route.open or route.levels
    local middle = sample[math.max(1, math.ceil(#sample / 2))] or 1
    local gap = middle - State.level
    route.difficulty = gap > 4 and "Hard" or gap > 1 and "Challenging" or gap < -API.TrivialRange(State.level) and "Very easy" or gap < -3 and "Easy" or "Good fit"
    local cost, where = 0, "you are here"
    if map ~= State.map then
        local _, hops = Travel.Path(State.map or 0, map)
        cost, where = hops and hops * 9 or 60, hops and ("about %d zone%s away"):format(math.ceil(hops), hops > 1 and "s" or "") or "no confirmed way there"
    end
    -- Staying put wins near ties: moving zones should be clearly worth the walk.
    route.score = math.min(fitting, 10) * 6 + route.active * 8 - cost + (map == State.map and 24 or 0)
    if route.difficulty == "Hard" then route.score = route.score - 60 elseif route.difficulty == "Very easy" then route.score = route.score - 30 end
    -- A long trip for two or three quests is rarely worth it.
    if map ~= State.map and fitting + route.active < 5 then route.score = route.score - 25 end
    if chapter and chapter.map == map then
        route.score, route.chapter = route.score + 60, chapter
        table.insert(route.reasons, "the next part of the written route: " .. chapter.name)
    end
    route.fresh = fitting
    route.usable = fitting + route.active > 0
    if fitting > 0 then table.insert(route.reasons, ("%d quest%s that suit%s level %d"):format(fitting, fitting == 1 and "" or "s", fitting == 1 and "s" or "", State.level)) end
    if route.active > 0 then table.insert(route.reasons, ("you already have %d quest%s from here"):format(route.active, route.active == 1 and "" or "s")) end
    table.insert(route.reasons, where)
    return route
end

function Selector.Routes()
    local list, chapter = {}, Data.status == "ready" and G.Engine.NextChapter() or nil
    for map in pairs(Data.byMap) do
        local route = Selector.Zone(map, chapter)
        if route then list[#list + 1] = route end
    end
    table.sort(list, function(a, b)
        if a.usable ~= b.usable then return a.usable end
        if a.score ~= b.score then return a.score > b.score end
        return a.map < b.map
    end)
    if list[1] and list[1].usable then list[1].recommended = true end
    return list
end
