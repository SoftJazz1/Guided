-- How GuidedAI reaches the helper program on the player's PC. The game gives addons no other way out, so:
--   out: the message is drawn as dots of one pixel, almost black, in the top-left corner, which the helper reads from the screen
--   in:  the helper switches empty sound files in Guided\GuidedAI\signals on and off; which of them "play" spells the answer
-- The answer is also in GuidedAI\Inbox.lua, which the game reads at the next /reload. Only text goes either way.
-- Adapted from "WoW AI" by chelinho139 (MIT license, see GuidedAI/THIRD-PARTY-LICENSE.txt).
local _, G = ...
local API = G.API
local Link = {}
G.AILink = Link

local SIGNALS = 300
local MOST = 3200
-- Size of a dot in pixels, dots in a row, and how bright they are. The helper has the same numbers. The large ones are only
-- drawn when the helper doesn't react to the small ones, for example because the picture is sharpened or stretched.
local SMALL, LARGE, WAIT = { cell = 1, row = 800, on = 0.2 }, { cell = 4, row = 200, on = 1 }, 3
local BASE = "Interface\\AddOns\\Guided\\GuidedAI\\signals\\"
-- An answer comes in pieces of 128 bytes, one file for each bit. The helper has the same numbers.
local BITS, PIECE = 1024, 122
local GIVE_UP, TOO_LONG, LOST = 12, 200, 45 -- seconds without a sign of the helper, for a whole answer, and for getting one across

local seen -- it answered since login
local pending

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

-- The game plays a sound file only if it was there when the game started, and only while it is there now. The helper takes
-- the files away once the game runs, and from then on puts them back and takes them away again to say something.
local function plays(file)
    local ok, will, handle = pcall(PlaySoundFile, BASE .. file .. ".wav", "Master")
    if ok and will and handle then pcall(StopSound, handle) end
    return ok and will and true or false
end
-- Before the helper has taken them away, every file plays and none of them means anything.
local function armed() return not plays("ctl\\off") and (plays("ctl\\on-0") or plays("ctl\\on-1")) end
local function signal(kind, id) return plays(("%s\\%03d"):format(kind, id)) end
-- "here" is never taken away. Without it the game started before the helper made the files.
local installed
function Link.Installed()
    if not installed then installed = plays("here") end
    return installed
end
function Link.Silent() return API.Call("C_CVar.GetCVar", "Sound_EnableAllSound") == "0" end

-- Reads the files a bit at a time, so the game never stutters. One of two clock files tells which piece is there now.
-- [number, 2 bytes] [which piece] [of how many] [122 bytes, filled up with zeros] [checksum, 2 bytes]
local function piece(bytes)
    local a, b = 0, 0
    for i = 1, 126 do a = (a + bytes[i]) % 255 b = (b + a) % 255 end
    if a ~= bytes[127] or b ~= bytes[128] or bytes[4] == 0 or bytes[3] >= bytes[4] then return end
    local text = {}
    for i = 1, PIECE do text[i] = string.char(bytes[4 + i]) end
    return bytes[1] * 256 + bytes[2], bytes[3], bytes[4], table.concat(text)
end
local function listen(job)
    local air = job.air
    if not air then air = { parts = {}, count = 0 } job.air = air end
    if not air.at then
        local clock = plays("clk\\0") and 0 or plays("clk\\1") and 1 or nil
        -- The same clock again after a while is a later piece: at a few frames a second the change in between goes unseen.
        if not clock or clock == air.clock and GetTime() - air.since < 0.6 then return end
        air.clock, air.since, air.at, air.bytes, air.held = clock, GetTime(), 0, {}, 0
    end
    -- A piece is there for 0.3 seconds. Slower games read more of it per frame, down to all at once.
    for _ = 1, math.ceil(BITS / math.max(1, math.min(8, math.floor((API.Call("GetFramerate") or 60) * 0.2)))) do
        air.held = air.held * 2 + (plays(("bit\\%04d"):format(air.at)) and 1 or 0)
        air.at = air.at + 1
        if air.at % 8 == 0 then air.bytes[#air.bytes + 1], air.held = air.held, 0 end
        if air.at == BITS then break end
    end
    if air.at < BITS then return end
    air.at = nil
    local id, number, total, text = piece(air.bytes)
    if not id then air.clock = nil return end -- it changed while being read: look again
    if id ~= job.id then return end
    if not air.parts[number] then air.parts[number], air.count, job.told = text, air.count + 1, GetTime() end
    if air.count < total then return end
    local all = {}
    for i = 0, total - 1 do all[#all + 1] = air.parts[i] or "" end
    return (table.concat(all):gsub("%z+$", ""))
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
-- session, Claude, GPT, which quest facts the helper has, who answered, failed or not, the answer
local function read(message)
    local f = {}
    for part in (message .. "\31"):gmatch("(.-)\31") do f[#f + 1] = part end
    if #f ~= 7 or f[1] ~= G.db.ai.token then return end
    Link.facts = f[4]
    G.db.ai.have = { claude = f[2], gpt = f[3] }
    if pending.quick then return finish("done") end
    if f[7] ~= "" then finish(f[6] == "1" and "failed" or "done", f[7], f[5]) end
end

local function tick()
    if not pending then return end
    local job, age = pending, GetTime() - pending.since
    if not job.told then
        local on = armed()
        if on and not job.heard and signal("ack", job.id) then heard() end
        if on and job.heard and signal("sig", job.id) then job.told = GetTime() end
    end
    if job.told then
        local message = listen(job)
        if message then
            read(message)
            if pending == job then job.air = nil end -- not for us: listen again
        end
        if pending == job and GetTime() - job.told > LOST then return finish(job.quick and "offline" or "reload") end
    end
    if pending ~= job then return end
    if not job.heard and size == SMALL and age > WAIT then show(job.id, job.message, LARGE) end
    if not job.heard and age > GIVE_UP then return finish(Link.Silent() and "sound" or "offline") end
    if age > TOO_LONG + LOST then return finish("late") end
    C_Timer.After(job.told and 0.01 or 0.25, tick)
end

-- How much room a question leaves for the facts.
function Link.Room(text) return MOST - 40 - #text end

-- kind: "hello" (are you there?), "check" (which AIs are ready now?), "new" (a new conversation) or "ask" (goes on with the last one).
-- done(result, text): done, failed, offline, late, sound, or reload (the answer is there, but only a /reload brings it).
function Link.Send(kind, facts, text, done)
    if pending and not pending.quick or not Link.Installed() then return false end
    local own = G.db.ai
    -- A number whose signals are still there from an earlier question isn't used again.
    local on = armed()
    for _ = 1, SIGNALS do
        own.last = own.last % SIGNALS + 1
        if not on or not (signal("ack", own.last) or signal("sig", own.last)) then break end
    end
    local clean = function(s) return (s:gsub("[%z\1-\9\11-\31]", " ")) end
    local message = table.concat({ own.token, own.last, kind, own.use, clean(facts), clean(text) }, "\31")
    if #message > MOST then return false end
    local running = pending ~= nil
    pending = { id = own.last, kind = kind, quick = kind == "hello" or kind == "check", since = GetTime(), done = done, message = message }
    show(own.last, message, needLarge and LARGE or SMALL)
    if not running then C_Timer.After(0.25, tick) end
    return true
end
-- The answer to the last question, when it came while the game was reloading or didn't get across before it.
function Link.Waiting()
    local box, own = GuidedAI_Inbox, G.db.ai
    if type(box) ~= "table" or box.session ~= own.token or box.id ~= own.last or type(box.text) ~= "string" then return end
    return box.failed and "failed" or "done", box.text, box.agent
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
    G.db.ai = G.db.ai or {}
    GuidedAIFacts = nil -- the helper has the saved copy
    local own = G.db.ai
    if type(own.token) ~= "string" then own.token = ("%08x"):format(math.random(0, 0x7FFFFFFF)) end
    own.last = tonumber(own.last) or 0
    if own.use ~= "claude" and own.use ~= "gpt" then own.use = "auto" end
    own.have = type(own.have) == "table" and own.have or {}
end
