-- /guided debug: a report to copy when something looks wrong. No names, realm or account details.
local _, G = ...
local Debug = {}
G.Debug = Debug

function Debug.Report()
    local S, E, T, D = G.State, G.Engine, G.Tracker, G.Data
    local out = {}
    local function add(...) out[#out + 1] = string.format(...) end
    local version, build, _, interface = G.API.Call("GetBuildInfo")
    add("Guided %s, game %s (%s), interface %s", G.version, tostring(version), tostring(build), tostring(interface))
    add("Level %d %s %s (race %s), %s", S.level, tostring(S.race), tostring(S.class), tostring(S.raceID), tostring(S.faction))
    add("Map %s %s at %s", tostring(S.map), tostring(S.zone), S.x and ("%.1f, %.1f"):format(S.x, S.y) or "unknown")
    add("Quest data: %s, %d possible quests", D.status, #D.list)
    add("Route: %s, detail: %s, switching: %s", tostring(G.char.route or "automatic"), G.settings.detail, G.settings.switching)
    local step = E.step
    if step then
        add("Step: %s (%s), last update: %s", tostring(step.key), step.title, tostring(E.reason))
        if step.place and step.place.x then add("Destination: map %s at %.1f, %.1f", tostring(step.place.map), step.place.x, step.place.y) end
        if step.position then add("From guide: %s step %d", step.guide.id, step.position) end
        for _, r in ipairs(step.reasons or {}) do add("  %+.0f %s", r.points or 0, tostring(r.why)) end
    end
    add("Quest log (%d):", T.count)
    for id, quest in pairs(T.log) do add("  %d %s: %s", id, tostring(quest.title), T.StateOf(id)) end
    add("Next best:")
    for i = 1, math.min(5, #E.options) do add("  %.0f %s %s", E.options[i].score, E.options[i].key, tostring(E.options[i].questName)) end
    add("Waiting on something:")
    local shown = 0
    for _, quest in ipairs(D.byMap[S.map or 0] or {}) do
        local ok, why, need = G.Selector.CanAccept(quest)
        if not ok and shown < 8 and why ~= "already finished" and why ~= "already in your quest log" then
            shown = shown + 1
            add("  %d %s: %s%s", quest.id, quest.name, why, need and " (" .. need .. ")" or "")
        end
    end
    if G.db.layerCheck then add("Layer request: %s", G.db.layerCheck) end
    local missing = {}
    for name in pairs(G.missing) do missing[#missing + 1] = name end
    add("Unsupported here: %s", #missing > 0 and table.concat(missing, ", ") or "none")
    add("Problems: %s", #G.errors > 0 and table.concat(G.errors, "\n  ") or "none")
    return table.concat(out, "\n")
end
