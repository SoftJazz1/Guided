-- How zones connect. Two kinds of facts, kept apart:
--   roads:      neighbouring zones you can walk between (long-standing geography)
--               x, y mark the way out of the first zone where it is known; tip is worth reading first
--   danger:     the level a zone starts to be meant for, so travel avoids it when there is another way
--   transports: boats, skyships and the tram, listed only where two Forever guides agree
--               (games.gg and method.gg, read 2026-12-22). Forever's boats differ from Classic.
local _, G = ...
G.TravelData = {
    roads = {
        -- Eastern Kingdoms
        { 1429, 1453 }, { 1429, 1436 }, { 1429, 1431 }, { 1429, 1433 }, { 1436, 1431 }, { 1431, 1433 },
        { 1431, 1430 }, { 1431, 1434 }, { 1430, 1435 }, { 1435, 1419 }, { 1433, 1428 }, { 1428, 1427 },
        { 1427, 1418 }, { 1418, 1432 }, { 1432, 1426 }, { 1432, 1437 }, { 1426, 1455 }, { 1437, 1417 },
        { 1417, 1424 }, { 1424, 1416 }, { 1424, 1421 }, { 1424, 1425 }, { 1416, 1422 }, { 1422, 1420 },
        { 1422, 1423 }, { 1420, 1421 }, { 1420, 1458 },
        -- Kalimdor
        { 1438, 1457 }, { 1439, 1440 }, { 1439, 1448 }, { 1440, 1442 }, { 1440, 1413 }, { 1440, 1448 },
        { 1440, 1447 }, { 1448, 1452 }, { 1448, 1450 }, { 1442, 1413 }, { 1442, 1443 }, { 1443, 1444 },
        { 1444, 1441 }, { 1441, 1413 }, { 1441, 1446 }, { 1413, 1411 }, { 1413, 1412 }, { 1413, 1445 },
        { 1411, 1454 }, { 1412, 1456 }, { 1446, 1449 }, { 1449, 1451 },
        -- New in Forever. Checked against a player-made Forever route addon on 2026-12-23.
        { 1433, 2548, x = 75.8, y = 35.0, tip = "The way out is a road in the north-east of the Redridge Mountains. Stay on it: the orc camps and the tower nearby are dangerous." },
        { 1443, 2652, tip = "The way in is through the Valley of Bones, in the south of Desolace." },
        { 1452, 2482, x = 51.0, y = 83.5, tip = "Go south through Winterspring to a tunnel at the end of the gorge. Elite demons guard it, so keep to the path and go around them. Bringing a friend helps." },
    },
    danger = {
        [1418] = 35, [1419] = 45, [1422] = 50, [1423] = 53, [1425] = 40, [1427] = 43, [1428] = 50, [1430] = 55, [1434] = 30, [1435] = 35,
        [1417] = 30, [1443] = 30, [1444] = 40, [1446] = 40, [1447] = 45, [1448] = 48, [1449] = 48, [1451] = 55, [1452] = 53,
        [2482] = 55, [2548] = 36, [2652] = 40,
    },
    transports = {
        { from = 1453, to = 1439, kind = "boat", side = "Alliance", board = "Stormwind Harbor", arrive = "Auberdine", both = true },
        { from = 1453, to = 1455, kind = "tram", side = "Alliance", board = "the Deeprun Tram", arrive = "Ironforge", both = true,
          backBoard = "the Deeprun Tram", backArrive = "Stormwind" },
        { from = 1437, to = 1424, kind = "boat", side = "Alliance", board = "Menethil Harbor", arrive = "Southshore" },
        { from = 1424, to = 1439, kind = "boat", side = "Alliance", board = "Southshore", arrive = "Auberdine" },
        { from = 1439, to = 1437, kind = "boat", side = "Alliance", board = "Auberdine", arrive = "Menethil Harbor" },
        { from = 1437, to = 1445, kind = "boat", side = "Alliance", board = "Menethil Harbor", arrive = "Theramore Isle", both = true },
        { from = 1439, to = 1438, kind = "boat", side = "Alliance", board = "Auberdine", arrive = "Rut'theran Village", both = true },
        { from = 1434, to = 1413, kind = "boat", board = "Booty Bay", arrive = "Ratchet", both = true },
        { from = 1416, to = 2521, kind = "skyship", side = "Alliance", board = "the Dalaran airship landing", arrive = "Valanaar", both = true,
          x = 12.5, y = 51.8, backX = 65.9, backY = 83.5 },
        { from = 1412, to = 2521, kind = "skyship", side = "Horde", board = "Skywatcher Plateau", arrive = "Valanaar", both = true,
          x = 34.3, y = 25.8, backX = 57.9, backY = 80.9 },
        { from = 1446, to = 2548, kind = "boat", board = "Steamwheedle Port", arrive = "Powderfuse Port", both = true,
          x = 68.6, y = 23.0, backX = 80.6, backY = 54.6 },
        { from = 1411, to = 1420, kind = "zeppelin", side = "Horde", board = "the zeppelin tower outside Orgrimmar", arrive = "the tower outside Undercity", both = true,
          x = 50.8, y = 13.5, backX = 60.7, backY = 58.9 },
        { from = 1420, to = 1434, kind = "zeppelin", side = "Horde", board = "the zeppelin tower outside Undercity", arrive = "Grom'gol Base Camp", both = true,
          x = 61.8, y = 59.2, backX = 31.4, backY = 29.9 },
        { from = 1411, to = 1434, kind = "zeppelin", side = "Horde", board = "the zeppelin tower outside Orgrimmar", arrive = "Grom'gol Base Camp", both = true,
          x = 50.7, y = 12.9, backX = 31.5, backY = 29.4 },
    },
}
