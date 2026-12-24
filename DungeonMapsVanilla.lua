-- DungeonMapsVanilla.lua

local L = DMV_L

-- ClassicAPI's own UnitPosition: SuperWoW replaces the global one with a
-- different return shape. Returns x, y, z, Map.dbc map ID.
DMV_UnitPosition = C_PlayerInfo.UnitPosition

local DMV_Frames = {}
local DMV_Textures = {}
local DMV_CurrentDungeon = nil
local DMV_InstanceBrowseMode = nil   -- Selected map category
local DMV_InstanceZoneID = nil		 -- selected ID in zone dropdown
local DMV_CurrentFloor = 1
local DMV_Initialized = false
local DMV_Visible = false
local DMV_ClickFrame = nil
local DMV_Container = nil
local DMV_BossPins = {}
DMV_BossPinList = DMV_BossPins	-- read by DMV_Compat (Magnify mouse clipping)
-- Names resolved through ClassicAPI, keyed by tokens such as "n11324".
-- Values are strings, quest {title, level} or item {name, quality} tables;
-- false means a request is pending.
local DMV_NameCache = {}

-- Item rarity colors.
local DMV_ITEM_QUALITY_COLORS = {
	[0] = "ff9d9d9d", -- Poor
	[1] = "ffffffff", -- Common
	[2] = "ff1eff00", -- Uncommon
	[3] = "ff0070dd", -- Rare
	[4] = "ffa335ee", -- Epic
	[5] = "ffff8000", -- Legendary
	[6] = "ffe6cc80", -- Artifact
}

-- Forward declarations (defined further down).
local DMV_ResolveIDName
local DMV_FormatItemText
local DMV_FormatQuestText
local DMV_ResolveCommentItems
local DMV_CalibMode = false
local DMV_MapScale = 0.99
local DMV_LastKnownFloor = {}
local DMV_ActualFloor = 1   -- The floor the player is physically on (may differ from DMV_CurrentFloor when browsing)
local DMV_PrevPos = { x = nil, y = nil, z = nil }
local DMV_PreviewMode = false
-- Dungeon entrance state (see "Dungeon entrances" further down).
local DMV_EntranceKey = nil		 -- active entrance key, or nil

-- Dungeon map is 4x3 tiles of 256x256 = 1024x768
local TILE_SIZE = 256
local MAP_COLS = 4
local MAP_ROWS = 3
local MAP_W = TILE_SIZE * MAP_COLS  -- 1024
local MAP_H = TILE_SIZE * MAP_ROWS  -- 768

-- Player arrow
local DMV_PlayerArrow = nil
local ARROW_SIZE = 24
local DMV_PlayerMapPosBuf = { x = 0, y = 0 }

-- Markers, member blips and the player arrow are frames that only handle
-- the mouse (tooltips, clicks, calibration drags). They sit in the
-- FULLSCREEN_DIALOG strata, above DMV_ClickFrame, at these levels above
-- DMV_Container: markers < member blips < the player's own arrow.
local PIN_LEVEL, BLIP_LEVEL, ARROW_LEVEL = 15, 18, 20

-- Draw all overlay images on DMV_OverlayDraw in a fixed order:
-- BACKGROUND markers, BORDER hover glow, ARTWORK blips, OVERLAY arrow/labels.
-- Mouse frames use separate levels; image order does not depend on them.
-- Keeping this draw frame on the map strata lets other windows cover it.
local DRAW_LEVEL = 15
local DMV_OverlayDraw = nil

local function DMV_GetOverlayDraw()
	if DMV_OverlayDraw then return DMV_OverlayDraw end
	local f = CreateFrame("Frame", "DMV_OverlayDraw", DMV_Container)
	f:SetAllPoints(DMV_Container)
	f:SetFrameLevel(DMV_Container:GetFrameLevel() + DRAW_LEVEL)
	f:EnableMouse(false)
	DMV_OverlayDraw = f
	return f
end

-- A texture (or font string) drawn by DMV_OverlayDraw on top of `owner`.
-- Textures cover the owner. Shown or hidden through DMV_BindImages.
local function DMV_CreateOverlayRegion(owner, layer, isText)
	local draw = DMV_GetOverlayDraw()
	local r
	if isText then
		r = draw:CreateFontString(nil, layer, "GameFontNormalSmall")
	else
		r = draw:CreateTexture(nil, layer)
		r:SetAllPoints(owner)
	end
	if not owner:IsShown() then r:Hide() end
	return r
end

-- Wrap each mouse frame's Show/Hide to keep its separate images in sync.
-- This also covers hides during window closure, when OnHide may be skipped.
local function DMV_BindImages(owner, onShow, onHide)
	local show, hide = owner.Show, owner.Hide
	owner.dmvImagesShown = owner:IsShown() and true or false
	owner.Show = function(self)
		show(self)
		if not owner.dmvImagesShown then
			owner.dmvImagesShown = true
			onShow()
		end
	end
	owner.Hide = function(self)
		hide(self)
		if owner.dmvImagesShown then
			owner.dmvImagesShown = false
			onHide()
		end
	end
end

-- ClassicAPI 1.24.4+: an existing intrinsic postcall survives SetScript.
-- Empty intrinsic bindings return false, so install a normal hook instead.
-- Return true only when the persistent postcall was installed.
function DMV_HookScriptPost(frame, script, fn)
	if frame:HookScript(script, fn, LE_SCRIPT_BINDING_TYPE_INTRINSIC_POSTCALL) then
		return true
	end
	frame:HookScript(script, fn)
	return false
end

-- Report an error through the error handler instead of hiding it.
local function DMV_SafeCall(fn)
	local ok, err = pcall(fn)
	if not ok then
		local handler = geterrorhandler and geterrorhandler()
		if handler then handler(err) end
	end
end

local function GetContinentDropdown()
	return WorldMapContinentDropdown or WorldMapContinentDropDown
end

local function GetZoneDropdown()
	return WorldMapZoneDropdown or WorldMapZoneDropDown
end

-- Leave instance browse mode (real continent/zone shown in the dropdowns).
local function DMV_ClearBrowseState()
	DMV_InstanceBrowseMode = nil
	DMV_InstanceZoneID = nil
end

local DMV_BrowseCategories = {
	{ mode = "dungeon", label = "Dungeons", setting = "browseDungeons", default = true },
	{ mode = "raid", label = "Raids", setting = "browseRaids", default = true },
	{ mode = "entrance", label = "Dungeon Entrances", setting = "browseEntrances", default = false },
	{ mode = "microdungeon", label = "Micro Dungeons", setting = "browseMicroDungeons", default = false },
}
local DMV_BrowseLabels = {}
for _, category in ipairs(DMV_BrowseCategories) do
	DMV_BrowseLabels[category.mode] = L[category.label]
end

local function DMV_IsBrowseCategoryEnabled(category)
	local value = DMV_Settings and DMV_Settings[category.setting]
	if value == nil then return category.default end
	return value and true or false
end

local function DMV_GetBrowseCategoryID(mode)
	local categoryID = table.getn({ GetMapContinents() })
	for _, category in ipairs(DMV_BrowseCategories) do
		if DMV_IsBrowseCategoryEnabled(category) then
			categoryID = categoryID + 1
			if category.mode == mode then return categoryID end
		end
	end
	return nil
end

local function DMV_ApplyBrowseModeText(continentDD)
	local label = DMV_BrowseLabels[DMV_InstanceBrowseMode]
	if continentDD and label then UIDropDownMenu_SetText(label, continentDD) end
end

-- Select the active instance (DMV_InstanceZoneID) in the zone dropdown.
local function DMV_ApplyInstanceZoneText(zoneDD, list)
	local selectedEntry = DMV_InstanceZoneID and list[DMV_InstanceZoneID]
	if zoneDD and selectedEntry then
		UIDropDownMenu_SetSelectedID(zoneDD, DMV_InstanceZoneID)
		UIDropDownMenu_SetText(selectedEntry.name, zoneDD)
	end
end

local function DMV_ApplyActiveEntranceZoneText(zoneDD)
	if not zoneDD or not DMV_Visible or not DMV_IsViewingEntrance() then return end
	local entry = DMV_EntranceByMapID[DMV_EntranceKey]
	UIDropDownMenu_SetSelectedID(zoneDD, GetCurrentMapZone() or 0)
	UIDropDownMenu_SetText(entry[2], zoneDD)
end

-- Find the map canvas frame
local function GetMapCanvas()
	if WorldMapDetailFrame then return WorldMapDetailFrame end
	if WorldMapButton then return WorldMapButton end
	if WorldMapFrame.ScrollContainer then return WorldMapFrame.ScrollContainer end
	return WorldMapFrame
end

local DMV_SCALE_MIN, DMV_SCALE_MAX = 0.5, 1.0

local function DMV_ClampScale(s)
	if s < DMV_SCALE_MIN then return DMV_SCALE_MIN end
	if s > DMV_SCALE_MAX then return DMV_SCALE_MAX end
	return s
end

-- Apply user configured scale to the overlay container
function DMV_ApplyContainerLayout()
	if not DMV_Container then return end
	if not DMV_Settings then DMV_Settings = {} end
	local s = DMV_ClampScale(DMV_Settings.overlayScale or 1.0)
	DMV_Container:SetScale(s)
	DMV_Container:ClearAllPoints()
	local canvas = GetMapCanvas()
	DMV_Container:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, 0)
end

-- Generate texture path for a dungeon tile
function DMV_GetTexturePath(dungeonName, floor, tileIndex)
	return "Interface\\AddOns\\DungeonMapsVanilla\\Maps\\" .. dungeonName .. "\\" .. dungeonName .. floor .. "_" .. tileIndex
end

-- Calibration readout for a point dx, dy (DMV_Container units from its top
-- left). Markers use their own coordinate system (percent of the 1024x768
-- tile grid x DMV_MapScale); the coordinate display and the arrow use percent
-- of the visible canvas. Both are printed, labelled, so DungeonData values
-- are not confused with the on-screen coordinates.
local function DMV_CalibCoordsText(dx, dy)
	local canvas = GetMapCanvas()
	return string.format("marker x=%.1f, y=%.1f  (map x=%.1f, y=%.1f)",
		dx / (MAP_W * DMV_MapScale) * 100, dy / (MAP_H * DMV_MapScale) * 100,
		dx / canvas:GetWidth() * 100, dy / canvas:GetHeight() * 100)
end

-- Player arrow in dungeons and raids.
-- Positioned from DMV_UnitPosition("player") and the floor's DMV_FloorMapRects entry
-- (GetPlayerMapPosition returns 0,0 inside instances).
local function DMV_CreatePlayerArrow()
	if DMV_PlayerArrow then return end
	if not DMV_Container then return end

	-- Takes the mouse above the markers and member blips. Its image is in
	-- DMV_OverlayDraw's top layer, so it is drawn on top of theirs.
	local arrow = CreateFrame("Frame", "DMV_PlayerArrow", DMV_Container)
	arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
	arrow:SetFrameStrata("FULLSCREEN_DIALOG")
	arrow:SetFrameLevel(DMV_Container:GetFrameLevel() + ARROW_LEVEL)
	arrow:Hide()

	-- Use the minimap arrow atlas, with a texture fallback for missing atlas art.
	local tex = DMV_CreateOverlayRegion(arrow, "OVERLAY")

	tex:SetAtlas("MinimapArrow", false)
	if not tex:GetTexture() then
		-- Fallback: use a simple arrow-like texture
		tex:SetTexture("Interface\\Minimap\\MinimapArrow")
	end
	tex:SetVertexColor(1, 1, 1)

	arrow.tex = tex
	arrow:EnableMouse(true)

	arrow:SetScript("OnEnter", function()
		arrow.hovered = true
		DMV_ShowUnitTooltip(arrow)
	end)

	arrow:SetScript("OnLeave", function()
		arrow.hovered = false
		WorldMapTooltip:Hide()
	end)
	DMV_BindImages(arrow, function() tex:Show() end, function() tex:Hide() end)
	arrow:SetScript("OnHide", function()
		if arrow.hovered then
			arrow.hovered = false
			WorldMapTooltip:Hide()
		end
		-- The ping is anchored to the arrow but lives in another parent, so
		-- it mirrors the arrow's visibility here instead of polling it.
		if DMV_OnArrowVisibility then DMV_OnArrowVisibility(false) end
	end)
	arrow:SetScript("OnShow", function()
		if DMV_OnArrowVisibility then DMV_OnArrowVisibility(true) end
	end)

	DMV_PlayerArrow = arrow
	-- Keeps the mouse order and Atlas on top (both defined below).
	DMV_ApplyOverlayLevels()
end

-- Instance cache: the instance can only change behind a loading screen, so
-- GetInstanceInfo() is read once per PLAYER_ENTERING_WORLD instead of every
-- frame. Until the first refresh it is read live.
local DMV_InstCacheValid, DMV_InstCacheType, DMV_InstCacheMapID = false, nil, nil

function DMV_RefreshInstanceCache()
	local _, instanceType, _, _, _, _, _, instanceMapID = GetInstanceInfo()
	DMV_InstCacheType, DMV_InstCacheMapID = instanceType, instanceMapID
	DMV_InstCacheValid = true
end

-- Returns instanceType, instanceMapID.
function DMV_GetInstanceCached()
	if not DMV_InstCacheValid then DMV_RefreshInstanceCache() end
	return DMV_InstCacheType, DMV_InstCacheMapID
end

-- Map metadata lookups shared by instances (DMV_Dungeon*) and dungeon
-- entrances (DMV_Entrance*). Entrances are keyed by their real AreaTable zone
-- ID and kept strictly separate from DMV_DungeonByMapID via mapKind ("entrance"
-- vs "instance"), so zone IDs can never collide with instance map IDs.
function DMV_GetMapEntry(mapID, mapKind)
	if not mapID then return nil end
	if mapKind == "entrance" then
		return DMV_EntranceByMapID and DMV_EntranceByMapID[mapID]
	elseif mapKind == "instance" then
		return DMV_DungeonByMapID and DMV_DungeonByMapID[mapID]
	end
	return (DMV_DungeonByMapID and DMV_DungeonByMapID[mapID])
		or (DMV_EntranceByMapID and DMV_EntranceByMapID[mapID])
end

function DMV_GetMapFloors(folder)
	if not folder then return nil end
	return (DMV_DungeonFloors and DMV_DungeonFloors[folder])
		or (DMV_EntranceFloors and DMV_EntranceFloors[folder])
end

function DMV_GetMapFloorNames(folder)
	if not folder then return nil end
	return (DMV_FloorNames and DMV_FloorNames[folder])
		or (DMV_EntranceFloorNames and DMV_EntranceFloorNames[folder])
end

function DMV_GetMapRects(mapID, mapKind)
	if not mapID then return nil end
	if mapKind == "entrance" then
		return DMV_EntranceFloorMapRects and DMV_EntranceFloorMapRects[mapID]
	elseif mapKind == "instance" then
		return DMV_FloorMapRects and DMV_FloorMapRects[mapID]
	end
	return (DMV_FloorMapRects and DMV_FloorMapRects[mapID])
		or (DMV_EntranceFloorMapRects and DMV_EntranceFloorMapRects[mapID])
end

function DMV_IsViewingEntrance()
	if DMV_PreviewMode or not DMV_EntranceKey then return false end
	local entry = DMV_EntranceByMapID and DMV_EntranceByMapID[DMV_EntranceKey]
	return entry ~= nil and DMV_CurrentDungeon == entry[1]
end

-- Keep both dropdowns on the active entrance or micro dungeon.
function DMV_ApplyEntranceZoneText()
	if not DMV_Visible or not DMV_IsViewingEntrance() then return end
	if not WorldMapFrame:IsVisible() then return end
	local mode = DMV_MicrodungeonByMapID[DMV_EntranceKey] and "microdungeon" or "entrance"
	DMV_SyncInstanceDropdowns(DMV_EntranceKey, mode)
end

-- Apply now and again next frame: the stock WORLD_MAP_UPDATE handler may run
-- after ours and reset the label.
local DMV_ZoneTextQueued = false
local function DMV_ApplyQueuedZoneText()
	DMV_ZoneTextQueued = false
	DMV_ApplyEntranceZoneText()
end
function DMV_QueueEntranceZoneText()
	DMV_ApplyEntranceZoneText()
	if not DMV_ZoneTextQueued then
		DMV_ZoneTextQueued = true
		C_Timer.After(0, DMV_ApplyQueuedZoneText)
	end
end

if WorldMapZoneDropDown_Update then
	local _origZoneDDUpdate = WorldMapZoneDropDown_Update
	WorldMapZoneDropDown_Update = function(a1, a2, a3)
		local r = _origZoneDDUpdate(a1, a2, a3)
		DMV_ApplyEntranceZoneText()
		return r
	end
end

-- The DMV map the player is physically on: a supported instance, or the
-- dungeon entrance area the player is in. Returns mapID, "instance" or
-- "entrance"; nil anywhere else.
function DMV_GetRealMapID()
	local instanceType, instanceMapID = DMV_GetInstanceCached()
	if instanceType == "party" or instanceType == "raid" then
		if instanceMapID and DMV_DungeonByMapID[instanceMapID] then return instanceMapID, "instance" end
		return nil
	end
	if DMV_EntranceKey and DMV_DungeonEntrances[DMV_EntranceKey] then
		return DMV_EntranceKey, "entrance"
	end
	return nil
end

-- Entrance map ID the player is in, or nil (read by DMV_FloorSync.lua).
function DMV_GetActiveEntrance()
	return DMV_EntranceKey
end

-- Forget the player's map position. Called on every path that does not draw
-- the arrow (another floor, preview, map closed, off the map), so the player
-- coordinates never keep showing an old value.
local function DMV_ClearPlayerMapPos()
	DMV_LastPlayerMapPos = nil
end

-- Keep an Atlas window opened by DMV above the overlay's mouse frames.
-- Raise it only when needed to avoid repeatedly re-sorting frame levels.
local DMV_RAISE_CONTROLS = {
	"DMV_ClickFrame", "DMV_LevelDropDown", "DMV_LevelDropDownButton",
	"DMV_LevelUpButton", "DMV_LevelDownButton",
	"DMV_BossPinDropDown", "DMV_BossPinDropDownButton",
}

local function DMV_AboveLevel(f, level)
	return f and f:GetFrameStrata() == "FULLSCREEN_DIALOG" and f:GetFrameLevel() >= level
end

local function DMV_AnyFrameAbove(level)
	if DMV_AboveLevel(DMV_PlayerArrow, level) then return true end
	for i = 1, table.getn(DMV_PartyBlips) do
		if DMV_AboveLevel(DMV_PartyBlips[i], level) then return true end
	end
	for _, pin in pairs(DMV_BossPins) do
		if DMV_AboveLevel(pin, level) then return true end
	end
	for i = 1, table.getn(DMV_RAISE_CONTROLS) do
		if DMV_AboveLevel(getglobal(DMV_RAISE_CONTROLS[i]), level) then return true end
	end
	return false
end

function DMV_RaiseAtlas()
	local af = AtlasFrame
	if af and af.DMV_OnTop and af.Raise and af:IsVisible()
		and DMV_AnyFrameAbove(af:GetFrameLevel()) then
		af:Raise()
	end
end

-- Put the marker, member blip and player arrow frames back at their levels
-- above DMV_Container (they decide which one gets the mouse). On the 1.12
-- client SetFrameStrata also moves a frame back to its parent's level + 1.
-- Only levels that differ are set: every change makes the client re-sort
-- the strata.
local function DMV_SetLevel(f, level)
	if f:GetFrameLevel() ~= level then f:SetFrameLevel(level) end
end

-- True while the mouse order still holds: DMV_ClickFrame < every marker <
-- every member blip < the player arrow. The client may renumber levels on
-- its own (keeping their order); that must not be undone on every map
-- update, or each update would push DMV above a raised Atlas window again.
local function DMV_OverlayLevelsInOrder()
	local below = -1
	local click = DMV_ClickFrame
	if click and click:GetFrameStrata() == "FULLSCREEN_DIALOG" then below = click:GetFrameLevel() end
	local top = below
	for _, pin in pairs(DMV_BossPins) do
		local l = pin:GetFrameLevel()
		if l <= below then return false end
		if l > top then top = l end
	end
	below = top
	for i = 1, table.getn(DMV_PartyBlips) do
		local l = DMV_PartyBlips[i]:GetFrameLevel()
		if l <= below then return false end
		if l > top then top = l end
	end
	if DMV_PlayerArrow and DMV_PlayerArrow:GetFrameLevel() <= top then return false end
	return true
end

function DMV_ApplyOverlayLevels()
	local c = DMV_Container
	if not c then return end
	if DMV_OverlayLevelsInOrder() then
		DMV_RaiseAtlas()
		return
	end
	local base = c:GetFrameLevel()
	for _, pin in pairs(DMV_BossPins) do DMV_SetLevel(pin, base + PIN_LEVEL) end
	for i = 1, table.getn(DMV_PartyBlips) do DMV_SetLevel(DMV_PartyBlips[i], base + BLIP_LEVEL) end
	if DMV_PlayerArrow then DMV_SetLevel(DMV_PlayerArrow, base + ARROW_LEVEL) end
	DMV_RaiseAtlas()
end

local function DMV_HidePlayerArrow()
	DMV_ClearPlayerMapPos()
	if DMV_PlayerArrow then DMV_PlayerArrow:Hide() end
end

function DMV_UpdatePlayerArrow()
	local arrow = DMV_PlayerArrow
	if not arrow or not DMV_Container then return end
	if not DMV_Visible or not DMV_CurrentDungeon or DMV_PreviewMode then DMV_HidePlayerArrow(); return end

	local instanceMapID, mapKind = DMV_GetRealMapID()
	if not instanceMapID then DMV_HidePlayerArrow(); return end
	local syncMapID = (mapKind == "entrance") and ("E" .. instanceMapID) or instanceMapID

	-- Drawn on the player's own floor, and on an overview floor whose map
	-- also covers it (Naxxramas floor 5), as member blips are.
	if DMV_CurrentFloor ~= DMV_ActualFloor
	   and not (DMV_FS and DMV_FS.FloorVisibleOn
				and DMV_FS.FloorVisibleOn(syncMapID, DMV_ActualFloor, DMV_CurrentFloor)) then
		DMV_HidePlayerArrow(); return
	end

	local posX, posY = DMV_UnitPosition("player")
	if not posY or not posX then DMV_HidePlayerArrow(); return end

	local floorRects = DMV_GetMapRects(instanceMapID, mapKind)
	local rect = floorRects and floorRects[DMV_CurrentFloor]
	if not rect or not rect.locLeft then DMV_HidePlayerArrow(); return end

	local width  = rect.locLeft - rect.locRight
	local height = rect.locTop  - rect.locBottom

	if width == 0 or height == 0 then DMV_HidePlayerArrow(); return end

	local mapX = (rect.locLeft - posY) / width  * 100
	local mapY = (rect.locTop  - posX) / height * 100

	if mapX < 0 or mapX > 100 or mapY < 0 or mapY > 100 then
		DMV_HidePlayerArrow(); return
	end

	-- Read by DMV's player coordinate display and by third-party addons.
	-- One table is reused because this runs every frame while the map is open.
	DMV_PlayerMapPosBuf.x = mapX
	DMV_PlayerMapPosBuf.y = mapY
	DMV_LastPlayerMapPos = DMV_PlayerMapPosBuf

	-- The shared draw layer sets image order; leave frame levels unchanged here.

	-- Map percentages are relative to the visible canvas (WorldMapDetailFrame,
	-- 1002x668); the 1024x768 tile grid overhangs it, as stock map tiles do.
	local canvas = GetMapCanvas()
	local px =  (mapX / 100) * canvas:GetWidth()
	local py = -(mapY / 100) * canvas:GetHeight()

	-- Anchor and rotation are only touched when they change.
	if not arrow.px or math.abs(px - arrow.px) > 0.01 or math.abs(py - arrow.py) > 0.01 then
		arrow:ClearAllPoints()
		arrow:SetPoint("CENTER", DMV_Container, "TOPLEFT", px, py)
		arrow.px, arrow.py = px, py
	end

	local facing = GetPlayerFacing()
	if facing ~= arrow.facing then
		arrow.tex:SetRotation(facing)
		arrow.facing = facing
	end

	arrow:Show()
end

-- Party member blips
DMV_PartyBlips = {}
DMV_BLIP_SIZE = 8

-- One texture per blip type (partymember.blp, raidmember.blp). Each is an
-- atlas of the same blip pre-drawn pixel-exact at every on-screen size
-- (DMV_BlipAtlas.lua holds the cells). Each crop includes a transparent
-- border, keeping filtered edge pixels soft instead of forming rectangles.
-- The visible blip is sized to a whole number of physical screen pixels and
-- shows the cell drawn at exactly that size: no aliasing when small, no blur
-- when big. Raid cells carry the group number baked in (variant 1-8, 0 = none),
-- drawn with the art, so no font string is scaled onto the blip.
local BLIP_TEX_DIR = "Interface\\AddOns\\DungeonMapsVanilla\\Assets\\"
local BLIP_TEX_PARTY = BLIP_TEX_DIR .. "partymember"
local BLIP_TEX_RAID  = BLIP_TEX_DIR .. "raidmember"
local function DMV_BlipTexture(isParty)
	return isParty and BLIP_TEX_PARTY or BLIP_TEX_RAID
end
-- Physical pixels per UI unit at scale 1 (the UI is 768 units tall).
local function DMV_ScreenPixelRatio()
	local res = GetCVar("gxResolution")
	local _, _, h = string.find(res or "", "%d+x(%d+)")
	h = tonumber(h)
	if not h or h <= 0 then h = 768 end
	return h / 768
end
-- Closest pre-drawn size to `px` (sizes list is ascending).
local function DMV_BlipCell(sizes, px)
	local best = sizes[1]
	for i = 1, table.getn(sizes) do
		local c = sizes[i]
		if math.abs(c - px) < math.abs(best - px) then best = c end
	end
	return best
end
-- Add the atlas' transparent border outside the visible artwork. When the
-- largest cell is scaled up, its border scales by the same factor.
function DMV_BlipFramePixels(px, cell)
	local padding = DMV_BlipAtlas and DMV_BlipAtlas.padding or 0
	if not cell or cell <= 0 then return px end
	return px + (2 * padding * px) / cell
end
local function DMV_ApplyBlipCell(blip)
	local set = DMV_BlipAtlas and DMV_BlipAtlas[blip.isParty and "party" or "raid"]
	if not set or not blip.cellPx then return end
	local variant = (not blip.isParty) and tonumber(blip.group) or 0
	local c = (set[variant] and set[variant][blip.cellPx]) or set[0][blip.cellPx]
	local key = blip.cellPx .. ":" .. variant .. ":" .. (blip.isParty and "p" or "r")
	if c and blip.cellKey ~= key then
		blip.cellKey = key
		blip.tex:SetTexCoord(c[1], c[2], c[3], c[4])
	end
end
-- Blip sizes are user settings (options panel), clamped to this range.
DMV_BLIP_SIZE_MIN, DMV_BLIP_SIZE_MAX = 4, 30
-- Raid blips below this slider value never show a group number.
DMV_GROUP_NUMBER_MIN_SIZE = 12

function DMV_GetBlipSize(isParty)
	local v = DMV_Settings and (isParty and DMV_Settings.partyBlipSize or DMV_Settings.raidBlipSize)
	v = tonumber(v) or DMV_BLIP_SIZE
	if v < DMV_BLIP_SIZE_MIN then v = DMV_BLIP_SIZE_MIN elseif v > DMV_BLIP_SIZE_MAX then v = DMV_BLIP_SIZE_MAX end
	return v
end

-- Resize the blip artwork, including any baked-in group number.
-- Divide by DMV_BlipZoomDiv so Magnify zoom keeps the on-screen size steady.
DMV_BlipZoomDiv = 1
local function DMV_SetBlipSize(blip, size)
	local zoom = DMV_BlipZoomDiv or 1
	local ppu = blip:GetEffectiveScale() * DMV_ScreenPixelRatio()	-- includes zoom
	local set = DMV_BlipAtlas and DMV_BlipAtlas[blip.isParty and "party" or "raid"]
	local px = math.floor(size * ppu / zoom + 0.5)
	if px < 1 then px = 1 end
	-- The atlas has one cell per whole pixel size, so every slider step
	-- that changes the on-screen pixel size picks a cell exactly that big.
	-- Past the largest cell the biggest one is scaled up instead of capping.
	local cell = set and DMV_BlipCell(set.sizes, px) or px
	if px < cell then px = cell end
	-- The crop's transparent border adds frame pixels around the unchanged
	-- visible size, and the centre anchor compensates for that extra border.
	local framePx = DMV_BlipFramePixels(px, set and cell or nil)
	local key = framePx .. ":" .. ppu
	local changed = blip.sizeKey ~= key
	if changed then
		blip.sizeKey = key
		blip:SetSize(framePx / ppu, framePx / ppu)
	end
	blip.cellPx = cell
	blip.framePx = framePx
	blip.ppu = ppu
	DMV_ApplyBlipCell(blip)
	-- The blip is anchored by its TOPLEFT, offset by half its size from the
	-- member's position. When the size changes (options sliders, zoom), that
	-- offset must be recomputed now, or the blip drifts off its member until
	-- the member moves again.
	if changed and blip.px and blip.py and DMV_PlaceBlip then
		DMV_PlaceBlip(blip, blip.px, blip.py)
	end
end
-- Anchor a blip centred on (px, py).
function DMV_PlaceBlip(blip, px, py)
	blip:ClearAllPoints()
	blip:SetPoint("CENTER", DMV_Container, "TOPLEFT", px, py)
end
-- Member blips are fully refreshed (roster, names, floors, textures,
-- visibility) at 20 Hz. In between, the blips already shown only follow
-- their members' positions (DMV_MovePartyBlips), every frame like the arrow.
local BLIP_REFRESH   = 0.05
local BLIP_MOVE_EPS  = 0.1	-- re-anchor a blip only after it moved this many screen pixels
local DMV_BlipElapsed = 0	-- time since the last blip refresh

-- Set by the last full refresh, read by DMV_MovePartyBlips: the number of
-- blip slots in use and the floor rect / canvas size they were placed with.
local DMV_BlipMoveCount = 0
local DMV_BlipLocLeft, DMV_BlipLocTop, DMV_BlipW, DMV_BlipH = 0, 0, 1, 1
local DMV_BlipCanvasW, DMV_BlipCanvasH, DMV_BlipEps = 0, 0, BLIP_MOVE_EPS

-- Unit tokens and per-frame work lists, built once and reused every frame.
local DMV_RAID_UNITS, DMV_PARTY_UNITS = {}, {}
for i = 1, 40 do DMV_RAID_UNITS[i] = "raid" .. i end
for i = 1, 4 do DMV_PARTY_UNITS[i] = "party" .. i end
local DMV_BlipUnits, DMV_BlipSameParty, DMV_RaidSubgroups = {}, {}, {}
local DMV_BlipSubgroup = {}	-- group number per blip slot, nil outside a raid
-- Class per unit token. A token only changes owner on a roster change, so
-- this is cleared on every roster refresh; unknown classes are retried.
local DMV_UnitClassCache = {}

-- Raid roster cache: subgroups and the player's own row are re-read only when
-- the roster changes (RAID_ROSTER_UPDATE / PARTY_MEMBERS_CHANGED / entering
-- the world), not every frame while the map is open.
local DMV_RosterDirty = true
local DMV_RosterNumRaid, DMV_RosterPlayerIndex, DMV_RosterPlayerSubgroup = 0, nil, nil

local function DMV_RefreshRosterCache()
	local numRaid = GetNumRaidMembers()
	local playerName = UnitName("player")
	local playerIndex, playerSubgroup = nil, nil
	for i = 1, numRaid do
		local name, _, subgroup = GetRaidRosterInfo(i)
		DMV_RaidSubgroups[i] = subgroup
		-- Unit tokens can lag behind the roster while it is being rebuilt, so
		-- the roster name is checked as well.
		if not playerIndex and (UnitIsUnit(DMV_RAID_UNITS[i], "player")
				or (name and name == playerName)) then
			playerIndex, playerSubgroup = i, subgroup
		end
	end
	for i = numRaid + 1, 40 do DMV_RaidSubgroups[i] = nil end
	wipe(DMV_UnitClassCache)
	DMV_RosterNumRaid = numRaid
	DMV_RosterPlayerIndex, DMV_RosterPlayerSubgroup = playerIndex, playerSubgroup
	-- Without the player's own row every member would get the raid texture
	-- and the player a blip under the arrow: read the roster again next time.
	DMV_RosterDirty = numRaid > 0 and not playerIndex
end

local DMV_RosterEventFrame = CreateFrame("Frame", "DMV_RosterEventFrame")
DMV_RosterEventFrame:RegisterEvent("RAID_ROSTER_UPDATE")
DMV_RosterEventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
DMV_RosterEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
DMV_RosterEventFrame:SetScript("OnEvent", function()
	DMV_RosterDirty = true
	DMV_BlipElapsed = BLIP_REFRESH	-- redraw the blips on the next frame
end)

-- Tooltip listing every group member under the cursor (player arrow
-- included), as the stock world map does for stacked party members.
function DMV_ShowUnitTooltip(owner)
	local text
	local arrow = DMV_PlayerArrow
	if arrow and arrow:IsVisible() and (arrow == owner or (MouseIsOver and MouseIsOver(arrow))) then
		text = UnitName("player")
	end
	for i = 1, table.getn(DMV_PartyBlips) do
		local blip = DMV_PartyBlips[i]
		if blip:IsVisible() and blip.name
		   and (blip == owner or (MouseIsOver and MouseIsOver(blip))) then
			text = text and (text .. "\n" .. blip.name) or blip.name
		end
	end
	if not text then WorldMapTooltip:Hide(); return end
	local x = owner:GetCenter()
	local parentX = DMV_Container:GetCenter()
	WorldMapTooltip:SetOwner(owner, (x and parentX and x > parentX) and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
	WorldMapTooltip:SetText(text)
	WorldMapTooltip:Show()
end

local function DMV_GetOrCreateBlip(i)
	if DMV_PartyBlips[i] then return DMV_PartyBlips[i] end
	if not DMV_Container then return nil end

	-- Takes the mouse above the markers (container +15), below the player
	-- arrow (+20). Its image is in DMV_OverlayDraw's ARTWORK layer.
	local blip = CreateFrame("Frame", "DMV_PartyBlip"..i, DMV_Container)
	blip:SetSize(DMV_BLIP_SIZE, DMV_BLIP_SIZE)
	blip:SetFrameStrata("FULLSCREEN_DIALOG")
	blip:SetFrameLevel(DMV_Container:GetFrameLevel() + BLIP_LEVEL)
	blip:Hide()

	local tex = DMV_CreateOverlayRegion(blip, "ARTWORK")
	tex:SetTexture(BLIP_TEX_PARTY)
	blip.tex = tex

	DMV_SetBlipSize(blip, DMV_BLIP_SIZE)

	blip:EnableMouse(true)
	blip:SetScript("OnEnter", function()
		blip.hovered = true
		DMV_ShowUnitTooltip(blip)
	end)
	blip:SetScript("OnLeave", function()
		blip.hovered = false
		WorldMapTooltip:Hide()
	end)
	DMV_BindImages(blip, function()
		tex:Show()
	end, function()
		tex:Hide()
	end)
	blip:SetScript("OnHide", function()
		blip.live = false
		if blip.hovered then
			blip.hovered = false
			WorldMapTooltip:Hide()
		end
	end)

	DMV_PartyBlips[i] = blip
	DMV_ApplyOverlayLevels()
	return blip
end

local function DMV_HideBlips(fromIndex)
	fromIndex = fromIndex or 1
	for i = fromIndex, table.getn(DMV_PartyBlips) do
		local blip = DMV_PartyBlips[i]
		blip.live = false
		blip:Hide()
	end
	if DMV_BlipMoveCount >= fromIndex then DMV_BlipMoveCount = fromIndex - 1 end
end

-- Between full refreshes, move shown blips to their live client positions.
-- Hides members who went offline; broadcast positions wait for the full refresh.
local function DMV_MovePartyBlips()
	local n = DMV_BlipMoveCount
	if n == 0 then return end
	local left, top, width, height = DMV_BlipLocLeft, DMV_BlipLocTop, DMV_BlipW, DMV_BlipH
	local canvasW, canvasH, moveEps = DMV_BlipCanvasW, DMV_BlipCanvasH, DMV_BlipEps
	local abs = math.abs
	for i = 1, n do
		local blip = DMV_PartyBlips[i]
		if blip and blip.live and not UnitIsConnected(blip.unit) then
			-- Went offline since the last full refresh.
			blip.live = false
			blip:Hide()
		elseif blip and blip.live then
			local posX, posY = DMV_UnitPosition(blip.unit)
			if posY and posX then
				-- Same arithmetic as the full refresh.
				local mapX = (left - posY) / width  * 100
				local mapY = (top  - posX) / height * 100
				if mapX >= 0 and mapX <= 100 and mapY >= 0 and mapY <= 100 then
					local px, py = (mapX / 100) * canvasW, -(mapY / 100) * canvasH
					if abs(px - blip.px) > moveEps or abs(py - blip.py) > moveEps then
						DMV_PlaceBlip(blip, px, py)
						blip.px, blip.py = px, py
					end
				end
			end
		end
	end
end

function DMV_UpdatePartyBlips()
	if not DMV_Container then return end
	if not DMV_Visible or not DMV_CurrentDungeon or DMV_PreviewMode then DMV_HideBlips(); return end
	local showParty = not (DMV_Settings and DMV_Settings.showPartyBlips == false)
	local showRaid  = not (DMV_Settings and DMV_Settings.showRaidBlips  == false)
	if not showParty and not showRaid then DMV_HideBlips(); return end

	-- Without the floor-sync module the old rule applies: members are only
	-- drawn while the player views their own floor. With it, each member is
	-- drawn on the floor they are known to be on (see DMV_FloorSync.lua).
	local shouldShow = DMV_FS_ShouldShowUnit
	local syncedPos = DMV_FS_GetSyncedPosition
	if not shouldShow and DMV_CurrentFloor ~= DMV_ActualFloor then DMV_HideBlips(); return end

	local instanceMapID, mapKind = DMV_GetRealMapID()
	if not instanceMapID then DMV_HideBlips(); return end
	local syncMapID = (mapKind == "entrance") and ("E" .. instanceMapID) or instanceMapID
	-- An entrance map shares the world with the continent around it.
	local entrance = (mapKind == "entrance") and DMV_DungeonEntrances[instanceMapID] or nil

	local floorRects = DMV_GetMapRects(instanceMapID, mapKind)
	local rect = floorRects and floorRects[DMV_CurrentFloor]
	if not rect or not rect.locLeft then DMV_HideBlips(); return end

	local width  = rect.locLeft - rect.locRight
	local height = rect.locTop  - rect.locBottom
	if width == 0 or height == 0 then DMV_HideBlips(); return end

	local canvas = GetMapCanvas()
	local canvasW = canvas:GetWidth()
	local canvasH = canvas:GetHeight()
	-- Movement threshold in canvas units: constant on screen at any zoom.
	local moveEps = BLIP_MOVE_EPS / (canvas:GetScale() or 1)

	-- Collect the units to draw. The player's subgroup is taken from the
	-- roster row whose unit is the player, so UnitInRaid's index base
	-- does not matter.
	local numUnits = 0
	if DMV_RosterDirty then DMV_RefreshRosterCache() end
	local numRaid = DMV_RosterNumRaid
	if numRaid > 0 then
		local playerIndex, playerSubgroup = DMV_RosterPlayerIndex, DMV_RosterPlayerSubgroup
		for i = 1, numRaid do
			if i ~= playerIndex then
				local isPartyMember = (DMV_RaidSubgroups[i] == playerSubgroup)
				if (isPartyMember and showParty) or (not isPartyMember and showRaid) then
					numUnits = numUnits + 1
					DMV_BlipUnits[numUnits] = DMV_RAID_UNITS[i]
					DMV_BlipSameParty[numUnits] = isPartyMember
					DMV_BlipSubgroup[numUnits] = DMV_RaidSubgroups[i]
				end
			end
		end
	elseif showParty then
		for i = 1, GetNumPartyMembers() do
			numUnits = numUnits + 1
			DMV_BlipUnits[numUnits] = DMV_PARTY_UNITS[i]
			DMV_BlipSameParty[numUnits] = true
			DMV_BlipSubgroup[numUnits] = nil
		end
	end

	DMV_HideBlips(numUnits + 1)

	-- Geometry for DMV_MovePartyBlips until the next full refresh.
	DMV_BlipLocLeft, DMV_BlipLocTop, DMV_BlipW, DMV_BlipH = rect.locLeft, rect.locTop, width, height
	DMV_BlipCanvasW, DMV_BlipCanvasH, DMV_BlipEps = canvasW, canvasH, moveEps
	DMV_BlipMoveCount = numUnits

	for i = 1, numUnits do
		local unit = DMV_BlipUnits[i]
		local blip = DMV_GetOrCreateBlip(i)
		if not blip then DMV_BlipMoveCount = i - 1; break end
		local name = UnitName(unit)
		local posX, posY, posZ, posMap = DMV_UnitPosition(unit)
		local remoteOnly = false
		-- Entrance maps: ignore members on a different continent. Floor rect
		-- bounds and DMV_FloorSync filter the rest cleanly.
		local outside = entrance and entrance.worldMapID ~= nil
			and posMap ~= nil and posMap ~= entrance.worldMapID
		-- Instance maps: a member who is not in view reports the last position
		-- the server sent and the map of their zone. Members on another map
		-- (outside the instance) or offline (stale or 0,0 position, which can
		-- land inside a floor rect) are never drawn.
		if mapKind == "instance" and posMap ~= nil and posMap ~= instanceMapID then
			outside = true
		end
		if not UnitIsConnected(unit) then outside = true end
		if outside then
			posY, posX = nil, nil
		elseif not posY or not posX then
			posY, posX = nil, nil
			-- Out of client range: use the position the member's DMV broadcast,
			-- unless the member has gone offline since.
			if syncedPos and name and UnitIsConnected(unit) then
				posY, posX = syncedPos(name, syncMapID)
				remoteOnly = posY ~= nil
			end
		end
		local mapX, mapY
		if posY and posX and (not shouldShow
				or shouldShow(name, syncMapID, DMV_CurrentFloor, DMV_ActualFloor, remoteOnly, posMap)) then
			mapX = (rect.locLeft - posY) / width  * 100
			mapY = (rect.locTop  - posX) / height * 100
			if mapX < 0 or mapX > 100 or mapY < 0 or mapY > 100 then mapX = nil end
		end
		if not mapX then
			blip.live = false
			blip:Hide()
		else
			-- A blip slot can be reassigned to another member when the
			-- roster changes, so unit, type and class are all compared;
			-- texture and color are only touched when one of them differs.
			-- "Show Group Numbers on Blips in Raids": in a raid, members of the
			-- player's own subgroup switch to the numbered raid blip too. In a
			-- normal party (no subgroup) they keep the party blip.
			local numbersOn = DMV_Settings and DMV_Settings.showRaidGroupNumbers
			local sameParty = DMV_BlipSameParty[i] and true or false
			local isParty = sameParty
			if isParty and numbersOn and DMV_BlipSubgroup[i] then isParty = false end
			-- Numbered party members use the raid artwork, but their size still
			-- comes from the Party Member Blip Size slider.
			local blipSize = DMV_GetBlipSize(sameParty)
			local texPath = DMV_BlipTexture(isParty)
			if blip.texPath ~= texPath then
				blip.tex:SetTexture(texPath)
				blip.texPath = texPath
			end
			blip.isParty = isParty
			DMV_SetBlipSize(blip, blipSize)
			-- Group number on raid blips only, when enabled in the options and
			-- the blip's own size slider is at least DMV_GROUP_NUMBER_MIN_SIZE
			-- (smaller blips are drawn bare).
			local group = (not isParty) and numbersOn
				and blipSize >= DMV_GROUP_NUMBER_MIN_SIZE
				and DMV_BlipSubgroup[i] or nil
			if blip.group ~= group then
				blip.group = group
				DMV_ApplyBlipCell(blip)
			end
			local class = DMV_UnitClassCache[unit]
			if not class then
				local _, c = UnitClass(unit)
				class = c or false
				if c then DMV_UnitClassCache[unit] = c end
			end
			if blip.class ~= class then
				local color = class and RAID_CLASS_COLORS[class]
				if color then
					blip.tex:SetVertexColor(color.r, color.g, color.b, 1)
				else
					blip.tex:SetVertexColor(1, 1, 1, 1)
				end
				blip.class = class
			end
			blip.unit = unit
			local nameChanged = blip.name ~= name
			blip.name = name
			local px, py = (mapX / 100) * canvasW, -(mapY / 100) * canvasH
			if not blip.px or math.abs(px - blip.px) > moveEps or math.abs(py - blip.py) > moveEps then
				DMV_PlaceBlip(blip, px, py)
				blip.px, blip.py = px, py
			end
			blip.live = not remoteOnly
			blip:Show()
			-- Slot now shows another member: refresh the open tooltip.
			if nameChanged and blip.hovered then DMV_ShowUnitTooltip(blip) end
		end
	end
end

-- Player ping
local PING_OFFSET_X, PING_OFFSET_Y = -7, -9
local PING_HOLD = 1
DMV_Ping = { owned = false }
local DMV_Ping = DMV_Ping
local function DMV_NoOp() end

local function DMV_ReleasePlayerPing()
	local P, ping = DMV_Ping, WorldMapPing
	if not P.owned or not ping then return end
	P.owned = false
	ping.Hide, ping.SetPoint, ping.ClearAllPoints, ping.SetAlpha = nil, nil, nil, nil
	ping:Hide()
	ping:SetAlpha(1)
	ping.timer, ping.fadeOut, ping.fadeOutTimer = 0, nil, nil
	if P.strata then ping:SetFrameStrata(P.strata) end
	if P.level then ping:SetFrameLevel(P.level) end
	ping:ClearAllPoints()
	if P.point then ping:SetPoint(unpack(P.point)) end
	P.point = nil
end

function DMV_OnArrowVisibility(shown)
	local P, ping = DMV_Ping, WorldMapPing
	if not P.owned or not ping then return end
	if shown then ping:Show() else P.Hide(ping) end
end

function DMV_StartPlayerPing()
	local ping, arrow = WorldMapPing, DMV_PlayerArrow
	if not ping or not arrow or not DMV_Visible or DMV_PreviewMode then return end
	local P = DMV_Ping
	if not P.owned then
		P.Hide, P.SetPoint, P.ClearAllPoints, P.SetAlpha =
			ping.Hide, ping.SetPoint, ping.ClearAllPoints, ping.SetAlpha
		P.strata, P.level = ping:GetFrameStrata(), ping:GetFrameLevel()
		if ping:GetNumPoints() > 0 then P.point = { ping:GetPoint(1) } end
		ping.Hide, ping.SetPoint, ping.ClearAllPoints, ping.SetAlpha = DMV_NoOp, DMV_NoOp, DMV_NoOp, DMV_NoOp
		P.owned = true
		P.ClearAllPoints(ping)
		P.SetPoint(ping, "CENTER", arrow, "CENTER", PING_OFFSET_X, PING_OFFSET_Y)
	end
	ping:SetFrameStrata(arrow:GetFrameStrata())
	ping:SetFrameLevel(arrow:GetFrameLevel() + 1)
	P.timer = PING_HOLD
	P.fadeTimer = nil
	P.SetAlpha(ping, 1)
	if arrow:IsVisible() then ping:Show() else P.Hide(ping) end
end

function DMV_UpdatePlayerPing(elapsed)
	local P = DMV_Ping
	if not P.owned then return end
	if P.timer > 0 then
		P.timer = P.timer - (elapsed or 0)
		if P.timer <= 0 then P.fadeTimer = MINIMAPPING_FADE_TIMER or 0.5 end
	elseif P.fadeTimer then
		P.fadeTimer = P.fadeTimer - (elapsed or 0)
		if P.fadeTimer <= 0 then DMV_ReleasePlayerPing(); return end
		P.SetAlpha(WorldMapPing, P.fadeTimer / (MINIMAPPING_FADE_TIMER or 0.5))
	end
end

if WorldMapFrame_PingPlayerPosition then
	hooksecurefunc("WorldMapFrame_PingPlayerPosition", function()
		if DMV_Visible and not DMV_PreviewMode then DMV_StartPlayerPing() end
	end)
end

-- The refresh ticker has its own frame: the player arrow is hidden on other
-- floors, and a hidden frame runs no OnUpdate.
local DMV_RefreshTicker = nil

local function DMV_StartArrowUpdates()
	DMV_CreatePlayerArrow()
	if not DMV_PlayerArrow then return end
	if not DMV_RefreshTicker then
		DMV_RefreshTicker = CreateFrame("Frame", "DMV_RefreshTicker")
		DMV_RefreshTicker:SetScript("OnUpdate", function(self, elapsed)
			if DMV_Visible and DMV_CurrentDungeon and not DMV_PreviewMode then
				DMV_UpdatePlayerArrow()
				if DMV_Ping.owned then DMV_UpdatePlayerPing(elapsed) end
				DMV_BlipElapsed = DMV_BlipElapsed + elapsed
				if DMV_BlipElapsed >= BLIP_REFRESH then
					DMV_BlipElapsed = 0
					DMV_UpdatePartyBlips()
				else
					DMV_MovePartyBlips()
				end
			end
		end)
	end
	DMV_BlipElapsed = BLIP_REFRESH	-- draw the blips on the first tick
	DMV_RefreshTicker:Show()
end

-- Forget the hover state of the arrow and the blips, and close their
-- tooltip. They are hidden together here when the map closes, from the
-- map's own OnHide, and a frame hidden while its window is already closing
-- gets no OnHide of its own, so the tooltip would otherwise stay open.
local function DMV_ClearUnitHover()
	local any = false
	local arrow = DMV_PlayerArrow
	if arrow and arrow.hovered then arrow.hovered = false; any = true end
	for i = 1, table.getn(DMV_PartyBlips) do
		local blip = DMV_PartyBlips[i]
		if blip.hovered then blip.hovered = false; any = true end
	end
	if any then WorldMapTooltip:Hide() end
end

local function DMV_StopArrowUpdates()
	if DMV_RefreshTicker then DMV_RefreshTicker:Hide() end
	DMV_HidePlayerArrow()
	DMV_ReleasePlayerPing()
	DMV_HideBlips()
	DMV_ClearUnitHover()
end

-- Create the overlay frames
function DMV_CreateFrames()
	local canvas = GetMapCanvas()
	local baseLevel = canvas:GetFrameLevel()

	-- Tile dimensions.
	local tileW, tileH = TILE_SIZE, TILE_SIZE

	-- Container frame for overlay and click interception
	local container = CreateFrame("Frame", "DMV_Container", canvas)
	container:SetSize(MAP_W, MAP_H)
	container:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, 0)
	container:SetFrameLevel(baseLevel + 100)
	DMV_Container = container

	-- 12 tile frames inside container
	for i = 1, 12 do
		local col = (i - 1) % MAP_COLS
		local row = math.floor((i - 1) / MAP_COLS)

		local frame = CreateFrame("Frame", "DMV_Frame" .. i, container)
		frame:SetSize(tileW, tileH)
		frame:SetPoint("TOPLEFT", container, "TOPLEFT", col * tileW, -row * tileH)

		local tex = frame:CreateTexture(nil, "OVERLAY")
		tex:SetAllPoints(frame)

		DMV_Frames[i] = frame
		DMV_Textures[i] = tex
	end

	-- Click frame: intercepts right-click BEFORE it reaches the map,
	local clickFrame = CreateFrame("Frame", "DMV_ClickFrame", container)
	clickFrame:SetAllPoints(container)
	clickFrame:SetFrameLevel(baseLevel + 110)
	clickFrame:EnableMouse(true)

	clickFrame:SetScript("OnMouseDown", function(self, button)
		if button == "RightButton" then
			if DMV_GoToParentMap() then return end
			local realDungeon = DMV_GetRealDungeon()
			-- First right-click: return from a preview to the player's active map.
			if realDungeon and (DMV_PreviewMode or DMV_CurrentDungeon ~= realDungeon) then
				local instanceMapID, mapKind = DMV_GetRealMapID()
				local savedFloor = instanceMapID and ((mapKind == "entrance")
					and DMV_EntWatch.lastFloor[instanceMapID]
					or DMV_LastKnownFloor[instanceMapID])
				local floor = savedFloor or DMV_ActualFloor or 1
				DMV_PreviewMode = false

				if mapKind == "entrance" then
					DMV_HideFrames()
					DMV_ClearBrowseState()
					DMV_ResetMapToCurrentZone()
					DMV_ActualFloor = floor
					if WorldMapFrame:IsVisible() then
						DMV_ShowRealMap()
					else
						DMV_SetTextures(realDungeon, floor)
					end
				else
					DMV_SetTextures(realDungeon, floor)
					if WorldMapFrame:IsVisible() then
						DMV_ShowFrames()
					end
					DMV_SyncInstanceDropdowns(instanceMapID)
				end
			else
				-- Otherwise, leave the overlay and return to the normal map.
				DMV_HideFrames()
				DMV_CurrentDungeon = nil
				DMV_PreviewMode = false
				DMV_ClearBrowseState()
				
				DMV_ResetMapToCurrentZone()
			end
		elseif button == "LeftButton" then
			if DMV_CalibMode and DMV_Container then
				local csc = DMV_Container:GetEffectiveScale()
				local mx, my = GetCursorPosition()
				mx, my = mx / csc, my / csc
				local dx = mx - DMV_Container:GetLeft()
				local dy = DMV_Container:GetTop() - my
				print("|cff00ff00DMV calib|r: " .. DMV_CalibCoordsText(dx, dy))
			end
		end
	end)

	clickFrame:Hide()
	DMV_ClickFrame = clickFrame

	-- Floor dropdown matching the Continent/Zone dropdowns in size and style.
	local dd = CreateFrame("Frame", "DMV_LevelDropDown", WorldMapFrame, "UIDropDownMenuTemplate")
	dd:SetFrameStrata(WorldMapFrame:GetFrameStrata())
	dd:SetFrameLevel(baseLevel + 120)
	local ddBtn = getglobal("DMV_LevelDropDownButton")
	if ddBtn then
		ddBtn:SetFrameLevel(baseLevel + 122)
		-- Use a dedicated menu so Areas has the same row font, spacing,
		-- checkmarks, and backdrop as the custom Dungeon Markers menu.
		ddBtn:SetScript("OnClick", function() DMV_ToggleAreaList() end)
	end
	UIDropDownMenu_SetWidth(120, dd)
	UIDropDownMenu_SetButtonWidth(125, dd)
	dd:ClearAllPoints()
	dd:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -50, -14)
	dd:Hide()
	DMV_LevelDropDown = dd

	-- "FLOOR" label above the dropdown, identical anchor to CONTINENT/ZONE labels.
	local ddHeader = dd:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	ddHeader:SetPoint("TOPLEFT", dd, "TOPLEFT", 20, 10)
	ddHeader:SetText(FLOOR or L["Floor"])
	dd.header = ddHeader

	-- Up arrow: previous entry in the floor list (as in 3.3.5a)
	local upBtn = CreateFrame("Button", "DMV_LevelUpButton", WorldMapFrame)
	upBtn:SetSize(16, 16)
	upBtn:SetPoint("TOPLEFT", dd, "TOPRIGHT", -10, 8)
	upBtn:SetFrameLevel(baseLevel + 121)
	upBtn:SetNormalTexture("Interface\\AddOns\\DungeonMapsVanilla\\Assets\\Arrow-Up-Up")
	upBtn:SetPushedTexture("Interface\\AddOns\\DungeonMapsVanilla\\Assets\\Arrow-Up-Down")
	upBtn:SetDisabledTexture("Interface\\AddOns\\DungeonMapsVanilla\\Assets\\Arrow-Up-Disabled")
	upBtn:SetScript("OnClick", function()
		if DMV_CurrentFloor and DMV_CurrentDungeon then
			local floors = DMV_GetMapFloors(DMV_CurrentDungeon)
			if floors then
				for i, f in ipairs(floors) do
					if f == DMV_CurrentFloor and i > 1 then
						DMV_LevelDropDown_SetFloor(floors[i - 1])
						break
					end
				end
			end
		end
	end)
	upBtn:Hide()
	DMV_LevelUpButton = upBtn

	-- Down arrow: next entry in the floor list
	local downBtn = CreateFrame("Button", "DMV_LevelDownButton", WorldMapFrame)
	downBtn:SetSize(16, 16)
	downBtn:SetPoint("BOTTOMLEFT", dd, "BOTTOMRIGHT", -10, 2)
	downBtn:SetFrameLevel(baseLevel + 121)
	downBtn:SetNormalTexture("Interface\\AddOns\\DungeonMapsVanilla\\Assets\\Arrow-Down-Up")
	downBtn:SetPushedTexture("Interface\\AddOns\\DungeonMapsVanilla\\Assets\\Arrow-Down-Down")
	downBtn:SetDisabledTexture("Interface\\AddOns\\DungeonMapsVanilla\\Assets\\Arrow-Down-Disabled")
	downBtn:SetScript("OnClick", function()
		if DMV_CurrentFloor and DMV_CurrentDungeon then
			local floors = DMV_GetMapFloors(DMV_CurrentDungeon)
			if floors then
				for i, f in ipairs(floors) do
					if f == DMV_CurrentFloor and i < #floors then
						DMV_LevelDropDown_SetFloor(floors[i + 1])
						break
					end
				end
			end
		end
	end)
	downBtn:Hide()
	DMV_LevelDownButton = downBtn

	-- Dungeon Markers dropdown
	local bpDd = CreateFrame("Frame", "DMV_BossPinDropDown", WorldMapFrame, "UIDropDownMenuTemplate")
	bpDd:SetPoint("TOPRIGHT", WorldMapFrame, "TOPLEFT", 220, -14)
	bpDd:SetFrameStrata(WorldMapFrame:GetFrameStrata())
	bpDd:SetFrameLevel(baseLevel + 120)
	local bpDdBtn = getglobal("DMV_BossPinDropDownButton")
	if bpDdBtn then bpDdBtn:SetFrameLevel(baseLevel + 122) end
	UIDropDownMenu_SetWidth(120, bpDd)
	UIDropDownMenu_SetButtonWidth(125, bpDd)
	UIDropDownMenu_SetText(L["Filter Markers"], bpDd)

	local bpDdHeader = bpDd:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	bpDdHeader:SetPoint("TOPLEFT", bpDd, "TOPLEFT", 20, 10)
	bpDdHeader:SetText(L["Markers"])
	bpDd.header = bpDdHeader

	-- Dungeon Markers uses its own private list frame (DMV_MarkerList), NOT the
	-- shared DropDownList1, so floor changes/Areas refreshes can never touch it.
	if bpDdBtn then
		bpDdBtn:SetScript("OnClick", function()
			DMV_ToggleMarkerList()
		end)
	end

	bpDd:Hide()
	DMV_BossPinDropDown = bpDd
	DMV_CreateMarkerList()

	DMV_Initialized = true
	DMV_ApplyContainerLayout()

	-- Create player arrow now that the container exists
	DMV_CreatePlayerArrow()

	-- Coordinate display frames, anchored to WorldMapDetailFrame.
	-- Shown only while the dungeon map is visible.
	local coordAnchor = GetMapCanvas() or WorldMapFrame

	local cursorFrame = CreateFrame("Frame", "DMV_CoordsFrame", WorldMapFrame)
	cursorFrame:SetWidth(120)
	cursorFrame:SetHeight(20)
	cursorFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	cursorFrame:SetPoint("BOTTOMLEFT", coordAnchor, "BOTTOMLEFT", 10, -24)
	local cursorText = cursorFrame:CreateFontString(nil, "OVERLAY", "GameFontWhite")
	cursorText:SetTextColor(1, 0.82, 0)
	cursorText:SetAllPoints()
	cursorText:SetJustifyH("LEFT")
	cursorFrame.text = cursorText
	cursorFrame:Hide()
	DMV_CoordsFrame = cursorFrame

	local playerFrame = CreateFrame("Frame", "DMV_PlayerCoordsFrame", WorldMapFrame)
	playerFrame:SetWidth(120)
	playerFrame:SetHeight(20)
	playerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	playerFrame:SetPoint("BOTTOMRIGHT", coordAnchor, "BOTTOMRIGHT", -10, -24)
	local playerText = playerFrame:CreateFontString(nil, "OVERLAY", "GameFontWhite")
	playerText:SetTextColor(1, 0.82, 0)
	playerText:SetAllPoints()
	playerText:SetJustifyH("RIGHT")
	playerFrame.text = playerText
	playerFrame:Hide()
	DMV_PlayerCoordsFrame = playerFrame

	-- Runs on the cursor coordinate frame, which is only shown while the
	-- dungeon map is displayed with coordinates enabled. Text is only
	-- rewritten when the rounded value changes.
	-- The cursor is measured in DMV_Container's space, the same space the
	-- arrow and blips are placed in, so both readouts agree at any
	-- overlayScale (the container is scaled, the canvas is not).
	local lastCX, lastCY, lastPX, lastPY = false, false, false, false
	cursorFrame:SetScript("OnUpdate", function()
		local c = DMV_Container
		local df = GetMapCanvas()
		if c and df then
			local cx, cy = GetCursorPosition()
			local scale  = c:GetEffectiveScale()
			cx = cx / scale
			cy = cy / scale
			local left	 = c:GetLeft()
			local top	 = c:GetTop()
			local width  = df:GetWidth()
			local height = df:GetHeight()
			if left and top and width > 0 and height > 0 then
				local nx = (cx - left) / width
				local ny = (top - cy)  / height
				if nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1 then
					local kx, ky = math.floor(nx * 1000 + 0.5), math.floor(ny * 1000 + 0.5)
					if kx ~= lastCX or ky ~= lastCY then
						lastCX, lastCY = kx, ky
						cursorText:SetText(string.format("%s: %.1f / %.1f", L["Cursor"], nx * 100, ny * 100))
					end
				elseif lastCX ~= nil then
					lastCX, lastCY = nil, nil
					cursorText:SetText(L["Cursor"] .. ": " .. NOT_APPLICABLE)
				end
			end
		end

		if DMV_LastPlayerMapPos then
			local x, y = DMV_LastPlayerMapPos.x, DMV_LastPlayerMapPos.y
			local kx, ky = math.floor(x * 10 + 0.5), math.floor(y * 10 + 0.5)
			if kx ~= lastPX or ky ~= lastPY then
				lastPX, lastPY = kx, ky
				playerText:SetText(string.format("%s: %.1f / %.1f", PLAYER, x, y))
			end
		elseif lastPX ~= nil then
			lastPX, lastPY = nil, nil
			playerText:SetText(PLAYER .. ": " .. NOT_APPLICABLE)
		end
	end)
end

-- Point both dropdowns at the player's active map category and name.
function DMV_SyncInstanceDropdowns(instanceMapID, mode)
	local entries = (mode == "entrance" or mode == "microdungeon") and DMV_EntranceByMapID or DMV_DungeonByMapID
	local entry = entries[instanceMapID]
	if not entry then return end
	if (mode == "entrance" or mode == "microdungeon")
	   and not DMV_PreviewMode and instanceMapID == DMV_EntranceKey then
		DMV_ClearBrowseState()
		local continentDD = GetContinentDropdown()
		if continentDD and WorldMapContinentsDropDown_Initialize then
			UIDropDownMenu_Initialize(continentDD, WorldMapContinentsDropDown_Initialize)
			local continent = GetCurrentMapContinent()
			if not continent or continent <= 0 then
				continent = entry[3] == 1 and 1 or 2
			end
			UIDropDownMenu_SetSelectedID(continentDD, continent)
			UIDropDownMenu_SetText(select(continent, GetMapContinents()) or "", continentDD)
		end
		local zoneDD = GetZoneDropdown()
		if zoneDD then
			UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)
		end
		return
	end
	DMV_InstanceBrowseMode = mode or (entry[3] and "raid" or "dungeon")
	local list = DMV_BuildInstanceList(DMV_InstanceBrowseMode)
	DMV_InstanceZoneID = nil
	for i, item in ipairs(list) do
		if item.mapID == instanceMapID then
			DMV_InstanceZoneID = i
			break
		end
	end

	local continentDD = GetContinentDropdown()
	if continentDD and WorldMapContinentsDropDown_Initialize then
		UIDropDownMenu_Initialize(continentDD, WorldMapContinentsDropDown_Initialize)
		UIDropDownMenu_SetSelectedID(continentDD, DMV_GetBrowseCategoryID(DMV_InstanceBrowseMode))
		DMV_ApplyBrowseModeText(continentDD)
	end

	local zoneDD = GetZoneDropdown()
	if zoneDD and DMV_InstanceZoneID then
		UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)
		DMV_ApplyInstanceZoneText(zoneDD, list)
	end
end

-- Put the world map back on the player's current zone and the continent and
-- zone dropdowns back to it (used after browse state has been cleared).
function DMV_ResetMapToCurrentZone()
	if SetMapToCurrentZone then
		SetMapToCurrentZone()
	end
	DMV_ResetZoneDropdowns()
end

function DMV_ResetZoneDropdowns()
	-- Reset Continent dropdown to the player's current continent
	local continentDD = GetContinentDropdown()
	if continentDD and WorldMapContinentsDropDown_Initialize then
		UIDropDownMenu_Initialize(continentDD, WorldMapContinentsDropDown_Initialize)
		local continent = GetCurrentMapContinent()
		if continent and continent > 0 then
			UIDropDownMenu_SetSelectedID(continentDD, continent)
			UIDropDownMenu_SetText(select(continent, GetMapContinents()) or "", continentDD)
		end
	end

	-- Reset Zone dropdown intelligently based on where the player physically is
	local zoneDD = GetZoneDropdown()
	if zoneDD then
		UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)

		local currentZone = GetCurrentMapZone()
		if currentZone and currentZone > 0 then
			-- Player is outside in a real zone: restore current zone selection and text
			UIDropDownMenu_SetSelectedID(zoneDD, currentZone)
			-- Name of the zone map actually shown (a world map fallback can
			-- show a zone other than the one GetZoneText() reports).
			local zName = GetMapZones and select(currentZone, GetMapZones(GetCurrentMapContinent()))
			UIDropDownMenu_SetText(zName or GetZoneText() or "", zoneDD)
		else
			-- Player is inside a dungeon instance: wipe selection and force text blank
			zoneDD.selectedID = nil
			UIDropDownMenu_SetSelectedID(zoneDD, 0)
			UIDropDownMenu_SetText("", zoneDD)
		end
	end
end

-- Set textures for a given dungeon and floor
function DMV_SetTextures(dungeonName, floor)
	if not DMV_Initialized then
		DMV_CreateFrames()
	end

	for i = 1, 12 do
		local path = DMV_GetTexturePath(dungeonName, floor, i)
		DMV_Textures[i]:SetTexture(path)
	end

	if dungeonName ~= DMV_CurrentDungeon or floor ~= DMV_CurrentFloor then
		-- The blips' geometry belongs to the old map: hold them still and
		-- run a full refresh on the next frame.
		DMV_BlipMoveCount = 0
		DMV_BlipElapsed = BLIP_REFRESH
	end
	DMV_CurrentDungeon = dungeonName
	DMV_CurrentFloor = floor
end

-- Apply a floor selection from the Areas list or the arrow buttons.
function DMV_LevelDropDown_SetFloor(floorNum)
	if not DMV_CurrentDungeon then return end
	DMV_SetTextures(DMV_CurrentDungeon, floorNum)
	DMV_UpdateFloorButtons()
	DMV_UpdatePlayerArrow()
	DMV_UpdatePartyBlips()
	DMV_ShowBossPins()
end

-- Populate and show/hide the floor dropdown, mirroring WorldMapLevelDropDown_Update.
function DMV_UpdateFloorButtons()
	if not DMV_LevelDropDown then return end
	local floors = DMV_GetMapFloors(DMV_CurrentDungeon)
	if not floors or #floors <= 1 then
		CloseDropDownMenus()
		DMV_LevelDropDown:Hide()
		if DMV_LevelUpButton then DMV_LevelUpButton:Hide() end
		if DMV_LevelDownButton then DMV_LevelDownButton:Hide() end
		return
	end

	-- Keep the standard dropdown control for its Blizzard style label and
	-- arrow, but populate the menu through DMV_AreaList (not DropDownList1).
	UIDropDownMenu_SetWidth(120, DMV_LevelDropDown)
	local names = DMV_GetMapFloorNames(DMV_CurrentDungeon)
	for i, f in ipairs(floors) do
		if f == DMV_CurrentFloor then
			DMV_LevelDropDown.selectedID = i
			UIDropDownMenu_SetText((names and names[i]) or ("Floor " .. f), DMV_LevelDropDown)
			break
		end
	end
	if DMV_RefreshAreaList then DMV_RefreshAreaList() end

	DMV_LevelDropDown:Show()
	if DMV_LevelUpButton then DMV_LevelUpButton:Show() end
	if DMV_LevelDownButton then DMV_LevelDownButton:Show() end
end

-- Refresh the Areas label and list without showing or hiding the controls.
local function DMV_UpdateFloorButtonsLive()
	if not DMV_LevelDropDown then return end
	local floors = DMV_GetMapFloors(DMV_CurrentDungeon)
	if not floors then return end

	local names = DMV_GetMapFloorNames(DMV_CurrentDungeon)
	for i, floorNum in ipairs(floors) do
		if floorNum == DMV_CurrentFloor then
			-- Set the frame state and displayed label without reading from the
			-- shared dropdown button pool (which may belong to another menu).
			DMV_LevelDropDown.selectedID = i
			UIDropDownMenu_SetText((names and names[i]) or ("Floor " .. floorNum), DMV_LevelDropDown)
			break
		end
	end

	if DMV_RefreshAreaList then DMV_RefreshAreaList() end
end

-- Areas: dedicated dropdown list
-- Use the same private-list layout as Dungeon Markers rather than Blizzard's
-- shared DropDownList button pool, whose default font and row sizing differ.
local DMV_AREA_ROW_H = 16

function DMV_HideAreaList()
	if DMV_AreaList then DMV_AreaList:Hide() end
end

function DMV_RefreshAreaList()
	local list = DMV_AreaList
	if not list then return end
	local floors = DMV_GetMapFloors(DMV_CurrentDungeon) or {}
	local names = DMV_GetMapFloorNames(DMV_CurrentDungeon)
	local count = table.getn(floors)

	-- Create rows as needed; keep existing rows to avoid repeatedly creating
	-- frames as the selected dungeon changes.
	for i = 1, count do
		local row = list.rows[i]
		if not row then
			row = CreateFrame("Button", "DMV_AreaListButton" .. i, list)
			row:SetID(i)
			row:SetHeight(DMV_AREA_ROW_H)
			row:SetPoint("TOPLEFT", list, "TOPLEFT", 15, -15 - (i - 1) * DMV_AREA_ROW_H)
			row:SetPoint("RIGHT", list, "RIGHT", -15, 0)
			local text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			text:SetPoint("LEFT", row, "LEFT", 30, 0)
			text:SetJustifyH("LEFT")
			row.text = text
			local check = row:CreateTexture(nil, "ARTWORK")
			check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
			check:SetWidth(24); check:SetHeight(24)
			check:SetPoint("LEFT", row, "LEFT", 6, 0)
			row.check = check
			local hl = row:CreateTexture(nil, "BACKGROUND")
			hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
			hl:SetBlendMode("ADD")
			hl:SetAllPoints(row)
			row:SetHighlightTexture(hl)
			row:SetScript("OnClick", function()
				local currentFloors = DMV_GetMapFloors(DMV_CurrentDungeon)
				local idx = row:GetID()
				local floorNum = currentFloors and currentFloors[idx]
				if floorNum then
					DMV_HideAreaList()
					if IsShiftKeyDown() and not DMV_PreviewMode then
						-- Force the current floor to the selected one, correcting
						-- any mismatch caused by a crash that prevented a proper save.
						local instanceMapID, mapKind = DMV_GetRealMapID()
						if instanceMapID then
							DMV_ActualFloor = floorNum
							if mapKind == "entrance" then
								DMV_EntWatch.lastFloor[instanceMapID] = floorNum
							else
								DMV_LastKnownFloor[instanceMapID] = floorNum
							end
							if DMV_Settings then
								DMV_Settings.logoutSnapshot = {
									instanceMapID = instanceMapID,
									floor		  = floorNum,
									isEntrance	  = (mapKind == "entrance") or nil,
								}
							end
							DMV_ApplyRealFloorChange(floorNum)
						end
					else
						DMV_LevelDropDown_SetFloor(floorNum)
					end
					PlaySound("igMainMenuOptionCheckBoxOn")
				end
			end)
			list.rows[i] = row
		end
		row:SetID(i)
		row.text:SetText((names and names[i]) or ("Floor " .. floors[i]))
		if floors[i] == DMV_CurrentFloor then row.check:Show() else row.check:Hide() end
		row:Show()
	end
	for i = count + 1, table.getn(list.rows) do
		if list.rows[i] then list.rows[i]:Hide() end
	end

	local width = 140
	for i = 1, count do
		local w = (list.rows[i].text:GetStringWidth() or 80) + 70
		if w > width then width = w end
	end
	list:SetWidth(width)
	list:SetHeight(30 + count * DMV_AREA_ROW_H)
end

function DMV_CreateAreaList()
	if DMV_AreaList then return end
	local list = CreateFrame("Button", "DMV_AreaList")
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetToplevel(true)
	list:EnableMouse(true)
	list:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	list.rows = {}
	list:SetWidth(140)
	list:SetHeight(30)
	list:SetScript("OnShow", function() DMV_RefreshAreaList() end)
	list:Hide()
	DMV_AreaList = list
	tinsert(UISpecialFrames, "DMV_AreaList")
end

function DMV_ToggleAreaList()
	if not DMV_AreaList then DMV_CreateAreaList() end
	local list = DMV_AreaList
	if list:IsShown() then
		list:Hide()
		PlaySound("igMainMenuOptionCheckBoxOn")
		return
	end
	DMV_HideMarkerList()
	CloseDropDownMenus()
	DMV_RefreshAreaList()
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", "DMV_LevelDropDownLeft", "BOTTOMLEFT", 8, 22)
	list:Show()
	PlaySound("igMainMenuOptionCheckBoxOn")
end

-- Dungeon Markers: dedicated dropdown list
-- Completely independent of Blizzard's shared DropDownList1/2 button pool.
local DMV_MarkerItems = {
	{ kind = "allmarkers",	text = L["AllMarkers"] },
	{ kind = "header",		text = L["MarkerTypes"] },
	{ kind = "toggle",		text = L["BossMarkers"],	key = "bossPins" },
	{ kind = "toggle",		text = L["QuestMarkers"],	key = "bossPinAlt" },
	{ kind = "toggle",		text = L["LootMarkers"],	key = "bossPinLoot" },
	{ kind = "toggle",		text = L["ObjectMarkers"],	key = "bossPinObject" },
	{ kind = "header",		text = FACTION, },
	{ kind = "faction",		text = L["ShowAll"],		value = "all" },
	{ kind = "faction",		text = "|cFF2592C5" .. FACTION_ALLIANCE .. "|r", value = "Alliance" },
	{ kind = "faction",		text = "|cFFE32A19" .. FACTION_HORDE .. "|r",	 value = "Horde" },
}
local DMV_MARKER_ROW_H = 16

local function DMV_MarkerItemChecked(item)
	local st = DMV_Settings or {}
	if item.kind == "allmarkers" then
		return (st.bossPins or st.bossPinAlt or st.bossPinLoot or st.bossPinObject) and true or false
	end
	if item.kind == "toggle" then return st[item.key] and true or false end
	if item.kind == "faction" then return (st.bossFaction or "all") == item.value end
	return false
end

-- Refresh checkmarks purely from DMV_Settings. Safe to call at any time.
function DMV_RefreshMarkerList()
	local list = DMV_MarkerList
	if not list then return end
	for i, item in ipairs(DMV_MarkerItems) do
		local row = list.rows[i]
		if row and row.check then
			if DMV_MarkerItemChecked(item) then row.check:Show() else row.check:Hide() end
		end
	end
end

local function DMV_MarkerRow_OnClick(self)
	local item = DMV_MarkerItems[self:GetID()]
	if not item then return end
	if not DMV_Settings then DMV_Settings = {} end
	if item.kind == "allmarkers" then
		local enable = not DMV_MarkerItemChecked(item)
		DMV_Settings.bossPins	   = enable
		DMV_Settings.bossPinAlt    = enable
		DMV_Settings.bossPinLoot   = enable
		DMV_Settings.bossPinObject = enable
	elseif item.kind == "toggle" then
		DMV_Settings[item.key] = not DMV_Settings[item.key]
	elseif item.kind == "faction" then
		DMV_Settings.bossFaction = item.value
	end
	if DMV_Visible then DMV_ShowBossPins() end
	DMV_RefreshMarkerList()
end

function DMV_CreateMarkerList()
	if DMV_MarkerList then return end
	local list = CreateFrame("Button", "DMV_MarkerList")
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetToplevel(true)
	list:EnableMouse(true)
	list:SetBackdrop({
		-- Identical to Blizzard's DropDownList1Backdrop (UIDropDownMenu.xml).
		bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	list.rows = {}

	local width = 140
	for i, item in ipairs(DMV_MarkerItems) do
		local row = CreateFrame("Button", "DMV_MarkerListButton" .. i, list)
		row:SetID(i)
		row:SetHeight(DMV_MARKER_ROW_H)
		row:SetPoint("TOPLEFT", list, "TOPLEFT", 15, -15 - (i - 1) * DMV_MARKER_ROW_H)
		row:SetPoint("RIGHT", list, "RIGHT", -15, 0)

		local text = row:CreateFontString(nil, "ARTWORK",
			item.kind == "header" and "GameFontNormalSmall" or "GameFontHighlightSmall")
		-- Option rows line up with the checked-item text column; the header
		-- ("Faction") sits flush with the checkmark column instead, like
		-- Blizzard's own title rows.
		local textX = (item.kind == "header") and 3 or 30
		text:SetPoint("LEFT", row, "LEFT", textX, 0)
		text:SetJustifyH("LEFT")
		text:SetText(item.text)
		row.text = text
		local w = (text:GetStringWidth() or 80) + 70
		if w > width then width = w end

		if item.kind ~= "header" then
			local check = row:CreateTexture(nil, "ARTWORK")
			check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
			check:SetWidth(24); check:SetHeight(24)
			check:SetPoint("LEFT", row, "LEFT", 6, 0)
			check:Hide()
			row.check = check

			local hl = row:CreateTexture(nil, "BACKGROUND")
			hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
			hl:SetBlendMode("ADD")
			hl:SetAllPoints(row)
			row:SetHighlightTexture(hl)
			row:SetScript("OnClick", DMV_MarkerRow_OnClick)
		else
			row:EnableMouse(false)
		end
		list.rows[i] = row
	end
	list:SetWidth(width)
	list:SetHeight(30 + table.getn(DMV_MarkerItems) * DMV_MARKER_ROW_H)
	list:SetScript("OnShow", function()
		DMV_RefreshMarkerList()
	end)
	list:Hide()
	DMV_MarkerList = list
	tinsert(UISpecialFrames, "DMV_MarkerList")
end

function DMV_HideMarkerList()
	if DMV_MarkerList then DMV_MarkerList:Hide() end
end

function DMV_ToggleMarkerList()
	if not DMV_MarkerList then DMV_CreateMarkerList() end
	local list = DMV_MarkerList
	if list:IsShown() then
		list:Hide()
		PlaySound("igMainMenuOptionCheckBoxOn")
		return
	end
	-- Close the Areas list and any Blizzard dropdown so menus don't overlap.
	DMV_HideAreaList()
	CloseDropDownMenus()
	list:ClearAllPoints()
	-- Match vanilla ToggleDropDownMenu: anchor to the control's left texture,
	-- not its arrow button, using the same offsets as the Areas menu.
	list:SetPoint("TOPLEFT", "DMV_BossPinDropDownLeft", "BOTTOMLEFT", 8, 22)
	list:Show()
	PlaySound("igMainMenuOptionCheckBoxOn")
end

-- Opening a Blizzard dropdown (Continent, Zone, etc.) closes our lists.
local _DMV_origToggleDropDownMenu = ToggleDropDownMenu
ToggleDropDownMenu = function(a1, a2, a3, a4, a5, a6, a7, a8, a9)
	DMV_HideMarkerList()
	DMV_HideAreaList()
	return _DMV_origToggleDropDownMenu(a1, a2, a3, a4, a5, a6, a7, a8, a9)
end


-- Open Atlas to atlasMapKey (an AtlasMaps key, e.g. "SMArmory").
-- Atlas has no supported boss-scroll operation, so this opens the map page.
function DMV_OpenAtlasBoss(atlasMapKey)
	if not atlasMapKey then return false end
	-- Detect Atlas by its globals. AtlasMaps is defined in AtlasMaps.lua,
	-- ATLAS_DROPDOWNS and Atlas_Refresh in Atlas.lua, all non-local globals.
	if not AtlasMaps or not AtlasMaps[atlasMapKey] then return false end
	if not ATLAS_DROPDOWNS or not Atlas_Refresh then return false end
	PlaySound("igCharacterInfoOpen")

	-- Atlas_BuildReverseMap and Atlas_DropdownReverseMap are both local to
	-- Atlas.lua and unreachable from here. Iterate ATLAS_DROPDOWNS directly.
	local foundType, foundZone
	for typeIdx, zoneList in pairs(ATLAS_DROPDOWNS) do
		for zoneIdx, mapKey in pairs(zoneList) do
			if mapKey == atlasMapKey then
				foundType = typeIdx
				foundZone = zoneIdx
				break
			end
		end
		if foundType then break end
	end

	if not foundType then return false end

	AtlasOptions.AtlasType = foundType
	AtlasOptions.AtlasZone = foundZone
	Atlas_Refresh()
	-- Raise Atlas above the world map, and put its own strata back when it
	-- closes so later non-DMV opens are unaffected. The hook is installed
	-- here rather than on Atlas's ADDON_LOADED, which normally fires before
	-- DMV has loaded (Atlas is not a dependency).
	if not AtlasFrame.DMV_StrataHooked then
		AtlasFrame.DMV_StrataHooked = true
		AtlasFrame:HookScript("OnHide", function()
			AtlasFrame.DMV_OnTop = nil
			if AtlasFrame.DMV_SavedStrata then
				AtlasFrame:SetFrameStrata(AtlasFrame.DMV_SavedStrata)
				AtlasFrame.DMV_SavedStrata = nil
			end
		end)
	end
	-- The strata is only changed when it differs: on the 1.12 client
	-- SetFrameStrata also drops the frame to its parent's level + 1, which
	-- would put an Atlas window that is already open (a second marker click)
	-- under DMV's marker frames.
	if AtlasFrame:GetFrameStrata() ~= "FULLSCREEN_DIALOG" then
		if not AtlasFrame.DMV_SavedStrata then
			AtlasFrame.DMV_SavedStrata = AtlasFrame:GetFrameStrata()
		end
		AtlasFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	end
	AtlasFrame:Show()
	AtlasFrame.DMV_OnTop = true
	DMV_RaiseAtlas()
	return true
end

-- Open AtlasLoot on a boss's loot page, a moment later so Atlas can finish
-- refreshing first.
local DMV_AtlasLootDelayFrame = nil

function DMV_OpenAtlasLootBoss(instanceKey, bossIndex)
	-- AtlasLootBossButtons[instanceKey][bossIndex] > dataID string
	-- AtlasLoot_ShowBossLoot(dataID, bossDisplayText, pFrame)
	-- pFrame = AtlasFrame anchors the loot panel inside the Atlas window.
	if not AtlasLoot_ShowBossLoot or not AtlasLootBossButtons then
		print("|cff00ff00DMV|r: AtlasLoot |cffff0000not installed|r")
		return
	end

	local buttons = AtlasLootBossButtons[instanceKey]
	if not buttons then
		print("|cff00ff00DMV|r: AtlasLoot - unknown instance: " .. tostring(instanceKey))
		return
	end

	local dataID = buttons[bossIndex]
	if not dataID or dataID == "" then
		print("|cff00ff00DMV|r: AtlasLoot - no loot for this index")
		return
	end

	-- Open Atlas to the correct dungeon map first so the loot panel has a
	-- visible parent to anchor to, then display the boss loot inside it.
	local bossText = (AtlasLoot_TableNames and AtlasLoot_TableNames[dataID] and AtlasLoot_TableNames[dataID][1]) or dataID
	DMV_OpenAtlasBoss(instanceKey)
	-- Delay slightly so Atlas finishes its refresh before the loot panel opens.
	-- One frame is reused for every click (frames are never freed).
	local delayFrame = DMV_AtlasLootDelayFrame
	if not delayFrame then
		delayFrame = CreateFrame("Frame")
		DMV_AtlasLootDelayFrame = delayFrame
	end
	delayFrame.timer = 0
	delayFrame:SetScript("OnUpdate", function(self, elapsed)
		delayFrame.timer = delayFrame.timer + elapsed
		if delayFrame.timer >= 0.1 then
			delayFrame:SetScript("OnUpdate", nil)
			AtlasLoot_ShowBossLoot(dataID, bossText, AtlasFrame)
		end
	end)
end

local DMV_BOSS_PIN_SIZE		   = 32
local DMV_BOSS_PIN_SIZE_ALT    = 16
local DMV_BOSS_HOVER_MULT	   = 1.15
local DMV_BOSS_HOVER_ALPHA	   = 0.5
local DMV_BOSS_PIN_TEXTURE		= "Interface\\AddOns\\DungeonMapsVanilla\\Assets\\boss.tga"
local DMV_BOSS_PIN_TEXTURE_ALT	  = "Interface\\AddOns\\DungeonMapsVanilla\\Assets\\quest.tga"
local DMV_BOSS_PIN_TEXTURE_LOOT   = "Interface\\AddOns\\DungeonMapsVanilla\\Assets\\loot.tga"
local DMV_BOSS_PIN_TEXTURE_OBJECT = "Interface\\AddOns\\DungeonMapsVanilla\\Assets\\object.tga"

-- The marker whose tooltip is open (nil when none).
local DMV_HoveredPin = nil

local function DMV_PinBaseSize(pin)
	return (pin.altTexture or pin.lootTexture or pin.objectTexture) and DMV_BOSS_PIN_SIZE_ALT or DMV_BOSS_PIN_SIZE
end

-- Size a marker for its type and hover state; only resized on change.
local function DMV_ApplyPinSize(pin)
	local size = DMV_PinBaseSize(pin)
	if pin.hovered then size = size * DMV_BOSS_HOVER_MULT end
	if pin.size ~= size then
		pin:SetWidth(size)
		pin:SetHeight(size)
		pin.size = size
	end
end

-- (Re)build the open marker tooltip from the pin's current fields.
local function DMV_ShowPinTooltip(pin)
	WorldMapTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	WorldMapTooltip:AddLine(pin.bossName, 1, 0.82, 0)
	if pin.comment then
		local filtered = DMV_FilterCommentByFaction(pin.comment)
		if filtered then
			local resolved = DMV_ResolveCommentItems(filtered)
			local commentText = "|cff999999" .. string.gsub(resolved, "|r", "|r|cff999999")
			WorldMapTooltip:AddLine(commentText)
		end
	end
	if DMV_CalibMode then
		WorldMapTooltip:AddLine("AtlasLoot #" .. tostring(pin.atlasBossIndex), 0.6, 0.8, 1)
		if pin.removed then
			WorldMapTooltip:AddLine(L["Marker removed"], 1, 0.4, 0.4)
		else
			WorldMapTooltip:AddLine(L["Marker move"], 0.7, 0.7, 0.7)
			WorldMapTooltip:AddLine(L["Marker reset"], 0.7, 0.7, 0.7)
			WorldMapTooltip:AddLine(L["Marker remove"], 0.7, 0.7, 0.7)
		end
	end
	WorldMapTooltip:Show()
end

-- Rebuild the open marker tooltip, e.g. after a name in it was resolved.
local function DMV_RefreshPinTooltip()
	local pin = DMV_HoveredPin
	if pin and pin.hovered and pin:IsVisible() then DMV_ShowPinTooltip(pin) end
end

-- End a calibration drag without saving anything.
local function DMV_CancelPinDrag(pin)
	if pin.isDragging then
		pin.isDragging = false
		pin:SetScript("OnUpdate", nil)
		pin.px = nil	-- the drag moved it: re-anchor on the next refresh
	end
end

-- Hidden mid-drag (map closed, floor changed): drop the drag, otherwise
-- the pin would be saved wherever the cursor is when it shows again.
-- Hover state is dropped too, so a reused pin never keeps the hover size
-- or its glow. Runs from the pin's OnHide, and for every pin when the map
-- closes, so it does not depend on the client sending OnHide to the
-- frames inside a closing window.
local function DMV_ResetPinInteraction(pin)
	if pin.highlight then pin.highlight:Hide() end
	DMV_CancelPinDrag(pin)
	if pin.hovered then
		pin.hovered = false
		DMV_ApplyPinSize(pin)
		if DMV_HoveredPin == pin then
			DMV_HoveredPin = nil
			WorldMapTooltip:Hide()
		end
	end
end

function DMV_ResetPinsOnMapHide()
	for i = 1, table.getn(DMV_BossPins) do DMV_ResetPinInteraction(DMV_BossPins[i]) end
end

-- Boss pins: markers that open AtlasLoot on click
local function DMV_CreateBossPin(pinIndex)
	-- Takes the mouse below the member blips (+18) and the player arrow
	-- (+20). Its images are drawn by DMV_OverlayDraw: the icon in the bottom
	-- layer, the hover glow above every marker icon.
	local pin = CreateFrame("Frame", "DMV_BossPin" .. pinIndex, DMV_Container)
	pin:SetSize(DMV_BOSS_PIN_SIZE, DMV_BOSS_PIN_SIZE)
	pin:SetFrameStrata("FULLSCREEN_DIALOG")
	pin:SetFrameLevel(DMV_Container:GetFrameLevel() + PIN_LEVEL)
	pin:EnableMouse(true)
	pin.size = DMV_BOSS_PIN_SIZE

	local icon = DMV_CreateOverlayRegion(pin, "BACKGROUND")
	icon:SetTexture(DMV_BOSS_PIN_TEXTURE)
	pin.icon = icon

	-- Hover glow: shown only while the marker is hovered.
	local highlight = DMV_CreateOverlayRegion(pin, "BORDER")
	highlight:SetTexture(DMV_BOSS_PIN_TEXTURE)
	highlight:SetBlendMode("ADD")
	highlight:SetAlpha(DMV_BOSS_HOVER_ALPHA)
	highlight:Hide()
	pin.highlight = highlight
	pin.texPath = DMV_BOSS_PIN_TEXTURE

	-- AtlasLoot boss number, shown in calib mode (pin.labelOn)
	local label = DMV_CreateOverlayRegion(pin, "OVERLAY", true)
	label:SetPoint("LEFT", pin, "RIGHT", 1, 0)
	label:SetTextColor(1, 0.9, 0.2)
	label:Hide()
	pin.label = label
	pin.labelOn = false

	pin.bossName = ""
	pin.comment = nil
	pin.atlasKey = nil
	pin.atlasBossIndex = nil
	pin.atlasEntries = nil
	pin.instanceMapID = nil
	pin.bossOrdinal = nil

	pin.removed = false

	pin:SetScript("OnEnter", function()
		pin.hovered = true
		DMV_HoveredPin = pin
		DMV_ApplyPinSize(pin)
		highlight:Show()
		DMV_ShowPinTooltip(pin)
	end)
	pin:SetScript("OnLeave", function()
		pin.hovered = false
		if DMV_HoveredPin == pin then DMV_HoveredPin = nil end
		DMV_ApplyPinSize(pin)
		highlight:Hide()
		WorldMapTooltip:Hide()
	end)
	DMV_BindImages(pin,
		function()
			icon:Show()
			if pin.labelOn then label:Show() end
		end,
		function()
			icon:Hide()
			label:Hide()
			highlight:Hide()
		end)
	pin:SetScript("OnHide", function() DMV_ResetPinInteraction(pin) end)

	pin:SetScript("OnMouseDown", function(self, button)
		if button == "RightButton" then
			if DMV_GoToParentMap() then return end
			DMV_HideFrames()
			return
		end
		if button ~= "LeftButton" then return end
		if DMV_CalibMode then
			if IsControlKeyDown() and pin.instanceMapID and pin.bossOrdinal then
				if not DMV_GlobalSettings.bossPinOverrides then DMV_GlobalSettings.bossPinOverrides = {} end
				local inst = DMV_GlobalSettings.bossPinOverrides[pin.instanceMapID]
				if not inst then inst = {}; DMV_GlobalSettings.bossPinOverrides[pin.instanceMapID] = inst end
				local e = inst[pin.bossOrdinal]
				if not e then e = {}; inst[pin.bossOrdinal] = e end
				e.removed = not e.removed
				print(string.format("|cff00ff00DMV calib|r: %s %s", pin.bossName,
					e.removed and "|cffff4040removed|r" or "|cff40ff40restored|r"))
				DMV_ShowBossPins()
				return
			end
			if IsShiftKeyDown() and pin.instanceMapID and pin.bossOrdinal then
				local inst = DMV_GlobalSettings.bossPinOverrides
					and DMV_GlobalSettings.bossPinOverrides[pin.instanceMapID]
				if inst then inst[pin.bossOrdinal] = nil end
				print(string.format("|cff00ff00DMV calib|r: %s - position reset (place it on the correct floor)",
					pin.bossName))
				DMV_ShowBossPins()
				return
			end
			pin.isDragging = true
			pin:SetScript("OnUpdate", function(self, elapsed)
				local s = self
				local csc = DMV_Container:GetEffectiveScale()
				local mx, my = GetCursorPosition()
				mx, my = mx / csc, my / csc
				local maxX = MAP_W * DMV_MapScale
				local maxY = MAP_H * DMV_MapScale
				local dx = math.max(0, math.min(maxX, mx - DMV_Container:GetLeft()))
				local dy = math.max(0, math.min(maxY, DMV_Container:GetTop() - my))
				s:ClearAllPoints()
				s:SetPoint("CENTER", DMV_Container, "TOPLEFT", dx, -dy)
				s.px = nil
				if not IsMouseButtonDown("LeftButton") then
					s.isDragging = false
					s:SetScript("OnUpdate", nil)
					s.calibX = dx / maxX * 100
					s.calibY = dy / maxY * 100
					s.calibDX, s.calibDY = dx, dy
					if s.calibX and s.instanceMapID and s.bossOrdinal then
						local x = tonumber(string.format("%.1f", s.calibX))
						local y = tonumber(string.format("%.1f", s.calibY))
						if not DMV_GlobalSettings.bossPinOverrides then DMV_GlobalSettings.bossPinOverrides = {} end
						local inst = DMV_GlobalSettings.bossPinOverrides[s.instanceMapID]
						if not inst then inst = {}; DMV_GlobalSettings.bossPinOverrides[s.instanceMapID] = inst end
						inst[s.bossOrdinal] = { x, y, DMV_CurrentFloor }
						-- The saved override is in marker units; the map
						-- percentages are printed beside it, as for map clicks.
						print(string.format("|cff00ff00DMV calib|r: %s -> %s, floor %d (saved)",
							s.bossName, DMV_CalibCoordsText(s.calibDX, s.calibDY), DMV_CurrentFloor))
					end
				end
			end)
		elseif pin.atlasKey and pin.atlasEntries then
			-- Multiple boss entries under the same atlas key: pick one at random.
			local idx = pin.atlasEntries[math.random(#pin.atlasEntries)]
			if AtlasLoot_ShowBossLoot and idx and idx ~= 0 then
				DMV_OpenAtlasLootBoss(pin.atlasKey, idx)
			else
				DMV_OpenAtlasBoss(pin.atlasKey)
			end
		elseif pin.atlasKey then
			-- If AtlasLoot is present, open Atlas to the dungeon and show
			-- boss loot. Otherwise just open Atlas to the dungeon map.
			if AtlasLoot_ShowBossLoot and pin.atlasBossIndex and pin.atlasBossIndex ~= 0 then
				DMV_OpenAtlasLootBoss(pin.atlasKey, pin.atlasBossIndex)
			else
				DMV_OpenAtlasBoss(pin.atlasKey)
			end
		end
	end)

	DMV_BossPins[pinIndex] = pin
	DMV_ApplyOverlayLevels()
	return pin
end

-- Hide markers from index `fromIndex` (default: all of them).
local function DMV_HidePinsFrom(fromIndex)
	for i = fromIndex or 1, table.getn(DMV_BossPins) do
		DMV_BossPins[i]:Hide()
	end
end

function DMV_HideBossPins()
	DMV_HidePinsFrom(1)
end

-- Look up the instanceMapID for a dungeon texture folder name in
-- DMV_DungeonByMapID (folder names are unique). Used in preview mode, where
-- GetInstanceInfo() returns the player's real location, not the previewed one.
local function DMV_GetInstanceIdForDungeon(name)
	if not name then return nil end
	if DMV_DungeonByMapID then
		for id, entry in pairs(DMV_DungeonByMapID) do
			if entry[1] == name then
				return id
			end
		end
	end
	return nil
end

-- Name for an ID token ("n123", "o..", "q..", "i.."): a name, a { title, level }
-- (quests) or { name, quality } (items) table, or nil while it loads. The
-- first call requests the data.
DMV_ResolveIDName = function(idStr)
	local cached = DMV_NameCache[idStr]
	if cached then return cached end		-- already resolved
	if cached == false then return nil end	-- pending, already requested

	-- Mark as pending immediately to avoid duplicate requests.
	DMV_NameCache[idStr] = false

	local prefix = string.sub(idStr, 1, 1)
	local id = tonumber(string.sub(idStr, 2))
	if not id then
		DMV_NameCache[idStr] = idStr  -- bad format, use raw string
		return idStr
	end

	if prefix == "n" then
		local info = C_CreatureInfo.GetCreatureInfoByID(id)
		if info and info.name then
			DMV_NameCache[idStr] = info.name
			return info.name
		end
		C_CreatureInfo.RequestLoadCreatureByID(id)
	elseif prefix == "o" then
		local info = C_GameObjectInfo.GetGameObjectInfoByID(id)
		if info and info.name then
			DMV_NameCache[idStr] = info.name
			return info.name
		end
		C_GameObjectInfo.RequestLoadGameObjectByID(id)
	elseif prefix == "q" then
		local details = C_QuestLog.GetQuestDetails(id)
		if details and details.title then
			DMV_NameCache[idStr] = { details.title, details.level or 0 }
			return DMV_NameCache[idStr]
		end
		C_QuestLog.RequestLoadQuestByID(id)
	elseif prefix == "i" then
		-- On a cache miss GetItemNameByID itself starts the load, and
		-- GET_ITEM_INFO_RECEIVED fires when the item arrives.
		local iname = C_Item.GetItemNameByID(id)
		if iname then
			DMV_NameCache[idStr] = { iname, C_Item.GetItemQualityByID(id) or 1 }
			return DMV_NameCache[idStr]
		end
	else
		-- Unknown prefix, use the raw string.
		DMV_NameCache[idStr] = idStr
		return idStr
	end

	-- The RequestLoad* call above may have fired the result event synchronously
	-- (when the data was already in the client cache), in which case the event
	-- handler already populated DMV_NameCache. Recheck before returning nil.
	local resolved = DMV_NameCache[idStr]
	if resolved then return resolved end

	return nil  -- genuinely pending; will refresh via event
end

DMV_FormatItemText = function(entry)
	local iname, quality = entry[1], entry[2]
	local color = DMV_ITEM_QUALITY_COLORS[quality] or DMV_ITEM_QUALITY_COLORS[1]
	return "|c" .. color .. "[" .. iname .. "]|r"
end

DMV_FormatQuestText = function(entry)
	local title, level = entry[1], entry[2]
	local color = GetDifficultyColor(level and level > 0 and level or UnitLevel("player"))
	local hex = string.format("ff%02x%02x%02x",
		math.floor(color.r * 255 + 0.5),
		math.floor(color.g * 255 + 0.5),
		math.floor(color.b * 255 + 0.5))
	local levelStr = level and level > 0 and ("[" .. level .. "] ") or ""
	return "|c" .. hex .. levelStr .. title .. "|r"
end

-- Filter a comment string by faction. Segments separated by "|n" that begin
-- with "!A " are shown only to Alliance; "!H " only to Horde. Segments with
-- no faction prefix are shown to everyone. Returns the filtered string with
-- "|n" re-joined between the surviving segments, or nil if nothing survives.
DMV_PlayerFaction = nil
function DMV_GetFaction()
	if not DMV_PlayerFaction then
		local f = UnitFactionGroup("player")
		if f == "Alliance" or f == "Horde" then
			DMV_PlayerFaction = f
		end
	end
	return DMV_PlayerFaction
end

function DMV_FilterCommentByFaction(comment)
	if not comment then return nil end
	local faction = DMV_GetFaction()
	local parts = {}
	-- split on |n
	for segment in string.gmatch(comment .. "|n", "(.-)|n") do
		local prefix = string.sub(segment, 1, 3)
		if prefix == "!A " then
			if not faction or faction == "Alliance" then
				parts[#parts + 1] = string.sub(segment, 4)
			end
		elseif prefix == "!H " then
			if not faction or faction == "Horde" then
				parts[#parts + 1] = string.sub(segment, 4)
			end
		else
			parts[#parts + 1] = segment
		end
	end
	if #parts == 0 then return nil end
	return table.concat(parts, "|n")
end

-- Replace n/o/q/i <id> tokens in a comment with names; quests and items are
-- formatted. Tokens still loading stay as they are until the next refresh.
-- A token directly after "|" is a "|n" line break followed by a number
-- (e.g. "|n5 i19975"), not an ID, and is left untouched.
DMV_ResolveCommentItems = function(comment)
	return string.gsub(comment, "(|?)([noqi])(%d+)", function(pipe, prefix, digits)
		if pipe ~= "" then return pipe .. prefix .. digits end
		local idStr = prefix .. digits
		-- Cached, resolved now, or requested (the token stays until it loads).
		local entry = DMV_ResolveIDName(idStr)
		if type(entry) == "table" then
			if prefix == "q" then return DMV_FormatQuestText(entry) end
			return DMV_FormatItemText(entry)
		elseif type(entry) == "string" then
			return entry
		end
		return idStr
	end)
end

local function DMV_PinMatchesFloor(pinFloor, currentFloor)
	if type(pinFloor) == "table" then
		for _, floorNum in ipairs(pinFloor) do
			if floorNum == currentFloor then return true end
		end
		return false
	end
	return pinFloor == currentFloor
end

-- Translate L["..."] tokens embedded in marker data strings.
local function DMV_TranslateTokens(str)
	if not str then return nil end
	return (string.gsub(str, 'L%["([^"]+)"%]', function(k) return L[k] or k end))
end

-- Marker data parsed once per instance: translations applied and the
-- type/faction prefixes and ID token split off. Only the ID name lookup
-- (which resolves asynchronously) and the settings filters run per refresh.
local DMV_ParsedMarkers = {}

local function DMV_GetParsedMarkers(instanceMapID)
	local parsed = DMV_ParsedMarkers[instanceMapID]
	if parsed then return parsed end
	local data = DMV_Markers and DMV_Markers[instanceMapID]
	if not data then return nil end
	parsed = {}
	for ordinal, boss in ipairs(data) do
		local displayName = DMV_TranslateTokens(boss[1]) or ""
		local useAltTexture, useLootTexture, useObjectTexture = false, false, false
		local pinFaction = nil  -- nil = no faction, "Alliance" or "Horde"
		local excludeIfAtlas = false
		-- Parse type/faction prefixes in any order. "!" selects quest pins;
		-- "L "/"O " select loot/object pins, with the letter also
		-- accepted directly before an encoded ID. Requiring a delimiter or
		-- ID token prevents ordinary names (e.g. "Lord...") being misread.
		local prefixDone = false
		while not prefixDone do
			local ch = string.sub(displayName, 1, 1)
			if ch == "!" then
				useAltTexture, useLootTexture, useObjectTexture = true, false, false
				displayName = string.sub(displayName, 2)
			elseif ch == "L" and (string.sub(displayName, 2, 2) == " "
				or string.match(displayName, "^L[noqi]%d+")) then
				useAltTexture, useLootTexture, useObjectTexture = false, true, false
				if string.sub(displayName, 2, 2) == " " then
					displayName = string.sub(displayName, 3)
				else
					displayName = string.sub(displayName, 2)
				end
			elseif ch == "O" and (string.sub(displayName, 2, 2) == " "
				or string.match(displayName, "^O[noqi]%d+")) then
				useAltTexture, useLootTexture, useObjectTexture = false, false, true
				if string.sub(displayName, 2, 2) == " " then
					displayName = string.sub(displayName, 3)
				else
					displayName = string.sub(displayName, 2)
				end
			elseif ch == "A" and string.sub(displayName, 2, 2) == " " then
				pinFaction = "Alliance"
				displayName = string.sub(displayName, 3)
			elseif ch == "H" and string.sub(displayName, 2, 2) == " " then
				pinFaction = "Horde"
				displayName = string.sub(displayName, 3)
			elseif ch == "E" and string.sub(displayName, 2, 2) == " " then
				excludeIfAtlas = true
				displayName = string.sub(displayName, 3)
			else
				prefixDone = true
			end
		end
		-- ID-based names: n<id> = NPC, o<id> = object, q<id> = quest,
		-- i<id> = item. Anything after the ID (e.g. " / n3865") is kept.
		local pfx, digits, remainder = string.match(displayName, "^([noqi])(%d+)(.*)")
		parsed[ordinal] = {
			name = displayName,
			idPrefix = pfx,
			idStr = pfx and (pfx .. digits) or nil,
			remainder = remainder,
			x = boss[2], y = boss[3], floor = boss[4],
			atlasKey = boss[5], atlasBossIndex = boss[6],
			comment = DMV_TranslateTokens(boss[7]),
			alt = useAltTexture, loot = useLootTexture, object = useObjectTexture,
			faction = pinFaction, excludeIfAtlas = excludeIfAtlas,
		}
	end
	DMV_ParsedMarkers[instanceMapID] = parsed
	return parsed
end

-- Current display name of a parsed marker (ID names resolve asynchronously).
local function DMV_MarkerDisplayName(m)
	if not m.idStr then return m.name end
	local resolved = DMV_ResolveIDName(m.idStr)
	local base
	if type(resolved) == "table" then
		if m.idPrefix == "q" then
			base = DMV_FormatQuestText(resolved)
		else
			base = DMV_FormatItemText(resolved)
		end
	else
		base = resolved or ("(" .. m.idStr .. ")")
	end
	-- Resolve any further IDs in the remainder.
	return base .. (DMV_ResolveCommentItems(m.remainder))
end

-- Draw the markers for the displayed floor. Markers are updated in place
-- and only surplus ones are hidden, so a refresh never hides the marker
-- under the cursor (which would flicker its tooltip).
function DMV_ShowBossPins()
	local st = DMV_Settings
	if not DMV_Container then return end
	if not st or not DMV_Markers or not (st.bossPins or st.bossPinAlt or st.bossPinLoot or st.bossPinObject) then
		DMV_HidePinsFrom(1); return
	end

	local instanceMapID, mapKind
	if DMV_PreviewMode and DMV_CurrentDungeon then
		instanceMapID = DMV_GetInstanceIdForDungeon(DMV_CurrentDungeon)
	else
		instanceMapID, mapKind = DMV_GetRealMapID()
	end
	if mapKind == "entrance" then DMV_HidePinsFrom(1); return end
	local data = instanceMapID and DMV_GetParsedMarkers(instanceMapID)
	if not data then DMV_HidePinsFrom(1); return end

	local overrides = DMV_GlobalSettings and DMV_GlobalSettings.bossPinOverrides
		and DMV_GlobalSettings.bossPinOverrides[instanceMapID]
	local factionFilter = st.bossFaction or "all"
	local atlasLoaded = Atlas_Refresh ~= nil

	local pinIndex = 0
	for ordinal, m in ipairs(data) do
		local x, y, floor = m.x, m.y, m.floor
		local ov = overrides and overrides[ordinal]
		local removed = false
		local placed = false
		if ov then
			if ov[1] and ov[2] then x, y = ov[1], ov[2]; placed = true end
			if ov[3] then floor = ov[3] end
			removed = ov.removed and true or false
		end
		-- A pin may target one floor (number) or several floors (table).
		-- Overrides still replace the configured floor list with one floor.
		local floorOK
		if DMV_CalibMode then
			floorOK = (not placed) or DMV_PinMatchesFloor(floor, DMV_CurrentFloor)
		else
			floorOK = DMV_PinMatchesFloor(floor, DMV_CurrentFloor)
		end
		local factionOK = (factionFilter == "all") or (m.faction == nil) or (factionFilter == m.faction)
		local typeOK
		if m.alt then typeOK = st.bossPinAlt
		elseif m.loot then typeOK = st.bossPinLoot
		elseif m.object then typeOK = st.bossPinObject
		else typeOK = st.bossPins end

		if (not removed or DMV_CalibMode)
		   and x and y and floorOK
		   and x >= 0 and y >= 0 and x <= 100 and y <= 100
		   and typeOK and factionOK
		   and not (m.excludeIfAtlas and not atlasLoaded) then
			local px = (x / 100) * MAP_W * DMV_MapScale
			local py = -(y / 100) * MAP_H * DMV_MapScale
			local displayName = DMV_MarkerDisplayName(m)

			pinIndex = pinIndex + 1
			local pin = DMV_BossPins[pinIndex] or DMV_CreateBossPin(pinIndex)
			local changed = pin.bossName ~= displayName or pin.comment ~= m.comment
				or pin.removed ~= removed or pin.bossOrdinal ~= ordinal
			if pin.px ~= px or pin.py ~= py then
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", DMV_Container, "TOPLEFT", px, py)
				pin.px, pin.py = px, py
			end
			pin.bossName = displayName
			pin.comment = m.comment
			pin.atlasKey = m.atlasKey
			if type(m.atlasBossIndex) == "table" then
				pin.atlasEntries = m.atlasBossIndex
				pin.atlasBossIndex = nil
			else
				pin.atlasEntries = nil
				pin.atlasBossIndex = m.atlasBossIndex
			end
			pin.instanceMapID = instanceMapID
			pin.bossOrdinal = ordinal
			pin.removed = removed
			pin.altTexture = m.alt
			pin.lootTexture = m.loot
			pin.objectTexture = m.object
			local tex = m.object and DMV_BOSS_PIN_TEXTURE_OBJECT
				or (m.loot and DMV_BOSS_PIN_TEXTURE_LOOT
				or (m.alt and DMV_BOSS_PIN_TEXTURE_ALT or DMV_BOSS_PIN_TEXTURE))
			if pin.texPath ~= tex then
				pin.icon:SetTexture(tex)
				pin.highlight:SetTexture(tex)
				pin.texPath = tex
			end
			DMV_ApplyPinSize(pin)
			if removed then
				pin.icon:SetDesaturated(true)
				pin.icon:SetVertexColor(1, 0.3, 0.3)
			else
				pin.icon:SetDesaturated(false)
				pin.icon:SetVertexColor(1, 1, 1)
			end
			-- The label is drawn by DMV_OverlayDraw, so it is shown here only
			-- for a pin that is already shown; pin:Show() shows it otherwise.
			pin.labelOn = DMV_CalibMode and true or false
			if pin.labelOn then
				pin.label:SetText(tostring(m.atlasBossIndex))
				if pin.dmvImagesShown then pin.label:Show() end
			else
				pin.label:Hide()
			end
			pin:Show()
			if changed and pin.hovered and DMV_HoveredPin == pin then DMV_ShowPinTooltip(pin) end
		end
	end
	DMV_HidePinsFrom(pinIndex + 1)
end

local function DMV_UpdateMarkersDropdown()
	if not DMV_BossPinDropDown then return end
	local browsingEntrance = DMV_PreviewMode and
		(DMV_InstanceBrowseMode == "entrance" or DMV_InstanceBrowseMode == "microdungeon")
	if not DMV_Visible or DMV_IsViewingEntrance() or browsingEntrance
		or (DMV_Settings and DMV_Settings.showMarkersDropdown == false) then
		DMV_BossPinDropDown:Hide()
		DMV_HideMarkerList()
	else
		DMV_RefreshMarkerList()
		DMV_BossPinDropDown:Show()
	end
end

-- Show the dungeon map overlay
function DMV_ShowFrames()
	if not DMV_Initialized then DMV_CreateFrames() end
	if not DMV_Initialized then return end

	DMV_ApplyContainerLayout()
	-- Entrance map: keep the real continent/zone underneath, suppress stock
	-- map icons so they never bleed over the entrance map.
	DMV_EntranceSuppressStockMap()

	for i = 1, 12 do
		DMV_Frames[i]:Show()
	end
	if DMV_ClickFrame then DMV_ClickFrame:Show() end

	-- Set visible and start arrow BEFORE anything that could error
	local wasVisible = DMV_Visible
	DMV_Visible = true
	if not DMV_PreviewMode then
		DMV_StartArrowUpdates()
		DMV_UpdatePlayerArrow()
		-- Ping the arrow when the dungeon map comes up, as the stock map does.
		if not wasVisible then DMV_StartPlayerPing() end
	end

	DMV_UpdateFloorButtons()
	DMV_UpdateMarkersDropdown()
	-- A marker data error must not stop the rest of the map from showing,
	-- but it is still reported.
	DMV_SafeCall(DMV_ShowBossPins)
	DMV_ApplyOverlayLevels()
	DMV_UpdateCoordsVisibility()
end

-- The coordinate frames are children of WorldMapFrame, so they must be
-- hidden explicitly whenever the dungeon map is not displayed.
function DMV_UpdateCoordsVisibility()
	local show = DMV_Visible and (not DMV_Settings or DMV_Settings.showCoords ~= false)
	if DMV_CoordsFrame then
		if show then DMV_CoordsFrame:Show() else DMV_CoordsFrame:Hide() end
	end
	if DMV_PlayerCoordsFrame then
		if show then DMV_PlayerCoordsFrame:Show() else DMV_PlayerCoordsFrame:Hide() end
	end
end

-- Hide the dungeon map overlay
function DMV_HideFrames()
	if not DMV_Initialized then return end

	for i = 1, 12 do
		DMV_Frames[i]:Hide()
	end
	if DMV_ClickFrame then DMV_ClickFrame:Hide() end
	DMV_HideBossPins()
	if DMV_LevelDropDown then CloseDropDownMenus(); DMV_LevelDropDown:Hide() end
	DMV_HideAreaList()
	if DMV_LevelUpButton then DMV_LevelUpButton:Hide() end
	if DMV_LevelDownButton then DMV_LevelDownButton:Hide() end
	if DMV_BossPinDropDown then DMV_BossPinDropDown:Hide() end
	DMV_HideMarkerList()

	-- Hide and stop arrow updates
	DMV_StopArrowUpdates()

	if DMV_CoordsFrame		 then DMV_CoordsFrame:Hide()	   end
	if DMV_PlayerCoordsFrame then DMV_PlayerCoordsFrame:Hide() end
	DMV_Visible = false
	DMV_EntranceRestoreStockMap()

	if DMV_PreviewMode then
		DMV_CurrentDungeon = nil
		DMV_PreviewMode = false
		SetMapToCurrentZone()
	end
end

-- Clear instance-browse state on exit, even if the world map stayed open.
-- Otherwise its dropdowns can keep listing instances in the open world.
function DMV_ResetBrowseStateOnInstanceExit()
	if not DMV_InstanceBrowseMode and not DMV_InstanceZoneID then return end
	DMV_ClearBrowseState()
	local zoneDD = GetZoneDropdown()
	if zoneDD then
		zoneDD.selectedID = nil
		UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)
	end
end

-- Event handler: Player enters world or instance
function DMV_OnEnterWorld()
	DMV_PreviewMode = false
	local _, instanceType, _, _, _, _, _, instanceMapID = GetInstanceInfo()
	if instanceType == "party" or instanceType == "raid" then
		local dungeonName = DMV_DungeonByMapID[instanceMapID] and DMV_DungeonByMapID[instanceMapID][1]
		if dungeonName then
			DMV_PrevPos.x = nil
			DMV_PrevPos.y = nil
			DMV_PrevPos.z = nil
			local savedFloor = DMV_LastKnownFloor[instanceMapID]
			local floor = savedFloor or 1

			-- Only apply the default floor when there is no saved floor for
			-- this dungeon. If a saved floor exists (e.g. restored from the
			-- logout snapshot), honour it and skip the default override so
			-- the last-saved floor is preserved across relogs.
			if not savedFloor then
				local rects = DMV_FloorMapRects and DMV_FloorMapRects[instanceMapID]
				if rects then
					for floorNum, rect in pairs(rects) do
						if rect.default then
							floor = floorNum
							break
						end
					end
				end
			end

			DMV_ActualFloor = floor
			DMV_LastKnownFloor[instanceMapID] = floor
			DMV_SetTextures(dungeonName, floor)
			DMV_DetectFloorFromPosition()
			if WorldMapFrame:IsVisible() then
				DMV_ShowFrames()
			end
		else
			DMV_CurrentDungeon = nil
			DMV_HideFrames()
			DMV_ResetBrowseStateOnInstanceExit()
		end
	else
		-- Player has left all dungeons. Wipe persisted floor memory so a
		-- future visit starts fresh instead of restoring a stale floor.
		DMV_LastKnownFloor = {}
		if DMV_Settings then DMV_Settings.logoutSnapshot = nil end
		DMV_CurrentDungeon = nil
		DMV_HideFrames()
		DMV_ResetBrowseStateOnInstanceExit()
	end
end

-- Background ticker for coordinate-based floor transitions
-- (subzone-name transitions are handled on ZONE_CHANGED* events).
-- A C_Timer ticker calls Lua 10 times a second instead of every frame.
-- Runs in supported instances with floor rules, or on continents watched
-- by an entrance; nearby rule checks use each entrance's watch envelope.
local DMV_TRANSITION_INTERVAL = 0.1
local DMV_TransitionTicker = nil
local DMV_TransitionLast = 0

local function DMV_TransitionTick()
	local now = GetTime()
	local dt = now - DMV_TransitionLast
	DMV_TransitionLast = now
	local instanceType = DMV_GetInstanceCached()
	if instanceType == "party" or instanceType == "raid" then
		DMV_DetectFloorFromPosition()
	else
		DMV_EntranceTick(dt)
	end
end

function DMV_StartTransitionTicker()
	if DMV_TransitionTicker then return end
	DMV_TransitionLast = GetTime()
	DMV_TransitionTicker = C_Timer.NewTicker(DMV_TRANSITION_INTERVAL, DMV_TransitionTick)
end

function DMV_StopTransitionTicker()
	if DMV_TransitionTicker then
		DMV_TransitionTicker:Cancel()
		DMV_TransitionTicker = nil
	end
end

-- Start the ticker in supported instances with floor transitions, or in open
-- world when any dungeon entrance watches this continent.
function DMV_UpdateTransitionTickerState()
	local instanceType, mapID = DMV_GetInstanceCached()
	if instanceType == "party" or instanceType == "raid" then
		local transitions = mapID and DMV_FloorTransitions and DMV_FloorTransitions[mapID]
		if transitions and next(transitions) ~= nil then
			DMV_StartTransitionTicker()
		else
			DMV_StopTransitionTicker()
		end
	elseif DMV_EntranceShouldTick and DMV_EntranceShouldTick() then
		DMV_StartTransitionTicker()
	else
		DMV_StopTransitionTicker()
	end
end

-- The floor the player is physically on (read by DMV_FloorSync.lua).
function DMV_GetActualFloor()
	return DMV_ActualFloor
end

-- Resolve the dungeon or entrance folder the player is physically inside (never the previewed one).
function DMV_GetRealDungeon()
	local mapID, mapKind = DMV_GetRealMapID()
	local entry = DMV_GetMapEntry(mapID, mapKind)
	return entry and entry[1]
end

-- Apply a real floor change. If another dungeon is being previewed, leave the
-- preview first and switch the map back to the player's own dungeon/entrance.
function DMV_ApplyRealFloorChange(toFloor)
	local mapID, mapKind = DMV_GetRealMapID()
	local entry = DMV_GetMapEntry(mapID, mapKind)
	local realDungeon = entry and entry[1]
	if not realDungeon then return end
	if DMV_PreviewMode then
		if DMV_HideMarkerList then DMV_HideMarkerList() end
		CloseDropDownMenus()
		DMV_HideFrames()
		DMV_ClearBrowseState()
		if mapKind == "entrance" then
			DMV_ResetMapToCurrentZone()
			if WorldMapFrame:IsVisible() then
				DMV_ShowRealMap()
			else
				DMV_SetTextures(realDungeon, toFloor)
			end
			return
		end
		DMV_SetTextures(realDungeon, toFloor)
		if WorldMapFrame:IsVisible() then DMV_ShowFrames() end
		DMV_SyncInstanceDropdowns(mapID)
		return
	end
	DMV_SetTextures(realDungeon, toFloor)
	DMV_UpdateFloorButtonsLive()
	if DMV_Visible then
		DMV_ShowFrames()
	end
end

-- Did the move from (px, py, pz) to (x, y, z) cross the rule's x/y/z line
-- (see "Floor transitions" in DungeonData.lua)? With two axes, both must be
-- crossed. Shared by dungeon floors and dungeon entrances.
local function DMV_CheckAxis(prev, cur, threshold, dir)
	if dir == "eq" then return math.abs(cur - threshold) < 0.01 end
	if prev == nil then return false end
	if dir == "lt" then return prev >= threshold and cur < threshold end
	return prev <= threshold and cur > threshold
end

function DMV_IsAxisCrossing(t, px, py, pz, x, y, z)
	local r1, r2
	if t.x then r1 = DMV_CheckAxis(px, x, t.x, t.xDir) end
	if t.y then
		local r = DMV_CheckAxis(py, y, t.y, t.yDir)
		if r1 == nil then r1 = r else r2 = r end
	end
	if t.z then
		if not z then return false end
		local r = DMV_CheckAxis(pz, z, t.z, t.zDir)
		if r1 == nil then r1 = r else r2 = r end
	end
	return r1 == true and r2 ~= false
end

-- Compare area names ignoring spaces and curly vs straight apostrophes.
local function DMV_NormalizeAreaName(s)
	s = string.gsub(s, " ", "")
	s = string.gsub(s, "\226\128\153", "'")	-- U+2019 right single quotation mark
	s = string.gsub(s, "\226\128\152", "'")	-- U+2018 left single quotation mark
	return s
end

-- Fire coordinate-based floor transitions (DMV_FloorTransitions) when the
-- player's world position crosses a threshold since the previous sample.
-- Last inputs of a floor check: standing still on the same floor and subzone
-- gives the same result, so the rule scan is skipped.
local DMV_FloorIdle = {}

function DMV_DetectFloorFromPosition()
	local posX, posY, posZ = DMV_UnitPosition("player")
	if not posY or not posX then return end
	local I = DMV_FloorIdle
	local sz = GetMinimapZoneText()
	if posX == DMV_PrevPos.x and posY == DMV_PrevPos.y and posZ == DMV_PrevPos.z
	   and I.floor == DMV_ActualFloor and I.sz == sz then
		return
	end
	I.floor, I.sz = DMV_ActualFloor, sz

	local instanceMapID, mapKind = DMV_GetRealMapID()
	if not instanceMapID or mapKind ~= "instance" then return end

	local transitions = DMV_FloorTransitions and DMV_FloorTransitions[instanceMapID]
	if not transitions then return end

	local prevX, prevY, prevZ = DMV_PrevPos.x, DMV_PrevPos.y, DMV_PrevPos.z
	-- Saved before a floor change too, so the next tick never re-runs the
	-- same crossing and chains into the next rule.
	DMV_PrevPos.x, DMV_PrevPos.y, DMV_PrevPos.z = posX, posY, posZ
	-- Exact entrance positions also match the first sample after zoning in.

	for _, t in ipairs(transitions) do
		if (not t.fromFloor or t.fromFloor == DMV_ActualFloor)
		   and DMV_IsAxisCrossing(t, prevX, prevY, prevZ, posX, posY, posZ)
		   and not (t.xMin and posX < t.xMin) and not (t.xMax and posX > t.xMax)
		   and not (t.yMin and posY < t.yMin) and not (t.yMax and posY > t.yMax)
		   and not (t.zMin and posZ < t.zMin) and not (t.zMax and posZ > t.zMax) then
			local inSubzone = true
			if t.subzone and t.subzoneMode == "condition" then
				-- t.subzone is already translated (DungeonData uses L[...]).
				local sz = GetMinimapZoneText() or ""
				inSubzone = sz == t.subzone or DMV_NormalizeAreaName(sz) == DMV_NormalizeAreaName(t.subzone)
			end
			if inSubzone then
				if t.toFloor ~= DMV_ActualFloor then
					DMV_LastKnownFloor[instanceMapID] = t.toFloor
					DMV_ActualFloor = t.toFloor
					DMV_ApplyRealFloorChange(t.toFloor)
				end
				return
			end
		end
	end
end

function DMV_OnZoneChanged()
	local instanceMapID, mapKind = DMV_GetRealMapID()
	if mapKind ~= "instance" then return end

	-- Try multiple text sources and both raw and space-stripped keys.
	local candidates = {
		GetMinimapZoneText(),
		GetSubZoneText(),
		GetZoneText(),
	}

	-- Collect all non-empty candidate strings as a set for transition matching,
	-- both raw and normalised (no spaces, straight apostrophes).
	local candidateSet = {}
	for _, subzone in ipairs(candidates) do
		if subzone and subzone ~= "" then
			candidateSet[subzone] = true
			candidateSet[DMV_NormalizeAreaName(subzone)] = true
		end
	end

	-- Check DMV_FloorTransitions for subzone trigger entries (subzoneMode ~= "condition").
	-- These respect fromFloor just like coordinate transitions.
	-- t.subzone is already translated (DungeonData uses L[...]).
	local transitions = DMV_FloorTransitions[instanceMapID]
	if transitions then
		for _, t in ipairs(transitions) do
			local tSubzone = t.subzone
			if tSubzone
			   and t.subzoneMode ~= "condition"
			   and (not t.fromFloor or t.fromFloor == DMV_ActualFloor)
			   and (candidateSet[tSubzone] or candidateSet[DMV_NormalizeAreaName(tSubzone)]) then
				local toFloor = t.toFloor
				if toFloor ~= DMV_ActualFloor then
					DMV_LastKnownFloor[instanceMapID] = toFloor
					DMV_ActualFloor = toFloor
					DMV_ApplyRealFloorChange(toFloor)
				end
				return
			end
		end
	end

	-- Subzone name didn't match anything, fall back to position-based detection.
	DMV_DetectFloorFromPosition()
end

-- Dungeon entrances
-- Open-world entrance maps use DMV_Entrance* rules in DungeonData.lua.
-- Walking, zone changes, instance exits and arrivals select maps and floors.
-- Taxi travel, continent changes and leaving all floor rects clear the map.
-- Teleports re-check the landing position and may keep or select an entrance.

do
-- Helpers live in one table: the main chunk is near Lua's 200-local limit.
local E = {}
E.TELEPORT_DIST       = 60      -- yards moved in one tick: teleport, hearthstone or summon
E.SUMMON_DIST         = 15      -- the same while a summon was just accepted
E.MAX_WALK_SPEED      = 25      -- yards/sec, above mounted speed, so a frame hitch is no teleport
E.SUMMON_WINDOW       = 12      -- seconds after accepting a summon to watch for the landing
E.ARRIVAL_BURST       = 5       -- seconds to keep retrying arrival rules while zone data loads
E.ARRIVAL_MOVE_SQ     = 1.5 * 1.5 -- yards^2 walked that cancel those retries
E.OUT_OF_RECT_INSTANT = 25      -- yards outside every floor rect: leave at once
E.OUT_OF_RECT_DELAY   = 1       -- seconds just outside every floor rect: leave
E.WATCH_PAD           = 200     -- yards around an entrance's rects and rules that are watched

-- Stock world map icons hidden while an entrance map is shown.
local STOCK_MAP_FRAMES = { "WorldMapPlayer", "WorldMapCorpse", "WorldMapFlag1", "WorldMapFlag2" }
for i = 1, 4  do table.insert(STOCK_MAP_FRAMES, "WorldMapParty" .. i) end
for i = 1, 40 do table.insert(STOCK_MAP_FRAMES, "WorldMapRaid" .. i) end

-- Watcher state (also read by the world map handlers further down).
DMV_EntWatch = {
	prevX = nil, prevY = nil, prevZ = nil, prevMap = nil, prevTime = nil,
	curAreaID = nil, prevAreaID = nil, lastExternalArea = nil,
	exitTargetMap = nil,  -- zone a toMap exit switched the map to (kept while the client still reports exitTargetArea)
	exitTargetArea = nil,
	fallbackMap = nil,    -- zone shown by a world map fallback rule (kept until the subzone changes)
	fallbackSig = nil,
	summonUntil = nil, summonAreaID = nil,
	arrivalBurstUntil = nil, arrivalX = nil, arrivalY = nil, arrivalZ = nil,
	pendingFromInstance = nil, pendingSnapKey = nil, pendingSnapFloor = nil,
	outOfRectSince = nil,
	lastFloor = {},       -- [key] = floor the player is on in that entrance
	suppressed = {},      -- [key] = exit conditions that block immediate re-entry
	mapContinent = nil,   -- world map continent/zone under the entrance map
	mapZone = nil,
	inAutoZone = false,   -- inside the SetMapToCurrentZone wrapper
	stockSuppressed = false,
	savedStock = {},      -- [frameName] = { alpha, mouse }
	hidAreaFrame = false,
}
local W = DMV_EntWatch

local function InInstance(instanceType)
	return instanceType == "party" or instanceType == "raid" or instanceType == "pvp" or instanceType == "arena"
end

local function SavePrev(x, y, z, map, t)
	W.prevX, W.prevY, W.prevZ, W.prevMap, W.prevTime = x, y, z, map, t
end

local function ClearFallback()
	W.fallbackMap, W.fallbackSig, W.fallbackArrivalRule, W.fallbackRuleArea = nil, nil, nil, nil
end

function E.CurrentAreaID()
	return C_Map.GetBestMapForUnit("player")
end

function E.Norm(s)
	return string.lower(DMV_NormalizeAreaName(s))
end

-- Return the first non-empty zone name (normalized) and a signature of all
-- zone texts. Prefer subzone and minimap names over the parent zone.
function E.ZoneInfo(withNames)
	local first, sig
	local names = withNames and {}
	local raw = { GetSubZoneText(), GetMinimapZoneText(), GetRealZoneText(), GetZoneText() }
	for i = 1, 4 do
		local s = raw[i]
		if type(s) == "string" and s ~= "" then
			local n = E.Norm(s)
			if names then names[n] = true end
			if not first then first = n; sig = n else sig = sig .. "|" .. n end
		end
	end
	return first, sig or "", names
end

-- Condition context: the zone texts are only read when a rule needs them.
local ctx = { area = nil, zone = nil, zoneRead = false, indoors = nil, indoorsRead = false, outdoors = nil, outdoorsRead = false }
local function SetContext(areaID)
	ctx.area, ctx.zone, ctx.zoneRead, ctx.zoneNames = areaID, nil, false, nil
	ctx.indoors, ctx.indoorsRead = nil, false
	ctx.outdoors, ctx.outdoorsRead = nil, false
end
local function ContextZone()
	if not ctx.zoneRead then
		local zone, _, names = E.ZoneInfo(true)
		ctx.zone, ctx.zoneNames, ctx.zoneRead = zone, names, true
	end
	return ctx.zone
end

function E.MatchesID(rule, value)
	if value == nil or rule == nil then return false end
	if type(rule) == "table" then
		for i = 1, table.getn(rule) do
			if rule[i] == value then return true end
		end
		return false
	end
	return rule == value
end

-- Normalized names of a subzone rule (string, AreaTable ID or a table of
-- either), cached on the rule once every ID resolved.
function E.RuleNames(t, field)
	local cacheKey = "dmv_" .. field
	local names = t[cacheKey]
	if names then return names end
	names = { explicit = {} }
	local rule, complete = t[field], true
	local list = (type(rule) == "table") and rule or { rule }
	for i = 1, table.getn(list) do
		local item = list[i]
		local explicit = type(item) == "string"
		if type(item) == "number" then item = C_Map.GetAreaInfo(item); if not item then complete = false end end
		if type(item) == "string" and item ~= "" then
			local name = E.Norm(item)
			table.insert(names, name)
			if explicit then names.explicit[name] = true end
		end
	end
	if complete then t[cacheKey] = names end
	return names
end

function E.MatchesSubzone(t, field)
	if E.MatchesID(t[field], ctx.area) then return true end
	local zone = ContextZone()
	if not zone then return false end
	local names = E.RuleNames(t, field)
	for i = 1, table.getn(names) do
		if names[i] == zone or (names.explicit[names[i]] and ctx.zoneNames[names[i]]) then return true end
	end
	return false
end

-- Optional areaID / subzone / notAreaID / notSubzone guards of a rule.
function E.MatchesConditions(t)
	if t.notAreaID ~= nil and E.MatchesID(t.notAreaID, ctx.area) then return false end
	if t.notSubzone ~= nil and E.MatchesSubzone(t, "notSubzone") then return false end
	if t.areaID ~= nil and not E.MatchesID(t.areaID, ctx.area) then return false end
	if t.subzone ~= nil and not E.MatchesSubzone(t, "subzone") then return false end
	if t.indoors then
		if not ctx.indoorsRead then
			ctx.indoors = IsIndoors()
			ctx.indoorsRead = true
		end
		if not ctx.indoors then return false end
	end
	if t.outdoors then
		if not ctx.outdoorsRead then
			ctx.outdoors = IsOutdoors()
			ctx.outdoorsRead = true
		end
		if not ctx.outdoors then return false end
	end
	return true
end

-- fromMap: the zone the player comes from when entering.
function E.MatchesFromMap(t, entranceKey, curAreaID, hasCoords)
	if hasCoords then
		-- Still in fromMap, or the client already reports the entrance's own
		-- area at the gate after coming from fromMap (or right after login).
		if curAreaID ~= nil and E.MatchesID(t.fromMap, curAreaID) then return true end
		if curAreaID == nil or curAreaID == entranceKey then
			-- Off-map entries have no source zone to compare with zone history.
			if t.fromMap == 0 or t.fromMap == -1 then return true end
			if W.prevAreaID ~= nil and E.MatchesID(t.fromMap, W.prevAreaID) then return true end
			if W.lastExternalArea ~= nil then return E.MatchesID(t.fromMap, W.lastExternalArea) end
			return true
		end
		return false
	end
	-- Subzone or indoor/outdoor area rules also identify entry after login.
	if curAreaID == entranceKey
	   and (t.subzone ~= nil or (t.areaID ~= nil and (t.indoors or t.outdoors))) then
		return true
	end
	-- Zone trigger: coming from fromMap into another area, or changing into
	-- t.subzone while still in fromMap.
	if not ((W.prevAreaID ~= nil and E.MatchesID(t.fromMap, W.prevAreaID))
	        or (t.subzone ~= nil and curAreaID ~= nil and E.MatchesID(t.fromMap, curAreaID))) then
		return false
	end
	if t.areaID == nil and t.subzone == nil then return curAreaID == entranceKey end
	return true
end

function E.InBounds(t, x, y, z)
	if t.xMin and (not x or x < t.xMin) then return false end
	if t.xMax and (not x or x > t.xMax) then return false end
	if t.yMin and (not y or y < t.yMin) then return false end
	if t.yMax and (not y or y > t.yMax) then return false end
	if t.zMin and (not z or z < t.zMin) then return false end
	if t.zMax and (not z or z > t.zMax) then return false end
	return true
end

function E.IsInFloorRect(key, floor, posY, posX, margin)
	if not posY or not posX then return false end
	local rects = DMV_EntranceFloorMapRects[key]
	local r = rects and rects[floor]
	if not r or not r.locLeft or not r.locRight or not r.locTop or not r.locBottom then return false end
	margin = margin or 0
	return posY >= r.locRight - margin and posY <= r.locLeft + margin
	   and posX >= r.locBottom - margin and posX <= r.locTop + margin
end

-- Inside any floor rect (true when the entrance has no rects).
function E.IsInAnyFloorRect(key, posY, posX, margin)
	if not posY or not posX then return false end
	local rects = DMV_EntranceFloorMapRects[key]
	if not rects then return true end
	local any = false
	for floorNum, r in pairs(rects) do
		if type(r) == "table" and r.locLeft then
			any = true
			if E.IsInFloorRect(key, floorNum, posY, posX, margin) then return true end
		end
	end
	return not any
end

function E.InWatchEnvelope(e, posX, posY)
	if not e.watchMinX or not e.watchMinY then return true end
	return posX >= e.watchMinX and posX <= e.watchMaxX
	   and posY >= e.watchMinY and posY <= e.watchMaxY
end

-- Keep a valid requested/default floor, otherwise use the first listed floor
-- (or 1 when no floor list is available).
function E.ResolveValidFloor(key, floor)
	local e = DMV_DungeonEntrances[key]
	if not e then return 1 end
	if not floor and e.rects then
		for floorNum, r in pairs(e.rects) do
			if type(r) == "table" and r.default then floor = floorNum; break end
		end
	end
	local floors = DMV_GetMapFloors(e.folder)
	if floors and table.getn(floors) > 0 then
		local ok = false
		for i = 1, table.getn(floors) do
			if floors[i] == floor then ok = true; break end
		end
		if not ok then floor = floors[1] end
	end
	return floor or 1
end

-- Rule kinds. Each rule is sorted into one list per entrance when the index
-- is built, so every check below only walks the rules it can use.
--   instEnter / instWorld  fromInstance, entering the map / showing toMap
--   arrEnter  / arrWorld   onArrival,    entering the map / showing toMap
--   entryCoord / entryZone fromMap, entering by coordinates / by zone change
--   fallback               toMap alone: world map fallback outside the map
--   insideCoord / insideZone floor changes and exits while on the map
local function HasCoords(t) return t.x ~= nil or t.y ~= nil or t.z ~= nil end

local function RuleKind(t)
	local coords = HasCoords(t)
	if t.fromInstance then return t.toMap ~= nil and "instWorld" or "instEnter" end
	if t.onArrival then return t.toMap ~= nil and "arrWorld" or "arrEnter" end
	if t.fromMap ~= nil then
		if t.toMap ~= nil then return nil end
		return coords and "entryCoord" or "entryZone"
	end
	if coords then return "insideCoord" end
	if t.toMap ~= nil and t.fromFloor == nil and t.toFloor == nil then return "fallback" end
	-- Zone trigger: areaID or subzone not marked as a condition, or a
	-- notAreaID / notSubzone exit.
	if (t.areaID ~= nil and t.areaIDMode ~= "condition")
	   or (t.subzone ~= nil and t.subzoneMode ~= "condition")
	   or t.indoors
	   or t.outdoors
	   or ((t.notAreaID ~= nil or t.notSubzone ~= nil) and t.toMap ~= nil) then
		return "insideZone"
	end
	return nil
end

-- Index of the entrances, built once from DungeonData.lua: grouped by
-- continent (Map.dbc ID), with rule lists and a watch envelope (the floor
-- rects and rule coordinates plus WATCH_PAD) outside which entry rules are
-- not checked.
DMV_DungeonEntrances = {}
DMV_EntrancesByWorldMap = {}
DMV_EntrancesAnyWorld = {}

local function ExpandWatch(e, x, y)
	local pad = E.WATCH_PAD
	if x then
		if not e.watchMinX or x - pad < e.watchMinX then e.watchMinX = x - pad end
		if not e.watchMaxX or x + pad > e.watchMaxX then e.watchMaxX = x + pad end
	end
	if y then
		if not e.watchMinY or y - pad < e.watchMinY then e.watchMinY = y - pad end
		if not e.watchMaxY or y + pad > e.watchMaxY then e.watchMaxY = y + pad end
	end
end

for key, entry in pairs(DMV_EntranceByMapID) do
	local worldMapID = entry[3]
	local e = {
		key = key, folder = entry[1], name = entry[2] or entry[1], worldMapID = worldMapID,
		rects = DMV_EntranceFloorMapRects[key], transitions = DMV_EntranceTransitions[key],
	}
	if e.rects then
		for _, r in pairs(e.rects) do
			if r.locLeft and r.locRight and r.locTop and r.locBottom then
				ExpandWatch(e, r.locBottom, r.locRight)
				ExpandWatch(e, r.locTop, r.locLeft)
			end
		end
	end
	local rules = e.transitions or {}
	for i = 1, table.getn(rules) do
		local t = rules[i]
		ExpandWatch(e, t.x, t.y)
		ExpandWatch(e, t.xMin, t.yMin)
		ExpandWatch(e, t.xMax, t.yMax)
		local kind = RuleKind(t)
		-- An "eq" walking rule can fire while standing still: tick always.
		if (kind == "insideCoord" or kind == "entryCoord")
		   and (t.xDir == "eq" or t.yDir == "eq" or t.zDir == "eq") then
			E.tickWhileIdle = true
		end
		if kind then
			if not e[kind] then e[kind] = {} end
			table.insert(e[kind], t)
		end
	end
	e.hasArrival = (e.arrEnter or e.arrWorld) ~= nil
	DMV_DungeonEntrances[key] = e
	if worldMapID ~= nil then
		if not DMV_EntrancesByWorldMap[worldMapID] then DMV_EntrancesByWorldMap[worldMapID] = {} end
		table.insert(DMV_EntrancesByWorldMap[worldMapID], key)
	else
		table.insert(DMV_EntrancesAnyWorld, key)
	end
end
for _, list in pairs(DMV_EntrancesByWorldMap) do table.sort(list) end
table.sort(DMV_EntrancesAnyWorld)

-- First rule of `kind` (entrances on continent curMapID, then those on any
-- continent) for which test(e, t) is true. With `envelope`, entrances whose
-- watch envelope does not hold the known position are skipped.
local function ScanList(list, kind, posX, posY, envelope, test)
	for i = 1, table.getn(list) do
		local e = DMV_DungeonEntrances[list[i]]
		local rules = e[kind]
		if rules and not (envelope and posX and posY and not E.InWatchEnvelope(e, posX, posY)) then
			for j = 1, table.getn(rules) do
				if test(e, rules[j]) then return e, rules[j] end
			end
		end
	end
end

function E.Find(curMapID, kind, posX, posY, envelope, test)
	local list = curMapID ~= nil and DMV_EntrancesByWorldMap[curMapID]
	local e, t
	if list then e, t = ScanList(list, kind, posX, posY, envelope, test) end
	if not e then e, t = ScanList(DMV_EntrancesAnyWorld, kind, posX, posY, envelope, test) end
	return e, t
end

-- Position the rule tests below read (set by the caller of E.Find).
local P = {}
local function SetProbe(x, y, z, prevMapID)
	P.x, P.y, P.z, P.prevMapID = x, y, z, prevMapID
end

local function TestInstEnter(e, t)
	return E.MatchesID(t.fromInstance, P.prevMapID)
	   and E.IsInFloorRect(e.key, t.toFloor or 1, P.y, P.x, 0)
	   and E.InBounds(t, P.x, P.y, P.z) and E.MatchesConditions(t)
end
local function TestWorldRule(e, t)   -- instWorld, arrWorld and fallback rules
	return (t.fromInstance == nil or E.MatchesID(t.fromInstance, P.prevMapID))
	   and E.InBounds(t, P.x, P.y, P.z) and E.MatchesConditions(t)
end
local function TestArrEnter(e, t)
	-- Coordinates on an arrival rule only work as "eq" checks.
	return E.IsInFloorRect(e.key, t.toFloor or 1, P.y, P.x, 0)
	   and (not HasCoords(t) or DMV_IsAxisCrossing(t, P.x, P.y, P.z, P.x, P.y, P.z))
	   and E.InBounds(t, P.x, P.y, P.z) and E.MatchesConditions(t)
end
local function TestAnyArrival(e, t) return true end

-- World map fallback rules: toMap with no floor, entry or coordinate fields,
-- e.g. { toMap=40, subzone="Defias Hideout", zMin=43, zMax=46 }. Only used
-- off the entrance maps: where no map covers the player and the stock map
-- would show the continent, the world map shows the toMap zone instead.
-- Checked when the map is set to the current zone and on zone events.
function E.FindWorldFallbackMap()
	if DMV_EntranceKey then return nil end
	local instanceType, cachedMapID = DMV_GetInstanceCached()
	if InInstance(instanceType) then return nil end
	local posX, posY, posZ, posMap = DMV_UnitPosition("player")
	SetContext(E.CurrentAreaID())
	SetProbe(posX, posY, posZ, nil)
	local _, t = E.Find(posMap or cachedMapID, "fallback", posX, posY, true, TestWorldRule)
	return t and t.toMap
end

-- Sticky world map fallback: once a rule matched, its zone stays until the
-- subzone changes, even outside the rule's coordinates. Cleared when entering
-- an entrance, on loading screens and on teleports.
function DMV_GetWorldFallbackTarget()
	if DMV_EntranceKey then ClearFallback(); return nil end
	local _, sig = E.ZoneInfo()
	if W.fallbackMap and W.fallbackSig == sig then return W.fallbackMap end
	-- A fallback set by an arrival or instance exit rule: on login the zone
	-- texts fill in one by one, so keep it while its rule still matches.
	local rule = W.fallbackArrivalRule
	if W.fallbackMap and rule then
		local posX, posY, posZ = DMV_UnitPosition("player")
		local curArea = E.CurrentAreaID()
		-- A fromInstance rule with no coordinates would match anywhere: hold
		-- it only inside the area it was set in.
		local areaOK = true
		if rule.fromInstance and not HasCoords(rule)
		   and not (rule.xMin or rule.xMax or rule.yMin or rule.yMax or rule.zMin or rule.zMax) then
			if W.fallbackRuleArea == nil or W.fallbackRuleArea == 0 then
				W.fallbackRuleArea = curArea
			elseif curArea ~= nil and curArea ~= 0 and curArea ~= W.fallbackRuleArea then
				areaOK = false
			end
		end
		SetContext(curArea)
		if areaOK and E.InBounds(rule, posX, posY, posZ) and E.MatchesConditions(rule) then
			W.fallbackSig = sig
			return W.fallbackMap
		end
	end
	ClearFallback()
	local target = E.FindWorldFallbackMap()
	if target then W.fallbackMap, W.fallbackSig = target, sig end
	return target
end

-- Resolve an AreaTable zone ID (e.g. 51 = Searing Gorge) to SetMapZoom
-- continent and zone indices through the client's localized names.
E.zoomCache = {}
function E.ResolveWorldMapZoom(areaID)
	if type(areaID) ~= "number" then return nil end
	local cached = E.zoomCache[areaID]
	if cached == nil then
		cached = false
		local name = C_Map.GetAreaInfo(areaID)
		if not name or name == "" then
			local info = C_Map.GetMapInfo(areaID)
			name = info and info.name
		end
		if name and name ~= "" then
			-- Exact name first; a normalized match is the fallback.
			local norm, loose = E.Norm(name), nil
			local continents = { GetMapContinents() }
			for c = 1, table.getn(continents) do
				local cName = continents[c]
				if cName == name then cached = { c, 0, cName }; break end
				if not loose and E.Norm(cName) == norm then loose = { c, 0, cName } end
				local zones = { GetMapZones(c) }
				for z = 1, table.getn(zones) do
					if zones[z] == name then cached = { c, z, cName, zones[z] }; break end
					if not loose and E.Norm(zones[z]) == norm then loose = { c, z, cName, zones[z] } end
				end
				if cached then break end
			end
			cached = cached or loose or false
		end
		E.zoomCache[areaID] = cached
	end
	if not cached then return nil end
	return cached[1], cached[2], cached[3], cached[4]
end

-- Switch the world map to a zone by AreaTable ID, with both dropdowns.
function DMV_SetWorldMapByAreaID(areaID)
	local continent, zone, cName, zName = E.ResolveWorldMapZoom(areaID)
	if not continent then return false end
	if zone > 0 then SetMapZoom(continent, zone) else SetMapZoom(continent) end
	local continentDD = GetContinentDropdown()
	if continentDD and WorldMapContinentsDropDown_Initialize then
		UIDropDownMenu_Initialize(continentDD, WorldMapContinentsDropDown_Initialize)
		UIDropDownMenu_SetSelectedID(continentDD, continent)
		UIDropDownMenu_SetText(cName or "", continentDD)
	end
	local zoneDD = GetZoneDropdown()
	if zoneDD then
		UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)
		if zone > 0 then
			UIDropDownMenu_SetSelectedID(zoneDD, zone)
			UIDropDownMenu_SetText(zName or "", zoneDD)
		else
			zoneDD.selectedID = nil
			UIDropDownMenu_SetSelectedID(zoneDD, 0)
			UIDropDownMenu_SetText("", zoneDD)
		end
	end
	return true
end

do
	local parentByFolder, parentByFloor = {}, {}
	local function SetParent(entry, parentID, floor)
		if not entry then return end
		local folder = entry[1]
		if floor then
			local floors = parentByFloor[folder]
			if not floors then floors = {}; parentByFloor[folder] = floors end
			floors[floor] = parentID
		else
			parentByFolder[folder] = parentID
		end
	end
	for parentID, children in pairs(DMV_ParentMaps) do
		for _, child in ipairs(children) do
			local mapID, floor = child, nil
			if type(child) == "table" then mapID, floor = child[1], child[2] end
			SetParent(DMV_DungeonByMapID[mapID], parentID, floor)
			SetParent(DMV_EntranceByMapID[mapID], parentID, floor)
		end
	end

	function DMV_GoToParentMap()
		if DMV_PreviewMode or not DMV_Visible or not DMV_CurrentDungeon then return false end
		local floors = parentByFloor[DMV_CurrentDungeon]
		local parentID = (floors and floors[DMV_CurrentFloor]) or parentByFolder[DMV_CurrentDungeon]
		if not parentID then return false end
		DMV_PreviewMode = false
		DMV_HideFrames()
		DMV_CurrentDungeon = nil
		DMV_ClearBrowseState()
		if not DMV_SetWorldMapByAreaID(parentID) then DMV_ResetMapToCurrentZone() end
		return true
	end
end

-- Show the fallback zone, only while the open map shows a continent (the
-- client found no zone map for the player's position).
function E.ApplyWorldFallback()
	if not WorldMapFrame:IsVisible() then return false end
	if DMV_Visible or DMV_PreviewMode or DMV_InstanceBrowseMode then return false end
	if GetCurrentMapZone() ~= 0 then return false end
	local target = DMV_GetWorldFallbackTarget()
	return target ~= nil and DMV_SetWorldMapByAreaID(target)
end

function E.SetFallback(toMap, rule, sig)
	W.fallbackMap, W.fallbackSig, W.fallbackArrivalRule = toMap, sig, rule
	E.ApplyWorldFallback()
end

function E.TrackArea(areaID)
	if areaID == nil then return end
	if W.curAreaID ~= nil and W.curAreaID ~= areaID then W.prevAreaID = W.curAreaID end
	W.curAreaID = areaID
	if not DMV_DungeonEntrances[areaID] then W.lastExternalArea = areaID end
	if W.exitTargetMap and W.exitTargetArea ~= nil and areaID ~= W.exitTargetArea then
		W.exitTargetMap, W.exitTargetArea = nil, nil
	end
end

function E.SettleZoneRules(posX, posY)
	W.snapSettleUntil = GetTime() + E.ARRIVAL_BURST
	W.snapSettleX, W.snapSettleY = posX, posY
end

-- Enter (key, floor) or leave (key nil) an entrance map. A toMap exit passes
-- its zone as targetMapID; reason "exit_transition" blocks zone re-entry
-- until the area, subzone or indoor/outdoor exit condition changes.
function DMV_SetActiveEntrance(key, floor, reason, targetMapID, exitRule)
	local old = DMV_EntranceKey
	if key == old then
		if key ~= nil and floor ~= nil then
			local validFloor = E.ResolveValidFloor(key, floor)
			if validFloor ~= DMV_ActualFloor then
				DMV_ActualFloor = validFloor
				W.lastFloor[key] = validFloor
				DMV_ApplyRealFloorChange(validFloor)
			end
		end
		return
	end

	DMV_EntranceKey = key
	W.outOfRectSince = nil
	W.snapSettleUntil, W.snapSettleX, W.snapSettleY = nil, nil, nil

	if old then
		W.lastFloor[old] = nil
		local curArea = E.CurrentAreaID()
		if reason == "exit_transition" then
			local _, sig = E.ZoneInfo()
			local sup = { areaID = curArea, subzoneSig = sig }
			if exitRule and exitRule.indoors then sup.indoors = not not IsIndoors() end
			if exitRule and exitRule.outdoors then sup.outdoors = not not IsOutdoors() end
			W.suppressed[old] = sup
		end
		if not key and type(targetMapID) == "number" then
			W.exitTargetMap, W.exitTargetArea = targetMapID, curArea
			if not DMV_DungeonEntrances[targetMapID] then W.lastExternalArea = targetMapID end
		elseif not key then
			W.exitTargetMap, W.exitTargetArea = nil, nil
		end
		local oldEntry = DMV_EntranceByMapID[old]
		if oldEntry and DMV_CurrentDungeon == oldEntry[1] and not DMV_PreviewMode then
			local wasVisible = DMV_Visible
			DMV_HideFrames()
			DMV_CurrentDungeon = nil
			if wasVisible and not key and WorldMapFrame:IsVisible() then
				DMV_ClearBrowseState()
				if not (type(targetMapID) == "number" and DMV_SetWorldMapByAreaID(targetMapID)) then
					DMV_ResetMapToCurrentZone()
				end
			end
			if not key then DMV_ResetBrowseStateOnInstanceExit() end
		end
	end

	if key then
		local entry = DMV_EntranceByMapID[key]
		if not entry then DMV_EntranceKey = nil; return end
		local validFloor = E.ResolveValidFloor(key, floor)
		DMV_ActualFloor = validFloor
		W.lastFloor[key] = validFloor
		W.suppressed[key] = nil
		ClearFallback()
		W.exitTargetMap, W.exitTargetArea = nil, nil
		local px, py, pz, pm = DMV_UnitPosition("player")
		if py and px then
			local _, cachedMapID = DMV_GetInstanceCached()
			SavePrev(px, py, pz, pm or cachedMapID, GetTime())
		end
		if not DMV_PreviewMode then
			DMV_SetTextures(entry[1], validFloor)
			if WorldMapFrame:IsVisible() then DMV_ShowRealMap() end
		end
	elseif old then
		DMV_ActualFloor = 1
	end

	DMV_UpdateTransitionTickerState()
	DMV_FS.Refresh(false, 1)
end

-- Apply a floor change or exit rule while on an entrance map.
function E.ApplyInsideRule(t)
	if t.toMap ~= nil then
		DMV_SetActiveEntrance(nil, nil, "exit_transition", t.toMap, t)
	elseif t.toFloor and t.toFloor ~= DMV_ActualFloor then
		W.lastFloor[DMV_EntranceKey] = t.toFloor
		DMV_ActualFloor = t.toFloor
		DMV_ApplyRealFloorChange(t.toFloor)
	end
end

-- Does the open-world ticker need to run?
function DMV_EntranceShouldTick()
	local instanceType, mapID = DMV_GetInstanceCached()
	if InInstance(instanceType) then return false end
	if DMV_EntranceKey or W.summonUntil or W.arrivalBurstUntil then return true end
	return (mapID ~= nil and DMV_EntrancesByWorldMap[mapID] ~= nil) or table.getn(DMV_EntrancesAnyWorld) > 0
end

-- Leaving an instance: a fromInstance rule whose target floor rect holds the
-- After an instance exit, try rules whose target rect contains the landing,
-- then rules with toMap for exits outside the entrance artwork.
function E.TryFromInstance(prevMapID, curMapID, posY, posX, posZ)
	if not prevMapID or not posY or not posX then return false end
	local areaID = E.CurrentAreaID()
	SetContext(areaID)
	SetProbe(posX, posY, posZ, prevMapID)
	local e, t = E.Find(curMapID, "instEnter", posX, posY, false, TestInstEnter)
	if e then
		DMV_SetActiveEntrance(e.key, t.toFloor or 1, "from_instance")
		return true
	end
	if DMV_EntranceKey then return false end
	local _, sig = E.ZoneInfo()
	_, t = E.Find(curMapID, "instWorld", posX, posY, false, TestWorldRule)
	if not t then return false end
	W.fallbackRuleArea = areaID
	E.SetFallback(t.toMap, t, sig)
	return true
end

-- onArrival rules (login, summon, teleport): the entrance and floor to enter.
function E.FindArrivalMatch(curMapID, posY, posX, posZ)
	if not posY or not posX then return nil end
	SetContext(E.CurrentAreaID())
	SetProbe(posX, posY, posZ, nil)
	local e, t = E.Find(curMapID, "arrEnter", posX, posY, true, TestArrEnter)
	if e then return e.key, t.toFloor or 1 end
end

-- onArrival + toMap: arriving off the map where no zone map covers the
-- player; sets the sticky world map fallback.
function E.TryArrivalWorldMap(curMapID, posY, posX, posZ)
	if DMV_EntranceKey then return false end
	SetContext(E.CurrentAreaID())
	SetProbe(posX, posY, posZ, nil)
	local _, sig = E.ZoneInfo()
	local _, t = E.Find(curMapID, "arrWorld", posX, posY, true, TestWorldRule)
	if not t then return false end
	E.SetFallback(t.toMap, t, sig)
	return true
end

-- Enter the arrival match, or set the arrival world map fallback.
function E.TryArrival(curMapID, posY, posX, posZ)
	local key, floor = E.FindArrivalMatch(curMapID, posY, posX, posZ)
	if key then
		DMV_SetActiveEntrance(key, floor, "arrival")
		E.SettleZoneRules(posX, posY)
		return true
	end
	return E.TryArrivalWorldMap(curMapID, posY, posX, posZ)
end

-- Restore the logout snapshot if the player is still on that map.
function E.TryRestoreSnapshot(snapKey, snapFloor, curMapID, posY, posX)
	if not snapKey or not posY or not posX then return false end
	local e = DMV_DungeonEntrances[snapKey]
	if not e then return false end
	if e.worldMapID ~= nil and curMapID ~= nil and e.worldMapID ~= curMapID then return false end
	local floor = E.ResolveValidFloor(snapKey, snapFloor)
	if not E.IsInFloorRect(snapKey, floor, posY, posX, 15)
	   and not E.IsInAnyFloorRect(snapKey, posY, posX, 15) then
		return false
	end
	DMV_SetActiveEntrance(snapKey, floor, "snapshot")
	-- Zone data fills in late on login: ignore zone rules for a moment so the
	-- parent zone does not wrongly take the player off the restored map.
	E.SettleZoneRules(posX, posY)
	return true
end

-- Has an entrance around the position (or on the continent, when it is
-- unknown) any onArrival rule?
function E.AnyArrivalCandidate(curMapID, posX, posY)
	if curMapID == nil then
		for mapID in pairs(DMV_EntrancesByWorldMap) do
			if E.AnyArrivalCandidate(mapID, posX, posY) then return true end
		end
	end
	return (E.Find(curMapID, "arrEnter", posX, posY, true, TestAnyArrival)
	     or E.Find(curMapID, "arrWorld", posX, posY, true, TestAnyArrival)) ~= nil
end

-- Keep retrying arrival rules for a few seconds: on login and after a summon
-- the zone texts arrive after the position.
function E.ArmArrivalBurst(curMapID, posX, posY, posZ)
	if E.AnyArrivalCandidate(curMapID, posX, posY) then
		W.arrivalBurstUntil = GetTime() + E.ARRIVAL_BURST
		W.arrivalX, W.arrivalY, W.arrivalZ = posX, posY, posZ
	end
end

function E.ClearPendingArrival()
	W.arrivalBurstUntil, W.arrivalX, W.arrivalY, W.arrivalZ = nil, nil, nil, nil
	W.pendingFromInstance, W.pendingSnapKey, W.pendingSnapFloor = nil, nil, nil
	W.pendingZoneEntry = nil
end

-- Walking cancels the retries, so arrival rules never fire after walking in.
function E.CheckArrivalMovement(posX, posY, posZ)
	if not W.arrivalBurstUntil or not posX or not posY then return false end
	if W.arrivalX == nil then
		W.arrivalX, W.arrivalY, W.arrivalZ = posX, posY, posZ
		return false
	end
	local dx, dy = posX - W.arrivalX, posY - W.arrivalY
	if (dx * dx + dy * dy) > E.ARRIVAL_MOVE_SQ
	   or (not W.pendingFromInstance and not W.pendingSnapKey and (GetUnitSpeed("player") or 0) > 0) then
		E.ClearPendingArrival()
		return true
	end
	return false
end

local function TestEntryZone(e, t)
	return not W.suppressed[e.key]
	   and E.InBounds(t, P.x, P.y, P.z)
	   and E.MatchesFromMap(t, e.key, ctx.area, false)
	   and E.MatchesConditions(t)
end

function E.TryZoneEntry(curMapID, posY, posX, posZ)
	if not posY or not posX then return false end
	SetContext(E.CurrentAreaID())
	SetProbe(posX, posY, posZ, nil)
	local e, t = E.Find(curMapID, "entryZone", posX, posY, true, TestEntryZone)
	if not e then return false end
	DMV_SetActiveEntrance(e.key, t.toFloor or 1, "entry_transition")
	return true
end

-- One retry of the pending arrival checks (snapshot only from the ticker).
function E.RetryPendingArrival(curMapID, posY, posX, posZ, withSnapshot)
	local resolved = (withSnapshot and W.pendingSnapKey
		and E.TryRestoreSnapshot(W.pendingSnapKey, W.pendingSnapFloor, curMapID, posY, posX))
		or (W.pendingFromInstance and E.TryFromInstance(W.pendingFromInstance, curMapID, posY, posX, posZ))
		or E.TryArrival(curMapID, posY, posX, posZ)
		or (W.pendingZoneEntry and E.TryZoneEntry(curMapID, posY, posX, posZ))
	if resolved then E.ClearPendingArrival() end
	return resolved
end

function DMV_EntranceOnStartMoving()
	if W.arrivalBurstUntil and (W.arrivalX ~= nil or (not W.pendingFromInstance and not W.pendingSnapKey)) then
		E.ClearPendingArrival()
	end
end

-- Landing after a teleport, hearthstone or summon without a loading screen.
function E.HandleTeleportLanding(curMapID, posY, posX, posZ, summonActive)
	local activeKey = DMV_EntranceKey
	if activeKey then
		local e = DMV_DungeonEntrances[activeKey]
		local sameContinent = (not e) or (e.worldMapID == nil) or (curMapID == e.worldMapID)
		if not (sameContinent and E.IsInAnyFloorRect(activeKey, posY, posX, 0)) then
			DMV_SetActiveEntrance(nil, nil, "teleport_out")
		else
			local key, floor = E.FindArrivalMatch(curMapID, posY, posX, posZ)
			if key then
				DMV_SetActiveEntrance(key, floor, "arrival")
				E.SettleZoneRules(posX, posY)
			elseif e and e.hasArrival then
				DMV_SetActiveEntrance(nil, nil, "teleport_out")
			elseif summonActive then
				local newArea = E.CurrentAreaID()
				if W.summonAreaID ~= nil and newArea ~= nil and newArea ~= W.summonAreaID then
					DMV_SetActiveEntrance(nil, nil, "teleport_out")
				end
			end
			return
		end
	end
	if not E.TryArrival(curMapID, posY, posX, posZ) then E.ArmArrivalBurst(curMapID, posX, posY, posZ) end
end

local function TestEntryCoord(e, t)
	return DMV_IsAxisCrossing(t, P.px, P.py, P.pz, P.x, P.y, P.z)
	   and E.InBounds(t, P.x, P.y, P.z)
	   and E.MatchesFromMap(t, e.key, ctx.area, true)
	   and E.MatchesConditions(t)
end

-- Open-world tick, 10 times a second (DMV_TransitionTick).
function DMV_EntranceTick(elapsed)
	local instanceType, cachedMapID = DMV_GetInstanceCached()
	if InInstance(instanceType) then
		if DMV_EntranceKey then DMV_SetActiveEntrance(nil, nil, "instance") end
		return
	end

	if UnitOnTaxi("player") then
		if DMV_EntranceKey then DMV_SetActiveEntrance(nil, nil, "taxi") end
		SavePrev(nil, nil, nil, nil, nil)
		W.exitTargetMap, W.exitTargetArea = nil, nil
		E.ClearPendingArrival()
		return
	end

	local posX, posY, posZ, posMap = DMV_UnitPosition("player")
	if not posY or not posX then return end
	local curMapID = posMap or cachedMapID
	local now = GetTime()
	-- Standing still with nothing pending: no jump, crossing or area change
	-- can happen. Keep the time current so the next jump check measures
	-- from now.
	if not E.tickWhileIdle and posX == W.prevX and posY == W.prevY and posZ == W.prevZ and curMapID == W.prevMap
	   and not W.arrivalBurstUntil and not W.outOfRectSince then
		W.prevTime = now
		return
	end
	local tickAreaID = E.CurrentAreaID()
	E.TrackArea(tickAreaID)

	local summonActive = (W.summonUntil ~= nil and now <= W.summonUntil)
	if W.summonUntil and now > W.summonUntil then W.summonUntil, W.summonAreaID = nil, nil end

	-- 1. Teleport, hearthstone or summon (a jump with no loading screen).
	local jumped = false
	if W.prevX ~= nil then
		if W.prevMap ~= nil and curMapID ~= nil and curMapID ~= W.prevMap then
			jumped = true
		else
			local dx, dy = posX - W.prevX, posY - W.prevY
			local dz = (posZ and W.prevZ) and (posZ - W.prevZ) or 0
			local dt = (W.prevTime ~= nil and now > W.prevTime) and (now - W.prevTime)
				or ((type(elapsed) == "number" and elapsed > 0) and elapsed or 0.1)
			local thresh = math.max(E.MAX_WALK_SPEED * dt, summonActive and E.SUMMON_DIST or E.TELEPORT_DIST)
			local threshSq = thresh * thresh
			local horizSq = dx * dx + dy * dy
			-- A fall may drop far, but never moves far sideways.
			jumped = (horizSq + dz * dz) > threshSq and not (IsFalling() and horizSq <= threshSq)
		end
	end
	if jumped then
		SavePrev(posX, posY, posZ, curMapID, now)
		W.summonUntil, W.summonAreaID = nil, nil
		W.exitTargetMap, W.exitTargetArea = nil, nil
		ClearFallback()
		E.HandleTeleportLanding(curMapID, posY, posX, posZ, summonActive)
		return
	end

	-- 2. Pending arrival retries (position or zone data came in late).
	if W.arrivalBurstUntil then
		if now >= W.arrivalBurstUntil or DMV_EntranceKey or E.CheckArrivalMovement(posX, posY, posZ) then
			E.ClearPendingArrival()
		else
			E.RetryPendingArrival(curMapID, posY, posX, posZ, true)
		end
	end

	local prevX, prevY, prevZ = W.prevX, W.prevY, W.prevZ
	SetContext(tickAreaID)

	-- 3. On an entrance map: safety nets, then floor changes and exits.
	local key = DMV_EntranceKey
	if key then
		local e = DMV_DungeonEntrances[key]
		if not e or (e.worldMapID ~= nil and curMapID ~= nil and curMapID ~= e.worldMapID) then
			SavePrev(posX, posY, posZ, curMapID, now)
			DMV_SetActiveEntrance(nil, nil, "continent_change")
			return
		end
		-- Off every floor rect: far off at once, just off after a moment.
		local offRects = not E.IsInAnyFloorRect(key, posY, posX, E.OUT_OF_RECT_INSTANT)
		if not offRects and not E.IsInAnyFloorRect(key, posY, posX, 0) then
			W.outOfRectSince = W.outOfRectSince or now
			offRects = (now - W.outOfRectSince) >= E.OUT_OF_RECT_DELAY
		else
			W.outOfRectSince = nil
		end
		if offRects then
			SavePrev(posX, posY, posZ, curMapID, now)
			DMV_SetActiveEntrance(nil, nil, "out_of_rects")
			return
		end
		local rules = e.insideCoord
		if prevX ~= nil and rules then
			for i = 1, table.getn(rules) do
				local t = rules[i]
				if (not t.fromFloor or t.fromFloor == DMV_ActualFloor)
				   and DMV_IsAxisCrossing(t, prevX, prevY, prevZ, posX, posY, posZ)
				   and E.InBounds(t, posX, posY, posZ)
				   and E.MatchesConditions(t) then
					SavePrev(posX, posY, posZ, curMapID, now)
					E.ApplyInsideRule(t)
					return
				end
			end
		end
		SavePrev(posX, posY, posZ, curMapID, now)
		return
	end

	-- 4. Off the maps: coordinate entry rules of the entrances around the player.
	if prevX ~= nil then
		P.px, P.py, P.pz = prevX, prevY, prevZ
		SetProbe(posX, posY, posZ, nil)
		local e, t = E.Find(curMapID, "entryCoord", posX, posY, true, TestEntryCoord)
		if e then
			SavePrev(posX, posY, posZ, curMapID, now)
			DMV_SetActiveEntrance(e.key, t.toFloor or 1, "entry_transition")
			return
		end
	end
	SavePrev(posX, posY, posZ, curMapID, now)
end

-- Every loading screen: login, /reload, instances, hearthstone, portals, summons.
function DMV_EntranceOnEnterWorld(prevType, prevMapID, snap, isInitialLogin, isReloadingUi)
	SavePrev(nil, nil, nil, nil, nil)
	W.curAreaID, W.prevAreaID, W.lastExternalArea = nil, nil, nil
	W.exitTargetMap, W.exitTargetArea = nil, nil
	ClearFallback()
	W.outOfRectSince = nil
	W.summonUntil, W.summonAreaID = nil, nil
	W.suppressed = {}
	W.snapSettleUntil, W.snapSettleX, W.snapSettleY = nil, nil, nil
	E.ClearPendingArrival()
	E.TrackArea(E.CurrentAreaID())

	local hadEntrance = (DMV_EntranceKey ~= nil)
	DMV_EntranceKey = nil

	local instanceType, curMapID = DMV_GetInstanceCached()
	if InInstance(instanceType) or UnitOnTaxi("player") then
		if hadEntrance then DMV_FS.Refresh(false, 1) end
		return
	end

	local posX, posY, posZ, posMap = DMV_UnitPosition("player")
	curMapID = posMap or curMapID
	if posY and posX then SavePrev(posX, posY, posZ, curMapID, GetTime()) end

	local fromInst = (prevType == "party" or prevType == "raid") and prevMapID or nil
	local relog = isInitialLogin or isReloadingUi
	local snapKey = snap and snap.isEntrance and DMV_DungeonEntrances[snap.instanceMapID] and snap.instanceMapID or nil
	local snapFloor = snapKey and snap.floor or nil

	-- Logout snapshot first, then an instance exit, then arrival rules.
	local resolved = (relog and snapKey and E.TryRestoreSnapshot(snapKey, snapFloor, curMapID, posY, posX))
		or (fromInst and E.TryFromInstance(fromInst, curMapID, posY, posX, posZ))
		or E.TryArrival(curMapID, posY, posX, posZ)
		or E.TryZoneEntry(curMapID, posY, posX, posZ)

	-- Keep retrying while position or zone data may still be on its way.
	if not resolved and (not posY or not posX or fromInst or (relog and snapKey)
	                     or E.AnyArrivalCandidate(curMapID, posX, posY)
	                     or E.Find(curMapID, "entryZone", posX, posY, true, TestAnyArrival)) then
		W.arrivalBurstUntil = GetTime() + E.ARRIVAL_BURST
		W.arrivalX, W.arrivalY, W.arrivalZ = posX, posY, posZ
		W.pendingFromInstance = fromInst
		W.pendingZoneEntry = true
		if relog then W.pendingSnapKey, W.pendingSnapFloor = snapKey, snapFloor end
	end

	if hadEntrance and not DMV_EntranceKey then
		if WorldMapFrame:IsVisible() then
			DMV_ClearBrowseState()
			DMV_ResetMapToCurrentZone()
		end
		DMV_FS.Refresh(false, 1)
	end
end

-- ZONE_CHANGED, ZONE_CHANGED_INDOORS, ZONE_CHANGED_NEW_AREA, MINIMAP_UPDATE_ZOOM.
function DMV_EntranceOnZoneEvent()
	local instanceType, cachedMapID = DMV_GetInstanceCached()
	if InInstance(instanceType) then return end
	if UnitOnTaxi("player") then
		if DMV_EntranceKey then DMV_SetActiveEntrance(nil, nil, "taxi") end
		return
	end

	local posX, posY, posZ, posMap = DMV_UnitPosition("player")
	local curMapID = posMap or cachedMapID
	local areaID = E.CurrentAreaID()
	local _, subzoneSig = E.ZoneInfo()
	E.TrackArea(areaID)

	-- Re-entry is allowed once the location or indoor/outdoor exit condition changes.
	for k, sup in pairs(W.suppressed) do
		if (sup.areaID ~= nil and areaID ~= sup.areaID)
		   or (sup.subzoneSig ~= nil and subzoneSig ~= "" and subzoneSig ~= sup.subzoneSig)
		   or (sup.indoors ~= nil and (not not IsIndoors()) ~= sup.indoors)
		   or (sup.outdoors ~= nil and (not not IsOutdoors()) ~= sup.outdoors) then
			W.suppressed[k] = nil
		end
	end

	-- On an entrance map: safety nets, then zone rules.
	local key = DMV_EntranceKey
	if key then
		local e = DMV_DungeonEntrances[key]
		if not e or (e.worldMapID ~= nil and curMapID ~= nil and curMapID ~= e.worldMapID) then
			DMV_SetActiveEntrance(nil, nil, "continent_change")
			return
		end
		if posY and posX and not E.IsInAnyFloorRect(key, posY, posX, E.OUT_OF_RECT_INSTANT) then
			DMV_SetActiveEntrance(nil, nil, "out_of_rects")
			return
		end
		-- Let zone data settle after arriving or restoring a saved map.
		if W.snapSettleUntil then
			local moved = false
			if posX and posY and W.snapSettleX then
				local dx, dy = posX - W.snapSettleX, posY - W.snapSettleY
				moved = (dx * dx + dy * dy) > E.ARRIVAL_MOVE_SQ
			end
			if not moved and GetTime() < W.snapSettleUntil then return end
			W.snapSettleUntil, W.snapSettleX, W.snapSettleY = nil, nil, nil
		end
		local rules = e.insideZone
		if rules then
			SetContext(areaID)
			for i = 1, table.getn(rules) do
				local t = rules[i]
				if (not t.fromFloor or t.fromFloor == DMV_ActualFloor)
				   and E.InBounds(t, posX, posY, posZ)
				   and E.MatchesConditions(t) then
					E.ApplyInsideRule(t)
					return
				end
			end
		end
		return
	end

	-- Off the maps: pending arrival retries, then zone entry rules.
	if W.arrivalBurstUntil then
		if GetTime() >= W.arrivalBurstUntil then
			E.ClearPendingArrival()
		elseif posY and posX and not E.CheckArrivalMovement(posX, posY, posZ)
		   and E.RetryPendingArrival(curMapID, posY, posX, posZ, false) then
			return
		end
	end

	SetContext(areaID)
	SetProbe(posX, posY, posZ, nil)
	local e, t = E.Find(curMapID, "entryZone", posX, posY, true, TestEntryZone)
	if e then
		DMV_SetActiveEntrance(e.key, t.toFloor or 1, "entry_transition")
	else
		-- Still where no zone map covers the player: show the fallback zone.
		DMV_GetWorldFallbackTarget()
		E.ApplyWorldFallback()
	end
end

-- Summons (warlock, meeting stone) can move the player onto or off an
-- entrance map with or without a loading screen.
hooksecurefunc("ConfirmSummon", function()
	W.summonUntil = GetTime() + E.SUMMON_WINDOW
	W.summonAreaID = E.CurrentAreaID()
	DMV_UpdateTransitionTickerState()
end)

-- Hide the stock player, party, raid and corpse icons while an entrance map
-- is shown.
function DMV_EntranceSuppressStockMap()
	if W.stockSuppressed or not DMV_IsViewingEntrance() or not WorldMapFrame:IsVisible() then return end
	W.stockSuppressed = true
	for i = 1, table.getn(STOCK_MAP_FRAMES) do
		local name = STOCK_MAP_FRAMES[i]
		local f = getglobal(name)
		if f then
			W.savedStock[name] = { alpha = f:GetAlpha(), mouse = f:IsMouseEnabled() and true or false }
			f:SetAlpha(0)
			f:EnableMouse(false)
		end
	end
	if WorldMapFrameAreaFrame and WorldMapFrameAreaFrame:IsShown() then
		W.hidAreaFrame = true
		WorldMapFrameAreaFrame:Hide()
	end
end

function DMV_EntranceRestoreStockMap()
	if not W.stockSuppressed then return end
	W.stockSuppressed = false
	for name, saved in pairs(W.savedStock) do
		local f = getglobal(name)
		if f then
			f:SetAlpha(saved.alpha)
			f:EnableMouse(saved.mouse)
		end
		W.savedStock[name] = nil
	end
	if W.hidAreaFrame then
		W.hidAreaFrame = false
		WorldMapFrameAreaFrame:Show()
	end
end

-- Addons that call SetMapToCurrentZone() while the map is open must not
-- close the entrance map the player walks on.
local origSetMapToCurrentZone = SetMapToCurrentZone
SetMapToCurrentZone = function()
	if DMV_Visible and DMV_IsViewingEntrance() and WorldMapFrame:IsVisible() then
		W.inAutoZone = true
		local ok, err = pcall(origSetMapToCurrentZone)
		W.mapContinent = GetCurrentMapContinent()
		W.mapZone = GetCurrentMapZone()
		DMV_ApplyEntranceZoneText()
		W.inAutoZone = false
		if not ok then error(err) end
		return
	end
	origSetMapToCurrentZone()
	E.ApplyWorldFallback()
end
end -- Dungeon entrances

-- Cache warmup: MobInfo2 Enhanced style preload for all pin IDs in DungeonData.
-- NPCs/objects/quests: sliding window of concurrent RequestLoad* calls.
-- Each result event calls DMV_PreloadGeneric_Next to keep the window full.
-- Window size matches MobInfo2's MI2_CREATURE_WINDOW (32).
-- Items: one C_Item.GetItemNameByID per OnUpdate frame; on a cache miss it
-- starts the load itself and GET_ITEM_INFO_RECEIVED fires when it lands.
local DMV_PRELOAD_WINDOW  = 32
-- The server silently drops queries for quests it will not send (invalid
-- IDs, quests the character can never take), so no result event ever comes.
-- Requests still unanswered after this many seconds give up their slot.
local DMV_PRELOAD_TIMEOUT = 30

-- Every ID DungeonData references, built once from the static data.
local DMV_RefGeneric, DMV_RefItems, DMV_RefIDs = nil, nil, nil

local function DMV_BuildReferencedIDs()
	if DMV_RefIDs then return end
	DMV_RefGeneric, DMV_RefItems, DMV_RefIDs = {}, {}, {}
	local function addGeneric(idStr)
		if not DMV_RefIDs[idStr] then
			DMV_RefIDs[idStr] = true
			DMV_RefGeneric[table.getn(DMV_RefGeneric) + 1] = idStr
		end
	end
	local function addItem(digits)
		local id = tonumber(digits)
		if id and not DMV_RefIDs["i" .. id] then
			DMV_RefIDs["i" .. id] = true
			DMV_RefItems[table.getn(DMV_RefItems) + 1] = id
		end
	end
	if not DMV_Markers then return end
	for _, data in pairs(DMV_Markers) do
		for _, boss in ipairs(data) do
			-- name field: strip !, A , H  prefixes then check for ID prefix
			local name = boss[1]
			if name then
				name = string.gsub(name, "^!+", "")
				name = string.gsub(name, "^[AH] ", "")
				-- Scan all n/o/q/i tokens from the name field (there may be
				-- multiple, e.g. "n3864 / n3865").
				for p, d in string.gmatch(name, "([noq])(%d+)") do addGeneric(p .. d) end
				for d in string.gmatch(name, "i(%d+)") do addItem(d) end
			end
			-- comment field: scan for all n/o/q/i <id> tokens (same rule as
			-- DMV_ResolveCommentItems: a token right after "|" is not an ID)
			local comment = boss[7]
			if comment then
				for pipe, prefix, digits in string.gmatch(comment, "(|?)([noqi])(%d+)") do
					if pipe ~= "" then
						-- "|n" line break followed by a number
					elseif prefix == "i" then
						addItem(digits)
					else
						addGeneric(prefix .. digits)
					end
				end
			end
		end
	end
end

-- True for IDs DMV itself references or has asked for. Result events for
-- other addons' lookups are ignored: they are not cached and do not trigger
-- marker redraws.
local function DMV_IsTrackedID(idStr)
	DMV_BuildReferencedIDs()
	return DMV_RefIDs[idStr] or DMV_NameCache[idStr] == false
end

-- Generic (n/o/q) queue
local DMV_PreloadQueue	  = nil	 -- array of idStr e.g. "n11324"
local DMV_PreloadPending  = 0	 -- preload requests still waiting for a result
local DMV_PreloadInFlight = {}	 -- [idStr] = GetTime() of the request
local DMV_PreloadTimedOut = {}	 -- [idStr] = true: gave up this session
local DMV_PreloadBusy	  = false
local DMV_PreloadWatchdog = nil	 -- frame shown while requests are in flight

-- Called from the *_DATA_LOAD_RESULT handlers. Only results for requests the
-- preload itself issued free a window slot; results for lazy lookups or other
-- addons' requests must not.
local function DMV_PreloadGeneric_Done(idStr)
	if DMV_PreloadInFlight[idStr] then
		DMV_PreloadInFlight[idStr] = nil
		DMV_PreloadPending = DMV_PreloadPending - 1
		if DMV_PreloadPending <= 0 and DMV_PreloadWatchdog then DMV_PreloadWatchdog:Hide() end
	end
end

local DMV_PreloadGeneric_Next

local function DMV_StartPreloadWatchdog()
	if not DMV_PreloadWatchdog then
		local f = CreateFrame("Frame")
		f.elapsed = 0
		f:SetScript("OnUpdate", function(self, elapsed)
			f.elapsed = f.elapsed + elapsed
			if f.elapsed < 1 then return end
			f.elapsed = 0
			local now = GetTime()
			local expired = false
			for idStr, t in pairs(DMV_PreloadInFlight) do
				if now - t >= DMV_PRELOAD_TIMEOUT then
					DMV_PreloadTimedOut[idStr] = true
					DMV_PreloadGeneric_Done(idStr)
					expired = true
				end
			end
			if expired then DMV_PreloadGeneric_Next() end
			if DMV_PreloadPending <= 0 then f:Hide() end
		end)
		DMV_PreloadWatchdog = f
	end
	DMV_PreloadWatchdog:Show()
end

-- Issue one request and track it. Returns false if it was not accepted.
-- RequestLoadQuestByID returns nothing, so a quest request counts as accepted.
local function DMV_PreloadRequest(prefix, id, idStr)
	DMV_PreloadInFlight[idStr] = GetTime()	-- before the call: a cache hit fires the event synchronously
	DMV_PreloadPending = DMV_PreloadPending + 1
	local ok = true
	if prefix == "n" then
		ok = C_CreatureInfo.RequestLoadCreatureByID(id)
	elseif prefix == "o" then
		ok = C_GameObjectInfo.RequestLoadGameObjectByID(id)
	else
		C_QuestLog.RequestLoadQuestByID(id)
	end
	if not ok then
		DMV_PreloadGeneric_Done(idStr)	-- bad input or the engine's pending set is full
		return false
	end
	if DMV_PreloadInFlight[idStr] then DMV_StartPreloadWatchdog() end
	return true
end

DMV_PreloadGeneric_Next = function()
	-- A synchronous result event re-enters here; the running loop already
	-- re-checks the window on every pass, so the nested call can return.
	if DMV_PreloadBusy then return end
	DMV_PreloadBusy = true
	local queue = DMV_PreloadQueue
	while queue and DMV_PreloadPending < DMV_PRELOAD_WINDOW and table.getn(queue) > 0 do
		local n = table.getn(queue)
		local idStr = queue[n]
		queue[n] = nil
		local prefix = string.sub(idStr, 1, 1)
		local id	 = tonumber(string.sub(idStr, 2))
		-- Skip IDs already resolved, in flight or given up; otherwise peek the
		-- client cache before sending a request.
		if not DMV_NameCache[idStr] and not DMV_PreloadInFlight[idStr]
		   and not DMV_PreloadTimedOut[idStr] and id then
			if prefix == "n" then
				local info = C_CreatureInfo.GetCreatureInfoByID(id)
				if info and info.name then
					DMV_NameCache[idStr] = info.name
				elseif not DMV_PreloadRequest(prefix, id, idStr) then
					-- Not accepted: retry it last, after the next result event
					-- (or the next loading screen if nothing is in flight).
					table.insert(queue, 1, idStr)
					break
				end
			elseif prefix == "o" then
				local info = C_GameObjectInfo.GetGameObjectInfoByID(id)
				if info and info.name then
					DMV_NameCache[idStr] = info.name
				elseif not DMV_PreloadRequest(prefix, id, idStr) then
					table.insert(queue, 1, idStr)
					break
				end
			elseif prefix == "q" then
				local details = C_QuestLog.GetQuestDetails(id)
				if details and details.title then
					DMV_NameCache[idStr] = { details.title, details.level or 0 }
				else
					DMV_PreloadRequest(prefix, id, idStr)
				end
			end
		end
	end
	if queue and table.getn(queue) == 0 and DMV_PreloadQueue == queue then
		DMV_PreloadQueue = nil
	end
	DMV_PreloadBusy = false
end

-- Item queue
local DMV_ItemPreloadQueue = nil  -- array of raw item IDs (numbers)
local DMV_ItemPreloadIdx   = 1
local DMV_ItemPreloadFrame = nil  -- one reusable driver frame

local function DMV_ItemPreload_OnUpdate()
	local queue = DMV_ItemPreloadQueue
	if not queue or DMV_ItemPreloadIdx > table.getn(queue) then
		DMV_ItemPreloadFrame:SetScript("OnUpdate", nil)
		DMV_ItemPreloadQueue = nil
		return
	end
	local itemID = queue[DMV_ItemPreloadIdx]
	DMV_ItemPreloadIdx = DMV_ItemPreloadIdx + 1
	local idStr = "i" .. itemID
	if not DMV_NameCache[idStr] then
		-- A cache miss starts the load; GET_ITEM_INFO_RECEIVED caches the name.
		local iname = C_Item.GetItemNameByID(itemID)
		if iname then
			DMV_NameCache[idStr] = { iname, C_Item.GetItemQualityByID(itemID) or 1 }
		end
	end
end

local function DMV_PreloadItems_Start()
	if not DMV_ItemPreloadQueue or table.getn(DMV_ItemPreloadQueue) == 0 then return end
	DMV_ItemPreloadIdx = 1
	if not DMV_ItemPreloadFrame then
		DMV_ItemPreloadFrame = CreateFrame("Frame")
	end
	DMV_ItemPreloadFrame:SetScript("OnUpdate", DMV_ItemPreload_OnUpdate)
end

-- Kick off both queues for every referenced ID that is not resolved yet.
local function DMV_WarmupCache()
	DMV_BuildReferencedIDs()

	-- This runs on every loading screen. A queue that is still draining is
	-- kept (and resumed if a rejected request left nothing in flight), and
	-- IDs that are already resolved are not queued again.
	if DMV_PreloadQueue then
		if DMV_PreloadPending == 0 then DMV_PreloadGeneric_Next() end
	else
		local pending = {}
		for i = 1, table.getn(DMV_RefGeneric) do
			local idStr = DMV_RefGeneric[i]
			if not DMV_NameCache[idStr] and not DMV_PreloadTimedOut[idStr] then
				pending[table.getn(pending) + 1] = idStr
			end
		end
		if table.getn(pending) > 0 then
			DMV_PreloadQueue = pending
			DMV_PreloadGeneric_Next()
		end
	end

	if not DMV_ItemPreloadQueue then
		local pending = {}
		for i = 1, table.getn(DMV_RefItems) do
			if not DMV_NameCache["i" .. DMV_RefItems[i]] then pending[table.getn(pending) + 1] = DMV_RefItems[i] end
		end
		if table.getn(pending) > 0 then
			DMV_ItemPreloadQueue = pending
			DMV_PreloadItems_Start()
		end
	end
end

-- Marker redraw after name lookups resolve. Lookups can complete dozens of
-- times per frame during warmup, so redraws are merged into one per frame.
-- An open marker tooltip is rebuilt too, so names in its comment appear.
local DMV_PinRefreshFrame = CreateFrame("Frame")
DMV_PinRefreshFrame:Hide()
DMV_PinRefreshFrame:SetScript("OnUpdate", function()
	DMV_PinRefreshFrame:Hide()
	if DMV_Visible and DMV_CurrentDungeon then
		DMV_SafeCall(DMV_ShowBossPins)
		DMV_RefreshPinTooltip()
	end
end)

local function DMV_QueuePinRefresh()
	if DMV_Visible and DMV_CurrentDungeon then DMV_PinRefreshFrame:Show() end
end

-- Result of a creature/object/quest lookup.
local function DMV_OnGenericResult(idStr, name)
	if not DMV_IsTrackedID(idStr) then return end
	DMV_NameCache[idStr] = name or idStr	-- failed lookups keep the raw token
	DMV_PreloadTimedOut[idStr] = nil
	DMV_PreloadGeneric_Done(idStr)
	DMV_QueuePinRefresh()
end

-- Main event frame
local EventFrame = CreateFrame("Frame", "DMV_EventFrame", UIParent)

EventFrame:RegisterEvent("ADDON_LOADED")
EventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
EventFrame:RegisterEvent("PLAYER_LOGOUT")
EventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
EventFrame:RegisterEvent("ZONE_CHANGED")
EventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
EventFrame:RegisterEvent("MINIMAP_UPDATE_ZOOM")
EventFrame:RegisterEvent("WORLD_MAP_UPDATE")
EventFrame:RegisterEvent("CREATURE_DATA_LOAD_RESULT")
EventFrame:RegisterEvent("GAMEOBJECT_DATA_LOAD_RESULT")
EventFrame:RegisterEvent("QUEST_DATA_LOAD_RESULT")
EventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
if C_EventUtils.IsEventValid("PLAYER_STARTED_MOVING") then
	EventFrame:RegisterEvent("PLAYER_STARTED_MOVING")
end

EventFrame:SetScript("OnEvent", function(self, event, arg1, arg2)
	if event == "ADDON_LOADED" and arg1 == "DungeonMapsVanilla" then
		if not DMV_Settings then DMV_Settings = {} end
		if DMV_Settings.bossPins	== nil then DMV_Settings.bossPins	 = true end
		if DMV_Settings.bossPinAlt	== nil then DMV_Settings.bossPinAlt  = true end
		if DMV_Settings.bossPinLoot == nil then DMV_Settings.bossPinLoot = true end
		if DMV_Settings.bossPinObject == nil then DMV_Settings.bossPinObject = true end
		if DMV_Settings.bossFaction == nil then DMV_Settings.bossFaction = "all" end
		if DMV_Settings.overlayScale == nil then DMV_Settings.overlayScale = 1.0 end
		if DMV_Settings.showPartyBlips == nil then DMV_Settings.showPartyBlips = true end
		if DMV_Settings.showRaidBlips  == nil then DMV_Settings.showRaidBlips  = true end
		if DMV_Settings.partyBlipSize  == nil then DMV_Settings.partyBlipSize  = DMV_BLIP_SIZE end
		if DMV_Settings.raidBlipSize   == nil then DMV_Settings.raidBlipSize   = DMV_BLIP_SIZE end
		if DMV_Settings.showRaidGroupNumbers == nil then DMV_Settings.showRaidGroupNumbers = false end
		-- No longer used (the live floor and the logout snapshot cover it).
		DMV_Settings.activeTransition = nil
		if not DMV_GlobalSettings then DMV_GlobalSettings = {} end
		if DMV_GlobalSettings.bossPinOverrides == nil then DMV_GlobalSettings.bossPinOverrides = {} end
		-- ADDON_LOADED is the reliable point at which the addon's code and
		-- saved variables are ready. PLAYER_ENTERING_WORLD remains a retry.
		DMV_CreateInterfaceOptionsPanel()
	elseif event == "PLAYER_ENTERING_WORLD" then
		DMV_CreateInterfaceOptionsPanel()
		-- Reset faction cache so it re-queries once the player is in world.
		DMV_PlayerFaction = nil
		-- Restore floor snapshot saved at logout/reload so DMV_OnEnterWorld
		-- picks up the correct floor via DMV_LastKnownFloor.
		-- The instance left behind this loading screen (entrance arrival floor).
		local prevType, prevMapID = nil, nil
		if DMV_InstCacheValid then prevType, prevMapID = DMV_InstCacheType, DMV_InstCacheMapID end
		DMV_RefreshInstanceCache()
		local snap = DMV_Settings and DMV_Settings.logoutSnapshot
		if snap and not snap.isEntrance and snap.instanceMapID and snap.floor then
			DMV_LastKnownFloor[snap.instanceMapID] = snap.floor
		end
		DMV_OnEnterWorld()
		-- Dungeon entrance check (login, reload, any loading screen).
		DMV_EntranceOnEnterWorld(prevType, prevMapID, snap, arg1, arg2)
		-- Clear the snapshot after consuming it so a fresh login to a
		-- different dungeon is not affected by stale data.
		if DMV_Settings then DMV_Settings.logoutSnapshot = nil end
		-- Update instance-floor and open-world entrance watching.
		DMV_UpdateTransitionTickerState()
		-- Warm up the name cache so all pin names and item comment tokens
		-- are resolved before the player can open the map.
		DMV_WarmupCache()
	elseif event == "PLAYER_LOGOUT" then
		-- Stop the ticker when logging out.
		DMV_StopTransitionTicker()
		if not DMV_Settings then DMV_Settings = {} end
		-- Instances and dungeon entrances alike.
		local instanceMapID, mapKind = DMV_GetRealMapID()
		if instanceMapID then
			DMV_Settings.logoutSnapshot = {
				instanceMapID = instanceMapID,
				floor		  = DMV_ActualFloor,
				isEntrance	  = (mapKind == "entrance") or nil,
			}
		else
			DMV_Settings.logoutSnapshot = nil
		end
	elseif event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED" or event == "MINIMAP_UPDATE_ZOOM" then
		-- Entering or leaving a dungeon entrance area first, then its floors.
		DMV_EntranceOnZoneEvent(event)
		DMV_OnZoneChanged()
	elseif event == "ZONE_CHANGED_NEW_AREA" then
		DMV_EntranceOnZoneEvent(event)
	elseif event == "PLAYER_STARTED_MOVING" then
		DMV_EntranceOnStartMoving()
	elseif event == "WORLD_MAP_UPDATE" then
		-- Maintain spoofed continent dropdown text during browse mode
		if DMV_InstanceBrowseMode then
			DMV_ApplyBrowseModeText(GetContinentDropdown())
		end

		-- If the player manually navigated the world map (continent/zone/zoom)
		-- while the dungeon overlay is visible, hide the overlay so the selected
		-- map shows through. DMV_OnMapShow will restore it when the map is
		-- reopened or when the player navigates back to the dungeon.
		-- Inside an instance (continent -1) it only stays if no zone index is
		-- set. GetCurrentMapZone() returns 0 for "no zone", and 0 is true in Lua.
		if DMV_Visible then
			if DMV_IsViewingEntrance() then
				-- Entrance map sits over the real continent/zone. Navigating to
				-- another continent or zone hides the entrance overlay immediately.
				if not DMV_EntWatch.inAutoZone
				   and (GetCurrentMapContinent() ~= DMV_EntWatch.mapContinent
						or (GetCurrentMapZone() or 0) ~= (DMV_EntWatch.mapZone or 0)) then
					DMV_HideFrames()
					DMV_ClearBrowseState()
					DMV_ResetZoneDropdowns()
				else
					-- Still on the entrance's own zone: keep the entrance name
					-- as the zone label even if a late update reset it.
					DMV_QueueEntranceZoneText()
				end
			elseif GetCurrentMapContinent() ~= -1 or (GetCurrentMapZone() or 0) > 0 then
				local wasPreview = DMV_PreviewMode
				DMV_HideFrames()
				-- The map followed the player to a new zone: end browsing there too.
				if wasPreview then
					local instanceType = DMV_GetInstanceCached()
					if instanceType ~= "party" and instanceType ~= "raid" then
						DMV_ClearBrowseState()
						DMV_ResetZoneDropdowns()
					end
				end
			end
		end
	elseif event == "CREATURE_DATA_LOAD_RESULT" then
		-- arg1 = creatureID, arg2 = success (1 or nil)
		if arg1 then
			local info = arg2 and C_CreatureInfo.GetCreatureInfoByID(arg1)
			DMV_OnGenericResult("n" .. arg1, info and info.name)
		end
		DMV_PreloadGeneric_Next()
	elseif event == "GAMEOBJECT_DATA_LOAD_RESULT" then
		-- arg1 = gameObjectID, arg2 = success (1 or nil)
		if arg1 then
			local info = arg2 and C_GameObjectInfo.GetGameObjectInfoByID(arg1)
			DMV_OnGenericResult("o" .. arg1, info and info.name)
		end
		DMV_PreloadGeneric_Next()
	elseif event == "QUEST_DATA_LOAD_RESULT" then
		-- arg1 = questID, arg2 = success (1 or nil)
		if arg1 then
			local idStr = "q" .. arg1
			local details = arg2 and C_QuestLog.GetQuestDetails(arg1)
			if details and details.title then
				DMV_OnGenericResult(idStr, { details.title, details.level or 0 })
			else
				DMV_OnGenericResult(idStr, nil)
			end
		end
		DMV_PreloadGeneric_Next()
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		-- arg1 = itemID, arg2 = success (1 or nil)
		if arg1 and arg2 then
			local idStr = "i" .. arg1
			if DMV_IsTrackedID(idStr) then
				local iname = C_Item.GetItemNameByID(arg1)
				if iname then
					DMV_NameCache[idStr] = { iname, C_Item.GetItemQualityByID(arg1) or 1 }
					-- Redraws the markers and an open marker tooltip.
					DMV_QueuePinRefresh()
				end
			end
		end
	end
end)

-- Hook WorldMapFrame: show overlay when map opens in a dungeon.
-- Also restores actual floor if the player was browsing.
local function DMV_OnMapShow()
	if not DMV_Initialized then DMV_CreateFrames() end

	-- A supported instance, or a dungeon entrance area the player is in.
	local instanceMapID, mapKind = DMV_GetRealMapID()

	if instanceMapID and mapKind == "entrance" then
		local entry = DMV_EntranceByMapID and DMV_EntranceByMapID[instanceMapID]
		if entry then
			DMV_PreviewMode = false
			DMV_ClearBrowseState()
			DMV_CurrentDungeon = entry[1]
			DMV_EntWatch.mapContinent = GetCurrentMapContinent()
			DMV_EntWatch.mapZone = GetCurrentMapZone()
			DMV_SetTextures(DMV_CurrentDungeon, DMV_ActualFloor or 1)
			DMV_ShowFrames()
			-- Select the active entrance or micro dungeon.
			DMV_ApplyEntranceZoneText()
		end
		return
	end

	-- Auto-detect and populate dropdowns when physically inside an instance
	if instanceMapID then
		local entry = DMV_DungeonByMapID[instanceMapID]
		if entry then
			DMV_CurrentDungeon = entry[1]
			DMV_InstanceBrowseMode = entry[3] and "raid" or "dungeon"

			-- Find current instance ID in the sorted list
			local list = DMV_BuildInstanceList(DMV_InstanceBrowseMode)
			for i, item in ipairs(list) do
				if item.mapID == instanceMapID then
					DMV_InstanceZoneID = i
					break
				end
			end
		end
	end

	if DMV_CurrentDungeon then
		DMV_SetTextures(DMV_CurrentDungeon, DMV_ActualFloor or DMV_CurrentFloor)
		DMV_ShowFrames()

		-- Force update dropdown labels for active instance
		DMV_ApplyBrowseModeText(GetContinentDropdown())

		if DMV_InstanceZoneID then
			DMV_ApplyInstanceZoneText(GetZoneDropdown(), DMV_BuildInstanceList(DMV_InstanceBrowseMode))
		end
	elseif DMV_EntWatch and DMV_EntWatch.exitTargetMap then
		-- Left an entrance via toMap=<areaID> while the map was closed; if the
		-- client still reports the exit bleed area, open that target zone map
		-- instead of letting SetMapToCurrentZone() fall back to the continent.
		local curArea = C_Map.GetBestMapForUnit("player")
		if curArea == DMV_EntWatch.exitTargetArea then
			DMV_SetWorldMapByAreaID(DMV_EntWatch.exitTargetMap)
		else
			DMV_EntWatch.exitTargetMap = nil
			DMV_EntWatch.exitTargetArea = nil
		end
	elseif not DMV_EntranceKey and DMV_GetWorldFallbackTarget
	   and (not GetCurrentMapZone or GetCurrentMapZone() == 0) then
		-- Standing where no map covers (e.g. a map-less dungeon area): show
		-- the zone from a world map fallback rule instead of the continent.
		local target = DMV_GetWorldFallbackTarget()
		if target then DMV_SetWorldMapByAreaID(target) end
	end
end

local function DMV_OnMapHide()
	DMV_Visible = false
	DMV_ResetPinsOnMapHide()
	DMV_UpdateCoordsVisibility()
	if DMV_HideAreaList then DMV_HideAreaList() end
	if DMV_HideMarkerList then DMV_HideMarkerList() end
	if DMV_ClickFrame then DMV_ClickFrame:Hide() end
	DMV_StopArrowUpdates()

	if DMV_PreviewMode then
		DMV_HideFrames()
		SetMapToCurrentZone()
	end
	DMV_EntranceRestoreStockMap()
	DMV_EntWatch.mapContinent = nil
	DMV_EntWatch.mapZone = nil

	-- Only clear browse mode if NOT physically inside a dungeon or raid
	-- (dungeon entrances are outside: their state is rebuilt on every open)
	local instanceType = DMV_GetInstanceCached()
	if instanceType ~= "party" and instanceType ~= "raid" then
		DMV_ClearBrowseState()

		local zoneDD = GetZoneDropdown()
		if zoneDD then
			UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)
		end
	end
end

-- Show the player's own map in the open world map (an entrance area was
-- entered while the map is open).
function DMV_ShowRealMap()
	DMV_OnMapShow()
end

-- Each map open and close is handled exactly once, whichever path sees it.
local DMV_MapOpen = false

local function DMV_MapShown()
	if DMV_MapOpen then return end
	DMV_MapOpen = true
	DMV_OnMapShow()
end

local function DMV_MapHidden()
	if not DMV_MapOpen then return end
	DMV_MapOpen = false
	DMV_OnMapHide()
end

-- Runs after WorldMapFrame's own OnShow/OnHide (so after the stock code has
-- set the map to the current zone). Installed postcall bindings survive
-- SetScript replacements (e.g. Magnify). If either binding is unavailable,
-- a poll frame catches opens AND closes that the plain hooks miss.
local DMV_MapShowPostcall = DMV_HookScriptPost(WorldMapFrame, "OnShow", DMV_MapShown)
local DMV_MapHidePostcall = DMV_HookScriptPost(WorldMapFrame, "OnHide", DMV_MapHidden)

if not DMV_MapShowPostcall or not DMV_MapHidePostcall then
	local DMV_MapPollFrame = CreateFrame("Frame", "DMV_MapPollFrame")
	DMV_MapPollFrame:SetScript("OnUpdate", function()
		if WorldMapFrame:IsVisible() then DMV_MapShown() else DMV_MapHidden() end
	end)
end

-- Map browser in continent/zone dropdowns; sorted lists are cached.
local DMV_InstanceLists = {}

function DMV_BuildInstanceList(mode)
	if type(mode) ~= "string" then mode = mode and "raid" or "dungeon" end
	local list = DMV_InstanceLists[mode]
	if list then return list end
	local entries
	if mode == "entrance" then
		entries = DMV_EntranceByMapID
	elseif mode == "microdungeon" then
		entries = DMV_MicrodungeonByMapID
	else
		entries = DMV_DungeonByMapID
	end
	list = {}
	for mapID, entry in pairs(entries) do
		local include
		if mode == "entrance" then
			include = not DMV_MicrodungeonByMapID[mapID]
		elseif mode == "microdungeon" then
			include = entry[1] ~= "GMIsland" and entry[1] ~= "DeeprunTram"
		else
			include = (mode == "raid") == (entry[3] and true or false)
		end
		if include then
			list[#list + 1] = { mapID = mapID, name = entry[2], folder = entry[1] }
		end
	end
	table.sort(list, function(a, b)
		if a.name == b.name then return a.mapID < b.mapID end
		return a.name < b.name
	end)
	DMV_InstanceLists[mode] = list
	return list
end

local _origContinentsInit = WorldMapContinentsDropDown_Initialize
WorldMapContinentsDropDown_Initialize = function()
	local currentContinent = GetCurrentMapContinent()
	local continents = { GetMapContinents() }
	local numContinents = #continents

	-- If the user is currently looking at a real physical continent and has NOT selected an instance yet,
	-- clear the uncommitted browse mode so the zone dropdown resets properly.
	if currentContinent and currentContinent > 0 and currentContinent <= numContinents and not DMV_InstanceZoneID then
		DMV_ClearBrowseState()
	end

	_origContinentsInit()
	
	local continentDD = GetContinentDropdown()
	local function AddCategory(mode, label, categoryID)
		local info = {}
		info.text = label
		info.func = function()
			DMV_InstanceBrowseMode = mode
			DMV_InstanceZoneID = nil

			local zoneDD = GetZoneDropdown()
			if zoneDD then
				zoneDD.selectedID = nil
				UIDropDownMenu_SetSelectedID(zoneDD, nil)
				UIDropDownMenu_SetText("", zoneDD)
				UIDropDownMenu_Initialize(zoneDD, WorldMapZoneDropDown_Initialize)
			end

			UIDropDownMenu_SetSelectedID(continentDD, categoryID)
			UIDropDownMenu_SetText(label, continentDD)
		end
		info.checked = (DMV_InstanceBrowseMode == mode)
		UIDropDownMenu_AddButton(info)
	end
	local categoryID = numContinents
	for _, category in ipairs(DMV_BrowseCategories) do
		if DMV_IsBrowseCategoryEnabled(category) then
			categoryID = categoryID + 1
			AddCategory(category.mode, L[category.label], categoryID)
		end
	end
	if DMV_InstanceBrowseMode then
		UIDropDownMenu_SetSelectedID(continentDD, DMV_GetBrowseCategoryID(DMV_InstanceBrowseMode))
		DMV_ApplyBrowseModeText(continentDD)
	end
end

-- Hook zone dropdown to show instance names when a category is selected and manage checkmarks
local _origZoneInit = WorldMapZoneDropDown_Initialize
WorldMapZoneDropDown_Initialize = function()
	if not DMV_InstanceBrowseMode then
		local continent = GetCurrentMapContinent()
		if DMV_Visible and DMV_IsViewingEntrance() and (not continent or continent <= 0) then
			local entry = DMV_EntranceByMapID[DMV_EntranceKey]
			continent = entry[3] == 1 and 1 or 2
			for i, name in ipairs({ GetMapZones(continent) }) do
				local zone = i
				UIDropDownMenu_AddButton({
					text = name,
					func = function()
						DMV_ClearBrowseState()
						DMV_HideFrames()
						SetMapZoom(continent, zone)
					end,
				})
			end
		else
			_origZoneInit()
		end
		DMV_ApplyActiveEntranceZoneText(GetZoneDropdown())
		return
	end

	local zoneDD = GetZoneDropdown()
	local list = DMV_BuildInstanceList(DMV_InstanceBrowseMode)

	-- If no instance has been selected yet, clear selectedID so UIDropDownMenu doesn't check item 1
	if not DMV_InstanceZoneID then
		zoneDD.selectedID = nil
	end

	for i, entry in ipairs(list) do
		local folder = entry.folder
		local entryID = i
		local info = {}
		info.text = entry.name

		-- Check only the explicitly selected instance.
		info.checked = (DMV_InstanceZoneID ~= nil and DMV_InstanceZoneID == entryID)

		info.func = function()
			if not folder then return end
			DMV_InstanceZoneID = entryID
			UIDropDownMenu_SetSelectedID(zoneDD, entryID)

			DMV_HideFrames()
			DMV_PreviewMode = true

			-- Switch to opposite continent so vanilla player arrow stays hidden
			local currentContinent = GetCurrentMapContinent()
			if currentContinent == 1 then
				SetMapZoom(2)
			else
				SetMapZoom(1)
			end

			-- Restore Continent and Zone dropdown texts right after SetMapZoom resets them
			DMV_ApplyBrowseModeText(GetContinentDropdown())

			UIDropDownMenu_SetSelectedID(zoneDD, entryID)
			UIDropDownMenu_SetText(entry.name, zoneDD)

			DMV_SetTextures(folder, 1)
			if WorldMapFrame:IsVisible() then
				DMV_ShowFrames()
			end
		end
		UIDropDownMenu_AddButton(info)
	end

	-- Populate label text if an instance is active
	DMV_ApplyInstanceZoneText(zoneDD, list)
end

-- Clicking a real continent or zone clears browse mode and hides any active
-- entrance overlay (even if the user picks the same zone underneath it).
local _origContinentClick = WorldMapContinentButton_OnClick
WorldMapContinentButton_OnClick = function(...)
	DMV_ClearBrowseState()
	if DMV_Visible and DMV_IsViewingEntrance() then DMV_HideFrames() end
	return _origContinentClick(...)
end

if WorldMapZoneButton_OnClick then
	local _origZoneClick = WorldMapZoneButton_OnClick
	WorldMapZoneButton_OnClick = function(...)
		if DMV_Visible and DMV_IsViewingEntrance() then
			DMV_ClearBrowseState()
			DMV_HideFrames()
		end
		return _origZoneClick(...)
	end
end

-- Slash command: /dmv
DMV_CommandHint = L["Hint"]

DMV_CommandList = {
	{ cmd = "/dmv debug",		desc = L["Debug"] },
	{ cmd = "/dmv arrow",		desc = L["Arrow"] },
	{ cmd = "/dmv calib",		desc = L["Calib"] },
	{ cmd = "/dmv calib reset", desc = L["Calib Reset1"] },
}

-- Native ClassicAPI settings. Proxy settings keep DMV's existing saved
-- variables and live-update behavior while using the same searchable,
-- scrollable controls and Defaults button as ClassicAPI's own pages.
local DMV_OptionsPanelCreated = false
function DMV_CreateInterfaceOptionsPanel()
	if DMV_OptionsPanelCreated then return end
	if not Settings or not SettingsPanel
		or not Settings.RegisterVerticalLayoutCategory
		or not Settings.RegisterAddOnCategory
		or not Settings.RegisterProxySetting then return end

	local category, layout = Settings.RegisterVerticalLayoutCategory("DungeonMapsVanilla")
	Settings.RegisterAddOnCategory(category)

	local function EnsureSettings()
		if not DMV_Settings then DMV_Settings = {} end
		return DMV_Settings
	end

	local function GetBoolean(key, defaultValue)
		local value = DMV_Settings and DMV_Settings[key]
		if value == nil then return defaultValue end
		return value and true or false
	end

	local function AddHeader(text)
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
	end

	local function AddTextRow(text, height, wrap)
		-- Reuse ClassicAPI's generic label template; no addon XML is needed.
		local initializer = Settings.CreateElementInitializer("SettingsAddOnDisabledLabelTemplate", {
			name = text,
			height = height,
			wrap = wrap,
		})
		initializer:AddSearchTags(text)
		initializer.GetExtent = function(self)
			return self:GetData().height
		end
		initializer.InitFrame = function(self, frame)
			local data = self:GetData()
			local fontString = frame.Text
			fontString:ClearAllPoints()
			fontString:SetPoint("TOPLEFT", 37, 0)
			fontString:SetFontObject("GameFontHighlightSmall")
			fontString:SetWordWrap(data.wrap and true or false)
			fontString:SetText(self:GetName())
			if not data.wrap then
				frame:SetScript("OnSizeChanged", nil)
				frame:SetHeight(data.height or 22)
				return
			end

			-- ScrollBox initializes this row before assigning its final width.
			-- Set the FontString's width after layout, or it remains one long line.
			local updating = false
			local function UpdateWrappedText()
				if updating then return end
				local width = frame:GetWidth()
				if not width or width <= 0 then return end
				updating = true
				fontString:SetWidth(math.max(1, width - 47))
				fontString:SetText(self:GetName())
				data.height = math.max(height or 20, math.ceil(fontString:GetStringHeight()))
				if math.abs(frame:GetHeight() - data.height) > 0.5 then
					frame:SetHeight(data.height)
				end
				updating = false
			end
			frame:SetScript("OnSizeChanged", UpdateWrappedText)
			UpdateWrappedText()
			frame:SetHeight(data.height or 48)
		end
		layout:AddInitializer(initializer)
	end

	local function AddCheckbox(key, defaultValue, name, onValueChanged)
		local function GetValue()
			return GetBoolean(key, defaultValue)
		end
		local function SetValue(value)
			EnsureSettings()[key] = value and true or false
			if onValueChanged then onValueChanged() end
		end
		local setting = Settings.RegisterProxySetting(category,
			"DMV_OPTIONS_" .. string.upper(key), Settings.VarType.Boolean,
			name, defaultValue, GetValue, SetValue)
		local initializer = Settings.CreateCheckbox(category, setting)
		local defaultInitFrame = initializer.InitFrame
		initializer.InitFrame = function(self, frame)
			defaultInitFrame(self, frame)
			-- ClassicAPI reserves only the area left of CENTER - 85 for labels.
			-- Use the empty space on the right instead of truncating DMV's names.
			frame.Checkbox:ClearAllPoints()
			frame.Checkbox:SetPoint("LEFT", frame, "CENTER", 20, 0)
			frame.Text:ClearAllPoints()
			frame.Text:SetPoint("LEFT", frame, "LEFT", frame:GetIndent() + 37, 0)
			frame.Text:SetPoint("RIGHT", frame.Checkbox, "LEFT", -10, 0)
		end
		return initializer
	end

	local function AddBrowseCheckboxRow(first, second)
		local entries = { first, second }
		local settings = {}
		for i, entry in ipairs(entries) do
			local function GetValue()
				return GetBoolean(entry.setting, entry.default)
			end
			local function SetValue(value)
				EnsureSettings()[entry.setting] = value and true or false
				local dropdown = GetContinentDropdown()
				if dropdown then
					CloseDropDownMenus()
					UIDropDownMenu_Initialize(dropdown, WorldMapContinentsDropDown_Initialize)
				end
			end
			settings[i] = Settings.RegisterProxySetting(category,
				"DMV_OPTIONS_" .. string.upper(entry.setting), Settings.VarType.Boolean,
				L[entry.label], entry.default, GetValue, SetValue)
		end
		local initializer = Settings.CreateElementInitializer("SettingsAddOnDisabledLabelTemplate", {
			name = L[first.label] .. " / " .. L[second.label],
		})
		initializer:AddSearchTags(L[first.label], L[second.label])
		initializer.GetExtent = function() return 30 end
		initializer.InitFrame = function(self, frame)
			frame.Text:Hide()
			frame:SetHeight(30)
			frame.dmvBrowseHandles = frame.dmvBrowseHandles or Settings.CreateCallbackHandleContainer()
			frame.dmvBrowseHandles:Unregister()
			frame.dmvBrowseCells = frame.dmvBrowseCells or {}
			for i, setting in ipairs(settings) do
				local cell = frame.dmvBrowseCells[i]
				if not cell then
					cell = CreateFrame("Button", nil, frame)
					cell.Checkbox = CreateFrame("CheckButton", nil, cell, "SettingsCheckboxTemplate")
					cell.Checkbox:SetPoint("LEFT", cell, "LEFT", 0, 0)
					cell.Text = cell:CreateFontString(nil, "ARTWORK", "GameFontNormal")
					cell.Text:SetPoint("LEFT", cell.Checkbox, "RIGHT", 4, 0)
					cell.Text:SetPoint("RIGHT", cell, "RIGHT", -8, 0)
					cell.Text:SetJustifyH("LEFT")
					cell:SetScript("OnClick", function() cell.Checkbox:Click() end)
					frame.dmvBrowseCells[i] = cell
				end
				cell:ClearAllPoints()
				if i == 1 then
					cell:SetPoint("TOPLEFT", frame, "TOPLEFT", 37, 0)
					cell:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", 0, 0)
				else
					cell:SetPoint("TOPLEFT", frame, "TOP", 10, 0)
					cell:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
				end
				cell.Text:SetText(setting:GetName())
				cell.Checkbox:Init(setting:GetValue(), Settings.CreateOptionsInitTooltip(
					setting, setting:GetName(), nil, {}))
				frame.dmvBrowseHandles:RegisterCallback(cell.Checkbox,
					SettingsCheckboxMixin.Event.OnValueChanged, function(_, value)
						setting:SetValue(value)
					end, cell)
				frame.dmvBrowseHandles:SetOnValueChangedCallback(setting:GetVariable(), function(_, _, value)
					cell.Checkbox:SetChecked(value)
				end, cell)
				cell:Show()
			end
		end
		local defaultResetter = initializer.Resetter
		initializer.Resetter = function(self, frame)
			if frame.dmvBrowseHandles then frame.dmvBrowseHandles:Unregister() end
			for _, cell in ipairs(frame.dmvBrowseCells or {}) do
				cell.Checkbox:Release()
				cell:Hide()
			end
			frame.Text:Show()
			if defaultResetter then defaultResetter(self, frame) end
		end
		layout:AddInitializer(initializer)
	end

	local function AddSlider(variable, name, defaultValue, minValue, maxValue,
		step, formatter, GetValue, SetValue)
		local setting = Settings.RegisterProxySetting(category, variable,
			Settings.VarType.Number, name, defaultValue, GetValue, SetValue)
		local options = Settings.CreateSliderOptions(minValue, maxValue, step)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
		return Settings.CreateSlider(category, setting, options)
	end

	local function UpdateBlips()
		DMV_UpdatePartyBlips()
	end

	AddHeader(WORLD_MAP or "World Map")
	local scaleInitializer = AddSlider("DMV_OPTIONS_WINDOW_SCALE", L["Opt1"], 1.0,
		0.5, 1.0, 0.05,
		function(value) return string.format("%.2f", value) end,
		DMV_GetWindowScale,
		function(value)
			value = math.floor(value / 0.05 + 0.5) * 0.05
			DMV_SetWindowScale(value)
		end)
	-- pfUI owns the world map's scale when its map module is enabled.
	scaleInitializer:AddModifyPredicate(function()
		return not (pfUI and pfUI.map)
	end)
	AddCheckbox("showMarkersDropdown", true, L["Opt3"], DMV_UpdateMarkersDropdown)
	AddCheckbox("showCoords", true, L["Opt4"], DMV_UpdateCoordsVisibility)

	AddHeader(L["Continents Dropdown Entries"])
	AddBrowseCheckboxRow(DMV_BrowseCategories[1], DMV_BrowseCategories[2])
	AddBrowseCheckboxRow(DMV_BrowseCategories[3], DMV_BrowseCategories[4])

	AddHeader((PARTY or "Party") .. " / " .. (RAID or "Raid"))
	local partyInitializer = AddCheckbox("showPartyBlips", true, L["Opt2"], UpdateBlips)
	local partySizeInitializer = AddSlider("DMV_OPTIONS_PARTY_BLIP_SIZE",
		L["Opt5"], DMV_BLIP_SIZE,
		DMV_BLIP_SIZE_MIN, DMV_BLIP_SIZE_MAX, 1, tostring,
		function() return DMV_GetBlipSize(true) end,
		function(value)
			EnsureSettings().partyBlipSize = math.floor(value + 0.5)
			UpdateBlips()
		end)
	partySizeInitializer:SetParentInitializer(partyInitializer, function()
		return GetBoolean("showPartyBlips", true)
	end)

	local raidInitializer = AddCheckbox("showRaidBlips", true, L["Opt2b"], UpdateBlips)
	local groupNumInitializer = AddCheckbox("showRaidGroupNumbers", false,
		L["Opt2c"] or "Show Group Numbers on Blips in Raids", UpdateBlips)
	groupNumInitializer:SetParentInitializer(raidInitializer, function()
		return GetBoolean("showRaidBlips", true)
	end)
	local raidSizeInitializer = AddSlider("DMV_OPTIONS_RAID_BLIP_SIZE",
		L["Opt6"], DMV_BLIP_SIZE,
		DMV_BLIP_SIZE_MIN, DMV_BLIP_SIZE_MAX, 1, tostring,
		function() return DMV_GetBlipSize(false) end,
		function(value)
			EnsureSettings().raidBlipSize = math.floor(value + 0.5)
			UpdateBlips()
		end)
	raidSizeInitializer:SetParentInitializer(raidInitializer, function()
		return GetBoolean("showRaidBlips", true)
	end)

	local commandsHeader = L["Commands"] or "Commands"
	commandsHeader = string.gsub(commandsHeader, "|c%x%x%x%x%x%x%x%x", "")
	commandsHeader = string.gsub(commandsHeader, "|r", "")
	AddHeader(commandsHeader)
	for _, entry in ipairs(DMV_CommandList) do
		AddTextRow(entry.cmd .. " - " .. entry.desc, 20)
	end
	AddTextRow(DMV_CommandHint, 48, true)

	DMV_OptionsPanelCreated = true
end

-- Cleanup uncommitted browse mode when closing menus or clicking away on real continents
local DMV_DropdownCleanupFrame = CreateFrame("Frame", "DMV_DropdownCleanupFrame", WorldMapFrame)
DMV_DropdownCleanupFrame:RegisterEvent("WORLD_MAP_UPDATE")
DMV_DropdownCleanupFrame:SetScript("OnEvent", function()
	if DMV_InstanceBrowseMode and not DMV_InstanceZoneID then
		if not DropDownList1:IsShown() and not DropDownList2:IsShown() then
			local currentContinent = GetCurrentMapContinent()
			local continents = { GetMapContinents() }
			if currentContinent and currentContinent > 0 and currentContinent <= #continents then
				DMV_ClearBrowseState()

				local zoneDD = GetZoneDropdown()
				if zoneDD and _origZoneInit then
					UIDropDownMenu_Initialize(zoneDD, _origZoneInit)
					local zone = GetCurrentMapZone()
					if zone and zone > 0 then
						UIDropDownMenu_SetSelectedID(zoneDD, zone)
					else
						UIDropDownMenu_SetSelectedID(zoneDD, 0)
					end
					UIDropDownMenu_SetText(GetZoneText() or "", zoneDD)
				end
			end
		end
	end
end)

-- True when the dungeon overlay is hidden and a real world/continent/zone map
-- is displayed (continent 0 = both continents, >0 = continent or zone).
function DMV_IsOnRealWorldMap()
	if DMV_Visible then return false end
	local continent = GetCurrentMapContinent()
	return continent ~= nil and continent >= 0
end

-- Force WorldMapZoomOutButton to invoke the working right-click handler
if WorldMapZoomOutButton then
	local origZoomOnClick = WorldMapZoomOutButton:GetScript("OnClick")
	WorldMapZoomOutButton:SetScript("OnClick", function()
		-- If the player is inside a dungeon but has navigated to a real world map
		-- (a continent or zone, e.g. Kalimdor > Desolace) the overlay is hidden and
		-- the vanilla zoom-out (zone -> continent -> world) must be used instead.
		local onRealMap = DMV_IsOnRealWorldMap()
		-- If we are browsing or previewing a map...
		if DMV_InstanceBrowseMode or DMV_PreviewMode or (DMV_CurrentDungeon and not onRealMap) then
			-- Run the overlay's right-click handler (DMV_ClickFrame exists from
			-- the first map open on).
			local rightClickScript = DMV_ClickFrame and DMV_ClickFrame:GetScript("OnMouseDown")
			if rightClickScript then
				rightClickScript(DMV_ClickFrame, "RightButton")
				return
			end
		end

		-- Fall back to default WoW Zoom Out button behavior if not browsing
		if origZoomOnClick then
			origZoomOnClick()
		else
			WorldMapZoomOutButton_OnClick()
		end
	end)
end

-- Directly enforce Zoom Out button state when opening the map or inside an instance
local function DMV_UpdateZoomOutButton()
	if not WorldMapZoomOutButton then return end

	local isInside = (IsInInstance and IsInInstance()) or DMV_EntranceKey ~= nil
	local isBrowsing = (DMV_InstanceBrowseMode ~= nil) or DMV_PreviewMode

	-- If inside an instance or browsing, ensure the button is usable
	if isBrowsing then
		WorldMapZoomOutButton:Enable()
	elseif isInside and DMV_CurrentDungeon then
		if DMV_IsOnRealWorldMap() then
			-- Viewing a real map from inside a dungeon: mirror vanilla behaviour.
			-- Nothing to zoom out to from the both-continents view.
			if GetCurrentMapContinent() == 0 then
				WorldMapZoomOutButton:Disable()
			else
				WorldMapZoomOutButton:Enable()
			end
		else
			WorldMapZoomOutButton:Enable()
		end
	end
end

-- Re-evaluate the button on every map change (runs after the main
-- WORLD_MAP_UPDATE handler, which hides the overlay when navigating away).
local DMV_ZoomOutStateFrame = CreateFrame("Frame", "DMV_ZoomOutStateFrame", WorldMapFrame)
DMV_ZoomOutStateFrame:RegisterEvent("WORLD_MAP_UPDATE")
DMV_ZoomOutStateFrame:SetScript("OnEvent", function()
	DMV_UpdateZoomOutButton()
end)

-- Hook WorldMapFrame OnShow to guarantee button state on open
DMV_HookScriptPost(WorldMapFrame, "OnShow", DMV_UpdateZoomOutButton)

-- Also hook default update function as a secondary check
local _origWorldMapFrame_Update = WorldMapFrame_Update
WorldMapFrame_Update = function()
	if _origWorldMapFrame_Update then
		_origWorldMapFrame_Update()
	end
	DMV_UpdateZoomOutButton()
end

SLASH_DMV1 = "/dmv"
SlashCmdList["DMV"] = function(msg)
	if msg == "calib reset" then
		local instanceMapID, mapKind
		if DMV_PreviewMode then
			instanceMapID = DMV_GetInstanceIdForDungeon(DMV_CurrentDungeon)
		else
			instanceMapID, mapKind = DMV_GetRealMapID()
			if mapKind == "entrance" then instanceMapID = nil end
		end
		if instanceMapID and DMV_GlobalSettings.bossPinOverrides then
			DMV_GlobalSettings.bossPinOverrides[instanceMapID] = nil
		end
		if DMV_Visible then DMV_ShowBossPins() end
		print(L["Calib Reset2"])
	elseif msg == "calib" then
		DMV_CalibMode = not DMV_CalibMode
		if DMV_Visible then DMV_ShowBossPins() end
		if DMV_CalibMode then
			print(L["Calib On"])
		else
			print(L["Calib Off"])
		end
	elseif msg == "arrow" then
		local posX, posY, posZ = DMV_UnitPosition("player")
		local instanceMapID, mapKind = DMV_GetRealMapID()
		if not instanceMapID then
			instanceMapID = select(8, GetInstanceInfo())
			mapKind = "instance"
		end
		local floorRects = DMV_GetMapRects(instanceMapID, mapKind)
		local rect = floorRects and floorRects[DMV_CurrentFloor]
		if rect and not rect.locLeft then rect = nil end
		print(string.format("|cff00ff00DMV Arrow|r: posY=%.4f posX=%.4f instanceMapID=%s floor=%s",
			posY or 0, posX or 0, tostring(instanceMapID), tostring(DMV_CurrentFloor)))
		print(string.format("  posZ=%.4f", posZ or 0))
		if rect and posY and posX then
			local width  = rect.locLeft - rect.locRight
			local height = rect.locTop  - rect.locBottom
			local mapX = (rect.locLeft - posY) / width  * 100
			local mapY = (rect.locTop  - posX) / height * 100
			print(string.format("  locLeft=%.4f locRight=%.4f locTop=%.4f locBottom=%.4f",
				rect.locLeft, rect.locRight, rect.locTop, rect.locBottom))
			print(string.format("  width=%.4f height=%.4f", width, height))
			print(string.format("  mapXY: x=%.2f%% y=%.2f%%", mapX, mapY))
		else
			print("  no rect for instanceMapID=" .. tostring(instanceMapID) .. " floor=" .. tostring(DMV_CurrentFloor))
		end
		print(string.format("  Visible=%s Ticker=%s Arrow=%s",
			tostring(DMV_Visible), tostring(DMV_RefreshTicker ~= nil and DMV_RefreshTicker:IsShown() ~= nil),
			DMV_PlayerArrow and (DMV_PlayerArrow:IsShown() and "shown" or "hidden") or "nil"))
	elseif msg == "debug" then
		local canvas = GetMapCanvas()
		local _, instanceType, _, _, _, _, _, mapID = GetInstanceInfo()
		print("|cff00ff00DMV Debug:|r")
		print("  CurrentDungeon: " .. tostring(DMV_CurrentDungeon))
		print("  CurrentFloor: " .. tostring(DMV_CurrentFloor))
		print("  Visible: " .. tostring(DMV_Visible))
		print("  Canvas: " .. string.format("%.0f", canvas:GetWidth()) .. "x" .. string.format("%.0f", canvas:GetHeight()))
		print("  InstanceType: " .. tostring(instanceType) .. "  MapID: " .. tostring(mapID))
		print("  Subzone: " .. tostring(GetMinimapZoneText()))
		print("  Entrance: " .. tostring(DMV_EntranceKey))
		if DMV_CurrentDungeon then
			print("  TexturePath: " .. DMV_GetTexturePath(DMV_CurrentDungeon, DMV_CurrentFloor, 1))
		end
		if DMV_Initialized and DMV_Frames[1] then
			print("  Frame1 size: " .. string.format("%.1f", DMV_Frames[1]:GetWidth()) .. "x" .. string.format("%.1f", DMV_Frames[1]:GetHeight()))
			print("  Texture1 loaded: " .. tostring(DMV_Textures[1]:GetTexture()))
		end
		print("  Arrow: " .. (DMV_PlayerArrow and (DMV_PlayerArrow:IsShown() and "visible" or "hidden") or "not created"))
		print("  ArrowTicker: " .. tostring(DMV_RefreshTicker ~= nil and DMV_RefreshTicker:IsShown() ~= nil))
	else
		-- Bare /dmv: print available commands.
		print("|cff00ff00DungeonMapsVanilla|r")
		print(L["Commands"])
		for _, entry in ipairs(DMV_CommandList) do
			print("  |cffffff00" .. entry.cmd .. "|r - " .. entry.desc)
		end
		print(DMV_CommandHint)
	end
end