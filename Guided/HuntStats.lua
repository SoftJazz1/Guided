-- Your own drop rates and respawn times, measured while you play. Nothing here comes from a list:
-- until enough has been seen, nothing is shown.
local _, G = ...
local API, Tracker, Data = G.API, G.Tracker, G.Data
local Stats = {}
G.Stats = Stats
local MIN_KILLS, MIN_MATCHES, SHARE, SLOT = 5, 5, 0.7, 4 -- seconds per slot when comparing times

local function hidden(value) return issecretvalue and issecretvalue(value) end
-- "Creature-0-server-instance-zone-ID-spawn"
local function creature(guid)
    if hidden(guid) or type(guid) ~= "string" then return end
    local id, spawn = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-(%x+)$")
    return tonumber(id), spawn
end
local function has(list, name)
    for _, n in ipairs(list or {}) do if n == name then return true end end
end
local function alone() return not (IsInGroup and IsInGroup()) end

-- Every unfinished goal in the log that is about this creature.
local function goalsFor(name, fn)
    for id, quest in pairs(Tracker.log) do
        for index, objective in ipairs(not quest.ready and quest.objectives or {}) do
            if not objective.finished then
                local target = Data.TargetFor(id, objective, index)
                if target and (target.type == "loot" or target.type == "kill") and has(target.npcs, name) then fn(id .. ":" .. index, target, objective) end
            end
        end
    end
end

------------------------------------------------------------------------------------ drop rates

-- Only your own kills while playing alone: in a group, others may loot what you killed.
function Stats.Killed(attacker, victim)
    if Data.status ~= "ready" or hidden(attacker) or not alone() then return end
    if attacker ~= API.Call("UnitGUID", "player") and attacker ~= API.Call("UnitGUID", "pet") then return end
    local name = Data.NpcName((creature(victim)))
    if not name then return end
    goalsFor(name, function(key, target)
        if target.type ~= "loot" then return end
        local row = G.db.drops[key] or { kills = 0, items = 0 }
        row.kills, G.db.drops[key] = row.kills + 1, row
    end)
end

local had = {}
function Stats.Count()
    if not G.db then return end
    local now = {}
    for id, quest in pairs(Tracker.log) do
        for index, objective in ipairs(quest.objectives) do
            local key, have = id .. ":" .. index, objective.numFulfilled or 0
            local row = G.db.drops[key]
            if row and had[key] and have > had[key] and alone() then row.items = row.items + have - had[key] end
            now[key] = have
        end
    end
    had = now
end

function Stats.DropText(id, index, left)
    local row = G.settings.dropRate and G.db.drops[id .. ":" .. index]
    if not row or row.kills < MIN_KILLS then return end
    if row.items == 0 then return ("No drop in %d kills yet"):format(row.kills) end
    local rate = row.items / row.kills
    return ("Your drop rate %d%%, about %d more to kill"):format(G.Round(math.min(1, rate) * 100), math.max(1, math.ceil(left / rate)))
end

---------------------------------------------------------------------------------- respawn times

local deaths, seen, votes, spawns = {}, {}, {}, {}
-- The end of a creature's ID holds the moment it appeared, in server seconds. Checked for being sensible.
local function appeared(spawn, now)
    local low = tonumber(spawn:sub(-6), 16)
    if not low then return end
    local age = (now - low % 0x800000) % 0x800000
    return age < 86400 and now - age or nil
end

function Stats.Died(guid)
    if Data.status ~= "ready" then return end
    local id, spawn = creature(guid)
    local name, now = id and Data.NpcName(id), API.Call("GetServerTime")
    if not (name and now) or seen[guid] == "dead" then return end
    local wanted
    goalsFor(name, function() wanted = true end)
    if not wanted then return end
    seen[guid] = "dead"
    local list = deaths[id] or { name = name }
    deaths[id] = list
    list[#list + 1] = now
    if #list > 40 then table.remove(list, 1) end
end

-- The wait that keeps coming back between a death and a new arrival is the respawn time.
function Stats.Saw(unit)
    if not next(deaths) then return end
    local guid = API.Call("UnitGUID", unit)
    local id, spawn = creature(guid)
    local list, now = id and deaths[id], API.Call("GetServerTime")
    if not (list and now) or seen[guid] then return end
    seen[guid] = "alive"
    local at = appeared(spawn, now)
    if not at or at < list[1] + 10 then return end
    local count, voted = votes[id] or {}, {}
    votes[id], spawns[id] = count, (spawns[id] or 0) + 1
    for _, death in ipairs(list) do
        local wait = at - death
        local slot = math.floor(wait / SLOT)
        if wait >= 10 and wait <= 1800 and not voted[slot] then voted[slot], count[slot] = true, (count[slot] or 0) + 1 end
    end
    local best, top, second = nil, 0, 0
    for slot in pairs(count) do
        for from = slot - 1, slot do
            local n = (count[from] or 0) + (count[from + 1] or 0)
            if n > top then best, top = from, n end
        end
    end
    for slot in pairs(count) do
        if best and math.abs(slot - best) > 2 then second = math.max(second, (count[slot] or 0) + (count[slot + 1] or 0)) end
    end
    -- Strict on purpose: better no timer than a wrong one.
    if top >= MIN_MATCHES and top >= second + 2 and top >= spawns[id] * SHARE then G.db.respawn[id] = (best + 1) * SLOT
    elseif spawns[id] >= 8 and top < spawns[id] * 0.5 then G.db.respawn[id] = nil end
end

local function clock(seconds) return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60) end
function Stats.RespawnText(target)
    if not (G.settings.respawnTimer and target and target.npcs) then return end
    local now, next, wait = API.Call("GetServerTime"), nil, nil
    if not now then return end
    for id, list in pairs(deaths) do
        local respawn = G.db.respawn[id]
        if respawn and has(target.npcs, list.name) then
            wait = wait or respawn
            for _, death in ipairs(list) do
                local left = death + respawn - now
                if left > 0 and (not next or left < next) then next, wait = left, respawn end
            end
        end
    end
    if next then return ("Next respawn in %s"):format(clock(next)) end
    return wait and ("Respawns after about %s"):format(clock(wait)) or nil
end

function Stats.Forget() deaths, seen, votes, spawns = {}, {}, {}, {} end
