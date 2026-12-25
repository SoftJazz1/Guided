-- Addons can't look online. Instead, copies of Guided in a guild or group tell each other their version
-- number, and nothing else. Whoever has an older one gets a single line in chat.
local _, G = ...
local API = G.API
local Update = {}
G.Update = Update
local PREFIX, PAGE = "Guided", "github.com/SoftJazz1/Guided/releases"
local lastSent, told = {}, nil

-- "1.10.2" becomes 1010002, so versions compare as numbers. Anything else is ignored.
function Update.Number(text)
    if type(text) ~= "string" then return end
    local a, b, c = text:match("^(%d%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
    return a and tonumber(a) * 1e6 + tonumber(b) * 1e3 + tonumber(c)
end

function Update.Send(channel)
    if not (G.settings.updates and Update.Number(G.version)) then return end
    if channel == "GUILD" and not API.Call("IsInGuild") then return end
    if channel ~= "GUILD" and not API.Call("IsInGroup") then return end
    local now = GetTime()
    if lastSent[channel] and now - lastSent[channel] < 120 then return end
    lastSent[channel] = now
    API.Call("C_ChatInfo.SendAddonMessage", PREFIX, G.version, channel)
end

function Update.Heard(prefix, text, channel)
    if issecretvalue and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(channel)) then return end
    if prefix ~= PREFIX or not G.settings.updates then return end
    local theirs, mine = Update.Number(text), Update.Number(G.version)
    -- A jump of several big versions is a joke or a mistake.
    if not (theirs and mine) or theirs > mine + 2e6 then return end
    if theirs > mine and not told then
        told = true
        G.Print(("A newer version is out: %s. You have %s. Get it at %s"):format(text, G.version, PAGE))
    elseif theirs < mine and (channel == "GUILD" or channel == "PARTY" or channel == "RAID") then
        -- Wait a random moment, so a whole guild doesn't answer at once.
        C_Timer.After(2 + math.random() * 8, function() Update.Send(channel) end)
    end
end

function Update.Start()
    API.Call("C_ChatInfo.RegisterAddonMessagePrefix", PREFIX)
    C_Timer.After(12, function() Update.Send("GUILD") Update.Group() end)
end
function Update.Group() Update.Send(API.Call("IsInRaid") and "RAID" or "PARTY") end
