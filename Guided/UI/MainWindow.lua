-- The main panel: what to do, where to go, how far along you are, and what to click if lost.
local _, G = ...
local API, State, Tracker, Engine, Travel, Nav, Help = G.API, G.State, G.Tracker, G.Engine, G.Travel, G.Nav, G.Help
local Data = G.Data
local Style, W, Text = G.Style, G.W, G.StepText
local Main = { open = {} }
G.Main = Main
local frame, distance, arrow, respawn, stop -- stop: how far the first stop of a trip is

local icons = { gear = "star", accept = "accept", turnin = "turnin", flight = "flight", home = "home", spot = "pin", level = "star", dead = "ghost", finished = "flag", data = "bag", tidy = "bag", loading = "logo", dungeon = "fight" }
local targetIcons = { kill = "fight", loot = "bag", gather = "bag", buy = "bag", use = "target", talk = "talk", visit = "pin" }
function Main.IconFor(step)
    return step.type == "objective" and (targetIcons[step.target and step.target.type] or "target") or icons[step.type] or "target"
end
local tints = { accept = "warning", turnin = "success", dead = "error", data = "warning", tidy = "warning" }

local function toggle(key) return function() Main.open[key] = not Main.open[key] Main.Draw() end end
local function go(view) return function() Main.view = view frame.scroll:SetVerticalScroll(0) Main.Draw() end end

-- "Why?", "More", travel help and the help cards. Off keeps the window short; "Explain More" brings
-- them back for the current step.
local function extras() return G.settings.tips or Main.explain == true end

-- A heading that opens and closes the section below it.
local function section(flow, key, icon, title)
    local open = Main.open[key]
    flow:Open({ pad = 12, padY = 9, action = toggle(key), fill = "surface", hot = "raised" })
    flow:Icon(icon, 16, open and "accent" or "soft", 0, 0)
    flow:Icon(open and "chevron_down" or "chevron_right", 14, "muted", flow.box.width - 14, 1)
    flow:Text({ text = title, size = Style.size.small, weight = "semibold", color = open and "text" or "soft", indent = 26, right = 20, lift = 1 })
    flow:Gap(1)
    flow:Close()
    return open
end

local function warning(flow, text)
    flow:Icon("warning", 15, "warning", 0, 1)
    flow:Text({ text = text, size = Style.size.small, color = "warning", indent = 23 })
    flow:Gap(8)
end

------------------------------------------------------------------------------- objective card

local function progressRows(flow, step)
    local quest = step.quest and Tracker.log[step.quest]
    if step.type ~= "objective" then return end
    local mate = G.Duo.Counts(step)
    -- Only the other player still has something to do here.
    if not quest or step.duo == "theirs" then
        for _, o in ipairs(mate) do
            flow:Icon(o.done and "check" or "target", 13, o.done and "success" or "muted", 0, 2)
            flow:Text({ text = o.need > 1 and ("%d/%d"):format(o.have, o.need) or o.done and "Done" or "", size = Style.size.small, weight = "semibold", color = o.done and "success" or "text", align = "RIGHT", float = true })
            flow:Text({ text = step.partner .. ": " .. o.name, size = Style.size.small, color = o.done and "muted" or "soft", indent = 21, right = 52 })
            if o.need > 1 then flow:Gap(5) flow:Bar(o.have / o.need, o.done and "success" or "accent", 3) end
            flow:Gap(8)
        end
        return flow:Gap(2)
    end
    for index, o in ipairs(quest.objectives) do
        local need, have = o.numRequired or 0, o.numFulfilled or 0
        local name = (o.text or ""):gsub("^%s*%d+/%d+%s*", ""):gsub("%s*:%s*%d+/%d+%s*$", "")
        local count = need > 1 and ("%d/%d"):format(have, need) or o.finished and "Done" or ""
        flow:Icon(o.finished and "check" or "target", 13, o.finished and "success" or "muted", 0, 2)
        flow:Text({ text = count, size = Style.size.small, weight = "semibold", color = o.finished and "success" or "text", align = "RIGHT", float = true })
        flow:Text({ text = name, size = Style.size.small, color = o.finished and "muted" or "soft", indent = 21, right = 52 })
        if need > 1 then
            flow:Gap(5)
            flow:Bar(have / need, o.finished and "success" or "accent", 3)
        end
        local other = mate[index]
        if other then
            flow:Gap(5)
            flow:Text({ text = step.partner .. ": " .. (other.done and "done" or other.need > 1 and ("%d/%d"):format(other.have, other.need) or "not yet"), size = Style.size.small, color = other.done and "success" or "muted", indent = 21 })
        end
        local rate = not o.finished and G.Stats.DropText(step.quest, index, math.max(1, need - have))
        if rate then flow:Gap(5) flow:Text({ text = rate, size = Style.size.label, color = "muted", indent = 21 }) end
        flow:Gap(8)
    end
    local wait = G.Stats.RespawnText(step.target)
    if wait then
        flow:Icon("clock", 13, "muted", 0, 1)
        respawn = flow:Text({ text = wait, size = Style.size.small, color = "soft", indent = 21, single = true })
        flow:Gap(8)
    end
    flow:Gap(2)
end

local function card(flow, step, reviewing)
    local tint = reviewing and "muted" or tints[step.type] or "accent"
    flow:Open({ fill = "raised", stripe = tint, pad = 14 })
    flow:Icon(Main.IconFor(step), 14, tint, 0, 0)
    local _, line = flow:Text({ text = (reviewing and "Earlier step" or step.label):upper(), size = Style.size.label, weight = "semibold", color = tint, indent = 20, right = 90 })
    -- The arrow and distance are updated live by Navigation, so they have fixed homes here.
    local spot = flow:Text({ text = " ", size = Style.size.small, weight = "semibold", align = "RIGHT", right = G.settings.arrow and 0 or 20, float = true, lift = -line - 1 })
    distance = not reviewing and spot or nil
    -- The big arrow has its own window. The little one stands in when that is turned off.
    arrow = not reviewing and not G.settings.arrow and flow:Icon("arrow", 16, "accent", flow.box.width - 16, -line / 2 - 8) or nil
    flow:Gap(8)
    flow:Text({ text = step.title, size = Style.size.objective, weight = "bold", tip = Text.Hover(step.quest) })
    flow:Gap(7)
    local part = G.Journeys.Tag(step.quest)
    if part then
        flow:Icon("star", 13, "warning", 0, 1)
        flow:Text({ text = part, size = Style.size.small, weight = "semibold", color = "warning", indent = 20 })
        flow:Gap(7)
    end
    if reviewing and step.quest then
        flow:Text({ text = "“" .. step.questName .. "” is " .. Tracker.StateOf(step.quest) .. ". The arrow still points to your current step.", color = "soft" })
        flow:Gap(10)
        if not Tracker.IsDone(step.quest) and G.char.skipped[step.key] then
            flow:Buttons({ { text = "Back to current step", kind = "primary", action = Engine.StopReviewing }, { text = "Do this one now", action = function() Engine.Revisit(step) end } })
        else
            flow:Buttons({ { text = "Back to current step", kind = "primary", action = Engine.StopReviewing } })
        end
        flow:Close()
        return
    end
    -- The short window names the quest, and leaves out words that only repeat the title.
    local words = Text.For(step, G.settings.detail)
    if not extras() and step.type == "objective" then
        if step.questName ~= step.title then flow:Text({ text = "Quest: " .. step.questName, size = Style.size.small, color = "muted", tip = Text.Hover(step.quest) }) flow:Gap(5) end
        if words == step.title .. "." then words = "" end
    end
    if words ~= "" then flow:Text({ text = words, color = "soft" }) end
    if step.land and G.settings.detail == "beginner" then
        flow:Gap(6)
        flow:Text({ text = step.land, color = "soft" })
    end
    flow:Gap(12)
    progressRows(flow, step)
    for _, item in ipairs(not reviewing and G.Safe("quest items", G.Targets.Items) or {}) do
        if item.current then
            flow:Icon("bag", 14, "warning", 0, 1)
            flow:Text({ text = "Use: " .. item.name, size = Style.size.small, weight = "semibold", color = "warning", indent = 21 })
            flow:Gap(10)
        end
    end
    for _, line in ipairs(step.warnings) do warning(flow, line) end
    local goal = step == Engine.step and Nav.Goal() or step.place
    if step.place.x then
        flow:Icon("pin", 14, "muted", 0, 1)
        flow:Text({ text = ("%.1f, %.1f"):format(goal.x, goal.y), size = Style.size.small, weight = "semibold", align = "RIGHT", float = true })
        flow:Text({ text = API.MapName(step.place.map) or "", size = Style.size.small, color = "soft", indent = 21, right = 86 })
        flow:Gap(12)
    end
    if Nav.Trip() and not (extras() and Main.open.travel) then
        -- The arrow is about the first stop, so say which one it is.
        local stages, rest = Travel.Plan(step.place), {}
        for i = 2, #stages - 1 do rest[#rest + 1] = stages[i].title end
        flow:Icon(stages[1].icon, 14, "accent", 0, 1)
        stop = flow:Text({ text = " ", size = Style.size.small, weight = "semibold", align = "RIGHT", float = true })
        flow:Text({ text = "First: " .. stages[1].title, size = Style.size.small, weight = "semibold", indent = 21, right = 60 })
        if #rest > 0 then flow:Gap(4) flow:Text({ text = "Then: " .. table.concat(rest, ", ") .. ".", size = Style.size.small, color = "soft", indent = 21 }) end
        flow:Gap(12)
    end
    if step.type == "dungeon" then
        for _, action in ipairs(step.quests) do
            local quest = Tracker.log[action.quest]
            local left, count = 0, quest and #quest.objectives or 0
            for _, o in ipairs(quest and quest.objectives or {}) do if not o.finished then left = left + 1 end end
            flow:Icon("target", 13, "muted", 0, 2)
            if count > 1 then flow:Text({ text = ("%d/%d"):format(count - left, count), size = Style.size.small, weight = "semibold", align = "RIGHT", float = true }) end
            flow:Text({ text = action.questName, size = Style.size.small, color = "soft", indent = 21, right = 44 })
            flow:Gap(6)
        end
        flow:Gap(6)
        flow:Buttons({ not step.inside and { text = "Show on Map", icon = "map", kind = "primary", off = not step.place.x, action = Nav.ShowOnMap } or false,
            step.ready > 0 and { text = ("Hand in %d now"):format(step.ready), action = G.Dungeons.HandIn } or false,
            { text = "End this trip", action = G.Dungeons.Stop } })
    elseif step.type == "gear" then
        for _, line in ipairs(step.lines) do
            flow:Icon(line.quest and "target" or "bag", 13, "muted", 0, 2)
            flow:Text({ text = line.quest and (line.accept and "Pick up “%s”" or "Quest: %s"):format(line.text) or line.from and ("%s: %s"):format(line.from, line.text) or line.text, size = Style.size.small, color = "soft", indent = 21 })
            local note = (line.part and line.part ~= step.place.name and line.part .. ". " or "") .. (line.note or "")
            if note ~= "" then flow:Gap(2) flow:Text({ text = note, size = Style.size.small, color = "muted", indent = 21 }) end
            flow:Gap(6)
        end
        flow:Gap(6)
        flow:Buttons({ step.place.x and not step.inside and { text = "Show on Map", icon = "map", kind = "primary", action = Nav.ShowOnMap } or false,
            step.buy and { text = "Shopping list", icon = "bag", kind = "primary", action = function() G.Panels.Shopping(false) end } or false,
            { text = "Gear list", icon = "star", action = function() G.Panels.Gear() end },
            step.wing and not step.inside and { text = "Another dungeon", tip = "Puts this one off", action = Engine.Skip } or false,
            { text = "Pause", tip = "Goes back to the normal guide. Start it again from your gear list.", action = G.Gear.Stop } })
    elseif step.type == "data" then
        flow:Buttons({ { text = "Check again", kind = "primary", action = function() G.Start() end } })
    elseif step.type == "finished" or step.type == "level" then
        flow:Buttons({ step.place.x and { text = "Show on Map", icon = "map", kind = "primary", action = Nav.ShowOnMap } or false,
            not step.hunting and { text = "Choose where to go", icon = "map", kind = step.place.x and "normal" or "primary", action = function() G.Panels.Routes() end } or false,
            step.hunting and { text = "Stop hunting", action = Engine.StopHunting } or false,
            Engine.onlySkipped and { text = "Bring back skipped", action = Engine.RestoreSkipped } or false })
    elseif step.type == "spot" then
        flow:Buttons({ { text = "Done here", icon = "logo", kind = "primary", tip = "Goes back to what Guided was doing", action = Engine.EndSpot },
            { text = "Show on Map", icon = "map", action = Nav.ShowOnMap } })
    elseif step.type ~= "loading" then
        flow:Buttons({
            step.type ~= "tidy" and { text = "Show on Map", icon = "map", kind = "primary", off = not step.place.x, action = Nav.ShowOnMap } or false,
            extras() and { text = "Why?", kind = Main.open.why and "help" or "normal", action = toggle("why") } or false,
            extras() and step.quest and { text = "More", kind = Main.open.more and "help" or "normal", action = toggle("more") } or false,
            step.journey and { text = "Pause journey", tip = "Goes back to the normal guide. Start it again from the zone bar, Journeys.", action = G.Journeys.Stop } or false,
            step.trip and { text = "End this trip", tip = "Goes back to the normal guide. You keep your quests.", action = G.Dungeons.Stop } or false,
        })
    end
    if extras() and Main.open.why and step.type ~= "loading" and step.type ~= "data" then
        flow:Gap(12) flow:Line() flow:Gap(11)
        flow:Text({ text = Text.Why(step), size = Style.size.small, color = "soft" })
    end
    if extras() and Main.open.more and step.quest then
        local id = step.quest
        flow:Gap(12) flow:Line() flow:Gap(11)
        flow:Buttons({
            { text = "Skip for now", action = function() Main.open.more = false Main.TrySkip() end },
            { text = "Do something else", action = go("choices") },
            step.type == "accept" and { text = "It isn't here", tip = Engine.CanTellMissing(step) and "Hide this quest and pick another" or "Go to the spot first", off = not Engine.CanTellMissing(step), action = function() Main.open.more = false Engine.MarkMissing(id) end } or false,
            { text = "I've already done this", tip = "Use this if Guided missed it", action = function() Main.open.more = false Engine.MarkDone(id) end },
        })
    end
    flow:Close()
end

-- Skipping something other quests depend on gets a gentle check first.
function Main.TrySkip()
    local step = Engine.Shown()
    local blocks = step and not Engine.ComesBack(step) and Engine.Blocks(step) or 0
    if blocks > 0 and not Engine.reviewing then Main.view = "skip" Main.Draw() else Engine.Forward() end
end

------------------------------------------------------------------------------------ the views

local views = {}

function views.step(flow)
    local step, reviewing = Engine.Shown()
    if G.char.paused then
        flow:Open({ fill = "raised", stripe = "muted", pad = 14 })
        flow:Text({ text = "Guided is paused", size = Style.size.objective, weight = "bold" })
        flow:Gap(7)
        flow:Text({ text = "Your place is saved. Explore as much as you like.", color = "soft" })
        flow:Gap(12)
        flow:Buttons({ { text = "Continue", kind = "primary", action = function() G.char.paused = false Engine.Rethink("resumed") end } })
        flow:Close()
        return
    end
    if step.type == "idle" and not reviewing then
        flow:Open({ fill = "raised", stripe = "accent", pad = 14 })
        flow:Text({ text = step.title, size = Style.size.objective, weight = "bold" })
        flow:Gap(7)
        flow:Text({ text = Text.For(step), color = "soft" })
        flow:Gap(12)
        flow:Buttons({ { text = "Pick Quest", icon = "list", kind = "primary", action = go("pick") }, { text = "Journeys", icon = "star", action = function() G.Panels.Journeys() end } })
        flow:Close()
        return
    end
    local offer = not reviewing and G.Duo.Offer()
    if offer then
        flow:Open({ edge = "accent", edgeAlpha = 0.6, pad = 14 })
        flow:Text({ text = ("Play together with %s?"):format(offer), size = Style.size.title, weight = "semibold" })
        flow:Gap(5)
        flow:Text({ text = "One plan for both of you. Shares your level, class and quests with your group.", size = Style.size.small, color = "soft" })
        flow:Gap(11)
        flow:Buttons({ { text = "Play together", kind = "primary", action = G.Duo.Accept }, { text = "Not now", action = G.Duo.Refuse } })
        flow:Close() flow:Gap(10)
    end
    local duo = not reviewing and G.Duo.View()
    if duo then
        flow:Open({ pad = 12, padY = 9, edge = duo.on and "accent" or "border", edgeAlpha = duo.on and 0.4 or 1 })
        flow:Icon("talk", 14, duo.on and "accent" or "muted", 0, 1)
        if duo.count then flow:Text({ text = ("%d for both"):format(duo.count), size = Style.size.small, weight = "semibold", color = "accent", align = "RIGHT", float = true }) end
        flow:Text({ text = duo.title, size = Style.size.small, weight = "semibold", indent = 23, right = duo.count and 84 or 0 })
        if duo.note then flow:Gap(3) flow:Text({ text = duo.note, size = Style.size.small, color = "soft", indent = 23 }) end
        flow:Close() flow:Gap(10)
    end
    if Main.welcome and not reviewing and step.quest then
        flow:Open({ fill = "accent", fillAlpha = 0.09, edge = "accent", edgeAlpha = 0.35, pad = 12, padY = 10 })
        flow:Icon("close", 12, "muted", flow.box.width - 12, 1)
        flow:Text({ text = Main.welcome, size = Style.size.small, color = "soft", right = 22 })
        flow.box.frame.action = function() Main.welcome = nil Main.Draw() end
        flow.box.frame:EnableMouse(true)
        flow.box.frame.hot = "raised"
        flow:Close() flow:Gap(10)
    end
    if State.inDungeon and step.type ~= "dungeon" and not (step.type == "gear" and step.inside) then
        flow:Open({ pad = 12, padY = 10, edge = "accent", edgeAlpha = 0.4 })
        flow:Text({ text = "You're in a dungeon. Your outdoor place is saved and I'll catch up when you leave.", size = Style.size.small, color = "soft" })
        flow:Close() flow:Gap(10)
    end
    local s = Engine.suggestion
    if s and not reviewing then
        flow:Open({ edge = "accent", edgeAlpha = 0.6, pad = 14 })
        flow:Text({ text = "Ready for a new place?", size = Style.size.title, weight = "semibold" })
        flow:Gap(5)
        flow:Text({ text = ("%s has %s."):format(s.name, s.reasons[1]), size = Style.size.small, color = "soft" })
        if Main.open.reason then flow:Gap(5) flow:Text({ text = "Also: " .. table.concat(s.reasons, ", ", 2) .. ". Levels " .. s.low .. " to " .. s.high .. ".", size = Style.size.small, color = "soft" }) end
        flow:Gap(11)
        flow:Buttons({ { text = "Switch Route", kind = "primary", action = function() Engine.SetRoute(s.map) end },
            { text = "Stay Here", action = function() Engine.Decline(s.map) end }, { text = "Why?", action = toggle("reason") } })
        flow:Close() flow:Gap(10)
    end
    -- An item in the bags that starts a quest.
    local found = not reviewing and G.Data.carried[1]
    if found then
        flow:Open({ edge = "warning", edgeAlpha = 0.6, pad = 12, padY = 10 })
        flow:Text({ text = "YOU FOUND A QUEST", size = Style.size.label, weight = "semibold", color = "warning" })
        flow:Gap(6)
        flow:Icon("bag", 13, "warning", 0, 1)
        flow:Text({ text = ("Open your bags and right-click %s to start “%s”."):format(found.itemName or "the item", found.questName) .. (G.Journeys.Tag(found.quest) and Style.Hex("warning") .. " " .. G.Journeys.Tag(found.quest) .. ".|r" or ""), size = Style.size.small, indent = 21 })
        flow:Close() flow:Gap(10)
    end
    card(flow, step, reviewing)
    local hint = not reviewing and not found and step.finds and step.finds[1]
    if hint then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = "WATCH FOR THIS DROP", size = Style.size.label, weight = "semibold", color = "muted" })
        for _, find in ipairs(step.finds) do
            flow:Gap(6)
            flow:Icon("bag", 13, "warning", 0, 1)
            flow:Text({ text = ("%s. It can drop here and starts “%s”."):format(find.itemName or "A quest item", find.questName), size = Style.size.small, color = "soft", indent = 21 })
        end
        flow:Close()
    end
    local hunt = not reviewing and Engine.hunt
    if hunt then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = "OR STAY IN " .. (API.MapName(State.map) or "THIS ZONE"):upper(), size = Style.size.label, weight = "semibold", color = "muted" })
        flow:Gap(6)
        flow:Text({ text = ("%s, %s."):format(hunt.name, hunt.low == hunt.high and "level " .. hunt.high or ("levels %d to %d"):format(hunt.low, hunt.high)), size = Style.size.small, color = "soft" })
        flow:Gap(9)
        flow:Buttons({ { text = "Stay here and hunt", icon = "fight", action = Engine.Hunt } })
        flow:Close()
    end
    if reviewing or not step.quest and step.type ~= "dead" then flow:Gap(0) end
    if not reviewing and #step.nearby > 0 then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = "WHILE YOU'RE THERE", size = Style.size.label, weight = "semibold", color = "muted" })
        for _, other in ipairs(step.nearby) do
            flow:Gap(6)
            flow:Icon(Main.IconFor(other), 13, "soft", 0, 1)
            flow:Text({ text = other.title .. (other.part and Style.Hex("warning") .. "  " .. other.part .. "|r" or ""), size = Style.size.small, color = "soft", indent = 21, tip = Text.Hover(other.quest) })
        end
        flow:Close()
    end
    local picked = G.Duo.Leads() and G.Duo.wanted
    if (G.char.following or picked) and not G.char.spot and not reviewing then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = picked and "You're both staying with one quest." or "You're staying with one quest.", size = Style.size.small, color = "soft" })
        flow:Gap(9)
        flow:Buttons({ { text = picked and "Back to the plan" or Engine.Rests() and "Stop following it" or "Back to the route", icon = "logo", action = Engine.Unfollow } })
        flow:Close()
    end
    local passing = not reviewing and G.Safe("on the way", G.Way.Passing, step) or {}
    if #passing > 0 then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = "ON YOUR WAY", size = Style.size.label, weight = "semibold", color = "muted" })
        for _, goal in ipairs(passing) do
            flow:Gap(6)
            flow:Icon(targetIcons[goal.type] or "target", 13, "soft", 0, 1)
            if goal.amount then flow:Text({ text = goal.amount, size = Style.size.small, weight = "semibold", align = "RIGHT", float = true }) end
            flow:Text({ text = goal.title, size = Style.size.small, color = "soft", indent = 21, right = 48 })
        end
        flow:Close()
    end
    local town = not reviewing and Help.TownList()
    if town then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = "BEFORE YOU LEAVE TOWN", size = Style.size.label, weight = "semibold", color = "muted" })
        for _, line in ipairs(town) do
            flow:Gap(6)
            flow:Icon("bag", 13, "soft", 0, 1)
            flow:Text({ text = line, size = Style.size.small, color = "soft", indent = 21 })
        end
        flow:Close()
    end
    local buy = not reviewing and G.Shop.Here() and G.Safe("shopping", G.Shop.Missing) or 0
    if buy > 0 then
        flow:Gap(10)
        flow:Buttons({ { text = ("Shopping list (%d)"):format(buy), icon = "bag", tip = "Only what the journey you're on needs: " .. (G.Shop.For() or "") .. ".", action = function() G.Panels.Shopping(false) end } })
    end
    if Help.OfferShorter() and not reviewing then
        flow:Gap(10)
        flow:Open({ pad = 12, padY = 10 })
        flow:Text({ text = "You're getting the hang of this. Would you like shorter instructions?", size = Style.size.small, color = "soft" })
        flow:Gap(9)
        flow:Buttons({ { text = "Yes, shorter", action = function() G.char.detailOffered = true G.settings.detail = "normal" Main.Draw() end },
            { text = "Keep the detail", action = function() G.char.detailOffered = true Main.Draw() end } })
        flow:Close()
    end
    if reviewing then return end
    Nav.stage, Nav.hop = nil, nil
    if step.place.map then
        local stages, confirmed = Travel.Plan(step.place, extras() and Main.open.travel)
        Nav.stage, Nav.hop = stages[1] and stages[1].place, stages[1] and stages[1].hop
        Main.drawnAt = extras() and Main.open.travel and State.north and { State.north, State.west } or nil
        if extras() then flow:Gap(10) end
        if extras() and section(flow, "travel", "walk", "Help me get there") then
            flow:Gap(6)
            flow:Open({ pad = 12 })
            for index, stage in ipairs(stages) do
                local now = index == 1
                if index > 1 then flow:Gap(12) end
                flow:Icon("circle", 24, now and "accent" or "raised", 0, 0)
                flow:Icon(stage.icon, 14, now and "bg" or "soft", 5, 5)
                flow:Text({ text = index .. ".  " .. stage.title, size = Style.size.small, weight = "semibold", color = now and "text" or "soft", indent = 34, lift = 1 })
                if stage.text and stage.text ~= "" then
                    flow:Gap(4)
                    flow:Text({ text = stage.text, size = Style.size.small, color = now and "soft" or "muted", indent = 34 })
                end
            end
            if not confirmed then flow:Gap(10) flow:Text({ text = "I'm not certain about this way.", size = Style.size.small, color = "warning", indent = 34 }) end
            flow:Close()
        end
    end
    -- Help cards are for new players only.
    if not extras() or G.settings.detail ~= "beginner" and not Main.explain then return end
    flow:Gap(8)
    if section(flow, "help", "help", "Beginner help") then
        for index, item in ipairs(Help.List(step)) do
            if index > (Main.allHelp and 99 or 5) then break end
            local open = Main.open["card_" .. item.id]
            flow:Gap(6)
            flow:Open({ pad = 12, padY = 9, hot = "raised", action = function()
                Main.open["card_" .. item.id] = not open
                if not open then Help.Seen(item.id) end
                Main.Draw()
            end })
            flow:Icon(open and "minus" or "plus", 13, "muted", 0, 1)
            flow:Text({ text = item.title, size = Style.size.small, weight = open and "semibold" or "regular", color = open and "text" or "soft", indent = 21 })
            if open then
                flow:Gap(7)
                flow:Text({ text = item.body(), size = Style.size.small, color = "soft", indent = 21 })
                flow:Gap(9)
                flow:Buttons({ { text = "I know this now", icon = "check", tip = "Hide this card. You can bring it back in settings.", action = function() Help.Know(item.id) Main.Draw() end } })
            end
            flow:Close()
        end
        flow:Gap(6)
        flow:Buttons({ { text = Main.allHelp and "Show fewer" or "Show all help", kind = "quiet", action = function() Main.allHelp = not Main.allHelp Main.Draw() end } })
    end
end

function views.lost(flow)
    local step = Engine.step
    local way, yards = Travel.Direction(Nav.Goal())
    flow:Text({ text = "Let's get you back on track", size = Style.size.objective, weight = "bold" })
    flow:Gap(6)
    flow:Text({ text = "Nothing is lost. Your progress is safe.", color = "soft" })
    flow:Gap(12)
    flow:Open({ fill = "raised", stripe = "accent", pad = 14 })
    local function fact(label, value)
        if not value or value == "" then return end
        flow:Text({ text = label, size = Style.size.label, weight = "semibold", color = "muted" })
        flow:Gap(3)
        flow:Text({ text = value })
        flow:Gap(10)
    end
    fact("DO THIS NOW", step.title)
    fact("YOU ARE IN", State.zone)
    if step.place.map then
        local goal = Nav.Goal()
        local spot = goal.x and ("  (%.1f, %.1f)"):format(goal.x, goal.y) or ""
        fact("GO TO", (step.place.name and step.place.name .. ", " or "") .. (API.MapName(step.place.map) or "") .. spot)
        if way then fact("WHICH WAY", ("Head %s, about %s"):format(way, Travel.YardsText(yards))) end
    end
    fact("LOOK FOR", step.land)
    flow:Buttons({ { text = "Show Map", icon = "map", kind = "primary", off = not step.place.x, action = Nav.ShowOnMap },
        { text = "Explain More", action = function() Main.explain, Main.open.why, Main.open.travel, Main.open.help, Main.view = true, true, true, true, "step" Main.Draw() end } })
    flow:Close()
    flow:Gap(10)
    flow:Buttons({ { text = "Do something else", icon = "list", action = go("choices") }, { text = "Find My Place", icon = "logo", action = function() Engine.FindMyPlace() Main.view = "step" Main.Draw() end } })
    if step.quest and not G.settings.tips then
        -- These live under "More" when the extra help is on.
        flow:Gap(8)
        flow:Buttons({ step.type == "accept" and { text = "It isn't here", tip = Engine.CanTellMissing(step) and "Hide this quest and pick another" or "Go to the spot first", off = not Engine.CanTellMissing(step), action = function() Main.view = "step" Engine.MarkMissing(step.quest) end } or false,
            { text = "I've already done this", tip = "Use this if Guided missed it", action = function() Main.view = "step" Engine.MarkDone(step.quest) end } })
    end
    flow:Gap(12)
    flow:Text({ text = "WHERE ARE YOU?", size = Style.size.label, weight = "semibold", color = "muted" })
    flow:Gap(7)
    local function tip(name) return function() Main.tip = name Main.Draw() end end
    flow:Buttons({ { text = "At the docks", action = tip("docks") }, { text = "At a flight master", action = tip("flight") }, { text = "Somewhere else", action = tip("else") } })
    local tips = {
        docks = "If a boat just dropped you in the wrong place, stay on the dock: the same boat usually comes back. A dock guard can tell you where each boat goes.",
        flight = "Right-click the flight master to learn this stop. If the place you need isn't on their map yet, you'll have to walk there the first time.",
        ["else"] = "Look for a road and follow it to a signpost or town. Guards in towns can mark places on your map. If you're really stuck, your Hearthstone takes you back to your inn.",
    }
    if tips[Main.tip] then flow:Gap(9) flow:Text({ text = tips[Main.tip], size = Style.size.small, color = "soft" }) end
end

local function questRow(flow, action, chosen, onClick)
    flow:Open({ pad = 12, padY = 10, hot = "raised", edge = chosen and "accent" or nil, action = onClick })
    flow:Icon(chosen and "check" or Main.IconFor(action), 15, chosen and "accent" or tints[action.type] or "accent", 0, 1)
    flow:Text({ text = action.questName, size = Style.size.small, weight = "semibold", indent = 24 })
    flow:Gap(3)
    local _, where = G.Selector.TravelCost(action.place)
    flow:Text({ text = ({ accept = "New quest", turnin = "Ready to hand in", objective = "In your quest log" })[action.type]
        .. (action.level and action.level > 0 and ", level " .. action.level or "") .. ", " .. where .. (action.group and ", for a group" or ""),
        size = Style.size.small, color = "muted", indent = 24 })
    local part = G.Journeys.Tag(action.quest)
    if part then flow:Gap(2) flow:Text({ text = part, size = Style.size.small, weight = "semibold", color = "warning", indent = 24 }) end
    flow:Close()
end

-- Any quest from the log or this zone, chosen by the player.
function views.pick(flow)
    local log, zone = Engine.Pickable()
    flow:Text({ text = "Pick a quest", size = Style.size.objective, weight = "bold" })
    flow:Gap(12)
    if G.char.following then
        flow:Buttons({ { text = Engine.Rests() and "Stop following my quest" or "Let Guided choose again", icon = "logo", action = function() Main.view = "step" Engine.Unfollow() end } })
        flow:Gap(14)
    end
    local function list(title, quests, empty)
        flow:Text({ text = title, size = Style.size.label, weight = "semibold", color = "muted" })
        flow:Gap(8)
        for _, action in ipairs(quests) do
            questRow(flow, action, action.quest == G.char.following, function() Main.view = "step" Engine.Follow(action.quest) end)
            flow:Gap(7)
        end
        -- The (0) says enough, unless there is a reason the player can do something about.
        if #quests == 0 and empty then flow:Text({ text = empty, size = Style.size.small, color = "soft" }) end
        flow:Gap(9)
    end
    -- What can be handed in or worked on right here comes first, then new quests, then the rest of the log.
    local here, away, name = {}, {}, (API.MapName(State.map) or "THIS ZONE"):upper()
    for _, kind in ipairs({ "turnin", "objective" }) do
        for _, action in ipairs(log) do
            if action.type == kind then
                local into = action.place and action.place.map == State.map and here or away
                into[#into + 1] = action
            end
        end
    end
    if #here > 0 then list(("YOUR QUESTS IN %s (%d)"):format(name, #here), here) end
    list(("NEW IN %s (%d)"):format(name, #zone), zone,
        Engine.logFull and "Your quest log is full. Hand in or drop a quest to see new ones."
        or Data.status ~= "ready" and "New quests need the free QuestieDB addon." or nil)
    if #away > 0 then list(("YOUR QUESTS ELSEWHERE (%d)"):format(#away), away) end
end

function views.choices(flow)
    flow:Text({ text = "What would you like to do?", size = Style.size.objective, weight = "bold" })
    flow:Gap(6)
    flow:Text({ text = "Pick anything. The rest will wait.", color = "soft" })
    flow:Gap(12)
    local shown = 0
    for _, action in ipairs(Engine.options) do
        if shown >= 6 then break end
        if not (Engine.step and action.key == Engine.step.key) and action.score > -60 then
            shown = shown + 1
            questRow(flow, action, false, function() Main.view, Main.open.more = "step", false Engine.Pick(action.key) end)
            flow:Gap(7)
        end
    end
    if shown == 0 then flow:Text({ text = "There's nothing else nearby right now. Try another route.", color = "soft" }) flow:Gap(10) end
    flow:Buttons({ { text = "See all routes", icon = "map", action = function() G.Panels.Routes() end } })
end

function views.skip(flow)
    local step = Engine.step
    local blocks = Engine.Blocks(step)
    flow:Text({ text = "Skip this one?", size = Style.size.objective, weight = "bold" })
    flow:Gap(7)
    flow:Text({ text = ("%d later quest%s need%s “%s” first, so %s won't appear until you come back to it."):format(blocks, blocks == 1 and "" or "s", blocks == 1 and "s" or "", step.questName, blocks == 1 and "it" or "they"), color = "soft" })
    flow:Gap(12)
    flow:Buttons({ { text = "Keep it", kind = "primary", action = go("step") }, { text = "Skip for now", action = function() Main.view = "step" Engine.Skip() end } })
end

function views.reset(flow)
    flow:Text({ text = "Reset this character's progress?", size = Style.size.objective, weight = "bold" })
    flow:Gap(7)
    flow:Text({ text = "This clears Guided's notes: skipped steps, chosen route and learned tips. Your real quests are not touched.", color = "soft" })
    flow:Gap(12)
    flow:Buttons({ { text = "Keep everything", kind = "primary", action = go("step") }, { text = "Reset progress", kind = "danger", action = function() G.ResetCharacter() Main.view = "setup" Engine.Rethink("reset") end } })
end

-- First run: six quick questions, then straight to the first step.
function views.setup(flow)
    local function question(title, options, current, set)
        flow:Text({ text = title, size = Style.size.title, weight = "semibold" })
        flow:Gap(8)
        local list = {}
        for _, option in ipairs(options) do
            list[#list + 1] = { text = option[1], kind = current == option[2] and "help" or "normal", icon = current == option[2] and "check" or nil,
                action = function() set(option[2]) Main.ApplyLook() end }
        end
        flow:Buttons(list)
        flow:Gap(16)
    end
    flow:Text({ text = "Welcome!", size = 20, weight = "bold" })
    flow:Gap(6)
    flow:Text({ text = "I'll show you one thing to do at a time. Seven quick questions first. You can change these later.", color = "soft" })
    flow:Gap(16)
    question("Have you played before?", { { "I'm new", "beginner" }, { "A little", "normal" }, { "A lot", "experienced" } }, G.settings.detail, G.SetDetail)
    question("Want extra help on screen?", { { "Yes, show help", true }, { "Keep it simple", false } }, G.settings.tips, function(v) G.settings.tips = v end)
    question("Who are you playing with?", { { "On my own", false }, { "With someone", true } }, G.char.prefs.group, function(v) G.char.prefs.group = v end)
    question("How big should the arrow be?", G.Arrow.sizes, G.settings.arrowSize, function(v) G.settings.arrow, G.settings.arrowSize = true, v end)
    question("Should I accept the quests I suggest for you?", { { "No, I'll do it", false }, { "Yes, accept them", true } }, G.settings.autoAccept, function(v) G.settings.autoAccept = v end)
    question("Hide the game's own quest list?", { { "No, keep it", false }, { "Yes, hide it", true } }, G.settings.hideTracker, function(v) G.settings.hideTracker = v API.UpdateGameTracker() G.MapPins.Draw() end)
    question("Is this text easy to read?", { { "Yes", 1 }, { "Make it bigger", 1.2 } }, G.settings.text, function(v) G.settings.text = v end)
    flow:Buttons({ { text = "Show me what to do", kind = "primary", action = function() G.char.setup = true Main.view = "step" Engine.Rethink("setup") end } })
end

--------------------------------------------------------------------------------------- the frame

local function build()
    frame = W.Window("GuidedMainWindow", G.settings.width)
    Main.frame = frame
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT") head:SetPoint("TOPRIGHT") head:SetHeight(44)
    frame.logo = W.Icon(head, "logo", 20, "accent")
    frame.logo:SetPoint("LEFT", 14, 0)
    frame.title = W.Label(head, Style.size.title, "bold")
    frame.title:SetPoint("LEFT", 41, 0)
    frame.title:SetText("GUIDED")
    frame.badge = CreateFrame("Frame", nil, head)
    W.Skin(frame.badge, "small")
    frame.level = W.Label(frame.badge, Style.size.label, "semibold", "accent")
    frame.level:SetPoint("CENTER")
    frame.min = W.IconButton(head, "minus", "Make it small", function() if Engine.Idle() then Main.Hide() else Main.SetCompact(true) end end)
    frame.min:SetPoint("RIGHT", -10, 0)
    frame.gear = W.IconButton(head, "gear", "Settings", function() G.Panels.Settings() end)
    frame.gear:SetPoint("RIGHT", -38, 0)
    if G.AIChat then
        frame.ask = G.AIChat.Button(head, true)
        frame.ask:SetPoint("RIGHT", -70, 0)
    end
    frame.pick = W.Button(head)
    W.Movable(frame, head, "window")

    -- Header block and footer have their own flows so only the middle scrolls.
    frame.info = CreateFrame("Frame", nil, frame)
    frame.info:SetPoint("TOPLEFT", Style.pad, -44)
    frame.infoFlow = W.Flow(frame.info)
    frame.foot = CreateFrame("Frame", nil, frame)
    frame.foot:SetPoint("BOTTOMLEFT", Style.pad, 14)
    frame.footFlow = W.Flow(frame.foot)

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip.icon = W.Icon(grip, "grip", 12, "muted")
    grip.icon:SetPoint("CENTER")
    -- Everything inside is laid out again as the corner moves, so the drag shows the finished window.
    local from
    local function cursor()
        local x, y = GetCursorPosition()
        local scale = frame:GetEffectiveScale()
        return x / scale, y / scale
    end
    local function follow()
        local x, y = cursor()
        local width = G.Round(math.min(480, math.max(300, from.width + x - from.x)))
        local down = from.y - y
        -- A sideways drag leaves the height limit alone.
        if math.abs(down) > 12 then from.tall = true end
        local height = from.tall and G.Round(math.min(900, math.max(320, from.height + down))) or G.settings.maxHeight
        if width == G.settings.width and height == G.settings.maxHeight then return end
        G.settings.width, G.settings.maxHeight = width, height
        Main.Draw()
    end
    local function release()
        from = nil
        grip:SetScript("OnUpdate", nil)
    end
    grip:SetScript("OnMouseDown", function()
        if G.settings.locked then return end
        local x, y = cursor()
        from = { x = x, y = y, width = G.settings.width, height = frame:GetHeight() }
        grip:SetScript("OnUpdate", follow)
    end)
    grip:SetScript("OnMouseUp", release)
    grip:SetScript("OnHide", release)
    frame.grip = grip
    Nav.Watch(function(angle, yards)
        if not (frame:IsShown() and distance and Main.view == "step" and not G.char.paused) then return end
        if arrow then
            arrow.icon:SetShown(angle ~= nil)
            if angle then arrow.icon:SetRotation(angle) end
        end
        -- The travel stages mention distances and places, so they are written again as the player moves on.
        local at = Main.drawnAt
        if at and State.north and (State.north - at[1]) ^ 2 + (State.west - at[2]) ^ 2 > 50 ^ 2 then return Main.Draw() end
        local step = Engine.step
        local wait = step and step.type == "objective" and G.Stats.RespawnText(step.target)
        if (wait and true or false) ~= Main.waiting then Main.waiting = wait and true or false return Main.Draw() end
        if respawn and wait then respawn.label:SetText(wait) end
        local _, onWay = Nav.Place()
        distance.label:SetText((onWay or Nav.IsFar()) and "Far away" or yards and Travel.YardsText(yards) or "")
        if stop then stop.label:SetText(onWay and yards and Travel.YardsText(yards) or "") end
    end)
end

function Main.ApplyLook()
    if not frame then return end
    frame:SetScale(G.settings.scale)
    frame.logo:Set("logo", "accent")
    frame.title:Look(nil, nil, "text")
    frame.level:Look(nil, nil, "accent")
    Main.Draw()
    G.Compact.Draw()
    G.Arrow.Draw()
    G.Targets.Draw()
    G.Safe("tags", G.Tags.Draw)
    G.Panels.Redraw()
end

function Main.Draw()
    if not (frame and G.char) or not frame:IsShown() then return end
    if not G.char.setup and Main.view ~= "reset" then Main.view = "setup" end
    if not Engine.step and Main.view ~= "setup" then return end
    local view = views[Main.view] and Main.view or "step"
    local inner = G.settings.width - Style.pad * 2
    frame:SetWidth(G.settings.width)
    frame:Color("bg", "border", G.settings.opacity, 1)
    frame.badge:Color("accent", "accent", 0.12, 0.35)
    frame.level:SetText("Level " .. State.level)
    frame.badge:SetSize(frame.level:GetStringWidth() + 16, 20 * math.max(1, G.settings.text))
    frame.badge:SetPoint("LEFT", frame.title, "RIGHT", 10, 0)
    frame.grip:SetShown(not G.settings.locked)
    local canAsk = G.AIChat and G.AIChat.CanAsk()
    if frame.ask then
        frame.ask:SetShown(canAsk)
        frame.ask:Fit()
    end
    -- "Pick Quest" matters more than the level: the badge shrinks to the number, then goes, before the button loses its words.
    local pick = { kind = view == "pick" and "help" or "normal", tip = "Choose a quest from your log or this zone", action = function() go(Main.view == "pick" and "step" or "pick")() end }
    local space = (canAsk and -frame.ask:GetWidth() - 6 or 0) + G.settings.width - 41 - frame.title:GetStringWidth() - 64 - 16
    local function fits(icon, text)
        pick.icon, pick.text = icon, text
        frame.pick:Setup(pick)
        for _, level in ipairs({ "Level " .. State.level, tostring(State.level) }) do
            frame.level:SetText(level)
            frame.badge:SetWidth(frame.level:GetStringWidth() + 16)
            frame.badge:Show()
            if frame.pick.need + 10 + frame.badge:GetWidth() <= space then return true end
        end
        frame.badge:Hide()
        return frame.pick.need <= space
    end
    if not fits("list", "Pick Quest") and not fits(nil, "Pick Quest") then fits("list") end
    frame.pick:SetSize(frame.pick.need, math.max(24, 20 * G.settings.text))
    frame.pick:ClearAllPoints()
    frame.pick:SetPoint("RIGHT", canAsk and frame.ask or frame.gear, "LEFT", -6, 0)
    frame.pick:SetShown(view ~= "setup" and view ~= "reset" and not G.char.paused)

    local info, top = frame.infoFlow, 48
    info:Start(inner)
    if view ~= "setup" and view ~= "reset" then
        local route = Engine.RouteInfo()
        -- Where the player is, or the route when that is about another zone, and how far along. The route's own name is in the tooltip: some of its steps are in other zones.
        info:Open({ pad = 10, padY = 7, fill = "surface", edgeAlpha = 0.8, hot = "raised", tip = (route.name or route.zone) .. (route.chosen and "\nYour chosen route: " .. route.chosen or "") .. "\nClick to choose a different route", action = function() G.Panels.Routes() end })
        info:Icon("chevron_right", 13, "muted", info.box.width - 13, 0)
        if route.total > 0 then
            local unit = route.guide and "Step" or route.pieces and "Pieces:" or "Quests done:"
            local count = route.guide and math.min(route.done + 1, route.total) or route.done
            info:Text({ text = ("%s %d of %d"):format(unit, count, route.total), size = Style.size.label, color = "muted", align = "RIGHT", right = 18, float = true })
        end
        info:Text({ text = route.journey and route.name or route.guide and route.map ~= State.map and route.zone .. " route" or State.zone or route.zone, size = Style.size.label, color = "muted", right = 138, single = true })
        info:Gap(7)
        info:Bar(route.total > 0 and route.done / route.total or 0, "accent", 4)
        info:Close()
    end
    local infoHeight = info:Finish()
    frame.info:SetSize(inner, math.max(1, infoHeight))
    top = 44 + infoHeight + (infoHeight > 0 and 8 or 2)

    frame.flow:Start(inner)
    frame.flow.box.x = Style.pad
    distance, arrow, respawn, stop, Main.drawnAt = nil, nil, nil, nil, nil
    views[view](frame.flow)
    local content = frame.flow:Finish() + 4

    local foot, bottom = frame.footFlow, 14
    foot:Start(inner)
    if view == "step" and Engine.step.type == "idle" and not Engine.reviewing then
        foot:Gap(0)
    elseif view == "step" then
        local reviewing = Engine.reviewing
        local quest = Engine.step and (Engine.step.quest or Engine.step.type == "flight" or Engine.step.type == "home" or Engine.step.type == "spot" or Engine.step.wing or Engine.step.type == "gear" and Engine.step.later)
        foot:Buttons({
            { text = "Back", icon = "chevron_left", kind = "quiet", off = #Engine.history == 0 or reviewing == 1, tip = "Look at the step before this", action = Engine.Back },
            { text = "I'm Lost", icon = "help", kind = "help", action = function() Main.tip, Engine.reviewing = nil, nil go("lost")() end },
            { text = "Next", icon = "chevron_right", kind = "quiet", off = not reviewing and not quest, tip = reviewing and "Go forward" or "Skip to something else for now", action = Main.TrySkip },
        })
        if G.settings.layerSwap and G.char.setup then
            local words, text, tone, about = G.Layers.View()
            foot:Gap(8)
            foot:Buttons({ { text = words, tip = "Asks for an invite from another layer, then leaves the group by itself", action = G.Layers.Click } })
            if text then foot:Gap(7) foot:Text({ text = text, size = Style.size.small, color = tone, align = "CENTER", tip = about }) end
        end
    elseif view == "lost" or view == "choices" or view == "pick" then
        local idle = Engine.Idle()
        foot:Buttons({ { text = idle and "Close" or "Back to my step", icon = idle and "close" or "chevron_left", kind = view == "lost" and "help" or "normal", action = idle and Main.Hide or go("step") } })
    end
    local footHeight = foot:Finish()
    frame.foot:SetSize(inner, math.max(1, footHeight))
    bottom = footHeight > 0 and footHeight + 24 or 16
    frame:Fit(content, top, bottom, G.settings.maxHeight)
    frame:SetFrameStrata("MEDIUM")
end

-------------------------------------------------------------------------------- show and hide

-- peek: opened by the player while Guided rests. It closes again without a trace.
function Main.UpdateVisibility()
    if not frame then return end
    local idle = Engine.Idle()
    if idle ~= Main.idle then
        if idle then Main.peek, Main.view = false, "step" elseif Main.idle then G.char.hidden = false end
        Main.idle = idle
    end
    local fighting = G.settings.hideInCombat and Main.inCombat
    local visible = not fighting and (idle and Main.peek or not idle and not G.char.hidden)
    G.Safe("map icon", G.MapIcon.Draw)
    frame:SetShown(visible and not G.char.compactMode)
    G.Compact.SetShown(visible and G.char.compactMode)
    Nav.SetActive(visible)
    Main.Draw()
    G.Compact.Draw()
    G.Arrow.Draw()
    G.Targets.Draw()
    G.Safe("tags", G.Tags.Draw)
end
function Main.Show() if Engine.Idle() then return Main.Open("step") end G.char.hidden = false Main.UpdateVisibility() end
function Main.Hide() if Engine.Idle() then Main.peek = false else G.char.hidden = true end Main.UpdateVisibility() end
function Main.Toggle()
    if Engine.Idle() and not Main.peek or not Engine.Idle() and G.char.hidden then Main.Show() else Main.Hide() end
end
function Main.SetCompact(on) G.char.compactMode = on Main.UpdateVisibility() end
function Main.Open(view) G.char.hidden, G.char.compactMode, Main.view = false, false, view Main.idle, Main.peek = Engine.Idle(), true Main.UpdateVisibility() end

function Main.Create()
    if not frame then build() end
    frame:SetScale(G.settings.scale)
    W.Place(frame, "window", 24, -190)
    Main.view = "step"
    local last = G.char.last
    if G.char.setup and last.quest then Main.welcome = ("Welcome back! Last time you finished “%s”. Here's what's next."):format(last.quest) end
end

G.On("SPOT", function()
    local spot = G.Nav.spot
    if spot and G.settings.autoPin then API.SetPin(spot.map, spot.x, spot.y, spot.name) end
    if Main.view == "step" then Main.Draw() end
    G.Safe("map pins", G.MapPins.Draw)
end)
G.On("STEP", function()
    -- A new step closes the small extras so it starts clean, but leaves travel help as it was.
    if Engine.step and Main.stepKey ~= Engine.step.key then
        if Main.stepKey and Main.welcome and Main.stepKey ~= "loading" then Main.welcome = nil end
        Main.stepKey = Engine.step.key
        Main.open.why, Main.open.more, Main.explain = false, false, false
        if G.Nav.IsFar() then Main.open.travel = true end
        if Main.view ~= "setup" and Main.view ~= "reset" and Main.view ~= "pick" then Main.view = "step" end
        if G.settings.autoPin and Engine.step.place.x and Engine.step.quest then API.SetPin(Engine.step.place.map, Engine.step.place.x, Engine.step.place.y, Engine.step.title) end
    end
    if Engine.Idle() ~= Main.idle then Main.UpdateVisibility() end
    G.Safe("map icon", G.MapIcon.Draw)
    Main.Draw()
    G.Compact.Draw()
    G.Arrow.Draw()
    G.Targets.Draw()
    G.Safe("tags", G.Tags.Draw)
    G.Safe("map pins", G.MapPins.Draw)
end)
