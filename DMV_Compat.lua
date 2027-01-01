-- DMV_Compat.lua

DMV_ShieldIgnore = {}

-- WorldMap Window fallback
-- When ShaguTweaks's WorldMap Window module is not active, DMV applies a
-- window mode transform so that Magnify compatibility works correctly.

DMV_WINDOW_SCALE = 1

function DMV_GetWindowScale()
	return (DMV_Settings and DMV_Settings.windowScale) or 1
end

function DMV_SetWindowScale(val)
	val = math.max(0.5, math.min(1.0, val))
	if DMV_Settings then DMV_Settings.windowScale = val end
	DMV_WINDOW_SCALE = val
	if WorldMapFrame and WorldMapFrame:IsVisible() then
		WorldMapFrame:SetScale(DMV_WINDOW_SCALE)
	end
end


local function DMV_NeedsWindowFallback()
	if pfUI and pfUI.map then return false end
	if S_WorldMap then return false end
	return not (ShaguTweaks and ShaguTweaks.WorldMapWindowActive == true)
end

local function DMV_ApplyWindowFallback()
	if not DMV_NeedsWindowFallback() then return end
	if not WorldMapFrame or not WorldMapButton then return end

	-- Remove WorldMapFrame from the full-screen UI panel system so it behaves
	-- as a plain window (chat remains usable while the map is open).
	UIPanelWindows["WorldMapFrame"] = { area = "center" }

	-- Replace ToggleWorldMap with a simple Show/Hide so the map no longer
	-- triggers the full-screen panel blackout.
	function ToggleWorldMap()
		if WorldMapFrame:IsShown() then
			WorldMapFrame:Hide()
		else
			WorldMapFrame:Show()
		end
	end

	-- Re-apply scale and layout on every map open so it survives other
	-- addons resetting the frame (mirrors ShaguTweaks's OnShow hook).
	-- Centering is deferred one frame so it runs after the stock OnShow has
	-- finished repositioning.
	local centerDelay = CreateFrame("Frame")
	centerDelay:Hide()
	centerDelay:SetScript("OnUpdate", function()
		centerDelay:Hide()
		WorldMapFrame:ClearAllPoints()
		WorldMapFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end)

	DMV_HookScriptPost(WorldMapFrame, "OnShow", function()
		WorldMapFrame:EnableKeyboard(false)
		WorldMapFrame:SetScale(DMV_WINDOW_SCALE)
		centerDelay:Show()
	end)

	WorldMapFrame:SetMovable(true)
	WorldMapFrame:EnableMouse(true)

	WorldMapFrame:HookScript("OnMouseDown", function()
		WorldMapFrame:StartMoving()
	end)
	WorldMapFrame:HookScript("OnMouseUp", function()
		WorldMapFrame:StopMovingOrSizing()
	end)

	-- Register with UISpecialFrames so Escape closes the map.
	local alreadyRegistered = false
	for i = 1, table.getn(UISpecialFrames) do
		if UISpecialFrames[i] == "WorldMapFrame" then
			alreadyRegistered = true
			break
		end
	end
	if not alreadyRegistered then
		table.insert(UISpecialFrames, "WorldMapFrame")
	end

	-- Initial frame layout.
	WorldMapFrame:SetScale(DMV_WINDOW_SCALE)
	WorldMapFrame:ClearAllPoints()
	WorldMapFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	WorldMapFrame:SetWidth(WorldMapButton:GetWidth() + 15)
	WorldMapFrame:SetHeight(WorldMapButton:GetHeight() + 55)
	if BlackoutWorld then BlackoutWorld:Hide() end

	-- Reposition the scroll frame to match what Magnify's HandleAddons does
	-- when ShaguTweaks is loaded (-48 offset instead of the XML default -70).
	-- Without this the map canvas overflows the frame chrome at top and bottom.
	if WorldMapFrameScrollFrame then
		WorldMapFrameScrollFrame:SetPoint("TOP", WorldMapFrame, "TOP", 0, -48)
	end

	-- Prevent scroll wheel events from falling through WorldMapFrame to the
	-- game camera. Vanilla WorldMapFrame does not consume scroll events by
	-- default when run as a window rather than a full-screen frame.
	WorldMapFrame:EnableMouseWheel(true)
	WorldMapFrame:SetScript("OnMouseWheel", function() end)
end

-- Magnify
local function DMV_ApplyMagnifyCompat()
	if not IsAddOnLoaded("Magnify") then return end

	-- pfUI's map module manages WorldMapFrame sizing itself; yielding to it
	-- avoids a conflict where DMV's window fallback overrides pfUI's scale.
	if not (pfUI and pfUI.map) then
		DMV_ApplyWindowFallback()
	end

	-- 0. ShaguTweaks: Magnify keeps re-anchoring its map area to the top of
	-- WorldMapFrame, which leaves the map shifted against the window artwork.
	-- Pin it to the artwork (WorldMapPositioningGuide) whenever the map opens.
	if IsAddOnLoaded("ShaguTweaks") and WorldMapPositioningGuide and not (pfUI and pfUI.map) then
		DMV_HookScriptPost(WorldMapFrame, "OnShow", function()
			if WORLDMAP_WINDOWED == 1 then return end
			WorldMapFrameScrollFrame:ClearAllPoints()
			WorldMapFrameScrollFrame:SetPoint("TOP", WorldMapPositioningGuide, "TOP", 0, -70)
		end)
	end

	-- 1. Arrow
	-- Use Magnify's WorldMapArrow texture on DMV_PlayerArrow.
	-- GetPlayerFacing() and texture:SetRotation() both measure angles
	-- counter-clockwise, so facing is passed directly.
	-- Size follows Magnify's arrow_scale, inverse-scaled with map zoom.

	local magnifyTexture = "Interface\\AddOns\\Magnify\\assets\\WorldMapArrow"
	local arrowTextureSet = false

	local origUpdateArrow = DMV_UpdatePlayerArrow
	local arrowSize = nil
	DMV_UpdatePlayerArrow = function()
		origUpdateArrow()

		local arrow = DMV_PlayerArrow
		if not arrow or not arrow:IsShown() then return end

		if not arrowTextureSet and arrow.tex then
			arrow.tex:SetTexture(magnifyTexture)
			arrowTextureSet = true
			arrow.facing = GetPlayerFacing()
			arrow.tex:SetRotation(arrow.facing)
		end

		local mapScale = (WorldMapDetailFrame and WorldMapDetailFrame:GetScale()) or 1
		local size = 24 * ((Magnify_Settings and Magnify_Settings["arrow_scale"]) or 1) / mapScale
		if size ~= arrowSize then
			arrow:SetSize(size, size)
			arrowSize = size
		end
	end

	-- 2. Scroll wheel
	-- DMV_ClickFrame is created lazily, so the wheel handler is installed
	-- after DMV_ShowFrames has made sure the frame exists.
	--
	-- Magnify's cursor-centred zoom math is inlined here so we never need to
	-- call WorldMapFrameScrollFrame_OnMouseWheel() with a wrong 'this'.
	-- DMV_Container is a child of WorldMapDetailFrame and follows it
	-- automatically when it is scaled/scrolled.

	local function DMV_InstallWheelHandler()
		if not DMV_ClickFrame then return end
		DMV_ClickFrame:SetScript("OnMouseWheel", function(self, delta)
			local sf = WorldMapFrameScrollFrame
			if not sf or not WorldMapDetailFrame then return end

			local oldScrollH = sf:GetHorizontalScroll()
			local oldScrollV = sf:GetVerticalScroll()

			local cursorX, cursorY = GetCursorPosition()
			local effScale = sf:GetEffectiveScale()
			cursorX = cursorX / effScale
			cursorY = cursorY / effScale

			local frameX = cursorX - sf:GetLeft()
			local frameY = sf:GetTop() - cursorY

			local oldScale = WorldMapDetailFrame:GetScale()
			local newScale = oldScale + delta * (MAGNIFY_ZOOM_STEP or 0.2)
			newScale = math.max((MAGNIFY_MIN_ZOOM or 1.0), newScale)
			newScale = math.min((MAGNIFY_MAX_ZOOM or 4.0), newScale)

			WorldMapDetailFrame:SetScale(newScale)

			local maxX = ((WorldMapDetailFrame:GetWidth() * newScale) - sf:GetWidth()) / newScale
			local maxY = ((WorldMapDetailFrame:GetHeight() * newScale) - sf:GetHeight()) / newScale
			sf.zoomedIn = newScale > (MAGNIFY_MIN_ZOOM or 1.0)
			sf.maxX = maxX
			sf.maxY = maxY

			local centerX = -oldScrollH + frameX / oldScale
			local centerY =  oldScrollV + frameY / oldScale
			local newScrollH = centerX - frameX / newScale
			local newScrollV = centerY - frameY / newScale

			newScrollH = math.min(math.max(0, newScrollH), maxX)
			newScrollV = math.min(math.max(0, newScrollV), maxY)

			sf:SetHorizontalScroll(-newScrollH)
			sf:SetVerticalScroll(newScrollV)
		end)
	end

	-- The arrow's image is drawn by DMV_OverlayDraw, not by the arrow frame,
	-- so the flash fades the image (arrow.tex) directly. The on/off state is
	-- kept here rather than read back from the texture.
	local function SetArrowImageAlpha(a)
		local tex = DMV_PlayerArrow and DMV_PlayerArrow.tex
		if tex then tex:SetAlpha(a) end
	end

	local DMV_FlashTicker = CreateFrame("Frame")
	DMV_FlashTicker:Hide()
	DMV_FlashTicker:SetScript("OnUpdate", function(self, elapsed)
		self.Elapsed = self.Elapsed + elapsed
		if self.Elapsed > MAGNIFY_PLAYER_FLASH_INTERVAL then
			self.Elapsed = 0
			if self.Flashes < MAGNIFY_PLAYER_FLASH_COUNT then
				self.Flashes = self.Flashes + 1
				self.dimmed = not self.dimmed
				SetArrowImageAlpha(self.dimmed and 0 or 1)
			else
				self.Flashes = 0
				self.dimmed = false
				SetArrowImageAlpha(1)
				self:Hide()
			end
		end
	end)

	local function DMV_FlashPlayerArrow()
		if not DMV_PlayerArrow then return end
		if Magnify_Settings and Magnify_Settings["arrow_flash"] then
			DMV_FlashTicker.Elapsed = 0
			DMV_FlashTicker.Flashes = 0
			DMV_FlashTicker.dimmed = false
			SetArrowImageAlpha(1)
			DMV_FlashTicker:Show()
		else
			DMV_FlashTicker:Hide()
			DMV_FlashTicker.dimmed = false
			SetArrowImageAlpha(1)
		end
	end

	local origShow = DMV_ShowFrames
	DMV_ShowFrames = function(...)
		local wasShown = DMV_ClickFrame and DMV_ClickFrame:IsShown()
		origShow(...)
		DMV_InstallWheelHandler()
		if not wasShown then DMV_FlashPlayerArrow() end
		if WorldMapZoomOutButton and not DMV_IsOnRealWorldMap() then
			WorldMapZoomOutButton:Enable()
		end
	end

	-- 3. Strata: raise DMV controls above Magnify's scroll frame
	-- Called once now (in case we are already in a dungeon) and again on
	-- every WORLD_MAP_UPDATE while the map is open.
	local function RaiseControls()
		local targets = {
			DMV_ClickFrame,
			DMV_LevelDropDown,
			DMV_LevelUpButton,
			DMV_LevelDownButton,
			DMV_BossPinDropDown,
			getglobal("DMV_LevelDropDownButton"),
			getglobal("DMV_BossPinDropDownButton"),
		}
		for _, w in ipairs(targets) do
			if w and w:GetFrameStrata() ~= "FULLSCREEN_DIALOG" then w:SetFrameStrata("FULLSCREEN_DIALOG") end
		end
		DMV_ApplyOverlayLevels()
	end
	RaiseControls()
	
	-- Ensure controls and mouse responsiveness persist on continent/map updates
	local updateEventFrame = CreateFrame("Frame")
	updateEventFrame:RegisterEvent("WORLD_MAP_UPDATE")
	updateEventFrame:SetScript("OnEvent", function()
		if WorldMapFrame and WorldMapFrame:IsShown() then
			RaiseControls()
			if DMV_ClickFrame then
				DMV_ClickFrame:EnableMouse(true)
			end
		end
	end)

	-- 4. Area frame: suppress hover text while dungeon map is visible
	if WorldMapFrameAreaFrame and not DMV_AreaFrameCompatInstalled then
		DMV_AreaFrameCompatInstalled = true
		local savedOnUpdate = WorldMapFrameAreaFrame:GetScript("OnUpdate")

		local areaHiddenByDMV = false

		local origShowArea = DMV_ShowFrames
		DMV_ShowFrames = function(...)
			origShowArea(...)
			if WorldMapFrameAreaFrame then
				WorldMapFrameAreaFrame:SetScript("OnUpdate", nil)
				if WorldMapFrameAreaFrame:IsShown() then areaHiddenByDMV = true end
				WorldMapFrameAreaFrame:Hide()
			end
		end

		local origHideArea = DMV_HideFrames
		DMV_HideFrames = function(...)
			origHideArea(...)
			if WorldMapFrameAreaFrame then
				WorldMapFrameAreaFrame:SetScript("OnUpdate", savedOnUpdate)
				if areaHiddenByDMV then
					areaHiddenByDMV = false
					WorldMapFrameAreaFrame:Show()
				end
			end
		end
	end
	-- 5. Party/raid blips: inverse-scale with map zoom
	-- Blips are children of DMV_Container which lives inside WorldMapDetailFrame,
	-- so they inherit its scale. They are resized (all of them, shown or not)
	-- only when the zoom changes or new blips have been created.
	-- The main file sizes each blip (party/raid size settings) divided by
	-- DMV_BlipZoomDiv, so only the zoom has to be passed in here.
	local origUpdateBlips = DMV_UpdatePartyBlips
	DMV_UpdatePartyBlips = function()
		local mapScale = (WorldMapDetailFrame and WorldMapDetailFrame:GetScale()) or 1
		if mapScale <= 0 then mapScale = 1 end
		DMV_BlipZoomDiv = mapScale
		origUpdateBlips()
	end

	-- 6. Mouse clipping while zoomed
	-- Zooming scales WorldMapDetailFrame past the edges of Magnify's scroll
	-- frame. The overflow is not drawn but still receives the mouse, so the
	-- full-size DMV_ClickFrame (FULLSCREEN_DIALOG) would cover the dropdowns
	-- and buttons around the map. DMV_ClickFrame is therefore kept to the
	-- visible part of the overlay, and markers, blips and the player arrow
	-- take mouse input only while they are inside the visible area.
	local sf = WorldMapFrameScrollFrame
	if not sf then return end

	local function ScreenRect(f)
		local l, b, r, t = f:GetLeft(), f:GetBottom(), f:GetRight(), f:GetTop()
		if not (l and b and r and t) then return nil end
		local s = f:GetEffectiveScale()
		return l * s, b * s, r * s, t * s
	end

	local function ClipClickFrame(vl, vb, vr, vt)
		local c = DMV_Container
		local cl, cb, cr, ct = ScreenRect(c)
		if not cl then return false end
		local s = c:GetEffectiveScale()
		local l, r = math.max(cl, vl), math.min(cr, vr)
		local b, t = math.max(cb, vb), math.min(ct, vt)
		DMV_ClickFrame:ClearAllPoints()
		DMV_ClickFrame:SetPoint("TOPLEFT", c, "TOPLEFT", (l - cl) / s, (t - ct) / s)
		DMV_ClickFrame:SetWidth(math.max(0, r - l) / s)
		DMV_ClickFrame:SetHeight(math.max(0, t - b) / s)
		return true
	end

	-- vl == nil (not zoomed in): everything is in view, so re-enable the mouse
	-- on hidden frames too, in case they were disabled while zoomed in.
	local function ClipMouse(f, vl, vb, vr, vt)
		if not f then return end
		if not vl then f:EnableMouse(true) return end
		if not f:IsShown() then return end
		local l, b, r, t = ScreenRect(f)
		if not l then return end
		f:EnableMouse(l < vr and r > vl and b < vt and t > vb)
	end

	local function ClipMarkers(vl, vb, vr, vt)
		for _, pin in ipairs(DMV_BossPinList) do ClipMouse(pin, vl, vb, vr, vt) end
		for _, blip in pairs(DMV_PartyBlips) do ClipMouse(blip, vl, vb, vr, vt) end
		ClipMouse(DMV_PlayerArrow, vl, vb, vr, vt)
	end

	-- The click frame is re-clipped only when zoom or scroll changes. Markers
	-- move on their own, so they are checked every 0.1 s while zoomed in, and
	-- once more when not zoomed in so all of them take the mouse again.
	local clipFrame = CreateFrame("Frame", nil, WorldMapFrame)
	DMV_ShieldIgnore[clipFrame] = true
	clipFrame:Hide()
	local lastH, lastV, lastZoom, lastScale
	local markerElapsed, wasZoomed = 0, false
	clipFrame:SetScript("OnUpdate", function(self, elapsed)
		if not DMV_ClickFrame or not DMV_ClickFrame:IsShown() or not DMV_Container then return end

		local h, v = sf:GetHorizontalScroll(), sf:GetVerticalScroll()
		local zoom, scale = WorldMapDetailFrame:GetScale(), DMV_Container:GetScale()
		local viewChanged = h ~= lastH or v ~= lastV or zoom ~= lastZoom or scale ~= lastScale
		local zoomed = zoom > (MAGNIFY_MIN_ZOOM or 1.0)
		markerElapsed = markerElapsed + elapsed
		local checkMarkers = (zoomed and markerElapsed >= 0.1) or (wasZoomed and not zoomed)
		if not viewChanged and not checkMarkers then return end

		local vl, vb, vr, vt = ScreenRect(sf)
		if not vl then return end
		if viewChanged and ClipClickFrame(vl, vb, vr, vt) then
			lastH, lastV, lastZoom, lastScale = h, v, zoom, scale
		end
		if checkMarkers then
			markerElapsed = 0
			if zoomed then ClipMarkers(vl, vb, vr, vt) else ClipMarkers() end
			wasZoomed = zoomed
		end
	end)

	local origShowClip = DMV_ShowFrames
	DMV_ShowFrames = function(...)
		origShowClip(...)
		lastH = nil			-- force a re-clip on the next frame
		markerElapsed = 0.1
		wasZoomed = true	-- one marker pass even when not zoomed
		clipFrame:Show()
	end

	local origHideClip = DMV_HideFrames
	DMV_HideFrames = function(...)
		local result = origHideClip(...)
		clipFrame:Hide()
		return result
	end
end

-- No Magnify (ShaguTweaks, pfUI or the stock map)
-- Runs on the first PLAYER_ENTERING_WORLD, when every addon is loaded, so
-- ShaguTweaks's window mode (and pfUI's map module) can be detected.
local function DMV_ApplyNoMagnifyCompat()
	if IsAddOnLoaded("Magnify") then return end
	DMV_ApplyWindowFallback()

	local function DMV_DisableWheelResize()
		if not DMV_ClickFrame then return end
		if DMV_ClickFrame._wheelOverridden then return end
		DMV_ClickFrame:SetScript("OnMouseWheel", nil)
		DMV_ClickFrame._wheelOverridden = true
	end

	local origShow = DMV_ShowFrames
	DMV_ShowFrames = function(...)
		origShow(...)
		DMV_DisableWheelResize()
	end
end

-- ShaguTweaks Magnify
-- Hides the world map's area label and arrow while a dungeon map is shown.
local function DMV_ApplyShaguMagnifyCompat()
	if IsAddOnLoaded("Magnify") or not IsAddOnLoaded("ShaguTweaks") then return end

	local hidden, areaScript, areaShown = false

	-- The stock map can show the area label again on the first open in an
	-- instance, revealing continent names on hover. Keep it hidden.
	if WorldMapFrameAreaFrame then
		DMV_HookScriptPost(WorldMapFrameAreaFrame, "OnShow", function()
			if not hidden then return end
			areaShown = true
			this:Hide()
		end)
	end

	local function Suppress()
		if hidden or not (WorldMapButton and WorldMapButton.zoomViewport) then return end
		hidden = true
		local area = WorldMapFrameAreaFrame
		if area then
			areaScript = area:GetScript("OnUpdate")
			area:SetScript("OnUpdate", nil)
			areaShown = area:IsShown()
			area:Hide()
		end
		-- The ping layer stays shown: DMV runs the ping on its arrow
		-- (DMV_ApplyPingCompat).
	end

	local function Restore()
		if not hidden then return end
		hidden = false
		local area = WorldMapFrameAreaFrame
		if area then
			area:SetScript("OnUpdate", areaScript)
			if areaShown then area:Show() end
		end
		areaScript, areaShown = nil, nil
	end

	local origArrow = ShowWorldMapArrowFrame
	if origArrow then
		ShowWorldMapArrowFrame = function(show)
			if hidden then show = nil end
			return origArrow(show)
		end
	end

	local origShow = DMV_ShowFrames
	DMV_ShowFrames = function(...)
		local result = origShow(unpack(arg))
		Suppress()
		if hidden and origArrow then origArrow(nil) end
		return result
	end

	local origHide = DMV_HideFrames
	DMV_HideFrames = function(...)
		local result = origHide(unpack(arg))
		Restore()
		return result
	end
end

-- Coordinates
-- DMV shows its own cursor and player coordinate frames (styled like
-- Magnify's) while the dungeon map is displayed, following DMV's "Show
-- Coordinates" option.
-- Magnify's coordinate frames cannot be shared: inside instances
-- GetPlayerMapPosition returns 0,0, and Magnify's updaters (one per layout
-- pass) write "Player: N/A" every frame, overwriting anything DMV writes.
-- While the dungeon map is shown, Magnify's two frames are therefore hidden
-- and DMV's are placed exactly where Magnify's are (anchored to them, so
-- they follow Magnify's own repositioning). Magnify's frames are shown again
-- when the dungeon map closes, only if DMV hid them.
local function DMV_ApplyCoordCompat()
	if not IsAddOnLoaded("Magnify") then return end

	local hiddenByDMV = {}

	local function Restore()
		for f in pairs(hiddenByDMV) do
			hiddenByDMV[f] = nil
			f:Show()
		end
	end

	-- Either frame may be missing (older Magnify builds).
	local function HideMagnify(f)
		if f and f:IsShown() then
			f:Hide()
			hiddenByDMV[f] = true
		end
	end

	-- Anchor a DMV frame onto Magnify's matching frame. A Magnify frame
	-- without a position (unknown Magnify build) falls back to the corner of
	-- Magnify's scroll frame that Magnify uses.
	local function Dock(dmvFrame, magFrame, corner, x)
		if not dmvFrame then return end
		if magFrame and magFrame:GetPoint() then
			dmvFrame:ClearAllPoints()
			dmvFrame:SetAllPoints(magFrame)
		elseif WorldMapFrameScrollFrame then
			dmvFrame:ClearAllPoints()
			dmvFrame:SetPoint(corner, WorldMapFrameScrollFrame, corner, x, -24)
		end
	end

	local function Sync()
		-- DMV_ClickFrame is shown exactly while the dungeon map is displayed.
		if not (DMV_ClickFrame and DMV_ClickFrame:IsShown()) then Restore() return end
		local magCoords, magPlayer = getglobal("MagnifyCoordsFrame"), getglobal("MagnifyPlayerFrame")
		HideMagnify(magCoords)
		HideMagnify(magPlayer)
		Dock(DMV_CoordsFrame, magCoords, "BOTTOMLEFT", 10)
		Dock(DMV_PlayerCoordsFrame, magPlayer, "BOTTOMRIGHT", -10)
	end

	-- Options panel toggles go through DMV_UpdateCoordsVisibility; showing
	-- the map goes through DMV_ShowFrames (wrapped last, so the docking runs
	-- after every other compat layer, pfUI's coordinate offset included).
	local origUpdate = DMV_UpdateCoordsVisibility
	DMV_UpdateCoordsVisibility = function(...)
		origUpdate(...)
		Sync()
	end

	local origShow = DMV_ShowFrames
	DMV_ShowFrames = function(...)
		origShow(...)
		Sync()
	end

	local origHide = DMV_HideFrames
	DMV_HideFrames = function(...)
		local result = origHide(unpack(arg))
		Restore()
		return result
	end
end

-- ShaguTweaks coordinates
-- Hidden while DMV's dungeon map (with its own coordinates) is shown.
-- Magnify already removes them, so nothing is needed alongside it.
local function DMV_ApplyShaguCoordCompat()
	if IsAddOnLoaded("Magnify") or not IsAddOnLoaded("ShaguTweaks") then return end

	local function SetShown(show)
		local coords, player = WorldMapButton.coords, WorldMapButton.player
		if not coords then return end
		if show then coords:Show() player:Show() else coords:Hide() player:Hide() end
	end

	local function Dock(f, point, x)
		local view = WorldMapButton and WorldMapButton.zoomViewport
		if not f or not view then return end
		local _, relTo = f:GetPoint(1)
		if relTo == view then return end
		f:ClearAllPoints()
		f:SetPoint(point, view, point, x, -24)
	end

	hooksecurefunc("DMV_ShowFrames", function()
		SetShown(false)
		Dock(DMV_CoordsFrame, "BOTTOMLEFT", 10)
		Dock(DMV_PlayerCoordsFrame, "BOTTOMRIGHT", -10)
	end)
	hooksecurefunc("DMV_HideFrames", function()
		SetShown(true)
	end)
end

-- ModernMapMarkers
-- DMV's window-mode transform shifts WorldMapFrame, so MMM's dropdowns are
-- re-anchored after the dungeon map closes.
local DMV_MMM_FILTER_X = -9
local DMV_MMM_FILTER_Y = -56

local function DMV_RepositionMMMDropdowns()
	if not MMMFilterDropdown then return end
	MMMFilterDropdown:ClearAllPoints()
	-- Keep MMM's own pfQuest anchoring: below Level Range, else below All Quests.
	local pfDrop = getglobal("pfQuestMapDropdown")
	local pfAnchor = pfDrop and (getglobal("pfQuestMapLevelDropdown") or pfDrop)
	if pfAnchor then
		MMMFilterDropdown:SetPoint("TOPRIGHT", pfAnchor, "BOTTOMRIGHT", 0, 0)
	else
		MMMFilterDropdown:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", DMV_MMM_FILTER_X, DMV_MMM_FILTER_Y)
	end
	if MMMFindDropdown then
		MMMFindDropdown:ClearAllPoints()
		MMMFindDropdown:SetPoint("TOPRIGHT", MMMFilterDropdown, "BOTTOMRIGHT", 0, 0)
	end
end

local function DMV_ApplyMMMCompat()
	if not IsAddOnLoaded("ModernMapMarkers") then return end
	hooksecurefunc("DMV_HideFrames", DMV_RepositionMMMDropdowns)
	DMV_RepositionMMMDropdowns()
end

-- pfUI
-- When pfUI's map module is active it skins the world map dropdowns.  DMV's
-- own dropdowns need the same treatment. The "Switch to current zone" and
-- "Reveal Unexplored Areas" checkboxes also need repositioning.
local function DMV_ApplypfUICompat()
	if not (pfUI and pfUI.map) then return end

	-- DMV's native World Map Size row has a modify predicate that disables it
	-- whenever pfUI's map module owns the world map scale.

	-- pfUI bypasses DMV when opening the map or switching to the current zone.
	local function RestoreMap()
		if not WorldMapFrame:IsShown() or DMV_ClickFrame and DMV_ClickFrame:IsShown() then return end
		if DMV_GetRealMapID() then
			DMV_ShowRealMap()
			if DMV_ClickFrame and DMV_ClickFrame:IsShown() then WorldMapZoomOutButton:Enable() end
		elseif not DMV_Visible and not DMV_PreviewMode and not DMV_InstanceBrowseMode
		   and GetCurrentMapZone() == 0 then
			local watch = DMV_EntWatch
			local target = watch and watch.exitTargetMap
			if not target or C_Map.GetBestMapForUnit("player") ~= watch.exitTargetArea then
				target = DMV_GetWorldFallbackTarget()
			end
			if target then DMV_SetWorldMapByAreaID(target) end
		end
	end

	-- The checkbox exists only once pfUI's loader has run (it bails out for
	-- Cartographer/MetaMap), so it doubles as the "pfUI hooked OnShow" signal.
	local installed
	local function InstallRestore()
		local btn = pfUI.map.autozoneswitch
		if installed or not btn then return end
		installed = true
		DMV_HookScriptPost(WorldMapFrame, "OnShow", RestoreMap)
		btn:HookScript("OnClick", function() if this:GetChecked() then RestoreMap() end end)
	end

	InstallRestore()
	if not installed and pfUI.map.loader then
		DMV_HookScriptPost(pfUI.map.loader, "OnEvent", InstallRestore)
	end

	if not pfUI.api or not pfUI.api.SkinDropDown then return end

	local pfUI_MenuOffsetY = -12

	local function SkinCustomList(list)
		if not list or list._pfUISkinned then return end
		list._pfUISkinned = true
		if pfUI.api.CreateBackdrop then
			pfUI.api.CreateBackdrop(list)
		end
	end

	local pfUISkinApplied = false

	local function ApplypfUISkinOnce()
		if pfUISkinApplied then return end
		pfUISkinApplied = true

		if DMV_LevelDropDown   then pfUI.api.SkinDropDown(DMV_LevelDropDown,   nil, nil, nil, true) end
		if DMV_BossPinDropDown then pfUI.api.SkinDropDown(DMV_BossPinDropDown, nil, nil, nil, true) end

		SkinCustomList(DMV_MarkerList)
		SkinCustomList(DMV_AreaList)

		DMV_HideMarkerList()

		local pfUI_CoordsOffsetY = -5

		if DMV_CoordsFrame then
			local point, relTo, relPoint, x, y = DMV_CoordsFrame:GetPoint()
			if point then
				DMV_CoordsFrame:ClearAllPoints()
				DMV_CoordsFrame:SetPoint(point, relTo, relPoint, x or 10, (y or -24) + pfUI_CoordsOffsetY)
			end
		end

		if DMV_PlayerCoordsFrame then
			local point, relTo, relPoint, x, y = DMV_PlayerCoordsFrame:GetPoint()
			if point then
				DMV_PlayerCoordsFrame:ClearAllPoints()
				DMV_PlayerCoordsFrame:SetPoint(point, relTo, relPoint, x or -10, (y or -24) + pfUI_CoordsOffsetY)
			end
		end
	end

	local origShow = DMV_ShowFrames
	DMV_ShowFrames = function(...)
		origShow(...)
		ApplypfUISkinOnce()
		SkinCustomList(DMV_AreaList)
	end

	local origToggleMarkerList = DMV_ToggleMarkerList
	if origToggleMarkerList then
		DMV_ToggleMarkerList = function()
			origToggleMarkerList()
			SkinCustomList(DMV_MarkerList)
			if DMV_MarkerList and DMV_MarkerList:IsShown() then
				local point, relTo, relPoint, x, y = DMV_MarkerList:GetPoint()
				DMV_MarkerList:SetPoint(point, relTo, relPoint, x or 0, (y or 0) + pfUI_MenuOffsetY)
			end
		end
	end

	local origToggleAreaList = DMV_ToggleAreaList
	if origToggleAreaList then
		DMV_ToggleAreaList = function()
			origToggleAreaList()
			SkinCustomList(DMV_AreaList)
			if DMV_AreaList and DMV_AreaList:IsShown() then
				local point, relTo, relPoint, x, y = DMV_AreaList:GetPoint()
				DMV_AreaList:SetPoint(point, relTo, relPoint, x or 0, (y or 0) + pfUI_MenuOffsetY)
			end
		end
	end

	-- Reposition "Switch to current zone" (pfUI_map_autozoneswitch).
	local switchBtn = pfUI_map_autozoneswitch
	if switchBtn then
		switchBtn:ClearAllPoints()
		switchBtn:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 339, -13)
	end

	-- Reposition "Reveal Unexplored Areas" (pfUI.mapreveal.onmap).
	local revealBtn = pfUI.mapreveal and pfUI.mapreveal.onmap
	if revealBtn then
		revealBtn:ClearAllPoints()
		revealBtn:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 206, -27)
	end
end

-- Atlas priming fix
-- Atlas initialises its boss-list scroll frame to fit whatever dungeon is
-- opened first. If that dungeon has only a few bosses the scroll frame stays
-- short, clipping all subsequent dungeons. The fix is to silently open a
-- known large dungeon once at login so the scroll frame is sized to its 
-- maximum before the player ever interacts with Atlas.
-- Based on the ModernMapMarkers fix. If it is present in the load order it 
-- will run its own copy, so we skip ours to avoid priming twice.
local function DMV_ApplyAtlasPrimingFix()
	if IsAddOnLoaded("ModernMapMarkers") then return end
	if not Atlas_Refresh or not AtlasOptions then return end

	-- Respect AtlasSortBy: prime under continent sort (mode 1) so the
	-- type/zone indices are stable, then restore the original mode.
	local savedSortBy = AtlasOptions.AtlasSortBy
	local savedType   = AtlasOptions.AtlasType
	local savedZone   = AtlasOptions.AtlasZone

	if savedSortBy and savedSortBy ~= 1 then
		AtlasOptions.AtlasSortBy = 1
		if Atlas_PopulateDropdowns then Atlas_PopulateDropdowns() end
	end

	AtlasOptions.AtlasType = 1
	AtlasOptions.AtlasZone = 7
	Atlas_Refresh()

	if savedSortBy and savedSortBy ~= 1 then
		AtlasOptions.AtlasSortBy = savedSortBy
		if Atlas_PopulateDropdowns then Atlas_PopulateDropdowns() end
	end
	AtlasOptions.AtlasType = savedType
	AtlasOptions.AtlasZone = savedZone
end

local function DMV_ScheduleAtlasPriming()
	if not AtlasFrame then return end
	C_Timer.After(0.5, DMV_ApplyAtlasPrimingFix)
end

-- Atlas AutoSelect fix
-- When "Auto-Select Instance Map" is enabled in Atlas options, Atlas_AutoSelect
-- runs on AtlasFrame:Show() and overwrites the AtlasType/AtlasZone that
-- DMV_OpenAtlasBoss just set, causing Atlas to display the wrong map (e.g.
-- Ruins of Ahn'Qiraj instead of Temple of Ahn'Qiraj).
--
-- The fix wraps DMV_OpenAtlasBoss: temporarily disable AtlasAutoSelect before
-- AtlasFrame is shown so the correct map is preserved, then restore the
-- original setting when AtlasFrame is closed.
local function DMV_ApplyAtlasAutoSelectFix()
	local orig = DMV_OpenAtlasBoss
	local restorePending = false
	local hooked = false

	local function Restore()
		if restorePending then
			restorePending = false
			if AtlasOptions then AtlasOptions.AtlasAutoSelect = true end
		end
	end

	DMV_OpenAtlasBoss = function(atlasMapKey)
		if not AtlasOptions then return orig(atlasMapKey) end
		if AtlasOptions.AtlasAutoSelect then
			AtlasOptions.AtlasAutoSelect = false
			restorePending = true
		end
		local result = orig(atlasMapKey)
		if restorePending then
			if AtlasFrame and not hooked then
				hooked = true
				AtlasFrame:HookScript("OnHide", Restore)
			end
			-- Atlas was not opened (no matching map): restore right away.
			if not (AtlasFrame and AtlasFrame:IsShown()) then Restore() end
		end
		return result
	end
end

-- pfQuest
local function DMV_ApplypfQuestCompat()
	if not pfMap or not pfMap.pins then return end

	-- pfQuest (map.lua) raises the stock world map player arrow, an unnamed
	-- MinimapArrow Model child of WorldMapFrame, to frame level 255. On an
	-- entrance map the real zone stays underneath, so that arrow is drawn over
	-- DMV_Container as a second arrow (DMV only fades WorldMapPlayer, which is
	-- the arrow's tooltip frame). Drop it below the container while the
	-- entrance map is suppressing stock icons, and give pfQuest its level back.
	local stockArrow, savedArrowLevel
	local function FindStockArrow()
		if stockArrow then return stockArrow end
		local kids = { WorldMapFrame:GetChildren() }
		for i = 1, table.getn(kids) do
			local v = kids[i]
			if v:IsObjectType("Model") and not v:GetName() then
				local model = v:GetModel()
				if type(model) == "string" and string.find(strlower(model), "interface\\minimap\\minimaparrow") then
					stockArrow = v
					return v
				end
			end
		end
	end

	local origSuppress = DMV_EntranceSuppressStockMap
	DMV_EntranceSuppressStockMap = function(...)
		local result = origSuppress(...)
		if not savedArrowLevel and DMV_Container and DMV_IsViewingEntrance()
			and WorldMapFrame:IsVisible() then
			local arrow = FindStockArrow()
			local below = DMV_Container:GetFrameLevel() - 1
			if arrow and below >= 0 and arrow:GetFrameLevel() > below then
				savedArrowLevel = arrow:GetFrameLevel()
				arrow:SetFrameLevel(below)
			end
		end
		return result
	end

	local origRestore = DMV_EntranceRestoreStockMap
	DMV_EntranceRestoreStockMap = function(...)
		local result = origRestore(...)
		if savedArrowLevel then
			if stockArrow then stockArrow:SetFrameLevel(savedArrowLevel) end
			savedArrowLevel = nil
		end
		return result
	end

end

-- Top bar mouse blocker
-- The world map's top bar (title, dropdowns, zoom out) is drawn partly
-- outside WorldMapFrame's own mouse area, so the mouse passed through it to
-- whatever sits below (minimap, buffs) and their tooltips showed on top of
-- the map. This invisible frame takes the mouse over that bar. It sits at
-- WorldMapFrame's own frame level, so every control on the bar (all at a
-- higher level) still gets clicks. Dragging it moves the map when the map is
-- movable.
local TOPBAR_BLOCKER_HEIGHT = 68
local BOTTOMBAR_BLOCKER_HEIGHT = 30
local function DMV_ApplyTopBarBlocker()
	if pfUI and pfUI.map then return end
	if not WorldMapFrame or not WorldMapButton then return end
	if DMV_TopBarBlocker then return end
	local f = CreateFrame("Frame", "DMV_TopBarBlocker", WorldMapFrame)
	f:SetFrameLevel(WorldMapFrame:GetFrameLevel())
	-- Magnify zooms and scrolls WorldMapButton inside its scroll frame, so
	-- the scroll frame (the visible map area) is the stable anchor.
	local anchor = WorldMapFrameScrollFrame or WorldMapButton
	f:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", -10, 0)
	f:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 10, 0)
	f:SetHeight(TOPBAR_BLOCKER_HEIGHT)
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function()
		if WorldMapFrame:IsMovable() then WorldMapFrame:StartMoving() end
	end)
	f:SetScript("OnMouseUp", function()
		WorldMapFrame:StopMovingOrSizing()
	end)
	f:SetScript("OnHide", function()
		WorldMapFrame:StopMovingOrSizing()
	end)

	-- Magnify: the bottom bar (cursor and player coordinates) has the same
	-- problem, letting action bar tooltips through, so it gets a blocker too.
	if IsAddOnLoaded("Magnify") and WorldMapFrameScrollFrame then
		local b = CreateFrame("Frame", "DMV_BottomBarBlocker", WorldMapFrame)
		b:SetFrameLevel(WorldMapFrame:GetFrameLevel())
		b:SetPoint("TOPLEFT", WorldMapFrameScrollFrame, "BOTTOMLEFT", -10, 0)
		b:SetPoint("TOPRIGHT", WorldMapFrameScrollFrame, "BOTTOMRIGHT", 10, 0)
		b:SetHeight(BOTTOMBAR_BLOCKER_HEIGHT)
		b:EnableMouse(true)
		b:SetScript("OnMouseDown", f:GetScript("OnMouseDown"))
		b:SetScript("OnMouseUp", f:GetScript("OnMouseUp"))
		b:SetScript("OnHide", f:GetScript("OnHide"))
	end
end

-- Player ping
local function DMV_ApplyPingCompat()
	if not IsAddOnLoaded("ShaguTweaks") then return end
	-- ShaguTweaks "World Map Disable Yellow Pulse": no ping on DMV's arrow.
	local T, config = ShaguTweaks and ShaguTweaks.T, ShaguTweaks_config
	if T and config and config[T["World Map Disable Yellow Pulse"]] == 1 then
		DMV_StartPlayerPing = function() end
		return
	end
	if IsAddOnLoaded("Magnify") then return end
	local ping = WorldMapPing
	if not ping then return end

	local guarded = {}
	local layerAlpha = 1
	local function GuardLayer(layer)
		if guarded[layer] then return end
		guarded[layer] = true
		local realSetAlpha = layer.SetAlpha
		layer.SetAlpha = function(self, a)
			if DMV_Ping.owned and self == ping:GetParent() then a = layerAlpha end
			realSetAlpha(self, a)
		end
	end

	local function InsideViewport()
		local view = WorldMapButton and WorldMapButton.zoomViewport
		if not view then return true end
		local pl, pb, pw, ph = ping:GetScaledRect()
		local vl, vb, vw, vh = view:GetScaledRect()
		if not pl or not vl then return false end
		return pl >= vl and pl + pw <= vl + vw and pb >= vb and pb + ph <= vb + vh
	end

	-- force: set the alpha even if unchanged (the ping just started).
	local function ShowLayer(force)
		local layer = ping:GetParent()
		if not layer or layer == WorldMapButton then return end
		GuardLayer(layer)
		local a = InsideViewport() and 1 or 0
		if force or a ~= layerAlpha then
			layerAlpha = a
			layer:SetAlpha(a)
		end
		if not layer:IsShown() then layer:Show() end
	end

	hooksecurefunc("DMV_StartPlayerPing", function()
		if DMV_Ping.owned then ShowLayer(true) end
	end)
	hooksecurefunc("DMV_UpdatePlayerPing", function()
		if DMV_Ping.owned then ShowLayer(false) end
	end)
end

-- DucielPerf: raid marks, bodies, ghosts, world pings and the navigation marker on DMV maps.
local function DMV_ApplyDucielPerfCompat()
	if not DucielPerf_GetSetting then return end

	local folder, floor = DMV_GetRealDungeon(), DMV_GetActualFloor()
	local layer, used, pins = nil, 0, {}
	local navButton
	local bodies, pingFloors, faded = {}, {}, {}
	local replaced = {}
	local places = {}
	local elapsed, onOwnMap = 0, false
	local DOTS = "Interface\\DucielPerf\\MinimapDots"
	local MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

	local function On(key)
		return (DucielPerf_GetSetting(key) or 0) ~= 0
	end

	local function RestoreBlips()
		for texture, alpha in pairs(faded) do
			texture:SetAlpha(alpha)
			faded[texture] = nil
		end
	end

	local function HideNavButton()
		if not navButton then return end
		navButton:Hide()
		if WorldMapTooltip and WorldMapTooltip.GetOwner and WorldMapTooltip:GetOwner() == navButton then
			WorldMapTooltip:Hide()
		end
	end

	local function Hide()
		if layer then layer:Hide() end
		HideNavButton()
		RestoreBlips()
	end

	local function Visible(unitFloor, mapID, mapKind)
		local key = mapKind == "entrance" and ("E" .. mapID) or mapID
		if DMV_FS and DMV_FS.FloorVisibleOn then
			return DMV_FS.FloorVisibleOn(key, unitFloor, floor)
		end
		return unitFloor == floor
	end

	local function Put(x, y, size, rect, anchor)
		if type(x) ~= "number" or type(y) ~= "number" then return nil end
		local width, height = rect.locLeft - rect.locRight, rect.locTop - rect.locBottom
		if width == 0 or height == 0 then return nil end
		local px, py = (rect.locLeft - y) / width, (rect.locTop - x) / height
		if not (px >= 0 and px <= 1 and py >= 0 and py <= 1) then return nil end
		used = used + 1
		local p = pins[used]
		if not p then
			p = layer:CreateTexture(nil, "OVERLAY")
			pins[used] = p
		end
		local canvas = DMV_Container:GetParent()
		local zoom = canvas:GetScale() or 1
		if zoom <= 0 then zoom = 1 end
		p:SetWidth(size / zoom)
		p:SetHeight(size / zoom)
		p:ClearAllPoints()
		p:SetPoint(anchor or "CENTER", DMV_Container, "TOPLEFT", px * canvas:GetWidth(), -py * canvas:GetHeight())
		p:Show()
		return p
	end

	local function Member(unit, x, y, column, rect)
		local p = Put(x, y, 14, rect)
		if not p then return end
		p:SetTexture(DOTS)
		p:SetTexCoord(column / 4, (column + 1) / 4, 0, 0.5)
		local _, class = UnitClass(unit)
		local c = class and RAID_CLASS_COLORS[class]
		local r, g, b = 0.7, 0.7, 0.7
		if c then r, g, b = c.r, c.g, c.b end
		if column == 3 then r, g, b = (1 + r) / 2, (1 + g) / 2, (1 + b) / 2 end
		p:SetVertexColor(r, g, b, column == 3 and 0.88 or 1)
		replaced[unit] = true
	end

	local function FadeBlips()
		RestoreBlips()
		if not onOwnMap or not On("worldmap_dead") or not DP_GetBody then return end
		for _, blip in ipairs(DMV_PartyBlips or {}) do
			if blip.unit and blip.tex and blip:IsShown() then
				if replaced[blip.unit] then
					faded[blip.tex] = blip.tex:GetAlpha()
					blip.tex:SetAlpha(0)
				end
			end
		end
	end

	-- The map on show: the one you are in, or a dungeon you are browsing.
	local function ShownMap()
		local id, kind = DMV_GetRealMapID()
		if id and folder == DMV_GetRealDungeon() then return id, kind, true end
		if not folder then return nil end
		for mapID, entry in pairs(DMV_DungeonByMapID or {}) do
			if entry[1] == folder then return mapID, "instance" end
		end
		for mapID, entry in pairs(DMV_EntranceByMapID or {}) do
			if entry[1] == folder then return mapID, "entrance" end
		end
	end

	local function WorldMapOf(mapID, mapKind)
		local entrance = mapKind == "entrance" and DMV_DungeonEntrances[mapID]
		return entrance and entrance.worldMapID or mapID
	end

	local function FloorRect(mapID, mapKind)
		local rects = DMV_GetMapRects(mapID, mapKind)
		local rect = rects and rects[floor]
		if rect and rect.locLeft and rect.locRight and rect.locTop and rect.locBottom
			and rect.locLeft ~= rect.locRight and rect.locTop ~= rect.locBottom then return rect end
	end

	-- The place under the mouse on the DMV map, in world coordinates.
	local function CursorSpot(rect)
		local canvas = DMV_Container:GetParent()
		local scale = DMV_Container:GetEffectiveScale()
		local left, top = DMV_Container:GetLeft(), DMV_Container:GetTop()
		local width, height = canvas:GetWidth(), canvas:GetHeight()
		if not left or not top or scale <= 0 or width <= 0 or height <= 0 then return nil end
		local cx, cy = GetCursorPosition()
		local px, py = (cx / scale - left) / width, (top - cy / scale) / height
		if px < 0 or px > 1 or py < 0 or py > 1 then return nil end
		return rect.locTop + (rect.locBottom - rect.locTop) * py, rect.locLeft + (rect.locRight - rect.locLeft) * px
	end

	-- DucielNav: Ctrl-click sets the navigation marker, Ctrl-right-click removes it.
	local navSpot, clickOwner, Update
	local function NavClick(button, onPin)
		local nav = DucielNav
		if not (nav and nav.enabled and DP_SetNavPoint and DP_ClearNavPoint and IsControlKeyDown()
			and (onPin or MouseIsOver(DMV_ClickFrame)) and nav.enabled() and not (nav.inReplay and nav.inReplay())) then
			return false
		end
		if button == "RightButton" then
			if DP_ClearNavPoint() == nil then return false end
			Update()
			return true
		end
		if button ~= "LeftButton" then return false end
		local mapID, mapKind = ShownMap()
		local rect = mapID and FloorRect(mapID, mapKind)
		local x, y
		if rect then x, y = CursorSpot(rect) end
		if not x then
			UIErrorsFrame:AddMessage("This map has no position information here", 1, 0.3, 0.3, 1, 2)
			return true
		end
		local map = WorldMapOf(mapID, mapKind)
		if not DP_SetNavPoint(map, x, y) then return true end
		navSpot = { map = map, x = x, y = y, folder = folder, floor = floor }
		PlaySound("igMainMenuOptionCheckBoxOn")
		if DP_MapInfo and DP_MapInfo() ~= map and nav.print then
			nav.print("that place is on another map: the marker shows once you are there.")
		end
		Update()
		return true
	end

	local function TakeNavClick(f)
		local original = f:GetScript("OnMouseDown")
		f:SetScript("OnMouseDown", function(self, button)
			if NavClick(button or arg1) then return end
			if original then return original(self, button) end
		end)
	end

	-- The map itself, the player arrow and the member dots take the click.
	local navDots = {}
	local function InstallNavClick()
		local f = DMV_ClickFrame
		if f and clickOwner ~= f then
			clickOwner = f
			TakeNavClick(f)
		end
		local arrow = DMV_PlayerArrow
		if arrow and not navDots[arrow] then
			navDots[arrow] = true
			TakeNavClick(arrow)
		end
		for _, blip in ipairs(DMV_PartyBlips or {}) do
			if not navDots[blip] then
				navDots[blip] = true
				TakeNavClick(blip)
			end
		end
	end

	local function MakeNavButton()
		navButton = CreateFrame("Button", "DMV_DucielPerfNavButton", layer)
		navButton:EnableMouse(true)
		navButton:SetScript("OnMouseDown", function(self, button)
			if NavClick(button or arg1, true) then return end
			local click = DMV_ClickFrame and DMV_ClickFrame:GetScript("OnMouseDown")
			if click then return click(DMV_ClickFrame, button or arg1) end
		end)
		navButton:SetScript("OnEnter", function(self)
			if not (WorldMapTooltip and DucielNav and DucielNav.enabled and DucielNav.enabled() and DP_GetNavPoint) then return end
			local map, _, _, _, title, distance = DP_GetNavPoint()
			if not map then return end
			WorldMapTooltip:SetOwner(self or this or navButton, "ANCHOR_RIGHT")
			WorldMapTooltip:SetText(title or "Marker", 1, 0.86, 0.45)
			local text = distance and (DucielNav.distanceText and DucielNav.distanceText(distance)
				or (distance .. " yd")) or "On another map"
			WorldMapTooltip:AddLine(text, 1, 1, 1)
			WorldMapTooltip:AddLine("Ctrl-right-click to remove", 0.6, 0.6, 0.6)
			WorldMapTooltip:Show()
		end)
		navButton:SetScript("OnLeave", function()
			if WorldMapTooltip then WorldMapTooltip:Hide() end
		end)
		DMV_ShieldIgnore[navButton] = true
	end

	local function NavPin(worldMap, rect)
		if not (DucielNav and DucielNav.enabled and DucielNav.enabled() and DP_GetNavPoint) then
			HideNavButton()
			return
		end
		local map, x, y = DP_GetNavPoint()
		if map ~= worldMap then
			HideNavButton()
			return
		end
		local s = navSpot
		if s and s.map == map and math.abs(s.x - x) < 1 and math.abs(s.y - y) < 1
			and (s.folder ~= folder or s.floor ~= floor) then
			HideNavButton()
			return
		end
		local p = Put(x, y, 28, rect, "BOTTOM")
		if not p then
			HideNavButton()
			return
		end
		p:SetTexture("Interface\\DucielNav\\marker")
		p:SetTexCoord(0, 1, 0, 1)
		p:SetVertexColor(1, 1, 1, 1)
		if not navButton then MakeNavButton() end
		navButton:SetAllPoints(p)
		navButton:SetFrameStrata(layer:GetFrameStrata())
		local clickLevel = DMV_ClickFrame and DMV_ClickFrame:GetFrameLevel() or layer:GetFrameLevel()
		navButton:SetFrameLevel(clickLevel + 1)
		navButton:Show()
	end

	local aimOwner
	local function InstallPingAim()
		local dp = DucielPing
		if not dp or not dp.aim or aimOwner == dp then return end
		aimOwner = dp
		local originalAim = dp.aim
		dp.aim = function()
			if not (WorldMapFrame:IsVisible() and DMV_ClickFrame and DMV_ClickFrame:IsShown()
				and DMV_Container and MouseIsOver(DMV_ClickFrame)) then return originalAim() end
			if not dp.enabled() then return dp.refuse("Pings are off (/dping on)") end
			local mapID, mapKind = DMV_GetRealMapID()
			if not mapID or folder ~= DMV_GetRealDungeon() or floor ~= DMV_GetActualFloor() then
				return dp.refuse("Open your current dungeon floor to ping it")
			end
			local rect = FloorRect(mapID, mapKind)
			if not rect then
				return dp.refuse("This map has no position information")
			end
			local entrance = mapKind == "entrance" and DMV_DungeonEntrances[mapID]
			local map = entrance and entrance.worldMapID or mapID
			local here, bg = DP_MapInfo()
			if bg then return dp.refuse("No pings in a battleground") end
			if here ~= map then return dp.refuse("That place is on another map") end
			local x, y = CursorSpot(rect)
			if not x then return nil end
			local z = DP_GroundHeight and DP_GroundHeight(x, y)
			if not z then return dp.refuse("The ground at that point is not known") end
			local p = { map = map, x = x, y = y, z = z, simple = dp.LOOK }
			local distance = dp.distance(p)
			if not distance or distance > dp.RANGE then return dp.refuse("Too far away") end
			return p
		end
	end

	Update = function()
		InstallPingAim()
		InstallNavClick()
		local mapID, mapKind, here = ShownMap()
		onOwnMap = here and true or false
		if not (WorldMapFrame:IsVisible() and DMV_ClickFrame and DMV_ClickFrame:IsShown()
			and DMV_Container and mapID) then Hide(); return end
		local rect = FloorRect(mapID, mapKind)
		if not rect then Hide(); return end
		local worldMap = WorldMapOf(mapID, mapKind)
		local actual = DMV_GetActualFloor()
		local syncKey = mapKind == "entrance" and ("E" .. mapID) or mapID
		if not layer then
			layer = CreateFrame("Frame", "DMV_DucielPerfOverlay", DMV_Container)
			layer:SetAllPoints(DMV_Container)
			layer:EnableMouse(false)
			DMV_ShieldIgnore[layer] = true
		end
		layer:SetFrameStrata(DMV_Container:GetFrameStrata())
		layer:SetFrameLevel(DMV_Container:GetFrameLevel() + 16)
		layer:Show()
		used = 0
		replaced = {}

		local nextBodies = {}
		if here and DP_GetBody then
			local kind, count = "raid", GetNumRaidMembers()
			if count == 0 then kind, count = "party", GetNumPartyMembers() end
			for i = 1, count do
				local unit = kind .. i
				if not UnitIsUnit(unit, "player") then
					local m, x, y, z, released, guid = DP_GetBody(unit)
					if released == nil and UnitIsGhost(unit) then released = true end
					local name = UnitName(unit)
					if released and On("worldmap_dead") then
						local gx, gy, gz, gm = DMV_UnitPosition(unit)
						local show = not DMV_FS_ShouldShowUnit or DMV_FS_ShouldShowUnit(name, syncKey, floor, actual, false, gm)
						if gm == worldMap and show then Member(unit, gx, gy, 3, rect) end
					end
					if m == worldMap then
						local key = guid or name or unit
						local old = bodies[key]
						local bodyFloor = old and old.map == m and old.floor
						if not bodyFloor then
							bodyFloor = not released and DMV_FS_GetSyncedFloor and DMV_FS_GetSyncedFloor(name, syncKey) or actual
						end
						nextBodies[key] = { map = m, floor = bodyFloor }
						if On("worldmap_dead") and Visible(bodyFloor, mapID, mapKind) then Member(unit, x, y, 2, rect) end
					end
				end
			end
		end
		if here then bodies = nextBodies end

		if here and On("worldmap_marks") and DucielPerf_Marks and Visible(actual, mapID, mapKind)
			and DucielPerf_Marks(places) == worldMap then
			for i = 1, 8 do
				local p = Put(places[i], places[i + 8], 16, rect)
				if p then
					local c, row = i - 1, math.floor((i - 1) / 4)
					p:SetTexture(MARKS)
					p:SetTexCoord((c - row * 4) / 4, (c - row * 4 + 1) / 4, row / 4, (row + 1) / 4)
					p:SetVertexColor(1, 1, 1, 1)
				end
			end
		end

		local nextPings = {}
		local dp = DucielPing
		if here and dp and dp.shown and dp.TYPES then
			for _, ping in ipairs(dp.shown) do
				local style = dp.TYPES[ping.kind]
				if style and ping.map == worldMap and ping.ends and GetTime() < ping.ends then
					local pingFloor = pingFloors[ping] or actual
					nextPings[ping] = pingFloor
					if On("pings") and Visible(pingFloor, mapID, mapKind) then
						local x, y = ping.x, ping.y
						if ping.guid and DP_UnitWorldPosition then
							local ux, uy = DP_UnitWorldPosition(ping.guid)
							if ux and uy then x, y = ux, uy end
						end
						local p = Put(x, y, 20 * ((dp.db and dp.db.size) or 1), rect)
						if p then
							p:SetTexture("Interface\\DucielPing\\" .. style.key)
							p:SetTexCoord(0, 1, 0, 1)
							p:SetVertexColor(1, 1, 1, 1)
						end
					end
				end
			end
		end
		if here then pingFloors = nextPings end
		NavPin(worldMap, rect)
		for i = used + 1, table.getn(pins) do pins[i]:Hide() end
		FadeBlips()
	end

	hooksecurefunc("DMV_SetTextures", function(newFolder, newFloor)
		folder, floor = newFolder, newFloor
		Update()
	end)
	hooksecurefunc("DMV_ShowFrames", Update)
	hooksecurefunc("DMV_HideFrames", Hide)
	hooksecurefunc("DMV_UpdatePartyBlips", function()
		if layer and layer:IsVisible() then FadeBlips() else RestoreBlips() end
	end)
	local ticker = CreateFrame("Frame", nil, WorldMapFrame)
	DMV_ShieldIgnore[ticker] = true
	ticker:SetScript("OnUpdate", function(self, dt)
		elapsed = elapsed + (dt or arg1 or 0)
		if elapsed < 0.1 and (dt or arg1 or 0) > 0 then return end
		elapsed = 0
		Update()
	end)
	ticker:RegisterEvent("PLAYER_ENTERING_WORLD")
	ticker:RegisterEvent("PLAYER_LEAVING_WORLD")
	ticker:SetScript("OnEvent", function()
		bodies, pingFloors = {}, {}
		Hide()
	end)
	Update()
end

-- Map shield
-- While a dungeon map is shown, everything other addons put on the world map
-- (pins, route lines, dropdowns, buttons) is made invisible and click-through,
-- and their tooltips over the map are blocked. Everything comes back when the
-- dungeon map closes. This works for addons DMV does not know about.
local SHIELD_INTERVAL = 0.25

local function DMV_ApplyMapShield()
	if not WorldMapFrame then return end
	local saved, tooltips = {}, {}
	local active = false

	local function Contains(f, child)
		while child do
			if child == f then return true end
			child = child:GetParent()
		end
	end

	-- DMV's frames, Blizzard's map frames (other than the map's points of
	-- interest) and pfUI's skin and map buttons are never touched.
	local function Protected(f)
		if DMV_ShieldIgnore[f] then return true end
		-- pfUI's backdrop is unnamed and can share the world map's frame level.
		if f == WorldMapFrame.backdrop then return true end
		local name = f:GetName()
		if name then
			if string.find(name, "^DMV_") or string.find(name, "^DropDownList") or string.find(name, "^pfUI") then return true end
			if string.find(name, "^WorldMap") and not string.find(name, "^WorldMapFramePOI") then return true end
		end
		return Contains(f, DMV_Container) or Contains(f, WorldMapPing)
	end

	-- Buttons inside a shielded frame (a dropdown's arrow, a pin's icon)
	-- also stop taking the mouse.
	local function MuteMouse(f)
		local kids = { f:GetChildren() }
		for i = 1, table.getn(kids) do
			local k = kids[i]
			if not saved[k] then saved[k] = { mouse = k:IsMouseEnabled() and true or false } end
			k:EnableMouse(false)
			MuteMouse(k)
		end
	end

	local function Suppress(f)
		local s = saved[f]
		if not s then
			s = { alpha = f:GetAlpha(), mouse = f:IsMouseEnabled() and true or false }
			saved[f] = s
		elseif not s.alpha then
			return
		end
		if f:GetAlpha() ~= 0 then f:SetAlpha(0) end
		if f:IsMouseEnabled() then f:EnableMouse(false) end
		local n = f:GetNumChildren()
		if n ~= s.kids then
			s.kids = n
			MuteMouse(f)
		end
	end

	-- Frames below the map window's own level are skins and backdrops.
	local function Scan(parent)
		local level = parent == WorldMapFrame and WorldMapFrame:GetFrameLevel()
		local kids = { parent:GetChildren() }
		for i = 1, table.getn(kids) do
			local f = kids[i]
			if not saved[f] and not Protected(f) and not (level and f:GetFrameLevel() < level) then
				Suppress(f)
			end
		end
	end

	local function Refresh()
		local parents = { WorldMapButton, WorldMapDetailFrame, WorldMapFrame }
		for i = 1, 3 do
			local p = parents[i]
			if p then Scan(p) end
		end
		for f, s in pairs(saved) do
			if s.alpha then Suppress(f) end
		end
	end

	-- A tooltip is blocked when it belongs to a shielded frame, or when it is
	-- shown over the map for the map itself (addons that track the cursor).
	local function Blocked(owner)
		local f = owner
		while f do
			if saved[f] then return true end
			f = f:GetParent()
		end
		if owner and owner ~= WorldMapFrame and owner ~= WorldMapButton and owner ~= WorldMapDetailFrame
			and owner ~= UIParent and owner ~= WorldFrame then
			return false
		end
		local view = WorldMapFrameScrollFrame or WorldMapButton
		return view and MouseIsOver(view)
	end

	local function GuardTooltip()
		if active and this:IsShown() and Blocked(this:GetOwner()) then this:Hide() end
	end

	-- Tooltips are looked up when the dungeon map opens, so ones created by
	-- addons later on are covered too.
	local function HookTooltips()
		local f = EnumerateFrames()
		while f do
			if not tooltips[f] and f:IsObjectType("GameTooltip") and f.GetOwner then
				tooltips[f] = true
				DMV_HookScriptPost(f, "OnShow", GuardTooltip)
			end
			f = EnumerateFrames(f)
		end
	end

	local ticker = CreateFrame("Frame", nil, WorldMapFrame)
	DMV_ShieldIgnore[ticker] = true
	ticker:Hide()
	local elapsedTotal = 0
	ticker:SetScript("OnUpdate", function(self, elapsed)
		elapsedTotal = elapsedTotal + (elapsed or arg1 or 0)
		if elapsedTotal < SHIELD_INTERVAL then return end
		elapsedTotal = 0
		Refresh()
		for t in pairs(tooltips) do
			if t:IsShown() and Blocked(t:GetOwner()) then t:Hide() end
		end
	end)

	hooksecurefunc("DMV_ShowFrames", function()
		if not (DMV_ClickFrame and DMV_ClickFrame:IsShown()) then return end
		if not active then
			active = true
			HookTooltips()
		end
		Refresh()
		ticker:Show()
	end)

	hooksecurefunc("DMV_HideFrames", function()
		if not active then return end
		active = false
		ticker:Hide()
		for f, s in pairs(saved) do
			if s.alpha then f:SetAlpha(s.alpha) end
			f:EnableMouse(s.mouse)
			saved[f] = nil
		end
	end)
end

-- Apply every compat layer once, on the first PLAYER_ENTERING_WORLD (all
-- addons and saved variables are loaded by then). PLAYER_ENTERING_WORLD fires
-- on every loading screen, and these functions wrap DMV functions and create
-- frames, so running them again would stack duplicate wrappers.
local compatFrame = CreateFrame("Frame")
compatFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
compatFrame:SetScript("OnEvent", function()
	compatFrame:UnregisterEvent("PLAYER_ENTERING_WORLD")
	DMV_WINDOW_SCALE = DMV_GetWindowScale()
	DMV_ApplyNoMagnifyCompat()
	DMV_ApplyMagnifyCompat()
	DMV_ApplyShaguMagnifyCompat()
	DMV_ApplyPingCompat()
	DMV_ApplyAtlasAutoSelectFix()
	DMV_ScheduleAtlasPriming()
	DMV_ApplyMMMCompat()
	DMV_ApplypfUICompat()
	DMV_ApplyCoordCompat()
	DMV_ApplyShaguCoordCompat()
	DMV_ApplypfQuestCompat()
	DMV_ApplyTopBarBlocker()
	DMV_ApplyDucielPerfCompat()
	DMV_ApplyMapShield()
end)