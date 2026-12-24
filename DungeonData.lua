-- DungeonData.lua

local L = DMV_L

-- Each entry: { folderName, areaID or displayName[, isRaid=true] }
-- folderName  : folder containing the map's textures
-- areaID/displayName : area ID or name shown in the world map zone dropdown
-- isRaid	   : true for raids, absent for dungeons
DMV_DungeonByMapID = {
	[389] = { "Ragefire",			  2437	},
	[43]  = { "WailingCaverns",		  718	},
	[36]  = { "TheDeadmines",		  1581	},
	[33]  = { "ShadowfangKeep",		  209	},
	[48]  = { "BlackfathomDeeps",	  719	},
	[34]  = { "TheStockade",		  717	},
	[90]  = { "Gnomeregan",			  721	},
	[47]  = { "RazorfenKraul",		  491	},
	[189] = { "ScarletMonastery",	  796	},
	[129] = { "RazorfenDowns",		  722	},
	[70]  = { "Uldaman",			  1337	},
	[209] = { "ZulFarrak",			  1176	},
	[349] = { "Maraudon",			  2100	},
	[109] = { "TheTempleofAtalhakkar",1477	},
	[230] = { "BlackrockDepths",	  1584	},
	[229] = { "BlackrockSpire",		  1583	},
	[429] = { "Diremaul",			  2557	},
	[329] = { "Stratholme",			  2017	},
	[289] = { "Scholomance",		  2057	},
	[409] = { "MoltenCore",			  2717, true },
	[249] = { "OnyxiasLair",		  2159, true },
	[469] = { "BlackwingLair",		  2677, true },
	[309] = { "ZulGurub",			  1977, true },
	[509] = { "RuinsofAhnQiraj",	  3429, true },
	[531] = { "AhnQiraj", L["Temple of Ahn'Qiraj"], true },
	[533] = { "Naxxramas",			  3456, true },
}

-- Floors
DMV_DungeonFloors = {
	["TheDeadmines"]	 = {1, 2},
	["ShadowfangKeep"]	 = {1, 2, 3, 4, 5, 6, 7},
	["BlackfathomDeeps"] = {1, 2, 3},
	["Gnomeregan"]		 = {1, 2, 3, 4},
	["Uldaman"]			 = {1, 2},
	["TheTempleofAtalhakkar"] = {1, 2, 3},
	["Maraudon"]		 = {1, 2},
	["BlackrockDepths"]  = {1, 2},
	["BlackrockSpire"]	 = {1, 2, 3, 4, 5, 6, 7},
	["Diremaul"]		 = {1, 2, 3, 4, 5, 6},
	["Scholomance"]		 = {1, 2, 3, 4},
	["Stratholme"]		 = {1, 2},
	["ScarletMonastery"] = {1, 2, 3, 4},
	["BlackwingLair"]	 = {1, 2, 3, 4},
	["AhnQiraj"]		 = {1, 2, 3},
	["Naxxramas"]		 = {1, 2, 3, 4, 5, 6},
}

-- Floor names
DMV_FloorNames = {
	["TheDeadmines"]	 = { L["Deadmines"], 1582 },
	["ShadowfangKeep"]	 = { L["The Courtyard"], L["Dining Hall"], L["The Vacant Den"], L["Lower Observatory"], L["Upper Observatory"], L["Lord Godfrey's Chamber"], L["The Wall Walk"] },
	["BlackfathomDeeps"] = { L["The Pool of Ask'Ar"], L["Moonshrine Sanctum"], L["The Forgotten Pool"] },
	["Gnomeregan"]		 = { L["The Hall of Gears"], L["The Dormitory"], L["Launch Bay"], L["Tinkers' Court"] },
	["Uldaman"]			 = { L["Hall of the Keepers"], L["Khaz'Goroth's Seat"] },
	["TheTempleofAtalhakkar"] = { 1477, L["Great Hall"], L["The Pit of Refuse"] },
	["Maraudon"]		 = { L["Caverns of Maraudon"], L["Zaetar's Grave"] },
	["BlackrockDepths"]  = { L["Detention Block"], L["Shadowforge City"] },
	["BlackrockSpire"]	 = { L["Tazz'Alaor"], L["Skitterweb Tunnels"], L["Hordemar City"], L["Hall of Blackhand"], L["Dragonspire Hall"], L["The Rookery"], L["Blackrock Stadium"] },
	["Diremaul"]		 = { L["Gordok Commons"], L["Capital Gardens"], L["Court of the Highborne"], L["Prison of Immol'Thar"], L["Warpwood Quarter"], L["The Shrine of Eldretharr"] },
	["Scholomance"]		 = { L["The Reliquary"], L["Chamber of Summoning"], L["The Headmaster's Study"], L["Barov Family Vault"] },
	["Stratholme"]		 = { L["Crusaders' Square"], L["The Gauntlet"] },
	["ScarletMonastery"] = { L["Graveyard"], L["Library"], L["Armory"], L["Cathedral"] },
	["BlackwingLair"]	 = { L["Dragonmaw Garrison"], L["Halls of Strife"], L["Crimson Laboratories"], L["Nefarian's Lair"] },
	["AhnQiraj"]		 = { L["The Temple Gates"], L["The Hive Undergrounds"], L["Vault of C'Thun"] },
	["Naxxramas"]		 = { L["The Construct Quarter"], L["The Arachnid Quarter"], L["The Military Quarter"], L["The Plague Quarter"], L["The Lower Necropolis"], L["The Upper Necropolis"] },
}

-- Marker format:
--	 { "name", x, y, floor, "atlasKey", atlasBossIndex, "comment" }
--
-- name
--	 Literal string, or a prefixed ID for auto-localization:
--		n<id>  NPC		 e.g. "n11502"  > Ragnaros
--		o<id>  Object	 e.g. "o177964" > Fathom Stone
--		q<id>  Quest	 e.g. "q4867"   > [60] Urok Doomhowl
--		i<id>  Item		 e.g. "i9425"   > [Pendulum of Doom]
--	 Prefix types below may be combined in any order before the name:
--		E		 Hides the marker if Atlas isn't detected.
--		Marker type:
--		  !		 Use a quest marker instead of the boss marker.
--		  L		 Use a loot marker instead of the boss marker.
--		  O		 Use an object marker instead of the boss marker.
--		Faction:
--		  A		 Alliance only markers (hidden by the filter for Horde).
--		  H		 Horde only markers (hidden by the filter for Alliance).
--	 Examples: "!n7850"  "A Lo19284"  "!H n9020"
--
-- floor
--	 Floor number or table of indices for markers shared across floors:
--	 e.g. {1, 2, 3}
--
-- atlasBossIndex
--	 Index into the AtlasLoot boss list for the given atlasKey.
--	 Use 0 if there is no AtlasLoot entry.
--	 Can be a table of indices for a random encounter pool; a random
--	 number is picked each time the marker is clicked.
--
-- comment  (optional)
--	 Shown in the marker tooltip below the boss name.
--	 Use |n to insert a line break.
--	 Accepts NPC, Object, Quest & Item IDs. Item names are color coded
--	 based on their rarity. Updates automatically once cached.
--	 Prefix a segment with !A or !H to show it only to that faction,
--	 e.g. "!A Ends q4362.|n!H Ends q4003."
--
-- Markers can be calibrated in-game with /dmv calib; new coordinates are saved
-- in the savedvariables.
DMV_Markers = {
	[33] = {
		{ "n3914", 66, 63.5, 1, "ShadowfangKeep", 2, LEVEL .. " 20" },
		{ "!H n4444", 57.6, 49.6, 1, "ShadowfangKeep", 0, "Ends q1098." },
		{ "n3864 / n3865", 32.3, 52.3, 1, "ShadowfangKeep", 6, LEVEL .. " 19-21" },
		{ "A Lo91138", 33.4, 49.7, 1, "ShadowfangKeep", 7, "Contains i6895|nfor q1654." },
		{ "n3886", 47.5, 25.4, 2, "ShadowfangKeep", 8, LEVEL .. " 22" },
		{ "n3887", 30, 67.5, 2, "ShadowfangKeep", 9, LEVEL .. " 24" },
		{ "n4278", 27.6, 52.8, 1, "ShadowfangKeep", 10, LEVEL .. " 24" },
		{ "n14682", 15, 52.6, 1, "ShadowfangKeep", 11, LEVEL .. " 25|nScourge Invasion" },
		{ "n4279", 54.5, 67.9, 7, "ShadowfangKeep", 12, LEVEL .. " 24" },
		{ "n3872", 56.8, 42.9, 7, "ShadowfangKeep", 13, LEVEL .. ' 25 L["Rare Elite"]' },
		{ "n4274", 53.8, 47.2, 4, "ShadowfangKeep", 14, LEVEL .. " 25" },
		{ "n4627", 60, 47.2, 4, "ShadowfangKeep", 15, LEVEL .. " 24-25" },
		{ "H Lo36738", 46.3, 54.8, 4, "ShadowfangKeep", 16, "Contains i6283|nfor q1013." },
		{ "n3927", 58.4, 46.9, 6, "ShadowfangKeep", 17, LEVEL .. " 25" },
		{ "n4275", 67.4, 29.4, 6, "ShadowfangKeep", 18, LEVEL .. " 26" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3, 4, 5, 6, 7}, "ShadowfangKeep", 20 },
	},
	[34] = {
		{ "n1696", 49.5, 18.7, 1, "TheStockade", 0, LEVEL .. " 24" },
		{ "n1666", 68.3, 26.8, 1, "TheStockade", 3, LEVEL .. " 27" },
		{ "n1717", 77.4, 40.2, 1, "TheStockade", 0, LEVEL .. " 28" },
		{ "n1663", 14.3, 18.25, 1, "TheStockade", 0, LEVEL .. " 26" },
		{ "n1716", 84.8, 45.4, 1, "TheStockade", 0, LEVEL .. " 29" },
		{ "n1720", 37.7, 21.3, 1, "TheStockade", 7, LEVEL .. ' 26 L["Rare Elite"]' },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "TheStockade", 9 },
	},
	[36] = {
		{ "n644", 36, 54, 1, "TheDeadmines", 3, LEVEL .. " 19" },
		{ "n3586", 52, 44.4, 1, "TheDeadmines", 4, LEVEL .. ' 19 L["Rare Elite"]' },
		{ "n643", 49.8, 76.1, 1, "TheDeadmines", 5, LEVEL .. " 20" },
		{ "n642", 49.8, 80, 1, "TheDeadmines", 6, LEVEL .. " 20" },
		{ "n1763", 12.2, 66.6, 2, "TheDeadmines", 7, LEVEL .. " 20" },
		{ "Lo17155", 19.8, 45.2, 2, "TheDeadmines", 8, "Contains i5397." },
		{ "n646", 54, 20.6, 2, "TheDeadmines", 9, LEVEL .. " 20" },
		{ "n645", 66.8, 35.5, 2, "TheDeadmines", 10, LEVEL .. " 20" },
		{ "n647", 59.9, 32.9, 2, "TheDeadmines", 11, LEVEL .. " 20" },
		{ "n639", 59.8, 39.5, 2, "TheDeadmines", 12, LEVEL .. " 21" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2}, "TheDeadmines", 14 },
	},
	[43] = {
		{ "n3669", 15.7, 49.85, 1, "WailingCaverns", 4, LEVEL .. " 20" },
		{ "n3671", 30.4, 37.95, 1, "WailingCaverns", 5, LEVEL .. " 20" },
		{ "n3653", 37.8, 31, 1, "WailingCaverns", 6, LEVEL .. " 20" },
		{ "n3670", 84.7, 25.45, 1, "WailingCaverns", 7, LEVEL .. " 21" },
		{ "n3674", 91.8, 69.35, 1, "WailingCaverns", 8, LEVEL .. " 21" },
		{ "n3673", 60.9, 47.1, 1, "WailingCaverns", 9, LEVEL .. " 21" },
		{ "n5775", 54.6, 40.95, 1, "WailingCaverns", 10, LEVEL .. " 21" },
		{ "n3654", 34.1, 12.2, 1, "WailingCaverns", 11, LEVEL .. " 22" },
		{ "n5912", 65, 30.1, 1, "WailingCaverns", 13, LEVEL .. ' 20 L["Rare Elite"]' },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "WailingCaverns", 15 },
	},
	[47] = {
		{ "n6168", 63.7, 37.25, 1, "RazorfenKraul", 0, LEVEL .. " 28" },
		{ "n4424", 79.7, 45.4, 1, "RazorfenKraul", 3, LEVEL .. " 30" },
		{ "n4428", 86.4, 36.45, 1, "RazorfenKraul", 4, LEVEL .. " 30" },
		{ "n4420", 56.7, 27.15, 1, "RazorfenKraul", 5, LEVEL .. " 32" },
		{ "n4438", 56.7, 23.8, 1, "RazorfenKraul", 6, LEVEL .. " 29-30" },
		{ "n4422", 7.9, 59.9, 1, "RazorfenKraul", 7, LEVEL .. " 33" },
		{ "n4425", 10.8, 26.6, 1, "RazorfenKraul", 8, LEVEL .. ' 32 L["Rare Elite"]' },
		{ "n4421", 21.6, 27.15, 1, "RazorfenKraul", 9, LEVEL .. " 33" },
		{ "!n4508", 36.9, 27, 1, "RazorfenKraul", 0, "Starts q1144." },
		{ "!A n4510", 36.2, 29.9, 1, "RazorfenKraul", 0, "Starts q1142." },
		{ "n4842", 48.9, 41.6, 1, "RazorfenKraul", 12, LEVEL .. ' 32 L["Rare Elite"]' },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "RazorfenKraul", 14 },
	},
	[48] = {
		{ "n4887", 32.5, 53.05, 1, "BlackfathomDeeps", 2, LEVEL .. " 25" },
		{ "n4831", 11.2, 34.95, 1, "BlackfathomDeeps", 4, LEVEL .. " 25" },
		{ "!n4787", 20.6, 66.1, 1, "BlackfathomDeeps", 0, "Ends q1198." },
		{ "n6243", 53.7, 50.05, 1, "BlackfathomDeeps", 6, LEVEL .. " 26" },
		{ "n12902", 35, 42.4, 2, "BlackfathomDeeps", 0, LEVEL .. " 26|nVarious spawn locations." },
		{ "H n12876", 44, 66, 2, "BlackfathomDeeps", 10, LEVEL .. " 28|nActivate the o177964|nto summon." },
		{ "H Lo177964", 41, 66, 2, "BlackfathomDeeps", 0, "Contains i16762 for|nq6921.|nLocated underwater." },
		{ "n4832", 52.2, 72, 2, "BlackfathomDeeps", 11, LEVEL .. " 27" },
		{ "n4830", 58.2, 26.7, 3, "BlackfathomDeeps", 12, LEVEL .. " 26" },
		{ "n4829", 84.8, 75.925, 2, "BlackfathomDeeps", 13, LEVEL .. " 28" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3}, "BlackfathomDeeps", 17 },
	},
	[70] = {
		{ 'L["The Lost Dwarves"]', 57.9, 80.9, 1, "Uldaman", {4, 5, 6}, LEVEL .. " 40-41|n!A Ends q2398.|nn6906, n6907 & n6908" },
		{ "!n6912", 52.7, 55.8, 1, "Uldaman", 0, "!A Ends q2200.|n!H Ends q2284." },
		{ "Lo123329", 58.9, 82.6, 1, "Uldaman", 7, "Contains i7740." },
		{ "Lo125477", 62.2, 81.8, 1, "Uldaman", 0, "Contains i7671 for|n!A q2201.|n!H q2339." },
		{ "n6910", 52.7, 63.75, 1, "Uldaman", 10, LEVEL .. " 40" },
		{ "n7228", 36.6, 64.9, 1, "Uldaman", 11, LEVEL .. " 40" },
		{ "n7023", 28.5, 52.8, 1, "Uldaman", 0, LEVEL .. " 42" },
		{ "!n11073", 48.1, 54.3, 1, "Uldaman", 0, "Master Enchanter|nAppears after clearing|nthe camp of n7078s." },
		{ "n7206", 46.9, 38.85, 1, "Uldaman", 14, LEVEL .. " 44" },
		{ "n7291", 26.3, 28.6, 1, "Uldaman", 15, LEVEL .. " 45" },
		{ "Lo142088", 24.6, 31.4, 1, "Uldaman", 16, "Contains i5824 for|nq1139." },
		{ "Lo113757", 25, 26.6, 1, "Uldaman", 17, "Contains i7669 for|n!A q2201.|n!H q2339." },
		{ "n4854", 21.8, 22.8, 1, "Uldaman", 18, LEVEL .. " 45" },
		{ "n2748", 54.7, 44.55, 2, "Uldaman", 19, LEVEL .. " 47" },
		{ "!o131474", 49.5, 29.1, 2, "Uldaman", 0, "Starts q2279." },
		{ "Lo141979", 51.4, 31.2, 2, "Uldaman", 0 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2}, "Uldaman", 23 },
	},
	[90] = {
		{ "n7361", 76.6, 58.625, 1, "Gnomeregan", 5, LEVEL .. " 32" },
		{ "!o142487", 66, 52, 2, "Gnomeregan", 0, "Starts q2951" },
		{ "!n7850", 75.8, 74.5, 2, "Gnomeregan", 0, "Starts q2904." },
		{ "Oo142475", 75.9, 60, 2, "Gnomeregan", 13, "Exchanges i9280 for|ni9282 for q2930." },
		{ "n7079", 75, 40.9, 2, "Gnomeregan", 14, LEVEL .. " 30" },
		{ "n6235", 23.9, 59.8, 2, "Gnomeregan", 15, LEVEL .. " 32" },
		{ "Oo142476", 26, 60.95, 2, "Gnomeregan", 16, "Exchanges i9282 for|ni9281 for q2930." },
		{ "n6229", 42.7, 77.3, 3, "Gnomeregan", 17, LEVEL .. " 32" },
		{ "Oo142696", 62.2, 77.0, 4, "Gnomeregan", 18, "Exchanges i9281 for|ni9316 for q2930." },
		{ "n6228", 35.4, 56.7, 4, "Gnomeregan", 19, LEVEL .. ' 33-41 L["Rare Elite"]' },
		{ "n7800", 31, 26, 4, "Gnomeregan", 20, LEVEL .. " 34" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3, 4}, "Gnomeregan", 22 },
	},
	[109] = {
		{ "n5713", 54.7, 52.2, 2, "TheSunkenTemple", 5, LEVEL .. " 51" },
		{ "n5715", 54.5, 28.5, 2, "TheSunkenTemple", 5, LEVEL .. " 52" },
		{ "n5714", 59.7, 40.3, 2, "TheSunkenTemple", 5, LEVEL .. " 51" },
		{ "n5717", 44.3, 28.5, 2, "TheSunkenTemple", 5, LEVEL .. " 52" },
		{ "n5712", 44.5, 52.2, 2, "TheSunkenTemple", 5, LEVEL .. " 51" },
		{ "n5716", 39.2, 40.3, 2, "TheSunkenTemple", 5, LEVEL .. " 52" },
		{ "n8580", 49.7, 51.8, 3, "TheSunkenTemple", 13, LEVEL .. " 50|nSpawns after activating|nthe o148833s." },
		{ "n5708", 49.6, 28.4, 3, "TheSunkenTemple", 14, LEVEL .. " 51|nPatrols the Hall of Serpents." },
		{ "n8443", 23.8, 40, 2, "TheSunkenTemple", 15, LEVEL .. " 50|nRequires i10465 to summon." },
		{ "n5710", 75.2, 40.05, 2, "TheSunkenTemple", 16, LEVEL .. " 54" },
		{ "n5711", 76.6, 33.4, 2, "TheSunkenTemple", 17, LEVEL .. " 53" },
		{ "n5721", 50.8, 48.1, 2, "TheSunkenTemple", 19, LEVEL .. " 53|nSpawns after killing n5710." },
		{ "n5720", 47.8, 32.2, 2, "TheSunkenTemple", 20, LEVEL .. " 51|nSpawns after killing n5710." },
		{ "n5719", 49.3, 76.4, 2, "TheSunkenTemple", 21, LEVEL .. " 52" },
		{ "n5722", 53.7, 76.4, 2, "TheSunkenTemple", 22, LEVEL .. " 53" },
		{ "n5709", 65.8, 77, 2, "TheSunkenTemple", 23, LEVEL .. " 55" },
		{ "!o148512", 70.2, 72, 2, "TheSunkenTemple", 23, "Ends q3373." },
		{ "Oo148833", 49.5, 63.2, 3, "TheSunkenTemple", 0, "Activate first." },
		{ "Oo148833", 49.5, 40, 3, "TheSunkenTemple", 0, "Activate second." },
		{ "Oo148833", 41.9, 57.3, 3, "TheSunkenTemple", 0, "Activate third." },
		{ "Oo148833", 57, 57.3, 3, "TheSunkenTemple", 0, "Activate fourth." },
		{ "Oo148833", 42, 45.7, 3, "TheSunkenTemple", 0, "Activate fifth." },
		{ "Oo148833", 57, 45.7, 3, "TheSunkenTemple", 0, "Activate last." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3}, "TheSunkenTemple", 28 },
	},
	[129] = {
		{ "n7355", 58.5, 29.95, 1, "RazorfenDowns", 2, LEVEL .. " 40" },
		{ "!n8516", 76.6, 13.2, 1, "RazorfenDowns", 0, "Starts q3523." },
		{ "!n8696", 80.1, 14.5, 1, "RazorfenDowns", 3, "Teaches i10841|n& i3826." },
		{ "n14686", 81.4, 18.5, 1, "RazorfenDowns", 6, LEVEL .. " 40|nScourge Invasion" },
		{ "n7357", 84.8, 41.1, 1, "RazorfenDowns", 7, LEVEL .. " 39" },
		{ "n8567", 34.3, 58.6, 1, "RazorfenDowns", 8, LEVEL .. " 40" },
		{ "n7354", 46.4, 42.7, 1, "RazorfenDowns", 9, LEVEL .. " 40" },
		{ "n7358", 43.9, 53.1, 1, "RazorfenDowns", 10, LEVEL .. " 41" },
		{ "n7356", 46.1, 19.75, 1, "RazorfenDowns", 11, "Spawns at the end of|nq3525." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "RazorfenDowns", 13 },
	},
	[189] = {
		{ "n3983", 71.3, 52.4, 1, "SMGraveyard", 2, LEVEL .. " 32" },
		{ "!H n3981", 73.3, 52.4, 1, "SMGraveyard", 0, "Starts q1051." },
		{ "n6489", 25.7, 61.3, 1, "SMGraveyard", 6, LEVEL .. ' 33 L["Rare Elite"]|nVarious spawn locations.' },
		{ "n6490", 35.8, 37, 1, "SMGraveyard", 7, LEVEL .. ' 33 L["Rare Elite"]|nVarious spawn locations.' },
		{ "n6488", 40.3, 40.9, 1, "SMGraveyard", 8, LEVEL .. ' 33 L["Rare Elite"]|nVarious spawn locations.' },
		{ "n4543", 24, 49.4, 1, "SMGraveyard", 5, LEVEL .. " 34" },
		{ "n14693", 38.6, 47.5, 1, "SMGraveyard", 4, LEVEL .. " 34|nSpawns after killing n4543.|nScourge Invasion" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "SMGraveyard", 10 },
		{ "n3974", 29.1, 74.1, 2, "SMLibrary", 2, LEVEL .. " 34" },
		{ "H Lo20726", 44.9, 28.1, 2, "SMLibrary", 0, "Contains i5861|nfor q1160." },
		{ "A Lo19284", 58.6, 10.6, 2, "SMLibrary", 0, "Contains i5536|nfor q1050." },
		{ "Lo103664", 82.5, 12.3, 2, "SMLibrary", 0, "Contains i7274|nfor q1951." },
		{ "n6487", 82.5, 65.4, 2, "SMLibrary", 3, LEVEL .. " 37" },
		{ "Lo103821", 83.4, 72.2, 2, "SMLibrary", 4, "Contains i7146." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 2, "SMLibrary", 6 },
		{ "n3975", 77.8, 9.55, 3, "SMArmory", 3, LEVEL .. " 40" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 3, "SMArmory", 5 },
		{ "n4542", 54.8, 22.05, 4, "SMCathedral", 3, LEVEL .. " 40" },
		{ "n3976", 48.5, 24.4, 4, "SMCathedral", 4, LEVEL .. " 42" },
		{ "n3977", 48.7, 14.7, 4, "SMCathedral", 5, LEVEL .. " 42" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 4, "SMCathedral", 7 },
	},
	[209] = {
		{ "n8127", 63.6, 24.3, 1, "ZulFarrak", 3, LEVEL .. " 48" },
		{ "n7272", 52.2, 23.25, 1, "ZulFarrak", 4, LEVEL .. " 45-46" },
		{ "n7271", 43.7, 15.45, 1, "ZulFarrak", 5, LEVEL .. " 46" },
		{ "n7796", 31.5, 18.1, 1, "ZulFarrak", 7, LEVEL .. " 45-46|nSpawns at the end of|nthe pyramid battle." },
		{ "n7275", 31.5, 12.1, 1, "ZulFarrak", 8, LEVEL .. " 47|nSpawns at the end of the|npyramid battle." },
		{ "n10081", 36, 13, 1, "ZulFarrak", 9, LEVEL .. ' 45 L["Rare Elite"]|nVarious spawn locations.' },
		{ "n7274", 23.5, 15.8, 1, "ZulFarrak", 15, LEVEL .. " 46" },
		{ "n7604", 29.1, 15, 1, "ZulFarrak", 10, LEVEL .. " 45" },
		{ "n7795", 34.2, 35.4, 1, "ZulFarrak", 16, LEVEL .. " 46" },
		{ "Oo141832", 32.4, 38.5, 1, "ZulFarrak", 0, "Activate to summon n7273.|nRequires i9240." },
		{ "n7273", 31, 36.1, 1, "ZulFarrak", 17, LEVEL .. " 46|nBang the o141832 to summon.|nRequires i9240." },
		{ "n7267", 41.8, 29.5, 1, "ZulFarrak", 19, LEVEL .. " 48" },
		{ "n10082", 51.6, 32.5, 1, "ZulFarrak", 21, LEVEL .. ' 45 L["Rare Elite"]' },
		{ "n10080", 51.7, 37.1, 1, "ZulFarrak", 0, LEVEL .. ' 45 L["Rare Elite"]' },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "ZulFarrak", 24 },
	},
	[229] = {
		{ "!n10296", 46.3, 35.1, 4, "BlackrockSpireUpper", 1, "Starts q4742.|nRequires i12219|nto start the quest." },
		{ "!n10799", 54.7, 37.6, 3, "BlackrockSpireLower", 0, "Starts q4867." },
		{ "Lo175886", 66.9, 50.6, 3, "BlackrockSpireLower", 8, "Contains i12533.|nUsed to summon n10584." },
		{ "n10263", 65.8, 36, 3, "BlackrockSpireLower", 32, LEVEL .. ' 56-57 L["Rare Elite"]|nLow chance of spawning from|nn9257 portals.' },
		{ "n9219", 45, 50.8, 3, "BlackrockSpireLower", 9, LEVEL .. ' 57 L["Rare Elite"]' },
		{ "n9196", 34.9, 48.7, 3, "BlackrockSpireLower", 10, LEVEL .. " 59" },
		{ "n9218", 37.2, 53.9, 3, "BlackrockSpireLower", 11, LEVEL .. ' 58 L["Rare Elite"]' },
		{ "n9217", 41.4, 49.3, 3, "BlackrockSpireLower", 12, LEVEL .. ' 58 L["Rare Elite"]' },
		{ "n9236", 54.8, 61.1, 2, "BlackrockSpireLower", 13, LEVEL .. " 58" },
		{ "Lo175949", 54.8, 63.5, 2, "BlackrockSpireLower", 0, "Contains i12740|nfor q4788." },
		{ "!n10257", 62.6, 46.8, 2, "BlackrockSpireLower", 0, "Starts q5001." },
		{ "n9237", 51.8, 48.2, 1, "BlackrockSpireLower", 16, LEVEL .. " 59" },
		{ "Lo175950", 53.1, 46.9, 1, "BlackrockSpireLower", 0, "Contains i12741|nfor q4788." },
		{ "!o176090", 41.4, 47.9, 1, "BlackrockSpireLower", 21, "Starts q5103.|nRequires 275 Blacksmithing." },
		{ "n9596", 46.5, 56.1, 1, "BlackrockSpireLower", 22, LEVEL .. ' 59 L["Rare Elite"]' },
		{ "n10596", 61.1, 65.2, 2, "BlackrockSpireLower", 23, LEVEL .. " 59" },
		{ "n10376", 53.4, 66.1, 2, "BlackrockSpireLower", 24, LEVEL .. ' 60 L["Rare Elite"]' },
		{ "n10584", 44.9, 48.63, 4, "BlackrockSpireLower", 26, LEVEL .. ' 60 L["Rare Elite"]|nRequires i12533 &|ni12534 to summon.' },
		{ "n9736", 53.5, 74.4, 5, "BlackrockSpireLower", 27, LEVEL .. " 59" },
		{ "n10220", 37.6, 73.53, 5, "BlackrockSpireLower", 28, LEVEL .. " 59" },
		{ "n10268", 37.6, 70.3, 5, "BlackrockSpireLower", 29, LEVEL .. " 60|nSpawns after killing|nn10220." },
		{ "n9718", 33.6, 58.6, 5, "BlackrockSpireLower", 30, LEVEL .. ' 59 L["Rare Elite"]' },
		{ "n9568", 56.9, 53.4, 6, "BlackrockSpireLower", 31, LEVEL .. " 60" },
		{ "n16080", 51.8, 51.7, 1, "BlackrockSpireLower", 17, LEVEL .. " 60|nRequires i22057 to|nsummon in n9237's room." },
		{ "n9816", 29.9, 23.8, 6, "BlackrockSpireUpper", 6 },
		{ "Oo175245", 38.5, 33.9, 6, "BlackrockSpireUpper", 8, "Activate the pillar to summon five waves|nof enemies and n10264." },
		{ "Lo175385", 32.5, 35.6, 6, "BlackrockSpireUpper", 0, "Contains i12358|nfor q4768." },
		{ "Lo175382", 34.4, 35.6, 6, "BlackrockSpireUpper", 0, "Contains i12352|nfor q4764." },
		{ "n10264", 30.8, 35.6, 6, "BlackrockSpireUpper", 7, LEVEL .. " 60|nSpawns after activating|no175245." },
		{ "n10509", 34.7, 22.8, 7, "BlackrockSpireUpper", 11, LEVEL .. ' 59 L["Rare Elite"]' },
		{ "n10899", 28.4, 21, 7, "BlackrockSpireUpper", 12, LEVEL .. " 61" },
		{ "Lo175970", 28.4, 24.2, 7, "BlackrockSpireUpper", 12, "Contains i12806|nfor q5127.|nRequires 280 Blacksmithing." },
		{ "n10339", 48.1, 19, 7, "BlackrockSpireUpper", 14, LEVEL .. " 62" },
		{ "n10429", 48.1, 22.4, 7, "BlackrockSpireUpper", 13 },
		{ "!n10740", 48, 34.8, 7, "BlackrockSpireUpper", 0, "Starts q5160." },
		{ "n10430", 63.7, 27.5, 7, "BlackrockSpireUpper", 16 },
		{ "!n10776", 63.5, 37.8, 7, "BlackrockSpireUpper", 0, "Starts q5047.|nSpawns after skinning n10430.|nRequires 300 Skinning & i12709." },
		{ "n10363", 34.6, 43.9, 7, "BlackrockSpireUpper", 19 },
		{ "!o179880", 33.1, 38.9, 7, "BlackrockSpireUpper", 0, "Ends q7761." },
		{ "n16042", 60.8, 38, 7, "BlackrockSpireUpper", 17, "Requires i22057|nto summon." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3, 4}, "BlackrockSpireLower", 34 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {5, 6, 7}, "BlackrockSpireUpper", 23 },
	},
	[230] = {
		{ "n9025", 55.5, 58.9, 1, "BlackrockDepths", 5, LEVEL .. " 51" },
		{ "!A n9021", 51.5, 71.8, 1, "BlackrockDepths", 0, "Ends q4341." },
		{ "!H n9020", 49.2, 76.2, 1, "BlackrockDepths", 0, "Ends q3981." },
		{ "!A n9023", 52.6, 81.3, 1, "BlackrockDepths", 0, "Ends q4241." },
		{ "n9018 ", 47, 81.1, 1, "BlackrockDepths", 9, LEVEL .. " 52" },
		{ 'L["Ring of the Law"]', 50, 55.5, 1, "BlackrockDepths", {11, 12, 13, 14, 15, 16}, "n9027, n9028,|nn9029, n9030,|nn9031 & n9032." },
		{ 'L["Ring of the Law"]', 50, 79.1, 2, "BlackrockDepths", {11, 12, 13, 14, 15, 16}, "n9027, n9028,|nn9029, n9030,|nn9031 & n9032." },
		{ "n16059", 52.2, 55.5, 1, "BlackrockDepths", 17, LEVEL .. " 60|nRequires i21986|nto summon." },
		{ "n9319", 50, 52.2, 1, "BlackrockDepths", 27, 'Level 52|nUnder the L["Ring of the Law"].' },
		{ "!o164689", 52, 84.9, 2, "BlackrockDepths", 30, "Ends q3802." },
		{ "n9024", 53.5, 84.9, 2, "BlackrockDepths", 31, LEVEL .. " 52" },
		{ "Oo160845", 60.9, 60.6, 2, "BlackrockDepths", 32, "Requires i11197 to open." },
		{ "n9041 & n9042", 58.9, 57.8, 2, "BlackrockDepths", 33, LEVEL .. " 55-56" },
		{ "n9056", 62.7, 18.3, 1, "BlackrockDepths", 36, LEVEL .. " 54" },
		{ "n9017", 56, 27.3, 1, "BlackrockDepths", 37, LEVEL .. " 55" },
		{ "Oo172911", 57.7, 27.3, 1, "BlackrockDepths", 0 },
		{ "n9016", 25.3, 46.5, 1, "BlackrockDepths", 39, LEVEL .. " 54" },
		{ "Oo161460", 40.7, 77.2, 2, "BlackrockDepths", 0, "Requires i11000 to unlock." },
		{ "n9033", 36.2, 72.8, 2, "BlackrockDepths", 41, LEVEL .. " 57" },
		{ "n8983", 36, 57, 2, "BlackrockDepths", 42, LEVEL .. " 57" },
		{ "Oo179552", 37.6, 57.6, 2, "BlackrockDepths", 69, "Teaches i18232.|nRequires 300 Engineering." },
		{ "Lo173232", 34.1, 69.1, 2, "BlackrockDepths", 67, "Various spawn locations." },
		{ "A Oo164911", 47.3, 50.9, 2, "BlackrockDepths", 45, "Destroy to summon n9537|nfor q4126." },
		{ 'L["The Grim Guzzler"]', 49.3, 55.9, 2, "BlackrockDepths", 45 },
		{ "!n9503", 50.6, 53, 2, "BlackrockDepths", 0, "Starts q4295." },
		{ "!n9500", 49, 58.8, 2, "BlackrockDepths", 0, "Starts q4201." },
		{ "n9156", 53.4, 42.7, 2, "BlackrockDepths", 53, LEVEL .. " 57" },
		{ "n8923", 48.6, 31, 2, "BlackrockDepths", 54, LEVEL .. ' 57 L["Rare Elite"]' },
		{ 'L["The Seven Dwarves"]', 52.9, 21.6, 2, "BlackrockDepths", 57, LEVEL .. " 55-57|nTalk to n9039 to|nstart the encounter." },
		{ "!o164869", 53.5, 24.4, 2, "BlackrockDepths", 0, "Starts q4083.|nTalk to n9037 to spawn|nthe o164869.|nRequires 230 Blacksmithing." },
		{ "Oo174745", 71, 14.6, 2, "BlackrockDepths", 58, "Requires i11885 dropped|nby n9956.|nLight both braziers to open the gates." },
		{ "Oo174745", 71, 5.8, 2, "BlackrockDepths", 58, "Requires i11885 dropped|nby n9956.|nLight both braziers to open the gates." },
		{ "n9938", 79.3, 10.2, 2, "BlackrockDepths", 59, LEVEL .. " 57" },
		{ "n9019", 90.6, 10.3, 2, "BlackrockDepths", 60, LEVEL .. " 59" },
		{ "n8929", 90.6, 7.3, 2, "BlackrockDepths", 61, LEVEL .. " 58|n!A Ends q4362.|n!H Ends q4003." },
		{ "Lo179553", 68.5, 32.3, 2, "BlackrockDepths", 0, "Contains i18412 for|nq7848." },
		{ "Oo174045", 66.5, 25.2, 2, "BlackrockDepths", 0 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2}, "BlackrockDepths", 69 },
	},
	[249] = {
		{ "n10184", 66.5, 27.175, 1, "OnyxiasLair", 6 },
	},
	[289] = {
		{ "n14861", 79, 47, 1, "Scholomance", 10, LEVEL .. " 61" },
		{ "Lo176486", 84.2, 38.5, 1, "Scholomance", 0, "Contains i13450|nfor q5343." },
		{ "Oo175564", 49, 3.7, 2, "Scholomance", 0, "Requires i13523 to|nsummon n10506." },
		{ "n10506", 49, 9.2, 2, "Scholomance", 12, LEVEL .. " 60|nActivate o175564 to summon." },
		{ "n10503", 53.5, 12.8, 3, "Scholomance", 13, LEVEL .. " 61" },
		{ "Oo180794", 55.8, 12.8, 3, "Scholomance", 13, "Dropped by n10503.|nTeaches i21341.|nRequires 280 Tailoring." },
		{ "Oo177385", 50.2, 25.8, 3, "Scholomance", 0, "Activate to open the door|nto the o176944." },
		{ "Lo176487", 32.4, 48.6, 2, "Scholomance", 0, "Contains i13451|nfor q5343." },
		{ "n14695", 35.7, 41.7, 2, "Scholomance", 16, LEVEL .. " 60|nScourge Invasion" },
		{ "n11622", 31.3, 56.8, 3, "Scholomance", 17, LEVEL .. " 61" },
		{ "n14516", 35.7, 56.8, 3, "Scholomance", 18, LEVEL .. " 62|nRequires i18746|nto summon." },
		{ "Lo176944", 47.7, 50.8, 2, "Scholomance", 0, },
		{ "n10433", 43.8, 56, 2, "Scholomance", 19, LEVEL .. " 58" },
		{ "n10432", 47.6, 58.3, 2, "Scholomance", 20, LEVEL .. " 60" },
		{ "n10508", 39.9, 71.2, 4, "Scholomance", 21, LEVEL .. " 62" },
		{ "n16118", 43.3, 71.2, 4, "Scholomance", 23, LEVEL .. " |nRequires i22052|nto summon." },
		{ "Lo175965", 43.1, 75.7, 4, "Scholomance", 0, "Contains i12736|nfor q5067." },
		{ "!o176484", 37, 75.4, 4, "Scholomance", 0, "Contains i13471|nfor q5343." },
		{ "n10505", 71.8, 61.9, 3, "Scholomance", 24, LEVEL .. " 60" },
		{ "n11261", 87.9, 40.35, 3, "Scholomance", 25, LEVEL .. " 60" },
		{ "n10901", 71.6, 19.6, 3, "Scholomance", 26, LEVEL .. " 60" },
		{ "n10507", 66.7, 42.6, 4, "Scholomance", 27, LEVEL .. " 60" },
		{ "n10504", 78.3, 26.25, 4, "Scholomance", 28, LEVEL .. " 60" },
		{ "Lo176485", 83.4, 25.3, 4, "Scholomance", 0, "Contains i13448|nfor q5343." },
		{ "n10502", 66.4, 13.4, 4, "Scholomance", 30, LEVEL .. " 60" },
		{ "n1853", 66.7, 26.8, 4, "Scholomance", 31, LEVEL .. " 61" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3, 4}, "Scholomance", 36 },
	},
	[309] = {
		{ "n14517", 38.9, 64.55, 1, "ZulGurub", 5 },
		{ "n14507", 50.3, 47.8, 1, "ZulGurub", 6 },
		{ "!n15042", 55.7, 48.8, 1, "ZulGurub", 7, "Class leg & head enchant quests." },
		{ "n14510", 48.2, 69.1, 1, "ZulGurub", 8 },
		{ "n11382", 61.6, 61.2, 1, "ZulGurub", 9 },
		{ 'L["Edge of Madness"]', 59, 40.7, 1, "ZulGurub", {12, 13, 14, 15}, "n15082, n15083,|nn15084 & n15085." },
		{ "!o180366", 54, 28.9, 1, "ZulGurub", 0, "Starts q8227." },
		{ "Oo180369", 52.7, 29.6, 1, "ZulGurub", 23, "Contains i19975.|nRequires 300+ fishing.|nVarious spawn locations." },
		{ "n15114", 55.3, 31.6, 1, "ZulGurub", 16, "Requires i19974 and|n5 i19975 to summon." },
		{ "n14509", 63.6, 30.6, 1, "ZulGurub", 17 },
		{ "n14515", 47.2, 18.2, 1, "ZulGurub", 20 },
		{ "n11380", 31.3, 21.85, 1, "ZulGurub", 21 },
		{ "n14834", 49.3, 34.9, 1, "ZulGurub", 22 },
		{ "Lo180228", 59.2, 36.3, 1, "ZulGurub", 24, "Contains i19727 and|nclass i19815s.|nVarious spawn locations." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "ZulGurub", 26 },
	},
	[329] = {
		{ "n10393", 85.6, 34.1, 1, "Stratholme", 8, LEVEL .. ' 58 L["Rare Elite"]|nVarious spawn locations.' },
		{ "Oo176248", 53.2, 60.2, 1, "Stratholme", 0, "Spawns n11058 when opened." },
		{ "n11082", 57.1, 62.2, 1, "Stratholme", 9, LEVEL .. " 57" },
		{ "n11058", 56.3, 59, 1, "Stratholme", 10, LEVEL .. " 61|nSpawns after opening|no176248. " },
		{ "n16387", 79.4, 31.3, 1, "Stratholme", 11, "Requires i22737|nto summon." },
		{ "n14684", 79.5, 14.3, 1, "Stratholme", 12, LEVEL .. " 60|nScourge Invasion" },
		{ "n10558", 59.1, 23.5, 1, "Stratholme", 13, LEVEL .. " 57|nVarious spawn locations." },
		{ "n10516", 72.7, 17.8, 1, "Stratholme", 14, LEVEL .. " 57" },
		{ "n10808", 38.3, 33.25, 1, "Stratholme", 16, LEVEL .. " 58|nSpawns after clearing|nthe Crusaders' Square." },
		{ "n11032", 29.5, 35.85, 1, "Stratholme", 0, LEVEL .. " 60" },
		{ "Lo176112", 30.6, 38.15, 1, "Stratholme", 18, "Contains i12845|nfor q5122.|nNext to n11032." },
		{ "n11120", 11.4, 41.8, 1, "Stratholme", 19, LEVEL .. " 60|nSpawns after opening|no176325." },
		{ "Lo176325", 13.4, 41.8, 1, "Stratholme", 20, "Spawns n11120|nafter opening." },
		{ "n10997", 4.2, 44.8, 1, "Stratholme", 21, LEVEL .. " 60" },
		{ "n10811", 26.9, 65.8, 1, "Stratholme", 22, LEVEL .. " 60" },
		{ "Lo177287", 28, 68, 1, "Stratholme", 0, "Contains i14679|nfor q5848.|nNext to n10811." },
		{ "n10813", 20.2, 72, 1, "Stratholme", 24 },
		{ "n16102 & n16101", 22.8, 72, 1, "Stratholme", 25, "Requires i22057|nto summon." },
		{ "n10435", 63.8, 65.45, 2, "Stratholme", 26, LEVEL .. " 58" },
		{ "!n10917", 67, 63.9, 2, "Stratholme", 0, "Starts q5122." },
		{ "n10809", 60, 24.2, 2, "Stratholme", 28, LEVEL .. ' 60 L["Rare Elite"]|nPatrols The Gauntlet.' },
		{ "n10436", 73.7, 40.7, 2, "Stratholme", 29, LEVEL .. " 59" },
		{ "n11121", 73.7, 46, 2, "Stratholme", 30, LEVEL .. " 61-62|nSpawns after opening|no176327." },
		{ "Lo176327", 71.9, 46, 2, "Stratholme", 31, "Spawns n11121|nafter opening." },
		{ "n10437", 56.6, 40.6, 2, "Stratholme", 32, LEVEL .. " 60" },
		{ "n10438", 66.9, 19.05, 2, "Stratholme", 33, LEVEL .. " 61" },
		{ "n10439", 44.8, 17.6, 2, "Stratholme", 34, LEVEL .. " 61" },
		{ "n10440", 38.7, 18, 2, "Stratholme", 35, LEVEL .. " 62" },
		{ "Oo176353", 53.6, 62.8, 1, "Stratholme", 0, "Requires i13307|nto open." },
		{ "Oo176352", 61.8, 45.7, 1, "Stratholme", 0, "Requires i13306|nto open." },
		{ "Oo176346", 69.1, 22.3, 1, "Stratholme", 0, "Requires i13302|nto open." },
		{ "Oo176350", 79, 27.9, 1, "Stratholme", 0, "Requires i13304|nto open." },
		{ "Oo176351", 66.7, 69.4, 2, "Stratholme", 0, "Requires i13305|nto open." },
		{ "Oo176349", 35.5, 29.5, 1, "Stratholme", 0, "Requires i13303|nto open." },
		{ "n11143", 63.8, 46.7, 1, "Stratholme", 43, LEVEL .. " 60|nSpawns at the location of|nthe third opened postbox." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2}, "Stratholme", 45 },
	},
	[349] = {
		{ "n13738", 39.6, 23.1, 1, "Maraudon", 5, LEVEL .. " 47|nPatrols the cavern.|nUse i17757 on the|nn12243 to engage." },
		{ "n13282", 35.5, 8.9, 1, "Maraudon", 6, LEVEL .. " 48" },
		{ "n12258", 16.2, 30, 1, "Maraudon", 7, LEVEL .. " 48" },
		{ "n13739", 50, 46, 1, "Maraudon", 8, LEVEL .. " 46|nPatrols the grotto.|nUse i17757 on the|nn12242 to engage." },
		{ "n12236", 37.4, 62.4, 1, "Maraudon", 9, LEVEL .. " 47" },
		{ "n12237", 23.3, 62.1, 1, "Maraudon", 10, LEVEL .. ' 48 L["Rare Elite"]' },
		{ "n12225", 24.3, 12.2, 2, "Maraudon", 11, LEVEL .. " 49" },
		{ "!n13716", 26.4, 12.2, 2, "Maraudon", 0, "Ends q7044.|nSpawns after killing n12225." },
		{ "n12203", 40.7, 43.1, 2, "Maraudon", 12, LEVEL .. " 50" },
		{ "n13601", 47.9, 60.3, 2, "Maraudon", 13, LEVEL .. " 50" },
		{ "n13596", 40.7, 71.75, 2, "Maraudon", 14, LEVEL .. " 50" },
		{ "n12201", 25.7, 69.15, 2, "Maraudon", 15, LEVEL .. " 51" },
		{ "!n12238", 23.6, 69.15, 2, "Maraudon", 0, "Starts q7066.|nSpawns after killing|nn12201." },
	},
	[389] = {
		{ "!H n11834", 54.7, 33.55, 1, "RagefireChasm", 0, "Ends q5722." },
		{ "n11517", 55.8, 33.55, 1, "RagefireChasm", 0, LEVEL .. " 16" },
		{ "n11520", 40.4, 50.75, 1, "RagefireChasm", 4, LEVEL .. " 16" },
		{ "n11518", 33.9, 71.75, 1, "RagefireChasm", 5, LEVEL .. " 16" },
		{ "n11519", 41.1, 76.45, 1, "RagefireChasm", 0, LEVEL .. " 16" },
	},
	[409] = {
		{ "n12118", 65.1, 33.3, 1, "MoltenCore", 6 },
		{ "n11982", 68.1, 21, 1, "MoltenCore", 7 },
		{ "n12259", 32.9, 42.9, 1, "MoltenCore", 8 },
		{ "n12057", 30.6, 61.5, 1, "MoltenCore", 9 },
		{ "n12264", 54.6, 74.5, 1, "MoltenCore", 10 },
		{ "n12056", 51.9, 68.3, 1, "MoltenCore", 11 },
		{ "n11988", 67.8, 51.5, 1, "MoltenCore", 12 },
		{ "n12098", 81.8, 73, 1, "MoltenCore", 13 },
		{ "n12018", 82.9, 57.9, 1, "MoltenCore", 14 },
		{ "n11502", 55.2, 47.55, 1, "MoltenCore", 15 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "MoltenCore", 17 },
	},
	[429] = {
		{ "!n14354", 12.2, 27.2, 5, "DireMaulEast", 7, LEVEL .. " 57|nTalk to start the chase." },
		{ "n14354", 74.9, 39.4, 5, "DireMaulEast", 7, LEVEL .. " 57" },
		{ "n11490", 56.9, 65.05, 6, "DireMaulEast", 8, LEVEL .. " 57" },
		{ "n13280", 53, 62.7, 6, "DireMaulEast", 9, LEVEL .. " 57" },
		{ "n14327", 43.4, 41.9, 5, "DireMaulEast", 10, LEVEL .. " 57" },
		{ "n11492", 55.8, 25.25, 6, "DireMaulEast", 13, LEVEL .. " 58" },
		{ "n16097", 58, 25.25, 6, "DireMaulEast", 14, LEVEL .. " 59|nRequires i22057|nto summon." },
		{ "Lo179559", 54.2, 23, 6, "DireMaulEast", 15, "Contains i18501|nfor q5526." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {5, 6}, "DireMaulEast", 18 },
		{ "!n14358", 47.8, 47.1, 2, "DireMaulWest", 0, "Starts q7461." },
		{ "n11489", 33, 46.9, 2, "DireMaulWest", 7, LEVEL .. " 60" },
		{ "n11488", 20.6, 68.75, 2, "DireMaulWest", 9, LEVEL .. " 60" },
		{ "n11487", 33.4, 39.3, 3, "DireMaulWest", 11, LEVEL .. " 60" },
		{ "n11467", 31.8, 12.5, 3, "DireMaulWest", 12, LEVEL .. ' 59 L["Rare Elite"]' },
		{ "n11496", 34.6, 50.4, 4, "DireMaulWest", 13, LEVEL .. " 61" },
		{ "n14506", 37.6, 50.4, 4, "DireMaulWest", 14, LEVEL .. " 62|nRequires i18663, i18629|n& i18670 to summon." },
		{ "n11486", 61.5, 20.5, 4, "DireMaulWest", 15, LEVEL .. " 61" },
		{ "Lo179545", 57.5, 23.5, 4, "DireMaulWest", 0, "Contains i18336|nfor q7703." },
		{ "Oo179544", 71.9, 15.1, 4, "DireMaulWest", 0, "Objective of q7482." },
		{ "n14690", 27.4, 78.1, 3, "DireMaulWest", 17, LEVEL .. " 60|nScourge Invasion" },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {2, 3, 4}, "DireMaulWest", 28 },
		{ "n14326", 68.7, 66.5, 1, "DireMaulNorth", 7, LEVEL .. " 58-59" },
		{ "n14322", 60.3, 60.1, 1, "DireMaulNorth", 8, LEVEL .. " 59" },
		{ "n14321", 49, 68.6, 1, "DireMaulNorth", 9, LEVEL .. " 59" },
		{ "Lo179516", 49, 70.8, 1, "DireMaulNorth", 9, "Contains i18266." },
		{ "!n14338", 28.2, 48.3, 1, "DireMaulNorth", 10, "Starts q5518." },
		{ "Lo179501", 28.2, 46.3, 1, "DireMaulNorth", 10, "Spawns after freeing n14338." },
		{ "n14323", 26.1, 50.3, 1, "DireMaulNorth", 11, LEVEL .. " 59" },
		{ "n14325", 31.6, 43.9, 1, "DireMaulNorth", 12, LEVEL .. " 61" },
		{ "n11501", 31.5, 23.4, 1, "DireMaulNorth", 13, LEVEL .. " 62" },
		{ "n14324", 29.4, 23.4, 1, "DireMaulNorth", 14, LEVEL .. " 60" },
		{ "Lo179564", 31.5, 25.5, 1, "DireMaulNorth", 27, "Spawns after completing|nthe Tribute Run." },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "DireMaulNorth", 25 },
	},
	[469] = {
		{ "n12435", 41.2, 53.1, 1, "BlackwingLair", 5 },
		{ "n13020", 32.8, 24.4, 1, "BlackwingLair", 6 },
		{ "n12017", 49.6, 54.4, 3, "BlackwingLair", 7 },
		{ "n11983", 45.7, 37.8, 3, "BlackwingLair", 8 },
		{ "n14601", 34.5, 18.7, 3, "BlackwingLair", 10 },
		{ "n11981", 35, 32.9, 4, "BlackwingLair", 11 },
		{ "n14020", 38.9, 63.5, 4, "BlackwingLair", 12 },
		{ "n11583", 69.4, 63.9, 4, "BlackwingLair", 13 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3, 4}, "BlackwingLair", 17 },
		{ "Oo180666", 31.1, 41.1, 3, "BlackwingLair", 0, "Creates i21109|nfor q8620." },
	},
	[509] = {
		{ "n15348", 55.3, 31.45, 1, "TheRuinsofAhnQiraj", 3 },
		{ "!n15471", 54.4, 34.1, 1, "TheRuinsofAhnQiraj", 4, "Appears after killing n15348." },
		{ "n15341", 57.8, 43.45, 1, "TheRuinsofAhnQiraj", 6 },
		{ "n15341's Army", 60.8, 43.45, 1, "TheRuinsofAhnQiraj", 7, "n15391, n15392, n15389,|nn15390, n15386, n15388|n& n15385" },
		{ "n15340", 32.5, 32.15, 1, "TheRuinsofAhnQiraj", 14 },
		{ "n15370", 69.1, 54.65, 1, "TheRuinsofAhnQiraj", 15 },
		{ "n15369", 61, 79.2, 1, "TheRuinsofAhnQiraj", 16 },
		{ "n15339", 42.6, 60.95, 1, "TheRuinsofAhnQiraj", 17 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, 1, "TheRuinsofAhnQiraj", 20 },
	},
	[531] = {
		{ "n15263", 45.3, 45.3, 1, "TheTempleofAhnQiraj", 3 },
		{ "!n15502, n15504 & n15503", 58.9, 60.2, 1, "TheTempleofAhnQiraj", 0, "Tier 2.5 set quests & q8579." },
		{ 'L["The Bug Family"]', 28.1, 43.65, 2, "TheTempleofAhnQiraj", 4, "n15543, n15544 & n15511" },
		{ "n15516", 43.95, 29.55, 2, "TheTempleofAhnQiraj", 8 },
		{ "n15510", 61.45, 19.9, 2, "TheTempleofAhnQiraj", 9 },
		{ "n15299", 71.3, 15.8, 2, "TheTempleofAhnQiraj", 10 },
		{ "n15509", 42.9, 44.025, 2, "TheTempleofAhnQiraj", 11 },
		{ 'L["The Twin Emperors"]', 60, 61.5, 2, "TheTempleofAhnQiraj", 12, "n15276 & n15275" },
		{ "n15517", 30, 71.6, 2, "TheTempleofAhnQiraj", 15 },
		{ "!n15380, n15379 & n15378", 50.2, 74.1, 3, "TheTempleofAhnQiraj", 0, "Imperial Qiraji weapon quests & q8801." },
		{ "n15727", 56.3, 55.2, 3, "TheTempleofAhnQiraj", 16 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3}, "TheTempleofAhnQiraj", 24 },
	},
	[533] = {
		{ "n16028", 53.4, 36.9, 1, "Naxxramas", 7 },
		{ "n16028", 42.6, 23.3, 5, "Naxxramas", 7 },
		{ "n15931", 61, 46.25, 1, "Naxxramas", 8 },
		{ "n15931", 47, 28.8, 5, "Naxxramas", 8 },
		{ "n15932", 45.4, 38.9, 1, "Naxxramas", 9 },
		{ "n15932", 38.4, 24.7, 5, "Naxxramas", 9 },
		{ "n15928", 26.2, 13, 1, "Naxxramas", 10 },
		{ "n15928", 27.7, 10.5, 5, "Naxxramas", 10 },
		{ "n15956", 30.3, 41.2, 2, "Naxxramas", 12 },
		{ "n15956", 54.8, 25.9, 5, "Naxxramas", 12 },
		{ "n15953", 43.5, 31.8, 2, "Naxxramas", 13 },
		{ "n15953", 62, 20.6, 5, "Naxxramas", 13 },
		{ "n15952", 67.8, 13.6, 2, "Naxxramas", 14 },
		{ "n15952", 75.5, 10.6, 5, "Naxxramas", 14 },
		{ "n15954", 34.3, 49.65, 4, "Naxxramas", 16 },
		{ "n15954", 56.3, 65.1, 5, "Naxxramas", 16 },
		{ "n15936", 49.3, 40.2, 4, "Naxxramas", 17 },
		{ "n15936", 65.3, 59.4, 5, "Naxxramas", 17 },
		{ "n16011", 75, 25.1, 4, "Naxxramas", 18 },
		{ "n16011", 80.8, 50.2, 5, "Naxxramas", 18 },
		{ "n16061", 42.2, 40.2, 3, "Naxxramas", 20 },
		{ "n16061", 36.1, 59.3, 5, "Naxxramas", 20 },
		{ "n16060", 66.7, 52.6, 3, "Naxxramas", 21 },
		{ "n16060", 51.2, 66.8, 5, "Naxxramas", 21 },
		{ 'L["The Four Horsemen"]', 30, 67.6, 3, "Naxxramas", 22 },
		{ 'L["The Four Horsemen"]', 28.7, 76, 5, "Naxxramas", 22 },
		{ "n15989", 55.9, 59.3, 6, "Naxxramas", 28 },
		{ "n15990", 36.2, 19.95, 6, "Naxxramas", 29 },
		{ 'E L L["Trash Mobs"]', 98, 1.4, {1, 2, 3, 4, 5, 6}, "Naxxramas", 31 },
	},
}

-- Floor transitions for dungeons with multiple floors.
--
-- Coordinate crossing:
-- The player must cross a world-coordinate threshold in the specified direction.
--
-- Primary axes (one required, two supported; if two are given both must be
-- crossed simultaneously for the transition to fire):
--   x + xDir   cross a world X threshold
--   y + yDir   cross a world Y threshold
--   z + zDir   cross a world Z threshold
--
-- Direction values (xDir / yDir / zDir), default "gt" if omitted:
--   "gt"   fires when prev <= threshold and cur > threshold
--   "lt"   fires when prev >= threshold and cur < threshold
--   "eq"   fires when cur is within 0.01 of threshold
--
-- Bounding region (all optional, checked at crossing time):
--   xMin, xMax   world X must be within this range
--   yMin, yMax   world Y must be within this range
--   zMin, zMax   world Z must be within this range
--
-- Subzone name
-- subzone can serve as either a trigger or a condition, controlled by the
-- optional subzoneMode field.
--
-- subzoneMode="trigger" (default when subzoneMode is absent):
--   Fires on ZONE_CHANGED/ZONE_CHANGED_INDOORS when the minimap or subzone
--   text matches the given string. No coordinate fields are used.
--   Spaces and apostrophe variants are normalised automatically.
--
-- subzoneMode="condition":
--   Acts as an additional bounding guard on a coordinate crossing entry.
--   The transition only fires if the player is currently in the named subzone
--   at the moment the coordinate threshold is crossed. Combine with x/y/z
--   crossing fields as normal.
--
--   subzone		the subzone string to match
--   subzoneMode	"trigger" (default) or "condition"
--
-- Shared fields:
-- fromFloor (optional): only trigger when currently on this floor.
-- toFloor (required): the floor to switch to.
--
-- Examples:
--	{ fromFloor=1, toFloor=2, x=150.0, xDir="lt", yMin=-567, yMax=-520 },
--	{ fromFloor=2, toFloor=1, x=150.0, xDir="gt", yMin=-567, yMax=-520 },
--
--	{ fromFloor=1, toFloor=2, x=150.0, xDir="lt", y=-540.0, yDir="gt" },
--	{ fromFloor=2, toFloor=1, x=150.0, xDir="gt", y=-540.0, yDir="lt" },
--
--	{ fromFloor=1, toFloor=2, subzone="The Reliquary" },
--	{ fromFloor=2, toFloor=1, subzone="Chamber of Summoning" },
--
--	{ fromFloor=1, toFloor=2, y=100.0, yDir="gt", subzone="Launch Bay", subzoneMode="condition" },
--	{ fromFloor=2, toFloor=1, y=100.0, yDir="lt", subzone="Launch Bay", subzoneMode="condition" },
DMV_FloorTransitions = {
	[36] = {
		{ fromFloor=1, toFloor=2, subzone=L["Goblin Foundry"], subzoneMode="condition", z=24.38, zDir="lt" },
		{ fromFloor=2, toFloor=1, subzone=L["Goblin Foundry"], subzoneMode="condition", z=24.38, zDir="gt" },
	},
	[33] = {
		{ fromFloor=1, toFloor=2, y=2226.28, yDir="gt", xMin=-185, xMax=-170 },
		{ fromFloor=2, toFloor=1, y=2226.28, yDir="lt", xMin=-185, xMax=-170 },
		{ fromFloor=2, toFloor=1, z=90, zDir="gt", yMin=2295, yMax=2315 },
		{ fromFloor=1, toFloor=2, z=90, zDir="lt", yMin=2295, yMax=2315 },	
		{ fromFloor=2, toFloor=1, y=2299, yDir="gt", xMin=-291, xMax=-283, zMin=87, zMax=100 },
		{ fromFloor=1, toFloor=2, y=2299, yDir="lt", xMin=-291, xMax=-283, zMin=87, zMax=100 },		
		{ fromFloor=1, toFloor=7, x=-241, xDir="gt", yMin=2225, yMax=2235 },
		{ fromFloor=7, toFloor=1, x=-241, xDir="lt", yMin=2225, yMax=2235 },
		{ fromFloor=7, toFloor=1, z=90.8, zDir="lt", yMin=2150, yMax=2230 },
		{ fromFloor=1, toFloor=7, z=90.8, zDir="gt", yMin=2150, yMax=2230 },
		{ fromFloor=7, toFloor=1, z=90.8, zDir="lt", xMin=-250, xMax=-210 },
		{ fromFloor=1, toFloor=7, z=90.8, zDir="gt", xMin=-250, xMax=-210 },
		{ fromFloor=7, toFloor=3, z=106.8, zDir="gt" },
		{ fromFloor=3, toFloor=7, z=101.5, zDir="lt" },	
		{ fromFloor=3, toFloor=4, x=-182.2, xDir="gt", yMin=2170, yMax=2183, zMin=123, zMax=136 },
		{ fromFloor=4, toFloor=3, x=-182.2, xDir="lt", yMin=2170, yMax=2183, zMin=123, zMax=136 },
		{ fromFloor=4, toFloor=5, y=2185.5, yDir="lt", xMin=-175, xMax=-160, zMin=136, zMax=146 },
		{ fromFloor=5, toFloor=4, y=2185.5, yDir="gt", xMin=-175, xMax=-160, zMin=136, zMax=146 },
		{ fromFloor=5, toFloor=4, z=136, zDir="lt" },
		{ fromFloor=5, toFloor=6, y=2186, yDir="lt", zMin=148, zMax=162 },
		{ fromFloor=6, toFloor=5, y=2186, yDir="gt", zMin=148, zMax=162 },
	},
	[48] = {
		{ fromFloor=1, toFloor=2, x=-528.57, xDir="lt", yMin=-56, yMax=-32 },
		{ fromFloor=2, toFloor=1, x=-528.57, xDir="gt", yMin=-56, yMax=-32 },
		{ fromFloor=2, toFloor=3, subzone=L["The Forgotten Pool"] },
		{ fromFloor=3, toFloor=2, subzone=L["Moonshrine Ruins"] },
	},
	[90] = {
		{ fromFloor=1, toFloor=2, subzone=L["The Clean Zone"], subzoneMode="condition", z=-183, zDir="lt" },
		{ fromFloor=2, toFloor=1, subzone=L["The Clean Zone"], subzoneMode="condition", z=-183, zDir="gt" },
		{ fromFloor=2, toFloor=3, x=-632, xDir="lt", yMin=343, yMax=370 },
		{ fromFloor=3, toFloor=2, x=-632, xDir="gt", yMin=343, yMax=370 },
		{ fromFloor=3, toFloor=4, subzone=L["Engineering Labs"], subzoneMode="condition", z=-294.7347, zDir="lt" },
		{ fromFloor=4, toFloor=3, subzone=L["Engineering Labs"], subzoneMode="condition", z=-294.7347, zDir="gt" },
		{ fromFloor=4, toFloor=3, x=-673.2, xDir="gt", yMin=515, yMax=552 },
		{ fromFloor=3, toFloor=4, x=-673.2, xDir="lt", yMin=515, yMax=552 },
		{ fromFloor=2, toFloor=3, subzone=L["Launch Bay"], subzoneMode="condition", z=-251.83655, zDir="lt" },
		{ fromFloor=3, toFloor=2, subzone=L["Launch Bay"], subzoneMode="condition", z=-251.83655, zDir="gt" },
		{ fromFloor=1, toFloor=2, subzone=L["The Hall of Gears"], subzoneMode="condition", z=-183.92415, zDir="lt" },
		{ fromFloor=2, toFloor=1, subzone=L["The Hall of Gears"], subzoneMode="condition", z=-183.92415, zDir="gt" },
		{ fromFloor=1, toFloor=2, subzone=L["The Dormitory"], subzoneMode="condition", x=-618.5, xDir="gt", yMin=120, yMax=130 },
		{ fromFloor=2, toFloor=1, subzone=L["The Dormitory"], subzoneMode="condition", x=-618.5, xDir="lt", yMin=120, yMax=130 },
		{ fromFloor=1, toFloor=2, subzone=L["The Dormitory"], subzoneMode="condition", x=-619, xDir="gt", yMin=88, yMax=99 },
		{ fromFloor=2, toFloor=1, subzone=L["The Dormitory"], subzoneMode="condition", x=-619, xDir="lt", yMin=88, yMax=99 },
		{ toFloor=3, x=-733.6360, xDir="eq", y=1.8684, yDir="eq" },
		{ toFloor=3, x=-734.8, xDir="lt", yMin=-8, yMax=10, zMin=-251, zMax=236 },
	},
	[189] = {
		{ toFloor=2, x=253.6720, xDir="eq", y=-206.6240, yDir="eq" },
		{ toFloor=2, y=-206.63, yDir="lt", xMin=250, xMax=257 },
		{ toFloor=3, x=1608.1000, xDir="eq", y=-318.9190, yDir="eq" },
		{ toFloor=3, y=-318.93, yDir="lt", xMin=1603, xMax=1612 },
		{ toFloor=4, x=853.1790, xDir="eq", y=1319.1801, yDir="eq" },
		{ toFloor=4, y=1319.2, yDir="gt", xMin=848, xMax=857 },
	},
	[70] = {
		{ fromFloor=1, toFloor=2, subzone=L["Hall of the Crafters"], subzoneMode="condition", x=137.7, xDir="lt", yMin=220, yMax=240 },
		{ fromFloor=2, toFloor=1, subzone=L["Hall of the Crafters"], subzoneMode="condition", x=137.7, xDir="gt", yMin=220, yMax=240 },
	},
	[349] = {
		{ fromFloor=1, toFloor=2, y=-1, yDir="gt", xMin=800, xMax=860 },
		{ fromFloor=2, toFloor=1, y=-1, yDir="lt", xMin=800, xMax=860 },
	},
	[289] = {
		{ fromFloor=1, toFloor=2, z=116.33915, zDir="lt", yMin=61, yMax=110 },
		{ fromFloor=2, toFloor=1, z=116.33915, zDir="gt", yMin=61, yMax=110 },
		{ fromFloor=1, toFloor=2, subzone=L["Chamber of Summoning"] },
		{ fromFloor=2, toFloor=1, subzone=L["The Reliquary"] },
		{ fromFloor=2, toFloor=3, y=182.23, yDir="lt", xMin=235, xMax=247 },
		{ fromFloor=3, toFloor=2, y=182.23, yDir="gt", xMin=235, xMax=247 },
		{ fromFloor=2, toFloor=3, subzone=L["The Great Ossuary"], subzoneMode="condition", z=101.3076, zDir="lt" },
		{ fromFloor=3, toFloor=2, subzone=L["The Great Ossuary"], subzoneMode="condition", z=101.3076, zDir="gt" },
		{ fromFloor=2, toFloor=4, x=91.1, xDir="lt", yMin=92, yMax=107 },
		{ fromFloor=4, toFloor=2, x=91.1, xDir="gt", yMin=92, yMax=107 },
		{ fromFloor=2, toFloor=3, y=58.1, yDir="lt", xMin=130, xMax=141 },
		{ fromFloor=3, toFloor=2, y=58.1, yDir="gt", xMin=130, xMax=141 },
		{ fromFloor=3, toFloor=4, subzone=L["Headmaster's Study"], subzoneMode="condition", z=82.25385, zDir="lt" },
		{ fromFloor=4, toFloor=3, subzone=L["Headmaster's Study"], subzoneMode="condition", z=82.25385, zDir="gt" },
	},
	[109] = {
		{ fromFloor=1, toFloor=3, x=-363.2, xDir="gt", yMin=144, yMax=157, zMin=-146, zMax=-120 },
		{ fromFloor=3, toFloor=1, x=-363.2, xDir="lt", yMin=144, yMax=157, zMin=-146, zMax=-120 },
		{ fromFloor=1, toFloor=2, x=-356.89, xDir="gt", yMin=157, yMax=174.2, zMin=-115, zMax=-96 },
		{ fromFloor=2, toFloor=1, x=-356.89, xDir="lt", yMin=157, yMax=174.2, zMin=-115, zMax=-96 },
		{ fromFloor=1, toFloor=3, y=34.18, yDir="lt", xMin=-373, xMax=-358, zMin=-145, zMax=-126 },
		{ fromFloor=3, toFloor=1, y=34.18, yDir="gt", xMin=-373, xMax=-358, zMin=-145, zMax=-126 },
		{ fromFloor=1, toFloor=2, y=35.5, yDir="lt", xMin=-362, xMax=-342, zMin=-114, zMax=-97 },
		{ fromFloor=2, toFloor=1, y=35.5, yDir="gt", xMin=-362, xMax=-342, zMin=-114, zMax=-97 },
		{ fromFloor=1, toFloor=2, x=-317.9, xDir="gt", yMin=20, yMax=38, zMin=-100, zMax=-80 },
		{ fromFloor=2, toFloor=1, x=-317.9, xDir="lt", yMin=20, yMax=38, zMin=-100, zMax=-80 },
		{ fromFloor=1, toFloor=3, y=150.68, yDir="gt", xMin=-340, xMax=-316, zMin=-162, zMax=-144 },
		{ fromFloor=3, toFloor=1, y=150.68, yDir="lt", xMin=-340, xMax=-316, zMin=-162, zMax=-144 },
		{ fromFloor=2, toFloor=3, subzone=L["The Pit of Refuse"], subzoneMode="condition", z=-142.34355, zDir="lt" },
		{ fromFloor=3, toFloor=2, subzone=L["The Pit of Refuse"], subzoneMode="condition", z=-142.34355, zDir="gt" },
		{ fromFloor=3, toFloor=2, y=165.3, yDir="lt", xMin=-576, xMax=-562, zMin=-109, zMax=-94 },
		{ fromFloor=2, toFloor=3, y=165.3, yDir="gt", xMin=-576, xMax=-562, zMin=-109, zMax=-94 },
		{ fromFloor=3, toFloor=2, x=-577.5, xDir="gt", yMin=34, yMax=48, zMin=-109, zMax=-94 },
		{ fromFloor=2, toFloor=3, x=-577.5, xDir="lt", yMin=34, yMax=48, zMin=-109, zMax=-94 },
		
	},
	[230] = {
		{ fromFloor=1, toFloor=2, y=-377, yDir="gt", xMin=887, xMax=912 },
		{ fromFloor=2, toFloor=1, y=-377, yDir="lt", xMin=887, xMax=912 },
		{ fromFloor=2, toFloor=1, subzone=L["Shadowforge City"], subzoneMode="condition", z=-56, zDir="lt" },
		{ fromFloor=1, toFloor=2, subzone=L["Shadowforge City"], subzoneMode="condition", z=-56, zDir="gt" },
		{ fromFloor=2, toFloor=1, z=-56, zDir="lt", xMin=865, xMax=925 },
		{ fromFloor=1, toFloor=2, z=-56, zDir="gt", xMin=865, xMax=925 },
		{ fromFloor=1, toFloor=2, z=-90, zDir="lt", xMin=865, xMax=925 },
		{ fromFloor=2, toFloor=1, z=-90, zDir="gt", xMin=865, xMax=925 },
		{ fromFloor=1, toFloor=2, x=562.8, xDir="gt", yMin=-56, yMax=-49 },
		{ fromFloor=2, toFloor=1, x=562.8, xDir="lt", yMin=-56, yMax=-49 },
		{ fromFloor=2, toFloor=1, subzone=L["Ring of the Law"], subzoneMode="condition", z=-46.2414, zDir="lt" },
		{ fromFloor=1, toFloor=2, subzone=L["Ring of the Law"], subzoneMode="condition", z=-46.2414, zDir="gt" },
		{ fromFloor=1, toFloor=2, y=-113, yDir="gt", xMin=576, xMax=590 },
		{ fromFloor=2, toFloor=1, y=-113, yDir="lt", xMin=576, xMax=590 },
		
	},
	[229] = {
		{ fromFloor=6, toFloor=5, subzone=L["Hall of Binding"], subzoneMode="condition", x=176, xDir="gt" },
		{ fromFloor=4, toFloor=5, x=109, xDir="gt", yMin=-330, yMax=-310 },
		{ fromFloor=5, toFloor=4, x=109, xDir="lt", yMin=-330, yMax=-310 },
		{ fromFloor=5, toFloor=6, x=176, xDir="lt", yMin=-264, yMax=-252 },
		{ fromFloor=6, toFloor=5, x=176, xDir="gt", yMin=-264, yMax=-252 },
		{ fromFloor=6, toFloor=7, y=-250, yDir="gt", xMin=44, xMax=70 },
		{ fromFloor=7, toFloor=6, y=-250, yDir="lt", xMin=44, xMax=70 },
		{ fromFloor=7, toFloor=6, subzone=L["The Rookery"], subzoneMode="condition", z=98.94175, zDir="lt" },
		{ fromFloor=6, toFloor=7, subzone=L["The Rookery"], subzoneMode="condition", z=98.94175, zDir="gt" },
		{ fromFloor=6, toFloor=4, subzone=L["Hall of Blackhand"], subzoneMode="condition", z=75, zDir="lt" },
		{ fromFloor=4, toFloor=6, subzone=L["Hall of Blackhand"], subzoneMode="condition", z=75, zDir="gt" },
		{ fromFloor=4, toFloor=3, subzone=L["Hordemar City"], subzoneMode="condition", z=34, zDir="lt" },
		{ fromFloor=3, toFloor=4, subzone=L["Hordemar City"], subzoneMode="condition", z=34, zDir="gt" },
		{ fromFloor=3, toFloor=4, subzone=L["Hordemar City"], subzoneMode="condition", z=34, zDir="gt", xMin=74, xMax=93 },
		{ fromFloor=3, toFloor=2, subzone=L["Hordemar City"], subzoneMode="condition", z=20, zDir="lt" },
		{ fromFloor=2, toFloor=3, subzone=L["Hordemar City"], subzoneMode="condition", z=20, zDir="gt" },
		{ fromFloor=2, toFloor=1, subzone=L["Tazz'Alaor"], subzoneMode="condition", z=-17.5, zDir="lt" },
		{ fromFloor=2, toFloor=1, subzone=L["Hordemar City"], subzoneMode="condition", z=-17.5, zDir="lt" },
		{ fromFloor=1, toFloor=3, subzone=L["Hordemar City"], subzoneMode="condition", z=10, zDir="gt" },
		{ fromFloor=1, toFloor=2, subzone=L["Tazz'Alaor"], subzoneMode="condition", z=-7.5, zDir="gt" },
		{ fromFloor=1, toFloor=2, subzone=L["Skitterweb Tunnels"], subzoneMode="condition", z=7.7, zDir="gt" },
		{ fromFloor=2, toFloor=1, subzone=L["Skitterweb Tunnels"], subzoneMode="condition", z=7.7, zDir="lt" },
		{ fromFloor=2, toFloor=3, y=-436.7, yDir="gt", xMin=-137, xMax=-132, zMin=20, zMax=26 },
		{ fromFloor=3, toFloor=2, y=-436.7, yDir="lt", xMin=-137, xMax=-132, zMin=20, zMax=26 },
		{ fromFloor=3, toFloor=4, subzone=L["Hordemar City"], subzoneMode="condition", x=-79, xDir="gt", yMin=-405, yMax=-381 },
		{ fromFloor=4, toFloor=3, subzone=L["Hordemar City"], subzoneMode="condition", x=-79, xDir="lt", yMin=-405, yMax=-381 },
		{ fromFloor=4, toFloor=5, subzone=L["Hordemar City"], subzoneMode="condition", x=-134.3, xDir="lt", yMin=-372, yMax=-365 },
		{ fromFloor=5, toFloor=4, subzone=L["Hordemar City"], subzoneMode="condition", x=-134.3, xDir="gt", yMin=-372, yMax=-365 },
		{ fromFloor=5, toFloor=4, y=-358.6, yDir="lt", xMin=-115, xMax=-98, zMin=55, zMax=66 },
		{ fromFloor=4, toFloor=5, y=-358.6, yDir="gt", xMin=-115, xMax=-98, zMin=55, zMax=66 },
		{ fromFloor=5, toFloor=3, subzone=L["Mok'Doom"], subzoneMode="condition", z=63.91285, zDir="lt" },
		{ fromFloor=3, toFloor=5, subzone=L["Mok'Doom"], subzoneMode="condition", z=63.91285, zDir="gt" },
		{ fromFloor=3, toFloor=4, y=-359.27, yDir="lt", xMin=-78, xMax=-58, zMin=52, zMax=66 },
		{ fromFloor=4, toFloor=3, y=-359.27, yDir="gt", xMin=-78, xMax=-58, zMin=52, zMax=66 },
		{ fromFloor=5, toFloor=6, subzone=L["Hordemar City"], subzoneMode="condition", y=-347.5, yDir="lt", xMin=-60, xMax=-45 },
		{ fromFloor=6, toFloor=5, subzone=L["Hordemar City"], subzoneMode="condition", y=-347.5, yDir="gt", xMin=-60, xMax=-45 },
		{ fromFloor=6, toFloor=4, subzone=L["Hordemar City"], subzoneMode="condition", z=66, zDir="lt" },
		{ fromFloor=4, toFloor=6, subzone=L["Hordemar City"], subzoneMode="condition", z=66, zDir="gt" },
		{ fromFloor=7, toFloor=4, x=78.3, xDir="lt", yMin=-428, yMax=-411, zMin=109, zMax=118 },
		{ fromFloor=4, toFloor=7, x=78.3, xDir="gt", yMin=-428, yMax=-411, zMin=109, zMax=118  },
		{ fromFloor=7, toFloor=4, subzone=L["Hordemar City"], subzoneMode="condition", z=79.7442, zDir="lt" },
		{ fromFloor=6, toFloor=7, subzone=L["Hordemar City"], subzoneMode="condition", z=105, zDir="gt" },
		{ fromFloor=7, toFloor=6, subzone=L["Hordemar City"], subzoneMode="condition", z=105, zDir="lt" },
	},
	[429] = {
		{ toFloor=5, x=-203.1660, xDir="eq", y=-322.9970, yDir="eq" },
		{ toFloor=5, y=-323.3, yDir="lt", xMin=-209, xMax=-196, zMin=-4, zMax=8 },
		{ toFloor=5, x=47.4501, xDir="eq", y=-153.6650, yDir="eq" },
		{ toFloor=5, y=-159.3, yDir="lt", xMin=42, xMax=65, zMin=-4, zMax=35 },
		{ toFloor=5, x=10.5786, xDir="eq", y=-836.9910, yDir="eq" },
		{ toFloor=5, x=11, xDir="gt", yMin=-841, yMax=832, zMin=-34, zMax=-19 },
		{ fromFloor=5, toFloor=6, y=-476.6, yDir="lt", xMin=-96, xMax=-75 },
		{ fromFloor=6, toFloor=5, y=-476.6, yDir="gt", xMin=-96, xMax=-75 },
		{ fromFloor=5, toFloor=6, subzone=L["The Conservatory"], subzoneMode="condition", z=-29.81975, zDir="lt" },
		{ fromFloor=6, toFloor=5, subzone=L["The Conservatory"], subzoneMode="condition", z=-29.81975, zDir="gt" },
		{ toFloor=2, x=33.1083, xDir="eq", y=158.9770, yDir="eq" },
		{ toFloor=2, x=33.5, xDir="gt", yMin=150, yMax=168, zMin=-5, zMax=11 },
		{ toFloor=2, x=-65.6559, xDir="eq", y=159.5610, yDir="eq" },
		{ toFloor=2, y=163.67, yDir="gt", xMin=-84, xMax=-60, zMin=-5, zMax=47 },
		{ fromFloor=2, toFloor=4, y=501, yDir="gt", xMin=42, xMax=58, zMin=-23.5, zMax=-12 },
		{ fromFloor=4, toFloor=2, y=501, yDir="lt", xMin=42, xMax=58, zMin=-23.5, zMax=-12 },
		{ fromFloor=4, toFloor=1, y=422.6, yDir="lt", xMin=170, xMax=183 },
		{ fromFloor=1, toFloor=4, y=422.6, yDir="gt", xMin=170, xMax=183 },
		{ fromFloor=2, toFloor=3, x=-61, xDir="lt", yMin=469, yMax=496 },
		{ fromFloor=3, toFloor=2, x=-61, xDir="gt", yMin=469, yMax=496 },
		{ fromFloor=2, toFloor=3, x=86, xDir="gt", yMin=432, yMax=455 },
		{ fromFloor=3, toFloor=2, x=86, xDir="lt", yMin=432, yMax=455 },
		{ fromFloor=3, toFloor=2, subzone=L["Court of the Highborne"], subzoneMode="condition", z=23.4, zDir="gt", xMin=122, xMax=144 },
		{ fromFloor=2, toFloor=3, subzone=L["Court of the Highborne"], subzoneMode="condition", z=23.4, zDir="lt", xMin=122, xMax=144 },
	},
	[329] = {
		{ toFloor=2, x=3590.8701, xDir="eq", y=-3643.2200, yDir="eq" },
		{ toFloor=2, y=-3646, yDir="lt", xMin=3584, xMax=3600 },
		{ fromFloor=2, toFloor=1, subzone=L["Festival Lane"] },
		{ fromFloor=1, toFloor=2, subzone=L["Elders' Square"] },
	},
	[469] = {
		{ fromFloor=2, toFloor=1, subzone=L["Shadow Wing Lair"], subzoneMode="condition", z=416.11105, zDir="lt" },
		{ fromFloor=1, toFloor=2, subzone=L["Shadow Wing Lair"], subzoneMode="condition", z=416.11105, zDir="gt" },
		{ fromFloor=2, toFloor=3, subzone=L["Halls of Strife"], subzoneMode="condition", z=444.71515, zDir="gt" },
		{ fromFloor=3, toFloor=2, subzone=L["Halls of Strife"], subzoneMode="condition", z=444.71515, zDir="lt" },
		{ fromFloor=3, toFloor=4, z=471.07675, zDir="gt" },
		{ fromFloor=4, toFloor=3, z=471.07675, zDir="lt" },
	},
	[531] = {
		{ fromFloor=1, toFloor=3, x=-8451.65, xDir="gt", yMin=2030, yMax=2050 },
		{ fromFloor=3, toFloor=1, x=-8451.65, xDir="lt", yMin=2030, yMax=2050 },
		{ fromFloor=3, toFloor=2, x=-8524.73, xDir="lt", yMin=2040, yMax=2070 },
		{ fromFloor=2, toFloor=3, x=-8524.73, xDir="gt", yMin=2040, yMax=2070 },
		{ fromFloor=2, toFloor=3, x=-8523.89, xDir="lt", yMin=1918, yMax=1942, zMin=70, zMax=107 },
		{ fromFloor=3, toFloor=2, x=-8523.89, xDir="gt", yMin=1918, yMax=1942, zMin=70, zMax=107 },
		{ fromFloor=1, toFloor=2, x=-8971.8096, xDir="eq", y=1321.4700, yDir="eq" },
		{ fromFloor=1, toFloor=3, x=-8632.8398, xDir="eq", y=2055.8701, yDir="eq" },
	},
	[533] = {
		{ toFloor=5, x=3005.8701, xDir="eq", y=-3435.0100, yDir="eq" },
		{ toFloor=5, x=3005.8000, xDir="eq", y=-3434.3000, yDir="eq" },
		{ fromFloor=5, toFloor=2, y=-3480, yDir="lt", xMin=3035, xMax=3080 },
		{ fromFloor=2, toFloor=5, y=-3480, yDir="gt", xMin=3035, xMax=3080 },
		{ fromFloor=2, toFloor=1, y=-3434.7, yDir="gt", xMin=3439, xMax=3467 },
		{ fromFloor=1, toFloor=2, y=-3434.7, yDir="lt", xMin=3439, xMax=3467 },
		{ fromFloor=2, toFloor=4, x=3006.89, xDir="lt", yMin=-3897, yMax=-3868 },
		{ fromFloor=4, toFloor=2, x=3006.89, xDir="gt", yMin=-3897, yMax=-3868 },
		{ fromFloor=4, toFloor=3, y=-3436.1, yDir="gt", xMin=2542, xMax=2570 },
		{ fromFloor=3, toFloor=4, y=-3436.1, yDir="lt", xMin=2542, xMax=2570 },
		{ fromFloor=3, toFloor=1, x=3003.2, xDir="gt", yMin=-3000, yMax=-2970 },
		{ fromFloor=1, toFloor=3, x=3003.2, xDir="lt", yMin=-3000, yMax=-2970 },
		{ fromFloor=5, toFloor=1, x=3050.5, xDir="gt", yMin=-3400, yMax=-3339 },
		{ fromFloor=1, toFloor=5, x=3050.5, xDir="lt", yMin=-3400, yMax=-3339 },
		{ fromFloor=5, toFloor=4, x=2956.8, xDir="lt", yMin=-3505, yMax=-3465 },
		{ fromFloor=4, toFloor=5, x=2956.8, xDir="gt", yMin=-3505, yMax=-3465 },
		{ fromFloor=5, toFloor=3, x=2959.9, xDir="lt", yMin=-3405, yMax=-3370 },
		{ fromFloor=3, toFloor=5, x=2959.9, xDir="gt", yMin=-3405, yMax=-3370 },
		{ fromFloor=5, toFloor=6, subzone=L["Sapphiron's Lair"] },
	},
}

-- Per-floor world coordinate rects keyed by instanceMapID + floor index.
-- Single floor dungeons have only a [1] entry.
-- width = locLeft - locRight, height = locTop - locBottom.
-- Add default=true to a floor entry to make it the starting floor when the
-- player first enters the dungeon. Only one floor per dungeon should have it.
DMV_FloorMapRects = {
	[389] = { [1] = { locLeft=452.87,	  locRight=-285.99,    locTop=39.62,	  locBottom=-452.95    }},
	[43]  = { [1] = { locLeft=560.529,	  locRight=-375.946,   locTop=214.17,	  locBottom=-410.146   }},
	[129] = { [1] = { locLeft=1279.94,	  locRight=570.891,    locTop=2682.55,	  locBottom=2209.85    }},
	[509] = { [1] = { locLeft=3035.4165,  locRight=522.9166,   locTop=-8233.333,  locBottom=-9908.333  }},
	[34]  = { [1] = { locLeft=189.82,	  locRight=-188.33,    locTop=220.63,	  locBottom=-31.47	   }},
	[209] = { [1] = { locLeft=1624.99988, locRight=241.666656, locTop=2052.08325, locBottom=1129.16663 }},
	[47]  = { [1] = { locLeft=2058.92,	  locRight=1322.47,    locTop=2349.64,	  locBottom=1858.68    }},
	[409] = { [1] = { locLeft=-130.76,	  locRight=-1395.56,   locTop=1303.06,	  locBottom=459.861    }},
	[249] = { [1] = { locLeft=111.383,	  locRight=-371.735,   locTop=98.2458,	  locBottom=-223.833   }},
	[309] = { [1] = { locLeft=-612.5,	  locRight=-2733.33,   locTop=-11225,	  locBottom=-12639.58  }},
	[36]  = {
		[1] = { locLeft=-237.358,  locRight=-796.622,  locTop=35.3335,	 locBottom=-337.509  },
		[2] = { locLeft=-517.357,  locRight=-1016.62,  locTop=65.3333,	 locBottom=-267.509  },
	},
	[33]  = {
		[1] = { locLeft=2356.2,    locRight=2003.7699, locTop=-84.9296,  locBottom=-319.883  },
		[2] = { locLeft=2359.9834, locRight=2147.55664,locTop=-161.597,  locBottom=-303.215  },
		[3] = { locLeft=2256.2,    locRight=2103.77,   locTop=-91.59607, locBottom=-193.216034 },
		[4] = { locLeft=2256.2,    locRight=2103.77,   locTop=-91.5903,  locBottom=-193.215  },
		[5] = { locLeft=2256.2,    locRight=2103.77,   locTop=-91.5903,  locBottom=-193.215  },
		[6] = { locLeft=2279.2,    locRight=2080.77,   locTop=-50.25939, locBottom=-182.546021 },
		[7] = { locLeft=2296.2,    locRight=2023.77,   locTop=-96.59607, locBottom=-278.216034 },
	},
	[48]  = {
		[1] = { locLeft=502.924,   locRight=-381.296,  locTop=-87.667,	  locBottom=-677.147  },
		[2] = { locLeft=302.924,   locRight=-581.296,  locTop=-337.666962,locBottom=-927.147  },
		[3] = { locLeft=2.926,	   locRight=-281.298,  locTop=-687.665649,locBottom=-877.1483 },
	},
	[90]  = {
		[1] = { locLeft=491.896,   locRight=-277.772,  locTop=-180.888,  locBottom=-694		 },
		[2] = { locLeft=691.896,   locRight=-77.772,   locTop=-200.888,  locBottom=-714		 },
		[3] = { locLeft=741.896,   locRight=-127.772,  locTop=-387.555,  locBottom=-967.333  },
		[4] = { locLeft=942.669,   locRight=72.9993,   locTop=-357.554,  locBottom=-937.334  },
	},
	[189] = {
		[1] = { locLeft=1567.97,   locRight=947.986,   locTop=2030.1814, locBottom=1616.85864 },
		[2] = { locLeft=-162.273,  locRight=-482.464,  locTop=307.366,	 locBottom=93.9055   },
		[3] = { locLeft=50.2726,   locRight=-562.424,  locTop=2009.1,	 locBottom=1600.64   },
		[4] = { locLeft=1743.99,   locRight=1040.69,   locTop=1281.29041,locBottom=812.4237  },
	},
	[70]  = {
		[1] = { locLeft=645.119,   locRight=-248.549,  locTop=204.306,   locBottom=-391.473  },
		[2] = { locLeft=545.119,   locRight=52.5486,   locTop=270.607,   locBottom=-57.7735  },
	},
	[349] = {
		[1] = { locLeft=147.5,	   locRight=-827.5,    locTop=1200,		 locBottom=550		 },
		[2] = { locLeft=478.75,    locRight=-1158.75,  locTop=883.333,   locBottom=-208.333  },
	},
	[109] = {
		[1] = { locLeft=223.8693,  locRight=-24.3074741,locTop=-256.975922,locBottom=-423.011383 },
		[2] = { locLeft=442.758,   locRight=-252.271,   locTop=-255.166,   locBottom=-718.519	 },
		[3] = { locLeft=373.4946,  locRight=-182.674637,locTop=-250.39592, locBottom=-620.783936 },
	},
	[230] = {
		[1] = { locLeft=522.337,   locRight=-884.724,  locTop=1186.68042,locBottom=248.639664 },
		[2] = { locLeft=572.337,   locRight=-934.724,  locTop=1500.01025,locBottom=495.302826 },
	},
	[229] = {
		[1] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828  },
		[2] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828  },
		[3] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828  },
		[4] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828, default=true  },
		[5] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828  },
		[6] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828  },
		[7] = { locLeft=10.587,    locRight=-876.252,  locTop=304.398,   locBottom=-286.828  },
	},
	[289] = {
		[1] = { locLeft=251.41,    locRight=-68.64,    locTop=317.7,	 locBottom=104.33	 },
		[2] = { locLeft=311.41,    locRight=-128.639,  locTop=337.699,	 locBottom=44.3326	 },
		[3] = { locLeft=296.439,   locRight=-113.639,  locTop=307.707,	 locBottom=34.3212	 },
		[4] = { locLeft=356.92,    locRight=-174.122,  locTop=287.707,	 locBottom=-66.3212  },
	},
	[329] = {
		[1] = { locLeft=-2911.96,  locRight=-3617.68,  locTop=3809.45,   locBottom=3338.97   },
		[2] = { locLeft=-2961.95972,locRight=-3967.68018,locTop=4169.45, locBottom=3498.97   },
	},
	[429] = {
		[1] = { locLeft=887.5,	   locRight=-387.5,    locTop=1050,		 locBottom=200		 },
		[2] = { locLeft=650,	   locRight=125,	   locTop=200,		 locBottom=-150		 },
		[3] = { locLeft=718.75,    locRight=231.25,    locTop=175,		 locBottom=-150		 },
		[4] = { locLeft=1075,	   locRight=325,	   locTop=250,		 locBottom=-250		 },
		[5] = { locLeft=-99.9992,  locRight=-900,	   locTop=251.667,   locBottom=-281.667  },
		[6] = { locLeft=112.5,	   locRight=-862.5,    locTop=450,		 locBottom=-200		 },
	},
	[469] = {
		[1] = { locLeft=-844.622,  locRight=-1344.05,  locTop=-7394.12,  locBottom=-7727.07  },
		[2] = { locLeft=-729.623,  locRight=-1379.05,  locTop=-7344.12,  locBottom=-7777.07  },
		[3] = { locLeft=-719.623,  locRight=-1369.05,  locTop=-7324.12,  locBottom=-7757.07  },
		[4] = { locLeft=-769.623,  locRight=-1419.05,  locTop=-7204.12,  locBottom=-7637.07  },
	},
	[531] = {
		[1] = { locLeft=2515.63,   locRight=1538.07,   locTop=-8051.79639,locBottom=-8703.503 },
		[2] = { locLeft=2915.62,   locRight=138.076,   locTop=-7659.287, locBottom=-9510.983 },
		[3] = { locLeft=2315.63,   locRight=1738.06982,locTop=-8335.13,  locBottom=-8720.17  },
	},
	[533] = {
		[1] = { locLeft=-2640.27,  locRight=-3734.1,   locTop=3615.83,   locBottom=2886.61   },
		[2] = { locLeft=-3140.27,  locRight=-4234.1,   locTop=3615.83,   locBottom=2886.61   },
		[3] = { locLeft=-2587,	   locRight=-3787,	   locTop=3136,		 locBottom=2336		 },
		[4] = { locLeft=-3087.02,  locRight=-4287.35,  locTop=3136.83,   locBottom=2336.61   },
		[5] = { locLeft=-2330.28,  locRight=-4400.09,  locTop=3691.22,   locBottom=2311.34, default=true },
		[6] = { locLeft=-4866.35,  locRight=-5522.29,  locTop=3816.54,   locBottom=3379.25   },
	},
}


-- Dungeon entrances
--
-- Open-world areas in front of dungeons and raids that have no world map of
-- their own. These tables mirror the dungeon tables above so editing them
-- works the same way, with two differences:
--   * Entrances are never listed in the Dungeons/Raids dropdowns.
--   * Entrances do not use markers.
--
-- Entrance key: the entrance area's real AreaTable.dbc zone ID (e.g. 25 for
-- Blackrock Mountain). Entrances are stored separately from DMV_DungeonByMapID,
-- so their zone IDs never collide with dungeon/raid instance map IDs.

-- Each entry: { folderName, areaID or displayName[, worldMapID] }
-- folderName  : folder containing the map's textures (under Maps\)
-- areaID/displayName : area ID or name shown on the entrance map
-- worldMapID  : optional Map.dbc continent ID (0 = Eastern Kingdoms,
--				 1 = Kalimdor). Omit to allow on any open-world map.
DMV_EntranceByMapID = {
	[25]   = { "BlackrockMountainEntrance", 	25,		0 },
	[718]  = { "WailingCavernsEntrance",		718,	1 },
	[719]  = { "BlackfathomDeepsEntrance",		719,	1 },
	[721]  = { "GnomereganEntrance",			721,	0 },
	[722]  = { "RazorfenDownsEntrance",			722,	1 },
	[796]  = { "ScarletMonasteryEntrance",		796,	0 },
	[1337] = { "UldamanEntrance",				1337,	0 },
	[1477] = { "TheTempleofAtalhakkarEntrance", 1477,	0 },
	[1581] = { "DeadminesEntrance", 			1581, 	0 },
	[2100] = { "MaraudonEntrance", 				2100, 	1 },
	[2557] = { "DiremaulEntrance",				2557, 	1 },
	[3478] = { "AhnQirajEntrance",				3428, 	1 },
}

-- Floors (same format as DMV_DungeonFloors; omit for single-floor entrances)
DMV_EntranceFloors = {
	["BlackrockMountainEntrance"]	  = {1, 2, 3},
	["RazorfenDownsEntrance"]		  = {1, 2},
	["MaraudonEntrance"]			  = {1, 2},
	["TheTempleofAtalhakkarEntrance"] = {1, 2},
}

-- Floor names (same format as DMV_FloorNames)
DMV_EntranceFloorNames = {
	["BlackrockMountainEntrance"]	  = { 1583, L["Blackrock Caverns"], 1584 },
	["RazorfenDownsEntrance"] 		  = { L["Razorfen Downs Entrance"], 722 },
	["MaraudonEntrance"] 			  = { L["Foulspore Cavern"], L["The Wicked Grotto"] },
	["TheTempleofAtalhakkarEntrance"] = { L["Sunken Temple Entrance"], 1417 },
}

-- Rules for entering, moving between the floors of and leaving an entrance
-- map. They use the coordinate and subzone format of DMV_FloorTransitions
-- (x/y/z + xDir/yDir/zDir, xMin..zMax bounds), plus these fields:
--
--   fromMap = areaID   Enter from that zone (AreaTable ID or a table of IDs;
--						toFloor defaults to 1). With coordinates, the entrance's
--						own area also counts when the client switches to it
--						before the gate. Without coordinates, it fires on a
--						zone change from fromMap into the entrance.
--   toMap = areaID		Leave the map and show that zone on the world map,
--						even while the client still reports the entrance area.
--   fromFloor/toFloor	Change floors on the map, as in DMV_FloorTransitions
--						(no fromFloor = any floor).
--   toMap alone		World map fallback, e.g.
--						{ toMap=40, subzone="Defias Hideout", zMin=43, zMax=46 }
--						(no floor, fromMap, fromInstance, onArrival or x/y/z
--						fields). Only used off the entrance map: where no zone
--						map covers the player, the world map shows toMap
--						instead of the continent. Kept until the subzone changes.
--   fromInstance = id	Leaving that instance (Map.dbc ID or a table of IDs).
--						Enters toFloor only if its floor rect (and any bounds)
--						hold the landing spot.
--						With toMap: an exit that lands off the map, e.g.
--						{ fromInstance=36, toMap=40, zMin=90, zMax=98 }.
--   onArrival = true	Only checked on login/reload without a snapshot, after
--						a summon and after a teleport, never while walking.
--						Use bounds (or Dir="eq"): there is no crossing to detect.
--						With toMap: arriving off the map shows that zone.
--
-- Optional conditions (Vanilla area IDs and subzone names often spill onto
-- the zones around them):
--   areaID			AreaTable zone ID (or table) from C_Map.GetBestMapForUnit
--   subzone		subzone/zone name or AreaTable ID (or table of either)
--   areaIDMode, subzoneMode
--					"condition" (default with coordinates, fromInstance or
--					onArrival) or "trigger" (default when used alone)
--   notAreaID		AreaTable ID (or table) that must NOT match
--   notSubzone		subzone/zone name or ID (or table) that must NOT match
--   indoors=true	Only match when ClassicAPI IsIndoors() reports indoors
--   outdoors=true	Only match when ClassicAPI IsOutdoors() reports outdoors
--					Used alone, these trigger a floor change or exit; with
--					other fields, they are extra conditions (not zone names).
--
-- Examples:
--   { fromMap=51, toFloor=1, x=-7377, xDir="lt", yMin=-1140, yMax=-1075 },
--   { fromFloor=1, toMap=51, x=-7377, xDir="gt", yMin=-1140, yMax=-1075 },
--   { fromFloor=1, toFloor=3, z=210, zDir="lt" },
--   { fromInstance=230, toFloor=3 },
--   { onArrival=true, toFloor=1, xMin=-7767, xMax=-7377 },
DMV_EntranceTransitions = {
	[25] = {
		{ fromMap=46, toFloor=1, areaID=25, indoors=true, zMin=210, zMax=240 },
		{ fromFloor=1, toMap=46, areaID=25, outdoors=true, zMin=210, zMax=240 },
		{ fromMap=51, toFloor=1, areaID=25, indoors=true, zMin=275, zMax=302 },
		{ fromFloor=1, toMap=51, areaID=25, outdoors=true, zMin=275, zMax=302 },
		{ toMap=46, yMin=-1200, yMax=-1095, xMin=-8025, xMax=-7770, areaID=25, outdoors=true },
		{ toMap=51, areaID=25, outdoors=true, zMin=261 },
		{ fromFloor=1, toFloor=2, y=-1245.4, yDir="lt", xMin=-7625, xMax=-7605, zMin=230, zMax=255 },
		{ fromFloor=2, toFloor=1, y=-1245.4, yDir="gt", xMin=-7625, xMax=-7605, zMin=230, zMax=255 },
		{ fromFloor=2, toFloor=1, z=273, zDir="gt" },
		{ fromFloor=1, toFloor=2, x=-7585, xDir="gt", yMin=-1295, yMax=-1270, zMin=245.5, zMax=255 },
		{ fromFloor=1, toFloor=3, x=-7591, xDir="gt", yMin=-1210, yMax=-880, zMin=130, zMax=173 },
		{ fromFloor=3, toFloor=1, x=-7591, xDir="lt", yMin=-1210, yMax=-880, zMin=130, zMax=173 },
		{ fromFloor=1, toFloor=3, z=200, zDir="lt", xMin=-7600, xMax=-7086.6 },
		{ fromFloor=3, toFloor=1, z=200, zDir="gt", xMin=-7600, xMax=-7086.6 },
		{ fromFloor=1, toFloor=2, subzone=1583, z=273, zDir="lt" },
		{ onArrival=true, toFloor=2, subzone=1583, zMin=245.5, zMax=273 },
		{ onArrival=true, toFloor=2, xMin=-7628, xMax=-7585, yMin=-1288, yMax=-1250, zMin=234, zMax=263 },
		{ onArrival=true, toFloor=1, areaID=25, indoors=true },
		{ onArrival=true, toFloor=3, zMax=200, indoors=true },
	},
	[718] = {
		{ fromMap=17, toFloor=1, areaID=718, indoors=true },
		{ fromFloor=1, toMap=17, areaID=718, outdoors=true },
		{ toMap=17, areaID=718, outdoors=true },
		{ onArrival=true, toFloor=1, areaID=718, indoors=true },
	},
	[719] = {
		{ fromMap=331, toFloor=1, areaID=719, zMax=15 },
		{ toMap=331, areaID=719, zMin=16 },
		{ fromFloor=1, toMap=331, areaID=331 },
		{ fromFloor=1, toMap=331, areaID=719, z=16, zDir="gt" },
		{ fromMap=331, toFloor=1, areaID=719, z=16, zDir="lt" },
		{ onArrival=true, toMap=331, areaID=719, zMin=16 },
		{ onArrival=true, toFloor=1, areaID=719, zMax=15 },
	},
	[721] = {
		{ fromMap=1, toFloor=1, areaID=721, indoors=true },
		{ fromFloor=1, toMap=1, areaID=721, outdoors=true },
		{ toMap=1, areaID=721, outdoors=true },
		{ onArrival=true, toFloor=1, areaID=721, indoors=true },
	},
	[722] = {
		{ fromMap=17, toFloor=1, subzone=1316, zMax=175 },
		{ fromMap=17, toFloor=1, subzone=1316, notAreaID=722, z=175, zDir="lt" },
		{ fromFloor=1, toMap=17, subzone=1316, notAreaID=722, z=175, zDir="gt" },
		{ fromFloor=1, toFloor=2, areaID=722 },
		{ fromFloor=2, toFloor=1, areaID=17 },
		{ fromFloor=2, toMap=17, areaID=722, z=175, zDir="gt" },
		{ fromMap=17, toFloor=2, areaID=722, z=175, zDir="lt" },
		{ fromFloor=1, toMap=17, notSubzone=1316, areaID=17 },
		{ fromFloor=1, toMap=400, areaID=400 },
		{ onArrival=true, toFloor=2, areaID=722, zMax=175 },
		{ onArrival=true, toMap=17, areaID=722, zMin=176 },
		{ onArrival=true, toFloor=1, subzone=1316, zMax=175 },
		{ onArrival=true, toMap=17, subzone=1316, zMin=176 },
	},
	[796] = {
		{ fromMap=85, toFloor=1, areaID=796, indoors=true },
		{ fromFloor=1, toMap=85, areaID=796, outdoors=true },
		{ toMap=85, areaID=796, outdoors=true },
		{ onArrival=true, toFloor=1, areaID=796, indoors=true },
	},
	[1337] = {
		{ fromMap=3, toFloor=1, areaID=1337, indoors=true },
		{ fromFloor=1, toMap=3, areaID=1337, outdoors=true },
		{ toMap=3, areaID=1337, outdoors=true },
		{ onArrival=true, toFloor=1, areaID=1337, indoors=true },
		{ fromInstance=70, toMap=3, zMin=264, zMax=274 },
	},
	[1477] = {
		{ fromMap=8, toFloor=1, areaID=1477, zMax=53 },
		{ fromFloor=1, toMap=8, areaID=8 },
		{ fromFloor=1, toMap=8, areaID=1477, z=53, zDir="gt" },
		{ fromMap=8, toFloor=1, areaID=1477, z=53, zDir="lt" },
		{ fromFloor=1, toFloor=2, areaID=1477, z=-16.5, zDir="lt" },
		{ fromFloor=2, toFloor=1, areaID=1477, z=-16.5, zDir="gt" },
		{ onArrival=true, toFloor=2, areaID=1477, zMin=-115, zMax=-16.5 },
		{ onArrival=true, toFloor=1, areaID=1477, zMax=53 },
		{ onArrival=true, toMap=8, areaID=1477, zMin=54 },
	},
	[1581] = {
		{ fromMap=1581, toFloor=1, x=-11115.78, xDir="lt", yMin=1475, yMax=1487, zMin=30, zMax=41 },
		{ fromFloor=1, toMap=40, x=-11115.78, xDir="gt", yMin=1475, yMax=1487, zMin=30, zMax=41 },
		{ fromInstance=36, toMap=40, zMin=90, zMax=98 },
		{ fromFloor=1, toMap=40, z=42, zDir="gt", areaID=1581 },
		{ onArrival=true, toFloor=1, subzone=1581, zMin=10, zMax=36.5 },
		{ onArrival=true, toMap=40, subzone=1581, zMin=65, zMax=106 },
		{ onArrival=true, toMap=40, subzone=L["Defias Hideout"] },
		{ onArrival=true, toMap=40, areaID=1581, zMin=42, zMax=106 },
		{ toMap=40, subzone=1581, zMin=43, zMax=46 },
		{ toMap=40, subzone=1581, zMin=65, zMax=106 },
		{ toMap=40, subzone=L["Defias Hideout"], zMin=43, zMax=46 },
	},
	[2100] = {
		{ fromMap=405, toFloor=1, areaID=2100, indoors=true },
		{ fromFloor=1, toMap=405, areaID=2100, outdoors=true },
		{ fromFloor=1, toFloor=2, y=2903, yDir="lt", xMin=-1427, xMax=-1414, zMin=92, zMax=106 },
		{ fromFloor=2, toFloor=1, y=2903, yDir="gt", xMin=-1427, xMax=-1414, zMin=92, zMax=106 },
		{ fromFloor=1, toFloor=2, y=2910, yDir="lt", xMin=-1390, xMax=-1370, zMin=88, zMax=103 },
		{ fromFloor=2, toFloor=1, y=2910, yDir="gt", xMin=-1390, xMax=-1370, zMin=88, zMax=103 },
		{ fromInstance=349, toFloor=2, zMin=83, zMax=88 },
		{ fromInstance=349, toFloor=1 },
		{ onArrival=true, toFloor=2, xMin=-1332, xMax=-1132, yMin=2870, yMax=3056, zMin=70, zMax=94.5 },
		{ onArrival=true, toFloor=2, xMin=-1447, xMax=-1410, yMin=2853, yMax=2897.8, zMin=70, zMax=93 },
		{ onArrival=true, toFloor=2, xMin=-1415, xMax=-1330, yMin=2838, yMax=2894, zMin=70, zMax=93 },
		{ onArrival=true, toFloor=2, xMin=-1390, xMax=-1370, yMin=2910.1, yMax=3056, zMin=70, zMax=93 },
		{ onArrival=true, toFloor=2, xMin=-1450, xMax=-1330, yMin=2888, yMax=2935, zMin=70, zMax=93 },
		{ onArrival=true, toFloor=1, areaID=2100, indoors=true },
		{ fromFloor=1, toMap=405, areaID=405 },
		{ toMap=405, areaID=2100, outdoors=true }
	},
	[2557] = {
		{ fromMap=2557, toFloor=1, y=1225, yDir="lt", xMin=-4197, xMax=-4166 },
		{ fromFloor=1, toMap=357, y=1225, yDir="gt", xMin=-4197, xMax=-4166 },
		{ toMap=357, y=1225, yDir="gt", xMin=-4197, xMax=-4166 },
		{ fromInstance=429, toFloor=1 },
		{ onArrival=true, toFloor=1, areaID=2557 },
		{ toMap=357, subzone=2557 },
		{ toMap=357, subzone=L["Eldreth Row"] },
	},
	[3478] = {
		{ fromMap=1377, toFloor=1, areaID=3478 },
		{ fromFloor=1, toMap=1377, notAreaID=3478 },
		{ onArrival=true, toFloor=1, areaID=3478 },
	},
}

-- Floor rects (same format as DMV_FloorMapRects)
DMV_EntranceFloorMapRects = {
	[718]  = { [1] = { locLeft=-1902.5,	   locRight=-2472.5,	locTop=-490,	  locBottom=-870		 }},
	[719]  = { [1] = { locLeft=1019.9,	   locRight=514.7,		locTop=4373.5,	  locBottom=4036.7		 }},
	[721]  = { [1] = { locLeft=1082.92883, locRight=352.441376, locTop=-4762.886, locBottom=-5230.118	 }},
	[796]  = { [1] = { locLeft=-660.0049,  locRight=-864.9951,	locTop=2948.83,	  locBottom=2812.17		 }},
	[1337] = { [1] = { locLeft=-2748.75,   locRight=-3311.25,	locTop=-5955,	  locBottom=-6330		 }},
	[1581] = { [1] = { locLeft=1793.18,	   locRight=1343.29,	locTop=-11054.94, locBottom=-11354.86	 }},
	[2557] = { [1] = { locLeft=2014,	   locRight=690,		locTop=-3401,	  locBottom=-4270		 }},
	[3478] = { [1] = { locLeft=3932.67,	   locRight=-177.43469,	locTop=-8005.2,	  locBottom=-10929.19873 }},
	[25] = {
		[1] = { locLeft=-761.25,	locRight=-1473.75,	 locTop=-7325,		 locBottom=-7800	   },
		[2] = { locLeft=-1145,		locRight=-1400,		 locTop=-7480,		 locBottom=-7650	   },
		[3] = { locLeft=-627.486,	locRight=-1387.51,	 locTop=-7086.65869, locBottom=-7593.34131 },
	},
	[722] = {
		[1] = { locLeft=-1811.1000,	locRight=-2880.6178, locTop=-4212.8682,  locBottom=-4925.8800  },
		[2] = { locLeft=-2243.79,	locRight=-2600.42,	 locTop=-4554.29,	 locBottom=-4792.04	   },
	},
	[1477] = {
		[1] = { locLeft=-3675.5870,	locRight=-4148.1141, locTop=-10257.1942, locBottom=-10572.2123 },
		[2] = { locLeft=-3590.50,	locRight=-4135.06,	 locTop=-10095.53,	 locBottom=-10458.57   },
	},
	[2100] = {
		[1] = { locLeft=3085.5,		locRight=2485.5,	 locTop=-1250,		 locBottom=-1650	   },
		[2] = { locLeft=3165.01,	locRight=2604.99,	 locTop=-1092.32666, locBottom=-1465.67334 },
	},
}

-- Caves and mines use the entrance formats above: add textures, floors, rules and rects here.
DMV_MicrodungeonByMapID = {
	[35]	= { "EchoRidgeMine",	 34,	0	},
	[54]	= { "JasperlodeMine",	 54,	0	},
	[57]	= { "FargodeepMine",	 57,	0	},
	[111]	= { "JangolodeMine",	 111,	0	},
	[113]	= { "GoldCoastQuarry",	 113,	0	},
	[134]	= { "GolBolarQuarry",	 134,	0	},
	[135]	= { "FrostmaneHold",	 135,	0	},
	[136]	= { "TheGrizzledDen",	 136,	0	},
	[155]	= { "NightWebsHollow",	 155,	0	},
	[257]	= { "ShadowthreadCave",	 257,	1	},
	[258]	= { "FelRock",			 258,	1	},
	[262]	= { "BanethilBarrowDen", 262,	1	},
	[360]	= { "TheVentureCoMine",  360,	1	},
	[365]	= { "BurningBladeCoven", 365,	1	},
	[371]	= { "DustwindCave",		 371,	1	},
	[372]	= { "TiragardeKeep",	 372,	1	},
	[540]	= { "TheSlitheringScar", 540,	1	},
	[800]	= { "ColdridgePass",	 800,	0	},
	[817]	= { "SkullRock",		 817,	1	},
	[818]	= { "PalemaneRock",		 818,	1	},
	[876]	= { "GMIsland",			 876,	1	},
	[981]	= { "TheGapingChasm",	 981,	1	},
	[982]	= { "TheNoxiousLair",	 982,	1	},
	[2257]	= { "DeeprunTram",		 2257,	369 },
	[3446]	= { "TwilightsRun",		 3446,	1	},
	[5000]	= { "FrostmaneHovel",	 L["Frostmane Hovel"], 0 },
}

DMV_MicrodungeonFloors = {
	["FargodeepMine"]	  = {1, 2},
	["BanethilBarrowDen"] = {1, 2},
	["TiragardeKeep"]	  = {1, 2},
	["DeeprunTram"]		  = {1, 2},
}
DMV_MicrodungeonFloorNames = {
	["FargodeepMine"]	  = { 57, L["Lower Mines"] },
	["BanethilBarrowDen"] = { L["Upper Den"], L["Lower Den"] },
	["TiragardeKeep"]	  = { 372, L["Great Hall"] },
	["DeeprunTram"]		  = { 1519, 1537 },
}

DMV_MicrodungeonTransitions = {
	[35]   = {
		{ fromMap=12, toFloor=1, subzone=34, indoors=true },
		{ fromFloor=1, toMap=12, subzone=34, outdoors=true },
	},
	[54]   = {
		{ fromMap=12, toFloor=1, subzone=54, indoors=true },
		{ fromFloor=1, toMap=12, subzone=54, outdoors=true },
	},
	[57]   = {
		{ fromMap=12, toFloor=1, subzone=57, indoors=true, zMin=20.1, zMax=30 },
		{ fromFloor=1, toMap=12, subzone=57, outdoors=true, zMin=20.1, zMax=30 },
		{ fromMap=12, toFloor=2, subzone=57, indoors=true, zMin=-10, zMax=20 },
		{ fromFloor=2, toMap=12, subzone=57, outdoors=true, zMin=-10, zMax=20 },
		{ fromFloor=1, toFloor=2, subzone=57, z=22, zDir="lt" },
		{ fromFloor=2, toFloor=1, subzone=57, z=22, zDir="gt" },
	},
	[111]  = {
		{ fromMap=40, toFloor=1, subzone=111, indoors=true },
		{ fromFloor=1, toMap=40, subzone=111, outdoors=true },
	},
	[113]  = {
		{ fromMap=40, toFloor=1, subzone=113, indoors=true },
		{ fromFloor=1, toMap=40, subzone=113, outdoors=true },
	},
	[134]  = {
		{ fromMap=1, toFloor=1, subzone=L["Gol'Bolar Quarry Mine"], indoors=true },
		{ fromFloor=1, toMap=1, subzone=L["Gol'Bolar Quarry Mine"], outdoors=true },
	},
	[135]  = {
		{ fromMap=1, toFloor=1, subzone=135, indoors=true },
		{ fromFloor=1, toMap=1, subzone=135, outdoors=true },
	},
	[136]  = {
		{ fromMap=1, toFloor=1, subzone=136, indoors=true },
		{ fromFloor=1, toMap=1, subzone=136, outdoors=true },
	},
	[155]  = {
		{ fromMap=85, toFloor=1, subzone=155, indoors=true },
		{ fromFloor=1, toMap=85, subzone=155, outdoors=true },
	},
	[257]  = {
		{ fromMap=141, toFloor=1, subzone=257, indoors=true },
		{ fromFloor=1, toMap=141, subzone=257, outdoors=true },
	},
	[258]  = {
		{ fromMap=141, toFloor=1, subzone=258, indoors=true },
		{ fromFloor=1, toMap=141, subzone=258, outdoors=true },
	},
	[262]  = {
		{ fromMap=141, toFloor=1, subzone=262, indoors=true },
		{ fromFloor=1, toMap=141, subzone=262, outdoors=true },
		{ onArrival=true, toFloor=2, xMin=9812, xMax=9905, yMin=1453, yMax=1594, zMin=1245, zMax=1294 },
		{ onArrival=true, toFloor=2, zMin=1245, zMax=1280 },
		{ onArrival=true, toFloor=1, subzone=262 },
		{ fromFloor=1, toFloor=2, x=9740, xDir="lt", yMin=1610, yMax=1635, zMin=1278, zMax=1293 },
		{ fromFloor=2, toFloor=1, x=9740, xDir="gt", yMin=1610, yMax=1635, zMin=1278, zMax=1293  },
		{ fromFloor=1, toFloor=2, x=9827, xDir="gt", yMin=1550, yMax=1572, zMin=1292, zMax=1305 },
		{ fromFloor=2, toFloor=1, x=9827, xDir="lt", yMin=1550, yMax=1572, zMin=1292, zMax=1305 },
	},
	[360]  = {
		{ fromMap=215, toFloor=1, subzone=360, indoors=true },
		{ fromFloor=1, toMap=215, subzone=360, outdoors=true },
	},
	[365]  = {
		{ fromMap=14, toFloor=1, subzone=365, indoors=true },
		{ fromFloor=1, toMap=14, subzone=365, outdoors=true },
	},
	[371]  = {
		{ fromMap=14, toFloor=1, subzone=371, indoors=true },
		{ fromFloor=1, toMap=14, subzone=371, outdoors=true },
	},
	[372]  = {
		{ fromMap=14, toFloor=1, subzone=372, indoors=true, zMin=22, zMax=37 },
		{ fromMap=14, toFloor=2, subzone=372, indoors=true, zMin=48, zMax=55 },
		{ fromFloor=1, toMap=14, subzone=372, outdoors=true },
		{ fromFloor=2, toMap=14, subzone=372, outdoors=true },
		{ onArrival=true, toFloor=2, indoors=true, subzone=372, zMin=41.1, zMax=55 },
		{ onArrival=true, toFloor=1, indoors=true, subzone=372 },
		{ fromFloor=1, toFloor=2, z=41, zDir="gt" },
		{ fromFloor=2, toFloor=1, z=41, zDir="lt" },
	},
	[540]  = {
		{ fromMap=490, toFloor=1, subzone=540, indoors=true },
		{ fromFloor=1, toMap=490, subzone=540, outdoors=true },
	},
	[800]  = {
		{ fromMap=1, toFloor=1, subzone=800, indoors=true },
		{ fromFloor=1, toMap=1, subzone=800, outdoors=true },
	},
	[817]  = {
		{ fromMap=14, toFloor=1, subzone=817, indoors=true },
		{ fromFloor=1, toMap=14, subzone=817, outdoors=true },
	},
	[818]  = {
		{ fromMap=215, toFloor=1, subzone=818, indoors=true },
		{ fromFloor=1, toMap=215, subzone=818, outdoors=true },
	},
	[876]  = {
		{ fromMap= 0, toFloor=1, subzone=876, x=16000, xDir="gt", yMin=15930, yMax=16740 },
		{ fromMap= 0, toFloor=1, subzone=876, y=16735, yDir="lt", xMin=15990, xMax=16520 },
		{ fromMap= 0, toFloor=1, subzone=876, x=16510, xDir="lt", yMin=15920, yMax=16740 },
		{ fromMap= 0, toFloor=1, subzone=876, y=15925, yDir="gt", xMin=15985, xMax=16525 },
		{ onArrival=true, toFloor=1, subzone=876 },
	},
	[981]  = {
		{ fromMap=440, toFloor=1, subzone=981, indoors=true },
		{ fromFloor=1, toMap=440, subzone=981, outdoors=true },
	},
	[982]  = {
		{ fromMap=440, toFloor=1, subzone=982, indoors=true },
		{ fromFloor=1, toMap=440, subzone=982, outdoors=true },
	},
	[2257] = {
		{ fromMap=1519, toFloor=1, subzone=2257 },
		{ onArrival=true, toFloor=1, subzone=2257, yMin=2313, yMax=2542 },
		{ fromMap=1537, toFloor=2, subzone=2257 },
		{ onArrival=true, toFloor=2, subzone=2257, yMin=-42, yMax=178 },
		{ fromMap=-1, toFloor=1, y=2314, yDir="gt" },
		{ fromMap=-1, toFloor=2, y=179, yDir="lt" },
	},
	[3446] = {
		{ fromMap=1377, toFloor=1, subzone=3446, indoors=true },
		{ fromFloor=1, toMap=1377, subzone=3446, outdoors=true },
	},
	[5000] = {
		{ fromMap=1, toFloor=1, subzone=132, indoors=true },
		{ fromFloor=1, toMap=1, subzone=132, outdoors=true },
	},	
}

DMV_MicrodungeonFloorMapRects = {
	[35]   = { [1] = { locLeft=-27,		   locRight=-306,		locTop=-8500,	  locBottom=-8686		}},
	[54]   = { [1] = { locLeft=-445.875,   locRight=-769.125,	locTop=-8985,	  locBottom=-9200.5		}},
	[111]  = { [1] = { locLeft=1570.5,	   locRight=1293.5,		locTop=-9798.667, locBottom=-9983.333	}},
	[113]  = { [1] = { locLeft=2096.25,	   locRight=1833.75,	locTop=-10430,	  locBottom=-10605		}},
	[134]  = { [1] = { locLeft=-1542.99512,locRight=-1917.00488,locTop=-5486.83,  locBottom=-5736.17	}},
	[135]  = { [1] = { locLeft=848.060364, locRight=506.1772,	locTop=-5484.786, locBottom=-5719.17725	}},
	[136]  = { [1] = { locLeft=32.75,	   locRight=-472.75,	locTop=-5313,	  locBottom=-5650		}},
	[155]  = { [1] = { locLeft=2020,	   locRight=1800,		locTop=2123.3335, locBottom=1976.66675	}},
	[257]  = { [1] = { locLeft=1140,	   locRight=660,		locTop=11035,	  locBottom=10715		}},
	[258]  = { [1] = { locLeft=1249.80029, locRight=970.1997,	locTop=10211.7,	  locBottom=10025.3		}},
	[360]  = { [1] = { locLeft=-818,	   locRight=-1559,		locTop=-1436,	  locBottom=-1930		}},
	[365]  = { [1] = { locLeft=-4166.5,	   locRight=-4432.5,	locTop=5.500333,  locBottom=-171.833008	}},
	[371]  = { [1] = { locLeft=-4622.5,	   locRight=-4880.5,	locTop=971.25,	  locBottom=799.25		}},
	[540]  = { [1] = { locLeft=-983.75,	   locRight=-1366.25,	locTop=-7930,	  locBottom=-8185		}},
	[800]  = { [1] = { locLeft=245,		   locRight=-85,		locTop=-6020,	  locBottom=-6240		}},
	[817]  = { [1] = { locLeft=-4629,	   locRight=-4899,		locTop=1580.5,	  locBottom=1400.5		}},
	[818]  = { [1] = { locLeft=580.005,	   locRight=229.995,	locTop=-2263.33,  locBottom=-2496.67	}},
	[876]  = { [1] = { locLeft=16748,	   locRight=15920,		locTop=16525,	  locBottom=15984		}},
	[981]  = { [1] = { locLeft=-3612.5,	   locRight=-4497.5,	locTop=-8900,	  locBottom=-9490		}},
	[982]  = { [1] = { locLeft=-2190,	   locRight=-2940,		locTop=-7640,	  locBottom=-8140		}},
	[3446] = { [1] = { locLeft=161.255,	   locRight=-91.2549,	locTop=-6183.33,  locBottom=-6351.67	}},
	[5000] = { [1] = { locLeft=508.245117, locRight=241.754883,	locTop=-6445.67,  locBottom=-6623.33	}},
	[57]   = {
		[1] = { locLeft=281.75,		locRight=41.75,		 locTop=-9700,	  locBottom=-9860	 },
		[2] = { locLeft=289.25,		locRight=34.25,		 locTop=-9710,	  locBottom=-9880	 },
	},
	[262]  = {
		[1] = { locLeft=1685.00488,	locRight=1454.99512, locTop=9881.67,  locBottom=9728.33	 },
		[2] = { locLeft=1735.00488,	locRight=1354.99512, locTop=9931.67,  locBottom=9678.33  },
	},
	[372]  = {
		[1] = { locLeft=-5052.49951,locRight=-5177.50049,locTop=-203.333, locBottom=-286.667 },
		[2] = { locLeft=-5052.49951,locRight=-5177.50049,locTop=-203.333, locBottom=-286.667 },
	},
	[2257] = {
		[1] = { locLeft=2623.5,		locRight=2311.5,	 locTop=95.5,	  locBottom=-112.5	 },
		[2] = { locLeft=187.5,		locRight=-121.5,	 locTop=95.5,	  locBottom=-112.5	 },
	},
}


do
	local sections = {
		{ DMV_MicrodungeonByMapID, DMV_EntranceByMapID },
		{ DMV_MicrodungeonFloors, DMV_EntranceFloors },
		{ DMV_MicrodungeonFloorNames, DMV_EntranceFloorNames },
		{ DMV_MicrodungeonTransitions, DMV_EntranceTransitions },
		{ DMV_MicrodungeonFloorMapRects, DMV_EntranceFloorMapRects },
	}
	for _, section in ipairs(sections) do
		for key, value in pairs(section[1]) do section[2][key] = value end
	end
end

-- [parent AreaTable ID] = { DMV map IDs }; instances use Map.dbc IDs, entrances/caves use AreaTable IDs.
-- Use { mapID, floor } for a floor-specific right-click / Zoom Out destination.
DMV_ParentMaps = {
	[1]    = { 90, 134, 135, 136, 721, 800, 5000 },
	[3]    = { 70, 1337 },
	[8]    = { 109, 1477 },
	[12]   = { 35, 54, 57 },
	[14]   = { 365, 371, 372, 817 },
	[15]   = { 249 },
	[17]   = { 43, 47, 129, 718, 722 },
	[28]   = { 289 },
	[33]   = { 309 },
	[40]   = { 36, 111, 113, 1581 },
	[46]   = { 25, 229, 230, 409, 469 },
	[85]   = { 155, 189, 796 },
	[130]  = { 33 },
	[139]  = { 329, 533 },
	[141]  = { 257, 258, 262 },
	[215]  = { 360, 818 },
	[331]  = { 48, 719 },
	[357]  = { 429, 2557 },
	[405]  = { 349, 2100 },
	[440]  = { 209, 981, 982 },
	[490]  = { 540 },
	[1377] = { 509, 531, 3446, 3478 },
	[1519] = { 34, { 2257, 1 } },
	[1537] = { { 2257, 2 } },
	[1637] = { 389 },
}

-- Area IDs in the tables above become the game's own localized names.
local function ResolveAreaNames(entries, first, last)
	for _, entry in pairs(entries) do
		for i = first, last or table.getn(entry) do
			if type(entry[i]) == "number" then entry[i] = C_Map.GetAreaInfo(entry[i]) end
		end
	end
end
ResolveAreaNames(DMV_DungeonByMapID, 2, 2)
ResolveAreaNames(DMV_EntranceByMapID, 2, 2)
ResolveAreaNames(DMV_FloorNames, 1)
ResolveAreaNames(DMV_EntranceFloorNames, 1)