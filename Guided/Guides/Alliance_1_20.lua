-- The written Alliance route, levels 1 to 20. Written by tools/write_horde.py: quest facts from QuestieDB, zone sizes and flight
-- routes from the game's own tables, an order worked out for the least travel. Nobody has walked it in the game yet.
local _, G = ...
local chapter = G.AllianceChapter

chapter({
    id = "a-human-1", name = "Elwynn Forest", map = 1429, minLevel = 1, maxLevel = 15, strict = true,
    races = { [1] = true },
    order = [[
        783a 783t 7a 7o 18a 18o 18t 5261a 6a 3903a 7t 15a 3904a 15o 6o 3904o 15t 21a 33a 5261t 33o 21o 3903t 3904t 3905a 33t
        3905t 21t 54a 6t 2158a 99127a 99143a 99127o 99127t 99128a 99128o 99128t 99129a 60a 62a 47a 99129t 99130a 85a 47o 62o
        85t 86a 106a 86o 99130o 106t 111a 111t 107a 88a 86t 84a 40a 99130t 47t 99131a 62t 40t 35a 76a 107t 112a 112o 99143o
        91725a 91723a 35t 52a 37a 37t 45a 45t 71a 52o 91732a 5545a 83a 91733a 71t 39a 91725o 76o 91732o 91723o 60o 83o
        99131t 99143t 112t 39t 54t 76t 59a 239a 60t 61a 114a 2158t 91723t 91724a 91724o 5545o 91732t 5545t 59t 83t 46a 52t
        91733o 46o 91733t 46t 88o 91724t 91725t 114t 84t 87a 87o 88t 87t 11a 11o 239t 11t
    ]],
    why = {
        ["783a"] = "This first quest simply introduces you to the person who gives out most of the work here.",
        ["33o"] = "Wolves roam the grass near the abbey. They leave you alone until you attack, so it's a safe way to practise.",
        ["54a"] = "This sends you to Goldshire, the next town, where new quests are waiting.",
        ["2158t"] = "This one ends at an inn. Talk to the innkeeper to make it your home, so your Hearthstone brings you back here.",
    },
    land = {
        ["783a"] = "He stands just outside the front of the abbey.",
        ["783t"] = "Go through the abbey's main door. He is in the hall inside.",
        ["5261t"] = "He is outside, beside the abbey wall.",
    },
})

chapter({
    id = "a-human-2", name = "Dun Morogh & Loch Modan", map = 1426, minLevel = 8, maxLevel = 20, strict = true,
    races = { [1] = true },
    order = [[
        61t 99159a 99159o 99159t 99160a 99160o 99160t 99162a 99161a 99161o 99162o 313a 317a 317o 317t 318a 412a 98321a
        98322a 287a 98322t 98319a 312a 287o 412o 310a 318t 319a 315a 98326a 98326o 315o 98321o 313o 98319o 98319t 98323a
        310t 311a 287t 98323t 291a 98321t 312o 312t 319o 319t 315t 413a 320a 311t 98326t 412t 320t 313t 96408a 99161t 99162t
        95212a 96392a 96392o 96392t 96408t 96390a 433a 432a 432o 96390o 95212o 433o 432t 433t 96390t 95212t 419a 419t 417a
        417o 417t 413t 414a 224a 224o 224t 267a 237a 237o 237t 263a 267o 86585a 263o 263t 267t 217a 86585o 217o 86585t 217t
        1339a 416a 418a 297a 298a 257a 257o 257t 258a 385a 86758a 2038a 86758o 385o 258o 418o 385t 86758t 258t 297o 297t
        250a 250t 199a 199t 161a 416o 1339t 307a 307o 307t 1338a
    ]],
})

chapter({
    id = "a-human-3", name = "Darkshore", map = 1439, minLevel = 13, maxLevel = 24, strict = true,
    races = { [1] = true },
    order = [[
        161t 274a 274t 2038o 2038t 298t 301a 418t 414t 416t 291t 301t 302a 2041a 95041a 95065a 97234a 95065o 399a 1338t
        97234t 97237a 97237o 2041t 353a 97894a 97220a 95065t 97237t 97220t 97222a 97222o 97222t 3524a 947a 4811a 2118a 984a
        729a 958a 954a 954o 954t 955a 955o 955t 956a 956o 956t 957a 2118o 984o 947o 4811o 984t 985a 2118t 2138a 4811t 4812a
        947t 948a 963a 1138a 3524o 953a 958o 953o 948t 944a 944o 945a 944t 949a 949t 950a 5321a 950t 98013a 951a 957o 963o
        953t 985o 3524t 4681a 4681o 4681t 4740a 98025a 4812o 965a 4761a 985t 986a 982a 97894t 97914a 4761t 4762a 4723a 4725a
        4727a 2098a 986o 2098o 2098t 2078a 2078o 2078t 98013o 951o 965t 966a 966o 966t 967a 2138o 4762o 2138t 2139a 986t
        993a 4812t 4813a 98025o 951t 98013t 993t 995a 995o 5713a 5713o 5321o 945o 98042a 98042o 729t 731a 731o 4733a 4732a
        4731a 1138o 4730a 4740o 4728a 4722a 4728t 4722t 4727t 4725t 4731t 4732t 4730t 4723t 4733t 87760a 98025t 4740t 98461a
        731t 741a 958t
    ]],
})

chapter({
    id = "a-dwarf-1", name = "Dun Morogh & Loch Modan", map = 1426, minLevel = 1, maxLevel = 16, strict = true,
    races = { [3] = true, [7] = true },
    order = [[
        179a 179o 179t 233a 170a 233t 234a 183a 170o 234t 182a 182o 182t 218a 3364a 218o 2160a 170t 3361a 97277a 3364t 3365a
        97277o 183o 183t 3361o 3365t 218t 3361t 97277t 315a 310a 98326a 98321a 310t 311a 2160t 317a 317o 99159a 99159o
        99159t 99160a 99160o 99160t 99161a 99162a 99161o 99162o 5541a 313a 317t 318a 412a 400a 98322a 287a 5541o 98322t
        98319a 313o 98319o 98321o 315o 98326o 98326t 311t 318t 319a 412o 287o 319o 319t 315t 320a 413a 312a 312o 312t 5541t
        98319t 98323a 98323t 287t 291a 98321t 412t 320t 313t 400t 99161t 99162t 95212a 96392a 96392o 96392t 96390a 433a 432a
        95212o 433o 432o 433t 432t 96390o 224a 267a 1339a 418a 416a 267o 224o 416o 1338a 1339t 307a 418o 86758a 385a 257a
        298a 2038a 298t 301a 6387a 418t 6387t 6391a
    ]],
    why = {
        ["179a"] = "The wolves around the starting camp are the easiest first fight here.",
        ["218o"] = "The journal is held by one stronger troll in the cave. Rest until your health is full before you start.",
    },
    land = {
        ["179a"] = "He is right by where you first appear.",
    },
})

chapter({
    id = "a-dwarf-2", name = "Darkshore & Loch Modan", map = 1439, minLevel = 9, maxLevel = 21, strict = true,
    races = { [3] = true, [7] = true },
    order = [[
        413t 414a 419a 419t 417a 417o 417t 96390t 95212t 291t 6391t 6388a 301t 302a 95041a 6388t 416t 414t 224t 237a 237o
        237t 263a 263o 263t 267t 307o 307t 2038o 385o 2038t 86758o 257o 257t 86758t 385t 1338t 353a 97220a 95065a 95065o
        95065t 399a 97220t 97222a 97222o 97222t 983a 98025a 947a 4811a 958a 982a 2118a 965a 984a 4811o 98025o 958o 2118o
        984o 984t 985a 3524a 983o 3524o 985o 3524t 4681a 983t 1001a 4681o 1001o 963a 1138a 4681t 98025t 4811t 4812a 2118t
        2138a 985t 986a 4761a 97914a 954a 4761t 958t 4762a 982o 1001t 1002a 4723a 954o 954t 955a 955o 955t 956a 956o 947o
        1002o 965t 966a 966o 966t 967a 2138o 4762o 1002t 1003a 4727a 4725a 956t 957a 2138t 2139a 4812o 947t 948a 4740a 4725t
        4727t 1003o 948t 944a 1003t 986o 944o 944t
    ]],
})

chapter({
    id = "a-dwarf-3", name = "Darkshore & Ashenvale", map = 1439, minLevel = 14, maxLevel = 24, strict = true,
    races = { [3] = true, [7] = true },
    order = [[
        949a 949t 98042a 950a 98042o 4733a 4732a 4731a 1138o 4730a 4740o 4728a 4722a 986t 993a 4762t 4763a 98042t 729a 4740t
        4730t 4722t 4731t 4723t 4728t 4733t 4732t 87760a 729t 731a 731o 945a 945o 993t 995a 995o 5321a 950t 98013a 951a 957o
        963o 4812t 4813a 2139o 4763o 98013o 951o 2098a 2098o 2098t 2078a 2078o 2078t 87760o 957t 995t 990a 2139t 982t 4763t
        731t 741a 98461a 4813t 963t 1138t 87760t 951t 98013t 5713a 5713o 5321o 5321t 5713t 967t 970a 970o 991a 1054a 990t
        1070a 1008a L20 1010a
    ]],
})

chapter({
    id = "a-nightelf-1", name = "Teldrassil", map = 1438, minLevel = 1, maxLevel = 15, strict = true,
    races = { [4] = true },
    order = [[
        456a 456o 458a 4495a 456t 457a 458t 459a 97977a 97977o 459o 97977t 459t 916a 4495t 3519a 916o 916t 917a 3519t 3521a
        917o 3521o 917t 920a 3521t 3522a 920t 921a 457o 921o 3522t 921t 928a 457t 2159a 488a 87288a 932a 2438a 475a 997a
        2159t 488o 87288o 928t 929a 918a 918o 918t 997t 922a 919a 475t 476a 2438o 929o 488t 929t 933a 99046a 476t 483a 487a
        487o 490a 99047a 922t 923a 2519a 2518a 98067a 490o 933o 2541a 2541o 2541t 2561a 99053a 2561o 2561t 483o 487t 99047t
        99050a 2438t 87288t 483t 486a 489a 933t 7383a 99050o 99050t 99073a 99053o 490t 923o 937a 99073t 937o 7383o 937t
        98392a 99046t 98392o 938a 931a 2518o 938o 98392t 938t 98398a 98398t 940a 932o 99053t 7383t 935a 930a 486o 6344a 923t
        2498a 940t 935t 98046a 952a 98067o
    ]],
    why = {
        ["456a"] = "The creatures here are calm and close by, which makes this a gentle first quest.",
        ["917o"] = "The egg is deep in the spider cave. Move slowly and fight one spider at a time.",
    },
})

chapter({
    id = "a-nightelf-2", name = "Darkshore", map = 1439, minLevel = 8, maxLevel = 19, strict = true,
    races = { [4] = true },
    order = [[
        932t 486t 489o 489t 919o 931t 2498t 930t 919t 2399a 2399t 6344t 6341a 6341t 6342a 6342t 983a 3524a 983o 3524o 3524t
        4681a 983t 1001a 4681o 1001o 963a 4681t 98025a 4811a 2118a 984a 954a 958a 4723a 1001t 1002a 4725a 954o 954t 955a
        955o 955t 956a 956o 956t 957a 4811o 98025o 1002o 958o 957o 4733a 4732a 4731a 4730a 4728a 4722a 2118o 984o 984t 985a
        4761a 2118t 2138a 4811t 4812a 4812o 4731t 4728t 4730t 4733t 4732t 4722t 4723t 985o 2138o 953a 963o 953o 4812t 4813a
        985t 986a 965a 2138t 2139a 98025t 4813t 947a 6343a 98046t 98065a 98067t 2519t 2518t 2520a 2520o 2520t 730a 98065t
        6343t 1138a 963t 4761t 4762a 958t 957t 947o 965t 966a 966o 966t 967a 4727a 1138o 1002t 1003a 4762o 4762t 4763a 982a
        729a 730t 947t 948a 4727t 4725t 87760a 1138t
    ]],
})

chapter({
    id = "a-nightelf-3", name = "Barrens & Darkshore", map = 1413, minLevel = 12, maxLevel = 23, strict = true,
    races = { [4] = true },
    order = [[
        97253a 887a 895a 865a 97253o 895o 887o 896a 1483a 894a 887t 890a 896o 865o 858a 858o 858t 863a 863o 894t 900a 900o
        900t 901a 901o 901t 902a 865t 890t 892a 896t 902t 863t 892t 895t 97253t 1008a 967t 970a 1008o 945a 945o 1003o 1003t
        952t 948t 944a 944o 944t 949a 949t 950a 98042a 98042o 729t 950t 953t 2139o 4763o 2098a 2098o 986o 2098t 2078a 2078o
        2078t 87760o 982o 4763t 98042t 97914a 982t 2139t 986t 87760t 1070a 991a 1056a 1008t 1134a 945t 991t 1023a 1023o 970o
        970t 1093a 1483t 1134o 1093o 1093t 1085a 1070t 1085t 1056t
    ]],
})

chapter({
    id = "a-skyborne-1", name = "Zephras Isle", map = 2521, minLevel = 1, maxLevel = 16, strict = true,
    races = { [95] = true },
    order = [[
        92460a 92460t 92461a 92462a 92461o 92464a 92461t 92462o 92597a 92462t 92463a 93552a 92474a 94414a 94414o 94414t
        92463o 92465a 92465o 92465t 92464t 92469a 93552o 92597o 92474o 92474t 92471a 92469t 92471t 92470a 92473a 92470o
        92473o 92473t 92470t 92472a 93552t 92463t 92597t 93461a 93461o 93461t 92517a 93951a 92515a 93319a 92516a 92553a
        92515o 93319o 92553o 92517o 92517t 93036a 93036t 92529a 92596a 92596o 92529t 92528a 92528o 92528t 93926a 92550a
        92551a 92596t 94413a 92550o 92551o 93926o 93926t 93927a 93927o 93951o 92516o 94413o 92553t 92516t 93319t 92515t
        93951t 92551t 92550t 93927t 93948a 92701a 92472t 94413t 93948t 93949a 92701t 92699a 92699t 92727a 93949o 92679a
        93317a 93317o 92727t 92849a 92849o 92849t 92850a 92850o 94484a 92741a 92850t 99260a 99260t 92840a 92709a 92679o
        92679t 92684a 92683a 92682a 92684o 92682o 92698a 92683o 92683t 92684t 92682t 92685a 92685o 92685t 92693a 92693o
        92698t 92693t
    ]],
    why = {
        ["92460a"] = "This begins the Skyborne story and introduces the people in the first camp.",
    },
})

chapter({
    id = "a-skyborne-2", name = "Zephras Isle & Darkshore", map = 2521, minLevel = 9, maxLevel = 20, strict = true,
    races = { [95] = true },
    order = [[
        92703a 92840o 93317t 92703t 92840t 92709o 92834a 92860a 92860t 93320a 94896a 93320t 92642a 92645a 92645o 92642o
        92645t 92642t 92880a 94897a 92880t 92881a 93949t 92881t 92643a 98512a 98512o 92643o 93159a 93159o 93159t 93160a
        93172a 92741o 92834o 94484t 94486a 94485a 94487a 94486o 94485o 94487o 94486t 94485t 94487t 94488a 94489a 93165a
        94488o 94489o 93165o 93165t 94489t 94488t 93160o 93172o 94897o 94896o 93172t 93160t 92643t 92644a 98512t 94897t
        94896t 92644t 94568a 94568o 94568t 92741t 92834t 92709t 3524a 983a 947a 4811a 2118a 965a 984a 984o 2118o 3524o 983o
        3524t 4681a 983t 1001a 4681o 1001o 963a 4681t 984t 4761a 985a 2118t 2138a 982a 4761t 97914a 4762a 958a 954a 982o
        4723a 1001t 1002a 4725a 1002o 2138o 4762o 1002t 1003a 4727a 2098a 965t 966a 947o 954o 954t 955a 955o 955t 956a 956o
        956t 957a 4811o 985o 985t 986a 2138t 2139a 4811t 4812a 947t 948a 98025a 1138a
    ]],
})

chapter({
    id = "a-skyborne-3", name = "Darkshore & Barrens", map = 1439, minLevel = 13, maxLevel = 23, strict = true,
    races = { [95] = true },
    order = [[
        79092a 78146a 79093a 97234a 97914t 97926a 399a 97234t 97237a 97237o 353a 97220a 97237t 97220t 97222a 97222o 97222t
        97253a 887a 895a 97253o 895o 887o 896a 894a 97253t 896o 858a 858o 858t 863a 863o 894t 900a 900o 900t 901a 901o 901t
        902a 887t 895t 890a 863t 896t 890t 892a 902t 892t 1008a 1008o 4733a 4732a 4731a 1138o 4730a 2098o 1003o 948t 944a
        1003t 986o 944o 944t 949a 949t 98042a 950a 98042o 945a 945o 5713a 5713o 950t 4728a 4722a 953a 958o 98025o 953o 957o
        963o 953t 1008t 4723t 4731t 4727t 4728t 4722t 4732t 4733t 4725t 4730t 87760a 4812o 4762t 4763a 98042t 958t 957t
        87760o 2098t 2078a 2078o 2078t 966o 966t 967a 4763o 2139o 4812t 4813a 986t 87760t 98025t 982t
    ]],
})
