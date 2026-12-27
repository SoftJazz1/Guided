-- The player's quest log and history. A quest leaving the log never counts as finished by itself.
local _, G = ...
local API = G.API
local Tracker = { log = {}, count = 0, completed = {}, abandoned = {}, failed = {}, sessionDone = 0 }
G.Tracker = Tracker

-- How many quests the log holds: the game says 40 on Forever.
function Tracker.Limit() return API.Call("C_QuestLog.GetMaxNumQuestsCanAccept") or 40 end

function Tracker.LoadHistory()
    Tracker.completed = API.CompletedSet()
end

function Tracker.Update()
    local log, count = {}, 0
    for _, quest in ipairs(API.QuestLog()) do
        local open = 0
        for _, objective in ipairs(quest.objectives) do
            if not objective.finished then open = open + 1 end
        end
        -- Delivery quests have nothing to count: they can be handed in straight away.
        -- But if the game lists no goals for a quest that has some, they just haven't loaded yet.
        quest.ready = quest.ready or open == 0 and (#quest.objectives > 0 or not G.Data.HasGoals(quest.id))
        -- Out of time, or the one to protect died: nobody takes it any more.
        if quest.failed then
            quest.ready = false
            if not Tracker.failed[quest.id] then G.Print(("“%s” failed. Abandon it, and I'll suggest it again."):format(quest.title or "A quest")) end
        end
        Tracker.failed[quest.id] = quest.failed or nil
        log[quest.id], count = quest, count + 1
        Tracker.abandoned[quest.id] = nil
    end
    Tracker.log, Tracker.count = log, count
end

function Tracker.OnTurnedIn(id)
    if not Tracker.completed[id] then Tracker.sessionDone = Tracker.sessionDone + 1 end
    Tracker.completed[id] = true
end

function Tracker.OnRemoved(id)
    -- The hand-in message may arrive after the removal, so look again shortly.
    C_Timer.After(1, function()
        if Tracker.completed[id] or API.Completed(id) then
            Tracker.completed[id] = true
        elseif not Tracker.log[id] then
            Tracker.abandoned[id] = true
        end
        G.Fire("REFRESH", "quest removed")
    end)
end

function Tracker.IsDone(id)
    return Tracker.completed[id] == true or G.char.manual[id] == true
end

function Tracker.StateOf(id)
    local quest = Tracker.log[id]
    if quest then
        if quest.ready then return "ready to hand in" end
        for _, objective in ipairs(quest.objectives) do
            if (objective.numFulfilled or 0) > 0 then return "partly done" end
        end
        return "active"
    end
    if Tracker.completed[id] then return "finished" end
    if G.char.manual[id] then return "marked finished by you" end
    if Tracker.abandoned[id] then return "abandoned" end
    return "not started"
end
