-- Plain-language answers, the "before you leave town" list, and what the player already knows.
local _, G = ...
local API, State, Tracker, Data = G.API, G.State, G.Tracker, G.Data
local Help = {}
G.Help = Help
local K = function(binding, fallback) return G.StepText.Key(binding, fallback) end

-- when(step) marks a card as useful right now; those are listed first.
Help.cards = {
    { id = "markers", title = "What do the ! and ? above people mean?",
      body = function() return "A yellow exclamation mark (!) means someone has a new quest for you. A yellow question mark (?) means they are ready to reward a quest you finished. Gray means not yet: either your level is too low or the quest isn't finished." end,
      when = function(s) return s.type == "accept" or s.type == "turnin" end },
    { id = "stuck", title = "Why isn't my quest progressing?",
      body = function() return "Check these in order:\n1. The enemy's name must match the quest exactly.\n2. If the quest wants an item, right-click the body to loot it. Items don't drop every time.\n3. If someone else hit the enemy first, it may not count for you.\n4. Your bags need a free space for quest items." end,
      when = function(s) return s.type == "objective" end },
    { id = "missing", title = "I can't find the person I need",
      body = function() return "Look inside buildings and on upper floors: the marker doesn't show height. Some people walk around, so wait a minute. If they really aren't there, choose More, then “It isn't here” and I'll pick something else." end,
      when = function(s) return s.type == "accept" or s.type == "turnin" end },
    { id = "map", title = "How do I use the map?",
      body = function() return "To open your map, " .. K("TOGGLEWORLDMAP", "click the map button by the minimap") .. ". The arrow is you. Right-click to zoom out. “Show on Map” puts a pin where you need to go." end },
    { id = "fighting", title = "How do I fight safely?",
      body = function() return "To pick the nearest enemy, " .. K("TARGETNEARESTENEMY", "left-click it") .. ", then use the abilities on your bottom bar. Enemies with red names attack if you get close. Yellow names leave you alone until you attack. Sit and eat between fights when your health is low." end,
      when = function(s) return s.type == "objective" and s.target and (s.target.type == "kill" or s.target.type == "loot") end },
    { id = "loot", title = "How do I pick up items?",
      body = function() return "After a fight, a sparkling body has something for you. Right-click it. To see what you're carrying, " .. K("OPENALLBAGS", "click the bags at the bottom right") .. "." end,
      when = function(s) return s.target and s.target.type == "loot" end },
    { id = "hearthstone", title = "What is a Hearthstone?",
      body = function()
        local home = G.Travel.Home()
        return "It's an item in your bags that takes you back to your chosen inn. It needs some time to recharge after each use." .. (home and (" Yours is set to %s."):format(home) or "") .. " To change it, right-click an innkeeper and ask to make that inn your home."
      end },
    { id = "flights", title = "How do I use a flight master?",
      body = function() return "Flight masters fly you between towns for a little money. Right-click each new one you meet to learn that stop. You can only fly to places you've visited on foot first." end },
    { id = "boats", title = "How do boats work?",
      body = function() return "Boats are free and come every few minutes. Wait on the dock, step on when it stops, and stay near the middle. If you end up in the wrong place, don't worry: I'll plan a new way from there." end },
    { id = "dead", title = "What happens when I die?",
      body = function() return "You become a ghost at a graveyard. Walk back to your body and choose Resurrect. The spirit healer can also bring you back on the spot, but that wears down your gear, and at higher levels leaves you weak for a while." end,
      when = function(s) return s.type == "dead" end },
    { id = "trainer", title = "When should I visit my trainer?",
      body = function() return "Class trainers teach you new abilities. Look in after every couple of levels. A city guard can mark the right trainer on your map if you ask. If you can't afford everything, start with the abilities you use most." end },
    { id = "talents", title = "What are talents?",
      body = function() return "Talents are small bonuses you choose as you level. To see them, " .. K("TOGGLETALENTS", "use the talents button at the bottom") .. ". There's no wrong choice while leveling, and you can change them later at a trainer." end },
    { id = "vendor", title = "What should I sell?",
      body = function() return "Items with gray names are only good for selling. Keep anything marked Quest Item. For gear, hover over it to compare with what you're wearing before you decide. Any vendor will buy your things." end },
    { id = "repair", title = "Why does my gear need repairs?",
      body = function() return "Gear wears down when you fight and when you die. At zero it stops helping you. Vendors with an anvil icon can repair it." end },
    { id = "group", title = "What are groups and dungeons?",
      body = function() return "Some quests and all dungeons are meant for several players. A dungeon is for five. They're optional: you can reach the highest level without them." end,
      when = function(s) return s.group or (s.place and s.place.dungeon) end },
    { id = "surprises", title = "Is it safe to trade or reply to strangers?",
      body = function() return "Never share your password, even with someone who says they work for Blizzard. Ignore messages offering free gold or asking you to visit a website. You can right-click a name to ignore or report them." end },
    { id = "pets", title = "How do I look after my pet?",
      body = function() return "You tame your first pet through a hunter quest at level 10. A happy pet fights better, so feed it food it likes. Send it in first and give it a few seconds before you shoot, so enemies stay on it and not you." end,
      class = "HUNTER", level = 8 },
    { id = "range", title = "Why can't I shoot up close?",
      body = function() return "Hunters use a bow or gun from a distance and a melee weapon when an enemy reaches them. Start each fight from as far away as you can." end,
      class = "HUNTER", level = 1 },
}

function Help.List(step)
    local now, later = {}, {}
    for _, card in ipairs(Help.cards) do
        if (not card.class or card.class == State.class) and (card.level or 1) <= State.level and not G.char.known[card.id] then
            table.insert(step and card.when and card.when(step) and now or later, card)
        end
    end
    for _, card in ipairs(later) do now[#now + 1] = card end
    return now
end
function Help.Seen(id) G.char.seen[id] = (G.char.seen[id] or 0) + 1 end
function Help.Know(id) G.char.known[id] = true end
function Help.ResetLearning() G.char.known, G.char.seen, G.char.detailOffered = {}, {}, nil end

-- Offered once, after a good number of finished steps. The player always decides.
function Help.OfferShorter()
    return G.settings.detail == "beginner" and not G.char.detailOffered and (G.char.steps or 0) >= 60
end

local drinks = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, PALADIN = true, SHAMAN = true, HUNTER = true }
-- Only lists what this character really needs, and only while they are in a town.
function Help.TownList()
    if not (G.settings.checklist and State.resting) or State.dead then return end
    local need, list = State.Supplies(), {}
    -- One spare gray item isn't worth a line. A handful, or bags filling up, is.
    if need.junk >= 4 or need.slots > 0 and need.free <= 6 then
        list[#list + 1] = need.slots > 0 and need.free <= 6 and ("Vendor (%d bag space%s left)"):format(need.free, need.free == 1 and "" or "s") or "Vendor your junk"
    end
    if need.durability < 0.75 then list[#list + 1] = ("Repair (%d%% left)"):format(need.durability * 100) end
    if State.level >= 3 and need.food < 10 then list[#list + 1] = drinks[State.class] and "Restock food and water" or "Restock food" end
    if State.level - (G.char.trainedAt or 1) >= 2 and Data.TrainerNear() then list[#list + 1] = "Train new abilities" end
    if Tracker.count >= Tracker.Limit() - 3 then list[#list + 1] = ("Quest log is nearly full (%d of %d)"):format(Tracker.count, Tracker.Limit()) end
    for _, buy in ipairs(G.Safe("shopping", G.Way.ToBuy) or {}) do
        list[#list + 1] = ("Buy %s from %s (%.1f, %.1f), for “%s” later"):format(buy.item, buy.seller, buy.x, buy.y, buy.quest)
    end
    return #list > 0 and list or nil
end
