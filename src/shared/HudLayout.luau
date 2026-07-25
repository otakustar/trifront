--!strict

local HudLayout = {}

export type Layout = {
	InputMode: string,
	TouchMode: boolean,
	Compact: boolean,
	VeryCompact: boolean,
	Short: boolean,
	TopBarWidth: number,
	TopMargin: number,
	TitleVisible: boolean,
	RoundX: number,
	RoundWidth: number,
	RoundTextSize: number,
	TeamX: number,
	TeamWidth: number,
	TeamTextSize: number,
	BaseStripWidth: number,
	BasePadding: number,
	BaseCardWidth: number,
	BottomCompact: boolean,
	BottomMargin: number,
	BottomVerticalInset: number,
	BottomGap: number,
	StatusPanelWidth: number,
	AmmoPanelWidth: number,
	BottomPanelHeight: number,
	AmmoY: number,
	AmmoHeight: number,
	AmmoTextSize: number,
	VehicleY: number,
	VehicleHeight: number,
	VehicleTextSize: number,
	AbilityY: number,
	AbilityHeight: number,
	AbilityTextSize: number,
	ControlY: number,
	ControlHeight: number,
	ControlTextSize: number,
	ShowObjective: boolean,
	ShowDirective: boolean,
	ObjectiveY: number,
	ObjectiveHeight: number,
	DirectiveY: number,
	DirectiveHeight: number,
	BottomStatusTextSize: number,
	LoadoutRailWidth: number,
	LoadoutRailHeight: number,
	LoadoutGap: number,
	LoadoutButtonWidth: number,
	LoadoutButtonHeight: number,
	LoadoutTextSize: number,
	LoadoutCollapsed: boolean,
	ShopMargin: number,
	ShopPanelWidth: number,
	ShopPanelHeight: number,
	ShopCardsVertical: boolean,
	ShopCardGap: number,
	ShopCardWidth: number,
	ShopCardHeight: number,
	ShopTitleTextSize: number,
	ShopBodyTextSize: number,
	ShopActionTextSize: number,
	ShopOpenButtonWidth: number,
	ShopOpenButtonHeight: number,
	ShopTabHeight: number,
	ShopCloseSize: number,
	ShopWalletRightReserve: number,
	ShopActionHeight: number,
	RevivePromptWidth: number,
	RevivePromptHeight: number,
	RevivePromptBottomOffset: number,
	RevivePromptTextSize: number,
	DebriefPanelWidth: number,
	DebriefPanelHeight: number,
	DebriefPadding: number,
	DebriefGap: number,
	DebriefTitleHeight: number,
	DebriefOutcomeHeight: number,
	DebriefPersonalHeight: number,
	DebriefHeaderHeight: number,
	DebriefRowHeight: number,
	DebriefFooterHeight: number,
	DebriefTitleTextSize: number,
	DebriefBodyTextSize: number,
	DebriefSmallTextSize: number,
}

local function normalizeDimension(value: number, minimum: number): number
	if value ~= value or math.abs(value) == math.huge then
		return minimum
	end
	return math.max(minimum, math.floor(value + 0.5))
end

function HudLayout.forViewport(width: number, height: number, inputMode: string?): Layout
	local safeWidth = normalizeDimension(width, 240)
	local safeHeight = normalizeDimension(height, 240)
	local resolvedInputMode = if inputMode == "GAMEPAD" or inputMode == "TOUCH" then inputMode else "KEYBOARD_MOUSE"
	local touchMode = resolvedInputMode == "TOUCH"
	local compact = safeWidth < 660
	local veryCompact = safeWidth < 500
	local short = safeHeight < 500
	local topBarWidth = math.min(620, safeWidth - 40)
	local basePadding = if veryCompact then 4 else 8
	local baseStripWidth = if veryCompact then topBarWidth - 16 else 430
	local baseCardWidth = if veryCompact
		then math.min(132, math.floor((baseStripWidth - basePadding * 2) / 3))
		else 132
	local roundX
	local roundWidth
	local roundTextSize
	local teamX
	local teamWidth
	local teamTextSize
	if veryCompact then
		roundX = 10
		roundWidth = math.floor(topBarWidth * 0.4) - 10
		roundTextSize = 10
		teamX = roundX + roundWidth + 8
		teamWidth = topBarWidth - teamX - 10
		teamTextSize = 12
	elseif compact then
		roundX = 14
		teamX = topBarWidth - 259
		roundWidth = math.min(180, teamX - roundX - 8)
		roundTextSize = 11
		teamWidth = 245
		teamTextSize = 14
	else
		roundX = 202
		teamX = topBarWidth - 259
		roundWidth = teamX - roundX - 8
		roundTextSize = 12
		teamWidth = 245
		teamTextSize = 16
	end

	local bottomCompact = safeWidth < 600
	local bottomMargin = if veryCompact then 8 else (if bottomCompact then 10 else 20)
	local bottomVerticalInset = if touchMode
		then if short then 72 else if veryCompact then 104 else 112
		else bottomMargin
	local bottomGap = if veryCompact then 8 else (if bottomCompact then 10 else 0)
	local compactPanelWidth = math.floor((safeWidth - bottomMargin * 2 - bottomGap) / 2)
	local bottomPanelHeight = if veryCompact or short then 78 else (if bottomCompact then 86 else 92)
	local ammoY = if veryCompact or short then 3 else 4
	local ammoHeight = if veryCompact or short then 28 else if bottomCompact then 32 else 35
	local ammoTextSize = if veryCompact or short then 23 else if bottomCompact then 27 else 29
	local vehicleY = if veryCompact or short then 31 else if bottomCompact then 36 else 40
	local vehicleHeight = if veryCompact or short then 15 else if bottomCompact then 17 else 18
	local vehicleTextSize = if veryCompact or short then 10 else if bottomCompact then 12 else 13
	local abilityY = if veryCompact or short then 47 else if bottomCompact then 54 else 59
	local abilityHeight = if veryCompact or short then 12 else if bottomCompact then 13 else 14
	local abilityTextSize = if veryCompact or short then 9 else 10
	local controlY = if veryCompact or short then 60 else if bottomCompact then 68 else 74
	local controlHeight = if veryCompact or short then 12 else 14
	local controlTextSize = if veryCompact or short then 8 else 9
	local objectiveY = if veryCompact or short then 54 else (if bottomCompact then 60 else 64)
	local objectiveHeight = if veryCompact or short then 11 else (if bottomCompact then 13 else 14)
	local directiveY = objectiveY + objectiveHeight
	local directiveHeight = if veryCompact or short then 11 else (if bottomCompact then 12 else 13)
	local bottomStatusTextSize = if veryCompact or short then 8 else (if bottomCompact then 9 else 10)
	local statusPanelWidth = if bottomCompact then compactPanelWidth else 280
	local loadoutCollapsed = touchMode or safeWidth < 320 or safeHeight < 360
	local loadoutGap = if veryCompact then 3 else 5
	local loadoutRailHeight = if touchMode then 44 else if loadoutCollapsed then 26 else if veryCompact or short then 40 else 52
	local loadoutButtonWidth = math.floor((statusPanelWidth - loadoutGap * 2) / 3)
	local shopMargin = if veryCompact then 8 else 20
	local shopPanelWidth = math.min(620, safeWidth - shopMargin * 2)
	local shopPanelHeight = math.min(390, safeHeight - shopMargin * 2)
	local shopCardsVertical = safeWidth < 560 or safeHeight < 500
	local shopCardGap = if veryCompact then 8 else 12
	local shopCardsWidth = shopPanelWidth - 24
	local shopCardWidth = if shopCardsVertical
		then shopCardsWidth
		else math.floor((shopCardsWidth - shopCardGap) / 2)
	local shopCardHeight = if shopCardsVertical
		then if touchMode then 215 else if veryCompact then 205 else 215
		else math.max(170, shopPanelHeight - 132)
	local shopCloseSize = if touchMode then 44 else 30
	local revivePromptHeight = 44
	local revivePromptBottomOffset = bottomVerticalInset + bottomPanelHeight + loadoutRailHeight + 14
	local debriefTiny = safeHeight < 300
	local debriefShort = safeHeight < 500
	local debriefPadding = if debriefTiny then 6 else if debriefShort then 10 else 16
	local debriefGap = if debriefTiny then 1 else if debriefShort then 3 else 6
	local debriefTitleHeight = if debriefTiny then 24 else if debriefShort then 28 else 38
	local debriefOutcomeHeight = if debriefTiny then 18 else if debriefShort then 20 else 24
	local debriefPersonalHeight = if debriefTiny then 26 else if debriefShort then 34 else 40
	local debriefHeaderHeight = if debriefTiny then 16 else if debriefShort then 18 else 20
	local debriefRowHeight = if debriefTiny then 22 else if debriefShort then 28 else 36
	local debriefFooterHeight = if debriefTiny then 18 else if debriefShort then 20 else 24
	local debriefContentHeight = debriefPadding * 2
		+ debriefTitleHeight
		+ debriefOutcomeHeight
		+ debriefPersonalHeight
		+ debriefHeaderHeight
		+ debriefRowHeight * 3
		+ debriefFooterHeight
		+ debriefGap * 7

	return {
		InputMode = resolvedInputMode,
		TouchMode = touchMode,
		Compact = compact,
		VeryCompact = veryCompact,
		Short = short,
		TopBarWidth = topBarWidth,
		TopMargin = if veryCompact then 6 else 12,
		TitleVisible = not compact,
		RoundX = roundX,
		RoundWidth = roundWidth,
		RoundTextSize = roundTextSize,
		TeamX = teamX,
		TeamWidth = teamWidth,
		TeamTextSize = teamTextSize,
		BaseStripWidth = baseStripWidth,
		BasePadding = basePadding,
		BaseCardWidth = baseCardWidth,
		BottomCompact = bottomCompact,
		BottomMargin = bottomMargin,
		BottomVerticalInset = bottomVerticalInset,
		BottomGap = bottomGap,
		StatusPanelWidth = statusPanelWidth,
		AmmoPanelWidth = if bottomCompact then compactPanelWidth else 260,
		BottomPanelHeight = bottomPanelHeight,
		AmmoY = ammoY,
		AmmoHeight = ammoHeight,
		AmmoTextSize = ammoTextSize,
		VehicleY = vehicleY,
		VehicleHeight = vehicleHeight,
		VehicleTextSize = vehicleTextSize,
		AbilityY = abilityY,
		AbilityHeight = abilityHeight,
		AbilityTextSize = abilityTextSize,
		ControlY = controlY,
		ControlHeight = controlHeight,
		ControlTextSize = controlTextSize,
		ShowObjective = true,
		ShowDirective = true,
		ObjectiveY = objectiveY,
		ObjectiveHeight = objectiveHeight,
		DirectiveY = directiveY,
		DirectiveHeight = directiveHeight,
		BottomStatusTextSize = bottomStatusTextSize,
		LoadoutRailWidth = statusPanelWidth,
		LoadoutRailHeight = loadoutRailHeight,
		LoadoutGap = loadoutGap,
		LoadoutButtonWidth = loadoutButtonWidth,
		LoadoutButtonHeight = if touchMode then 44 else if veryCompact or short then 22 else 30,
		LoadoutTextSize = if veryCompact then 9 else 11,
		LoadoutCollapsed = loadoutCollapsed,
		ShopMargin = shopMargin,
		ShopPanelWidth = shopPanelWidth,
		ShopPanelHeight = shopPanelHeight,
		ShopCardsVertical = shopCardsVertical,
		ShopCardGap = shopCardGap,
		ShopCardWidth = shopCardWidth,
		ShopCardHeight = shopCardHeight,
		ShopTitleTextSize = if veryCompact then 17 else 21,
		ShopBodyTextSize = if veryCompact then 10 else 12,
		ShopActionTextSize = if veryCompact then 11 else 13,
		ShopOpenButtonWidth = if touchMode then 112 else if veryCompact then 104 else 122,
		ShopOpenButtonHeight = if touchMode then 44 else if veryCompact then 28 else 32,
		ShopTabHeight = if touchMode then 44 else 25,
		ShopCloseSize = shopCloseSize,
		ShopWalletRightReserve = shopCloseSize + 18,
		ShopActionHeight = if touchMode then 44 else 38,
		RevivePromptWidth = if touchMode then statusPanelWidth else math.min(420, safeWidth - 24),
		RevivePromptHeight = revivePromptHeight,
		RevivePromptBottomOffset = revivePromptBottomOffset,
		RevivePromptTextSize = if veryCompact or short then 14 else 18,
		DebriefPanelWidth = math.min(520, safeWidth - 24),
		DebriefPanelHeight = math.min(debriefContentHeight, safeHeight - 16),
		DebriefPadding = debriefPadding,
		DebriefGap = debriefGap,
		DebriefTitleHeight = debriefTitleHeight,
		DebriefOutcomeHeight = debriefOutcomeHeight,
		DebriefPersonalHeight = debriefPersonalHeight,
		DebriefHeaderHeight = debriefHeaderHeight,
		DebriefRowHeight = debriefRowHeight,
		DebriefFooterHeight = debriefFooterHeight,
		DebriefTitleTextSize = if debriefTiny then 18 else if debriefShort then 22 else 30,
		DebriefBodyTextSize = if debriefTiny then 9 else if debriefShort then 11 else 14,
		DebriefSmallTextSize = if debriefTiny then 8 else if debriefShort then 10 else 12,
	}
end

return HudLayout
