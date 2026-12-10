local saveStatusPasses = 0
local function saveCheck(name, condition)
	assert(condition, "save-status check failed: " .. name)
	saveStatusPasses += 1
	print("PASS save status " .. name)
end

local events = {}
DataService.setStatusChanged(function(profile)
	table.insert(events, profile.status)
end)
local readsBefore = storeReads
local writesBefore = storeWrites
local newPlayer = { UserId = 772001, Name = "FakeProductionProfile" }
local newProfile = DataService.load(newPlayer)
saveCheck("successful nil read identifies a new profile, not a saved one", newProfile.status == "new" and newProfile.loaded and storeReads == readsBefore + 1)
DataService.markDirty(newProfile)
saveCheck("mutations become unsaved", newProfile.status == "unsaved" and newProfile.dirty)
saveCheck("successful UpdateAsync confirms saved state", DataService.save(newProfile) and newProfile.status == "saved" and not newProfile.dirty and storeWrites == writesBefore + 1)
saveCheck("status events include unsaved, saving, then saved", table.concat(events, ",") == "unsaved,saving,saved")

local reloadedPlayer = { UserId = newPlayer.UserId, Name = "FakeProductionReload" }
local reloaded = DataService.load(reloadedPlayer)
saveCheck("existing record is reported saved only after successful read", reloaded.status == "saved" and reloaded.data.coins == newProfile.data.coins)

local oldAttempts = Config.Data.saveAttempts
Config.Data.saveAttempts = 1
failStoreWrites = true
DataService.markDirty(reloaded)
local writeOk = DataService.save(reloaded)
failStoreWrites = false
Config.Data.saveAttempts = oldAttempts
saveCheck("failed write remains dirty and reports failure, never saved", writeOk == false and reloaded.status == "failed" and reloaded.dirty)

local callsBeforeStudioLoad = getStoreCalls
local readsBeforeStudioLoad = storeReads
local writesBeforeStudioLoad = storeWrites
studioMode = true
local StudioDataService = loadDataService()
saveCheck("Studio construction does not open a production store", getStoreCalls == callsBeforeStudioLoad)
local studioPlayer = { UserId = 772002, Name = "DisposableStudioProfile" }
local studioProfile = StudioDataService.load(studioPlayer)
saveCheck("Studio uses the explicit disposable session state", studioProfile.status == "session" and studioProfile.sessionOnly)
StudioDataService.markDirty(studioProfile)
saveCheck("Studio mutations remain session-only", studioProfile.status == "session")
saveCheck("Studio profile performs no reads or writes", not StudioDataService.save(studioProfile) and storeReads == readsBeforeStudioLoad and storeWrites == writesBeforeStudioLoad)
saveCheck("QA reset is available only on the disposable Studio profile", StudioDataService.resetForQA(studioPlayer) and studioProfile.status == "session" and storeWrites == writesBeforeStudioLoad)
studioMode = false

print(string.format("SAVE STATUS CHECKS PASSED (%d assertions)", saveStatusPasses))
