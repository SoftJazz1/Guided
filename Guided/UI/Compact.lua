-- The small tracker for use while playing: objective, count, distance, expand. It has a little arrow when the big one is off.
local _, G = ...
local Engine, Tracker, Travel, Nav = G.Engine, G.Tracker, G.Travel, G.Nav
local Style, W = G.Style, G.W
local Compact = {}
G.Compact = Compact
local frame

function Compact.Create()
    if frame then return end
    frame = CreateFrame("Frame", "GuidedCompactTracker", UIParent)
    Compact.frame = frame
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    W.Skin(frame, "panel", true)
    frame.disc = W.Icon(frame, "circle", 34, "raised")
    frame.disc:SetPoint("LEFT", 10, 0)
    frame.arrow = frame:CreateTexture(nil, "OVERLAY")
    frame.arrow:SetSize(18, 18)
    frame.arrow:SetPoint("CENTER", frame.disc, "CENTER")
    frame.title = W.Label(frame, Style.size.body, "semibold")
    frame.title:SetPoint("TOPLEFT", 54, -10)
    frame.title:SetWordWrap(false)
    frame.detail = W.Label(frame, Style.size.small, "regular", "soft")
    frame.detail:SetWordWrap(false)
    frame.expand = W.IconButton(frame, "expand", "Open the full window", function() G.Main.SetCompact(false) end)
    frame.expand:SetPoint("RIGHT", -10, 0)
    if G.AIChat then
        frame.ask = G.AIChat.Button(frame)
        frame.ask:SetPoint("RIGHT", -38, 0)
    end
    W.Movable(frame, frame, "compact")
    W.Place(frame, "compact", 24, -190)
    Nav.Watch(function(angle, yards) if frame:IsShown() then Compact.Point(angle, yards) end end)
    frame:Hide()
end

function Compact.Point(angle, yards)
    local step = Engine.step
    if not step then return end
    frame.arrow:SetTexture(Style.media .. (angle and not G.settings.arrow and "arrow" or G.Main.IconFor(step)) .. ".tga")
    frame.arrow:SetRotation(not G.settings.arrow and angle or 0)
    W.Paint(frame.arrow, "accent")
    local parts = {}
    local quest = step.type == "objective" and Tracker.log[step.quest]
    if quest then
        for _, o in ipairs(quest.objectives) do
            if (o.numRequired or 0) > 1 then parts[#parts + 1] = Style.Hex(o.finished and "success" or "text") .. ("%d/%d|r"):format(o.numFulfilled or 0, o.numRequired) end
            if #parts == 3 then break end
        end
    end
    local mate = G.Duo.Counts(step)
    if step.duo == "theirs" then parts = {} end
    for _, o in ipairs(#parts < 3 and mate or {}) do
        if o.need > 1 and not o.done then parts[#parts + 1] = Style.Hex("warning") .. ("%d/%d|r"):format(o.have, o.need) break end
    end
    if G.Nav.Trip() then parts[#parts + 1] = Travel.Plan(step.place)[1].title end
    if yards then parts[#parts + 1] = Travel.YardsText(yards) end
    if #parts == 0 then parts[1] = step.place.map and G.API.MapName(step.place.map) or step.label end
    frame.detail:SetText(table.concat(parts, "   "))
end

function Compact.Draw()
    if not (frame and frame:IsShown() and Engine.step) then return end
    local grow = G.settings.text
    frame:SetScale(G.settings.scale)
    frame:SetSize(290, G.Round(38 * grow + 16))
    frame:Color("bg", "border", G.settings.opacity, 1)
    frame.disc:Set("circle", "raised")
    frame.title:Look()
    frame.detail:Look()
    local canAsk = G.AIChat and G.AIChat.CanAsk()
    if frame.ask then frame.ask:SetShown(canAsk) end
    frame.title:SetWidth(canAsk and 168 or 196)
    frame.detail:SetWidth(canAsk and 168 or 196)
    frame.detail:SetPoint("TOPLEFT", 54, -(10 + G.Round(20 * grow)))
    frame.title:SetText(G.char.paused and "Paused" or Engine.step.title)
    Compact.Point(Nav.Read())
end
function Compact.SetShown(on) if frame then frame:SetShown(on) end end
