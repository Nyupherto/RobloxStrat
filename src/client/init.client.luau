--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DeviceController = require(script.Controllers.DeviceController)
local StateController = require(script.Controllers.StateController)
local FeedbackController = require(script.Controllers.FeedbackController)
local AnnouncementController = require(script.Controllers.AnnouncementController)
local WeatherVisualController = require(script.Controllers.WeatherVisualController)
local GalleryVisualController = require(script.Controllers.GalleryVisualController)
local SalvageController = require(script.Controllers.SalvageController)
local TradeController = require(script.Controllers.TradeController)
local HUDController = require(script.Controllers.HUDController)

type ControllerModule = {
	Init: () -> (),
	Start: () -> (),
}

local CONTROLLERS: { ControllerModule } = {
	DeviceController,
	StateController,
	FeedbackController,
	AnnouncementController,
	WeatherVisualController,
	GalleryVisualController,
	SalvageController,
	TradeController,
	HUDController,
}

Remotes.Init()
HUDController.SetTradeToggleCallback(TradeController.Toggle)

for _, controller in ipairs(CONTROLLERS) do
	controller.Init()
end

for _, controller in ipairs(CONTROLLERS) do
	controller.Start()
end
