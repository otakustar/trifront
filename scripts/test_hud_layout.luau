local HudLayout = require("../src/shared/HudLayout")
local InputActionSpec = require("../src/shared/InputActionSpec")

local function rectanglesOverlap(left, right)
	return not (
		left.X + left.Width <= right.X
		or right.X + right.Width <= left.X
		or left.Y + left.Height <= right.Y
		or right.Y + right.Height <= left.Y
	)
end

local cases = {
	{ Width = 360, Height = 640, Top = 320, Status = 168, Ammo = 168, Compact = true, VeryCompact = true },
	{ Width = 476, Height = 800, Top = 436, Status = 226, Ammo = 226, Compact = true, VeryCompact = true },
	{ Width = 500, Height = 800, Top = 460, Status = 235, Ammo = 235, Compact = true, VeryCompact = false },
	{ Width = 540, Height = 900, Top = 500, Status = 255, Ammo = 255, Compact = true, VeryCompact = false },
	{ Width = 600, Height = 900, Top = 560, Status = 280, Ammo = 260, Compact = true, VeryCompact = false },
	{ Width = 660, Height = 900, Top = 620, Status = 280, Ammo = 260, Compact = false, VeryCompact = false },
	{ Width = 800, Height = 900, Top = 620, Status = 280, Ammo = 260, Compact = false, VeryCompact = false },
	{ Width = 1280, Height = 720, Top = 620, Status = 280, Ammo = 260, Compact = false, VeryCompact = false },
}

for _, case in cases do
	local layout = HudLayout.forViewport(case.Width, case.Height)
	assert(layout.TopBarWidth == case.Top, "top bar width mismatch at " .. tostring(case.Width))
	assert(layout.StatusPanelWidth == case.Status, "status width mismatch at " .. tostring(case.Width))
	assert(layout.AmmoPanelWidth == case.Ammo, "ammo width mismatch at " .. tostring(case.Width))
	assert(layout.Compact == case.Compact, "compact breakpoint mismatch at " .. tostring(case.Width))
	assert(layout.VeryCompact == case.VeryCompact, "very compact breakpoint mismatch at " .. tostring(case.Width))
	assert(layout.ShowObjective == true, "central objective must remain visible at " .. tostring(case.Width))
	assert(layout.ShowDirective == true, "frontline directive must remain visible at " .. tostring(case.Width))
	assert(layout.ObjectiveY + layout.ObjectiveHeight <= layout.DirectiveY, "objective/directive overlap at " .. tostring(case.Width))
	assert(layout.DirectiveY + layout.DirectiveHeight <= layout.BottomPanelHeight, "directive overflows status panel at " .. tostring(case.Width))
	assert(layout.AmmoY + layout.AmmoHeight <= layout.VehicleY, "ammo overlaps vehicle row at " .. tostring(case.Width))
	assert(layout.VehicleY + layout.VehicleHeight <= layout.AbilityY, "vehicle overlaps ability row at " .. tostring(case.Width))
	assert(layout.AbilityY + layout.AbilityHeight <= layout.ControlY, "ability overlaps control row at " .. tostring(case.Width))
	assert(layout.ControlY + layout.ControlHeight <= layout.BottomPanelHeight, "control row overflows ammo panel at " .. tostring(case.Width))
	assert(layout.AbilityTextSize >= 9 and layout.ControlTextSize >= 8, "vehicle status text below readability floor at " .. tostring(case.Width))
	assert(layout.BottomStatusTextSize >= 8 and layout.BottomStatusTextSize <= 10, "bottom status text size out of bounds")
	assert(layout.InputMode == "KEYBOARD_MOUSE" and layout.TouchMode == false, "default input mode mismatch")
	assert(layout.BottomVerticalInset == layout.BottomMargin, "desktop bottom inset mismatch")
	assert(layout.LoadoutRailWidth == layout.StatusPanelWidth, "loadout rail/status width mismatch")
	assert(layout.LoadoutButtonWidth * 3 + layout.LoadoutGap * 2 <= layout.LoadoutRailWidth, "loadout rail overflow")
	assert(layout.LoadoutRailHeight >= 26 and layout.LoadoutRailHeight <= 52, "loadout rail height outside bounds")
	assert(layout.TopBarWidth <= case.Width - 40, "top bar overflow at " .. tostring(case.Width))
	assert(layout.RoundX + layout.RoundWidth + 8 <= layout.TeamX, "round/team overlap at " .. tostring(case.Width))
	assert(layout.TeamX + layout.TeamWidth <= layout.TopBarWidth - 10, "team label overflow at " .. tostring(case.Width))
	if layout.TitleVisible then
		assert(14 + 180 + 8 <= layout.RoundX, "title/round overlap at " .. tostring(case.Width))
	end
	assert(layout.BaseCardWidth * 3 + layout.BasePadding * 2 <= layout.BaseStripWidth, "base strip overflow at " .. tostring(case.Width))
	if layout.BottomCompact then
		local occupied = layout.BottomMargin * 2 + layout.StatusPanelWidth + layout.BottomGap + layout.AmmoPanelWidth
		assert(occupied <= case.Width, "bottom panels overflow at " .. tostring(case.Width))
	else
		assert(20 + layout.StatusPanelWidth + layout.AmmoPanelWidth + 20 <= case.Width, "standard bottom panels overflow at " .. tostring(case.Width))
	end
	assert(layout.ShopPanelWidth <= case.Width - layout.ShopMargin * 2, "shop panel width overflow")
	assert(layout.ShopPanelHeight <= case.Height - layout.ShopMargin * 2, "shop panel height overflow")
	assert(layout.ShopCardWidth > 0 and layout.ShopCardHeight > 0, "shop card size invalid")
	local debriefContentHeight = layout.DebriefPadding * 2
		+ layout.DebriefTitleHeight
		+ layout.DebriefOutcomeHeight
		+ layout.DebriefPersonalHeight
		+ layout.DebriefHeaderHeight
		+ layout.DebriefRowHeight * 3
		+ layout.DebriefFooterHeight
		+ layout.DebriefGap * 7
	assert(debriefContentHeight <= layout.DebriefPanelHeight, "debrief content overflows panel")
	assert(layout.DebriefPanelWidth <= case.Width - 24, "debrief panel width overflows viewport")
	assert(layout.DebriefPanelHeight <= case.Height - 16, "debrief panel height overflows viewport")
	assert(layout.DebriefRowHeight >= 22 and layout.DebriefBodyTextSize >= 9, "debrief readability floor failed")
	assert(layout.ShopOpenButtonWidth <= 140 and layout.ShopOpenButtonHeight <= 36, "shop trigger is too large")
	if layout.ShopCardsVertical then
		assert(layout.ShopCardWidth <= layout.ShopPanelWidth - 24, "vertical shop card overflow")
	else
		assert(layout.ShopCardWidth * 2 + layout.ShopCardGap <= layout.ShopPanelWidth - 24, "horizontal shop cards overflow")
	end
end

local shortLayout = HudLayout.forViewport(800, 400)
assert(shortLayout.BottomPanelHeight == 78, "short viewport did not compact bottom panels")
assert(shortLayout.ShowObjective == true, "short viewport must retain the objective line")
assert(shortLayout.ShowDirective == true, "short viewport must retain the directive line")
assert(shortLayout.ShopCardsVertical == true, "short viewport must stack shop cards")

local tinyLayout = HudLayout.forViewport(280, 300)
assert(tinyLayout.LoadoutCollapsed == true, "tiny viewport must collapse loadout buttons")
assert(tinyLayout.LoadoutRailHeight == 26, "collapsed loadout rail height mismatch")
assert(tinyLayout.ShopCardsVertical == true, "tiny viewport must stack shop cards")
assert(tinyLayout.ShopPanelWidth <= 264 and tinyLayout.ShopPanelHeight <= 284, "tiny shop panel overflow")

local minimumLayout = HudLayout.forViewport(240, 240, "TOUCH")
local minimumDebriefContent = minimumLayout.DebriefPadding * 2
	+ minimumLayout.DebriefTitleHeight
	+ minimumLayout.DebriefOutcomeHeight
	+ minimumLayout.DebriefPersonalHeight
	+ minimumLayout.DebriefHeaderHeight
	+ minimumLayout.DebriefRowHeight * 3
	+ minimumLayout.DebriefFooterHeight
	+ minimumLayout.DebriefGap * 7
assert(minimumDebriefContent <= minimumLayout.DebriefPanelHeight, "minimum debrief content overflow")
assert(minimumLayout.DebriefPanelWidth == 216 and minimumLayout.DebriefPanelHeight <= 224, "minimum debrief viewport fit mismatch")

local desktopShop = HudLayout.forViewport(1280, 720)
assert(desktopShop.ShopCardsVertical == false, "desktop shop should use two columns")

local touchPortrait = HudLayout.forViewport(360, 640, "TOUCH")
assert(touchPortrait.TouchMode == true and touchPortrait.InputMode == "TOUCH", "portrait touch mode mismatch")
assert(touchPortrait.BottomMargin == 8 and touchPortrait.BottomVerticalInset == 104, "portrait touch reserve mismatch")
assert(touchPortrait.LoadoutCollapsed == true and touchPortrait.LoadoutRailHeight == 44, "touch loadout cycle target mismatch")
assert(touchPortrait.LoadoutButtonHeight == 44, "touch loadout target height mismatch")
assert(touchPortrait.ShopOpenButtonHeight == 44 and touchPortrait.ShopTabHeight == 44, "touch shop target height mismatch")
assert(touchPortrait.ShopCloseSize == 44 and touchPortrait.ShopActionHeight == 44, "touch shop action target mismatch")
assert(touchPortrait.ShopCardHeight >= 215, "touch shop card cannot fit the larger action target")
assert(touchPortrait.RevivePromptWidth == touchPortrait.StatusPanelWidth, "portrait revive prompt must stay in the left HUD lane")

local touchLandscape = HudLayout.forViewport(640, 360, "TOUCH")
assert(touchLandscape.TouchMode == true and touchLandscape.Short == true, "landscape touch mode mismatch")
assert(touchLandscape.BottomVerticalInset == 72, "landscape touch reserve mismatch")
assert(touchLandscape.BottomVerticalInset > touchLandscape.BottomMargin, "touch reserve must not move panels inward")

local tabletTouch = HudLayout.forViewport(1024, 768, "TOUCH")
assert(tabletTouch.BottomVerticalInset == 112, "tablet touch reserve mismatch")
assert(tabletTouch.RevivePromptWidth == tabletTouch.StatusPanelWidth, "tablet touch revive prompt lane mismatch")

local gamepadLayout = HudLayout.forViewport(1280, 720, "GAMEPAD")
assert(gamepadLayout.InputMode == "GAMEPAD" and gamepadLayout.TouchMode == false, "gamepad layout mode mismatch")
assert(gamepadLayout.BottomVerticalInset == gamepadLayout.BottomMargin, "gamepad should retain desktop panel position")

local touchGeometryCases = {
	{ Width = 360, Height = 640 },
	{ Width = 640, Height = 360 },
	{ Width = 844, Height = 390 },
	{ Width = 1024, Height = 768 },
}
for _, case in touchGeometryCases do
	local layout = HudLayout.forViewport(case.Width, case.Height, "TOUCH")
	local reservedBottom = layout.BottomVerticalInset + layout.BottomPanelHeight + layout.ShopOpenButtonHeight + 12
	local controls = InputActionSpec.TouchLayout(case.Width, case.Height, reservedBottom)
	local revive = {
		X = layout.BottomMargin,
		Y = case.Height - layout.RevivePromptBottomOffset - layout.RevivePromptHeight,
		Width = layout.RevivePromptWidth,
		Height = layout.RevivePromptHeight,
	}
	local loadout = {
		X = layout.BottomMargin,
		Y = case.Height - layout.BottomVerticalInset - layout.BottomPanelHeight - layout.LoadoutRailHeight - 6,
		Width = layout.LoadoutRailWidth,
		Height = layout.LoadoutRailHeight,
	}
	local shopOpen = {
		X = case.Width - layout.BottomMargin - layout.ShopOpenButtonWidth,
		Y = case.Height - layout.BottomVerticalInset - layout.BottomPanelHeight - 8 - layout.ShopOpenButtonHeight,
		Width = layout.ShopOpenButtonWidth,
		Height = layout.ShopOpenButtonHeight,
	}
	local topBar = {
		X = (case.Width - layout.TopBarWidth) / 2,
		Y = layout.TopMargin,
		Width = layout.TopBarWidth,
		Height = 86,
	}
	assert(revive.Y >= 0 and revive.Y + revive.Height <= case.Height, "touch revive prompt outside viewport")
	assert(not rectanglesOverlap(revive, loadout), "touch revive prompt overlaps loadout rail")
	assert(not rectanglesOverlap(revive, shopOpen), "touch revive prompt overlaps shop trigger")
	assert(not rectanglesOverlap(revive, topBar), "touch revive prompt overlaps top bar")
	local visibleActions = InputActionSpec.VisibleTouchActions("INFANTRY", { INTERACT = false })
	for _, actionId in visibleActions do
		local action = InputActionSpec.Actions[actionId]
		local button = controls.Buttons[action.Touch.PositionKey]
		local buttonRect = { X = button.X, Y = button.Y, Width = button.Size, Height = button.Size }
		assert(not rectanglesOverlap(revive, buttonRect), "touch revive prompt overlaps " .. actionId)
	end

	local wallet = {
		X = layout.ShopPanelWidth * 0.69,
		Y = 13,
		Width = layout.ShopPanelWidth * 0.31 - layout.ShopWalletRightReserve,
		Height = 26,
	}
	local close = {
		X = layout.ShopPanelWidth - 10 - layout.ShopCloseSize,
		Y = 10,
		Width = layout.ShopCloseSize,
		Height = layout.ShopCloseSize,
	}
	assert(wallet.Width > 0, "touch shop wallet width invalid")
	assert(not rectanglesOverlap(wallet, close), "touch shop wallet overlaps close target")
end

print("HUD_LAYOUT_OK cases=" .. tostring(#cases + 11))
