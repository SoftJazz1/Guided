-- Blue pins on the world map: where every quest in the log happens, with the current step's pin larger.
-- They are Guided's own frames laid over the map. The game's quest buttons are only made invisible, and only when
-- the player hides the game's quest list; the areas are still drawn by the game.
local _, G = ...
local Engine, Tracker, Data, Style, W, API = G.Engine, G.Tracker, G.Data, G.Style, G.W, G.API
local Pins = { list = {}, spots = {}, shown = 0 }
G.MapPins = Pins
local SIZE, CURRENT, CLOSE = 30, 42, 13 -- on screen; pins closer than CLOSE become one
local ICONS = { talk = "talk", kill = "target", use = "bag", gather = "bag", loot = "bag", buy = "bag", visit = "flag", turnin = "turnin", accept = "accept", flight = "flight", home = "home", spot = "flag" }
local holder
local veiled = {} -- the game's buttons made invisible, to be put back

function Pins.On() return holder ~= nil and G.settings.mapPins and G.char ~= nil and G.char.setup and not G.char.paused end

-- Every place worth a pin: { place, title, note, icon, current }
local function gather()
    local spots, step = {}, Engine.step
    local known, quest = {}, nil
    local function add(place, title, note, icon, current)
        if place and place.x and place.map then
            spots[#spots + 1] = { place = place, title = title, note = note, icon = icon, current = current, quest = quest }
            if quest then known[quest] = true end
        end
    end
    if Data.status == "ready" and step and step.place then
        quest = step.quest
        local goal = G.Nav.Goal()
        add(goal, step.title or step.place.name, step.place.name, ICONS[step.type == "objective" and step.target and step.target.type or step.type] or "target", true)
        local stop = G.Nav.Place()
        if stop and stop ~= goal then add(stop, stop.name or "On the way", "On the way", "walk", true) end
    end
    for id, info in pairs(Data.status == "ready" and Tracker.log or {}) do
        quest = id
        if info.ready then
            local who = Data.Finisher(id)
            add(who, info.title, who and who.name and "Hand in to " .. who.name or "Hand in", "turnin")
        else
            for index, objective in ipairs(info.objectives or {}) do
                if not objective.finished then
                    local target = Data.TargetFor(id, objective, index)
                    add(target and target.place, info.title, objective.text, target and ICONS[target.type] or "target")
                end
            end
        end
    end
    -- The current one first, so it keeps its place and others join it. Then a steady order.
    table.sort(spots, function(a, b)
        if (a.current or false) ~= (b.current or false) then return a.current == true end
        if a.title ~= b.title then return (a.title or "") < (b.title or "") end
        return (a.note or "") < (b.note or "")
    end)
    Pins.spots, Pins.known = spots, known
end

------------------------------------------------------------- the game's quest buttons and quest areas

function Pins.Veil() return Pins.On() and G.settings.hideTracker == true end
-- The game remakes its buttons all the time, so this looks again on every frame the map is open. A quest Guided
-- has no place for keeps its button.
local function veil()
    if not WorldMapFrame.EnumeratePinsByTemplate then return end
    local on = Pins.Veil()
    for pin in WorldMapFrame:EnumeratePinsByTemplate("QuestPinTemplate") do
        local hide = on and pin.GetQuestID and Pins.known and Pins.known[pin:GetQuestID()] or false
        if hide then
            veiled[pin] = true
            if pin:GetAlpha() > 0 then pin:SetAlpha(0) end
            if pin:IsMouseEnabled() then pin:EnableMouse(false) end
        elseif veiled[pin] then
            veiled[pin] = nil
            pin:SetAlpha(1)
            pin:EnableMouse(true)
        end
    end
end
-- The game shades the area of the one quest it tracks, on the map and the minimap. That quest is normally picked in the
-- list or with the buttons hidden above, so Guided picks it: the current quest, or the closest one with work in this zone.
function Pins.Track()
    if not Pins.Veil() or Data.status ~= "ready" then return end
    local now = API.Call("C_SuperTrack.GetSuperTrackedQuestID") or 0
    -- A waypoint or a place the player follows with the game's own marker is left alone.
    if now == 0 and API.Call("C_SuperTrack.IsSuperTrackingAnything") then return end
    local step, want, best = Engine.step, nil, nil
    if step and step.quest and Tracker.log[step.quest] then want = step.quest else
        for _, action in ipairs(Engine.options or {}) do
            if action.type == "objective" and action.place and action.place.map == G.State.map and Tracker.log[action.quest] then
                if action.quest == now then return end
                local yards = G.State.DistanceTo(action.place) or 1e5
                if not best or yards < best then want, best = action.quest, yards end
            end
        end
    end
    if want and want ~= now then API.Call("C_SuperTrack.SetSuperTrackedQuestID", want) end
end
-- The areas of the quests under the mouse, as with the game's own buttons: drawn by the map's own area layer, next to the
-- one of the tracked quest. The map clears them whenever it draws its areas again, so this repeats while the mouse is there.
local function showAreas()
    if not (Pins.hover and WorldMapFrame.EnumeratePinsByTemplate) then return end
    local info = API.Call("C_Map.GetMapInfo", WorldMapFrame:GetMapID())
    if not info or (info.mapType or 0) < 3 then return end
    for layer in WorldMapFrame:EnumeratePinsByTemplate("QuestBlobPinTemplate") do
        for _, spot in ipairs(Pins.hover) do
            if spot.quest and Tracker.log[spot.quest] then layer:DrawBlob(spot.quest, true) end
        end
    end
end
local function hover(spots)
    if Pins.hover == spots then return end
    Pins.hover = spots
    if holder then holder.dirty = true end
    if WorldMapFrame.EnumeratePinsByTemplate then
        for layer in WorldMapFrame:EnumeratePinsByTemplate("QuestBlobPinTemplate") do layer:Refresh() end
    end
    showAreas()
end

-- Where a place is on the map being looked at (0 to 1), or nil when it isn't on it.
local function on(map, place)
    local x, y = place.x / 100, place.y / 100
    if place.map == map then return x, y end
    local left, right, top, bottom = API.Call("C_Map.GetMapRectOnMap", place.map, map)
    if not left or right <= left or bottom <= top then return end
    x, y = left + (right - left) * x, top + (bottom - top) * y
    if x > 0 and x < 1 and y > 0 and y < 1 then return x, y end
end

local function tooltip(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    local last
    for _, spot in ipairs(pin.spots) do
        if spot.title ~= last then GameTooltip:AddLine(spot.title or "Quest", 1, 1, 1) end
        local about = spot.title ~= last and G.StepText.Hover(spot.quest)
        if about then GameTooltip:AddLine(about, 0.95, 0.72, 0.35, true) end
        last = spot.title
        if spot.note and spot.note ~= spot.title then GameTooltip:AddLine(spot.note, 0.64, 0.67, 0.73, true) end
    end
    if pin.spots[1].current then GameTooltip:AddLine("Guided is leading you here", 0.41, 0.65, 1) end
    if pin.clicks and #Pins.Choices(pin) > 0 then GameTooltip:AddLine("Right-click to pick this quest", 0.45, 0.48, 0.54) end
    GameTooltip:Show()
end

-- The quests at a pin, each once. The one already followed is told apart, so it can be let go again.
function Pins.Choices(pin)
    local out, seen = {}, {}
    for _, spot in ipairs(pin.spots or {}) do
        if spot.quest and not seen[spot.quest] then
            seen[spot.quest] = true
            out[#out + 1] = { quest = spot.quest, title = spot.title, followed = G.char.following == spot.quest }
        end
    end
    -- The current step is titled after what to do, so the quest's own name is better here.
    for _, one in ipairs(out) do one.title = Tracker.log[one.quest] and Tracker.log[one.quest].title or Data.quests[one.quest] and Data.quests[one.quest].name or one.title end
    return out
end
local function menu(pin)
    local list = Pins.Choices(pin)
    if #list == 0 or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    GameTooltip:Hide()
    MenuUtil.CreateContextMenu(pin, function(_, root)
        for _, one in ipairs(list) do
            root:CreateTitle(one.title or "Quest")
            root:CreateButton(one.followed and "Stop following it" or "Pick this quest", function()
                if one.followed then Engine.Unfollow() else Engine.Follow(one.quest) end
            end)
        end
    end)
end
-- Right-click opens the menu; every other click still goes to the map. The game only allows this change outside combat.
local function clickable(pin)
    if pin.clicks or not pin.SetPassThroughButtons or InCombatLockdown() then return end
    pin.clicks = true
    pin:SetMouseClickEnabled(true)
    pin:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
    pin:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then G.Safe("map pin", menu, self) end end)
end

local function newPin()
    local pin = CreateFrame("Frame", nil, holder)
    pin.glow = pin:CreateTexture(nil, "BACKGROUND")
    pin.glow:SetTexture(Style.media .. "map_glow.tga")
    pin.glow:SetPoint("CENTER", pin, "CENTER", 0, 2)
    pin.shape = pin:CreateTexture(nil, "BORDER")
    pin.shape:SetTexture(Style.media .. "map_pin.tga")
    pin.shape:SetPoint("TOPLEFT", pin, "TOPLEFT")
    pin.shape:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT")
    pin.icon = W.Icon(pin, "target", 14)
    -- Hovering shows the quest.
    pin:SetScript("OnEnter", function(self) tooltip(self) G.Safe("quest areas", hover, self.spots) end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() G.Safe("quest areas", hover) end)
    -- Pins move and hide while the mouse is on them.
    pin:SetScript("OnHide", function(self) if Pins.hover and Pins.hover == self.spots then G.Safe("quest areas", hover) end end)
    -- After the scripts, because setting those turns the mouse on. Clicks go to the map until the menu is ready.
    pin:SetMouseMotionEnabled(true)
    pin:SetMouseClickEnabled(false)
    return pin
end

-- Hand-ins get a larger question mark in the game's own gold, so they are recognized at once.
local function face(pin, icon)
    local gold = icon == "turnin"
    pin.face = icon
    pin.icon:SetSize(pin.size * (gold and 0.56 or 0.42), pin.size * (gold and 0.56 or 0.42))
    pin.icon:Set(icon, "text")
    if gold then pin.icon:SetVertexColor(1, 0.82, 0) end
end

local function layout(map, canvas, scale)
    local info = API.Call("C_Map.GetMapInfo", map)
    local used = {}
    local width, height = canvas:GetWidth(), canvas:GetHeight()
    -- Only zone maps and closer: the world and the continents stay clean.
    for _, spot in ipairs(info and info.mapType and info.mapType < 3 and {} or Pins.spots) do
        local x, y = on(map, spot.place)
        if x then
            x, y = x * width * scale, y * height * scale
            local joined
            for _, pin in ipairs(used) do
                if (pin.x - x) ^ 2 + (pin.y - y) ^ 2 < CLOSE ^ 2 then joined = pin break end
            end
            if joined then
                joined.spots[#joined.spots + 1] = spot
                -- A hand-in is never hidden behind another quest at the same place.
                if spot.icon == "turnin" and not joined.spots[1].current then face(joined, "turnin") end
            else
                local pin = Pins.list[#used + 1] or newPin()
                used[#used + 1] = pin
                Pins.list[#used] = pin
                pin.x, pin.y, pin.spots = x, y, { spot }
                clickable(pin)
                local size = spot.current and CURRENT or SIZE
                -- The map grows when zoomed in; the pins don't.
                pin:SetScale(1 / scale)
                pin:SetSize(size, size)
                pin:SetFrameLevel(math.min(9990, holder.level + (spot.current and 60 or #used % 50)))
                pin:ClearAllPoints()
                pin:SetPoint("BOTTOM", canvas, "TOPLEFT", x, -y - size * 0.06)
                pin.glow:SetSize(size * 1.7, size * 1.7)
                pin.glow:SetShown(spot.current == true)
                pin.size = size
                pin.icon:ClearAllPoints()
                pin.icon:SetPoint("CENTER", pin, "TOP", 0, -size * 0.40)
                face(pin, spot.icon)
                pin:Show()
            end
        end
    end
    for i = #used + 1, #Pins.list do Pins.list[i]:Hide() end
    Pins.shown = #used
end

------------------------------------------------------------------------- red dots where monsters spawn

local DOT, MINI = 5, 4 -- on screen
local function paint(parent, list, i, size, point, x, y)
    local dot = list[i]
    if not dot then
        dot = { parent:CreateTexture(nil, "ARTWORK"), parent:CreateTexture(nil, "OVERLAY") }
        for _, part in ipairs(dot) do part:SetTexture(Style.media .. "circle.tga") end
        dot[1]:SetVertexColor(0, 0, 0, 0.75)
        dot[2]:SetVertexColor(1, 0.23, 0.2, 1)
        list[i] = dot
    end
    for n, part in ipairs(dot) do
        part:SetSize(size * (n == 1 and 1.4 or 1), size * (n == 1 and 1.4 or 1))
        part:ClearAllPoints()
        part:SetPoint("CENTER", parent, point, x, y)
        part:Show()
    end
end
local function rest(list, from) for i = from, #list do list[i][1]:Hide() list[i][2]:Hide() end end

-- The quest whose area is showing: the current one, or else the one the game tracks.
local function shownQuest()
    local step = Engine.step
    if step and step.quest and Tracker.log[step.quest] then return step.quest end
    local id = API.Call("C_SuperTrack.GetSuperTrackedQuestID")
    return id and Tracker.log[id] and id or nil
end
-- The quests whose monsters get dots: that one and those on the way. When none of them has any here, for example on the way
-- to a hand-in, every quest that still needs a kill in this zone.
local function shownQuests(map)
    local out, seen, any = {}, {}, false
    local function add(id)
        if not id or seen[id] then return end
        seen[id] = true
        if #Data.PreySpots(id, map) > 0 then out[#out + 1], any = id, true end
    end
    add(shownQuest())
    for _, goal in ipairs(Engine.step and G.Safe("on the way", G.Way.Passing, Engine.step) or {}) do add(goal.quest) end
    if not any then for id in pairs(Tracker.log) do add(id) end end
    return out
end
local function dotsOn(setting) return G.settings[setting] and G.char and G.char.setup and not G.char.paused end

Pins.dots, Pins.mini = {}, {}
local function mapDots(map, canvas, scale)
    local count, quests, done = 0, {}, {}
    if dotsOn("mapDots") and map and scale > 0 then
        quests = shownQuests(map)
        for _, spot in ipairs(Pins.hover or {}) do quests[#quests + 1] = spot.quest end
        local width, height = canvas:GetWidth(), canvas:GetHeight()
        holder.dots:SetScale(1 / scale) -- the map grows when zoomed in; the dots don't
        for _, id in ipairs(quests) do
            for _, spot in ipairs(not done[id] and Data.PreySpots(id, map) or {}) do
                count = count + 1
                paint(holder.dots, Pins.dots, count, DOT, "TOPLEFT", spot[1] / 100 * width * scale, -spot[2] / 100 * height * scale)
            end
            done[id] = true
        end
    end
    rest(Pins.dots, count + 1)
    Pins.dotCount = count
end

-- The minimap: the player is in the middle, and the game says how many yards it shows.
local ring
local function miniSpots()
    ring.spots, ring.map = {}, G.State.map
    if not dotsOn("miniDots") or G.State.inDungeon or not ring.map then return end
    local quests = shownQuests(ring.map)
    -- Zones are drawn straight, so three corners turn map numbers into yards.
    local land, n0, w0 = API.World(ring.map, 0, 0)
    local _, n1, w1 = API.World(ring.map, 0, 100)
    local _, n2, w2 = API.World(ring.map, 100, 0)
    if not (land and n1 and n2) then return end
    local function yards(x, y) return n0 + (n1 - n0) * y / 100 + (n2 - n0) * x / 100, w0 + (w1 - w0) * y / 100 + (w2 - w0) * x / 100 end
    ring.yards = yards
    for _, id in ipairs(quests) do for _, spot in ipairs(Data.PreySpots(id, ring.map)) do ring.spots[#ring.spots + 1] = { yards(spot[1], spot[2]) } end end
end
local function miniDots()
    if ring.stale or ring.map ~= G.State.map then ring.stale = nil miniSpots() end
    local count = 0
    local x, y = nil, nil
    if #ring.spots > 0 then x, y = API.PlayerPosition(ring.map) end
    local radius = x and API.Call("C_Minimap.GetViewRadius")
    local turned = radius and API.Call("C_CVar.GetCVar", "rotateMinimap") == "1"
    local facing = turned and API.Call("GetPlayerFacing")
    if radius and radius > 0 and (facing or not turned) then
        local north, west = ring.yards(x, y)
        local scale = Minimap:GetWidth() / 2 / radius
        local sin, cos = math.sin(facing or 0), math.cos(facing or 0)
        for _, spot in ipairs(ring.spots) do
            local n, w = spot[1] - north, spot[2] - west
            if n * n + w * w < (radius * 0.92) ^ 2 then
                count = count + 1
                paint(ring, Pins.mini, count, MINI, "CENTER", (n * sin - w * cos) * scale, (n * cos + w * sin) * scale)
            end
        end
    end
    rest(Pins.mini, count + 1)
    Pins.miniCount = count
end
local function attachRing()
    if ring or not Minimap then return end
    ring = CreateFrame("Frame", nil, Minimap)
    ring:SetPoint("CENTER", Minimap, "CENTER")
    ring:SetSize(1, 1)
    ring:SetFrameLevel(Minimap:GetFrameLevel() + 2) -- under the buttons around the minimap
    ring.spots, ring.stale, ring.wait = {}, true, 0
    ring:SetScript("OnUpdate", function(self, passed)
        self.wait = self.wait + passed
        if self.wait < 0.05 then return end
        self.wait = 0
        G.Safe("minimap dots", miniDots)
    end)
end

local function hideAll()
    for _, pin in ipairs(Pins.list) do pin:Hide() end
    Pins.shown = 0
end

local function watch(self)
    local map, canvas = WorldMapFrame:GetMapID(), self.canvas
    local scale, width = canvas:GetScale(), canvas:GetWidth()
    G.Safe("quest buttons", veil)
    if Pins.hover and GetTime() - (self.areas or 0) > 0.1 then self.areas = GetTime() G.Safe("quest areas", showAreas) end
    if not (self.dirty or map ~= self.map or scale ~= self.scale or width ~= self.width) then return end
    if self.dirty and Pins.On() then G.Safe("map pins", gather) end
    self.dirty, self.map, self.scale, self.width = false, map, scale, width
    if Pins.On() and map and scale > 0 then G.Safe("map pins", layout, map, canvas, scale) else hideAll() end
    G.Safe("map dots", mapDots, map, canvas, scale)
end

local function attach()
    if holder or not (WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame.GetMapID) then return end
    local canvas = WorldMapFrame:GetCanvas()
    if not canvas then return end
    holder = CreateFrame("Frame", nil, canvas)
    holder:SetPoint("TOPLEFT", canvas, "TOPLEFT")
    holder:SetSize(1, 1)
    holder.canvas, holder.dirty = canvas, true
    -- As high as the game's own waypoint, so its quest areas don't cover them.
    local ok, level = pcall(function() return WorldMapFrame:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_WAYPOINT_LOCATION") end)
    holder.level = ok and level or canvas:GetFrameLevel() + 3000
    holder.dots = CreateFrame("Frame", nil, holder)
    holder.dots:SetPoint("TOPLEFT", canvas, "TOPLEFT")
    holder.dots:SetSize(1, 1)
    holder.dots:SetFrameLevel(math.max(1, holder.level - 1)) -- over the shaded area, under the pins
    holder:SetScript("OnUpdate", watch)
    holder:SetScript("OnShow", function(self) self.dirty = true end)
end

-- Something changed: the map draws again on its next frame, or when it is next opened.
function Pins.Draw()
    attach()
    attachRing()
    if holder then holder.dirty = true end
    if ring then ring.stale = true end
    G.Safe("tracked quest", Pins.Track)
end
