-- What to buy at the auction house for the journey being followed, and for nothing else. It only makes a list and fills in the search. Buying, and the price, are up to the player.
local _, G = ...
local API, State, Tracker, Data, Engine = G.API, G.State, G.Tracker, G.Data, G.Engine
local Shop = {}
G.Shop = Shop
local MOST = 8 -- quests shown per part

-- Zones with an auctioneer, and whose they are.
local AUCTIONS = { [1453] = "Alliance", [1455] = "Alliance", [1457] = "Alliance", [1454] = "Horde", [1456] = "Horde", [1458] = "Horde",
    [1413] = "", [1433] = "", [1434] = "", [1446] = "", [1452] = "", [2521] = "" }
function Shop.Here()
    local side = AUCTIONS[State.map or 0]
    return Shop.open or side == State.faction or side == "" and State.resting == true
end

-- Whether other players can sell this: the game says if an item is bound. nil until the game has loaded the item.
local tradable, asked = {}, {}
local function sellable(item)
    if tradable[item] ~= nil then return tradable[item] end
    local info = C_Item and C_Item.GetItemInfo
    if not info then G.missing["C_Item.GetItemInfo"] = true return end
    local ok, binds = pcall(function() return (select(14, info(item))) end)
    if ok and type(binds) == "number" and not (issecretvalue and issecretvalue(binds)) then
        tradable[item] = binds == 0 or binds == 2 or binds == 3 -- not bound, or only once worn or used
        return tradable[item]
    end
    Shop.waiting = true
    if not asked[item] then asked[item] = true API.Call("C_Item.RequestLoadItemDataByID", item) end
end

-- How many a quest wants, in the game's own words. nil when the game doesn't say.
local wanted = {}
local function amount(quest, name)
    local active = Tracker.log[quest]
    local goals = active and active.objectives or wanted[quest]
    if not goals then
        goals = API.Call("C_QuestLog.GetQuestObjectives", quest)
        if type(goals) == "table" and #goals > 0 then wanted[quest] = goals
        elseif not asked["q" .. quest] then asked["q" .. quest] = true Shop.waiting = true API.Call("C_QuestLog.RequestLoadQuestByID", quest) end
    end
    for _, goal in ipairs(type(goals) == "table" and goals or {}) do
        if type(goal.text) == "string" and goal.text:lower():find(name:lower(), 1, true) and (goal.numRequired or 0) > 0 then return goal.numRequired end
    end
end

-- One quest's part of the list, or nil when there is nothing to buy for it. have: what earlier quests left of each item.
local function entry(id, have)
    local quest, wants = Data.Record(id), Data.Wants(id)
    if not quest or #wants.items == 0 then return end
    local out = { quest = id, name = quest.name, items = {}, missing = 0, instant = wants.only }
    for _, item in ipairs(wants.items) do
        local can = sellable(item.id)
        if can then
            have[item.id] = have[item.id] or API.Call("C_Item.GetItemCount", item.id, true) or 0 -- with the bank
            local need = amount(id, item.name)
            local got = math.min(have[item.id], need or 1)
            local line = { id = item.id, name = item.name, need = need, have = got, done = got >= (need or 1), seller = item.seller, made = item.made }
            out.items[#out.items + 1] = line
            if not line.done then out.missing = out.missing + 1 if not item.seller then out.auction = true end end
        elseif not item.seller then
            out.instant = false
        end
    end
    return #out.items > 0 and out or nil
end

-- What one quest takes isn't there for the next.
local function use(one, have) for _, item in ipairs(one.items) do have[item.id] = have[item.id] - item.have end return one end

-- What the list is for: the journey that runs, or the route being followed. Nothing else gets on it.
-- Returns the name, the journey, the quests of the route. Nothing when neither is known.
function Shop.For(journey)
    local gear = G.Gear and (journey and journey.slots and journey or not journey and G.Gear.On())
    if gear then return gear.name, gear, {}, true end
    journey = journey or G.Journeys.Running()
    if journey then return journey.name, journey end
    local map, step = G.char.route, Engine.step
    local guide = map and Engine.GuideFor(map) or not map and step and step.guide
    if not guide and not map then
        for _, one in ipairs(G.Guides) do if one.id == G.char.chapter then guide = one end end
    end
    local quests = {}
    if guide then
        for _, one in ipairs(guide.steps) do quests[#quests + 1] = one[1] end
        return guide.name, nil, quests
    end
    map = map or State.map
    if not map then return end
    for _, quest in ipairs(Data.byMap[map] or {}) do quests[#quests + 1] = quest.id end
    return API.MapName(map), nil, quests
end

-- The parts of the list, the most useful first: { title, quests }. journey: that one instead of the one being followed.
function Shop.List(journey)
    local parts, seen, have = {}, {}, {}
    Shop.waiting = false
    if Data.status ~= "ready" then return parts, 0 end
    local now, later, crafted, name, quests, gear = {}, {}, {}, nil, nil, nil
    name, journey, quests, gear = Shop.For(journey)
    local function look(id)
        if seen[id] then return end
        seen[id] = true
        local active = Tracker.log[id]
        if active and active.ready or Tracker.IsDone(id) then return end
        if not active and not (G.Selector.Suits(id) and Engine.Reachable(id)) then return end
        local one = entry(id, have)
        if not one or not one.auction then return end
        if one.instant then if #now < MOST then now[#now + 1] = use(one, have) end return end
        -- The rest you collect along the way. Only what nobody drops has to be bought.
        for i = #one.items, 1, -1 do if not one.items[i].made or one.items[i].done then table.remove(one.items, i) end end
        if #one.items > 0 and #crafted < MOST then one.missing = #one.items crafted[#crafted + 1] = use(one, have) end
    end
    if gear then
        local pieces, made, asked = G.Gear.Shopping(entry, function(one) return use(one, have) end, have)
        local missing = pieces.missing
        if #pieces.items > 0 then parts[1] = { title = "PIECES YOU PICKED", note = "Too dear? Pick another one in your gear list.", quests = { pieces } } end
        if #made > 0 then parts[#parts + 1] = { title = "OR HAVE THEM MADE", note = "What a crafter needs instead of buying the piece.", quests = made } end
        if #asked > 0 then parts[#parts + 1] = { title = "FOR THE QUESTS", note = "In the order you'll need them.", quests = asked } end
        for _, quest in ipairs(asked) do missing = missing + quest.missing end
        return parts, missing, name
    end
    -- What you already carry the quest for comes first.
    for _, id in ipairs(quests or {}) do if Tracker.log[id] then look(id) end end
    for _, id in ipairs(quests or {}) do look(id) end
    for _, id in ipairs(journey and G.Journeys.Left(journey) or {}) do
        local one = entry(id, have)
        if one and one.missing > 0 then later[#later + 1] = use(one, have) end
    end
    local missing = 0
    local function part(title, note, quests)
        if #quests == 0 then return end
        parts[#parts + 1] = { title = title, note = note, quests = quests }
        for _, quest in ipairs(quests) do missing = missing + quest.missing end
    end
    part("HAND IN RIGHT AWAY", "With all of these in your bags, the quest is done.", now)
    part("STILL TO BUY", "In the order you'll need them.", later)
    part("LATER ON THIS JOURNEY", "Nobody drops these.", crafted)
    return parts, missing, name
end

-- How many things are missing, for the main window. Worked out again every few seconds at most.
local counted
function Shop.Missing()
    if not G.settings.shopping then return 0 end
    local key = tostring(G.char.journey) .. tostring(G.char.chapter) .. tostring(G.char.route) .. tostring(G.Gear and G.Gear.On() and G.Gear.version)
    if not counted or counted.key ~= key or GetTime() - counted.at > 5 then
        local _, missing = Shop.List()
        counted = { key = key, at = GetTime(), missing = missing }
    end
    return counted.missing
end

-- Puts a name in the auction house's search box and presses Search. Only from the player's click.
function Shop.Find(name)
    local house = AuctionHouseFrame
    if not (house and house:IsShown() and house.SetSearchText and house.SearchBar) then return false end
    local ok, done = pcall(function()
        if not house:SetSearchText(name) then return false end
        house.SearchBar:StartSearch()
        return true
    end)
    return ok and done == true
end

function Shop.Opened()
    Shop.open = true
    counted = nil
    if not G.settings.shopping or Engine.Idle() then return end
    -- The game may still be loading the items; then the list opens a moment later.
    local function try(left)
        if not Shop.open then return end
        local _, missing = Shop.List()
        if missing > 0 then Shop.byGame = true G.Panels.Shopping(false) end
        if Shop.waiting and left > 0 then C_Timer.After(1, function() G.Safe("shopping", try, left - 1) end) end
    end
    G.Safe("shopping", try, 4)
end
function Shop.Closed()
    Shop.open = false
    if Shop.byGame then Shop.byGame = nil G.Panels.CloseShopping() end
end
