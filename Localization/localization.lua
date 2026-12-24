--enUS

-- Shared string table. DMV_L rather than a global L, which other addons may use.
DMV_L = {}
local L = DMV_L

--Floors
--The Deadmines
L["Deadmines"] = "Deadmines"
L["Goblin Foundry"] = "Goblin Foundry"
L["Defias Hideout"] = "Defias Hideout"
--Shadowfang Keep
L["The Courtyard"] = "The Courtyard"
L["Dining Hall"] = "Dining Hall"
L["The Vacant Den"] = "The Vacant Den"
L["Lower Observatory"] = "Lower Observatory"
L["Upper Observatory"] = "Upper Observatory"
L["Lord Godfrey's Chamber"] = "Lord Godfrey's Chamber"
L["The Wall Walk"] = "The Wall Walk"
--Blackfathom Deeps
L["The Pool of Ask'Ar"] = "The Pool of Ask'Ar"
L["Moonshrine Sanctum"] = "Moonshrine Sanctum"
L["The Forgotten Pool"] = "The Forgotten Pool"
L["Moonshrine Ruins"] = "Moonshrine Ruins"
--Gnomeregan
L["The Hall of Gears"] = "The Hall of Gears"
L["The Dormitory"] = "The Dormitory"
L["Launch Bay"] = "Launch Bay"
L["Tinkers' Court"] = "Tinkers' Court"
L["Engineering Labs"] = "Engineering Labs"
L["The Clean Zone"] = "The Clean Zone"
--Uldaman
L["Hall of the Keepers"] = "Hall of the Keepers"
L["Khaz'Goroth's Seat"] = "Khaz'Goroth's Seat"
L["Hall of the Crafters"] = "Hall of the Crafters"
--Scarlet Monastery
L["Graveyard"] = "Graveyard"
L["Library"] = "Library"
L["Armory"] = "Armory"
L["Cathedral"] = "Cathedral"
--Maraudon
L["Caverns of Maraudon"] = "Caverns of Maraudon"
L["Zaetar's Grave"] = "Zaetar's Grave"
L["Foulspore Cavern"] = "Foulspore Cavern"
L["The Wicked Grotto"] = "The Wicked Grotto"
--The Temple of Atal'Hakkar
L["Great Hall"] = "Great Hall"
L["The Pit of Refuse"] = "The Pit of Refuse"
L["Sunken Temple Entrance"] = "Sunken Temple Entrance"
--Blackrock Depths
L["Detention Block"] = "Detention Block"
L["Shadowforge City"] = "Shadowforge City"
L["Ring of the Law"] = "Ring of the Law"
--Blackrock Spire
L["Tazz'Alaor"] = "Tazz'Alaor"
L["Skitterweb Tunnels"] = "Skitterweb Tunnels"
L["Hordemar City"] = "Hordemar City"
L["Hall of Blackhand"] = "Hall of Blackhand"
L["Dragonspire Hall"] = "Dragonspire Hall"
L["The Rookery"] = "The Rookery"
L["Blackrock Stadium"] = "Blackrock Stadium"
L["Hall of Binding"] = "Hall of Binding"
L["Mok'Doom"] = "Mok'Doom"
--Dire Maul
L["Gordok Commons"] = "Gordok Commons"
L["Capital Gardens"] = "Capital Gardens"
L["Court of the Highborne"] = "Court of the Highborne"
L["Prison of Immol'Thar"] = "Prison of Immol'Thar"
L["Warpwood Quarter"] = "Warpwood Quarter"
L["The Shrine of Eldretharr"] = "The Shrine of Eldretharr"
L["The Conservatory"] = "The Conservatory"
--Scholomance
L["The Reliquary"] = "The Reliquary"
L["Chamber of Summoning"] = "Chamber of Summoning"
L["The Headmaster's Study"] = "The Headmaster's Study"
L["Barov Family Vault"] = "Barov Family Vault"
L["The Great Ossuary"] = "The Great Ossuary"
L["Headmaster's Study"] = "Headmaster's Study"
--Stratholme
L["Crusaders' Square"] = "Crusaders' Square"
L["The Gauntlet"] = "The Gauntlet"
L["Festival Lane"] = "Festival Lane"
L["Elders' Square"] = "Elders' Square"
--Blackwing Lair
L["Dragonmaw Garrison"] = "Dragonmaw Garrison"
L["Halls of Strife"] = "Halls of Strife"
L["Crimson Laboratories"] = "Crimson Laboratories"
L["Nefarian's Lair"] = "Nefarian's Lair"
L["Shadow Wing Lair"] = "Shadow Wing Lair"
--Temple of Ahn'Qiraj
L["Temple of Ahn'Qiraj"] = "Temple of Ahn'Qiraj"
L["The Temple Gates"] = "The Temple Gates"
L["The Hive Undergrounds"] = "The Hive Undergrounds"
L["Vault of C'Thun"] = "Vault of C'Thun"
--Naxxramas
L["The Construct Quarter"] = "The Construct Quarter"
L["The Arachnid Quarter"] = "The Arachnid Quarter"
L["The Military Quarter"] = "The Military Quarter"
L["The Plague Quarter"] = "The Plague Quarter"
L["The Lower Necropolis"] = "The Lower Necropolis"
L["The Upper Necropolis"] = "The Upper Necropolis"
L["Sapphiron's Lair"] = "Sapphiron's Lair"

L["Razorfen Downs Entrance"] = "Razorfen Downs Entrance"
L["Blackrock Caverns"] = "Blackrock Caverns"
L["Eldreth Row"] = "Eldreth Row"

L["Frostmane Hovel"] = "Frostmane Hovel"
L["Gol'Bolar Quarry Mine"] = "Gol'Bolar Quarry Mine"
L["Upper Den"] = "Upper Den"
L["Lower Den"] = "Lower Den"
L["Lower Mines"] = "Lower Mines"
L["Great Hall"] = "Great Hall"

--Slash commands
L["Hint"] = "If the addon fails to save the last dungeon floor due to a crash or floor transition issue, shift click the correct dungeon floor in the Areas dropdown menu to save it."
L["Debug"] = "lists current dungeon and floor information"
L["Arrow"] = "prints current player arrow position"
L["Calib"] = "toggle marker calibration"
L["Calib On"] = "|cff00ff00DMV|r: Calibration |cff00ff00ON|r: drag markers to the desired position (auto saved). |cffffff00/dmv calib reset|r to clear"
L["Calib Off"] = "|cff00ff00DMV|r: Calibration |cffff0000OFF|r"
L["Calib Reset1"] = "clear marker overrides for the current instance"
L["Calib Reset2"] = "|cff00ff00DMV|r: calibration overrides cleared for this instance"
L["Commands"] = "|cffffff00Commands:|r"
L["Marker remove"] = "Ctrl+click to remove"
L["Marker removed"] = "Removed; Ctrl+click to restore"
L["Marker move"] = "Drag to move"
L["Marker reset"] = "Shift+click: reset position"

--Options menu
L["Opt1"] = "World Map Size"
L["Opt2"]  = "Show Party Member Blips"
L["Opt2b"] = "Show Raid Member Blips"
L["Opt2c"] = "Show Group Numbers on Blips in Raids"
L["Opt3"] = "Show Dungeon Markers Dropdown Menu"
L["Opt4"] = "Show Coordinates"
L["Opt5"] = "Party Member Blip Size"
L["Opt6"] = "Raid Member Blip Size"
L["Continents Dropdown Entries"] = "Continents Dropdown Entries"

--Dropdown menus
L["Floor"] = "Areas"
L["Markers"] = "Dungeon Markers"
L["Filter Markers"] = "Filter Markers"
L["AllMarkers"] = "All Markers"
L["MarkerTypes"] = "Marker Types"
L["BossMarkers"] = "Boss Markers"
L["QuestMarkers"] = "Quest Markers"
L["LootMarkers"] = "Loot Markers"
L["ObjectMarkers"] = "Object Markers"
L["ShowAll"] = "Show All"
L["Dungeons"] = "Dungeons"
L["Raids"] = "Raids"
L["Dungeon Entrances"] = "Dungeon Entrances"
L["Micro Dungeons"] = "Micro Dungeons"

--Markers
L["Trash Mobs"] = "Trash Mobs"
L["The Grim Guzzler"] = "The Grim Guzzler"
L["The Four Horsemen"] = "The Four Horsemen"
L["The Twin Emperors"] = "The Twin Emperors"
L["The Bug Family"] = "The Bug Family"
L["The Lost Dwarves"] = "The Lost Dwarves"
L["The Seven Dwarves"] = "The Seven Dwarves"
L["Edge of Madness"] = "Edge of Madness"
L["Rare Elite"] = "Rare Elite"

--Coordinates
L["Cursor"] = "Cursor"