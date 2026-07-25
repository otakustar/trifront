local SessionLease = require("../src/shared/SessionLease")

local cases = 0
local function check(condition, message)
	cases += 1
	assert(condition, message)
end

local lease, acquired, code = SessionLease.Claim(nil, "server-a", 100, 90)
assert(lease)
check(acquired and code == "ACQUIRED" and lease.OwnerId == "server-a", "initial lease acquisition failed")
check(lease.ExpiresAt == 190 and lease.Revision == 1, "initial lease values mismatch")
check(SessionLease.IsOwned(lease, "server-a", 120), "owner was not recognized")
check(not SessionLease.IsOwned(lease, "server-b", 120), "non-owner was recognized")

local conflict, conflictAcquired, conflictCode = SessionLease.Claim(lease, "server-b", 120, 90)
check(conflict == nil and not conflictAcquired and conflictCode == "CONFLICT", "active lease conflict was accepted")

local refreshed, refreshedOk, refreshedCode = SessionLease.Claim(lease, "server-a", 130, 90)
assert(refreshed)
check(refreshedOk and refreshedCode == "REFRESHED" and refreshed.ExpiresAt == 220, "owner refresh failed")
check(refreshed.Revision == 2, "refresh revision mismatch")

local takeover, takeoverOk = SessionLease.Claim(refreshed, "server-b", 220, 90)
assert(takeover)
check(takeoverOk and takeover.OwnerId == "server-b" and takeover.Revision == 3, "expired lease takeover failed")

local wrongRelease, wrongReleaseOk, wrongReleaseCode = SessionLease.Release(takeover, "server-a", 230)
check(wrongRelease == nil and not wrongReleaseOk and wrongReleaseCode == "NOT_OWNER", "non-owner released lease")

local released, releasedOk, releasedCode = SessionLease.Release(takeover, "server-b", 230)
assert(released)
check(releasedOk and releasedCode == "RELEASED" and released.OwnerId == "" and released.ExpiresAt == 230, "owner release failed")
check(not SessionLease.IsOwned(released, "server-b", 230), "released lease remained owned")

local reclaimed, reclaimedOk = SessionLease.Claim(released, "server-c", 230, 90)
assert(reclaimed)
check(reclaimedOk and reclaimed.OwnerId == "server-c" and reclaimed.Revision == 5, "released lease was not reclaimable")

local invalidOwner, invalidOwnerOk = SessionLease.Claim(nil, "", 100, 90)
check(invalidOwner == nil and not invalidOwnerOk, "empty owner was accepted")
local invalidDuration, invalidDurationOk = SessionLease.Claim(nil, "server-a", 100, 5)
check(invalidDuration == nil and not invalidDurationOk, "unsafe lease duration was accepted")

print(string.format(
	"SESSION_LEASE_OK cases=%d lease=%d refresh=%d",
	cases,
	SessionLease.DefaultLeaseSeconds,
	SessionLease.DefaultRefreshSeconds
))
