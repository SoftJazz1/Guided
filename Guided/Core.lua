-- Shared namespace, messages between modules, and error containment.
local ADDON, G = ...
_G.Guided = G
G.name, G.version = ADDON, C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "unknown"
G.errors = {}

function G.Print(text)
    print("|cff69a7ffGuided|r  " .. tostring(text))
end

-- Runs fn; a failure is kept for /guided debug instead of breaking the whole window.
function G.Safe(label, fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    if #G.errors < 20 then G.errors[#G.errors + 1] = label .. ": " .. tostring(a) end
end

local listeners = {}
function G.On(message, fn)
    listeners[message] = listeners[message] or {}
    table.insert(listeners[message], fn)
end
function G.Fire(message, ...)
    for _, fn in ipairs(listeners[message] or {}) do G.Safe(message, fn, ...) end
end

-- Masks for newer races use bits above 32, so plain arithmetic is used instead of the bit library.
function G.HasMask(mask, flag)
    if not mask or mask == 0 then return true end
    if not flag or flag == 0 then return false end
    return math.floor(mask / flag) % 2 == 1
end

function G.Round(n) return math.floor(n + 0.5) end
