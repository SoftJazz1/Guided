-- The big direction arrow: its own small window, moved by dragging. The arrow has its own size
-- setting. The distance below it follows the text size used everywhere else.
local _, G = ...
local Engine, Travel, Nav, State = G.Engine, G.Travel, G.Nav, G.State
local Style, W = G.Style, G.W
local Arrow = { sizes = { { "Small", 48 }, { "Medium", 72 }, { "Large", 104 }, { "Huge", 144 } } }
G.Arrow = Arrow
local frame
local ON_COURSE = math.rad(15)

local function look()
    local over = frame.over and not G.settings.locked
    frame:Color("bg", over and "accent" or "border", over and 0.85 or 0.4, over and 0.8 or 0)
end

function Arrow.Create()
    if frame then return end
    frame = CreateFrame("Frame", "GuidedArrow", UIParent)
    Arrow.frame = frame
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    W.Skin(frame, "card")
    frame.arrow = W.Icon(frame, "arrow_big", 72, "accent")
    frame.arrow:SetPoint("TOP", 0, -8)
    frame.distance = W.Label(frame, 14, "bold")
    frame.distance.shadow = true
    frame.distance:SetJustifyH("CENTER")
    frame.distance:SetWordWrap(false)
    frame.distance:SetPoint("BOTTOM", 0, 8)
    W.Movable(frame, frame, "arrow")
    frame:SetScript("OnEnter", function(self)
        self.over = true
        look()
        if not Engine.step then return end
        G.W.Tip(self, Engine.step.title .. "\nDrag to move. Change the size in Settings.")
    end)
    frame:SetScript("OnLeave", function(self) self.over = false look() GameTooltip:Hide() end)
    Nav.Watch(function(angle, yards) Arrow.Point(angle, yards) end)
    frame:Hide()
end

-- While its size is being chosen, the arrow is always shown.
local function choosing()
    return G.Main.view == "setup" and G.Main.frame:IsShown() or G.Panels.SettingsOpen()
end

function Arrow.Point(angle, yards)
    if not frame then return end
    local step = Engine.step
    local far = step and Nav.IsFar()
    local useful = step and G.char.setup and not G.char.paused and (yards ~= nil or far)
    local fighting = G.settings.hideInCombat and G.Main.inCombat
    local shown = G.settings.arrow and not G.char.hidden and not fighting and (useful or choosing()) and true or false
    frame:SetShown(shown)
    if not shown then return end
    local icon, tint, text = "arrow_big", "accent", nil
    if not useful then
        angle, text = 0, "220 yd"
    elseif far then
        -- A straight line across several zones would mislead, so name the zone instead.
        icon, angle, text = "walk", 0, G.API.MapName(Nav.Place().map) or "Far away"
    else
        text = Travel.YardsText(yards)
        if not angle then icon, angle = "pin", 0
        elseif math.cos(angle) > math.cos(ON_COURSE) then tint = "success" end
    end
    if frame.iconName ~= icon or frame.tint ~= tint then
        frame.iconName, frame.tint = icon, tint
        frame.arrow:Set(icon, tint)
    end
    frame.arrow:SetRotation(angle)
    if frame.distance.words ~= text then
        frame.distance:SetText(text)
        Arrow.Fit()
    end
end

-- Keeps the middle of the window in place when its size changes.
function Arrow.Fit()
    local size = G.settings.arrowSize
    local wide = math.max(size + 16, math.ceil(frame.distance:GetStringWidth()) + 20)
    local high = size + math.ceil(frame.distance:GetStringHeight()) + 20
    local saved, w, h = G.db.arrow, frame.wide, frame.high
    if w == wide and h == high and frame.placed == saved then return end
    if frame.dragging then return end
    if w and saved.x then saved.x, saved.y = saved.x - (wide - w) / 2, saved.y + (high - h) / 2 end
    frame.wide, frame.high, frame.placed = wide, high, saved
    frame:SetSize(wide, high)
    W.Place(frame, "arrow", (UIParent:GetWidth() - wide) / 2, -150)
end

function Arrow.Draw()
    if not (frame and G.char) then return end
    frame.arrow:SetSize(G.settings.arrowSize, G.settings.arrowSize)
    frame.distance:Look(14 * G.settings.scale)
    frame:EnableMouse(not G.settings.locked) -- when locked, clicks go through to the game
    frame.iconName = nil
    look()
    Arrow.Fit()
    Arrow.Point(Nav.Read())
end
