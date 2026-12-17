--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DeviceController = require(script.Controllers.DeviceController)
local StateController = require(script.Controllers.StateController)
local FeedbackController = require(script.Controllers.FeedbackController)
local AnnouncementController = require(script.Controllers.AnnouncementController)

type ControllerModule = {
	Init: () -> (),
	Start: () -> (),
}

local CONTROLLERS: { ControllerModule } = {
	DeviceController,
	StateController,
	FeedbackController,
	AnnouncementController,
}

Remotes.Init()

for _, controller in ipairs(CONTROLLERS) do
	controller.Init()
end

for _, controller in ipairs(CONTROLLERS) do
	controller.Start()
end
