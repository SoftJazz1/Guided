-- Finding quest monsters and people in the world: the game's own glowing outline, and a small tag over
-- their heads with the quest's count. The game draws the outline; Guided only switches it on.
local _, G = ...
local Engine, Tracker, Data, Style, W, API = G.Engine, G.Tracker, G.Data, G.Style, G.W, G.API
local Tags = { shown = {}, pool = {} }
G.Tags = Tags
local OUTLINE, FULL = "Outline", "3" -- quest objectives, mouseover and target

function Tags.CanOutline()
    return API.Call("C_CVar.GetCVar", OUTLINE) ~= nil and API.Call("C_VideoOptions.IsOutlineModeSupported") ~= false
end
-- The game's own options may have changed it too, so its value is what counts.
function Tags.ReadOutline()
    -- Kept for bug reports: why the option may be missing.
    G.db.outlineCheck = tostring(API.Call("C_CVar.GetCVar", OUTLINE)) .. " " .. tostring(API.Call("C_VideoOptions.IsOutlineModeSupported")) .. " " .. tostring(API.Call("C_CVar.GetCVar", "graphicsOutlineMode"))
    if Tags.CanOutline() then G.settings.outline = API.Call("C_CVar.GetCVar", OUTLINE) == FULL end
end
function Tags.SetOutline()
    local now = API.Call("C_CVar.GetCVar", OUTLINE)
    if G.settings.outline then
        if now ~= FULL then G.db.outlineBefore = now end
        API.Call("C_CVar.SetCVar", OUTLINE, FULL)
    else
        API.Call("C_CVar.SetCVar", OUTLINE, G.db.outlineBefore or "2")
        G.db.outlineBefore = nil
    end
    Tags.ReadOutline()
end

-- The game's own sparkle on things you can loot or use for a quest. It has a hidden setting for it, which
-- changing the graphics quality turns off again. Nothing is changed during a fight.
local SPARKLE = "outlineModeShowLootEffectWhenDisabled"
function Tags.CanSparkle() return API.Call("C_CVar.GetCVar", SPARKLE) ~= nil end
function Tags.KeepSparkle()
    if G.settings.sparkles and not InCombatLockdown() and Tags.CanSparkle() and API.Call("C_CVar.GetCVar", SPARKLE) ~= "1" then
        API.Call("C_CVar.SetCVar", SPARKLE, "1")
    end
end
function Tags.SetSparkle()
    if G.settings.sparkles then return Tags.KeepSparkle() end
    if Tags.CanSparkle() then API.Call("C_CVar.SetCVar", SPARKLE, "0") end
end
local RESETS = { graphicsquality = true, raidgraphicsquality = true, [SPARKLE:lower()] = true }
function Tags.SettingChanged(name)
    if type(name) == "string" and RESETS[name:lower()] then C_Timer.After(1, function() G.Safe("sparkles", Tags.KeepSparkle) end) end
end

local function hidden(value) return issecretvalue and issecretvalue(value) end

----------------------------------------------------------------------------- arrow over quest objects

-- The game tells no addon where things lie on the ground. With its Interact Key on, though, it picks the object in front of
-- the player and can hang a nameplate over it. That is switched on only while a quest object is picked, never in a fight,
-- and put back afterwards, so nothing else gets a nameplate.
-- The game looks straight ahead and 10 yards far by itself. While a quest here has objects to find it looks all around and
-- farther. Not in a fight: with the Interact Key on, helpful spells without a target can land on someone else it finds.
local PLATES = { SoftTargetNameplateInteract = "1", SoftTargetIconGameObject = "1", SoftTargetLowPriorityIcons = "1" }
-- The game takes 100 but is said to stop at 15 to 20 yards. OnlyInRange has to be off, or angle and range do nothing.
local REACH = { SoftTargetInteractArc = "2", SoftTargetInteractRange = "100", nameplateGameObjectMaxDistance = "100", SoftTargetInteractOnlyInRange = "0" }
local NEAR = "softinteract"
local pointer
local function cvar(name) return API.Call("C_CVar.GetCVar", name) end
local function same(a, b) return a == b or tonumber(a) ~= nil and tonumber(a) == tonumber(b) end
function Tags.CanPoint() return cvar("SoftTargetNameplateInteract") ~= nil and cvar("SoftTargetIconGameObject") ~= nil end
-- Lends the game our values, and gives the player's own back. One they changed meanwhile stays theirs.
local function lend(store, values, on)
    if InCombatLockdown() then return end
    local kept = G.db[store]
    if on then
        if not kept then
            kept = {}
            G.db[store] = kept
        end
        for name in pairs(values) do if kept[name] == nil then kept[name] = cvar(name) end end
        -- Checked every time: the game's own loading of settings may have put the old ones back.
        for name, value in pairs(values) do
            -- Never less than the player had.
            local now = tonumber(cvar(name))
            if now and (now < tonumber(value) or value == "0" and now ~= 0) then API.Call("C_CVar.SetCVar", name, value) end
        end
    elseif kept and not on then
        for name, value in pairs(values) do
            if kept[name] and same(cvar(name), value) and not same(kept[name], value) then API.Call("C_CVar.SetCVar", name, kept[name]) end
        end
        G.db[store] = nil
    end
end
local function plates(on) lend("platesBefore", PLATES, on) end
local function pointing() return G.settings.objectArrow and G.char and G.char.setup and not G.char.paused and Tags.CanPoint() or false end
-- Things to find in this zone, for a quest in the log.
local function objectsHere()
    if Data.status ~= "ready" then return false end
    for id, quest in pairs(Tracker.log) do
        for index, objective in ipairs(not quest.ready and quest.objectives or {}) do
            local target = not objective.finished and Data.TargetFor(id, objective, index)
            local place = target and target.place
            if place and place.map == G.State.map and (place.kind == "object" or target.type == "use" or target.type == "gather") then return true end
        end
    end
    return false
end
function Tags.Reach()
    if not Tags.settled then return end
    lend("reachBefore", REACH, pointing() and (tonumber(cvar("SoftTargetInteract")) or 0) >= 2 and objectsHere())
    -- For bug reports: what the game made of it.
    G.db.reachCheck = ("%s arc %s range %s plate %s key %s only %s"):format(G.db.reachBefore and "on" or "off", tostring(cvar("SoftTargetInteractArc")), tostring(cvar("SoftTargetInteractRange")), tostring(cvar("nameplateGameObjectMaxDistance")), tostring(cvar("SoftTargetInteract")), tostring(cvar("SoftTargetInteractOnlyInRange")))
end
-- A few seconds after login the player's own settings are loaded for sure, and can be remembered.
function Tags.Settle()
    -- One early 1.4.0 build could leave this one behind. Back to the game's own value, once.
    if not G.db.plateChecked and not InCombatLockdown() then
        G.db.plateChecked = true
        local before = API.Call("C_CVar.GetCVarDefault", "nameplateGameObjectMaxDistance")
        if before and not G.db.reachBefore and same(cvar("nameplateGameObjectMaxDistance"), "100") then API.Call("C_CVar.SetCVar", "nameplateGameObjectMaxDistance", before) end
    end
    Tags.settled = true Tags.Near() end
-- Just before a fight or logging out, while settings may still be changed.
function Tags.Fight()
    lend("reachBefore", REACH, false)
    plates(false)
    if pointer then pointer:Hide() end
end
-- Is the object in front of the player one for an unfinished quest? The game says so, or its name is in the quest data.
local function forQuest()
    if API.Call("UnitIsGameObject", NEAR) ~= true then return false end
    local related = API.Call("C_QuestLog.UnitIsRelatedToActiveQuest", NEAR)
    if not hidden(related) and related == true then return true end
    local name = UnitName(NEAR)
    if hidden(name) or not name or Data.status ~= "ready" then return false end
    for id, quest in pairs(Tracker.log) do
        for index, objective in ipairs(not quest.ready and quest.objectives or {}) do
            local target = not objective.finished and Data.TargetFor(id, objective, index)
            if target and target.place and target.place.kind == "object" and target.place.name == name then return true end
        end
    end
    return false
end
local function newPointer()
    pointer = CreateFrame("Frame", nil, UIParent)
    pointer:SetSize(44, 44)
    pointer.back = W.Icon(pointer, "arrow_big", 50, "bg")
    pointer.back:SetDrawLayer("BORDER")
    pointer.icon = W.Icon(pointer, "arrow_big", 44, "accent")
    for _, t in ipairs({ pointer.back, pointer.icon }) do t:SetPoint("CENTER") t:SetRotation(math.pi) end
    -- High enough to leave the game's own cog free, which sits right over the object.
    pointer:SetScript("OnUpdate", function(self)
        self:ClearAllPoints()
        self:SetPoint("BOTTOM", self.plate, "CENTER", 0, 38 + 6 * math.abs(math.sin(GetTime() * 3)))
    end)
end
function Tags.Point()
    if G.Main.inCombat then return end
    local want = pointing() and forQuest()
    plates(want)
    local plate = want and API.Call("C_NamePlate.GetNamePlateForUnit", NEAR)
    if not plate then if pointer then pointer:Hide() end return end
    if not pointer then newPointer() end
    pointer.plate = plate
    pointer:SetParent(plate)
    pointer.back:Set("arrow_big", "bg", 0.7)
    pointer.icon:Set("arrow_big", "accent")
    pointer:Show()
    Tags.pointer = pointer
end
local due
-- The game says so many times in a row while walking past things, and hangs the nameplate a moment later.
function Tags.Near()
    if due or not G.char then return end
    due = true
    C_Timer.After(0.05, function() due = false G.Safe("object reach", Tags.Reach) G.Safe("object arrow", Tags.Point) end)
end

-- What to say over whom: every unfinished goal in the log, and the person the current step is about.
local wanted = {}
local function gather()
    wanted = {}
    if Data.status ~= "ready" then return end
    local step = Engine.step
    for id, quest in pairs(Tracker.log) do
        for index, objective in ipairs(not quest.ready and quest.objectives or {}) do
            if not objective.finished then
                local target, need = Data.TargetFor(id, objective, index), objective.numRequired or 0
                local current = step and step.quest == id
                for _, name in ipairs(target and target.npcs or {}) do
                    if current or not wanted[name] then
                        wanted[name] = { text = need > 1 and ("%d / %d"):format(objective.numFulfilled or 0, need) or target.type == "talk" and "Talk" or "Quest",
                            icon = target.type == "talk" and "talk" or "target", current = current }
                    end
                end
            end
        end
    end
    if step and step.place and step.place.kind == "npc" and step.place.name and (step.type == "accept" or step.type == "turnin") then
        wanted[step.place.name] = { text = step.type == "turnin" and "Hand in" or "New quest", icon = step.type, current = true }
    end
end

local function newTag()
    local tag = CreateFrame("Frame", nil, UIParent)
    W.Skin(tag, "card")
    tag.icon = W.Icon(tag, "target", 12, "accent")
    tag.icon:SetPoint("LEFT", 8, 0)
    tag.label = W.Label(tag, Style.size.small, "semibold")
    tag.label:SetPoint("LEFT", 24, 0)
    tag.point = W.Icon(tag, "chevron_down", 13, "accent")
    tag.point:SetPoint("TOP", tag, "BOTTOM", 0, 3)
    return tag
end

local function drop(unit)
    local tag = Tags.shown[unit]
    if not tag then return end
    tag:Hide()
    tag:SetParent(UIParent)
    Tags.shown[unit] = nil
    Tags.pool[#Tags.pool + 1] = tag
end

local function look(unit)
    local plate = G.settings.tags and API.Call("C_NamePlate.GetNamePlateForUnit", unit)
    local name, dead = plate and UnitName(unit), plate and UnitIsDead(unit)
    local want = plate and not hidden(name) and not hidden(dead) and not dead and name and wanted[name]
    if not want then return drop(unit) end
    local tag = Tags.shown[unit] or table.remove(Tags.pool) or newTag()
    Tags.shown[unit] = tag
    local color = want.current and "accent" or "soft"
    tag:SetParent(plate)
    tag:ClearAllPoints()
    tag:SetPoint("BOTTOM", plate, "TOP", 0, 16)
    tag:Color("bg", color, 0.9, want.current and 1 or 0.5)
    tag.icon:Set(want.icon, color)
    tag.point:Set("chevron_down", color)
    tag.label:Look()
    tag.label:SetText(want.text)
    tag:SetSize(tag.label:GetStringWidth() + 34, 22 * math.max(1, G.settings.text))
    tag:Show()
end

function Tags.Added(unit) if G.db and G.db.platesBefore then Tags.Near() end if unit and G.settings.tags then look(unit) end end
function Tags.Removed(unit) if pointer and pointer:IsShown() then Tags.Near() end if unit then drop(unit) end end

function Tags.Draw()
    if not G.char then return end
    Tags.Near()
    local on = G.settings.tags and G.char.setup and not G.char.paused
    if not on then
        for unit in pairs(Tags.shown) do drop(unit) end
        return
    end
    gather()
    for unit in pairs(Tags.shown) do look(unit) end
    for _, plate in ipairs(API.Call("C_NamePlate.GetNamePlates") or {}) do
        if plate.unitToken then look(plate.unitToken) end
    end
end
