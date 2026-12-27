-- How GuidedAI reaches the helper program on the player's PC. The game gives addons no other way out, so:
--   out: the message is drawn as dots of one pixel, almost black, in the top-left corner, which the helper reads from the screen
--   in:  the helper writes the answer into small spare addons (GuidedAI_S01 and on), and one of them is loaded
-- A silent sound file tells when there is something to load. Only text goes either way.
-- Adapted from "WoW AI" by chelinho139 (MIT license, see GuidedAI/THIRD-PARTY-LICENSE.txt).
local _, G = ...
local Link = {}
G.AILink = Link

local SLOTS, SIGNALS = 60, 300
local MOST = 3200
-- Size of a dot in pixels, dots in a row, and how bright they are. The helper has the same numbers. The large ones are only
-- drawn when the helper doesn't react to the small ones, for example because the picture is sharpened or stretched.
local SMALL, LARGE, WAIT = { cell = 1, row = 800, on = 0.2 }, { cell = 4, row = 200, on = 1 }, 3
local BASE = "Interface\\AddOns\\GuidedAI_Data\\"
local GIVE_UP, TOO_LONG = 12, 200 -- seconds without a sign of the helper, and for a whole answer
local LOOKS = { 1.5, 4, 8, 14, 22, 32, 45, 60, 80, 100, 130, 160, 190 } -- when to look without signals
local SAFETY = { 5, 45, 100, 180 } -- and with them, in case one is missed

local armed, unusable, seen -- the helper prepared the signals; they don't work; it answered since login
local pending, loginAt

----------------------------------------------------------------------------------- the squares

-- [C7 1B] [number, 2 bytes] [length, 2 bytes] [text] [checksum, 2 bytes], three bits to a square: red, green and blue each on or off.
function Link.Encode(id, text)
    local bytes = { 0xC7, 0x1B, math.floor(id / 256) % 256, id % 256, math.floor(#text / 256), #text % 256 }
    for i = 1, #text do bytes[#bytes + 1] = text:byte(i) end
    local a, b = 0, 0
    for i = 3, #bytes do a = (a + bytes[i]) % 255 b = (b + a) % 255 end
    bytes[#bytes + 1], bytes[#bytes + 2] = a, b
    local cells, held, bits = {}, 0, 0
    for _, byte in ipairs(bytes) do
        held, bits = held * 256 + byte, bits + 8
        while bits >= 3 do
            bits = bits - 3
            cells[#cells + 1] = math.floor(held / 2 ^ bits)
            held = held % 2 ^ bits
        end
    end
    if bits > 0 then cells[#cells + 1] = held * 2 ^ (3 - bits) end
    return cells
end

local strip, squares = nil, {}
local size, needLarge = SMALL, false
local function show(id, text, how)
    size = how
    if not strip then
        strip = CreateFrame("Frame", nil, UIParent)
        strip:SetFrameStrata("TOOLTIP")
        strip:SetFrameLevel(9000)
        -- One unit is one pixel of the screen, whatever the interface scale.
        strip:SetIgnoreParentScale(true)
        strip:SetScale(768 / select(2, GetPhysicalScreenSize()))
        strip:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    end
    local cells = Link.Encode(id, text)
    local total = #cells
    strip:SetSize(how.row * how.cell, math.ceil(total / how.row) * how.cell)
    for i = 1, math.max(total, #squares) do
        local t = squares[i]
        if not t then
            t = strip:CreateTexture(nil, "OVERLAY")
            squares[i] = t
        end
        if t.how ~= how then
            t.how = how
            t:SetSize(how.cell, how.cell)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", strip, "TOPLEFT", (i - 1) % how.row * how.cell, -math.floor((i - 1) / how.row) * how.cell)
        end
        local v = cells[i] or 0
        t:SetColorTexture(math.floor(v / 4) % 2 * how.on, math.floor(v / 2) % 2 * how.on, v % 2 * how.on, 1)
        t:SetShown(i <= total)
    end
    strip:Show()
end
local function hide() if strip then strip:Hide() end end
function Link.Drawn() return strip and strip:IsShown() and size.cell or nil end

------------------------------------------------------------------------------------- the signals

-- The game plays a sound file only if it was there when the game started, and only while it is still there. The helper takes
-- the files away once the game runs and puts one back as a signal. Nothing is asked before the helper says they are ready.
local function plays(file)
    local ok, will, handle = pcall(PlaySoundFile, BASE .. file .. ".wav", "Master")
    if ok and will and handle then pcall(StopSound, handle) end
    return ok and will and true or false
end
local function signal(kind, id) return armed ~= nil and not unusable and plays(("%s\\%03d"):format(kind, id)) end
local function ready(box)
    if type(box.armed) ~= "string" or box.armed == "" or box.armed == armed then return end
    armed, unusable = box.armed, false
    unusable = plays("ctl\\off") or not plays("ctl\\on-" .. (tonumber(box.on) or 0))
end

--------------------------------------------------------------------------------------- the slots

local function slot(i) return ("GuidedAI_S%02d"):format(i) end
function Link.Installed() return C_AddOns.DoesAddOnExist(slot(1)) end
-- Reads what the helper wrote last. Each slot can be read once until the next /reload.
local function look()
    for i = 1, SLOTS do
        local name = slot(i)
        if not C_AddOns.IsAddOnLoaded(name) then
            GuidedAI_Inbox = nil
            local loaded, why = C_AddOns.LoadAddOn(name)
            local box = GuidedAI_Inbox
            GuidedAI_Inbox = nil
            if not loaded then return nil, why == "DISABLED" and "off" or "missing" end
            -- Written before this login: left over from another time.
            if type(box) ~= "table" or type(box.now) ~= "number" or box.now < loginAt then return end
            return box
        end
    end
    return nil, "full"
end

---------------------------------------------------------------------------------------- sending

local function finish(result, text, agent)
    local job = pending
    pending = nil
    hide()
    if result == "offline" then seen = false end
    G.Safe("GuidedAI answer", job.done, result, text, agent)
end
local function heard()
    seen = true
    if not pending.heard then
        pending.heard = true
        if size == LARGE then needLarge = true end -- the small ones can't be read here, so don't wait for them again
        hide()
    end
end
local function read()
    local box, why = look()
    if why then return finish(why) end
    if not box or box.session ~= G.db.ai.token then return end
    ready(box)
    Link.facts = type(box.facts) == "string" and box.facts or ""
    if type(box.have) == "table" then G.db.ai.have = { claude = box.have.claude, gpt = box.have.gpt } end
    if box.got == pending.id then heard() end
    if pending.quick then
        if pending.heard then finish("done") end
        return
    end
    for _, answer in ipairs(type(box.answers) == "table" and box.answers or {}) do
        if answer.id == pending.id and type(answer.text) == "string" then return finish(answer.failed and "failed" or "done", answer.text, answer.agent) end
    end
end

local function tick()
    if not pending then return end
    local job, age = pending, GetTime() - pending.since
    if not job.heard and signal("ack", job.id) then heard() end
    if job.quick and job.heard then job.due = true end
    local due = (unusable or not armed) and LOOKS or SAFETY
    while (due[job.looks + 1] or 1e9) <= age do
        job.looks = job.looks + 1
        job.due = job.due or due == LOOKS or job.looks > 1 or not job.heard or job.quick
    end
    if job.heard and not job.told and not job.quick and signal("sig", job.id) then job.told, job.due = true, true end
    if job.due then job.due = nil read() end
    if pending ~= job then return end
    if not job.heard and size == SMALL and age > WAIT then show(job.id, job.message, LARGE) end
    if not job.heard and age > GIVE_UP then return finish("offline") end
    if age > TOO_LONG then return finish("late") end
    C_Timer.After(0.25, tick)
end

-- kind: "hello" (are you there?), "check" (which AIs are ready now?), "new" (a new conversation) or "ask" (goes on with the last one).
-- done(result, text): done, failed, offline, late, off, missing or full.
function Link.Send(kind, facts, text, done)
    if pending and not pending.quick or not Link.Installed() then return false end
    local own = G.db.ai
    -- A number whose signals were already used since the game started can't be used again.
    for _ = 1, SIGNALS do
        own.last = own.last % SIGNALS + 1
        if not (signal("ack", own.last) or signal("sig", own.last)) then break end
    end
    local clean = function(s) return (s:gsub("[%z\1-\9\11-\31]", " ")) end
    local message = table.concat({ own.token, own.last, kind, own.use, clean(facts), clean(text) }, "\31")
    if #message > MOST then return false end
    local running = pending ~= nil
    pending = { id = own.last, kind = kind, quick = kind == "hello" or kind == "check", since = GetTime(), looks = 0, done = done, message = message }
    show(own.last, message, needLarge and LARGE or SMALL)
    if not running then C_Timer.After(0.25, tick) end
    return true
end
function Link.Busy() return pending ~= nil end
function Link.Online() return seen end
-- Which AI will answer: the one picked, or the other when only that one is ready. The helper decides the same way.
function Link.Agent()
    local own = G.db.ai
    local first = own.use == "gpt" and "gpt" or "claude"
    if own.have[first] == "ready" then return first end
    local other = first == "gpt" and "claude" or "gpt"
    return own.have[other] == "ready" and other or nil
end

function Link.Start()
    loginAt = time() - 1
    G.db.ai = G.db.ai or {}
    local own = G.db.ai
    if type(own.token) ~= "string" then own.token = ("%08x"):format(math.random(0, 0x7FFFFFFF)) end
    own.last = tonumber(own.last) or 0
    if own.use ~= "claude" and own.use ~= "gpt" then own.use = "auto" end
    own.have = type(own.have) == "table" and own.have or {}
end
