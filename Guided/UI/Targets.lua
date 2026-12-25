-- A small window of names for the current step. Clicking one targets it and puts a star over it.
-- Only the game's own protected buttons may target, and nothing about them may change during a fight,
-- so the window has no ties to the main one and waits for the fight to end before it updates.
local _, G = ...
local Engine, Tracker, Data, Style, W = G.Engine, G.Tracker, G.Data, G.Style, G.W
local Targets = { rows = {} }
G.Targets = Targets
local MAX, STAR, WIDTH = 6, 1, 176
local frame

-- Names of the people or monsters a step is about, the most useful first.
function Targets.Names(step)
    local names, seen = {}, {}
    local function add(name)
        if name and name ~= "" and not name:find("[\r\n]") and not seen[name] and #names < MAX then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    if not step then return names end
    if step.type == "accept" or step.type == "turnin" or step.type == "flight" then
        if step.place.kind == "npc" then add(step.place.name) end
    elseif step.type == "objective" then
        for _, name in ipairs(step.target and step.target.npcs or {}) do add(name) end
        local quest = Tracker.log[step.quest]
        for index, objective in ipairs(quest and quest.objectives or {}) do
            local target = not objective.finished and Data.TargetFor(step.quest, objective, index)
            for _, name in ipairs(target and target.npcs or {}) do add(name) end
        end
    elseif step.type == "level" and step.place.kind == "npc" then
        add(step.place.name)
    end
    return names
end

local function rowLook(row) row:Color(row.over and "hover" or "raised", row.over and "accent" or "border", 1, row.over and 0.7 or 1) end

-- The name, or for a moment after a click that found nobody, why nothing happened. Only words, a color
-- and an icon change, which the game allows during a fight too.
local function rowText(row)
    row.label:Look(nil, nil, row.missed and "warning" or "text")
    row.label:SetText(row.missed and (row.near and "Try again or click them" or row.hunted and "No live one close by" or "Not close enough yet") or row.name)
    row.star:Set(row.missed and "warning" or "star", "warning")
end

-- The game targets the nearest match by name, even a corpse. So a dead one is let go again, without a star.
-- Outside a fight a living one is looked up among the nameplates first and tried before the name.
-- Clearing first means a name that isn't nearby never puts the star on something else.
-- People get the plainest version: just the name. The star and the ping (the game's own macro commands) are
-- only for something that really got targeted, because trying them on nothing can show a red error.
local function macro(row, unit)
    return "/cleartarget\n" .. (unit and ("/target [@%s,nodead]\n"):format(unit) or "")
        .. ("/targetexact %s%s\n%s/tm [@target,exists] !%d"):format(unit and "[noexists] " or "", row.name, row.hunted and "/cleartarget [dead]\n" or "", STAR)
        .. (G.settings.targetPing and "\n/ping [@target,exists,nodead]" or "")
end
local function hidden(value) return issecretvalue and issecretvalue(value) end
local function living(name)
    for _, plate in ipairs(G.API.Call("C_NamePlate.GetNamePlates") or {}) do
        local unit = plate.namePlateUnitToken
        if unit and not hidden(unit) then
            local who, dead = UnitName(unit), UnitIsDead(unit)
            if not (hidden(who) or hidden(dead)) and who == name and not dead then return unit end
        end
    end
end
local function aim(row)
    if row.name and not InCombatLockdown() then row:SetAttribute("macrotext", macro(row, row.hunted and living(row.name))) end
end
-- Nameplate numbers are handed to other monsters all the time, so one is only kept for the click itself.
local function forget(row)
    if row.name and not InCombatLockdown() then row:SetAttribute("macrotext", macro(row)) end
end

-- The click clears the target first, so having none afterwards means nobody by that name was in reach.
local function clicked(row, _, down)
    forget(row)
    if down then return end
    C_Timer.After(0.1, function()
        local missed = not UnitExists("target")
        row.clicks = (row.clicks or 0) + 1
        row.missed, row.near = missed, missed and living(row.name) and true or false
        rowText(row)
        if not missed then return end
        local this = row.clicks
        C_Timer.After(2.5, function()
            if row.clicks == this then row.missed = false rowText(row) end
        end)
    end)
end

local function newRow(index)
    local row = CreateFrame("Button", "GuidedTarget" .. index, frame, "SecureActionButtonTemplate")
    W.Skin(row, "small")
    row:RegisterForClicks("AnyUp", "AnyDown") -- the game acts on just one of these, whichever the player's settings use
    row:SetAttribute("type", "macro")
    row.star = W.Icon(row, "star", 13, "warning")
    row.star:SetPoint("LEFT", 9, 0)
    row.label = W.Label(row, Style.size.small, "semibold")
    row.label:SetWordWrap(false)
    row.label:SetPoint("LEFT", 28, 0)
    row.label:SetPoint("RIGHT", -8, 0)
    -- Hooks only: replacing the click handler would break the protected button.
    row:HookScript("OnEnter", function(self)
        self.over = true
        rowLook(self)
        W.Tip(self, self.name .. "\nClick to target and star it when it's close by.", frame)
    end)
    row:HookScript("PreClick", aim)
    row:HookScript("PostClick", clicked)
    row:HookScript("OnLeave", function(self) self.over = false rowLook(self) GameTooltip:Hide() end)
    Targets.rows[index] = row
    return row
end

function Targets.Create()
    if frame then return end
    frame = CreateFrame("Frame", "GuidedTargets", UIParent)
    Targets.frame = frame
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    W.Skin(frame, "card")
    frame.heading = W.Label(frame, Style.size.label, "semibold", "muted")
    frame.heading:SetPoint("TOPLEFT", 11, -9)
    W.Movable(frame, frame, "targets")
    local start = frame:GetScript("OnDragStart")
    frame:SetScript("OnDragStart", function(self) if not InCombatLockdown() then start(self) end end)
    for index = 1, MAX do newRow(index) end
    frame:Hide()
end

-- A fight that starts mid-drag would leave the window stuck to the mouse. This runs just before the lock.
function Targets.FightStarts()
    for _, row in ipairs(Targets.rows) do forget(row) end
    if frame and frame.dragging then frame:GetScript("OnDragStop")(frame) end
end

function Targets.Draw()
    if not (frame and G.char) or frame.dragging or InCombatLockdown() then return end
    local names = Targets.Names(Engine.step)
    local fighting = G.settings.hideInCombat and G.Main.inCombat
    local shown = G.settings.targets and G.char.setup and not G.char.hidden and not G.char.paused and not fighting and #names > 0
    frame:SetShown(shown and true or false)
    if not shown then return end
    local grow = math.max(1, G.settings.text)
    local width, height, y = WIDTH * grow, math.floor(26 * grow + 0.5), math.floor(17 * grow + 11.5)
    -- Long names widen the window instead of being cut off.
    for index, row in ipairs(Targets.rows) do
        if names[index] then
            if row.name ~= names[index] then row.name, row.missed = names[index], false end
            rowText(row)
            width = math.max(width, math.min(row.label:GetStringWidth() + 56, WIDTH * grow * 1.8))
        end
    end
    frame:SetScale(G.settings.scale)
    frame:Color("bg", "border", G.settings.opacity, 1)
    frame.heading:Look()
    frame.heading:SetText(#names == 1 and "TARGET" or "TARGETS")
    for index, row in ipairs(Targets.rows) do
        local name = names[index]
        row:SetShown(name ~= nil)
        if name then
            local aimed = Engine.step.type == "objective" and Engine.step.target
            row.hunted = aimed and (aimed.type == "kill" or aimed.type == "loot") or false
            row:SetAttribute("macrotext", macro(row))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -y)
            row:SetSize(width - 16, height)
            rowText(row)
            rowLook(row)
            y = y + height + 5
        end
    end
    frame:SetSize(width, y + 3)
    -- Until it's dragged somewhere it stays right below where the arrow starts out.
    if frame.placed ~= G.db.targets or not G.db.targets.x then
        frame.placed = G.db.targets
        local scale = G.settings.scale
        local below = 200 + G.settings.arrowSize + 20 * scale
        W.Place(frame, "targets", (UIParent:GetWidth() / scale - width) / 2, -math.max(below, 300) / scale)
    end
end
