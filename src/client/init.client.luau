--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DeviceController = require(script.Controllers.DeviceController)
local AudioController = require(script.Controllers.AudioController)
local StateController = require(script.Controllers.StateController)
local FeedbackController = require(script.Controllers.FeedbackController)
local AnnouncementController = require(script.Controllers.AnnouncementController)
local WeatherVisualController = require(script.Controllers.WeatherVisualController)
local ExplorationVisualController = require(script.Controllers.ExplorationVisualController)
local AreaEventVisualController = require(script.Controllers.AreaEventVisualController)
local GalleryVisualController = require(script.Controllers.GalleryVisualController)
local SalvageController = require(script.Controllers.SalvageController)
local SkillTreeController = require(script.Controllers.SkillTreeController)
local NudgeController = require(script.Controllers.NudgeController)
local TradeController = require(script.Controllers.TradeController)
local HUDController = require(script.Controllers.HUDController)

type ControllerModule = {
	Init: () -> (),
	Start: () -> (),
}

local CONTROLLERS: { ControllerModule } = {
	DeviceController,
	AudioController,
	StateController,
	FeedbackController,
	AnnouncementController,
	WeatherVisualController,
	ExplorationVisualController,
	AreaEventVisualController,
	GalleryVisualController,
	SalvageController,
	SkillTreeController,
	NudgeController,
	TradeController,
	HUDController,
}

Remotes.Init()
HUDController.SetTradeToggleCallback(TradeController.Toggle)
HUDController.SetSkillTreeToggleCallback(SkillTreeController.Toggle, SkillTreeController.Close)
NudgeController.SetOpenSectionCallback(HUDController.OpenSection)

for _, controller in ipairs(CONTROLLERS) do
	controller.Init()
end

for _, controller in ipairs(CONTROLLERS) do
	controller.Start()
end
