--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local PolicyComplianceService = require(script.Services.PolicyComplianceService)
local TelemetryService = require(script.Services.TelemetryService)
local DataService = require(script.Services.DataService)
local AnnouncementService = require(script.Services.AnnouncementService)
local AdminService = require(script.Services.AdminService)

type ServiceModule = {
	Init: () -> (),
	Start: () -> (),
}

local SERVICES: { ServiceModule } = {
	PolicyComplianceService,
	TelemetryService,
	DataService,
	AnnouncementService,
	AdminService,
}

Remotes.Init()

for _, service in ipairs(SERVICES) do
	service.Init()
end

for _, service in ipairs(SERVICES) do
	service.Start()
end
