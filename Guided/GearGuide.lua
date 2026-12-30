-- A gear list for one class and spec: what to wear in each slot, where it comes from, and what else would do.
-- The player picks the piece for every slot. Guided leads to it, and never buys, chooses or puts on anything.
local _, G = ...
local API, State, Tracker, Data, Journeys, Selector = G.API, G.State, G.Tracker, G.Data, G.Journeys, G.Selector
local Gear = { version = 0 }
G.Gear = Gear

-- The parts of a dungeon people go to separately. area: where QuestieDB keeps its entrance.
local WINGS = {
    ubrs = { "Upper Blackrock Spire", 1583, "Blackrock Spire", note = "Someone in the group needs the Seal of Ascension." },
    lbrs = { "Lower Blackrock Spire", 1583, "Blackrock Spire" },
    brd = { "Blackrock Depths", 1584, "Blackrock Depths" },
    scholo = { "Scholomance", 2057, "Scholomance" },
    living = { "Stratholme, living side", 2017, "Stratholme" },
    undead = { "Stratholme, undead side", 10001, "Stratholme" },
    dme = { "Dire Maul East", 10027, "Dire Maul" },
    dmw = { "Dire Maul West", 10024, "Dire Maul", note = "The doors need a Crescent Key. Players say 300 Lockpicking works too." },
    dmn = { "Dire Maul North", 10022, "Dire Maul", note = "The doors need a Crescent Key. Players say 300 Lockpicking works too." },
    mara = { "Maraudon", 2100, "Maraudon" },
    terrace = { "The Shaper's Terrace", 16667, "The Shaper's Terrace" },
    blackmaw = { "Blackmaw Hold", 16554, "Blackmaw Hold" },
}
Gear.Wings = WINGS
local REAL, REAL_CURRENCY = 226404, 3469 -- the old bag item, and the currency Forever counts them in
local REALS = "Tarnished Undermine Reals"
local TRADER = { map = 1434, x = 28.5, y = 75.9, name = "Pix Xizzix", kind = "npc" }

-- Checked against Forever sources in December 2026 and against QuestieDB. What nobody has confirmed says so.
-- boss and wing: drops there. quest: the last quest, everything before it is followed back. reals: the price at Pix Xizzix.
-- buy: other players can sell it. by and mats: who makes it, and from what. choose: the quest offers more than one reward.
local ALLIANCE, HORDE = "Alliance", "Horde"
local function both(a, h) return { [ALLIANCE] = a, [HORDE] = h } end
local TANNER = "Tribal Leatherworking"
local ITEMS = {
    -- Head
    [226829] = { "Darkmantle Cap", quest = both(84200, 84207), why = "The last quest of a long, costly chain. It also gives the Tunic." },
    [13404] = { "Mask of the Unforgiven", boss = "The Unforgiven", wing = "living", why = "2% hit, 1% crit." },
    [12587] = { "Eye of Rend", boss = "Warchief Rend Blackhand", wing = "ubrs", why = "1.5% crit, 0.5% hit, 15 Strength." },
    [11925] = { "Ghostshroud", boss = "Chest of The Seven", wing = "brd", why = "19 Agility, 10 Strength." },
    -- Neck
    [15411] = { "Mark of Fordring", quest = 5944, choose = true, why = "1% crit, 26 attack power. Bring help for the last fights." },
    [11933] = { "Imperial Jewel", boss = "Emperor Dagran Thaurissan", wing = "brd", why = "32 attack power." },
    [287024] = { "Mark of Captivity", buy = true, why = "15 attack power, 11 Stamina. No dungeon needed." },
    [22150] = { "Beads of Ogre Might", quest = 8949, choose = true, why = "1% hit, 24 attack power. Part of the Darkmantle chain." },
    -- Shoulders
    [226826] = { "Darkmantle Spaulders", quest = both(84184, 84191), why = "Comes with the Footpads and Pants." },
    [12927] = { "Truestrike Shoulders", boss = "Pyroguard Emberseer", wing = "ubrs", why = "1.5% hit, 24 attack power." },
    [13358] = { "Wyrmtongue Shoulders", boss = "Balnazzar", wing = "living", why = "23 Agility." },
    [15058] = { "Stormshroud Shoulders", buy = true, by = "Elemental Leatherworking", why = "1% crit, 1% dodge." },
    [16708] = { "Shadowcraft Spaulders", boss = "Cannon Master Willey", wing = "living", why = "22 Agility. The Darkmantle quests take it." },
    -- Back
    [272414] = { "Howler's Furs", reals = 75, why = "1% hit, 28 attack power." },
    [13340] = { "Cape of the Black Baron", boss = "Baron Rivendare", wing = "undead", why = "15 Agility, 20 attack power." },
    [22269] = { "Shadow Prowler's Cloak", boss = "General Drakkisath", wing = "ubrs", why = "16 Agility." },
    [11626] = { "Blackveil Cape", boss = "High Interrogator Gerstahn", wing = "brd", why = "14 Agility, 6 Strength. An early boss." },
    [12552] = { "Blisterbane Wrap", buy = true, why = "15 Agility. No dungeon needed." },
    [18511] = { "Shifting Cloak", buy = true, by = "Elemental Leatherworking", why = "17 Agility, 1% dodge. Often dear." },
    -- Chest
    [252483] = { "Dawn Armor", buy = true, by = "Leatherworking 300", why = "37 Agility, 1% hit, 1% crit.",
        mats = { { 12810, "Enchanted Leather", 6 }, { 12809, "Guardian Stone", 10 }, { 7080, "Essence of Water", 20 }, { 249429, "Pristine Scale", 10 }, { 15407, "Cured Rugged Hide", 4 }, { 14341, "Rune Thread", 10, seller = "trade vendors" }, { 248825, "Fel Leather", 20 } } },
    [226825] = { "Darkmantle Tunic", quest = both(84200, 84207), why = "31 Agility, 1.5% hit. Comes with the Cap." },
    [13944] = { "Tombstone Breastplate", boss = "Darkmaster Gandling", wing = "scholo", why = "2% crit, 12 Strength." },
    [15056] = { "Stormshroud Armor", buy = true, by = "Elemental Leatherworking", why = "2% crit, 1% dodge." },
    [15085] = { "Wicked Leather Armor", buy = true, by = "Leatherworking 280", why = "25 Agility." },
    -- Wrists
    [226830] = { "Darkmantle Bracers", quest = both(84152, 84159), why = "The first quest of the Darkmantle chain." },
    [18375] = { "Bracers of the Eclipse", boss = "Prince Tortheldrin", wing = "dmw", why = "10 Agility, 24 attack power." },
    [22204] = { "Wristguards of Renown", boss = "Emperor Dagran Thaurissan", wing = "brd", why = "10 Agility, 9 Strength." },
    [16710] = { "Shadowcraft Bracers", buy = true, why = "15 Agility. Usually cheap." },
    [13120] = { "Deepfury Bracers", buy = true, why = "15 Agility, 4 Strength." },
    [12966] = { "Blackmist Armguards", boss = "The Beast", wing = "ubrs", why = "1% hit, 5 Strength." },
    -- Hands
    [15063] = { "Devilsaur Gauntlets", buy = true, by = TANNER, why = "1% crit, 28 attack power.",
        mats = { { 15417, "Devilsaur Leather", 8 }, { 8170, "Rugged Leather", 30 }, { 14341, "Rune Thread", 1, seller = "trade vendors" } } },
    [226828] = { "Darkmantle Grips", quest = both(84168, 84175), why = "22 Agility, 9 Strength. Comes with the Belt." },
    [21278] = { "Stormshroud Gloves", buy = true, by = "Elemental Leatherworking", why = "1% hit, 1% crit." },
    [16712] = { "Shadowcraft Gloves", boss = "Shadow Hunter Vosh'gajin", wing = "lbrs", buy = true, why = "14 Agility, 9 Strength. The Darkmantle quests take it. Rarely for sale." },
    -- Waist
    [272395] = { "Assassin's Waistguard", reals = 100, why = "2% hit, 21 Agility." },
    [226832] = { "Darkmantle Belt", quest = both(84168, 84175), why = "17 Agility, 10 Strength. Fills in for the Cap in the 4-piece bonus." },
    [18505] = { "Mugger's Belt", boss = "Captain Kromcrush", wing = "dmn", why = "1% crit, 15 Stamina." },
    [19044] = { "Might of the Timbermaw", buy = true, by = "Leatherworking", why = "21 Strength, 14 Agility." },
    [16713] = { "Shadowcraft Belt", buy = true, why = "14 Agility, 9 Strength. Usually cheap." },
    -- Legs
    [15062] = { "Devilsaur Leggings", buy = true, by = TANNER, why = "1% crit, 46 attack power.",
        mats = { { 15417, "Devilsaur Leather", 14 }, { 8170, "Rugged Leather", 30 }, { 15407, "Cured Rugged Hide", 1 }, { 14341, "Rune Thread", 1, seller = "trade vendors" } } },
    [226827] = { "Darkmantle Pants", quest = both(84184, 84191), why = "26 Agility, 0.5% hit. Comes with the Spaulders and Footpads." },
    [18736] = { "Plaguehound Leggings", buy = true, why = "30 Agility, 1% hit. Often dear." },
    [12963] = { "Blademaster Leggings", boss = "The Beast", wing = "ubrs", why = "1% hit, 1% crit, 24 attack power." },
    [15057] = { "Stormshroud Pants", buy = true, by = "Elemental Leatherworking", why = "2% crit, 1% dodge." },
    [16709] = { "Shadowcraft Pants", boss = "Baron Rivendare", wing = "undead", why = "25 Agility. The Darkmantle quests take it." },
    -- Feet
    [226831] = { "Darkmantle Footpads", quest = both(84184, 84191), why = "Comes with the Spaulders and Pants." },
    [12553] = { "Swiftwalker Boots", boss = "Princess Moira Bronzebeard", wing = "brd", why = "21 Agility, 5 Strength." },
    [13210] = { "Pads of the Dread Wolf", boss = "Halycon", wing = "lbrs", why = "40 attack power." },
    [16711] = { "Shadowcraft Boots", boss = "Rattlegore", wing = "scholo", why = "21 Agility. The Darkmantle quests take it." },
    [18506] = { "Mongoose Boots", buy = true, by = "Leatherworking 290", why = "23 Agility. Rarely for sale." },
    -- Rings
    [17713] = { "Blackstone Ring", boss = "Princess Theradras", wing = "mara", why = "1% hit, 20 attack power." },
    [272408] = { "Cutthroat's Signet", reals = 75, why = "1% hit, 14 Agility." },
    [13098] = { "Painweaver Band", boss = "General Drakkisath", wing = "ubrs", why = "1% crit, 12 attack power." },
    [18701] = { "Innervating Band", buy = true, why = "15 Agility." },
    [12548] = { "Magni's Will", quest = both(4363, nil), choose = true, why = "1% crit, 7 Strength. Princess Moira has to survive the Emperor's fight." },
    [275831] = { "Highfeather Bangle", quest = 96252, why = "12 Agility. A quest in Mount Hyjal, no dungeon." },
    [11862] = { "White Bone Band", quest = both(nil, 4300), choose = true, why = "24 attack power." },
    -- Trinkets
    [13965] = { "Blackhand's Breadth", quest = both(5102, 4974), choose = true, why = "1% crit, and more crit when used." },
    [22321] = { "Heart of Wyrmthalak", boss = "Overlord Wyrmthalak", wing = "lbrs", why = "A chance on hit for fire damage." },
    [11815] = { "Hand of Justice", boss = "Emperor Dagran Thaurissan", wing = "brd", why = "12 attack power, 1% chance for an extra attack." },
    [280065] = { "Behemoth Bones", boss = "Blackmaw Behemoth", wing = "blackmaw", why = "34 attack power, and a heal when used." },
    [13213] = { "Smolderweb's Eye", boss = "Mother Smolderweb", wing = "lbrs", why = "1% hit." },
    [18465] = { "Royal Seal of Eldre'Thalas", quest = 7498, book = { 18356, "Garona: A Study on Stealth and Treachery" }, why = "1% hit. Hand the book in at the library in Dire Maul North." },
    [276337] = { "Thaelemaches' Talisman", quest = 97010, why = "18 attack power. A quest in Mount Hyjal, no dungeon." },
    [260205] = { "Highborne Research Tablet", quest = both(89053, nil), why = "A chance on hit for arcane damage. Quests in Azshara, no dungeon." },
    -- Main hand
    [22384] = { "Persuader", buy = true, by = "Blacksmithing 300", why = both("Mace, speed 2.80, 1% hit, 1% crit. Train maces first: Buliwyf Stonehand, Ironforge. The smith seems to need Master Hammersmith, so ask before you buy materials.", "Mace, speed 2.80, 1% hit, 1% crit. Train maces first: Ansekhwa, Thunder Bluff. The smith seems to need Master Hammersmith, so ask before you buy materials."),
        mats = { { 12360, "Arcanite Bar", 15 }, { 11371, "Dark Iron Bar", 10 }, { 12808, "Essence of Undeath", 20 }, { 20520, "Dark Rune", 20 }, { 15417, "Devilsaur Leather", 10 }, { 12753, "Skin of Shadow", 2, note = "can't be traded, the smith needs their own" } } },
    [12940] = { "Dal'Rend's Sacred Charge", boss = "Warchief Rend Blackhand", wing = "ubrs", why = "Sword, speed 2.80, 1% crit. Goes with Dal'Rend's Tribal Guardian." },
    [17705] = { "Thrash Blade", quest = both(7065, 7064), choose = true, why = "Sword, speed 2.70, a chance for an extra attack." },
    [2244] = { "Krol Blade", buy = true, why = "Sword, speed 2.80, 1% crit, 7 Strength." },
    [811] = { "Axe of the Deep Woods", buy = true, why = "Axe, speed 2.70, a chance for nature damage. Train one-handed axes first." },
    [13361] = { "Skullforge Reaver", boss = "Baron Rivendare", wing = "undead", why = "Sword, speed 2.50." },
    [12777] = { "Blazing Rapier", buy = true, by = "Blacksmithing", why = "Sword, speed 2.40. The cheap one." },
    -- Off hand
    [871] = { "Flurry Axe", buy = true, why = both("Axe, speed 1.50, a chance for an extra attack. Train one-handed axes first: Buliwyf Stonehand, Ironforge.", "Axe, speed 1.50, a chance for an extra attack. Train one-handed axes first: Hanashi, Orgrimmar.") },
    [15806] = { "Mirah's Song", quest = 5384, wing = "scholo", choose = true, why = "Sword, speed 1.80, 9 Agility, 9 Strength." },
    [12939] = { "Dal'Rend's Tribal Guardian", boss = "Warchief Rend Blackhand", wing = "ubrs", why = "Sword, speed 1.80. Goes with Dal'Rend's Sacred Charge." },
    [18737] = { "Bone Slicing Hatchet", boss = "Maleki the Pallid", wing = "undead", why = "Axe, speed 1.70, 13 Agility. Train one-handed axes first." },
    [280012] = { "Talon of Tor'Rel", boss = "Tor'Rel", wing = "terrace", why = "Sword, speed 1.80, 16 attack power." },
    [18347] = { "Well Balanced Axe", boss = "Illyanna Ravenoak", wing = "dmw", why = "Axe, speed 1.90, 11 Agility. Train one-handed axes first." },
    [15814] = { "Hameya's Slayer", quest = 6024, why = "Sword, speed 2.00. One quest in Eastern Plaguelands, better with a friend." },
    -- Ranged
    [18323] = { "Satyr's Bow", boss = "Zevrim Thornhoof", wing = "dme", why = both("1% hit. Train bows first: Ilyenia Moonfire, Darnassus.", "1% hit. Train bows first: Hanashi, Orgrimmar.") },
    [12651] = { "Blackcrow", boss = "Shadow Hunter Vosh'gajin", wing = "lbrs", why = "Crossbow, 0.9% hit. Train crossbows first." },
    [12653] = { "Riphook", boss = "Shadow Hunter Vosh'gajin", wing = "lbrs", why = "Bow, 22 attack power. Train bows first." },
    [2100] = { "Precisely Calibrated Boomstick", buy = true, why = "Gun, 7 Agility, 0.5% crit. Train guns first." },
    [16992] = { "Smokey's Explosive Launcher", quest = 6041, choose = true, why = "Gun, no useful stats. Fills the slot without a dungeon. Train guns first." },
}
-- Set pieces the Darkmantle quests take, and the quest that does.
local TAKES = {
    [16710] = { "Shadowcraft Bracers", buy = true, quest = both(84152, 84159) },
    [16713] = { "Shadowcraft Belt", buy = true, quest = both(84168, 84175) },
    [16712] = { "Shadowcraft Gloves", buy = true, quest = both(84168, 84175), boss = "Shadow Hunter Vosh'gajin", wing = "lbrs" },
    [16711] = { "Shadowcraft Boots", quest = both(84184, 84191), boss = "Rattlegore", wing = "scholo" },
    [16709] = { "Shadowcraft Pants", quest = both(84184, 84191), boss = "Baron Rivendare", wing = "undead" },
    [16708] = { "Shadowcraft Spaulders", quest = both(84184, 84191), boss = "Cannon Master Willey", wing = "living" },
    [16707] = { "Shadowcraft Cap", quest = both(84200, 84207), boss = "Darkmaster Gandling", wing = "scholo" },
    [16721] = { "Shadowcraft Tunic", quest = both(84200, 84207), boss = "General Drakkisath", wing = "ubrs" },
}
local TAKEN = {}
for id, item in pairs(TAKES) do TAKEN[item[1]] = id end
-- The part of Blackrock Spire a quest is about. QuestieDB only knows the whole mountain.
-- The library in Dire Maul and the ghosts it sends people to are in different wings.
local NOTES = { [8945] = "Reach Baron Rivendare within 45 minutes of opening the gate." }
local PART = { [5089] = "lbrs", [4903] = "lbrs", [5102] = "ubrs", [4974] = "ubrs", [8949] = "lbrs", [8950] = "dmw", [8990] = "dme", [8995] = "ubrs" }
local OFFER = { [5089] = "lbrs", [8949] = "dmn", [8950] = "dmn", [9015] = "dmn", [8996] = "ubrs" }
local RINGS = { 13098, 18701, 12548, 275831, 11862 }
local TRINKETS = { 11815, 280065, 13213, 18465, 276337, 260205 }
local function with(slot, more) for _, id in ipairs(more) do slot[#slot + 1] = id end return slot end
-- The first piece of each slot is the listed one.
local GUIDES = { { key = "roguehemo", name = "Rogue pre-BiS (Hemorrhage)", class = "ROGUE", level = 58,
    goal = "Gear for level 60 before raids, slot by slot. Swap any piece you can't get or don't want to pay for.",
    note = "Darkmantle takes a while. After quest 17 of 29 you can wear 4 pieces with the Darkmantle Belt; the Cap comes last. The chain also needs Honored with the Argent Dawn from quest 19, and about 500 to 700 gold with materials.",
    slots = {
        { key = "head", name = "Head", 226829, 13404, 12587, 11925 },
        { key = "neck", name = "Neck", 15411, 11933, 287024, 22150 },
        { key = "shoulders", name = "Shoulders", 226826, 12927, 13358, 15058, 16708 },
        { key = "back", name = "Back", 272414, 13340, 22269, 11626, 12552, 18511 },
        { key = "chest", name = "Chest", 252483, 226825, 13944, 15056, 15085 },
        { key = "wrists", name = "Wrists", 226830, 18375, 22204, 16710, 13120, 12966 },
        { key = "hands", name = "Hands", 15063, 226828, 21278, 16712 },
        { key = "waist", name = "Waist", 272395, 226832, 18505, 19044, 16713 },
        { key = "legs", name = "Legs", 15062, 226827, 12963, 15057, 18736, 16709 },
        { key = "feet", name = "Feet", 226831, 12553, 13210, 16711, 18506 },
        with({ key = "ring1", name = "Ring 1", twin = "ring2", 17713 }, RINGS),
        with({ key = "ring2", name = "Ring 2", twin = "ring1", 272408 }, RINGS),
        with({ key = "trinket1", name = "Trinket 1", twin = "trinket2", 13965 }, TRINKETS),
        with({ key = "trinket2", name = "Trinket 2", twin = "trinket1", 22321 }, TRINKETS),
        { key = "main", name = "Main hand", 22384, 12940, 17705, 2244, 811, 13361, 12777 },
        { key = "off", name = "Off hand", 871, 15806, 12939, 18737, 280012, 18347, 15814 },
        { key = "ranged", name = "Ranged", 18323, 12651, 12653, 2100, 16992 },
    },
    sets = {
        { name = "Darkmantle", need = 4, gives = "melee attacks can restore 20 energy", pieces = { 226825, 226826, 226827, 226828, 226829, 226830, 226831, 226832 } },
        { name = "Devilsaur", need = 2, gives = "2% hit", pieces = { 15062, 15063 } },
        { name = "Dal'Rend's Arms", need = 2, gives = "50 attack power", pieces = { 12939, 12940 } },
    },
} }

------------------------------------------------------------------------------------ the choices

local function store()
    local saved = G.char.gear
    if type(saved) ~= "table" then saved = {} G.char.gear = saved end
    for _, key in ipairs({ "picks", "mine", "later" }) do if type(saved[key]) ~= "table" then saved[key] = {} end end
    return saved
end
local function changed(why) Gear.version = Gear.version + 1 G.Engine.Rethink(why or "gear") end

function Gear.Guide()
    if Data.status ~= "ready" or not State.class then return end
    for _, guide in ipairs(GUIDES) do if guide.class == State.class then return guide end end
end
function Gear.On() return G.char ~= nil and type(G.char.gear) == "table" and G.char.gear.on == true and Gear.Guide() or nil end

local function mine(value) if type(value) == "table" then return value[State.faction] end return value end
function Gear.Item(id) return ITEMS[id] end
function Gear.Why(id) return mine(ITEMS[id].why) end
-- Whether this side can get it at all.
local function open(id)
    local item = ITEMS[id]
    if not item or item.side and item.side ~= State.faction then return false end
    return not item.quest or mine(item.quest) ~= nil and Data.Record(mine(item.quest)) ~= nil
end

-- The pieces for a slot, the listed one first. Something worn in the other ring or trinket slot isn't offered twice.
function Gear.Options(slot)
    local out, taken = {}, nil
    for _, other in ipairs(Gear.Guide().slots) do if slot.twin == other.key then taken = Gear.Pick(other, true) end end
    for _, id in ipairs(slot) do if open(id) and id ~= taken then out[#out + 1] = id end end
    return out
end
-- The chosen piece, or nil for a slot the player leaves alone.
function Gear.Pick(slot)
    local pick = store().picks[slot.key]
    if pick == 0 then return end
    if pick then for _, id in ipairs(slot) do if id == pick and open(id) then return id end end end
    for _, id in ipairs(slot) do if open(id) then return id end end
end
function Gear.Choose(slot, id)
    local saved = store()
    saved.picks[slot.key] = id
    if saved.focus == slot.key and id == 0 then saved.focus = nil end
    changed()
end
function Gear.Reset() store().picks = {} store().focus = nil changed() end
-- Go for this slot first. The same again: back to the best order.
function Gear.Focus(slot) local saved = store() saved.focus = saved.focus ~= slot.key and slot.key or nil changed() end
function Gear.Focused() return store().focus end

local function count(id)
    local n = API.Call("C_Item.GetItemCount", id, true) -- worn, in the bags or in the bank
    return type(n) == "number" and not (issecretvalue and issecretvalue(n)) and n or 0
end
local function purse()
    local info = API.Call("C_CurrencyInfo.GetCurrencyInfo", REAL_CURRENCY)
    local n = type(info) == "table" and info.quantity
    return count(REAL) + (type(n) == "number" and not (issecretvalue and issecretvalue(n)) and n or 0)
end
Gear.Reals = purse
-- Saved with the character, like the worn gear. No answer from the game leaves the last number alone.
function Gear.SaveReals()
    local info = API.Call("C_CurrencyInfo.GetCurrencyInfo", REAL_CURRENCY)
    local n = type(info) == "table" and info.quantity
    if not G.char or type(n) ~= "number" or (issecretvalue and issecretvalue(n)) then return end
    G.char.reals = { count = purse(), at = time() }
end
function Gear.Has(id) return store().mine[id] == true or count(id) > 0 end
function Gear.Marked(id) return store().mine[id] == true end
function Gear.Mark(id) local saved = store() saved.mine[id] = not saved.mine[id] or nil changed() end

---------------------------------------------------------------------------------- where it stands

local traced = {}
function Gear.Forget() traced = {} end
local function chain(id)
    local last = mine(ITEMS[id].quest)
    if not last then return end
    if traced[last] == nil then traced[last] = Journeys.Trace(last) or false end
    return traced[last] or nil
end
Gear.Chain = chain

function Gear.Status()
    local out, have, total = {}, 0, 0
    for _, slot in ipairs(Gear.Guide().slots) do
        local id = Gear.Pick(slot)
        local has = id ~= nil and Gear.Has(id)
        if id then total = total + 1 if has then have = have + 1 end end
        out[#out + 1] = { slot = slot, id = id, has = has }
    end
    return out, have, total
end

-- Where a piece comes from, in a few words.
function Gear.How(id, plain)
    local item, parts = ITEMS[id], {}
    if item.quest then
        local steps = chain(id)
        local quest = Data.Record(mine(item.quest))
        local done, now = 0, {}
        if steps then done, now = Journeys.Status(steps) end
        if steps and done == steps.total and not Gear.Has(id) and not plain then return "Quest finished, but the piece isn't in your bags or bank. Pick another one." end
        parts[1] = ("Quest: %s"):format(quest.name) .. (steps and steps.total > 1 and (done > 0 and (", %d of %d done"):format(done, steps.total) or (", the last of %d"):format(steps.total)) or "")
        local first = now[1]
        if first and not plain and (G.char.skipped["accept:" .. first.id] or G.char.unavailable[first.id]) then parts[1] = parts[1] .. ". You skipped it; press Start to bring it back" end
    end
    if item.boss then parts[#parts + 1] = item.boss .. ", " .. WINGS[item.wing][1] end
    if item.reals then parts[#parts + 1] = ("%d %s, Pix Xizzix in Booty Bay"):format(item.reals, REALS) end
    if item.buy then parts[#parts + 1] = "Auction house" .. (item.by and ", or made with " .. item.by or "") end
    return table.concat(parts, ". ") .. "."
end

-- How many pieces of each set the choices make.
function Gear.Sets()
    local out = {}
    for _, set in ipairs(Gear.Guide().sets) do
        local n = 0
        for _, slot in ipairs(Gear.Guide().slots) do
            local id = Gear.Pick(slot)
            for _, piece in ipairs(set.pieces) do if piece == id then n = n + 1 end end
        end
        if n > 0 then out[#out + 1] = { name = set.name, have = n, need = set.need, gives = set.gives } end
    end
    return out
end

-- The pieces still to get: the one gone for first, or all of them.
local function wanted()
    local all, saved = Gear.Status(), store()
    local out = {}
    for _, one in ipairs(all) do if one.id and not one.has then
        if one.slot.key == saved.focus then return { one } end
        out[#out + 1] = one
    end end
    saved.focus = nil
    return out
end

local function has(ids, id) for _, one in ipairs(ids) do if one == id then return true end end return false end
-- Set pieces a quest chain will ask for, each once: { id, item, for = the piece it leads to }.
local function takes(list)
    local out, seen = {}, {}
    for _, one in ipairs(list) do
        local steps = chain(one.id)
        for _, step in ipairs(steps and steps.steps or {}) do
            for id, item in pairs(TAKES) do
                if not seen[id] and has(step.ids, mine(item.quest)) then
                    seen[id] = true
                    if not Journeys.Passed(steps, step) and not Gear.Has(id) then out[#out + 1] = { id = id, item = item, to = one.id } end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- Quests that lead to a piece the player still wants.
local asked = {}
function Gear.Wants(id)
    if not Gear.On() then return false end
    if asked.version ~= Gear.version or GetTime() - asked.at > 5 then
        asked = { version = Gear.version, at = GetTime(), ids = {} }
        for _, one in ipairs(wanted()) do
            local steps = chain(one.id)
            for _, step in ipairs(steps and steps.steps or {}) do for _, quest in ipairs(step.ids) do asked.ids[quest] = asked.ids[quest] or one.id end end
        end
    end
    return asked.ids[id] or false
end
function Gear.Tag(id, short)
    local piece = id and Gear.Wants(id)
    if not piece then return end
    return short and Gear.Guide().name or "For " .. ITEMS[piece][1]
end

------------------------------------------------------------------------------------ doing it

function Gear.Start()
    local saved = store()
    saved.on, saved.later = true, {}
    -- What was skipped or not offered before gets another chance.
    for _, one in ipairs((Gear.Status())) do
        local steps = one.id and not one.has and chain(one.id)
        for _, now in ipairs(steps and select(2, Journeys.Status(steps)) or {}) do
            G.char.unavailable[now.id] = nil
            for _, kind in ipairs({ "accept", "objective", "turnin" }) do G.char.skipped[kind .. ":" .. now.id] = nil end
        end
    end
    G.char.spot, G.char.journey, G.char.dungeon, G.char.following, G.char.hunt = nil, nil, nil, nil, nil
    G.Engine.suggestion = nil
    changed("gear list")
end
function Gear.Stop() store().on = false changed("gear list paused") end
function Gear.Later(wing) store().later[wing] = true changed("another dungeon") end

local function group(groups, wing, line)
    local one = groups[wing]
    if not one then
        local known = WINGS[wing]
        local door = known and Data.Door(known[2]) or {}
        one = { wing = wing, name = known and known[1] or wing, base = known and known[3] or wing, note = known and known.note, map = door.map, x = door.x, y = door.y, lines = {} }
        groups[wing] = one
    end
    if line then one.lines[#one.lines + 1] = line end
    return one
end

function Gear.Step()
    local guide = Gear.On()
    if not guide then return end
    local list, saved = wanted(), store()
    if #list == 0 then
        saved.on = false
        if select(3, Gear.Status()) == 0 then G.Print(guide.name .. ": every slot is left out. Pick a piece first.") return end
        G.Print(guide.name .. ": you have every piece you picked.")
        return
    end
    local groups, best, bestCost, quests, reals, buy, nowhere, full = {}, nil, nil, {}, nil, {}, {}, false
    local current = G.Engine.step
    local sticky = current and not G.Engine.rethink and current.key
    local function offer(action, cost)
        cost = cost + Selector.TravelCost(action.place)
        if action.key == sticky then cost = cost - 500 end
        if not best or cost < bestCost then best, bestCost = action, cost end
    end
    local inside = {} -- quest work that belongs to a dungeon
    for _, one in ipairs(list) do
        local item, steps = ITEMS[one.id], chain(one.id)
        for _, action in ipairs(steps and Journeys.Actions(steps) or {}) do
            if action.type == "accept" and G.Engine.logFull then full = true
            elseif not quests[action.quest] then
                quests[action.quest] = true
                if action.type == "turnin" and action.quest == mine(item.quest) and item.choose then action.note = ("Choose %s as your reward."):format(item[1]) end
                local piece = action.type == "objective" and action.target and TAKEN[action.target.name]
                if piece then
                    -- A set piece: the ones a boss drops are gone for below, the others are cheap at the auction house.
                    if count(piece) > 0 then
                        offer({ type = "gear", key = "gear:fetch:" .. piece, title = "Put " .. TAKES[piece][1] .. " in your bags", lines = {}, place = {}, journey = true, fetch = action.questName }, 500)
                    elseif TAKES[piece].buy and not TAKES[piece].boss and not saved.later["buy:" .. piece] then
                        offer({ type = "gear", key = "gear:buy:" .. piece, buy = true, title = "Buy " .. TAKES[piece][1], lines = {}, place = {}, journey = true, later = "buy:" .. piece, need = "“" .. action.questName .. "” asks for it." }, 2000)
                    end
                elseif item.book and action.type == "accept" then
                    if count(item.book[1]) == 0 then buy[#buy + 1] = item.book[2]
                    else offer({ type = "gear", key = "gear:book", title = "Right-click " .. item.book[2], book = true, lines = {}, place = {}, journey = true }, 500) end
                elseif action.place.dungeon and action.type ~= "turnin" then inside[#inside + 1] = { action = action, wing = action.type == "accept" and OFFER[action.quest] or action.type ~= "accept" and PART[action.quest] or action.quest == mine(item.quest) and item.wing }
                elseif not action.place.map and action.type ~= "turnin" then nowhere[#nowhere + 1] = action
                else offer(action, action.order * 1000) end
            end
        end
        if item.boss then group(groups, item.wing, { text = item[1], from = item.boss }) end
        if item.buy then buy[#buy + 1] = item[1] end
        if item.reals then
            local short = item.reals - purse()
            if short <= 0 and State.level >= 60 then
                offer({ type = "gear", key = "gear:trader", title = "Buy " .. item[1], shop = true, cost = item.reals, place = TRADER, lines = {}, journey = true }, 1500)
            else reals = math.min(reals or 999, short) end
        end
    end
    for _, one in ipairs(takes(list)) do
        if one.item.boss then group(groups, one.item.wing, { text = one.item[1], from = one.item.boss, note = "Keep it for " .. ITEMS[one.to][1] .. "." .. (one.item.buy and " Players can sell it too." or "") })
        else buy[#buy + 1] = one.item[1] end
    end
    for _, one in ipairs(inside) do
        local wing, base = one.wing, one.action.place.dungeon
        -- A dungeon with one part has a name of its own here; for the others the whole place is named.
        for key, known in pairs(WINGS) do if not wing and known[1] == base then wing = key end end
        local to = group(groups, wing or base)
        if not wing then to.map, to.x, to.y = one.action.place.map, one.action.place.x, one.action.place.y end
        to.lines[#to.lines + 1] = { text = one.action.questName, quest = one.action.quest, accept = one.action.type == "accept", note = NOTES[one.action.quest] }
    end
    -- Stratholme is one dungeon with two doors: one trip.
    local parts = {}
    for key, one in pairs(groups) do if WINGS[key] and one.base == "Stratholme" then parts[#parts + 1] = key end end
    table.sort(parts)
    for _, key in ipairs(parts) do
        local one = groups[key]
        groups[key] = nil
        local all = groups[one.base]
        if not all then all = { wing = one.base, name = one.name, base = one.base, map = one.map, x = one.x, y = one.y, lines = {} } groups[one.base] = all
        else all.name = one.base end
        for _, line in ipairs(one.lines) do line.part = one.name all.lines[#all.lines + 1] = line end
    end
    local function lead(one, here)
        return { type = "gear", key = "gear:" .. one.wing, wing = one.wing, title = here and "While you're in here" or "Go to " .. one.name, inside = here, lines = one.lines, warn = not here and one.note, journey = true,
            place = { map = one.map, x = one.x, y = one.y, name = one.name, dungeon = one.base } }
    end
    -- In a dungeon only that dungeon counts, all its parts together.
    if State.inDungeon then
        local name, found = API.Call("GetInstanceInfo"), nil
        for key, one in pairs(groups) do
            if type(name) == "string" and (name:find(one.base, 1, true) or one.base:find(name, 1, true)) then
                found = found or lead({ wing = one.base, name = one.base, base = one.base, map = one.map, x = one.x, y = one.y, lines = {} }, true)
                for _, line in ipairs(one.lines) do found.lines[#found.lines + 1] = line end
            end
        end
        if found then
            table.sort(found.lines, function(a, b) return a.text < b.text end)
            return found
        end
    end
    if best then return best end
    local tidy = full and G.Engine.Tidy()
    if tidy then return tidy end
    -- The dungeon with the most for this player. One put off comes after the others.
    local function pick()
        local top, topScore
        for _, one in pairs(groups) do
            local score = #one.lines * 10 + (sticky == "gear:" .. one.wing and 5 or 0)
            if not saved.later[one.wing] and (not top or score > topScore or score == topScore and one.name < top.name) then top, topScore = one, score end
        end
        return top
    end
    local top = pick()
    if not top and next(groups) then saved.later = {} top = pick() end
    if top then return lead(top) end
    if nowhere[1] then best = nowhere[1] return best end
    if reals then
        return { type = "gear", key = "gear:reals", reals = true, title = State.level < 60 and "Reach level 60" or ("Earn %d more Reals"):format(reals), place = {}, lines = {}, journey = true }
    end
    if #buy > 0 then
        for i, name in ipairs(buy) do buy[i] = { text = name } end
        return { type = "gear", key = "gear:buy", buy = true, title = "Buy the rest at the auction house", place = {}, lines = buy, journey = true }
    end
    -- What is left can't be had right now, for example a quest that isn't open yet.
    return { type = "gear", key = "gear:wait", title = "Nothing to get right now", place = {}, lines = {}, journey = true }
end

-- Something came in or went out: a new piece is ticked off, and the window follows.
local before
function Gear.Bags()
    if not Gear.On() then before = nil return end
    local now, sign = {}, { purse() }
    for _, one in ipairs((Gear.Status())) do if one.id then now[one.id] = one.has sign[#sign + 1] = one.has and 1 or 0 end end
    for id in pairs(TAKES) do sign[#sign + 1] = count(id) end
    now.sign = table.concat(sign, ",")
    if before and before.sign ~= now.sign then
        for id, has in pairs(now) do if has == true and before[id] == false then G.Print("Got it: " .. ITEMS[id][1] .. ".") end end
        Gear.version = Gear.version + 1
        G.Fire("REFRESH", "gear changed")
        G.Panels.GearChanged()
    end
    before = now
end

-------------------------------------------------------------------------------- the shopping list

-- pieces: ready to wear, or what a crafter needs for them. entry: how the list describes a quest.
function Gear.Shopping(entry, use, have)
    local pieces, made, quests = { name = "Ready to wear", items = {}, missing = 0 }, {}, {}
    local function piece(id, name)
        pieces.items[#pieces.items + 1] = { id = id, name = name, need = 1, have = 0, done = false }
        pieces.missing = pieces.missing + 1
    end
    local list = wanted()
    for _, one in ipairs(list) do
        local item = ITEMS[one.id]
        if item.buy then piece(one.id, item[1]) end
        if item.book and count(item.book[1]) == 0 and Journeys.Status(chain(one.id)) == 0 and not Tracker.log[mine(item.quest)] then piece(item.book[1], item.book[2]) end
        if item.buy and item.mats then
            -- Instead of the finished piece, so it doesn't use up what the quests need.
            local part = { name = ("%s (%s)"):format(item[1], item.by), items = {}, missing = 0 }
            for _, mat in ipairs(item.mats) do
                local got = math.min(count(mat[1]), mat[3])
                part.items[#part.items + 1] = { id = mat[1], name = mat[2], need = mat[3], have = got, done = got >= mat[3], seller = mat.seller, note = mat.note }
            end
            made[#made + 1] = part
        end
    end
    for _, one in ipairs(takes(list)) do if one.item.buy then piece(one.id, one.item[1]) end end
    local seen = {}
    for _, one in ipairs(list) do
        local steps = chain(one.id)
        for _, id in ipairs(steps and Journeys.Left(steps) or {}) do
            if not seen[id] then
                seen[id] = true
                local part = entry(id, have)
                -- Set pieces are on the list above already.
                for i = part and #part.items or 0, 1, -1 do if TAKES[part.items[i].id] then if not part.items[i].done then part.missing = part.missing - 1 end table.remove(part.items, i) end end
                if part and part.missing > 0 and #part.items > 0 then quests[#quests + 1] = use(part) end
            end
        end
    end
    return pieces, made, quests
end

-- For GuidedAI: what is still missing, by the place it comes from, so "what do I need in Scholomance" is one look.
-- The second line is what else dungeons have for a slot that is still open: those the question names, or all of them.
local CALLED = { ubrs = { "ubrs", "upper", "spire", "brs" }, lbrs = { "lbrs", "lower", "spire", "brs" }, brd = { "brd", "depths" }, scholo = { "schol" }, living = { "strat" }, undead = { "strat" },
    dme = { "dme", "dm", "dire" }, dmw = { "dmw", "dm", "dire" }, dmn = { "dmn", "dm", "dire" }, mara = { "mara" }, terrace = { "terrace", "shaper" }, blackmaw = { "blackmaw" } }
local function named(question)
    local out
    for wing, words in pairs(CALLED) do
        for i, word in ipairs(words) do
            -- "upper spire" is one half of it. Only "spire" is both.
            local other = wing == "ubrs" and question:find("%f[%w]lower") or wing == "lbrs" and question:find("%f[%w]upper")
            if question:find("%f[%w]" .. word .. (#word < 4 and "%f[%W]" or "")) and not (i > 2 and other) then out = out or {} out[wing] = true end
        end
    end
    return out
end
function Gear.Facts(question)
    local only = named((question or ""):lower())
    local guide = Gear.Guide()
    if not guide then return end
    local list, have, total = Gear.Status()
    local places, at, owned, out = {}, {}, {}, {}
    local function add(sort, place, text)
        if not at[place] then at[place] = { sort = sort, place = place } places[#places + 1] = at[place] end
        table.insert(at[place], text)
    end
    for _, one in ipairs(list) do
        local slot, item = one.slot.name:lower(), one.id and ITEMS[one.id]
        if not item then out[#out + 1] = slot
        elseif one.has then owned[#owned + 1] = ("%s (%s)"):format(item[1], slot)
        elseif item.wing then add(1, WINGS[item.wing][1], ("%s (%s) from %s"):format(item[1], slot, item.boss))
        elseif item.quest then add(2, Gear.How(one.id):gsub("%.$", ""), ("%s (%s)"):format(item[1], slot))
        elseif item.reals then add(3, ("Pix Xizzix in Booty Bay, for %s (you have %d)"):format(REALS, purse()), ("%s (%s) %d"):format(item[1], slot, item.reals))
        else add(4, "Auction house", ("%s (%s)%s"):format(item[1], slot, item.by and " or made with " .. item.by or "")) end
    end
    table.sort(places, function(a, b) if a.sort ~= b.sort then return a.sort < b.sort end return a.place < b.place end)
    for i, place in ipairs(places) do places[i] = place.place .. ": " .. table.concat(place, ", ") end
    local text = ("Gear list: %s, %s, %d of %d pieces. "):format(guide.name, Gear.On() and "being followed" or "not being followed", have, total)
        .. (#places > 0 and "Missing, by source: " .. table.concat(places, "; ") .. ". " or "Nothing is missing. ")
        .. (#owned > 0 and "Has: " .. table.concat(owned, ", ") .. ". " or "") .. (#out > 0 and "Slots left out: " .. table.concat(out, ", ") .. "." or "")
    local others, seen = {}, {}
    for _, one in ipairs(list) do
        if one.id and not one.has then
            for _, id in ipairs(Gear.Options(one.slot)) do
                local item = ITEMS[id]
                if id ~= one.id and item.wing and (not only or only[item.wing]) and not seen[id] and not Gear.Has(id) then
                    seen[id] = true
                    local place = WINGS[item.wing][1]
                    if not others[place] then others[place] = {} others[#others + 1] = place end
                    table.insert(others[place], ("%s (%s)"):format(item[1], one.slot.name:lower():gsub(" %d$", "")))
                end
            end
        end
    end
    table.sort(others)
    for i, place in ipairs(others) do others[i] = place .. ": " .. table.concat(others[place], ", ") end
    return (text:gsub("%s+$", "")), others[1] and "Second choices for the missing slots" .. (only and ", in the places asked about: " or ": ") .. table.concat(others, "; ") or nil
end
