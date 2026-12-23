-- Rares.lua
-- Xal's Beastmaster - the rare and unique tames, each with where it is and what it teaches.
--
-- This is our own list. An entry holds the place on the map (map = the zone's map ID, x and y as
-- the numbers the world map shows, 0-100) and every skill the beast teaches when tamed. A rare is not a
-- normal member of its family, so its skills are listed one by one, never guessed from the family.
-- Skills, levels and speeds are from wow-petopia.com/forever (Forever beta data) and the places from the
-- spawn points on Wowhead Forever: confirm in game. A beast that wanders has spots = how many spawn points
-- were listed, and x/y are the middle of them.
--
-- Add an entry here to add a rare. Nothing else needs to change.

local addonName, addonTable = ...
local Rares = addonTable.Rares

Rares.LIST = {
    { name = "Ressan the Needler", family = "Bat", level = "12", zone = "Tirisfal Glades", npc = 10357, speed = 2.0, map = 1420, x = 53.6, y = 61.7, spots = 10, note = "Retains name after taming.", skills = { { "Sonic Blast", 1 } } },
    { name = "Blind Hunter", family = "Bat", level = "32", zone = "Razorfen Kraul (Dungeon)", npc = 4425, speed = 2.0, skills = { { "Cower", 3 }, { "Dive", 1 } } },
    { name = "Big Samras", family = "Bear", level = "27", zone = "Hillsbrad Foothills", npc = 14280, speed = 2.0, map = 1424, x = 80.4, y = 37.8, spots = 12, note = "Retains name after taming.", skills = {  } },
    { name = "Ursol'lok", family = "Bear", level = "31", zone = "Ashenvale", npc = 12037, speed = 2.0, map = 1440, x = 84.7, y = 56.5, spots = 28, skills = {  } },
    { name = "Old Grizzlegut", family = "Bear", level = "43", zone = "Feralas", npc = 5352, speed = 2.0, map = 1444, x = 64.7, y = 51.9, spots = 32, skills = { { "Claw", 6 } } },
    { name = "Matriarch Bristlefur", family = "Bear", level = "10", zone = "Elwynn Forest", npc = 276189, speed = 2.5, map = 1429, x = 60.2, y = 78.6, spots = 9, note = "Wanders roughly north-west of Jerod's Landing.", skills = { { "Claw", 2 } } },
    { name = "Old Vicejaw", family = "Bear", level = "14", zone = "Silverpine Forest", npc = 12432, speed = 2.0, map = 1421, x = 53.8, y = 59.3, spots = 15, skills = {  } },
    { name = "Mongress", family = "Bear", level = "50", zone = "Felwood", npc = 14344, speed = 2.0, map = 1448, x = 44.0, y = 79.9, spots = 15, skills = { { "Claw", 7 } } },
    { name = "Bjarn", family = "Bear", level = "12", zone = "The Tundrid Hills, Dun Morogh", npc = 1130, speed = 2.0, map = 1426, x = 59.1, y = 58.7, spots = 12, skills = { { "Claw", 2 } } },
    { name = "Grunter", family = "Boar", level = "50", zone = "Blasted Lands", npc = 8303, speed = 2.0, map = 1419, x = 57.8, y = 28.3, spots = 37, skills = { { "Charge", 5 }, { "Dash", 3 } } },
    { name = "Spiteflayer", family = "Carrion Bird", level = "52", zone = "Blasted Lands", npc = 8299, speed = 1.2, map = 1419, x = 59.5, y = 40.0, spots = 57, skills = { { "Dive", 3 } } },
    { name = "Vultros", family = "Carrion Bird", level = "26", zone = "Westfall", npc = 462, speed = 2.0, map = 1436, x = 52.1, y = 25.4, spots = 3, skills = {  } },
    { name = "Lord Condar", family = "Carrion Bird", level = "15-16", zone = "Loch Modan", npc = 14268, speed = 2.0, map = 1432, x = 71.7, y = 72.7, spots = 15, skills = {  } },
    { name = "Greater Firebird", family = "Carrion Bird", level = "46", zone = "Tanaris", npc = 8207, speed = 2.0, map = 1446, x = 46.8, y = 36.9, spots = 54, skills = { { "Dive", 2 } } },
    { name = "Zaricotl", family = "Carrion Bird", level = "55", zone = "Badlands", npc = 2931, speed = 2.0, map = 1418, x = 44.7, y = 61.8, spots = 23, skills = { { "Demoralizing Screech", 4 }, { "Dive", 3 } } },
    { name = "Zopilote", family = "Carrion Bird", level = "43", zone = "Tanaris", npc = 222243, speed = 2.0, map = 1446, x = 48.5, y = 33.6, spots = 6, note = "Can appear in an area not far south of Gadetzan - from the south-west (around 43,33) to the south-east (around 56,40).", skills = { { "Demoralizing Screech", 2 }, { "Dive", 2 } } },
    { name = "Fernfeather", family = "Tallstrider", level = "10", zone = "Zephras Isle", npc = 256492, speed = 1.3, map = 2521, x = 51.2, y = 82.4, spots = 10, skills = {  } },
    { name = "Kackle", family = "Crocolisk", level = "15-16", zone = "The Loch, Loch Modan", npc = 210107, speed = 2.0, map = 1432, x = 54.3, y = 55.3, spots = 31, note = "Found in the water towards the southern end of the Loch, around 53,55.", skills = {  } },
    { name = "Sewer Beast", family = "Crocolisk", level = "50", zone = "Stormwind City", npc = 3581, speed = 2.0, map = 1453, x = 60.8, y = 67.6, spots = 50, skills = { { "Bite", 7 } } },
    { name = "Ripscale", family = "Crocolisk", level = "39", zone = "Dustwallow Marsh", npc = 14233, speed = 2.0, map = 1445, x = 44.7, y = 53.9, spots = 40, skills = { { "Bite", 6 } } },
    { name = "Large Loch Crocolisk", family = "Crocolisk", level = "22", zone = "Loch Modan", npc = 2476, speed = 2.0, map = 1432, x = 58.6, y = 31.5, spots = 7, skills = { { "Bite", 3 } } },
    { name = "Old Rusthowl", family = "Wolf", level = "57-58", zone = "Mount Hyjal", npc = 263935, speed = 1.3, map = 2482, x = 53.7, y = 68.3, spots = 9, note = "Retains name after taming. Found in an alcove above (north-east of) Felblood Scar. You can reach Old Rusthowl by jumping down (with some kind of slow fall) from the Shrine of Aviana area above.", skills = { { "Bite", 8 }, { "Furious Howl", 4 } } },
    { name = "Deathmaw", family = "Wolf", level = "53", zone = "Burning Steppes", npc = 10077, speed = 1.2, map = 1428, x = 81.1, y = 43.4, spots = 62, skills = {  } },
    { name = "Old Cliff Jumper", family = "Wolf", level = "42", zone = "The Hinterlands", npc = 8211, speed = 2.0, map = 1425, x = 19.6, y = 52.0, spots = 36, skills = { { "Bite", 6 }, { "Dash", 2 } } },
    { name = "Timber", family = "Wolf", level = "10", zone = "Iceflow Lake, Dun Morogh", npc = 1132, speed = 2.0, map = 1426, x = 34.5, y = 42.1, spots = 11, skills = { { "Bite", 2 } } },
    { name = "Lupos", family = "Wolf", level = "23", zone = "Duskwood", npc = 521, speed = 2.0, map = 1431, x = 24.8, y = 27.8, spots = 5, note = "Lupos was once everyone's favorite wolf because he inflicted shadow damage instead of physical damage with his attacks. Alas, this is no longer the case.", skills = { { "Bite", 3 } } },
    { name = "Death Howl", family = "Wolf", level = "49", zone = "Felwood", npc = 14339, speed = 2.0, map = 1448, x = 51.6, y = 81.8, spots = 19, skills = { { "Bite", 6 }, { "Furious Howl", 3 } } },
    { name = "Gorefang", family = "Wolf", level = "13", zone = "Dun Morogh", npc = 12431, speed = 2.0, map = 1421, x = 50.4, y = 18.6, spots = 20, skills = {  } },
    { name = "Barnabus", family = "Wolf", level = "38", zone = "Badlands", npc = 2753, speed = 2.0, map = 1418, x = 49.1, y = 67.2, spots = 101, skills = { { "Bite", 5 } } },
    { name = "Slydris", family = "Fox", level = "10", zone = "Zephras Isle", npc = 255887, speed = 1.5, map = 2521, x = 50.7, y = 51.4, spots = 9, skills = {  } },
    { name = "Kurmokk", family = "Gorilla", level = "42", zone = "Stranglethorn Vale", npc = 14491, speed = 2.0, map = 1434, x = 33.9, y = 65.3, spots = 23, skills = {  } },
    { name = "Uhk'loc", family = "Gorilla", level = "52", zone = "Un'Goro Crater", npc = 6585, speed = 2.0, map = 1449, x = 68.5, y = 13.5, spots = 8, skills = { { "Bite", 7 } } },
    { name = "Snort The Heckler", family = "Hyena", level = "17", zone = "The Barrens", npc = 5829, speed = 2.0, map = 1413, x = 41.1, y = 23.8, spots = 14, skills = {  } },
    { name = "Ravage", family = "Hyena", level = "51", zone = "Blasted Lands", npc = 8300, speed = 1.3, map = 1419, x = 54.4, y = 36.4, spots = 49, skills = { { "Dash", 3 } } },
    { name = "Murderous Blisterpaw", family = "Hyena", level = "43", zone = "Tanaris", npc = 8208, speed = 2.0, map = 1446, x = 51.5, y = 31.9, spots = 33, skills = { { "Dash", 2 } } },
    { name = "Giggler", family = "Hyena", level = "34", zone = "Desolace", npc = 14228, speed = 2.0, map = 1443, x = 59.7, y = 14.5, spots = 4, skills = {  } },
    { name = "Araga", family = "Cat", level = "35", zone = "Alterac Mountains", npc = 14222, speed = 1.4, map = 1416, x = 33.5, y = 84.3, spots = 7, skills = {  } },
    { name = "The Rake", family = "Cat", level = "10", zone = "The Golden Plains, Mulgore", npc = 5807, speed = 1.2, map = 1412, x = 50.6, y = 25.4, spots = 8, note = "Retains name after taming.", skills = {  } },
    { name = "Naraxis", family = "Spider", level = "27", zone = "Duskwood", npc = 574, speed = 2.0, map = 1431, x = 86.5, y = 48.5, spots = 5, skills = { { "Bite", 4 } } },
    { name = "Leech Widow", family = "Spider", level = "24", zone = "Wetlands", npc = 1112, speed = 2.0, map = 1437, x = 46.5, y = 63.6, spots = 4, skills = { { "Bite", 4 } } },
    { name = "Darkmist Widow", family = "Spider", level = "40", zone = "Dustwallow Marsh", npc = 4380, speed = 2.0, map = 1445, x = 30.8, y = 20.6, spots = 3, skills = {  } },
    { name = "Sri'Skulk", family = "Spider", level = "13", zone = "Venomweb Vale, Tirisfal Glades", npc = 10359, speed = 2.0, map = 1420, x = 87.5, y = 48.9, spots = 11, note = "Retains name after taming.", skills = { { "Bite", 2 }, { "Web", 1 } } },
    { name = "Krethis Shadowspinner", family = "Spider", level = "15", zone = "Silverpine Forest", npc = 12433, speed = 2.0, map = 1421, x = 35.0, y = 9.3, spots = 6, skills = {  } },
    { name = "Mystmane", family = "Bear", level = "13", zone = "Shadowgale Forest, Zephras Isle", npc = 259388, speed = 1.6, map = 2521, x = 59.1, y = 36.5, skills = { { "Swipe", 1 } } },
    { name = "Nightscreech", family = "Bird of Prey", level = "10", zone = "Teldrassil", npc = 276101, speed = 2.0, map = 1438, x = 41.1, y = 42.7, spots = 4, skills = {  } },
    { name = "Takk the Leaper", family = "Raptor", level = "19", zone = "The Barrens", npc = 5842, speed = 2.0, map = 1413, x = 59.9, y = 9.8, spots = 31, note = "Retains name after taming.", skills = {  } },
    { name = "Dart", family = "Raptor", level = "38", zone = "Dustwallow Marsh", npc = 14232, speed = 2.0, map = 1445, x = 46.9, y = 18.2, spots = 3, skills = {  } },
    { name = "Razormaw Matriarch", family = "Raptor", level = "31", zone = "Wetlands", npc = 1140, speed = 2.0, map = 1437, x = 69.0, y = 30.2, spots = 23, skills = {  } },
    { name = "Rak'Shiri", family = "Cat", level = "57", zone = "Winterspring", npc = 10200, speed = 1.5, map = 1452, x = 51.6, y = 14.1, spots = 65, skills = { { "Dash", 3 } } },
    { name = "Death Flayer", family = "Scorpid", level = "11", zone = "Durotar", npc = 5823, speed = 1.6, map = 1411, x = 36.9, y = 51.1, spots = 47, note = "Retains name after taming.", skills = { { "Claw", 2 }, { "Scorpid Poison", 1 } } },
    { name = "Krellack", family = "Scorpid", level = "56", zone = "Silithus", npc = 14476, speed = 2.0, map = 1451, x = 64.5, y = 33.1, spots = 88, skills = { { "Scorpid Poison", 4 } } },
    { name = "Vile Sting", family = "Scorpid", level = "35", zone = "Thousand Needles", npc = 5937, speed = 2.0, map = 1441, x = 71.8, y = 69.3, spots = 91, skills = { { "Claw", 5 }, { "Scorpid Poison", 2 } } },
    { name = "Clack the Reaver", family = "Scorpid", level = "53", zone = "Blasted Lands", npc = 8301, speed = 2.0, map = 1419, x = 53.2, y = 36.0, spots = 97, skills = { { "Claw", 7 } } },
    { name = "Ironback", family = "Turtle", level = "51", zone = "The Hinterlands", npc = 8213, speed = 2.0, map = 1425, x = 78.0, y = 67.8, spots = 67, skills = { { "Bite", 7 } } },
    { name = "Cranky Benj", family = "Turtle", level = "32", zone = "Alterac Mountains", npc = 14223, speed = 2.0, map = 1416, x = 27.8, y = 37.0, spots = 62, skills = { { "Bite", 4 }, { "Shell Shield", 1 } } },
    { name = "Mazzranache", family = "Tallstrider", level = "9", zone = "Mulgore", npc = 3068, speed = 2.0, map = 1412, x = 38.9, y = 46.7, spots = 8, skills = { { "Cower", 1 } } },
    { name = "Strider Clutchmother", family = "Tallstrider", level = "20", zone = "Darkshore", npc = 2172, speed = 2.0, map = 1439, x = 37.5, y = 91.0, spots = 11, skills = { { "Bite", 3 }, { "Dust Cloud", 1 } } },
    { name = "Chatter", family = "Spider", level = "23", zone = "Redridge Mountains", npc = 616, speed = 2.0, map = 1433, x = 49.9, y = 40.7, spots = 8, skills = { { "Bite", 3 } } },
    { name = "Shanda the Spinner", family = "Spider", level = "19", zone = "Loch Modan", npc = 14266, speed = 2.0, map = 1432, x = 78.7, y = 51.8, spots = 5, skills = { { "Bite", 3 } } },
    { name = "Creepthess", family = "Spider", level = "24", zone = "Hillsbrad Foothills", npc = 14279, speed = 2.0, map = 1424, x = 32.3, y = 57.2, spots = 82, skills = { { "Bite", 3 } } },
    { name = "Gretheer", family = "Spider", level = "57", zone = "Silithus", npc = 14472, speed = 2.0, map = 1451, x = 45.0, y = 56.3, spots = 59, note = "May be found at one of four different locations in a band across the centre of the zone.", skills = {  } },
    { name = "Rekk'tilac", family = "Spider", level = "48", zone = "Searing Gorge", npc = 8277, speed = 2.0, map = 1427, x = 51.1, y = 71.7, spots = 3, skills = { { "Bite", 7 } } },
    { name = "Duskstalker", family = "Cat", level = "9", zone = "Teldrassil", npc = 14430, speed = 1.4, map = 1438, x = 56.4, y = 76.3, spots = 15, skills = {  } },
    { name = "Broken Tooth", family = "Cat", level = "37", zone = "Badlands", npc = 2850, speed = 1.0, map = 1418, x = 52.9, y = 26.6, spots = 12, skills = { { "Dash", 1 } } },
    { name = "Shal'ma", family = "Cat", level = "9", zone = "Echo Isles, Durotar", npc = 276198, speed = 1.3, map = 1411, x = 64.9, y = 83.8, spots = 14, skills = { { "Cower", 1 } } },
    { name = "Shadowclaw", family = "Cat", level = "13", zone = "Darkshore", npc = 2175, speed = 1.5, map = 1439, x = 40.0, y = 38.3, spots = 18, skills = {  } },
    { name = "Ghostfang", family = "Cat", level = "10", zone = "Dun Morogh", npc = 276111, speed = 2.0, map = 1426, x = 80.2, y = 49.8, spots = 11, note = "Retains name after taming.", skills = { { "Claw", 2 } } },
    { name = "Dishu", family = "Cat", level = "13", zone = "The Barrens", npc = 5865, speed = 1.5, map = 1413, x = 50.0, y = 21.1, spots = 7, skills = {  } },
    { name = "Azzere the Skyblade", family = "Wind Serpent", level = "25", zone = "The Barrens", npc = 5834, speed = 2.0, map = 1413, x = 45.0, y = 62.6, spots = 10, note = "Retains name after taming.", skills = {  } },
    { name = "Hayoc", family = "Wind Serpent", level = "41", zone = "Dustwallow Marsh", npc = 14234, speed = 2.0, map = 1445, x = 53.6, y = 64.2, spots = 34, skills = {  } },
    { name = "Arash-ethis", family = "Wind Serpent", level = "49", zone = "Feralas", npc = 5349, speed = 2.0, map = 1444, x = 44.9, y = 24.5, spots = 11, skills = { { "Dive", 2 }, { "Lightning Breath", 5 } } },
    { name = "Coldrasp", family = "Wolf", level = "12", zone = "Whispering Forest, Tirisfal Glades", npc = 274300, speed = 1.5, map = 1420, x = 18.4, y = 68.0, spots = 12, skills = { { "Furious Howl", 1 } } },
    { name = "Snarler", family = "Wolf", level = "42", zone = "Feralas", npc = 5356, speed = 2.0, map = 1444, x = 79.3, y = 38.8, spots = 41, skills = { { "Bite", 6 }, { "Furious Howl", 3 } } },
    { name = "Mist Howler", family = "Wolf", level = "22", zone = "Ashenvale", npc = 10644, speed = 1.3, map = 1440, x = 23.1, y = 27.5, spots = 37, note = "Retains name after taming.", skills = { { "Furious Howl", 1 } } },
}

-- name -> entry, for the places that only know a beast's name (the missing-skills list).
Rares.BY_NAME = {}
for _, r in ipairs(Rares.LIST) do Rares.BY_NAME[r.name] = r end

-- The special tames: ones with something no ordinary tame has (a faster attack than the rest of their family, a
-- skill of their own, a look nobody else has, or a way of arriving). A name that is also in LIST uses LIST's
-- level, place and skills; the others carry their own. Each gets a star wherever it is listed, and a page.
-- Sources: the 04AM Hunter pet guide videos, Petopia Forever's special-pets lists, the Icy Veins and Warcraft
-- Tavern pet pages, Warcraft Wiki. Add a name here to make it special.
Rares.SPECIAL = {
    { name = "Broken Tooth", note = "The fastest attack of any pet: 1.0. It interrupts casters, so it is the pet for PvP. Teaches Dash." },
    { name = "Ta'shkal", family = "Cat", level = "57", zone = "Mount Hyjal",
      note = "New in Forever. Attacks at 1.0 like Broken Tooth, in a green and orange skin. Not a normal spawn: loot the Corrupted Cat Figurine in Felblood Scar and use it at the lantern above Mourning's Rest." },
    { name = "Death Flayer", note = "Attacks at 1.6; every other scorpid attacks at 2.0. Blue and black skin, and it keeps its name after taming." },
    { name = "Mystmane", note = "Attacks at 1.6; other bears attack at 2.0. Teaches Swipe." },
    { name = "Takk the Leaper", note = "A raptor with brutal bleed damage and a charge. It keeps its name after taming." },
    { name = "Humar the Pridelord", family = "Cat", level = "23", zone = "The Barrens",
      note = "The black lion of the Barrens: an elite with a look no other cat has." },
    { name = "Echeyakee", family = "Cat", level = "16", zone = "The Barrens",
      note = "The white lion. Spawned by a quest in the Barrens, so it can only be tamed when the quest brings it out." },
    { name = "Ghost Saber", family = "Cat", level = "19-20", zone = "Darkshore",
      note = "A ghostly cat. Opening the Cat Figurines in the Ruins of Mathystra can summon it." },
    { name = "Arikara", family = "Wind Serpent", level = "28", zone = "Thousand Needles",
      note = "A red wind serpent spawned by a Horde quest. Whenever you call it, or zone in, it arrives in a puff of smoke with a rumble." },
    { name = "Carnage", family = "Raptor", level = "30", zone = "Raptor Ridge, Wetlands",
      note = "A spawned elite with a brown and crimson skin nobody else has. Teaches Savage Rend." },
    { name = "Kresh", family = "Turtle", level = "20", zone = "Wailing Caverns",
      note = "An elite turtle in the Wailing Caverns that teaches Shell Shield." },
    { name = "Vulgara the Insatiable", family = "Fox", level = "8", zone = "Shen'dar Highlands, Zephras Isle",
      note = "An elite fox with a black coat nobody else has." },
}
Rares.IS_SPECIAL = {}
for _, s in ipairs(Rares.SPECIAL) do
    local r = Rares.BY_NAME[s.name]
    if r then
        s.family, s.level, s.zone = r.family, r.level, r.zone
    end
    s.rare = r
    Rares.IS_SPECIAL[s.name] = s
end

local OWNER = "Xal's Beastmaster"

-- Routes go to Xal's Bearings if it is installed, otherwise PathLab, otherwise Shortest Path Forever.
-- Each is used as: Navigate(owner, map, x, y (0-1), title) and Cancel(owner).
local function Router()
    local B = _G["XalsBearingsAPI"]
    if type(B) == "table" and type(B.SetDestination) == "function" then
        return { Navigate = B.SetDestination, Cancel = B.Clear }, "Xal's Bearings"
    end
    local P = _G["PathlabAPI"]
    if type(P) == "table" and type(P.SetGoal) == "function" then
        return {
            Navigate = function(owner, map, x, y, title) return (P.SetGoal(map, x, y, title, { owner = owner })) end,
            -- only a goal we set ourselves is cleared
            Cancel = function(owner)
                local goal = P.GetGoal and P.GetGoal()
                if goal and goal.owner == owner then P.ClearGoal(goal.id) end
            end,
        }, "PathLab"
    end
    local spf = _G["ShortestPathForever"]
    if spf and spf.API and spf.API.Navigate then return spf.API, "Shortest Path Forever" end
end

function Rares.CanRoute()
    return Router() ~= nil
end

-- Starts a route to a map spot (x, y as 0-100). Returns started, the name of the route add-on used.
function Rares.Navigate(map, x, y, title)
    local api, who = Router()
    if not api then return false, nil end
    local ok, started = pcall(api.Navigate, OWNER, map, x / 100, y / 100, title)
    return ok and started and true or false, who
end

-- Without Xal's Bearings, the first route of a login shows a pop-up suggesting it. Any other route add-on still
-- does the routing, without saying so.
local suggested = false

function Rares.SuggestBearings()
    local _, who = Router()
    if suggested or who == "Xal's Bearings" then return end
    suggested = true
    addonTable.NearAlert.Say("Xal's Bearings", {}, "FOR ROUTES, WE SUGGEST",
        "Get Xal's Bearings on CurseForge for routes to your beasts.")
end

-- A newer route, or stopping one, drops a retry that is still waiting.
local attempt = 0

function Rares.CancelRetry()
    attempt = attempt + 1
end

-- Starts a route. If the route add-on refuses, waits two seconds and tries once more. done(started, who)
function Rares.Start(map, x, y, title, done)
    Rares.SuggestBearings()
    Rares.CancelRetry()
    local mine = attempt
    local started, who = Rares.Navigate(map, x, y, title)
    if started or not who then
        done(started, who)
        return
    end
    C_Timer.After(2, function()
        if mine == attempt then done(Rares.Navigate(map, x, y, title)) end
    end)
end

function Rares.Route(entry)
    if not Rares.CanRoute() then
        Rares.SuggestBearings()
        return false
    end
    Rares.Start(entry.map, entry.x, entry.y, entry.name, function(started)
        if not started then
            print("|cffb88c38Xal's Beastmaster|r: could not start the route to " .. entry.name .. " (not while in combat).")
        end
    end)
    return true
end

function Rares.StopRoute()
    Rares.CancelRetry()
    local api = Router()
    if api and api.Cancel then pcall(api.Cancel, OWNER) end
end
