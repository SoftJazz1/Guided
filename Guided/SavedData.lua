-- Saved settings (shared by all characters) and progress (one per character).
local _, G = ...
local DATA_VERSION = 1

local accountDefaults = {
    settings = {
        detail = "beginner", switching = "ask", scale = 1, text = 1, opacity = 0.97,
        locked = false, hideInCombat = false, hideTracker = false, contrast = false, sounds = false,
        milestones = true, checklist = true, shopping = true, layerSwap = true, layerHost = false, autoPin = false, mapPins = true, mapDots = true, miniDots = true, onTheWay = true, autoAccept = false, autoTurnIn = false, together = false, rest = true, arrow = true, arrowSize = 72, targets = true, targetPing = false, outline = false, sparkles = true, objectArrow = true, questItems = true, tags = false, dropRate = true, respawnTimer = true, updates = true, journeyNews = true, ai = true, width = 340, maxHeight = 640,
    },
    window = {}, compact = {}, arrow = {}, targets = {}, mapIcon = {}, drops = {}, respawn = {},
}
local characterDefaults = {
    setup = false, route = nil, lastRoute = nil, compactMode = false, hidden = false, paused = false,
    skipped = {}, manual = {}, unavailable = {}, seen = {}, known = {}, routeHistory = {},
    flights = {}, learned = {}, home = {}, deaths = {}, last = {}, times = {},
    journeysTold = {}, prefs = { group = false, dungeons = false, harder = 5 }, hard = {}, notYet = {},
}

local function fill(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            fill(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

-- Each entry upgrades data saved by that version to the next one.
local migrations = {}

local function load(saved, defaults)
    if type(saved) ~= "table" then saved = {} end
    local version = tonumber(saved.version) or DATA_VERSION
    while version < DATA_VERSION do
        if migrations[version] then G.Safe("migration", migrations[version], saved) end
        version = version + 1
    end
    saved.version = math.max(version, DATA_VERSION)
    return fill(saved, defaults)
end

function G.LoadSavedData()
    GuidedDB = load(GuidedDB, accountDefaults)
    GuidedCharDB = load(GuidedCharDB, characterDefaults)
    G.db, G.settings, G.char = GuidedDB, GuidedDB.settings, GuidedCharDB
    -- Before 1.4.0 a quest could be marked as not there from anywhere, even by mistake. Those marks go, once.
    if not G.char.missingChecked then G.char.unavailable, G.char.missingChecked = {}, true end
    -- 1.8.0 and 1.8.1 put the steps from 20 to Mount Hyjal in another order, so how far someone was in those chapters says nothing any more.
    if G.char.order ~= 3 then
        for id in pairs(type(G.char.reached) == "table" and G.char.reached or {}) do
            local n = tonumber(tostring(id):match("^[ah]%-main%-(%d+)$"))
            if n and n < 16 then G.char.reached[id] = nil end
        end
        G.char.order = 3
    end
    -- Until the player says otherwise, only experienced players start without the extra help.
    if type(G.settings.tips) ~= "boolean" then G.settings.tips = G.settings.detail ~= "experienced" end
end

function G.SetDetail(detail) G.settings.detail, G.settings.tips = detail, detail ~= "experienced" end

function G.ResetCharacter()
    -- Time played isn't part of the guide's notes, so it stays.
    local old = G.char or {}
    GuidedCharDB = load({ times = old.times, timesPart = old.timesPart, timesBefore = old.timesBefore }, characterDefaults)
    G.char = GuidedCharDB
end

function G.ResetWindow()
    G.db.window, G.db.compact, G.db.arrow, G.db.targets, G.db.mapIcon = {}, {}, {}, {}, {}
    for key, value in pairs(accountDefaults.settings) do
        if key == "scale" or key == "text" or key == "width" or key == "maxHeight" or key == "arrowSize" or key == "opacity" then
            G.settings[key] = value
        end
    end
end
