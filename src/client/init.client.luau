--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StateController = require(script.Controllers.StateController)

type ControllerModule = {
	Init: () -> (),
	Start: () -> (),
}

local CONTROLLERS: { ControllerModule } = {
	StateController,
}

Remotes.Init()

for _, controller in ipairs(CONTROLLERS) do
	controller.Init()
end

for _, controller in ipairs(CONTROLLERS) do
	controller.Start()
end
