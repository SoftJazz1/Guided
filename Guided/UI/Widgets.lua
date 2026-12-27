-- Reusable building blocks: rounded panels, icons, buttons, and a simple top-to-bottom layout
-- ("flow") that reuses its pieces so refreshing never creates new frames for nothing.
local _, G = ...
local Style = G.Style
local W = {}
G.W = W

local function paint(texture, color, alpha)
    local c = Style.Color(color)
    texture:SetVertexColor(c[1], c[2], c[3], alpha or 1)
end
W.Paint = paint

---------------------------------------------------------------------------------- rounded panels

-- Nine pieces cut from a 64px source and drawn at half size, so corners stay sharp on any screen.
local function nine(frame, file, layer, sub, corner, spread)
    local cut, set = corner * 2 / 64, {}
    spread = spread or 0
    for row = 1, 3 do
        for column = 1, 3 do
            local t = frame:CreateTexture(nil, layer, nil, sub)
            t:SetTexture(Style.media .. file .. ".tga")
            t:SetTexCoord(column == 1 and 0 or column == 2 and cut or 1 - cut, column == 1 and cut or column == 2 and 1 - cut or 1,
                row == 1 and 0 or row == 2 and cut or 1 - cut, row == 1 and cut or row == 2 and 1 - cut or 1)
            -- Both corners are always given, so no piece depends on how the client mixes edge anchors.
            local left, right = column == 3 and "RIGHT" or "LEFT", column == 1 and "LEFT" or "RIGHT"
            local top, bottom = row == 3 and "BOTTOM" or "TOP", row == 1 and "TOP" or "BOTTOM"
            t:SetPoint("TOPLEFT", frame, top .. left, column == 1 and -spread or column == 2 and corner - spread or spread - corner,
                row == 1 and spread or row == 2 and spread - corner or corner - spread)
            t:SetPoint("BOTTOMRIGHT", frame, bottom .. right, column == 1 and corner - spread or column == 2 and spread - corner or spread,
                row == 1 and spread - corner or row == 2 and corner - spread or -spread)
            set[#set + 1] = t
        end
    end
    return set
end

local corners = { panel = 12, card = 9, small = 7 }
function W.Skin(frame, shape, shadow)
    if shadow then
        for _, t in ipairs(nine(frame, "shadow", "BACKGROUND", -8, 15, 9)) do t:SetVertexColor(0, 0, 0, 0.55) end
    end
    frame.fill = nine(frame, shape .. "_fill", "BACKGROUND", -4, corners[shape])
    frame.edge = nine(frame, shape .. "_edge", "BORDER", 0, corners[shape])
    function frame:Color(fill, edge, fillAlpha, edgeAlpha)
        for _, t in ipairs(self.fill) do paint(t, fill, fillAlpha) end
        for _, t in ipairs(self.edge) do paint(t, edge, edgeAlpha) end
    end
    frame:Color("surface", "border")
end

function W.Icon(parent, name, size, color)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    function t:Set(icon, tint, alpha)
        self:SetTexture(Style.media .. icon .. ".tga", nil, nil, "TRILINEAR")
        paint(self, tint or "text", alpha)
    end
    t:Set(name, color)
    return t
end

-- Text set in a bundled font can stay blank in the real client until it is set again (seen on
-- the first in-game run). New and changed text is therefore set again just afterwards.
local fresh, waiting = {}, false
local function redraw(last)
    for label in pairs(fresh) do
        local text = label.words
        label:SetRaw("")
        Style.Font(label, label.look[1], label.look[2], label.look[3])
        label:SetRaw(text)
    end
    if last then fresh, waiting = {}, false end
end
local function drawAgain(label)
    fresh[label] = true
    if waiting then return end
    waiting = true
    C_Timer.After(0, function() redraw() end)
    C_Timer.After(0.3, function() redraw() end)
    C_Timer.After(1.5, function() redraw(true) end)
end

function W.Label(parent, size, weight, color)
    local label = parent:CreateFontString(nil, "ARTWORK")
    label.SetRaw, label.words = label.SetText, ""
    function label:SetText(text)
        text = tostring(text or "")
        if text ~= self.words then
            self.words = text
            drawAgain(self)
        end
        self:SetRaw(text)
    end
    label.look = { size, weight, color }
    function label:Look(newSize, newWeight, newColor)
        self.look = { newSize or self.look[1], newWeight or self.look[2], newColor or self.look[3] }
        Style.Font(self, self.look[1], self.look[2], self.look[3])
    end
    label:Look()
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    return label
end

-- Above the frame, or below it near the top of the screen, where the game would push it down over the frame.
function W.Tip(frame, text, around)
    around = around or frame
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:SetText(text, 1, 1, 1, 1, true)
    GameTooltip:Show()
    local top = (around:GetTop() or 0) * around:GetEffectiveScale()
    local room = UIParent:GetHeight() * UIParent:GetEffectiveScale() - top
    GameTooltip:ClearAllPoints()
    if room > ((GameTooltip:GetHeight() or 60) + 8) * GameTooltip:GetEffectiveScale() then
        GameTooltip:SetPoint("BOTTOM", around, "TOP", 0, 4)
    else
        GameTooltip:SetPoint("TOP", around, "BOTTOM", 0, -4)
    end
end
-- A number is an item: the game's own description of it.
local function tooltip(frame)
    if type(frame.tip) == "number" then
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(frame.tip)
        GameTooltip:Show()
    elseif frame.tip then W.Tip(frame, frame.tip) end
end

---------------------------------------------------------------------------------------- buttons

-- kinds: normal, primary, quiet (no box until hovered), help (accent outline), danger (red: clears something), dangerquiet
local looks = {
    normal = { "raised", "border", "text", 1, 1 }, primary = { "accent", "accent", "bg", 1, 1 },
    quiet = { "raised", "border", "soft", 0, 0 }, help = { "accent", "accent", "accent", 0.12, 0.7 },
    danger = { "error", "error", "error", 0.12, 0.7 }, dangerquiet = { "error", "error", "error", 0, 0 },
}
local function drawButton(b)
    local look = looks[b.kind]
    local fill, fillAlpha, edgeAlpha, color = look[1], look[4], look[5], look[3]
    if b.off then fill, fillAlpha, edgeAlpha, color = "raised", b.kind == "quiet" and 0 or 0.35, b.kind == "quiet" and 0 or 0.5, "muted"
    elseif b.over then
        if b.kind == "normal" then fill = "hover"
        elseif b.kind == "quiet" then fillAlpha, color = 1, "text"
        elseif b.kind == "help" or b.kind == "danger" then fillAlpha = 0.24
        elseif b.kind == "dangerquiet" then fillAlpha = 0.14
        else fillAlpha = 0.86 end
    end
    if b.down and not b.off then fillAlpha = fillAlpha * 0.75 end
    b:Color(fill, look[2], fillAlpha, edgeAlpha)
    b.label:Look(nil, nil, color)
    b.icon:Set(b.iconName or "check", color)
    b.icon:SetShown(b.iconName ~= nil)
end

function W.Button(parent)
    local b = CreateFrame("Button", nil, parent)
    W.Skin(b, "small")
    b.kind = "normal"
    b.icon = W.Icon(b, "check", 14)
    b.label = W.Label(b, Style.size.small, "semibold")
    b.label:SetWordWrap(false)
    b:SetScript("OnEnter", function(self) self.over = true drawButton(self) tooltip(self) end)
    b:SetScript("OnLeave", function(self) self.over = false self.down = false drawButton(self) GameTooltip:Hide() end)
    b:SetScript("OnMouseDown", function(self) self.down = true drawButton(self) end)
    b:SetScript("OnMouseUp", function(self) self.down = false drawButton(self) end)
    b:SetScript("OnClick", function(self)
        if self.off or not self.action then return end
        if G.settings.sounds and PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        G.Safe("button", self.action, self)
    end)
    -- o: text, icon, kind, off, tip, action
    function b:Setup(o)
        self.kind, self.iconName, self.off, self.tip, self.action = o.kind or "normal", o.icon, o.off, o.tip, o.action
        self.label:SetText(o.text or "")
        self.over, self.down = false, false
        drawButton(self)
        self.icon:ClearAllPoints()
        self.label:ClearAllPoints()
        if o.text then
            local width = self.label:GetStringWidth()
            local shift = o.icon and 9 or 0
            self.label:SetPoint("CENTER", self, "CENTER", shift, 0)
            self.icon:SetPoint("CENTER", self, "CENTER", shift - width / 2 - 12, 0)
            self.need = width + (o.icon and 18 or 0) + 22
        else
            self.icon:SetPoint("CENTER", self, "CENTER", 0, 0)
            self.need = 28
        end
    end
    return b
end

function W.IconButton(parent, icon, tip, action)
    local b = W.Button(parent)
    b:SetSize(26, 26)
    b:Setup({ icon = icon, kind = "quiet", tip = tip, action = action })
    return b
end

------------------------------------------------------------------------------------------- flow

local factory = {}
function factory.text(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.label = W.Label(f, 13)
    f.label:SetPoint("TOPLEFT")
    -- Giving a frame such a script turns its mouse on, so this comes before it is turned off in Flow:Text.
    f:SetScript("OnEnter", tooltip)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end
function factory.icon(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.icon = W.Icon(f, "check", 16)
    f.icon:SetPoint("CENTER")
    return f
end
function factory.card(parent)
    local f = CreateFrame("Button", nil, parent)
    W.Skin(f, "card")
    f.stripe = f:CreateTexture(nil, "ARTWORK")
    f.stripe:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.stripe:SetWidth(3)
    f.stripe:SetPoint("TOPLEFT", 0, -10)
    f.stripe:SetPoint("BOTTOMLEFT", 0, 10)
    f:SetScript("OnEnter", function(self) if self.action then self:Color(self.hot or "hover", self.edgeName, 1, self.edgeAlpha) end tooltip(self) end)
    f:SetScript("OnLeave", function(self) self:Color(self.fillName, self.edgeName, self.fillAlpha, self.edgeAlpha) GameTooltip:Hide() end)
    f:SetScript("OnClick", function(self) if self.action then G.Safe("card", self.action, self) end end)
    return f
end
-- An on/off slider. The row around it takes the click.
function factory.toggle(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(32, 18)
    f.parts = {}
    for i, side in ipairs({ "LEFT", "RIGHT" }) do
        f.parts[i] = W.Icon(f, "circle", 18)
        f.parts[i]:SetPoint(side)
    end
    f.middle = f:CreateTexture(nil, "ARTWORK")
    f.middle:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.middle:SetPoint("LEFT", 9, 0)
    f.middle:SetSize(14, 18)
    f.knob = W.Icon(f, "circle", 12)
    f.knob:SetDrawLayer("OVERLAY")
    return f
end
function factory.bar(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back, f.front = f:CreateTexture(nil, "BACKGROUND"), f:CreateTexture(nil, "ARTWORK")
    for _, t in ipairs({ f.back, f.front }) do
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetPoint("TOPLEFT")
        t:SetPoint("BOTTOMLEFT")
    end
    return f
end
factory.button = W.Button

local Flow = {}
Flow.__index = Flow

function W.Flow(frame) return setmetatable({ frame = frame, pools = {}, used = {} }, Flow) end

function Flow:Take(kind)
    self.pools[kind] = self.pools[kind] or {}
    self.used[kind] = (self.used[kind] or 0) + 1
    local item = self.pools[kind][self.used[kind]]
    if not item then
        item = factory[kind](self.frame)
        self.pools[kind][self.used[kind]] = item
    end
    item:SetParent(self.box.frame)
    item:SetFrameLevel(self.box.frame:GetFrameLevel() + 1)
    item:ClearAllPoints()
    item:Show()
    return item
end

function Flow:Start(width)
    self.used = {}
    self.box = { frame = self.frame, x = 0, y = 0, width = width }
end
function Flow:Finish()
    for kind, pool in pairs(self.pools) do
        for i = (self.used[kind] or 0) + 1, #pool do pool[i]:Hide() end
    end
    return self.box.y
end
function Flow:Gap(size) self.box.y = self.box.y + size end

-- o: text, size, weight, color, indent, right (space kept free on the right), align
function Flow:Text(o)
    local box, f = self.box, self:Take("text")
    local indent = o.indent or 0
    local width = box.width - indent - (o.right or 0)
    f.label:Look(o.size or Style.size.body, o.weight or "regular", o.color or "text")
    f.label:SetWidth(width)
    f.label:SetWordWrap(not o.single)
    f.label:SetJustifyH(o.align or "LEFT")
    f.label:SetText(o.text or "")
    -- Lines are reused, so the hover text is set every time. Clicks and dragging still reach the window.
    f.tip = o.tip
    f:EnableMouse(false)
    if o.tip then f:SetMouseMotionEnabled(true) end
    f:SetMouseClickEnabled(false)
    local height = math.ceil(f.label:GetStringHeight())
    f:SetSize(width, height)
    f:SetPoint("TOPLEFT", box.frame, "TOPLEFT", box.x + indent, -(box.y + (o.lift or 0)))
    if not o.float then box.y = box.y + height end
    return f, height
end

-- Places an icon at the current line without moving down.
function Flow:Icon(name, size, color, x, y, alpha)
    local box, f = self.box, self:Take("icon")
    f:SetSize(size, size)
    f.icon:SetSize(size, size)
    f.icon:SetRotation(0)
    f.icon:Show() -- a reused icon may have been hidden by its last user
    f.icon:Set(name, color, alpha)
    f:SetPoint("TOPLEFT", box.frame, "TOPLEFT", box.x + (x or 0), -(box.y + (y or 0)))
    return f
end

-- Sits at the right end of the current line without moving down.
function Flow:Toggle(on)
    local box, f = self.box, self:Take("toggle")
    f:SetPoint("TOPRIGHT", box.frame, "TOPLEFT", box.x + box.width, -box.y)
    for _, part in ipairs(f.parts) do part:Set("circle", on and "accent" or "border") end
    paint(f.middle, on and "accent" or "border")
    f.knob:Set("circle", on and "bg" or "soft")
    f.knob:ClearAllPoints()
    f.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
end

-- o: fill, edge, fillAlpha, edgeAlpha, stripe, pad, action, tip
function Flow:Open(o)
    o = o or {}
    local box, f = self.box, self:Take("card")
    f.fillName, f.edgeName, f.fillAlpha, f.edgeAlpha = o.fill or "surface", o.edge or "border", o.fillAlpha or 1, o.edgeAlpha or 1
    f.action, f.tip, f.hot = o.action, o.tip, o.hot
    f:EnableMouse(o.action ~= nil or o.tip ~= nil)
    f:Color(f.fillName, f.edgeName, f.fillAlpha, f.edgeAlpha)
    f.stripe:SetShown(o.stripe ~= nil)
    if o.stripe then paint(f.stripe, o.stripe) end
    f:SetPoint("TOPLEFT", box.frame, "TOPLEFT", box.x, -box.y)
    f:SetWidth(box.width)
    local pad = o.pad or 12
    self.box = { frame = f, x = pad, y = o.padY or pad, width = box.width - pad * 2, outer = box, padY = o.padY or pad }
    return f
end
function Flow:Close()
    local inner = self.box
    local height = inner.y + inner.padY
    inner.frame:SetHeight(height)
    self.box = inner.outer
    self.box.y = self.box.y + height
end

function Flow:Bar(fraction, color, height)
    local box, f = self.box, self:Take("bar")
    f:SetPoint("TOPLEFT", box.frame, "TOPLEFT", box.x, -box.y)
    f:SetSize(box.width, height or 4)
    f.back:SetWidth(box.width)
    f.front:SetWidth(math.max(1, box.width * math.min(1, math.max(0, fraction))))
    f.front:SetShown(fraction > 0)
    paint(f.back, "border")
    paint(f.front, color or "accent")
    box.y = box.y + (height or 4)
end

function Flow:Line()
    local box, f = self.box, self:Take("bar")
    f:SetPoint("TOPLEFT", box.frame, "TOPLEFT", box.x, -box.y)
    f:SetSize(box.width, 1)
    f.back:SetWidth(box.width)
    f.front:Hide()
    paint(f.back, "border")
    box.y = box.y + 1
end

-- A row of buttons sharing the width. Wraps to another row when the words need more room.
function Flow:Buttons(list, height)
    local box, gap, rows, row, used = self.box, 8, {}, {}, 0
    height = height or math.max(30, G.Round(17 * G.settings.text + 13))
    -- Callers put false where a button doesn't apply, never nil, which would end the list early.
    local wanted = {}
    for _, o in ipairs(list) do if o then wanted[#wanted + 1] = o end end
    for _, o in ipairs(wanted) do
        local b = self:Take("button")
        b:Setup(o)
        if #row > 0 and used + gap + b.need > box.width then rows[#rows + 1] = row row, used = {}, 0 end
        used = used + (#row > 0 and gap or 0) + b.need
        row[#row + 1] = b
        row.used = used
    end
    rows[#rows + 1] = row
    for index, line in ipairs(rows) do
        local extra, x = (box.width - line.used) / #line, box.x
        for _, b in ipairs(line) do
            local width = b.need + extra
            b:SetSize(width, height)
            b:SetPoint("TOPLEFT", box.frame, "TOPLEFT", x, -box.y)
            x = x + width + gap
        end
        box.y = box.y + height + (index < #rows and gap or 0)
    end
end

------------------------------------------------------------------------------- scrolling window

-- A panel with a header, a scrolling body and an optional footer. Height follows the content.
function W.Window(name, width, strata)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata(strata or "MEDIUM")
    f:SetSize(width, 200)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    W.Skin(f, "panel", true)
    f.scroll = CreateFrame("ScrollFrame", nil, f)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetSize(width, 10)
    f.scroll:SetScrollChild(f.body)
    f.scroll:EnableMouseWheel(true)
    f.thumb = f:CreateTexture(nil, "OVERLAY")
    f.thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.thumb:SetWidth(3)
    f.flow = W.Flow(f.body)
    local function thumb()
        local range = math.max(0, f.body:GetHeight() - f.view)
        f.thumb:SetShown(range > 1)
        if range <= 1 then return end
        local size = math.max(24, f.view * f.view / f.body:GetHeight())
        f.thumb:SetHeight(size)
        f.thumb:ClearAllPoints()
        f.thumb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -(f.top + (f.view - size) * f.scroll:GetVerticalScroll() / range))
        paint(f.thumb, "muted", 0.7)
    end
    f.scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = math.max(0, f.body:GetHeight() - f.view)
        self:SetVerticalScroll(math.min(range, math.max(0, self:GetVerticalScroll() - delta * 40)))
        thumb()
    end)
    -- top and bottom are the header and footer heights.
    function f:Fit(content, top, bottom, maxHeight)
        self.top = top
        self.view = math.min(content, math.max(80, maxHeight - top - bottom))
        self.body:SetSize(self:GetWidth(), math.max(1, content))
        self.scroll:ClearAllPoints()
        self.scroll:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -top)
        self.scroll:SetSize(self:GetWidth(), self.view)
        self.scroll:SetVerticalScroll(math.min(self.scroll:GetVerticalScroll(), math.max(0, content - self.view)))
        self:SetHeight(top + self.view + bottom)
        thumb()
    end
    return f
end

-- Drag to move, remembering the top-left corner so the window grows downwards.
function W.Movable(frame, handle, store)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() if not G.settings.locked then frame.dragging = true frame:StartMoving() end end)
    handle:SetScript("OnDragStop", function()
        frame.dragging = false
        frame:StopMovingOrSizing()
        local saved = G.db[store]
        saved.x, saved.y = frame:GetLeft(), frame:GetTop()
        W.Place(frame, store)
    end)
end
function W.Place(frame, store, x, y)
    local saved = G.db[store]
    frame:ClearAllPoints()
    if saved.x then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved.x, saved.y)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x or 24, y or -190)
    end
end
