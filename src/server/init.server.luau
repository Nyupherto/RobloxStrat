--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local PolicyComplianceService = require(script.Services.PolicyComplianceService)
local DataService = require(script.Services.DataService)

type ServiceModule = {
	Init: () -> (),
	Start: () -> (),
}

local SERVICES: { ServiceModule } = {
	PolicyComplianceService,
	DataService,
}

Remotes.Init()

for _, service in ipairs(SERVICES) do
	service.Init()
end

for _, service in ipairs(SERVICES) do
	service.Start()
end
