-- Colours, fonts and spacing. Every other UI file asks here, so the look stays consistent.
local _, G = ...
local Style = {}
G.Style = Style
Style.media = "Interface\\AddOns\\Guided\\Media\\"

local function hex(code)
    return { tonumber(code:sub(1, 2), 16) / 255, tonumber(code:sub(3, 4), 16) / 255, tonumber(code:sub(5, 6), 16) / 255 }
end
local normal = {
    bg = hex("111318"), surface = hex("1A1D24"), raised = hex("242832"), hover = hex("2D323E"), border = hex("303641"),
    text = hex("F1F3F7"), soft = hex("A4ACBA"), muted = hex("717A89"),
    accent = hex("69A7FF"), success = hex("42C993"), warning = hex("F2B85A"), error = hex("EF7272"), black = hex("000000"),
}
local contrast = {
    bg = hex("000000"), surface = hex("0C0D10"), raised = hex("1C2029"), hover = hex("343B49"), border = hex("8A93A3"),
    text = hex("FFFFFF"), soft = hex("E3E7EE"), muted = hex("C2C8D2"),
    accent = hex("8DBDFF"), success = hex("5FE3AE"), warning = hex("FFCB73"), error = hex("FF9090"),
}
function Style.Color(name)
    return G.settings and G.settings.contrast and contrast[name] or normal[name]
end
function Style.Hex(name)
    local c = Style.Color(name)
    return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- The bundled font covers Latin, Greek and Cyrillic. Other languages use the game's own font.
local bundled = { enUS = 1, enGB = 1, deDE = 1, frFR = 1, esES = 1, esMX = 1, itIT = 1, ptBR = 1, ruRU = 1 }
local files = { regular = "Inter-Regular.ttf", semibold = "Inter-SemiBold.ttf", bold = "Inter-Bold.ttf" }
function Style.Font(label, size, weight, color)
    size = G.Round(size * (G.settings and G.settings.text or 1))
    local ok = bundled[GetLocale()] and label:SetFont(Style.media .. "Fonts\\" .. files[weight or "regular"], size, "")
    if not ok then label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") end
    local c = Style.Color(color or "text")
    label:SetTextColor(c[1], c[2], c[3], 1)
    label:SetShadowColor(0, 0, 0, label.shadow and 0.9 or 0)
    if label.shadow then label:SetShadowOffset(1, -1) end
    label:SetSpacing(size <= 13 and 3 or 2)
end

Style.size = { title = 14, objective = 18, body = 13, label = 11, small = 12 }
Style.pad = 14
