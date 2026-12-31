-- What GuidedAI may know: a few lines about right now with every question, and a file of quest facts to look things up in.
-- Never the character's name, realm, guild or gold.
local _, G = ...
local State, Tracker, Data, Engine = G.State, G.Tracker, G.Data, G.Engine
local Facts = {}
G.AIFacts = Facts

-- Shortens at a space or comma, so no word or quest number is cut in half.
local function short(text, room)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if #text <= room then return text end
    return (text:sub(1, room + 1):match("^(.*)[%s,]") or "")
end
local function questName(id)
    local quest = Data.Record(id)
    return quest and quest.name or Tracker.log[id] and Tracker.log[id].name or "quest"
end
local function where(place)
    if not place then return "?" end
    local name = place.name or "?"
    if place.dungeon then return name .. ", inside " .. place.dungeon end
    if place.map and place.x then return ("%s, %s %.1f, %.1f"):format(name, G.API.MapName(place.map) or "?", place.x, place.y) end
    return name
end

-- The trip to the current step, as "Help me get there" tells it: every leg with its spot and its warning.
function Facts.Way(step)
    if not (step and step.place and step.place.map and State.map) or step.place.map == State.map then return end
    local legs, sure = G.Travel.Plan(step.place)
    if not sure then return end
    local out = {}
    for i = 1, #legs do
        local leg = legs[i]
        if leg.icon ~= "flag" then
            local spot = leg.place and leg.place.x and (" (%s %.1f, %.1f)"):format(G.API.MapName(leg.place.map) or "?", leg.place.x, leg.place.y) or ""
            out[#out + 1] = leg.title .. spot .. ": " .. (leg.text or "")
        end
    end
    return #out > 0 and short(table.concat(out, " Then: "), 700) or nil
end
-- The zones other sources rarely describe, because they are new in Forever.
local function newZones(told)
    local out = {}
    for _, road in ipairs(G.TravelData.roads) do
        if road.tip and not (told and told:find(road.tip, 1, true)) then
            out[#out + 1] = ("%s from %s%s: %s"):format(G.API.MapName(road[2]) or "?", G.API.MapName(road[1]) or "?", road.x and (" at %.1f, %.1f"):format(road.x, road.y) or "", road.tip)
        end
    end
    return table.concat(out, " ")
end

--------------------------------------------------------------------------------------- right now

-- What a quest in the log pays: the game's own number, or the one from the quest facts.
local function pays(id)
    local xp = G.API.Call("GetQuestLogRewardXP", id)
    if type(xp) ~= "number" or xp <= 0 then xp = Data.XP(id) end
    return xp and math.floor(xp + 0.5) or nil
end
-- How far the next level is, and how much of that is waiting in the log.
function Facts.Experience()
    local have, need = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
    if need <= 0 or State.level >= 60 then return end
    local ready, here, all = { 0, 0 }, { 0, 0 }, { 0, 0 }
    local function add(sum, xp) sum[1], sum[2] = sum[1] + 1, sum[2] + xp end
    for id, quest in pairs(Tracker.log) do
        local xp = not quest.failed and pays(id)
        if xp then
            add(all, xp)
            local who = quest.ready and Data.Finisher(id)
            if quest.ready then add(ready, xp) end
            if who and who.map == State.map then add(here, xp) end
        end
    end
    return ("Experience: %d of %d, so %d left to level %d. Ready to hand in: %d quests for %d XP, of which %d in this zone for %d XP. All %d quests in the log with a known reward: %d XP"):format(
        have, need, need - have, State.level + 1, ready[1], ready[2], here[1], here[2], all[1], all[2])
end

-- What the character wears, straight from the game: slot number, the slot's name, and whether players enchant it.
local WORN = { { 1, "head" }, { 2, "neck" }, { 3, "shoulders" }, { 15, "back", true }, { 5, "chest", true }, { 9, "wrists", true }, { 10, "hands", true }, { 6, "waist" }, { 7, "legs" }, { 8, "feet", true },
    { 11, "ring 1" }, { 12, "ring 2" }, { 13, "trinket 1" }, { 14, "trinket 2" }, { 16, "main hand", true }, { 17, "off hand", true }, { 18, "ranged" } }
-- The common weapon enchants by the number in the item link. Any other one is just called enchanted.
local ENCHANTS = { [803] = "Fiery Weapon", [1894] = "Icy Chill", [1897] = "Superior Striking", [1898] = "Lifestealing", [1899] = "Unholy Weapon", [1900] = "Crusader", [2504] = "Spell Power", [2505] = "Healing Power",
    [2564] = "Agility", [2567] = "Mighty Spirit", [2568] = "Mighty Intellect", [2646] = "2H Agility", [7940] = "Grand Crusader", [7942] = "Grand Sorcerer" }
function Facts.Worn()
    local list, empty, bare, saved = {}, {}, {}, {}
    for _, slot in ipairs(WORN) do
        local link = G.API.Call("GetInventoryItemLink", "player", slot[1])
        if issecretvalue and issecretvalue(link) then link = nil end
        local id, enchant, name
        if type(link) == "string" then
            id, enchant = link:match("item:(%d+):(%d*)")
            name = link:match("%[(.-)%]")
        end
        if id and name and name ~= "" then
            enchant = tonumber(enchant) or 0
            list[#list + 1] = ("%s (%s%s)"):format(name, slot[2], enchant > 0 and ", " .. (ENCHANTS[enchant] or "enchanted") or "")
            if slot[3] and enchant == 0 and (slot[1] ~= 17 or (select(6, G.API.Call("C_Item.GetItemInfoInstant", tonumber(id)))) == 2) then bare[#bare + 1] = slot[2] end
            saved[slot[2]] = { tonumber(id), name, enchant }
        else empty[#empty + 1] = slot[2] end
    end
    -- Nothing at all means the game hasn't loaded it yet, not a naked character.
    if not list[1] then return end
    if G.char then G.char.worn = saved end
    return "Wearing: " .. table.concat(list, ", ") .. "." .. (bare[1] and " Not enchanted: " .. table.concat(bare, ", ") .. "." or "") .. (empty[1] and " Empty or not read: " .. table.concat(empty, ", ") .. "." or "")
end

-- Everything in one text of at most this many bytes. What doesn't fit goes line by line, the least useful first, and the
-- last line says so: the AI must never take half a list for a whole one.
local ROOM = 2500
local function fit(lines, room)
    local size, gone = 0, {}
    for _, line in ipairs(lines) do size = size + #line.text + 1 end
    while size > room - (gone[1] and 60 + #table.concat(gone, ", ") or 0) do
        local at
        for i, line in ipairs(lines) do if line.rank > 0 and (not at or line.rank >= lines[at].rank) then at = i end end
        if not at then break end
        local line = table.remove(lines, at)
        size = size - #line.text - 1
        gone[#gone + 1] = line.text:match("^([^:]+):") or "?"
    end
    local out = {}
    for i, line in ipairs(lines) do out[i] = line.text end
    if gone[1] then out[#out + 1] = "Left out for lack of room: " .. table.concat(gone, ", ") end
    return short(table.concat(out, "\n"), room)
end

-- The second choices are long, so they come first in line only for a question about gear or a dungeon.
local ABOUT_GEAR = { "gear", "item", "piece", "bis", "upgrade", "drop", "loot", "wear", "slot", "weapon", "sword", "dagger", "trinket", "ring", "neck", "cloak", "chest", "boots", "gloves", "belt",
    "legs", "helm", "shoulder", "bracer", "wrist", "dungeon", "farm", "enchant", "cape", "hands", "feet", "worn", "equip", "lbrs", "ubrs", "brd", "spire", "blackrock", "scholo", "strat", "dire maul", "dme", "dmw", "dmn", "mara", "blackmaw", "terrace" }
local function aboutGear(question)
    question = (question or ""):lower()
    for _, word in ipairs(ABOUT_GEAR) do if question:find("%f[%w]" .. word) then return true end end
    return false
end

function Facts.Now(room, question)
    if not (G.char and G.char.setup) then return "" end
    local out, step = {}, Engine.step
    -- 0 always stays. The higher the number, the sooner it goes.
    local ranks = {}
    local function add(rank, text) if text then out[#out + 1] = text ranks[#out] = rank end end
    out[1] = ("Player: level %d %s %s, %s"):format(State.level, UnitRace("player") or "", (UnitClass("player")) or "", State.faction or "")
    out[2] = "Where: " .. (State.zone or G.API.MapName(State.map) or "?") .. (State.inDungeon and " (inside a dungeon)" or State.x and State.y and (" %.1f, %.1f"):format(State.x, State.y) or "")
    add(4, Facts.Experience())
    if step then
        local line = "Guided's current step: " .. (step.title or "") .. ". " .. G.StepText.For(step, "normal"):gsub("%s*\n+%s*", " ")
        if step.quest then line = line .. " (quest " .. step.quest .. ")" end
        if step.place and step.place.x then line = line .. " At " .. where(step.place) .. "." end
        out[#out + 1] = short(line, 420)
        local way = Facts.Way(step)
        add(2, way and "The way there: " .. way)
        local info = Engine.RouteInfo()
        if info.total > 0 and step.type ~= "idle" then out[#out + 1] = ("Guided's route: %s, %d of %d done"):format(info.name, info.done, info.total) end
    end
    local zones = {}
    for _, route in ipairs(Data.status == "ready" and G.Selector.Routes() or {}) do
        if route.usable and #zones < 16 then zones[#zones + 1] = ("%s %d %d-%d"):format(route.name, route.map, route.low, route.high) end
    end
    if zones[1] then add(6, "Routes Guided can switch to (zone, route number, levels): " .. table.concat(zones, ", ")) end
    for _, journey in ipairs(G.Journeys.List()) do
        local done, now = G.Journeys.Status(journey)
        local line = ("%s: %d of %d quests done"):format(journey.name, done, journey.total)
        if State.level < journey.level then line = line .. ", opens at level " .. journey.level
        elseif now[1] then
            local names = {}
            for i = 1, math.min(#now, 3) do
                local one = now[i]
                names[i] = ("%s (%d%s)"):format(questName(one.id), one.id, one.active and ", in log" or one.why and ", " .. one.why or "")
            end
            line = line .. "; next: " .. table.concat(names, "; ")
        end
        add(3, line)
    end
    add(5, "Ways into new zones: " .. newZones(Facts.Way(step)))
    local log = {}
    for id, quest in pairs(Tracker.log) do
        local left = {}
        for _, o in ipairs(quest.objectives or {}) do if not o.finished and (o.numRequired or 0) > 1 then left[#left + 1] = ("%d/%d"):format(o.numFulfilled or 0, o.numRequired) end end
        local xp = State.level < 60 and pays(id)
        log[#log + 1] = ("%s (%d%s%s)"):format(questName(id), id, quest.ready and ", ready to hand in" or #left > 0 and " " .. table.concat(left, " ") or "", xp and (", %d XP"):format(xp) or "")
    end
    table.sort(log)
    local all, shown = #log, table.concat(log, ", ")
    while #shown > 1100 do log[#log] = nil shown = table.concat(log, ", ") end
    add(0, "Quest log: " .. (all == 0 and "empty" or shown) .. (#log < all and (", and %d more that didn't fit"):format(all - #log) or ""))
    add(aboutGear(question) and 0 or 5, Facts.Worn())
    if G.Gear then
        local list, others = G.Gear.Facts(question)
        local asked = aboutGear(question)
        -- A list nobody follows is only worth its room when they ask.
        if G.Gear.On() or asked then add(0, list) add(asked and 2 or 7, others) end
    end
    local lines = {}
    for i, text in ipairs(out) do lines[i] = { text = text, rank = ranks[i] or 0 } end
    return fit(lines, room or ROOM)
end

--------------------------------------------------------------------------------- the quest facts

-- One line per quest, for this character's side and class.
local function questLine(id)
    local quest = Data.Record(id)
    if not quest then return end
    local asks, o = Data.Demands(id), {}
    o[1] = ("%d | %s | quest level %d, needs level %d"):format(id, quest.name, quest.level, quest.required)
    if quest.item then local source = Data.ItemSource(quest.item) o[#o + 1] = "starts from item: " .. (source and source.name or "?") else o[#o + 1] = "start: " .. where(quest.start) end
    o[#o + 1] = "hand in: " .. where(Data.Finisher(id))
    local goals = {}
    for i, target in ipairs(Data.Targets(id)) do
        if i <= 6 then goals[i] = (target.type or "?") .. " " .. (target.name or "?") .. (target.from and #target.from > 0 and " from " .. table.concat(target.from, "/", 1, math.min(3, #target.from)) or "") .. " @ " .. where(target.place) end
    end
    if #goals > 0 then o[#o + 1] = "goals: " .. table.concat(goals, "; ") end
    local text = Data.Instruction(id)
    if text then o[#o + 1] = "text: " .. text end
    if quest.any then o[#o + 1] = "after any of: " .. table.concat(quest.any, ",") end
    if quest.all then
        local list = {}
        for i, before in ipairs(quest.all) do list[i] = math.abs(before) end
        o[#o + 1] = "after all of: " .. table.concat(list, ",")
    end
    if quest.startingWith ~= 0 then o[#o + 1] = "opens once " .. quest.startingWith .. " is in the log" end
    if quest.next ~= 0 then o[#o + 1] = "then: " .. quest.next end
    if asks.dungeon then o[#o + 1] = "DUNGEON " .. (asks.inside and asks.inside.dungeon or "") elseif asks.group then o[#o + 1] = "GROUP" end
    if asks.nowhere then o[#o + 1] = "place not known" end
    if quest.class then o[#o + 1] = "class quest" end
    o[#o + 1] = G.Journeys.Tag(id)
    return (table.concat(o, " | "):gsub("%s+", " "))
end

local function chains(add)
    for _, journey in ipairs(G.Journeys.List()) do
        add(("## %s (code: %s), from level %d, %d quests. %s %s"):format(journey.name, journey.key, journey.level, journey.total, journey.goal, journey.note or ""))
        for i, step in ipairs(journey.steps) do
            local id = step.ids[1]
            local quest, asks = Data.Record(id), Data.Demands(id)
            add(("%d. %s (%d)%s start: %s"):format(i, quest.name, id, asks.dungeon and " [DUNGEON " .. (asks.inside and asks.inside.dungeon or "") .. "]" or asks.group and " [GROUP]" or "", quest.start and where(quest.start) or "from an item"))
        end
    end
end
local VERBS = { accept = "accept", objective = "do", turnin = "hand in" }
local function route(add)
    local race = State.raceID or select(3, UnitRace("player"))
    for _, guide in ipairs(G.Guides) do
        if not guide.races or guide.races[race] then
            add(("## %s, levels %s-%s"):format(guide.name, tostring(guide.minLevel), tostring(guide.maxLevel)))
            for _, step in ipairs(guide.steps) do
                local quest = Data.Record(step[1])
                if quest then add(("%s %s (%d)%s"):format(VERBS[step[2]], quest.name, step[1], step.note and " - " .. step.note or "")) end
            end
        end
    end
end

-- Which character and version a file of facts was written for.
function Facts.Key()
    return table.concat({ C_AddOns.GetAddOnMetadata("Guided", "Version") or "?", C_AddOns.GetAddOnMetadata("QuestieDB", "Version") or "?", State.faction or "?", (select(2, UnitClass("player"))) or "?", "r3" }, " ") -- r3: goes up when the routes or the kinds of facts change
end

-- Written a little per frame, never in a fight. The game saves it with Guided's settings at the next /reload or
-- logout, and the helper picks it up there. AILink forgets it at the next start, so it isn't kept twice.
function Facts.Write()
    if Facts.writing or Data.status ~= "ready" then return end
    Facts.writing = true
    local ids, seen, out, at = {}, {}, { quests = {}, journeys = {}, route = {}, items = {} }, 0
    local function want(id) if not seen[id] then seen[id] = true ids[#ids + 1] = id end end
    for _, quest in ipairs(Data.list) do want(quest.id) end
    for _, quest in ipairs(Data.items) do want(quest.id) end
    for _, journey in ipairs(G.Journeys.List()) do for _, step in ipairs(journey.steps) do for _, id in ipairs(step.ids) do want(id) end end end
    table.sort(ids)
    local things, thing = Data.ItemIds(), 0
    local clock = debugprofilestop or function() return 0 end
    local function work()
        if InCombatLockdown() then return C_Timer.After(2, work) end
        local began, handled = clock(), 0
        while at < #ids and handled < 25 and clock() - began < 3 do
            at, handled = at + 1, handled + 1
            out.quests[#out.quests + 1] = G.Safe("fact " .. ids[at], questLine, ids[at])
        end
        if at < #ids then return C_Timer.After(0, work) end
        -- Where items come from, out of the player's own QuestieDB.
        handled = 0
        while thing < #things and handled < 150 and clock() - began < 3 do
            thing, handled = thing + 1, handled + 1
            out.items[#out.items + 1] = G.Safe("item " .. things[thing], Data.ItemLine, things[thing])
        end
        if thing < #things then return C_Timer.After(0, work) end
        G.Safe("facts", chains, function(line) out.journeys[#out.journeys + 1] = line end)
        G.Safe("facts", route, function(line) out.route[#out.route + 1] = line end)
        out.key = Facts.Key()
        GuidedAIFacts = out
        Data.ForgetTargets()
        Facts.writing, Facts.written = false, out.key
    end
    work()
end
