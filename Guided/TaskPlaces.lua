-- Tasks QuestieDB has no place for, and short tips for tasks that aren't obvious.
-- Places are facts from player recordings (foreverdb.net) and the "Free Guides" Riverglades pack; the words are our own.
--   { x, y, name, word }  spots to visit; "word" ties a spot to the goal that mentions it, otherwise they go in order.
--                         The map defaults to Mount Hyjal.
--   rough           the spot is only approximately known
--   waits           finishes by itself while doing other things, so nobody is sent off to "do" it
--   grind           a long reputation grind, so it's never suggested
--   tip             shown on the goal
--   hover           shown when the mouse is on the quest in the window or on its map pin
--   rush            a delivery against the clock, with the map it goes to: taken last, then nothing comes before it
--   comes           only offered now and then, so it takes luck: never a step of the route and nothing waits for it. It is
--                   a line while the player is at the place anyway. Picked by hand, this text is shown on the pick-up;
--                   Next puts it off until the player is near the place again
local _, G = ...
local HYJAL = 2482
G.Tasks = {
    -- Patrol and ambush: All The Things and TrinityCore's Classic scripts. Times are from the scripts, so "about".
    [215] = { hover = "Only offered during his patrol, about every 15 minutes: two agents attack him on the road. Save him, then talk to him within 2 minutes.\nNot there? Just go on.", comes = "Only offered during his patrol, about every 15 minutes: he walks down the road and two agents attack him. Save him, then talk to him within 2 minutes.\nNot patrolling? Click Next. This comes back when you're near the camp again." },
    -- Quest text and objectives: QuestieDB and warcraft.wiki.gg.
    [97329] = { hover = "Zimmix is locked in a cage. The trolls around him drop the key.\nNext, he offers an escort quest." },
    [97331] = { hover = "Escort quest: you walk Zimmix out of the ruins. Clear the way and be ready before you accept." },
    [273] = { { 50.7, 69.2, "Huldar, Miran and Saean" }, map = 1432, tip = "Walk up to them on the road." },
    [1382] = { { 68.7, 83.0, "the Magram centaurs" }, map = 1443, rough = true, tip = "Kill Magram until the Gelkis are Friendly." },
    [1367] = { { 37.8, 87.3, "the Gelkis centaurs" }, map = 1443, rough = true, grind = true, tip = "Kill Gelkis until the Magram are Friendly." },
    [1368] = { { 68.7, 83.0, "the Magram centaurs" }, map = 1443, rough = true, grind = true, tip = "Kill Magram until the Gelkis are Friendly." },
    [1385] = { { 37.8, 87.3, "the Gelkis centaurs" }, map = 1443, rough = true, tip = "Kill Gelkis until the Magram are Friendly." },
    [87491] = { { 45.7, 16.6, "the captive fire elemental" }, map = 1437, tip = "Escort." },
    [88812] = { { 66.2, 78.5, "Spitelash Battlemaster", "battlemaster", kill = true }, { 67.5, 91.5, "Spitelash Enchantress", "enchantress", kill = true }, { 68.9, 86.8, "the power stones", "power stone" },
        map = 1447, rough = true, tip = "The three stones stand among the naga." },
    [88857] = { { 11.8, 78.3, "Talrendis Point" }, map = 1447, tip = "Escort." },
    [92474] = { { 42.1, 23.5, "the foot of the watchtower" }, map = 2521, tip = "Jump off the tower and use Walk on Air." },
    [96811] = { { 64.4, 25.6, "the way out of the caves" }, map = 1419, rough = true, tip = "Escort." },
    [97536] = { { 50.2, 33.2, "the open desert" }, map = 1446, rough = true, tip = "Dump the crate away from town." },
    [98221] = { { 45.6, 42.8, "the Menethil Harbor plan", "menethil" }, { 49.6, 46.9, "the Thelsamar plan", "thelsamar" }, { 45.5, 45.7, "the Southshore plan", "southshore" }, { 38.5, 46.1, "the Ironforge plan", "ironforge" },
        map = 1437, tip = "Four sets of plans around the camp." },
    [1712] = { tip = "Essence: 8 each of Burning, Thundering and Cresting Charms from the Arathi exiles, used at the cauldron by Bath'rah." },
    [4784] = { tip = "Drain Soul on a dying enemy gives the shard." },
    [1838] = { tip = "Iron Bars are smelted by miners. Buy them or ask one." },
    [1796] = { tip = "Made by tailors. Buy it or ask one." },
    [8950] = { tip = "Large Brilliant Shards come from enchanters or the auction house." },
    [91696] = { { 24.0, 63.7, "the den's way out" }, tip = "Escort. Clear the way out first." },
    [91698] = { tip = "The wardens drop the key. Keep the Deadwood beads." },
    [91770] = { tip = "Use the poultice on Fraxinus." },
    [92009] = { rush = 2482, tip = "Go straight there, by flight if you can: the longer you carry the crate, the more it explodes. Ride gently." },
    [92015] = { tip = "Stand on the traps behind the crates. Don't kill the skunks." },
    [92016] = { tip = "Dive to the deepest roots in the Well." },
    [92064] = { tip = "Attack the branch above Fenwick." },
    [92169] = { { 73, 44, "the Blackthorne Pact" }, tip = "Use the staff on each one before killing it." },
    [92328] = { { 60.5, 61.5, "the Glaive Thrower" }, tip = "Two gears, two battery ends." },
    [92591] = { tip = "Use the torch on the bone pile, then kill what spawns." },
    [92593] = { tip = "Up the tower. Blind Vengeance is next to it." },
    [92702] = { tip = "On the slope behind Fenwick." },
    [93127] = { { 68.4, 27.2, "the western sentinel stone", "western" }, { 83.0, 26.6, "the northern sentinel stone", "northern" }, { 84.7, 36.5, "the southern sentinel stone", "southern" },
        tip = "Walk up to each stone." },
    [93383] = { tip = "Wait out the countdown before opening it." },
    [93547] = { { 70.1, 48.6, "the trees", "tree" }, { 71.2, 48.8, "the inn", " inn" }, { 69.3, 45.6, "the storage tower", "tower" }, tip = "Use the pouch at the dirt mounds." },
    [93615] = { tip = "Click each kitten." },
    [93747] = { { 66.3, 79.1, "the Ruined Ballista", "ballista" }, { 62.9, 82.8, "the Ruined Catapult", "catapult" }, { 66.1, 83.3, "the Ruined Flying Machine", "flying machine" },
        tip = "Use the seed bag at each wreck. If one ballista does nothing, try the other." },
    [93828] = { { 20.8, 78.6, "Barkskin Burrow" }, rough = true, tip = "Hanging in and around the burrow." },
    [93830] = { { 24.0, 65.0, "the pond by the den" }, rough = true, tip = "Fill it at the pond outside the den." },
    [93826] = { tip = "Keep the Deadwood beads: Brerufa takes 8 at a time for reputation." },
    [94504] = { waits = true, tip = "Finishes at Neutral. Brerufa also takes 8 Deadwood beads at a time for reputation." },
    [95108] = { { 26.4, 61.0, "the den's mystics" }, tip = "Two mystics and two cauldrons, inside the den." },
    [95273] = { tip = "Use the tonic in the water at the bottom of the den." },
    [95316] = { { 49.6, 69.8, "the first workstation", "vessel" }, { 46.4, 67.3, "the second workstation", "disease" }, { 44.3, 68.4, "the third workstation", "alchemy" }, { 42.6, 72.7, "the fourth workstation", "slime" },
        tip = "Throw pinecones at the workstations. Works from range." },
    [95379] = { tip = "Clear the adds, then use the crystal on him." },
    [95611] = { tip = "Use the remains at the shrine." },
    [96252] = { tip = "In the harpies' nests." },
    [96296] = { tip = "Knots with green smoke." },
    [96302] = { tip = "Use the incense by Archimonde's skull." },
    [96435] = { tip = "Use the bag at the bone pile." },
    [96550] = { tip = "Use the scabbard at the overlook, then hear out the veteran." },
    [96666] = { waits = true, tip = "Finishes at Friendly. Brerufa takes 8 Deadwood beads at a time for reputation." },
    [96674] = { tip = "Click a sheep and walk it into the pen." },
    [96959] = { { 49.1, 36.4, "the south bonfire", "south bonfire" }, { 55.0, 40.1, "the southeast bonfire", "southeast" }, tip = "Light both." },
    [96979] = { tip = "Use the gourd at the end of the bridge." },
    [97010] = { tip = "Throw a runeshard down from the tower." },
    [91883] = { tip = "Stealthed. Check the trees to the east too." },
}
-- Turns the spots above into goals. Several spots are taken one after the other.
function G.TaskTargets(id)
    local task, out = G.Tasks[id], {}
    for _, spot in ipairs(task or {}) do
        out[#out + 1] = { type = spot.kill and "kill" or "visit", name = spot[3], npcs = spot.kill and { spot[3] } or nil, word = spot[4], place = { map = task.map or HYJAL, x = spot[1], y = spot[2], name = spot[3], rough = task.rough } }
    end
    return out
end

-- Hand-ins QuestieDB has no place for. Players recorded these spots (foreverdb.net, December 2026).
G.HandIns = {
    [8152] = { map = 1423, x = 70.9, y = 48.3, name = "Argent Medic", kind = "npc" },
    [97986] = { map = 1423, x = 40.6, y = 35.4, name = "Argent Medic", kind = "npc" },
}
