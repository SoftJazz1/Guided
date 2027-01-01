-- Chooses the one step to show. The step is always worked out from the real quest log, so it
-- catches up by itself after dungeons, out-of-order quests, abandoned quests or a long break.
local _, G = ...
local API, State, Tracker, Data, Selector, Travel = G.API, G.State, G.Tracker, G.Data, G.Selector, G.Travel
local Engine = { options = {}, history = {}, declined = {}, session = {} }
G.Engine = Engine

local function questName(id)
    local quest = Tracker.log[id]
    return quest and quest.title or (Data.Get(id) or {}).name or ("Quest " .. id)
end

------------------------------------------------------------------------------ hand-written guides

local reachable, guideStepDone, guideIndex

local function suits(guide)
    if guide.join and (G.char.joinedAt or 0) < guide.join then return false end
    return guide.races[State.raceID or 0] and State.level <= guide.maxLevel and State.level >= (guide.minLevel or 1)
end

-- A written step waits while it is too hard or needs a group the player doesn't have: more than 2 levels above
-- them. Once everything easier has run out, 3 and then 4 above beat fighting without a quest, for that level only.
local function tooHard(level, group, strict)
    local limit = G.char.stretch == State.level and G.char.stretchBy or 2
    -- Strict routes have fewer quests to spare, so they were planned with quests up to four levels higher.
    -- One more covers falling just short of the planned experience, instead of walking off and back.
    if strict then limit = math.max(limit, math.min(4, G.char.prefs.harder)) end
    return (level or 0) - State.level > limit or group and not G.char.prefs.group
end

-- Two deaths on a quest above the player's level: some classes can't do it alone yet, so it waits for the next level.
-- At level 60 there is none, so there it waits for a few other steps.
-- Only the player knows what they can handle, so picking it by hand always brings it back.
local TOP, ASK_AGAIN = 60, 5
local function rested(hard) return State.level >= TOP and (not hard.steps or (G.char.steps or 0) - hard.steps >= ASK_AGAIN) end
function Engine.Held(id)
    local hard = G.char.hard[id]
    return hard ~= nil and not rested(hard) and hard.level == State.level and hard.deaths >= 2 and G.char.following ~= id
end
-- Somebody was asked and didn't offer a quest, although nothing Guided knows of stands in the way. The game has reasons it
-- doesn't tell, such as reputation. The quest waits for a new level, a hand-in beside them, or a few hand-ins elsewhere.
local BESIDE = 150
function Engine.NotYet(id)
    local one = G.char.notYet[id]
    local rank = one and one.rank and Data.Standing(one.faction)
    if one and (one.level ~= State.level or rank and rank > one.rank or (G.char.steps or 0) - one.steps >= ASK_AGAIN or Tracker.log[id]) then G.char.notYet[id] = nil return false end
    return one ~= nil
end
function Engine.AskAgain()
    for id in pairs(G.char.notYet) do
        local quest = Data.quests[id]
        local yards = quest and quest.start and quest.start.map == State.map and State.DistanceTo(quest.start)
        if yards and yards <= BESIDE then G.char.notYet[id] = nil end
    end
end
-- who: the creature being talked to. offered: the quests on its list.
function Engine.Waiting(who, offered)
    local out = {}
    for _, action in ipairs(Engine.options) do
        if action.type == "accept" and action.duo ~= "theirs" and action.place and action.place.kind == "npc" and action.place.id == who and not offered[action.quest] then out[#out + 1] = action end
    end
    return out
end
function Engine.NotOffered(actions)
    local names = {}
    for _, action in ipairs(actions) do
        local id = action.quest
        if G.char.following == id then G.char.following = nil end
        if Engine.forced == action.key then Engine.forced = nil end
        if Engine.ComesBack(action) then G.char.skipped[action.key] = time() else
            local faction = Data.Earns(id)
            G.char.notYet[id] = { level = State.level, steps = G.char.steps or 0, faction = faction, rank = faction and Data.Standing(faction) or nil }
        end
        names[#names + 1] = "“" .. action.questName .. "”"
    end
    if #names == 0 then return end
    G.Print(("%s: not offered yet. I'll suggest %s again later."):format(table.concat(names, ", "), #names == 1 and "it" or "them"))
    Engine.Rethink("not offered yet")
end
function Engine.Died(step)
    if step.type ~= "objective" or step.place.dungeon or (step.level or 0) <= State.level or State.inDungeon then return end
    -- Dying on the way there says nothing about the quest.
    local yards = State.DistanceTo(step.place)
    if step.place.map ~= State.map or not yards or yards > 300 then return end
    local hard = G.char.hard[step.quest]
    if not hard or hard.level ~= State.level or hard.deaths >= 2 and rested(hard) then hard = { level = State.level, deaths = 0 } G.char.hard[step.quest] = hard end
    hard.deaths, hard.steps = hard.deaths + 1, G.char.steps or 0
    if hard.deaths == 2 and G.char.following ~= step.quest then
        if Engine.forced == step.key then Engine.forced = nil end
        G.Print(("Two deaths on “%s”. %s Pick Quest brings it back."):format(step.questName, State.level >= TOP and "I'll suggest it again later." or ("It waits until level %d."):format(State.level + 1)))
        Engine.rethink = true
    end
end

-- Where a strict route asks for a level the player doesn't have yet: the steps from there on wait.
local function gate(guide)
    for _, stop in ipairs(guide.strict and guide.gates or {}) do if stop[2] > State.level then return stop[1], stop[2] end end
end

-- Steps the player could do now or is part way through.
-- A quest only offered now and then is luck: the route never waits for it and never sends anyone to it.
local function luck(id) return G.Tasks[id] ~= nil and G.Tasks[id].comes ~= nil end

-- Such a quest, or one that only opens after it.
local function afterLuck(id, depth)
    if luck(id) then return true end
    local quest = Data.quests[id]
    for _, before in ipairs(quest and (depth or 0) < 8 and quest.any or {}) do if afterLuck(before, (depth or 0) + 1) then return true end end
    return false
end

-- A stop in a written route: the pick-ups and hand-ins in one zone, one after the other. Worked out once for each chapter.
local function stopsOf(guide)
    if guide.stops then return guide.stops end
    local stops, now = {}, nil
    for position, entry in ipairs(guide.steps) do
        local place
        if entry[2] == "accept" then place = Data.quests[entry[1]] and Data.quests[entry[1]].start
        elseif entry[2] == "turnin" then place = Data.Finisher(entry[1]) end
        if place and place.map then
            if not now or now.map ~= place.map then now = { map = place.map, quests = {} } end
            now.quests[#now.quests + 1] = entry[1]
            stops[position] = now
        end
    end
    if Data.status == "ready" then guide.stops = stops end
    return stops
end

-- A stop planned for three quests or more that has only one new quest left for this player: they joined late or skipped the
-- rest. Nobody is sent to another zone for that, unless it opens other quests. The whole route is never touched.
local scraps, partly = {}, nil
local function partOnly()
    if partly == nil then
        local first, skipped = nil, 0
        for _, guide in ipairs(G.Guides) do if guide.strict and not guide.join and suits(guide) and guide.chapter < (first or 1e9) then first = guide.chapter end end
        for key in pairs(G.char.skipped) do if key:find("^accept:") then skipped = skipped + 1 end end
        partly = skipped >= 3 or first ~= nil and (G.char.joined or 0) > first
    end
    return partly
end
local function scrap(guide, position)
    if not partOnly() then return false end
    local stop = guide.strict and stopsOf(guide)[position]
    if not stop or stop.map == State.map then return false end
    if scraps[stop] ~= nil then return scraps[stop] end
    local seen, planned, left, open = {}, 0, 0, {}
    for _, id in ipairs(stop.quests) do
        local quest = Data.quests[id]
        if quest and not seen[id] and not luck(id) and Selector.Suits(id) then
            seen[id], planned = true, planned + 1
            if Tracker.log[id] then left = left + 2 -- under way already
            elseif not Tracker.IsDone(id) and not G.char.skipped["accept:" .. id] and not G.char.unavailable[id] then
                local can = Selector.CanAccept(quest)
                for _, before in ipairs(not can and quest.any or {}) do can = can or open[before] end
                if can then open[id], left = true, left + ((Data.followups[id] or 0) > 0 and 2 or 1) end
            end
        end
    end
    scraps[stop] = planned >= 3 and left <= 1
    return scraps[stop]
end

local function openSteps(guide)
    local count, wall, skipped = 0, gate(guide), G.char.skipped
    for position, entry in ipairs(guide.steps) do
        if wall and position >= wall then break end
        -- What the player skipped isn't left to do. Counting it kept a finished chapter open, with nothing in it to follow.
        if entry[2] == "accept" and not skipped["accept:" .. entry[1]] and not luck(entry[1]) and not guideStepDone(entry) then
            local quest = Data.quests[entry[1]]
            if quest and not tooHard(guide.strict and 0 or quest.level, Data.Demands(quest.id).group, guide.strict) and not Engine.Held(quest.id) and not Engine.NotYet(quest.id) and Selector.CanAccept(quest) and not scrap(guide, position) then count = count + 1 end
        elseif entry[2] == "turnin" and Tracker.log[entry[1]] and not skipped[(Tracker.log[entry[1]].ready and "turnin:" or "objective:") .. entry[1]] then
            local quest = Tracker.log[entry[1]]
            local waits = G.Tasks[entry[1]] and G.Tasks[entry[1]].waits
            if quest.failed then waits = true end
            if quest.ready or not waits and not tooHard(quest.level, quest.group > 1, guide.strict) and not Engine.Held(quest.id) then count = count + 1 end
        end
    end
    return count
end

-- A chapter for late starters comes before all others as soon as it opens.
local function lateChapter(map)
    for _, guide in ipairs(G.Guides) do if guide.join and guide.map == (map or guide.map) and suits(guide) and openSteps(guide) >= 4 then return guide end end
end

-- The chapter that most of the quest log in this zone belongs to, from three quests on. Skipped steps of
-- earlier chapters wait until that work is done.
local function busyHere(now)
    local count, best = {}, 0
    for id in pairs(Tracker.log) do
        local quest = Data.quests[id]
        if quest and quest.map == State.map then
            for _, guide in ipairs(G.Guides) do
                if guide.strict and guide.chapter <= now and suits(guide) and guideIndex(guide)["turnin:" .. id] then count[guide.chapter] = (count[guide.chapter] or 0) + 1 end
            end
        end
    end
    for chapter, n in pairs(count) do if n >= 3 and (best == 0 or n > count[best] or n == count[best] and chapter < best) then best = chapter end end
    return best
end

-- The strict chapter whose turn it is: the first with something to do, or waiting for a level (then also returns that level).
-- A chapter is finished to the last step; going back to an earlier one takes at least four.
-- A character who hasn't followed the route yet, or has outgrown it elsewhere, joins at the chapter for their level.
local function strictTurn()
    local now = 0
    for _, guide in ipairs(G.Guides) do if guide.strict and guide.id == G.char.chapter and suits(guide) then now = guide.chapter end end
    if now == 0 and (not G.char.joined or G.char.joinedAt ~= State.level) then
        G.char.joined, G.char.joinedAt = nil, State.level
        for _, guide in ipairs(G.Guides) do
            if guide.strict and suits(guide) and openSteps(guide) >= 4 and (not G.char.joined or (guide.join or guide.minLevel + 5) <= State.level) then G.char.joined = guide.chapter end
        end
    end
    local late = lateChapter()
    if late then return late end
    local busy = busyHere(now)
    for _, guide in ipairs(G.Guides) do
        if guide.strict and guide.chapter >= (G.char.joined or 0) and suits(guide) then
            local open, _, level = openSteps(guide), gate(guide)
            if open >= (guide.chapter < now and 4 or 1) and guide.chapter >= math.min(busy, now) then return guide end
            if level and guide.chapter >= now then return guide, level end
        end
    end
end

-- A zone can have several chapters. The first one with something left to do is used.
function Engine.GuideFor(map)
    local late = lateChapter(map)
    if late then return late end
    for _, guide in ipairs(G.Guides) do
        if guide.map == map and suits(guide) and openSteps(guide) > 0 then
            -- A strict route doesn't jump to a later chapter just because it is in the same zone. A zone picked by hand is.
            local turn = guide.strict and G.char.picked ~= map and strictTurn()
            if turn and turn.chapter < guide.chapter then return turn.map == map and turn or nil end
            -- Chapters from before the player joined are passed over.
            if not turn or guide.chapter >= (G.char.joined or 0) then return guide end
        end
    end
end

-- Steps of strict chapters still to come: errands for them wait until it is their turn.
local function comesLater(turn, key)
    for _, other in ipairs(G.Guides) do
        if other.strict and other.chapter >= turn.chapter and other.races[State.raceID or 0] and guideIndex(other)[key] then return true end
    end
end

-- The next chapter of a longer written route: a route is planned as one journey, so its chapters are played in order.
function Engine.NextChapter()
    local turn, level = strictTurn()
    return not level and turn or nil
end

function guideStepDone(entry)
    local id, kind = entry[1], entry[2]
    if Tracker.IsDone(id) then return true end
    local quest = Tracker.log[id]
    if kind == "accept" then return quest ~= nil end
    return kind == "objective" and quest ~= nil and quest.ready
end

-- False for quests that hang on something Guided can't promise, like a chance item drop.
function reachable(id, depth)
    if Tracker.IsDone(id) or Tracker.log[id] then return true end
    local quest = Data.quests[id]
    if not quest or G.char.unavailable[id] or (depth or 0) > 12 then return false end
    for _, twin in ipairs(quest.exclusive or {}) do if Tracker.IsDone(twin) then return false end end
    if not quest.any then return true end
    for _, before in ipairs(quest.any) do if reachable(before, (depth or 0) + 1) then return true end end
    return false
end

function Engine.Reachable(id) return reachable(id) end

function guideIndex(guide)
    if guide.index then return guide.index end
    guide.index = {}
    for position, entry in ipairs(guide.steps) do guide.index[entry[2] .. ":" .. entry[1]] = position end
    -- A quest whose goal isn't written down still has to be done before its hand-in.
    for position, entry in ipairs(guide.steps) do
        local goal = "objective:" .. entry[1]
        if entry[2] == "turnin" and not guide.index[goal] then guide.index[goal] = position end
    end
    return guide.index
end

------------------------------------------------------------------------------------- choices

local function targetsLeft(quest)
    local open, fraction = {}, 0
    for index, objective in ipairs(quest.objectives) do
        local need = objective.numRequired or 0
        fraction = fraction + (objective.finished and 1 or need > 0 and (objective.numFulfilled or 0) / need or 0)
        if not objective.finished then
            open[#open + 1] = { objective = objective, target = Data.TargetFor(quest.id, objective, index) }
        end
    end
    return open, #quest.objectives > 0 and fraction / #quest.objectives or 0
end

-- Can be done alone, out in the world, at this level.
local function doable(action)
    local place = action.place
    if not (place and place.map) or action.nowhere then return false end
    if action.type == "turnin" then return true end
    return not (action.group and not G.char.prefs.group) and not ((action.dungeon or place.dungeon) and not G.char.prefs.dungeons)
        and not Tracker.abandoned[action.quest] and Selector.LevelFit(action.level) > -30
end

-- Worth offering. From 20 on, a quest that can simply be done always is, however far away.
local function enough(action)
    if action.beyond or action.chance then return false end
    -- A goal without a known place is never suggested, not even a class quest. Pick Quest still has it.
    if action.type == "accept" and action.nowhere and not action.position then return false end
    -- Nobody is sent into a dungeon to hand something in unless they want dungeons.
    if action.type == "turnin" and action.place and action.place.dungeon and not G.char.prefs.dungeons and not State.inDungeon then return false end
    return action.position or action.type == "turnin" or action.score > -25 or State.level >= 20 and doable(action)
end

-- Something in the player's zone that they can really do now, at a level that suits them.
local function worthHere(action)
    local place = action.place
    if not (place and place.map == State.map and place.x and enough(action)) then return false end
    if action.type == "turnin" then return true end
    -- Old quests give half: they fill a gap, but never hold up the route.
    if action.level and action.level > 0 and State.level - action.level > G.API.TrivialRange(State.level) then return false end
    return Selector.LevelFit(action.level) > -30 and not (action.group and not G.char.prefs.group)
        and not ((action.dungeon or place.dungeon) and not G.char.prefs.dungeons)
end

-- Keeps a long written route walkable when the player isn't exactly on it.
local function settle(list, guide)
    if not (guide and guide.chapter) then return end
    local last, first = G.char.reached and G.char.reached[guide.id], nil
    for _, action in ipairs(list) do
        if action.position then
            action.yards = action.place.map == State.map and State.DistanceTo(action.place) or 1e5
            -- Something earlier that only opened now, or finished by itself, waits instead of pulling the player back.
            if last and action.position < last - 6 and action.yards > 500 and not (Engine.step and Engine.step.key == action.key) then
                -- What is left in this zone still comes before what was skipped in another.
                action.score, action.late = action.yards < 1e5 and 141 + action.score / 1000 or action.score - 160, true
            end
            if not first or action.score > first.score then first = action end
        end
    end
    -- Joining part way: work in the log and right here beats walking off to a step far away.
    -- Someone who is following the order simply goes on with it.
    local following = first and last and first.position <= last + 8
    -- Someone in the middle of a zone, with quests for it in the log, finishes it before going back for a zone they skipped.
    if first and not last and first.yards == 1e5 and not (G.char.reached and G.char.reached[guide.id:gsub("%d+$", function(n) return n - 1 end)]) then
        local work, more = 0, 0
        for _, action in ipairs(list) do
            if action.position and action.yards < 1e5 then
                if action.type == "accept" then more = more + 1 else work = work + 1 end
            end
        end
        if work >= 1 and work + more >= 3 then
            for _, action in ipairs(list) do if action.position and action.yards == 1e5 then action.score, action.late = action.score - 160, true end end
        end
    end
    if first and not following and first.yards > 400 then
        for _, action in ipairs(list) do
            if action.position and action.type ~= "accept" and action.yards < 250 then action.score = math.max(action.score, action.type == "turnin" and 299.6 or 299.5) end
        end
    end
end
-- One zone at a time: while there is work here, trips elsewhere wait. A zone the player chose, and
-- errands that are part of a written route, don't wait.
local function finishHereFirst(list, route)
    local busy, waiting, gain = false, {}, {}
    -- One trip for several things beats a trip for each.
    for _, action in ipairs(list) do
        local map = action.place and action.place.map
        if map and map ~= State.map and doable(action) then
            waiting[map] = (waiting[map] or 0) + 1
            gain[map] = (gain[map] or 0) + (Data.XP(action.quest) or 0) * (action.type == "accept" and 0.4 or action.type == "objective" and 0.7 or 1)
        end
    end
    Engine.waiting = waiting
    if State.level >= 20 then
        for _, action in ipairs(list) do
            local n = action.place and not action.position and waiting[action.place.map]
            if n and action.place.map ~= State.map and doable(action) then
                local rate = gain[action.place.map] / ((Selector.TripMinutes(action.place.map) or 8) + n) / (70 + 7.5 * State.level)
                local better = action.score + math.max(-90, math.min(90, 40 * math.log(math.max(rate, 0.05))))
                action.score = math.max(better, math.min(action.score, -25.0 + 1 + better / 1000))
            end
        end
    end
    for _, action in ipairs(list) do -- For two players only what both need keeps them in a zone that isn't the one picked for them.
        if worthHere(action) and (not action.duo or action.duo == "both" or route == State.map) then busy = true break end end
    Engine.dry = not busy
    for _, action in ipairs(list) do
        local map = action.place and action.place.map
        action.later = busy and not action.position and not action.errand and map ~= State.map and (map == nil or map ~= route)
    end
end

-- Quests around the same place are done in one loop, with one trip back to hand them all in.
-- A hand-in right here is simply done, and written routes already have their order.
local function loopFirst(list)
    local nearest, best, waiting = nil, nil, {}
    for _, action in ipairs(list) do
        if action.type == "turnin" and not action.position and worthHere(action) then
            local yards = State.DistanceTo(action.place)
            if yards then
                nearest, best = math.min(nearest or yards, yards), math.max(best or action.score, action.score)
                waiting[#waiting + 1] = action.place
            end
        end
    end
    if not nearest or nearest < 150 then return end
    local function sameTrip(id)
        local back = Data.Finisher(id)
        if not (back and back.x) then return end
        local land, north, west = API.World(back.map, back.x, back.y)
        for _, place in ipairs(waiting) do
            local other, n, w = API.World(place.map, place.x, place.y)
            if land and land == other and (north - n) ^ 2 + (west - w) ^ 2 < 150 ^ 2 then return true end
        end
    end
    local looping
    for _, action in ipairs(list) do
        if action.type == "objective" and not action.position and worthHere(action) and (action.level or 0) - State.level < 3 then
            local yards = State.DistanceTo(action.place)
            if yards and (yards < nearest + 150 or yards < 1000 and sameTrip(action.quest)) then
                action.score, action.loop, looping = math.max(action.score, best + 1 + math.max(0, 2 - yards / 1000)), true, true
            end
        end
    end
    -- A new quest right beside you joins the loop.
    for _, action in ipairs(looping and list or {}) do
        if action.type == "accept" and not action.position and worthHere(action) and (action.level or 0) - State.level < 3 then
            local yards = State.DistanceTo(action.place)
            if yards and yards < 100 then action.score, action.loop = math.max(action.score, best + 4), true end
        end
    end
end

-- Totems, pets, demons, stances and mounts come from class quests, so they are picked up and finished along the written route.
-- In this zone always; elsewhere only for a short trip, and only those up to level 40.
local function mine(action)
    local quest, place = Data.quests[action.quest], action.place
    if action.beyond or action.nowhere or action.group or action.dungeon or not (quest and quest.class and place and place.x) or place.dungeon then return false end
    if action.type ~= "turnin" and (Selector.LevelFit(action.level) <= -30 or Selector.TooFarUp(quest) or not Selector.Suits(action.quest)) then return false end
    -- Whoever skipped one long ago isn't sent back for it; it is still offered when they pass by.
    if action.type == "accept" and State.level > quest.required + 10 then return false end
    if place.map == State.map then return true end
    if quest.required > 40 then return false end
    if State.level < 20 then return (select(2, Travel.Path(State.map or 0, place.map)) or 9) <= 1 end
    return (Selector.TripMinutes(place.map) or 99) <= 4
end

local function rank(list)
    table.sort(list, function(a, b)
        if a.later ~= b.later then return b.later end
        if a.score ~= b.score then return a.score > b.score end
        return a.key < b.key
    end)
end

-- Everything worth doing now, best first.
function Engine.Gather(includeSkipped)
    local shared = not includeSkipped and not Engine.Idle() and G.Duo.Gather()
    if shared then
        Engine.goal, Engine.logFull = nil, Tracker.count >= Tracker.Limit()
        finishHereFirst(shared, G.Duo.zone)
        loopFirst(shared)
        rank(shared)
        for _, action in ipairs(shared) do if enough(action) then return shared end end
        G.Duo.empty = true
    end
    local list, route = {}, G.char.route
    local guide = Engine.GuideFor(route or State.map)
    -- The starter guides only fit where the player stands. Chapters may include errands elsewhere.
    if guide and not guide.chapter and guide.map ~= State.map then guide = nil end
    local order, wall = guide and guideIndex(guide), guide and gate(guide)
    Engine.goal = wall and select(2, gate(guide)) or nil
    local turn, level = guide and guide.strict and guide or nil, nil
    if not guide and G.char.picked ~= (route or State.map) then turn, level = strictTurn() end
    if level then wall, Engine.goal = 0, level end
    local function add(action)
        action.key = action.type .. ":" .. action.quest
        if not includeSkipped and (G.char.skipped[action.key] or action.type ~= "turnin" and Engine.Held(action.quest) or action.type == "accept" and Engine.NotYet(action.quest)) then return end
        action.questName = questName(action.quest)
        Selector.Score(action, route)
        local position = order and order[action.key]
        if position and guide.chapter and action.type ~= "turnin" and tooHard(guide.strict and action.type == "accept" and 0 or action.level, action.group, guide.strict) then position = nil end
        if position and action.type == "accept" and G.char.following ~= action.quest and Engine.forced ~= action.key and scrap(guide, position) then position = nil end
        if wall and position and position >= wall then position, action.beyond = nil, true end
        if turn and not position and not action.beyond and action.place and action.place.map then
            local here = action.place.map == State.map
            local yards = here and State.DistanceTo(action.place)
            if comesLater(turn, action.key) then action.beyond = not (yards and yards < 250)
            -- Waiting for a level: any quest beats hunting, unless it is half a world away.
            elseif wall and not here then action.beyond = (Selector.TripMinutes(action.place.map) or 9) > 12 end
        end
        -- Luck: only a line while you're at the place anyway, unless the player picked it.
        if action.type == "accept" and not includeSkipped and luck(action.quest) and G.char.following ~= action.quest and Engine.forced ~= action.key then
            action.chance, action.score, position = true, -1000, nil
        end
        if position then
            action.guide, action.position = guide, position
            action.score = 300 - position * math.min(1, 150 / #guide.steps)
            local entry = guide.steps[position]
            action.why, action.land, action.note = entry.why, entry.land, entry.note
        -- Whoever was lucky finishes that chain while still in the zone, even if its chapter is over.
        elseif order and not action.chance and action.place and action.place.map == State.map and afterLuck(action.quest) and Selector.LevelFit(action.level) > -30 and not action.group then
            action.score, action.beyond, action.lucky = 299.8, nil, true
        elseif order and mine(action) then action.errand, action.score = true, 299.7
        elseif order and action.place and action.place.map == State.map then
            -- Class quests and rewards close by fit in with the written route.
            local yards = State.DistanceTo(action.place)
            if yards and (action.type == "turnin" and yards < 350 or action.class and action.type == "accept" and yards < 700) then action.score = 298 end
        end
        list[#list + 1] = action
    end
    for id, quest in pairs(Tracker.log) do
        -- The full list keeps a quest marked as done by hand: while the game still has it, it can be handed in.
        if not quest.failed and (includeSkipped or not G.char.manual[id]) then
            if quest.ready then
                add({ type = "turnin", quest = id, level = quest.level, place = Data.Finisher(id) or {} })
            else
                local open, fraction = targetsLeft(quest)
                local best, bestCost
                for _, item in ipairs(open) do
                    local cost = Selector.TravelCost(item.target and item.target.place)
                    if not best or cost < bestCost then best, bestCost = item, cost end
                end
                local target = best and best.target
                local place = target and target.place or API.QuestMarker(id, State.map) or {}
                local task = G.Tasks[id]
                if not (task and task.waits) then add({ type = "objective", quest = id, level = quest.level, target = target, place = place, fraction = fraction,
                    objective = best and best.objective, group = quest.group > 1 or Data.Demands(id).group }) end
            end
        end
    end
    local limit = Tracker.Limit()
    Engine.logFull = Tracker.count >= limit
    if Data.status == "ready" and not Engine.logFull then
        for _, quest in ipairs(Data.list) do
            -- Level first: it is the cheapest check and removes most quests.
            -- A strict route may pick up a hard quest early, for when it comes back stronger.
            if quest.required <= State.level and (guide and guide.strict and order["accept:" .. quest.id]
                or Selector.LevelFit(quest.level) > -60 and (quest.class or not Selector.Outgrown(quest)) and not Selector.TooFarUp(quest)) and Selector.CanAccept(quest) then
                local asks = Data.Demands(quest.id)
                add({ type = "accept", quest = quest.id, level = quest.level, place = quest.start, class = quest.class,
                    group = asks.group, dungeon = asks.dungeon, nowhere = asks.nowhere })
            end
        end
    end
    settle(list, guide)
    finishHereFirst(list, route)
    loopFirst(list)
    rank(list)
    return list
end

local titles = {
    accept = function(s) if s.item then return "Find " .. s.item end return s.place.kind == "object" and ("Find %s"):format(s.place.name or "the quest item") or ("Speak to %s"):format(s.place.name or "the quest giver") end,
    turnin = function(s)
        -- "Return" only when it is the same person who gave the quest.
        local from, who = Data.Starter(s.quest), s.place.name or "the quest giver"
        if from and from.id == s.place.id and from.kind == s.place.kind then return "Return to " .. who end
        return (s.place.kind == "object" and "Go to " or "Speak to ") .. who
    end,
    objective = function(s)
        local t = s.target or {}
        local lead = ({ kill = "Defeat ", loot = "Collect ", gather = "Collect ", buy = "Buy ", use = "Use ", talk = "Speak to " })[t.type]
        return lead and t.name and lead .. t.name or s.questName
    end,
}
local labels = { gear = "Your gear list", spot = "Place you asked for", home = "Hearthstone", accept = "New quest", turnin = "Hand in quest", objective = "Quest goal", idle = "Resting", flight = "Flight point", level = "Level up", tidy = "Quest log full", dead = "Get back on your feet", dungeon = "Dungeon", finished = "Zone finished", data = "One more thing to install", loading = "Getting ready" }

local KILLED = { kill = true, loot = true, gather = true }
local function dress(step)
    step.key = step.key or step.type
    step.title = step.title or titles[step.type](step)
    if step.duo then step.title = G.Duo.Title(step, step.title) end
    step.label = labels[step.type]
    step.place = step.place or {}
    -- Warnings only state what is actually known.
    step.warnings = {}
    if step.type == "accept" or step.type == "objective" then
        local gap = (step.level or 0) > 0 and step.level - State.level or 0
        local enemy = step.type == "objective" and step.target and step.target.type == "kill" and step.place.level or 0
        if step.group then table.insert(step.warnings, "This quest is made for a group. Bring a friend, or try something else first.") end
        if enemy - State.level >= 3 then
            table.insert(step.warnings, ("These enemies are up to %d levels above you, so they will hit hard."):format(enemy - State.level))
        elseif gap >= 3 then
            table.insert(step.warnings, ("This quest is %d levels above you. It may be tough on your own."):format(gap))
        end
    end
    if step.place.dungeon and step.type ~= "turnin" and step.type ~= "dungeon" and step.type ~= "gear" then table.insert(step.warnings, ("This takes place in a dungeon: %s."):format(step.place.dungeon)) end
    if (G.char.deaths[step.key] or 0) >= 3 then
        table.insert(step.warnings, State.level >= TOP and "This spot has been rough. Bring a friend, or choose “Do something else”."
            or "This spot has been rough. It's fine to come back a level later: choose “Do something else”.")
    end
    step.finds = Data.Finds(step.target)
    -- Other things to do close to the same place.
    step.nearby = {}
    if step.place.x then
        local c, n, w = API.World(step.place.map, step.place.x, step.place.y)
        for _, other in ipairs(Engine.options) do
            if #step.nearby < 2 and other.key ~= step.key and other.duo ~= "theirs" and not (other.type == "accept" and G.Tasks[other.quest] and G.Tasks[other.quest].rush) and other.place.x and n and enough(other) and not other.group then
                local c2, n2, w2 = API.World(other.place.map, other.place.x, other.place.y)
                if c2 == c and n2 and (n - n2) ^ 2 + (w - w2) ^ 2 < 120 ^ 2 then
                    step.nearby[#step.nearby + 1] = { title = other.type == "accept" and ("Pick up “%s”"):format(other.questName) or other.type == "turnin" and ("Hand in “%s”"):format(other.questName) or titles[other.type](other), type = other.type, key = other.key, quest = other.quest,
                        person = other.place.kind == "npc" and other.place.name or nil, prey = other.type == "objective" and other.target ~= nil and KILLED[other.target.type] == true, part = G.Journeys.Tag(other.quest, true) }
                end
            end
        end
    end
    -- A quest that takes luck gets a line of its own at the place, and is never a step.
    for _, other in ipairs(step.place.x and Engine.options or {}) do
        if other.chance and other.key ~= step.key and other.place.map == State.map and step.place.map == State.map then
            local c, n, w = API.World(State.map, step.place.x, step.place.y)
            local c2, n2, w2 = API.World(State.map, other.place.x, other.place.y)
            local yards = State.DistanceTo(other.place)
            if n and n2 and c == c2 and (n - n2) ^ 2 + (w - w2) ^ 2 < 400 ^ 2 and yards and yards < 400 then
                step.nearby[#step.nearby + 1] = { title = ("“%s”, only if %s walks his patrol"):format(other.questName, other.place.name or "the quest giver"), type = "accept", quest = other.quest, key = other.key, chance = true, person = other.place.name }
            end
        end
    end
    return step
end

local function deadStep()
    local x, y = API.CorpsePosition(State.map)
    return { type = "dead", ghost = State.ghost, title = State.ghost and "Return to your body" or "Release your spirit",
        place = x and { map = State.map, x = x, y = y, name = "Your body" } or {} }
end

-- The next level that opens quests in this zone, and how many it opens.
local function nextQuestLevel()
    local best, count = nil, 0
    for _, quest in ipairs(Data.byMap[G.char.route or State.map or 0] or {}) do
        if quest.required > State.level and quest.required <= State.level + 3 and not Tracker.IsDone(quest.id) then
            if not best or quest.required < best then best, count = quest.required, 0 end
            if quest.required == best then count = count + 1 end
        end
    end
    return best, count
end

-- A full log blocks every new quest. Names the ones least worth keeping; the player decides and does it.
local function tidyStep()
    local worst = {}
    for i = #Engine.options, 1, -1 do
        local action = Engine.options[i]
        if action.type == "objective" and not enough(action) and #worst < 5 then worst[#worst + 1] = action end
    end
    if #worst == 0 then return end
    return { type = "tidy", title = "Make room in your quest log", drop = worst }
end

Engine.Tidy = tidyStep

-- Stormwind, Orgrimmar, Ironforge, Thunder Bluff, Darnassus and Undercity: nothing to fight, so nowhere to level.
local cities = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
-- New characters are better off gaining a level where they are than trekking somewhere distant.
local function betterToStay(action)
    if State.level >= 10 or cities[State.map] or action.type ~= "accept" or action.position then return end
    local yards = State.DistanceTo(action.place)
    if action.place.map == State.map and not (State.level < 6 and yards and yards > 900) then return end
    local goal, count = nextQuestLevel()
    if goal and goal - State.level <= 2 and count >= 2 then return goal end
end

-- A goal in this zone that is already counting is finished before something new.
local function begun(action)
    if action.place.map ~= State.map then return false end
    for _, objective in ipairs(Tracker.log[action.quest] and Tracker.log[action.quest].objectives or {}) do
        if objective.finished or (objective.numFulfilled or 0) > 0 then return true end
    end
    return action.duo ~= nil and (action.fraction or 0) > 0
end

-- Quests against the clock. One being carried comes before everything else. The game tells about its own timers; the ones it
-- doesn't show are in TaskPlaces.
function Engine.Timed(id)
    if not Tracker.log[id] or Tracker.log[id].failed then return false end
    if G.Tasks[id] and G.Tasks[id].rush then return true end
    local total, gone = API.Call("C_QuestLog.GetTimeAllowed", id)
    return type(total) == "number" and type(gone) == "number" and total > 0 and gone < total
end
local function rushing()
    for _, action in ipairs(Engine.options) do
        if action.type ~= "accept" and Engine.Timed(action.quest) then return action end
    end
end
-- One not taken yet waits while the route still has something to do nearby that isn't on the way to where it goes.
local function tooSoon(action)
    local rush = action.type == "accept" and G.Tasks[action.quest] and G.Tasks[action.quest].rush
    if not (rush and action.position) then return false end
    for _, other in ipairs(Engine.options) do
        if other ~= action and other.position and other.position < action.position + 30 and other.place and other.place.map and other.place.map ~= rush and enough(other) then return true end
    end
    return false
end

-- At level 60 nobody needs a next step. Until the player picks a quest, journey, dungeon trip or route, Guided rests.
function Engine.Rests() return State.level >= 60 and G.settings.rest end
function Engine.Idle()
    local char = G.char
    if not (char and char.setup and Engine.Rests()) or char.paused then return false end
    return not (char.following or char.spot or char.hunt or char.dungeon or char.guiding or char.journey or Engine.forced or Engine.backTo or G.Gear and G.Gear.On()) and true or false
end
local function resting() return { type = "idle", key = "idle", title = "Nothing picked", place = {} } end
function Engine.StopGuiding()
    local char = G.char
    char.following, char.spot, char.hunt, char.dungeon, char.guiding, char.journey = nil, nil, nil, nil, nil, nil
    if char.gear then char.gear.on = false end
    Engine.reviewing = nil
    Engine.Rethink("done for now")
end

local function choose()
    if Engine.Idle() then return resting() end
    if State.dead then return deadStep() end
    if Data.status == "loading" then return { type = "loading", title = "Getting to know your character" } end
    -- A place the player asked GuidedAI about, until they say they are done.
    local spot = G.char.spot
    if spot then return { type = "spot", key = "spot", title = spot.name, place = { map = spot.map, x = spot.x, y = spot.y, name = spot.name } } end
    if Engine.forced then
        for _, action in ipairs(Engine.options) do if action.key == Engine.forced then return action end end
        Engine.forced = nil
    end
    -- Back from a place: the same step as before it, for as long as that step is there.
    if Engine.backTo then
        for _, action in ipairs(Engine.options) do if action.key == Engine.backTo then return action end end
        Engine.backTo = nil
    end
    -- A quest picked from the list is followed from start to hand-in.
    local following = G.char.following
    if following then
        if Tracker.IsDone(following) or Tracker.abandoned[following] or G.char.followPickup and Tracker.log[following] then G.char.following = nil end
        for _, action in ipairs(Engine.options) do if action.quest == G.char.following then return action end end
    end
    local rush = rushing()
    if rush then return rush end
    local trip = G.Dungeons.Step()
    if trip then return trip end
    local journey = G.Journeys.Step()
    if journey then return journey end
    local gear = G.Gear and G.Gear.Step()
    if gear then return gear end
    -- The player chose to stay and hunt. That lasts for one level, or until they leave the zone.
    local hunt = G.char.hunt
    if hunt and not State.inDungeon and (hunt.map ~= State.map or State.level >= hunt.goal) then G.char.hunt, hunt = nil, nil end
    if hunt and not State.inDungeon then
        return { type = "level", key = "hunt", hunting = true, title = "Reach level " .. hunt.goal, goal = hunt.goal, place = Data.HuntingSpot() }
    end
    if Engine.Idle() then return resting() end -- what was picked is finished
    -- Two players with one plan: what comes next is decided for both.
    local shared = G.Duo.Leads() and G.Duo.Choose(Engine.options, enough, begun)
    if shared then return shared end
    local top
    for _, action in ipairs(Engine.options) do if enough(action) and not tooSoon(action) then top = action break end end
    local stay = top and not top.errand and betterToStay(top)
    if stay then return { type = "level", title = "Reach level " .. stay, goal = stay, place = Data.HuntingSpot() } end
    if top then
        -- Stay on the current step while it is still sensible, so walking around never changes it.
        local current = Engine.step
        -- A trip picked in this very zone gives way when new work turns up here. One already under way doesn't,
        -- so riding or flying through other zones changes nothing.
        if current and Engine.chosenIn == State.map and top.later == false then
            for _, action in ipairs(Engine.options) do if action.key == current.key and action.later then current = nil break end end
        end
        if current and not Engine.rethink then
            for _, action in ipairs(Engine.options) do
                if action.key == current.key and enough(action) and not tooSoon(action) and not (top.loop and action.type == "turnin" and not action.position) and not (top.lucky and action.place.map ~= State.map) and (action.position or not top.position or begun(action))
                    and (top.score - action.score < 45 or action.type == "objective" and ((action.yards or 999) < 150 or begun(action))) then return action end
            end
        end
        return top
    end
    if Data.status ~= "ready" then return { type = "data", title = "Install QuestieDB" } end
    -- Nothing close is left, so a doable quest already in the log is worth a long trip.
    for _, action in ipairs(Engine.options) do
        if action.type == "objective" and not action.beyond and action.place.x and not action.group and not action.place.dungeon and Selector.LevelFit(action.level) > -30 then return action end
    end
    local tidy = Engine.logFull and tidyStep()
    if tidy then return tidy end
    if Engine.goal then return { type = "level", title = "Reach level " .. Engine.goal, goal = Engine.goal, place = Data.HuntingSpot() } end
    local goal = nextQuestLevel()
    if goal then return { type = "level", title = "Reach level " .. goal, goal = goal, place = Data.HuntingSpot() } end
    return { type = "finished", title = "You're done here for now" }
end

-- A flight point worth learning on the way to the next step. Written routes say when theirs is due;
-- anywhere else it has to be a small detour. Once started it stays, so walking doesn't flip the arrow.
local function flightStop(top)
    if not top.quest or Engine.forced or State.inDungeon or not State.map then return end
    local best, bestCost
    for _, stop in ipairs(Travel.NewStops(State.map, top.guide)) do
        local there = State.DistanceTo(stop)
        if there and not G.char.skipped[stop.key] then
            local cost = there
            if top.place.x and top.place.map == State.map then
                local _, n, w = API.World(stop.map, stop.x, stop.y)
                local _, n2, w2 = API.World(top.place.map, top.place.x, top.place.y)
                cost = there + math.sqrt((n - n2) ^ 2 + (w - w2) ^ 2) - (State.DistanceTo(top.place) or 0)
            end
            local due = cost < (Engine.step and Engine.step.key == stop.key and 1000 or 400)
            if stop.before then
                local position = top.guide and guideIndex(top.guide)[stop.before]
                -- Someone staying with one quest still learns a flight point they are close to.
                if not G.char.following then due = position and top.position and top.position >= position and (top.position < position + 8 or due or there < 1500) or false end
            end
            if due and (not best or cost < bestCost) then best, bestCost = stop, cost end
        end
    end
    if not best then return end
    local who = Data.FlightMaster(best.map, best.x, best.y)
    return { type = "flight", key = best.key, stop = best.stop, title = "Get the flight point", guide = top.guide, position = top.position, note = best.before and top.note,
        place = { map = best.map, x = best.x, y = best.y, name = who or "the flight master", kind = who and "npc" or nil } }
end

-- An inn the route wants as the player's home: a step of its own once they are near it, until the Hearthstone is set there.
local function homeStop(top)
    if not (top.quest and top.guide and top.position and top.guide.homes) or Engine.forced or G.char.following or State.inDungeon then return end
    for _, home in ipairs(top.guide.homes) do
        local key = ("home:%d:%.0f:%.0f"):format(home.map, home.x, home.y)
        local index = guideIndex(top.guide)
        local from = index[home.from]
        local to = home.to and index[home.to] or from and from + 25
        local place = { map = home.map, x = home.x, y = home.y, name = home.name, kind = "npc" }
        if from and top.position >= from and top.position < to and State.map == home.map and (State.DistanceTo(place) or 1e5) < 600
            and not G.char.learned[key] and not G.char.skipped[key] and not Travel.IsHome(home.town) then
            return { type = "home", key = key, title = "Set your Hearthstone", town = home.town, guide = top.guide, position = top.position, place = place }
        end
    end
end
-- The player just made this inn their home.
function Engine.HomeSet()
    local step = Engine.step
    if step and step.type == "home" and State.map == step.place.map and (State.DistanceTo(step.place) or 1e5) < 80 then G.char.learned[step.key] = true end
end

-------------------------------------------------------------------------------------- progress

function Engine.RouteInfo()
    if G.char.dungeon then
        local done, total = G.Dungeons.Progress()
        return { map = State.map, zone = State.zone, name = "Dungeon trip: " .. G.char.dungeon.name, done = done, total = total }
    end
    local gear = Engine.step and Engine.step.journey and G.Gear and G.Gear.On()
    if gear then
        local _, have, total = G.Gear.Status()
        return { map = State.map, zone = State.zone, name = gear.name, journey = true, pieces = true, done = have, total = total }
    end
    if Engine.step and Engine.step.journey then
        local journey = G.Journeys.Running()
        if journey then return { map = State.map, zone = State.zone, name = journey.name, journey = true, done = (G.Journeys.Status(journey)), total = journey.total } end
    end
    local partner = G.Duo.Leads()
    if partner then
        local map = G.Duo.zone or State.map
        local done, total = G.Duo.Progress(map)
        return { map = map, zone = API.MapName(map) or State.zone, name = "Together with " .. partner.name, done = done, total = total }
    end
    local map = G.char.route or (Engine.step and Engine.step.guide and Engine.step.guide.map) or State.map
    -- Working in another zone than the chosen one: count the zone the player is really in.
    local step, chosen = Engine.step, nil
    if G.char.route and State.map and map ~= State.map and step and not step.position and step.place and step.place.map == State.map then
        map, chosen = State.map, API.MapName(map)
    end
    local guide = map and not chosen and Engine.GuideFor(map)
    local info = { chosen = chosen, map = map, zone = API.MapName(map) or State.zone, done = 0, total = 0 }
    if guide then
        info.name, info.guide = guide.name, guide
        local step = Engine.step
        for _, part in ipairs(step and step.guide == guide and step.position and guide.parts or {}) do
            if step.position >= part[1] then info.name = part[2] end
        end
        for _, entry in ipairs(guide.steps) do
            if reachable(entry[1]) then
                info.total = info.total + 1
                if guideStepDone(entry) then info.done = info.done + 1 end
            end
        end
        if info.done < info.total then return info end
        info.done, info.total, info.guide = 0, 0, nil
    end
    info.name = info.zone .. " quests"
    local zone = map and Data.byMap[map]
    if zone and Data.status == "ready" then
        for _, quest in ipairs(zone) do
            local swapped = false
            for _, twin in ipairs(quest.exclusive or {}) do if Tracker.IsDone(twin) then swapped = true end end
            if not swapped then
                info.total = info.total + 1
                if Tracker.IsDone(quest.id) then info.done = info.done + 1 end
            end
        end
    end
    return info
end

-- Is there a quest anywhere that only the level limit in force holds back?
local function harder()
    for _, quest in ipairs(Data.list) do
        if quest.required <= State.level and quest.level - State.level == G.char.stretchBy and not G.char.skipped["accept:" .. quest.id]
            and not Tracker.abandoned[quest.id] and not Engine.Held(quest.id) and not Selector.TooFarUp(quest) and Selector.CanAccept(quest) and Selector.Suits(quest.id) then return true end
    end
    for _, quest in pairs(Tracker.log) do
        if not quest.ready and not Engine.Held(quest.id) and quest.level - State.level == G.char.stretchBy and quest.group <= 1 then return true end
    end
    return false
end

-- Suggests another zone only when this one has run out. Never moves the player without asking,
-- unless they picked automatic switching.
local function suggest()
    Engine.suggestion = nil
    if G.Duo.Leads() then return end -- the zone is picked for two
    if Engine.step.type == "idle" or Engine.step.type == "spot" or Engine.step.hunting or Engine.step.trip or Engine.step.journey or Data.status ~= "ready" or State.dead or State.inDungeon or G.settings.switching == "manual" or G.char.following then return end
    local kind = Engine.step.type
    local far = kind == "accept" and not Engine.step.position and Engine.step.place.map ~= (G.char.route or State.map) and not Engine.forced
    -- Between chapters of a written route, the next one is offered straight away.
    local place = Engine.step.place
    -- A lone hand-in far away waits until the route passes by, unless the quest log is filling up.
    local errand = kind == "turnin" and State.level >= 20 and place.map ~= State.map and Tracker.count < Tracker.Limit() - 6
        and (Selector.TripMinutes(place.map) or 9) > 1
    -- Someone who can join a strict route hears about it even before following any chapter.
    if (G.char.chapter or G.char.joined) and not Engine.step.guide and not Engine.forced and (kind ~= "turnin" or errand) then
        local chapter = Engine.NextChapter()
        if not chapter and State.level >= 20 and (kind == "level" or kind == "finished") then
            local by = G.char.stretch == State.level and G.char.stretchBy or 2
            local more
            while not (chapter or more) and by < G.char.prefs.harder do
                by = by + 1
                G.char.stretch, G.char.stretchBy = State.level, by
                chapter, more = by < 5 and Engine.NextChapter() or nil, harder()
            end
            if more and not chapter then return Engine.Queue("stretch") end
            if chapter and chapter.map == (G.char.route or State.map) then Engine.Queue("stretch") end
        end
        -- Whoever follows the route simply goes on with it: an overlooked question left them with single quests all over the world.
        local along = chapter and chapter.strict and G.char.chapter and not G.char.picked
        if chapter and chapter.map ~= (G.char.route or State.map) and (along or not Engine.declined[chapter.map]) then
            local route = Selector.Zone(chapter.map, chapter)
            if route and (along or G.settings.switching == "auto") then Engine.SetRoute(route.map, true) else Engine.suggestion = route end
            return
        end
    end
    if not (kind == "finished" or (kind == "level" and State.level >= 10) or far) then return end
    local here, best = G.char.route or State.map, nil
    for _, route in ipairs(Selector.Routes()) do
        if not route.usable then break end
        if route.map ~= here and route.fresh > 0 and not Engine.declined[route.map] then best = route break end
        -- While something is still offered, the zone in use may simply be the best one. Once it has
        -- run dry it can't be, whatever its score says.
        if far then return end
    end
    if not best then return end
    if G.settings.switching == "auto" then
        Engine.SetRoute(best.map, true)
    else
        Engine.suggestion = best
    end
end

------------------------------------------------------------------------------------- refresh

function Engine.Refresh(reason)
    if not G.char then return end
    if G.char.paused then G.Fire("STEP") return end
    State.Update()
    Data.ForgetStandings()
    Tracker.Update()
    G.Safe("drop rate", G.Stats.Count)
    local before = Engine.step
    scraps, partly = {}, nil
    Engine.BringBack()
    Engine.options = Engine.Gather()
    if #Engine.options == 0 and (next(G.char.skipped) or next(G.char.notYet)) then Engine.onlySkipped = #Engine.Gather(true) > 0 else Engine.onlySkipped = false end
    local step = choose()
    step = dress(step.type ~= "accept" and step.quest and Engine.Timed(step.quest) and step or flightStop(step) or homeStop(step) or step)
    Engine.rethink = false
    if before and before.key ~= step.key and before.quest then
        local quest = Tracker.log[before.quest]
        local finished = Tracker.IsDone(before.quest) or (before.type == "accept" and quest) or (before.type == "objective" and quest and quest.ready)
        if finished and before.duo ~= "theirs" then
            if before.guide and before.guide.chapter and before.position and not before.late and before.key ~= Engine.forced and not G.char.following then
                G.char.reached = G.char.reached or {}
                G.char.reached[before.guide.id] = before.position
            end
            G.char.last = { title = before.title, quest = before.questName, type = before.type }
            table.insert(Engine.history, before)
            if #Engine.history > 30 then table.remove(Engine.history, 1) end
            G.Fire("STEP_DONE", before)
        end
        Engine.reviewing = nil
    end
    if (step.type == "level" or step.type == "finished") and State.level >= 10 and not G.char.prefs.group and Data.status == "ready" then
        step.groupQuests = Selector.GroupQuests()
    end
    -- Remember which chapter the player is on, so an errand in another zone doesn't lose the thread.
    if step.guide and step.guide.chapter then G.char.chapter = step.guide.id end
    if step.guide and step.guide.chapter and not G.char.route then G.char.route = step.guide.map end
    if not before or before.key ~= step.key then Engine.chosenIn = State.map end
    Engine.step, Engine.reason = step, reason
    suggest()
    -- Nothing left here: staying to hunt is offered next to moving on, if there is a spot that suits the level.
    local over = step.type == "finished" or step.type == "level" or Engine.suggestion and Engine.suggestion.map ~= State.map
        or step.quest and step.place.map ~= State.map and State.map == G.char.route
    Engine.hunt = over and Engine.dry and not step.hunting and not step.trip and not step.journey and not State.dead and not State.inDungeon and not G.char.following and State.level >= 10 and State.level < 60
        and not cities[State.map or 0] and Data.HuntingSpot() or nil
    G.Fire("STEP")
end

local queued
function Engine.Queue(reason)
    if queued then return end
    queued = true
    C_Timer.After(0.25, function()
        queued = false
        G.Safe("refresh", Engine.Refresh, reason)
    end)
end
G.On("REFRESH", Engine.Queue)

----------------------------------------------------------------------------- player's own choices

function Engine.Rethink(reason) Engine.rethink, Engine.forced, Engine.backTo = true, nil, nil Engine.Refresh(reason or "you asked") end

-- Quests that can't be started if this one is left out.
function Engine.Blocks(step) return step.quest and step.type ~= "turnin" and Data.followups[step.quest] or 0 end

-- Quests that are only offered now and then are put off, not skipped for good.
function Engine.ComesBack(step) return step.type == "accept" and G.Tasks[step.quest] ~= nil and G.Tasks[step.quest].comes ~= nil end
local AGAIN, NEAR_AGAIN = 600, 400 -- seconds, and yards from the place
local function bringBack()
    -- Skipped because nobody offered it yet: it returns once the quest before it is handed in.
    for id, before in pairs(Data.Needs) do if G.char.skipped["accept:" .. id] and not Tracker.IsDone(before) and not Data.early[id] then G.char.skipped["accept:" .. id] = nil end end
    if not G.char.askedAgain then -- once: skips from before 1.6.6, when Guided sent players there too early
        G.char.askedAgain = true
        for id in pairs(Data.Ranks) do G.char.skipped["accept:" .. id] = nil end
    end
    for id in pairs(Data.Ranks) do if G.char.skipped["accept:" .. id] and Data.RankMissing(id) then G.char.skipped["accept:" .. id] = nil end end
    for id, task in pairs(G.Tasks) do
        local key = task.comes and "accept:" .. id
        local since = key and G.char.skipped[key]
        if since and (type(since) ~= "number" or time() - since >= AGAIN) then
            local quest = Data.status == "ready" and Data.Record(id)
            local yards = quest and quest.start and State.DistanceTo(quest.start)
            if yards and yards <= NEAR_AGAIN then G.char.skipped[key] = nil end
        end
    end
end
Engine.BringBack = bringBack

function Engine.Skip()
    local step = Engine.step
    if step and step.type == "spot" then return Engine.EndSpot() end
    if step and (step.wing or step.later and step.type == "gear") then return G.Gear.Later(step.wing or step.later) end
    if not (step and (step.quest or step.type == "flight" or step.type == "home")) then return end
    if step.duo and G.Duo.Leads() then G.Duo.Skip(step.key) else G.char.skipped[step.key] = Engine.ComesBack(step) and time() or true end
    if step.quest then
        if G.char.following == step.quest then G.char.following = nil end
        table.insert(Engine.history, step)
    end
    Engine.Rethink("skipped")
end
function Engine.Back()
    local position = (Engine.reviewing or #Engine.history + 1) - 1
    if position < 1 then return end
    Engine.reviewing = position
    G.Fire("STEP")
end
function Engine.Forward()
    if not Engine.reviewing then return Engine.Skip() end
    Engine.reviewing = Engine.reviewing < #Engine.history and Engine.reviewing + 1 or nil
    G.Fire("STEP")
end
function Engine.StopReviewing() Engine.reviewing = nil G.Fire("STEP") end
-- What the window shows: normally the live step, or an earlier one when looking back.
function Engine.Shown()
    local old = Engine.reviewing and Engine.history[Engine.reviewing]
    return old or Engine.step, old ~= nil
end
function Engine.Revisit(step)
    G.char.skipped[step.key] = nil
    Engine.reviewing, Engine.forced = nil, step.key
    Engine.Refresh("revisit")
end
-- Leads to a plain place. Whatever Guided was doing goes on afterwards.
function Engine.GoTo(map, x, y, name)
    -- The step to come back to. A second place in a row keeps the first one's.
    local old, step = G.char.spot, Engine.step
    local back, picked = step and step.key, Engine.forced ~= nil
    if old then back, picked = old.back, old.picked end
    G.char.spot = { map = map, x = x, y = y, name = name, back = back, picked = picked }
    Engine.reviewing = nil
    Engine.Rethink("you asked for a place")
end
function Engine.EndSpot()
    local spot = G.char.spot or {}
    G.char.spot, Engine.reviewing = nil, nil
    Engine.rethink, Engine.backTo, Engine.forced = true, spot.back, spot.picked and spot.back or nil
    Engine.Refresh("back from a place")
end
function Engine.Pick(key)
    G.char.following, G.char.spot, Engine.backTo = nil, nil, nil
    Engine.reviewing, Engine.forced = nil, key
    G.char.skipped[key] = nil
    G.char.hard[tonumber(key:match("%d+")) or 0] = nil
    if G.Duo.Leads() then Engine.forced = nil G.Duo.Want(tonumber(key:match("%d+"))) end
    Engine.Refresh("you picked it")
end
-- Stays with this quest until it is handed in, dropped or skipped.
-- pickup: led there by GuidedAI. A quest on the route is only led to until it is picked up; from there the route knows best.
function Engine.Follow(id, pickup)
    if G.char.spot then G.char.spot = nil Engine.Refresh("you picked something else") end
    local step = Engine.step
    local guide = step and step.guide
    local onRoute = pickup and guide and guide.strict and guideIndex(guide)["accept:" .. id] ~= nil
    G.char.followPickup = onRoute and not Tracker.log[id] or nil
    if onRoute and step.quest == id then return Engine.Unfollow() end
    G.char.hunt = nil
    G.char.manual[id], G.char.hard[id] = nil, nil
    for _, kind in ipairs({ "accept", "objective", "turnin" }) do G.char.skipped[kind .. ":" .. id] = nil end
    Engine.reviewing, Engine.forced, Engine.backTo, G.char.following = nil, nil, nil, id
    if G.Duo.Leads() then G.char.following, Engine.rethink = nil, true G.Duo.Want(id) end
    Engine.Refresh("you picked it")
end
-- Whether Guided wants the player to take this quest now: the current step, one listed next to it, one the player follows,
-- part of the journey or dungeon trip under way, or on the written route being followed.
function Engine.Suggests(id)
    local step, key = Engine.step, "accept:" .. tostring(id)
    if not (id and step) or Data.status ~= "ready" or Engine.Idle() then return false end
    if step.key == key or G.char.following == id then return true end
    if G.char.skipped[key] or G.char.unavailable[id] or G.Tasks[id] and G.Tasks[id].rush then return false end
    if G.Dungeons.Wants(id) or G.Journeys.Wants(id) then return true end
    for _, other in ipairs(step.nearby or {}) do if other.key == key then return true end end
    if step.journey or step.trip or G.char.following then return false end
    if G.Duo.Leads() then return G.Duo.Wants(id) end
    local guide = step.guide or Engine.GuideFor(G.char.route or State.map)
    return guide ~= nil and guideIndex(guide)[key] ~= nil
end
function Engine.Hunt()
    G.char.following, G.char.spot, Engine.forced, Engine.reviewing = nil, nil, nil, nil
    G.char.hunt = { map = State.map, goal = State.level + 1 }
    Engine.Rethink("staying to hunt")
end
function Engine.StopHunting() G.char.hunt = nil Engine.Rethink("done hunting") end
function Engine.Unfollow() if G.Duo.wanted then G.Duo.Want(nil) end G.char.following, G.char.spot = nil, nil Engine.Rethink("back to Guided's choice") end

-- Everything the player could pick: their whole quest log, then new quests that start in this zone.
function Engine.Pickable()
    local log, zone = {}, {}
    for _, action in ipairs(Engine.Gather(true)) do
        if action.type ~= "accept" then log[#log + 1] = action
        elseif action.place and action.place.map == State.map then zone[#zone + 1] = action end
    end
    local function nearest(a, b)
        local first, second = State.DistanceTo(a.place) or 1e6, State.DistanceTo(b.place) or 1e6
        if first ~= second then return first < second end
        return a.key < b.key
    end
    table.sort(log, nearest)
    table.sort(zone, nearest)
    return log, zone
end
function Engine.MarkDone(id) G.char.manual[id] = true Engine.Rethink("marked finished") end
function Engine.MarkNotDone(id) G.char.manual[id] = nil Engine.Rethink("marked not finished") end
function Engine.MarkMissing(id)
    if G.char.following == id then G.char.following = nil end
    if Engine.ComesBack({ type = "accept", quest = id }) then G.char.skipped["accept:" .. id] = time() else G.char.unavailable[id] = true end
    Engine.Rethink("quest not there")
end
-- Only someone standing at the spot can tell that a quest isn't there.
function Engine.CanTellMissing(step)
    if not (step and step.place and step.place.x) then return true end
    local yards = step.place.map == State.map and State.DistanceTo(step.place)
    return yards and yards <= 100 or false
end
-- Somebody offers it, so it is there after all.
function Engine.Offered(id)
    if not id then return end
    if G.char.notYet[id] then G.char.notYet[id] = nil Engine.Rethink("offered now") end
    -- Someone does offer it, so what NEEDS says doesn't hold for this player.
    local early = not Data.early[id] and (Data.Needs[id] and not Tracker.IsDone(Data.Needs[id]) or Data.RankMissing(id) ~= nil)
    if early then
        Data.early[id] = true
        if Data.Needs[id] and Data.quests[id] then Data.quests[id].any = nil end
    end
    if not (early or G.char.unavailable[id]) then return end
    G.char.unavailable[id] = nil
    Engine.Rethink("quest is there after all")
end
function Engine.RestoreSkipped()
    G.char.skipped, G.char.unavailable, G.char.hard, G.char.notYet = {}, {}, {}, {}
    G.Duo.Restore()
    Engine.Rethink("skipped steps restored")
end
function Engine.SetRoute(map, quiet)
    -- Picked while playing together: it is for both, and the player's own route stays as it was.
    if not quiet and G.Duo.Leads() then
        G.char.following, G.char.hunt, G.char.journey, G.char.spot = nil, nil, nil, nil
        G.Duo.PickZone(map)
        return Engine.Rethink("route changed")
    end
    if G.char.route ~= map then
        table.insert(G.char.routeHistory, G.char.route or 0)
        if #G.char.routeHistory > 10 then table.remove(G.char.routeHistory, 1) end
    end
    if not quiet then
        G.char.spot = nil
        -- The zone of the next chapter is simply following the route. Any other zone is the player's own choice.
        local turn = strictTurn()
        G.char.picked = turn and turn.map ~= map and map or nil
    end
    G.char.route, Engine.suggestion = map, nil
    if not quiet then G.char.following, G.char.hunt, G.char.journey, G.char.guiding = nil, nil, nil, true end
    if not quiet then Engine.Rethink("route changed") else Engine.rethink = true Engine.Queue("route changed") end
end
function Engine.PreviousRoute()
    local last = table.remove(G.char.routeHistory)
    if not last then return false end
    G.char.route = last ~= 0 and last or nil
    Engine.Rethink("previous route")
    return true
end
function Engine.Decline(map) Engine.declined[map] = true Engine.suggestion = nil G.Fire("STEP") end

-- Re-reads everything from the game. Skipped steps and settings are left alone.
function Engine.FindMyPlace()
    Tracker.LoadHistory()
    Data.ForgetTargets()
    Engine.reviewing, G.char.following = nil, nil
    Engine.Rethink("find my place")
    return Engine.step
end
