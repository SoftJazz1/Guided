-- Long quest chains with one goal: the Onyxia and Molten Core attunements and the tier 0.5 set.
-- Only the last quest of each chain is named here. Everything before it is followed back through the quest facts.
local _, G = ...
local State, Tracker, Data, Selector = G.State, G.Tracker, G.Data, G.Selector
local Journeys = {}
G.Journeys = Journeys

local LIST = {
    { key = "onyxia", name = "Onyxia attunement", goal = "Opens Onyxia's Lair.", ends = { 6502, 6602 } },
    { key = "core", name = "Molten Core attunement", goal = "Opens the way to Molten Core.", ends = { 7848 },
        note = { any = "Molten Core may not be open yet. If Lothos doesn't offer the quest, look again later." } },
    -- One last quest per class and side.
    { key = "tier05", name = "Tier 0.5 set", goal = "Trades your class's dungeon set for its better version, piece by piece.", gear = true,
        ends = { 84195, 84196, 84197, 84198, 84199, 84200, 84201, 84202, 84203, 84204, 84205, 84206, 84207, 84208, 84209, 84210, 97414, 97450 },
        note = { any = "Some steps ask for set pieces, rare drops and gold. Keep your dungeon set until it's asked for." } },
}

----------------------------------------------------------------------------------- the chains

-- Each step is a list of versions of the same quest; any one of them counts. Steps with the same turn can be done side by side.
local function chain(last)
    local steps, now, turn, open = {}, { { last } }, 0, false
    while #now > 0 and #steps < 60 do
        turn = turn + 1
        for i = #now, 1, -1 do table.insert(steps, 1, { ids = now[i], back = turn, open = open }) end
        local quest, before = Data.Record(now[1][1]), {}
        if quest.any then
            local versions = {}
            for _, id in ipairs(quest.any) do if Data.Record(id) then versions[#versions + 1] = id end end
            if #versions == 0 then return end
            before[1] = versions
        end
        for _, id in ipairs(quest.all or {}) do
            if not Data.Record(math.abs(id)) then return end
            before[#before + 1] = { math.abs(id) }
        end
        -- Having this one in the log is enough to open the next.
        open = #before == 0 and quest.startingWith ~= 0 and Data.Record(quest.startingWith) ~= nil
        if open then before[1] = { quest.startingWith } end
        now = before
    end
    return steps
end

local built, tags
local function build()
    built, tags = {}, {}
    for _, entry in ipairs(LIST) do
        for _, last in ipairs(entry.ends) do
            local steps = Data.Record(last) and chain(last)
            if steps then
                local journey = { key = entry.key, name = entry.name, goal = entry.goal, gear = entry.gear, steps = steps, total = #steps,
                    note = entry.note and (entry.note[State.faction] or entry.note.any), level = 0, places = {} }
                local seen = {}
                for index, step in ipairs(steps) do
                    for _, id in ipairs(step.ids) do tags[id] = { journey = journey, index = index } end
                    local quest, asks = Data.Record(step.ids[1]), Data.Demands(step.ids[1])
                    if index == 1 then journey.level = quest.required end
                    journey.group = journey.group or asks.group or asks.dungeon
                    for _, place in ipairs({ quest.start or false, asks.inside or false }) do
                        local name = place and place.dungeon
                        if name and not seen[name] then seen[name] = true journey.places[#journey.places + 1] = name end
                    end
                end
                built[#built + 1] = journey
                break
            end
        end
    end
end
local function ready()
    if Data.status ~= "ready" then return false end
    if not built then build() end
    return true
end
function Journeys.Forget() built = nil if G.Gear then G.Gear.Forget() end end
-- Any quest followed back to its start, for the gear list.
function Journeys.Trace(last)
    local steps = Data.Record(last) and chain(last)
    return steps and { steps = steps, total = #steps }
end

local function passed(journey, step)
    for _, id in ipairs(step.ids) do if Tracker.IsDone(id) then return true end end
    -- Further along already: what came before must be finished, whichever version it was.
    for _, later in ipairs(journey.steps) do
        if later.back < step.back then for _, id in ipairs(later.ids) do if Tracker.IsDone(id) or Tracker.log[id] and not step.open then return true end end end
    end
    return false
end

Journeys.Passed = passed

-- Where a chain stands: how much is done, what comes now, and what is in the way.
function Journeys.Status(journey)
    local done, turn, now = 0, nil, {}
    for _, step in ipairs(journey.steps) do
        if passed(journey, step) then done = done + 1
        elseif not turn or step.back == turn then
            turn = step.back
            local best, why
            for _, id in ipairs(step.ids) do
                if Tracker.log[id] then best, why = { id = id, active = true }, nil break end
                local ok, reason = Selector.CanAccept(Data.Record(id))
                if ok and not best then best = { id = id } elseif not ok then why = why or reason end
            end
            now[#now + 1] = best or { id = step.ids[1], why = why }
            if step.open and best and best.active then turn = step.back - 1 end
        end
    end
    return done, now
end

-- The quests still to do, in order.
function Journeys.Left(journey)
    local out = {}
    for _, step in ipairs(journey.steps) do
        if not passed(journey, step) then
            local pick = step.ids[1]
            for _, id in ipairs(step.ids) do if Tracker.log[id] then pick = id end end
            if not (Tracker.log[pick] and Tracker.log[pick].ready) then out[#out + 1] = pick end
        end
    end
    return out
end

function Journeys.List() return ready() and built or {} end
function Journeys.Running()
    if not (G.char.journey and ready()) then return end
    for _, journey in ipairs(built) do if journey.key == G.char.journey then return journey end end
end

-- What a quest belongs to: "Onyxia attunement, quest 3 of 14".
function Journeys.Tag(id, short)
    local tag = id and ready() and tags[id]
    if not tag then return G.Gear and G.Gear.Tag(id, short) end
    if short then return tag.journey.name end
    return ("%s, quest %d of %d"):format(tag.journey.name, tag.index, tag.journey.total)
end
-- Quests that take set pieces are always handed in by the player.
function Journeys.TakesGear(id)
    local tag = ready() and tags[id]
    return tag and tag.journey.gear and Data.Record(id).class or false
end
function Journeys.Wants(id)
    if G.Gear and G.Gear.Wants(id) then return true end
    local journey, tag = Journeys.Running(), ready() and tags[id]
    return journey ~= nil and tag ~= nil and tag ~= false and tag.journey == journey
end

------------------------------------------------------------------------------------- doing one

function Journeys.Start(journey)
    local _, now = Journeys.Status(journey)
    for _, one in ipairs(now) do G.char.unavailable[one.id] = nil for _, kind in ipairs({ "accept", "objective", "turnin" }) do G.char.skipped[kind .. ":" .. one.id] = nil end end
    G.char.spot = nil
    G.char.journey, G.char.dungeon, G.char.following, G.char.hunt = journey.key, nil, nil, nil
    if G.char.gear then G.char.gear.on = false end
    G.Engine.suggestion = nil
    G.Engine.Rethink("journey")
end
function Journeys.Stop() G.char.journey = nil if G.char.gear then G.char.gear.on = false end G.Engine.Rethink("journey paused") end

local ORDER = { accept = 1, objective = 2, turnin = 3 }
-- What can be done for a chain right now, each as a step of its own.
function Journeys.Actions(journey)
    local _, now = Journeys.Status(journey)
    local out = {}
    for _, one in ipairs(now) do
        local quest, action = Data.Record(one.id), nil
        if one.active then
            for _, option in ipairs(G.Engine.options) do
                if option.quest == one.id then action = {} for key, value in pairs(option) do action[key] = value end end
            end
            -- Escorts and scenes have no place of their own: they begin where the quest did.
            if action and action.type == "objective" and not action.place.map and #Data.Targets(one.id) == 0 and quest.start then action.place = quest.start end
        elseif not one.why and not G.char.skipped["accept:" .. one.id] then
            local asks = Data.Demands(one.id)
            action = { type = "accept", quest = one.id, key = "accept:" .. one.id, questName = quest.name, level = quest.level, place = quest.start, group = asks.group }
            if quest.item then
                local source = Data.ItemSource(quest.item)
                action.item, action.from, action.place = source.name, source.from, source.place or {}
            end
        end
        if action then
            action.guide, action.position, action.later, action.journey = nil, nil, nil, true
            action.place, action.order = action.place or {}, ORDER[action.type]
            out[#out + 1] = action
        end
    end
    return out
end

function Journeys.Step()
    local journey = Journeys.Running()
    if not journey then return end
    if Journeys.Status(journey) == journey.total then
        G.char.journey = nil
        G.Print(journey.name .. ": all quests finished.")
        return
    end
    local best, bestCost
    for _, action in ipairs(Journeys.Actions(journey)) do
        local cost = action.order * 1000 + Selector.TravelCost(action.place)
        if G.Engine.step and G.Engine.step.key == action.key and not G.Engine.rethink then cost = cost - 500 end
        if not best or cost < bestCost then best, bestCost = action, cost end
    end
    return best
end

-- One line in chat the first time a chain can be started.
local told
function Journeys.Announce()
    if not (G.char and G.char.setup) or told == State.level or not ready() then return end
    told = State.level
    for _, journey in ipairs(built) do
        if State.level >= journey.level and not G.char.journeysTold[journey.key] then
            G.char.journeysTold[journey.key] = true
            if G.settings.journeyNews and Journeys.Status(journey) < journey.total then G.Print(("You're high enough for the %s. Click the zone bar, then Journeys."):format(journey.name)) end
        end
    end
end
G.On("STEP", Journeys.Announce)
