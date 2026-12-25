-- How long each level took, in time played. Counted while logged in, like the game's own /played.
local _, G = ...
local Times = {}
G.LevelTimes = Times
local level, since

-- Adds the time since the last look to the level it belongs to.
function Times.Count()
    if not (G.char and level) then return end
    local now = GetTime()
    G.char.times[level] = (G.char.times[level] or 0) + math.max(0, now - since)
    since = now
end

function Times.Start()
    level, since = UnitLevel("player"), GetTime()
    -- First seen part way through a level: its time so far isn't known.
    if not G.char.times[level] and (level > 1 or (UnitXP("player") or 0) > 0) then G.char.timesPart = level end
end

function Times.LevelUp(new)
    Times.Count()
    level = new or level
end

-- The answer to /played: everything on this character, and on this level.
function Times.Played(total, onLevel)
    if not (total and onLevel and level) then return end
    G.char.times[level], since = onLevel, GetTime()
    if G.char.timesPart == level then G.char.timesPart = nil end
    local known = 0
    for _, seconds in pairs(G.char.times) do known = known + seconds end
    G.char.timesBefore = math.max(0, total - known)
end

function Times.Text(seconds)
    local minutes = math.floor(seconds / 60)
    if minutes < 1 then return "under 1m" end
    if minutes < 60 then return minutes .. "m" end
    if minutes < 1440 then return ("%dh %02dm"):format(math.floor(minutes / 60), minutes % 60) end
    return ("%dd %dh"):format(math.floor(minutes / 1440), math.floor(minutes % 1440 / 60))
end

-- Newest level first: { level, seconds, now = still on it, part = only counted from part way }
function Times.List()
    Times.Count()
    local list = {}
    for n, seconds in pairs(G.char.times) do list[#list + 1] = { level = n, seconds = seconds, now = n == level, part = G.char.timesPart == n } end
    table.sort(list, function(a, b) return a.level > b.level end)
    return list
end
