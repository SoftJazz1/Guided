-- Optional: accepts the quests Guided suggests and hands in finished ones while you talk to someone. Both are off until
-- the player turns them on in Settings, and holding Shift leaves everything to the player.
-- Escorts and other quests that start for the whole group at once are always left to the player.
-- It never picks between rewards, never spends money, and never confirms a player-versus-player quest.
local _, G = ...
local Auto = {}
G.Auto = Auto
local tried = {}

local function wants(setting)
    return G.settings[setting] and not G.char.paused and not IsShiftKeyDown()
end

-- Waits a moment so the game's own window is ready, then checks the same quest is still open.
local function soon(id, action)
    C_Timer.After(0, function()
        if GetQuestID() == id then G.Safe("quest help", action) end
    end)
end

-- Opening a quest from someone's list can get lost, for example right after handing one in or while the game is still
-- loading. So Guided looks again shortly, but tries at most three times in a few seconds: a refusal can't cause a loop.
local TRIES, AGAIN = 3, 0.7
local open = false -- the list is on screen
local looking = false
local function lookAgain()
    if looking then return end
    looking = true
    C_Timer.After(AGAIN, function()
        looking = false
        if open then G.Safe("quest help", Auto.Gossip) end
    end)
end
local function once(kind, id)
    local key, now = kind .. id, GetTime()
    local one = tried[key]
    if not one or now - one.first >= 5 then one = { first = now, count = 0 } tried[key] = one end
    if one.last and now - one.last < AGAIN - 0.1 then lookAgain() return false end
    if one.count >= TRIES then return false end
    one.last, one.count = now, one.count + 1
    lookAgain()
    return true
end
-- Who is being talked to, as the number of that creature.
local function person()
    local guid = G.API.Call("UnitGUID", "npc")
    return type(guid) == "string" and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end
-- Guided sent the player here for a quest that isn't on the list. Looks twice, in case the list is still coming.
local function compare(list)
    local who = person()
    if not who or #G.Engine.Waiting(who, list()) == 0 then return end
    C_Timer.After(1, function()
        if person() == who and (Auto.greeting or open) then G.Safe("offers", function() G.Engine.NotOffered(G.Engine.Waiting(who, list())) end) end
    end)
end
local function gossipList()
    local out = {}
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do out[quest.questID] = true end
    return out
end
local function greetingList()
    local out = {}
    for i = 1, GetNumAvailableQuests() do out[select(5, GetAvailableQuestInfo(i)) or 0] = true end
    return out
end
function Auto.Opened() open, Auto.greeting = true, false Auto.Gossip() G.Safe("offers", compare, gossipList) end
function Auto.Closed() open = false end

local function suggested(id, trivial, repeatable)
    if repeatable or not id or id == 0 or not G.Engine.Suggests(id) then return false end
    if G.Engine.step.quest == id then return true end
    if trivial then return false end
    if G.Dungeons.Wants(id) or G.Journeys.Wants(id) then return true end
    local needs = G.Data.Demands(id)
    if needs.dungeon and not G.char.prefs.dungeons then return false end
    return not needs.group or needs.dungeon or G.char.prefs.group
end
local told = {}
local function worthTaking(id, ...)
    if not suggested(id, ...) then return false end
    if not G.Data.Together(id) then return true end
    if not told[id] then
        told[id] = true
        G.Print("This quest can start for everyone at once, so I don't accept it for you. Accept it when your group is ready.")
    end
    return false
end

-- Someone offers several things: finished quests first, then new ones.
function Auto.Gossip()
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do G.Engine.Offered(quest.questID) end
    if wants("autoTurnIn") then
        for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            if quest.isComplete and not quest.repeatable and once("turnin", quest.questID) then return C_GossipInfo.SelectActiveQuest(quest.questID) end
        end
    end
    if wants("autoAccept") then
        for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            if not quest.isIgnored and worthTaking(quest.questID, quest.isTrivial, quest.repeatable) and once("accept", quest.questID) then
                return C_GossipInfo.SelectAvailableQuest(quest.questID)
            end
        end
    end
end

-- The same list in the older quest window.
function Auto.Greeting()
    open, Auto.greeting = false, true
    G.Safe("offers", compare, greetingList)
    for i = 1, GetNumAvailableQuests() do G.Engine.Offered((select(5, GetAvailableQuestInfo(i)))) end
    if wants("autoTurnIn") then
        for i = 1, GetNumActiveQuests() do
            local _, complete = GetActiveTitle(i)
            if complete and once("turnin", GetActiveQuestID(i)) then return SelectActiveQuest(i) end
        end
    end
    if wants("autoAccept") then
        for i = 1, GetNumAvailableQuests() do
            local trivial, _, repeatable, _, id = GetAvailableQuestInfo(i)
            if worthTaking(id, trivial, repeatable) and once("accept", id) then return SelectAvailableQuest(i) end
        end
    end
end

local offered -- a quest on screen that wasn't suggested, at least not yet
function Auto.Offer()
    open, offered, Auto.greeting = false, nil, false
    G.Engine.Offered(GetQuestID())
    if not wants("autoAccept") or QuestFlagsPVP() then return end
    -- Quests shared by another player are accepted only while you're in a group.
    if UnitIsPlayer("questnpc") and not IsInGroup() then return end
    if not worthTaking(GetQuestID()) then offered = GetQuestID() return end
    soon(GetQuestID(), function()
        if QuestGetAutoAccept() then AcknowledgeAutoAcceptQuest() else AcceptQuest() end
    end)
end

function Auto.Finished() offered, Auto.greeting = nil, false end
-- Guided moved on while the window was open, for example to the next quest of the same person.
G.On("STEP", function()
    if not (G.char and wants("autoAccept")) then return end
    if open then Auto.Gossip() elseif offered and GetQuestID() == offered then Auto.Offer() end
end)

local function free()
    return (GetQuestMoneyToGet() or 0) == 0
end

function Auto.Progress()
    open = false
    Auto.greeting = false
    local id = GetQuestID()
    -- Trades you can repeat aren't in the quest log, so they never use up your items by themselves.
    if not wants("autoTurnIn") or not C_QuestLog.IsOnQuest(id) or not IsQuestCompletable() or not free() or G.Journeys.TakesGear(id) then return end
    soon(id, CompleteQuest)
end

function Auto.Reward()
    open = false
    local choices, id = GetNumQuestChoices(), GetQuestID()
    if not wants("autoTurnIn") or not C_QuestLog.IsOnQuest(id) or choices > 1 or not free() or G.Journeys.TakesGear(id) then return end
    soon(id, function() GetQuestReward(choices) end)
end
