-- At level 60 with nothing picked, Guided waits as a small face on the edge of the minimap.
-- Left-click: GuidedAI. Right-click: pick a quest or journey, or the settings. Drag to move.
local _, G = ...
local Engine, Main, Style, W = G.Engine, G.Main, G.Style, G.W
local Icon = {}
G.MapIcon = Icon
local button, rim

local function canAsk() return G.AIChat ~= nil and G.AIChat.CanAsk() end

local function put()
    local angle, reach = math.rad(G.db.mapIcon.angle or 205), Minimap:GetWidth() / 2 + 8
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * reach, math.sin(angle) * reach)
end
local function follow()
    local x, y = GetCursorPosition()
    local scale, mx, my = Minimap:GetEffectiveScale(), Minimap:GetCenter()
    G.db.mapIcon.angle = math.deg(math.atan2(y / scale - my, x / scale - mx))
    put()
end

local function menu()
    GameTooltip:Hide()
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return G.Panels.Settings() end
    MenuUtil.CreateContextMenu(button, function(_, root)
        root:CreateTitle("Guided")
        root:CreateButton("Pick a quest", function() Main.Open("pick") end)
        root:CreateButton("Journeys", function() G.Panels.Journeys() end)
        if not Engine.Idle() then root:CreateButton("Stop guiding", Engine.StopGuiding) end
        root:CreateButton("Settings", function() G.Panels.Settings() end)
    end)
end
local function clicked(_, mouse)
    if mouse == "RightButton" then G.Safe("map icon", menu) elseif canAsk() then G.Safe("map icon", G.AIChat.Toggle) else G.Safe("map icon", Main.Toggle) end
end

local function build()
    button = CreateFrame("Button", "GuidedMapIcon", Minimap)
    Icon.button = button
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    rim = W.Icon(button, "circle", 32, "border")
    rim:SetDrawLayer("BACKGROUND")
    rim:SetPoint("CENTER")
    local disc = W.Icon(button, "circle", 28, "bg")
    disc:SetDrawLayer("BORDER")
    disc:SetPoint("CENTER")
    local face = G.AIChat and G.AIChat.Face(button, 24) or W.Icon(button, "logo", 18, "accent")
    face:SetPoint("CENTER")
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", follow) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnClick", clicked)
    button:SetScript("OnEnter", function(self)
        W.Paint(rim, "accent")
        W.Tip(self, (canAsk() and "GuidedAI" or "Guided") .. "\nRight-click to pick a quest or journey, or for settings.")
    end)
    button:SetScript("OnLeave", function() W.Paint(rim, "border") GameTooltip:Hide() end)
    put()
end

function Icon.Draw()
    local on = G.char ~= nil and G.char.setup and Engine.Rests() and Minimap ~= nil
    if on and not button then build() end
    if button then button:SetShown(on and true or false) end
end
