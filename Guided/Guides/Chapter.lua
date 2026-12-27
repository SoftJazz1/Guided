-- Turns a chapter written as one line of codes ("244a 244o 244t") into steps. Used by every guide file.
local _, G = ...
G.Guides = G.Guides or {}
--   minLevel/maxLevel  when a chapter is offered
--   races              who it is for, everyone when left out
--   chapter            its place in the journey; the next unfinished one is recommended
local ALLIANCE = { [1] = true, [3] = true, [4] = true, [7] = true, [95] = true }
local HORDE = { [2] = true, [5] = true, [6] = true, [8] = true, [96] = true }
--   strict             planned as one journey: chapters in order, and "L31" in the order means be level 31 before going on
--   whole              one zone after the other: the zone the player is in is finished before the route goes on to the next
--   why, land, notes   { ["244a"] = "..." }: the reason, a landmark (both for beginners), and a line everyone sees
--   join               only for characters who start following the route at this level or later
--   homes              { x, y, map, name, town, from, to }: an inn to set the Hearthstone at, a step of its own from one step until another
--   flights            { x, y, the step it comes before, zone if not the chapter's }
local kinds = { a = "accept", o = "objective", t = "turnin" }
local count = 0

-- "244a" means accept quest 244, "o" is its goal and "t" is handing it in.
local function parse(data, races)
    data.races, data.version, data.steps, data.why = data.races or races, 1, {}, data.why or {}
    data.parts, data.gates = {}, {}
    for _, stop in ipairs(data.flights or {}) do stop[3] = stop[3]:gsub("(%d+)([aot])", function(id, kind) return kinds[kind] .. ":" .. id end) end
    for _, home in ipairs(data.homes or {}) do
        for _, key in ipairs({ "from", "to" }) do home[key] = home[key] and home[key]:gsub("(%d+)([aot])", function(id, kind) return kinds[kind] .. ":" .. id end) end
    end
    for line in data.order:gmatch("[^\n]+") do
        -- "# Name" starts a named part of a long chapter.
        local part = line:match("^%s*#%s*(.-)%s*$")
        if part then data.parts[#data.parts + 1] = { #data.steps + 1, part } else
            for word in line:gmatch("%S+") do
                local id, kind = word:match("^(%d+)([aot])$")
                if id then
                    data.steps[#data.steps + 1] = { tonumber(id), kinds[kind], why = data.why[id .. kind], land = data.land and data.land[id .. kind], note = data.notes and data.notes[id .. kind] }
                else
                    data.gates[#data.gates + 1] = { #data.steps + 1, tonumber(word:match("^L(%d+)$")) }
                end
            end
        end
    end
    G.Guides[#G.Guides + 1] = data
end
local function chapter(races)
    return function(data)
        count = count + 1
        data.chapter = count
        parse(data, races)
    end
end
G.AllianceChapter, G.HordeChapter = chapter(ALLIANCE), chapter(HORDE)
