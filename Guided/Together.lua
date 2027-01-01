-- "Play together": two players in a group, both with the switch on, get one shared plan. Their copies of Guided tell each
-- other level, class, finished quests and quest log, in hidden group messages. The group leader's copy picks the shared
-- step; the other one shows the same step from its own side. Nothing here touches the player's own route.
local _, G = ...
local API, State, Tracker, Data, Selector, Travel, Engine = G.API, G.State, G.Tracker, G.Data, G.Selector, G.Travel, G.Engine
local Duo = { skipped = {} }
G.Duo = Duo

local PREFIX, VERSION, TOP = "GuidedDuo", "1", 60
local ROOM, BURST, EACH = 230, 8, 1.1 -- letters in a message, how many at once, then seconds between them: the game drops faster ones
local peers, offer = {}, nil
local session = tostring(math.random(100000, 999999))

local function plain(value) if issecretvalue and issecretvalue(value) then return nil end return value end
local function short(name) name = plain(name) return type(name) == "string" and name ~= "" and (name:match("^([^%-]+)") or name) or nil end
local function changed() Duo.stamp = (Duo.stamp or 0) + 1 G.Fire("REFRESH", "playing together") end

------------------------------------------------------------------------------------- who is here

local function grouped() return API.Call("IsInGroup") and not API.Call("IsInRaid") and true or false end
local function unitOf(name)
    for i = 1, 4 do if short(API.Call("UnitName", "party" .. i)) == name then return "party" .. i end end
end
-- The one other player who has this on. Nobody while there are two or more of them: a plan is made for two.
function Duo.Partner()
    if not (G.settings and G.settings.together and grouped()) then return end
    local found
    for name, peer in pairs(peers) do
        local unit = unitOf(name)
        if unit and API.Call("UnitIsConnected", unit) ~= false then
            if found then return nil, "crowd" end
            found, peer.unit = peer, unit
        end
    end
    return found
end
function Duo.On()
    local partner = Duo.Partner()
    return partner ~= nil and partner.ready == true and Data.status == "ready" and State.level < TOP and partner.level < TOP and not State.inDungeon and partner or nil
end
-- On, and with something in it for the two of them right now.
function Duo.Leads() return not Duo.empty and Duo.On() or nil end
local function leading(partner)
    local mine = API.Call("UnitIsGroupLeader", "player")
    if mine or API.Call("UnitIsGroupLeader", partner.unit) then return mine == true end
    return (short(API.Call("UnitName", "player")) or "") < partner.name
end

--------------------------------------------------------------------------------------- messages

-- Lists of quest numbers travel as the steps between them, five bits to a letter: about a letter and a half for each quest.
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, 64 do VALUE[LETTERS:sub(i, i)] = i - 1 end
local function pack(ids, head)
    table.sort(ids)
    local out, text, last = {}, "", 0
    for _, id in ipairs(ids) do
        local function code(n)
            local s = ""
            while n >= 32 do s, n = s .. LETTERS:sub(33 + n % 32, 33 + n % 32), math.floor(n / 32) end
            return s .. LETTERS:sub(n + 1, n + 1)
        end
        -- Every message can be read without the others.
        if #head + #text + 5 > ROOM then out[#out + 1], text, last = head .. text, "", 0 end
        text, last = text .. code(id - last), id
    end
    if text ~= "" then out[#out + 1] = head .. text end
    return out
end
local function unpackIds(text)
    local out, last, n, scale = {}, 0, 0, 1
    for i = 1, #text do
        local v = VALUE[text:sub(i, i)]
        if not v or scale > 2 ^ 20 then return out end
        if v >= 32 then n, scale = n + (v - 32) * scale, scale * 32
        else
            last, n, scale = last + n + v * scale, 0, 1
            if last < 1 or last > 999999 then return out end
            out[#out + 1] = last
        end
    end
    return out
end
Duo.Pack, Duo.Unpack = pack, unpackIds

local queue, allowance, refilled, pumping, tries = {}, BURST, 0, false, 0
local function pump()
    pumping = false
    if #queue == 0 then return end
    if not grouped() then queue = {} return end
    local now, wait = GetTime(), EACH
    allowance, refilled = math.min(BURST, allowance + (now - refilled) / EACH), now
    if API.Call("C_ChatInfo.InChatMessagingLockdown") then wait = 3 else
        while #queue > 0 and allowance >= 1 do
            local answer = API.Call("C_ChatInfo.SendAddonMessage", PREFIX, queue[1], "PARTY")
            allowance = allowance - 1
            -- 0 is sent. Anything else is tried again, a few times.
            if (type(answer) == "number" and answer ~= 0 or answer == false) and tries < 5 then tries, wait, allowance = tries + 1, 3, 0 break end
            tries = 0
            table.remove(queue, 1)
        end
    end
    if #queue > 0 then pumping = true C_Timer.After(wait, function() G.Safe("together", pump) end) end
end
local function send(text)
    if #queue >= 80 then return end
    queue[#queue + 1] = text
    if not pumping then pumping = true C_Timer.After(0, function() G.Safe("together", pump) end) end
end

-- What the partner has been told already. Only what differs from it is sent.
local told
local function logLine(id, quest)
    local goals = {}
    for i, o in ipairs(quest.objectives or {}) do
        if i > 8 then break end
        local need, have = o.numRequired or 0, o.numFulfilled or 0
        goals[i] = ("%d/%d"):format(o.finished and math.max(need, 1) or math.min(have, math.max(need, 1) - 1), math.max(need, 1))
    end
    return ("%d:%s:%s"):format(id, quest.failed and "f" or quest.ready and "r" or "o", table.concat(goals, ","))
end
local function barred(id)
    if Tracker.IsDone(id) then return false end
    local skipped = G.char.skipped
    return (skipped["accept:" .. id] or skipped["objective:" .. id] or skipped["turnin:" .. id] or G.char.unavailable[id] or Tracker.abandoned[id]
        or Engine.Held(id) or Engine.NotYet(id)) and true or false
end
local function barredList()
    local seen = {}
    for key in pairs(G.char.skipped) do local id = tonumber(key:match("^%a+:(%d+)$") or "") if id then seen[id] = true end end
    for _, from in ipairs({ G.char.unavailable, Tracker.abandoned, G.char.hard, G.char.notYet }) do for id in pairs(from) do seen[id] = true end end
    local out = {}
    for id in pairs(seen) do if #out < 300 and barred(id) then out[#out + 1] = id end end
    return out
end
local function full() return Tracker.count >= Tracker.Limit() end
-- The partner's copy doesn't list quests of another class, so those are named.
local function classQuests()
    local out = {}
    for _, quest in ipairs(Data.list) do
        if quest.class and #out < 30 and quest.required <= State.level and State.level <= quest.required + 10 and Selector.CanAccept(quest) and Selector.Suits(quest.id) then out[#out + 1] = quest.id end
    end
    return out
end
local function list(kind, ids)
    local parts = pack(ids, kind .. ";0;")
    if #parts == 0 then parts[1] = kind .. ";1;" else parts[1] = parts[1]:gsub("^(%a);0;", "%1;1;") end
    return parts
end

-- The step the leader's copy picked. Also said after the quests are: it may have been picked before the other one was ready.
local function announce()
    local key = "L;" .. (Duo.key or "-")
    if told and told.done and told.lead ~= key then told.lead = key send(key) end
end

local function sync()
    local partner = Duo.Partner()
    if not (partner and told and Data.status == "ready") then return end
    local all = not told.done
    if all then
        told.done, told.log = {}, {}
        send("B;" .. session)
    end
    local status = ("S;%d;%d;%d;%d;%d"):format(State.level, State.classID or 0, State.raceID or 0, State.map or 0, full() and 1 or 0)
    if status ~= told.status then told.status = status send(status) end
    local fresh, count = {}, 0
    for _, from in ipairs({ Tracker.completed, G.char.manual }) do
        for id in pairs(from) do if not told.done[id] then told.done[id] = true fresh[#fresh + 1] = id end end
    end
    for _, text in ipairs(pack(fresh, "D;")) do send(text) end
    local undone = {}
    for id in pairs(told.done) do if Tracker.IsDone(id) then count = count + 1 else undone[#undone + 1] = id end end
    for _, id in ipairs(undone) do told.done[id] = nil end
    for _, text in ipairs(pack(undone, "U;")) do send(text) end
    local text = "P"
    local function line(more) if #text + #more + 1 > ROOM then send(text) text = "P" end text = text .. ";" .. more end
    for id, quest in pairs(Tracker.log) do
        local now = logLine(id, quest)
        if told.log[id] ~= now then told.log[id] = now line(now) end
    end
    for id in pairs(told.log) do if not Tracker.log[id] then told.log[id] = nil line(id .. ":x:") end end
    if text ~= "P" then send(text) end
    for kind, ids in pairs({ N = barredList(), C = classQuests() }) do
        local parts = list(kind, ids)
        local key = table.concat(parts)
        if told[kind] ~= key then told[kind] = key for _, part in ipairs(parts) do send(part) end end
    end
    if all then send("E;" .. count) end
    if leading(partner) then announce() end
end
local syncing
local function later()
    if syncing or not told then return end
    syncing = true
    C_Timer.After(1, function() syncing = false G.Safe("together", sync) end)
end

-- Both say hello when they meet. Whoever hears one answers, and sends what the other doesn't have yet.
local helloAt
local function greet(kind, peer) send(("%s;%s;%s;%d"):format(kind, VERSION, session, peer and peer.ready and 0 or 1)) end
local function hello()
    if not (G.settings.together and grouped()) or G.Layers.Swapping() then return end
    if helloAt and GetTime() - helloAt < 10 then return end
    helloAt = GetTime()
    greet("H", (Duo.Partner()))
end
-- Nothing came back, or only part of it: ask again a few times.
local function insist(left)
    C_Timer.After(25, function()
        local partner = Duo.Partner()
        if left > 0 and partner and not partner.ready then G.Safe("together", hello) insist(left - 1) end
    end)
end

local function forget(name)
    peers[name] = nil
    if offer == name then offer = nil end
    if not next(peers) then told, queue = nil, {} Duo.key, Duo.wanted, Duo.picked, Duo.zone, Duo.skipped = nil, nil, nil, nil, {} end
end
function Duo.Roster()
    if not G.settings or not (G.settings.together or offer) then return end
    local lost = false
    for name in pairs(peers) do if not grouped() or not unitOf(name) then forget(name) lost = true end end
    if offer and not (grouped() and unitOf(offer)) then offer = nil end
    if grouped() and G.settings.together then
        -- A moment, so a layer swap's short group is over again before anything is said.
        C_Timer.After(5, function() if not next(peers) then G.Safe("together", hello) end end)
    end
    if lost then Engine.rethink = true end
    changed()
end

local number = function(text, least, most) local n = tonumber(text) return n and n >= least and n <= most and math.floor(n) == n and n or nil end
local KEYS = { accept = true, objective = true, turnin = true }
local function validKey(key)
    local kind, id = key:match("^(%a+):(%d+)$")
    return kind and KEYS[kind] and number(id, 1, 999999) and key or nil
end
local hear = {}
function hear.B(peer) peer.ready, peer.done, peer.log, peer.barred, peer.class, peer.count, peer.leads = false, {}, {}, {}, {}, 0, nil end
function hear.S(peer, rest)
    local level, class, race, map, packed = rest:match("^(%d+);(%d+);(%d+);(%d+);([01])$")
    level, class, race, map = number(level, 1, 100), number(class, 0, 50), number(race, 0, 999), number(map, 0, 99999)
    if not (level and class and race and map) then return end
    peer.level, peer.classID, peer.raceID, peer.map, peer.full = level, class, race, map, packed == "1"
end
function hear.D(peer, rest)
    for _, id in ipairs(unpackIds(rest)) do if not peer.done[id] and peer.count < 20000 then peer.done[id], peer.count = true, peer.count + 1 end end
end
function hear.U(peer, rest) for _, id in ipairs(unpackIds(rest)) do if peer.done[id] then peer.done[id], peer.count = nil, peer.count - 1 end end end
function hear.P(peer, rest)
    local n = 0
    for _ in pairs(peer.log) do n = n + 1 end
    for id, flag, goals in rest:gmatch("(%d+):(%a):([%d/,]*)") do
        id = number(id, 1, 999999)
        if id and flag == "x" then peer.log[id] = nil
        elseif id and (peer.log[id] or n < 60) then
            local quest = { id = id, ready = flag == "r", failed = flag == "f", objectives = {} }
            for have, need in goals:gmatch("(%d+)/(%d+)") do
                have, need = number(have, 0, 99999), number(need, 1, 99999)
                if have and need and #quest.objectives < 8 then table.insert(quest.objectives, { numFulfilled = have, numRequired = need, finished = have >= need }) end
            end
            if not peer.log[id] then n = n + 1 end
            peer.log[id] = quest
        end
    end
end
local function named(field)
    return function(peer, rest)
        local first, ids = rest:match("^([01]);(.*)$")
        if not first then return end
        if first == "1" then peer[field] = {} end
        for _, id in ipairs(unpackIds(ids)) do peer[field][id] = true end
    end
end
hear.N, hear.C = named("barred"), named("class")
function hear.E(peer, rest)
    local count = number(rest, 0, 99999)
    if not count then return end
    peer.ready = peer.classID ~= nil and count == peer.count
    if not peer.ready then helloAt = nil hello() end -- something got lost on the way
    if peer.ready then Engine.rethink = true if not peer.greeted then peer.greeted = true G.Print(("You're playing together with %s."):format(peer.name)) end end
end
function hear.L(peer, rest) peer.leads = validKey(rest) end
function hear.W(_, rest) Duo.wanted = number(rest, 1, 999999) Engine.rethink = true end
function hear.Z(_, rest) Duo.picked = number(rest, 1, 99999) Duo.zone, Engine.rethink = nil, true end
function hear.K(_, rest)
    if rest == "*" then Duo.skipped = {} elseif validKey(rest) then Duo.skipped[rest] = true if Duo.wanted and rest:match("%d+$") == tostring(Duo.wanted) then Duo.wanted = nil end end
    Engine.rethink = true
end

function Duo.Heard(prefix, text, channel, sender)
    prefix, text, channel = plain(prefix), plain(text), plain(channel)
    if prefix ~= PREFIX or channel ~= "PARTY" or type(text) ~= "string" then return end
    local name = short(sender)
    if not name or not unitOf(name) then return end
    local kind, rest = text:match("^(%a);?(.*)$")
    if kind == "H" or kind == "A" then
        local version, theirs, wants = rest:match("^(%d+);(%d+);([01])$")
        if not version then return end
        if not G.settings.together then
            -- Somebody would like to. Nothing is sent back until this player says yes.
            if kind == "H" and offer ~= name and not Duo.refused then offer = name changed() end
            return
        end
        if version ~= VERSION then
            if not Duo.warned then Duo.warned = true G.Print(("%s has another version of Guided. Update both to play together."):format(name)) end
            return
        end
        local peer = peers[name]
        if not peer or peer.session ~= theirs then
            peer = { name = name, session = theirs, ready = false, done = {}, log = {}, barred = {}, class = {}, count = 0, level = 1 }
            peers[name] = peer
            insist(4)
        end
        if kind == "H" then greet("A", peer) end
        -- Two hellos at once bring an answer as well: by then everything is already on its way.
        if wants == "1" and (kind == "H" or not (told and told.done)) then told = {} later() else told = told or {} end
        return changed()
    end
    local peer = peers[name]
    if not (peer and G.settings.together) then return end
    if kind == "X" then forget(name) Engine.rethink = true return changed() end
    if not hear[kind] then return end
    G.Safe("together " .. kind, hear[kind], peer, rest)
    if peer.ready then changed() end
end

-- The switch was just flipped.
function Duo.Switched()
    offer, helloAt = nil, nil
    if G.settings.together then hello() else
        if next(peers) and grouped() then API.Call("C_ChatInfo.SendAddonMessage", PREFIX, "X", "PARTY") end
        for name in pairs(peers) do forget(name) end
    end
    Engine.Rethink("playing together")
end
function Duo.Accept() G.settings.together = true Duo.Switched() end
function Duo.Refuse() Duo.refused, offer = true, nil G.Fire("STEP") end
function Duo.Offer() return not (G.settings.together) and grouped() and offer or nil end

function Duo.Start()
    API.Call("C_ChatInfo.RegisterAddonMessagePrefix", PREFIX)
    C_Timer.After(8, function() G.Safe("together", hello) end)
end

----------------------------------------------------------------------------------- where each is

-- Runs the normal rules with the partner's level and quests in place of the player's own.
local stand = { manual = {}, unavailable = {}, skipped = {}, hard = {}, notYet = {} }
local function as(partner, fn, ...)
    local level, log, count, completed, abandoned, char = State.level, Tracker.log, Tracker.count, Tracker.completed, Tracker.abandoned, G.char
    stand.prefs = char.prefs
    State.level, Tracker.log, Tracker.completed, Tracker.abandoned, G.char = partner.level, partner.log, partner.done, {}, stand
    local ok, a, b, c = pcall(fn, ...)
    State.level, Tracker.log, Tracker.count, Tracker.completed, Tracker.abandoned, G.char = level, log, count, completed, abandoned, char
    if not ok then error(a, 0) end
    return a, b, c
end

local function suits(quest)
    return quest.required <= State.level and Selector.LevelFit(quest.level) > -60 and not Selector.TooFarUp(quest)
end
-- accept, open, ready, done or out. Out also gives the quest that is missing first, accept whether it is an easy one by now.
local function stageFor(quest, id, isBarred, noRoom)
    local active = Tracker.log[id]
    if Tracker.IsDone(id) then return "done" end
    if isBarred then return "out" end
    if active then return active.failed and "out" or active.ready and "ready" or "open" end
    if not quest or noRoom then return "out" end
    if not suits(quest) then return "out" end
    local ok, _, need = Selector.CanAccept(quest)
    if ok then return "accept", nil, not quest.class and Selector.Outgrown(quest) end
    return "out", need
end
local function mine(id, quest) return stageFor(quest, id, Duo.wanted ~= id and barred(id), full()) end
local function theirs(partner, id, quest)
    if partner.class[id] and not partner.log[id] and not partner.done[id] then return "accept" end
    if quest and not Data.Allows(id, partner.raceID, partner.classID) then quest = nil end
    return as(partner, stageFor, quest, id, partner.barred[id], partner.full)
end

------------------------------------------------------------------------------------- shared steps

local STAGE = { accept = "accept", objective = "open", turnin = "ready" }
-- Two players manage an elite quest that isn't above either of them.
local function forTwo(partner, level) return (level or 0) <= math.min(State.level, partner.level) end

local function goalOf(id, log, both)
    local best, cost
    local named = Tracker.log[id]
    for i, o in ipairs(log and log.objectives or {}) do
        if not o.finished then
            local words = named and named.objectives[i] or { text = "", numRequired = o.numRequired, numFulfilled = o.numFulfilled }
            local target = Data.TargetFor(id, words, i)
            local c = Selector.TravelCost(target and target.place) - (both and both.objectives[i] and not both.objectives[i].finished and 20 or 0)
            if not best or c < cost then best, cost = { target = target, objective = o, index = i }, c end
        end
    end
    return best
end

-- One shared step. a, b: how far the player and the partner are with the quest.
local function build(partner, kind, id, a, b)
    local want = STAGE[kind]
    local role = a == want and b == want and "both" or a == want and "mine" or b == want and "theirs"
    if not role then return end
    local quest, log = Data.quests[id], Tracker.log[id]
    local facts = Data.Get(id)
    local action = { type = kind, quest = id, key = kind .. ":" .. id, duo = role, partner = partner.name, questName = log and log.title or facts and facts.name or "Quest " .. id, level = log and log.level or facts and facts.level or 0, class = quest and quest.class or nil }
    local asks = Data.Demands(id)
    action.group = (asks.group or log and (log.group or 0) > 1) and not forTwo(partner, action.level) or nil
    if kind == "accept" then
        action.place, action.dungeon, action.nowhere = quest and quest.start or Data.Starter(id) or {}, asks.dungeon, asks.nowhere
    elseif kind == "turnin" then
        action.place = Data.Finisher(id) or {}
    else
        local one, other = role ~= "theirs" and log or partner.log[id], role == "both" and partner.log[id] or nil
        local goal = goalOf(id, one, other)
        action.target, action.objective = goal and goal.target, goal and goal.objective
        action.place = goal and goal.target and goal.target.place or log and API.QuestMarker(id, State.map) or {}
        local sum, n = 0, 0
        for _, from in ipairs({ log or false, partner.log[id] or false }) do
            for _, o in ipairs(from and from.objectives or {}) do n, sum = n + 1, sum + (o.finished and 1 or (o.numFulfilled or 0) / math.max(o.numRequired or 1, 1)) end
        end
        action.fraction = n > 0 and sum / n or 0
    end
    return action
end

-- What the shared step adds to the normal score: things both still need come first, then waiting for the other one.
local function worth(kind, a, b, late)
    if a == b then return 20 end
    local other = a == STAGE[kind] and b or a
    if late then return -30 end -- the other one is behind in this chain and catches up first
    if kind == "accept" then return other == "open" and 22 or other == "out" and -30 or -8 end
    if kind == "objective" then return other == "ready" and 15 or other == "accept" and -15 or other == "done" and -5 or -20 end
    return other == "accept" and -10 or 0
end

-- The zone with the most for both, less the way there. What counts is the lower level of the two: an easier zone that suits
-- them wins, unless the other one has finished most of it. It stays until little is left in it.
local function zoneOf(partner, actions)
    local gain, shared, low = {}, {}, math.min(State.level, partner.level)
    local high = State.level >= partner.level and Tracker.completed or partner.done
    local function fits(level)
        local gap = (level or 0) > 0 and level - low or 0
        return gap <= 0 and 1 or gap == 1 and 0.9 or gap == 2 and 0.7 or 0.35
    end
    for _, action in ipairs(actions) do
        local map = action.place and action.place.map
        if map and not action.group and not action.nowhere and not (action.place.dungeon or action.dungeon) then
            local part = action.type == "accept" and 1 or action.type == "objective" and 0.8 or 0.5
            part = part * fits(action.level)
            gain[map] = (gain[map] or 0) + part * (action.duo == "both" and 1 or 0.15)
            if action.duo == "both" then shared[map] = (shared[map] or 0) + part end
        end
    end
    if Duo.picked and (gain[Duo.picked] or 0) >= 0.3 then return Duo.picked end
    if Duo.zone and (shared[Duo.zone] or 0) >= 2 then return Duo.zone end
    local best, most
    for map, n in pairs(gain) do
        local way = 0
        if map ~= State.map then
            local _, hops = Travel.Path(State.map or 0, map)
            local minutes = Selector.TripMinutes(map)
            way = hops and (minutes and minutes / 5 or hops * 2) or 1e3
        end
        local done, total = 0, 0
        for _, quest in ipairs(Data.byMap[map] or {}) do total = total + 1 if high[quest.id] then done = done + 1 end end
        local value = math.min(n, 15) * (1 - 0.5 * done / math.max(total, 1)) - way
        if value > -10 and (not best or value > most or value == most and map < best) then best, most = map, value end
    end
    return best
end

local function luck(id) return G.Tasks[id] and G.Tasks[id].comes ~= nil end

-- Everything the two can do now. Returns nil when there is nothing in it for both, so the player's own route goes on.
function Duo.Gather()
    local partner = Duo.On()
    Duo.empty = nil
    if not partner then return end
    local seen, stages, catch, actions = {}, {}, {}, {}
    local function look(id)
        if seen[id] then return end
        seen[id] = true
        local quest = Data.quests[id]
        local a, needA, easyA = mine(id, quest)
        local b, needB, easyB = theirs(partner, id, quest)
        -- A quest one has outgrown is still done for the other, who it suits. Neither goes back for one alone.
        if easyA and (easyB or b == "out" or b == "done") then a = "out" end
        if easyB and (easyA or a == "out" or a == "done") then b = "out" end
        if (a == "out" or a == "done") and (b == "out" or b == "done") then return end
        stages[id] = { a, b }
        -- One has it, the other is still missing something before it: that comes first.
        local need, check = a == "out" and needA or b == "out" and needB or nil, a == "out" and mine or nil
        for _ = 1, 8 do
            if not need then break end
            local before, stage, more = Data.quests[need], nil, nil
            if check then stage, more = mine(need, before) else stage, more = theirs(partner, need, before) end
            if stage ~= "out" and stage ~= "done" then catch[need], stages[id].late = true, true break end
            need = stage == "out" and more or nil
        end
    end
    for id in pairs(Tracker.log) do look(id) end
    for id in pairs(partner.log) do look(id) end
    for id in pairs(partner.class) do look(id) end
    for _, quest in ipairs(Data.list) do if quest.required <= math.max(State.level, partner.level) then look(quest.id) end end
    local prefs = G.char.prefs
    for id, stage in pairs(stages) do
        local a, b = stage[1], stage[2]
        local kinds = {}
        if a == "accept" or b == "accept" then kinds[1] = "accept" end
        if a == "open" or b == "open" then kinds[#kinds + 1] = "objective" elseif a == "ready" or b == "ready" then kinds[#kinds + 1] = "turnin" end
        for _, kind in ipairs(kinds) do
            local action = not Duo.skipped[kind .. ":" .. id] and build(partner, kind, id, a, b)
            local wanted = Duo.wanted == id
            if action and not wanted then
                if kind == "accept" and (luck(id) or action.nowhere or action.group or action.dungeon and not prefs.dungeons or not (action.place and action.place.x)) then action = nil
                elseif kind == "objective" and G.Tasks[id] and G.Tasks[id].waits then action = nil end
            end
            if action then
                action.bonus = worth(kind, a, b, stage.late) + (catch[id] and 25 or 0)
                action.late, action.catch = stage.late, catch[id]
                actions[#actions + 1] = action
            end
        end
    end
    Duo.zone = zoneOf(partner, actions)
    local both = 0
    for _, action in ipairs(actions) do
        local own = State.level
        -- A step for the partner alone is judged at their level.
        if action.duo == "theirs" then as(partner, Selector.Score, action, Duo.zone) else
            Selector.Score(action, Duo.zone)
            if action.duo == "both" and action.type ~= "turnin" then
                local fit, other = Selector.LevelFit(action.level), as(partner, Selector.LevelFit, action.level)
                action.score = action.score + math.min(0, other - fit)
            end
        end
        assert(State.level == own)
        action.score = action.score + action.bonus
        -- On to the zone picked for both: nothing new elsewhere, and nothing that only one of them needs.
        local away = Duo.zone and action.place and action.place.map ~= Duo.zone and Duo.wanted ~= action.quest
        if away and (action.type == "accept" or action.type == "objective" and action.duo ~= "both") then action.score = action.score - 60 end
        table.insert(action.reasons, 1, { points = action.bonus, why = action.catch and "it lets one of you catch up" or action.duo == "both" and "you both need it" or action.duo == "mine" and "you still need it" or partner.name .. " still needs it" })
        if action.duo == "both" and action.place and action.place.map and not action.group then both = both + 1 end
    end
    Duo.both = both
    return actions, partner
end

-- Picks the shared step. The group leader's copy decides and tells the other one.
function Duo.Choose(actions, good, begun)
    local partner = Duo.On()
    if not partner then return end
    local lead = leading(partner)
    local function find(key) for _, action in ipairs(actions) do if action.key == key then return action end end end
    if not lead and partner.leads and not Duo.skipped[partner.leads] then
        local known = find(partner.leads)
        if not known then
            -- A quest this copy left out, such as one for the partner's class.
            local kind, id = partner.leads:match("^(%a+):(%d+)$")
            id = tonumber(id)
            known = Data.Get(id) and build(partner, kind, id, (mine(id, Data.quests[id])), (theirs(partner, id, Data.quests[id])))
            if known then known.score, known.reasons = 0, {} actions[#actions + 1] = known end
        end
        if known then Duo.key = known.key return known end
    end
    local top
    if Duo.wanted then
        for _, action in ipairs(actions) do if action.quest == Duo.wanted then top = action break end end
        if not top then Duo.wanted = nil end
    end
    if not top then
        for _, action in ipairs(actions) do if good(action) then top = action break end end
        local now = top and Duo.key and not Engine.rethink and find(Duo.key)
        -- Walking around doesn't change the step while it still makes sense.
        if now and now ~= top and good(now) and not (now.later and not top.later) and not (top.loop and now.type == "turnin")
            and (top.score - now.score < 45 or now.type == "objective" and ((State.DistanceTo(now.place) or 999) < 150 or begun(now))) then top = now end
    end
    Duo.key = top and top.key
    if lead then announce() end
    return top
end

------------------------------------------------------------------------------- the player's choices

function Duo.Skip(key)
    Duo.skipped[key] = true
    if Duo.wanted and key:match("%d+$") == tostring(Duo.wanted) then Duo.wanted = nil end
    send("K;" .. key)
end
function Duo.Restore() if next(Duo.skipped) then Duo.skipped = {} if Duo.On() then send("K;*") end end end
-- A quest picked by hand leads both, until both are done with it.
function Duo.Want(id)
    Duo.wanted = id
    for kind in pairs(KEYS) do if id then Duo.skipped[kind .. ":" .. id] = nil end end
    send("W;" .. (id or 0))
end
function Duo.PickZone(map) Duo.picked, Duo.zone = map, nil send("Z;" .. map) end

-- Whether a quest is one both would take now.
function Duo.Wants(id)
    for _, action in ipairs(Engine.options) do if action.quest == id and action.type == "accept" and action.duo ~= "theirs" then return not action.late end end
    return false
end

---------------------------------------------------------------------------------------- the words

function Duo.Title(step, normal)
    if step.duo == "theirs" then
        if step.type == "objective" then return ("Help %s: %s"):format(step.partner, normal) end
        if step.type == "accept" and Duo.CanShare(step) then return ("Share “%s” with %s"):format(step.questName, step.partner) end
        return "Wait for " .. step.partner
    end
    return normal
end
function Duo.CanShare(step)
    return step.type == "accept" and step.duo == "theirs" and Tracker.log[step.quest] ~= nil and API.Call("C_QuestLog.IsPushableQuest", step.quest) == true
end
-- What to do while it is the partner's turn. nil: the normal words fit.
function Duo.Words(step)
    if step.duo ~= "theirs" then return end
    local who = step.place and step.place.name or "the quest giver"
    if Duo.CanShare(step) then return ("Open your quest log, click it and press Share. Or %s gets it from %s."):format(step.partner, who) end
    if step.type == "accept" then return ("%s picks up “%s” from %s."):format(step.partner, step.questName, who) end
    if step.type == "turnin" then return ("%s hands in “%s” to %s."):format(step.partner, step.questName, who) end
end
-- The partner's counts for the step's quest, one line for each goal still open.
function Duo.Counts(step)
    local partner = Duo.On()
    local quest = partner and step.duo and step.type == "objective" and partner.log[step.quest]
    if not quest then return {} end
    local out, own = {}, Tracker.log[step.quest]
    for i, o in ipairs(quest.objectives) do
        -- The player's own log has the goal's words. Without the quest, the name of what it is about has to do.
        local words = own and own.objectives[i] and (own.objectives[i].text or ""):gsub("^%s*%d+/%d+%s*", ""):gsub("%s*:%s*%d+/%d+%s*$", "") or ""
        local target = words == "" and Data.TargetFor(step.quest, { text = "", numRequired = o.numRequired, numFulfilled = o.numFulfilled }, i)
        out[i] = { have = math.min(o.numFulfilled, o.numRequired), need = o.numRequired, done = o.finished, name = words ~= "" and words or target and target.name or step.questName }
    end
    return out
end
-- One line for the window: who you're with, and how it's going.
function Duo.View()
    if not G.settings.together or not grouped() then return end
    local partner, why = Duo.Partner()
    if why == "crowd" then return { title = "Play together", note = "Works for two players so far." } end
    if not partner then
        if API.Call("GetNumGroupMembers") == 2 and not G.Layers.Swapping() then return { title = "Play together", note = "Waiting for the other player to turn it on." } end
        return
    end
    if not partner.ready then return { title = "Together with " .. partner.name, note = "Comparing your quests..." } end
    if State.level >= TOP or partner.level >= TOP or State.inDungeon then return end
    if Duo.empty then return { title = "Together with " .. partner.name, note = "Nothing for you both right now, so this is your own route." } end
    return { title = "Together with " .. partner.name, count = Duo.both or 0, on = true }
end
-- How much of the zone both have finished.
function Duo.Progress(map)
    local partner, done, total = Duo.On(), 0, 0
    for _, quest in ipairs(partner and Data.byMap[map] or {}) do
        if not quest.class and Data.Allows(quest.id, partner.raceID, partner.classID) then
            local swapped = false
            for _, twin in ipairs(quest.exclusive or {}) do swapped = swapped or Tracker.IsDone(twin) or partner.done[twin] end
            if not swapped then total = total + 1 if Tracker.IsDone(quest.id) and partner.done[quest.id] then done = done + 1 end end
        end
    end
    return done, total
end

G.On("STEP", later)
