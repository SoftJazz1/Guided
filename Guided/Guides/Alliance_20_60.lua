-- The written Alliance route, levels 20 to 60. Written by tools/write_horde.py: quest facts from QuestieDB, zone sizes and flight
-- routes from the game's own tables, an order worked out for the least travel. Nobody has walked it in the game yet.
local _, G = ...
local chapter = G.AllianceChapter

chapter({
    id = "a-main-1", name = "Ashenvale & Darkshore", map = 1440, minLevel = 17, maxLevel = 27, strict = true,
    order = [[
        4740a 4762t 98042t 4763a 995t 990a 993a 98013a 951a 98013o 951o 87760o 4763o 2139o 957t 982o 4763t 982t 951t 98013t
        993t 731a 731o 4740o 4740t 731t 2139t 4813t 963t 1138t 87760t 741t 942a 79008a 399o 103a 104a 152a 104o 152o 103o
        79093a 1070a 991a 1008a 967t 970a 1010a 991t 1023a 1023o 1007a 1007o 1008o 1007t 1010o 970o 5321t 1010t 1020a 970t
        973a 1008t 1134a 1023t 1025a 1024a 1020t 1033a 1025o 1024t 1033o 1033t 1034a 1034o 1090a 1090o 1090t 1092a 1093a
        1085a 1070t 1085t 1071a 1134o 1071o 1093o 1093t 1094a 1071t 1075a 1072a 1092t 973o 945t 973t 976a 976o 5713t 976t
        1134t 1056a 1034t 1054a 1025t 990t 1056t 165a 163a 174a 164a 3741a 1097a 120a 125a 3741o 3741t 1072t 279a 98197a
        98461t 305a 279o 470a 98282a 942t 943a 288a 463a 279t 98197o 281a 1339a 467a 468a 436a 302t 273a 273o 273t 454a 454t
        309a 297a 436t 309o 309t 297o 297t 86614a 86614t 250a 250t 1339t 353t 455a 468t
    ]],
    why = {
        ["976a"] = "Escort: stay close and deal with attackers.",
        ["125a"] = "The toolbox is under water. Watch your breath bar.",
    },
})

chapter({
    id = "a-main-2", name = "Redridge Mountains & Duskwood", map = 1433, minLevel = 20, maxLevel = 30, strict = true,
    order = [[
        455o 98282o 276a 276o 276t 463t 277a 470o 277o 469a 294a 294o 305t 306a 294t 281t 284a 284t 285a 285t 286a 306t 470t
        98282t 98197t 469t 286t 98189a 98189t 98190a 1094t 79008t 174o 2927a 467t 2927t 95041o 120t 121a 95a 148a 5a 163t
        245a 95t 230a 56a 148t 149a 66a 173a 174t 175a 149t 154a 175t 177a 56o 177o 96139a 66t 67a 56t 154t 157a 1078a 1075t
        1076a 79092a 97234a 343a 97914t 399t 97926a 97894a 97234t 97237a 97237o 343t 344a 98190t 98191a 344t 345a 94a 79092o
        245o 157t 165t 158a 230t 164t 262a 226a 1076o 65a 79093o 103t 104t 152t 67t 68a 262t 265a 5t 93a 158t 156a 68t 265t
        156o 177t 181a 128a 125o 345t 125t 89a 347a 150a 127a 180a 65t 129a 34a 92a 89o 128o 219a 347o 91a 89t 219o 98387a
        219t 20a 98386a 121t 98386o 180o 94t 248a 91o 127o 150o 98387o 248t 20o 92o 244a 129t 34o 34t 92t 132a 127t 150t 91t
        180t 118a 98386t 98387t 20t 244t 246a 98407a 128t 246o 98407o 98407t 246t
    ]],
    why = {
        ["219a"] = "Escort: clear the path ahead. It fails if they die.",
    },
})

chapter({
    id = "a-main-3", name = "Wetlands & Duskwood", map = 1437, minLevel = 23, maxLevel = 33, strict = true,
    order = [[
        101a 266a 57a 93o 93t 240a 266t 156t 159a 453a 69a 173o 245t 96139o 453t 240t 268a 57o 159t 133a 133o 226o 101o 226t
        268t 323a 323o 323t 269a 133t 118t 69t 70a 70o 347t 346a 1076t 78146a 79092t 79093t 335a 288o 70t 72a 72t 74a 3765a
        97237t 98191t 98219a 269t 270a 2923a 346t 74t 75a 75o 75t 78a 101t 173t 221a 96139t 221o 78t 221t 222a 2041a 270t
        321a 288t 289a 472a 289o 289t 290a 455t 473a 464a 98221a 98208a 98245a 98246a 277t 275a 295a 295o 295t 296a 299a
        943o 296o 299o 275o 290o 290t 292a 98245o 98246o 87491a 87491o 472t 631a 88756a 631t 632a 87491t 632t 633a 275t 464o
        98293a 98293o 98245t 98246t 98221o 299t 296t 78146o 321t 324a 98208o 324o 943t 292t 324t 293a 322a 98293t 98221t
        464t 473t 465a 98208t 98209a
    ]],
    why = {
        ["57o"] = "Several quests share the big cemetery in the west.",
        ["226o"] = "Wolves and spiders share the northern edge of the zone.",
        ["269a"] = "Ends in Stormwind and sends you on to the Wetlands.",
        ["289a"] = "The wrecks north of the harbour. Take them one at a time.",
        ["299a"] = "The raptors and fragments are around the same dig site.",
    },
})

chapter({
    id = "a-main-4", name = "Ashenvale", map = 1440, minLevel = 26, maxLevel = 35, strict = true,
    order = [[
        98059a 98219t 536a 98463a 98071a 555a 536o 505a 536t 559a 1021a 1022a 1009a 1009o 1009t 1140a 1054o 1026a 1026o
        1022o 1026t 1027a 1140o 98417a 1011a 1021t 1031a 1031o 98417o 1027o 1011o 98027a 86757a 1027t 1028a 1028t 1055a
        1055t 1029a 1035a 98027t 1054t 1029t 1030a 95737a 4581a 1031t 1032a 1022t 1037a 1140t 1167a 3765t 97894t 97926t
        98209t 1167t 1143a 1143o 1143t 981a 86757o 98417t 98418a 1011t 1012a 98418o 1032o 1012o 1035o 1030t 1045a 1045o
        1045t 86757t 1035t 1032t 981t 4581t 1012t 98418t 575a 198a 201a 98463t 690a 78146t 1274a 293t 1097t 322t 325a 2041t
        1274t 1241a 1241t 1242a 1242t 1243a
    ]],
    why = {
        ["536a"] = "Southshore is your base here.",
    },
})

chapter({
    id = "a-main-5", name = "Hillsbrad & Duskwood", map = 1424, minLevel = 28, maxLevel = 38, strict = true,
    order = [[
        79a 79t 80a 57t 58a 1243t 1244a 335o 98223a 465t 88756o 633o 88756t 633t 634a 647a 681a 681o 98071o 98459a
        559o 659a 647t 559t 560a 564a 1179a 95737t 1132a 98223t 98459t 1175a 1176a 1105a 1179t 1104a 1110a 1104o 1105o
        1176o 1078o 1175o 1110o 1111a 5762a 1110t 1105t 1104t 1106a 1176t 1178a 1175t 1132t 1282a 1218a 1177a 555o
        564o 98059o 98059t 500a 92432a 560t 561a 561t 562a 555t 562o 98071t 562t 563a 564t 690t 659t 681t 634t 95041t
        1453a 2923t 325t 225a 134a 134o 1244o 58o 134t 160a 181o 222o 160t 251a 80t 97a 251t 401a 225t 401t 227a 252a
        252t 58t 97t 227t 98a 1218o 1244t 1245a 222t 223a 223t 98o 181t 98t
    ]],
    why = {
        ["681a"] = "Refuge Pointe is the Alliance camp here.",
        ["1104a"] = "The racers all want things from animals on the same flats.",
    },
})

chapter({
    id = "a-main-6", name = "Stranglethorn & Desolace", map = 1434, minLevel = 31, maxLevel = 41, strict = true,
    order = [[
        1245t 1246a 1078t 335t 336a 563t 336t 1246t 1447a 1447o 1447t 1247a 1453t 1458a 1382a 1387a 1385a 1437a 1458o
        1437t 1465a 1458t 1459a 1465t 97284a 1438a 5821a 5821o 5561a 5821t 1382o 1387o 1382t 1385o 5561o 1385t 5561t
        6161a 6161o 6161t 5741a 1438t 1439a 5741o 97284o 5741t 1439o 1439t 1440a 1440o 1459o 1440t 97284t 1387t 1459t
        1282t 1135a 1218t 1206a 1219a 1177o 1222a 1206o 1253a 1284a 1252a 1177t 1222o 1206t 1219t 1220a 1222t 1253t
        1319a 1319t 1320a 1220t 1284t 1320t 1178t 1180a 1111t 1112a 575o 583a 201o 583t 194a 5762t 185a 185o 190a 185t
        186a 97328a 186o 190o 198t 215a 204a 215t 200a 203a 186t 187a 190t 191a 187o 203o 204o 200t 328a 97047a 328t
        329a 605a 201t 616a 213a 189a 616t 578a 578o 194o 97329a 189o 97329o 97329t 97328o 97331a 97331o 191o 191t
        192a 187t 188a 194t 195a 204t 203t 207a 329t 330a 574a 97420a 605o 1180t 1181a 97331t 97328t 578t 1181t 601a
        575t 577a 97047o 574o 97047t 97048a 577o 213o 97420o 192o 97420t 195o 601o 207o 188o 192t 188t 195t 207t 330t
        331a 210a 93443a 331t 574t 605t 210t 627a 213t 189t 601t 602a 97048t 577t
    ]],
    why = {
        ["1437a"] = "Starts in Nijel's Point, the Alliance camp in the north.",
        ["5821a"] = "Escort: stay with the caravan.",
        ["1440a"] = "Escort: clear the area first.",
        ["1222a"] = "Escort through the marsh. Clear the way ahead.",
        ["1284a"] = "Clues at the burned-down inn start several quests. Click what sparkles.",
        ["583a"] = "Leads to the hunting camp in the north.",
        ["185a"] = "Tigers, panthers and raptors live side by side here.",
        ["97331a"] = "Escort: clear the path ahead.",
    },
})

chapter({
    id = "a-main-7", name = "Riverglades", map = 2548, minLevel = 34, maxLevel = 43, strict = true,
    order = [[
        710a 710o 710t 711a 1106t 1108a 711o 709a 1108o 718a 719a 718o 97617a 95603a 95943a 95330a 94877a 94613a 95156a
        95121a 95059a 93443t 95983a 94924a 94925a 94613t 94615a 94614a 95156o 94615o 94857a 94857t 94931a 94842a 95330t
        94861a 94861o 94842o 94923a 94678a 95147a 94931o 94678o 94861t 94842t 94931t 94843a 94614o 94877o 95943o 94924o
        94925o 94924t 95064a 95426a 95983t 94925t 95984a 94614t 94615t 94617a 94618a 95943t 96009a 94881a 94879a 94877t
        95059t 95329a 95156t 96081a 95561a 95561o 95561t 95913a 95603o 95603t 95613a 94617o 95913o 94923o 94923t 94999a
        95147t 94678t 95148a 94999t 94843o 94843t 96009o 94879o 94961a 94961o 94961t 94963a 94963o 94963t 95643a 95642a
        94881o 95642o 95643o 95643t 95642t 94829a 94829o 94829t 94858a 94858o 94858t 95064o 95426o 96063a 96063o 96063t
        96067a 96067o 96067t 95984o 95329t 95426t 95984t 95064t 96125a 95066a 94928a 94618t 94992a 94992o 94992t 94617t
    ]],
    why = {
        ["710a"] = "Three rounds of rock elementals, each tougher than the last.",
        ["95613a"] = "The candles are sold, not found. Look for a trader.",
        ["94963a"] = "Escort: clear the way out before you start.",
        ["94992a"] = "You lead a horse home. Clear the road first.",
    },
})

chapter({
    id = "a-main-8", name = "Stranglethorn & Arathi", map = 1434, minLevel = 36, maxLevel = 45, strict = true,
    order = [[
        709o 720a 719o 720t 719t 721a 718t 733a 703a 1108t 1137a 733o 709t 727a 97617o 733t 97617t 691a 95315a 691o 658a
        642a 642o 642t 651a 627o 651o 658o 96081o 602t 603a 500o 511a 510a 505o 691t 693a 658t 657a 657t 660a 660o 660t 661a
        693o 663a 663t 665a 665o 665t 666a 664a 662a 662o 664o 666o 662t 664t 666t 668a 668t 669a 92872a 92872o 95613o
        92872t 651t 693t 505t 510t 512a 500t 661t 511t 514a 1247t 212a 1260a 48a 603t 610a 606a 595a 610o 595t 597a 597t
        599a 576a 617a 627t 622a 587a 209a 599t 669t 600a 610t 611a 622t 205a 196a 611o 196o 209o 205o 205t 95786a 196t 600o
        587o 576o 606o 617o 97332a 606t 607a 576t 607t 611t 670a 604a 209t 587t 604o 617t 623a 604t 600t
    ]],
    why = {
        ["660a"] = "Be at full health before you start: attackers come to you.",
        ["209a"] = "Two quests want trophies from the same trolls.",
    },
})

chapter({
    id = "a-main-9", name = "Riverglades, part 2", map = 2548, minLevel = 38, maxLevel = 47, strict = true,
    order = [[
        703o 711t 703t 721t 95913t 94881t 94907a 94879t 94886a 95315t 95066t 96081t 96082a 96082o 96082t 96083a 95961a
        96083t 95613t 96084a 95615a 95615o 96009t 95121o 95260a 94928t 95288a 95119a 95961t 95988a 95254a 95988o 95288o
        95119o 95254o 95260t 97332t 95119t 95123a 95122a 95988t 95957a 95121t 95254t 95957t 95975a 95288t 95293a 95122o
        95123o 95123t 95124a 95165a 95122t 95261a 95293t 95294a 95165o 96125t 96126a 96126o 96126t 94927a 94927o 95261o
        95261t 95267a 95165t 95118a 95294t 95219a 95295a 95296a 96084o 94927t 94886t 94889a 94888a 96015a 94889o 94888o
        96015o 94907o 94888t 96015t 94889t 95934a 95792a 95934o 95792o 95934t 95792t 95975o 95615t 96084t 95975t 95148t
        94907t 95267o 95118o 95118t 95267t 95296t 95383a 95383t 95312a 2873a 8366a 3520a 2875a 2781a 8365a 1137t 1190a 1112t
        1190t 1194a 1194t
    ]],
    why = {
        ["95254a"] = "One strong enemy. Be at full health.",
        ["94927a"] = "In the ogres' area. Pull one at a time.",
        ["8366a"] = "Four quests share the same pirate cove.",
    },
})

chapter({
    id = "a-main-10", name = "Desolace & Tanaris", map = 1443, minLevel = 40, maxLevel = 49, strict = true,
    order = [[
        93224a 261a 1454a 1466a 6027a 1454t 1455a 79229a 6134a 5943a 1466o 6134o 93224o 261o 5943o 5943t 79229t 7028a 5501a
        93224t 261t 1052a 1455t 1456a 6027o 1456o 6027t 6132a 6132o 6134t 6132t 5501o 5501t 79235a 1466t 1467a 1456t 1457a
        2866a 2866t 2867a 2867t 3130a 3130t 4124a 2869a 2869o 2869t 2870a 2982a 4124t 4125a 2870o 4125t 4127a 3520o 4127t
        4129a 4129t 4130a 4130t 4131a 95219t 2821a 95312t 95321a 1690a 1707a 2781o 1690o 1707o 8366o 2875o 2873o 8365o 2875t
        8366t 97530a 2873t 2874a 95321o 95321t 95472a 8365t 3520t 95144a 1707t 1690t 1691a 2781t 623t 1252t 1259a 1259t
        1285a 1285t 1286a 1204a 98233a 98233o 1286t 1287a 98215a 98205a 98231a 98231o 98205o 98215o 98231t 98205t 98215t
        1204o 98233t 1204t 1258a 1287t
    ]],
    why = {
        ["2866a"] = "Feathermoon Stronghold is on an island off the coast.",
        ["1690a"] = "Gadgetzan is your base. The bandits also carry the water pouches another quest wants.",
    },
})

chapter({
    id = "a-main-11", name = "Stranglethorn & Hinterlands", map = 1434, minLevel = 42, maxLevel = 50, strict = true,
    order = [[
        79235t 621a 608a 95295t 95322a 95322o 95322t 95325a 348a 609a 608o 348o 621o 609o 212o 95325t 95326a 95326o 48o
        95326t 95327a 348t 2874t 609t 608t 621t 79236a 79236o 2864a 79236t 580a 79242a 48t 49a 1448a 1363a 1363t 1364a
        81952a 1477a 81947a 1477t 1395a 1258o 1364o 1448o 81947o 1364t 1395t 81953a 81947t 1448t 1449a 1467t 514t 1360a
        1457t 4449a 4449o 95786t 1052t 1449t 1450a 1450t 2988a 1451a 2880a 2988o 2880o 1451t 1452a 2880t 2988t 670t 667a
        667o 667t 79242o 79242t 1360o 706a 732a 712a 712o 732o 712t 706o 732t 706t 95472t 95327t 95144t 95124o 95124t 1691o
        1691t 2605a 992a 992o 992t 82a 82o 82t 10a
    ]],
    why = {
        ["2988a"] = "The trolls near the cages also drop the necklaces another quest wants.",
    },
})

chapter({
    id = "a-main-12", name = "Searing Gorge & Feralas", map = 1427, minLevel = 43, maxLevel = 52, strict = true,
    order = [[
        4131t 4135a 4135t 4265a 4265o 2969a 2969o 2969t 2970a 2970o 2970t 2972a 2982o 2821o 7003a 7721a 4265t 4266a 2982t
        3445a 2939a 2870t 2871a 4266t 4267a 2871t 2821t 7733a 7003o 7721o 7721t 7003t 7733o 1452o 3445t 3444a 10o 97530o
        2605o 1560a 2605t 2606a 3022a 2864t 2606t 10t 110a 110t 113a 113t 162a 5535a 5536a 88807a 89001a 89001o 5535o 89001t
        89013a 81952o 88857a 5536o 89013o 88807o 89013t 88857o 88857t 88807t 88809a 88821a 5535t 5536t 1037t 3764a 2972t
        162t 4267t 2939t 3022t 3661a 2940a 2940t 2941a 2769a 7722a 7728a 7729a 7723a 7724a 7727a 3441a 3441o 3441t 3442a
        7729o 3442o 3442t 3443a 3443o 3443t 7728o 7723o 7724o 3367a 4449t 4450a 3367o 3367t 3368a 7727o 7722o 7722t 7723t
        7724t 7727t 7728t 7729t 81900a 81953o 3801a 4512a 3448a 1360t 3368t 3371a 727t 3448t 3450a 3449a 2861a
    ]],
    why = {
        ["2969a"] = "Clear the camp before you free the captives.",
        ["1560a"] = "Escort, and a slow one. Clear the road ahead.",
        ["3367a"] = "Escort: clear the path ahead.",
    },
})

chapter({
    id = "a-main-13", name = "Tanaris & Blasted Lands", map = 1446, minLevel = 45, maxLevel = 54, strict = true,
    order = [[
        2583a 2585a 2581a 81900t 2601a 2603a 2603o 2585o 2581o 2583o 2601o 2601t 2603t 81917a 2581t 2585t 2583t 4450o 2861t
        1135o 3841a 2641a 4504a 5863a 2941t 97536a 3362a 2769t 3841t 3444o 1258t 1260t 1135t 86620a 2989a 86616a 2877a
        86620o 1452t 1469a 2641o 86616o 2989o 580o 2877o 3661o 49o 97530t 4324a 1560o 1560t 3444t 3161a 3161o 3161t 5863o
        3362o 97540a 97540t 97536o 2641t 2661a 3362t 97536t 5863t 2661t 4450t 4284a 3882a 4141a 4503a 4243a 4503o 4243t
        4244a 4141o 3882o 3764o 4503t 4141t 4142a 3882t 7733t 4142t 2844a 2844t 2845a 2845o 2845t 7028o 7028t 8460a 4101a
        5155a 4421a 5155o 4421o 8460o 8460t 5155t 5157a 4421t 4906a 5156a 4512o 5157o 5091a 4493a 3764t 3781a 3781t 3661t
        96797a 96609a 512o 5021a 5021t 5022a 5091t 5092a 5092o 5092t
    ]],
    why = {
        ["3161a"] = "In the southern ruins. Ogres live close by.",
        ["4284a"] = "Pick up every colored crystal you pass from now on.",
        ["8460a"] = "Raises your standing with the Timbermaw, who guard the tunnel to Winterspring.",
    },
})

chapter({
    id = "a-main-14", name = "Un'Goro & Azshara", map = 1449, minLevel = 47, maxLevel = 56, strict = true,
    order = [[
        86615a 2877t 86616t 86615o 2989t 2990a 86620t 86615t 1469t 1475a 5022t 5048a 5048t 5050a 81953t 81952t 212t 3787a
        49t 50a 1475o 50o 2990t 96797t 96798a 87295a 96798t 96811a 87295o 50t 51a 132t 1475t 3823a 3823o 3823t 3824a 4324t
        4726a 4726o 4296a 4726t 4808a 4296o 3824o 3801t 4244o 3371t 3372a 3377a 3377o 3377t 3372o 3372t 3450t 3451a 3451t
        4512t 4513a 4493t 4496a 4504o 4284o 3883a 3881a 4284t 4287a 4285a 4288a 4285o 4244t 4245a 4287o 4290a 4290o 4290t
        4289a 3883o 4496o 4288o 974a 3881o 4245o 4245t 4492a 3883t 3881t 4285t 4288t 4287t 4321a 4321t 3787t 51o 88809o
        3449o 88821t 88917a 88917o 86746a 3601a 96609o 3601o 3601t 5534a 88917t 88884a 88884o 5534o 88884t 89037a 5534t
        86746o 89037o 3449t 3461a 89037t 89038a 86746t 88809t
    ]],
    why = {
        ["4288a"] = "The three pylons stand near the edges of the crater.",
    },
})

chapter({
    id = "a-main-15", name = "Un'Goro & Plaguelands", map = 1449, minLevel = 49, maxLevel = 57, strict = true,
    order = [[
        4808t 4809a 6030a 4809o 6028a 4809t 4810a 4101o 4906o 5156o 86611a 5156t 86577a 4906t 86577o 4101t 5882a 5882o 5882t
        5157t 5158a 86577t 8462a 3702a 3702o 3702t 3701a 3824t 3825a 3825o 4810t 4296t 3701o 3825t 96811o 81917o 96811t
        96799a 96799t 96812a 87295t 81917t 2521a 3501a 2521o 3501o 3501t 2521t 51t 580t 5158t 4496t 4507a 4492o 4501a 4289o
        4291a 87492a 4289t 4301a 87492o 3844a 3844t 4291o 4492t 4491a 974o 4301o 4301t 4291t 4292a 87492t 4507o 974t 980a
        4513o 4501o 4491o 4491t 4501t 4504t 4507t 3701t 3461t 4513t 5211a 6021a 6030t 5215a 5215t 5216a 5097a 4971a 5216o
        5216t 5217a 6028t 5401a 5401t 5217t 5219a 5903a 5142a 4984a 5219o 5219t 5220a 5060a 5060o 5060t 4984o 6004a
    ]],
    why = {
        ["5215a"] = "Starts the cauldron quests.",
        ["5903a"] = "The termites are just over the border in the Eastern Plaguelands.",
        ["6004a"] = "They stand close together. Pull one at a time.",
    },
})

chapter({
    id = "a-main-16", name = "Hyjal & Plaguelands", map = 2482, minLevel = 50, maxLevel = 60, strict = true,
    order = [[
        5543a 5542a 5544a 6164a 5211o 6164o 6164t 5903o 6021o 5142t 5542o 6021t 5211t 5220t 5222a 5903t 5904a 5222o 4971o
        5222t 5223a 4984t 4985a 4985o 4985t 5544o 5543o 5543t 5542t 5544t 5742a 5742o 5742t 6004o 6004t 5904t 6389a 5050t
        4971t 4972a 4972o 4972t 5097o 5097t 6389t 5223t 5225a 96609t 96812t 92432t 512t 86611t 92094a 980t 5082a 4842a 5244a
        5244t 5245a 5245o 4842o 96833a 95568a 95569a 95568o 95568t 93747a 92008a 92594a 95569o 91754a 91755a 92008t 3783a
        3783o 3783t 977a 92009a 8462t 8461a 8461o 8461t 8465a 8465t 8464a 5082o 4842t 5082t 92960a 95793a 92015a 92015o
        92015t 92014a 96979a 93615a 96601a 96601o 96601t 95027a 96674a 96674o 96674t 92449a 90865a 93952a 92014o 93952o
        93952t 92111a 92111t 93828a 93831a 93831o 93831t 91697a 91697o 91697t 93833a 95108a 95107a 93832a 93826a 93825a
        93834a 93834o 93833o 92702a 93826o 93825o
    ]],
    flights = { { 55.0, 82.8, "96833a", 2482 } },
    notes = {
        ["92009a"] = "Timed. Take it last.",
    },
    why = {
        ["92702a"] = "The furbolgs share one burrow, so take everything they offer before heading out.",
    },
})

chapter({
    id = "a-main-17", name = "Hyjal", map = 2482, minLevel = 52, maxLevel = 60, strict = true,
    order = [[
        93826t 93833t 93825t 93828o 93827a 93830a 93828t 93834t 92702o 92702t 92094t 92064a 92064o 96321a 95317a 95317o
        95317t 95380a 96321t 95320a 96131a 96262a 95380o 95320t 95318a 95318o 95318t 95319a 92009o 92009t 92011a 91755o
        92594o 93747o 94479a 94479t 96796a 95569t 96131t 96833t 93759a 93759o 95027o 93759t 93747t 95611a 95611o 95611t
        90487a 91754o 91755t 91754t 91770a 91770o 90487t 91770t 95766a 96262o 95380t 96262t 95316a 95766t 95319o 95319t
        95378a 95379a 95379o 95316o 91698a 91698o 96979o 96145a 93827o 96296a 96296o 92147a 92147o 92147t 96252a 96145t
        96296t 91883a 96252o 92011o 96959a 92014t 96992a 93615o 93832o 90865o 95107o 95108o 93830o 95378o 95379t 95378t
        96435a 92011t 92594t 96796t 92328a 92328o 92328t 93197a 92533a 88812a 88812o 89038o 6805a 6804a 89038t 89053a 89053o
        89053t 89470a 88812t 88813a 89470t 93197t 93406a 93406o 977o 8464o 93406t 93269a 6604a
    ]],
    why = {
        ["96321a"] = "This opens the main story of the zone, which unlocks quests all the way to the summit.",
        ["95320a"] = "The crow and Felflick give a long run of quests in one small area.",
    },
})

chapter({
    id = "a-main-18", name = "Hyjal & Silithus", map = 2482, minLevel = 53, maxLevel = 60, strict = true,
    order = [[
        95316t 91881a 96435o 96435t 92064t 96559a 96559t 93383a 93383o 93383t 95107t 93832t 95108t 93830t 95273a 93827t
        90865t 92449o 92100a 92449t 92591a 90750a 90750o 90750t 95218a 95027t 90702a 93615t 96979t 96991a 91698t 91696a
        95273o 92591o 91696o 95273t 91696t 90702o 91881t 95218t 90702t 94832a 92591t 91688a 94832t 96077a 92100t 96550a
        96550o 96550t 96992o 96992t 92593a 92593o 92593t 96494a 92017a 92017o 92017t 92016a 93269t 96494o 95793o 92960o
        91883o 96252t 91883t 96494t 96529a 95793t 92960t 96959o 97009a 97009o 97009t 97010a 4861a 4861t 4863a 4863t 4864a
        4864o 6604t 4864t 977t 5163a 5163o 92020a 8280a 8277a 8284a 8858a 8857a 8859a 8318a 8280o 6805o 8284o 8277o 8284t
        8285a 8277t 8278a 8278o 8285t 8279a 8278t 8282a 8280t 8281a 8304a 8279o 8304o 8282o 8279t 8323a 9419a 9419o 9419t
        8323o 8318o 8281o 8323t 8287a 8282t 8281t 8318t 8287t 8304t
    ]],
    why = {
        ["92593a"] = "Two errands lead to the same pair of towers.",
    },
})

chapter({
    id = "a-main-19", name = "Hyjal & Plaguelands, part 2", map = 2482, minLevel = 55, maxLevel = 60, strict = true,
    order = [[
        211a 5533a 5533t 5537a 92842a 211o 5537o 6023a 6023o 6023t 6025a 6025o 6025t 5781a 5781o 6024a 5781t 5845a 5245t
        5246a 6024o 5845o 6804o 5281a 9664a 6182a 4766a 6182t 6183a 96529t 6183t 96676a 96077t 4283a 4766t 4283o 4866a 4866o
        4866t 8858t 4283t 8857t 88813o 5246o 91877a 6804t 6805t 88813t 5163t 92842t 96302a 96991t 91688t 93584a 93407a
        93407o 93584o 92020t 93407t 93547a 93127a 93584t 96303a 93547o 96302o 92016o 93127o 92533o 96303o 93547t 93127t
        96303t 92533t 96302t 92016t 96676t 96959t 97010o 91877t 97010t 8464t 5225o 5225t 5226a 7790a 7790t 8152a 5845t 5846a
        5281t 9664o 5246t 8859t 9664t 8152t 97986a 97986t 6024t 5846t 5537t 5538a 5226t 5237a 5237t 211t 5538t 4292o 4292t
        84135a 84135t
    ]],
    flights = { { 68.6, 44.1, "96991t", 2482 } },
    notes = {
        ["96991t"] = "Path up starts at the bridge, 41.6, 45.4.",
    },
})
