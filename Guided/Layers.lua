-- "No mobs? Swap layers": asks other players for an invite from another layer, joins, waits for the move and leaves again.
-- Three ways to ask, all at the click: other copies of Guided (hidden addon messages), players in the zone who have LayerSwap
-- or an addon that speaks its language (hidden whispers), and the public "layer" chat channel, where AutoLayer listens. Nothing is ever asked without a click, and nobody is invited unless the
-- player turned on "Help others swap layers".
local _, G = ...
local API, State = G.API, G.State
local Layers = {}
G.Layers = Layers

local PREFIX, SWAP = "GuidedLayer", "LayerSwap"
local SEARCH_FOR, ASK_MAX, AT_ONCE, SEARCH_GAP = 5, 49, 8, 3
local ASK_FOR, JOIN_FOR, MOVE_FOR, STAY, SHOW = 45, 10, 15, 3, 8 -- seconds
local HOST_GAP, HOST_SAME, GUEST_FOR = 15, 300, 60
local now -- the swap that is running
local note -- { text, tone, untilAt }
local loaded = false

local function plain(value) if issecretvalue and issecretvalue(value) then return nil end return value end
local function short(name) name = plain(name) return type(name) == "string" and name ~= "" and (name:match("^([^%-]+)") or name):lower() or nil end
local function me(name) return short(name) == short(API.Call("UnitName", "player")) end
local function grouped() return API.Call("IsInGroup") and true or false end
local function fighting() return API.Call("InCombatLockdown") and true or false end
local function chatLocked() return fighting() or API.Call("C_ChatInfo.InChatMessagingLockdown") and true or false end

local function redraw() if loaded then G.Main.Draw() end end
local function say(text, tone)
    note = { text = text, tone = tone or "soft", untilAt = GetTime() + SHOW }
    C_Timer.After(SHOW + 0.1, redraw)
    redraw()
end

-------------------------------------------------------------------------------- the public channel

-- Layer addons listen in "layer" and in a channel that changes each day, named after a checksum (Adler-32) of the realm
-- and the date. The game refuses some players in the first, so the others are tried in turn.
local function checksum(text)
    local a, b = 1, 0
    for i = 1, #text do a = (a + text:byte(i)) % 65521 b = (b + a) % 65521 end
    return ("%04x%04x"):format(b, a)
end
function Layers.Channels()
    local out = { "layer" }
    local day, realm = API.Call("C_DateAndTime.GetCurrentCalendarTime"), GetRealmName and GetRealmName()
    if day and day.monthDay and realm then
        for _, date in ipairs({ ("%02d-%02d-%04d"):format(day.monthDay, day.month, day.year), ("%04d-%02d-%02d"):format(day.year, day.month, day.monthDay),
            ("%02d-%02d-%04d"):format(day.month, day.monthDay, day.year) }) do out[#out + 1] = "layer" .. checksum(realm .. "-" .. date) end
    end
    return out
end

-- The channel's number, when the player is really in it. A refused channel stays listed, but switched off.
local function numberOf(name)
    if not GetChannelList then return end
    local list = { GetChannelList() }
    for i = 1, #list, 3 do
        local id, listed, off = plain(list[i]), plain(list[i + 1]), plain(list[i + 2])
        if type(listed) == "string" and listed:lower() == name then return not off and id or nil, off and true or false end
    end
end
function Layers.Channel()
    for _, name in ipairs(Layers.Channels()) do
        local id = numberOf(name)
        if id then return id, name end
    end
end

-- The channel is only for requests, so it stays out of the chat windows.
local function quiet(name)
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local frame = _G["ChatFrame" .. i]
        for _, listed in pairs(frame and frame.channelList or {}) do
            if type(listed) == "string" and listed:lower() == name then pcall(frame.RemoveChannel, frame, listed) break end
        end
    end
end

local joining
function Layers.Join(index)
    if not G.settings.layerSwap or Layers.Channel() then joining = nil return end
    -- The game blocks joining during a fight.
    if chatLocked() then joining = nil return end
    index = index or 1
    local name = Layers.Channels()[index]
    if not name then joining = nil return end
    joining = true
    local _, refused = numberOf(name)
    local join = JoinTemporaryChannel or JoinChannelByName
    if refused or not join then return Layers.Join(index + 1) end
    pcall(join, name)
    C_Timer.After(3, function()
        quiet(name)
        if numberOf(name) then joining = nil elseif joining then G.Safe("layers", Layers.Join, index + 1) end
    end)
end

-- "<AZ> <ALZxxxx> inv layer": how layer addons expect a request. The four letters are the zone's number in base 26.
local PARTS = { [1945] = "OL", [2521] = "ZI", [2665] = "ZI", [2524] = "DI" }
local function climb(map)
    local part, zone, id = "AZ", nil, map
    for _ = 1, 10 do
        local info = id and id > 0 and API.Call("C_Map.GetMapInfo", id)
        if not info then break end
        part = PARTS[id] or part
        if info.mapType == 3 then zone = zone or id end
        id = info.parentMapID
    end
    return part, zone or map or 0
end
function Layers.Request(map)
    local part, value = climb(map)
    local code = ""
    for _ = 1, 4 do code = string.char(65 + value % 26) .. code value = math.floor(value / 26) end
    return ("<%s> <ALZ%s> inv layer"):format(part, code)
end

-- Public chat may only be sent while the player clicks, so this runs straight from the button.
local blocked = {} -- what the game refused this session, so it isn't tried again
local function askPublic()
    if blocked.public then return false end
    local id, name = Layers.Channel()
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    if not (id and send) or chatLocked() then return false end
    now.channel = name
    return pcall(send, Layers.Request(State.map), "CHANNEL", nil, id) and true or false
end

--------------------------------------------------------------------------- players with LayerSwap

-- LayerSwap has no channel: it looks up who is in the zone and whispers them a hidden request, "inv layer <LS zone not layer r3>".
-- Hosts answer "heard name|layer|zone|flag" (h: an invite is coming) or "same" (same layer), and invite. Players without such
-- an addon see nothing. Layers are named differently by every addon, so Guided sends a made-up number as its own.
local searching, lastSearch
-- The game's Who lists would open by themselves when the answer arrives.
local function hush(on)
    if on then
        searching.hushed = {}
        for _, name in ipairs({ "LFGWhoListFrame", "FriendsFrame" }) do
            local frame = _G[name]
            if frame and frame:IsEventRegistered("WHO_LIST_UPDATE") and not frame:IsVisible() and pcall(frame.UnregisterEvent, frame, "WHO_LIST_UPDATE") then
                table.insert(searching.hushed, frame)
            end
        end
        API.Call("C_FriendList.SetWhoToUi", true)
    elseif searching then
        for _, frame in ipairs(searching.hushed) do pcall(frame.RegisterEvent, frame, "WHO_LIST_UPDATE") end
        API.Call("C_FriendList.SetWhoToUi", LFGWhoListFrame and LFGWhoListFrame:IsVisible() and true or false)
        searching = nil
    end
end
-- Only allowed during the click, like public chat.
local function search()
    local _, zone = climb(State.map)
    local info = API.Call("C_Map.GetMapInfo", zone)
    local send = C_FriendList and C_FriendList.SendWho
    if blocked.search or searching or not (send and info and info.name) or lastSearch and GetTime() - lastSearch < SEARCH_GAP then return false end
    lastSearch = GetTime()
    local mine = { swap = now, zone = zone, area = info.name }
    searching = mine
    hush(true)
    local ok = pcall(send, (WHO_TAG_ZONE or "z-") .. '"' .. info.name .. '"', Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social, { classIDs = {}, raceIDs = {}, uiMapIDs = { zone } })
    if not ok then hush(false) return false end
    C_Timer.After(SEARCH_FOR, function() if searching == mine then hush(false) end end)
    return true
end
local function whisperAll(mine, names, text)
    local at = 1
    local function some()
        if now ~= mine or now.phase ~= "asking" then return end
        for _ = 1, AT_ONCE do
            local name = names[at]
            if not name then break end
            at = at + 1
            now.asked[short(name)] = true
            now.count = now.count + 1
            API.Call("C_ChatInfo.SendAddonMessage", SWAP, text, "WHISPER", name)
        end
        redraw()
        if names[at] then C_Timer.After(1, function() G.Safe("layers", some) end) end
    end
    some()
end
local function found()
    local mine = searching
    if not mine then return end
    local near, others = {}, {}
    for i = 1, math.min(plain((API.Call("C_FriendList.GetNumWhoResults"))) or 0, 50) do
        local info = API.Call("C_FriendList.GetWhoInfo", i)
        local name = info and plain(info.fullName)
        if short(name) and not me(name) then table.insert(plain(info.area) == mine.area and near or others, name) end
    end
    hush(false)
    if now ~= mine.swap or not now then return end
    for _, name in ipairs(others) do near[#near + 1] = name end
    for i = #near, ASK_MAX + 1, -1 do near[i] = nil end
    whisperAll(now, near, ("inv layer <LS %d not %d-0 r3>"):format(mine.zone, math.random(100000, 999999)))
end

---------------------------------------------------------------------------------- which layer

-- Creatures carry the number of the copy of the zone they live in. Read again after a swap, it tells whether it worked.
local seen
-- The game never names a layer, so Guided gives each copy of a zone a letter, in the order the player finds them, and
-- remembers it for two hours. Creatures just across a border can belong to another copy, so without a known move it
-- takes three different creatures in a row to change the letter.
local KEEP, AGREE, FADE = 7200, 3, 10
local here, doubt, left -- { id, map }, { id, count, guid }, { id, till }
local function letter(id, map)
    G.db.layerNames = G.db.layerNames or {}
    local names = G.db.layerNames[map] or {}
    G.db.layerNames[map] = names
    local used, oldest = {}, nil
    for other, one in pairs(names) do if other ~= id and time() - one.at > KEEP then names[other] = nil end end
    for other, one in pairs(names) do
        used[one.n] = true
        if not oldest or one.at < names[oldest].at then oldest = other end
    end
    if not names[id] then
        local n = 1
        while used[n] do n = n + 1 end
        if n > 26 then n = names[oldest].n names[oldest] = nil end
        names[id] = { n = n }
    end
    names[id].at = time()
    return string.char(64 + names[id].n)
end
local function place(id, guid)
    if not State.map then return end
    if here and here.map == State.map and here.id ~= id then
        if not doubt or doubt.id ~= id then doubt = { id = id, count = 0 } end
        if doubt.guid ~= guid then doubt.count, doubt.guid = doubt.count + 1, guid end
        if doubt.count < AGREE then return end
    end
    doubt = nil
    local name = letter(id, State.map)
    if here and here.id == id and here.map == State.map and here.name == name then return end
    here = { id = id, map = State.map, name = name }
    redraw()
end
-- After a move the old creatures can linger for a moment.
local function forgetHere()
    if here then left = { id = here.id, till = GetTime() + FADE } end
    here, doubt = nil, nil
    if seen and left and seen.id == left.id then seen = nil end
end
-- The letter, and the game's own number for that copy, which is the same for everyone on it.
function Layers.Current()
    if here and here.map == State.map then return here.name, here.id:match("(%d+)$") end
end
function Layers.Saw(unit)
    local guid = plain(API.Call("UnitGUID", unit))
    if type(guid) ~= "string" then return end
    local server, copy = guid:match("^Creature%-%d+%-(%d+)%-%d+%-(%d+)%-")
    if not copy then return end
    local id = server .. "." .. copy
    if left and left.id == id and GetTime() < left.till then return end
    seen = { id = id, map = State.map, at = GetTime() }
    place(id, guid)
end
local function layerId() return seen and seen.map == State.map and GetTime() - seen.at < 300 and seen.id or nil end

---------------------------------------------------------------------------------------- the swap

local function addon(text, channel, target) return API.Call("C_ChatInfo.SendAddonMessage", PREFIX, text, channel, target) end

local function hidePopup(accepted)
    -- With a controller the game's own popup has to be closed by the player.
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return end
    local dialog = StaticPopup_FindVisible and StaticPopup_FindVisible("PARTY_INVITE")
    if dialog and accepted then dialog.inviteAccepted = 1 end -- or closing it would decline
    if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
end
local function leave() if grouped() then API.Call("C_PartyInfo.LeaveParty") end end

local function finish(text, tone)
    now = nil
    say(text, tone)
end
local function phase(name) now.phase, now.at = name, GetTime() redraw() end

local function leaderUnit()
    for i = 1, 4 do if API.Call("UnitIsGroupLeader", "party" .. i) then return "party" .. i end end
end
-- True while the game says someone in the group is on another layer.
local function apart(unit)
    local why = unit and API.Call("UnitPhaseReason", unit)
    return plain(why) ~= nil and plain(why) == (Enum and Enum.PhaseReason and Enum.PhaseReason.Sharding or 1)
end

local function moved()
    if not now or now.phase ~= "joined" then return end
    if not (now.before and seen and seen.id ~= now.before and seen.at > now.at) then forgetHere() elseif here and here.id ~= seen.id then left, here, doubt = { id = here.id, till = GetTime() + FADE }, nil, nil place(seen.id) end
    phase("moved")
    local mine = now
    C_Timer.After(STAY, function()
        if now ~= mine then return end
        leave()
        finish("You're on a new layer.", "success")
        note.was = mine.was or ""
        redraw()
    end)
end
local function again(who)
    if who then now.refused[who] = true end
    now.host = nil
    phase("asking")
end

local function tick()
    if not now then return end
    local mine, age = now, GetTime() - now.at
    if now.phase == "asking" then
        if GetTime() - now.started > ASK_FOR then
            if now.public and not now.sent then G.db.layerCheck = "not seen in " .. tostring(now.channel) end
            if now.count > 0 then return finish(("Asked %d players, but nobody could help. Try again in a minute."):format(now.count), "warning") end
            return finish(now.public and now.sent and "Nobody answered. Try again in a minute." or now.public and "The game didn't send the request. Try again."
                or "The layer channel isn't ready yet. Try again in a minute.", "warning")
        end
    elseif now.phase == "joining" then
        if age > JOIN_FOR then again(now.host) end
    elseif now.phase == "joined" then
        local away = apart(leaderUnit())
        if away then now.away = true end
        local id = layerId()
        if now.before and id and seen.at > now.at and id ~= now.before then moved()
        elseif not away and now.away and age > 6 then
            -- They're on one layer now, yet the player never moved: the host was pulled over instead.
            leave()
            return finish("The game moved them to you instead. You've likely swapped too often here: try later.", "warning")
        elseif age > MOVE_FOR or not away and not now.away and age > 6 then
            leave()
            again(now.host)
        end
    end
    if now == mine then C_Timer.After(0.5, function() G.Safe("layers", tick) end) end
end

function Layers.Stop()
    if not now then return end
    local inside = now.phase == "joined" or now.phase == "moved"
    now = nil
    if inside then leave() end
    note = nil
    redraw()
end

function Layers.Click()
    if now then return Layers.Stop() end
    if API.Call("IsInInstance") then return say("Not inside a dungeon.", "warning") end
    if grouped() then return say("Leave your group first.", "warning") end
    if API.Call("UnitIsDeadOrGhost", "player") then return say("Get back to your body first.", "warning") end
    if fighting() then return say("Finish the fight first.", "warning") end
    note = nil
    now = { phase = "asking", started = GetTime(), at = GetTime(), before = layerId(), offers = {}, refused = {}, asked = {}, count = 0, was = Layers.Current() }
    local ask = ("ASK %d %s"):format(State.map or 0, now.before or "-")
    local id = Layers.Channel()
    if id then addon(ask, "CHANNEL", tostring(id)) end
    if API.Call("IsInGuild") then addon(ask, "GUILD") end
    now.searched = search()
    now.public = askPublic()
    if not id and not joining then Layers.Join() end
    redraw()
    C_Timer.After(0.5, function() G.Safe("layers", tick) end)
end

local function known(guid)
    guid = plain(guid)
    if not guid or guid == "" then return false end
    return plain(API.Call("C_FriendList.IsFriend", guid)) or plain(API.Call("IsGuildMember", guid)) or plain(API.Call("C_BattleNet.GetGameAccountInfoByGUID", guid)) ~= nil
end
local function accept(name)
    now.host = short(name)
    phase("joining")
    API.Call("AcceptGroup")
    hidePopup(true)
end
local on = {}
function on.PARTY_INVITE_REQUEST(name, _, _, _, _, cross, _, guid)
    local who = short(name)
    if not (now and now.phase == "asking" and who) then return end
    if plain(cross) == false or now.refused[who] then
        -- Same layer as the player: no use. A friend's invite is never touched.
        if (now.offers[who] or now.asked[who] or now.public) and not known(guid) then API.Call("DeclineGroup") hidePopup() end
        return
    end
    if now.offers[who] or now.asked[who] or now.public and not known(guid) then accept(name) else now.waiting = who end
end
function on.GROUP_ROSTER_UPDATE()
    if now and now.phase == "joining" and grouped() then phase("joined") end
    Layers.Guests()
end
function on.GROUP_LEFT()
    if not now then return end
    if now.phase == "joined" then again(now.host) elseif now.phase == "moved" then finish("You're on a new layer.", "success") end
end
-- The request shows up in the channel once it is really sent. The result is kept for the debug report.
function on.CHAT_MSG_CHANNEL(_, sender, _, _, _, _, _, _, base)
    base = plain(base)
    if now and now.channel and type(base) == "string" and base:lower() == now.channel and me(sender) then now.sent = true G.db.layerCheck = "sent" end
end
local function stopped(addonName, what)
    if addonName == "Guided" and now and GetTime() - now.started < 1 then
        if tostring(plain(what)):find("SendWho") then
            blocked.search, now.searched = true, false
            hush(false)
        else blocked.public, now.public = true, false end
        G.db.layerCheck = "blocked " .. tostring(plain(what))
        redraw()
    end
end
on.ADDON_ACTION_BLOCKED, on.ADDON_ACTION_FORBIDDEN = stopped, stopped
on.WHO_LIST_UPDATE = found
function on.SHARD_TRANSFER()
    if now and now.phase == "joined" then moved() elseif not (now and now.phase == "moved") then forgetHere() redraw() end
end
function on.PLAYER_REGEN_ENABLED() if not joining then Layers.Join() end end
function on.NAME_PLATE_UNIT_ADDED(unit) Layers.Saw(unit) end
function on.PLAYER_TARGET_CHANGED() Layers.Saw("target") end
function on.UPDATE_MOUSEOVER_UNIT() Layers.Saw("mouseover") end

------------------------------------------------------------------------------- helping someone else

local guests, lastInvite, invited = {}, -1e3, {}
local function canHost()
    return G.settings.layerHost and not now and not chatLocked() and not API.Call("IsInInstance") and not API.Call("UnitIsDeadOrGhost", "player")
        and not grouped() and GetTime() - lastInvite > HOST_GAP
end
local function asked(who, sender, map, layer)
    if not canHost() or tonumber(map) ~= State.map then return end
    if invited[who] and GetTime() - invited[who] < HOST_SAME then return end
    -- Someone on this layer already gains nothing.
    if layer ~= "-" and layer == layerId() then return end
    lastInvite, invited[who], guests[who] = GetTime(), GetTime(), GetTime()
    addon("YES", "WHISPER", sender)
    API.Call("C_PartyInfo.InviteUnit", sender)
    C_Timer.After(GUEST_FOR, function()
        -- A guest who never left: only a group of exactly the two of them is given up.
        if guests[who] and grouped() and (API.Call("GetNumGroupMembers") or 0) == 2 and short(API.Call("UnitName", "party1")) == who then leave() end
        guests[who] = nil
    end)
end
-- In a group only for a moment, to change layers.
function Layers.Swapping() return now ~= nil or next(guests) ~= nil end
function Layers.Guests() if not grouped() then for who, at in pairs(guests) do if GetTime() - at > 20 then guests[who] = nil end end end end

function on.CHAT_MSG_ADDON(prefix, text, _, sender)
    prefix, text = plain(prefix), plain(text)
    local who = short(sender)
    if prefix == SWAP and type(text) == "string" and now and who and now.asked[who] then
        local asker, flag = text:match("^heard (.-)|[^|]*|[^|]*|([^|]*)$")
        if text == "same" then now.refused[who] = true elseif flag == "h" and me(asker) then now.offers[who] = true end
        return
    end
    if prefix ~= PREFIX or type(text) ~= "string" or not who or me(sender) then return end
    local map, layer = text:match("^ASK (%d+) ([%d%.%-]+)$")
    if map then return asked(who, plain(sender), map, layer) end
    if text == "YES" and now and now.phase == "asking" then
        now.offers[who] = true
        if now.waiting == who then accept(sender) end -- the invite was faster than the answer
    end
end

--------------------------------------------------------------------------------- what the window shows

-- Returns the button's words, and a line of text with its colour when there is something to say.
function Layers.View()
    if now then
        local words = { asking = now.count > 0 and ("Asked %d players nearby..."):format(now.count) or now.searched and "Looking for players on other layers..." or now.public and "Asking for another layer..." or "Asking other Guided players...", joining = "Joining...", joined = "Changing layer...", moved = "New layer! Leaving the group..." }
        return "Stop swapping", words[now.phase], now.phase == "moved" and "success" or "soft"
    end
    local name, number = Layers.Current()
    local tip = name and ("Letters are Guided's own, in the order you find the layers of a zone. The game's number for this one is %s: anyone with the same number is on your layer."):format(number)
        or "Guided reads the layer from creatures. Target one or move the mouse over it."
    if note and GetTime() < note.untilAt then
        local text = note.text
        if note.was and name and name ~= note.was then text = ("You're now on layer %s."):format(name) .. (note.was ~= "" and (" You were on %s."):format(note.was) or "") end
        return "No mobs? Swap layers", text, note.tone, tip
    end
    return "No mobs? Swap layers", name and "You're on layer " .. name or "Layer not known yet. Mouse over a creature.", "muted", tip
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...) if loaded then G.Safe("layers " .. event, on[event], ...) end end)
function Layers.Start()
    if loaded then return end
    loaded = true
    for event in pairs(on) do pcall(frame.RegisterEvent, frame, event) end
    API.Call("C_ChatInfo.RegisterAddonMessagePrefix", PREFIX)
    API.Call("C_ChatInfo.RegisterAddonMessagePrefix", SWAP)
    -- Late, so the player's own channels keep their numbers.
    C_Timer.After(20, function() G.Safe("layers", Layers.Join) end)
end
