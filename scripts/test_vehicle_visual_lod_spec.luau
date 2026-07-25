local Spec = require("../src/shared/VehicleVisualLodSpec")
local TankVisualSpec = require("../src/shared/TankVisualSpec")
local JetVisualSpec = require("../src/shared/JetVisualSpec")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

check(Spec.Version == 2, "vehicle visual LOD version mismatch")
check(Spec.Mode == "LOCAL_PRESENTATION_ONLY", "vehicle visual LOD mode mismatch")
check(table.concat(Spec.TierOrder, ",") == "CORE,SECONDARY,DETAIL", "vehicle visual LOD tier order changed")
check(table.concat(Spec.ProfileOrder, ",") == "LOW,BALANCED,HIGH", "vehicle visual LOD profile order changed")
check(Spec.HysteresisStuds == 20, "vehicle visual LOD hysteresis changed")
check(Spec.MaximumTrackedParts == 864, "vehicle visual LOD tracking budget changed")

local low = Spec.ResolveProfile("LOW")
local balanced = Spec.ResolveProfile("BALANCED")
local high = Spec.ResolveProfile("HIGH")
check(low ~= nil and balanced ~= nil and high ~= nil, "vehicle visual LOD profile missing")
check(low.DetailDistance == 90 and low.SecondaryDistance == 200, "LOW vehicle visual LOD distances changed")
check(
	balanced.DetailDistance == 180 and balanced.SecondaryDistance == 320,
	"BALANCED vehicle visual LOD distances changed"
)
check(
	high.DetailDistance == 100000 and high.SecondaryDistance == 100000,
	"HIGH vehicle visual LOD restoration changed"
)
check(
	low.RefreshSeconds > balanced.RefreshSeconds and balanced.RefreshSeconds > high.RefreshSeconds,
	"vehicle visual LOD refresh scaling changed"
)
check(Spec.ResolveProfile("ULTRA") == nil, "unknown vehicle visual LOD profile accepted")

check(Spec.ResolveTier("Tank", "Light", false, false, false) == "SECONDARY", "tank secondary role mismatch")
check(Spec.ResolveTier("Tank", "CoaxialWeapon", false, false, false) == "DETAIL", "tank detail role mismatch")
check(Spec.ResolveTier("Jet", "LandingGear", false, false, false) == "SECONDARY", "jet secondary role mismatch")
check(Spec.ResolveTier("Jet", "WingFence", false, false, false) == "DETAIL", "jet detail role mismatch")
check(Spec.ResolveTier("Tank", "UnknownFutureRole", false, false, false) == "CORE", "unknown role did not fail visible")
check(Spec.ResolveTier("Unknown", "WingFence", false, false, false) == "CORE", "unknown vehicle did not fail visible")
check(Spec.ResolveTier("Jet", "WingFence", true, false, false) == "CORE", "collidable detail was cullable")
check(Spec.ResolveTier("Jet", "WingFence", false, true, false) == "CORE", "queryable detail was cullable")
check(Spec.ResolveTier("Jet", "FactionPanel", false, false, true) == "CORE", "faction detail was cullable")
check(Spec.ResolveTier(nil, nil, nil, nil, nil) == "CORE", "invalid tier input did not fail visible")

local detailBoundary = Spec.ResolveVisibility("LOW", "DETAIL", 90, false, nil)
local detailOver = Spec.ResolveVisibility("LOW", "DETAIL", 90.01, false, nil)
check(detailBoundary.Valid and detailBoundary.Visible and detailBoundary.Threshold == 90, "detail boundary changed")
check(detailOver.Valid and not detailOver.Visible and detailOver.Code == "CULLED", "detail cull boundary changed")
check(Spec.ResolveVisibility("LOW", "SECONDARY", 200, false, nil).Visible, "secondary boundary changed")
check(not Spec.ResolveVisibility("LOW", "SECONDARY", 200.01, false, nil).Visible, "secondary cull boundary changed")
check(Spec.ResolveVisibility("LOW", "DETAIL", 110, false, true).Visible, "visible hysteresis contracted")
check(not Spec.ResolveVisibility("LOW", "DETAIL", 110.01, false, true).Visible, "visible hysteresis expanded")
check(Spec.ResolveVisibility("LOW", "DETAIL", 70, false, false).Visible, "culled hysteresis did not reveal")
check(not Spec.ResolveVisibility("LOW", "DETAIL", 70.01, false, false).Visible, "culled hysteresis revealed early")
check(Spec.ResolveVisibility("LOW", "CORE", 1000000, false, false).Visible, "core part was culled")
check(
	Spec.ResolveVisibility("LOW", "DETAIL", 1000000, true, false).Code == "LOCAL_OCCUPANT",
	"local occupant detail was culled"
)
check(Spec.ResolveVisibility("HIGH", "DETAIL", 99999, false, nil).Visible, "HIGH did not restore detail")
for _, invalid in {
	Spec.ResolveVisibility("UNKNOWN", "DETAIL", 0, false, nil),
	Spec.ResolveVisibility("LOW", "UNKNOWN", 0, false, nil),
	Spec.ResolveVisibility("LOW", "DETAIL", -1, false, nil),
	Spec.ResolveVisibility("LOW", "DETAIL", 0 / 0, false, nil),
	Spec.ResolveVisibility("LOW", "DETAIL", 0, "false", nil),
	Spec.ResolveVisibility("LOW", "DETAIL", 0, false, "true"),
} do
	check(not invalid.Valid and invalid.Visible and invalid.Code == "INVALID", "invalid visibility did not fail visible")
end

local function countTiers(vehicleType, partLists)
	local counts = { CORE = 0, SECONDARY = 0, DETAIL = 0 }
	local total = 0
	for _, parts in partLists do
		for _, part in parts do
			local tier = Spec.ResolveTier(
				vehicleType,
				part.Role,
				part.CanCollide,
				part.CanQuery,
				part.FactionTint
			)
			check(Spec.IsTier(tier), vehicleType .. " produced invalid tier for " .. part.Name)
			if tier ~= "CORE" then
				check(
					not part.CanCollide and not part.CanQuery and not part.FactionTint,
					vehicleType .. " unsafe cullable part: " .. part.Name
				)
			end
			counts[tier] += 1
			total += 1
		end
	end
	return counts, total
end

local tankCounts, tankTotal = countTiers("Tank", {
	TankVisualSpec.BodyParts,
	TankVisualSpec.TurretParts,
	TankVisualSpec.GunParts,
})
local jetCounts, jetTotal = countTiers("Jet", { JetVisualSpec.Parts })
check(tankTotal == TankVisualSpec.PartBudget.Maximum - 2, "tank LOD coverage changed")
check(jetTotal == JetVisualSpec.PartBudget.Maximum - 2, "jet LOD coverage changed")
for vehicleType, counts in { Tank = tankCounts, Jet = jetCounts } do
	local expected = Spec.ExpectedTierCounts[vehicleType]
	check(expected ~= nil, vehicleType .. " expected LOD counts missing")
	check(counts.CORE == expected.CORE, vehicleType .. " core LOD count changed")
	check(counts.SECONDARY == expected.SECONDARY, vehicleType .. " secondary LOD count changed")
	check(counts.DETAIL == expected.DETAIL, vehicleType .. " detail LOD count changed")
	check(counts.CORE + counts.SECONDARY + counts.DETAIL == expected.Total, vehicleType .. " total LOD count changed")
end
check(tankCounts.CORE > 0 and tankCounts.SECONDARY > 0 and tankCounts.DETAIL > 0, "tank LOD tier missing")
check(jetCounts.CORE > 0 and jetCounts.SECONDARY > 0 and jetCounts.DETAIL > 0, "jet LOD tier missing")
check(tankCounts.SECONDARY + tankCounts.DETAIL >= 4, "tank cullable detail budget too small")
check(jetCounts.SECONDARY + jetCounts.DETAIL >= 20, "jet cullable detail budget too small")

print(string.format(
	"VEHICLE_VISUAL_LOD_SPEC_OK cases=%d version=%d profiles=%d tank=%d/%d/%d jet=%d/%d/%d thresholds=90/200,180/320,full hysteresis=%d",
	cases,
	Spec.Version,
	#Spec.ProfileOrder,
	tankCounts.CORE,
	tankCounts.SECONDARY,
	tankCounts.DETAIL,
	jetCounts.CORE,
	jetCounts.SECONDARY,
	jetCounts.DETAIL,
	Spec.HysteresisStuds
))
