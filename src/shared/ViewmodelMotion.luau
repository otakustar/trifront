--!strict

local ViewmodelMotion = {}

export type Config = {
	BobX: number,
	BobY: number,
	BobRoll: number,
	BobFrequency: number,
	BreathY: number,
	BreathPitch: number,
	BreathFrequency: number,
	SwayPosition: number,
	SwayAngle: number,
	SwayResponse: number,
	RecoilKick: number,
	RecoilPitch: number,
	RecoilYaw: number,
	RecoilRoll: number,
	RecoilMax: number,
	RecoilReturnSpeed: number,
	ReloadX: number,
	ReloadY: number,
	ReloadZ: number,
	ReloadYaw: number,
	ReloadRoll: number,
}

export type State = {
	Time: number,
	MovePhase: number,
	SwayX: number,
	SwayY: number,
	Recoil: number,
	RecoilYaw: number,
	RecoilSide: number,
	ReloadTime: number,
	WasReloading: boolean,
	ReloadAlpha: number,
	OffsetX: number,
	OffsetY: number,
	OffsetZ: number,
	Pitch: number,
	Yaw: number,
	Roll: number,
	MagazineDrop: number,
	LeftHandDrop: number,
}

local function finiteOrZero(value: number): number
	if value ~= value or math.abs(value) == math.huge then
		return 0
	end
	return value
end

local function smoothStep(value: number): number
	local alpha = math.clamp(value, 0, 1)
	return alpha * alpha * (3 - 2 * alpha)
end

local function magazineCurve(alpha: number): number
	if alpha < 0.18 then
		return 0
	elseif alpha < 0.36 then
		return smoothStep((alpha - 0.18) / 0.18)
	elseif alpha < 0.62 then
		return 1
	elseif alpha < 0.84 then
		return 1 - smoothStep((alpha - 0.62) / 0.22)
	end
	return 0
end

function ViewmodelMotion.newState(): State
	return {
		Time = 0,
		MovePhase = 0,
		SwayX = 0,
		SwayY = 0,
		Recoil = 0,
		RecoilYaw = 0,
		RecoilSide = -1,
		ReloadTime = 0,
		WasReloading = false,
		ReloadAlpha = 0,
		OffsetX = 0,
		OffsetY = 0,
		OffsetZ = 0,
		Pitch = 0,
		Yaw = 0,
		Roll = 0,
		MagazineDrop = 0,
		LeftHandDrop = 0,
	}
end

function ViewmodelMotion.addRecoil(state: State, config: Config)
	state.Recoil = math.min(config.RecoilMax, state.Recoil + 1)
	state.RecoilSide = -state.RecoilSide
	state.RecoilYaw = math.clamp(state.RecoilYaw + state.RecoilSide, -config.RecoilMax, config.RecoilMax)
end

function ViewmodelMotion.step(
	state: State,
	config: Config,
	deltaTime: number,
	mouseDeltaX: number,
	mouseDeltaY: number,
	moveMagnitude: number,
	reloading: boolean,
	reloadSeconds: number
): State
	local dt = math.clamp(finiteOrZero(deltaTime), 0, 1 / 15)
	local movement = math.clamp(finiteOrZero(moveMagnitude), 0, 1)
	local safeReloadSeconds = math.max(0.1, finiteOrZero(reloadSeconds))
	state.Time += dt
	state.MovePhase += dt * config.BobFrequency * (0.72 + movement * 0.28)

	local swayTargetX = math.clamp(-finiteOrZero(mouseDeltaX) / 18, -1, 1)
	local swayTargetY = math.clamp(-finiteOrZero(mouseDeltaY) / 18, -1, 1)
	local swayBlend = 1 - math.exp(-config.SwayResponse * dt)
	state.SwayX += (swayTargetX - state.SwayX) * swayBlend
	state.SwayY += (swayTargetY - state.SwayY) * swayBlend

	local recoilDecay = math.exp(-config.RecoilReturnSpeed * dt)
	state.Recoil *= recoilDecay
	state.RecoilYaw *= recoilDecay
	if state.Recoil < 0.0001 then
		state.Recoil = 0
	end
	if math.abs(state.RecoilYaw) < 0.0001 then
		state.RecoilYaw = 0
	end

	if reloading then
		if not state.WasReloading then
			state.ReloadTime = 0
		end
		state.ReloadTime = math.min(safeReloadSeconds, state.ReloadTime + dt)
		state.ReloadAlpha = state.ReloadTime / safeReloadSeconds
	else
		state.ReloadTime = 0
		state.ReloadAlpha = 0
	end
	state.WasReloading = reloading

	local bobX = math.sin(state.MovePhase) * config.BobX * movement
	local bobY = math.cos(state.MovePhase * 2) * config.BobY * movement
	local idleWeight = 1 - movement
	local breathWave = math.sin(state.Time * config.BreathFrequency)
	local reloadWave = math.sin(math.pi * state.ReloadAlpha)
	local magazineDrop = magazineCurve(state.ReloadAlpha)
	local leftHandWave = math.sin(math.pi * math.clamp((state.ReloadAlpha - 0.06) / 0.88, 0, 1))

	state.OffsetX = bobX + state.SwayX * config.SwayPosition + reloadWave * config.ReloadX
	state.OffsetY = bobY + breathWave * config.BreathY * idleWeight - reloadWave * config.ReloadY
	state.OffsetZ = state.Recoil * config.RecoilKick + reloadWave * config.ReloadZ
	state.Pitch = state.Recoil * config.RecoilPitch + breathWave * config.BreathPitch * idleWeight
	state.Yaw = state.SwayX * config.SwayAngle + state.RecoilYaw * config.RecoilYaw + reloadWave * config.ReloadYaw
	state.Roll = math.sin(state.MovePhase) * config.BobRoll * movement
		- state.SwayY * config.SwayAngle * 0.55
		+ state.RecoilYaw * config.RecoilRoll
		+ reloadWave * config.ReloadRoll
	state.MagazineDrop = magazineDrop
	state.LeftHandDrop = leftHandWave

	return state
end

return ViewmodelMotion
