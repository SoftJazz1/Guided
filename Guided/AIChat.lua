-- GuidedAI: ask your own Claude or GPT a question without leaving the game. AILink carries the words, AIFacts says what it may know.
-- It only talks. A suggestion becomes a button, and nothing changes unless the player clicks it.
local _, G = ...
local API, State, Tracker, Data, Engine, Link, Facts = G.API, G.State, G.Tracker, G.Data, G.Engine, G.AILink, G.AIFacts
local Chat = {}
G.AIChat = Chat

------------------------------------------------------------------------------- suggestions

-- "GUIDED: follow 4182" or "GUIDED: journey onyxia" or "GUIDED: route 2482" or "GUIDED: place 48.1, 82.6, Mount Hyjal, Fel-Slime", on a line of its own. Anything Guided can't check is not offered.
-- Gives the name and what a yes does, or nothing and why not.
function Chat.Check(kind, what)
    if not (G.char and G.char.setup) or Data.status ~= "ready" then return end
    if kind == "journey" then
        for _, journey in ipairs(G.Journeys.List()) do
            if journey.key == what and State.level >= journey.level and G.Journeys.Status(journey) < journey.total then
                return journey.name, function() G.Journeys.Start(journey) end
            end
        end
        return
    end
    -- "48.1, 82.6, Mount Hyjal, Fel-Slime": a plain place. The zone has to be one the game knows.
    if kind == "place" then
        local x, y, zone, name = what:match("^([%d%.]+)[%s,]+([%d%.]+)[%s,]+([^,]+),%s*(.-)%s*$")
        x, y = tonumber(x), tonumber(y)
        local map = zone and Data.MapIn(zone:gsub("%s+$", ""), true)
        if not (x and y and map and name ~= "") or x <= 0 or y <= 0 or x >= 100 or y >= 100 then return end
        name = name:gsub("|", ""):sub(1, 60)
        return name, function() Engine.GoTo(map, x, y, name) end, nil, { map = map, x = x, y = y }
    end
    -- The zones from "Choose a route", by their number.
    if kind == "route" then
        for _, route in ipairs(G.Selector.Routes()) do
            if route.map == tonumber(what) then return route.name .. " route", function() Engine.SetRoute(route.map) end end
        end
        return
    end
    local id = kind == "follow" and tonumber(what)
    local quest = id and Data.Record(id)
    if not quest then return end
    local ok, why = Tracker.log[id] ~= nil, nil
    if not ok then
        for _, action in ipairs(Engine.Gather(true)) do if action.quest == id then ok = true break end end
        if not ok then ok, why = false, select(2, G.Selector.CanAccept(quest)) or "it doesn't suit you right now" end
    end
    if not ok then return nil, nil, ("Guided can't lead you to “%s”: %s."):format(quest.name, why) end
    return "“" .. quest.name .. "”", function() Engine.Follow(id, true) end
end
function Chat.Read(text)
    local kind, what, now
    text = text:gsub("([^\n]*GUIDED:)([^\n]*)\n?", function(_, code)
        local first, spot = code:match("^%s*([Nn]?[Oo]?[Ww]?)%s*[Pp][Ll][Aa][Cc][Ee]%s+(.+)$")
        if spot and not kind then kind, what, now = "place", spot, first:lower() == "now" return "" end
        local lead, k, w = code:match("^%s*([Nn]?[Oo]?[Ww]?)%s*(%a+)%s+(%w+)")
        if k and not kind then kind, what, now = k:lower(), w:lower(), lead:lower() == "now" end
        return ""
    end)
    -- Web links and bold don't show in the game: keep the words.
    text = text:gsub("%[([^%]\n]+)%]%(https?://[^%s)]+%)", "%1"):gsub("%*%*", "")
    return text, kind, what, now
end
-- An answer that gives a spot but no line for Guided still gets the button. Without a zone in it, it is about the one the
-- player is in. Where the player stands is often in the answer as well, and is not where they want to go.
function Chat.Spot(text)
    if Data.status ~= "ready" then return end
    local here
    for from, x, y in text:gmatch("()(%d+%.?%d*)%s*,%s*(%d+%.?%d*)") do
        local before = text:sub(math.max(1, from - 60), from - 1)
        local own = before:lower():match("you[^%d%.,]*$")
        own = own and #own < 25
        local same = math.abs(tonumber(x) - (State.x or -9)) < 0.3 and math.abs(tonumber(y) - (State.y or -9)) < 0.3
        local map = (x .. y):find(".", 1, true) and not own and (Data.MapIn(text) or State.map)
        if map and API.MapName(map) then
            local name = before:match("[Tt]he ([%w'%- ]-) is[%a ]*$") or text:match("^%s*[Tt]he (.-) is ") or text:match("^%s*(.-) is ") or ""
            if #name < 3 or #name > 50 or name:find("[%.,:\n]") then name = "The place from GuidedAI" end
            local what = ("%s, %s, %s, %s"):format(x, y, API.MapName(map), (name:gsub("^%l", string.upper)))
            if not same then return "place", what end
            here = here or what
        end
    end
    -- Only where the player already stands.
    if here then return "place", here end
end

-- A small chat window. The gnome button in the main window opens a new chat; a tab keeps the place while an answer is on its way.
local Style, W = G.Style, G.W
local QUICK = { { "What's next?", "What should I do next?" }, { "Near me", "What can I finish where I am right now?" }, { "Attunements", "What is left for my attunements, and what is the next step?" } }
local WIDTH = 360
local frame, tab
local lines, waiting, unread, fresh, problem = {}, nil, false, true, nil -- waiting: since when an answer is on its way
local connecting = false
local NAMES = { claude = "Claude", gpt = "GPT" }

local function shown() return frame ~= nil and frame:IsShown() end

local WRONG = {
    offline = "GuidedAI isn't answering. Is its window open? If it is, restart the game.", late = "That took too long. Try again.", reload = "The answer is ready, but it didn't get through. A quick reload shows it.",
    sound = "GuidedAI needs the game's sound switched on. The volume can be zero.",
}

-- Counts the seconds while something is on its way, never otherwise.
local watching = false
-- What it is up to while an answer is on its way: a new line every few seconds, never the same one twice in a row.
local QUIPS = {
    "Asking a murloc", "Bribing a goblin", "Consulting the spirits", "Waiting for the zeppelin", "Polymorphing the question", "Pestering Khadgar",
    "Kiting a devilsaur", "Rolling need on an answer", "Looking for Mankrik's wife", "Untangling a gryphon", "Waking the innkeeper", "Feeding the hunter's pet",
    "Reading the quest text", "Buffing the whole raid", "Fishing for answers", "Picking the lock", "Stealthing past the elites", "Arguing with a guard",
    "Dodging Hogger", "Counting to ten with Leeroy", "Waiting on the healer's mana", "Conjuring some water", "Corpse running", "Dusting off old tomes",
    "Checking behind the waterfall", "Asking for directions in Stonetalon", "Repairing at the anvil", "Sharpening the daggers", "Tracking humanoids", "Herding Tauren",
    "Decoding Gnomish blueprints", "Defusing a Goblin rocket", "Sobering up a dwarf", "Listening for whispers", "Hearthing back with news", "Summoning a second opinion",
    "Skinning the details", "Smelting the facts", "Disenchanting nonsense", "Mooncloth is on cooldown", "Outrunning a Fel Reaver", "Escorting the answer, slowly",
    "Asking in trade chat", "Ignoring trade chat", "Dancing on a mailbox", "Waiting for the boat to Theramore", "Swimming through fatigue", "Praying to Elune",
    "Dispelling confusion", "Setting up a campfire",
}
local EVERY = 5
local quip, quipAt
function Chat.Quip()
    local now = GetTime()
    if not quip or quipAt < waiting or now - quipAt >= EVERY then
        local pick = math.random(quip and #QUIPS - 1 or #QUIPS)
        if quip and pick >= quip then pick = pick + 1 end
        quip, quipAt = pick, now
    end
    return QUIPS[quip]
end

local function watch()
    if watching then return end
    watching = true
    C_Timer.After(1, function() watching = false Chat.Draw() end)
end

-- After any contact: a file of quest facts is written when the helper has none for this character.
local function afterwards()
    if Link.Online() and Link.facts ~= Facts.Key() and Facts.written ~= Facts.Key() then G.Safe("facts", Facts.Write) end
end

-- The chat is kept through a /reload, for the character it belongs to. The buttons in old answers are not.
local function keep()
    local list = {}
    for i = math.max(1, #lines - 19), #lines do list[#list + 1] = { me = lines[i].me, text = lines[i].text, agent = lines[i].agent, failed = lines[i].failed } end
    G.char.chat = G.char.chat or ("%08x"):format(math.random(0, 0x7FFFFFFF))
    G.db.ai.chat = #list > 0 and { owner = G.char.chat, fresh = fresh, lines = list } or nil
end

local function answered(result, text, agent)
    waiting = nil
    if result == "done" or result == "failed" then
        local clean, kind, what, now = Chat.Read(text or "")
        clean = clean:gsub("^%s+", ""):gsub("%s+$", "")
        local line = { agent = agent, failed = result == "failed", text = clean ~= "" and clean or "No answer came back." }
        if not kind and result == "done" then kind, what = Chat.Spot(clean) end
        if kind and result == "done" then
            local place
            line.name, line.go, line.why, place = Chat.Check(kind, what)
            -- Standing on it already: say so, there is nowhere to lead.
            if place then
                State.UpdatePosition()
                if (State.DistanceTo(place) or 1e5) <= 15 then line.go, line.here = nil, true end
                if line.here and clean == "" then line.text = line.name .. "." end
            end
        end
        -- "Guide me to..." sets the step at once. Anything else only offers the button.
        if now and line.go then line.go() line.led = true end
        -- Only the line for Guided came back: say the way in its place.
        if clean == "" and line.go then
            local way = Facts.Way(Engine.step)
            line.text = "Next: " .. line.name .. "." .. (way and " " .. way or "")
        end
        lines[#lines + 1] = line
        if result == "failed" then fresh = true end
    elseif result == "reload" then
        problem = WRONG.reload -- the question stays, and Start puts the answer under it
    else
        -- The question goes back in the box.
        problem = WRONG[result] or WRONG.late
        local last = table.remove(lines)
        if last and frame.box:GetText() == "" then frame.box:SetText(last.text) end
        if #lines == 0 then fresh = true end
    end
    unread = not shown()
    keep()
    afterwards()
    Chat.Draw(true)
end

function Chat.Send(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" or waiting or not Link.Installed() then return end
    problem = nil
    if Link.Send(fresh and "new" or "ask", G.Safe("assistant facts", Facts.Now, Link.Room(text), text) or "", text, answered) then
        waiting, fresh, connecting = GetTime(), false, false
        for _, line in ipairs(lines) do line.go = nil end
        lines[#lines + 1] = { me = true, text = text }
        frame.box:SetText("")
        keep()
    else problem = "That couldn't be sent. Try a shorter question." end
    Chat.Draw(true)
end

-- again: also look which AIs are ready now.
function Chat.Connect(again)
    if connecting or waiting then return end
    problem = nil
    connecting = Link.Send(again and "check" or "hello", "", "", function(result)
        connecting = false
        if result ~= "done" then problem = WRONG[result] or WRONG.offline end
        afterwards()
        Chat.Draw()
        if G.Panels.SettingsOpen() then G.Panels.Redraw() end
    end)
    Chat.Draw()
end

local ADD = {
    claude = "Press “Set up Claude” in the GuidedAI window. The Claude desktop app alone isn't enough, and the free plan doesn't work.",
    gpt = "Install the Codex app or Codex CLI from openai.com/codex, open it once and sign in with your own ChatGPT account.",
}
local SIGNIN = { claude = "Press “Sign in” in the GuidedAI window, or open a terminal, type claude and sign in. Then press Check connection.", gpt = "Open Codex and sign in with your ChatGPT account. Then press Check connection." }
local STEPS = { "In the game folder, open Interface, AddOns, Guided, GuidedAI and double-click “Start GuidedAI”.",
    "No Claude yet? Press “Set up Claude” in its window. It needs a paid Claude plan. For GPT, install Codex (openai.com/codex) and sign in.", "Quit the game completely and start it again." }

local function body(flow)
    if not Link.Installed() and Link.Silent() then return flow:Text({ text = WRONG.sound, color = "warning" }) end
    if not Link.Installed() then
        flow:Text({ text = "Ask your own Claude or GPT about your quests, right here. To set it up once:", color = "soft" })
        for i, words in ipairs(STEPS) do
            flow:Gap(8)
            flow:Text({ text = i .. ".", size = Style.size.small, weight = "semibold", color = "accent", float = true })
            flow:Text({ text = words, size = Style.size.small, color = "soft", indent = 20 })
        end
        flow:Gap(10)
        flow:Text({ text = "Don't want it? Settings, AI Assistant turns the button off.", size = Style.size.small, color = "muted" })
        flow:Gap(6)
        return
    end
    if #lines == 0 then
        flow:Text({ text = "What do you need help with?", color = "soft" })
        flow:Gap(10)
        local quick = {}
        for i, one in ipairs(QUICK) do quick[i] = { text = one[1], action = function() Chat.Send(one[2]) end } end
        flow:Buttons(quick)
        flow:Gap(10)
    end
    for _, line in ipairs(lines) do
        local words = line.text:gsub("|", "||")
        if line.me then
            flow:Gap(2)
            flow:Text({ text = "YOU", size = Style.size.label, weight = "semibold", color = "muted" })
            flow:Gap(3)
            flow:Text({ text = words, size = Style.size.small, color = "soft" })
        else
            flow:Open({ pad = 12, stripe = line.failed and "error" or "accent", fill = "raised" })
            if NAMES[line.agent] then
                flow:Text({ text = NAMES[line.agent]:upper(), size = Style.size.label, weight = "semibold", color = line.failed and "error" or "accent" })
                flow:Gap(3)
            end
            flow:Text({ text = words })
            if line.why then flow:Gap(8) flow:Text({ text = line.why, size = Style.size.small, color = "warning" }) end
            if line.here then flow:Gap(8) flow:Text({ text = "You're already here.", size = Style.size.small, weight = "semibold", color = "success" }) end
            if line.go then
                flow:Gap(11)
                if line.led then flow:Text({ text = "Guided is leading you there now.", size = Style.size.small, weight = "semibold", color = "success" }) flow:Gap(8) end
                flow:Buttons({ { text = "Lead me there", icon = "arrow", kind = "primary", tip = line.name, action = function() local go = line.go line.go = nil frame:Hide() go() end } })
            end
            flow:Close()
        end
        flow:Gap(10)
    end
    if waiting then
        flow:Text({ text = ("%s... %d s"):format(Chat.Quip(), GetTime() - waiting), size = Style.size.small, weight = "semibold", color = "accent" })
        flow:Gap(10)
    end
    if problem then
        flow:Text({ text = problem .. (problem == WRONG.offline and " Double-click GuidedAI on your desktop, or “Start GuidedAI” in the Guided folder." or ""), size = Style.size.small, color = "warning" })
        flow:Gap(9)
        if problem == WRONG.offline then flow:Buttons({ { text = "Connect", action = function() Chat.Connect() end } }) flow:Gap(10) end
        if problem == WRONG.reload then flow:Buttons({ { text = "Reload now", action = ReloadUI } }) flow:Gap(10) end
    end
end

local function inputHeight()
    frame.copy:Look()
    frame.copy:SetText((frame.box:GetText():gsub("|", "||")))
    frame.tall = math.max(48, math.min(190, math.ceil(frame.copy:GetStringHeight()) + 18))
    return frame.tall
end

-- newest: scroll down to the last line.
function Chat.Draw(newest)
    if not frame then return end
    if shown() then
        unread = false
        local on, there = Link.Online(), Link.Installed()
        frame:SetScale(G.settings.scale)
        frame:Color("bg", "border", math.max(G.settings.opacity, 0.96), 1)
        frame.heading:Look()
        frame.light:Set("circle", on and "success" or connecting and "warning" or "muted")
        frame.input:Color("surface", "border")
        Style.Font(frame.box, Style.size.body, "regular", "text")
        frame.hint:Look()
        frame.hint:SetShown(frame.box:GetText() == "")
        frame.send:Setup({ text = "Send", kind = "primary", off = waiting ~= nil, action = function() Chat.Send(frame.box:GetText()) end })
        frame.flow:Start(WIDTH - 36)
        frame.flow.box.x = 18
        body(frame.flow)
        local tall = there and inputHeight() or -10
        frame.input:SetShown(there)
        frame.send:SetShown(there)
        frame.new:SetShown(there)
        frame.new:Setup({ text = "New chat", off = #lines == 0 or waiting ~= nil, tip = "Clears this chat and starts over", action = Chat.New })
        frame.new:SetSize(frame.new.label:GetStringWidth() + 20, math.max(22, 18 * G.settings.text))
        if there then
            frame.input:SetHeight(tall)
            frame.box:SetHeight(tall - 16)
        end
        frame:Fit(frame.flow:Finish(), 50, tall + 28, 560)
        if newest then frame.scroll:SetVerticalScroll(math.max(0, frame.body:GetHeight() - frame.view)) end
    end
    if waiting then watch() end
    tab:SetShown(not shown() and (waiting ~= nil or unread))
    if not tab:IsShown() then return end
    tab:SetScale(G.settings.scale)
    tab:Color(unread and "raised" or "bg", unread and "success" or "border", 0.96, 1)
    tab.label:Look(nil, nil, unread and "text" or "soft")
    tab.label:SetText(unread and "GuidedAI has your answer" or Chat.Quip() .. "...")
    tab:SetSize(tab.label:GetStringWidth() + 46, 30)
end

function Chat.Open()
    if not frame then return end
    frame:Show()
    Chat.Draw(true)
    if not Link.Installed() then return end
    frame.box:SetFocus()
    if not Link.Online() then Chat.Connect() end
end
-- A clean chat. An answer on its way is waited for first.
local function clear() if not waiting then lines, fresh, problem, unread = {}, true, nil, false keep() end end
function Chat.New() clear() Chat.Open() end
-- The gnome button brings the chat back as it was left.
function Chat.Toggle() if shown() then frame:Hide() else Chat.Open() end end
function Chat.CanAsk() return frame ~= nil and G.settings.ai and not (IsMacClient and IsMacClient()) end

-- The little engineer has his own colours, so he is never tinted.
local function face(parent, size)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(size, size)
    t:SetTexture(Style.media .. "engineer.tga", nil, nil, "TRILINEAR")
    return t
end
Chat.Face = face
-- With the word "AI" next to him, or just the gnome where there is little room.
function Chat.Button(parent, word)
    local b = W.IconButton(parent, nil, "GuidedAI", Chat.Toggle)
    local gnome = face(b, 20)
    gnome:SetPoint("CENTER")
    function b:Fit()
        if not word then return end
        self:Setup({ text = "AI", tip = "GuidedAI", action = Chat.Toggle })
        self.label:ClearAllPoints()
        self.label:SetPoint("LEFT", 29, 0)
        gnome:ClearAllPoints()
        gnome:SetPoint("LEFT", 5, 0)
        self:SetSize(self.label:GetStringWidth() + 38, math.max(24, 20 * G.settings.text))
    end
    b:Hide()
    return b
end

function Chat.Create()
    if frame then return end
    frame = W.Window("GuidedAI", WIDTH, "HIGH")
    face(frame, 26):SetPoint("TOPLEFT", 16, -12)
    frame.heading = W.Label(frame, Style.size.title, "bold")
    frame.heading:SetPoint("TOPLEFT", 48, -18)
    frame.heading:SetText("GuidedAI")
    frame.light = W.Icon(frame, "circle", 9, "success")
    frame.light:SetPoint("LEFT", frame.heading, "RIGHT", 9, 0)
    frame.close = W.IconButton(frame, "close", "Close", function() frame:Hide() end)
    frame.close:SetPoint("TOPRIGHT", -12, -12)
    frame.new = W.Button(frame)
    frame.new:SetPoint("LEFT", frame.light, "RIGHT", 10, 0)
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT") head:SetPoint("TOPRIGHT", -40, 0) head:SetHeight(46)
    frame.new:SetFrameLevel(head:GetFrameLevel() + 2)
    G.db.ask, G.db.askTab = G.db.ask or {}, G.db.askTab or {}
    W.Movable(frame, head, "ask")
    if G.db.ask.x then W.Place(frame, "ask") else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
    tinsert(UISpecialFrames, "GuidedAI") -- Escape closes it

    frame.input = CreateFrame("Button", nil, frame)
    frame.input:SetPoint("BOTTOMLEFT", 18, 18)
    frame.input:SetSize(WIDTH - 36 - 70, 48)
    W.Skin(frame.input, "small")
    frame.box = CreateFrame("EditBox", nil, frame.input)
    frame.box:SetPoint("TOPLEFT", 10, -8)
    frame.box:SetSize(WIDTH - 36 - 90, 32)
    frame.box:SetMultiLine(true)
    frame.box:SetAutoFocus(false)
    frame.box:SetMaxLetters(300)
    Style.Font(frame.box, Style.size.body, "regular", "text")
    frame.input:SetScript("OnClick", function() frame.box:SetFocus() end)
    frame.box:SetScript("OnEscapePressed", function() frame:Hide() end)
    frame.box:SetScript("OnEnterPressed", function(box) Chat.Send(box:GetText()) end)
    -- The box grows with what is typed. A hidden copy of the text tells how tall it has to be.
    frame.copy = W.Label(frame.input, Style.size.body)
    frame.copy:SetPoint("TOPLEFT", 10, -8)
    frame.copy:SetWidth(WIDTH - 36 - 90)
    frame.copy:SetAlpha(0)
    frame.box:SetScript("OnTextChanged", function(box)
        frame.hint:SetShown(box:GetText() == "")
        local before = frame.tall
        if inputHeight() ~= before then Chat.Draw(true) end
    end)
    frame.hint = W.Label(frame.box, Style.size.body, "regular", "muted")
    frame.hint:SetPoint("TOPLEFT", 0, 0)
    frame.hint:SetText("Type here, Enter to send")
    frame.send = W.Button(frame)
    frame.send:SetSize(62, 48)
    frame.send:SetPoint("BOTTOMRIGHT", -18, 18)
    frame:SetScript("OnHide", function() frame.box:ClearFocus() Chat.Draw() end)

    tab = CreateFrame("Button", "GuidedAITab", UIParent)
    tab:SetFrameStrata("HIGH")
    tab:SetClampedToScreen(true)
    tab:SetMovable(true)
    W.Skin(tab, "small", true)
    face(tab, 22):SetPoint("LEFT", 8, 0)
    tab.label = W.Label(tab, Style.size.small, "semibold")
    tab.label:SetPoint("LEFT", 33, 0)
    tab.label:SetWordWrap(false)
    W.Movable(tab, tab, "askTab")
    if G.db.askTab.x then W.Place(tab, "askTab") else tab:SetPoint("TOP", UIParent, "TOP", 0, -8) end
    tab:SetScript("OnClick", Chat.Open)
    frame:Hide()
    tab:Hide()
    local old = G.db.ai.chat
    if type(old) == "table" and old.owner == G.char.chat and type(old.lines) == "table" then
        lines, fresh = old.lines, old.fresh ~= false
        -- Asked, but the game was reloaded before the answer came.
        if #lines > 0 and lines[#lines].me then
            local result, text, agent = Link.Waiting()
            if result then
                waiting = GetTime()
                local function show()
                    if Data.status == "loading" then return C_Timer.After(1, show) end
                    answered(result, text, agent)
                end
                C_Timer.After(1, show)
            else frame.box:SetText(table.remove(lines).text) end
        end
    end
end

---------------------------------------------------------------------------------- settings, AI

local STATUS = { ready = { "Connected", "success" }, signin = { "Sign-in required", "warning" }, missing = { "Not installed", "muted" } }
G.Panels.AddPage("AI", 5, function(flow, switches, choice)
    local own = G.db.ai
    switches(flow, { { "Show AI chat button", "The gnome in Guided's window.", G.settings, "ai" } })
    if not Link.Installed() then
        flow:Text({ text = "Not set up yet", weight = "semibold" })
        flow:Gap(5)
        for i, words in ipairs(STEPS) do flow:Text({ text = i .. ". " .. words, size = Style.size.small, color = "soft" }) flow:Gap(6) end
        return
    end
    local before = Link.Agent()
    choice(flow, "Preferred assistant", own, "use", { { "Automatic", "auto", "Claude if it's ready, otherwise GPT." }, { "Claude", "claude", "GPT steps in if Claude isn't ready." }, { "GPT", "gpt", "Claude steps in if GPT isn't ready." } },
        function() if Link.Agent() ~= before then clear() Chat.Draw() end end) -- the other one doesn't know this chat
    for _, id in ipairs({ "claude", "gpt" }) do
        local status = STATUS[own.have[id]] or { "Not checked yet", "muted" }
        flow:Open({ pad = 12, padY = 11 })
        flow:Text({ text = status[1], size = Style.size.small, weight = "semibold", color = status[2], align = "RIGHT", float = true })
        flow:Text({ text = NAMES[id] .. (Link.Agent() == id and ", answers now" or ""), size = Style.size.small, weight = "semibold", right = 120 })
        if own.have[id] ~= "ready" then flow:Gap(4) flow:Text({ text = own.have[id] == "signin" and SIGNIN[id] or ADD[id], size = Style.size.small, color = "soft" }) end
        flow:Close()
        flow:Gap(8)
    end
    if problem then flow:Text({ text = problem, size = Style.size.small, color = "warning" }) flow:Gap(8) end
    flow:Buttons({ { text = connecting and "Checking..." or "Check connection", off = connecting or waiting ~= nil, action = function() Chat.Connect(true) G.Panels.Redraw() end } })
    flow:Gap(8)
    flow:Text({ text = "Questions count toward your own plan. The AI can search the web and use Guided's quest facts, nothing else on your PC.", size = Style.size.small, color = "muted" })
end)
