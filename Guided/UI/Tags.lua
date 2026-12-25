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
function Tags.ReadOutline() if Tags.CanOutline() then G.settings.outline = API.Call("C_CVar.GetCVar", OUTLINE) == FULL end end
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

local function hidden(value) return issecretvalue and issecretvalue(value) end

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

function Tags.Added(unit) if unit and G.settings.tags then look(unit) end end
function Tags.Removed(unit) if unit then drop(unit) end end

function Tags.Draw()
    if not G.char then return end
    local on = G.settings.tags and G.char.setup and not G.char.paused
    if not on then
        for unit in pairs(Tags.shown) do drop(unit) end
        return
    end
    gather()
    for unit in pairs(Tags.shown) do look(unit) end
    for _, plate in ipairs(API.Call("C_NamePlate.GetNamePlates") or {}) do
        if plate.namePlateUnitToken then look(plate.namePlateUnitToken) end
    end
end
