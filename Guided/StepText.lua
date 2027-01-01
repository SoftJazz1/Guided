-- Words for each step, in three levels of detail. Facts come in; only sentences are made here.
local _, G = ...
local API = G.API
local Text = {}
G.StepText = Text

local function key(binding, fallback)
    local bound = API.Key(binding)
    return bound and ("press |cffF1F3F7%s|r"):format(bound) or fallback
end
Text.Key = key

local function list(names)
    if not names or #names == 0 then return end
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
end

local make = {}

function make.accept(step, detail)
    if step.item then
        return ("%s drops from enemies%s. Right-click it in your bags to start “%s”."):format(step.item, step.place.dungeon and " in " .. step.place.dungeon or "", step.questName)
    end
    local who = step.place.name or "the quest giver"
    if detail == "experienced" then return ("Accept “%s”."):format(step.questName) end
    if step.place.kind == "object" then
        if detail == "normal" then return ("Click %s to accept “%s”."):format(who, step.questName) end
        return ("Look for %s with a yellow exclamation mark (!) above it. Right-click it, read the quest, then choose Accept."):format(who)
    end
    if detail == "normal" then return ("Talk to %s and accept “%s”."):format(who, step.questName) end
    return ("Follow the arrow to %s. Look for the yellow exclamation mark (!) above their head, right-click them, then choose Accept. The quest is called “%s”."):format(who, step.questName)
end

function make.turnin(step, detail)
    local who = step.place.name or "the quest giver"
    if detail == "experienced" then return ("Hand in “%s”."):format(step.questName) end
    if detail == "normal" then return ("Return to %s and hand in “%s”."):format(who, step.questName) end
    local verb = step.place.kind == "object" and "Right-click it" or "Right-click them"
    return ("You've finished “%s”. Go to %s, who now has a yellow question mark (?). %s, then choose Complete Quest to get your reward."):format(step.questName, who, verb)
end

function make.objective(step, detail)
    local target = step.target or {}
    local name, from = target.name or "the goal", list(target.from)
    local short = detail ~= "beginner"
    if target.type == "kill" then
        if short then return ("Defeat %s."):format(name) end
        return ("Find %s and defeat them. Left-click one to target it, then use the abilities on your action bar. Fight one at a time if you can."):format(name)
    elseif target.type == "loot" then
        if short then return from and ("Loot %s from %s."):format(name, from) or ("Collect %s."):format(name) end
        return (from and ("%s is carried by %s. Defeat them, then right-click the body to pick up what it dropped."):format(name, from)
            or ("Find and pick up %s."):format(name)) .. " It won't always drop, so keep trying."
    elseif target.type == "gather" then
        if short then return ("Collect %s from %s."):format(name, from or "the ground") end
        return ("Look on the ground for %s and right-click it to pick up %s. Things you can use sparkle or change your mouse pointer."):format(from or name, name)
    elseif target.type == "use" then
        if short then return ("Use %s."):format(name) end
        return ("Find %s and right-click it."):format(name)
    elseif target.type == "buy" then
        if short then return ("Buy %s from %s."):format(name, from or "a vendor") end
        return ("%s is sold by %s. Right-click them to see what they sell, then right-click the item to buy it."):format(name, from or "a vendor")
    elseif target.type == "talk" then
        if short then return ("Talk to %s."):format(name) end
        return ("Find %s and right-click them. If they have something to say, pick the option about your quest."):format(name)
    elseif target.type == "visit" then
        return short and "Go to the marked place." or "Walk to the marked place. The quest updates by itself when you get there."
    end
    if short then return "Finish this quest's goal." end
    return "I don't have details for this one. Open your quest log (" .. key("TOGGLEQUESTLOG", "from the menu bar") .. ") and read the quest text for clues."
end

function make.flight(step, detail)
    if detail == "experienced" then return ("Talk to %s."):format(step.place.name) end
    local words = ("Talk to %s to learn this stop%s."):format(step.place.name, step.stop and " (" .. step.stop .. ")" or "")
    if detail == "normal" then return words end
    return words .. " Right-click them. You can only fly to places you've visited on foot, so it saves a long walk later."
end
function make.home(step, detail)
    if detail == "experienced" then return ("Talk to %s and make %s your home."):format(step.place.name, step.town) end
    local words = ("Talk to %s and choose to make this inn your home."):format(step.place.name)
    if detail == "normal" then return words end
    return words .. (" Your Hearthstone then brings you back to %s. This step goes away once it's set."):format(step.town)
end
function make.level(step, detail)
    local spot = step.place
    if spot and spot.name then
        local range = spot.low == spot.high and "level " .. spot.high or ("levels %d to %d"):format(spot.low, spot.high)
        if detail == "experienced" then return ("%s, %s."):format(spot.name, range) end
        return ("Your next quest opens at level %d. Until then, defeat enemies that suit you. The marker shows a spot with plenty: %s, %s. Fight one at a time and rest when you need to."):format(step.goal, spot.name, range)
    end
    if detail == "experienced" then return ("Reach level %d."):format(step.goal) end
    return ("Your next quest opens at level %d. Defeat enemies around your level nearby. Ones with a green or yellow level number are best."):format(step.goal)
end
function make.spot() return "From GuidedAI. Guided carries on when you're done here." end
function make.tidy(step, detail)
    local names = {}
    for i, action in ipairs(step.drop) do names[i] = "“" .. action.questName .. "”" end
    local text = "Your quest log is full, so you can't take new quests. These suit you least right now: " .. table.concat(names, ", ") .. "."
    if detail == "experienced" then return text end
    return text .. " Open your quest log (" .. key("TOGGLEQUESTLOG", "from the menu bar") .. "), click one you don't want, then choose Abandon. You lose its progress, but you can usually pick it up again later."
end
function make.idle() return "Pick a quest or start a journey, and I'll guide you." end
function make.dead(step, detail)
    if not step.ghost then return "Choose Release Spirit. You'll appear at a graveyard as a ghost, and nothing can hurt you there." end
    if detail == "experienced" then return "Return to your body." end
    return "Follow the arrow back to your body, then choose Resurrect. Pick a quiet spot nearby before you come back to life. You haven't lost any quest progress."
end
function make.dungeon(step, detail)
    if step.inside then return step.title:find("^All") and "Everything is ready to hand in." or "" end
    return detail == "beginner" and "All your quests for it are in your log. A dungeon is made for five players: find a group first, then follow the arrow to the way in." or "You have every quest for it. Bring a group."
end
function make.gear(step)
    if step.shop then return ("Pix Xizzix in Booty Bay sells it for %d Tarnished Undermine Reals. You have enough."):format(step.cost) end
    if step.reals then return G.State.level < 60 and "Pix Xizzix sells to level 60 characters." or "Dungeon bosses around level 55 and up drop them, once a day each. Run any dungeon you like." end
    if step.fetch then return ("“%s” takes it. You're wearing it or it's in the bank."):format(step.fetch) end
    if step.book then return "It's in your bags and starts the quest. Hand it in at the library in Dire Maul North." end
    if step.need then return step.need .. " The auction house usually has it." end
    if step.buy then return "Check the prices first, or pick something cheaper in your gear list." end
    if step.wing then return step.warn and "Bring a group. " .. step.warn or step.inside and "" or "Bring a group." end
    return step.inside and "" or "Open your gear list to see what each piece is waiting for, or pick another one."
end
function make.finished() return "There are no more quests here that suit your level. Open the route list to see where to go next." end
function make.data() return "Guided can still follow the quests in your log, but it needs the free QuestieDB addon to know where things are and what comes next. Install QuestieDB from CurseForge, then restart the game." end
function make.loading() return "Looking at your level and the quests you've already done. This takes a few seconds." end

-- Background on a quest, for when the mouse is on it.
function Text.Hover(quest)
    local task = quest and G.Tasks[quest]
    return task and task.hover or nil
end

function Text.For(step, detail)
    local words = step.duo and G.Duo.Words(step) or make[step.type](step, detail)
    if (step.groupQuests or 0) >= 3 and not step.hunting then
        words = words .. ("\n\nPlaying with a friend? %d group quests suit you right now. Turn on “Include group quests” in Settings, Quests, to see them."):format(step.groupQuests)
    end
    -- Special tasks: what the game says to do, then our own tip. Experienced players get the tip alone.
    if step.type == "objective" then
        local kind, task = step.target and step.target.type, G.Tasks[step.quest]
        if G.Journeys.Tag(step.quest) or not (kind == "kill" or kind == "loot" and step.place.map or kind == "gather" or kind == "buy") then words = detail == "experienced" and task and task.tip or G.Data.Instruction(step.quest) or words end
        if task and task.tip and words ~= task.tip then words = words .. "\n" .. task.tip end
        if step.place.rough then words = words .. " Marker is approximate." end
    end
    if step.type == "accept" and step.duo ~= "theirs" and IsInGroup() and G.Data.Together(step.quest) then words = words .. "\nIt can start for everyone at once. Accept when your group is ready." end
    if step.type == "accept" and G.Tasks[step.quest] and G.Tasks[step.quest].comes then words = words .. "\n" .. G.Tasks[step.quest].comes end
    if step.note then words = words .. "\n" .. step.note end
    if step.quest and G.Nav.IsFar() then
        local zone = API.MapName(step.place.map) or "another zone"
        if detail == "experienced" then return ("In %s. %s"):format(zone, words) end
        return ("First travel to %s. The stages are listed under “Help me get there”.\n%s"):format(zone, (words:gsub("^Follow the arrow to", "Then find")))
    end
    return words
end

-- The "Why?" explanation.
function Text.Why(step)
    local out = {}
    if step.why then out[#out + 1] = step.why end
    if step.type == "accept" then
        out[#out + 1] = "New quests give experience, money and gear, and often lead to more quests."
    elseif step.type == "turnin" then
        out[#out + 1] = "Handing in a finished quest gives you its reward straight away and can open the next one."
    elseif step.type == "objective" then
        out[#out + 1] = "This quest is already in your log, so finishing it moves you forward."
    elseif step.type == "flight" then
        out[#out + 1] = "Once you know this stop you can fly here from other flight masters."
    elseif step.type == "gear" then
        out[#out + 1] = "It has something you picked in your gear list."
    elseif step.type == "spot" then
        out[#out + 1] = "You asked GuidedAI where this is."
    elseif step.type == "home" then
        out[#out + 1] = "Your route comes back here later, and the Hearthstone saves that trip."
    elseif step.type == "dungeon" then
        out[#out + 1] = "Several quests finish in one visit, so a dungeon gives a lot of experience at once."
    elseif step.type == "level" then
        out[#out + 1] = "Some quests only appear once you reach a certain level."
    elseif step.type == "tidy" then
        out[#out + 1] = "The game limits how many quests you can carry. Letting go of a few makes space for ones that suit you now. Nothing is dropped unless you do it."
    elseif step.type == "dead" then
        out[#out + 1] = "Dying happens to everyone. Your gear takes a little wear, and you can carry on where you were."
    end
    if step.reasons then
        local good = {}
        for _, reason in ipairs(step.reasons) do
            if reason.why and #good < 4 then good[#good + 1] = reason.why end
        end
        if #good > 0 then out[#out + 1] = "Why now: " .. table.concat(good, ", ") .. "." end
    end
    return table.concat(out, "\n\n")
end
