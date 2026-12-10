-- Loads your locally edited USSI from the executor's workspace folder instead of GitHub.
-- Copy saveinstance.luau to <executor workspace>/ussi_dev/saveinstance.luau first (dev/sync.ps1 does that).
local PATH = "ussi_dev/saveinstance.luau"

local ok, src = pcall(readfile, PATH)
assert(ok and src and src ~= "", "Cannot read " .. PATH .. " (copy it into the executor workspace first)")

local fn, err = loadstring(src, "saveinstance")
assert(fn, "Syntax error in " .. PATH .. ": " .. tostring(err))

local synsaveinstance = fn()

local Options = {
	-- RiskyServicesDisabled = { UGC = false }, -- extra fallback for hidden properties (some games detect it)
	-- TreatUnionsAsParts = true, -- last resort if your executor cannot read unions at all
}
synsaveinstance(Options)
