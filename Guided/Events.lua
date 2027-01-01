-- Start-up, game events and slash commands. Everything is event driven; nothing scans in a loop.
local _, G = ...
local API, State, Tracker, Data, Engine, Main = G.API, G.State, G.Tracker, G.Data, G.Engine, G.Main

function G.Start()
    State.Update()
    Tracker.LoadHistory()
    if Data.status == "ready" then return Engine.Rethink("start") end
    Data.status = "loading"
    if G.Safe("quest data", Data.Connect) then
        G.Safe("index", Data.Index, function() Data.CheckBags() Engine.Rethink("quest data ready") end)
    elseif Data.status == "loading" then
        Data.status = "missing"
    end
    Engine.Rethink("start")
end

local on = {}
function on.PLAYER_LOGIN()
    G.LoadSavedData()
    G.Safe("level times", G.LevelTimes.Start)
    Main.Create()
    G.Compact.Create()
    G.Arrow.Create()
    G.Targets.Create()
    G.Safe("outline", G.Tags.ReadOutline)
    G.Safe("game tracker", API.UpdateGameTracker)
    G.Safe("sparkles", G.Tags.KeepSparkle)
    G.Tags.Near()
    C_Timer.After(5, function() G.Safe("sparkles", G.Tags.KeepSparkle) G.Tags.Settle() end) -- the game may load its settings late
    G.Safe("version", G.Update.Start)
    G.Safe("layers", G.Layers.Start)
    G.Safe("together", G.Duo.Start)
    if G.AIChat then G.Safe("GuidedAI", G.AILink.Start) G.Safe("GuidedAI", G.AIChat.Create) end -- not in the plain version
    G.Safe("settings page", G.Panels.RegisterWithGame)
    G.Start()
    Main.UpdateVisibility()
end
-- What's worn is saved with the character. A swap of several pieces is read once, and the game needs a moment after loading.
local reading
local function worn(wait)
    if not G.AIFacts or reading then return end -- not in the plain version
    reading = true
    C_Timer.After(wait, function() reading = nil G.Safe("worn gear", G.AIFacts.Worn) end)
end
function on.PLAYER_EQUIPMENT_CHANGED() worn(1) end
function on.UNIT_INVENTORY_CHANGED(unit) if unit == "player" then worn(1) end end -- an enchant on a worn piece is no swap
local function reals() if G.Gear then G.Safe("reals", G.Gear.SaveReals) end end
function on.PLAYER_ENTERING_WORLD() API.ForgetWorldCache() worn(5) C_Timer.After(5, reals) G.Fire("REFRESH", "entered world") end
function on.NAME_PLATE_UNIT_ADDED(unit) G.Tags.Added(unit) G.Stats.Saw(unit) end
function on.PLAYER_TARGET_CHANGED() G.Stats.Saw("target") end
function on.UPDATE_MOUSEOVER_UNIT() G.Stats.Saw("mouseover") end
function on.PARTY_KILL(attacker, victim) G.Stats.Killed(attacker, victim) end
function on.UNIT_DIED(guid) G.Stats.Died(guid) end
function on.CHAT_MSG_ADDON(prefix, text, channel, sender) G.Update.Heard(prefix, text, channel) G.Duo.Heard(prefix, text, channel, sender) end
function on.GROUP_ROSTER_UPDATE() G.Duo.Roster() end
function on.UNIT_CONNECTION() G.Duo.Roster() end
function on.PARTY_LEADER_CHANGED() G.Fire("REFRESH", "new leader") end
function on.GROUP_JOINED() C_Timer.After(5, G.Update.Group) end
function on.NAME_PLATE_UNIT_REMOVED(unit) G.Tags.Removed(unit) end
function on.PLAYER_LOGOUT() G.LevelTimes.Count() if G.AIFacts then G.Safe("worn gear", G.AIFacts.Worn) end G.Safe("object arrow", G.Tags.Fight) end
function on.TIME_PLAYED_MSG(total, onLevel) G.LevelTimes.Played(total, onLevel) G.Panels.Redraw() end
function on.PLAYER_LEVEL_UP(level)
    G.Safe("level times", G.LevelTimes.LevelUp, level)
    State.level = level or State.level
    Engine.rethink = true
    G.Fire("REFRESH", "level up")
end
-- Looting something that starts a quest is worth mentioning.
function on.BAG_UPDATE_COOLDOWN() G.Targets.Waits() end
function on.BAG_UPDATE_DELAYED() G.Safe("shopping", G.Panels.ShoppingChanged) if G.Gear then G.Safe("gear", G.Gear.Bags) end G.Safe("quest items", G.Targets.Draw) if Data.CheckBags() then G.Fire("REFRESH", "bags changed") end end
function on.CURRENCY_DISPLAY_UPDATE() reals() if G.Gear then G.Safe("gear", G.Gear.Bags) end end
function on.QUEST_ACCEPTED()
    G.Fire("REFRESH", "quest accepted")
    C_Timer.After(0.7, function() if G.Safe("bags", Data.CheckBags) then G.Fire("REFRESH", "bags changed") end end)
end
function on.QUEST_REMOVED(id) Tracker.OnRemoved(id) G.Fire("REFRESH", "quest removed") end
function on.QUEST_TURNED_IN(id)
    Tracker.OnTurnedIn(id)
    G.char.steps = (G.char.steps or 0) + 1
    Engine.AskAgain()
    if G.settings.milestones and Tracker.sessionDone > 0 and Tracker.sessionDone % 10 == 0 then
        G.Print(("Nice work! That's %d quests this session."):format(Tracker.sessionDone))
    end
    G.Fire("REFRESH", "quest handed in")
end
function on.ZONE_CHANGED_NEW_AREA() Data.ForgetTargets() G.Fire("REFRESH", "new zone") end
function on.PLAYER_DEAD()
    local step = Engine.step
    if step and step.key and step.type ~= "dead" then G.char.deaths[step.key] = (G.char.deaths[step.key] or 0) + 1 end
    if step then G.Safe("deaths", Engine.Died, step) end
    G.Fire("REFRESH", "died")
end
on.GOSSIP_SHOW, on.GOSSIP_CLOSED, on.QUEST_GREETING = G.Auto.Opened, G.Auto.Closed, G.Auto.Greeting
on.QUEST_DETAIL, on.QUEST_PROGRESS, on.QUEST_COMPLETE = G.Auto.Offer, G.Auto.Progress, G.Auto.Reward
on.QUEST_FINISHED = G.Auto.Finished
local function flightMaster()
    State.Update()
    G.Safe("flights", G.Travel.LearnFlights)
    G.Safe("flights", G.Travel.LearnedHere, State.map and Engine.GuideFor(G.char.route or State.map))
    G.Fire("REFRESH", "flight master")
end
on.TAXIMAP_OPENED = flightMaster
function on.PLAYER_SOFT_INTERACT_CHANGED() G.Tags.Near() end
function on.CVAR_UPDATE(name) G.Tags.SettingChanged(name) end
-- The first visit may only show "New flight path discovered" and no map.
function on.UI_INFO_MESSAGE(_, message) if ERR_NEWTAXIPATH and message == ERR_NEWTAXIPATH then flightMaster() end end
function on.AUCTION_HOUSE_SHOW() G.Shop.Opened() end
function on.AUCTION_HOUSE_CLOSED() G.Shop.Closed() end
function on.HEARTHSTONE_BOUND() C_Timer.After(0.5, function() G.Safe("home", G.Travel.SetHomeHere) G.Safe("home", Engine.HomeSet) G.Fire("REFRESH", "home set") end) end
function on.TRAINER_SHOW() G.char.trainedAt = State.level G.Fire("REFRESH", "trainer") end
function on.PLAYER_REGEN_DISABLED() G.Targets.FightStarts() Main.inCombat = true G.Safe("object arrow", G.Tags.Fight) if G.settings.hideInCombat then Main.UpdateVisibility() end end
function on.PLAYER_REGEN_ENABLED() Main.inCombat = false G.Safe("game tracker", API.UpdateGameTracker) G.Safe("sparkles", G.Tags.KeepSparkle) G.Tags.Near() if G.settings.hideInCombat then Main.UpdateVisibility() end G.Fire("REFRESH", "fight over") end
for _, name in ipairs({ "QUEST_LOG_UPDATE", "UPDATE_FACTION", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_UPDATE_RESTING", "MERCHANT_CLOSED", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do
    on[name] = function() G.Fire("REFRESH", name) end
end

local listener = CreateFrame("Frame")
for name in pairs(on) do listener:RegisterEvent(name) end
listener:SetScript("OnEvent", function(_, event, ...)
    if not G.char and event ~= "PLAYER_LOGIN" then return end
    G.Safe(event, on[event], ...)
end)
G.eventNames = on

--------------------------------------------------------------------------------- slash commands

local commands = {
    { "show", "Open the window", Main.Show },
    { "hide", "Close the window", Main.Hide },
    { "compact", "Switch between small and full size", function() G.char.hidden = false Main.SetCompact(not G.char.compactMode) end },
    { "now", "Say what to do right now", function()
        local step = Engine.step
        if step then G.Print(step.title .. ". " .. G.StepText.For(step, "normal")) end
    end },
    { "lost", "Help when you're lost", function() Main.Open("lost") end },
    { "sync", "Find my place again", function() Engine.FindMyPlace() G.Print("Checked your level and quests again.") end },
    { "routes", "Choose a zone", function() G.Panels.Routes() end },
    { "skip", "Skip this step for now", function() Main.Open("step") Main.TrySkip() end },
    { "back", "Look at the step before", Engine.Back },
    { "done", "Mark this quest as finished", function() if Engine.step and Engine.step.quest then G.lastMarked = Engine.step.quest Engine.MarkDone(Engine.step.quest) end end },
    { "undone", "Undo the last “done”", function() if G.lastMarked then Engine.MarkNotDone(G.lastMarked) end end },
    { "restore", "Bring back skipped steps", Engine.RestoreSkipped },
    { "pause", "Pause or continue", function() G.char.paused = not G.char.paused Engine.Refresh("pause") end },
    { "settings", "Open settings", function() G.Panels.Settings() end },
    { "debug", "Make a report to copy", function() G.Panels.Report(G.Debug.Report()) end },
    { "reset", "Start over (asks first)", function() Main.Open("reset") end },
}
if G.AIChat then table.insert(commands, 5, { "ai", "Open GuidedAI", G.AIChat.Toggle }) end
SLASH_GUIDED1 = "/guided"
SlashCmdList.GUIDED = function(input)
    local word = (input or ""):lower():match("%S+")
    if not word then return Main.Toggle() end
    for _, command in ipairs(commands) do
        if command[1] == word then return G.Safe("/guided " .. word, command[3]) end
    end
    G.Print("Commands:")
    for _, command in ipairs(commands) do print(("  |cff69a7ff/guided %s|r  %s"):format(command[1], command[2])) end
end

function Guided_OnCompartmentClick() Main.Toggle() end
