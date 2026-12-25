-- The written route for Mount Hyjal, levels 55 to 60. Made by tools/write_hyjal.py: change it there.
local _, G = ...
G.AllianceChapter({
    id = "hyjal", name = "Mount Hyjal", map = 2482, minLevel = 55, maxLevel = 60, strict = true, join = 50,
    order = [[
        # Tainted Foothills
        95320a 95317a 96321a 95320t 95318a 95317o 95318o 95318t 95319a 95319o 95317t 96321t 95380a 96262a
        96131a 96262o 95380o 95380t 96262t 95316a 91754a 91755a 91755o 91754o 94479a 95569a 96131t 95568a
        95569o 95568o 95569t 94479t 95568t 93759a 93759o 96833a 93759t 95611a 96833t 93747a 93747o 95611o
        92612a 96796a 95611t 93747t 90487a 92594a 96796t 92008a 92594o 92594t 91755t 91754t 91770a 91770o
        91770t 90487t 95766a 95319t 95379a 95378a 95378o 95316o 95379o 95378t 95379t 96435a 96435o 96435t
        95316t 95766t
        # Moonglade and Everlook
        92612t 96209a 96209t 95006a 95006o 95006t 93773a 92008t 92009a
        # Back to the foothills
        92009o 92009t 92011a 93773t 96930a 92171a 96930t 91881a 96931a
        # Barkskin Burrow and the west camp
        92702a 92094t 92702o 93832a 95107a 95108a 93833a 93830a 93952a 90865a 91881t 92449a 90865o 92449o
        92449t 90750a 96674a 95027a 90750o 96674o 90750t 95218a 96674t 95218t 90865t 95108o 93832o 95107o
        93830o 93833o 95027o 93952o 93952t 92111a 93828a 93830t 95273a 93828o 93834a 92111t 93831a 93834o
        93831o 93833t 95107t 96666a 93831t 91697a 91697o 93832t 91697t 95108t 94504a 93834t 93828t 93827a
        93825a 93826a 92702t 92064a 92064o 92064t 96559a 96559t 93383a 93383o 93383t
        # Above the burrow
        95273o 91698a 96979a 93615a 91698o 93826o 93615o 92015a 92015o 92015t 92014a 92014o 92014t 96992a
        96931t 96939a 96978a 96979o 93827o 96979t 96991a
        # Last visit to the burrow
        91698t 91696a 91696o 91696t 93825o 93827t 95273t 93825t 93826t 96666t 94504t
        # The western battlefields
        92591a 92100a 92591o 96939t 96957a 96957o 96957t 92317a 90702a 90702o 92317o 94832a 90702t 92591t
        91688a 94832t 96077a 95027t 92100t 96550a 96550o 96550t 96978t 93617a 93617o 93617t 96992o 93615t
        96964a 96992t
        # Johun's camp and the towers
        92593a 95793a 92960a 95793o 96959a 92593o 92011o 97009a 97009o 97009t 97010a 92960o 96964t 96971a
        92335a 96959o 92593t 96494a 92960t 95793t 96959t 92335o 97010o 96971o
        # Omnuron's camp
        97010t 96971t 92171t 91883a 92500a 96252a 92147a 96296a 96296o 91883o 92147o 96145a 92500o 96252o
        96296t 96145t 92147t 96252t 91883t
        # The summit and the mail run
        96991t 92017a 93584a 91688t 93407a 93197a 92533a 93197t 93406a 93406o 93406t 93269a 92011t 92328a
        92328o 92328t
        # Staff of the Mountain
        92335t 92317t 92500t 90647a 93407o 93584o 92017o 93269t 93407t 90647t 93547a 93127a 92169a 93584t
        96303a 93547o 92017t 92016a 96302a 96302o 93127o 96494o 92016o 92533o 96303o 92169o 93127t 92169t
        93547t 96303t 92533t 96302t 92016t
        # Report to Stormwind
        96494t 96529a 96529t 96077t
    ]],
    -- Flight points: where, and the step they come before.
    flights = { { 55.0, 82.8, "95320a" }, { 68.6, 44.1, "96991t" } },
    notes = {
        ["92612t"] = "Fly from Bluebell (55.0, 82.8), or go through Timbermaw Hold.",
        ["92008t"] = "Fly from Sindrayl (48.1, 67.3).",
        ["92009a"] = "Timed. Take it last.",
        ["92009o"] = "Fly to Tainted Foothills.",
        ["96674a"] = "Set your Hearthstone at Caitir (15.7, 50.5). Repairs next door.",
        ["96991t"] = "Path up starts at the bridge, 41.6, 45.4.",
        ["93197t"] = "Fly from Fayran (68.6, 44.1) via Tainted Foothills.",
        ["92011t"] = "Fly to Tainted Foothills.",
        ["93407o"] = "Fly up from Bluebell (55.0, 82.8).",
        ["96529a"] = "For Stormwind, together with the ring.",
    },
    why = {
        ["95320a"] = "The crow and Felflick give a long run of quests in one small area.",
        ["96321a"] = "This opens the main story of the zone, which unlocks quests all the way to the summit.",
        ["92612t"] = "The story runs through Moonglade. The parts from Everlook fit into the same trip.",
        ["92702a"] = "The furbolgs share one burrow, so take everything they offer before heading out.",
        ["94504a"] = "This finishes by itself while you help the burrow.",
        ["96666a"] = "This finishes by itself while you help the burrow.",
        ["92593a"] = "Two errands lead to the same pair of towers.",
        ["96077a"] = "Keep the ring for now. It is handed in near Stormwind at the very end.",
        ["93197t"] = "Worth the flight: three quests in Everlook, and the last one brings you back to the summit.",
        ["92500t"] = "Three finished parts of the story go to Ketharas together and open the next one.",
    },
})
