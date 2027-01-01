-- Route selection, settings, and the copyable report. All three share one window style.
local _, G = ...
local API, State, Engine, Selector, Data = G.API, G.State, G.Engine, G.Selector, G.Data
local Style, W = G.Style, G.W
local Panels = {}
G.Panels = Panels
local windows, current = {}, nil

local function window(name, title, width)
    local f = windows[name]
    if not f then
        f = W.Window("Guided" .. name, width, "HIGH")
        f.heading = W.Label(f, 16, "bold")
        f.heading:SetPoint("TOPLEFT", 18, -17)
        f.close = W.IconButton(f, "close", "Close", function() f:Hide() end)
        f.close:SetPoint("TOPRIGHT", -12, -12)
        local head = CreateFrame("Frame", nil, f)
        head:SetPoint("TOPLEFT") head:SetPoint("TOPRIGHT", -44, 0) head:SetHeight(48)
        W.Movable(f, head, "panel" .. name)
        G.db["panel" .. name] = {}
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        tinsert(UISpecialFrames, "Guided" .. name) -- Escape closes it
        windows[name] = f
    end
    f.heading:Look()
    f.heading:SetText(title)
    f:SetScale(G.settings.scale)
    f:Color("bg", "border", math.max(G.settings.opacity, 0.96), 1)
    return f
end
function Panels.SettingsOpen() return windows.Settings ~= nil and windows.Settings:IsShown() end
local function draw(f, width, fill)
    f:SetWidth(width)
    f.flow:Start(width - 36)
    f.flow.box.x = 18
    fill(f.flow)
    f:Fit(f.flow:Finish() + 2, 54, 18, 620)
end

------------------------------------------------------------------------------------------ routes

-- Dungeons worth a trip at this level: one button gathers their quests, then leads there and back.
local function dungeonCards(flow, f)
    local trips = G.Dungeons.List()
    if #trips == 0 then flow:Text({ text = "No dungeon has two or more quests for you right now.", color = "soft" }) flow:Gap(9) end
    local need = UnitXPMax and UnitXPMax("player") or 0
    for index, trip in ipairs(trips) do
        if index > 6 then break end
        local mine = G.char.dungeon and G.char.dungeon.name == trip.name
        flow:Open({ pad = 14 })
        if trip.xp > 0 and need > 0 then
            flow:Text({ text = ("%s%d%% of a level"):format(trip.unknown and "over " or "", math.max(1, G.Round(100 * trip.xp / need))), size = Style.size.small, weight = "semibold", color = "success", align = "RIGHT", float = true, lift = 1 })
        end
        flow:Text({ text = trip.name, size = 15, weight = "semibold", right = 130 })
        flow:Gap(4)
        local names = {}
        for _, map in ipairs(trip.zones) do names[#names + 1] = API.MapName(map) end
        flow:Text({ text = ("%d quests, levels %d to %d%s"):format(trip.count, trip.low, trip.high, trip.prepare > 0 and (", plus %d to do first"):format(trip.prepare) or ""), size = Style.size.small, color = "soft" })
        if #names > 0 then flow:Gap(3) flow:Text({ text = "Pick up in " .. table.concat(names, ", ") .. ".", size = Style.size.small, color = "soft" }) end
        if trip.far > 0 then flow:Gap(3) flow:Text({ text = ("%d more left out: too far for what they give."):format(trip.far), size = Style.size.small, color = "muted" }) end
        flow:Gap(11)
        flow:Buttons({ mine and { text = "End this trip", action = function() G.Dungeons.Stop() f:Hide() end } or { text = "Do This Dungeon", action = function() G.Dungeons.Start(trip) f:Hide() end } })
        flow:Close()
        flow:Gap(9)
    end
end

-- Whether a journey wants anything from other players.
local function shops(journey)
    local list = G.Shop.List(journey)
    for _, part in ipairs(list) do if part.title == journey.name:upper() then return true end end
end

-- Attunements and the tier 0.5 set.
-- The gear list of this class, when Guided has one.
local function gearCard(flow, f)
    local guide = G.Gear and G.Gear.Guide()
    if not guide then return end
    local on, early = G.Gear.On(), State.level < guide.level
    local _, have, total = G.Gear.Status()
    flow:Open({ pad = 14, fill = on and "raised" or "surface", edge = on and "accent" or "border", edgeAlpha = on and 0.7 or 1 })
    flow:Text({ text = early and "From level " .. guide.level or ("%d of %d"):format(have, total), size = Style.size.small, weight = "semibold", color = early and "muted" or have == total and "success" or "accent", align = "RIGHT", float = true, lift = 1 })
    flow:Text({ text = guide.name, size = 15, weight = "semibold", right = 110 })
    flow:Gap(4)
    flow:Text({ text = guide.goal, size = Style.size.small, color = "soft" })
    flow:Gap(8)
    flow:Bar(total > 0 and have / total or 0, "accent", 3)
    flow:Gap(11)
    flow:Buttons({ { text = "Choose your gear", icon = "star", action = function() f:Hide() Panels.Gear() end },
        on and { text = "Pause", action = function() G.Gear.Stop() f:Hide() end } or { text = "Start", off = early or have == total, action = function() G.Gear.Start() f:Hide() end } })
    flow:Close()
    flow:Gap(9)
end
local function journeyCards(flow, f)
    gearCard(flow, f)
    local running = G.Journeys.Running()
    for _, journey in ipairs(G.Journeys.List()) do
        local done, now = G.Journeys.Status(journey)
        local mine, first, finished = running == journey, now[1], done == journey.total
        local early = State.level < journey.level
        local shop = not finished and G.Safe("shopping", shops, journey)
        flow:Open({ pad = 14, fill = mine and "raised" or "surface", edge = mine and "accent" or "border", edgeAlpha = mine and 0.7 or 1 })
        flow:Text({ text = finished and "Finished" or early and "From level " .. journey.level or ("%d of %d"):format(done, journey.total), size = Style.size.small, weight = "semibold",
            color = finished and "success" or early and "muted" or "accent", align = "RIGHT", float = true, lift = 1 })
        flow:Text({ text = journey.name, size = 15, weight = "semibold", right = 110 })
        flow:Gap(4)
        flow:Text({ text = journey.goal .. (#journey.places > 0 and " Goes through " .. table.concat(journey.places, ", ") .. "." or "") .. (journey.group and " Bring a group." or ""), size = Style.size.small, color = "soft" })
        if not finished then
            if journey.note then flow:Gap(4) flow:Text({ text = journey.note, size = Style.size.small, color = "muted" }) end
            flow:Gap(8)
            flow:Bar(done / journey.total, "accent", 3)
            if not early and first then
                local quest = Data.Record(first.id)
                local where = quest.start and API.MapName(quest.start.map)
                local gone = G.char.unavailable[first.id]
                flow:Gap(9)
                flow:Text({ text = gone and ("“%s” wasn't offered last time you looked."):format(quest.name) or ("Next: %s%s"):format(quest.name, first.active and ", in your log" or first.why and ", " .. first.why or where and ", " .. where or ""),
                    size = Style.size.small, color = gone and "warning" or "text" })
                flow:Gap(11)
                flow:Buttons({ mine and not gone and { text = "Pause journey", action = function() G.Journeys.Stop() f:Hide() end }
                    or { text = gone and "Look again" or done > 0 and "Continue" or "Start", off = first.why ~= nil and not gone, action = function() G.Journeys.Start(journey) f:Hide() if shop then Panels.Shopping(journey) end end },
                    shop and { text = "Shopping list", icon = "bag", action = function() Panels.Shopping(journey) end } or false })
            elseif shop then
                flow:Gap(11)
                flow:Buttons({ { text = "Shopping list", icon = "bag", action = function() Panels.Shopping(journey) end } })
            end
        end
        flow:Close()
        flow:Gap(9)
    end
    -- Shown again once the game has loaded the items, so the shopping buttons appear.
    if G.Shop.waiting and (f.looks or 0) < 4 then
        f.looks = (f.looks or 0) + 1
        C_Timer.After(1, function() if f:IsShown() and f.journeys then Panels.Routes() end end)
    end
end

local ABOUT = { dungeons = "For a group. Guided collects the quests, takes you there, then hands them in. Experience is for the quests alone.",
    journeys = "Long quest chains with one big reward. Guided leads you through every quest, and marks them wherever you meet one." }
function Panels.Routes()
    local f = window("Routes", "Choose a route", 460)
    if not f:IsShown() or f.first == nil then f.first, f.all = true, false end
    f:Show()
    f.Redraw = Panels.Routes
    draw(f, 460, function(flow)
        flow:Text({ text = f.trips and ABOUT.dungeons or f.journeys and ABOUT.journeys or ("Based on level %d, your finished quests and where you are."):format(State.level), color = "soft" })
        flow:Gap(12)
        local function tab(trips, journeys) return function() f.trips, f.journeys = trips, journeys f.scroll:SetVerticalScroll(0) Panels.Routes() end end
        flow:Buttons({ { text = "Zones", icon = "map", kind = (f.trips or f.journeys) and "normal" or "help", action = tab(false, false) },
            { text = "Dungeons", icon = "fight", kind = f.trips and "help" or "normal", action = tab(true, false) },
            { text = "Journeys", icon = "star", kind = f.journeys and "help" or "normal", action = tab(false, true) } })
        flow:Gap(12)
        if f.trips and Data.status == "ready" then return dungeonCards(flow, f) end
        if f.journeys and Data.status == "ready" then return journeyCards(flow, f) end
        flow:Buttons({ { text = "Find My Place", icon = "logo", kind = "primary", action = function() G.char.route, G.char.guiding = nil, true Engine.FindMyPlace() f:Hide() end },
            { text = "Stay Here", action = function() f:Hide() end },
            { text = "Previous Route", off = #G.char.routeHistory == 0, action = function() Engine.PreviousRoute() Panels.Routes() end } })
        flow:Gap(14)
        if Data.status ~= "ready" then
            flow:Text({ text = Data.status == "loading" and "Still reading the quest list. This takes a few seconds." or "Routes need the free QuestieDB addon.", color = "warning" })
            return
        end
        local partner = G.Duo.Leads()
        if partner then
            flow:Text({ text = ("Guided picks the zone with the most for you and %s. Choosing one here is for you both."):format(partner.name), size = Style.size.small, color = "accent" })
            flow:Gap(12)
        end
        local mine, shown = partner and G.Duo.zone or G.char.route or State.map, 0
        for _, route in ipairs(Selector.Routes()) do
            local isMine = route.map == mine
            if shown >= (f.all and 60 or 5) then break end
            if route.usable or f.all or isMine then
                shown = shown + 1
                flow:Open({ fill = route.recommended and "raised" or "surface", edge = route.recommended and "accent" or "border", edgeAlpha = route.recommended and 0.7 or 1, pad = 14 })
                local tag = route.recommended and "Recommended" or isMine and "You're here now" or nil
                if tag then flow:Text({ text = tag, size = Style.size.label, weight = "semibold", color = route.recommended and "accent" or "muted", align = "RIGHT", float = true, lift = 2 }) end
                flow:Text({ text = route.name, size = 15, weight = "semibold", right = 120 })
                flow:Gap(4)
                local fit = route.difficulty
                local color = fit == "Good fit" and "success" or fit == "Hard" and "error" or fit == "Challenging" and "warning" or "soft"
                flow:Text({ text = ("Levels %d to %d   %s%s|r   %d%% done"):format(route.low, route.high, Style.Hex(color), fit, G.Round(100 * route.finished / route.total)), size = Style.size.small, color = "soft" })
                flow:Gap(8)
                flow:Bar(route.finished / route.total, "accent", 3)
                if f.why == route.map then flow:Gap(9) flow:Text({ text = "Why: " .. table.concat(route.reasons, ", ") .. ".", size = Style.size.small, color = "soft" }) end
                flow:Gap(11)
                flow:Buttons({
                    { text = isMine and "Keep This Route" or "Switch Route", kind = route.recommended and "primary" or "normal", action = function() Engine.SetRoute(route.map) f:Hide() end },
                    { text = "Why This Route?", action = function() f.why = f.why ~= route.map and route.map or nil Panels.Routes() end } })
                flow:Close()
                flow:Gap(9)
            end
        end
        flow:Buttons({ { text = f.all and "Show fewer" or "Show every zone", kind = "quiet", action = function() f.all = not f.all f.first = true Panels.Routes() end } })
    end)
end

-- The same window, open at the journeys.
function Panels.Journeys()
    local f = window("Routes", "Choose a route", 460)
    f.trips, f.journeys = false, true
    Panels.Routes()
end

-------------------------------------------------------------------------------------- gear list

-- Every slot with the piece picked for it. Clicking one shows what else would do.
function Panels.Gear()
    local guide = G.Gear.Guide()
    if not guide then return end
    local f = window("Gear", "Your gear list", 460)
    f:Show()
    f.Redraw = Panels.Gear
    draw(f, 460, function(flow)
        local on, early = G.Gear.On(), State.level < guide.level
        local list, have, total = G.Gear.Status()
        flow:Text({ text = ("%d of %d"):format(have, total), size = Style.size.small, weight = "semibold", color = "accent", align = "RIGHT", float = true })
        flow:Text({ text = guide.name, weight = "semibold", right = 80 })
        flow:Gap(4)
        flow:Text({ text = "Click a slot to pick something else. Hover to see the item.", size = Style.size.small, color = "soft" })
        flow:Gap(10)
        flow:Buttons({ on and { text = "Pause", action = function() G.Gear.Stop() Panels.Gear() end } or { text = early and "From level " .. guide.level or "Start", kind = "primary", off = early or have == total, action = function() G.Gear.Start() Panels.Gear() end },
            { text = "Shopping list", icon = "bag", action = function() Panels.Shopping(guide) end },
            next(G.char.gear and G.char.gear.picks or {}) ~= nil and { text = "Back to the list", tip = "Undoes every change you made here", kind = "quiet", action = function() G.Gear.Reset() Panels.Gear() end } or false })
        local sets = G.Gear.Sets()
        if #sets > 0 then
            flow:Gap(12)
            for _, set in ipairs(sets) do
                local full = set.have >= set.need
                flow:Icon(full and "check" or "warning", 13, full and "success" or "warning", 0, 1)
                flow:Text({ text = ("%s %d/%d: %s"):format(set.name, math.min(set.have, set.need), set.need, set.gives), size = Style.size.small, color = full and "soft" or "warning", indent = 21 })
                flow:Gap(4)
            end
        end
        if guide.note then flow:Gap(4) flow:Text({ text = guide.note, size = Style.size.small, color = "muted" }) end
        flow:Gap(12)
        for _, one in ipairs(list) do
            local slot, id = one.slot, one.id
            local opened, focus = f.slot == slot.key, G.Gear.Focused() == slot.key
            flow:Open({ pad = 12, padY = 9, fill = opened and "raised" or "surface", edge = (opened or focus) and "accent" or "border", hot = "raised", tip = id, action = function() f.slot = not opened and slot.key or nil Panels.Gear() end })
            flow:Text({ text = one.has and "Have it" or not id and "Left out" or focus and "Going for it" or "", size = Style.size.small, weight = "semibold", color = one.has and "success" or focus and "accent" or "muted", align = "RIGHT", float = true })
            flow:Text({ text = slot.name:upper(), size = Style.size.label, weight = "semibold", color = "muted", right = 90 })
            flow:Gap(2)
            flow:Text({ text = id and G.Gear.Item(id)[1] or "Nothing", weight = "semibold", color = id and "text" or "muted" })
            if id and not one.has then flow:Gap(2) flow:Text({ text = G.Gear.How(id), size = Style.size.small, color = "soft" }) end
            if opened then
                if id and G.Gear.Why(id) then flow:Gap(4) flow:Text({ text = G.Gear.Why(id), size = Style.size.small, color = "muted" }) end
                flow:Gap(9)
                flow:Buttons({ id and not one.has and on and { text = focus and "Best order again" or "Get this one first", kind = focus and "help" or "primary", action = function() G.Gear.Focus(slot) Panels.Gear() end } or false,
                    id and (not one.has or G.Gear.Marked(id)) and { text = G.Gear.Marked(id) and "I don't have it" or "I have it", tip = "Guided sees your bags and bank by itself. Use this if it missed it.", action = function() G.Gear.Mark(id) Panels.Gear() end } or false,
                    id and { text = "Leave this slot out", kind = "quiet", action = function() G.Gear.Choose(slot, 0) Panels.Gear() end } or false })
                flow:Gap(10)
                flow:Text({ text = "INSTEAD", size = Style.size.label, weight = "semibold", color = "muted" })
                for _, other in ipairs(G.Gear.Options(slot)) do
                    if other ~= id then
                        local item = G.Gear.Item(other)
                        flow:Gap(6)
                        flow:Open({ pad = 10, padY = 8, fill = "surface", hot = "hover", tip = other, action = function() G.Gear.Choose(slot, other) f.slot = nil Panels.Gear() end })
                        flow:Text({ text = G.Gear.Has(other) and "Have it" or "Pick", size = Style.size.small, weight = "semibold", color = G.Gear.Has(other) and "success" or "accent", align = "RIGHT", float = true })
                        flow:Text({ text = item[1], size = Style.size.small, weight = "semibold", right = 60 })
                        flow:Gap(2)
                        flow:Text({ text = G.Gear.How(other, true) .. " " .. (G.Gear.Why(other) or ""), size = Style.size.small, color = "soft" })
                        flow:Close()
                    end
                end
            end
            flow:Close()
            flow:Gap(7)
        end
    end)
end
function Panels.GearChanged() if windows.Gear and windows.Gear:IsShown() then Panels.Gear() end end

----------------------------------------------------------------------------------- shopping list

function Panels.Shopping(journey)
    local f = window("Shopping", "Shopping list", 340)
    if not f.placed then f.placed = true f:ClearAllPoints() f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 40) end
    -- false: back to the journey being followed
    if journey then f.journey = journey elseif journey == false or not f:IsShown() then f.journey = nil end
    f:Show()
    f.Redraw = function() Panels.Shopping() end
    draw(f, 340, function(flow)
        local list, _, name = G.Shop.List(f.journey)
        local house = G.Shop.open
        local other = f.journey and f.journey ~= (G.Gear and G.Gear.On() or G.Journeys.Running())
        if name then
            flow:Text({ text = (other and "Only for: %s" or G.Gear and G.Gear.On() and "Only for your gear list: %s" or "Only for your journey: %s"):format(name), size = Style.size.small, weight = "semibold", color = "accent" })
            if other then flow:Gap(3) flow:Text({ text = "You're not on this journey right now.", size = Style.size.small, color = "warning" }) end
            flow:Gap(6)
        end
        flow:Text({ text = #list == 0 and (G.Shop.waiting and "Looking up the items..." or name and "Nothing to buy for it right now." or "Pick a journey first. The list only shows what that one needs.")
            or house and "Click an item to search for it. Check the price before you buy." or "From the auction house. Open it to search with one click.", size = Style.size.small, color = "soft" })
        for _, part in ipairs(list) do
            flow:Gap(14)
            flow:Text({ text = part.title, size = Style.size.label, weight = "semibold", color = "muted" })
            flow:Gap(3)
            flow:Text({ text = part.note, size = Style.size.small, color = "muted" })
            for _, quest in ipairs(part.quests) do
                flow:Gap(8)
                flow:Open({ pad = 12, padY = 10 })
                flow:Text({ text = quest.name, size = Style.size.small, weight = "semibold" })
                local find = {}
                for _, item in ipairs(quest.items) do
                    local count = item.need and ("%d/%d"):format(item.have, item.need)
                    if house and not item.done and not item.note then
                        find[#find + 1] = { text = item.name .. (count and "  " .. count or ""), icon = "bag", tip = item.seller and "Also sold by " .. item.seller .. "." or nil, action = function()
                            if not G.Shop.Find(item.name) then G.Print("Open the auction house's Buy tab first, then click the item again.") end
                        end }
                    else
                        flow:Gap(5)
                        flow:Text({ text = count or item.done and "Have it" or "", size = Style.size.small, weight = "semibold", color = item.done and "success" or "soft", align = "RIGHT", float = true })
                        flow:Text({ text = item.name .. (item.note and not item.done and ", " .. item.note or item.seller and not item.done and ", also sold by " .. item.seller or ""), size = Style.size.small, color = item.done and "muted" or "soft", right = 56 })
                    end
                end
                if #find > 0 then flow:Gap(9) flow:Buttons(find) end
                flow:Close()
            end
        end
    end)
    -- Names and amounts the game hadn't loaded yet.
    if G.Shop.waiting and (f.tries or 0) < 5 then
        f.tries = (f.tries or 0) + 1
        C_Timer.After(1, function() if f:IsShown() then G.Safe("shopping", Panels.Shopping) end end)
    elseif not G.Shop.waiting then f.tries = 0 end
end
function Panels.ShoppingChanged() if windows.Shopping and windows.Shopping:IsShown() then Panels.Shopping() end end
function Panels.CloseShopping() if windows.Shopping then windows.Shopping:Hide() end end

---------------------------------------------------------------------------------------- settings

local TABS = { "Guide", "Quests", "Look", "Windows", "Levels", "Reset" }
-- What the tabs say. The short names above are used by the rest of the addon.
local TITLES = { Guide = "Guidance", Look = "Appearance", Windows = "On-Screen Help", AI = "AI Assistant", Levels = "Level History", Reset = "Manage & Reset" }
local pages = {}

function Panels.Settings(tab)
    local f = window("Settings", "Settings", 480)
    if not f.tabs then
        f.tabs = CreateFrame("Frame", nil, f)
        f.tabs:SetPoint("TOPLEFT", 18, -52)
        f.tabFlow = W.Flow(f.tabs)
        -- Hung from its top, so the tabs stay put when a shorter page opens.
        f:ClearAllPoints()
        f:SetPoint("TOP", UIParent, "TOP", 0, -110)
    end
    if tab and tab ~= f.tab then f.scroll:SetVerticalScroll(0) end
    f.tab = tab or f.tab or TABS[1]
    f:Show()
    f.Redraw = function() Panels.Settings() end
    -- Larger text gets a wider window.
    local width = G.Round(480 * math.max(1, 1 + (G.settings.text - 1) * 0.55))
    local list = {}
    for _, name in ipairs(TABS) do
        local red = name == "Reset"
        list[#list + 1] = { text = TITLES[name] or name, kind = f.tab == name and (red and "danger" or "help") or red and "dangerquiet" or "quiet", action = function() Panels.Settings(name) end }
    end
    local inner = width - 36
    f:SetWidth(width)
    f.tabFlow:Start(inner)
    f.tabFlow:Buttons(list)
    f.tabFlow:Gap(8)
    f.tabFlow:Line()
    local height = f.tabFlow:Finish()
    f.tabs:SetSize(inner, height)
    f.flow:Start(inner)
    f.flow.box.x = 18
    pages[f.tab](f.flow, f)
    f:Fit(f.flow:Finish() + 2, 52 + height + 14, 8, 640)
end

local function changed() G.Main.UpdateVisibility() G.Main.ApplyLook() end
local function again() Engine.Rethink("settings") end
-- options: words, value, and what choosing it means
local function choice(flow, title, store, field, options, after)
    flow:Text({ text = title, weight = "semibold" })
    flow:Gap(7)
    local list, note = {}, nil
    for _, o in ipairs(options) do
        local on = store[field] == o[2]
        if on then note = o[3] end
        list[#list + 1] = { text = o[1], kind = on and "help" or "normal", action = function() store[field] = o[2] if after then after() end changed() end }
    end
    flow:Buttons(list)
    if note then flow:Gap(6) flow:Text({ text = note, size = Style.size.small, color = "soft" }) end
    flow:Gap(18)
end
-- rows: title, note, store, field, what to do afterwards
local function switches(flow, rows)
    flow:Open({ pad = 0, padY = 0 })
    for index, row in ipairs(rows) do
        local store, field = row[3], row[4]
        if index > 1 then flow:Line() end
        flow:Open({ pad = 12, padY = 10, fillAlpha = 0, edgeAlpha = 0, hot = "raised", action = function() store[field] = not store[field] if row[5] then row[5]() end changed() end })
        flow:Toggle(store[field])
        flow:Text({ text = row[1], size = Style.size.small, weight = "semibold", right = 48 })
        if row[2] then flow:Gap(2) flow:Text({ text = row[2], size = Style.size.small, color = "soft", right = 48 }) end
        flow:Close()
    end
    flow:Close()
    flow:Gap(18)
end
-- A row with words on top and one button below them.
local function act(flow, title, note, button, run, kind)
    flow:Open({ pad = 12, padY = 11 })
    flow:Text({ text = title, size = Style.size.small, weight = "semibold" })
    flow:Gap(2)
    flow:Text({ text = note, size = Style.size.small, color = "soft" })
    flow:Gap(9)
    flow:Buttons({ { text = button, kind = kind, action = run } })
    flow:Close()
    flow:Gap(8)
end

-- For parts that aren't in every version of Guided.
function Panels.AddPage(name, at, page)
    table.insert(TABS, at, name)
    pages[name] = function(flow) page(flow, switches, choice, act) end
end

local function heading(flow, words) flow:Text({ text = words, weight = "semibold" }) flow:Gap(7) end

function pages.Guide(flow)
    local s = G.settings
    heading(flow, "Playing with someone")
    switches(flow, { { "Play together", "One plan for two. Turn it on for both of you, then group up. Shares your level, class and quests with your group.", s, "together", G.Duo.Switched } })
    choice(flow, "Guide detail", s, "detail", { { "Beginner", "beginner", "Explains each step, including the basics." }, { "Standard", "normal", "Clear directions with fewer explanations." },
        { "Experienced", "experienced", "Only the essential instructions. Also turns Step explanations off." } }, function() G.SetDetail(s.detail) end)
    choice(flow, "Zone changes", s, "switching", { { "Ask first", "ask", "The written route goes on by itself. Other zones are only suggested." }, { "Automatic", "auto", "Moves on to the recommended route by itself." },
        { "Stay here", "manual", "Keeps following your current route." } })
    heading(flow, "Help while playing")
    switches(flow, {
        { "Step explanations", "Buttons on each step: Why?, More, and Help me get there.", s, "tips" },
        { "Along the way", "Quest targets you pass before the next stop.", s, "onTheWay" },
        { "Town reminders", "Repair, sell, train, and buy what a later quest needs.", s, "checklist" },
        { "Shopping list", "What to buy for your journey or gear list, when you visit the auction house.", s, "shopping" },
    })
    heading(flow, "Notifications")
    switches(flow, {
        { "Update notifications", "When someone in your group or guild has a newer version. Shares only your version number.", s, "updates" },
        { "Journey announcements", "When you can start an attunement or Tier 0.5.", s, "journeyNews" },
        { "Quest milestones", "Celebrates every 10 completed quests.", s, "milestones" },
    })
end
function pages.Quests(flow)
    local s, mine = G.settings, G.char.prefs
    heading(flow, "Quests to include")
    switches(flow, { { "Include group quests", "Quests meant for several players.", mine, "group", again }, { "Include dungeon quests", "In your regular route too, not only on a dungeon trip.", mine, "dungeons", again } })
    choice(flow, "Higher-level quests", mine, "harder", { { "2 levels", 2, "Up to 2 levels above you. Hunting or another zone comes sooner." }, { "3 levels", 3, "Up to 3 levels above you, once the easier ones run out." },
        { "4 levels", 4, "Up to 4 levels above you, once the easier ones run out." }, { "5 levels", 5, "Up to 5 levels above you. Turn it down if your class struggles alone." } }, function() G.char.stretch, G.char.stretchBy = nil, nil again() end)
    heading(flow, "Automation")
    switches(flow, {
        { "Automatic quest pickup", "Accepts quests Guided recommends, never escorts. Hold Shift to review first.", s, "autoAccept" },
        { "Automatic turn-ins", "Hands in completed quests. Waits if there's a reward to choose.", s, "autoTurnIn" },
    })
    heading(flow, "Tracking")
    switches(flow, {
        { "Personal drop rates", "How often quest items drop for you. Shows after 5 kills alone.", s, "dropRate" },
        { "Respawn tracking", "How long quest enemies take to come back. Measured as you play.", s, "respawnTimer" },
    })
end
function pages.Look(flow)
    local s = G.settings
    choice(flow, "Text size", s, "text", { { "Small", 0.9 }, { "Standard", 1 }, { "Large", 1.2 }, { "Extra Large", 1.4 } })
    choice(flow, "Interface scale", s, "scale", { { "80%", 0.8, "The size of Guided's windows." }, { "100%", 1, "The size of Guided's windows." }, { "115%", 1.15, "The size of Guided's windows." }, { "130%", 1.3, "The size of Guided's windows." } })
    choice(flow, "Background opacity", s, "opacity", { { "Solid", 1 }, { "Slightly transparent", 0.97 }, { "Transparent", 0.8 } })
    switches(flow, { { "High contrast", "Brighter text and clearer borders.", s, "contrast" }, { "Button sounds", "A sound when you click Guided's buttons.", s, "sounds" } })
end
function pages.Windows(flow)
    local s = G.settings
    heading(flow, "Arrow and targets")
    local rows = {
        { "Direction arrow", "Points toward your next objective. Drag it anywhere.", s, "arrow" },
        { "Target buttons", "Click a name to target a quest enemy or NPC and mark it.", s, "targets" },
        { "Quest item buttons", "Items your quests need you to use, one click away.", s, "questItems" },
    }
    if s.targets and C_Ping then table.insert(rows, 3, { "Target pings", "Also pings the target you clicked, if it's alive.", s, "targetPing" }) end
    switches(flow, rows)
    if s.arrow then choice(flow, "Arrow size", s, "arrowSize", G.Arrow.sizes) end
    heading(flow, "Map & minimap")
    switches(flow, {
        { "Quest pins", "Blue pins for your quests on zone maps. The big one is your current step. Right-click one to pick it.", s, "mapPins", G.MapPins.Draw },
        { "Quest spawns on the map", "Red dots where quest enemies can appear. They show even when none is there right now.", s, "mapDots", G.MapPins.Draw },
        { "Quest spawns on the minimap", "The same, around you.", s, "miniDots", G.MapPins.Draw },
        { "WoW's own map pin", "Moves it to each step too. Replaces one you placed.", s, "autoPin" },
    })
    heading(flow, "In the world")
    local world = { { "Quest nameplates", "Your progress above quest enemies and NPCs. Needs the game's nameplates.", s, "tags" } }
    if G.Tags.CanSparkle() then table.insert(world, 1, { "Quest item sparkles", "The game's own, on objects to loot or use. Turning it off needs a game restart.", s, "sparkles", G.Tags.SetSparkle }) end
    if G.Tags.CanPoint() then table.insert(world, 1, { "Interaction arrow", "Above the nearest quest object you can use. Needs “Enable Interact Key” in the game's Controls options.", s, "objectArrow", G.Tags.Near }) end
    if G.Tags.CanOutline() then table.insert(world, 1, { "Quest outlines", "The game's own glow around quest goals, your mouseover and your target.", s, "outline", G.Tags.SetOutline }) end
    switches(flow, world)
    heading(flow, "Layers")
    switches(flow, {
        { "Layer switching", "Shows “No mobs? Swap layers”. One click asks other players for an invite to their layer, then leaves the group.", s, "layerSwap", G.Main.Draw },
        { "Help others switch layers", "Invites Guided users who ask to your layer, while you're solo.", s, "layerHost" },
    })
    heading(flow, "Windows")
    switches(flow, {
        { "Hide default quest tracker", "WoW's list on the right, and its quest buttons on the map. Usable quest items are still in your bags.", s, "hideTracker", function() API.UpdateGameTracker() G.MapPins.Draw() end },
        { "Lock windows", "Guided's windows and arrow can't be moved. Clicks go through the arrow.", s, "locked" },
        { "Hide during combat", "Hides the guide window while you fight.", s, "hideInCombat" },
        { "Rest at level 60", "With no quest or journey picked, Guided waits as an icon on the minimap.", s, "rest", function() Engine.Rethink("rest") G.Main.UpdateVisibility() end },
    })
end
-- How long each level took, newest first.
function pages.Levels(flow)
    local list, longest = G.LevelTimes.List(), 1
    for _, row in ipairs(list) do longest = math.max(longest, row.seconds) end
    flow:Text({ text = "Time per level", weight = "semibold" })
    flow:Gap(9)
    local part = false
    for _, row in ipairs(list) do
        part = part or row.part
        flow:Text({ text = G.LevelTimes.Text(row.seconds) .. (row.part and "+" or ""), size = Style.size.small, weight = "semibold", align = "RIGHT", float = true })
        flow:Text({ text = row.now and "Current level (" .. row.level .. ")" or "Level " .. row.level, size = Style.size.small, color = row.now and "accent" or "soft", right = 110, single = true })
        flow:Gap(5)
        flow:Bar(row.seconds / longest, row.now and "accent" or "muted", 4)
        flow:Gap(11)
    end
    local before = G.char.timesBefore
    if before and before >= 60 then
        flow:Text({ text = G.LevelTimes.Text(before), size = Style.size.small, weight = "semibold", align = "RIGHT", float = true })
        flow:Text({ text = "Time before Guided started tracking", size = Style.size.small, color = "soft", right = 110, single = true })
        flow:Gap(11)
    end
    flow:Gap(4)
    if part or not before then
        act(flow, part and "Earlier time is missing" or "Total time played", part and "Guided wasn't there for all of the level marked +." or "Adds your time before Guided started tracking.", "Show total time played",
            function() if RequestTimePlayed then RequestTimePlayed() end end)
    end
end
function pages.Reset(flow, f)
    act(flow, "Restore skipped quests", "Adds quests you skipped back to the guide.", "Restore quests", Engine.RestoreSkipped)
    act(flow, "Restore help tips", "Shows the help cards you've dismissed.", "Restore tips", function() G.Help.ResetLearning() changed() end)
    act(flow, "Reset window positions", "Puts Guided's windows back to their default place and size.", "Reset windows", function()
        G.ResetWindow() W.Place(G.Main.frame, "window", 24, -190) W.Place(G.Compact.frame, "compact", 24, -190) changed()
    end)
    act(flow, "Pause Guided", "Stops the guide until you resume it.", "Pause", function() G.char.paused = true f:Hide() Engine.Refresh() end)
    act(flow, "Reset character progress", "Clears what Guided saved for this character. Your quests in the game stay. It asks first.", "Reset progress", function() f:Hide() G.Main.Open("reset") end, "danger")
end

------------------------------------------------------------------------------------------ report

function Panels.Report(text)
    local f = window("Report", "Report", 460)
    f.Redraw = nil
    if not f.box then
        f.box = CreateFrame("EditBox", nil, f.body)
        f.box:SetMultiLine(true)
        f.box:SetAutoFocus(false)
        f.box:SetPoint("TOPLEFT", 18, -34)
        f.box:SetScript("OnEscapePressed", function() f:Hide() end)
    end
    f:Show()
    Style.Font(f.box, 12, "regular", "soft")
    f.box:SetSize(424, 400)
    f.box:SetText(text)
    local _, lines = text:gsub("\n", "")
    draw(f, 460, function(flow)
        flow:Text({ text = "Press Ctrl+C to copy. It doesn't contain your name or realm.", color = "soft" })
        flow:Gap(lines * 16 + 60)
    end)
    f.box:SetFocus()
    f.box:HighlightText()
end

function Panels.Redraw()
    for _, f in pairs(windows) do if f:IsShown() and f.Redraw then f.Redraw() end end
end

-- An entry in the game's own AddOns settings that simply opens ours.
function Panels.RegisterWithGame()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then G.missing["Settings"] = true return end
    local page = CreateFrame("Frame")
    page:Hide()
    local b = W.Button(page)
    b:SetSize(220, 34)
    b:SetPoint("TOPLEFT", 16, -16)
    b:Setup({ text = "Open Guided settings", kind = "primary", action = function() if SettingsPanel then HideUIPanel(SettingsPanel) end Panels.Settings() end })
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, "Guided"))
end
