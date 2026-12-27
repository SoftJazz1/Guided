-- The written route for Mount Hyjal, levels 55 to 60. Made by tools/write_hyjal.py: change it there.
local _, G = ...
G.AllianceChapter({
    id = "hyjal", name = "Mount Hyjal", map = 2482, minLevel = 55, maxLevel = 60, strict = true, join = 50,
    order = [[
        # Everlook, on the way in
        3783a 6603a 5082a 8464a 5082o
        # Tainted Foothills
        91755a 91754a 95320a 95317a 95317o 95320t 95318a 95318o 95318t 95319a 96321a 95317t 96321t 96262a
        96131a 95380a 95380o 94479a 94479t 95568a 95568o 95569a 95568t 95569o 95569t 93759a 96796a 93759o
        96833a 93747a 93759t 95611a 93747o 91754o 95611o 95611t 93747t 90487a 96833t 96131t 92612a 92008a
        92594a 96796t 91755o 92594o 92594t 91754t 91755t 91770a 91770o 91770t 96262o 96262t 95380t 95316a
        95319o 95319t 95379a 95378a 95379o 95316o 95378o 95378t 95379t 96435a 96435o 96435t 95316t 90487t
        # Winterspring and Moonglade
        3783o 8464o 92612t 96209a 96209t 95006a 95006o 95006t 93773a 8464t 5082t 6603t 92094a 92008t
        3783t 92009a
        # Back to the foothills
        92009o 92009t 92011a 93773t 96930a 92171a 96930t 91881a 96931a 92094t
        # Barkskin Burrow and the west camp
        92702a 92702o 93952a 93952o 93952t 92111a 92111t 94504a 93831a 92702t 93831o 93831t 91697a 91697o
        91697t 93826a 93825a 93827a
        # Above the burrow
        92064a 92064o 92064t 96559a 96559t 93383a 93383o 93383t 91698a 96979a 93615a 93826o 91698o 93615o
        92015a 92015o 92015t 92014a 92014o 92014t 96992a 96931t 96978a 96939a 96979o 93827o 96979t 96991a
        # Neutral with the burrow
        91698t 91696a 91696o 91696t 93825o 93826t 93825t 93827t 93830a 93828a 93828o 93834a 95107a 93833a
        93833o 93830o 93834o 93833t 95108a 94504t 93832a 93834t 93830t 93828t 95273a 90865a 91881t 92449a
        92449o 90865o 93832o 95108o 95107o 95273o 95107t 96666a 96666t 93832t 95108t 95273t 90865t 92449t
        90750a 96674a 90750o 95027a 90750t 95218a 96674o 96674t 95218t 95027o
        # The western battlefields
        92100a 92591a 92100t 96550a 96550o 96550t 90702a 96939t 96957a 96957o 92591o 90702o 90702t 92591t
        91688a 94832a 94832t 96077a 95027t 92317a 96957t 92317o 93615t 96978t 93617a 93617o 93617t 96992o
        96964a 96992t
        # Johun's camp and the towers
        92593a 95793a 92960a 95793o 96959a 92593o 97009a 97009o 97009t 97010a 92960o 96964t 92335a 96971a
        96971o 96959o 92593t 96494a 92960t 95793t 92335o 96959t 97010o 92011o
        # Omnuron's camp
        97010t 96971t 96145a 96296a 96296o 91883a 92147a 96252a 92147o 91883o 96252o 92171t 92500a 91883t
        96296t 96145t 96252t 92147t 92500o
        # The summit and the mail run
        96991t 92017a 91688t 93584a 93407a 93197a 92533a 6604a 93197t 93406a 977a 93406o 6604t 4861a
        6606a 93406t 93269a 6606t 969a 977o 4861t 4863a 4863t 4864a 4864o 969o 92011t 92328a
        92328o 92328t
        # Staff of the Mountain
        92500t 92335t 92317t 90647a 93407o 93584o 92017o 93269t 93407t 90647t 93127a 93547a 92169a 93584t
        96303a 92017t 96302a 92016a 93547o 96303o 92533o 92169o 96494o 93127o 92016o 96302o 92533t 92169t
        93127t 93547t 96303t 96302t 92016t
        # Report to Stormwind
        96494t 96529a 4864t 977t 969t 96529t 96077t
    ]],
    -- Flight points: where, and the step they come before.
    flights = { { 55.0, 82.8, "91755a" }, { 68.6, 44.1, "96991t" } },
    homes = { { x = 61.4, y = 38.8, map = 1452, name = "Innkeeper Vizzie", town = "Everlook", from = "3783a", to = "4864t" } },
    notes = {
        ["3783o"] = "Fly to Everlook from Bluebell (55.0, 82.8).",
        ["92612t"] = "Fly from Everlook, or go through Timbermaw Hold.",
        ["8464t"] = "Through Timbermaw Hold, or fly back to Everlook from Sindrayl (48.1, 67.3).",
        ["4864t"] = "Your Hearthstone takes you to Everlook.",
        ["92009a"] = "Timed. Take it last.",
        ["92009o"] = "Fly to Tainted Foothills.",
        ["96674a"] = "Repairs are next door to the inn (15.8, 50.7).",
        ["94504t"] = "Not Neutral yet? Give Brerufa your Deadwood beads, 8 at a time.",
        ["96991t"] = "Path up starts at the bridge, 41.6, 45.4.",
        ["93197t"] = "Fly from Fayran (68.6, 44.1) via Tainted Foothills.",
        ["92011t"] = "Fly to Tainted Foothills.",
        ["93407o"] = "Fly up from Bluebell (55.0, 82.8).",
        ["96529a"] = "For Stormwind, together with the ring.",
    },
    why = {
        ["3783a"] = "Taken on the way in, these finish on trips to Everlook and Moonglade that Hyjal needs anyway.",
        ["95320a"] = "The crow and Felflick give a long run of quests in one small area.",
        ["96321a"] = "This opens the main story of the zone, which unlocks quests all the way to the summit.",
        ["92612t"] = "The story runs through Moonglade. The parts from Everlook fit into the same trip.",
        ["92702a"] = "Brerufa comes first. The elders have more work for you once the burrow is Neutral to you.",
        ["94504a"] = "This finishes by itself while you help the burrow.",
        ["96666a"] = "This finishes by itself once the burrow is Friendly to you.",
        ["92593a"] = "Two errands lead to the same pair of towers.",
        ["96077a"] = "Keep the ring for now. It is handed in near Stormwind at the very end.",
        ["93197t"] = "Worth the flight: three quests in Everlook, and the last one brings you back to the summit.",
        ["92500t"] = "Three finished parts of the story go to Ketharas together and open the next one.",
    },
})
