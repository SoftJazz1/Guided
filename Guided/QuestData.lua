-- Reads quest facts from the separate QuestieDB addon. Guided ships none of that data itself.
local _, G = ...
local API, State = G.API, G.State
local Data = { status = "loading", quests = {}, list = {}, byMap = {}, followups = {} }
G.Data = Data
Data.early = {} -- offered by someone although NEEDS says otherwise

local DB, areaToMap, dungeons, raceMask, xpRows, typicalXP
local loadLua = loadstring or load

function Data.Connect()
    if type(GetLibQuestieDB) ~= "function" then
        Data.status = _G.LibQuestieDB and "outdated" or "missing"
        return false
    end
    DB = GetLibQuestieDB(6, "Guided")
    if not DB then Data.status = "outdated" return false end
    local zones = DB.Support.Get("ZoneDB")
    areaToMap = loadLua(zones.private.areaIdToUiMapId)()
    for area, map in pairs(loadLua(zones.private.areaIdToUiMapIdOverride)()) do areaToMap[area] = map end
    dungeons = {}
    for area, entry in pairs(zones.private.dungeons or {}) do
        dungeons[area] = entry
        for _, other in ipairs(entry[2] or {}) do dungeons[other] = entry end
    end
    raceMask = DB.Enum.raceMaskById[State.raceID or 0]
    Data.db = DB
    -- Experience is a bonus fact: without it Guided simply doesn't compare rewards.
    local ok, support = pcall(DB.Support.Get, "QuestXP")
    xpRows = ok and type(support) == "table" and type(support.db) == "table" and support.db or {}
    typicalXP = nil
    return true
end

-- Quests Questie already knows are not in the game. Only used when Questie is installed.
local function hiddenByQuestie()
    local loader = _G.QuestieLoader
    if not (loader and loader.ImportModule) then return {} end
    local ok, module = pcall(loader.ImportModule, loader, "QuestieCorrections")
    return ok and type(module) == "table" and type(module.hiddenQuests) == "table" and module.hiddenQuests or {}
end

----------------------------------------------------------------------------------------- places

local function entity(kind) return kind == "npc" and DB.Npc or DB.Object end

local function dungeonPlace(area)
    local entry = dungeons[area]
    if not entry then return end
    local door = entry[4] and entry[4][1]
    return { dungeon = entry[1], map = door and areaToMap[door[1]], x = door and door[2], y = door and door[3] }
end

-- The way into a dungeon, or into one part of it.
function Data.Door(area) return dungeonPlace(area) end

-- The dungeon whose entrance is right beside a place, like the mine in front of the Deadmines.
function Data.DungeonBeside(place)
    if not (place and place.map and place.x) then return end
    local best, nearest
    local c, n, w = API.World(place.map, place.x, place.y)
    for area in pairs(n and dungeons or {}) do
        local door = dungeonPlace(area)
        if door.map == place.map and door.x then
            local c2, n2, w2 = API.World(door.map, door.x, door.y)
            local yards = c2 == c and math.sqrt((n - n2) ^ 2 + (w - w2) ^ 2) or 1e5
            if yards < 270 and (not nearest or yards < nearest or yards == nearest and door.dungeon < best.dungeon) then best, nearest = door, yards end
        end
    end
    return best
end

-- The other side's capitals, and Teldrassil, which has only Alliance docks. Nobody is ever sent into one.
local HOSTILE = { Alliance = { [1454] = true, [1456] = true, [1458] = true }, Horde = { [1453] = true, [1455] = true, [1457] = true, [1438] = true } }
local function enemyCity(map) return map ~= nil and HOSTILE[State.faction] ~= nil and HOSTILE[State.faction][map] == true end

-- Picks the most useful spot from every place something appears: close to the player if it is
-- in their zone, otherwise where the most of them stand together.
local BLACKROCK_MOUNTAIN, BLACKROCK_DEPTHS = 10074, 1584
local function choose(spawns, preferMap)
    local best, bestScore
    -- Inside the mountain, spots belong to a map of their own, so the way in is shown.
    if spawns and spawns[BLACKROCK_MOUNTAIN] then
        best = dungeonPlace(BLACKROCK_DEPTHS)
        if best then best.dungeon, best.rough = nil, true return best, 0 end
    end
    for area, points in pairs(spawns or {}) do
        local map = areaToMap[area]
        if map and map ~= 0 and points[1] and not enemyCity(map) then
            if points[1][1] and points[1][1] >= 0 and not dungeons[area] then
                local step = math.max(1, math.floor(#points / 40))
                for i = 1, #points, step do
                    local p, near = points[i], 0
                    for j = 1, #points, step do
                        local q = points[j]
                        if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 < 9 then near = near + 1 end
                    end
                    local place = { map = map, x = p[1], y = p[2], count = #points }
                    local score = math.min(near, 8)
                    if map == preferMap then score = score + 100 end
                    if map == State.map then
                        score = score + 40
                        local yards = State.DistanceTo(place)
                        if yards then score = score - yards / 50 end
                    end
                    if not bestScore or score > bestScore then best, bestScore = place, score end
                end
            elseif not best then
                best, bestScore = dungeonPlace(area), -1000
            end
        elseif not best and dungeons[area] then
            best, bestScore = dungeonPlace(area), -1000
        end
    end
    return best, bestScore
end

function Data.Locate(kind, id, preferMap)
    if not DB then return end
    local source = entity(kind)
    local place = choose(source.spawns(id), preferMap)
    local name = source.name(id)
    if not (place or name) then return end
    place = place or {}
    place.kind, place.id, place.name = kind, id, name
    if kind == "npc" then
        local rank = DB.Npc.rank(id)
        place.elite = rank == 1 or rank == 2 or rank == 3
        place.level = DB.Npc.maxLevel(id)
        place.role = DB.Npc.subName(id)
    end
    return place
end

local function firstPerson(list, preferMap)
    if not list then return end
    local best
    for index, kind in ipairs({ "npc", "object" }) do
        for _, id in ipairs(list[index] or {}) do
            local place = Data.Locate(kind, id, preferMap)
            if place and (not best or (not best.x and place.x)) then best = place end
        end
    end
    return best
end

----------------------------------------------------------------------------------------- quests

local classGroups = { [61] = true, [81] = true, [82] = true, [141] = true, [161] = true, [162] = true, [261] = true, [262] = true, [263] = true }

local function isFriend(npc)
    local side = DB.Npc.friendlyToFaction(npc)
    return side ~= nil and side:find(State.faction == "Horde" and "H" or "A") ~= nil
end

-- Quests that only send the player to someone, and are no longer offered once that person's quest is taken. These are missing
-- from QuestieDB. Fine Feathered Friend leads to Notation, Notation, Notation: seen in game (2026-12-26) and on warcraft.wiki.gg.
local LEADS = { [95766] = 95317 }
-- Quests the game holds back although QuestieDB lists nothing before them, and the quest that has to be handed in first.
local NEEDS = { [91698] = 91697 }
-- Quests that want a standing first: { faction, reaction }, 4 is Neutral. Not in QuestieDB. Seen in game: at Unfriendly the elders,
-- Fennar and Dala of Barkskin Burrow (Hyjal) offer only the quests of its chain. That Neutral opens the rest is a guess.
local BURROW = 2747
Data.Ranks = {}
for _, id in ipairs({ 93828, 93830, 93832, 93833, 93834, 95107, 95108, 96666 }) do Data.Ranks[id] = { BURROW, 4 } end
local RANKS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local RANK_FROM = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
local function rankOf(points) for i = 8, 2, -1 do if points >= RANK_FROM[i] then return i end end return 1 end
-- The player's standing: rank, points, the faction's name. nil when the game doesn't say. Asked once per refresh.
local standings = {}
function Data.ForgetStandings() standings = {} end
function Data.Standing(faction)
    local known = standings[faction]
    if known == nil then
        local info = API.Call("C_Reputation.GetFactionDataByID", faction)
        known = false
        if type(info) == "table" then
            local rank, points, secret = info.reaction, info.currentStanding, issecretvalue or function() return false end
            if not secret(rank) and type(rank) == "number" then known = { rank, not secret(points) and type(points) == "number" and points or nil, info.name } end
        end
        standings[faction] = known
    end
    if known then return known[1], known[2], known[3] end
end
-- The faction a quest earns reputation with, usually that of whoever gives it.
function Data.Earns(id)
    local list = DB and DB.Quest.reputationReward(id)
    return list and list[1] and list[1][1]
end
-- What is missing, in words, or nil when the standing is enough.
function Data.RankMissing(id)
    if Data.early[id] then return end
    local want = Data.Ranks[id]
    if want then
        local now, _, name = Data.Standing(want[1])
        return now and now < want[2] and ("needs %s with %s"):format(RANKS[want[2]], name or "them") or nil
    end
    local quest = Data.quests[id]
    local least, most = quest and quest.minRep, quest and quest.maxRep
    if least then
        local _, points, name = Data.Standing(least[1])
        if not points or points < least[2] then return ("needs %s with %s"):format(RANKS[rankOf(least[2])], name or "a faction you haven't met") end
    end
    if most then
        local _, points, name = Data.Standing(most[1])
        if not points or points >= most[2] then return "your standing with " .. (name or "a faction") .. " is too high" end
    end
end
Data.Needs = NEEDS
-- Quests that start for everyone at the moment one player accepts: escorts, defenses, scenes. Whoever isn't quick misses out.
-- The game marks its older ones ("party accept"). Forever's own quests don't carry the mark, so these are picked by hand.
local TOGETHER, PARTY_ACCEPT = {}, 2
for _, id in ipairs({ 86796, 87491, 88857, 91696, 92646, 93125, 93572, 93585, 93835, 94556, 94927, 94963, 94969, 94992, 95056, 95508,
    96204, 96811, 97331, 98252, 98430, 99053, 99123, 99144, 99435 }) do TOGETHER[id] = true end
function Data.Together(id)
    if TOGETHER[id] then return true end
    local flags = DB and DB.Quest.Exists(id) and DB.Quest.questFlags(id) or 0
    return math.floor(flags / PARTY_ACCEPT) % 2 == 1
end

-- One record per quest this character could ever do.
-- chained: part of a long chain the player follows on purpose, so starts inside a dungeon are fine.
local function build(id, hidden, chained)
    local Q = DB.Quest
    local races, classes = Q.requiredRaces(id), Q.requiredClasses(id)
    if not G.HasMask(races, raceMask) then return end
    if not G.HasMask(classes, State.classMask) then return end
    local special, sort = Q.specialFlags(id) or 0, Q.zoneOrSort(id) or 0
    if special % 2 == 1 or hidden[id] == true then return end
    -- Season of Discovery numbers. The ones nobody has been seen earning experience from in Forever are left out.
    if not chained and id >= 78000 and id < 86000 and next(xpRows) and not xpRows[id] then return end
    local name = Q.name(id)
    if not name or name:find("^%[") or name:find("DEPRECATED") then return end
    local skill, minRep, maxRep = Q.requiredSkill(id), Q.requiredMinRep(id), Q.requiredMaxRep(id)
    if skill or (Q.requiredSpell(id) or 0) ~= 0 or Q.requiredRanks(id) then return end
    -- Negative groups are holidays, professions and events. Only the class groups are kept.
    if sort < 0 and not classGroups[-sort] then return end
    local starts = Q.startedBy(id)
    local start, item = nil, not (starts[1] or starts[2]) and starts[3] and starts[3][1]
    if not item then
        if not (starts[1] or starts[2]) then return end
        start = firstPerson(starts)
        if not (start and start.map and start.x) or start.dungeon and not chained or enemyCity(start.map) then return end
    end
    local factionOK = true
    if start and start.kind == "npc" then
        local side = DB.Npc.friendlyToFaction(start.id)
        factionOK = not side or side:find(State.faction == "Horde" and "H" or "A") ~= nil
    end
    if not factionOK then return end
    if minRep or maxRep then local who = Data.Finisher(id) if not (who and who.x) then return end end
    return {
        id = id, name = name, level = Q.questLevel(id) or 0, required = Q.requiredLevel(id) or 0,
        maxLevel = Q.requiredMaxLevel(id) or 0, class = classes ~= 0, start = start, map = start and start.map, item = item or nil,
        any = NEEDS[id] and not Data.early[id] and { NEEDS[id] } or Q.preQuestSingle(id), all = Q.preQuestGroup(id), exclusive = Q.exclusiveTo(id),
        next = Q.nextQuestInChain(id) or 0, parent = Q.parentQuest(id) or 0,
        leadsTo = LEADS[id] or Q.breadcrumbForQuestId(id) or 0, untilDone = Q.availableUntilCompleted(id) or 0,
        startingWith = Q.availableStartingWith(id) or 0, blockedBy = Q.disabledByQuest(id) or 0,
        area = sort > 0 and sort or nil, minRep = minRep, maxRep = maxRep,
    }
end

-- Any quest this character could do, also the ones left out of normal routes.
local records = {}
function Data.Record(id)
    if Data.quests[id] then return Data.quests[id] end
    if records[id] == nil then records[id] = DB and DB.Quest.Exists(id) and G.Safe("quest " .. id, build, id, {}, true) or false end
    return records[id] or nil
end

-- Experience for handing in a quest at the player's level, or nil when it isn't known.
-- Full value until the player is more than 5 levels above it, then 80%, 60% and 50%, as Questie does for Forever.
function Data.XP(id)
    local row = xpRows and xpRows[id]
    local level, xp = row and row[1], row and row[2]
    if not (level and xp) or level <= 0 or xp <= 0 then return end
    return xp * math.max(5, math.min(10, 20 + 2 * (level - State.level))) / 10
end

-- How a quest's reward compares with the middle quest within two levels of the player. 1 is ordinary.
function Data.Worth(id)
    local xp = Data.XP(id)
    if not xp or Data.status ~= "ready" then return end
    if not typicalXP or typicalXP.level ~= State.level then
        local near = {}
        for _, quest in ipairs(Data.list) do
            local other = math.abs(quest.level - State.level) <= 2 and Data.XP(quest.id)
            if other then near[#near + 1] = other end
        end
        table.sort(near)
        typicalXP = { level = State.level, xp = #near >= 5 and near[math.ceil(#near / 2)] or nil }
    end
    return typicalXP.xp and xp / typicalXP.xp
end

-- What a quest will ask of the player, known before accepting it: a group, a dungeon trip, or
-- something nobody has recorded a place for. True only when there is no easier way to do that goal.
local demands = {}
function Data.Demands(id)
    if demands[id] then return demands[id] end
    local out = {}
    if not (DB and DB.Quest.Exists(id)) then return out end
    local function judge(npcs, objects)
        local known, outside, easy, hostile, inside = false, false, false, false, nil
        local function look(source, list, isNpc)
            for i = 1, math.min(#(list or {}), 30) do
                local rank = isNpc and DB.Npc.rank(list[i])
                local open = false
                for area in pairs(source.spawns(list[i]) or {}) do
                    known = true
                    if dungeons[area] then inside = inside or dungeonPlace(area) end
                    if not dungeons[area] and not enemyCity(areaToMap[area]) then open, outside = true, true end
                    if enemyCity(areaToMap[area]) then hostile = true end
                end
                if open and not (rank == 1 or rank == 2 or rank == 3) then easy = true end
            end
        end
        look(DB.Npc, npcs, true)
        look(DB.Object, objects)
        if not known or hostile and not outside then out.nowhere = true
        elseif not outside then out.dungeon, out.inside = true, out.inside or inside
        elseif not easy then out.group = true end
    end
    local wanted = DB.Quest.objectives(id) or {}
    for _, entry in ipairs(wanted[1] or {}) do if not isFriend(entry[1]) then judge({ entry[1] }) end end
    for _, entry in ipairs(wanted[2] or {}) do judge(nil, { entry[1] }) end
    for _, entry in ipairs(wanted[3] or {}) do
        local vendors = DB.Item.vendors(entry[1])
        if entry[1] ~= DB.Quest.sourceItemId(id) and not (vendors and vendors[1]) then
            judge(DB.Item.npcDrops(entry[1]), DB.Item.objectDrops(entry[1]))
        end
    end
    for _, entry in ipairs(wanted[5] or {}) do judge(entry[1]) end
    if G.Tasks[id] and G.Tasks[id][1] then out.nowhere = nil end
    if G.Tasks[id] and G.Tasks[id].grind then out.nowhere = true end
    -- Some errands end with somebody deep inside a dungeon.
    local last = Data.Finisher(id)
    if last and last.dungeon then out.dungeon, out.inside = true, out.inside or last end
    demands[id] = out
    return out
end

-- The highest level a quest really asks the player to fight: for each goal the weakest of what counts for it.
-- 0 when nothing has to be fought.
local foes = {}
function Data.Enemies(id)
    if foes[id] then return foes[id] end
    local most, wanted = 0, DB and DB.Quest.Exists(id) and DB.Quest.objectives(id) or {}
    local function weakest(npcs)
        local least
        for i = 1, math.min(#(npcs or {}), 30) do
            local level = DB.Npc.minLevel(npcs[i])
            if level and level > 0 and not isFriend(npcs[i]) and (not least or level < least) then least = level end
        end
        most = math.max(most, least or 0)
    end
    for _, entry in ipairs(wanted[1] or {}) do weakest({ entry[1] }) end
    for _, entry in ipairs(wanted[3] or {}) do
        local objects = DB.Item.objectDrops(entry[1])
        if not (objects and objects[1]) then weakest(DB.Item.npcDrops(entry[1])) end
    end
    for _, entry in ipairs(wanted[5] or {}) do weakest(entry[1]) end
    foes[id] = most
    return most
end

-- What the game itself says to do, for goals that are more than defeating or collecting something.
function Data.Instruction(id)
    local lines = DB and DB.Quest.Exists(id) and DB.Quest.objectivesText(id)
    return lines and lines[1] and table.concat(lines, " ") or nil
end

-- Whether another player's race and class may do a quest.
function Data.Allows(id, race, class)
    if not (DB and DB.Quest.Exists(id)) then return false end
    return G.HasMask(DB.Quest.requiredRaces(id), DB.Enum.raceMaskById[race or 0]) and G.HasMask(DB.Quest.requiredClasses(id), State.ClassMask(class))
end

function Data.Get(id)
    if Data.quests[id] then return Data.quests[id] end
    if not (DB and DB.Quest.Exists(id)) then return end
    return { id = id, name = DB.Quest.name(id), level = DB.Quest.questLevel(id), required = DB.Quest.requiredLevel(id) }
end

-- Builds the list a little per frame so logging in never stutters.
function Data.Index(onDone)
    local ids, hidden, position = DB.Quest.GetAllIds(), hiddenByQuestie(), 0
    Data.quests, Data.list, Data.byMap, Data.followups, Data.items = {}, {}, {}, {}, {}
    local clock = debugprofilestop or function() return 0 end
    local function work()
        local began, handled = clock(), 0
        while position < #ids and handled < 60 and clock() - began < 4 do
            position, handled = position + 1, handled + 1
            local quest = G.Safe("quest " .. ids[position], build, ids[position], hidden)
            if quest and quest.item then
                Data.items[#Data.items + 1] = quest
            elseif quest then
                Data.quests[quest.id] = quest
                Data.list[#Data.list + 1] = quest
                Data.byMap[quest.map] = Data.byMap[quest.map] or {}
                table.insert(Data.byMap[quest.map], quest)
                for _, before in ipairs(quest.any or {}) do
                    Data.followups[before] = (Data.followups[before] or 0) + 1
                end
                for _, before in ipairs(quest.all or {}) do
                    before = math.abs(before)
                    Data.followups[before] = (Data.followups[before] or 0) + 1
                end
            end
        end
        Data.progress = position / #ids
        if position < #ids then
            C_Timer.After(0, work)
        else
            Data.status = "ready"
            if onDone then onDone() end
        end
    end
    work()
end

function Data.Finisher(id)
    local who = DB and firstPerson(DB.Quest.finishedBy(id))
    return not (who and who.x) and G.HandIns[id] or who
end
function Data.Starter(id)
    return DB and firstPerson(DB.Quest.startedBy(id))
end

-- Names of what an item comes from, plus the best place to find it.
-- asked: who the quest itself wants dead. When one of them drops it, that is the one to go to.
local function itemTarget(item, preferMap, asked)
    local name, best = DB.Item.name(item), nil
    local sources, near, far, prey, things = {}, {}, {}, {}, {}
    for index, kind in ipairs({ "npc", "object" }) do
        local ids = (index == 1 and DB.Item.npcDrops(item) or DB.Item.objectDrops(item)) or {}
        local own = {}
        for _, id in ipairs(index == 1 and asked and ids or {}) do if asked[id] then own[#own + 1] = id end end
        if #own > 0 then ids = own end
        if kind == "npc" then
            for i = 1, math.min(#ids, 40) do if not isFriend(ids[i]) then prey[#prey + 1] = ids[i] end end
            -- Animals that never attack first count as friendly in the database. When only those drop it, they are the ones to hunt.
            if #prey == 0 then for i = 1, math.min(#ids, 40) do if (DB.Npc.npcFlags(ids[i]) or 0) == 0 then prey[#prey + 1] = ids[i] end end end
        else for i = 1, math.min(#ids, 40) do things[i] = ids[i] end end
        for i = 1, math.min(#ids, 12) do
            local place = Data.Locate(kind, ids[i], preferMap)
            if place and place.name then
                if #sources < 3 then sources[#sources + 1] = place.name end
                if kind == "npc" then
                    local list = place.map == preferMap and near or far
                    list[#list + 1] = place.name
                end
                if place.x and (not best or (place.map == preferMap and best.map ~= preferMap)
                    or (best.dungeon and not place.dungeon and not place.elite)) then best = place end
            end
        end
    end
    if not best then
        local sellers = DB.Item.vendors(item)
        for i = 1, math.min(#(sellers or {}), 60) do
            -- Only sellers this player may talk to, the nearest zone first.
            if isFriend(sellers[i]) then
                local place = Data.Locate("npc", sellers[i], preferMap)
                if place and place.x then
                    local cost = place.map == preferMap and 0 or place.map == State.map and 1 or 2 + (select(2, G.Travel.Path(State.map or 0, place.map)) or 50)
                    if not best or cost < best.cost then best, place.cost = place, cost end
                end
            end
        end
        if best then
            if best then return { type = "buy", name = name, from = { best.name }, place = best, npcs = { best.name } } end
        end
    end
    return { type = best and best.kind == "object" and "gather" or "loot", name = name, from = sources, place = best, npcs = #near > 0 and near or far, prey = prey, things = things }
end

-- Where somebody or something stands in one zone: a list of { x, y }, thinned out when there are very many.
function Data.Spots(kind, id, map)
    local out = {}
    for area, points in pairs(DB and entity(kind).spawns(id) or {}) do
        if areaToMap[area] == map and not dungeons[area] then
            for i = 1, #points, math.max(1, math.floor(#points / 60)) do if points[i][1] >= 0 then out[#out + 1] = points[i] end end
        end
    end
    return out
end
function Data.NpcName(id) return DB and DB.Npc.name(id) end

-- For GuidedAI: every weapon, armor, recipe, potion and material something is known about, and one line on where it comes from.
local KINDS = { [0] = "consumable", [2] = "weapon", [4] = "armor", [7] = "material", [9] = "recipe" }
function Data.ItemIds()
    local out = {}
    for _, id in ipairs(DB and DB.Item.GetAllIds() or {}) do if KINDS[DB.Item.class(id)] then out[#out + 1] = id end end
    table.sort(out)
    return out
end
local function named(source, id, area)
    local name = source.name(id)
    if not name then return end
    local zone = area and area > 0 and (dungeons[area] and dungeons[area][1] or areaToMap[area] and API.MapName(areaToMap[area]))
    return zone and name .. ", " .. zone or name
end
local SIDE = { A = " (Alliance)", H = " (Horde)" }
function Data.ItemLine(id)
    local Item, from = DB.Item, {}
    local name = Item.name(id)
    if not name then return end
    for i, quest in ipairs(Item.questRewards(id) or {}) do
        if i <= 4 and DB.Quest.name(quest) then from[#from + 1] = ("reward of quest %s (%d)"):format(DB.Quest.name(quest), quest) end
    end
    local sellers = Item.vendors(id) or {}
    for i = 1, math.min(3, #sellers) do
        local who = named(DB.Npc, sellers[i], DB.Npc.zoneID(sellers[i]))
        if who then from[#from + 1] = "sold by " .. who .. (SIDE[DB.Npc.friendlyToFaction(sellers[i]) or ""] or "") end
    end
    if #sellers > 3 then from[#from + 1] = ("and %d more vendors"):format(#sellers - 3) end
    -- What a vendor sells has that vendor in its list of droppers too.
    local prey, things = #sellers == 0 and Item.npcDrops(id) or {}, Item.objectDrops(id) or {}
    if #prey > 5 then from[#from + 1] = ("drops from %d kinds of monsters"):format(#prey)
    else
        for _, npc in ipairs(prey) do
            local who = named(DB.Npc, npc, DB.Npc.zoneID(npc))
            if who then from[#from + 1] = "drops from " .. who end
        end
    end
    local once = {}
    for i = 1, math.min(20, #things) do
        local what = DB.Object.name(things[i])
        if what and not once[what] and #from < 6 then once[what] = true from[#from + 1] = "found in " .. what end
    end
    if #from == 0 then return end
    local level = Item.itemLevel(id) or 0
    return ("%s | %s%s%s | %s"):format(name, KINDS[Item.class(id)], level > 0 and ", item level " .. level or "", (Item.requiredLevel(id) or 0) > 1 and ", needs level " .. Item.requiredLevel(id) or "", table.concat(from, "; "))
end
-- What a quest asks for that only shops have: { id, name, sellers this player may talk to }.
function Data.ShopItems(id)
    local out = {}
    for _, entry in ipairs(DB and DB.Quest.Exists(id) and (DB.Quest.objectives(id) or {})[3] or {}) do
        local item, sellers = entry[1], {}
        if item ~= DB.Quest.sourceItemId(id) and #(DB.Item.npcDrops(item) or {}) == 0 and #(DB.Item.objectDrops(item) or {}) == 0 then
            for _, seller in ipairs(DB.Item.vendors(item) or {}) do if isFriend(seller) then sellers[#sellers + 1] = seller end end
        end
        if #sellers > 0 then out[#out + 1] = { id = item, name = DB.Item.name(item), sellers = sellers } end
    end
    return out
end

-- The items a quest wants: { id, name, seller (a shop this player may use), made (nobody drops it and no shop has it) }.
-- only: having them is all it takes, so with full bags the quest can be handed in where it is picked up.
local wants = {}
function Data.Wants(id)
    if wants[id] then return wants[id] end
    local out = { items = {}, only = true }
    if not (DB and DB.Quest.Exists(id)) then return out end
    local goals = DB.Quest.objectives(id) or {}
    for kind, list in pairs(goals) do if kind ~= 3 and type(list) == "table" and #list > 0 then out.only = false end end
    if DB.Quest.triggerEnd(id) then out.only = false end
    local given = DB.Quest.sourceItemId(id)
    for _, entry in ipairs(goals[3] or {}) do
        local item = entry[1]
        if item == given then out.only = false else
            local seller
            for _, one in ipairs(DB.Item.vendors(item) or {}) do if isFriend(one) then seller = DB.Npc.name(one) break end end
            out.items[#out.items + 1] = { id = item, name = DB.Item.name(item) or "?", seller = seller,
                made = not seller and #(DB.Item.npcDrops(item) or {}) == 0 and #(DB.Item.objectDrops(item) or {}) == 0 }
        end
    end
    wants[id] = out
    return out
end

function Data.ItemSource(item) return itemTarget(item, State.map) end

-- Everything a quest asks for, with places. Results are cached per quest and zone.
local cache = {}
function Data.Targets(id, preferMap)
    if not (DB and DB.Quest.Exists(id)) then return {} end
    local key = id .. ":" .. tostring(preferMap) .. ":" .. tostring(State.map)
    -- The nearest spot depends on where the player stands, so quests being worked on are looked up again after a walk.
    local old = cache[key]
    if old then
        local moved = G.Tracker.log[id] and State.north and old.north and (State.north - old.north) ^ 2 + (State.west - old.west) ^ 2 > 120 ^ 2
        if not moved then return old end
    end
    local out, wanted = {}, DB.Quest.objectives(id) or {}
    local function add(target) if target then out[#out + 1] = target end end
    for _, entry in ipairs(wanted[1] or {}) do
        local place = Data.Locate("npc", entry[1], preferMap)
        add(place and { type = isFriend(entry[1]) and "talk" or "kill", name = place.name, text = entry[2], place = place, npcs = { place.name }, prey = not isFriend(entry[1]) and { entry[1] } or nil })
    end
    for _, entry in ipairs(wanted[2] or {}) do
        local place = Data.Locate("object", entry[1], preferMap)
        add(place and { type = "use", name = place.name, text = entry[2], place = place })
    end
    local asked = {}
    for _, entry in ipairs(wanted[1] or {}) do asked[entry[1]] = true end
    for _, entry in ipairs(wanted[5] or {}) do for _, other in ipairs(entry[1]) do asked[other] = true end end
    for _, entry in ipairs(wanted[3] or {}) do add(itemTarget(entry[1], preferMap, asked)) end
    for _, entry in ipairs(wanted[5] or {}) do
        local place = Data.Locate("npc", entry[2] ~= 0 and entry[2] or entry[1][1], preferMap)
            or Data.Locate("npc", entry[1][1], preferMap)
        local names = { place and place.name }
        for _, other in ipairs(entry[1]) do names[#names + 1] = DB.Npc.name(other) end
        add(place and { type = "kill", name = place.name, text = entry[3], place = place, npcs = names, prey = entry[1] })
    end
    local event = DB.Quest.triggerEnd(id)
    if event then add({ type = "visit", name = event[1], text = event[1], place = choose(event[2], preferMap) }) end
    -- Our own spots fill in when the database has no place for any part of the goal.
    local placed = false
    for _, target in ipairs(out) do if target.place and target.place.x then placed = true end end
    if not placed then
        local spots = G.TaskTargets(id)
        if #spots > 0 then out = spots end
    end
    out.north, out.west = State.north, State.west
    cache[key] = out
    return out
end
-- Every spot in one zone where a quest's unfinished goals can be worked on: { x, y, kind, id, name }.
-- An elite only counts when the goal is about that elite.
function Data.Haunts(quest, map)
    local out, used = {}, {}
    if Data.status ~= "ready" or not DB then return out end
    local function add(kind, id, elite)
        if used[kind .. id] or #out >= 300 then return end
        used[kind .. id] = true
        local rank = kind == "npc" and DB.Npc.rank(id)
        if not elite and (rank == 1 or rank == 2 or rank == 3) then return end
        local name = entity(kind).name(id)
        for _, spot in ipairs(Data.Spots(kind, id, map)) do out[#out + 1] = { x = spot[1], y = spot[2], kind = kind, id = id, name = name } end
    end
    for index, objective in ipairs(quest.objectives or {}) do
        local target = not objective.finished and Data.TargetFor(quest.id, objective, index)
        local place, kind = target and target.place, target and target.type
        if place and not place.dungeon and (kind == "kill" or kind == "loot" or kind == "gather" or kind == "use") then
            for _, id in ipairs(target.prey or {}) do add("npc", id, place.elite) end
            for _, id in ipairs(target.things or {}) do add("object", id) end
            if place.id and (kind ~= "use" or place.kind == "object") then add(place.kind, place.id, true) end
        end
    end
    return out
end
-- Where the monsters of a quest's unfinished goals appear in one zone: { { x, y }, ... }.
function Data.PreySpots(id, map)
    local out, seen, used = {}, {}, {}
    local quest = G.Tracker.log[id]
    if Data.status ~= "ready" or not quest or quest.ready or not map then return out end
    for index, objective in ipairs(quest.objectives or {}) do
        local target = not objective.finished and Data.TargetFor(id, objective, index)
        local prey = target and (target.prey or target.type == "kill" and target.place and target.place.kind == "npc" and { target.place.id })
        for _, npc in ipairs(prey or {}) do
            if not used[npc] then
                used[npc] = true
                for _, spot in ipairs(Data.Spots("npc", npc, map)) do
                    -- Several at the same spot need one dot.
                    local key = math.floor(spot[1] * 4) .. ":" .. math.floor(spot[2] * 4)
                    if not seen[key] and #out < 200 then seen[key] = true out[#out + 1] = spot end
                end
            end
        end
    end
    return out
end

-- A good place to gain experience: ordinary hostile monsters just below the player's level,
-- in this zone, where many stand close together. Looked up a little per frame, once per zone and level.
local hunts = {}
function Data.HuntingSpot()
    if Data.status ~= "ready" or not State.map or State.inDungeon then return end
    local map, level = State.map, State.level
    local key = map .. ":" .. level
    if hunts[key] ~= nil then return hunts[key] or nil end
    hunts[key] = false
    local ids, position, best, bestScore = DB.Npc.GetAllIds(), 0, nil, 0
    local clock = debugprofilestop or function() return 0 end
    local function judge(id)
        local high, low = DB.Npc.maxLevel(id), DB.Npc.minLevel(id)
        if not (high and low) or high > level or low < level - 4 or low < 1 then return end
        if DB.Npc.rank(id) ~= 0 or (DB.Npc.npcFlags(id) or 0) ~= 0 or DB.Npc.friendlyToFaction(id) then return end
        local here = {}
        for area, points in pairs(DB.Npc.spawns(id) or {}) do
            if areaToMap[area] == map and not dungeons[area] and points[1] and points[1][1] and points[1][1] >= 0 then here[area] = points end
        end
        if not next(here) then return end
        local place, near = choose(here, map)
        if not place or place.count < 8 then return end
        local score = near + math.min(place.count, 40) / 8 - (level - high) * 2
        if not best or score > bestScore then
            best, bestScore = { map = map, x = place.x, y = place.y, name = DB.Npc.name(id), low = low, high = high, kind = "npc", id = id }, score
        end
    end
    local function work()
        local began, handled = clock(), 0
        while position < #ids and handled < 400 and clock() - began < 3 do
            position, handled = position + 1, handled + 1
            judge(ids[position])
        end
        if position < #ids then return C_Timer.After(0, function() G.Safe("hunting spot", work) end) end
        hunts[key] = best or false
        if best then G.Fire("REFRESH", "hunting spot") end
    end
    C_Timer.After(0, function() G.Safe("hunting spot", work) end)
end

-- Creatures of a zone that aren't on the player's side, with every spot they stand on. Read a little per
-- frame, once per zone. Returns nil until that is finished. Some of them may be peaceful.
local wild, masters, trainers = {}, {}, {}
local function trainerTitle() return (State.class or ""):sub(1, 1) .. (State.class or ""):sub(2):lower() .. " Trainer" end
-- Is there a trainer for the player's class in this town? False too while the zone is still being read.
function Data.TrainerNear()
    Data.Creatures(State.map)
    for _, spot in ipairs(trainers[State.map or 0] or {}) do
        local yards = State.DistanceTo(spot)
        if yards and yards < 400 then return true end
    end
    return false
end
-- Who runs the flight point at a spot, once the zone has been read. Their title says so in the database.
function Data.FlightMaster(map, x, y)
    Data.Creatures(map)
    local best, least = nil, 9
    for _, who in ipairs(masters[map] or {}) do
        local away = (who.x - x) ^ 2 + (who.y - y) ^ 2
        if away < least and (not who.side or who.side:find(State.faction == "Horde" and "H" or "A")) then best, least = who.name, away end
    end
    return best
end
function Data.Creatures(map)
    if Data.status ~= "ready" or not map then return end
    if wild[map] ~= nil then return wild[map] or nil end
    wild[map] = false
    local ids, position, found = DB.Npc.GetAllIds(), 0, {}
    local clock = debugprofilestop or function() return 0 end
    local function look(id)
        local spots
        for area, points in pairs(DB.Npc.spawns(id) or {}) do
            if areaToMap[area] == map and not dungeons[area] and points[1] and points[1][1] and points[1][1] >= 0 then
                spots = spots or {}
                for _, point in ipairs(points) do spots[#spots + 1] = point end
            end
        end
        if not spots then return end
        local title = DB.Npc.subName(id)
        if title and (title:find("^Flight M") or title:find("Gryphon Master") or title:find("Hippogryph Master") or title:find("Wind Rider Master") or title:find("Bat Handler")) then
            masters[map] = masters[map] or {}
            table.insert(masters[map], { name = DB.Npc.name(id), side = DB.Npc.friendlyToFaction(id), x = spots[1][1], y = spots[1][2] })
        end
        if title and title == trainerTitle() and (DB.Npc.friendlyToFaction(id) or ""):find(State.faction == "Horde" and "H" or "A") then
            trainers[map] = trainers[map] or {}
            table.insert(trainers[map], { map = map, x = spots[1][1], y = spots[1][2] })
        end
        local high, low, rank = DB.Npc.maxLevel(id), DB.Npc.minLevel(id), DB.Npc.rank(id)
        if not (high and low) or high < 2 or (DB.Npc.npcFlags(id) or 0) ~= 0 or DB.Npc.friendlyToFaction(id) then return end
        found[#found + 1] = { name = DB.Npc.name(id), low = low, high = high, elite = rank == 1 or rank == 2 or rank == 3, spots = spots }
    end
    local function work()
        local began, handled = clock(), 0
        while position < #ids and handled < 400 and clock() - began < 3 do
            position, handled = position + 1, handled + 1
            look(ids[position])
        end
        if position < #ids then return C_Timer.After(0, function() G.Safe("creatures", work) end) end
        wild[map] = found
        G.Fire("REFRESH", "creatures")
    end
    C_Timer.After(0, function() G.Safe("creatures", work) end)
end

-- Items that start a quest when right-clicked. They can't be planned for, so they are only pointed out:
-- the ones dropped by what the player is fighting, and the ones already in their bags.
local function wanted(quest)
    return quest.level - State.level < 5 and not G.char.manual[quest.id] and (G.Selector.CanAccept(quest))
end
function Data.Finds(target)
    local out = {}
    if Data.status ~= "ready" or not (target and (target.type == "kill" or target.type == "loot")) then return out end
    local hunted = {}
    for _, name in ipairs(target.npcs or {}) do hunted[name] = true end
    for _, quest in ipairs(Data.items) do
        if #out < 2 and quest.level >= State.level - API.TrivialRange(State.level) and wanted(quest) then
            for _, npc in ipairs(DB.Item.npcDrops(quest.item) or {}) do
                if hunted[DB.Npc.name(npc)] then
                    out[#out + 1] = { quest = quest.id, item = quest.item, itemName = DB.Item.name(quest.item), questName = quest.name }
                    break
                end
            end
        end
    end
    return out
end
-- Read when the bags change, not on every redraw.
Data.carried = {}
function Data.CheckBags()
    local out = {}
    if Data.status == "ready" then
        for _, quest in ipairs(Data.items) do
            if (API.Call("C_Item.GetItemCount", quest.item) or 0) > 0 and wanted(quest) then
                out[#out + 1] = { quest = quest.id, item = quest.item, itemName = DB.Item.name(quest.item), questName = quest.name }
            end
        end
    end
    local before = #Data.carried
    Data.carried = out
    return #out > 0 or before > 0
end

-- Does a quest have something to do before it is handed in? An item you're only asked to carry doesn't count.
function Data.HasGoals(id)
    if not (DB and DB.Quest.Exists(id)) then return false end
    local wanted, carried = DB.Quest.objectives(id) or {}, DB.Quest.sourceItemId(id)
    for _, kind in ipairs({ 1, 2, 5 }) do if wanted[kind] and next(wanted[kind]) then return true end end
    for _, entry in ipairs(wanted[3] or {}) do if entry[1] ~= carried then return true end end
    return DB.Quest.triggerEnd(id) ~= nil
end

function Data.NpcName(id) return id and DB and DB.Npc.name(id) or nil end
function Data.ForgetTargets() cache = {} end

-- Matches a line in the quest log ("Kobold Vermin slain") to the thing it is about.
function Data.TargetFor(id, objective, index)
    local quest = Data.quests[id]
    local targets = Data.Targets(id, quest and quest.map)
    local text = (objective and objective.text or ""):lower()
    -- The longest name counts: "Frenzied Plaguehound slain" also has "Plaguehound" in it.
    local best, size = nil, 0
    for _, target in ipairs(targets) do
        for _, name in ipairs({ target.name or "", target.text or "", target.word or "" }) do
            if #name > size and text:find(name:lower(), 1, true) then best, size = target, #name end
        end
    end
    if best then return best end
    -- One goal with several spots: go to the next one still missing.
    if G.Tasks[id] and G.Tasks[id][2] and objective and (objective.numRequired or 0) > 1 then
        return targets[math.min((objective.numFulfilled or 0) + 1, #targets)]
    end
    return targets[index or 1] or targets[1]
end

-- The item a quest hands out when it is taken.
function Data.GivenItem(id)
    local item = DB and DB.Quest.Exists(id) and DB.Quest.sourceItemId(id)
    return item and item ~= 0 and item or nil
end
function Data.AreaMap(area) return areaToMap and areaToMap[area] end
-- The zone a text names: the longest zone name in it. loose: a short form of the zone the player is in counts too.
function Data.MapIn(text, loose)
    text = text:lower()
    local best, size = nil, 0
    local function try(map)
        local name = map and map ~= 0 and API.MapName(map)
        name = name and name:lower() or ""
        if #name > size and text:find(name, 1, true) then best, size = map, #name end
    end
    try(G.State.map)
    for _, map in pairs(areaToMap or {}) do try(map) end
    local here = (API.MapName(G.State.map) or ""):lower()
    if not best and loose and #text > 3 and here:find(text, 1, true) then best = G.State.map end
    return best
end
function Data.MapForAreaName(name)
    for area, map in pairs(areaToMap or {}) do
        if map ~= 0 and API.Call("C_Map.GetAreaInfo", area) == name then return map end
    end
end
